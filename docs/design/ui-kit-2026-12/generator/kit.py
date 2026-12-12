"""Shared building blocks for the Homizi full-app design canvas (row 2 style)."""
import html

ORANGE = "#F75620"
INK = "#172033"
SOFT = "#5B6475"
MESH = "#FAF8F6"
DEEP = "#D63E12"

IMG = {
    "living": "/_blob/fc3ee165c8528dbee8d17f5a3bfe27f6",
    "bed": "/_blob/62237b968bfe1b890c69e7da6185a56f",
    "kitchen": "/_blob/05667e6b6d73f3cc2bfc1aa621731ea4",
    "balcony": "/_blob/405f3f5176634dc4206b491286fb99b3",
    "exterior": "/_blob/ef6a371bcf70b78e374cc8c4b11a08ba",
    "living2": "/_blob/fa8ec7c9249d443e0fe0287f32e6efdf",
    "bed2": "/_blob/f03c60b46ea8eaabd9387d0a70fda09b",
}

ICON = {
    "back": "m15 5-7 7 7 7",
    "home": "M3 11 12 4l9 7v9h-6v-6H9v6H3z",
    "search": "M11 4a7 7 0 1 0 0 14 7 7 0 0 0 0-14zM20 20l-3.5-3.5",
    "people": "M9 11a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM3 20c0-3.5 2.7-6 6-6s6 2.5 6 6M17 11a2.5 2.5 0 1 0 0-5M16 14.5c3 .3 5 2.5 5 5.5",
    "chat": "M4 5h16v11H8l-4 4z",
    "user": "M12 12a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM4 21c0-4 3.6-7 8-7s8 3 8 7",
    "pin": "M12 21s-7-6-7-11a7 7 0 0 1 14 0c0 5-7 11-7 11zM12 12a2 2 0 1 0 0-4 2 2 0 0 0 0 4z",
    "check": "M5 12.5 10 17 19 7",
    "arrow": "M5 12h14M13 6l6 6-6 6",
    "chev": "m9 5 7 7-7 7",
    "bell": "M6 16V11a6 6 0 1 1 12 0v5l2 2H4zM10 20a2 2 0 0 0 4 0",
    "heart": "M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.6-7 10-7 10z",
    "drag": "M5 8h14M5 12h14M5 16h14",
    "plus": "M12 5v14M5 12h14",
    "cal": "M4 6h16v14H4zM4 10h16M8 3v4M16 3v4",
    "doc": "M7 3h7l5 5v13H7zM14 3v5h5",
    "shield": "M12 3 5 6v6c0 4.5 3 7.5 7 9 4-1.5 7-4.5 7-9V6z",
    "phone": "M6 3h4l2 5-2.5 1.5a11 11 0 0 0 5 5L16 12l5 2v4a2 2 0 0 1-2 2A17 17 0 0 1 4 5a2 2 0 0 1 2-2z",
    "mail": "M4 6h16v12H4zM4 7l8 6 8-6",
    "camera": "M4 8h4l2-3h4l2 3h4v11H4zM12 17a4 4 0 1 0 0-8 4 4 0 0 0 0 8z",
    "gear": "M12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM19 12a7 7 0 0 0-.1-1.2l2-1.6-2-3.4-2.4 1a7 7 0 0 0-2-1.2L14 3h-4l-.5 2.6a7 7 0 0 0-2 1.2l-2.4-1-2 3.4 2 1.6A7 7 0 0 0 5 12c0 .4 0 .8.1 1.2l-2 1.6 2 3.4 2.4-1a7 7 0 0 0 2 1.2L10 21h4l.5-2.6a7 7 0 0 0 2-1.2l2.4 1 2-3.4-2-1.6c.1-.4.1-.8.1-1.2z",
    "help": "M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM9.5 9a2.5 2.5 0 1 1 3.5 2.3c-.6.3-1 .8-1 1.5V14M12 17.5v.01",
    "tool": "M14 6a4 4 0 0 0 5 5l-9 9-3-3 9-9a4 4 0 0 1-2-2z",
    "rupee": "M7 5h10M7 9h10M13 5c2 0 3 1.5 3 4s-2 4-5 4H8l7 6",
    "building": "M5 21V4h10v17M15 9h4v12M8 8h2M8 12h2M8 16h2",
    "clock": "M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM12 7v5l3 2",
    "map": "M9 4 3 6v14l6-2 6 2 6-2V4l-6 2zM9 4v14M15 6v14",
    "upload": "M12 16V4M7 9l5-5 5 5M4 16v4h16v-4",
    "trash": "M5 7h14M10 7V4h4v3M7 7l1 13h8l1-13",
    "eye": "M2 12s4-7 10-7 10 7 10 7-4 7-10 7S2 12 2 12zM12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6z",
    "send": "M4 12 20 4l-6 16-3-7z",
    "star": "m12 4 2.5 5 5.5.8-4 3.9.9 5.5L12 16.6 7.1 19.2l.9-5.5-4-3.9L9.5 9z",
    "list": "M8 6h12M8 12h12M8 18h12M4 6v.01M4 12v.01M4 18v.01",
    "key": "M8 15a4 4 0 1 1 3.5-6H21v3h-2v3h-3v-3h-4.5A4 4 0 0 1 8 15z",
    "logout": "M15 4h4v16h-4M10 8l-4 4 4 4M6 12h10",
    "x": "M6 6l12 12M18 6 6 18",
    "spark": "M12 3v4M12 17v4M3 12h4M17 12h4M6 6l2.5 2.5M15.5 15.5 18 18M6 18l2.5-2.5M15.5 8.5 18 6",
}


