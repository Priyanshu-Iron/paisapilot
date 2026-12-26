#!/bin/sh
# Copies the shared files into each package. Tests in both packages fail if a copy drifts.
set -eu
cd "$(dirname "$0")/.."
cp shared/purpose_hints.json gateway/src/paisapilot_gateway/purpose_hints.json
cp shared/purpose_hints.json shared/golden/canonical_week.json app/assets/shared/
cp shared/strategies.json gateway/src/paisapilot_gateway/
cp shared/strategies.json app/assets/shared/
