from kit import *

S = []


def add(row, f, t, h):
    S.append((row, f, t, h))


# ───────────── C · Priorities & lifestyle ─────────────
prio = [("Budget", "₹10,000 – ₹15,000", True), ("Commute to office", "Under 30 min", True), ("Areas", "Baner, Aundh, Balewadi", False),
        ("Move-in", "From 1 Jan 2027", False), ("Food", "Vegetarian home", False), ("Property type", "Private room, 1BHK", False),
        ("Preferred gender", "Women only", False)]
prio_rows = "".join(
    f'<div class="gs card row fu" style="padding:12px 14px;gap:12px"><span style="font-family:\'Bricolage Grotesque\';font-weight:800;font-size:15px;width:28px;color:{ORANGE}">P{i+1}</span>'
    f'<div style="flex:1;min-width:0"><p class="h3" style="font-size:15px">{n}</p><p class="sub" style="font-size:12.5px">{v}</p></div>'
    f'<span class="tag {"o" if m else ""}">{"Must-have" if m else "Flexible"}</span><span style="color:{SOFT}">{ico("drag",18)}</span></div>'
    for i, (n, v, m) in enumerate(prio))
add("C", "C1-Priorities.dc.html", "Rank your priorities", page("Priorities", topbar("What matters most?", "A8-Ready.dc.html", sub="Tenant / Flatmate") + stack(
    '<div class="g" style="display:grid;grid-template-columns:1fr 1fr;padding:4px;border-radius:22px;height:44px;box-sizing:border-box"><span style="border-radius:18px;background:#172033;color:#fff;display:flex;align-items:center;justify-content:center;font-weight:700;font-size:13px">Priorities</span><a href="C4-Lifestyle.dc.html" style="display:flex;align-items:center;justify-content:center;font-weight:700;font-size:13px;color:#5B6475">Lifestyle & habits</a></div>',
    '<p class="sub" style="font-size:13px">Drag ≡ to set the order (P1 is highest). Tap a row to change it. Tap the tag to make it a must-have.</p>',
    prio_rows,
    f'<a href="C2-AddPreference.dc.html" class="g ghost" style="height:50px;border-radius:25px">{ico("plus",18,ORANGE)} Add more preferences</a>', gap=10),
    bottom("Save and show matches", "C5-Saved.dc.html")))

add("C", "C2-AddPreference.dc.html", "Add a preference", page("Add preference", topbar("Add a preference", "C1-Priorities.dc.html") + stack(
    '<p class="sub">Pick what else should shape your matches.</p>',
    card("".join(menu_row(i, n, s, "C3-EditBudget.dc.html", right=f'<span class="g ib" style="width:34px;height:34px">{ico("plus",16,ORANGE)}</span>') for i, n, s in [
        ("people", "Occupancy", "Single or shared"), ("building", "Furnishing", "Furnished, semi, unfurnished"), ("shield", "Verified owner", "Only verified listings"),
        ("key", "Parking", "Two-wheeler or car"), ("spark", "Amenities", "Wi-Fi, AC, washing machine"), ("home", "Floor & lift", "Ground floor or lift"),
        ("clock", "Lease length", "11 months or longer"), ("rupee", "Deposit", "Up to 2 months' rent"), ("heart", "Pets", "Pet-friendly homes")]), gap=0))))

add("C", "C3-EditBudget.dc.html", "Edit one priority · budget", page("Budget", topbar("Budget", "C1-Priorities.dc.html") + stack(
    card('<p class="lab">Monthly rent</p><div class="row" style="gap:10px"><div class="g field" style="flex:1"><span class="ph">From</span><b>₹10,000</b></div><div class="g field" style="flex:1"><span class="ph">To</span><b>₹15,000</b></div></div><p class="sub" style="font-size:12.5px">Enter a monthly budget from ₹1,000, with the top at least the bottom.</p>'),
    q("How strict is this?", ["Must-have", "Flexible"], mh=(0,), hint="Must-have keeps homes outside the range out of your matches."),
    q("Include maintenance in the budget?", ["Yes", "No"], on=(0,)),
    f'<a href="C1-Priorities.dc.html" class="ghost" style="color:#B42318">{ico("trash",18,"#B42318")} Remove from my priorities</a>'), bottom("Done", "C1-Priorities.dc.html")))

