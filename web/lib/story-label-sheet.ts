// Picks and renders the games on a blind label sheet. The page never says which games code
// selected, and the order is shuffled so position gives nothing away.

export type Answer = 'publish' | 'skip';

export interface SheetTeam {
  name: string;
  score: number;
  starter: string;
  stats: Record<string, string>;
}

export interface SheetGame {
  id: string;
  week: number;
  recap: string;
  away: SheetTeam;
  home: SheetTeam;
}

const SHEET_SIZE = 16;
const MAX_QUALIFYING = 12;

/** A small seeded generator (mulberry32), so a sheet can be rebuilt from its recorded seed. */
function random(seed: number): () => number {
  let state = seed >>> 0;
  return () => {
    state = (state + 0x6d2b79f5) >>> 0;
    let t = Math.imul(state ^ (state >>> 15), state | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function shuffle<T>(items: T[], next: () => number): T[] {
  const result = [...items];
  for (let i = result.length - 1; i > 0; i--) {
    const j = Math.floor(next() * (i + 1));
    [result[i], result[j]] = [result[j], result[i]];
  }
  return result;
}

export function pickGames(qualifying: string[], others: string[], seed: number): string[] {
  const next = random(seed);
  const kept = shuffle(qualifying, next).slice(0, MAX_QUALIFYING);
  const picked = [...kept, ...shuffle(others, next).slice(0, SHEET_SIZE - kept.length)];
  if (picked.length !== SHEET_SIZE) {
    throw new Error(`only ${picked.length} games for a sheet of ${SHEET_SIZE}`);
  }
  return shuffle(picked, next);
}

export function parseAnswers(text: string, ids: string[]): Record<string, Answer> {
  const answers: Record<string, Answer> = {};
  for (const line of text.split('\n').filter((entry) => entry.trim())) {
    const match = /^\s*(\S+)\s+(publish|skip)\s*$/.exec(line);
    if (!match) throw new Error(`cannot read the answer "${line}"`);
    const [, id, answer] = match;
    if (!ids.includes(id)) throw new Error(`not on the sheet: ${id}`);
    if (id in answers) throw new Error(`answered twice: ${id}`);
    answers[id] = answer as Answer;
  }
  const missing = ids.filter((id) => !(id in answers));
  if (missing.length) throw new Error(`no answer for ${missing.join(', ')}`);
  return answers;
}

const ENTITIES: Record<string, string> = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' };
const escape = (text: string) => text.replace(/[&<>"]/g, (character) => ENTITIES[character]);

function gameHtml({ id, week, recap, away, home }: SheetGame, index: number): string {
  const row = (label: string, a: string, b: string) =>
    `<tr><th scope="row">${escape(label)}</th><td>${escape(a)}</td><td>${escape(b)}</td></tr>`;
  const stats = Object.keys(away.stats).map((label) =>
    row(label, away.stats[label], home.stats[label] ?? '')
  );
  const choice = (answer: Answer, label: string) =>
    `<label><input type="radio" name="${escape(id)}" value="${answer}"> ${label}</label>`;
  return `<section>
<h2>${index + 1}. ${escape(away.name)} ${away.score}, ${escape(home.name)} ${home.score}</h2>
<p>Week ${week}. <a href="${escape(recap)}" target="_blank" rel="noreferrer">ESPN recap</a></p>
<table><thead><tr><td></td><th scope="col">${escape(away.name)}</th><th scope="col">${escape(home.name)}</th></tr></thead>
<tbody>${row('Starting QB', away.starter, home.starter)}${stats.join('')}</tbody></table>
<fieldset><legend>Would you publish a story about this game?</legend>${choice('publish', 'Publish')}${choice('skip', 'Skip')}</fieldset>
</section>`;
}

export function sheetHtml(games: SheetGame[]): string {
  return `<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<title>Game labels</title>
<style>
:root{color-scheme:light dark}
body{font:16px/1.5 system-ui;max-width:640px;margin:0 auto;padding:24px 16px 96px}
section{border-top:1px solid #8886;padding:16px 0}
h2{font-size:19px;margin:0}p{margin:4px 0 12px}
table{width:100%;border-collapse:collapse;font-variant-numeric:tabular-nums}
th,td{text-align:right;padding:4px 0}tbody th{text-align:left;font-weight:400}
fieldset{border:0;padding:0;margin:12px 0 0}legend{padding:0;font-weight:600}
fieldset label{display:inline-block;padding:10px 20px 10px 0}
footer{position:fixed;inset:auto 0 0;padding:12px 16px;background:Canvas;border-top:1px solid #8886;text-align:center}
button{font:inherit;padding:8px 16px}
</style></head><body>
<h1>Which games deserve a story?</h1>
<p>Mark each game Publish or Skip. Go with what you would want in the app; there is no target number. When all ${games.length} are done, copy the answers and paste them into the chat.</p>
${games.map(gameHtml).join('\n')}
<footer><span id="count"></span> <button id="copy" type="button" disabled>Copy answers</button></footer>
<script>
const ids = ${JSON.stringify(games.map(({ id }) => id))};
const key = 'story-labels:' + ids.join();
const saved = JSON.parse(localStorage.getItem(key) || '{}');
const button = document.getElementById('copy');
const update = () => {
  const done = ids.filter((id) => saved[id]).length;
  document.getElementById('count').textContent = done + ' of ' + ids.length + ' marked';
  button.disabled = done !== ids.length;
};
for (const input of document.querySelectorAll('input')) {
  input.checked = saved[input.name] === input.value;
  input.addEventListener('change', () => {
    saved[input.name] = input.value;
    localStorage.setItem(key, JSON.stringify(saved));
    button.textContent = 'Copy answers';
    update();
  });
}
button.addEventListener('click', async () => {
  const text = ids.map((id) => id + ' ' + saved[id]).join('\\n');
  try {
    await navigator.clipboard.writeText(text);
    button.textContent = 'Copied';
  } catch {
    prompt('Copy these answers', text);
  }
});
update();
</script></body></html>
`;
}
