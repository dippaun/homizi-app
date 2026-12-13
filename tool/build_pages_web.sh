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
# Push and crash reports. These are public web values by design (Firebase
# web config, VAPID public key, Sentry DSN); they come from GitHub secrets
# so they are not kept in the repo. Unset ones leave push or Sentry off.
for name in (
    'FIREBASE_API_KEY',
    'FIREBASE_APP_ID',
    'FIREBASE_MESSAGING_SENDER_ID',
    'FIREBASE_PROJECT_ID',
    'FIREBASE_VAPID_KEY',
    'SENTRY_DSN',
):
    value = os.environ.get(name, '').strip()
    if value:
        config[name] = value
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
# The push worker reads its Firebase web config from firebase-config.js.
# Written only when every public Firebase field is set. Values not echoed.
python3 - build/web/firebase-config.js <<'PY'
import json, os, sys
keys = {
    'apiKey': 'FIREBASE_API_KEY',
    'appId': 'FIREBASE_APP_ID',
    'messagingSenderId': 'FIREBASE_MESSAGING_SENDER_ID',
    'projectId': 'FIREBASE_PROJECT_ID',
}
config = {k: os.environ.get(v, '').strip() for k, v in keys.items()}
if all(config.values()):
    with open(sys.argv[1], 'w') as out:
        out.write('// Public Firebase web config, written at build time.\n')
        out.write('self.HOMIZI_FIREBASE_CONFIG = ' + json.dumps(config) + ';\n')
    print('Push: on')
else:
    print('Push: off (Firebase secrets not set)')
PY
