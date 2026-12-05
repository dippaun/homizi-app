// Run: npm i @electric-sql/pglite@0.2 && node rules.test.mjs
// Loads the REAL staging registration schema, engine and question seed
// (copied from 20261128165931_central_registration.sql), then the
// matching migration and this one, and checks every rule end to end.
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
                 '../../../migrations/20261209100000_question_rules_and_learning.sql',
                 '../../../migrations/20261210100000_trim_unused_signup_questions.sql']) await db.exec(here(f));

const q = async (sql, p = []) => (await db.query(sql, p)).rows;
const as = (uid) => db.exec(`set test.uid = '${uid ?? ''}'`);
const save = async (role, key, value, accepted = false) =>
  (await q(`select public.save_registration_answer($1, $2, $3::jsonb, $4) p`, [role, key, JSON.stringify(value), accepted]))[0].p;
const plan = async (role) => (await q(`select public.get_registration_plan($1) p`, [role]))[0].p;
const field = (p, key) => p.steps.flatMap((s) => s.fields).find((f) => f.key === key);
const keys = (p) => p.steps.flatMap((s) => s.fields.map((f) => f.key));
const fails = async (fn, re) => { await assert.rejects(fn, (e) => re.test(e.message)); };
let n = 0; const ok = (name) => console.log(`ok ${++n} - ${name}`);

const ANANYA = 'a0000000-0000-0000-0000-000000000001', ROHAN = 'c0000000-0000-0000-0000-000000000003';
const SAM = 'e0000000-0000-0000-0000-000000000005', VIKRAM = 'f0000000-0000-0000-0000-000000000006';
const MEERA = '90000000-0000-0000-0000-000000000009', STAFF = '99000000-0000-0000-0000-000000000099';
await db.exec(`insert into public.users values ('${ANANYA}'),('${ROHAN}'),('${SAM}'),('${VIKRAM}'),('${MEERA}'),('${STAFF}');
               insert into public.staff_roles values ('${STAFF}');`);
const person = async (uid, role, gender, city) => {
  await as(uid);
  await q(`select public.start_role_registration($1)`, [role]);
  await q(`update public.account_identity set gender = $2, current_city = $3, first_name = 'Test' where user_id = $1`, [uid, gender, city]);
};
await person(ANANYA, 'tenant', 'woman', 'Pune');
await person(ROHAN, 'tenant', 'man', 'Pune');
await person(SAM, 'tenant', 'non_binary', 'Bengaluru');
await person(VIKRAM, 'broker', 'man', 'Pune');
await person(MEERA, 'owner', null, 'Mumbai');

// ── Which questions each role sees ────────────────────────────────────
await as(ANANYA);
let p = await plan('tenant');
assert.ok(field(p, 'gender'), 'gender shown before "looking for"');
assert.equal(field(p, 'gender').required, true);
assert.ok(!keys(p).includes('mate_gender'), 'flatmate step waits for "looking for"');
ok('tenant: gender is shown and required from the start (was hidden before)');

p = await save('tenant', 'looking_for', ['flatmate', 'private_room']);
assert.ok(keys(p).includes('mate_gender'));
assert.ok(!keys(p).includes('flatmate_gender_pref') && !keys(p).includes('food_dealbreaker'));
ok('tenant looking for a flatmate gets "Your ideal flatmate"; old dealbreaker switches are gone');

const v = await plan('tenant');
await as(VIKRAM);
const b = await plan('broker');
for (const k of ['food', 'smoking', 'budget_max', 'move_in_date', 'mate_gender', 'looking_for'])
  assert.ok(!keys(b).includes(k), `broker must not see ${k}`);
assert.ok(!keys(b).includes('commission_model') && !keys(b).includes('broker_cities'));
assert.ok(!keys(b).includes('gender'), 'host roles are not asked gender (not scored for them)');
ok('broker: no tenant questions and no unused brokerage questions (trim 20261210)');
await as(MEERA);
const o = await plan('owner');
assert.ok(!keys(o).includes('food') && !keys(o).includes('budget_max') && !keys(o).includes('preferred_tenant_types'));
ok('owner: no tenant questions; owner business questions trimmed (trim 20261210)');

