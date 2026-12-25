import type { MetadataRoute } from 'next';
import { getSiteUrl } from '@/lib/utils/site-url';

// Same absolute base as the layout's metadataBase and the sitemap.
const siteUrl = getSiteUrl();

// Every page is static, so only the server-to-server routes are kept out of crawlers.
export default function robots(): MetadataRoute.Robots {
  return {
    rules: { userAgent: '*', allow: '/', disallow: '/api/' },
    sitemap: `${siteUrl}/sitemap.xml`,
  };
}
