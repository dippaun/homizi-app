from kit import *

S = []


def add(row, f, t, h):
    S.append((row, f, t, h))


# ───────────── H · Profile, verification & settings ─────────────
add("H", "H1-Profile.dc.html", "Profile", page("Profile", hero_photo(IMG['balcony'], 220, top=f'<div class="row" style="justify-content:flex-end"><a href="H6-Settings.dc.html" class="g ib">{ico("gear",18)}</a></div>') + stack(
    '<div class="row" style="margin-top:-70px;gap:14px;position:relative"><span class="av" style="width:92px;height:92px;border-radius:46px;font-size:28px;border:4px solid #fff">AS</span></div>',
    '<div class="row" style="gap:8px"><p class="h1" style="font-size:28px">Ananya Sharma</p><span class="tag k">Verified</span></div>',
    '<p class="sub">Tenant · Product analyst · Pune</p>',
    card('<div class="row" style="justify-content:space-between"><p class="h3">Profile strength</p><b style="color:#F75620">80%</b></div><div class="bar"><i style="width:80%"></i></div><p class="sub" style="font-size:12.5px">Add salary slips to reach 100%.</p>'),
    '<div class="g" style="display:grid;grid-template-columns:1fr 1fr;padding:4px;border-radius:22px;height:44px;box-sizing:border-box"><span style="border-radius:18px;background:#172033;color:#fff;display:flex;align-items:center;justify-content:center;font-weight:700;font-size:13px">Tenant</span><a href="J5-HostHome.dc.html" style="display:flex;align-items:center;justify-content:center;font-weight:700;font-size:13px;color:#5B6475">Switch to owner</a></div>',
    card("".join(menu_row(i, n, s, h) for i, n, s, h in [
        ("user", "Edit profile", "Name, photo, work, about", "H2-EditProfile.dc.html"), ("shield", "Verification", "Aadhaar via Digio, phone, email", "H3-Verify.dc.html"),
        ("spark", "My priorities", "Budget, commute, areas", "C1-Priorities.dc.html"), ("people", "Roomie answers", "Habits and sharing", "F3-Ask1.dc.html"),
        ("heart", "Likes", "6 sent, 3 received", "G1-Likes.dc.html"), ("home", "Saved homes", "3 homes", "G2-Saved.dc.html"),
        ("search", "Saved searches", "2 searches", "G3-SavedSearches.dc.html"), ("cal", "My visits", "1 upcoming", "E5-Visit.dc.html"),
        ("tool", "Rent tools", "Receipts, split, agreement", "I1-Tools.dc.html"), ("rupee", "Payments", "Demo gateway", "I7-Pay.dc.html"),
        ("help", "Help & support", "FAQs and contact", "H7-Help.dc.html")]), gap=0),
    pad="0 16px 110px"), nav("user")))

add("H", "H2-EditProfile.dc.html", "Edit profile", page("Edit profile", topbar("Edit profile", "H1-Profile.dc.html") + stack(
    '<div class="row" style="gap:14px"><span class="av" style="width:72px;height:72px;border-radius:36px;font-size:22px">AS</span><a href="#" class="g" style="height:40px;padding:0 14px;border-radius:20px;display:flex;align-items:center;gap:6px;font-size:13px;font-weight:700">' + ico("camera", 16, ORANGE) + 'Change photo</a></div>',
    field("Full name", "Ananya Sharma"), field("Work", "Product analyst at Persistent Systems", icon="building"),
    field("Office", "Infosys Phase 1, Hinjewadi", icon="pin"),
    card('<p class="lab">About me</p><p style="margin:0;font-size:14.5px;line-height:1.5">Early riser, vegetarian, love long runs and quiet evenings. Looking for a calm, tidy home near work.</p>'),
    q("Languages", ["Hindi", "English", "Marathi", "Gujarati"], on=(0, 1)),
    q("Show my profile to", ["Owners and flatmates", "Only people I like"], on=(0,))), bottom("Save changes", "H1-Profile.dc.html")))

add("H", "H3-Verify.dc.html", "Verification", page("Verify", topbar("Verification", "H1-Profile.dc.html") + stack(
    '<p class="h1 fu" style="font-size:26px">Get the <span class="it">verified</span> tag</p>',
    '<p class="sub">Verified people get replies up to 3× faster.</p>',
    card("".join(f'<div class="li"><span class="g ib" style="width:40px;height:40px">{ico(i,18,ORANGE)}</span><div style="flex:1"><p class="h3" style="font-size:15px">{n}</p><p class="sub" style="font-size:12.5px">{s}</p></div><span class="tag {c}">{t}</span></div>' for i, n, s, t, c in [
        ("phone", "Phone", "+91 98765 43210", "Done", "k"), ("mail", "Email", "ananya.sharma@gmail.com", "Done", "k"),
        ("shield", "Aadhaar", "Live check through Digio", "Start", "o"), ("building", "Work email", "Confirms where you work", "Optional", "")]), gap=0),
    card(f'<div class="row">{ico("shield",20,ORANGE)}<p class="sub" style="font-size:13px;flex:1">Aadhaar runs only through Digio. Homizi never sees or stores your Aadhaar number.</p></div>')),
    bottom("Verify Aadhaar with Digio", "H4-VerifyDone.dc.html")))

add("H", "H4-VerifyDone.dc.html", "Verified · confirmation", page("Verified", done("You're", "verified.",
    "Your profile now shows the verified tag to owners and flatmates.", "Back to profile", "H1-Profile.dc.html", icon="shield")))

