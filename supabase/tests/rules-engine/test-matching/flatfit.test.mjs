// Run from this folder:
//   node flatfit.test.mjs ../../../migrations/20261208100000_matching_single_source.sql ../../../migrations/20261223140000_match_accuracy_flatfit.sql
// Flatmate fit accuracy (docs/matching_flatfit.md): exact, hand-computed
// percentages. The same fixtures are checked in supabase/tests/S71_flatfit.sql.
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
// Columns the later migrations add on staging.
await db.exec(`alter table public.account_identity add column if not exists current_city text;
create table if not exists public.roommate_profiles (user_id uuid primary key, discoverable boolean not null default false,
  open_to_flatmates boolean not null default false, city text not null default '', localities text[] not null default '{}',
  budget_min_inr int, budget_max_inr int, move_in_date date, gender text, gender_preference text, food text[], smoking text[],
  pets text[], sleep text[], cleanliness smallint, social text[], wfh text, cooking text[], guests text[],
  languages text[] not null default '{}', age smallint);`);
const fix = fs.readFileSync(process.argv[3], 'utf8');
await db.exec(fix);
await db.exec(fix); // safe twice

const as = (uid) => db.exec(`set test.uid = '${uid}'`);
const q = async (sql) => (await db.query(sql)).rows;
let n = 0;
const ok = (name) => console.log(`ok ${++n} - ${name}`);

const id = (k) => `f7000000-0000-0000-0000-0000000000${k}`;
const P = id('01');

// P: the viewer. Q: her good match. Others are Q with one change.
await db.exec(`
insert into public.users values ('${P}');
insert into public.role_tenant (user_id, search_city, preferred_localities, budget_min_inr, budget_max_inr, move_in_date, pets, discoverable_as_flatmate, open_to_flatmates)
values ('${P}', 'Pune', '{Baner}', 10000, 15000, private.today_ist() + 10, 'none', true, true);
insert into public.role_tenant_lifestyle (user_id, food, smoking, drinking, sleep_schedule, cleanliness, guests, work_from_home, cooking, noise_level)
values ('${P}', 'veg', 'no', 'no', 'early_riser', 4, 'rarely', 'never', 'cook_myself', 'quiet');
insert into public.account_identity (user_id, gender, date_of_birth, languages) values ('${P}', 'woman', '1998-01-01', '{en,hi}');
insert into public.role_tenant_flatmate_wants (user_id, gender, food, smoking, sleep, noise)
values ('${P}', 'women', 'veg_only', 'never', 'early_riser', 'quiet')
on conflict (user_id) do update set gender = excluded.gender, food = excluded.food,
  smoking = excluded.smoking, sleep = excluded.sleep, noise = excluded.noise;
insert into public.match_preferences (user_id, side, ranked, must_have)
values ('${P}', 'flatmate', '{food,smoking,sleep,noise,budget}', '{smoking}');
`);

const mate = async (k, o = {}) => {
  const v = {
    city: "'Pune, Maharashtra'", areas: "'{baner,Aundh}'", bmin: 12000, bmax: 18000,
    move: 'private.today_ist() + 20', smoking: "'no'", languages: "'{hi,mr}'",
    lifestyle: true, gender: "'woman'", ...o,
  };
  await db.exec(`
insert into public.users values ('${id(k)}');
insert into public.role_tenant (user_id, search_city, preferred_localities, budget_min_inr, budget_max_inr, move_in_date, pets, discoverable_as_flatmate, open_to_flatmates)
values ('${id(k)}', ${v.city}, ${v.areas}, ${v.bmin}, ${v.bmax}, ${v.move}, ${v.lifestyle ? "'none'" : 'null'}, true, true);
${v.lifestyle ? `insert into public.role_tenant_lifestyle (user_id, food, smoking, drinking, sleep_schedule, cleanliness, guests, work_from_home, cooking, noise_level)
values ('${id(k)}', 'veg', ${v.smoking}, 'occasional', 'flexible', 3, 'occasionally', 'hybrid', 'shared', 'balanced');` : ''}
insert into public.account_identity (user_id, gender, date_of_birth, languages) values ('${id(k)}', ${v.gender}, '1997-06-01', ${v.languages});
`);
  return id(k);
};

const Q = await mate('02');
const R = await mate('03', { areas: "'{}'", bmin: 'null', bmax: 'null', move: 'null', lifestyle: false, gender: 'null', languages: "'{hi}'" });
const S = await mate('04', { smoking: "'yes'" });
const T = await mate('05', { city: "'Mumbai'" });
const U = await mate('06', { bmin: 15000, bmax: 15000 });
const V = await mate('07', { bmin: 17000, bmax: 20000 });
const W = await mate('08', { bmin: 18000, bmax: 20000 });
const X = await mate('09', { move: 'private.today_ist() - 60' });

await as(P);
const fit = Object.fromEntries((await q(`select * from public.flatmate_fit(array['${Q}','${R}','${S}','${T}','${U}','${V}','${W}','${X}']::uuid[])`)).map((r) => [r.user_id, r]));

// P->Q: (10+3+3+3+26+22+18*0.6+14*0.5+3)/102 = 87.8/102 -> 86
// Q->P: (26+22+18+10+6+4+4+4*0.5+3)/97 = 95/97 -> 98 (Q's wants inferred from her habits)
// shown: round(sqrt(86*98)) = 92
assert.equal(fit[Q].my_side, 86); assert.equal(fit[Q].their_side, 98);
assert.equal(fit[Q].score, 92); assert.equal(fit[Q].band, 'great'); assert.equal(fit[Q].estimated, false);
ok('all must-haves met -> 86 and 98 -> 92 great');
const fq = Object.fromEntries(fit[Q].factors.map((f) => [f.key, f]));
assert.equal(fq.noise.state, 'partial'); assert.equal(Number(fq.noise.credit), 0.5);
assert.equal(fq.location.state, 'full');
assert.equal(fq.sleep.state, 'partial');
assert.equal(fq.drinking.state, 'gap');
ok('noise is scored; "Pune" and "Pune, Maharashtra" are one city; areas match case-insensitively');

