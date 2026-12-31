# HOMIZI — marketing site (Gujarat 3D scroll journey)

Next.js 15 (App Router, static export) · TypeScript · Tailwind v4 · React Three Fiber · GSAP ScrollTrigger · Lenis.

## Build
```bash
npm install
npm run build                 # -> out/  (relative asset paths: works from any folder)
NEXT_PUBLIC_BASE_PATH=/homizi-site npm run build   # GitHub Pages project subpath
npm run serve                 # preview out/ on :4180
```

## Structure
- `components/Journey.tsx` – 720vh pinned 3D scroll journey, overlay lines, DRAG pan, static fallback (pre-rendered stills; `?static` forces it, `?lite` forces low detail)
- `components/scene/*` – procedural three.js world: Ahmedabad pol street (jharokhas, shutters, chhatris, water tanks, bunting, neem trees, Uttarayan kites), distant minarets + temple shikhara, the hero haveli with opening doors, and the interior (jhula, rangoli, diyas, brass lanterns, toran, jali, gaddi seating). Everything is merged into a few vertex-coloured meshes.
- `components/SwipeDemo.tsx` – Tinder-style example cards (drag/rotate, LIKE/NOPE stamps)
- `components/RoomieMatch.tsx` – lifestyle chips → animated compatibility ring over example profiles
- `components/Sections.tsx` – intro, marquee, pinned horizontal cards, hover list, hero image, Ahmedabad section
- `components/LiquidCTA.tsx` – WebGL liquid-distortion CTA headline
- `lib/content.ts` – all copy/data (listings and profiles are clearly marked examples)
- `scripts/relativize.mjs` – post-build rewrite of `/_next/` → `./_next/` when no basePath
- `scripts/stills.cjs`, `scripts/shots.cjs`, `scripts/video.cjs` – headless capture tools

## Content sources
HOMIZI app (dippaun.github.io/homizi-app) and its repo: brand colours (`homizi_colors.dart`), logo mark geometry (`homizi_mark.dart`), feature names, the demo photos in `public/img` (Unsplash/Pexels licences, see the app repo CREDITS files). 3D stills are rendered from this site's own scene.
