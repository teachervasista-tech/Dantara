// WhatsApp Cloud API webhook: delivery statuses, STOP (opt-out) and "1"
// (confirm the next appointment). GET is Meta's subscription check. Each clinic
// gives its Meta app the address .../whatsapp-webhook/<clinic id> shown in
// Settings → Accounts, and everything here stays within that clinic.
import { clinicFromUrl, findAccount } from "../_shared/accounts.ts";
import { timingSafeEqual } from "../_shared/crypto.ts";
import { serviceClient } from "../_shared/db.ts";
import { fail, json } from "../_shared/http.ts";
import { isConfirm, isStop, parseInbound, statusFor, verifyMetaSignature } from "../_shared/whatsapp.ts";

const rank: Record<string, number> = { queued: 0, sent: 1, delivered: 2, read: 3, failed: 4 };

Deno.serve(async (req) => {
  const url = new URL(req.url);
  if (req.method !== "GET" && req.method !== "POST") return fail("GET or POST only", 405);
  const clinic = clinicFromUrl(req.url);
  if (!clinic) return fail("Use the webhook address shown in Settings → Accounts", 404);
  const db = serviceClient();
  const whatsapp = await findAccount(db, clinic, "whatsapp");
  if (!whatsapp) return fail("Not allowed", 403);

  if (req.method === "GET") {
    if (url.searchParams.get("hub.mode") === "subscribe" &&
        timingSafeEqual(url.searchParams.get("hub.verify_token") ?? "", whatsapp.verifyToken)) {
      return new Response(url.searchParams.get("hub.challenge") ?? "", { status: 200 });
    }
    return fail("Not allowed", 403);
  }

  const raw = await req.text();
  if (!(await verifyMetaSignature(raw, req.headers.get("x-hub-signature-256"), whatsapp.appSecret))) {
    return fail("Bad signature", 401);
  }
  const update = parseInbound(JSON.parse(raw), whatsapp.phoneNumberId);
  const now = new Date().toISOString();

  for (const s of update.statuses) {
    const status = statusFor(s.status);
    if (!status) continue;
    const { data: row } = await db.from("message_log").select("id, status")
      .eq("org_id", clinic).eq("provider_message_id", s.providerId).maybeSingle();
    // Statuses can arrive out of order; never go back (read → delivered).
    if (!row || (rank[status] ?? 0) <= (rank[row.status] ?? 0)) continue;
    await db.from("message_log").update({ status, error: s.error ?? null, updated_at: now }).eq("id", row.id);
  }

  for (const m of update.messages) {
    const last10 = m.from.replace(/\D/g, "").slice(-10);
    const { data: patients } = await db.from("patients").select("id, org_id, phone")
      .eq("org_id", clinic).like("phone", `%${last10}`).is("deleted_at", null);
    if (!patients?.length) continue;

    if (isStop(m.text)) {
      const rows = patients.map((p) => ({ org_id: p.org_id, phone: p.phone, channel: "whatsapp", source: "whatsapp_reply" }));
      await db.from("opt_outs").upsert(rows, { onConflict: "org_id,phone,channel", ignoreDuplicates: true });
      // Anything still waiting to go out is dropped.
      await db.from("message_log").update({ status: "skipped_no_consent", updated_at: now })
        .in("patient_id", patients.map((p) => p.id)).eq("status", "queued");
    } else if (isConfirm(m.text)) {
      // The next booked visit within two days (the one the reminder was about).
      const { data: appt } = await db.from("appointments").select("id")
        .in("patient_id", patients.map((p) => p.id)).eq("status", "booked")
        .gt("starts_at", now).lte("starts_at", new Date(Date.now() + 48 * 3_600_000).toISOString())
        .order("starts_at").limit(1).maybeSingle();
      if (appt) await db.from("appointments").update({ status: "confirmed" }).eq("id", appt.id).eq("status", "booked");
    }
  }
  return json({ ok: true });
});
