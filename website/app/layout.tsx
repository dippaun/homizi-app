import type { Metadata, Viewport } from 'next';
import localFont from 'next/font/local';
import './globals.css';

// Self-hosted OFL fonts (see app/fonts/OFL.txt) so static export builds cleanly offline and in CI.
const display = localFont({ src: './fonts/Unbounded-var.woff2', weight: '200 900', variable: '--f-display', display: 'swap' });
const serif = localFont({
  src: [
    { path: './fonts/InstrumentSerif-Regular.woff2', style: 'normal', weight: '400' },
    { path: './fonts/InstrumentSerif-Italic.woff2', style: 'italic', weight: '400' },
  ],
  variable: '--f-serif',
  display: 'swap',
});
const sans = localFont({ src: './fonts/PlusJakartaSans-var.woff2', weight: '200 800', variable: '--f-sans', display: 'swap' });
const guj = localFont({ src: './fonts/NotoSansGujarati-var.woff2', weight: '100 900', variable: '--f-guj', display: 'swap' });

export const metadata: Metadata = {
  title: 'HOMIZI — Verified Rentals & Flatmate Matching in India',
  description: 'Swipe verified rooms, PG beds and 1–3 BHK flats, and match flatmates on real lifestyle compatibility. Zero brokerage spam. Made in Ahmedabad.',
  icons: { icon: 'favicon.png' },
};

export const viewport: Viewport = { themeColor: '#FFFFFF' };

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={`${display.variable} ${serif.variable} ${sans.variable} ${guj.variable}`}>
      <body>{children}</body>
    </html>
  );
}
