#!/usr/bin/env python3
"""HOMIZI demo dataset generator (data only, idempotent).

Writes supabase/dummy/demo_data.sql and supabase/dummy/photo_manifest.json.
All demo users have emails ending in .demo@homizi.test. The SQL holds the
placeholder __DEMO_PW_HASH__; apply_demo.py swaps in a bcrypt hash of the
password kept OUTSIDE the repo. No password or key is written here.
"""
import json, random, uuid, os, datetime
HERE = os.path.dirname(os.path.abspath(__file__))
NS = uuid.UUID('6f1c2e7a-3b4d-4c5e-9f60-7a8b9c0d1e2f')
def uid(*p): return str(uuid.uuid5(NS, '/'.join(map(str, p))))
rnd = random.Random(20261209)
TODAY = datetime.date(2026, 12, 10)

# ---- places -------------------------------------------------------------
LOC = {
 'Ahmedabad': {
  'Bodakdev': (23.0395, 72.5066, '380054', 'Judges Bungalow Road', 'Near Rajpath Club'),
  'Satellite': (23.0300, 72.5170, '380015', 'Jodhpur Cross Road', 'Near Star Bazaar'),
  'Prahlad Nagar': (23.0120, 72.5108, '380015', 'Corporate Road', 'Near Prahlad Nagar Garden'),
  'SG Highway': (23.0469, 72.5307, '380054', 'Sarkhej-Gandhinagar Highway', 'Near Iskcon Cross Road'),
  'Vastrapur': (23.0370, 72.5290, '380015', 'Vastrapur Lake Road', 'Opp. Alpha One Mall'),
  'Navrangpura': (23.0365, 72.5611, '380009', 'C.G. Road', 'Near Stadium Circle'),
  'Thaltej': (23.0500, 72.5030, '380059', 'Thaltej-Shilaj Road', 'Near Zydus Hospital'),
  'Gota': (23.1013, 72.5407, '382481', 'Vande Mataram Road', 'Near Gota Cross Road'),
  'Chandkheda': (23.1080, 72.5840, '382424', 'IOC Road', 'Near Chandkheda Gam'),
  'Maninagar': (22.9962, 72.6030, '380008', 'Kankaria Road', 'Near Maninagar Railway Station'),
 },
 'Bengaluru': {
  'Koramangala': (12.9352, 77.6245, '560034', '80 Feet Road, 4th Block', 'Near Forum Mall'),
  'HSR Layout': (12.9116, 77.6474, '560102', '27th Main, Sector 2', 'Near Agara Lake'),
  'Indiranagar': (12.9784, 77.6408, '560038', '100 Feet Road', 'Near Indiranagar Metro'),
  'Whitefield': (12.9698, 77.7500, '560066', 'ITPL Main Road', 'Near Phoenix Marketcity'),
 },
 'Pune': {
  'Baner': (18.5590, 73.7868, '411045', 'Baner Road', 'Near Balewadi High Street'),
  'Kothrud': (18.5074, 73.8077, '411038', 'Karve Road', 'Near Kothrud Depot'),
  'Hinjewadi': (18.5913, 73.7389, '411057', 'Phase 1 Road', 'Near Rajiv Gandhi Infotech Park'),
  'Viman Nagar': (18.5679, 73.9143, '411014', 'Nagar Road', 'Near Phoenix Marketcity'),
 },
 'Mumbai': {
  'Andheri West': (19.1364, 72.8296, '400058', 'Lokhandwala Complex', 'Near Andheri Metro'),
  'Powai': (19.1176, 72.9060, '400076', 'Hiranandani Gardens', 'Near Powai Lake'),
  'Bandra West': (19.0596, 72.8295, '400050', 'Hill Road', 'Near Mount Mary Church'),
  'Thane West': (19.2183, 72.9781, '400601', 'Ghodbunder Road', 'Near Viviana Mall'),
 },
}
NEAR = {
 'Ahmedabad': dict(metro=['Thaltej Metro Station','Gurukul Road Metro Station','Gujarat University Metro Station','Commerce Six Roads Metro Station','Shreyas Metro Station'],
   train=['Gandhigram Railway Station','Ahmedabad Junction (Kalupur)','Sabarmati Junction','Maninagar Railway Station'],
   bus=['Iskcon Cross Road BRTS','Shivranjani BRTS','Andhjan Mandal BRTS','Nehru Nagar BRTS','Gota Cross Road BRTS'],
   airport=['Sardar Vallabhbhai Patel International Airport'],
   hospital=['Zydus Hospital','CIMS Hospital','Sterling Hospital','Shalby Hospital','HCG Hospital','LG Hospital'],
   supermarket=['D-Mart','Star Bazaar','Reliance Smart','More Supermarket'],
   mall=['Alpha One Mall','Palladium Ahmedabad','Himalaya Mall','Gulmohar Park Mall','Ahmedabad One'],
   movie=['PVR Acropolis','Cinepolis Alpha One','INOX Himalaya Mall','Rajhans Cinemas'],
   gym=["Gold's Gym",'Cult Fit','Anytime Fitness','Snap Fitness']),
 'Bengaluru': dict(metro=['Indiranagar Metro Station','Swami Vivekananda Road Metro','Kadugodi Tree Park Metro','HSR Metro (upcoming)'],
   train=['Bengaluru Cantonment','KR Puram Railway Station','Bellandur Road Station'], bus=['Silk Board Bus Stop','Koramangala Water Tank','Domlur Bus Stop'],
   airport=['Kempegowda International Airport'], hospital=['Manipal Hospital','St. John\'s Hospital','Narayana Health','Sakra World Hospital'],
   supermarket=['More Supermarket','Ratnadeep','Nature\'s Basket','D-Mart'], mall=['Forum South Bengaluru','Phoenix Marketcity','Nexus Koramangala'],
   movie=['PVR Forum','INOX Garuda','Cinepolis Nexus'], gym=['Cult Fit','Anytime Fitness',"Gold's Gym"]),
 'Pune': dict(metro=['Vanaz Metro Station','Ideal Colony Metro Station','Shivaji Nagar Metro','Ramwadi Metro Station'],
   train=['Pune Junction','Shivajinagar Railway Station','Khadki Railway Station'], bus=['Baner Gaon Bus Stop','Kothrud Depot','Hinjewadi Phase 1 Bus Stop','Viman Nagar Corner'],
   airport=['Pune International Airport'], hospital=['Jupiter Hospital','Deenanath Mangeshkar Hospital','Sahyadri Hospital','Columbia Asia Hospital'],
   supermarket=['D-Mart','Reliance Smart','Star Bazaar'], mall=['Westend Mall','Phoenix Marketcity Pune','Pavilion Mall','City Pride'],
   movie=['PVR Westend','INOX Bund Garden','City Pride Kothrud'], gym=['Cult Fit','Anytime Fitness','Talwalkars']),
 'Mumbai': dict(metro=['Andheri Metro Station','DN Nagar Metro','Saki Naka Metro','Thane Metro (Line 4)'],
   train=['Andheri Station','Bandra Station','Kanjurmarg Station','Thane Station'], bus=['Lokhandwala Bus Depot','Hiranandani Bus Stop','Bandra Talao','Cadbury Junction'],
   airport=['Chhatrapati Shivaji Maharaj International Airport'], hospital=['Kokilaben Dhirubhai Ambani Hospital','Hiranandani Hospital','Lilavati Hospital','Jupiter Hospital Thane'],
   supermarket=['D-Mart','Reliance Smart','Nature\'s Basket'], mall=['Infiniti Mall','R City Mall','Linking Road Market','Viviana Mall'],
   movie=['PVR Juhu','INOX R City','Cinepolis Viviana'], gym=['Cult Fit','Anytime Fitness',"Gold's Gym"]),
}
AIR_KM = {'Ahmedabad': (12, 22), 'Bengaluru': (32, 45), 'Pune': (8, 22), 'Mumbai': (6, 22)}
def near_rows(city):
    out = {}
    for k, names in NEAR[city].items():
        if k == 'airport':
            km = round(rnd.uniform(*AIR_KM[city]), 1)
        elif k in ('train',):
            km = round(rnd.uniform(1.5, 7.5), 1)
        elif k == 'metro':
            km = round(rnd.uniform(0.6, 3.5), 1)
        else:
            km = round(rnd.uniform(0.2, 2.8), 1)
        mins = max(1, int(km * (3.2 if km > 5 else 4)))
        out['near:' + k] = '%s|%s|%s' % (rnd.choice(names), km, mins)
    return out

