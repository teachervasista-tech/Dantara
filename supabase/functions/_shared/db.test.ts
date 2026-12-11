// What the Supabase clients really send, against a stand-in server. Needs Deno:
//   cd supabase/functions && deno test --allow-env --allow-net _shared/db.test.ts
import assert from "node:assert/strict";
import { serviceClient, userClient } from "./db.ts";

Deno.test("the clients send the project's keys and the staff member's own sign-in", async () => {
  const sent: string[] = [];
  const server = Deno.serve({ port: 0, hostname: "127.0.0.1", onListen() {} }, (req) => {
    sent.push(`${new URL(req.url).pathname} ${req.headers.get("apikey")} ${req.headers.get("authorization")}`);
    return Response.json({ id: "staff" });
  });
  const setKeys = (values: Record<string, string>) => {
    for (const name of ["SUPABASE_ANON_KEY", "SUPABASE_SERVICE_ROLE_KEY", "SUPABASE_PUBLISHABLE_KEYS", "SUPABASE_SECRET_KEYS"]) {
      Deno.env.delete(name);
    }
    for (const [name, value] of Object.entries(values)) Deno.env.set(name, value);
  };
  const legacy = { SUPABASE_ANON_KEY: "eyJ.anon", SUPABASE_SERVICE_ROLE_KEY: "eyJ.service" };
  const current = {
    SUPABASE_PUBLISHABLE_KEYS: '{"default":"sb_publishable_a"}',
    SUPABASE_SECRET_KEYS: '{"default":"sb_secret_a"}',
  };

  try {
    Deno.env.set("SUPABASE_URL", `http://127.0.0.1:${server.addr.port}`);
    for (const [values, publishable, secret] of [
      [legacy, "eyJ.anon", "eyJ.service"],
      [{ ...legacy, ...current }, "sb_publishable_a", "sb_secret_a"],
      [current, "sb_publishable_a", "sb_secret_a"],
    ] as const) {
      setKeys(values);
      sent.length = 0;
      const staff = userClient(new Request("http://x", { headers: { authorization: "Bearer STAFF" } }));
      await staff.auth.getUser();
      await staff.from("invoices").select("id");
      await serviceClient().from("payments").select("id");
      assert.deepEqual(sent, [
        `/auth/v1/user ${publishable} Bearer STAFF`,
        `/rest/v1/invoices ${publishable} Bearer STAFF`,
        `/rest/v1/payments ${secret} Bearer ${secret}`,
      ]);
    }
  } finally {
    await server.shutdown();
  }
});
