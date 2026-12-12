from kit import *


def add_home(add):
    cats = [("home", "Rooms", True), ("building", "Flats", False), ("key", "PGs", False), ("people", "Flatmates", False), ("spark", "Co-living", False)]
    cat_html = "".join(f'<a href="{"F1-Roommates.dc.html" if n=="Flatmates" else "B2-Results.dc.html"}" class="cat {"on" if on else ""}"><span>{ico(i,22)}</span>{n}</a>' for i, n, on in cats)
    feat = "".join(f'<div style="width:270px;flex:none">{listing_card(*x)}</div>' for x in [
        (IMG['bed'], "Private room in 3BHK", "Baner · 18 min to office", "₹13,500", "92%", "B7-Listing.dc.html", ("Furnished",), "/month", 330, [("people", "1 flatmate"), ("home", "Own bath")]),
        (IMG['living'], "Bright 2BHK", "Baner · 15 min to office", "₹26,000", "88%", "B7-Listing.dc.html", ("Owner",), "/month", 330, [("home", "2 bed"), ("building", "950 sq ft")]),
        (IMG['bed2'], "Women's PG with meals", "Kothrud · 30 min", "₹9,500", "83%", "B7-Listing.dc.html", ("PG",), "/bed", 330, [("people", "Twin"), ("spark", "Meals")])])
    near = "".join(mini_listing(*x, right=f'<span class="tag">{t}</span>') for x, t in [
        ((IMG['balcony'], "Room with balcony", "Wakad · 22 min", "₹14,000"), "85%"),
        ((IMG['living2'], "Furnished 1BHK", "Aundh · 24 min", "₹18,000"), "88%")])
    body = f"""<div style="padding:16px 16px 100px;display:flex;flex-direction:column;gap:18px">
<div class="row"><span class="av" style="width:46px;height:46px">AS</span><div style="flex:1"><p class="sub" style="font-size:12.5px">Hello 👋</p><p class="h3">Ananya Sharma</p></div>
<a href="G4-Notifications.dc.html" aria-label="Notifications" class="gs ib" style="position:relative">{ico('bell',20)}<span style="position:absolute;top:10px;right:11px;width:8px;height:8px;border-radius:4px;background:{ORANGE};border:2px solid #fff"></span></a></div>
<div class="row" style="gap:10px"><a href="B6-Search.dc.html" class="g field" style="flex:1;height:50px">{ico('search',18,'#9AA0AE')}<span class="ph" style="font-size:14px">Search area, society, office</span></a>
<a href="B3-Filters.dc.html" aria-label="Filters" class="on-o" style="width:54px;height:54px;border-radius:14px;display:flex;align-items:center;justify-content:center;box-shadow:0 10px 20px -8px rgba(214,62,18,.6)">{ico('list',20,'#FFFFFF',2.2)}</a></div>
<div class="ns" style="display:flex;gap:6px;overflow-x:auto;justify-content:space-between">{cat_html}</div>
<a href="J1-PostChooser.dc.html" style="position:relative;border-radius:20px;overflow:hidden;padding:18px;background:radial-gradient(120% 140% at 100% 0%,#FF7A45 0%,#E54A1A 40%,#B8320C 100%);color:#FFFFFF;box-shadow:0 18px 36px -14px rgba(214,62,18,.7);display:flex;flex-direction:column;gap:6px;min-height:118px;box-sizing:border-box">
<p class="h2" style="max-width:210px">Post your property for <span style="font-family:'Instrument Serif',serif;font-style:italic;font-weight:400;font-size:24px">Free</span></p>
<p style="margin:0;font-size:12.5px;max-width:200px;opacity:.9">No brokerage. Verified tenants matched to your rules.</p>
<span style="align-self:flex-start;margin-top:6px;height:36px;padding:0 16px;border-radius:12px;background:#fff;color:#172033;display:flex;align-items:center;font-size:13px;font-weight:700">Post your property</span>
<img src="{IMG['exterior']}" alt="" style="position:absolute;right:-20px;bottom:-20px;width:140px;height:140px;object-fit:cover;border-radius:70px;border:5px solid rgba(255,255,255,.5)"></a>
<div class="row" style="justify-content:space-between"><div class="seg"><span class="on">Best fit</span><span>Newest</span><span>Price</span></div><a href="B3-Filters.dc.html" class="row" style="gap:6px;font-size:13px;font-weight:700">{ico('list',16)}Sort</a></div>
<div><div class="row" style="justify-content:space-between;margin-bottom:10px"><p class="h2">Top matches for you</p><a href="B2-Results.dc.html" style="font-size:13px;font-weight:700;color:{ORANGE}">See all</a></div>
<div class="ns" style="display:flex;gap:12px;overflow-x:auto;margin:0 -16px;padding:0 16px 6px">{feat}</div></div>
<div><div class="row" style="justify-content:space-between;margin-bottom:4px"><p class="h2">Near your office</p><a href="B5-Office.dc.html" style="font-size:13px;font-weight:700;color:{ORANGE}">See all</a></div>
<div class="gs card" style="padding:4px 14px">{near}</div></div></div>"""
    add("B", "B1-Home.dc.html", "Home", page("Home", body, nav("home")))

    gal = "".join(f'<img src="{IMG[k]}" alt="" style="width:64px;height:64px;border-radius:12px;object-fit:cover;flex:none;{"outline:2px solid "+ORANGE+";outline-offset:2px" if i==0 else ""}">' for i, k in enumerate(["bed", "living", "kitchen", "balcony", "exterior"]))
    specs = "".join(f'<div class="gs card" style="padding:12px;display:flex;flex-direction:column;gap:6px;align-items:flex-start">{ico(i,20,ORANGE)}<span style="font-weight:800;font-size:14px">{v}</span><span class="sub" style="font-size:11.5px">{l}</span></div>' for i, v, l in [("home", "Private", "Room"), ("people", "1", "Flatmate"), ("building", "Floor 4", "With lift"), ("spark", "Furnished", "Ready")])
    body = f"""<section style="position:relative;height:330px"><img src="{IMG['bed']}" alt="Private bedroom in a Baner 3BHK" style="width:100%;height:100%;object-fit:cover;display:block">
<div style="position:absolute;left:16px;right:16px;top:14px" class="row">{back('B1-Home.dc.html')}<span style="flex:1"></span><span class="tag" style="background:rgba(23,32,51,.72);color:#fff">1 / 6</span></div></section>
<div style="padding:12px 16px 0"><div class="ns" style="display:flex;gap:10px;overflow-x:auto;padding:4px">{gal}</div></div>
<div style="padding:14px 16px 130px;display:flex;flex-direction:column;gap:14px">
<div class="row" style="gap:6px;flex-wrap:wrap"><span class="tag o">92% fit</span><span class="tag">Verified owner</span><span class="tag">Photos checked</span><span class="tag">No brokerage</span></div>
<div><p class="h1">Private room in a sunny 3BHK</p><p class="row sub" style="gap:6px;margin-top:6px">{ico('pin',16,ORANGE)}Baner, Pune · 18 min to your office</p></div>
<div style="display:grid;grid-template-columns:repeat(4,1fr);gap:8px">{specs}</div>
<div class="gs card" style="display:flex;flex-direction:column;gap:8px"><div class="row" style="justify-content:space-between"><p class="h3">How well it fits you</p><b style="color:{ORANGE};font-size:18px">92%</b></div><div class="bar"><i style="width:92%"></i></div>
{chips(["Within budget", "18 min commute", "Vegetarian home", "Women flatmate"])}</div>
<div class="gs card" style="display:flex;flex-direction:column;gap:8px"><p class="h3">About this home</p><p class="sub">Bright corner room with a private bathroom and balcony. You'd share the flat with Priya, a designer who works from home twice a week.</p></div>
<div class="gs card" style="display:flex;flex-direction:column;gap:10px"><p class="h3">Amenities</p>{chips(["Wi-Fi", "Washing machine", "Geyser", "Power backup", "Lift", "Two-wheeler parking", "Maid"])}</div>
<div class="gs card" style="display:flex;flex-direction:column;gap:10px"><p class="h3">House rules</p>{chips(["Vegetarian kitchen", "No smoking", "Guests till 10 pm", "No pets"])}</div>
<a href="B5-Office.dc.html" class="gs card row"><span class="g ib">{ico('map',18,ORANGE)}</span><div style="flex:1"><p class="h3">18 min to Infosys Phase 1</p><p class="sub" style="font-size:12.5px">7.2 km by two-wheeler · metro 1.1 km</p></div>{ico('chev',18,SOFT)}</a>
<div class="gs card" style="padding:6px 14px">{person('RK','Rajesh Kulkarni','Owner · verified · replies in about 2 hours','<span class="tag k">Owner</span>')}</div>
<div class="gs card" style="display:flex;flex-direction:column;gap:6px"><p class="h3">Rent details</p>{''.join(f'<div class="row" style="justify-content:space-between;font-size:14px"><span class="sub">{k}</span><b>{v}</b></div>' for k,v in [('Monthly rent','₹13,500'),('Maintenance','₹600'),('Deposit','₹27,000 (2 months)'),('Available from','1 January 2027'),('Lease','11 months')])}</div>
</div>"""
    bar = f"""<div style="position:absolute;left:0;right:0;bottom:0;padding:12px 16px 18px;background:#fff;border-top:1px solid #EEF0F4;display:flex;align-items:center;gap:12px">
<div style="flex:1"><p style="margin:0;font-size:20px;font-weight:800">₹13,500<span style="font-size:12px;font-weight:500;color:{SOFT}"> /month</span></p><p class="sub" style="font-size:12px">Deposit ₹27,000</p></div>
<a href="B1-Home.dc.html" class="g ghost" style="height:50px;padding:0 16px">Skip</a>
<a href="E1-InterestSent.dc.html" class="cta" style="height:50px;padding:0 18px">I'm interested</a></div>"""
    add("B", "B7-Listing.dc.html", "Listing details", page("Listing", body, bar))
