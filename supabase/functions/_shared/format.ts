// Formatting for WhatsApp messages. Done by hand (not Intl) so Deno and Node
// print exactly the same text.

const days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
const months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

const daysTe = ["ఆది", "సోమ", "మంగళ", "బుధ", "గురు", "శుక్ర", "శని"];
const monthsTe = ["జన", "ఫిబ్ర", "మార్చి", "ఏప్రి", "మే", "జూన్", "జులై", "ఆగ", "సెప్టెం", "అక్టో", "నవం", "డిసెం"];

/** "Wed 9 Dec, 5:00 PM" in India time, or "బుధ 9 డిసెం, 5:00 PM" in Telugu. */
export function formatIst(iso: string, language = "en"): string {
  const [dayNames, monthNames] = language === "te" ? [daysTe, monthsTe] : [days, months];
  const d = new Date(new Date(iso).getTime() + 330 * 60_000); // UTC+5:30, no DST
  const h = d.getUTCHours();
  const hour12 = h % 12 === 0 ? 12 : h % 12;
  const min = String(d.getUTCMinutes()).padStart(2, "0");
  return `${dayNames[d.getUTCDay()]} ${d.getUTCDate()} ${monthNames[d.getUTCMonth()]}, ${hour12}:${min} ${h < 12 ? "AM" : "PM"}`;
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
