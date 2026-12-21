import { mkdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import sharp from 'sharp';
import { renderUniformThumbSVG } from '@/lib/uniforms/art';
import { artifactPath, sha256Hex, WEB_ROOT } from '@/lib/uniforms/manifest';
import { getTeamUniformDefinition } from '@/lib/uniforms/teams';
import { getTeamCatalog } from '@/lib/uniforms/teams/catalogs';
import { combinationKitKey } from '@/lib/uniforms/teams/core/catalog';
import {
  bearsHomeFront,
  bearsHomeSide,
  homeFrontHelmet,
} from '@/lib/uniforms/teams/bears/views/home';
import {
  packersRivalriesFront,
  packersRivalriesFrontHelmet,
  packersRivalriesSide,
} from '@/lib/uniforms/teams/packers/views/rivalries';
import { buildRowsFromCatalog } from './gen-uniform-thumbs.mts';
import { assertRasterToolchain } from './uniform-draw/toolchain-preflight.mts';

const authoring = {
  'packers-rivalries-2026': {
    front: packersRivalriesFront,
    helmet: packersRivalriesFrontHelmet,
    side: packersRivalriesSide,
  },
  'bears-home-2012': {
    front: bearsHomeFront,
    helmet: homeFrontHelmet,
    side: bearsHomeSide,
  },
};

async function main() {
  await assertRasterToolchain();
  const ids = Object.keys(authoring) as Array<keyof typeof authoring>;
  const rows = buildRowsFromCatalog(ids);
  if (rows.length !== ids.length) throw new Error('A three-view design is absent from the catalog');
  const directory = join(WEB_ROOT, 'public', 'uniforms', 'views');
  mkdirSync(directory, { recursive: true });

  const entries = [];
  for (const row of rows) {
    const art = authoring[row.id as keyof typeof authoring];
    const design = getTeamCatalog(row.teamId)?.designs.find((entry) => entry.slug === row.slug);
    const team = getTeamUniformDefinition(row.teamId);
    if (!design || !team) throw new Error(`Missing uniform design ${row.id}`);

    for (const [index, combination] of design.combinations.entries()) {
      if (!combination.socks) throw new Error(`Missing socks for ${row.id} ${combination.key}`);
      const constructionKey =
        index === 0 ? row.constructionKey : combinationKitKey(design, combination);
      if (!team.kits?.[constructionKey]) throw new Error(`Missing construction ${constructionKey}`);
      const svg = renderUniformThumbSVG(row.colors, row.id, team, 'full', constructionKey);
      const front = sharp(Buffer.from(art.front(svg))).extract({
        left: 0,
        top: 315,
        width: 560,
        height: 1220,
      });
      const frontBody = await front.png().toBuffer();
      const views = {
        left: sharp(Buffer.from(art.side('left', combination.pants, combination.socks))),
        front: sharp({
          create: { width: 560, height: 1535, channels: 4, background: '#00000000' },
        }).composite([
          { input: art.helmet, left: 0, top: 0 },
          { input: frontBody, left: 0, top: 315 },
        ]),
        right: sharp(Buffer.from(art.side('right', combination.pants, combination.socks))),
      };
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
