'use client';
import { useEffect, useRef, useState } from 'react';
import { gsap } from 'gsap';
import { ScrollTrigger } from 'gsap/ScrollTrigger';
import { asset, APP_URL } from '@/lib/site';
import { HOW, AREAS } from '@/lib/content';

gsap.registerPlugin(ScrollTrigger);

function useReveal<T extends HTMLElement>() {
  const ref = useRef<T>(null);
  useEffect(() => {
    const el = ref.current;
    if (!el) return;
    if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;
    const items = el.querySelectorAll('[data-reveal]');
    const ctx = gsap.context(() => {
      items.forEach((it) =>
        gsap.fromTo(
          it,
          { y: 46, opacity: 0 },
          {
            y: 0,
            opacity: 1,
            duration: 0.9,
            ease: 'power3.out',
            scrollTrigger: { trigger: it, start: 'top 86%' },
          }
        )
      );
    }, el);
    return () => ctx.revert();
  }, []);
  return ref;
}

export function Marquee() {
  const words = ['Swipe', 'ઘર', 'Match', 'રૂમ', 'Move in', 'મિત્ર'];
  const row = (
    <div className="flex shrink-0 items-center">
      {words.map((w, i) => (
        <span key={i} className="flex items-center">
          <span
            className={`${/[a-z]/i.test(w) ? 'display' : 'guj font-extrabold'} outline-ink px-8 text-[18vw] leading-none md:text-[10vw]`}
            style={{ WebkitTextStroke: '1.8px #172033' }}
          >
            {w}
          </span>
          <span className="inline-block h-[2.4vw] w-[2.4vw] rotate-45 rounded-[4px] bg-brand" />
        </span>
      ))}
    </div>
  );
  return (
    <section
      className="relative overflow-hidden border-y border-ink/8 bg-white py-14 text-ink md:py-20"
      aria-label="Swipe, match, move in"
    >
      <div className="marquee-track flex w-max">
        {row}
        {row}
      </div>
      <p className="mt-8 px-5 text-center text-xs font-bold uppercase tracking-[0.28em] text-muted md:px-10">
        ઘર ghar · home &nbsp; | &nbsp; રૂમ room &nbsp; | &nbsp; મિત્ર mitra · friend
      </p>
    </section>
  );
}

const CARDS = [
  {
    n: '01',
    t: 'Swipe your',
    i: 'next flat.',
    s: 'Right to like, left to pass. Rooms, PG beds and 1, 2 or 3 BHK flats — rent, deposit, furnishing and commute shown up front.',
    img: asset('img/living_01.webp'),
  },
  {
    n: '02',
    t: 'Match your',
    i: 'roommate.',
    s: 'Rank what matters — food, sleep, smoking, pets, cleanliness, budget share — and every flatmate gets one live compatibility score.',
    img: asset('img/roomies.jpg'),
  },
  {
    n: '03',
    t: 'Chat, then',
    i: 'move in.',
    s: 'Talk inside HOMIZI. Chat blocks phone numbers until you both match and consent, so the only calls you get are ones you want.',
    img: asset('img/scene_3.jpg'),
  },
];

export function HorizontalCards() {
  const wrap = useRef<HTMLElement>(null);
  const track = useRef<HTMLDivElement>(null);

  useEffect(() => {
    if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;
    const mm = gsap.matchMedia();
    mm.add('(min-width: 768px)', () => {
      const t = track.current;
      const w = wrap.current;
      if (!t || !w) return;
      const dist = () => Math.max(0, t.scrollWidth - window.innerWidth + 80);
      gsap.to(t, {
        x: () => -dist(),
        ease: 'none',
        scrollTrigger: {
          trigger: w,
          start: 'top top',
          end: () => '+=' + Math.max(400, dist()),
          scrub: 0.7,
          pin: true,
          invalidateOnRefresh: true,
        },
      });
    });
    return () => mm.revert();
  }, []);

  return (
    <section ref={wrap} className="relative overflow-hidden bg-white py-20 text-ink md:flex md:h-screen md:items-center md:py-0">
      <div ref={track} className="flex flex-col gap-10 px-5 md:flex-row md:items-center md:gap-12 md:px-10">
        <div className="shrink-0 md:w-[36vw]">
          <p className="text-xs font-extrabold uppercase tracking-[0.24em] text-brand">(04) How HOMIZI works</p>
          <h2 className="editorial-h mt-4 text-5xl text-ink md:text-[4.6vw]">
            Three steps,
            <em className="serif-i block font-normal text-brand">one home.</em>
          </h2>
          <p className="mt-5 max-w-sm text-base text-muted">
            From the first swipe to the first chai with your new flatmate.
          </p>
        </div>

        {CARDS.map((c) => (
          <article
            key={c.n}
            className="bento-card shrink-0 p-4 md:w-[44vw] md:p-5"
            data-cursor="SCROLL"
          >
            <div className="relative aspect-[16/10] overflow-hidden rounded-[22px] bg-warm">
              <img src={c.img} alt={`${c.t} ${c.i}`} className="h-full w-full object-cover transition duration-700 hover:scale-105" />
              <span className="absolute left-4 top-4 rounded-full bg-white/95 px-3.5 py-1 font-display text-xs font-extrabold text-brand shadow-xs">
                STEP {c.n}
              </span>
            </div>
            <div className="px-2 pt-5 pb-2">
              <h3 className="editorial-h text-2xl text-ink md:text-3xl">
                {c.t} <em className="serif-i font-normal text-brand">{c.i}</em>
              </h3>
              <p className="mt-2.5 max-w-lg text-sm leading-relaxed text-muted">{c.s}</p>
            </div>
          </article>
        ))}
      </div>
    </section>
  );
}

