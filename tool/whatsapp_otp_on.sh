#!/usr/bin/env bash
# Switch WhatsApp OTP on, after a Meta-approved WhatsApp sender is Online in
# the Twilio console. One line:
#   bash tool/whatsapp_otp_on.sh +91XXXXXXXXXX
# 1. Attaches that sender to the HOMIZI Verify service (Whatsapp.From).
# 2. Sets the repo variable PHONE_WHATSAPP_OTP=true.
# 3. Starts "Deploy GitHub Pages" so the WhatsApp button goes live.
# Needs TWILIO_ACCOUNT_SID and TWILIO_AUTH_TOKEN in the environment and gh signed in. Never prints
# the token. Supabase needs no change: hosted twilio_verify already passes
# channel=whatsapp to Verify.
# Undo: gh variable set PHONE_WHATSAPP_OTP --repo dippaun/homizi-app --body false
set -euo pipefail
sender="${1:?usage: whatsapp_otp_on.sh +<WhatsApp sender number, E.164>}"
sid="${TWILIO_ACCOUNT_SID:?TWILIO_ACCOUNT_SID is not set}"
va="${TWILIO_VERIFY_SID:-VA5b13645ad78a2cac329e6794d8f7dcc3}"
: "${TWILIO_AUTH_TOKEN:?TWILIO_AUTH_TOKEN is not set}"

online=$(curl -fsS -u "${sid}:${TWILIO_AUTH_TOKEN}" \
  "https://messaging.twilio.com/v2/Channels/Senders?Channel=whatsapp" |
  python3 -c "import sys,json;w=sys.argv[1];print(any(s.get('sender_id','').endswith(w) and s.get('status','').upper()=='ONLINE' for s in json.load(sys.stdin).get('senders',[])))" "${sender}")
if [[ "${online}" != "True" ]]; then
  echo "No ONLINE WhatsApp sender ${sender} on the account yet. Nothing changed." >&2
  exit 1
fi

curl -fsS -o /dev/null -u "${sid}:${TWILIO_AUTH_TOKEN}" -X POST \
  "https://verify.twilio.com/v2/Services/${va}" \
  --data-urlencode "Whatsapp.From=whatsapp:${sender}"
echo "Verify ${va}: WhatsApp sender attached."

gh variable set PHONE_WHATSAPP_OTP --repo dippaun/homizi-app --body true
gh workflow run pages.yml --repo dippaun/homizi-app --ref main
echo "PHONE_WHATSAPP_OTP=true set; Pages deploy started."