def esc(s):
    return html.escape(str(s), quote=True)


def ico(name, size=20, color="currentColor", w=2):
    return (
        f'<svg width="{size}" height="{size}" viewBox="0 0 24 24" fill="none" stroke="{color}" '
        f'stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">'
        f'<path d="{ICON[name]}"/></svg>'
    )


CSS = """
body{margin:0}
a{color:inherit;text-decoration:none}
*{-webkit-font-smoothing:antialiased}
.ns{scrollbar-width:none}.ns::-webkit-scrollbar{display:none}
.g{background:#F4F2EF;border:1px solid rgba(23,32,51,.04)}
.gs{background:#FFFFFF;border:1px solid rgba(23,32,51,.06);box-shadow:0 1px 2px rgba(23,32,51,.04),0 8px 24px -6px rgba(23,32,51,.08)}
.ib{width:42px;height:42px;border-radius:21px;display:flex;align-items:center;justify-content:center;color:#172033;flex:none}
.h1{font-family:'Plus Jakarta Sans',sans-serif;font-size:30px;line-height:1.1;font-weight:800;letter-spacing:-.035em;margin:0}
.h2{font-family:'Plus Jakarta Sans',sans-serif;font-size:19px;line-height:1.2;font-weight:800;letter-spacing:-.02em;margin:0}
.h3{font-family:'Plus Jakarta Sans',sans-serif;font-size:15.5px;font-weight:700;letter-spacing:-.01em;margin:0}
.it{font-family:'Instrument Serif',serif;font-style:italic;font-weight:400;letter-spacing:0;color:#D63E12}
.sub{font-size:13.5px;line-height:1.5;color:#5B6475;margin:0}
.lab{font-size:11px;font-weight:700;letter-spacing:.08em;text-transform:uppercase;color:#8A90A0}
.num{font-variant-numeric:tabular-nums}
.card{border-radius:22px;padding:16px}
.chips{display:flex;flex-wrap:wrap;gap:8px}
.chip{height:38px;padding:0 15px;border-radius:12px;display:inline-flex;align-items:center;gap:6px;font-size:13.5px;font-weight:600;color:#172033;background:#FFFFFF;border:1px solid rgba(23,32,51,.10);transition:all .2s}
.chip.on{background:#D63E12;color:#FFFFFF;border-color:#D63E12;box-shadow:0 6px 14px -4px rgba(214,62,18,.45)}
.chip.mh{background:#172033;color:#FFFFFF;border-color:#172033}
.cta{height:56px;border-radius:16px;background:linear-gradient(180deg,#E54A1A 0%,#D63E12 100%);color:#FFFFFF;display:flex;align-items:center;justify-content:center;gap:8px;font-size:16px;font-weight:700;letter-spacing:-.01em;box-shadow:inset 0 1px 0 rgba(255,255,255,.22),0 10px 24px -8px rgba(214,62,18,.6)}
.cta2{height:56px;border-radius:16px;background:#172033;color:#FFFFFF;display:flex;align-items:center;justify-content:center;gap:8px;font-size:15.5px;font-weight:700;box-shadow:inset 0 1px 0 rgba(255,255,255,.12),0 10px 24px -10px rgba(23,32,51,.5)}
.ghost{height:52px;border-radius:16px;display:flex;align-items:center;justify-content:center;gap:8px;font-size:15px;font-weight:700;color:#172033}
.field{height:54px;border-radius:14px;padding:0 16px;display:flex;align-items:center;gap:10px;font-size:15px;color:#172033;background:#FFFFFF;border:1px solid rgba(23,32,51,.10)}
.g.field{background:#F4F2EF;border-color:transparent}
.ph{color:#9AA0AE}
.row{display:flex;align-items:center;gap:12px}
.li{display:flex;align-items:center;gap:12px;padding:13px 2px;border-bottom:1px solid rgba(23,32,51,.06)}
.li:last-child{border-bottom:none}
.av{width:44px;height:44px;border-radius:22px;display:flex;align-items:center;justify-content:center;font-weight:800;font-size:15px;color:#FFFFFF;flex:none;background:linear-gradient(135deg,#F75620,#B8320C)}
.tag{padding:5px 9px;border-radius:8px;font-size:11.5px;font-weight:700;background:#F4F2EF;color:#172033;white-space:nowrap}
.tag.o{background:#D63E12;color:#FFFFFF}
.tag.k{background:#172033;color:#FFFFFF}
.tag.v{background:#E8F5EE;color:#0F6B3A}
.bar{height:6px;border-radius:3px;background:#EFEBE6;overflow:hidden}
.bar>i{display:block;height:100%;border-radius:3px;background:linear-gradient(90deg,#F75620,#D63E12)}
.sw{width:50px;height:30px;border-radius:15px;background:#D63E12;position:relative;flex:none}
.sw:after{content:'';position:absolute;right:3px;top:3px;width:24px;height:24px;border-radius:12px;background:#FFFFFF;box-shadow:0 2px 6px rgba(0,0,0,.2)}
.sw.off{background:#DAD6D1}.sw.off:after{right:auto;left:3px}
.ring{width:104px;height:104px;border-radius:52px;display:flex;align-items:center;justify-content:center;background:linear-gradient(180deg,#E54A1A,#D63E12);box-shadow:0 0 0 12px rgba(247,86,32,.10),0 0 0 26px rgba(247,86,32,.05),0 20px 40px -10px rgba(214,62,18,.55)}
.ring>svg{stroke:#FFFFFF}
.cat{display:flex;flex-direction:column;align-items:center;gap:7px;font-size:11.5px;font-weight:600;color:#5B6475;flex:none;width:62px}
.cat>span{width:56px;height:56px;border-radius:18px;display:flex;align-items:center;justify-content:center;background:#FFFFFF;border:1px solid rgba(23,32,51,.07);color:#172033;box-shadow:0 6px 16px -8px rgba(23,32,51,.18)}
.cat.on{color:#172033;font-weight:700}.cat.on>span{background:linear-gradient(180deg,#E54A1A,#D63E12);border-color:#D63E12;color:#FFFFFF;box-shadow:0 10px 20px -8px rgba(214,62,18,.6)}
.seg{display:inline-grid;grid-auto-flow:column;gap:2px;padding:3px;border-radius:12px;background:#EFEBE6}
.seg>*{height:32px;padding:0 14px;border-radius:9px;display:flex;align-items:center;justify-content:center;font-size:13px;font-weight:600;color:#5B6475}
.seg>.on{background:#FFFFFF;color:#172033;font-weight:700;box-shadow:0 1px 2px rgba(23,32,51,.08),0 3px 8px rgba(23,32,51,.08)}
.on-o{background:linear-gradient(180deg,#E54A1A,#D63E12);color:#FFFFFF}
@keyframes fu{from{opacity:0;transform:translateY(10px)}to{opacity:1;transform:none}}.fu{animation:fu .5s cubic-bezier(.2,.8,.2,1) both}
@keyframes pop{0%{transform:scale(.6);opacity:0}60%{transform:scale(1.06);opacity:1}100%{transform:none}}.pop{animation:pop .6s cubic-bezier(.2,.8,.2,1) both}
@keyframes kb{from{transform:scale(1.02)}to{transform:scale(1.1)}}.kb{animation:kb 14s ease-in-out infinite alternate}
.press{transition:transform .2s cubic-bezier(.2,.8,.2,1)}.press:active{transform:scale(.97)}
.glow{}
"""