life = [("Do you smoke?", ["No", "Yes", "Occasional", "Prefer not to say"], 0), ("Food", ["Vegetarian", "Non-vegetarian", "Both", "Prefer not to say"], 0),
        ("Pets", ["No pets", "Pets are fine", "Have a pet", "Prefer not to say"], 1), ("Sleep schedule", ["Early", "Flexible", "Night", "Prefer not to say"], 1),
        ("Work style", ["Office", "Hybrid", "Work from home", "Prefer not to say"], 1), ("How tidy are you?", ["Relaxed", "Average", "Tidy", "Prefer not to say"], 2),
        ("Do you drink?", ["No", "Yes", "Occasional", "Prefer not to say"], 0), ("Guests", ["Rarely", "Occasionally", "Frequently"], 1),
        ("Cooking", ["Cook myself", "Shared cooking", "Prefer not to cook"], 0)]
add("C", "C4-Lifestyle.dc.html", "Lifestyle & habits · 9 questions", page("Lifestyle", topbar("Lifestyle & habits", "C1-Priorities.dc.html") + stack(
    '<p class="sub" style="font-size:13px">Compared with each home\'s rules and a flatmate\'s habits. "Prefer not to say" leaves it unset.</p>',
    *[q(t, o, on=(s,)) for t, o, s in life], gap=10), bottom("Save", "C5-Saved.dc.html")))

add("C", "C5-Saved.dc.html", "Priorities saved · confirmation", page("Saved", done("Priorities", "saved.",
    "Your top matches now follow your order: budget, commute, then areas.", "Show my matches", "B2-Results.dc.html", "Change my answers", "C1-Priorities.dc.html")))

# ───────────── D · Guided search, 5 steps ─────────────
def sstep(n, label, parts, nxt, prev):
    return page(f"Search step {n}", topbar("Search homes", prev, sub="Set your preferences to find the right home") + stepper(n, 5, label) +
                stack(*parts, gap=10), bottom("Continue" if n < 5 else "Find My Best Matches", nxt))

add("D", "D1-SearchStep1.dc.html", "Search 1 · Property requirements", sstep(1, "Property requirements", [
    q("Occupancy required", ["Single occupancy", "Shared occupancy", "Either works"], on=(0,)),
    q("Open to a shared space?", ["Yes, include shared rooms", "No"], on=(1,)),
    q("Property type", ["Private room", "Shared room", "1RK", "1BHK", "2BHK", "3BHK", "PG", "Studio", "Full house"], on=(0, 3)),
    card('<p class="h3">Monthly budget</p><p class="sub" style="font-size:12.5px">Select your budget range</p><div class="row" style="gap:10px"><div class="g field" style="flex:1"><span class="ph">From</span><b>₹10,000</b></div><div class="g field" style="flex:1"><span class="ph">To</span><b>₹18,000</b></div></div>'),
], "D2-SearchStep2.dc.html", "B6-Search.dc.html"))

add("D", "D2-SearchStep2.dc.html", "Search 2 · Location & connectivity", sstep(2, "Location & connectivity", [
    card('<p class="h3">My office / workplace</p>' + f'<div class="g field">{ico("building",18,ORANGE)}<span style="flex:1">Infosys Phase 1, Hinjewadi</span>{ico("check",18,ORANGE,2.6)}</div><p class="sub" style="font-size:12px">Office from your profile. Change it in Profile.</p>'),
    card('<p class="h3">Preferred area / locality</p>' + f'<div class="g field">{ico("pin",18,ORANGE)}<span class="ph">Preferred area, if you want one</span></div>' + chips(["Baner", "Aundh", "Balewadi"], on=(0, 1, 2))),
    q("Preferred distance from office", ["Under 3 km", "Under 5 km", "Under 10 km", "No preference"], on=(1,)),
    q("Possession required from", ["Immediately", "Within 15 days", "Within 30 days", "A specific date"], on=(3,)),
    field("Date", "1 January 2027", icon="cal"),
], "D3-SearchStep3.dc.html", "D1-SearchStep1.dc.html"))

add("D", "D3-SearchStep3.dc.html", "Search 3 · Lifestyle preferences", sstep(3, "Lifestyle preferences", [
    q("Flatmate / roommate gender preference", ["Women", "Men", "Any", "No preference"], on=(0,)),
    q("Food", ["Vegetarian", "Non-vegetarian", "Eggetarian", "No preference"], on=(0,)),
    q("Smoking", ["Not okay", "Okay outside", "No preference"], on=(0,)),
    q("Drinking", ["Not okay", "Occasionally okay", "No preference"], on=(1,)),
    q("Cooking", ["Kitchen access needed", "Meals provided", "No preference"], on=(0,)),
    q("Cleaning", ["Maid included", "Shared chores", "No preference"], on=(0,)),
], "D4-SearchStep4.dc.html", "D2-SearchStep2.dc.html"))

