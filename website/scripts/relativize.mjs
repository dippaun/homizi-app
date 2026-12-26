// When no NEXT_PUBLIC_BASE_PATH is set, rewrite root-absolute asset URLs in the static export
// to relative ones, so the out/ folder can be opened from any sub-folder or host path.
import { readdirSync, readFileSync, writeFileSync, statSync } from 'node:fs';
import { join, extname } from 'node:path';
if (process.env.NEXT_PUBLIC_BASE_PATH) { console.log('[relativize] basePath set, skipping'); process.exit(0); }
const root = 'out';
const walk = (d) => readdirSync(d).flatMap((f) => { const p = join(d, f); return statSync(p).isDirectory() ? walk(p) : [p]; });
let n = 0;
for (const f of walk(root)) {
  const ext = extname(f);
  if (!['.html', '.js', '.css', '.txt'].includes(ext)) continue;
  let s = readFileSync(f, 'utf8'); const o = s;
  if (ext === '.css') s = s.replace(/url\(\/_next\/static\/media\//g, 'url(../media/');
  else if (ext === '.html' || ext === '.txt') {
    const depth = f.slice(root.length + 1).split('/').length - 1;
    const pre = depth ? '../'.repeat(depth) : './';
    s = s.replace(/(?<![.\w])\/_next\//g, pre + '_next/').replace(/(["'])\/favicon\.png/g, `$1${pre}favicon.png`);
  } else s = s.replace(/"\/_next\/"/g, '"./_next/"');
  if (s !== o) { writeFileSync(f, s); n++; }
}
console.log(`[relativize] rewrote ${n} files`);
