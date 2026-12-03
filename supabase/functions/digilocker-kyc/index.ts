import { adminClient, env, looksLikeAadhaar, userClient } from "../_shared/http.ts";

// DigiLocker partner OAuth2. The access token and the user payload are used
// once in memory and never written. identity_checks gets only the result:
// status, method digilocker, whether the name matched, and the time.

const authorizeEndpoint = "https://api.digitallocker.gov.in/public/oauth2/1/authorize";
const tokenEndpoint = "https://api.digitallocker.gov.in/public/oauth2/1/token";
const userEndpoint = "https://api.digitallocker.gov.in/public/oauth2/1/user";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: cors(req) });
  }
  const url = new URL(req.url);
  if (req.method === "GET" && url.searchParams.has("code")) {
    return await callback(url);
  }
  if (req.method !== "POST") {
    return json({ ok: false, error: "method" }, 405, req);
  }
  const body = await req.json().catch(() => ({})) as { action?: unknown; return_url?: unknown };
  if (!configured()) {
    return json({
      ok: false,
      available: false,
      error: "not_configured",
      reason: "not_configured",
    }, 200, req);
  }
  if (body.action === "status") {
    return json({ ok: true, available: true }, 200, req);
  }
  if (body.action !== "start") {
    return json({ ok: false, error: "action" }, 400, req);
  }
  const client = userClient(req);
  const { data, error } = await client.auth.getUser();
  if (error || !data.user) {
    return json({ ok: false, error: "unauthenticated" }, 401, req);
  }
  const back = safeReturn(body.return_url);
  const verifier = randomToken();
  const challenge = await codeChallenge(verifier);
  const state = await signState({
    u: data.user.id,
    e: Date.now() + 10 * 60 * 1000,
    v: verifier,
    r: back,
  });
  const authorize = new URL(authorizeEndpoint);
  authorize.searchParams.set("response_type", "code");
  authorize.searchParams.set("client_id", env("DIGILOCKER_CLIENT_ID"));
  authorize.searchParams.set("redirect_uri", redirectUri());
  authorize.searchParams.set("state", state);
  authorize.searchParams.set("code_challenge", challenge);
  authorize.searchParams.set("code_challenge_method", "S256");
  return json({ ok: true, available: true, authorize_url: authorize.toString() }, 200, req);
});

function configured(): boolean {
  return env("DIGILOCKER_CLIENT_ID") !== "" && env("DIGILOCKER_CLIENT_SECRET") !== "";
}

function redirectUri(): string {
  const set = env("DIGILOCKER_REDIRECT_URI");
  if (set.startsWith("https://")) {
    return set;
  }
  return `${env("SUPABASE_URL").replace(/\/$/, "")}/functions/v1/digilocker-kyc`;
}

async function callback(url: URL): Promise<Response> {
  if (!configured()) {
    return text("DigiLocker is not configured.", 503);
  }
  const code = url.searchParams.get("code") ?? "";
  const state = await readState(url.searchParams.get("state") ?? "");
  if (!state || code === "" || looksLikeAadhaar(code)) {
    return text("DigiLocker did not finish. You can close this window.", 400);
  }
  const token = await exchange(code, state.v);
  const name = token ? await digilockerName(token) : null;
  const accountName = await accountNameFor(state.u);
  const matched = name !== null && accountName !== null && sameName(name, accountName);
  const now = new Date().toISOString();
  const admin = adminClient();
  await admin.from("identity_checks").upsert({
    user_id: state.u,
    method: "digilocker",
    status: matched ? "verified" : "failed",
    name_matches: matched,
    verified_at: matched ? now : null,
    failure_reason: matched ? null : (name ? "name_mismatch" : "name_unavailable"),
    updated_at: now,
  }, { onConflict: "user_id" });
  const back = state.r;
  if (back) {
    const dest = new URL(back);
    dest.searchParams.set("digilocker", matched ? "verified" : "failed");
    return Response.redirect(dest.toString(), 302);
  }
  return text(
    matched
      ? "Identity checked. You can return to Homizi."
      : "Identity was not confirmed. You can return to Homizi.",
    200,
  );
}

async function exchange(code: string, verifier: string): Promise<string | null> {
  const body = new URLSearchParams({
    code,
    grant_type: "authorization_code",
    client_id: env("DIGILOCKER_CLIENT_ID"),
    client_secret: env("DIGILOCKER_CLIENT_SECRET"),
    redirect_uri: redirectUri(),
    code_verifier: verifier,
  });
  const response = await fetch(tokenEndpoint, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body,
  });
  if (!response.ok) {
    return null;
  }
  const payload = await response.json().catch(() => null) as { access_token?: unknown } | null;
  const token = payload?.access_token;
  return typeof token === "string" && token !== "" && !looksLikeAadhaar(token) ? token : null;
}

