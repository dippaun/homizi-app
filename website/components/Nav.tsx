'use client';
import { useEffect, useState } from 'react';
import { Mark, Wordmark } from './Logo';
import { APP_URL } from '@/lib/site';

const links = [
  ['Features', '#bento'],
  ['3D Journey', '#journey'],
  ['Swipe', '#swipe'],
  ['Roomies', '#roomie'],
  ['How it works', '#how'],
  ['Ahmedabad', '#city'],
];

export default function Nav() {
  const [scrolled, setScrolled] = useState(false);
  const [progress, setProgress] = useState(0);
  const [open, setOpen] = useState(false);

  useEffect(() => {
    const on = () => {
      const y = window.scrollY;
      setScrolled(y > 24);
      const max = Math.max(1, document.documentElement.scrollHeight - window.innerHeight);
      setProgress(Math.min(1, Math.max(0, y / max)));
    };
    on();
    addEventListener('scroll', on, { passive: true });
    return () => removeEventListener('scroll', on);
  }, []);

  return (
    <header
      className={`fixed inset-x-0 top-0 z-50 transition-all duration-300 ${
        scrolled
          ? 'bg-white/88 backdrop-blur-xl border-b border-ink/8 shadow-[0_8px_30px_-22px_rgba(23,32,51,0.22)]'
          : 'bg-white/70 backdrop-blur-md'
      }`}
    >
      {/* Top scroll progress rail */}
      <div className="h-[2.5px] w-full bg-ink/5">
        <div
          className="h-full origin-left bg-gradient-to-r from-[#F75620] to-[#FF8A4C] transition-transform duration-75"
          style={{ transform: `scaleX(${progress})` }}
        />
      </div>

      <nav className="mx-auto flex h-16 max-w-[1440px] items-center justify-between px-5 md:h-[74px] md:px-10">
        <a href="#top" className="flex items-center gap-2.5 text-ink" aria-label="HOMIZI home">
          <Mark size={30} />
          <Wordmark className="text-[15px] md:text-base text-ink" />
        </a>

        <div className="hidden items-center gap-7 text-[13px] font-semibold tracking-tight text-ink/70 lg:flex">
          {links.map(([l, h]) => (
            <a key={h} href={h} className="transition-colors hover:text-brand">
              {l}
            </a>
          ))}
        </div>

        <div className="flex items-center gap-3">
          <a
            href={APP_URL}
            target="_blank"
            rel="noopener"
            className="pill pill-solid !py-2.5 !px-5 text-[13px]"
            data-cursor="OPEN"
          >
            Open App <span aria-hidden>↗</span>
          </a>
          <button
            onClick={() => setOpen(!open)}
            className="rounded-full border border-ink/15 px-3.5 py-2 text-xs font-bold uppercase tracking-widest text-ink lg:hidden"
            aria-label="Toggle navigation menu"
          >
            {open ? 'Close' : 'Menu'}
          </button>
        </div>
      </nav>

      {open && (
        <div className="flex flex-col gap-3 border-t border-ink/8 bg-white/98 px-6 py-5 text-sm font-semibold text-ink lg:hidden">
          {links.map(([l, h]) => (
            <a key={h} href={h} onClick={() => setOpen(false)} className="py-1 hover:text-brand">
              {l}
            </a>
          ))}
        </div>
      )}
    </header>
  );
}
