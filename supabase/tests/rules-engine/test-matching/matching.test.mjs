// Run: npm i @electric-sql/pglite@0.2 && node matching.test.mjs ../20261208100000_matching_single_source.sql
// A stand-in database with the same columns as staging, a fixed cast of
// people and homes, and the exact scores the migration must produce.
import { PGlite } from '@electric-sql/pglite';
import fs from 'fs';
import assert from 'assert/strict';

const db = new PGlite();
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
const file = (f) => harnessSql(fs.readFileSync(new URL(f, import.meta.url), 'utf8'));
await db.exec(file('./stub.sql'));
await db.exec(file('./seed.sql'));
const migration = fs.readFileSync(process.argv[2], 'utf8');
await db.exec(migration);
await db.exec(migration); // must be safe to run twice
const as = (uid) => db.exec(`set test.uid = '${uid}'`);
const q = async (sql) => (await db.query(sql)).rows;
const A = 'a0000000-0000-0000-0000-000000000001', B = 'b0000000-0000-0000-0000-000000000002';
const C = 'c0000000-0000-0000-0000-000000000003', D = 'd0000000-0000-0000-0000-000000000004';
const L1 = '10000000-0000-0000-0000-000000000001', L2 = '10000000-0000-0000-0000-000000000002', L3 = '10000000-0000-0000-0000-000000000003';
let n = 0; const ok = (name) => console.log(`ok ${++n} - ${name}`);

// 1. old tenant ranking split into a home row and a flatmate row
const mp = await q(`select side, ranked, must_have from public.match_preferences where user_id = '${A}' order by side`);
assert.deepEqual(mp.map((r) => r.side), ['flatmate', 'tenant']);
assert.deepEqual(mp[1].ranked, ['budget', 'location', 'commute', 'move_in']);
assert.deepEqual(mp[0].ranked.slice(0, 3), ['budget', 'location', 'cleanliness']);
ok('match_preferences split, order kept, "lifestyle" expanded');

// 2. dealbreaker switches became flatmate wants
const w = (await q(`select gender, food, smoking from public.role_tenant_flatmate_wants where user_id = '${A}'`))[0];
assert.deepEqual(w, { gender: 'women', food: 'veg_only', smoking: 'never' });
ok('flatmate wants backfilled from dealbreakers');

// 3. flat fit
await as(A);
const flat = Object.fromEntries((await q(`select * from public.flat_fit(array['${L1}','${L2}','${L3}']::uuid[])`)).map((r) => [r.listing_id, r]));
assert.equal(flat[L1].score, 100); assert.equal(flat[L1].band, 'great');
ok('Baner 1BHK in budget, near office -> 100 great');
assert.ok(flat[L2].score <= 49); assert.equal(flat[L2].misses_must, true);
ok('62k Hadapsar misses the budget must-have -> capped below 50');
assert.equal(flat[L3].score, 77); assert.equal(flat[L3].band, 'good');
const f3 = Object.fromEntries(flat[L3].factors.map((f) => [f.key, f]));
assert.equal(f3.budget.state, 'partial'); assert.equal(f3.commute.theirs, 34); assert.equal(f3.household.state, 'full');
ok('Aundh room slightly over budget, 34 min commute, women-only fits her -> 77 good');

// 4. flatmate fit is mutual and private
const mates = Object.fromEntries((await q(`select * from public.flatmate_fit(array['${B}','${C}','${D}']::uuid[])`)).map((r) => [r.user_id, r]));
assert.equal(mates[B].score, 95); assert.equal(mates[B].estimated, false);
assert.ok(mates[B].factors.find((f) => f.key === 'sleep').inferred);
ok('Priya -> 95, sleep inferred from Ananya\'s own habit');
assert.ok(mates[C].score <= 49); assert.equal(mates[C].misses_must, true);
ok('Rohan misses gender and no-smoking musts -> capped below 50');
assert.equal(mates[D], undefined);
ok('hidden profile is never scored');
await as(B);
const back = (await q(`select score, my_side, their_side from public.flatmate_fit(array['${A}']::uuid[])`))[0];
assert.equal(back.score, mates[B].score); assert.equal(back.my_side, mates[B].their_side);
ok('B sees the same % for A that A sees for B');

// 5. no session, no scores
await as('');
assert.equal((await q(`select count(*)::int c from public.flat_fit(array['${L1}']::uuid[])`))[0].c, 0);
assert.equal((await q(`select count(*)::int c from public.flatmate_fit(array['${B}']::uuid[])`))[0].c, 0);
ok('signed-out caller gets nothing');

// 6. blocking hides the pair both ways
await db.exec(`insert into public.blocks values ('${B}', '${A}')`);
await as(A);
assert.equal((await q(`select count(*)::int c from public.flatmate_fit(array['${B}']::uuid[])`))[0].c, 0);
ok('a blocked pair is never scored');
console.log(`\nall ${n} passed`);
