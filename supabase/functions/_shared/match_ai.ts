const habitValues: Record<string, string[]> = {
  smoking: ["no", "yes", "occasional"],
  drinking: ["no", "yes", "occasional"],
  food: ["vegetarian", "non_vegetarian", "both"],
  pets: ["required", "ok", "avoid"],
  schedule: ["early", "flexible", "night"],
  work: ["office", "hybrid", "home"],
  tidy: ["relaxed", "average", "tidy"],
  guests: ["rarely", "occasionally", "frequently"],
  cooking: ["cook_myself", "shared", "prefer_not"],
};

const missingFields = [
  "smoking",
  "drinking",
  "food",
  "pets",
  "schedule",
  "work",
  "tidy",
  "guests",
  "cooking",
  "budget",
  "occupancy",
  "location",
  "move_in",
  "gender",
  "property_type",
  "furnishing",
  "commute",
];

export type AnswerMap = Record<string, string>;

export function fnv1a64(input: string): string {
  const mask = 0xffffffffffffffffn;
  let hash = 0xcbf29ce484222325n;
  const prime = 0x100000001b3n;
  for (const byte of new TextEncoder().encode(input)) {
    hash = (hash ^ BigInt(byte)) & mask;
    hash = (hash * prime) & mask;
  }
  return hash.toString(16).padStart(16, "0");
}

function pairs(values: AnswerMap): string[] {
  return Object.keys(values)
    .sort()
    .filter((key) => values[key].trim().length > 0)
    .map((key) => `${key}=${values[key].trim()}`);
}

export function profileHash(answered: AnswerMap, bio: string, office: string): string {
  return fnv1a64(["v1", bio.trim(), office.trim(), "answered", ...pairs(answered), "other", "", "factors", "percent", "", "place", "", "", ""].join("\n"));
}

function cleanAnswered(raw: unknown): AnswerMap {
  if (!raw || typeof raw !== "object") {
    return {};
  }
  const out: AnswerMap = {};
  for (const [key, value] of Object.entries(raw as Record<string, unknown>)) {
    const text = String(value ?? "").trim();
    if (text && text !== "undisclosed") {
      out[key] = text;
    }
  }
  return out;
}

function sentences(raw: unknown, maxSentences: number, maxChars: number): string {
  const text = String(raw ?? "").trim();
  if (!text) {
    return "";
  }
  const parts = text.split(/(?<=[.!?])\s+/).map((part) => part.trim()).filter(Boolean).slice(0, maxSentences).join(" ");
  return parts.length <= maxChars ? parts : parts.slice(0, maxChars).trim();
}

function confidenceOf(raw: unknown): number {
  const value = typeof raw === "number" ? raw : Number(raw);
  return Number.isFinite(value) ? value : 0;
}

export function inferredFrom(raw: unknown, bio: string, answered: AnswerMap) {
  if (!Array.isArray(raw)) {
    return [];
  }
  const text = bio.trim().toLowerCase();
  const rows = [];
  const seen = new Set<string>();
  for (const item of raw) {
    if (!item || typeof item !== "object") {
      continue;
    }
    const row = item as Record<string, unknown>;
    const field = String(row.field ?? "").trim();
    const value = String(row.value ?? "").trim();
    const quote = String(row.quote ?? "").trim();
    const allowed = habitValues[field];
    if (!allowed || !allowed.includes(value) || answered[field]) {
      continue;
    }
    if (confidenceOf(row.confidence) < 0.6 || quote.length < 3) {
      continue;
    }
    if (!text.includes(quote.toLowerCase())) {
      continue;
    }
    if (seen.has(field)) {
      continue;
    }
    seen.add(field);
    rows.push({
      field,
      value,
      confidence: confidenceOf(row.confidence),
      quote,
    });
    if (rows.length === 4) {
      break;
    }
  }
  return rows;
}

export function missingFrom(raw: unknown, answered: AnswerMap): string[] {
  if (!Array.isArray(raw)) {
    return [];
  }
  const rows: string[] = [];
  for (const item of raw) {
    const field = String(item ?? "").trim();
    if (!missingFields.includes(field) || answered[field] || rows.includes(field)) {
      continue;
    }
    rows.push(field);
    if (rows.length === 3) {
      break;
    }
  }
  return rows;
}