FONTS = (
    '<link rel="preconnect" href="https://fonts.googleapis.com">'
    '<link href="https://fonts.googleapis.com/css2?family=Plus+Jakarta+Sans:wght@500;600;700;800'
    '&family=Instrument+Serif:ital@1&family=Inter:wght@400;500;600;700;800&display=swap" rel="stylesheet">'
)

BLOBS = (
    '<div class="glow" style="position:absolute;left:-90px;top:-70px;width:300px;height:300px;border-radius:50%;'
    'background:radial-gradient(circle,rgba(247,86,32,.30),rgba(247,86,32,0) 70%)"></div>'
    '<div class="glow" style="position:absolute;right:-110px;top:300px;width:320px;height:320px;border-radius:50%;'
    'animation-delay:1.2s;background:radial-gradient(circle,rgba(167,120,240,.26),rgba(167,120,240,0) 70%)"></div>'
)


STATUS = (
    '<div style="position:absolute;left:0;right:0;top:0;height:44px;padding:0 26px;display:flex;align-items:center;justify-content:space-between;'
    'font-family:Inter,sans-serif;font-size:15px;font-weight:700;color:#172033;pointer-events:none;z-index:5;'
    'background:linear-gradient(to bottom,rgba(250,248,246,.92),rgba(250,248,246,0))"><span class="num">9:41</span>'
    '<span style="display:flex;gap:6px;align-items:center"><svg width="18" height="11" viewBox="0 0 18 11"><rect x="0" y="7" width="3" height="4" rx="1" fill="#172033"/><rect x="5" y="5" width="3" height="6" rx="1" fill="#172033"/><rect x="10" y="2.5" width="3" height="8.5" rx="1" fill="#172033"/><rect x="15" y="0" width="3" height="11" rx="1" fill="#172033"/></svg>'
    '<svg width="16" height="11" viewBox="0 0 16 11"><path d="M8 2.5c2.3 0 4.4.9 6 2.4l1-1C13.2 2.1 10.7 1 8 1S2.8 2.1 1 3.9l1 1c1.6-1.5 3.7-2.4 6-2.4zm0 3c1.5 0 2.8.6 3.8 1.5l1-1C11.6 4.9 9.9 4 8 4S4.4 4.9 3.2 6l1 1C5.2 6.1 6.5 5.5 8 5.5zM8 8.5l-2 2 2 .5 2-.5z" fill="#172033"/></svg>'
    '<svg width="26" height="12" viewBox="0 0 26 12"><rect x=".5" y=".5" width="22" height="11" rx="3.5" fill="none" stroke="#172033" opacity=".4"/><rect x="2" y="2" width="17" height="8" rx="2" fill="#172033"/><rect x="24" y="4" width="1.5" height="4" rx=".75" fill="#172033" opacity=".4"/></svg></span></div>'
    '<div style="position:absolute;left:50%;bottom:7px;transform:translateX(-50%);width:134px;height:5px;border-radius:3px;background:#172033;z-index:6;pointer-events:none"></div>'
)


