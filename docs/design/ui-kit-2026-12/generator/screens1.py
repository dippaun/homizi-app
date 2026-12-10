from kit import *

S = []  # (row, file, board title, html)


def add(row, f, t, h):
    S.append((row, f, t, h))


# ───────────── A · Start & sign in ─────────────
add("A", "A1-Splash.dc.html", "Splash", page("Splash", f"""
<div style="height:844px;position:relative">
<img class="kb" src="{IMG['living2']}" alt="" style="position:absolute;inset:0;width:100%;height:100%;object-fit:cover">
<div style="position:absolute;inset:0;background:linear-gradient(to bottom,rgba(255,241,230,.1),rgba(255,241,230,.2) 45%,rgba(255,236,228,.97) 78%)"></div>
<div style="position:absolute;left:24px;right:24px;bottom:70px;display:flex;flex-direction:column;gap:14px">
{wordmark(size=44)}
<p class="h1 fu" style="font-size:36px">Find a home that <span class="it">fits</span> your life.</p>
<p class="sub fu">Rooms, flats, PGs and flatmates across India, ranked by what matters to you.</p>
<div class="bar" style="width:120px;margin-top:6px"><i style="width:65%"></i></div>
</div></div>""", blobs=False))

add("A", "A2-Welcome.dc.html", "Welcome · pick a path", page("Welcome", hero_photo(IMG['balcony'], 380,
    top=f'<div class="row" style="justify-content:space-between">{wordmark()}<a href="A3-Login.dc.html" class="g" style="height:40px;padding:0 16px;border-radius:20px;display:flex;align-items:center;font-size:13px;font-weight:700">Sign in</a></div>') +
    stack(
        f'<p class="h1 fu">Rent smarter. <span class="it">Live better.</span></p>',
        '<p class="sub">Tell us what you need once. We match homes, owners and flatmates to it.</p>',
        menu_row("search", "I'm looking for a place", "Rooms, flats, PGs and flatmates", "A3-Login.dc.html"),
        menu_row("building", "I want to list a property", "Owner, PG owner or shared room", "J1-PostChooser.dc.html"),
        menu_row("key", "I'm a property partner", "Brokers and agencies", "K1-BrokerRegister.dc.html"),
        '<p class="sub" style="font-size:12px;text-align:center">By continuing you agree to the <a href="H8-Legal.dc.html" style="color:#172033;font-weight:700">Terms</a> and <a href="H8-Legal.dc.html" style="color:#172033;font-weight:700">Privacy Policy</a>.</p>',
        pad="0 16px 40px", gap=10)))

add("A", "A3-Login.dc.html", "Sign in · phone or email", page("Sign in", topbar("", "A2-Welcome.dc.html") + stack(
    f'<p class="h1 fu">Welcome <span class="it">home.</span></p>',
    '<p class="sub">Sign in or create an account. We send a 6-digit code, no password.</p>',
    '<div class="g" style="display:grid;grid-template-columns:1fr 1fr;padding:4px;border-radius:22px;height:44px;box-sizing:border-box"><span style="border-radius:18px;background:#172033;color:#fff;display:flex;align-items:center;justify-content:center;font-weight:700;font-size:13.5px">Phone</span><span style="display:flex;align-items:center;justify-content:center;font-weight:700;font-size:13.5px;color:#5B6475">Email</span></div>',
    field("Mobile number", "+91  98765 43210", icon="phone"),
    '<div class="row" style="gap:10px"><span style="flex:1;height:1px;background:rgba(23,32,51,.1)"></span><span class="sub" style="font-size:12px">or</span><span style="flex:1;height:1px;background:rgba(23,32,51,.1)"></span></div>',
    f'<a href="A4-Otp.dc.html" class="g ghost" style="height:54px;border-radius:27px"><span style="font-weight:800;color:#4285F4">G</span> Continue with Google</a>',
    '<a href="A3-Login.dc.html" class="sub" style="text-align:center;font-weight:700;color:#172033">I already have an account</a>',
    pad="8px 16px 140px") + "", bottom("Get code", "A4-Otp.dc.html", note="Standard SMS rates may apply.")))

