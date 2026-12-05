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
for (const f of ['prelude.sql', 'central_part1.sql', 'central_seed.sql', 'prelude2.sql',
                  '../../../migrations/' + '20261208100000_matching_single_source.sql',
                  '../../../migrations/' + '20261209100000_question_rules_and_learning.sql',
                  '../../../migrations/' + '20261210100000_trim_unused_signup_questions.sql']) await db.exec(here(f));
const q = async (sql, p = []) => (await db.query(sql, p)).rows;
const as = (uid) => db.exec(`set test.uid = '${uid ?? ''}'`);
const plan = async (role) => (await q(`select public.get_registration_plan($1) p`, [role]))[0].p;
const keys = (p) => p.steps.flatMap((s) => s.fields.map((f) => f.key));
const field = (p, k) => p.steps.flatMap((s) => s.fields).find((f) => f.key === k);
const save = async (role, key, value) =>
  (await q(`select public.save_registration_answer($1, $2, $3::jsonb, false) p`, [role, key, JSON.stringify(value)]))[0].p;
let n=0; const ok=(s)=>console.log(`ok ${++n} - ${s}`);
const T = 'a0000000-0000-0000-0000-000000000001', H='90000000-0000-0000-0000-000000000009';
await db.exec(`insert into public.users values ('${T}'),('${H}')`);
await as(T); await q(`select public.start_role_registration('tenant')`);
let p = await plan('tenant');
assert.ok(keys(p).includes('food'), 'food asked before looking_for');
assert.ok(keys(p).includes('office'), 'office asked without occupation');
assert.ok(!keys(p).includes('commute_mode'), 'commute mode waits for office');
ok('tenant: Food and Office are asked from the start; commute mode/minutes wait for an office');
await save('tenant','looking_for',['entire_home']);
p = await plan('tenant');
assert.ok(keys(p).includes('food'));
ok('tenant looking only for a whole home is still asked Food (flat_fit food factor)');
// office saved
await q(`insert into public.account_offices (user_id, area, latitude, longitude, is_primary) values ($1,'SG Highway',23.03,72.5,true)`, [T]);
p = await plan('tenant');
assert.ok(keys(p).includes('commute_mode') && keys(p).includes('commute_max_minutes'));
ok('office saved: travel mode and longest trip appear in the plan');
p = await save('tenant','commute_mode','car');
p = await save('tenant','commute_max_minutes','45');
const off = (await q(`select transport_mode, max_commute_minutes from public.account_offices where user_id=$1 and is_primary`, [T]))[0];
assert.equal(off.transport_mode, 'car'); assert.equal(Number(off.max_commute_minutes), 45);
assert.equal(field(p,'commute_max_minutes').value, 45);
ok(`commute answers saved on the primary office: ${off.transport_mode}, ${off.max_commute_minutes} min`);
await assert.rejects(() => save('tenant','commute_max_minutes','20'), /not an option/);
await assert.rejects(() => save('tenant','office','x'), /own screen/);
ok('bad minute choice refused; office itself still saved on its own screen');
// budget min
await q(`update public.role_tenant set budget_min_inr=10000, budget_max_inr=20000 where user_id=$1`, [T]);
const L1='20000000-0000-0000-0000-000000000001', L2='20000000-0000-0000-0000-000000000002', L3='20000000-0000-0000-0000-000000000003';
await q(`insert into public.properties (id, host_user_id, title, locality, city, property_type, furnishing, rent_inr) values
 ($1,$4,'A','A','Pune','apartment','furnished',8000),($2,$4,'B','A','Pune','apartment','furnished',15000),($3,$4,'C','A','Pune','apartment','furnished',21000)`, [L1,L2,L3,H]);
const fit = await q(`select listing_id, score, factors from public.flat_fit($1::uuid[])`, [[L1,L2,L3]]);
const b = Object.fromEntries(fit.map(r => [r.listing_id, Number(r.factors.find(f=>f.key==='budget').credit)]));
assert.equal(b[L1], 0.5); assert.equal(b[L2], 1); assert.equal(b[L3], 0.5);
ok('homes budget: below min 0.5, inside range 1, 5% over max 0.5');
// owner submit without business questions
await as(H); await q(`select public.start_role_registration('owner')`);
const docs = (await plan('owner')).documents;
console.log('owner documents:', JSON.stringify(docs.map(d=>[d.type,d.required,d.any_of_group])));
const steps = (await plan('owner')).steps.map(s=>s.step);
console.log('owner steps:', steps.join(', '));
console.log('tenant steps:', (await (async()=>{await as(T); return plan('tenant')})()).steps.map(s=>s.step).join(', '));

// submit: dropped required questions no longer block; kept ones still do.
await as(T);
const sub = (await q(`select public.submit_role_registration('tenant') r`))[0].r;
console.log('tenant submit missing:', JSON.stringify(sub.missing ?? sub));
const tk = keys(await plan('tenant'));
for (const k of ['stay_duration','occupation_type','email','first_name','surname']) assert.ok(!tk.includes(k), k);
ok('tenant plan no longer asks stay duration, occupation, email, first name, surname');