def page(title, body, overlay="", bg=MESH, blobs=False):
    """One 390x844 phone artboard. body scrolls; overlay is fixed on top."""
    return f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>{esc(title)}</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
{FONTS}
<style>{CSS}</style>
</helmet>
<div style="width: 390px; height: 844px; position: relative; overflow: hidden; background: {bg}; color: #172033; font-family: Inter, sans-serif">
{BLOBS if blobs else ''}
<div class="ns" style="position: absolute; inset: 0; overflow-y: auto; padding-top: 44px; box-sizing: border-box">
{body}
</div>
{overlay}
{STATUS}
</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":390,"height":844}}}}'>
class Component extends DCLogic {{
renderVals() {{ return {{}}; }}
}}
</script>
</body>
</html>
"""


def back(href):
    return f'<a href="{href}" aria-label="Back" class="gs ib">{ico("back", 20, w=2.2)}</a>'


def topbar(title, back_to=None, right="", sub=""):
    b = back(back_to) if back_to else ""
    big = not back_to and title
    t = f'<div style="flex:1;min-width:0"><p class="{"h1" if big else "h2"}" style="{"font-size:32px" if big else ""}">{esc(title)}</p>' + (
        f'<p class="sub" style="font-size:13px">{esc(sub)}</p>' if sub else ""
    ) + "</div>"
    return f'<div class="row" style="padding:14px 16px 6px;position:relative">{b}{t}{right}</div>'


def wordmark(color=INK, size=24):
    return (
        f'<span style="font-family:\'Bricolage Grotesque\',sans-serif;font-size:{size}px;font-weight:800;'
        f'letter-spacing:-.03em;color:{color}">homizi<span style="color:{ORANGE}">.</span></span>'
    )


def chips(options, on=(), mh=()):
    out = []
    for i, o in enumerate(options):
        cls = "chip"
        if i in mh:
            cls += " mh"
        elif i in on:
            cls += " on"
        check = ico("check", 14, w=2.6) if (i in on or i in mh) else ""
        out.append(f'<span class="{cls}">{check}{esc(o)}</span>')
    return '<div class="chips">' + "".join(out) + "</div>"


def q(title, options, on=(), hint="", mh=()):
    h = f'<p class="sub" style="font-size:12.5px;margin-top:2px">{esc(hint)}</p>' if hint else ""
    return (
        f'<div class="gs card fu" style="display:flex;flex-direction:column;gap:12px">'
        f'<div><p class="h3">{esc(title)}</p>{h}</div>{chips(options, on, mh)}</div>'
    )


def field(label, value, placeholder=False, icon=None):
    i = ico(icon, 18, ORANGE) if icon else ""
    v = f'<span class="ph">{esc(value)}</span>' if placeholder else esc(value)
    return (
        f'<div style="display:flex;flex-direction:column;gap:6px"><span class="lab">{esc(label)}</span>'
        f'<div class="g field">{i}<span style="flex:1">{v}</span></div></div>'
    )


def card(inner, gap=12, pad=16, extra=""):
    return f'<div class="gs card fu" style="display:flex;flex-direction:column;gap:{gap}px;padding:{pad}px;{extra}">{inner}</div>'


def stack(*parts, gap=14, pad="8px 16px 140px"):
    return f'<div style="display:flex;flex-direction:column;gap:{gap}px;padding:{pad};position:relative">' + "".join(parts) + "</div>"


def bottom(primary, href="#", secondary=None, sec_href="#", note=""):
    sec = f'<a href="{sec_href}" class="ghost">{esc(secondary)}</a>' if secondary else ""
    n = f'<p class="sub" style="font-size:12px;text-align:center">{esc(note)}</p>' if note else ""
    return (
        '<div style="position:absolute;left:0;right:0;bottom:0;padding:12px 16px 18px;'
        'background:linear-gradient(to top,rgba(250,236,232,.96) 55%,rgba(250,236,232,0));display:flex;flex-direction:column;gap:6px">'
        f'{n}<a href="{href}" class="cta press">{esc(primary)} {ico("arrow", 18, w=2.4)}</a>{sec}</div>'
    )


def stepper(step, total, label):
    pct = int(step / total * 100)
    return (
        f'<div style="padding:0 16px 6px"><div class="row" style="justify-content:space-between;margin-bottom:8px">'
        f'<span class="lab">Step {step} of {total}</span><span class="sub" style="font-size:12.5px;font-weight:600">{esc(label)}</span></div>'
        f'<div class="bar"><i style="width:{pct}%"></i></div></div>'
    )


NAV_TABS = [("home", "Home", "B1-Home.dc.html"), ("search", "Search", "B2-Results.dc.html"),
            ("people", "Roommates", "F1-Roommates.dc.html"), ("chat", "Chats", "E3-Chats.dc.html"),
            ("user", "Profile", "H1-Profile.dc.html")]


def nav(active, tabs=None):
    items = []
    for key, label, href in tabs or NAV_TABS:
        on = key == active
        icon = (f'<span style="width:52px;height:30px;border-radius:15px;display:flex;align-items:center;justify-content:center;'
                f'{"background:#FFF0EA" if on else ""}">{ico(key, 21, DEEP if on else "#8A90A0", 2.1 if on else 1.8)}</span>')
        items.append(
            f'<a href="{href}" style="flex:1;display:flex;flex-direction:column;align-items:center;gap:3px;'
            f'font-size:11px;font-weight:{700 if on else 500};color:{INK if on else "#8A90A0"}">{icon}{label}</a>'
        )
    return (
        '<nav style="position:absolute;left:0;right:0;bottom:0;height:86px;background:rgba(255,255,255,.86);'
        'backdrop-filter:blur(20px) saturate(1.8);-webkit-backdrop-filter:blur(20px) saturate(1.8);border-top:1px solid rgba(23,32,51,.06);'
        'display:flex;align-items:flex-start;padding:8px 6px 0;box-sizing:border-box;z-index:4">' + "".join(items) + "</nav>"
    )


def listing_card(img, title, place, price, fit, href="B7-Listing.dc.html", tags=(), per="/month", height=300, specs=None):
    """Photo on top, details on white below. No icon buttons on listing cards."""
    ph = max(150, height - 140)
    t = "".join(f'<span class="tag">{esc(x)}</span>' for x in tags)
    sp = specs or []
    sp_html = "".join(f'<span class="row" style="gap:5px;font-size:12px;color:{SOFT}">{ico(i, 14, SOFT)}{esc(x)}</span>' for i, x in sp)
    return (
        f'<a href="{href}" class="gs press fu" style="display:block;border-radius:24px;overflow:hidden;flex:none">'
        f'<div style="position:relative;height:{ph}px"><img src="{img}" alt="{esc(title)}" style="width:100%;height:100%;object-fit:cover;display:block">'
        f'<span class="tag" style="position:absolute;left:12px;top:12px;background:rgba(255,255,255,.92);color:#172033;backdrop-filter:blur(8px)"><span style="color:#D63E12">●</span> {esc(fit)} match</span></div>'
        f'<div style="padding:12px 14px 14px;display:flex;flex-direction:column;gap:5px">'
        f'<div class="row" style="justify-content:space-between"><span style="font-size:18px;font-weight:800">{esc(price)}'
        f'<span style="font-size:12px;font-weight:500;color:{SOFT}"> {per}</span></span><div class="row" style="gap:6px">{t}</div></div>'
        f'<span class="h3">{esc(title)}</span>'
        f'<span class="row" style="gap:5px;font-size:12.5px;color:{SOFT}">{ico("pin", 14, ORANGE)}{esc(place)}</span>'
        + (f'<div class="row" style="gap:14px;margin-top:2px">{sp_html}</div>' if sp else "")
        + '</div></a>'
    )


def mini_listing(img, title, place, price, href="B7-Listing.dc.html", right=""):
    return (
        f'<a href="{href}" class="li press" style="gap:12px">'
        f'<img src="{img}" alt="{esc(title)}" style="width:76px;height:76px;border-radius:18px;object-fit:cover;flex:none">'
        f'<div style="flex:1;min-width:0;display:flex;flex-direction:column;gap:3px">'
        f'<span class="h3">{esc(title)}</span><span class="sub" style="font-size:12.5px">{esc(place)}</span>'
        f'<span style="font-weight:800;font-size:15px">{esc(price)}<span style="font-size:11.5px;font-weight:500;color:{SOFT}"> /month</span></span></div>'
        f'{right}</a>'
    )


def person(initials, name, line, right="", href=None):
    tag = "a" if href else "div"
    h = f' href="{href}"' if href else ""
    return (
        f'<{tag}{h} class="li"><span class="av">{esc(initials)}</span>'
        f'<div style="flex:1;min-width:0"><p class="h3">{esc(name)}</p><p class="sub" style="font-size:12.5px">{esc(line)}</p></div>{right}</{tag}>'
    )


def menu_row(icon, label, sub="", href="#", right=None):
    r = right if right is not None else ico("chev", 18, SOFT)
    s = f'<p class="sub" style="font-size:12.5px">{esc(sub)}</p>' if sub else ""
    return (
        f'<a href="{href}" class="li"><span class="g ib" style="width:40px;height:40px">{ico(icon, 18, ORANGE)}</span>'
        f'<div style="flex:1;min-width:0"><p class="h3" style="font-size:15px">{esc(label)}</p>{s}</div>{r}</a>'
    )


def done(title, accent, text, primary, href, secondary=None, sec_href="#", icon="check", extra=""):
    """Confirmation screen at the end of a flow."""
    sec = f'<a href="{sec_href}" class="ghost g" style="height:52px;border-radius:26px">{esc(secondary)}</a>' if secondary else ""
    body = (
        '<div style="min-height:844px;display:flex;flex-direction:column;align-items:center;justify-content:center;'
        'text-align:center;padding:40px 28px 60px;gap:18px;position:relative;box-sizing:border-box">'
        f'<div class="ring pop">{ico(icon, 46, "#FFFFFF", 2.6)}</div>'
        f'<p class="h1 fu">{esc(title)} <span class="it">{esc(accent)}</span></p>'
        f'<p class="sub fu" style="font-size:15px;max-width:300px">{esc(text)}</p>{extra}'
        f'<div style="width:100%;display:flex;flex-direction:column;gap:10px;margin-top:10px">'
        f'<a href="{href}" class="cta press">{esc(primary)} {ico("arrow", 18, w=2.4)}</a>{sec}</div></div>'
    )
    return body


def hero_photo(img, height=300, top="", bottom_html=""):
    return (
        f'<section style="position:relative;height:{height}px;overflow:hidden">'
        f'<img class="kb" src="{img}" alt="" style="position:absolute;inset:0;width:100%;height:100%;object-fit:cover">'
        f'<div style="position:absolute;inset:0;background:linear-gradient(to bottom,rgba(16,22,36,.28),rgba(16,22,36,0) 30%,rgba(247,248,250,0) 70%,rgba(247,248,250,.95))"></div>'
        f'<div style="position:absolute;left:14px;right:14px;top:14px">{top}</div>{bottom_html}</section>'
    )
