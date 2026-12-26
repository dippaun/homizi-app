'use client';
import { useEffect, useRef, useState } from 'react';
import { gsap } from 'gsap';
import { ScrollTrigger } from 'gsap/ScrollTrigger';
import { asset, APP_URL } from '@/lib/site';

gsap.registerPlugin(ScrollTrigger);

export default function EditorialHero() {
  const sectionRef = useRef<HTMLElement>(null);
  const stageRef = useRef<HTMLDivElement>(null);
  const mainCardRef = useRef<HTMLDivElement>(null);
  const floatLeftRef = useRef<HTMLDivElement>(null);
  const floatRightRef = useRef<HTMLDivElement>(null);
  const [tilt, setTilt] = useState({ rx: 0, ry: 0 });

  useEffect(() => {
    const el = sectionRef.current;
    if (!el) return;
    const reduce = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    if (reduce) return;

    const ctx = gsap.context(() => {
      // Split-line masked headline entrance
      gsap.fromTo(
        el.querySelectorAll('[data-hero-line]'),
        { yPercent: 110, opacity: 0 },
        { yPercent: 0, opacity: 1, duration: 0.95, ease: 'power4.out', stagger: 0.1 }
      );
      gsap.fromTo(
        el.querySelectorAll('[data-hero-fade]'),
        { y: 24, opacity: 0 },
        { y: 0, opacity: 1, duration: 0.85, ease: 'power3.out', stagger: 0.08, delay: 0.25 }
      );

      // Scroll-driven 3D rotation & depth choreography (SORA-style editorial scroll)
      if (mainCardRef.current) {
        gsap.to(mainCardRef.current, {
          rotateY: -12,
          rotateX: 6,
          y: -36,
          ease: 'none',
          scrollTrigger: {
            trigger: el,
            start: 'top top',
            end: 'bottom top',
            scrub: 0.8,
          },
        });
      }
      if (floatLeftRef.current) {
        gsap.to(floatLeftRef.current, {
          y: -72,
          x: -18,
          rotateZ: -5,
          ease: 'none',
          scrollTrigger: {
            trigger: el,
            start: 'top top',
            end: 'bottom top',
            scrub: 0.7,
          },
        });
      }
      if (floatRightRef.current) {
        gsap.to(floatRightRef.current, {
          y: -95,
          x: 22,
          rotateZ: 6,
          ease: 'none',
          scrollTrigger: {
            trigger: el,
            start: 'top top',
            end: 'bottom top',
            scrub: 0.9,
          },
        });
      }
    }, el);

    return () => ctx.revert();
  }, []);

  const onMove = (e: React.PointerEvent<HTMLDivElement>) => {
    const r = e.currentTarget.getBoundingClientRect();
    const nx = (e.clientX - r.left) / r.width - 0.5;
    const ny = (e.clientY - r.top) / r.height - 0.5;
    setTilt({ rx: -ny * 13, ry: nx * 15 });
  };

  return (
    <section
      id="top"
      ref={sectionRef}
      className="relative overflow-hidden bg-white bg-editorial-dots pt-28 pb-20 md:pt-36 md:pb-28"
    >
      {/* Soft warm radial aura */}
      <div
        aria-hidden
        className="pointer-events-none absolute -top-24 right-[-10%] h-[540px] w-[540px] rounded-full opacity-55 blur-3xl"
        style={{ background: 'radial-gradient(circle, rgba(247,86,32,0.18) 0%, rgba(255,248,242,0) 70%)' }}
      />
      <div
        aria-hidden
        className="pointer-events-none absolute bottom-0 left-[-8%] h-[420px] w-[420px] rounded-full opacity-45 blur-3xl"
        style={{ background: 'radial-gradient(circle, rgba(247,86,32,0.11) 0%, rgba(255,255,255,0) 70%)' }}
      />

      <div className="relative mx-auto grid max-w-[1440px] items-center gap-14 px-5 md:px-10 lg:grid-cols-[1.08fr_0.92fr] lg:gap-12">
        {/* Left editorial typography column */}
        <div>
          <div
            data-hero-fade
            className="inline-flex items-center gap-2.5 rounded-full border border-brand/20 bg-orange-soft px-4 py-1.5 text-xs font-bold uppercase tracking-[0.18em] text-brand"
          >
            <span className="h-2 w-2 rounded-full bg-brand" />
            Verified Rentals &amp; Flatmates · Ahmedabad
          </div>

          <h1 className="editorial-h mt-7 text-[11.5vw] text-ink sm:text-[4.2rem] lg:text-[4.9rem]">
            <span className="line-mask">
              <span data-hero-line>Find a home that</span>
            </span>
            <span className="line-mask">
              <span data-hero-line>
                <em className="serif-i font-normal text-brand">actually fits</em> your life.
              </span>
            </span>
          </h1>

          <p data-hero-fade className="mt-6 max-w-xl text-base leading-relaxed text-muted md:text-lg">
            HOMIZI scores every room, PG bed, and 1–3 BHK flat against your budget, commute, and habits — then matches you with verified flatmates and owners. Zero cold calls. Contact unlocks only when you both say yes.
          </p>

          <div data-hero-fade className="mt-9 flex flex-wrap items-center gap-4">
            <a
              href={APP_URL}
              target="_blank"
              rel="noopener"
              className="pill pill-solid text-sm md:text-base"
              data-cursor="LAUNCH"
            >
              Launch HOMIZI App <span aria-hidden>↗</span>
            </a>
            <a
              href="#bento"
              className="pill pill-outline text-sm md:text-base"
              data-cursor="EXPLORE"
            >
              Explore Interactive Demo ↓
            </a>
          </div>

          {/* Trust & role strip */}
          <div data-hero-fade className="mt-11 grid max-w-lg grid-cols-3 gap-6 border-t border-ink/10 pt-7">
            {[
              ['5 Roles', 'Tenant · Flatmate · Owner · PG · Broker'],
              ['0 Spam', 'Numbers hidden until mutual match'],
              ['100% Fit', 'Ranked by real lifestyle compatibility'],
            ].map(([k, v]) => (
              <div key={k}>
                <p className="font-display text-lg font-extrabold text-ink md:text-xl">{k}</p>
                <p className="mt-1 text-xs leading-snug text-muted">{v}</p>
              </div>
            ))}
          </div>
        </div>

        {/* Right 3D interactive depth stage */}
        <div
          ref={stageRef}
          onPointerMove={onMove}
          onPointerLeave={() => setTilt({ rx: 0, ry: 0 })}
          className="stage-3d relative mx-auto w-full max-w-[520px] py-6"
          data-cursor="TILT 3D"
        >
          <div
            ref={mainCardRef}
            className="card-3d relative mx-auto w-full max-w-[390px] rounded-[32px] border border-ink/10 bg-white p-3.5 shadow-[0_36px_80px_-28px_rgba(23,32,51,0.28)] transition-transform duration-300 ease-out"
            style={{
              transform: `rotateX(${tilt.rx}deg) rotateY(${tilt.ry}deg)`,
            }}
          >
            {/* Listing photo */}
            <div className="relative h-[280px] overflow-hidden rounded-[24px] bg-warm">
              <img
                src={asset('img/living_03.webp')}
                alt="Sunlit 2 BHK flat in Navrangpura, Ahmedabad"
                className="h-full w-full object-cover"
              />
              <div className="absolute inset-0 bg-gradient-to-t from-ink/60 via-transparent to-transparent" />
              <div className="absolute right-3.5 top-3.5 flex items-center gap-2 rounded-full bg-white/95 px-3.5 py-1.5 text-xs font-extrabold text-ink shadow-sm">
                <span className="h-2 w-2 rounded-full bg-brand" />
                94% FIT FOR YOU
              </div>
              <div className="absolute bottom-3.5 left-3.5 right-3.5 flex items-end justify-between text-white">
                <div>
                  <p className="text-lg font-extrabold leading-tight">2 BHK · Navrangpura</p>
                  <p className="text-xs text-white/85">1.1 km to CG Road · Semi-furnished</p>
                </div>
                <span className="rounded-full bg-brand px-3.5 py-1.5 text-xs font-extrabold text-white shadow">
                  ₹18,500/mo
                </span>
              </div>
            </div>

            {/* Listing card body */}
            <div className="mt-4 px-2 pb-2">
              <div className="flex flex-wrap gap-1.5">
                {['Fits budget', 'Veg friendly', 'Balcony', 'Verified owner'].map((tag) => (
                  <span
                    key={tag}
                    className="rounded-full border border-ink/10 bg-warm px-3 py-1 text-[11px] font-semibold text-ink"
                  >
                    {tag}
                  </span>
                ))}
              </div>
              <div className="mt-4 flex items-center justify-between border-t border-ink/8 pt-3.5">
                <div className="flex items-center gap-2.5">
                  <div className="grid h-9 w-9 place-items-center rounded-full bg-brand/12 text-xs font-extrabold text-brand">
                    RP
                  </div>
                  <div>
                    <p className="text-xs font-bold text-ink">Rajesh Patel · Owner</p>
                    <p className="text-[11px] text-muted">Aadhaar KYC Verified</p>
                  </div>
                </div>
                <a
                  href={APP_URL}
                  target="_blank"
                  rel="noopener"
                  className="rounded-full bg-ink px-3.5 py-1.5 text-[11px] font-bold text-white transition hover:bg-brand"
                >
                  Book visit
                </a>
              </div>
            </div>
          </div>

          {/* Floating 3D Match Ring card (top-left) */}
          <div
            ref={floatLeftRef}
            className="float-slow absolute -left-2 top-6 z-20 hidden w-[198px] rounded-2xl border border-ink/10 bg-white/95 p-3.5 shadow-[0_24px_48px_-18px_rgba(23,32,51,0.22)] backdrop-blur sm:block md:-left-10"
          >
            <div className="flex items-center gap-3">
              <div className="relative grid h-12 w-12 shrink-0 place-items-center">
                <svg className="h-12 w-12 -rotate-90" viewBox="0 0 48 48">
                  <circle cx="24" cy="24" r="19" fill="none" stroke="rgba(23,32,51,0.09)" strokeWidth="4" />
                  <circle
                    cx="24" cy="24" r="19" fill="none" stroke="#F75620" strokeWidth="4"
                    strokeDasharray="119.4" strokeDashoffset="10.7" strokeLinecap="round"
                  />
                </svg>
                <span className="absolute text-[11px] font-extrabold text-ink">91%</span>
              </div>
              <div>
                <p className="text-xs font-extrabold text-ink">Mira Shah</p>
                <p className="text-[11px] text-muted">Early bird · Veg · Tidy</p>
              </div>
            </div>
          </div>

          {/* Floating 3D Privacy Shield card (bottom-right) */}
          <div
            ref={floatRightRef}
            className="float-slow-delay absolute -right-2 bottom-4 z-20 hidden w-[212px] rounded-2xl border border-brand/20 bg-white/96 p-3.5 shadow-[0_24px_48px_-18px_rgba(247,86,32,0.25)] backdrop-blur sm:block md:-right-8"
          >
            <p className="text-[10px] font-extrabold uppercase tracking-[0.18em] text-brand">Safe Chat Active</p>
            <p className="mt-1 text-xs font-bold text-ink">Phone number hidden until you both match.</p>
            <div className="mt-2 flex items-center gap-1.5 text-[11px] font-semibold text-emerald-700">
              <span className="h-2 w-2 rounded-full bg-emerald-500" />
              Zero brokerage spam
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
