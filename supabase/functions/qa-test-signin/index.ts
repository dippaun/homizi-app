import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

// Staging test sign-in for qa+<name>@homizi.in mailboxes only.
//
// The app sends { email, code }. When the email is exactly a lowercase qa+
// mailbox and the code is the shared test code, this creates the Auth user
// if it is missing (email already confirmed) and returns a one-time
// token_hash. The app then calls verifyOtp(type: magiclink, tokenHash) to
// open a normal session. No password and no service key ever leave here.
//
// A qa+ account that has no mobile yet is given its own unused staging test
// mobile (+919999999901..920, then +919999999999), already verified, so
// sign-up step 1 (the mobile) is complete. When all 21 are taken, the number
// is taken back from the qa+ account that signed in longest ago. Numbers held
// by any other account are never taken.
//
// Kill switch: set QA_TEST_SIGNIN_OFF=1 in the function environment, or
// change ENABLED to false and redeploy. Everything else answers 403.
const ENABLED = true;
const QA_EMAIL = /^qa\+[a-z0-9_-]+@homizi\.in$/;
const TEST_CODE = "000000";

// The 21 staging test mobiles, handed out in this order.
const TEST_MOBILES: string[] = [
  ...Array.from(
    { length: 20 },
    (_, i) => `+9199999999${String(i + 1).padStart(2, "0")}`,
  ),
  "+919999999999",
];

// Light rate limit: at most 30 calls a minute per function instance.
const WINDOW_MS = 60_000;
const MAX_CALLS = 30;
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

// deno-lint-ignore no-explicit-any
type Admin = any;

// Gives the account its own unused test mobile when it has none. Never throws:
// the sign-in still works if this cannot run.
async function ensureTestMobile(admin: Admin, userId: string): Promise<void> {
  try {
    const own = await admin
      .from("account_contacts")
      .select("mobile")
      .eq("user_id", userId)
      .maybeSingle();
    if (own.error || (own.data && own.data.mobile)) return;
    for (let attempt = 0; attempt < 3; attempt++) {
      const held = await admin
        .from("account_contacts")
        .select("user_id, mobile")
        .in("mobile", TEST_MOBILES);
      if (held.error) return;
      const used = new Set<string>(
        (held.data ?? []).map((r: { mobile: string }) => r.mobile),
      );
      let pick = TEST_MOBILES.find((m) => !used.has(m));
      if (!pick) {
        // All 21 are taken: reclaim from the qa+ holder that signed in longest ago.
        let oldest: { id: string; mobile: string; at: number } | null = null;
        for (const row of held.data ?? []) {
          const u = await admin.auth.admin.getUserById(row.user_id);
          const mail = u.data?.user?.email ?? "";
          if (!QA_EMAIL.test(mail) || row.user_id === userId) continue;
          const at = u.data?.user?.last_sign_in_at
            ? Date.parse(u.data.user.last_sign_in_at)
            : 0;
          if (!oldest || at < oldest.at) {
            oldest = { id: row.user_id, mobile: row.mobile, at };
          }
        }
        if (!oldest) return;
        const freed = await admin
          .from("account_contacts")
          .update({ mobile: null, mobile_verified_at: null })
          .eq("user_id", oldest.id)
          .eq("mobile", oldest.mobile);
        if (freed.error) return;
        pick = oldest.mobile;
      }
      const now = new Date().toISOString();
      const saved = own.data
        ? await admin
          .from("account_contacts")
          .update({ mobile: pick, mobile_verified_at: now })
          .eq("user_id", userId)
        : await admin
          .from("account_contacts")
          .insert({ user_id: userId, mobile: pick, mobile_verified_at: now });
      if (!saved.error) return;
      // 23505: another sign-in took the same number a moment ago. Try the next.
      if (saved.error.code !== "23505") return;
    }
  } catch {
    // Test convenience only. Never block the sign-in.
  }
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: cors });
  }
  if (req.method !== "POST") {
    return reply({ ok: false, error: "method" }, 405);
  }
  if (!ENABLED || Deno.env.get("QA_TEST_SIGNIN_OFF") === "1") {
    return reply({ ok: false, error: "off" }, 403);
  }
  let email = "";
  let code = "";
  try {
    const body = await req.json();
    email = typeof body?.email === "string" ? body.email.trim() : "";
    code = typeof body?.code === "string" ? body.code.trim() : "";
  } catch {
    return reply({ ok: false, error: "bad_request" }, 400);
  }
  // Exact, lowercase match only. Anything else is refused the same way.
  if (!QA_EMAIL.test(email) || code !== TEST_CODE) {
    return reply({ ok: false, error: "forbidden" }, 403);
  }
  if (limited()) {
    return reply({ ok: false, error: "slow_down" }, 429);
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
  const userId = link.data?.user?.id;
  if (userId) await ensureTestMobile(admin, userId);
  return reply({ ok: true, token_hash: tokenHash });
});
