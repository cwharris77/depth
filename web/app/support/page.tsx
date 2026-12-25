import type { Metadata } from 'next';
import Link from 'next/link';
import { ArrowLeft } from 'lucide-react';
import { colors as uiTokens } from '@/components/ui/tokens';
import { ProseBody, ProseSection } from '@/components/ui/ProseSection';
import { SUPPORT_EMAIL, MARKETING_URL } from '@/lib/utils/legal';

export const metadata: Metadata = {
  title: 'Support · The Sticks',
  description: 'Get help with The Sticks, or reach out with a question or bug report.',
};

// Static support page (App Store Connect requires a Support URL). Shares /privacy's prose
// primitives and the single SUPPORT_EMAIL constant, so the address published here can't
// drift from the one in the legal pages or the iOS Settings → About feedback row.
export default function SupportPage() {
  const feedbackSubject = encodeURIComponent('Depth feedback');

  return (
    <main className="flex-1 flex flex-col">
      <div className="mx-auto w-full max-w-md px-5 py-12">
        <a
          href={MARKETING_URL}
          aria-label="Back to The Sticks"
          className="mb-6 flex w-fit items-center gap-1.5 text-sm font-semibold"
          style={{ color: uiTokens.textMuted }}>
          <ArrowLeft size={18} /> The Sticks
        </a>

        <h1 className="text-2xl font-black" style={{ color: uiTokens.textPrimary }}>
          Support
        </h1>

        <div className="mt-6">
          <ProseBody>
            <ProseSection title="Contact us">
              <p className="m-0">Have a suggestion or spotted something wrong in Depth?</p>
              <p className="m-0 mt-3">
                <a
                  href={`mailto:${SUPPORT_EMAIL}?subject=${feedbackSubject}`}
                  className="font-semibold underline"
                  style={{ color: uiTokens.accent }}>
                  Send feedback
                </a>
              </p>
              <p className="m-0 mt-3">
                For general support, email{' '}
                <a
                  href={`mailto:${SUPPORT_EMAIL}`}
                  className="underline"
                  style={{ color: uiTokens.accent }}>
                  {SUPPORT_EMAIL}
                </a>
                .
              </p>
            </ProseSection>
            <ProseSection title="Signing in">
              <p className="m-0">
                The Sticks uses a one-time code sent to your email — no password to remember. If a
                code doesn&apos;t arrive, check your spam folder or email us and we&apos;ll help.
              </p>
              <p className="m-0 mt-3">
                On iPhone, the keyboard suggests your email above the email field when it&apos;s on
                your own contact card. To set it up, open Contacts, tap My Card at the top, and add
                your email address.
              </p>
            </ProseSection>
            <ProseSection title="Deleting your account">
              <p className="m-0">
                You can permanently delete your account in the iPhone app under Settings → Delete
                Account. This removes your saved depth-chart edits immediately. If you no longer
                have the app, email us from the address you signed in with.
              </p>
            </ProseSection>
            <ProseSection title="Privacy &amp; terms">
              <p className="m-0">
                See our{' '}
                <Link href="/privacy" className="underline" style={{ color: uiTokens.accent }}>
                  privacy policy
                </Link>{' '}
                for what we collect and how it&apos;s used, or our{' '}
                <Link href="/terms" className="underline" style={{ color: uiTokens.accent }}>
                  terms of service
                </Link>
                .
              </p>
            </ProseSection>
          </ProseBody>
        </div>
      </div>
    </main>
  );
}