otp_boxes = "".join(f'<span class="g" style="width:46px;height:56px;border-radius:16px;display:flex;align-items:center;justify-content:center;font-size:22px;font-weight:800">{d}</span>' for d in "4821  ")
add("A", "A4-Otp.dc.html", "Enter the code", page("Code", topbar("", "A3-Login.dc.html") + stack(
    '<p class="h1 fu">Enter the <span class="it">code</span></p>',
    '<p class="sub">Sent to +91 98765 43210. <a href="A3-Login.dc.html" style="color:#F75620;font-weight:700">Change</a></p>',
    f'<div class="row" style="justify-content:space-between">{otp_boxes}</div>',
    '<p class="sub" style="font-size:13px">Resend code in <b style="color:#172033">0:24</b></p>',
    pad="8px 16px 140px"), bottom("Verify", "A5-Role.dc.html")))

roles = [("search", "Tenant", "Find a room, flat or PG", True), ("people", "Flatmate", "Find people to share with", False),
         ("building", "Owner", "Rent out your property", False), ("key", "Property partner", "Broker or agency", False),
         ("home", "PG owner", "Fill beds in your PG", False)]
role_rows = "".join(
    f'<div class="{"gs" if not on else ""} card row" style="padding:14px;{"background:#172033;color:#fff" if on else ""}">'
    f'<span class="g ib" style="width:42px;height:42px">{ico(i, 20, ORANGE)}</span><div style="flex:1"><p class="h3" style="color:{"#fff" if on else INK}">{n}</p>'
    f'<p class="sub" style="font-size:12.5px;color:{"rgba(255,255,255,.75)" if on else SOFT}">{d}</p></div>'
    f'<span style="width:24px;height:24px;border-radius:12px;border:2px solid {DEEP if on else "rgba(23,32,51,.2)"};background:{DEEP if on else "transparent"};display:flex;align-items:center;justify-content:center">{ico("check", 14, "#FFFFFF", 3) if on else ""}</span></div>'
    for i, n, d, on in roles)
add("A", "A5-Role.dc.html", "Who are you here as?", page("Role", topbar("", "A4-Otp.dc.html") + stepper(1, 3, "Your role") + stack(
    '<p class="h1 fu">What brings you <span class="it">here?</span></p>',
    '<p class="sub">Pick one now. You can switch roles later in Profile.</p>', role_rows, gap=10), bottom("Continue", "A6-About.dc.html")))

add("A", "A6-About.dc.html", "About you · basics", page("About you", topbar("", "A5-Role.dc.html") + stepper(2, 3, "About you") + stack(
    '<p class="h1 fu">A little about <span class="it">you</span></p>',
    '<div class="row" style="gap:14px"><span class="av" style="width:72px;height:72px;border-radius:36px;font-size:22px">AS</span><a href="#" class="g" style="height:40px;padding:0 14px;border-radius:20px;display:flex;align-items:center;gap:6px;font-size:13px;font-weight:700">' + ico("camera", 16, ORANGE) + 'Add photo</a></div>',
    field("Full name", "Ananya Sharma"), field("Email", "ananya.sharma@gmail.com", icon="mail"),
    q("Gender", ["Woman", "Man", "Non-binary", "Prefer not to say"], on=(0,)),
    q("Age group", ["18–21", "22–25", "26–30", "31–35", "36+"], on=(2,)),
    q("Occupation", ["Working professional", "Student", "Self-employed", "Other"], on=(0,)),
    field("City", "Pune", icon="pin")), bottom("Continue", "A7-Office.dc.html")))

add("A", "A7-Office.dc.html", "Your office · commute", page("Office", topbar("", "A6-About.dc.html") + stepper(3, 3, "Office") + stack(
    '<p class="h1 fu">Where do you <span class="it">work?</span></p>',
    '<p class="sub">We show travel time from every home to your office.</p>',
    field("Office, company or area", "Infosys Phase 1, Hinjewadi", icon="building"),
    card('<div class="row"><span class="g ib" style="width:40px;height:40px">' + ico("map", 18, ORANGE) + '</span><div style="flex:1"><p class="h3">Infosys Phase 1</p><p class="sub" style="font-size:12.5px">Rajiv Gandhi Infotech Park, Hinjewadi, Pune</p></div>' + ico("check", 20, ORANGE, 2.6) + '</div>'),
    q("How do you usually travel?", ["Two-wheeler", "Car", "Metro / bus", "Office cab", "Walk"], on=(0,)),
    q("Longest commute you'll accept", ["15 min", "30 min", "45 min", "1 hour"], on=(1,)),
    q("Days in office", ["Every day", "Hybrid", "Work from home"], on=(1,))), bottom("Finish", "A8-Ready.dc.html", "Skip for now", "A8-Ready.dc.html")))