add("D", "D4-SearchStep4.dc.html", "Search 4 · Amenities & rules", sstep(4, "Amenities & rules", [
    q("Furnishing preference", ["Furnished", "Semi-furnished", "Unfurnished", "No preference"], on=(0,)),
    q("Bathroom preference", ["Attached", "Common", "No preference"], on=(0,)),
    q("Suitable for", ["Working professionals", "Students", "Families", "Couples", "Bachelor women", "Bachelor men"], on=(0, 4)),
    q("Essential amenities", ["Wi-Fi", "AC", "Washing machine", "Fridge", "Power backup", "Parking", "Lift", "Geyser", "Security", "Gym"], on=(0, 2, 4, 7)),
    q("Property rules & restrictions", ["No curfew", "Guests allowed", "Pets allowed", "Non-veg allowed"], on=(0, 1)),
], "D5-SearchStep5.dc.html", "D3-SearchStep3.dc.html"))

summary = [("Occupancy", "Single · no shared rooms"), ("Property", "Private room, 1BHK"), ("Budget", "₹10,000 – ₹18,000"),
           ("Location", "Near Infosys Phase 1 · under 5 km"), ("Possession", "1 January 2027"), ("Lifestyle", "Women · vegetarian · no smoking"),
           ("Furnishing", "Furnished · attached bathroom"), ("Amenities", "Wi-Fi, washing machine, power backup, geyser")]
add("D", "D5-SearchStep5.dc.html", "Search 5 · Confirm & search", sstep(5, "Confirm & search", [
    '<p class="h1" style="font-size:26px">Confirm your <span class="it">requirements</span></p>',
    card("".join(f'<a href="D1-SearchStep1.dc.html" class="li"><div style="flex:1"><p class="lab" style="font-size:11px">{k}</p><p class="h3" style="font-size:14.5px">{v}</p></div><span class="sub" style="font-size:12.5px;font-weight:700;color:{ORANGE}">Edit</span></a>' for k, v in summary), gap=0),
    q("Save this search?", ["Save and alert me", "Just search"], on=(0,)),
], "D6-Finding.dc.html", "D4-SearchStep4.dc.html"))

add("D", "D6-Finding.dc.html", "Finding homes · then matches", page("Finding", f"""
<div style="min-height:844px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:18px;padding:30px;text-align:center;box-sizing:border-box;position:relative">
<div class="ring pop glow">{ico('search',46,'#FFFFFF',2.4)}</div>
<p class="h1">Finding <span class="it">homes</span></p>
<p class="sub" style="max-width:280px">Matching 1,240 Pune listings to your budget, commute and lifestyle.</p>
<div style="width:240px" class="bar"><i style="width:72%"></i></div>
{card(''.join(f'<div class="row" style="gap:10px">{ico("check",18,ORANGE,2.6)}<span style="font-size:14px;font-weight:600">{t}</span></div>' for t in ["Budget and property type","Travel time to your office","Lifestyle and house rules"]), gap=10, extra="width:100%;box-sizing:border-box;text-align:left")}
<a href="B2-Results.dc.html" class="cta" style="width:100%">See 24 matches {ico('arrow',18,w=2.4)}</a></div>"""))

# ───────────── E · Interest, chat & visits ─────────────
add("E", "E1-InterestSent.dc.html", "Interest sent · confirmation", page("Interest sent", done("Interest", "sent.",
    "Rajesh Kulkarni, the owner of the Baner room, usually replies within 2 hours. You'll see the reply in Chats.",
    "Keep browsing", "B1-Home.dc.html", "See my likes", "G1-Likes.dc.html", icon="heart",
    extra=card(mini_listing(IMG['bed'], "Private room in 3BHK", "Baner · 18 min", "₹13,500"), gap=0, extra="width:100%;box-sizing:border-box;text-align:left"))))

add("E", "E2-Match.dc.html", "It's a match", page("Match", f"""
<div style="min-height:844px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:16px;padding:30px;text-align:center;box-sizing:border-box;position:relative">
<div class="row pop" style="gap:0"><span class="av" style="width:96px;height:96px;border-radius:48px;font-size:30px;border:4px solid #fff">AS</span><span class="av" style="width:96px;height:96px;border-radius:48px;font-size:30px;margin-left:-22px;border:4px solid #fff;background:linear-gradient(135deg,#FFE0B8,#FFC7A8)">RK</span></div>
<p class="h1" style="font-size:38px">It's a <span class="it">match!</span></p>
<p class="sub" style="max-width:290px">Rajesh liked your profile too. Phone numbers stay hidden until you both agree.</p>
<div style="width:100%;display:flex;flex-direction:column;gap:10px"><a href="E4-Chat.dc.html" class="cta">Say hello {ico('arrow',18,w=2.4)}</a><a href="E5-Visit.dc.html" class="ghost g" style="height:52px;border-radius:26px">Book a visit</a></div></div>"""))

