#!/usr/bin/env bash
# Deploy build/web to the platewise-web Vercel project (preview unless PROD=1) and fail if SPA routes 404.
# Run after: flutter build web --release --pwa-strategy=offline-first
set -euo pipefail
# Agents run with a different HOME; use the host Vercel login (same as tvc-site-deploy).
export XDG_DATA_HOME=/home/user/.local/share XDG_CONFIG_HOME=/home/user/.config PATH="/home/user/.local/node/bin:$PATH"
cd "$(dirname "$0")/../build/web"
[[ -f vercel.json ]] || { echo "build/web/vercel.json missing (SPA rewrite); rebuild" >&2; exit 1; }
[[ -d .vercel ]] || vercel link --yes --project platewise-web >/dev/null
url=$(vercel deploy --yes ${PROD:+--prod} 2>/dev/null | grep -oE 'https://[a-z0-9.-]+\.vercel\.app' | tail -1)
[[ -n $url ]] || { echo 'deploy failed: no URL' >&2; exit 1; }
echo "deployed: $url"
for path in / /log /home /some/deep/link; do
  for _ in 1 2 3 4 5 6; do # alias can lag a few seconds after deploy
    code=$(curl -s -o /dev/null -w '%{http_code}' "$url$path"); [[ $code == 200 ]] && break; sleep 5
  done
  echo "$code $path"
  [[ $code == 200 ]] || { echo "FAIL: $path returned $code" >&2; exit 1; }
done