add("A", "A8-Ready.dc.html", "Account ready · confirmation", page("Ready", done("You're", "all set.",
    "Ananya, your account is ready. Set what matters to you and we'll rank homes for you.",
    "Set my priorities", "C1-Priorities.dc.html", "Start browsing", "B1-Home.dc.html")))

# ───────────── B · Browse ─────────────
from screens_home import add_home
add_home(add)

res = "".join(listing_card(*x) for x in [
    (IMG['bed'], "Private room in 3BHK", "Baner · 18 min", "₹13,500", "92%", "B7-Listing.dc.html", ("Furnished",)),
    (IMG['living'], "Bright 2BHK", "Baner · 15 min", "₹26,000", "88%", "B7-Listing.dc.html", ("Owner",)),
    (IMG['bed2'], "Women's PG with meals", "Kothrud · 30 min", "₹9,500", "83%", "B7-Listing.dc.html", ("PG",), "/bed")])
add("B", "B2-Results.dc.html", "Search results · list", page("Results",
    topbar("24 homes for you", "B6-Search.dc.html", f'<a href="B4-Map.dc.html" class="g ib" aria-label="Map">{ico("map",18)}</a>', "Baner, Pune · ₹10k–₹30k") +
    '<div class="ns" style="display:flex;gap:8px;overflow-x:auto;padding:6px 16px 4px"><a href="B3-Filters.dc.html" class="chip on" style="flex:none">' + ico("list", 14) + 'Filters · 4</a><span class="chip" style="flex:none">Best fit</span><span class="chip" style="flex:none">Rooms</span><span class="chip" style="flex:none">Under ₹15k</span><span class="chip" style="flex:none">Furnished</span></div>' +
    stack(res, gap=14, pad="10px 16px 110px"), nav("search")))

add("B", "B3-Filters.dc.html", "Filters", page("Filters", topbar("Filters", "B2-Results.dc.html", '<a href="#" class="sub" style="font-weight:700;color:#172033">Clear</a>') + stack(
    card('<p class="h3">Monthly budget</p><div class="row" style="justify-content:space-between"><span style="font-size:22px;font-weight:800">₹10,000 – ₹30,000</span></div><div style="position:relative;height:28px"><div class="bar" style="position:absolute;top:10px;left:0;right:0"><i style="width:60%;margin-left:15%"></i></div><span style="position:absolute;left:15%;top:2px;width:24px;height:24px;border-radius:12px;background:#fff;box-shadow:0 2px 8px rgba(0,0,0,.2)"></span><span style="position:absolute;left:72%;top:2px;width:24px;height:24px;border-radius:12px;background:#fff;box-shadow:0 2px 8px rgba(0,0,0,.2)"></span></div>'),
    q("Property type", ["Private room", "Shared room", "1RK", "1BHK", "2BHK", "3BHK", "PG", "Studio"], on=(0, 4)),
    q("Furnishing", ["Furnished", "Semi-furnished", "Unfurnished", "Any"], on=(0,)),
    q("Listed by", ["Owner", "Property partner", "Any"], on=(2,)),
    q("Available from", ["Immediately", "Within 15 days", "Within 30 days", "Pick a date"], on=(1,)),
    q("Suitable for", ["Working professionals", "Students", "Families", "Women", "Men"], on=(0,)),
    q("Amenities", ["Wi-Fi", "AC", "Washing machine", "Parking", "Power backup", "Lift", "Gym", "Security"], on=(0, 2)),
    q("Verified only", ["Verified owners", "Verified photos"], on=(0,))), bottom("Show 24 homes", "B2-Results.dc.html")))

