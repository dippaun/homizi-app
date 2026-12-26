'use client';
import { useEffect, useMemo, useRef, useState } from 'react';
import { gsap } from 'gsap';
import { ScrollTrigger } from 'gsap/ScrollTrigger';
import { SAMPLE_LISTINGS } from '@/lib/content';
import { APP_URL } from '@/lib/site';

gsap.registerPlugin(ScrollTrigger);

const ROLES = [
  {
    id: 'tenant',
    label: 'Tenant',
    headline: 'Ranked homes, zero spam.',
    desc: 'Every flat is scored on your budget, BHK, office commute, and house rules before you tap like.',
    metrics: ['4-tab clean app', 'One fit % everywhere', 'Book visits in 2 taps'],
  },
  {
    id: 'flatmate',
    label: 'Flatmate',
    headline: 'Live with people who fit.',
    desc: 'Match on sleep, food, cleanliness, pets, smoking, and budget share — plus HOMI House rent split.',
    metrics: ['Lifestyle fit rings', 'Mutual matches only', 'Shared house chat'],
  },
  {
    id: 'owner',
    label: 'Owner',
    headline: 'Verified seekers come to you.',
    desc: 'Post in minutes, review shortlisted seekers ranked by compatibility, and approve visit slots.',
    metrics: ['Seeker fit % cards', 'Weekly listing stats', 'Guided post wizard'],
  },
  {
    id: 'pg',
    label: 'PG Owner',
    headline: 'Rooms, beds & rent book.',
    desc: 'Track filled beds, monthly rent collection, PG house rules, and verified student enquiries in one view.',
    metrics: ['Live bed occupancy', 'Rent ledger', 'Instant enquiries'],
  },
  {
    id: 'broker',
    label: 'Broker',
    headline: 'Answer real tenant briefs.',
    desc: 'Partner desk surfaces active seeker briefs with budgets and areas so you match faster with zero noise.',
    metrics: ['Curated briefs', 'Lead messages', 'Visit scheduler'],
  },
];

const LOCALITIES = [
  { name: 'Navrangpura', rent: '₹12k – ₹22k', commute: '10 min to CG Road & CEPT' },
  { name: 'Vastrapur', rent: '₹11k – ₹24k', commute: '8 min to Vastrapur Lake & IIM' },
  { name: 'Bodakdev', rent: '₹14k – ₹28k', commute: '6 min to SG Highway tech hubs' },
  { name: 'Satellite', rent: '₹13k – ₹25k', commute: '7 min to Shivranjani BRTS' },
  { name: 'Paldi', rent: '₹10k – ₹19k', commute: '12 min to Riverfront & NID' },
  { name: 'Thaltej', rent: '₹14k – ₹27k', commute: '5 min to Thaltej Metro' },
];

function BentoCard({
  children,
  className = '',
}: {
  children: React.ReactNode;
  className?: string;
}) {
  const onMove = (e: React.PointerEvent<HTMLDivElement>) => {
    const el = e.currentTarget;
    const r = el.getBoundingClientRect();
    const x = e.clientX - r.left;
    const y = e.clientY - r.top;
    el.style.setProperty('--mx', `${x}px`);
    el.style.setProperty('--my', `${y}px`);
    const nx = x / r.width - 0.5;
    const ny = y / r.height - 0.5;
    el.style.transform = `perspective(900px) rotateX(${-ny * 4.5}deg) rotateY(${nx * 4.5}deg) translateY(-3px)`;
  };
  const onLeave = (e: React.PointerEvent<HTMLDivElement>) => {
    e.currentTarget.style.transform = '';
  };

  return (
    <div
      data-bento
      onPointerMove={onMove}
      onPointerLeave={onLeave}
      className={`bento-card p-6 md:p-7 ${className}`}
    >
      {children}
    </div>
  );
}