await as(Q);
const back = (await q(`select * from public.flatmate_fit(array['${P}']::uuid[])`))[0];
assert.equal(back.score, 92); assert.equal(back.my_side, 98); assert.equal(back.their_side, 86);
ok('symmetric: Q sees 92 for P, sides swapped');
await as(P);

assert.equal(fit[R].score, null); assert.equal(fit[R].band, 'unknown'); assert.equal(fit[R].estimated, true);
ok('one shared answer is "not enough answers" (no %), never 0% or 100%');

// P->S: (87.8-22)/102 = 64.5 -> 65, misses smoking must -> 49; S->P 89/91 -> 98
assert.equal(fit[S].my_side, 49); assert.equal(fit[S].their_side, 98);
assert.equal(fit[S].score, 49); assert.equal(fit[S].misses_must, true); assert.equal(fit[S].band, 'misses_must');
ok('one must-have missed -> capped at 49');

assert.equal(fit[T].score, 0); assert.equal(fit[T].band, 'low'); assert.equal(fit[T].misses_must, false);
ok('another city -> 0%');

assert.equal(fit[U].score, 92);
ok('budget edge: 15k-15k touches 10k-15k -> full overlap');
// V: gap 2000 within 15% both ways: P->V 82.8/102 -> 81, V->P 82/97 -> 85, sqrt(81*85) -> 83
assert.equal(fit[V].my_side, 81); assert.equal(fit[V].their_side, 85); assert.equal(fit[V].score, 83);
ok('budget near miss (2k gap) -> half credit -> 83');
// W: gap 3000 > 15% of 15k (0 for P), <= 15% of 20k (half for W): 76 and 85 -> 80
assert.equal(fit[W].my_side, 76); assert.equal(fit[W].their_side, 85); assert.equal(fit[W].score, 80);
ok('budget gap past 15% -> no credit on that side -> 80');

assert.equal(fit[X].score, 92);
const fx = Object.fromEntries(fit[X].factors.map((f) => [f.key, f]));
assert.equal(fx.move_in.state, 'full');
ok('a move-in date already passed counts as today');

// "Same as you": the habits the score reads, each naming its factor.
const cmp = (await q(`select public.flatmate_habit_compare('${Q}') c`))[0].c;
assert.deepEqual(cmp.food, { same: true, mine: 'veg', factor: 'food' });
assert.deepEqual(cmp.noise, { same: false, mine: 'quiet', factor: 'noise' });
assert.deepEqual(cmp.wfh, { same: false, mine: 'never', factor: 'work_style' });
assert.deepEqual(cmp.pets, { same: true, mine: 'no_pets', factor: 'pets' });
assert.equal(cmp.social, undefined);
const keys = Object.values(cmp).map((v) => v.factor);
const scored = new Set(fit[Q].factors.map((f) => f.key));
for (const k of keys) assert.ok(scored.has(k), `${k} is a score factor`);
ok('habit compare keys are exactly score factors');

// Minimum data: 3 known factors across the pair always gives a score.
const Y = id('10');
await db.exec(`insert into public.users values ('${Y}');
insert into public.role_tenant (user_id, search_city, preferred_localities, budget_min_inr, budget_max_inr, move_in_date, discoverable_as_flatmate)
values ('${Y}', 'Pune', '{Baner}', 12000, 15000, private.today_ist() + 10, true);`);
// An older flatmate with only a roommate_profiles row (shown in the list).
const Z = id('11');
await db.exec(`insert into public.users values ('${Z}');
insert into public.roommate_profiles (user_id, discoverable, open_to_flatmates, city, localities, budget_min_inr, budget_max_inr, move_in_date, gender, food, smoking, sleep, languages)
values ('${Z}', true, true, 'Pune', '{Baner}', 12000, 16000, private.today_ist() + 20, 'woman', '{veg}', '{never}', '{night}', '{hi}');`);
const sparse = Object.fromEntries((await q(`select * from public.flatmate_fit(array['${Y}','${Z}']::uuid[])`)).map((r) => [r.user_id, r]));
// Y: budget, areas and move-in only, both ways -> 100, marked estimated
assert.equal(sparse[Y].score, 100); assert.equal(sparse[Y].estimated, true); assert.equal(sparse[Y].band, 'great');
ok('only budget, areas and move-in answered -> still a score (~100%)');
// P->Z: (10+3+3+3+26+22+0+3)/88 = 70/88 -> 80; Z->P: (26+22+18+10+6+0+3)/89 = 85/89 -> 96; sqrt(80*96) -> 88
assert.equal(sparse[Z].my_side, 80); assert.equal(sparse[Z].their_side, 96); assert.equal(sparse[Z].score, 88);
ok('a roommate_profiles-only flatmate is scored from those answers -> 88');

// "Same as me" with no own gender is unknown, not a must-have miss.
await db.exec(`update public.role_tenant_flatmate_wants set gender = 'same' where user_id = '${P}';
update public.account_identity set gender = null where user_id = '${P}';`);
const same = (await q(`select * from public.flatmate_fit(array['${Q}']::uuid[])`))[0];
assert.equal(same.misses_must, false);
assert.equal(same.factors.find((f) => f.key === 'flatmate_gender').state, 'gap');
ok('"Same as me" without my own gender is left out, not a miss');

console.log(`\nall ${n} passed`);