pins = "".join(f'<span class="gs" style="position:absolute;left:{x}px;top:{y}px;padding:6px 10px;border-radius:14px;font-size:12px;font-weight:800;{"background:#172033;color:#fff" if a else ""}">{p}</span>' for x, y, p, a in [(60, 220, "₹13.5k", True), (220, 180, "₹26k", False), (150, 330, "₹9.5k", False), (260, 300, "₹18k", False), (90, 420, "₹14k", False)])
add("B", "B4-Map.dc.html", "Map view", page("Map", f"""<div style="height:844px;position:relative;background:linear-gradient(160deg,#F3EEE6,#EDE6F4)">
<svg width="390" height="844" style="position:absolute;inset:0;opacity:.55"><path d="M-10 260 C 120 230, 220 320, 400 280" stroke="#fff" stroke-width="16" fill="none"/><path d="M120 -10 C 140 200, 90 500, 160 860" stroke="#fff" stroke-width="12" fill="none"/><path d="M-10 560 C 150 520, 260 600, 400 540" stroke="#fff" stroke-width="10" fill="none"/><circle cx="300" cy="140" r="60" fill="#D9EBD9"/></svg>
{pins}
<span style="position:absolute;left:280px;top:110px" class="g ib">{ico('building',18,ORANGE)}</span>
<div style="position:absolute;left:14px;right:14px;top:14px" class="row">{back('B2-Results.dc.html')}<div class="g field" style="flex:1;height:44px;border-radius:22px">{ico('search',16,SOFT)}<span class="ph" style="font-size:14px">Baner, Pune</span></div></div>
<div style="position:absolute;left:12px;right:12px;bottom:96px">{listing_card(IMG['bed'],'Private room in 3BHK','Baner · 18 min to office','₹13,500','92%',height=250)}</div>
</div>""", nav("search"), blobs=False))

add("B", "B5-Office.dc.html", "Commute to office", page("Commute", topbar("Commute", "B7-Listing.dc.html", sub="Private room in 3BHK, Baner") + stack(
    card(f'<div class="row" style="justify-content:space-between"><div><p class="lab">To Infosys Phase 1</p><p class="h1" style="font-size:40px">18 <span class="it">min</span></p></div><span class="g ib" style="width:56px;height:56px">{ico("map",24,ORANGE)}</span></div><div style="height:150px;border-radius:18px;background:linear-gradient(160deg,#F3EEE6,#EDE6F4);position:relative;overflow:hidden"><svg width="100%" height="150"><path d="M30 120 C 120 100, 160 40, 320 30" stroke="#F75620" stroke-width="4" stroke-dasharray="8 6" fill="none"/><circle cx="30" cy="120" r="8" fill="#172033"/><circle cx="320" cy="30" r="8" fill="#F75620"/></svg></div>'),
    card("".join(f'<div class="li"><span class="g ib" style="width:40px;height:40px">{ico(i,18,ORANGE)}</span><div style="flex:1"><p class="h3" style="font-size:15px">{m}</p><p class="sub" style="font-size:12.5px">{d}</p></div><span style="font-weight:800">{t}</span></div>' for i, m, d, t in [("key", "Two-wheeler", "7.2 km via Baner Rd", "18 min"), ("building", "Car", "Peak hour traffic", "26 min"), ("map", "Metro + walk", "Line 3, Balewadi", "34 min")]), gap=0),
    card('<p class="h3">Nearby</p>' + chips(["Metro · 1.1 km", "Hospital · 900 m", "Supermarket · 300 m", "Gym · 450 m", "School · 1.4 km"])),
    q("Save this office for every search?", ["Yes, save it", "Just this time"], on=(0,))), bottom("Back to the home", "B7-Listing.dc.html")))

add("B", "B6-Search.dc.html", "Search · type a place", page("Search", topbar("", "B1-Home.dc.html") + stack(
    '<div class="g field" style="border-radius:27px">' + ico("search", 18, ORANGE) + '<span style="flex:1">Baner</span>' + ico("x", 16, SOFT) + '</div>',
    card('<p class="lab">Places</p>' + "".join(menu_row("pin", p, s, "B2-Results.dc.html") for p, s in [("Baner", "Pune, Maharashtra"), ("Baner Road", "Baner, Pune"), ("Balewadi High Street", "Balewadi, Pune")]), gap=0),
    card('<p class="lab">Your office</p>' + menu_row("building", "Near Infosys Phase 1", "Homes within 30 min", "B2-Results.dc.html"), gap=0),
    card('<p class="lab">Recent</p>' + chips(["Wakad · 1BHK", "Aundh · PG", "Kothrud · under ₹15k"])),
    card(f'<a href="D1-SearchStep1.dc.html" class="row"><span class="g ib">{ico("spark",18,ORANGE)}</span><div style="flex:1"><p class="h3">Guided search</p><p class="sub" style="font-size:12.5px">Answer 5 short steps for your best matches</p></div>{ico("chev",18,SOFT)}</a>')), nav("search")))
