#!/usr/bin/env bash
# Build in an isolated copy so Flutter cannot rewrite the source app or its lockfile.
set -euo pipefail
cd "$(dirname "$0")"
command -v flutter >/dev/null || { echo 'Flutter 3.50.4 is required on PATH.' >&2; exit 1; }
mkdir -p build/preview
work=$(mktemp -d "$PWD/build/work.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir "$work/app"
cp -R ../app/{.metadata,pubspec.yaml,pubspec.lock,lib,assets,web} "$work/app/"
(cd "$work/app" && flutter pub get --enforce-lockfile)
cp -R "$work/app" "$work/live"

# The demo has no gateway in it. The live page has nothing else it may reach.
gateway=https://paisapilot-gateway.onrender.com
web=(flutter build web --release --no-pub --no-web-resources-cdn --no-wasm-dry-run)
(cd "$work/app" && "${web[@]}" --base-href /paisapilot/demo/) &
demo=$!
(
  cd "$work/live"
  "${web[@]}" --base-href /paisapilot/live/ --target lib/launch_live.dart \
    --dart-define "PAISAPILOT_GATEWAY=$gateway" --dart-define PAISAPILOT_TRIAL=true
) &
live=$!
wait "$demo"
wait "$live"

cp -R public "$work/paisapilot"
mv "$work/app/build/web" "$work/paisapilot/demo"
mv "$work/live/build/web" "$work/paisapilot/live"
# Scope indexing to this project. Never write an origin-wide robots.txt.
python3 - "$work/paisapilot" "$gateway" <<'PY'
import json
from pathlib import Path
import sys

site, gateway = Path(sys.argv[1]), sys.argv[2]
for page, reach in (("demo", ""), ("live", f" {gateway}")):
    path = site / page / "index.html"
    html = path.read_text()
    if page == "live":
        html = html.replace("<title>PaisaPilot demo</title>", "<title>PaisaPilot live</title>", 1)
        html = html.replace(
            "Walk through PaisaPilot from its first launch, with a pretend phone and made-up data.",
            "Find payments that no alert caught, on a made-up screenshot or in a few spoken words.", 1)
        manifest = site / page / "manifest.json"
        manifest.write_text(json.dumps(json.loads(manifest.read_text()) | {"name": "PaisaPilot live"}))
    meta = f"""<meta name="robots" content="noindex,follow">
  <meta http-equiv="Content-Security-Policy" content="connect-src 'self' blob: data:{reach}; font-src 'self' blob: data:">
</head>"""
    path.write_text(html.replace("</head>", meta, 1))
PY
python3 check.py "$work/paisapilot"
if [[ -d build/preview/paisapilot ]]; then
  mv build/preview/paisapilot "$work/previous"
fi
mv "$work/paisapilot" build/preview/