# ---- photos -------------------------------------------------------------
PH = {
 'bedroom': ['A:bed_01','A:bed_02','A:bed_03','A:bed_04','U:1522771739844-6a9f6d5f14af','U:1556020685-ae41abfc9365','U:1595526114035-0d45ed16cfbf','U:1600607687644-c7171b42498f','U:1609766857041-ed402ea8069a','U:1631049307264-da0ec9d70304'],
 'living': ['A:living_01','A:living_02','A:living_03','A:living_04','A:living_05','U:1505691938895-1758d7feb511','U:1513694203232-719a280e022f','U:1567767292278-a4f21aa2d36e','U:1583847268964-b28dc8f51f92','U:1600121848594-d8644e57abab','U:1600210492486-724fe5c67fb0','U:1600566753086-00f18fb6b3ea','U:1616046229478-9901c5536a45'],
 'kitchen': ['A:kitchen_01','A:kitchen_02','A:kitchen_03','U:1484154218962-a197022b5858','U:1507089947368-19c1da9775ae'],
 'bathroom': ['A:bath_01','A:bath_02','U:1560448075-bb485b067938','U:1584622650111-993a426fbf0a'],
 'exterior': ['A:exterior_01','A:exterior_02','A:exterior_03'],
 'other': ['A:balcony_01','A:balcony_02','A:dining_01','A:workspace_01','U:1617806118233-18e1de247200','U:1586023492125-27b2c045efd7'],
}
WOMEN = ['1438761681033-6461ffad8d80','1488426862026-3ee34a7d66df','1494790108377-be9c29b29330','1508214751196-bcfd4ca60f91','1524504388940-b1c1722653e1','1529626455594-4ff0802cfb7e','1531123897727-8f129e1688ce','1534528741775-53994a69daeb','1544005313-94ddf0286df2','1554151228-14d9def656e4','1573496359142-b8d87734a5a2','1580489944761-15a19d654956','1607746882042-944635dfe10e','1618835962148-cf177563c6c0']
MEN = ['1472099645785-5658abf4ff4e','1500648767791-00dcc994a43e','1506794778202-cad84cf45f1d','1507003211169-0a1dd7228f2d','1519085360753-af0119f7cbe7','1527980965255-d3b416303d12','1531427186611-ecfd6d936c79','1539571696357-5a69c17a67c6','1544723795-3fb6469f5b39','1547425260-76bcadfb4f2c','1552058544-f2b08422138a','1557862921-37829c790f19','1560250097-0b93528c311a','1566492031773-4f4e44671857','1568602471122-7832951cc4c5','1570295999919-56ceb5ecca61','1599566150163-29194dcaad36','1601455763557-db1bea8a9a5a','1610216705422-caa3fcb6d158','1622253692010-333f2da6031d','1624561172888-ac93c696e10c','1628157588553-5eeea00af15c','1633332755192-727a05c4013d']