add("H", "H5-More.dc.html", "More", page("More", topbar("More", "H1-Profile.dc.html") + stack(
    f'<a href="J1-PostChooser.dc.html" class="gs card row" style="padding:18px"><span class="ring" style="width:54px;height:54px;border-radius:27px">{ico("plus",24,"#FFFFFF",2.6)}</span><div style="flex:1"><p class="h2">Post a property</p><p class="sub" style="font-size:13px">Free for owners. No brokerage.</p></div>{ico("chev",18,SOFT)}</a>',
    card("".join(menu_row(i, n, s, h) for i, n, s, h in [("building", "For owners", "How Homizi works for owners", "J5-HostHome.dc.html"), ("key", "Become a property partner", "For brokers and agencies", "K1-BrokerRegister.dc.html"),
        ("home", "PG owners", "Fill beds faster", "L1-PgSetup.dc.html"), ("tool", "Rent tools", "Receipts, split, agreement", "I1-Tools.dc.html"),
        ("help", "Help & FAQs", "", "H7-Help.dc.html"), ("doc", "About Homizi", "Version 1.0", "H8-Legal.dc.html")]), gap=0))))

add("H", "H6-Settings.dc.html", "Settings", page("Settings", topbar("Settings", "H1-Profile.dc.html") + stack(
    '<p class="lab">Notifications</p>',
    card("".join(f'<div class="li"><div style="flex:1"><p class="h3" style="font-size:15px">{n}</p><p class="sub" style="font-size:12.5px">{s}</p></div><span class="sw {o}"></span></div>' for n, s, o in [
        ("New matches", "When homes fit your search", ""), ("Messages", "Chats from owners and flatmates", ""), ("Visit reminders", "An hour before", ""), ("Offers and tips", "Now and then", "off")]), gap=0),
    '<p class="lab">App</p>',
    card(menu_row("spark", "Language", "English", "#") + menu_row("eye", "Privacy", "Who sees my profile", "#") + menu_row("doc", "Terms & privacy policy", "", "H8-Legal.dc.html"), gap=0),
    '<p class="lab">Account</p>',
    card(menu_row("logout", "Sign out", "", "A2-Welcome.dc.html") + f'<a href="H9-Delete.dc.html" class="li"><span class="g ib" style="width:40px;height:40px">{ico("trash",18,"#B42318")}</span><p class="h3" style="font-size:15px;color:#B42318;flex:1">Delete account</p></a>', gap=0))))

faqs = ["How does Homizi rank homes?", "Is there any brokerage?", "When is my phone number shown?", "How do I verify with Aadhaar?", "How do I report a listing?", "How do I delete my account?"]
add("H", "H7-Help.dc.html", "Help & support", page("Help", topbar("Help", "H1-Profile.dc.html") + stack(
    '<p class="h1 fu" style="font-size:28px">How can we <span class="it">help?</span></p>',
    '<div class="g field" style="border-radius:27px">' + ico("search", 18, ORANGE) + '<span class="ph">Search help</span></div>',
    card("".join(f'<div class="li"><p class="h3" style="font-size:15px;flex:1">{x}</p>{ico("chev",18,SOFT)}</div>' for x in faqs), gap=0),
    card('<p class="h3">Still stuck?</p><p class="sub" style="font-size:13px">We reply within a working day.</p><div class="row" style="gap:10px"><a href="#" class="cta2" style="flex:1;height:46px">Chat with us</a><a href="#" class="g ghost" style="flex:1;height:46px;border-radius:23px">Email</a></div>'))))

add("H", "H8-Legal.dc.html", "Terms & privacy", page("Legal", topbar("Terms & privacy", "H6-Settings.dc.html") + stack(
    '<div class="g" style="display:grid;grid-template-columns:1fr 1fr;padding:4px;border-radius:22px;height:44px;box-sizing:border-box"><span style="border-radius:18px;background:#172033;color:#fff;display:flex;align-items:center;justify-content:center;font-weight:700;font-size:13px">Terms</span><span style="display:flex;align-items:center;justify-content:center;font-weight:700;font-size:13px;color:#5B6475">Privacy</span></div>',
    card('<p class="lab">Updated 11 October 2026</p>' + "".join(f'<p class="h3">{h}</p><p class="sub" style="font-size:13.5px">{t}</p>' for h, t in [
        ("1. Using Homizi", "Homizi helps you find rental homes and flatmates. You must be 18 or older and give true information."),
        ("2. Listings", "Owners and partners are responsible for what they post. We may remove listings that break these terms."),
        ("3. Payments", "Payments in the app run on a demo gateway while Homizi is in testing. No real money moves."),
        ("4. Your data", "We share your phone number only when you agree. Read the Privacy tab for details.")])))))

add("H", "H9-Delete.dc.html", "Delete account", page("Delete", topbar("Delete account", "H6-Settings.dc.html") + stack(
    '<p class="h1 fu" style="font-size:26px">We\'re sorry to see you <span class="it">go</span></p>',
    '<p class="sub">Deleting removes your profile, likes, chats and saved searches. This can\'t be undone.</p>',
    q("Why are you leaving?", ["Found a home", "Found it elsewhere", "Too few homes", "Privacy worries", "Other"], on=(0,)),
    field("Type DELETE to confirm", "DELETE")),
    '<div style="position:absolute;left:0;right:0;bottom:0;padding:12px 16px 18px;display:flex;flex-direction:column;gap:8px"><a href="H10-Deleted.dc.html" class="cta" style="background:#B42318;color:#fff;box-shadow:none">Delete my account</a><a href="H6-Settings.dc.html" class="ghost">Keep my account</a></div>'))

add("H", "H10-Deleted.dc.html", "Account deleted · confirmation", page("Deleted", done("Account", "deleted.",
    "Your data will be fully removed within 30 days. Thanks for trying Homizi.", "Back to start", "A2-Welcome.dc.html", icon="check")))

