'use client';
import { useEffect, useRef, useState } from 'react';
import dynamic from 'next/dynamic';
import { gsap } from 'gsap';
import { ScrollTrigger } from 'gsap/ScrollTrigger';
import { journey } from '@/lib/store';
import { asset, APP_URL } from '@/lib/site';

gsap.registerPlugin(ScrollTrigger);
const Scene = dynamic(() => import('./scene/Scene'), { ssr: false });

type Line = { a: number; b: number; big: string; it: string; sub?: string; cta?: boolean };
const LINES: Line[] = [
  { a: 0.08, b: 0.27, big: 'From the pols,', it: 'a home.', sub: 'Old-city Ahmedabad. Carved jharokhas, shared walls, shared chai.' },
  { a: 0.29, b: 0.48, big: 'A jharokha', it: 'of light.', sub: 'Rooms, PG beds and 1, 2, 3 BHK flats to rent.' },
  { a: 0.50, b: 0.70, big: 'A door', it: 'that opens.', sub: 'Your contact stays hidden until you both match.' },
  { a: 0.73, b: 1.01, big: 'Find yours', it: 'in a swipe.', sub: 'Matched on how you actually live.', cta: true },
];

function useLowPower() {
  const [state, set] = useState<{ ready: boolean; webgl: boolean; low: boolean }>({ ready: false, webgl: true, low: false });
  useEffect(() => {
    let webgl = false;
    try {
      const c = document.createElement('canvas');
      webgl = !!(c.getContext('webgl2') || c.getContext('webgl'));
    } catch {
      webgl = false;
    }
    const q = new URLSearchParams(location.search);
    const coarse = matchMedia('(pointer: coarse)').matches || innerWidth < 820;
    const weak = (navigator.hardwareConcurrency || 8) <= 4;
    if (q.has('static')) webgl = false;
    set({ ready: true, webgl, low: q.has('lite') || coarse || weak });
  }, []);
  return state;
}

