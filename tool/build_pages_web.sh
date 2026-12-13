#!/usr/bin/env bash
# Builds the GitHub Pages web app. Does not publish.
# No password is ever compiled in. Every --dart-define value ends up as plain
# text in main.dart.js, which anyone can download from a public site, so the
# staging tester password must never be passed here. STAGING_TEST_PASSWORD is
# forced to empty below, which turns the test<N>@homizi.in shortcut off in
# this build; testers use the real email code instead. qa+...@homizi.in
# mailboxes still sign in with 000000: the app asks the qa-test-signin edge
# function, which holds the keys and answers 403 to every other email.
#
# The Maps key comes from HOMIZI_MAPS_API_KEY (or the older box secret file)
# and is compiled as MAPS_API_KEY, the define the app reads. It is written
# only to a private temp file that is removed after the build, and is never
# echoed. Set REQUIRE_MAPS_KEY=1 to fail when no key is available.
set -euo pipefail
cd "$(dirname "$0")/.."

maps_key="${HOMIZI_MAPS_API_KEY:-}"
if [[ -z "${maps_key}" && -r /workspace/.secrets/maps_api_key ]]; then
  maps_key="$(tr -d '\n' < /workspace/.secrets/maps_api_key)"
fi
if [[ -z "${maps_key}" ]]; then
  if [[ "${REQUIRE_MAPS_KEY:-0}" == "1" ]]; then
    echo "No Maps key: set HOMIZI_MAPS_API_KEY." >&2
    exit 1
  fi
  echo "Warning: building without a Maps key. Place search stays off." >&2
fi

umask 077
defines="$(mktemp)"
trap 'rm -f "${defines}"' EXIT
MAPS_KEY_VALUE="${maps_key}" python3 - "${defines}" <<'PY'
import json, os, sys
config = json.load(open('config/staging.json'))
key = os.environ.get('MAPS_KEY_VALUE', '')
if key:
    config['MAPS_API_KEY'] = key
# Never ship a password in a public bundle, not even the placeholder.
config['STAGING_TEST_PASSWORD'] = ''
json.dump(config, open(sys.argv[1], 'w'))
PY

args=(
  build web --release
  --base-href /homizi-app/
  --dart-define-from-file="${defines}"
  --dart-define=DEMO_LOGIN=true
)
# WhatsApp OTP button: off ("coming soon") unless the repo variable
# PHONE_WHATSAPP_OTP is "true" (tool/whatsapp_otp_on.sh sets it).
if [[ "${PHONE_WHATSAPP_OTP:-}" == "true" ]]; then
  args+=(--dart-define=PHONE_WHATSAPP_OTP=true)
  echo "WhatsApp OTP: on"
fi
flutter "${args[@]}"
python3 tool/install_web_sw.py build/web >/dev/null
