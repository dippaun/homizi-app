// Renders clean stills of the 3D journey (no overlay) into public/img/scene_N.jpg
const { chromium } = require('/workspace/pw/node_modules/playwright-core');
const url = process.argv[2];
(async () => {
  const b = await chromium.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox', '--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const p = await b.newPage({ viewport: { width: 1600, height: 1000 } });
  await p.goto(url, { waitUntil: 'networkidle' });
  await p.addStyleTag({ content: 'header, #top h1, #top h2, #top p, #top [data-cursor], #top a, #top .bg-gradient-to-b, #top .bottom-0, #top .top-24, .pointer-events-none.fixed { display:none !important }' });
  await p.waitForTimeout(4000);
  const H = await p.evaluate(() => document.querySelector('#top').offsetHeight - innerHeight);
  for (const [i, t] of [[0, 0.0], [1, 0.36], [2, 0.56], [3, 0.985]]) {
    await p.evaluate((y) => window.__lenis ? window.__lenis.scrollTo(y, { immediate: true }) : window.scrollTo(0, y), Math.round(H * t));
    await p.waitForTimeout(5000);
    await p.screenshot({ path: `public/img/scene_${i}.jpg`, type: 'jpeg', quality: 82, timeout: 90000 });
    console.log('still', i);
  }
  await b.close();
})();
