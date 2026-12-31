// Frame-by-frame scroll capture -> shots/scroll.mp4 (~20 s @ 30 fps)
const { chromium } = require('/workspace/pw/node_modules/playwright-core');
const { execSync } = require('child_process');
const fs = require('fs');
const url = process.argv[2], dir = '/workspace/homizi-site-work/frames';
fs.rmSync(dir, { recursive: true, force: true }); fs.mkdirSync(dir, { recursive: true });
(async () => {
  const b = await chromium.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox', '--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const p = await b.newPage({ viewport: { width: 1280, height: 720 } });
  await p.goto(url, { waitUntil: 'networkidle' });
  await p.waitForTimeout(4000);
  const J = await p.evaluate(() => document.querySelector('#top').offsetHeight - innerHeight);
  const T = await p.evaluate(() => document.documentElement.scrollHeight - innerHeight);
  const ease = (t) => t < 0.5 ? 2 * t * t : 1 - Math.pow(-2 * t + 2, 2) / 2;
  const frames = [];
  for (let i = 0; i < 165; i++) frames.push(J * ease(i / 164));          // 11 s journey @15fps
  for (let i = 1; i <= 135; i++) frames.push(J + (T - J) * (i / 135));   // 9 s rest of the page
  const cdp = await p.context().newCDPSession(p);
  let n = 0;
  for (const y of frames) {
    await p.evaluate((y) => { window.__lenis.scrollTo(y, { immediate: true }); const j = window.__journey; j.p = j.target; }, y);
    await p.evaluate(() => new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r))));
    const r = await cdp.send('Page.captureScreenshot', { format: 'jpeg', quality: 88 });
    fs.writeFileSync(`${dir}/f_${String(n++).padStart(4, '0')}.jpg`, Buffer.from(r.data, 'base64'));
  }
  await b.close();
  execSync(`ffmpeg -loglevel error -y -framerate 15 -i ${dir}/f_%04d.jpg -vf minterpolate=fps=30:mi_mode=blend -c:v libx264 -pix_fmt yuv420p -crf 22 -movflags +faststart /workspace/homizi-site/shots/scroll.mp4`);
  console.log('video done', n);
})();
