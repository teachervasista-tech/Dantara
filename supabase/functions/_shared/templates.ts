// Mirrors packages/core/lib/src/messaging/messages.dart.

const variable = /\{\{\s*([a-z_]+)\s*\}\}/g;

export function templateVariables(body: string): string[] {
  return [...new Set([...body.matchAll(variable)].map((m) => m[1]))];
}

export function renderTemplate(body: string, vars: Record<string, string>): string {
  const missing = templateVariables(body).filter((v) => !(v in vars));
  if (missing.length) throw new Error(`Missing template values: ${missing.join(", ")}`);
  return body.replace(variable, (_, name: string) => vars[name]);
}
