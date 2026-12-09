// Formatting for WhatsApp messages. Done by hand (not Intl) so Deno and Node
// print exactly the same text.

const days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
const months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

/** "Wed 9 Dec, 5:00 PM" in India time. */
export function formatIst(iso: string): string {
  const d = new Date(new Date(iso).getTime() + 330 * 60_000); // UTC+5:30, no DST
  const h = d.getUTCHours();
  const hour12 = h % 12 === 0 ? 12 : h % 12;
  const min = String(d.getUTCMinutes()).padStart(2, "0");
  return `${days[d.getUTCDay()]} ${d.getUTCDate()} ${months[d.getUTCMonth()]}, ${hour12}:${min} ${h < 12 ? "AM" : "PM"}`;
}

/** "₹1,23,456" or "₹12.50" — Indian digit grouping, paise only when present. */
export function formatInr(paise: number): string {
  const negative = paise < 0;
  const abs = Math.abs(paise);
  const whole = String(Math.floor(abs / 100));
  const fraction = abs % 100;
  const last3 = whole.slice(-3);
  const rest = whole.slice(0, -3).replace(/\B(?=(\d{2})+(?!\d))/g, ",");
  const grouped = rest ? `${rest},${last3}` : last3;
  return `${negative ? "-" : ""}₹${grouped}${fraction ? `.${String(fraction).padStart(2, "0")}` : ""}`;
}

export function firstName(fullName: string): string {
  return fullName.trim().split(/\s+/)[0] ?? "";
}

/** "******3210" */
export function maskPhone(phone: string): string {
  const digits = phone.replace(/\D/g, "");
  return digits.length <= 4 ? digits : "*".repeat(digits.length - 4) + digits.slice(-4);
}
