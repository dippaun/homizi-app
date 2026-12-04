import { assertEquals } from "jsr:@std/assert@1";

import {
  fnv1a64,
  inferredFrom,
  missingFrom,
  sanitizeExplain,
  sanitizeProfile,
} from "./match_ai.ts";

Deno.test("a quote that is not in the bio is dropped", () => {
  const rows = inferredFrom(
    [{
      field: "smoking",
      value: "no",
      confidence: 0.9,
      quote: "I do not smoke",
    }],
    "I cook most nights.",
    {},
  );
  assertEquals(rows, []);
});

Deno.test("a real bio quote can be suggested and is not treated as answered", () => {
  const rows = inferredFrom(
    [{
      field: "smoking",
      value: "no",
      confidence: 0.91,
      quote: "I don't smoke",
    }],
    "I don't smoke and I work from home.",
    {},
  );
  assertEquals(rows.length, 1);
  assertEquals(rows[0].field, "smoking");
});

Deno.test("missing fields that are already answered are removed", () => {
  assertEquals(
    missingFrom(["smoking", "budget", "made_up"], { smoking: "no" }),
    ["budget"],
  );
});

Deno.test("place line is blank when no office was saved", () => {
  const clean = sanitizeExplain(
    { explanation: "Budget fits.", place_line: "Your office is 10 min away." },
    "",
    { budget: "8000-15000" },
    null,
  );
  assertEquals(clean.place_line, "");
  assertEquals(clean.explanation, "Budget fits.");
});

Deno.test("an invented commute time is dropped", () => {
  const clean = sanitizeExplain(
    { place_line: "The drive is 12 min." },
    "",
    {},
    { office_label: "Koramangala", commute_label: "18 min (5.8 km)", nearby: [] },
  );
  assertEquals(clean.place_line, "");
});

Deno.test("rank hints cannot name a field that was not answered", () => {
  const clean = sanitizeProfile(
    { rank_hints: ["budget", "smoking"], summary: "Budget is saved." },
    { budget: "8000-15000" },
    "",
  );
  assertEquals(clean.rank_hints, ["budget"]);
});

Deno.test("the hash is stable", () => {
  assertEquals(fnv1a64("v1\nhello"), fnv1a64("v1\nhello"));
  assertEquals(fnv1a64("v1\nhello") === fnv1a64("v1\nother"), false);
});