# ---- people -------------------------------------------------------------
# (first, last, gender, city, role, extra)
P = [
 # Ahmedabad owners
 ('Rajesh','Patel','man','Ahmedabad','owner',dict(age=52, locs=['Bodakdev','Satellite'])),
 ('Meena','Shah','woman','Ahmedabad','owner',dict(age=47, locs=['Prahlad Nagar','Vastrapur'])),
 ('Harshad','Desai','man','Ahmedabad','owner',dict(age=58, locs=['Navrangpura','Maninagar'])),
 ('Kavita','Mehta','woman','Ahmedabad','owner',dict(age=44, locs=['Thaltej','SG Highway'])),
 ('Nilesh','Joshi','man','Ahmedabad','owner',dict(age=49, locs=['Gota','Chandkheda'])),
 # Ahmedabad PG owners
 ('Bhavesh','Thakkar','man','Ahmedabad','pg_owner',dict(age=41, locs=['Navrangpura'], biz='Shree Krishna PG for Boys', pg_for='boys')),
 ('Hetal','Parikh','woman','Ahmedabad','pg_owner',dict(age=39, locs=['Prahlad Nagar'], biz='Sakhi Girls PG', pg_for='girls')),
 # Ahmedabad brokers
 ('Jignesh','Modi','man','Ahmedabad','broker',dict(age=38, locs=['Satellite','Vastrapur'], agency='Modi Realty')),
 ('Sanjay','Rathod','man','Ahmedabad','broker',dict(age=45, locs=['Chandkheda','Gota'], agency='Rathod Properties')),
 # Ahmedabad tenants looking for a flat
 ('Ankit','Sharma','man','Ahmedabad','tenant',dict(age=29, locs=['Bodakdev','Thaltej','SG Highway'], bhk=['2bhk'], hh='couple', occ='working_professional', org='Adani Group', budget=(22000,32000))),
 ('Priya','Iyer','woman','Ahmedabad','tenant',dict(age=31, locs=['Satellite','Prahlad Nagar'], bhk=['2bhk','3bhk'], hh='family', occ='working_professional', org='Torrent Pharma', budget=(25000,40000))),
 ('Rohit','Verma','man','Ahmedabad','tenant',dict(age=27, locs=['Navrangpura','Vastrapur'], bhk=['1bhk'], hh='single', occ='working_professional', org='Infosys', budget=(12000,18000))),
 # Ahmedabad flatmate seekers
 ('Riya','Desai','woman','Ahmedabad','flatmate',dict(age=24, locs=['Satellite','Prahlad Nagar'], occ='working_professional', org='Deloitte', budget=(9000,15000), share=True)),
 ('Aarav','Shah','man','Ahmedabad','flatmate',dict(age=26, locs=['Bodakdev','Thaltej'], occ='working_professional', org='TCS', budget=(8000,14000), share=False)),
 ('Sneha','Pandya','woman','Ahmedabad','flatmate',dict(age=23, locs=['Navrangpura','Vastrapur'], occ='student', org='CEPT University', budget=(7000,12000), share=False)),
 ('Karan','Trivedi','man','Ahmedabad','flatmate',dict(age=28, locs=['SG Highway','Gota'], occ='working_professional', org='Zydus Lifesciences', budget=(10000,16000), share=True)),
 ('Nidhi','Bhatt','woman','Ahmedabad','flatmate',dict(age=25, locs=['Prahlad Nagar','Satellite'], occ='working_professional', org='Amazon', budget=(9000,15000), share=False)),
 ('Yash','Chauhan','man','Ahmedabad','flatmate',dict(age=22, locs=['Chandkheda','Gota'], occ='student', org='Nirma University', budget=(6000,10000), share=False)),
 # Bengaluru
 ('Suresh','Reddy','man','Bengaluru','owner',dict(age=55, locs=['Koramangala','HSR Layout'])),
 ('Lakshmi','Nair','woman','Bengaluru','pg_owner',dict(age=46, locs=['Whitefield'], biz='Nest Co-living Whitefield', pg_for='co_living')),
 ('Ananya','Rao','woman','Bengaluru','flatmate',dict(age=26, locs=['Koramangala','Indiranagar'], occ='working_professional', org='Flipkart', budget=(15000,25000), share=False)),
 ('Vikram','Hegde','man','Bengaluru','flatmate',dict(age=27, locs=['HSR Layout','Koramangala'], occ='working_professional', org='Swiggy', budget=(14000,22000), share=False)),
 # Pune
 ('Prakash','Kulkarni','man','Pune','owner',dict(age=60, locs=['Kothrud','Baner'])),
 ('Amol','Deshpande','man','Pune','tenant',dict(age=33, locs=['Baner','Hinjewadi'], bhk=['2bhk'], hh='family', occ='working_professional', org='Persistent Systems', budget=(20000,30000))),
 ('Pooja','Joshi','woman','Pune','flatmate',dict(age=25, locs=['Viman Nagar','Baner'], occ='working_professional', org='Barclays', budget=(10000,16000), share=False)),
 ('Siddharth','Pawar','man','Pune','flatmate',dict(age=24, locs=['Hinjewadi','Baner'], occ='working_professional', org='Wipro', budget=(9000,14000), share=False)),
 # Mumbai
 ('Farhan','Shaikh','man','Mumbai','owner',dict(age=50, locs=['Andheri West','Powai'])),
 ('Neha','Kapoor','woman','Mumbai','tenant',dict(age=30, locs=['Bandra West','Andheri West'], bhk=['1bhk'], hh='single', occ='working_professional', org='HDFC Bank', budget=(35000,50000))),
 ('Aditi','Kulkarni','woman','Mumbai','flatmate',dict(age=27, locs=['Powai','Andheri West'], occ='working_professional', org='Accenture', budget=(18000,28000), share=False)),
 ('Rahul','Menon','man','Mumbai','flatmate',dict(age=29, locs=['Thane West','Powai'], occ='working_professional', org='Larsen & Toubro', budget=(15000,24000), share=False)),

 # ---- HOM-92 additions (13 Dec 2026): 11 accounts per role ----
 # owners (+3)
 ('Dinesh','Panchal','man','Ahmedabad','owner',dict(age=54, locs=['Vastrapur','Navrangpura'])),
 ('Rekha','Soni','woman','Ahmedabad','owner',dict(age=50, locs=['Gota','Thaltej'])),
 ('Ashok','Bhatia','man','Ahmedabad','owner',dict(age=61, locs=['Satellite','Maninagar'])),
 # PG owners (+8)
 ('Mukesh','Prajapati','man','Ahmedabad','pg_owner',dict(age=44, locs=['Vastrapur'], biz='Om Sai Boys PG', pg_for='boys')),
 ('Jyoti','Vaghela','woman','Ahmedabad','pg_owner',dict(age=40, locs=['Satellite'], biz='Shakti Ladies PG', pg_for='girls')),
 ('Paresh','Gohil','man','Ahmedabad','pg_owner',dict(age=37, locs=['SG Highway'], biz='Urban Nest Co-living', pg_for='co_living')),
 ('Falguni','Raval','woman','Ahmedabad','pg_owner',dict(age=43, locs=['Navrangpura'], biz='Gulmohar Girls Hostel', pg_for='girls')),
 ('Kiran','Solanki','man','Ahmedabad','pg_owner',dict(age=48, locs=['Chandkheda'], biz='Ambika Boys PG', pg_for='boys')),
 ('Manish','Kadam','man','Pune','pg_owner',dict(age=42, locs=['Hinjewadi'], biz='Hinjewadi Stay PG', pg_for='co_living')),
 ('Deepa','Shetty','woman','Bengaluru','pg_owner',dict(age=45, locs=['Koramangala'], biz='Lotus Ladies PG', pg_for='girls')),
 ('Imran','Qureshi','man','Mumbai','pg_owner',dict(age=39, locs=['Andheri West'], biz='Andheri Comfort PG', pg_for='boys')),
 # brokers (+9)
 ('Hitesh','Patel','man','Ahmedabad','broker',dict(age=36, locs=['Bodakdev','Thaltej'], agency='Patel Estate Consultants')),
 ('Nisha','Agarwal','woman','Ahmedabad','broker',dict(age=34, locs=['Prahlad Nagar','Satellite'], agency='Agarwal Homes')),
 ('Rakesh','Darji','man','Ahmedabad','broker',dict(age=47, locs=['Navrangpura','Vastrapur'], agency='Darji Realtors')),
 ('Chirag','Mistry','man','Ahmedabad','broker',dict(age=31, locs=['Gota','SG Highway'], agency='Mistry Property Point')),
 ('Pinal','Brahmbhatt','woman','Ahmedabad','broker',dict(age=38, locs=['Maninagar','Navrangpura'], agency='Shubh Griha Realty')),
 ('Vipul','Shah','man','Ahmedabad','broker',dict(age=42, locs=['Chandkheda','Gota'], agency='Shah Associates')),
 ('Sachin','Jadhav','man','Pune','broker',dict(age=40, locs=['Baner','Kothrud'], agency='Jadhav Realty')),
 ('Arjun','Pillai','man','Bengaluru','broker',dict(age=37, locs=['HSR Layout','Indiranagar'], agency='Pillai Homes')),
 ('Zoya','Khan','woman','Mumbai','broker',dict(age=33, locs=['Powai','Thane West'], agency='Khan Realty')),
 # tenants looking for a flat (+6)
 ('Manan','Thakor','man','Ahmedabad','tenant',dict(age=28, locs=['Gota','Chandkheda'], bhk=['1bhk','2bhk'], hh='single', occ='working_professional', org='GIFT City Bank', budget=(10000,16000))),
 ('Kruti','Patel','woman','Ahmedabad','tenant',dict(age=32, locs=['Vastrapur','Bodakdev'], bhk=['2bhk'], hh='couple', occ='working_professional', org='Intas Pharma', budget=(20000,28000))),
 ('Vivek','Saxena','man','Ahmedabad','tenant',dict(age=35, locs=['Satellite','Prahlad Nagar','Thaltej'], bhk=['3bhk'], hh='family', occ='working_professional', org='ISRO SAC', budget=(30000,45000))),
 ('Hiral','Dave','woman','Ahmedabad','tenant',dict(age=26, locs=['Navrangpura'], bhk=['1bhk'], hh='single', occ='working_professional', org='Cadila', budget=(9000,13000))),
 ('Gaurav','Malhotra','man','Bengaluru','tenant',dict(age=30, locs=['Whitefield','HSR Layout'], bhk=['2bhk'], hh='couple', occ='working_professional', org='Microsoft', budget=(30000,42000))),
 ('Sakshi','Bhosale','woman','Pune','tenant',dict(age=29, locs=['Kothrud','Viman Nagar'], bhk=['1bhk'], hh='single', occ='working_professional', org='TCS', budget=(14000,20000))),
]