chats = [("RK", "Rajesh Kulkarni", "Owner · Baner room", "Sure, Saturday 11 am works.", "2m", 2), ("PI", "Priya Iyer", "Flatmate · Aundh 2BHK", "Are you okay with a cat?", "1h", 0),
         ("SG", "Sunrise Realty", "Property partner", "Sharing 3 more options in Wakad", "Yesterday", 0), ("MN", "Meera Nair", "PG owner · Kothrud", "Meals are included in the rent.", "Mon", 0)]
add("E", "E3-Chats.dc.html", "Chats", page("Chats", topbar("Chats", None, f'<a href="G4-Notifications.dc.html" class="g ib">{ico("bell",18)}</a>') + stack(
    '<div class="g field" style="height:48px;border-radius:24px">' + ico("search", 16, SOFT) + '<span class="ph" style="font-size:14px">Search chats</span></div>',
    '<div class="chips"><span class="chip on">All</span><span class="chip">Owners</span><span class="chip">Flatmates</span><span class="chip">Partners</span></div>',
    card("".join(person(i, n, f"{r} · {m}", f'<div style="display:flex;flex-direction:column;align-items:flex-end;gap:4px"><span class="sub" style="font-size:11.5px">{t}</span>' + (f'<span style="min-width:20px;height:20px;border-radius:10px;background:{DEEP};color:#fff;font-size:11px;font-weight:800;display:flex;align-items:center;justify-content:center">{u}</span>' if u else "") + "</div>", "E4-Chat.dc.html") for i, n, r, m, t, u in chats), gap=0),
    pad="8px 16px 110px"), nav("chat")))

bub = lambda me, t, time: (f'<div style="align-self:{"flex-end" if me else "flex-start"};max-width:78%;padding:10px 14px;border-radius:{"20px 20px 6px 20px" if me else "20px 20px 20px 6px"};'
                           f'{"background:#172033;color:#fff" if me else "background:rgba(255,255,255,.78)"};font-size:14.5px;line-height:1.4">{t}<div style="font-size:10.5px;opacity:.6;margin-top:4px;text-align:right">{time}</div></div>')
add("E", "E4-Chat.dc.html", "Chat with owner", page("Chat", topbar("Rajesh Kulkarni", "E3-Chats.dc.html", f'<a href="E5-Visit.dc.html" class="g" style="height:40px;padding:0 14px;border-radius:20px;display:flex;align-items:center;gap:6px;font-size:13px;font-weight:700">{ico("cal",16,ORANGE)}Visit</a>', "Owner · usually replies in 2 hours") +
    '<div style="padding:4px 16px">' + card(mini_listing(IMG['bed'], "Private room in 3BHK", "Baner, Pune", "₹13,500"), gap=0, pad=8) + '</div>' +
    stack(bub(False, "Hi Ananya, thanks for your interest! The room is free from 1 January.", "10:02"),
          bub(True, "Great. Is the deposit negotiable? And is cooking allowed?", "10:05"),
          bub(False, "Deposit is 2 months. Cooking is fine, the kitchen is shared with one flatmate.", "10:07"),
          bub(True, "Can I see it this Saturday?", "10:08"), bub(False, "Sure, Saturday 11 am works.", "10:09"),
          '<p class="sub" style="font-size:12px;text-align:center">' + ico("shield", 14, ORANGE) + ' Phone numbers stay hidden until you both share them.</p>', gap=10, pad="8px 16px 110px"),
    '<div style="position:absolute;left:12px;right:12px;bottom:16px" class="row"><div class="gs field" style="flex:1;border-radius:27px"><span class="ph">Message</span></div><span class="ib on-o" style="width:54px;height:54px;border-radius:27px">' + ico("send", 20, "#FFFFFF") + '</span></div>'))

