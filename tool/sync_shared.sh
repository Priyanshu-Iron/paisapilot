#!/bin/sh
# Copies the shared files into each package. Tests in both packages fail if a copy drifts.
set -eu
cd "$(dirname "$0")/.."
cp shared/purpose_hints.json gateway/src/paisapilot_gateway/purpose_hints.json
cp shared/purpose_hints.json shared/golden/canonical_week.json app/assets/shared/
cp shared/golden/followup_fortnight.json shared/golden/save_month.json app/assets/shared/
cp shared/strategies.json shared/prompts.json shared/capture.json gateway/src/paisapilot_gateway/
cp shared/strategies.json shared/prompts.json shared/capture.json app/assets/shared/
mkdir -p gateway/src/paisapilot_gateway/voice app/assets/voice
cp shared/voice/* gateway/src/paisapilot_gateway/voice/
cp shared/voice/* app/assets/voice/
mkdir -p gateway/src/paisapilot_gateway/samples
cp app/assets/samples/* gateway/src/paisapilot_gateway/samples/
