// Generates the native launch-screen mark (first-down marker + depth bars). Run:
// `npm run gen:icons`. Output: ../Depth/LaunchMark.png (540)
//
// The mark uses a 1024-unit source grid so the app icon and in-app marks share exact
// proportions at both 16px and App Store sizes.
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import sharp from 'sharp';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');

const BG = '#0A0E1A';
const ORANGE = '#FF6500';
const FG = '#FFFFFF';

const mark = `
    <circle cx="270" cy="270" r="132" fill="${ORANGE}" />
    <circle cx="270" cy="270" r="82" fill="${BG}" />
    <circle cx="270" cy="270" r="50" fill="${ORANGE}" />
    <defs>
      <clipPath id="marker-pole">
        <path d="M190 405h160l-28 435q-2 22-24 22h-56q-22 0-24-22l-28-435Z" />
      </clipPath>
    </defs>
    <g clip-path="url(#marker-pole)">
      <rect x="160" y="405" width="220" height="470" fill="${ORANGE}" />
      <rect x="160" y="490" width="220" height="52" fill="${FG}" />
      <rect x="160" y="610" width="220" height="52" fill="${FG}" />
    </g>
    <rect x="420" y="415" width="410" height="96" rx="29" fill="${FG}" />
    <rect x="420" y="565" width="275" height="96" rx="29" fill="${FG}" />
    <rect x="420" y="715" width="155" height="96" rx="29" fill="${FG}" />`;

// Launch-screen mark: the mark alone on a transparent background (no tile) so it sits
// directly on the #0A0E1A LaunchBackground. Written as a single 540px PNG that ships
// beside LaunchScreen.storyboard (a local storyboard image — ibtool/launch loading can't
// resolve asset-catalog `catalog="main"` images in launch screens here) and is bundled at
// the app root; the storyboard's centered 180pt UIImageView downscales it crisply.
function launchMark(size: number): string {
  return `<svg width="${size}" height="${size}" viewBox="0 0 1024 1024" xmlns="http://www.w3.org/2000/svg">${mark}</svg>`;
}

async function write(svg: string, size: number, outPath: string) {
  await sharp(Buffer.from(svg)).resize(size, size).png().toFile(outPath);
  console.log(`wrote ${outPath} (${size}x${size})`);
}

await write(launchMark(540), 540, join(root, '../Depth/LaunchMark.png'));
