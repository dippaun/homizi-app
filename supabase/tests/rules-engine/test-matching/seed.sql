-- On a migrated database this harness is already applied.
-- psql (supabase test db) records one pass and skips the body.
-- The pglite runner strips these lines.
select case when to_regclass('auth.users') is not null then 1 else 0 end as homizi_schema_ready \gset
\if :homizi_schema_ready
begin;
select plan(1);
select pass('rules fixture skipped; the app schema is already installed');
select * from finish();
rollback;
\endif
select case when to_regclass('auth.users') is null then 1 else 0 end as homizi_schema_missing \gset
\if :homizi_schema_missing
-- people
insert into public.users values ('a0000000-0000-0000-0000-000000000001'),('b0000000-0000-0000-0000-000000000002'),('c0000000-0000-0000-0000-000000000003'),('d0000000-0000-0000-0000-000000000004');
-- A: Ananya, tenant, Pune, Baner/Aundh, 12-16k, 15 Jan, 1bhk, semi/furnished, veg, early, rarely guests, office, tidy 4
insert into public.role_tenant values ('a0000000-0000-0000-0000-000000000001','{entire_home,flatmate}','Pune','{Baner,Aundh}','{1bhk}','{semi_furnished,furnished}',12000,16000,'2027-01-15','within_15_days','single','none',true,true);
insert into public.role_tenant_lifestyle (user_id,food,smoking,drinking,sleep_schedule,cleanliness,guests,work_from_home,cooking,flatmate_gender_pref,food_dealbreaker,smoking_dealbreaker)
  values ('a0000000-0000-0000-0000-000000000001','veg','no','no','early_riser',4,'rarely','never','cook_myself','women',true,true);
insert into public.account_identity values ('a0000000-0000-0000-0000-000000000001','woman','1998-08-14','{en,hi,mr}');
insert into public.account_offices (user_id,area,place_id,latitude,longitude,transport_mode,max_commute_minutes,is_primary)
  values ('a0000000-0000-0000-0000-000000000001','Hinjewadi Phase 1','ChIJ123',18.5913,73.7389,'two_wheeler',30,true);
insert into public.match_preferences values ('a0000000-0000-0000-0000-000000000001','tenant','{budget,location,commute,lifestyle,smoking,move_in}','{budget,smoking}','{}');
-- B: Priya, great flatmate for A: woman 27, veg, no smoke, early, rarely, office, tidy 5, Baner, 12-15k, 1 Feb
insert into public.role_tenant values ('b0000000-0000-0000-0000-000000000002','{flatmate}','Pune','{Baner}','{}','{}',12000,15000,'2027-02-01','flexible','single','none',true,true);
insert into public.role_tenant_lifestyle (user_id,food,smoking,drinking,sleep_schedule,cleanliness,guests,work_from_home,cooking,flatmate_gender_pref)
  values ('b0000000-0000-0000-0000-000000000002','veg','no','occasional','early_riser',5,'rarely','never','shared','women');
insert into public.account_identity values ('b0000000-0000-0000-0000-000000000002','woman','1999-05-01','{en,mr}');
-- C: Rohan, poor fit: man, non-veg, smokes, night owl, frequent guests, Wakad, 20-25k
insert into public.role_tenant values ('c0000000-0000-0000-0000-000000000003','{flatmate}','Pune','{Wakad}','{}','{}',20000,25000,'2027-04-01','flexible','single','none',true,true);
insert into public.role_tenant_lifestyle (user_id,food,smoking,drinking,sleep_schedule,cleanliness,guests,work_from_home,cooking,flatmate_gender_pref)
  values ('c0000000-0000-0000-0000-000000000003','non_veg','yes','yes','night_owl',2,'frequently','always','prefer_not','any');
insert into public.account_identity values ('c0000000-0000-0000-0000-000000000003','man','1995-01-01','{en}');
-- D: hidden (not discoverable)
insert into public.role_tenant values ('d0000000-0000-0000-0000-000000000004','{flatmate}','Pune','{Baner}','{}','{}',12000,16000,'2027-01-15','flexible','single','none',false,false);
-- listings
insert into public.properties (id,host_user_id,title,locality,city,property_type,furnishing,rent_inr,maintenance_inr,available_from,approx_latitude,approx_longitude,non_veg_allowed,pets_allowed,preferred_tenants,listing_verified) values
 ('10000000-0000-0000-0000-000000000001','c0000000-0000-0000-0000-000000000003','1BHK Baner','Baner','Pune','apartment','semi_furnished',14500,1200,'2027-01-10',18.559,73.786,false,false,'{any}',true),
 ('10000000-0000-0000-0000-000000000002','c0000000-0000-0000-0000-000000000003','2BHK Hadapsar','Hadapsar','Pune','apartment','unfurnished',62000,0,'2027-03-01',18.502,73.926,true,true,'{family}',false),
 ('10000000-0000-0000-0000-000000000003','c0000000-0000-0000-0000-000000000003','Room Aundh','Aundh','Pune','private_room','furnished',17000,500,'2027-01-20',18.558,73.807,false,false,'{female}',true);
insert into public.property_features values ('10000000-0000-0000-0000-000000000001','bedrooms','1'),('10000000-0000-0000-0000-000000000002','bedrooms','2');
\endif
