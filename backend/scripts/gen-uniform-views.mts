import { mkdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import sharp from 'sharp';
import { renderFlatSideSVG, renderUniformThumbSVG } from '@/lib/uniforms/art';
import { artifactPath, sha256Hex, WEB_ROOT } from '@/lib/uniforms/manifest';
import { getTeamUniformDefinition } from '@/lib/uniforms/teams';
import { FLAT_ROW_IDS } from '@/lib/uniforms/teams/flat-kits';
import { getTeamCatalog } from '@/lib/uniforms/teams/catalogs';
import { combinationKitKey, type Combination } from '@/lib/uniforms/teams/core/catalog';
import { packersRegularViews } from '@/lib/uniforms/teams/packers/views/regular';
import { packers1923Views } from '@/lib/uniforms/teams/packers/views/1923';
import { bearsViewArt } from '@/lib/uniforms/teams/bears/views/view-art';
import {
  packersRivalriesFront,
  packersRivalriesFrontHelmet,
  packersRivalriesSide,
} from '@/lib/uniforms/teams/packers/views/rivalries';
import { buildRowsFromCatalog } from './gen-uniform-thumbs.mts';
import { assertRasterToolchain } from './uniform-draw/toolchain-preflight.mts';

type ViewCombination = Combination & { socks: string };

import { ninersViews } from '@/lib/uniforms/teams/49ers/views/art';
import { bengalsViews } from '@/lib/uniforms/teams/bengals/views/art';
import { billsViews } from '@/lib/uniforms/teams/bills/views/art';
import { broncosViews } from '@/lib/uniforms/teams/broncos/views/art';
import { brownsViews } from '@/lib/uniforms/teams/browns/views/art';
import { buccaneersViews } from '@/lib/uniforms/teams/buccaneers/views/art';
import { cardinalsViews } from '@/lib/uniforms/teams/cardinals/views/art';
import { chargersViews } from '@/lib/uniforms/teams/chargers/views/art';
import { chiefsViews } from '@/lib/uniforms/teams/chiefs/views/art';
import { coltsViews } from '@/lib/uniforms/teams/colts/views/art';
import { commandersViews } from '@/lib/uniforms/teams/commanders/views/art';
import { cowboysViews } from '@/lib/uniforms/teams/cowboys/views/art';
import { dolphinsHomeViews } from '@/lib/uniforms/teams/dolphins/views/primary';
import { eaglesKellyViews } from '@/lib/uniforms/teams/eagles/views/kelly';
const authoring = {
  'eagles-kelly-green-modern-2023': eaglesKellyViews,
  'dolphins-home-2018': dolphinsHomeViews,
  'cowboys-home-1964': cowboysViews(false),
  'cowboys-away-1964': cowboysViews(true),
  'commanders-home-2022': commandersViews(false, false),
  'commanders-away-2022': commandersViews(true, false),
  'commanders-home-2026-2026': commandersViews(false, true),
  'commanders-super-bowl-away-2025': commandersViews(true, true),
  'colts-home-2004': coltsViews('navy'),
  'colts-away-2004': coltsViews('white'),
  'colts-indiana-nights-2023': coltsViews('indiana-nights'),
  'colts-rivalries-2026': coltsViews('rivalries'),
  'chiefs-home-1963': chiefsViews('red'),
  'chiefs-away-1963': chiefsViews('white'),
  'chargers-home-2020': chargersViews('powder'),
  'chargers-away-2020': chargersViews('white'),
  'chargers-powder-blue-1960': chargersViews('powder'),
  'chargers-charger-power-2025': chargersViews('gold'),
  'chargers-super-chargers-2025': chargersViews('navy'),
  'cardinals-home-2023': cardinalsViews('red'),
  'cardinals-away-2023': cardinalsViews('white'),
  'cardinals-black-alt-2023': cardinalsViews('black'),
  'cardinals-rivalries-2025-2025': cardinalsViews('rivalries'),
  'buccaneers-home-2020': buccaneersViews('red'),
  'buccaneers-away-2020': buccaneersViews('white'),
  'buccaneers-pewter-2020': buccaneersViews('pewter'),
  'buccaneers-creamsicle-1976': buccaneersViews('creamsicle'),
  'browns-home-2020': brownsViews('brown'),
  'browns-away-2020': brownsViews('white'),
  'browns-1946-throwback-1946': brownsViews('throwback'),
  'broncos-home-2024': broncosViews('orange'),
  'broncos-away-2024': broncosViews('white'),
  'broncos-orange-alt-2024': broncosViews('orange'),
  'broncos-orange-crush-1968': broncosViews('crush'),
  'bills-home-2011': billsViews('blue'),
  'bills-away-2011': billsViews('white'),
  'bills-rivalries-2025-2025': billsViews('cold-front'),
  'bills-nickel-city-2026': billsViews('nickel-city'),
  'bengals-home-2021': bengalsViews('black'),
  'bengals-away-2021': bengalsViews('white'),
  'bengals-orange-alt-2021': bengalsViews('orange'),
  'bengals-color-rush-2016': bengalsViews('color-rush'),
  '49ers-home-2022': ninersViews('red'),
  '49ers-away-2022': ninersViews('white'),
  '49ers-rivalries-2025-2025': ninersViews('black'),
  '49ers-white-throwback-2018': ninersViews('throwback-white'),
  '49ers-red-throwback-2021': ninersViews('throwback-red'),

  'packers-rivalries-2026': {
    front: packersRivalriesFront,
    helmet: () => packersRivalriesFrontHelmet,
    side: (view: 'left' | 'right', combination: ViewCombination) =>
      packersRivalriesSide(view, combination.pants, combination.socks),
  },
  'packers-home-1959': packersRegularViews('green'),
  'packers-away-1959': packersRegularViews('white'),
  'packers-winter-warning-2025': packersRegularViews('white'),
  'packers-1923-throwback-1923': packers1923Views,
  'bears-home-2012': bearsViewArt('navy'),
  'bears-away-2012': bearsViewArt('white'),
  'bears-orange-alternate-2005': bearsViewArt('orange'),
  'bears-rivalries-2026': bearsViewArt('rivalries'),
};

async function mannequinViews(
  id: keyof typeof authoring,
  svg: string,
  combination: ViewCombination
) {
  const art = authoring[id];
  const front = sharp(Buffer.from(art.front(svg, combination))).extract({
    left: 0,
    top: 315,
    width: 560,
    height: 1220,
  });
  const frontBody = await front.png().toBuffer();
  return {
    left: sharp(Buffer.from(art.side('left', combination, svg))),
    front: sharp({
      create: { width: 560, height: 1535, channels: 4, background: '#00000000' },
    }).composite([
      { input: art.helmet(combination), left: 0, top: 0 },
      { input: frontBody, left: 0, top: 315 },
    ]),
    right: sharp(Buffer.from(art.side('right', combination, svg))),
  };
}

async function main() {
  await assertRasterToolchain();
  const ids = [...Object.keys(authoring), ...FLAT_ROW_IDS];
  const rows = buildRowsFromCatalog(ids);
  if (rows.length !== ids.length) throw new Error('A three-view design is absent from the catalog');
  const directory = join(WEB_ROOT, 'public', 'uniforms', 'views');
  mkdirSync(directory, { recursive: true });

  const entries = [];
  for (const row of rows) {
    const design = getTeamCatalog(row.teamId)?.designs.find((entry) => entry.slug === row.slug);
    const team = getTeamUniformDefinition(row.teamId);
    if (!design || !team) throw new Error(`Missing uniform design ${row.id}`);

    for (const [index, combination] of design.combinations.entries()) {
      const viewCombination = { ...combination, socks: combination.socks ?? combination.pants };
      const constructionKey =
        index === 0 ? row.constructionKey : combinationKitKey(design, combination);
      if (!team.kits?.[constructionKey]) throw new Error(`Missing construction ${constructionKey}`);
      const svg = renderUniformThumbSVG(row.colors, row.id, team, 'full', constructionKey);
      const views = FLAT_ROW_IDS.includes(row.id)
        ? {
            left: sharp(
              Buffer.from(renderFlatSideSVG('left', row.colors, row.id, team, constructionKey))
            ),
            front: sharp(Buffer.from(svg)),
            right: sharp(
              Buffer.from(renderFlatSideSVG('right', row.colors, row.id, team, constructionKey))
            ),
          }
        : await mannequinViews(row.id as keyof typeof authoring, svg, viewCombination);
      const artifacts = await Promise.all(
        Object.entries(views).map(async ([view, image]) => {
          const name = `${row.id}--${combination.key}-${view}.webp`;
          const bytes = await image.webp({ quality: 90 }).toBuffer();
          writeFileSync(join(directory, name), bytes);
          return [view, { path: artifactPath(`views/${name}`), sha256: sha256Hex(bytes) }];
        })
      );
      entries.push({
        catalogId: row.id,
        key: combination.key,
        label: combination.label,
        views: Object.fromEntries(artifacts),
      });
    }
  }
  writeFileSync(
    join(directory, 'manifest.json'),
    JSON.stringify({ version: 1, entries }, null, 2) + '\n'
  );
  console.log(`Rendered ${entries.length} uniform combinations in three views`);
}

main().catch((error: unknown) => {
  console.error(error);
  process.exitCode = 1;
});
