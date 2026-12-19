import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

// Store-review sign-in for one mailbox: reviewer@homizi.in.
//
// The production app sends { email, code }. The code is compared with the
// function secret REVIEWER_SIGNIN_CODE. On a match this creates the Auth
// user if it is missing and returns a one-time token_hash. The app then
// calls verifyOtp(type: magiclink, tokenHash). No password, no SMS, and no
// email is sent. The code never leaves this function and is never logged.
//
// qa+ mailboxes are refused here. They stay on qa-test-signin, which
// production builds do not call.
//
// Kill switch: set REVIEWER_SIGNIN_OFF=1. A missing or non-6-digit secret,
// or a secret of 000000, answers 500 and does not sign anyone in.
const REVIEWER_EMAIL = "reviewer@homizi.in";
const DEV_CODE = "000000";

const WINDOW_MS = 60_000;
const MAX_CALLS = 20;
let windowStart = 0;
let calls = 0;

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function reply(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}

function limited(): boolean {
  const now = Date.now();
  if (now - windowStart > WINDOW_MS) {
    windowStart = now;
    calls = 0;
  }
  calls += 1;
  return calls > MAX_CALLS;
}

function sixDigit(value: string): boolean {
  return /^\d{6}$/.test(value) && value !== DEV_CODE;
}

function sameCode(left: string, right: string): boolean {
  if (left.length !== right.length) {
    return false;
  }
  let diff = 0;
  for (let i = 0; i < left.length; i++) {
    diff |= left.charCodeAt(i) ^ right.charCodeAt(i);
  }
  return diff === 0;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: cors });
  }
  if (req.method !== "POST") {
    return reply({ ok: false, error: "method" }, 405);
  }
  if (Deno.env.get("REVIEWER_SIGNIN_OFF") === "1") {
    return reply({ ok: false, error: "off" }, 403);
  }
  let email = "";
  let code = "";
  try {
    const body = await req.json();
    email = typeof body?.email === "string" ? body.email.trim().toLowerCase() : "";
    code = typeof body?.code === "string" ? body.code.trim() : "";
  } catch {
    return reply({ ok: false, error: "bad_request" }, 400);
  }
  if (email !== REVIEWER_EMAIL || !sixDigit(code)) {
    return reply({ ok: false, error: "forbidden" }, 403);
  }
  if (limited()) {
    return reply({ ok: false, error: "slow_down" }, 429);
  }
  const secret = (Deno.env.get("REVIEWER_SIGNIN_CODE") ?? "").trim();
  if (!sixDigit(secret)) {
    return reply({ ok: false, error: "not_configured" }, 500);
  }
  if (!sameCode(code, secret)) {
    return reply({ ok: false, error: "forbidden" }, 403);
  }
  const url = Deno.env.get("SUPABASE_URL") ?? "";
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  if (!url || !key) {
    return reply({ ok: false, error: "not_configured" }, 500);
  }
  const admin = createClient(url, key, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const created = await admin.auth.admin.createUser({
    email,
    email_confirm: true,
  });
  if (
    created.error &&
    !/already|registered|exists/i.test(created.error.message)
  ) {
    return reply({ ok: false, error: "create_failed" }, 500);
  }
  const link = await admin.auth.admin.generateLink({
    type: "magiclink",
    email,
  });
  const tokenHash = link.data?.properties?.hashed_token;
  if (link.error || !tokenHash) {
    return reply({ ok: false, error: "link_failed" }, 500);
  }
  return reply({ ok: true, token_hash: tokenHash });
});