def q(v):
    if v is None: return 'null'
    if isinstance(v, bool): return 'true' if v else 'false'
    if isinstance(v, (int, float)): return repr(v)
    if isinstance(v, (list, tuple)):
        return "array[%s]::text[]" % ','.join(q(x) for x in v) if v else "'{}'::text[]"
    if isinstance(v, dict): return q(json.dumps(v)) + '::jsonb'
    return "'" + str(v).replace("'", "''") + "'"

sql = []
manifest = []   # {user_id, email, bucket, path, src}
people = []
wi = mi = 0
phone_n = 0
for i, (fn, ln, g, city, role, x) in enumerate(P):
    email = ('%s.%s.demo@homizi.test' % (fn, ln)).lower()
    u = uid('user', email)
    if g == 'woman': src = 'por/%s.jpg' % WOMEN[wi % len(WOMEN)]; wi += 1
    else: src = 'por/%s.jpg' % MEN[mi % len(MEN)]; mi += 1
    avatar = '%s/avatar.jpg' % u
    manifest.append(dict(user_id=u, email=email, bucket='avatars', path=avatar, src=src))
    phone_n += 1
    mobile = '+9198250%05d' % (10000 + phone_n * 37)
    dob = datetime.date(TODAY.year - x['age'], rnd.randint(1, 12), rnd.randint(1, 28))
    people.append(dict(id=u, email=email, name='%s %s' % (fn, ln), role=role, city=city))
    sql.append('-- %s %s (%s, %s)' % (fn, ln, role, city))
    sql.append("""insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at, confirmation_token, recovery_token, email_change_token_new, email_change, email_change_token_current, reauthentication_token, phone_change, phone_change_token, raw_app_meta_data, raw_user_meta_data, created_at, updated_at, is_anonymous)
values ('00000000-0000-0000-0000-000000000000', %s, 'authenticated', 'authenticated', %s, '__DEMO_PW_HASH__', now(), '', '', '', '', '', '', '', '', '{"provider":"email","providers":["email"]}', %s, now(), now(), false)
on conflict (id) do update set encrypted_password = excluded.encrypted_password, email_confirmed_at = coalesce(auth.users.email_confirmed_at, now()), updated_at = now();""" % (q(u), q(email), q(json.dumps({'homizi_demo': True, 'full_name': fn + ' ' + ln}))))
    sql.append("""insert into auth.identities (id, user_id, provider_id, provider, identity_data, last_sign_in_at, created_at, updated_at)
values (%s, %s, %s, 'email', %s, now(), now(), now()) on conflict do nothing;""" % (q(uid('ident', u)), q(u), q(u), q(json.dumps({'sub': u, 'email': email, 'email_verified': True, 'phone_verified': False}))))
    prim = {'owner': 'host', 'pg_owner': 'host', 'broker': 'host'}.get(role, 'tenant')
    sql.append("insert into public.users (id, status, primary_role) values (%s, 'active', %s) on conflict (id) do update set status='active', primary_role=excluded.primary_role, updated_at=now();" % (q(u), q(prim)))
    occ_label = {'owner': 'Home owner', 'pg_owner': 'PG operator', 'broker': 'Property consultant'}.get(role, x.get('org'))
    sql.append("""insert into public.profiles (user_id, display_name, first_name, last_name, occupation, avatar_path, primary_role, age, gender, company_name, email_verified, email_confirmed_at)
values (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, true, now())
on conflict (user_id) do update set display_name=excluded.display_name, first_name=excluded.first_name, last_name=excluded.last_name, occupation=excluded.occupation, avatar_path=excluded.avatar_path, primary_role=excluded.primary_role, age=excluded.age, gender=excluded.gender, company_name=excluded.company_name, email_verified=true, updated_at=now();""" % (q(u), q(fn + ' ' + ln[0] + '.'), q(fn), q(ln), q(occ_label), q(avatar), q({'broker': 'broker', 'flatmate': 'roommate'}.get(role, prim)), x['age'], q({'man': 'Man', 'woman': 'Woman'}[g]), q(x.get('org') or x.get('agency') or x.get('biz'))))
    langs = {'Ahmedabad': ['gujarati', 'hindi', 'english'], 'Bengaluru': ['kannada', 'english', 'hindi'], 'Pune': ['marathi', 'hindi', 'english'], 'Mumbai': ['hindi', 'marathi', 'english']}[city]
    if ln in ('Iyer', 'Nair', 'Menon', 'Reddy', 'Rao'): langs = ['english', 'hindi'] + ({'Iyer': ['tamil'], 'Nair': ['malayalam'], 'Menon': ['malayalam'], 'Reddy': ['telugu'], 'Rao': ['kannada']}[ln])
    sql.append("""insert into public.account_identity (user_id, first_name, surname, public_name, date_of_birth, gender, current_city, languages, avatar_path, preferred_locale, show_age)
values (%s, %s, %s, %s, %s, %s, %s, %s, %s, 'en', true)
on conflict (user_id) do update set first_name=excluded.first_name, surname=excluded.surname, public_name=excluded.public_name, date_of_birth=excluded.date_of_birth, gender=excluded.gender, current_city=excluded.current_city, languages=excluded.languages, avatar_path=excluded.avatar_path, updated_at=now();""" % (q(u), q(fn), q(ln), q(fn + ' ' + ln), q(dob.isoformat()), q(g), q(city), q(langs), q(avatar)))
    sql.append("""insert into public.account_contacts (user_id, mobile, mobile_verified_at, email, email_verified_at, whatsapp_opt_in) values (%s, %s, now(), %s, now(), false)
on conflict (user_id) do update set mobile=excluded.mobile, mobile_verified_at=excluded.mobile_verified_at, email=excluded.email, email_verified_at=excluded.email_verified_at, updated_at=now();""" % (q(u), q(mobile), q(email)))
    sql.append("insert into public.private_contacts (user_id, email, phone, date_of_birth) values (%s, %s, %s, %s) on conflict (user_id) do update set email=excluded.email, phone=excluded.phone, date_of_birth=excluded.date_of_birth, updated_at=now();" % (q(u), q(email), q(mobile), q(dob.isoformat())))
    for c in ('terms', 'privacy', 'contact_sharing'):
        sql.append("insert into public.account_consents (user_id, consent, policy_version, accepted_at) values (%s, %s, '2026-10-17-dpdp', now()) on conflict do nothing;" % (q(u), q(c)))
    sql.append("insert into public.identity_checks (user_id, status) values (%s, 'not_started') on conflict (user_id) do nothing;" % q(u))
    reg_role = 'tenant' if role in ('tenant', 'flatmate') else role
    sql.append("""insert into public.account_roles (user_id, role, status, current_step, is_active_role, started_at, submitted_at, activated_at)
values (%s, %s, 'active', 'done', true, now(), now(), now())
on conflict (user_id, role) do update set status='active', current_step='done', is_active_role=true, activated_at=coalesce(public.account_roles.activated_at, now()), updated_at=now();""" % (q(u), q(reg_role)))
    locs = x['locs']
    if role in ('tenant', 'flatmate'):
        lat, lng = LOC[city][locs[0]][:2]
        bmin, bmax = x['budget']
        flat = role == 'flatmate'
        about = {
          True: rnd.choice([
            'Working in %s, easy-going and tidy. I like a calm home on weekdays and exploring food spots on weekends. Looking for a friendly flatmate who respects shared space.',
            'I work at %s and keep a regular routine. I cook simple meals, split chores fairly and enjoy a chat over chai. Happy to share a clean, peaceful home.',
            'Based in %s right now. Gym in the morning, office during the day, movies or board games at night. Looking for a flatmate who is honest and clean.']) % (x['org'] if x['occ'] != 'student' else x['org']),
          False: 'Looking for a well-kept home close to my office at %s. We are quiet, pay on time and look after the place like our own.' % x['org']}[flat]
        movein = (TODAY + datetime.timedelta(days=rnd.choice([10, 20, 30, 45]))).isoformat()
        sql.append("""insert into public.role_tenant (user_id, looking_for, search_city, preferred_localities, bhk_preference, furnishing_preference, budget_min_inr, budget_max_inr, max_deposit_months, move_in_date, move_in_flexibility, stay_duration, occupation_type, organisation_name, show_organisation, household_type, occupants_count, pets, vehicle, about_me, discoverable_as_flatmate, has_place_to_share, place_is, agreement_permits_sharing, open_to_flatmates, visible_to_hosts, roommate_seeking_role, wanted_amenities, parking_pref)
values (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, true, %s, %s, 'none', %s, %s, %s, %s, %s, %s, %s, true, %s, %s, %s)
on conflict (user_id) do update set looking_for=excluded.looking_for, search_city=excluded.search_city, preferred_localities=excluded.preferred_localities, bhk_preference=excluded.bhk_preference, furnishing_preference=excluded.furnishing_preference, budget_min_inr=excluded.budget_min_inr, budget_max_inr=excluded.budget_max_inr, max_deposit_months=excluded.max_deposit_months, move_in_date=excluded.move_in_date, move_in_flexibility=excluded.move_in_flexibility, stay_duration=excluded.stay_duration, occupation_type=excluded.occupation_type, organisation_name=excluded.organisation_name, household_type=excluded.household_type, occupants_count=excluded.occupants_count, vehicle=excluded.vehicle, about_me=excluded.about_me, discoverable_as_flatmate=excluded.discoverable_as_flatmate, has_place_to_share=excluded.has_place_to_share, place_is=excluded.place_is, agreement_permits_sharing=excluded.agreement_permits_sharing, open_to_flatmates=excluded.open_to_flatmates, visible_to_hosts=true, roommate_seeking_role=excluded.roommate_seeking_role, wanted_amenities=excluded.wanted_amenities, parking_pref=excluded.parking_pref, updated_at=now();""" % (
            q(u), q(['flatmate'] if flat else ['entire_home']), q(city), q(locs), q([] if flat else x['bhk']), q(['furnished', 'semi_furnished']),
            bmin, bmax, 2 if flat else 3, q(movein), q(rnd.choice(['within_15_days', 'within_30_days', 'flexible'])), q(rnd.choice(['6_to_11_months', '1_to_2_years'])),
            q(x['occ']), q(x['org']), q('single' if flat else x['hh']), 1 if flat else {'single': 1, 'couple': 2, 'family': 4}[x['hh']],
            q(rnd.choice(['two_wheeler', 'none', 'two_wheeler', 'four_wheeler'])), q(about), q(flat), q(bool(x.get('share'))), q('rented' if x.get('share') else None), q(True if x.get('share') else None), q(flat),
            q(('roommate' if x.get('share') else 'tenant') if flat else None), q(['wifi', 'fridge', 'washing_machine', 'power_backup']), q(rnd.choice(['bike', 'none', 'car']))))
        food = rnd.choice(['veg', 'veg', 'eggetarian', 'non_veg', 'non_veg'])
        if x['age'] < 24: food = rnd.choice(['veg', 'eggetarian'])
        hobbies = rnd.sample(['cricket', 'cooking', 'reading', 'music', 'travel', 'gym', 'movies', 'photography', 'gaming', 'yoga', 'dance', 'trekking'], 3)
        sql.append("""insert into public.role_tenant_lifestyle (user_id, food, food_dealbreaker, smoking, smoking_dealbreaker, drinking, drinking_dealbreaker, pets_dealbreaker, sleep_schedule, cleanliness, guests, social_style, work_from_home, cooking, hobbies, flatmate_gender_pref, pets_welcome, flatmate_occupancy, flatmate_note, cleaning_style)
values (%s, %s, %s, 'no', true, %s, false, false, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
on conflict (user_id) do update set food=excluded.food, food_dealbreaker=excluded.food_dealbreaker, smoking=excluded.smoking, smoking_dealbreaker=excluded.smoking_dealbreaker, drinking=excluded.drinking, sleep_schedule=excluded.sleep_schedule, cleanliness=excluded.cleanliness, guests=excluded.guests, social_style=excluded.social_style, work_from_home=excluded.work_from_home, cooking=excluded.cooking, hobbies=excluded.hobbies, flatmate_gender_pref=excluded.flatmate_gender_pref, pets_welcome=excluded.pets_welcome, flatmate_occupancy=excluded.flatmate_occupancy, flatmate_note=excluded.flatmate_note, cleaning_style=excluded.cleaning_style, updated_at=now();""" % (
            q(u), q(food), q(food == 'veg'), q(rnd.choice(['no', 'occasional', 'no'])), q(rnd.choice(['early_riser', 'night_owl', 'flexible'])), rnd.randint(3, 5),
            q(rnd.choice(['occasionally', 'rarely', 'occasionally'])), q(rnd.choice(['introvert', 'ambivert', 'extrovert', 'ambivert'])), q(rnd.choice(['hybrid', 'never', 'always', 'hybrid'])),
            q(rnd.choice(['cook_myself', 'shared', 'prefer_not'])), q(hobbies), q('same' if flat else 'any'), q(rnd.choice([True, False])), q('single' if flat else None),
            q('Prefer someone with a similar routine. Rent and bills split equally.' if flat else None), q(rnd.choice(['shared', 'house_help', 'myself']))))
        if flat:
            sql.append("""insert into public.role_tenant_flatmate_wants (user_id, gender, age_min, age_max, food, smoking, drinking, pets, sleep, guests, cleanliness_min, work_style, cooking)
values (%s, 'same', %s, %s, %s, 'never', %s, 'any', 'any', %s, 3, 'any', %s)
on conflict (user_id) do update set gender=excluded.gender, age_min=excluded.age_min, age_max=excluded.age_max, food=excluded.food, smoking=excluded.smoking, drinking=excluded.drinking, pets=excluded.pets, sleep=excluded.sleep, guests=excluded.guests, cleanliness_min=excluded.cleanliness_min, work_style=excluded.work_style, cooking=excluded.cooking, updated_at=now();""" % (
                q(u), max(18, x['age'] - 4), x['age'] + 6, q('veg_only' if food == 'veg' else 'any'), q(rnd.choice(['any', 'occasional_ok', 'never'])), q(rnd.choice(['any', 'occasionally'])), q(rnd.choice(['any', 'separate', 'cook_together']))))
        off_area = {'Ahmedabad': ['SG Highway', 'Prahlad Nagar', 'GIFT City', 'Navrangpura'], 'Bengaluru': ['Outer Ring Road', 'Whitefield', 'Koramangala'], 'Pune': ['Hinjewadi', 'Kharadi', 'Baner'], 'Mumbai': ['BKC', 'Powai', 'Andheri East']}[city]
        sql.append("""insert into public.account_offices (id, user_id, label, area, latitude, longitude, transport_mode, max_commute_minutes, is_primary, show_on_profile)
values (%s, %s, %s, %s, %s, %s, %s, %s, true, true) on conflict (id) do update set label=excluded.label, area=excluded.area, updated_at=now();""" % (
            q(uid('office', u)), q(u), q('College' if x['occ'] == 'student' else 'Office'), q(rnd.choice(off_area)), round(lat + rnd.uniform(-0.02, 0.02), 5), round(lng + rnd.uniform(-0.02, 0.02), 5),
            q(rnd.choice(['two_wheeler', 'car', 'public_transport'])), rnd.choice([30, 45])))
    elif role == 'owner':
        sql.append("""insert into public.role_owner (user_id, owner_type, relation_to_property, properties_count, managed_by, preferred_tenant_types, response_time, contact_hours, bio, looking_for, smoker_allowed, drinker_allowed, late_coming_allowed)
values (%s, 'individual', 'self_owned', '2_to_5', 'self', %s, 'within_24_hours', %s, %s, %s, false, false, true)
on conflict (user_id) do update set owner_type=excluded.owner_type, relation_to_property=excluded.relation_to_property, properties_count=excluded.properties_count, managed_by=excluded.managed_by, preferred_tenant_types=excluded.preferred_tenant_types, response_time=excluded.response_time, contact_hours=excluded.contact_hours, bio=excluded.bio, looking_for=excluded.looking_for, updated_at=now();""" % (
            q(u), q(['families', 'working_professionals']), q(rnd.choice(['evening', 'anytime', 'morning'])), q('I rent out my own flats in %s and keep them well maintained. Quick replies, clear agreements, no brokerage.' % city), q(rnd.choice(['family', 'bachelor']))))
    elif role == 'pg_owner':
        sql.append("""insert into public.role_pg_owner (user_id, operator_type, business_name, property_holding, pg_count, total_beds, operating_cities, operating_localities, pg_for, sharing_types, meals_provided, meal_type, services, manager_name, manager_mobile, gate_closing_time, visitors_policy, notice_period_days, security_deposit_months, lock_in_months, smoking_allowed, drinking_allowed, preferred_residents, response_time)
values (%s, 'individual', %s, 'leased', 1, 36, %s, %s, %s, %s, 'two_meals', %s, %s, %s, %s, '22:30', 'common_area_daytime', 30, 1, 3, false, false, 'both', 'within_2_hours')
on conflict (user_id) do update set business_name=excluded.business_name, operating_cities=excluded.operating_cities, operating_localities=excluded.operating_localities, pg_for=excluded.pg_for, sharing_types=excluded.sharing_types, meals_provided=excluded.meals_provided, meal_type=excluded.meal_type, services=excluded.services, manager_name=excluded.manager_name, manager_mobile=excluded.manager_mobile, gate_closing_time=excluded.gate_closing_time, visitors_policy=excluded.visitors_policy, notice_period_days=excluded.notice_period_days, security_deposit_months=excluded.security_deposit_months, lock_in_months=excluded.lock_in_months, preferred_residents=excluded.preferred_residents, response_time=excluded.response_time, updated_at=now();""" % (
            q(u), q(x['biz']), q([city]), q(locs), q(x['pg_for']), q(['single', 'double', 'triple']), q('veg' if city == 'Ahmedabad' else 'both'),
            q(['wifi', 'housekeeping', 'laundry', 'power_backup', 'hot_water', 'cctv', 'ro_water']), q(fn + ' ' + ln), q('+9198790%05d' % (20000 + i * 41))))
    elif role == 'broker':
        sql.append("""insert into public.role_broker (user_id, broker_type, agency_name, office_address, years_experience, team_size, operating_cities, operating_localities, deals_in, commission_model, commission_value, commission_charged_to, rera_registered, listing_kind)
values (%s, 'agency', %s, %s, %s, 4, %s, %s, %s, 'one_month_rent', null, 'tenant', false, 'full_flat')
on conflict (user_id) do update set broker_type=excluded.broker_type, agency_name=excluded.agency_name, office_address=excluded.office_address, years_experience=excluded.years_experience, team_size=excluded.team_size, operating_cities=excluded.operating_cities, operating_localities=excluded.operating_localities, deals_in=excluded.deals_in, commission_model=excluded.commission_model, commission_charged_to=excluded.commission_charged_to, listing_kind=excluded.listing_kind, updated_at=now();""" % (
            q(u), q(x['agency']), q('Office 204, %s, %s' % (LOC[city][locs[0]][3], city)), rnd.randint(6, 15), q([city]), q(locs), q(['residential_rent', 'flatmates'])))

    # ---- listings ----
    specs = []
    if role == 'owner':
        for li, loc in enumerate(locs):
            specs.append(dict(kind='flat', loc=loc, bhk=[2, 3, 1, 2][(i + li) % 4], listed_by='host'))
    elif role == 'broker':
        for li, loc in enumerate(locs):
            specs.append(dict(kind='flat', loc=loc, bhk=[2, 1][li % 2], listed_by='broker'))
    elif role == 'pg_owner':
        specs.append(dict(kind='pg', loc=locs[0], listed_by='pg', pg_for=x['pg_for']))
    elif role == 'flatmate' and x.get('share'):
        specs.append(dict(kind='room', loc=locs[0], listed_by='room_sharer'))
    for li, s in enumerate(specs):
        pid = uid('property', u, li)
        lat, lng, pin, road, landmark = LOC[city][s['loc']]
        lat = round(lat + rnd.uniform(-0.006, 0.006), 4); lng = round(lng + rnd.uniform(-0.006, 0.006), 4)
        mult = {'Ahmedabad': 1.0, 'Pune': 1.15, 'Bengaluru': 1.35, 'Mumbai': 1.9}[city]
        prime = s['loc'] in ('Bodakdev', 'Satellite', 'Prahlad Nagar', 'SG Highway', 'Thaltej', 'Vastrapur', 'Koramangala', 'Indiranagar', 'Bandra West', 'Powai')
        tower = rnd.choice(['Shivalik Heights', 'Sun Residency', 'Shilp Aaron', 'Shaligram Lakeview', 'Applewoods Sorrel', 'Goyal Orchid', 'Sahjanand Elegance', 'Mangalam Residency', 'Swati Crimson', 'Savvy Strata'] if city == 'Ahmedabad' else
                             {'Bengaluru': ['Prestige Acropolis', 'Sobha Daffodil', 'Brigade Metropolis'], 'Pune': ['Kolte Patil Life Republic', 'Rohan Mithila', 'Paranjape Blue Ridge'], 'Mumbai': ['Hiranandani Glen Gate', 'Lokhandwala Gardens', 'Oberoi Splendor', 'Rustomjee Urbania']}[city])
        if s['kind'] == 'flat':
            b = s['bhk']
            base = {1: 11000, 2: 19000, 3: 32000}[b] * (1.35 if prime else 1.0) * mult
            rent = int(round(min(60000, base + rnd.randint(0, 6000)) / 500.0) * 500)
            ptype = 'apartment'; furn = rnd.choice(['furnished', 'semi_furnished', 'unfurnished', 'semi_furnished'])
            title = '%dBHK %s flat in %s, %s' % (b, {'furnished': 'furnished', 'semi_furnished': 'semi-furnished', 'unfurnished': 'unfurnished'}[furn], s['loc'], city)
            occ = b + 1; area = {1: 600, 2: 1100, 3: 1650}[b] + rnd.randint(-50, 200)
            deposit = rent * (2 if city != 'Bengaluru' else 6)
            maint = rnd.choice([1500, 2000, 2500, 3000]); brok = rent if s['listed_by'] == 'broker' else 0
            intent = 'whole_flat'; rentable = 'entire'; cfg = '%dbhk' % b
        elif s['kind'] == 'pg':
            rent = int(round((7500 + rnd.randint(0, 3500)) * mult / 500.0) * 500)
            ptype = 'pg'; furn = 'furnished'; occ = 3; area = None; deposit = rent; maint = 0; brok = 0
            title = '%s, %s' % (x['biz'], s['loc']); intent = 'pg'; rentable = 'double'; cfg = None; b = None
        else:
            rent = int(round((x['budget'][1] - 1000) / 500.0) * 500)
            ptype = 'room_in_2bhk'; furn = 'furnished'; occ = 1; area = 1050; deposit = rent * 2; maint = 1000; brok = 0
            title = 'Private room in a 2BHK, %s' % s['loc']; intent = 'room'; rentable = 'single'; cfg = '2bhk'; b = 2
        floor = rnd.randint(1, 9); total = floor + rnd.randint(2, 8)
        pref = {'pg': [], 'room': []}.get(s['kind'], rnd.choice([['family'], ['family', 'bachelors'], ['any']]))
        if s['kind'] == 'pg': pref = ['female'] if s['pg_for'] == 'girls' else (['bachelors'] if s['pg_for'] == 'boys' else ['any'])
        if s['kind'] == 'room': pref = ['female'] if g == 'woman' else ['bachelors']
        avail = (TODAY + datetime.timedelta(days=rnd.choice([5, 12, 20, 30]))).isoformat()
        sql.append('-- listing: ' + title)
        sql.append("""insert into public.properties (id, host_user_id, title, locality, city, address_visibility, property_type, furnishing, rent_inr, deposit_inr, brokerage_inr, maintenance_inr, status, occupancy_max, available_from, published_at, published_until, area_sqft, preferred_tenants, parking, pets_allowed, non_veg_allowed, gated_society, floor_no, total_floors, approx_latitude, approx_longitude, listed_by, brokerage_terms, listing_verified, bedroom_privacy)
values (%s, %s, %s, %s, %s, 'after_visit_accept', %s, %s, %s, %s, %s, %s, 'published', %s, %s, now(), now() + interval '60 days', %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, false, %s)
on conflict (id) do update set title=excluded.title, locality=excluded.locality, city=excluded.city, property_type=excluded.property_type, furnishing=excluded.furnishing, rent_inr=excluded.rent_inr, deposit_inr=excluded.deposit_inr, brokerage_inr=excluded.brokerage_inr, maintenance_inr=excluded.maintenance_inr, status='published', occupancy_max=excluded.occupancy_max, available_from=excluded.available_from, published_until=excluded.published_until, area_sqft=excluded.area_sqft, preferred_tenants=excluded.preferred_tenants, parking=excluded.parking, pets_allowed=excluded.pets_allowed, non_veg_allowed=excluded.non_veg_allowed, gated_society=excluded.gated_society, floor_no=excluded.floor_no, total_floors=excluded.total_floors, approx_latitude=excluded.approx_latitude, approx_longitude=excluded.approx_longitude, listed_by=excluded.listed_by, brokerage_terms=excluded.brokerage_terms, bedroom_privacy=excluded.bedroom_privacy, updated_at=now();""" % (
            q(pid), q(u), q(title), q(s['loc']), q(city), q(ptype), q(furn), rent, deposit, brok, maint, occ, q(avail), q(area), q(pref),
            q(True), q(rnd.choice([False, True]) if s['kind'] == 'flat' else False), q(city != 'Ahmedabad' or rnd.choice([True, False])), q(bool(s['kind'] == 'flat' and rnd.choice([True, True, False]))),
            floor, total, lat, lng, q(s['listed_by']), q('One month rent as brokerage' if brok else None), q('private' if s['kind'] == 'room' else None)))
        sql.append("""insert into public.property_private_details (property_id, address_line, landmark, latitude, longitude, flat_no) values (%s, %s, %s, %s, %s, %s)
on conflict (property_id) do update set address_line=excluded.address_line, landmark=excluded.landmark, latitude=excluded.latitude, longitude=excluded.longitude, flat_no=excluded.flat_no, updated_at=now();""" % (
            q(pid), q('%s, %s, %s' % (tower, road, s['loc'])), q(landmark), lat, lng, q('%s-%d0%d' % (rnd.choice('ABCD'), floor, rnd.randint(1, 4)))))
        feats = {
          'wizard:intent': intent, 'wizard:tower': tower, 'wizard:kind': 'apartment', 'wizard:rentable': rentable,
          'wizard:parking': rnd.choice(['car', 'bike', 'car']), 'wizard:age': str(rnd.randint(2, 12)), 'wizard:wc': 'separate' if s['kind'] != 'pg' else 'shared',
          'wizard:water': rnd.choice(['municipal', 'municipal', 'borewell']), 'wizard:hours': '24 hours', 'wizard:pets': 'no', 'wizard:smoking': 'no',
          'wizard:schedule': 'flexible', 'wizard:guests': 'yes' if s['kind'] != 'pg' else 'no', 'wizard:drinking': 'no', 'wizard:nonveg': 'no' if city == 'Ahmedabad' else 'yes',
          'wizard:partying': 'no', 'wizard:suitable': 'family' if pref == ['family'] else ('bachelors,couple' if s['kind'] != 'pg' else 'bachelors'), 'wizard:gender': 'any' if s['kind'] == 'flat' else ('female' if pref == ['female'] else 'any'),
          'wizard:occupation': 'any', 'wizard:cook': 'yes' if s['kind'] == 'pg' else rnd.choice(['yes', 'no']), 'wizard:maid': rnd.choice(['yes', 'no']) if s['kind'] != 'pg' else 'yes',
          'wizard:possession': datetime.date.fromisoformat(avail).strftime('%-d %b %Y'), 'wizard:poster': s['listed_by'] if s['listed_by'] != 'host' else 'owner', 'wizard:pin': pin,
          'wizard:highlights': rnd.choice(['24 hours', 'Lift', 'Power backup']),
          'amenity:wifi': 'yes', 'amenity:fridge': 'yes', 'amenity:fans': 'yes',
        }
        if cfg: feats['wizard:config'] = cfg
        if furn != 'unfurnished': feats['amenity:ac'] = 'yes'
        if s['kind'] == 'pg':
            single = int(round(rent * 1.35 / 500.0) * 500); triple = int(round(rent * 0.8 / 500.0) * 500)
            feats['wizard:pg'] = json.dumps({'single': str(single), 'double': str(rent), 'triple': str(triple), 'meals': True, 'gender': {'boys': 'boys', 'girls': 'girls'}.get(s['pg_for'], 'coliving'), 'curfew': '22:30', 'rules': 'No smoking or alcohol inside. Visitors in the common area till 8 PM.'})
        feats.update(near_rows(city))
        for k, v in feats.items():
            sql.append("insert into public.property_features (property_id, feature_key, value) values (%s, %s, %s) on conflict (property_id, feature_key) do update set value=excluded.value;" % (q(pid), q(k), q(v)))
        order = ['bedroom', 'living', 'kitchen', 'bathroom', rnd.choice(['exterior', 'other', 'living'])]
        if s['kind'] == 'flat' and b and b >= 2: order.insert(1, 'bedroom')
        used = set()
        for n, t in enumerate(order):
            pool = [p for p in PH[t] if p not in used]
            pick = pool[(i * 3 + li * 5 + n) % len(pool)]; used.add(pick)
            src = ('assets/photos/%s.jpg' % pick[2:]) if pick.startswith('A:') else ('int/%s.jpg' % pick[2:])
            path = '%s/%s/%02d.jpg' % (u, pid, n + 1)
            manifest.append(dict(user_id=u, email=email, bucket='listing-photos', path=path, src=src))
            sql.append("""insert into public.property_photos (id, property_id, storage_path, sort_order, photo_type, moderation_status) values (%s, %s, %s, %d, %s, 'approved')
on conflict (id) do update set storage_path=excluded.storage_path, sort_order=excluded.sort_order, photo_type=excluded.photo_type, moderation_status='approved', updated_at=now();""" % (
                q(uid('photo', pid, n)), q(pid), q(path), n, q(t)))
        people[-1].setdefault('listings', []).append(title)

header = """-- HOMIZI demo dataset (generated by supabase/dummy/generate_demo.py). DATA ONLY, idempotent upserts.
-- %d demo people, emails *.demo@homizi.test. Password hash placeholder __DEMO_PW_HASH__ is filled by apply_demo.py.
-- Photos: free-licence Unsplash images (see supabase/dummy/README.md), uploaded by upload_photos.py.
begin;
""" % len(P)
with open(os.path.join(HERE, 'demo_data.sql'), 'w') as f:
    f.write(header + '\n'.join(sql) + '\ncommit;\n')
with open(os.path.join(HERE, 'photo_manifest.json'), 'w') as f:
    json.dump(manifest, f, indent=1)
with open(os.path.join(HERE, 'demo_people.json'), 'w') as f:
    json.dump(people, f, indent=1)
print(len(P), 'people', sum(1 for m in manifest if m['bucket'] == 'listing-photos'), 'listing photos', sum(len(p.get('listings', [])) for p in people), 'listings', len(sql), 'statements')