export function HowList() {
  const ref = useReveal<HTMLElement>();
  const [active, setActive] = useState(0);

  return (
    <section id="how" ref={ref} className="relative bg-warm px-5 py-24 text-ink md:px-10 md:py-36">
      <div className="mx-auto max-w-[1440px]">
        <p data-reveal className="text-xs font-extrabold uppercase tracking-[0.24em] text-brand">(05) Inside the app</p>
        <h2 data-reveal className="editorial-h mt-4 text-5xl text-ink md:text-7xl">
          Everything you need, <em className="serif-i font-normal text-brand">in one place.</em>
        </h2>

        <div className="mt-14 grid gap-10 lg:grid-cols-[1.35fr_0.65fr] lg:items-start">
          <div className="divide-y divide-ink/10 border-y border-ink/10">
            {HOW.map((h, i) => {
              const on = active === i;
              return (
                <a
                  key={h.n}
                  href={APP_URL}
                  target="_blank"
                  rel="noopener"
                  onMouseEnter={() => setActive(i)}
                  onFocus={() => setActive(i)}
                  className={`group flex items-start justify-between gap-6 py-6 transition-all ${
                    on ? 'pl-3' : ''
                  }`}
                  data-cursor="OPEN"
                >
                  <div className="flex items-start gap-5">
                    <span className={`font-display text-sm font-extrabold transition ${on ? 'text-brand' : 'text-muted'}`}>
                      {h.n}
                    </span>
                    <div>
                      <h3 className={`text-xl font-extrabold transition md:text-2xl ${on ? 'text-brand' : 'text-ink'}`}>
                        {h.t}
                      </h3>
                      <p className="mt-1 max-w-xl text-sm text-muted">{h.s}</p>
                    </div>
                  </div>
                  <span className={`mt-1 text-lg font-bold transition ${on ? 'translate-x-1 text-brand' : 'text-ink/35'}`}>
                    ↗
                  </span>
                </a>
              );
            })}
          </div>

          {/* Sticky live preview card */}
          <div className="hidden lg:sticky lg:top-28 lg:block">
            <div className="bento-card p-3.5">
              <div className="relative aspect-[4/5] overflow-hidden rounded-[22px] bg-white">
                <img
                  src={HOW[active].img}
                  alt={HOW[active].t}
                  className="h-full w-full object-cover transition duration-500"
                />
                <div className="absolute inset-x-0 bottom-0 bg-gradient-to-t from-ink/80 via-ink/25 to-transparent p-5 text-white">
                  <p className="text-[11px] font-extrabold uppercase tracking-[0.2em] text-[#FF9C6D]">
                    Feature {HOW[active].n}
                  </p>
                  <p className="mt-1 text-lg font-extrabold">{HOW[active].t}</p>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}

export function CitySection() {
  const ref = useReveal<HTMLElement>();
  return (
    <section id="city" ref={ref} className="relative bg-white px-5 py-24 text-ink md:px-10 md:py-36">
      <div className="mx-auto max-w-[1440px]">
        <div className="grid gap-12 lg:grid-cols-[1.1fr_0.9fr] lg:items-center">
          <div>
            <p data-reveal className="text-xs font-extrabold uppercase tracking-[0.24em] text-brand">(06) Made in Gujarat</p>
            <h2 data-reveal className="editorial-h mt-4 text-5xl text-ink md:text-7xl">
              Starting in <em className="serif-i font-normal text-brand">Ahmedabad.</em>
            </h2>
            <p data-reveal className="mt-6 max-w-xl text-base leading-relaxed text-muted md:text-lg">
              From student rooms near CEPT and Gujarat University to 2–3 BHK flats along SG Highway, Navrangpura, Vastrapur, and Satellite — HOMIZI is built for real Indian neighbourhoods, house rules, and commutes.
            </p>
            <div data-reveal className="mt-8 flex flex-wrap gap-2">
              {AREAS.map((a) => (
                <span
                  key={a}
                  className="rounded-full border border-ink/10 bg-warm px-4 py-2 text-xs font-bold text-ink transition hover:border-brand hover:text-brand"
                >
                  {a}
                </span>
              ))}
            </div>
            <div data-reveal className="mt-9">
              <a href={APP_URL} target="_blank" rel="noopener" className="pill pill-solid">
                Browse Ahmedabad Homes ↗
              </a>
            </div>
          </div>

          <div data-reveal className="bento-card p-3.5">
            <div className="relative aspect-[4/3] overflow-hidden rounded-[22px] bg-warm">
              <img
                src={asset('img/exterior_01.webp')}
                alt="Residential society in Ahmedabad"
                className="h-full w-full object-cover"
              />
              <div className="absolute bottom-4 left-4 right-4 flex items-center justify-between rounded-2xl bg-white/95 px-4 py-3 shadow-md backdrop-blur">
                <div>
                  <p className="text-xs font-extrabold text-ink">Ahmedabad Staging Live</p>
                  <p className="text-[11px] text-muted">10+ key localities · Rooms, PGs &amp; Flats</p>
                </div>
                <span className="rounded-full bg-orange-soft px-3 py-1 text-xs font-extrabold text-brand">
                  Live Now
                </span>
              </div>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