days = "".join(f'<span class="{"" if d!=2 else ""}" style="width:52px;height:70px;border-radius:18px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:2px;font-weight:700;flex:none;{"background:#172033;color:#fff" if i==2 else "background:rgba(255,255,255,.7)"}"><span style="font-size:11px;opacity:.7">{w}</span><span style="font-size:18px">{d}</span></span>' for i, (w, d) in enumerate([("Thu", 10), ("Fri", 11), ("Sat", 12), ("Sun", 13), ("Mon", 14), ("Tue", 15)]))
add("E", "E5-Visit.dc.html", "Book a visit", page("Visit", topbar("Book a visit", "E4-Chat.dc.html", sub="Private room in 3BHK, Baner") + stack(
    card('<p class="h3">Pick a day</p>' + f'<div class="ns" style="display:flex;gap:8px;overflow-x:auto">{days}</div>'),
    q("Pick a time", ["10:00 am", "11:00 am", "12:30 pm", "4:00 pm", "5:30 pm", "7:00 pm"], on=(1,)),
    q("Visit type", ["In person", "Video call"], on=(0,)),
    q("Who's coming?", ["Just me", "With a friend", "With family"], on=(0,)),
    field("Note for the owner (optional)", "I'll come by two-wheeler", placeholder=True)), bottom("Request visit", "E6-VisitDone.dc.html")))

add("E", "E6-VisitDone.dc.html", "Visit requested · confirmation", page("Visit done", done("Visit", "requested.",
    "Saturday 12 December, 11:00 am at Baner. We'll remind you an hour before and share directions.", "Add to calendar", "E3-Chats.dc.html", "Back to chat", "E4-Chat.dc.html", icon="cal")))

add("E", "E7-Contact.dc.html", "Share contact details", page("Contact", topbar("Share contact", "E4-Chat.dc.html") + stack(
    '<p class="h1 fu" style="font-size:26px">Swap numbers with <span class="it">Rajesh?</span></p>',
    '<p class="sub">Numbers are only shown when both of you agree. You can stop sharing any time.</p>',
    card('<div class="row"><span class="av">AS</span><div style="flex:1"><p class="h3">Your number</p><p class="sub" style="font-size:13px">+91 98765 43210</p></div><span class="sw"></span></div>'),
    card('<div class="row"><span class="av" style="background:linear-gradient(135deg,#FFE0B8,#FFC7A8)">RK</span><div style="flex:1"><p class="h3">Rajesh\'s number</p><p class="sub" style="font-size:13px">Shown after he agrees</p></div><span class="tag">Waiting</span></div>'),
    q("Best time to call", ["Morning", "Afternoon", "Evening", "Any time"], on=(2,))), bottom("Share my number", "E8-ContactDone.dc.html")))

add("E", "E8-ContactDone.dc.html", "Contact shared · confirmation", page("Contact done", done("Number", "shared.",
    "Rajesh can now call you on +91 98765 43210. His number appears here when he shares it.", "Back to chat", "E4-Chat.dc.html", icon="phone")))

docs = [("ID proof", "Aadhaar, PAN or passport", "Uploaded"), ("Employment proof", "Offer letter or ID card", "Uploaded"), ("Last 3 salary slips", "PDF or photos", "Add"), ("Passport photo", "One recent photo", "Add")]
add("E", "E9-Docs.dc.html", "Documents for the owner", page("Documents", topbar("Documents", "E4-Chat.dc.html", sub="Asked by Rajesh Kulkarni") + stack(
    '<p class="sub">Share only what the owner asks for. Files are visible to this owner only.</p>',
    card("".join(f'<div class="li"><span class="g ib" style="width:40px;height:40px">{ico("doc",18,ORANGE)}</span><div style="flex:1"><p class="h3" style="font-size:15px">{n}</p><p class="sub" style="font-size:12.5px">{d}</p></div><span class="tag {"k" if s=="Uploaded" else "o"}">{s}</span></div>' for n, d, s in docs), gap=0),
    card(f'<div class="row">{ico("shield",20,ORANGE)}<p class="sub" style="font-size:13px;flex:1">Aadhaar is checked live through Digio. We never store your Aadhaar number.</p></div>')),
    bottom("Send documents", "E10-DocsDone.dc.html")))

add("E", "E10-DocsDone.dc.html", "Documents sent · confirmation", page("Docs done", done("Documents", "sent.",
    "Rajesh can view them for the next 7 days. You'll be told when he opens them.", "Back to chat", "E4-Chat.dc.html", icon="doc")))