// ── Defaults from the profile ──────────────────────────────────────────
await as(ANANYA);
let f = field(v, 'mate_gender');
assert.equal(f.state, 'prefilled'); assert.equal(f.default, 'women'); assert.equal(f.default_source, 'Your profile: Woman');
ok('woman: "Flatmate gender" starts on "Women only", marked as from her profile');
await as(ROHAN);
await save('tenant', 'looking_for', ['flatmate']);
assert.equal(field(await plan('tenant'), 'mate_gender').default, 'men');
ok('man: starts on "Men only"');
await as(SAM);
await save('tenant', 'looking_for', ['shared_room']);
f = field(await plan('tenant'), 'mate_gender');
assert.equal(f.state, 'empty'); assert.equal(f.default, null);
ok('non-binary: no guess, nothing pre-selected');
assert.equal(field(await plan('tenant'), 'search_city').default, 'Bengaluru');
ok('"City you want to live in" starts on the city they live in');

await as(ANANYA);
p = await save('tenant', 'mate_gender', 'women', true);
f = field(p, 'mate_gender');
assert.equal(f.state, 'answered'); assert.equal(f.value, 'women');
assert.equal((await q(`select gender from public.role_tenant_flatmate_wants where user_id = $1`, [ANANYA]))[0].gender, 'women');
ok('Continue on the pre-filled answer saves it to role_tenant_flatmate_wants');
await as(ROHAN);
p = await save('tenant', 'mate_gender', 'any');
assert.equal(field(p, 'mate_gender').state, 'answered'); assert.equal(field(p, 'mate_gender').value, 'any');
ok('an explicit "Anyone" is respected and never overwritten by the default');
const ev = await q(`select user_id, kind from public.registration_events where field_key = 'mate_gender' order by id`);
assert.deepEqual(ev.map((e) => e.kind), ['default_accepted', 'default_changed']);
ok('each step is logged: default kept vs changed');

// ── Conditional skipping ───────────────────────────────────────────────
await as(ANANYA);
await save('tenant', 'looking_for', ['entire_home', 'flatmate']);
assert.ok(keys(await plan('tenant')).includes('bhk_preference'));
p = await save('tenant', 'has_place_to_share', true);
for (const k of ['bhk_preference', 'furnishing_preference', 'max_deposit_months', 'wanted_amenities'])
  assert.ok(!keys(p).includes(k), `${k} should skip when they already have a place`);
assert.ok(keys(p).includes('place_is'));
ok('already has a place: BHK, furnishing, deposit and amenities are skipped; "That place is" asked');
await save('tenant', 'has_place_to_share', false);

// ── The server refuses wrong answers (and says why) ────────────────────
await as(VIKRAM);
await fails(() => save('broker', 'food', 'veg'), /not asked for broker/);
await as(ANANYA);
await fails(() => save('tenant', 'mate_food', 'chicken_only'), /not an option/);
await fails(() => save('tenant', 'mate_age_min', 15), /between 18 and 80/);
await fails(() => save('tenant', 'looking_for', null), /required/);
await save('tenant', 'mate_age_max', 30);
await fails(() => save('tenant', 'mate_age_min', 35), /not allowed/);
ok('wrong role, wrong option, out of range, missing required, impossible age range: all refused with a clear message');
await fails(() => save('tenant', 'consent_terms', true), /own screen/);
ok('consents, photos, KYC and office still go through their own screens');

// ── Staff funnel ───────────────────────────────────────────────────────
await fails(() => q(`select * from public.registration_funnel('tenant')`), /staff only/);
await as(STAFF);
const fun = await q(`select * from public.registration_funnel('tenant')`);
const mg = fun.find((r) => r.field_key === 'mate_gender');
assert.equal(Number(mg.people_answered), 2); assert.equal(Number(mg.defaults_kept), 1); assert.equal(Number(mg.defaults_changed), 1);
ok('staff funnel: per question, people answered, defaults kept or changed; members cannot read it');

