import type { MetadataRoute } from 'next';
import { getSiteUrl } from '@/lib/utils/site-url';

// Same absolute base as the layout's metadataBase and the sitemap.
const siteUrl = getSiteUrl();

// Only the legal and support pages are crawlable. Every other route renders from the database,
// so crawler traffic there is paid for in queries.
export default function robots(): MetadataRoute.Robots {
  return {
    rules: { userAgent: '*', allow: ['/privacy', '/support', '/terms'], disallow: '/' },
    sitemap: `${siteUrl}/sitemap.xml`,
  };
}