# ───────────── I · Rent tools ─────────────
tools = [("doc", "Rent receipt", "Make a receipt for HRA", "I2-Receipt.dc.html"), ("people", "Rent split", "Split rent and bills", "I3-Split.dc.html"),
         ("doc", "Rent agreement", "Draft an 11-month agreement", "I4-Agreement.dc.html"), ("check", "Move-in checklist", "Note what's in the flat", "I5-Checklist.dc.html"),
         ("rupee", "Deposit tracker", "Track your deposit refund", "I6-Deposit.dc.html"), ("spark", "Smart move", "Plan packers and dates", "I5-Checklist.dc.html")]
tool_tiles = "".join(f'<a href="{h}" class="gs card press" style="display:flex;flex-direction:column;gap:10px;padding:16px"><span class="g ib" style="width:44px;height:44px">{ico(i,20,ORANGE)}</span><p class="h3">{n}</p><p class="sub" style="font-size:12.5px">{s}</p></a>' for i, n, s, h in tools)
add("I", "I1-Tools.dc.html", "Rent tools", page("Tools", topbar("Rent tools", "H1-Profile.dc.html") + stack(
    '<p class="h1 fu" style="font-size:28px">Renting, made <span class="it">simple</span></p>',
    f'<div style="display:grid;grid-template-columns:1fr 1fr;gap:12px">{tool_tiles}</div>')))

add("I", "I2-Receipt.dc.html", "Rent receipt", page("Receipt", topbar("Rent receipt", "I1-Tools.dc.html") + stack(
    field("Tenant name", "Ananya Sharma"), field("Owner name", "Rajesh Kulkarni"), field("Owner PAN (if rent is over ₹1 lakh a year)", "ABCDE1234F"),
    field("Property address", "Flat 302, Sai Residency, Baner, Pune", icon="pin"), field("Monthly rent", "₹13,500", icon="rupee"),
    q("Months", ["Jan", "Feb", "Mar", "Apr", "May", "Jun"], on=(0, 1, 2)), q("Paid by", ["UPI", "Bank transfer", "Cash", "Cheque"], on=(0,))),
    bottom("Make 3 receipts (PDF)", "I8-ToolDone.dc.html")))

add("I", "I3-Split.dc.html", "Rent split", page("Split", topbar("Rent split", "I1-Tools.dc.html") + stack(
    card('<p class="lab">This month</p><p class="h1" style="font-size:40px">₹38,600</p><p class="sub" style="font-size:13px">Rent ₹36,000 · Electricity ₹1,800 · Wi-Fi ₹800</p>'),
    q("Split", ["Equally", "By room size", "Custom"], on=(1,)),
    card("".join(person(i, n, r, f'<b>{a}</b>') for i, n, r, a in [("AS", "Ananya", "Master bedroom", "₹14,200"), ("AM", "Aarav", "Bedroom 2", "₹12,200"), ("PI", "Priya", "Bedroom 3", "₹12,200")]), gap=0)),
    bottom("Send requests on UPI", "I8-ToolDone.dc.html", note="Payments run on the demo gateway.")))

add("I", "I4-Agreement.dc.html", "Rent agreement", page("Agreement", topbar("Rent agreement", "I1-Tools.dc.html") + stepper(2, 3, "Terms") + stack(
    field("Start date", "1 January 2027", icon="cal"), q("Duration", ["11 months", "12 months", "24 months"], on=(0,)),
    field("Monthly rent", "₹13,500", icon="rupee"), field("Security deposit", "₹27,000", icon="rupee"),
    q("Yearly rent increase", ["None", "5%", "10%"], on=(1,)), q("Notice period", ["1 month", "2 months", "3 months"], on=(0,)),
    q("Who pays maintenance?", ["Tenant", "Owner", "Split"], on=(1,))), bottom("Preview agreement", "I8-ToolDone.dc.html")))

items = [("Living room", ["Sofa · good", "TV · good", "Curtains · stained"]), ("Bedroom", ["Bed + mattress · good", "Wardrobe · door loose"]), ("Kitchen", ["Fridge · good", "Gas stove · good", "Water purifier · not working"])]
add("I", "I5-Checklist.dc.html", "Move-in checklist", page("Checklist", topbar("Move-in checklist", "I1-Tools.dc.html", sub="Flat 302, Baner · 8 of 12 done") + stack(
    '<div class="bar"><i style="width:66%"></i></div>',
    *[card(f'<p class="h3">{r}</p>' + "".join(f'<div class="row" style="gap:10px"><span style="width:22px;height:22px;border-radius:7px;background:{DEEP if "good" in x else "rgba(23,32,51,.1)"};display:flex;align-items:center;justify-content:center">{ico("check",14,"#FFFFFF",3) if "good" in x else ""}</span><span style="flex:1;font-size:14px">{x}</span>{ico("camera",16,SOFT)}</div>' for x in xs)) for r, xs in items]),
    bottom("Share with owner", "I8-ToolDone.dc.html")))

add("I", "I6-Deposit.dc.html", "Deposit tracker", page("Deposit", topbar("Deposit tracker", "I1-Tools.dc.html") + stack(
    card('<p class="lab">Deposit paid</p><p class="h1" style="font-size:40px">₹27,000</p><p class="sub" style="font-size:13px">Paid 28 Dec 2026 · refund due when you move out</p>'),
    card('<p class="h3">Timeline</p>' + "".join(f'<div class="row" style="gap:12px"><span style="width:12px;height:12px;border-radius:6px;background:{ORANGE if d else "rgba(23,32,51,.15)"}"></span><div style="flex:1"><p class="h3" style="font-size:14.5px">{t}</p><p class="sub" style="font-size:12.5px">{s}</p></div></div>' for t, s, d in [("Deposit paid", "28 Dec 2026 · UPI", True), ("Move-in checklist shared", "1 Jan 2027", True), ("Notice given", "Not yet", False), ("Refund received", "Not yet", False)])),
    card('<p class="h3">Deductions agreed</p><p class="sub" style="font-size:13px">None so far</p>'))))

