import { env, json, userClient, userId } from "../_shared/http.ts";
import {
  extractJson,
  profileHash,
  sanitizeExplain,
  sanitizeProfile,
  systemPrompt,
  textFromMessage,
  type AnswerMap,
} from "../_shared/match_ai.ts";

const model = "claude-haiku-5-5";

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return json({ ok: false, reason: "method" }, 405);
  }
  const uid = await userId(req);
  if (!uid) {
    return json({ ok: false, reason: "unauthorized" }, 401);
  }
  const key = env("ANTHROPIC_API_KEY");
  if (!key) {
    return json({ ok: false, reason: "unconfigured" });
  }
  let body: Record<string, unknown>;
  try {
    const parsed = await req.json();
    if (!parsed || typeof parsed !== "object") {
      return json({ ok: false, reason: "invalid" }, 400);
    }
    body = parsed as Record<string, unknown>;
  } catch {
    return json({ ok: false, reason: "invalid" }, 400);
  }
  const mode = String(body.mode ?? "explain");
  if (mode === "profile") {
    return profile(req, uid, key, body);
  }
  return explain(req, uid, key, body);
});

async function profile(
  req: Request,
  uid: string,
  key: string,
  body: Record<string, unknown>,
): Promise<Response> {
  const answered = asMap(body.answered);
  const bio = String(body.viewer_bio ?? "").slice(0, 500);
  const office = String(body.office_label ?? "").trim();
  const hash = profileHash(answered, bio, office);
  const cached = await readCache(req, "match_ai_profiles", {
    user_id: uid,
    answers_hash: hash,
  });
  if (cached) {
    return json({ ok: true, cached: true, ...cached });
  }
  const modelJson = await claude(key, {
    mode: "profile",
    answered,
    viewer_bio: bio,
    office_label: office.length >= 2 ? office : "",
  });
  if (!modelJson) {
    return json({ ok: false, reason: "model" });
  }
  const clean = sanitizeProfile(modelJson, answered, bio);
  await writeProfile(req, uid, hash, clean);
  return json({ ok: true, cached: false, ...clean });
}

async function explain(
  req: Request,
  uid: string,
  key: string,
  body: Record<string, unknown>,
): Promise<Response> {
  const kind = String(body.target_kind ?? "");
  const target = String(body.target_id ?? "").slice(0, 80);
  if (kind !== "listing" && kind !== "roommate" && kind !== "profile") {
    return json({ ok: false, reason: "invalid" }, 400);
  }
  const viewer = asMap(body.viewer);
  const other = asMap(body.other);
  const bio = String(body.viewer_bio ?? "").slice(0, 500);
  const place = body.place && typeof body.place === "object"
    ? body.place as Record<string, unknown>
    : null;
  const hash = profileHash(
    {
      ...viewer,
      ...Object.fromEntries(Object.entries(other).map(([k, v]) => [`other.${k}`, v])),
      target,
    },
    `${bio}\n${String(body.other_text ?? "").slice(0, 500)}`,
    JSON.stringify(place ?? {}),
  );
  const cached = await readCache(req, "match_ai_cache", {
    user_id: uid,
    target_kind: kind,
    target_id: target,
    answers_hash: hash,
  });
  if (cached) {
    return json({ ok: true, cached: true, ...cached });
  }
  const modelJson = await claude(key, {
    mode: "explain",
    viewer,
    viewer_bio: bio,
    other,
    other_text: String(body.other_text ?? "").slice(0, 500),
    factors: Array.isArray(body.factors) ? body.factors.slice(0, 16) : [],
    shown_percent: typeof body.shown_percent === "number" ? body.shown_percent : null,
    place,
  });
  if (!modelJson) {
    return json({ ok: false, reason: "model" });
  }
  const clean = sanitizeExplain(modelJson, bio, viewer, place);
  await writeExplain(req, uid, kind, target, hash, clean);
  return json({ ok: true, cached: false, ...clean });
}

async function claude(key: string, payload: unknown): Promise<unknown> {
  try {
    const response = await fetch("https://api.anthropic.com/v1/messages", {
      method: "POST",
      headers: {
        "content-type": "application/json",
        "x-api-key": key,
        "anthropic-version": "2026-10-21",
      },
      body: JSON.stringify({
        model,
        max_tokens: 1200,
        system: systemPrompt(),
        messages: [{ role: "user", content: JSON.stringify(payload) }],
      }),
    });
    if (!response.ok) {
      return null;
    }
    return extractJson(textFromMessage(await response.json()));
  } catch {
    return null;
  }
}

function asMap(raw: unknown): AnswerMap {
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) {
    return {};
  }
  const out: AnswerMap = {};
  for (const [key, value] of Object.entries(raw as Record<string, unknown>)) {
    const text = String(value ?? "").trim();
    if (text) {
      out[key.slice(0, 40)] = text.slice(0, 240);
    }
  }
  return out;
}

async function readCache(
  req: Request,
  table: string,
  match: Record<string, string>,
): Promise<Record<string, unknown> | null> {
  try {
    let query = userClient(req).from(table).select("payload");
    for (const [key, value] of Object.entries(match)) {
      query = query.eq(key, value);
    }
    const { data, error } = await query.maybeSingle();
    if (error || !data || typeof data.payload !== "object" || !data.payload) {
      return null;
    }
    return data.payload as Record<string, unknown>;
  } catch {
    return null;
  }
}

async function writeProfile(
  req: Request,
  uid: string,
  hash: string,
  payload: Record<string, unknown>,
): Promise<void> {
  try {
    await userClient(req).from("match_ai_profiles").upsert({
      user_id: uid,
      answers_hash: hash,
      payload,
      updated_at: new Date().toISOString(),
    });
  } catch {
    // The table is optional until the SQL file is applied.
  }
}

async function writeExplain(
  req: Request,
  uid: string,
  kind: string,
  target: string,
  hash: string,
  payload: Record<string, unknown>,
): Promise<void> {
  try {
    await userClient(req).from("match_ai_cache").upsert({
      user_id: uid,
      target_kind: kind,
      target_id: target,
      answers_hash: hash,
      payload,
    }, { onConflict: "user_id,target_kind,target_id,answers_hash" });
  } catch {
    // The table is optional until the SQL file is applied.
  }
}
