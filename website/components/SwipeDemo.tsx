'use client';
import { useRef, useState } from 'react';
import { SAMPLE_LISTINGS, Listing } from '@/lib/content';
import { APP_URL } from '@/lib/site';

export default function SwipeDemo() {
  const [idx, setIdx] = useState(0);
  const [liked, setLiked] = useState(0);
  const [drag, setDrag] = useState({ x: 0, y: 0, active: false });
  const [fly, setFly] = useState<number>(0);
  const start = useRef({ x: 0, y: 0 });
  const cards = SAMPLE_LISTINGS;
  const cur: Listing | undefined = cards[idx];

  const commit = (dir: 1 | -1) => {
    setFly(dir);
    if (dir === 1) setLiked((n) => n + 1);
    setTimeout(() => {
      setIdx((i) => i + 1);
      setFly(0);
      setDrag({ x: 0, y: 0, active: false });
    }, 300);
  };

  const onDown = (e: React.PointerEvent) => {
    (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
    start.current = { x: e.clientX, y: e.clientY };
    setDrag({ x: 0, y: 0, active: true });
  };
  const onMove = (e: React.PointerEvent) => {
    if (!drag.active) return;
    setDrag({ x: e.clientX - start.current.x, y: (e.clientY - start.current.y) * 0.3, active: true });
  };
  const onUp = () => {
    if (!drag.active) return;
    if (drag.x > 85) commit(1);
    else if (drag.x < -85) commit(-1);
    else setDrag({ x: 0, y: 0, active: false });
  };

  const rot = fly ? fly * 22 : drag.x * 0.06;
  const tx = fly ? fly * 460 : drag.x;
  const stamp = fly || (Math.abs(drag.x) > 36 ? Math.sign(drag.x) : 0);

  return (
    <section id="swipe" className="relative overflow-hidden bg-white px-5 py-24 text-ink md:px-10 md:py-36">
      <div className="mx-auto grid max-w-[1440px] items-center gap-14 md:grid-cols-[1.05fr_0.95fr]">
        <div>
          <p className="text-xs font-extrabold uppercase tracking-[0.24em] text-brand">(02) Find the perfect place</p>
          <h2 className="editorial-h mt-4 text-5xl text-ink md:text-7xl">
            Swipe your <em className="serif-i block font-normal text-brand">next flat.</em>
          </h2>
          <p className="mt-6 max-w-lg text-base leading-relaxed text-muted md:text-lg">
            Rooms, shared rooms, PG beds and 1–3 BHK flats to rent — one card at a time. Drag right to like, left to pass. When the owner likes you back, it&apos;s a match.
          </p>
          <ul className="mt-7 space-y-3 text-sm font-medium text-ink/80">
            <li className="flex items-center gap-2.5"><span className="h-1.5 w-1.5 rounded-full bg-brand" />Rent, deposit, furnishing &amp; commute distance on every card</li>
            <li className="flex items-center gap-2.5"><span className="h-1.5 w-1.5 rounded-full bg-brand" />Filters for BHK, budget, locality and your office route</li>
            <li className="flex items-center gap-2.5"><span className="h-1.5 w-1.5 rounded-full bg-brand" />Verified listers; contact unlocks only after a mutual match</li>
          </ul>
          <div className="mt-9 flex flex-wrap items-center gap-5">
            <a href={APP_URL} target="_blank" rel="noopener" className="pill pill-solid">
              Start swiping in the app ↗
            </a>
            <span className="rounded-full border border-ink/10 bg-warm px-4 py-2 text-xs font-bold text-ink">
              Liked in demo: <strong className="text-brand">{liked}</strong>
            </span>
          </div>
        </div>

        {/* Interactive 3D card stack */}
        <div className="flex flex-col items-center">
          <div className="stage-3d relative h-[510px] w-full max-w-[390px] select-none">
            {!cur ? (
              <div className="flex h-full flex-col items-center justify-center rounded-[32px] border border-ink/10 bg-warm p-8 text-center">
                <p className="editorial-h text-3xl text-ink">You&apos;ve seen all {cards.length}</p>
                <p className="mt-3 text-sm text-muted">
                  You liked {liked} example {liked === 1 ? 'home' : 'homes'}. The live app has verified homes across Ahmedabad.
                </p>
                <div className="mt-7 flex gap-3">
                  <button type="button" onClick={() => { setIdx(0); setLiked(0); }} className="pill pill-outline">
                    Replay stack
                  </button>
                  <a href={APP_URL} target="_blank" rel="noopener" className="pill pill-solid">
                    Open app ↗
                  </a>
                </div>
              </div>
            ) : (
              cards
                .slice(idx, idx + 3)
                .reverse()
                .map((c, rev) => {
                  const depth = Math.min(2, cards.slice(idx, idx + 3).length - 1 - rev);
                  const top = depth === 0;
                  return (
                    <div
                      key={c.title}
                      data-cursor={top ? 'SWIPE' : undefined}
                      onPointerDown={top ? onDown : undefined}
                      onPointerMove={top ? onMove : undefined}
                      onPointerUp={top ? onUp : undefined}
                      onPointerCancel={top ? onUp : undefined}
                      style={{
                        transform: top
                          ? `translate3d(${tx}px, ${drag.y}px, 0) rotate(${rot}deg)`
                          : `translate3d(0, ${depth * 14}px, 0) scale(${1 - depth * 0.045})`,
                        transition: drag.active && top ? 'none' : 'transform 0.42s cubic-bezier(0.22,1,0.36,1), opacity 0.32s',
                        opacity: top && fly ? 0 : 1 - depth * 0.16,
                        touchAction: top ? 'none' : 'auto',
                      }}
                      className="absolute inset-0 overflow-hidden rounded-[32px] border border-ink/10 bg-white text-ink shadow-[0_32px_70px_-24px_rgba(23,32,51,0.26)]"
                    >
                      <div className="relative h-[58%] overflow-hidden bg-warm">
                        <img src={c.img} alt={c.title} draggable={false} className="h-full w-full object-cover" />
                        <div className="absolute inset-0 bg-gradient-to-t from-ink/50 via-transparent to-transparent" />
                        <span className="absolute left-4 top-4 rounded-full bg-white/95 px-3 py-1 text-[10px] font-extrabold uppercase tracking-wider text-ink shadow-xs">
                          Example listing
                        </span>
                        <span className="absolute bottom-4 left-4 rounded-full bg-brand px-4 py-1.5 text-sm font-extrabold text-white shadow">
                          ₹{c.rent.toLocaleString('en-IN')}/mo
                        </span>
                        {top && stamp !== 0 && (
                          <span
                            className={`absolute right-5 top-12 rounded-xl border-4 px-3.5 py-1 font-display text-2xl ${
                              stamp > 0
                                ? '-rotate-12 border-emerald-500 bg-white/90 text-emerald-600'
                                : 'rotate-12 border-rose-500 bg-white/90 text-rose-600'
                            }`}
                          >
                            {stamp > 0 ? 'LIKE' : 'PASS'}
                          </span>
                        )}
                      </div>
                      <div className="flex h-[42%] flex-col justify-between p-5">
                        <div>
                          <h3 className="text-xl font-extrabold leading-tight text-ink">{c.title}</h3>
                          <p className="mt-1 text-xs font-medium text-muted">{c.area}</p>
                        </div>
                        <div className="flex flex-wrap gap-1.5 text-[11px] font-bold">
                          <span className="rounded-full bg-orange-soft px-2.5 py-1 text-brand">{c.kind}</span>
                          <span className="rounded-full bg-warm px-2.5 py-1 text-ink">{c.furnishing}</span>
                          <span className="rounded-full border border-ink/10 bg-white px-2.5 py-1 text-ink/80">📍 {c.distance}</span>
                          {c.amenities.slice(0, 2).map((a) => (
                            <span key={a} className="rounded-full border border-ink/10 px-2.5 py-1 text-muted">
                              {a}
                            </span>
                          ))}
                        </div>
                      </div>
                    </div>
                  );
                })
            )}
          </div>
          {cur && (
            <div className="mt-7 flex items-center gap-6">
              <button
                type="button"
                onClick={() => commit(-1)}
                aria-label="Pass"
                className="grid h-14 w-14 place-items-center rounded-full border-2 border-ink/15 bg-white text-xl font-bold text-ink transition hover:border-rose-500 hover:bg-rose-500 hover:text-white"
              >
                ✕
              </button>
              <span className="text-xs font-extrabold uppercase tracking-[0.22em] text-muted">Drag or tap</span>
              <button
                type="button"
                onClick={() => commit(1)}
                aria-label="Like"
                className="grid h-14 w-14 place-items-center rounded-full bg-gradient-to-br from-[#F75620] to-[#FF7A3D] text-xl text-white shadow-[0_12px_26px_-8px_rgba(247,86,32,0.6)] transition hover:scale-105"
              >
                ♥
              </button>
            </div>
          )}
          <p className="mt-4 text-center text-[11px] text-muted">
            Example cards for illustration. Live inventory lives in the HOMIZI app.
          </p>
        </div>
      </div>
    </section>
  );
}
