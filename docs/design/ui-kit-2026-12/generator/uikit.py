from kit import *


def section(title, inner, note=""):
    n = f'<p class="sub" style="font-size:13px;margin-top:2px">{esc(note)}</p>' if note else ""
    return (f'<div style="display:flex;flex-direction:column;gap:14px"><div><p class="lab" style="color:{ORANGE}">{esc(title)}</p>{n}</div>'
            f'<div style="display:flex;flex-wrap:wrap;gap:18px;align-items:flex-start">{inner}</div></div>')


def swatch(hexv, name, use, dark=False):
    return (f'<div style="width:150px;display:flex;flex-direction:column;gap:8px"><span style="height:80px;border-radius:16px;background:{hexv};border:1px solid #EEF0F4"></span>'
            f'<div><p class="h3" style="font-size:14px">{name}</p><p class="sub" style="font-size:12px">{hexv} · {use}</p></div></div>')


def cell(label, inner, w=300):
    return f'<div style="width:{w}px;display:flex;flex-direction:column;gap:8px"><span class="sub" style="font-size:12px;font-weight:600">{esc(label)}</span>{inner}</div>'


def kit_html():
    colors = "".join(swatch(*x) for x in [("#F75620", "Logo orange", "accents, icons"), ("#D63E12", "Button orange", "fills, white text"), ("#172033", "Ink", "text, dark buttons"), ("#6B7280", "Muted", "secondary text"),
                                          ("#F7F8FA", "Page", "background"), ("#FFFFFF", "Surface", "cards, bars"), ("#F3F4F7", "Field", "inputs, chips"),
                                          ("#FFF0EA", "Orange tint", "selected"), ("#B42318", "Danger", "delete only")])
    type_ = (f'<div style="display:flex;flex-direction:column;gap:10px;width:720px">'
             f'<p class="h1" style="font-size:34px">Display 34 · Plus Jakarta Sans 800</p><p class="h1">Title 28 · find a home that <span class="it">fits</span></p>'
             f'<p class="h2">Heading 19 · Top matches for you</p><p class="h3">Label 15.5 · Private room in 3BHK</p>'
             f'<p class="sub">Body 13.5 · Inter, for descriptions and helper text across the app.</p><p class="lab">Overline 11.5 · step 1 of 5</p></div>')
    buttons = (cell("Primary", f'<a class="cta">Continue {ico("arrow",18,w=2.4)}</a>', 240) + cell("Dark", '<a class="cta2">View details</a>', 200)
               + cell("Secondary", '<a class="g ghost">Skip</a>', 140) + cell("Text", f'<a class="ghost" style="color:{ORANGE}">See all</a>', 120)
               + cell("Icon", f'<div class="row"><span class="gs ib">{ico("back",20,w=2.2)}</span><span class="gs ib">{ico("bell",20)}</span><span style="width:50px;height:50px;border-radius:14px;background:{DEEP};display:flex;align-items:center;justify-content:center">{ico("list",20,"#FFFFFF",2.2)}</span></div>', 180)
               + cell("Danger", '<a class="cta" style="background:#B42318;color:#fff">Delete my account</a>', 240))
    inputs = (cell("Search + filter", f'<div class="row" style="gap:10px"><div class="g field" style="flex:1">{ico("search",18,"#9AA0AE")}<span class="ph" style="font-size:14px">Search area, society, office</span></div><span style="width:52px;height:52px;border-radius:14px;background:{DEEP};display:flex;align-items:center;justify-content:center">{ico("list",20,"#FFFFFF",2.2)}</span></div>', 360)
              + cell("Text field", field("Full name", "Ananya Sharma"), 300) + cell("With icon", field("Office", "Infosys Phase 1, Hinjewadi", icon="building"), 300)
              + cell("Switch", '<div class="row"><span class="sw"></span><span class="sw off"></span></div>', 140))
    choices = (cell("Chips · one or many", chips(["Furnished", "Semi-furnished", "Unfurnished"], on=(0,)), 360)
               + cell("Must-have", chips(["Must-have", "Flexible"], mh=(0,)), 220)
               + cell("Segmented", '<div class="seg"><span class="on">For rent</span><span>Flatmates</span><span>PGs</span></div>', 300)
               + cell("Tags", '<div class="row" style="gap:6px"><span class="tag o">92% fit</span><span class="tag">Owner</span><span class="tag k">Verified</span></div>', 260))
    cats = "".join(f'<span class="cat {"on" if on else ""}"><span>{ico(i,22)}</span>{n}</span>' for i, n, on in [("home", "Rooms", True), ("building", "Flats", False), ("key", "PGs", False), ("people", "Flatmates", False), ("spark", "Co-living", False)])
    banner = (f'<div style="position:relative;width:358px;border-radius:20px;overflow:hidden;padding:18px;background:radial-gradient(120% 140% at 100% 0%,#FF7A45 0%,#E54A1A 40%,#B8320C 100%);color:#fff;display:flex;flex-direction:column;gap:6px;box-sizing:border-box;min-height:118px">'
              f'<p class="h2" style="max-width:210px">Post your property for <span style="font-family:\'Instrument Serif\',serif;font-style:italic;font-weight:400;font-size:24px">Free</span></p>'
              f'<p style="margin:0;font-size:12.5px;max-width:200px;opacity:.85">No brokerage. Verified tenants.</p>'
              f'<span style="align-self:flex-start;margin-top:6px;height:34px;padding:0 14px;border-radius:12px;background:#fff;color:#172033;display:flex;align-items:center;font-size:13px;font-weight:700">Post your property</span>'
              f'<img src="{IMG["exterior"]}" alt="" style="position:absolute;right:-20px;bottom:-20px;width:140px;height:140px;object-fit:cover;border-radius:70px;border:5px solid rgba(255,255,255,.5)"></div>')
    header = (f'<div class="row" style="width:358px"><span class="av" style="width:46px;height:46px">AS</span><div style="flex:1"><p class="sub" style="font-size:12.5px">Hello 👋</p><p class="h3">Ananya Sharma</p></div>'
              f'<span class="gs ib">{ico("bell",20)}</span></div>')
    sechead = f'<div class="row" style="width:358px;justify-content:space-between"><p class="h2">Top matches for you</p><span style="font-size:13px;font-weight:700;color:{ORANGE}">See all</span></div>'
    cards = (cell("Listing card · no icon buttons on cards", listing_card(IMG['bed'], "Private room in 3BHK", "Baner · 18 min to office", "₹13,500", "92%", tags=("Furnished",), height=330, specs=[("people", "1 flatmate"), ("home", "Own bath")]), 270)
             + cell("Compact row", f'<div class="gs card" style="padding:4px 14px">{mini_listing(IMG["balcony"], "Room with balcony", "Wakad · 22 min", "₹14,000", right="<span class=tag>85%</span>")}</div>', 360)
             + cell("Person row", f'<div class="gs card" style="padding:4px 14px">{person("RK", "Rajesh Kulkarni", "Owner · replies in about 2 hours", "<span class=\'tag k\'>Owner</span>")}</div>', 360)
             + cell("Menu row", f'<div class="gs card" style="padding:4px 14px">{menu_row("shield", "Verification", "Aadhaar via Digio, phone, email")}</div>', 360)
             + cell("Question card", q("Furnishing preference", ["Furnished", "Semi-furnished", "Unfurnished", "No preference"], on=(0,)), 360)
             + cell("Progress", stepper(2, 5, "Location & connectivity").replace('padding:0 16px 6px', 'padding:0'), 360))
    navbar = f'<div style="position:relative;width:390px;height:74px;border-radius:16px;overflow:hidden;border:1px solid #EEF0F4">{nav("home")}</div>'
    body = f"""<div style="padding:56px;display:flex;flex-direction:column;gap:44px">
<div class="row" style="justify-content:space-between"><div>{wordmark(size=40)}<p class="h1" style="font-size:40px;margin-top:8px">UI kit</p><p class="sub" style="font-size:15px">Clean, white and calm. Orange for action, ink for text. Photos carry the warmth.</p></div></div>
{section('Colours', colors, 'HomiziColors only. White text on button orange (#D63E12, 4.6:1); never text on yellow.')}
{section('Type', type_, 'Plus Jakarta Sans for headings, Inter for body. One italic accent word at most.')}
{section('Buttons', buttons, 'Radius 16 for buttons, 14 for fields, 20 for cards.')}
{section('Inputs', inputs)}
{section('Choices', choices, 'Every question uses chips: filled orange with white text when picked, ink when a must-have.')}
{section('Home header, categories, banner', header + '<div class="row" style="gap:6px">' + cats + '</div>' + banner + sechead)}
{section('Cards & rows', cards)}
{section('Bottom navigation', navbar, 'Full-width white bar with labels. The active tab is orange.')}
</div>"""
    return page("UI kit", body).replace('width: 390px; height: 844px', 'width: 1280px; height: 2200px').replace('"width":390,"height":844', '"width":1280,"height":2200')
