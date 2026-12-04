#!/usr/bin/env bash
# Builds the GitHub Pages web app. Does not publish.
# Command-line --dart-define overrides config/staging.json, so a password in
# the environment replaces the placeholder. The password is not printed.
set -euo pipefail
cd "$(dirname "$0")/.."

maps_key="$(tr -d '\n' < /workspace/.secrets/maps_api_key)"
args=(
  build web --release
  --base-href /homizi-app/
  --dart-define-from-file=config/staging.json
  --dart-define=DEMO_LOGIN=true
  --dart-define="GOOGLE_MAPS_API_KEY=${maps_key}"
)
if [[ -n "${STAGING_TEST_PASSWORD:-}" ]]; then
  args+=(--dart-define="STAGING_TEST_PASSWORD=${STAGING_TEST_PASSWORD}")
fi
flutter "${args[@]}"
