// Picks and renders the games on a blind label sheet. The page never says which games code
// selected, and the order is shuffled so position gives nothing away.

import type { StatLine } from './story-label-context';

export type Answer = 'publish' | 'skip';

export interface Label {
  answer: Answer;
  why?: string;
}

export interface SheetTeam {
  name: string;
  score: number;
  starter: string;
  /** Who started the team's earlier games that season. */
  earlierStarters: string;
  lines: StatLine[];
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

/** Reads one `<game_id> publish|skip` line per game, with an optional `| reason` after it. */
export function parseAnswers(text: string, ids: string[]): Record<string, Label> {
  const answers: Record<string, Label> = {};
  for (const line of text.split('\n').filter((entry) => entry.trim())) {
    const match = /^\s*(\S+)\s+(publish|skip)\s*(?:\|\s*(.*?)\s*)?$/.exec(line);
    if (!match) throw new Error(`cannot read the answer "${line}"`);
    const [, id, answer, why] = match;
    if (!ids.includes(id)) throw new Error(`not on the sheet: ${id}`);
    if (id in answers) throw new Error(`answered twice: ${id}`);
    answers[id] = { answer: answer as Answer, ...(why ? { why } : {}) };
  }
  const missing = ids.filter((id) => !(id in answers));
  if (missing.length) throw new Error(`no answer for ${missing.join(', ')}`);
  return answers;
}

const ENTITIES: Record<string, string> = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' };
const escape = (text: string) => text.replace(/[&<>"]/g, (character) => ENTITIES[character]);

function teamHtml(team: SheetTeam, opponent: SheetTeam): string {
  const lines = team.lines.map(
    ({ label, game, usual, allowed }) =>
      `<tr><th scope="row">${escape(label)}</th><td><b>${escape(game)}</b></td><td>${escape(usual)}</td><td>${escape(allowed)}</td></tr>`
  );
  return `<h3>${escape(team.name)} offense, ${escape(team.starter)} starting</h3>
<p class="note">Earlier starts this season: ${escape(team.earlierStarters)}</p>
<div class="scroll"><table><thead><tr><td></td><th scope="col">This game</th><th scope="col">${escape(team.name)} average</th><th scope="col">${escape(opponent.name)} defense, usual</th></tr></thead>
<tbody>${lines.join('')}</tbody></table></div>`;
}

function gameHtml({ id, week, recap, away, home }: SheetGame, index: number): string {
  const choice = (answer: Answer, label: string) =>
    `<label><input type="radio" name="${escape(id)}" value="${answer}"> ${label}</label>`;
  return `<section>
<h2>${index + 1}. ${escape(away.name)} ${away.score}, ${escape(home.name)} ${home.score}</h2>
<p>Week ${week}. <a href="${escape(recap)}" target="_blank" rel="noreferrer">ESPN recap</a></p>
${teamHtml(away, home)}
${teamHtml(home, away)}
<fieldset><legend>Would you publish a story about this game?</legend>${choice('publish', 'Publish')}${choice('skip', 'Skip')}</fieldset>
<label class="why">Why? (optional)<textarea name="${escape(id)}" rows="3"></textarea></label>
</section>`;
}

export function sheetHtml(games: SheetGame[]): string {
  return `<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<title>Game labels</title>
<style>
:root{color-scheme:light dark}
body{font:16px/1.5 system-ui;max-width:720px;margin:0 auto;padding:24px 16px 96px}
section{border-top:1px solid #8886;padding:16px 0}
h2{font-size:19px;margin:0}h3{font-size:16px;margin:16px 0 0}p{margin:4px 0 12px}
.note{font-size:14px;margin:0 0 4px;opacity:.75}.scroll{overflow-x:auto}
table{width:100%;border-collapse:collapse;font-variant-numeric:tabular-nums}
th,td{text-align:right;padding:4px 0 4px 12px;vertical-align:bottom}tbody th{text-align:left;font-weight:400;padding-left:0}
thead th{font-size:14px}
fieldset{border:0;padding:0;margin:12px 0 0}legend{padding:0;font-weight:600}
fieldset label{display:inline-block;padding:10px 20px 10px 0}
textarea{display:block;box-sizing:border-box;width:100%;font:inherit;padding:8px;margin-top:4px}
footer{position:fixed;inset:auto 0 0;padding:12px 16px;background:Canvas;border-top:1px solid #8886;text-align:center}
button{font:inherit;padding:8px 16px}
</style></head><body>
<h1>Which games deserve a story?</h1>
<p>Mark each game Publish or Skip. Go with what you would want in the app; there is no target number. When all ${games.length} are done, copy the answers and paste them into the chat.</p>
<details open><summary>How to read the numbers</summary><ul>
<li>These are team passing totals. If a backup played, those throws are included.</li>
<li>Averages and ranks use only games before this one. 1st is the best defense in that stat: fewest yards allowed, or most sacks, interceptions and fumbles taken.</li>
<li>Average depth of target is how far downfield passes were thrown, caught or not. A low number next to big yardage points to yards after the catch.</li>
<li>Passing EPA is the points the passing game added or lost compared with an average play, sacks included. Above zero is good.</li>
<li>Sacks don't show the cause. A quarterback holding the ball, covered receivers, deep routes, the line and the pass rush all count the same here.</li>
<li>Pressured counts hurries, hits and sacks, as a share of pass attempts plus sacks.</li>
<li>Time to throw is the average seconds from snap to throw. It leaves out sacks, so it can't show how long the quarterback held the ball on them.</li>
</ul></details>
${games.map(gameHtml).join('\n')}
<footer><span id="count"></span> <button id="copy" type="button" disabled>Copy answers</button></footer>
<script>
const ids = ${JSON.stringify(games.map(({ id }) => id))};
const key = 'story-labels:' + ids.join();
const saved = JSON.parse(localStorage.getItem(key) || '{}');
const notesKey = 'story-notes:' + ids.join();
const notes = JSON.parse(localStorage.getItem(notesKey) || '{}');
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
for (const area of document.querySelectorAll('textarea')) {
  area.value = notes[area.name] || '';
  area.addEventListener('input', () => {
    notes[area.name] = area.value;
    localStorage.setItem(notesKey, JSON.stringify(notes));
    button.textContent = 'Copy answers';
  });
}
button.addEventListener('click', async () => {
  const why = (id) => (notes[id] || '').replace(/\\s+/g, ' ').trim();
  const text = ids
    .map((id) => id + ' ' + saved[id] + (why(id) ? ' | ' + why(id) : ''))
    .join('\\n');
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