export default function Journey() {
  const wrap = useRef<HTMLDivElement>(null);
  const lineRefs = useRef<(HTMLDivElement | null)[]>([]);
  const brand = useRef<HTMLDivElement>(null);
  const posters = useRef<(HTMLImageElement | null)[]>([]);
  const bar = useRef<HTMLDivElement>(null);
  const last = useRef({ x: 0, y: 0 });
  const { ready, webgl, low } = useLowPower();

  useEffect(() => {
    const st = ScrollTrigger.create({
      trigger: wrap.current,
      start: 'top top',
      end: 'bottom bottom',
      scrub: true,
      onUpdate: (s) => {
        journey.target = s.progress;
      },
    });
    let raf = 0;
    const tick = () => {
      const p = webgl ? journey.p : journey.target;
      if (!webgl) journey.p = journey.target;
      LINES.forEach((l, i) => {
        const el = lineRefs.current[i];
        if (!el) return;
        const fin = gsap.utils.clamp(0, 1, (p - l.a) / 0.05);
        const fout = l.b > 1 ? 1 : gsap.utils.clamp(0, 1, (l.b - p) / 0.05);
        const o = Math.min(fin, fout);
        el.style.opacity = String(o);
        el.style.transform = `translate3d(0, ${(1 - fin) * 36 - (1 - fout) * 28}px, 0)`;
        el.style.pointerEvents = o > 0.5 ? 'auto' : 'none';
      });
      if (brand.current) {
        const o = gsap.utils.clamp(0, 1, 1 - p / 0.12);
        brand.current.style.opacity = String(o);
        brand.current.style.transform = `translate3d(0, ${-p * 420}px, 0) scale(${1 + p * 0.6})`;
      }
      const stops = [0, 0.36, 0.6, 0.9];
      posters.current.forEach((img, i) => {
        if (!img) return;
        const d = Math.abs(p - stops[i]);
        img.style.opacity = String(gsap.utils.clamp(0, 1, 1.4 - d * 6));
      });
      if (bar.current) bar.current.style.transform = `scaleX(${p})`;
      raf = requestAnimationFrame(tick);
    };
    tick();
    return () => {
      st.kill();
      cancelAnimationFrame(raf);
    };
  }, [webgl]);

  const dragging = useRef(false);
  const onDown = (e: React.PointerEvent) => {
    dragging.current = true;
    last.current.x = e.clientX;
  };
  const onMove = (e: React.PointerEvent) => {
    if (!dragging.current) return;
    journey.dragTarget = gsap.utils.clamp(-0.6, 0.6, journey.dragTarget + (e.clientX - last.current.x) * 0.003);
    last.current.x = e.clientX;
  };
  const onUp = () => {
    dragging.current = false;
  };

  return (
    <section id="journey" ref={wrap} className="relative h-[360vh] bg-white">
      <div
        className="sticky top-0 h-[100svh] w-full overflow-hidden bg-night"
        data-cursor="DRAG 3D"
        onPointerDown={onDown}
        onPointerMove={onMove}
        onPointerUp={onUp}
        onPointerLeave={onUp}
      >
        {ready && webgl ? (
          <Scene low={low} />
        ) : (
          <div className="absolute inset-0">
            {[0, 1, 2, 3].map((i) => (
              <img
                key={i}
                ref={(el) => {
                  posters.current[i] = el;
                }}
                src={asset(`img/scene_${i}.jpg`)}
                alt=""
                className="absolute inset-0 h-full w-full object-cover"
                style={{ opacity: i === 0 ? 1 : 0 }}
              />
            ))}
          </div>
        )}

        <div className="pointer-events-none absolute inset-0 bg-gradient-to-t from-black/75 via-black/15 to-black/45" />

        {/* Intro chapter title */}
        <div
          ref={brand}
          className="pointer-events-none absolute inset-0 flex flex-col items-center justify-center px-5 text-center"
        >
          <p className="mb-3 rounded-full border border-white/25 bg-black/35 px-4 py-1.5 text-[11px] font-bold uppercase tracking-[0.26em] text-white backdrop-blur">
            3D Scroll Journey · Ahmedabad, Gujarat
          </p>
          <h2 className="display text-[12vw] leading-[0.88] text-white drop-shadow-[0_14px_40px_rgba(0,0,0,0.65)] md:text-[7.5vw]">
            STEP <em className="serif-i font-normal text-[#FF8A4C]">inside</em>
          </h2>
          <p className="mt-4 max-w-md text-sm text-white/85 md:text-base">
            Scroll to glide through an Ahmedabad pol street right into a sunlit haveli — or drag to look around.
          </p>
        </div>

        {/* Scroll-synced story lines */}
        {LINES.map((l, i) => (
          <div
            key={i}
            ref={(el) => {
              lineRefs.current[i] = el;
            }}
            style={{ opacity: 0 }}
            className="pointer-events-none absolute inset-x-0 bottom-16 mx-auto max-w-[1440px] px-5 md:bottom-20 md:px-10"
          >
            <h3 className="display text-[10vw] leading-[0.9] text-white drop-shadow-[0_8px_30px_rgba(0,0,0,0.85)] md:text-[5.5vw]">
              {l.big}{' '}
              <span className="serif-i block text-[12vw] font-normal text-[#FF8A4C] md:inline md:text-[6.2vw]">
                {l.it}
              </span>
            </h3>
            {l.sub && <p className="mt-3 max-w-lg text-sm text-white/90 md:text-lg">{l.sub}</p>}
            {l.cta && (
              <div className="pointer-events-auto mt-6 flex flex-wrap gap-3">
                <a href={APP_URL} target="_blank" rel="noopener" className="pill pill-solid">
                  Open HOMIZI App ↗
                </a>
                <a href="#swipe" className="pill pill-outline-light">
                  Try Swipe Demo ↓
                </a>
              </div>
            )}
          </div>
        ))}

        {/* Skip button & progress bar */}
        <a
          href="#swipe"
          className="absolute right-5 bottom-6 z-20 rounded-full border border-white/25 bg-black/45 px-4 py-1.5 text-[11px] font-bold uppercase tracking-widest text-white backdrop-blur transition hover:bg-brand hover:border-brand md:right-10"
        >
          Skip 3D ↓
        </a>
        <div className="pointer-events-none absolute inset-x-0 bottom-0 h-1 bg-white/15">
          <div ref={bar} className="h-full origin-left bg-brand" style={{ transform: 'scaleX(0)' }} />
        </div>
      </div>
    </section>
  );
}
