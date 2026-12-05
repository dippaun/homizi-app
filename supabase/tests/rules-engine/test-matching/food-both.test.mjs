// Run from this folder:
//   node food-both.test.mjs ../../../../supabase/migrations/20261208100000_matching_single_source.sql ../../../../docs/not_applied_food_both_engine.sql
// Food "Both" = the person eats veg and non-veg. Not applied to staging.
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
await db.exec(fs.readFileSync(process.argv[2], 'utf8'));
await db.exec(fs.readFileSync(process.argv[3], 'utf8'));
await db.exec(fs.readFileSync(process.argv[3], 'utf8')); // safe twice

const as = (uid) => db.exec(`set test.uid = '${uid}'`);
const q = async (sql) => (await db.query(sql)).rows;
const A = 'a0000000-0000-0000-0000-000000000001';
const B = 'b0000000-0000-0000-0000-000000000002';
const C = 'c0000000-0000-0000-0000-000000000003';
let n = 0;
const ok = (name) => console.log(`ok ${++n} - ${name}`);

const foodOf = async (peer) => {
  const row = (await q(`select factors from public.flatmate_fit(array['${peer}']::uuid[])`))[0];
  return row.factors.find((f) => f.key === 'food');
};

await db.exec(`update public.role_tenant_lifestyle set food = 'both' where user_id = '${B}'`);
ok('lifestyle food accepts both');

// Viewer A: veg, and the dealbreaker backfill made A's want veg_only.
await as(A);
let food = await foodOf(B);
assert.equal(food.mine, 'veg_only');
assert.equal(food.theirs, 'both');
assert.equal(food.state, 'miss');
assert.equal(Number(food.credit), 0);
ok('veg_only want vs peer both -> miss (both includes non-veg)');

// Explicit any, and food not ranked, so veg is not inferred to eggetarian_ok.
await db.exec(`update public.role_tenant_flatmate_wants set food = 'any' where user_id = '${A}'`);
await db.exec(`update public.match_preferences set ranked = array_remove(ranked, 'food') where user_id = '${A}' and side = 'flatmate'`);
food = await foodOf(B);
assert.equal(food.mine, 'any');
assert.equal(food.theirs, 'both');
assert.equal(food.state, 'full');
assert.equal(Number(food.credit), 1);
ok('want any vs peer both -> full');

// Peer veg, want any, neither side both: still a gap.
await db.exec(`update public.role_tenant_lifestyle set food = 'veg' where user_id = '${B}'`);
food = await foodOf(B);
assert.equal(food.state, 'gap');
ok('want any vs peer veg, neither both -> gap unchanged');

// Viewer both, peer non-veg, want any.
await db.exec(`update public.role_tenant_lifestyle set food = 'both' where user_id = '${A}'`);
await db.exec(`update public.role_tenant_lifestyle set food = 'non_veg' where user_id = '${C}'`);
food = await foodOf(C);
assert.equal(food.mine, 'any');
assert.equal(food.theirs, 'non_veg');
assert.equal(food.state, 'full');
ok('viewer both, want any, peer non-veg -> full');

// eggetarian_ok vs both
await db.exec(`update public.role_tenant_flatmate_wants set food = 'eggetarian_ok' where user_id = '${A}'`);
await db.exec(`update public.role_tenant_lifestyle set food = 'both' where user_id = '${B}'`);
food = await foodOf(B);
assert.equal(food.state, 'miss');
assert.equal(Number(food.credit), 0);
ok('eggetarian_ok want vs peer both -> miss');

console.log(`\nall ${n} passed`);