add("I", "I7-Pay.dc.html", "Pay rent · demo gateway", page("Pay", topbar("Pay rent", "H1-Profile.dc.html") + stack(
    card('<p class="lab">January rent</p><p class="h1" style="font-size:40px">₹13,500</p><p class="sub" style="font-size:13px">To Rajesh Kulkarni · Flat 302, Baner</p>'),
    q("Pay with", ["UPI", "Card", "Net banking"], on=(0,)),
    field("UPI ID", "ananya@okhdfc"),
    card(f'<div class="row">{ico("shield",20,ORANGE)}<p class="sub" style="font-size:13px;flex:1">Demo gateway. No real money moves while Homizi is in testing.</p></div>')),
    bottom("Pay ₹13,500", "I8-ToolDone.dc.html")))

add("I", "I8-ToolDone.dc.html", "Tool done · confirmation", page("Done", done("All", "done.",
    "Your PDF is ready. We've also saved it under Rent tools.", "Download PDF", "I1-Tools.dc.html", "Back to tools", "I1-Tools.dc.html", icon="doc")))

# ───────────── J · Owners ─────────────
posts = [("building", "Owner", "Rent out a flat or house", "J2-OwnerQs.dc.html"), ("key", "Property partner", "Brokers and agencies", "K1-BrokerRegister.dc.html"),
         ("people", "Shared room / full house", "Find someone for a spare room", "L3-ShareRoom.dc.html"), ("home", "PG owner", "Beds, meals and rules", "L1-PgSetup.dc.html")]
add("J", "J1-PostChooser.dc.html", "List a property · who are you?", page("Post", hero_photo(IMG['exterior'], 260, top=back("H5-More.dc.html")) + stack(
    '<p class="h1 fu">List your <span class="it">property</span></p>', '<p class="sub">Free, with no brokerage. Verified tenants matched to your rules.</p>',
    *[menu_row(i, n, s, h) for i, n, s, h in posts], gap=10, pad="0 16px 40px")))

add("J", "J2-OwnerQs.dc.html", "Owner questions", page("Owner", topbar("About you as owner", "J1-PostChooser.dc.html") + stepper(1, 2, "Owner details") + stack(
    q("Owner type", ["Individual", "Joint owners", "Company", "Builder"], on=(0,)),
    q("Your relation to the property", ["I own it", "A family member owns it", "I have power of attorney", "I am the caretaker"], on=(0,)),
    q("How many properties do you rent out?", ["1", "2 to 5", "6 to 20", "More than 20"], on=(0,)),
    q("Preferred tenants", ["Any", "Families", "Working professionals", "Students", "Couples", "Bachelor men", "Bachelor women"], on=(2, 6)),
    q("How fast do you reply?", ["Within 2 hours", "Within 24 hours", "Within 2 days"], on=(0,)),
    card(f'<p class="h3">Proof of ownership</p><p class="sub" style="font-size:12.5px">Electricity bill, tax receipt or sale deed</p><a href="#" class="g ghost" style="height:48px;border-radius:24px">{ico("upload",18,ORANGE)} Upload file</a>')),
    bottom("Continue", "J3-Wizard1.dc.html")))

def wiz(n, label, parts, nxt, prev):
    return page(f"Listing step {n}", topbar("Post your property", prev) + stepper(n, 5, label) + stack(*parts, gap=10), bottom("Continue" if n < 5 else "Preview listing", nxt))

add("J", "J3-Wizard1.dc.html", "Listing 1 · basics", wiz(1, "Basics", [
    q("What are you listing?", ["Full flat", "Independent house", "Private room", "Shared room", "PG bed"], on=(0,)),
    q("BHK", ["1RK", "1BHK", "2BHK", "3BHK", "4BHK+"], on=(2,)),
    q("Furnishing", ["Furnished", "Semi-furnished", "Unfurnished"], on=(1,)),
    q("Bathrooms", ["1", "2", "3+"], on=(1,)),
    q("Floor", ["Ground", "1–3", "4–7", "8+"], on=(1,)),
    field("Built-up area (sq ft)", "950"),
], "J3-Wizard2.dc.html", "J2-OwnerQs.dc.html"))

add("J", "J3-Wizard2.dc.html", "Listing 2 · location", wiz(2, "Location", [
    field("Society or building", "Sai Residency", icon="building"), field("Locality", "Baner", icon="pin"), field("City", "Pune"),
    card('<p class="h3">Pin on map</p><div style="height:150px;border-radius:18px;background:linear-gradient(160deg,#F3EEE6,#EDE6F4);display:flex;align-items:center;justify-content:center">' + ico("pin", 34, ORANGE) + '</div><p class="sub" style="font-size:12px">Tenants see the area only, never the exact flat.</p>'),
], "J3-Wizard3.dc.html", "J3-Wizard1.dc.html"))

