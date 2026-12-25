import { colors as uiTokens } from '@/components/ui/tokens';
import SectionLabel from '@/components/ui/SectionLabel';
import { MARKETING_URL } from '@/lib/utils/legal';

export default function NotFound() {
  return (
    <div
      className="flex flex-col items-center justify-center text-center px-6"
      style={{ minHeight: '100dvh', background: uiTokens.bg, color: uiTokens.textPrimary }}>
      <SectionLabel className="">404 · NOT FOUND</SectionLabel>
      <h1 className="text-2xl font-black mt-2" style={{ letterSpacing: '-0.02em' }}>
        That page isn&apos;t here
      </h1>
      <a
        href={MARKETING_URL}
        className="mt-6 px-4 py-2 rounded-xl text-sm font-bold"
        style={{ background: uiTokens.borderDefault, color: uiTokens.textPrimary }}>
        Go to The Sticks
      </a>
    </div>
  );
}
