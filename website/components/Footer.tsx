'use client';
import { useState } from 'react';
import { Mark, Wordmark } from './Logo';
import { APP_URL, CONTACT_EMAIL } from '@/lib/site';

export default function Footer() {
  const [email, setEmail] = useState('');
  const [sent, setSent] = useState(false);
  const cols: [string, [string, string][]][] = [
    [
      'Explore',
      [
        ['Interactive features', '#bento'],
        ['3D Pol Journey', '#journey'],
        ['Swipe rooms & flats', '#swipe'],
        ['Match a roommate', '#roomie'],
        ['Ahmedabad', '#city'],
      ],
    ],
    [
      'In the app',
      [
        ['Tenant discovery', APP_URL],
        ['Flatmate matching', APP_URL],
        ['Owner & PG listing', APP_URL],
        ['Partner desk', APP_URL],
      ],
    ],
    [
      'Contact',
      [
        [CONTACT_EMAIL, `mailto:${CONTACT_EMAIL}`],
        ['Open HOMIZI App', APP_URL],
      ],
    ],
  ];

  return (
    <footer className="relative overflow-hidden border-t border-ink/8 bg-warm px-5 pb-10 pt-20 text-ink md:px-10">
      <div className="mx-auto max-w-[1440px]">
        <div className="grid gap-14 md:grid-cols-[1.3fr_2fr]">
          <div>
            <div className="flex items-center gap-3">
              <Mark size={40} />
              <Wordmark className="text-2xl text-ink" />
            </div>
            <p className="mt-5 max-w-sm text-sm leading-relaxed text-muted">
              Verified rental and flatmate discovery. Swipe your next flat, match your roommate — made in Ahmedabad, Gujarat.
            </p>
            <form
              className="mt-7 flex max-w-md items-center gap-2 rounded-full border border-ink/15 bg-white p-1.5 pl-5 shadow-xs"
              onSubmit={(e) => {
                e.preventDefault();
                if (!email.includes('@')) return;
                setSent(true);
                window.location.href = `mailto:${CONTACT_EMAIL}?subject=${encodeURIComponent(
                  'Keep me posted about HOMIZI'
                )}&body=${encodeURIComponent(`Please add ${email} to HOMIZI updates.`)}`;
              }}
            >
              <input
                type="email"
                required
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                placeholder="Your email for updates"
                aria-label="Email address"
                className="min-w-0 flex-1 bg-transparent text-sm text-ink outline-none placeholder:text-muted/70"
              />
              <button className="pill pill-solid !py-2.5 !px-5 text-xs">
                {sent ? 'Opening mail…' : 'Notify me'}
              </button>
            </form>
          </div>

          <div className="grid grid-cols-2 gap-10 sm:grid-cols-3">
            {cols.map(([h, ls]) => (
              <div key={h}>
                <p className="mb-4 text-xs font-extrabold uppercase tracking-[0.22em] text-muted">{h}</p>
                <ul className="space-y-2.5 text-sm font-semibold">
                  {ls.map(([l, href]) => (
                    <li key={l}>
                      <a
                        href={href}
                        {...(href.startsWith('http') ? { target: '_blank', rel: 'noopener' } : {})}
                        className="break-all text-ink/80 transition hover:text-brand"
                      >
                        {l}
                      </a>
                    </li>
                  ))}
                </ul>
              </div>
            ))}
          </div>
        </div>

        <div className="mt-16 flex flex-wrap items-center justify-between gap-4 border-t border-ink/10 pt-6 text-xs text-muted">
          <div className="flex gap-5">
            <a href={APP_URL} target="_blank" rel="noopener" className="font-semibold hover:text-brand">
              Web app
            </a>
            <a href={`mailto:${CONTACT_EMAIL}`} className="font-semibold hover:text-brand">
              Email
            </a>
          </div>
          <p>© {new Date().getFullYear()} HOMIZI · Verified Rentals &amp; Flatmates, India</p>
          <a href="#top" className="font-semibold hover:text-brand">
            Back to top ↑
          </a>
        </div>

        <p className="display outline-ink pointer-events-none mt-8 select-none text-center text-[21vw] leading-[0.82] opacity-10">
          HOMIZI
        </p>
      </div>
    </footer>
  );
}
