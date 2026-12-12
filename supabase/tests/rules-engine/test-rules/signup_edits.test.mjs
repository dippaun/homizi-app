// Run: npm i && node signup_edits.test.mjs
// The sign-up edits of 12 Dec 2026 (20261213180000_signup_edits_location_city.sql):
// the show_if the migration writes ("unless", nested "all", "any_of") is read
// by the real engine, and the plan shows or hides the flat questions as
// Deep specified.
import { PGlite } from '@electric-sql/pglite';
import fs from 'fs';
import assert from 'assert/strict';

const harnessSql = (text) => {
  if (!text.includes('homizi_schema_')) return text;
  const out = [];
  let drop = false;
  for (const line of text.split(/\r?\n/)) {
    if (/^\s*\\if\s+:homizi_schema_ready\b/.test(line)) { drop = true; continue; }
    if (drop) { if (/^\s*\\endif\b/.test(line)) drop = false; continue; }
    if (line.includes('homizi_schema_')) continue;
    if (/^\s*\\(if|endif|gset)\b/.test(line)) continue;
    out.push(line);
  }
  return out.join('\n');
};
const here = (f) => harnessSql(fs.readFileSync(new URL(f, import.meta.url), 'utf8'));
const db = new PGlite();
for (const f of ['./prelude.sql', './central_part1.sql', './central_seed.sql', './prelude2.sql',
                 '../../../migrations/20261208100000_matching_single_source.sql',
                 '../../../migrations/20261209100000_question_rules_and_learning.sql',
                 '../../../migrations/20261210100000_trim_unused_signup_questions.sql']) await db.exec(here(f));
const before = (await db.query(`select field_key, show_if from public.registration_fields`)).rows;

// The migration's first block (fields) is what this test exercises. The
// location function and the publish check need tables this harness does
// not carry, so only the do-block is run here; the database tests (S34)
// run the whole file.
const migration = fs.readFileSync(
  new URL('../../../migrations/20261213180000_signup_edits_location_city.sql', import.meta.url), 'utf8');
const block = migration.slice(migration.indexOf('do $$'), migration.indexOf('end $$;') + 'end $$;'.length);
assert.ok(block.startsWith('do $$') && block.endsWith('end $$;'), 'the field update block was found');
await db.exec(block);
// Applying it twice must not nest the rule.
await db.exec(block);

const q = async (sql, p = []) => (await db.query(sql, p)).rows;
const as = (uid) => db.exec(`set test.uid = '${uid ?? ''}'`);
const plan = async (role) => (await q('select public.get_registration_plan($1) p', [role]))[0].p;
const keys = (p) => p.steps.flatMap((s) => s.fields.map((f) => f.key));
const field = (p, k) => p.steps.flatMap((s) => s.fields).find((f) => f.key === k);
const save = async (role, key, value) =>
  (await q('select public.save_registration_answer($1, $2, $3::jsonb, false) p', [role, key, JSON.stringify(value)]))[0].p;
let n = 0; const ok = (s) => console.log(`ok ${++n} - ${s}`);

const FLAT_ALL = ['looking_for', 'preferred_localities', 'wanted_amenities', 'parking_pref', 'budget_max',
  'move_in_date', 'move_in_flexibility', 'household_type', 'pets', 'office', 'commute_mode',
  'commute_max_minutes', 'mate_age_min', 'mate_age_max'];
// This harness carries the first seed only; a later migration adds a few
// of these fields (for example parking_pref), and the database tests cover them.
const known = new Set((await db.query('select field_key from public.registration_fields')).rows.map((r) => r.field_key));
const FLAT = FLAT_ALL.filter((k) => known.has(k));
assert.ok(FLAT.length >= 10, 'most of the flat questions exist in this harness');
const U = 'b0000000-0000-0000-0000-0000000000b1';
await db.exec(`insert into public.users values ('${U}')`);
await as(U);
await q("select public.start_role_registration('tenant')");

// The rule is stored once per field, nested only once.
const rows = await q("select field_key, show_if::text s from public.registration_fields where field_key = any($1)", [FLAT]);
for (const r of rows) {
  assert.equal(r.s.split('"unless": {"all"').length - 1, 1, r.field_key + ' carries the hide rule exactly once');
}
ok('every flat question carries the hide rule once, even after the file is applied twice');

// 1. Nothing answered yet: every flat question is asked, as before.
let p = await plan('tenant');
for (const k of ['preferred_localities', 'budget_max', 'move_in_date', 'household_type', 'pets']) {
  assert.ok(keys(p).includes(k), k + ' is asked before looking_for is answered');
}
ok('looking_for unanswered: the flat questions are all still asked');

// 2. City, minimum rent and the agreement are no longer asked; WhatsApp is.
for (const k of ['current_city', 'search_city', 'budget_min', 'agreement_permits_sharing']) {
  assert.ok(!keys(p).includes(k), k + ' is not asked');
}
assert.ok(keys(p).includes('whatsapp_opt_in'));
assert.equal(field(p, 'whatsapp_opt_in').required, false);
assert.equal(field(p, 'budget_max').label, 'Rent up to (₹)');
ok('no city, minimum rent or agreement question; optional WhatsApp; "Rent up to (₹)"');
for (const role of ['owner', 'pg_owner', 'broker']) {
  await q('select public.start_role_registration($1)', [role]);
  const rp = await plan(role);
  assert.ok(keys(rp).includes('whatsapp_opt_in'), role + ' is asked about WhatsApp');
  assert.ok(!keys(rp).includes('current_city'), role + ' is not asked for a city');
}
ok('owner, PG owner and broker: WhatsApp asked, no city question');

// 3. A home search keeps every flat question.
p = await save('tenant', 'looking_for', ['entire_home']);
for (const k of ['preferred_localities', 'budget_max', 'move_in_date', 'pets']) assert.ok(keys(p).includes(k));
ok('looking for a whole home keeps the flat questions');
for (const homes of [['private_room'], ['shared_room'], ['pg'], ['flatmate', 'entire_home'], ['flatmate', 'pg'], ['flatmate', 'shared_room']]) {
  p = await save('tenant', 'looking_for', homes);
  for (const k of ['looking_for', 'preferred_localities', 'budget_max', 'pets']) {
    assert.ok(keys(p).includes(k), k + ' stays for ' + homes);
  }
}
ok('any home type, alone or with a flatmate, keeps the flat questions');

// 4. Flatmate only hides them all, and keeps the flatmate questions.
p = await save('tenant', 'looking_for', ['flatmate']);
for (const k of FLAT) assert.ok(!keys(p).includes(k), k + ' is hidden for a flatmate-only seeker');
for (const k of ['mate_gender', 'food', 'smoking', 'has_place_to_share', 'whatsapp_opt_in']) {
  assert.ok(keys(p).includes(k), k + ' stays for a flatmate-only seeker');
}
ok('flatmate only: every flat question is hidden, flatmate and lifestyle questions stay');
await assert.rejects(() => save('tenant', 'budget_max', 20000), /does not apply/);
ok('a hidden flat question cannot be answered');

// 5. Back to unanswered: everything returns.
await q("update public.role_tenant set looking_for = '{}' where user_id = $1", [U]);
p = await plan('tenant');
for (const k of ['looking_for', 'preferred_localities', 'budget_max', 'pets']) assert.ok(keys(p).includes(k), k);
ok('emptying the answer brings the flat questions back');

console.log('\nall ' + n + ' passed');