add("J", "J3-Wizard3.dc.html", "Listing 3 · rent & rules", wiz(3, "Rent & rules", [
    field("Monthly rent", "₹26,000", icon="rupee"), field("Security deposit", "₹52,000", icon="rupee"), field("Maintenance per month", "₹1,500", icon="rupee"),
    q("Available from", ["Immediately", "Pick a date"], on=(1,)),
    q("Tenants allowed", ["Families", "Working professionals", "Students", "Couples", "Bachelor men", "Bachelor women"], on=(0, 1)),
    q("House rules", ["Non-veg allowed", "Pets allowed", "Guests allowed", "Smoking allowed"], on=(0, 2)),
    q("Lease length", ["11 months", "12 months", "Longer"], on=(0,)),
], "J3-Wizard4.dc.html", "J3-Wizard2.dc.html"))

add("J", "J3-Wizard4.dc.html", "Listing 4 · amenities", wiz(4, "Amenities", [
    q("In the flat", ["Wi-Fi", "AC", "Geyser", "Washing machine", "Fridge", "Sofa", "Beds", "Wardrobes", "Modular kitchen"], on=(2, 3, 4, 7, 8)),
    q("In the society", ["Lift", "Parking", "Power backup", "Security", "Gym", "Pool", "Club house", "Garden"], on=(0, 1, 2, 3)),
    q("Water supply", ["24 hours", "Fixed hours", "Borewell"], on=(0,)),
], "J3-Wizard5.dc.html", "J3-Wizard3.dc.html"))

ph = "".join(f'<div style="position:relative;border-radius:16px;overflow:hidden;aspect-ratio:1"><img src="{IMG[k]}" alt="" style="width:100%;height:100%;object-fit:cover">{"<span class=tag style=position:absolute;left:6px;top:6px>Cover</span>" if i==0 else ""}</div>' for i, k in enumerate(["living", "bed", "kitchen", "balcony", "exterior"]))
add("J", "J3-Wizard5.dc.html", "Listing 5 · photos", wiz(5, "Photos", [
    '<p class="sub">Add at least 5 clear photos. Daylight works best.</p>',
    f'<div style="display:grid;grid-template-columns:repeat(3,1fr);gap:8px">{ph}<a href="#" class="g" style="border-radius:16px;aspect-ratio:1;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;font-size:12px;font-weight:700">{ico("camera",22,ORANGE)}Add</a></div>',
    q("Label each photo", ["Living room", "Bedroom", "Kitchen", "Bathroom", "Balcony", "Building"], on=(0, 1, 2, 4, 5)),
    card(f'<a href="#" class="row"><span class="g ib">{ico("camera",18,ORANGE)}</span><div style="flex:1"><p class="h3">Take a selfie at the property</p><p class="sub" style="font-size:12.5px">Earns the verified listing tag</p></div>{ico("chev",18,SOFT)}</a>'),
], "J4-Preview.dc.html", "J3-Wizard4.dc.html"))

add("J", "J4-Preview.dc.html", "Listing preview", page("Preview", topbar("Preview", "J3-Wizard5.dc.html", sub="This is what tenants see") + stack(
    listing_card(IMG['living'], "Bright 2BHK", "Baner, Pune", "₹26,000", "—", height=340, tags=("Owner",)),
    card('<p class="h3">Details</p>' + chips(["2BHK", "Semi-furnished", "950 sq ft", "Floor 2", "2 bathrooms"])),
    card('<p class="h3">Rent</p><p class="sub" style="font-size:13.5px">₹26,000 /month · Deposit ₹52,000 · Maintenance ₹1,500</p>'),
    card('<p class="h3">Rules</p>' + chips(["Families", "Working professionals", "Non-veg allowed", "Guests allowed"]))),
    bottom("Publish listing", "J4-Posted.dc.html", "Edit", "J3-Wizard1.dc.html")))

add("J", "J4-Posted.dc.html", "Listing live · confirmation", page("Posted", done("Your home is", "live.",
    "Bright 2BHK in Baner is now visible to verified tenants. We'll tell you when someone fits.", "See top tenants", "J7-TopSeekers.dc.html", "Go to dashboard", "J5-HostHome.dc.html", icon="home")))

stats = "".join(f'<div class="gs card" style="padding:14px;display:flex;flex-direction:column;gap:2px"><p class="lab" style="font-size:11px">{l}</p><p class="h1" style="font-size:28px">{v}</p></div>' for l, v in [("Views", "342"), ("Likes", "18"), ("Visits", "4"), ("Chats", "7")])
add("J", "J5-HostHome.dc.html", "Owner dashboard", page("Owner home", topbar("Hi, Rajesh", None, f'<a href="G4-Notifications.dc.html" class="g ib">{ico("bell",18)}</a>', "Owner · 1 listing live") + stack(
    f'<div style="display:grid;grid-template-columns:1fr 1fr;gap:10px">{stats}</div>',
    card(mini_listing(IMG['living'], "Bright 2BHK", "Baner · Live · 12 days", "₹26,000", "J8-Stats.dc.html", '<span class="tag k">Live</span>'), gap=0),
    card("".join(menu_row(i, n, s, h) for i, n, s, h in [("people", "Top matching tenants", "12 fit your rules", "J7-TopSeekers.dc.html"), ("chat", "Leads", "3 new", "J6-Leads.dc.html"),
        ("cal", "Visits", "Sat 11:00 am · Ananya", "J6-Leads.dc.html"), ("spark", "Preferred tenant profile", "Your priorities", "J9-HostPriorities.dc.html"),
        ("plus", "Post another property", "", "J1-PostChooser.dc.html")]), gap=0), pad="8px 16px 110px"),
    nav("home", [("home", "Home", "J5-HostHome.dc.html"), ("list", "Listings", "J8-Stats.dc.html"), ("people", "Tenants", "J7-TopSeekers.dc.html"), ("chat", "Leads", "J6-Leads.dc.html"), ("user", "Profile", "H1-Profile.dc.html")])))

