'use client';
import { useState } from 'react';
import { TRAITS, ROOMIES, Prefs, Trait, compat } from '@/lib/content';
import { APP_URL } from '@/lib/site';

const INIT: Prefs = {
  sleep: 'Early bird',
  food: 'Veg',
  clean: 'Super tidy',
  pets: 'No pets',
  smoke: 'Never',
  budget: '₹8–12k',
  work: 'Office',
};

export default function RoomieMatch() {
  const [prefs, setPrefs] = useState<Prefs>(INIT);
  const pick = (k: Trait, v: string) => setPrefs((p) => ({ ...p, [k]: v }));
  const ranked = [...ROOMIES]
    .map((r) => ({ ...r, score: compat(prefs, r.prefs) }))
    .sort((a, b) => b.score - a.score);

  return (
    <section id="roomie" className="relative bg-warm px-5 py-24 text-ink md:px-10 md:py-36">
      <div className="mx-auto max-w-[1440px]">
        <p className="text-xs font-extrabold uppercase tracking-[0.24em] text-brand">(03) Find the perfect people</p>
        <div className="mt-4 grid gap-6 md:grid-cols-[1.2fr_1fr] md:items-end">
          <h2 className="editorial-h text-5xl text-ink md:text-7xl">
            Match your <em className="serif-i font-normal text-brand">roommate.</em>
          </h2>
          <p className="max-w-md text-base leading-relaxed text-muted">
            Pick how you live. HOMIZI scores every flatmate on your priorities — so you move in with someone whose mornings, meals and tidy habits match yours.
          </p>
        </div>

        <div className="mt-14 grid gap-10 lg:grid-cols-[1fr_1.15fr]">
          {/* Interactive habit chips */}
          <div className="rounded-[28px] border border-ink/8 bg-white p-6 shadow-[0_18px_40px_-28px_rgba(23,32,51,0.14)] md:p-8">
            <div className="space-y-5">
              {TRAITS.map((t) => (
                <div key={t.key}>
                  <p className="mb-2 text-[11px] font-extrabold uppercase tracking-[0.18em] text-muted">{t.label}</p>
                  <div className="flex flex-wrap gap-2">
                    {t.options.map((o) => {
                      const on = prefs[t.key] === o;
                      return (
                        <button
                          key={o}
                          type="button"
                          onClick={() => pick(t.key, o)}
                          className={`rounded-full px-4 py-2 text-xs font-bold transition ${
                            on
                              ? 'bg-brand text-white shadow-sm'
                              : 'border border-ink/12 bg-warm text-ink hover:border-brand/50'
                          }`}
                        >
                          {o}
                        </button>
                      );
                    })}
                  </div>
                </div>
              ))}
            </div>
          </div>

          {/* Live ranked roommate cards */}
          <div className="grid gap-4 sm:grid-cols-2">
            {ranked.map((r, i) => {
              const circ = 2 * Math.PI * 26;
              return (
                <div
                  key={r.name}
                  className={`bento-card flex flex-col justify-between p-6 ${
                    i === 0 ? 'ring-2 ring-brand/45' : ''
                  }`}
                >
                  <div className="flex items-start justify-between gap-3">
                    <div className="flex items-center gap-3">
                      <div
                        className="grid h-12 w-12 shrink-0 place-items-center rounded-full font-display text-sm font-extrabold text-white"
                        style={{ background: r.tone }}
                      >
                        {r.initials}
                      </div>
                      <div>
                        <p className="font-extrabold text-ink">{r.name}</p>
                        <p className="text-xs text-muted">{r.tag}</p>
                      </div>
                    </div>
                    <div className="relative grid h-16 w-16 shrink-0 place-items-center">
                      <svg className="h-16 w-16 -rotate-90" viewBox="0 0 64 64">
                        <circle cx="32" cy="32" r="26" fill="none" stroke="rgba(23,32,51,0.1)" strokeWidth="5" />
                        <circle
                          cx="32" cy="32" r="26" fill="none" stroke="#F75620" strokeWidth="5"
                          strokeDasharray={circ}
                          strokeDashoffset={circ * (1 - r.score / 100)}
                          strokeLinecap="round"
                          style={{ transition: 'stroke-dashoffset 0.65s cubic-bezier(0.22,1,0.36,1)' }}
                        />
                      </svg>
                      <span className="absolute font-display text-xs font-extrabold text-ink">{r.score}%</span>
                    </div>
                  </div>
                  <p className="mt-4 serif-i text-2xl leading-snug text-ink">&ldquo;{r.quote}&rdquo;</p>
                  <div className="mt-5 flex flex-wrap gap-1.5 text-[11px] font-bold">
                    {(['sleep', 'food', 'clean', 'budget'] as Trait[]).map((k) => (
                      <span
                        key={k}
                        className={`rounded-full px-2.5 py-1 ${
                          r.prefs[k] === prefs[k]
                            ? 'bg-orange-soft text-brand'
                            : 'bg-warm text-muted'
                        }`}
                      >
                        {r.prefs[k]}
                      </span>
                    ))}
                  </div>
                </div>
              );
            })}
          </div>
        </div>

        <div className="mt-10 flex flex-wrap items-center justify-between gap-4">
          <p className="text-xs text-muted">
            Example profiles from HOMIZI&apos;s demo catalogue. Live flatmate matching is inside the app.
          </p>
          <a href={APP_URL} target="_blank" rel="noopener" className="pill pill-solid">
            Find your roomie in HOMIZI ↗
          </a>
        </div>
      </div>
    </section>
  );
}
