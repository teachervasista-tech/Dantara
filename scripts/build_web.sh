#!/usr/bin/env bash
# Builds both web apps for hosting (Cloudflare Pages or Netlify).
# Needs SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY (the publishable key is meant
# to be public; never put the service-role key here).
#   SUPABASE_URL=https://xyz.supabase.co SUPABASE_PUBLISHABLE_KEY=sb_publishable_... scripts/build_web.sh
# Output: apps/clinic/build/web and apps/patient_web/build/web, each with
# _headers (CSP and security headers) and _redirects (path URLs).
set -euo pipefail
: "${SUPABASE_URL:?set SUPABASE_URL}"
: "${SUPABASE_PUBLISHABLE_KEY:?set SUPABASE_PUBLISHABLE_KEY}"
root="$(cd "$(dirname "$0")/.." && pwd)"

for app in clinic patient_web; do
  echo "== $app"
  (cd "$root/apps/$app" && flutter build web --release --no-web-resources-cdn \
    --dart-define=SUPABASE_URL="$SUPABASE_URL" \
    --dart-define=SUPABASE_PUBLISHABLE_KEY="$SUPABASE_PUBLISHABLE_KEY")
done
echo "Deploy, e.g.: npx wrangler pages deploy apps/patient_web/build/web --project-name dantara-patient"