leads = [("AS", "Ananya Sharma", "Product analyst · 92% fit", "Visit Sat 11 am"), ("VD", "Vikram Desai", "Software engineer · 88% fit", "New"), ("NP", "Neha & Rohit Patil", "Couple · 84% fit", "Chatting")]
add("J", "J6-Leads.dc.html", "Leads & visits", page("Leads", topbar("Leads", "J5-HostHome.dc.html", sub="Bright 2BHK, Baner") + stack(
    '<div class="chips"><span class="chip on">All · 3</span><span class="chip">New</span><span class="chip">Visits</span><span class="chip">Closed</span></div>',
    card("".join(person(i, n, s, f'<span class="tag {"o" if t=="New" else ""}">{t}</span>', "J7-SeekerPreview.dc.html") for i, n, s, t in leads), gap=0),
    card('<p class="h3">Respond to Vikram</p><div class="row" style="gap:10px"><a href="E4-Chat.dc.html" class="cta" style="flex:1;height:46px;font-size:14px">Accept</a><a href="#" class="g ghost" style="flex:1;height:46px;border-radius:23px">Decline</a></div>'))))

add("J", "J7-TopSeekers.dc.html", "Top matching tenants", page("Top tenants", topbar("Top tenants", "J5-HostHome.dc.html", sub="Ranked by your preferred tenant profile") + stack(
    *[card(f'<div class="row"><span class="av">{i}</span><div style="flex:1"><p class="h3">{n}</p><p class="sub" style="font-size:12.5px">{s}</p></div><span style="font-weight:800;color:{ORANGE}">{f}</span></div>' + chips(c) + f'<a href="J7-SeekerPreview.dc.html" class="cta2" style="height:44px;font-size:14px">View brief</a>') for i, n, s, f, c in [
        ("AS", "Ananya Sharma, 27", "Product analyst · moves 1 Jan", "92%", ["Vegetarian", "Non-smoker", "Verified"]),
        ("VD", "Vikram Desai, 29", "Software engineer · moves 15 Jan", "88%", ["Hybrid work", "No pets", "Verified"]),
        ("NP", "Neha & Rohit Patil", "Couple · moves Feb", "84%", ["Family", "Non-smokers"])]])))

add("J", "J7-SeekerPreview.dc.html", "Tenant brief", page("Brief", topbar("Tenant brief", "J7-TopSeekers.dc.html") + stack(
    '<div class="row" style="gap:14px"><span class="av" style="width:72px;height:72px;border-radius:36px;font-size:22px">AS</span><div><p class="h2">Ananya Sharma, 27</p><p class="sub" style="font-size:13px">Product analyst · Pune · Verified</p></div></div>',
    card('<div class="row" style="justify-content:space-between"><p class="h3">Fit with your rules</p><b style="color:#F75620;font-size:20px">92%</b></div><div class="bar"><i style="width:92%"></i></div>'),
    card('<p class="h3">Looking for</p><p class="sub" style="font-size:13.5px">Private room or 1BHK · ₹10k–₹18k · Baner, Aundh · from 1 Jan 2027</p>'),
    card('<p class="h3">Lifestyle</p>' + chips(["Vegetarian", "Non-smoker", "Early riser", "Guests rarely", "Tidy"])),
    '<p class="sub" style="font-size:12px">Phone number shown after you both agree.</p>'),
    bottom("Invite to view", "E1-InterestSent.dc.html", "Not a fit", "J7-TopSeekers.dc.html")))

add("J", "J8-Stats.dc.html", "Listing stats", page("Stats", topbar("Bright 2BHK", "J5-HostHome.dc.html", sub="Last 14 days") + stack(
    card('<p class="lab">Views per day</p><svg width="100%" height="140" viewBox="0 0 320 140"><path d="M0 120 L40 100 L80 105 L120 70 L160 80 L200 45 L240 55 L280 25 L320 35" stroke="#F75620" stroke-width="3" fill="none"/><path d="M0 120 L40 100 L80 105 L120 70 L160 80 L200 45 L240 55 L280 25 L320 35 L320 140 L0 140z" fill="rgba(247,86,32,.12)"/></svg>'),
    f'<div style="display:grid;grid-template-columns:1fr 1fr;gap:10px">{stats}</div>',
    card('<p class="h3">Tips</p><p class="sub" style="font-size:13.5px">Homes with a verified selfie get 2× more likes. Add one from Photos.</p>'),
    card(menu_row("doc", "Edit listing", "", "J3-Wizard1.dc.html") + menu_row("camera", "Manage photos", "", "J3-Wizard5.dc.html") + menu_row("eye", "Pause listing", "Hide from search", "#"), gap=0))))

hp = [("Preferred tenants", "Working professionals, families", True), ("Budget fit", "Can pay ₹26,000 + deposit", True), ("Move-in", "1 Jan – 15 Feb", False), ("Food", "Any", False), ("Gender", "Any gender", False), ("Age", "23–45", False)]
add("J", "J9-HostPriorities.dc.html", "Preferred tenant profile", page("Host priorities", topbar("Set your priorities", "J5-HostHome.dc.html", sub="Preferred tenant profile") + stack(
    '<p class="sub" style="font-size:13px">Tenants who match these rank higher. Must-have keeps others out of Top tenants.</p>',
    *[f'<div class="gs card row" style="padding:12px 14px;gap:12px"><span style="font-family:\'Bricolage Grotesque\';font-weight:800;width:28px;color:{ORANGE}">P{i+1}</span><div style="flex:1"><p class="h3" style="font-size:15px">{n}</p><p class="sub" style="font-size:12.5px">{v}</p></div><span class="tag {"o" if m else ""}">{"Must-have" if m else "Flexible"}</span><span style="color:{SOFT}">{ico("drag",18)}</span></div>' for i, (n, v, m) in enumerate(hp)], gap=10),
    bottom("Save and show tenants", "J7-TopSeekers.dc.html")))