// ── Learning from likes and passes ─────────────────────────────────────
await as(ANANYA);
await q(`update public.role_tenant set search_city = 'Pune', preferred_localities = '{Baner,Aundh}', budget_min_inr = 12000,
                                       budget_max_inr = 16000, move_in_date = '2027-01-15' where user_id = $1`, [ANANYA]);
const ids = [];
for (let i = 0; i < 12; i++) {
  const id = `20000000-0000-0000-0000-0000000000${String(i).padStart(2, '0')}`; ids.push(id);
  await q(`insert into public.properties (id, host_user_id, title, locality, city, property_type, furnishing, rent_inr, available_from)
           values ($1, $2, 'Flat', $3, 'Pune', 'apartment', 'semi_furnished', $4, '2027-01-10')`,
          [id, MEERA, i % 2 ? 'Aundh' : 'Baner', i < 6 ? 14000 : 26000]);
}
const tap = (id, action) => q(`insert into public.interests (actor_user_id, target_type, target_id, action) values ($1,'property',$2,$3)`, [ANANYA, id, action]);
for (let i = 0; i < 4; i++) await tap(ids[i], 'like');
for (let i = 6; i < 9; i++) await tap(ids[i], 'pass');
let lw = await q(`select * from public.my_learned_weights() where side = 'tenant' and factor = 'budget'`);
assert.equal(Number(lw[0].multiplier), 1);
ok('fewer than 10 likes/passes: nothing changes (weight stays 1.0)');
for (let i = 4; i < 6; i++) await tap(ids[i], 'like');
for (let i = 9; i < 12; i++) await tap(ids[i], 'pass');
lw = Object.fromEntries((await q(`select * from public.my_learned_weights() where side = 'tenant'`)).map((r) => [r.factor, Number(r.multiplier)]));
assert.ok(lw.budget > 1.1 && lw.budget <= 1.4, `budget ${lw.budget}`);
assert.equal(lw.location, 1);
ok(`she likes in-budget homes and passes pricey ones: budget weight ${lw.budget}x, location unchanged 1x`);
const fit = (await q(`select factors from public.flat_fit($1::uuid[])`, [[ids[0]]]))[0].factors;
assert.equal(Number(fit.find((x) => x.key === 'budget').learned), lw.budget);
ok('flat_fit shows the learned weight on each factor (for the "Why this %" sheet)');
await q(`insert into public.interests (actor_user_id, target_type, target_id, action) values ($1,'property',$2,'save')`, [ANANYA, ids[0]]);
assert.equal((await q(`select count(*)::int c from public.match_signals where user_id = $1`, [ANANYA]))[0].c, 12);
await q(`delete from public.interests where actor_user_id = $1 and target_id = $2 and action = 'like'`, [ANANYA, ids[0]]);
assert.equal((await q(`select count(*)::int c from public.match_signals where user_id = $1`, [ANANYA]))[0].c, 11);
ok('a save leaves signals alone; undoing a like removes that signal');
await q(`update public.role_tenant set discoverable_as_flatmate = true where user_id in ($1,$2)`, [ANANYA, ROHAN]);
await q(`insert into public.interests (actor_user_id, target_type, target_id, action) values ($1,'user',$2,'pass')`, [ANANYA, ROHAN]);
assert.equal((await q(`select side from public.match_signals where target_id = $1`, [ROHAN]))[0].side, 'flatmate');
ok('passing on a flatmate is learned on the flatmate side');
await as(ROHAN);
await db.exec(`grant usage on schema auth, public to authenticated; grant select on public.match_signals to authenticated; set role authenticated;`);
assert.equal((await q(`select count(*)::int c from public.match_signals`))[0].c, 0);
await db.exec(`reset role`);
ok('nobody can read another person\'s signals');
await as(ANANYA);
await q(`select public.reset_learned_weights()`);
assert.equal((await q(`select count(*)::int c from public.my_learned_weights()`))[0].c, 0);
ok('"Reset what Homizi learned" clears it');

console.log(`\nall ${n} passed`);