async function digilockerName(token: string): Promise<string | null> {
  const response = await fetch(userEndpoint, {
    headers: { Authorization: `Bearer ${token}` },
  });
  if (!response.ok) {
    return null;
  }
  const payload = await response.json().catch(() => null) as { name?: unknown } | null;
  const name = typeof payload?.name === "string" ? payload.name.trim() : "";
  if (name === "" || looksLikeAadhaar(name) || name.length > 80) {
    return null;
  }
  return name;
}

async function accountNameFor(userId: string): Promise<string | null> {
  const { data } = await adminClient()
    .from("account_identity")
    .select("first_name, surname, public_name")
    .eq("user_id", userId)
    .maybeSingle();
  const first = text(data?.first_name);
  const surname = text(data?.surname);
  const legal = [first, surname].filter((part) => part !== "").join(" ");
  const chosen = legal !== "" ? legal : text(data?.public_name);
  return chosen === "" ? null : chosen;
}

function text(value: unknown): string {
  return typeof value === "string" ? value.trim() : "";
}

function sameName(left: string, right: string): boolean {
  const a = left.toLowerCase().replace(/[^a-z\s]/g, " ").replace(/\s+/g, " ").trim();
  const b = right.toLowerCase().replace(/[^a-z\s]/g, " ").replace(/\s+/g, " ").trim();
  return a.length > 1 && a === b;
}

type StateBody = { u: string; e: number; v: string; r: string };

async function signState(body: StateBody): Promise<string> {
  const payload = JSON.stringify(body);
  const mac = await hmac(payload);
  return `${b64url(payload)}.${mac}`;
}

async function readState(state: string): Promise<StateBody | null> {
  const dot = state.lastIndexOf(".");
  if (dot < 1) {
    return null;
  }
  const payload = state.slice(0, dot);
  const mac = state.slice(dot + 1);
  const raw = fromB64url(payload);
  if (!raw || !(await hmacEqual(raw, mac))) {
    return null;
  }
  try {
    const body = JSON.parse(raw) as StateBody;
    if (typeof body.u !== "string" || typeof body.e !== "number" || typeof body.v !== "string") {
      return null;
    }
    if (body.e < Date.now() || looksLikeAadhaar(body.u) || looksLikeAadhaar(body.v)) {
      return null;
    }
    return body;
  } catch {
    return null;
  }
}

async function hmac(payload: string): Promise<string> {
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(env("DIGILOCKER_CLIENT_SECRET")),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(payload));
  return b64urlBytes(new Uint8Array(signature));
}

async function hmacEqual(payload: string, mac: string): Promise<boolean> {
  const expected = await hmac(payload);
  if (expected.length !== mac.length) {
    return false;
  }
  let diff = 0;
  for (let i = 0; i < expected.length; i++) {
    diff |= expected.charCodeAt(i) ^ mac.charCodeAt(i);
  }
  return diff === 0;
}

async function codeChallenge(verifier: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(verifier));
  return b64urlBytes(new Uint8Array(digest));
}

function randomToken(): string {
  const bytes = new Uint8Array(32);
  crypto.getRandomValues(bytes);
  return b64urlBytes(bytes);
}

function b64url(value: string): string {
  return b64urlBytes(new TextEncoder().encode(value));
}

function b64urlBytes(bytes: Uint8Array): string {
  let binary = "";
  for (const byte of bytes) {
    binary += String.fromCharCode(byte);
  }
  return btoa(binary).replaceAll("+", "-").replaceAll("/", "_").replace(/=+$/, "");
}

function fromB64url(value: string): string | null {
  try {
    const pad = (4 - (value.length % 4)) % 4;
    const padded = value.replaceAll("-", "+").replaceAll("_", "/") + "=".repeat(pad);
    return atob(padded);
  } catch {
    return null;
  }
}

function safeReturn(value: unknown): string {
  if (typeof value !== "string" || !value.startsWith("https://")) {
    return "";
  }
  try {
    const url = new URL(value);
    const host = url.hostname;
    const ok = host === "localhost" ||
      host === "127.0.0.1" ||
      host === "dippaun.github.io" ||
      host.endsWith(".homizi.in");
    return ok ? url.toString() : "";
  } catch {
    return "";
  }
}

function cors(req: Request): Record<string, string> {
  return {
    "Access-Control-Allow-Origin": req.headers.get("origin") ?? "*",
    "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
    "Access-Control-Allow-Methods": "POST, GET, OPTIONS",
  };
}

function json(body: unknown, status: number, req: Request): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors(req), "Content-Type": "application/json" },
  });
}

function text(message: string, status: number): Response {
  return new Response(message, { status, headers: { "Content-Type": "text/plain" } });
}
