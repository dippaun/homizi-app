/** @type {import('next').NextConfig} */
// GitHub Pages subpath: NEXT_PUBLIC_BASE_PATH=/homizi-site npm run build
// Default (no env): scripts/relativize.mjs rewrites /_next/ to ./_next/ so /out works from any folder.
const base = (process.env.NEXT_PUBLIC_BASE_PATH || '').replace(/\/$/, '');
const nextConfig = {
  output: 'export',
  trailingSlash: true,
  images: { unoptimized: true },
  basePath: base || undefined,
  assetPrefix: base || undefined,
  reactStrictMode: false,
};
export default nextConfig;
