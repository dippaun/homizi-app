// Screenshot helper: node scripts/shots.cjs <url> <outdir> [mode]
const { chromium } = require('/workspace/pw/node_modules/playwright-core');
const url = process.argv[2], out = process.argv[3], mode = process.argv[4] || 'all';
(async () => {
  const b = await chromium.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox', '--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const run = async (name, vp, mobile) => {
    const p = await b.newPage({ viewport: vp, deviceScaleFactor: 1, isMobile: mobile, hasTouch: mobile });
    const errs = [];
    p.on('pageerror', (e) => errs.push(e.message)); p.on('console', (m) => m.type() === 'error' && errs.push(m.text()));
    await p.goto(url, { waitUntil: 'networkidle' });
    await p.waitForTimeout(4000);
    const H = await p.evaluate(() => document.querySelector('#top').offsetHeight - innerHeight);
    const go = async (y, wait = 2600) => { await p.evaluate((y) => { const l = window.__lenis; if (l) l.scrollTo(y, { immediate: true }); else window.scrollTo(0, y); }, y); await p.waitForTimeout(wait); };
    const shot = async (f) => p.screenshot({ path: `${out}/${name}_${f}.png`, timeout: 90000 });
    for (const [f, t] of [['01_skyline', 0], ['02_pol', 0.2], ['03_street', 0.36], ['04_facade', 0.55], ['05_doors', 0.68], ['06_interior', 0.86], ['07_cta', 0.97]]) { await go(Math.round(H * t), 3500); await shot(f); }
    if (mode !== 'journey') {
      for (const [f, sel, off] of [['08_intro', 'section:nth-of-type(2)', 0], ['09_marquee', 'section:nth-of-type(3)', 0], ['10_swipe', '#swipe', 60], ['11_roomie', '#roomie', 40], ['12_cards', '#how-steps', 0], ['14_how', '#how', 0], ['15_hero', 'section:has(img[alt^="A warm"])', 0], ['16_city', '#city', 0], ['17_cta', '#cta', 0], ['18_footer', 'footer', 0]]) {
        const y = await p.evaluate(([s, o]) => { const e = document.querySelector(s); return e ? e.getBoundingClientRect().top + scrollY + o : 0; }, [sel, off]);
        await go(y, f === '12_cards' ? 3500 : 1800); await shot(f);
        if (f === '12_cards' && !mobile) { await go(y + 1100, 3500); await shot('13_cards_scrolled'); }
        if (f === '14_how' && !mobile) { await p.mouse.move(700, 470); await p.waitForTimeout(400); await p.mouse.move(720, 480, { steps: 5 }); await p.waitForTimeout(900); await shot('14_how_hover'); }
        if (f === '10_swipe' && !mobile) { const c = await p.$('#swipe-top'); const bb = await c.boundingBox(); await p.mouse.move(bb.x + bb.width / 2, bb.y + 200); await p.mouse.down(); await p.mouse.move(bb.x + bb.width / 2 + 90, bb.y + 215, { steps: 8 }); await p.waitForTimeout(300); await shot('10b_swipe_drag'); await p.mouse.up(); await p.waitForTimeout(600); }
      }
    }
    console.log(name, 'errors:', JSON.stringify(errs.slice(0, 8)));
    await p.close();
  };
  if (mode !== 'mobile') await run('d', { width: 1440, height: 900 }, false);
  if (mode !== 'desktop') await run('m', { width: 390, height: 844 }, true);
  await b.close();
})();
