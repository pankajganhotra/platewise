#!/usr/bin/env bash
# Deploy build/web to the platewise-web Vercel project (preview unless PROD=1) and fail if SPA routes 404.
# Run after: flutter build web --release --pwa-strategy=offline-first
set -euo pipefail
export XDG_DATA_HOME=${XDG_DATA_HOME:-/home/user/.local/share} XDG_CONFIG_HOME=${XDG_CONFIG_HOME:-/home/user/.config}
cd "$(dirname "$0")/../build/web"
[[ -f vercel.json ]] || { echo "build/web/vercel.json missing (SPA rewrite); rebuild" >&2; exit 1; }
[[ -d .vercel ]] || vercel link --yes --project platewise-web >/dev/null
url=$(vercel deploy --yes ${PROD:+--prod} | tail -1)
echo "deployed: $url"
for path in / /log /home /some/deep/link; do
  code=$(curl -s -o /dev/null -w '%{http_code}' "$url$path")
  echo "$code $path"
  [[ $code == 200 ]] || { echo "FAIL: $path returned $code" >&2; exit 1; }
done