# ───────────── F · Roommates (no icon buttons) ─────────────
deck = f"""<div style="position:absolute;inset:50px 10px 96px;border-radius:30px;overflow:hidden;box-shadow:0 20px 50px rgba(20,16,24,.25)">
<img class="kb" src="{IMG['living2']}" alt="Aarav's flat in Baner" style="position:absolute;inset:0;width:100%;height:100%;object-fit:cover">
<div style="position:absolute;inset:0;background:linear-gradient(to bottom,rgba(16,22,36,.35),rgba(16,22,36,0) 25%,rgba(16,22,36,0) 50%,rgba(16,22,36,.45))"></div>
<div style="position:absolute;left:12px;right:12px;top:10px;display:flex;gap:4px">{''.join(f'<span style="flex:1;height:3px;border-radius:2px;background:rgba(255,255,255,{.95 if i==0 else .4})"></span>' for i in range(3))}</div>
<div style="position:absolute;left:16px;right:16px;top:24px" class="row">{wordmark('#fff',22)}<span style="flex:1"></span><a href="F3-Ask1.dc.html" class="g" style="height:38px;padding:0 14px;border-radius:19px;display:flex;align-items:center;font-size:12.5px;font-weight:700">Priorities</a></div>
<div class="gs" style="position:absolute;left:12px;right:12px;bottom:84px;border-radius:26px;padding:16px;display:flex;flex-direction:column;gap:10px">
<div class="row" style="gap:8px"><span class="h1" style="font-size:28px">Aarav</span><span style="font-size:22px;font-weight:500;color:{SOFT}">26</span><span class="tag k" style="margin-left:auto">Verified</span></div>
<p class="sub" style="font-size:13.5px">Product designer at a Baner startup</p>
<div class="row"><span style="width:48px;height:48px;border-radius:24px;border:4px solid {ORANGE};display:flex;align-items:center;justify-content:center;font-weight:800;font-size:13px">86%</span><div><p class="sub" style="font-size:12.5px">Room in 3BHK · Baner · 18 min</p><p style="margin:0;font-weight:800;font-size:19px">₹12,500 <span style="font-size:12px;font-weight:500;color:{SOFT}">/month</span></p></div></div>
{chips(["Veg", "Non-smoker", "Early riser", "Tidy"])}</div>
<div style="position:absolute;left:12px;right:12px;bottom:16px;display:grid;grid-template-columns:1fr 1.4fr;gap:10px">
<a href="F1-Roommates.dc.html" class="g ghost" style="height:54px;border-radius:27px">Skip</a>
<a href="F5-Match.dc.html" class="cta">I'm interested</a></div></div>
<p class="sub" style="position:absolute;left:0;right:0;bottom:104px;text-align:center;font-size:12px;display:none">Swipe left to skip, right to like</p>"""
add("F", "F1-Roommates.dc.html", "Roommates · swipe, text buttons only", page("Roommates", "", deck + nav("people")))

add("F", "F2-RoommateProfile.dc.html", "Roommate profile", page("Roommate", hero_photo(IMG['living2'], 340, top=back("F1-Roommates.dc.html")) + stack(
    '<div class="row" style="gap:8px;margin-top:-60px;position:relative"><span class="av" style="width:84px;height:84px;border-radius:42px;font-size:26px;border:4px solid #fff">AM</span></div>',
    '<p class="h1">Aarav Mehta, <span class="it">26</span></p><p class="sub">Product designer · from Indore · speaks Hindi, English</p>',
    card('<div class="row" style="justify-content:space-between"><p class="h3">How well you fit</p><span style="font-weight:800;font-size:22px;color:#F75620">86%</span></div><div class="bar"><i style="width:86%"></i></div>' + chips(["Both vegetarian", "Both early risers", "Same budget"])),
    card('<p class="h3">His flat</p><p class="sub" style="font-size:13.5px">Room in 3BHK, Baner · ₹12,500 per person · free from 1 Jan</p>' + chips(["Furnished", "Own bathroom", "Wi-Fi", "Maid"])),
    card('<p class="h3">Lifestyle</p>' + chips(["Non-smoker", "Drinks occasionally", "Guests rarely", "Hybrid work", "Tidy", "No pets"])),
    card('<p class="h3">Interests</p>' + chips(["Running", "Music", "Cooking", "Movies"])),
    pad="0 16px 140px"), bottom("I'm interested", "F5-Match.dc.html", "Skip", "F1-Roommates.dc.html")))

def ask(n, title, parts, nxt, prev):
    return page(f"Roommate questions {n}", topbar("Find your roomie", prev) + stepper(n, 4, title) + stack(*parts, gap=10), bottom("Continue" if n < 4 else "Save my answers", nxt))

