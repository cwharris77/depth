import type { MetadataRoute } from 'next';
import { getSiteUrl } from '@/lib/utils/site-url';

// Absolute base for sitemap URLs — same source as the layout's metadataBase.
const siteUrl = getSiteUrl();

export default function sitemap(): MetadataRoute.Sitemap {
  return ['/privacy', '/support', '/terms'].map((path) => ({ url: `${siteUrl}${path}` }));
}
