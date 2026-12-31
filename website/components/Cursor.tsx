'use client';
import { useEffect, useRef } from 'react';

export default function Cursor() {
  const ring = useRef<HTMLDivElement>(null);
  const dot = useRef<HTMLDivElement>(null);
  const label = useRef<HTMLSpanElement>(null);

  useEffect(() => {
    const reduce = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    if (reduce || !window.matchMedia('(pointer: fine)').matches) return;
    document.documentElement.classList.add('has-cursor');
    let x = innerWidth / 2, y = innerHeight / 2, rx = x, ry = y, scale = 1, ts = 1;
    const move = (e: PointerEvent) => {
      x = e.clientX; y = e.clientY;
      const t = (e.target as HTMLElement | null)?.closest('[data-cursor]') as HTMLElement | null;
      const isLink = (e.target as HTMLElement | null)?.closest('a,button,input,label,[role="button"]');
      ts = t ? 2.5 : isLink ? 1.55 : 1;
      if (label.current) label.current.textContent = t?.dataset.cursor || '';
    };
    let raf = 0;
    const loop = () => {
      rx += (x - rx) * 0.16; ry += (y - ry) * 0.16; scale += (ts - scale) * 0.16;
      if (ring.current) ring.current.style.transform = `translate3d(${rx}px,${ry}px,0) translate(-50%,-50%) scale(${scale})`;
      if (dot.current) dot.current.style.transform = `translate3d(${x}px,${y}px,0) translate(-50%,-50%)`;
      raf = requestAnimationFrame(loop);
    };
    addEventListener('pointermove', move);
    loop();
    return () => {
      document.documentElement.classList.remove('has-cursor');
      removeEventListener('pointermove', move);
      cancelAnimationFrame(raf);
    };
  }, []);

  return (
    <>
      <div
        ref={ring}
        className="pointer-events-none fixed left-0 top-0 z-[100] hidden h-9 w-9 items-center justify-center rounded-full border border-brand/70 bg-brand/5 backdrop-blur-[1px] [@media(pointer:fine)]:flex"
      >
        <span ref={label} className="text-[4.5px] font-extrabold uppercase tracking-[0.16em] text-ink" />
      </div>
      <div
        ref={dot}
        className="pointer-events-none fixed left-0 top-0 z-[101] hidden h-1.5 w-1.5 rounded-full bg-brand [@media(pointer:fine)]:block"
      />
    </>
  );
}