export default function BentoGrid() {
  const wrapRef = useRef<HTMLElement>(null);

  // Card 1: Live Match % Engine state
  const [kindFilter, setKindFilter] = useState<'All' | '1 BHK' | '2 BHK' | 'Studio' | 'Shared'>('All');
  const [maxBudget, setMaxBudget] = useState(18000);

  // Card 2: 5 Roles switcher
  const [roleIdx, setRoleIdx] = useState(0);

  // Card 3: Safe Chat privacy toggle
  const [matched, setMatched] = useState(false);

  // Card 5: Locality radar
  const [areaIdx, setAreaIdx] = useState(0);

  // Card 6: Rent split calculator
  const [totalRent, setTotalRent] = useState(24000);
  const [mates, setMates] = useState(3);

  const ranked = useMemo(() => {
    return SAMPLE_LISTINGS.filter((l) => {
      if (kindFilter === 'All') return true;
      if (kindFilter === 'Shared') return l.kind.includes('room');
      return l.kind === kindFilter;
    })
      .map((l) => {
        const diff = l.rent - maxBudget;
        const budgetScore = diff <= 0 ? 96 - Math.min(8, Math.round(Math.abs(diff) / 4500)) : Math.max(54, Math.round(94 - (diff / 10000) * 38));
        const furnBonus = l.furnishing === 'Furnished' ? 2 : l.furnishing === 'Semi-furnished' ? -1 : -5;
        const proxBonus = l.distance.startsWith('0.') ? 2 : l.distance.startsWith('1.') ? 0 : -2;
        const fit = Math.min(98, Math.max(61, budgetScore + furnBonus + proxBonus));
        return { ...l, fit };
      })
      .sort((a, b) => b.fit - a.fit)
      .slice(0, 3);
  }, [kindFilter, maxBudget]);

  useEffect(() => {
    const el = wrapRef.current;
    if (!el) return;
    const reduce = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    if (reduce) return;
    const ctx = gsap.context(() => {
      gsap.fromTo(
        el.querySelectorAll('[data-bento]'),
        { y: 44, opacity: 0, scale: 0.97 },
        {
          y: 0,
          opacity: 1,
          scale: 1,
          duration: 0.85,
          ease: 'power3.out',
          stagger: 0.08,
          scrollTrigger: { trigger: el, start: 'top 78%' },
        }
      );
    }, el);
    return () => ctx.revert();
  }, []);

  const activeRole = ROLES[roleIdx];
  const activeArea = LOCALITIES[areaIdx];

  return (
    <section id="bento" ref={wrapRef} className="relative bg-warm px-5 py-24 md:px-10 md:py-32">
      <div className="mx-auto max-w-[1440px]">
        <div className="flex flex-col justify-between gap-6 md:flex-row md:items-end">
          <div>
            <p className="text-xs font-extrabold uppercase tracking-[0.24em] text-brand">(01) Interactive Platform</p>
            <h2 className="editorial-h mt-3 text-4xl text-ink md:text-6xl">
              Built for how India <em className="serif-i font-normal text-brand">actually rents.</em>
            </h2>
          </div>
          <p className="max-w-md text-sm leading-relaxed text-muted md:text-base">
            Every card below is live — slide a budget, switch roles, unlock chat privacy, or split rent to feel how HOMIZI works before opening the app.
          </p>
        </div>

        {/* 12-column asymmetric Bento Grid */}
        <div className="mt-12 grid grid-cols-1 gap-5 md:grid-cols-12">
          {/* 1. Live Match % Engine (7 cols) */}
          <BentoCard className="md:col-span-7">
            <div className="flex flex-wrap items-center justify-between gap-3">
              <div>
                <span className="text-[11px] font-extrabold uppercase tracking-[0.2em] text-brand">Live Fit Engine</span>
                <h3 className="mt-1 text-xl font-extrabold text-ink md:text-2xl">
                  One match %, <em className="serif-i font-normal text-brand">everywhere.</em>
                </h3>
              </div>
              <span className="rounded-full bg-orange-soft px-3 py-1 text-xs font-extrabold text-brand">
                Budget ≤ ₹{maxBudget.toLocaleString('en-IN')}/mo
              </span>
            </div>

            {/* Interactive filter chips + budget slider */}
            <div className="mt-5 flex flex-wrap items-center gap-2">
              {(['All', '1 BHK', '2 BHK', 'Studio', 'Shared'] as const).map((k) => (
                <button
                  key={k}
                  type="button"
                  onClick={() => setKindFilter(k)}
                  className={`rounded-full px-3.5 py-1.5 text-xs font-bold transition ${
                    kindFilter === k
                      ? 'bg-brand text-white shadow-sm'
                      : 'border border-ink/12 bg-warm text-ink hover:border-brand/40'
                  }`}
                >
                  {k}
                </button>
              ))}
              <div className="ml-auto flex items-center gap-2.5">
                <label htmlFor="budget-range" className="text-[11px] font-bold uppercase tracking-wider text-muted">
                  Rent cap
                </label>
                <input
                  id="budget-range"
                  type="range"
                  min={8000}
                  max={25000}
                  step={1000}
                  value={maxBudget}
                  onChange={(e) => setMaxBudget(Number(e.target.value))}
                  className="w-28 accent-[#F75620]"
                />
              </div>
            </div>

            {/* Ranked listing preview rows */}
            <div className="mt-5 space-y-2.5">
              {ranked.map((item) => {
                const circ = 2 * Math.PI * 16;
                return (
                  <div
                    key={item.title}
                    className="flex items-center justify-between gap-3 rounded-2xl border border-ink/8 bg-warm/65 px-4 py-3 transition hover:border-brand/30"
                  >
                    <div className="flex items-center gap-3 min-w-0">
                      <img
                        src={item.img}
                        alt={item.title}
                        className="h-12 w-12 shrink-0 rounded-xl object-cover"
                      />
                      <div className="min-w-0">
                        <p className="truncate text-sm font-extrabold text-ink">{item.title}</p>
                        <p className="truncate text-xs text-muted">
                          {item.kind} · {item.furnishing} · ₹{item.rent.toLocaleString('en-IN')}/mo
                        </p>
                      </div>
                    </div>
                    <div className="relative grid h-11 w-11 shrink-0 place-items-center">
                      <svg className="h-11 w-11 -rotate-90" viewBox="0 0 40 40">
                        <circle cx="20" cy="20" r="16" fill="none" stroke="rgba(23,32,51,0.1)" strokeWidth="3.5" />
                        <circle
                          cx="20" cy="20" r="16" fill="none" stroke="#F75620" strokeWidth="3.5"
                          strokeDasharray={circ}
                          strokeDashoffset={circ * (1 - item.fit / 100)}
                          strokeLinecap="round"
                          style={{ transition: 'stroke-dashoffset 0.55s cubic-bezier(0.22,1,0.36,1)' }}
                        />
                      </svg>
                      <span className="absolute text-[10px] font-extrabold text-ink">{item.fit}%</span>
                    </div>
                  </div>
                );
              })}
            </div>
          </BentoCard>

          {/* 2. 5 Roles, One Platform (5 cols) */}
          <BentoCard className="flex flex-col justify-between md:col-span-5">
            <div>
              <span className="text-[11px] font-extrabold uppercase tracking-[0.2em] text-brand">5 Dedicated Roles</span>
              <h3 className="mt-1 text-xl font-extrabold text-ink md:text-2xl">
                Switch roles, <em className="serif-i font-normal text-brand">never apps.</em>
              </h3>
              <div className="mt-4 flex flex-wrap gap-1.5">
                {ROLES.map((r, i) => (
                  <button
                    key={r.id}
                    type="button"
                    onClick={() => setRoleIdx(i)}
                    className={`rounded-full px-3 py-1.5 text-xs font-bold transition ${
                      roleIdx === i
                        ? 'bg-ink text-white'
                        : 'border border-ink/12 bg-warm text-ink/80 hover:border-brand/40'
                    }`}
                  >
                    {r.label}
                  </button>
                ))}
              </div>
              <div className="mt-5 rounded-2xl border border-brand/15 bg-orange-soft/60 p-4">
                <p className="text-base font-extrabold text-ink">{activeRole.headline}</p>
                <p className="mt-1.5 text-xs leading-relaxed text-muted">{activeRole.desc}</p>
                <div className="mt-3.5 flex flex-wrap gap-1.5">
                  {activeRole.metrics.map((m) => (
                    <span
                      key={m}
                      className="rounded-full bg-white px-2.5 py-1 text-[11px] font-bold text-ink shadow-xs"
                    >
                      ✓ {m}
                    </span>
                  ))}
                </div>
              </div>
            </div>
            <a
              href={APP_URL}
              target="_blank"
              rel="noopener"
              className="mt-5 inline-flex items-center gap-1.5 text-xs font-extrabold text-brand hover:underline"
            >
              Try {activeRole.label} mode in HOMIZI ↗
            </a>
          </BentoCard>

          {/* 3. Zero Cold Calls / Safe Chat (4 cols) */}
          <BentoCard className="md:col-span-4">
            <span className="text-[11px] font-extrabold uppercase tracking-[0.2em] text-brand">Privacy First</span>
            <h3 className="mt-1 text-xl font-extrabold text-ink">
              Zero cold calls. <em className="serif-i font-normal text-brand">Ever.</em>
            </h3>
            <p className="mt-1.5 text-xs leading-relaxed text-muted">
              In-app chat masks phone numbers automatically until both sides match and tap share.
            </p>
            <div className="mt-4 space-y-2 rounded-2xl border border-ink/8 bg-warm p-3.5 text-xs">
              <div className="max-w-[88%] rounded-2xl rounded-bl-sm bg-white px-3 py-2 text-ink shadow-xs">
                Hi! Is the 2 BHK in Navrangpura still available for next month?
              </div>
              <div className="ml-auto max-w-[90%] rounded-2xl rounded-br-sm bg-ink px-3 py-2 text-white">
                {matched ? (
                  <span>Yes! Both matched — call me on <strong className="text-[#FF9C6D]">+91 98250 •••42</strong> for Sun 11 AM visit.</span>
                ) : (
                  <span>Yes! Call me on <span className="rounded bg-white/15 px-1.5 py-0.5 font-mono text-[11px]">[Hidden until match]</span></span>
                )}
              </div>
            </div>
            <button
              type="button"
              onClick={() => setMatched(!matched)}
              className="mt-3.5 w-full rounded-full border border-brand/30 bg-orange-soft py-2 text-xs font-extrabold text-brand transition hover:bg-brand hover:text-white"
            >
              {matched ? 'Reset to Pre-Match Shield' : 'Simulate Mutual Match → Unlock'}
            </button>
          </BentoCard>

          {/* 4. Aadhaar + Face KYC (4 cols) */}
          <BentoCard className="md:col-span-4">
            <span className="text-[11px] font-extrabold uppercase tracking-[0.2em] text-brand">Verified Trust</span>
            <h3 className="mt-1 text-xl font-extrabold text-ink">
              Real people, <em className="serif-i font-normal text-brand">verified.</em>
            </h3>
            <p className="mt-1.5 text-xs leading-relaxed text-muted">
              Identity checks keep fake listings and duplicate broker spam off the deck.
            </p>
            <div className="mt-4 space-y-2.5">
              {[
                ['Aadhaar + Face KYC', 'Live identity verification'],
                ['Verified Owner Badges', 'Direct landlord confirmation'],
                ['Mutual Match Gate', 'Only real conversations enter chat'],
              ].map(([t, s]) => (
                <div key={t} className="flex items-center gap-3 rounded-2xl border border-ink/8 bg-warm/70 px-3.5 py-2.5">
                  <span className="grid h-7 w-7 shrink-0 place-items-center rounded-full bg-brand text-xs font-extrabold text-white">
                    ✓
                  </span>
                  <div>
                    <p className="text-xs font-extrabold text-ink">{t}</p>
                    <p className="text-[11px] text-muted">{s}</p>
                  </div>
                </div>
              ))}
            </div>
          </BentoCard>

          {/* 5. Ahmedabad Locality Radar (4 cols) */}
          <BentoCard className="md:col-span-4">
            <span className="text-[11px] font-extrabold uppercase tracking-[0.2em] text-brand">Commute Radar</span>
            <h3 className="mt-1 text-xl font-extrabold text-ink">
              Ahmedabad <em className="serif-i font-normal text-brand">neighbourhoods.</em>
            </h3>
            <div className="mt-3.5 flex flex-wrap gap-1.5">
              {LOCALITIES.map((a, i) => (
                <button
                  key={a.name}
                  type="button"
                  onClick={() => setAreaIdx(i)}
                  className={`rounded-full px-3 py-1 text-[11px] font-bold transition ${
                    areaIdx === i
                      ? 'bg-brand text-white'
                      : 'border border-ink/12 bg-warm text-ink hover:border-brand/40'
                  }`}
                >
                  {a.name}
                </button>
              ))}
            </div>
            <div className="mt-4 rounded-2xl border border-ink/8 bg-warm p-4">
              <div className="flex items-baseline justify-between">
                <p className="text-sm font-extrabold text-ink">{activeArea.name}</p>
                <span className="text-xs font-extrabold text-brand">{activeArea.rent}</span>
              </div>
              <p className="mt-1 text-xs text-muted">{activeArea.commute}</p>
              <div className="mt-3 h-1.5 overflow-hidden rounded-full bg-ink/8">
                <div
                  className="h-full rounded-full bg-gradient-to-r from-[#F75620] to-[#FF8A4C] transition-all duration-500"
                  style={{ width: `${62 + ((areaIdx * 11) % 34)}%` }}
                />
              </div>
            </div>
          </BentoCard>

          {/* 6. HOMI House Rent Split (12 cols full-width horizontal bento bar) */}
          <BentoCard className="md:col-span-12">
            <div className="grid items-center gap-6 md:grid-cols-[1.2fr_1fr_auto]">
              <div>
                <span className="text-[11px] font-extrabold uppercase tracking-[0.2em] text-brand">HOMI House Tools</span>
                <h3 className="mt-1 text-xl font-extrabold text-ink md:text-2xl">
                  Split rent &amp; bills <em className="serif-i font-normal text-brand">without awkward texts.</em>
                </h3>
                <p className="mt-1 text-xs text-muted md:text-sm">
                  Once you move in, manage house rules, rent due day, and per-person split right inside HOMI House.
                </p>
              </div>
              <div className="flex flex-wrap items-center gap-4">
                <div className="flex-1 min-w-[140px]">
                  <div className="flex justify-between text-xs font-bold text-ink">
                    <span>Flat rent</span>
                    <span className="text-brand">₹{totalRent.toLocaleString('en-IN')}</span>
                  </div>
                  <input
                    type="range"
                    min={12000}
                    max={48000}
                    step={2000}
                    value={totalRent}
                    onChange={(e) => setTotalRent(Number(e.target.value))}
                    aria-label="Total flat rent"
                    className="mt-2 w-full accent-[#F75620]"
                  />
                </div>
                <div className="flex items-center gap-1.5">
                  {[2, 3, 4].map((n) => (
                    <button
                      key={n}
                      type="button"
                      onClick={() => setMates(n)}
                      className={`h-9 w-9 rounded-full text-xs font-extrabold transition ${
                        mates === n ? 'bg-ink text-white' : 'border border-ink/12 bg-warm text-ink hover:border-brand'
                      }`}
                    >
                      {n}×
                    </button>
                  ))}
                </div>
              </div>
              <div className="rounded-2xl bg-orange-soft px-5 py-3.5 text-center md:text-right">
                <p className="text-[10px] font-extrabold uppercase tracking-[0.18em] text-brand">Each flatmate pays</p>
                <p className="font-display text-2xl font-extrabold text-ink">
                  ₹{Math.round(totalRent / mates).toLocaleString('en-IN')}
                  <span className="font-sans text-xs font-semibold text-muted">/mo</span>
                </p>
              </div>
            </div>
          </BentoCard>
        </div>
      </div>
    </section>
  );
}
