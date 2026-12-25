import { colors } from '@/components/ui/tokens';
import type { Metadata, Viewport } from 'next';
import { Geist, Geist_Mono } from 'next/font/google';
import { getSiteUrl } from '@/lib/utils/site-url';
import './globals.css';

const geistSans = Geist({
  variable: '--font-geist-sans',
  subsets: ['latin'],
});

const geistMono = Geist_Mono({
  variable: '--font-geist-mono',
  subsets: ['latin'],
});

// Absolute base for generated OG/Twitter image URLs. Vercel deployment env wins in
// production/preview; local dev falls back to localhost.
const siteUrl = getSiteUrl();

export const metadata: Metadata = {
  metadataBase: new URL(siteUrl),
  title: 'The Sticks · NFL Depth Charts',
  description: 'NFL depth charts on the field, for iPhone.',
};

// The UI is dark everywhere (colors.bg), so pin the mobile browser chrome and native
// controls to match instead of flashing default white.
export const viewport: Viewport = {
  themeColor: colors.bg,
  colorScheme: 'dark',
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="en" className={`${geistSans.variable} ${geistMono.variable} h-full antialiased`}>
      <body className="min-h-full flex flex-col">{children}</body>
    </html>
  );
}
