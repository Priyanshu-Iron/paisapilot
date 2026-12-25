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
(
  cd "$work/app"
  flutter pub get --enforce-lockfile
  flutter build web --release --no-pub --no-web-resources-cdn --base-href /paisapilot/demo/
)

cp -R public "$work/paisapilot"
mv "$work/app/build/web" "$work/paisapilot/demo"
# Scope indexing to this project. Never write an origin-wide robots.txt.
python3 - "$work/paisapilot/demo/index.html" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
html = path.read_text()
meta = """<meta name="robots" content="noindex,follow">
  <meta http-equiv="Content-Security-Policy" content="connect-src 'self' blob: data:; font-src 'self' blob: data:">
</head>"""
path.write_text(html.replace("</head>", meta, 1))
PY
python3 check.py "$work/paisapilot"
if [[ -d build/preview/paisapilot ]]; then
  mv build/preview/paisapilot "$work/previous"
fi
mv "$work/paisapilot" build/preview/