function hintsFrom(raw: unknown, answered: AnswerMap): string[] {
  if (!Array.isArray(raw)) {
    return [];
  }
  const rows: string[] = [];
  for (const item of raw) {
    const field = String(item ?? "").trim();
    if (!answered[field] || rows.includes(field)) {
      continue;
    }
    rows.push(field);
    if (rows.length === 6) {
      break;
    }
  }
  return rows;
}

export function sanitizeProfile(raw: unknown, answered: AnswerMap, bio: string) {
  const body = raw && typeof raw === "object" ? raw as Record<string, unknown> : {};
  const known = cleanAnswered(answered);
  return {
    summary: sentences(body.summary, 2, 320),
    missing: missingFrom(body.missing, known),
    inferred: inferredFrom(body.inferred, bio, known),
    rank_hints: hintsFrom(body.rank_hints, known),
  };
}

function nearbyNames(place: Record<string, unknown> | null): string {
  const rows = Array.isArray(place?.nearby) ? place?.nearby as unknown[] : [];
  return rows.map((row) => {
    if (!row || typeof row !== "object") {
      return "";
    }
    const item = row as Record<string, unknown>;
    return `${item.name ?? ""} ${item.km ?? ""} ${item.minutes ?? ""}`;
  }).join(" ");
}

export function sanitizeExplain(
  raw: unknown,
  bio: string,
  answered: AnswerMap,
  place: Record<string, unknown> | null,
) {
  const body = raw && typeof raw === "object" ? raw as Record<string, unknown> : {};
  const known = cleanAnswered(answered);
  const office = String(place?.office_label ?? "").trim();
  const commute = String(place?.commute_label ?? place?.commute_minutes ?? "");
  let placeLine = office.length >= 2 ? sentences(body.place_line, 2, 280) : "";
  if (placeLine) {
    const corpus = `${commute} ${nearbyNames(place)}`;
    const claims = placeLine.match(/\d+(?:\.\d+)?\s*(?:min|km|minute|kilomet)/gi) ?? [];
    for (const claim of claims) {
      const number = claim.match(/\d+(?:\.\d+)?/)?.[0] ?? "";
      if (number && !corpus.includes(number)) {
        placeLine = "";
        break;
      }
    }
  }
  return {
    explanation: sentences(body.explanation, 3, 600),
    place_line: placeLine,
    inferred: inferredFrom(body.inferred, bio, known),
    missing: missingFrom(body.missing, known),
  };
}

export function extractJson(text: string): unknown {
  const start = text.indexOf("{");
  const end = text.lastIndexOf("}");
  if (start < 0 || end <= start) {
    return null;
  }
  try {
    return JSON.parse(text.slice(start, end + 1));
  } catch {
    return null;
  }
}

export function textFromMessage(body: unknown): string {
  if (!body || typeof body !== "object") {
    return "";
  }
  const content = (body as { content?: unknown }).content;
  if (!Array.isArray(content)) {
    return "";
  }
  return content
    .filter((block) => block && typeof block === "object" && (block as { type?: string }).type === "text")
    .map((block) => String((block as { text?: string }).text ?? ""))
    .join("\n");
}

const system = [
  "You write match notes for a rental app. Reply with JSON only.",
  "Never invent, guess, or fill a default answer.",
  "inferred: habits explicitly stated in viewer_bio. Each item needs field, value, confidence from 0 to 1, and quote copied from viewer_bio.",
  "If the bio does not state a habit, inferred is []. Do not infer from the other person.",
  "Allowed habit fields and values:",
  JSON.stringify(habitValues),
  "missing: 1 to 3 keys from this list that are absent from answered and would most change matches:",
  missingFields.join(", "),
  "rank_hints: up to 6 keys that already appear in answered, most useful first. Omit keys that were not answered.",
  "summary: at most 2 sentences about the answered fields only. Empty string if nothing was answered.",
  "explanation: 2 or 3 sentences on why this is or is not a good match, using only viewer, other, and factors.",
  "If shown_percent is present, that is the only percent you may mention. Do not calculate another.",
  "place_line: one sentence on the saved office, the measured commute, and the listed nearby places.",
  "If office_label is missing, place_line is \"\". Do not invent an office, a commute time, or a place name.",
  "If commute_label and commute_minutes are missing, do not state a travel time or distance.",
].join(" ");

export function systemPrompt(): string {
  return system;
}