# ───────────── K · Property partners ─────────────
add("K", "K1-BrokerRegister.dc.html", "Partner questions 1 · business", page("Partner", topbar("Become a partner", "J1-PostChooser.dc.html") + stepper(1, 2, "Your business") + stack(
    q("Broker type", ["Individual", "Agency"], on=(1,)),
    field("Agency name", "Sunrise Realty"), field("Office address", "Office 12, Baner Road, Pune", icon="pin"),
    field("Years of experience", "8"),
    q("Deals in", ["Residential rent", "PG", "Flatmates", "Commercial rent", "Resale", "New projects"], on=(0, 1)),
    card('<p class="h3">Cities</p>' + chips(["Pune", "Mumbai", "+ Add"], on=(0,))),
    card('<p class="h3">Localities</p>' + chips(["Baner", "Wakad", "Hinjewadi", "Aundh", "+ Add"], on=(0, 1, 2)))),
    bottom("Continue", "K2-BrokerFees.dc.html")))

add("K", "K2-BrokerFees.dc.html", "Partner questions 2 · fees & RERA", page("Partner fees", topbar("Become a partner", "K1-BrokerRegister.dc.html") + stepper(2, 2, "Fees & RERA") + stack(
    q("How do you charge?", ["No fee", "A fixed amount", "A percent of rent", "Days of rent", "One month of rent"], on=(3,)),
    field("Amount (days of rent)", "15"),
    q("Who pays?", ["Tenant", "Owner", "Both"], on=(2,)),
    q("RERA registered?", ["Yes", "No"], on=(0,)),
    field("RERA number", "A51900012345"), field("RERA state", "Maharashtra"), field("Valid till", "31 March 2028", icon="cal")),
    bottom("Verify with OTP", "K3-BrokerOtp.dc.html")))

add("K", "K3-BrokerOtp.dc.html", "Partner OTP", page("Partner code", topbar("", "K2-BrokerFees.dc.html") + stack(
    '<p class="h1 fu">Confirm it\'s <span class="it">you</span></p>', '<p class="sub">We sent a 6-digit code to +91 99220 11223.</p>',
    '<div class="row" style="justify-content:space-between">' + "".join(f'<span class="g" style="width:46px;height:56px;border-radius:16px;display:flex;align-items:center;justify-content:center;font-size:22px;font-weight:800">{d}</span>' for d in "7390  ") + "</div>"),
    bottom("Verify", "K4-BrokerDone.dc.html")))

add("K", "K4-BrokerDone.dc.html", "Partner approved · confirmation", page("Partner done", done("Welcome,", "partner.",
    "Sunrise Realty is set up. Add your first listing or open tenant briefs in your areas.", "Open dashboard", "K5-BrokerHome.dc.html", icon="key")))

bstats = "".join(f'<div class="gs card" style="padding:14px"><p class="lab" style="font-size:11px">{l}</p><p class="h1" style="font-size:28px">{v}</p></div>' for l, v in [("Listings", "14"), ("Briefs", "23"), ("Leads", "9"), ("Visits", "5")])
add("K", "K5-BrokerHome.dc.html", "Partner dashboard", page("Partner home", topbar("Sunrise Realty", None, f'<a href="G4-Notifications.dc.html" class="g ib">{ico("bell",18)}</a>', "Property partner · Pune") + stack(
    f'<div style="display:grid;grid-template-columns:1fr 1fr;gap:10px">{bstats}</div>',
    card("".join(menu_row(i, n, s, h) for i, n, s, h in [("doc", "Tenant briefs", "23 in your areas", "K6-Briefs.dc.html"), ("building", "My listings", "14 live", "K7-BrokerListings.dc.html"),
        ("people", "Leads", "9 open", "J6-Leads.dc.html"), ("chat", "Chats", "4 unread", "E3-Chats.dc.html"), ("cal", "Visits", "5 this week", "E5-Visit.dc.html"), ("plus", "Add a listing", "", "J3-Wizard1.dc.html")]), gap=0))))

briefs = [("Vikram Desai", "2BHK · Wakad · ₹20k–₹28k · from 15 Jan", "88%"), ("Sneha Joshi", "1BHK · Baner · ₹15k–₹20k · from Feb", "82%"), ("Arjun & friends", "3BHK · Hinjewadi · ₹30k–₹40k", "79%")]
add("K", "K6-Briefs.dc.html", "Tenant briefs", page("Briefs", topbar("Tenant briefs", "K5-BrokerHome.dc.html", sub="People looking in your areas") + stack(
    '<div class="chips"><span class="chip on">All</span><span class="chip">Wakad</span><span class="chip">Baner</span><span class="chip">Hinjewadi</span></div>',
    *[card(f'<div class="row"><div style="flex:1"><p class="h3">{n}</p><p class="sub" style="font-size:12.5px">{s}</p></div><span style="font-weight:800;color:{ORANGE}">{f}</span></div><div class="row" style="gap:10px"><a href="E4-Chat.dc.html" class="cta2" style="flex:1;height:44px;font-size:14px">Send a match</a><a href="J7-SeekerPreview.dc.html" class="g ghost" style="flex:1;height:44px;border-radius:22px;font-size:14px">View</a></div>') for n, s, f in briefs])))

