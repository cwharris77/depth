import type { NextConfig } from 'next';
import { MARKETING_URL } from './lib/utils/legal';

const nextConfig: NextConfig = {
  async headers() {
    return [
      {
        // Files in public/ default to `max-age=0, must-revalidate`, so every view re-checks
        // with the origin. No client appends `?rev=` to art URLs yet, so a long immutable
        // lifetime would pin stale art; an hour keeps corrected art bounded while sparing the
        // per-view revalidation round trip.
        source: '/uniforms/:path*',
        headers: [{ key: 'Cache-Control', value: 'public, max-age=3600' }],
      },
    ];
  },
  // The root, plus bookmarks, share links and home-screen installs of the retired web app, go to
  // the product website. `/uniforms` matches only the bare path, so the art under it is served.
  async redirects() {
    return ['/', '/team/:path*', '/compare', '/uniforms', '/signin'].map((source) => ({
      source,
      destination: MARKETING_URL,
      permanent: false,
    }));
  },
};

export default nextConfig;