add("F", "F3-Ask1.dc.html", "Roommate questions 1 · what you need", ask(1, "What you need", [
    q("Looking for", ["Has a flat", "Looking for a flat together", "A room in a shared flat"], on=(2,)),
    q("Room type", ["Own room", "Shared room", "No preference"], on=(0,)),
    card('<p class="h3">Budget per person</p><div class="row" style="gap:10px"><div class="g field" style="flex:1"><span class="ph">From</span><b>₹8,000</b></div><div class="g field" style="flex:1"><span class="ph">To</span><b>₹14,000</b></div></div>'),
    card('<p class="h3">City and localities</p>' + chips(["Pune", "Baner", "Aundh", "Balewadi", "+ Add"], on=(0, 1, 2))),
    q("Move-in date", ["Immediately", "Within a month", "Pick a date"], on=(1,)),
    q("Lease duration", ["Under 6 months", "6–11 months", "11 months+"], on=(2,)),
    q("Furnished or not", ["Furnished", "Semi-furnished", "Unfurnished", "No preference"], on=(0,)),
], "F3-Ask2.dc.html", "F1-Roommates.dc.html"))

add("F", "F3-Ask2.dc.html", "Roommate questions 2 · who you'd live with", ask(2, "Who you'd live with", [
    q("Gender preference", ["Women", "Men", "Same as me", "No preference"], on=(2,)),
    card('<p class="h3">Age range</p><p style="margin:0;font-weight:800;font-size:20px">22 – 30</p><div class="bar"><i style="width:45%;margin-left:15%"></i></div>'),
    q("Occupation", ["Working professional", "Student", "Works from home", "No preference"], on=(0,)),
    q("Work schedule", ["Office hours", "Hybrid", "From home", "Shifts"], on=(1,)),
    q("Languages spoken", ["Hindi", "English", "Marathi", "Gujarati", "Tamil", "Kannada"], on=(0, 1, 2)),
    q("Hometown or region (optional)", ["Maharashtra", "North India", "South India", "No preference"], on=(3,), hint="Optional. A region is enough."),
], "F3-Ask3.dc.html", "F3-Ask1.dc.html"))

add("F", "F3-Ask3.dc.html", "Roommate questions 3 · habits", ask(3, "Habits", [
    q("Food habits", ["Vegetarian", "Eggetarian", "Jain", "Non-vegetarian", "No preference"], on=(0,)),
    q("Smoking", ["No smoking", "Outside only", "No preference"], on=(0,)),
    q("Drinking", ["Never", "Rarely", "Sometimes", "Regularly"], on=(1,)),
    q("Cleanliness", ["Spotless", "Tidy", "Average", "Relaxed", "Very relaxed"], on=(1,)),
    q("Sleep schedule", ["Early bird", "Flexible", "Night owl"], on=(0,)),
    q("Guests and overnight visitors", ["Rarely", "Occasionally", "Often"], on=(0,)),
    q("Partying and noise", ["Quiet home", "Balanced", "Social and parties ok"], on=(1,)),
    q("Pets", ["No pets", "Pets are ok", "Has pets"], on=(1,)),
], "F3-Ask4.dc.html", "F3-Ask2.dc.html"))

add("F", "F3-Ask4.dc.html", "Roommate questions 4 · sharing & interests", ask(4, "Sharing & interests", [
    q("Chores and groceries", ["Share chores and groceries", "Each person handles their own"], on=(0,)),
    q("AC and electricity sharing", ["Split the bill", "Included in rent", "Each pays own meter"], on=(0,)),
    q("Cooking", ["Cook together", "Cook separately", "Rarely cook"], on=(1,)),
    q("Hobbies and interests", ["Music", "Movies", "Reading", "Running", "Yoga", "Gaming", "Cooking", "Travel"], on=(0, 1, 4)),
    q("Festival comfort (optional)", ["A similar festival calendar is nice", "Open to any faith"], on=(1,)),
], "F4-Saved.dc.html", "F3-Ask3.dc.html"))

add("F", "F4-Saved.dc.html", "Roomie answers saved · confirmation", page("Saved", done("Answers", "saved.",
    "We'll show people whose habits and budget fit yours first.", "See roommates", "F1-Roommates.dc.html", icon="people")))

add("F", "F5-Match.dc.html", "Roommate match", page("Roomie match", f"""
<div style="min-height:844px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:16px;padding:30px;text-align:center;box-sizing:border-box;position:relative">
<div class="row pop" style="gap:0"><span class="av" style="width:96px;height:96px;border-radius:48px;font-size:30px;border:4px solid #fff">AS</span><span class="av" style="width:96px;height:96px;border-radius:48px;font-size:30px;margin-left:-22px;border:4px solid #fff;background:linear-gradient(135deg,#FFE0B8,#FFC7A8)">AM</span></div>
<p class="h1" style="font-size:38px">You and Aarav <span class="it">click.</span></p>
<p class="sub" style="max-width:290px">86% fit. You're both vegetarian early risers with the same budget.</p>
<div style="width:100%;display:flex;flex-direction:column;gap:10px"><a href="E4-Chat.dc.html" class="cta">Start chatting {ico('arrow',18,w=2.4)}</a><a href="F1-Roommates.dc.html" class="ghost g" style="height:52px;border-radius:26px">Keep swiping</a></div></div>"""))