add("K", "K7-BrokerListings.dc.html", "Partner listings", page("Partner listings", topbar("My listings", "K5-BrokerHome.dc.html", f'<a href="J3-Wizard1.dc.html" class="g ib">{ico("plus",18,ORANGE)}</a>', "14 live") + stack(
    card("".join(mini_listing(i, t, p, r, "J8-Stats.dc.html", f'<span class="tag {c}">{s}</span>') for i, t, p, r, s, c in [
        (IMG['living2'], "Furnished 1BHK", "Aundh · 42 views", "₹18,000", "Live", "k"), (IMG['exterior'], "3BHK with parking", "Balewadi · 77 views", "₹34,000", "Live", "k"),
        (IMG['balcony'], "Room with balcony", "Wakad · draft", "₹14,000", "Draft", "")]), gap=0))))

# ───────────── L · PG owners & shared rooms ─────────────
add("L", "L1-PgSetup.dc.html", "PG setup questions", page("PG", topbar("Set up your PG", "J1-PostChooser.dc.html") + stack(
    field("PG name", "Sai Comfort PG"), field("Locality", "Kothrud, Pune", icon="pin"),
    q("PG for", ["Women", "Men", "Co-living"], on=(0,)),
    q("Room sharing", ["Single", "Twin sharing", "Triple sharing"], on=(0, 1)),
    card('<p class="h3">Rent per bed</p><div class="row" style="gap:10px"><div class="g field" style="flex:1"><span class="ph">Single</span><b>₹12,000</b></div><div class="g field" style="flex:1"><span class="ph">Twin</span><b>₹9,500</b></div></div>'),
    q("Meals", ["Breakfast", "Lunch", "Dinner", "No meals"], on=(0, 2)),
    q("Included", ["Wi-Fi", "Laundry", "Housekeeping", "AC", "Power backup"], on=(0, 1, 2, 4)),
    q("Rules", ["Gate closes 10:30 pm", "No guests overnight", "No smoking", "No alcohol"], on=(0, 1, 2))),
    bottom("Continue to photos", "J3-Wizard5.dc.html")))

beds = "".join(f'<div class="gs card" style="padding:12px;display:flex;flex-direction:column;gap:6px"><p class="h3">Room {r}</p><div class="row" style="gap:6px">' + "".join(f'<span style="flex:1;height:34px;border-radius:10px;background:{DEEP if b else "rgba(23,32,51,.08)"};color:{"#fff" if b else INK};display:flex;align-items:center;justify-content:center;font-size:11px;font-weight:700">{"Taken" if b else "Free"}</span>' for b in bs) + "</div></div>" for r, bs in [("101", [1, 1]), ("102", [1, 0]), ("201", [0]), ("202", [1, 1])])
add("L", "L2-PgHome.dc.html", "PG owner dashboard", page("PG home", topbar("Sai Comfort PG", None, f'<a href="G4-Notifications.dc.html" class="g ib">{ico("bell",18)}</a>', "Kothrud · 5 of 7 beds taken") + stack(
    card('<div class="row" style="justify-content:space-between"><p class="h3">Occupancy</p><b>71%</b></div><div class="bar"><i style="width:71%"></i></div>'),
    f'<div style="display:grid;grid-template-columns:1fr 1fr;gap:10px">{beds}</div>',
    card("".join(person(i, n, s, f'<span class="tag o">{f}</span>', "J7-SeekerPreview.dc.html") for i, n, s, f in [("RK", "Riya Kapoor", "Student · wants twin sharing · Jan", "90%"), ("MS", "Megha Singh", "IT professional · single · now", "86%")]), gap=0))))

add("L", "L3-ShareRoom.dc.html", "Share a room · questions", page("Share room", topbar("Find someone for your room", "J1-PostChooser.dc.html") + stack(
    q("What are you offering?", ["A spare room", "A shared room", "Full house to share"], on=(0,)),
    field("Rent for the room", "₹12,500", icon="rupee"), field("Your flat", "3BHK, Baner, Pune", icon="pin"),
    q("Looking for", ["Women", "Men", "Any"], on=(1,)),
    q("Bathroom", ["Attached", "Shared"], on=(0,)),
    q("Who lives there now", ["Just me", "Me + 1", "Me + 2"], on=(1,)),
    q("Flat rules", ["Veg only", "No smoking", "Guests ok", "Pets ok"], on=(1, 2))), bottom("Continue", "J3-Wizard5.dc.html")))

add("L", "L4-JoinRequest.dc.html", "Join request", page("Join request", topbar("Join request", "E3-Chats.dc.html") + stack(
    '<div class="row" style="gap:14px"><span class="av" style="width:64px;height:64px;border-radius:32px;font-size:20px">AS</span><div><p class="h2">Ananya wants to join</p><p class="sub" style="font-size:13px">Room in your 3BHK, Baner · 86% fit</p></div></div>',
    card('<p class="h3">Her message</p><p class="sub" style="font-size:14px">"Hi! I work in Hinjewadi and I\'m looking to move by January. I\'m vegetarian and quiet."</p>'),
    card('<p class="h3">Why you fit</p>' + chips(["Both vegetarian", "Both early risers", "Budget fits"]))),
    '<div style="position:absolute;left:0;right:0;bottom:0;padding:12px 16px 18px;display:grid;grid-template-columns:1fr 1.4fr;gap:10px"><a href="E3-Chats.dc.html" class="g ghost" style="height:54px;border-radius:27px">Decline</a><a href="L5-Accepted.dc.html" class="cta">Accept</a></div>'))

add("L", "L5-Accepted.dc.html", "Request accepted · confirmation", page("Accepted", done("Request", "accepted.",
    "Ananya can now chat with you and book a visit.", "Open chat", "E4-Chat.dc.html", icon="people")))
