import { readFileSync } from 'node:fs';

const frontBody = readFileSync(new URL('./1923-front-body.svg', import.meta.url), 'utf8');
const frontHelmet = readFileSync(new URL('./1923-front-helmet.svg', import.meta.url));
const profile = readFileSync(new URL('./1923-profile.svg', import.meta.url), 'utf8');

export const packers1923Views = {
  front: () => frontBody,
  helmet: () => frontHelmet,
  side: (view: 'left' | 'right') =>
    profile.replace('{{PROFILE_TRANSFORM}}', view === 'left' ? 'translate(560 0) scale(-1 1)' : ''),
};