# ───────────── G · Likes, saved, notifications ─────────────
add("G", "G1-Likes.dc.html", "Likes", page("Likes", topbar("Likes", None) + stack(
    '<div class="g" style="display:grid;grid-template-columns:repeat(3,1fr);padding:4px;border-radius:22px;height:44px;box-sizing:border-box"><span style="border-radius:18px;background:#172033;color:#fff;display:flex;align-items:center;justify-content:center;font-weight:700;font-size:13px">I liked · 6</span><span style="display:flex;align-items:center;justify-content:center;font-weight:700;font-size:13px;color:#5B6475">Liked me · 3</span><span style="display:flex;align-items:center;justify-content:center;font-weight:700;font-size:13px;color:#5B6475">Mutual · 2</span></div>',
    card("".join(mini_listing(*x, right='<span class="tag">' + s + '</span>') for x, s in [((IMG['bed'], "Private room in 3BHK", "Baner · 18 min", "₹13,500"), "Mutual"), ((IMG['living'], "Bright 2BHK", "Baner · 15 min", "₹26,000"), "Sent"), ((IMG['bed2'], "Women's PG", "Kothrud · 30 min", "₹9,500"), "Sent")]), gap=0),
    card(person("AM", "Aarav Mehta, 26", "Roommate · 86% fit", '<span class="tag o">Mutual</span>', "F2-RoommateProfile.dc.html") + person("PI", "Priya Iyer, 25", "Roommate · 81% fit", '<span class="tag">Sent</span>', "F2-RoommateProfile.dc.html"), gap=0),
    pad="8px 16px 110px"), nav("user")))

add("G", "G2-Saved.dc.html", "Saved homes", page("Saved", topbar("Saved", "H1-Profile.dc.html", sub="3 homes") + stack(
    listing_card(IMG['balcony'], "Room with balcony", "Wakad · 22 min", "₹14,000", "85%", height=260),
    listing_card(IMG['living2'], "Furnished 1BHK", "Aundh · 24 min", "₹18,000", "88%", height=260), gap=14)))

add("G", "G3-SavedSearches.dc.html", "Saved searches & recently viewed", page("Saved searches", topbar("Saved searches", "H1-Profile.dc.html") + stack(
    card("".join(f'<a href="B2-Results.dc.html" class="li"><span class="g ib" style="width:40px;height:40px">{ico("search",18,ORANGE)}</span><div style="flex:1"><p class="h3" style="font-size:15px">{t}</p><p class="sub" style="font-size:12.5px">{s}</p></div><span class="tag o">{n} new</span></a>' for t, s, n in [("Rooms near Infosys", "Under ₹15k · furnished", 4), ("Aundh 1BHK", "₹15k–₹20k", 1)]), gap=0),
    '<p class="lab" style="margin-top:6px">Recently viewed</p>',
    card("".join(mini_listing(*x) for x in [(IMG['kitchen'], "PG with kitchen", "Aundh · 26 min", "₹8,800"), (IMG['exterior'], "3BHK with parking", "Balewadi · 20 min", "₹34,000")]), gap=0))))

notes = [("heart", "Rajesh liked you back", "It's a match for the Baner room", "2m", True), ("cal", "Visit tomorrow, 11:00 am", "Private room in 3BHK, Baner", "1h", True),
         ("search", "4 new homes match your search", "Rooms near Infosys", "3h", False), ("shield", "Aadhaar verified", "Your profile now shows a verified tag", "Yesterday", False),
         ("people", "Aarav sent you a message", "Are you okay with a cat?", "Mon", False)]
add("G", "G4-Notifications.dc.html", "Notifications", page("Notifications", topbar("Notifications", "B1-Home.dc.html", '<a href="#" class="sub" style="font-weight:700;color:#172033">Mark all read</a>') + stack(
    card("".join(f'<div class="li"><span class="g ib" style="width:40px;height:40px">{ico(i,18,ORANGE)}</span><div style="flex:1"><p class="h3" style="font-size:15px">{t}</p><p class="sub" style="font-size:12.5px">{s}</p></div><div style="display:flex;flex-direction:column;align-items:flex-end;gap:6px"><span class="sub" style="font-size:11.5px">{w}</span>{"<span style=\'width:8px;height:8px;border-radius:4px;background:#F75620\'></span>" if u else ""}</div></div>' for i, t, s, w, u in notes), gap=0))))
