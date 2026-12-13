"""Writes docs/animations/preview.html: every animation playing, data inline."""
import json
import os

ROOT = os.path.join(os.path.dirname(__file__), '..', '..')
INFO = [
    ('splash_logo', 'Once', 'Splash / welcome logo'),
    ('searching_loader', 'Loop', 'Loading homes and matches'),
    ('like_sent', 'Once', 'Like or "I\'m Interested" sent'),
    ('its_a_match', 'Once', 'Mutual match'),
    ('success_tick', 'Once', 'Posted, saved, request sent'),
    ('otp_verified', 'Once', 'Sign-in code accepted'),
    ('location_permission', 'Intro, then loop', 'Turn on location (sign-up)'),
    ('empty_matches', 'Loop', 'No matches yet'),
    ('empty_chats', 'Loop', 'No chats yet'),
    ('empty_listings', 'Loop', 'No homes found / nothing saved'),
    ('pull_refresh', 'Loop', 'Pull to refresh (120×120)'),
    ('onboard_flat', 'Loop', 'Onboarding: find a flat'),
    ('onboard_flatmate', 'Loop', 'Onboarding: find a flatmate'),
    ('onboard_safe', 'Loop', 'Onboarding: verified and safe'),
]
items = []
for name, mode, use in INFO:
    data = json.load(open(os.path.join(ROOT, 'assets', 'animations', name + '.json')))
    items.append({'name': name, 'mode': mode, 'use': use,
                  'secs': round(data['op'] / data['fr'], 1), 'data': data})
html = '''<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>HOMIZI animations</title>
<meta name="claude:search" content="Preview of the 14 HOMIZI app animations as Lottie files, each playing in its own card with its length, whether it loops, and where it is used in the app. Flat orange and ink line art on white: logo, loaders, like, match, success tick, location, empty states, onboarding.">
<link href="https://fonts.googleapis.com/css2?family=Plus+Jakarta+Sans:wght@800&family=Inter:wght@400;600&display=swap" rel="stylesheet">
<style>
:root{color-scheme:light dark;--bg:light-dark(#fff,#0f1320);--card:light-dark(#faf8f6,#1a1f2e);--ink:light-dark(#172033,#eef0f5);--mut:light-dark(#5f6368,#a4a9b6);--line:light-dark(#ece9e5,#2a3040)}
:root[data-theme=light]{color-scheme:light}:root[data-theme=dark]{color-scheme:dark}
*{box-sizing:border-box;min-width:0}
body{margin:0;background:var(--bg);color:var(--ink);font:16px/1.5 Inter,system-ui,sans-serif}
@media (prefers-reduced-motion:reduce){*{animation:none!important;transition:none!important}}
header{background:#172033;color:#fff;padding:32px 20px}
header div{max-width:1240px;margin:0 auto}
h1{font:800 clamp(30px,5vw,46px)/1.05 "Plus Jakarta Sans",Inter,sans-serif;margin:0}
h1 i{color:#F75620}
header p{color:#c9cdd8;margin:10px 0 0;max-width:68ch}
main{max-width:1240px;margin:0 auto;padding:20px 16px 60px;display:grid;grid-template-columns:repeat(auto-fill,minmax(min(100%,270px),1fr));gap:14px}
.c{background:var(--card);border:1px solid var(--line);border-radius:20px;padding:12px;display:flex;flex-direction:column;gap:8px}
.s{aspect-ratio:1;background:#fff;border-radius:14px;cursor:pointer}
.s.small{display:grid;place-items:center}.s.small>div{width:30%}
.n{font-weight:600;font-family:ui-monospace,Menlo,monospace;font-size:14px}
.m{font-size:13px;color:var(--mut)}
.m b{color:#F75620;font-weight:600}
button{font:600 14px Inter,sans-serif;min-height:40px;border-radius:10px;border:1px solid var(--line);background:var(--bg);color:var(--ink);cursor:pointer}
button:focus-visible{outline:3px solid #F75620;outline-offset:2px}
</style>
<script src="https://cdnjs.cloudflare.com/ajax/libs/lottie-web/5.12.2/lottie_svg.min.js"></script>
</head><body>
<header><div><h1>HOMIZI <i>animations</i></h1>
<p>14 Lottie files in <code>assets/animations/</code>, already hooked into the app through <code>HomiziAnimation</code>. Tap a card to replay it. Orange #F75620, ink #172033 and white only; 60 fps.</p></div></header>
<main id="g"></main>
<script>
{
const ITEMS=__ITEMS__;
const g=document.getElementById('g');
const anims=[];
ITEMS.forEach((it,k)=>{
  const c=document.createElement('section');c.className='c';
  const s=document.createElement('div');s.className='s'+(it.name==='pull_refresh'?' small':'');
  const box=document.createElement('div');box.style.width='100%';box.style.height='100%';
  if(it.name==='pull_refresh'){box.style.height='auto';box.style.aspectRatio='1'}
  s.appendChild(box);
  const n=document.createElement('div');n.className='n';n.textContent=it.name+'.json';
  const m=document.createElement('div');m.className='m';
  const b=document.createElement('b');b.textContent=it.mode+' · '+it.secs+'s';
  m.append(b,document.createTextNode(' — '+it.use));
  const btn=document.createElement('button');btn.type='button';btn.textContent='Play again';
  c.append(s,n,m,btn);g.appendChild(c);
  if(!window.lottie)return;
  const loops=it.mode!=='Once';
  const a=lottie.loadAnimation({container:box,renderer:'svg',loop:false,autoplay:false,animationData:it.data});
  const marker=(it.data.markers||[]).find(x=>x.cm==='loop');
  const play=()=>{a.resetSegments(true);a.loop=false;a.goToAndPlay(0,true)};
  a.addEventListener('complete',()=>{
    if(marker){a.playSegments([marker.tm,marker.tm+marker.dr],true);a.loop=true;return}
    if(loops){play();return}
    setTimeout(play,1600);
  });
  if(matchMedia('(prefers-reduced-motion: reduce)').matches){a.goToAndStop(it.data.op-1,true)}else{play()}
  s.addEventListener('click',play);btn.addEventListener('click',play);
  anims.push(a);
});
}
</script>
</body></html>'''
html = html.replace('__ITEMS__', json.dumps(items, separators=(',', ':')).replace('</', '<\\/'))
out = os.path.join(ROOT, 'docs', 'animations', 'preview.html')
with open(out, 'w') as f:
    f.write(html)
print(out, len(html))
