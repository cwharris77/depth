import { readdirSync, existsSync } from 'node:fs';
import { join } from 'node:path';
import { describe, expect, it } from 'vitest';
import { renderUniformThumbSVG } from '../../art';
import { UNIFORMS, type UniformSeed } from '../../data';
import { HAND_ACCENTS, LEGACY_ACCENTS } from '../../legacy-accents';
import { getTeamUniformDefinition } from '../index';
import { getAllTeamCatalogs, getTeamCatalog } from '../catalogs';
import {
  catalogAccents,
  catalogKits,
  catalogRows,
  combinationKitKey,
  extraCombinations,
  validateCatalog,
} from '../core/catalog';
import { expandTeamSpec, findCoordinateLiterals, findUnresolvedColors } from '../core/team-spec';
import { boundsOf } from '../core/marks';

// Every team directory that owns a catalog.ts must also be registered in catalogs.ts, and
// under the key its own catalog names — a catalog file that exists but was never wired in
// (or was registered under the wrong teamId) silently keeps using the hand-written data.ts
// rows instead.
const pairings = (catalog: Parameters<typeof catalogKits>[0]) =>
  Object.fromEntries(
    Object.entries(catalogKits(catalog)).map(([key, ref]) => {
      const {
        pantsNike: _pantsNike,
        cleats: _cleats,
        sleeveNike: _sleeveNike,
        sleeveNikePlacement: _sleeveNikePlacement,
        collarShield: _collarShield,
        ...pairing
      } = ref;
      return [key, pairing];
    })
  );

const TEAMS_DIR = join(__dirname, '..');
const catalogDirs = readdirSync(TEAMS_DIR, { withFileTypes: true })
  .filter((entry) => entry.isDirectory() && entry.name !== 'core' && entry.name !== '__tests__')
  .map((entry) => entry.name)
  .filter((name) => existsSync(join(TEAMS_DIR, name, 'catalog.ts')));

describe('every catalog.ts on disk is registered', () => {
  for (const dir of catalogDirs) {
    it(`${dir} has a registered catalog`, () => {
      expect(getTeamCatalog(dir)).toBeDefined();
    });
  }

  it('registers each catalog under a key matching its own teamId', () => {
    for (const { catalog } of getAllTeamCatalogs()) {
      expect(getTeamCatalog(catalog.teamId)).toBe(catalog);
    }
  });
});

const rowId = (row: { teamId: string; slug: string }) => `${row.teamId}-${row.slug}`;
const byId = <T extends { teamId: string; slug: string; id?: string }>(rows: T[]) =>
  [...rows].sort((a, b) => rowId(a).localeCompare(rowId(b))).map(({ id: _id, ...row }) => row);

// A converted team's accent pairs live only in its catalog. A hand-written pair left behind
// under the same id would be silently overridden by the catalog spread, so check the
// hand-written map itself rather than the merged one.
// A kit's stored primary is the dot fill, so it must be the colour the jersey is drawn in.
describe('kit colors follow the jersey art', () => {
  it("stores each design's jersey body colour as its primary", () => {
    const mismatched: string[] = [];
    for (const { catalog, parts } of getAllTeamCatalogs()) {
      for (const design of catalog.designs) {
        const jersey = parts.jerseys[design.jersey];
        const body = jersey ? parts.palette[jersey.base] : undefined;
        if (body?.toLowerCase() !== design.colors.primary.toLowerCase()) {
          mismatched.push(`${design.id}: art ${body}, primary ${design.colors.primary}`);
        }
      }
    }
    expect(mismatched).toEqual([]);
  });
});

describe('no leftover hand-written accents for a converted team', () => {
  it('has no hand-written key belonging to a registered team', () => {
    const prefixes = getAllTeamCatalogs().map(({ catalog }) => `${catalog.teamId}-`);
    const leftovers = Object.keys(HAND_ACCENTS).filter((id) =>
      prefixes.some((prefix) => id.startsWith(prefix))
    );
    expect(leftovers).toEqual([]);
  });
});

describe('pants branding in catalog combinations', () => {
  it('places sleeve marks below shoulder graphics for every outlier combination', () => {
    const outliers: Record<string, string[]> = {
      bengals: ['home', 'away', 'orange-alt', 'color-rush'],
      chargers: ['home', 'away', 'powder-blue', 'charger-power', 'super-chargers'],
      rams: ['home', 'away', 'rivalries-2025'],
    };
    for (const { catalog } of getAllTeamCatalogs()) {
      for (const design of catalog.designs) {
        const lower = outliers[catalog.teamId]?.includes(design.slug) ?? false;
        const middle = catalog.teamId === 'rams' && design.slug === 'rivalries-2025';
        expect(design.sleeveNikePlacement, `${catalog.teamId}/${design.slug}`).toBe(
          middle ? 'middle' : lower ? 'lower' : undefined
        );
        if (!lower) continue;
        for (const [index, combination] of design.combinations.entries()) {
          const key =
            index === 0
              ? (design.constructionKey ?? design.slug)
              : combinationKitKey(design, combination);
          const marks = (getTeamUniformDefinition(catalog.teamId)?.kits[key].layers ?? []).filter(
            (layer) => layer.id.includes('-sleeve-nike-')
          );
          expect(marks, `${catalog.teamId}/${key}`).toHaveLength(2);
          for (const mark of marks) {
            const box = boundsOf(mark.d);
            expect(box[1]).toBeGreaterThan(middle ? 476 : 526);
            expect(box[3]).toBeLessThan(middle ? 510 : 560);
          }
        }
      }
    }
  });
  it('provides one sleeve mark per side on every present-day combination', () => {
    for (const { catalog } of getAllTeamCatalogs()) {
      for (const design of catalog.designs) {
        if (
          design.periods.at(-1)?.to !== undefined ||
          design.slug === '1923-throwback' ||
          (catalog.teamId === 'eagles' && design.slug === 'kelly-green')
        )
          continue;
        const definition = getTeamUniformDefinition(catalog.teamId);
        for (const [index, combination] of design.combinations.entries()) {
          const key =
            index === 0
              ? (design.constructionKey ?? design.slug)
              : combinationKitKey(design, combination);
          const layers = definition?.kits[key].layers ?? [];
          for (const side of ['sleeve-left', 'sleeve-right']) {
            expect(
              layers.filter((layer) => layer.surface === side && layer.id.includes('nike')),
              `${catalog.teamId}/${key}/${side}`
            ).toHaveLength(1);
          }
          expect(
            layers.filter(
              (layer) => layer.surface === 'collar' && layer.id.endsWith('nfl-shield-0')
            ),
            `${catalog.teamId}/${key}/collar`
          ).toHaveLength(1);
        }
      }
    }
  });
  it('keeps original historical constructions free of modern equipment marks', () => {
    for (const [team, key] of [
      ['packers', '1923-throwback'],
      ['eagles', 'kelly-green-original'],
    ]) {
      const layers = getTeamUniformDefinition(team)?.kits[key].layers ?? [];
      expect(layers.filter((layer) => /nike|nfl-shield/.test(layer.id))).toEqual([]);
    }
  });
  it('brands every current pants combination except the leather construction', () => {
    for (const { catalog } of getAllTeamCatalogs()) {
      for (const design of catalog.designs) {
        if (
          design.periods.at(-1)?.to !== undefined ||
          design.slug === '1923-throwback' ||
          (catalog.teamId === 'eagles' && design.slug === 'kelly-green')
        )
          continue;
        for (const combination of design.combinations) {
          expect(
            combination.pantsNike,
            `${catalog.teamId}/${design.slug}/${combination.key}`
          ).toBeDefined();
        }
      }
    }
  });

  it('keeps pants colors explicit and leaves the leather construction unbranded', () => {
    const panthers = getTeamCatalog('panthers');
    const packers = getTeamCatalog('packers');
    expect(panthers).toBeDefined();
    expect(packers).toBeDefined();
    if (!panthers || !packers) return;
    const kits = catalogKits(panthers);
    expect(kits.home.pantsNike).toBe('white');
    expect(kits['home--blue-pants'].pantsNike).toBe('black');
    const greenBay = catalogKits(packers);
    expect(greenBay['winter-warning'].pantsNike).toBe('green');
    expect(greenBay['1923-throwback'].pantsNike).toBeUndefined();
  });
});

describe('registered team catalogs', () => {
  const registered = getAllTeamCatalogs();

  it('includes the Seahawks, the Bears, the Broncos, the Chargers, the Colts and the Jets', () => {
    expect(getTeamCatalog('seahawks')?.teamId).toBe('seahawks');
    expect(getTeamCatalog('bears')?.teamId).toBe('bears');
    expect(getTeamCatalog('broncos')?.teamId).toBe('broncos');
    expect(getTeamCatalog('chargers')?.teamId).toBe('chargers');
    expect(getTeamCatalog('colts')?.teamId).toBe('colts');
    expect(getTeamCatalog('chiefs')?.teamId).toBe('chiefs');
    expect(getTeamCatalog('bengals')?.teamId).toBe('bengals');
    expect(getTeamCatalog('49ers')?.teamId).toBe('49ers');
    expect(getTeamCatalog('jets')?.teamId).toBe('jets');
    expect(getTeamCatalog('buccaneers')?.teamId).toBe('buccaneers');
  });

  for (const { catalog, parts } of registered) {
    describe(catalog.teamId, () => {
      it('validates', () => {
        expect(validateCatalog(catalog, parts)).toEqual([]);
      });

      it('owns every archive row of its team', () => {
        const archived = UNIFORMS.filter((row) => row.teamId === catalog.teamId);
        expect(byId(archived)).toEqual(byId(catalogRows(catalog)));
      });

      it('owns its legacy accent pairs', () => {
        for (const [id, pair] of Object.entries(catalogAccents(catalog))) {
          expect(LEGACY_ACCENTS[id], id).toEqual(pair);
        }
      });

      it('registers exactly the catalog kits', () => {
        expect(parts.kits).toEqual(catalogKits(catalog));
      });
    });
  }
});

// Pins the catalog to the rows, accents and kits the Seahawks had before the catalog existed.
describe('Seahawks catalog conversion', () => {
  const catalog = getTeamCatalog('seahawks');
  if (!catalog) throw new Error('Seahawks catalog is not registered');

  it('reproduces the archived rows', () => {
    expect(byId(catalogRows(catalog))).toEqual(
      byId([
        {
          teamId: 'seahawks',
          slug: 'home',
          constructionKey: 'home',
          kind: 'home',
          name: 'Home',
          yearStart: 2012,
          yearEnd: null,
          isCurrent: true,
          colors: { primary: '#24293C', secondary: '#69BE28', accent: '#A5ACAF' },
        },
        {
          teamId: 'seahawks',
          slug: '1976-throwback',
          constructionKey: '1976-throwback',
          kind: 'throwback',
          name: 'Throwback',
          yearStart: 2023,
          yearEnd: null,
          isCurrent: true,
          colors: { primary: '#0248B3', secondary: '#0E8329', accent: '#A7B0BA' },
        },
        {
          teamId: 'seahawks',
          slug: 'away',
          constructionKey: 'away',
          kind: 'away',
          name: 'Away',
          yearStart: 2012,
          yearEnd: null,
          isCurrent: true,
          colors: { primary: '#FFFFFF', secondary: '#002244', accent: '#69BE28' },
        },
        {
          teamId: 'seahawks',
          slug: 'rivalries-2025',
          constructionKey: 'rivalries-2025',
          kind: 'alternate',
          name: 'Rivalries',
          yearStart: 2025,
          yearEnd: null,
          isCurrent: true,
          colors: { primary: '#C6D3DC', secondary: '#002244', accent: '#29594C' },
        },
        {
          teamId: 'seahawks',
          slug: 'color-rush',
          constructionKey: 'color-rush',
          kind: 'color-rush',
          name: 'Color Rush',
          yearStart: 2016,
          yearEnd: null,
          isCurrent: true,
          colors: { primary: '#B6FF3E', secondary: '#002244', accent: '#FFFFFF' },
        },
      ])
    );
  });

  it('reproduces the frozen legacy accents', () => {
    expect(catalogAccents(catalog)).toEqual({
      'seahawks-home-2012': { uiAccent: '#69BE28', onAccent: '#0a0e1a' },
      'seahawks-1976-throwback-1976': { uiAccent: '#3DB06A', onAccent: '#0a0e1a' },
      'seahawks-away-2012': { uiAccent: '#69BE28', onAccent: '#0a0e1a' },
      'seahawks-rivalries-2025-2025': { uiAccent: '#AFB3B5', onAccent: '#0a0e1a' },
      'seahawks-color-rush-2016': { uiAccent: '#B6FF3E', onAccent: '#15161a' },
    });
  });

  it('reproduces the kit map', () => {
    expect(pairings(catalog)).toEqual({
      home: { helmet: 'navy-hawk', jersey: 'navy', pants: 'navy', socks: 'navy' },
      'home--grey-pants': { helmet: 'navy-hawk', jersey: 'navy', pants: 'grey', socks: 'navy' },
      away: { helmet: 'navy-hawk', jersey: 'white', pants: 'white-plain', socks: 'navy' },
      'away--grey-pants': { helmet: 'navy-hawk', jersey: 'white', pants: 'grey', socks: 'navy' },
      'away--grey-pants-white-socks': {
        helmet: 'navy-hawk',
        jersey: 'white',
        pants: 'grey',
        socks: 'white',
      },
      'away--navy-pants': { helmet: 'navy-hawk', jersey: 'white', pants: 'navy', socks: 'navy' },
      'away--navy-pants-white-socks': {
        helmet: 'navy-hawk',
        jersey: 'white',
        pants: 'navy',
        socks: 'white',
      },
      'away--white-socks': {
        helmet: 'navy-hawk',
        jersey: 'white',
        pants: 'white-plain',
        socks: 'white',
      },
      'color-rush': {
        helmet: 'navy-hawk',
        jersey: 'action-green',
        pants: 'action-green',
        socks: 'green',
      },
      'color-rush--navy-pants': {
        helmet: 'navy-hawk',
        jersey: 'action-green',
        pants: 'navy',
        socks: 'navy',
      },
      '1976-throwback': { helmet: 'throwback-silver', jersey: 'throwback', pants: 'throwback' },
      'rivalries-2025': {
        helmet: 'teal-hawk',
        jersey: 'rivalries-silver',
        pants: 'rivalries-silver',
        socks: 'navy',
      },
    });
  });
});

// Pins the catalog to the rows and accents the Bears had before the catalog existed.
describe('Bears catalog conversion', () => {
  const catalog = getTeamCatalog('bears');
  if (!catalog) throw new Error('Bears catalog is not registered');

  it('reproduces the archived rows', () => {
    expect(byId(catalogRows(catalog))).toEqual(
      byId([
        {
          teamId: 'bears',
          slug: 'home',
          constructionKey: 'home',
          kind: 'home',
          name: 'Home',
          yearStart: 2012,
          yearEnd: null,
          isCurrent: true,
          colors: { primary: '#0B162A', secondary: '#C83803', accent: '#C83803' },
        },
        {
          teamId: 'bears',
          slug: 'away',
          constructionKey: 'away',
          kind: 'away',
          name: 'Away',
          yearStart: 2012,
          yearEnd: null,
          isCurrent: true,
          colors: { primary: '#FFFFFF', secondary: '#0B162A', accent: '#C83803' },
        },
        {
          teamId: 'bears',
          slug: 'orange-alternate',
          constructionKey: 'orange-alternate',
          kind: 'alternate',
          name: 'Orange Alternate',
          yearStart: 2018,
          yearEnd: null,
          isCurrent: true,
          colors: { primary: '#C83803', secondary: '#0B162A', accent: '#FFFFFF' },
        },
        {
          teamId: 'bears',
          slug: 'rivalries-2026',
          constructionKey: 'rivalries-2026',
          kind: 'alternate',
          name: 'Rivalries',
          yearStart: 2026,
          yearEnd: null,
          isCurrent: true,
          colors: { primary: '#0B162A', secondary: '#C83803', accent: '#FFFFFF' },
        },
      ])
    );
  });

  it('reproduces the frozen legacy accents', () => {
    expect(catalogAccents(catalog)).toEqual({
      'bears-home-2012': { uiAccent: '#FF6A33', onAccent: '#0a0e1a' },
      'bears-away-2012': { uiAccent: '#FF6A33', onAccent: '#0a0e1a' },
      'bears-orange-alternate-2005': { uiAccent: '#FF6A33', onAccent: '#0a0e1a' },
      'bears-rivalries-2026': { uiAccent: '#FF6A33', onAccent: '#0a0e1a' },
    });
  });

  it('pairs the home and away jerseys with white hooped socks, and adds white and orange pants', () => {
    expect(pairings(catalog)).toEqual({
      home: { helmet: 'navy-c', jersey: 'navy', pants: 'navy', socks: 'white' },
      'home--white-pants': { helmet: 'navy-c', jersey: 'navy', pants: 'white', socks: 'navy' },
      away: { helmet: 'navy-c', jersey: 'white', pants: 'navy', socks: 'white' },
      'orange-alternate': { helmet: 'orange-c', jersey: 'orange', pants: 'white', socks: 'orange' },
      'orange-alternate--navy-helmet': {
        helmet: 'navy-c',
        jersey: 'orange',
        pants: 'white',
        socks: 'navy',
      },
      'rivalries-2026': {
        helmet: 'orange-c',
        jersey: 'rivalries',
        pants: 'orange',
        socks: 'rivalries',
      },
    });
  });
});

// Pins the catalog to the rows and accents the Broncos had before the catalog existed.
describe('Broncos catalog conversion', () => {
  const catalog = getTeamCatalog('broncos');
  if (!catalog) throw new Error('Broncos catalog is not registered');

  it('reproduces the archived rows', () => {
    expect(byId(catalogRows(catalog))).toEqual(
      byId([
        {
          teamId: 'broncos',
          slug: 'home',
          constructionKey: 'home',
          kind: 'home',
          name: 'Home',
          yearStart: 2024,
          yearEnd: null,
          isCurrent: true,
          colors: { primary: '#FB4F14', secondary: '#002244', accent: '#002244' },
        },
        {
          teamId: 'broncos',
          slug: 'away',
          constructionKey: 'away',
          kind: 'away',
          name: 'Away',
          yearStart: 2024,
          yearEnd: null,
          isCurrent: true,
          colors: { primary: '#FFFFFF', secondary: '#FB4F14', accent: '#002244' },
        },
        {
          teamId: 'broncos',
          slug: 'orange-alt',
          constructionKey: 'orange-alt',
          kind: 'alternate',
          name: 'Orange Alternate',
          yearStart: 2024,
          yearEnd: null,
          isCurrent: true,
          colors: { primary: '#FB4F14', secondary: '#002244', accent: '#FFFFFF' },
        },
        {
          teamId: 'broncos',
          slug: 'orange-crush',
          constructionKey: 'orange-crush',
          kind: 'throwback',
          name: 'Orange Crush',
          yearStart: 1968,
          yearEnd: 1996,
          isCurrent: false,
          colors: { primary: '#FA4616', secondary: '#001489', accent: '#FFFFFF' },
        },
      ])
    );
  });

  it('reproduces the frozen legacy accents', () => {
    expect(catalogAccents(catalog)).toEqual({
      'broncos-home-2024': { uiAccent: '#FF6A33', onAccent: '#0a0e1a' },
      'broncos-away-2024': { uiAccent: '#FF6A33', onAccent: '#0a0e1a' },
      'broncos-orange-alt-2024': { uiAccent: '#FF6A33', onAccent: '#0a0e1a' },
      'broncos-orange-crush-1968': { uiAccent: '#FA4616', onAccent: '#0a0e1a' },
    });
  });

  it('gives every kit its socks and adds the worn pants and socks pairings', () => {
    const modern = { helmet: 'navy-horse' };
    expect(pairings(catalog)).toEqual({
      home: { ...modern, jersey: 'orange', pants: 'orange', socks: 'white' },
      'home--navy-socks': { ...modern, jersey: 'orange', pants: 'orange', socks: 'navy' },
      away: { ...modern, jersey: 'white', pants: 'white', socks: 'white' },
      'away--navy-socks': { ...modern, jersey: 'white', pants: 'white', socks: 'navy' },
      'away--navy-pants': { ...modern, jersey: 'white', pants: 'navy', socks: 'navy' },
      'away--navy-pants-white-socks': { ...modern, jersey: 'white', pants: 'navy', socks: 'white' },
      'away--orange-pants': { ...modern, jersey: 'white', pants: 'orange', socks: 'white' },
      'orange-alt': { ...modern, jersey: 'orange', pants: 'white', socks: 'navy' },
      'orange-alt--orange-socks': { ...modern, jersey: 'orange', pants: 'white', socks: 'orange' },
      'orange-alt--white-socks': { ...modern, jersey: 'orange', pants: 'white', socks: 'white' },
      'orange-crush': { helmet: 'royal-d', jersey: 'crush', pants: 'white', socks: 'crush' },
    });
  });
});

// Pins the catalog to the rows and accents the Chargers had before the catalog existed.
describe('Chargers catalog conversion', () => {
  const catalog = getTeamCatalog('chargers');
  if (!catalog) throw new Error('Chargers catalog is not registered');

  it('reproduces the archived rows', () => {
    const row = (
      slug: string,
      kind: string,
      name: string,
      yearStart: number,
      colors: { primary: string; secondary: string; accent: string }
    ) => ({
      teamId: 'chargers',
      slug,
      constructionKey: slug,
      kind,
      name,
      yearStart,
      yearEnd: null,
      isCurrent: true,
      colors,
    });
    expect(byId(catalogRows(catalog))).toEqual(
      byId([
        row('home', 'home', 'Home', 2020, {
          primary: '#0080C6',
          secondary: '#FFC20E',
          accent: '#FFC20E',
        }),
        row('away', 'away', 'Away', 2020, {
          primary: '#FFFFFF',
          secondary: '#0080C6',
          accent: '#FFC20E',
        }),
        row('powder-blue', 'alternate', 'Powder Blue', 2020, {
          primary: '#0080C6',
          secondary: '#FFC20E',
          accent: '#FFFFFF',
        }),
        row('charger-power', 'alternate', 'Charger Power', 2025, {
          primary: '#FFC20E',
          secondary: '#0080C6',
          accent: '#FFFFFF',
        }),
        row('super-chargers', 'alternate', 'Super Chargers', 2025, {
          primary: '#002244',
          secondary: '#FFC20E',
          accent: '#FFFFFF',
        }),
      ])
    );
  });

  it('reproduces the frozen legacy accents', () => {
    expect(catalogAccents(catalog)).toEqual({
      'chargers-home-2020': { uiAccent: '#36A7E0', onAccent: '#0a0e1a' },
      'chargers-away-2020': { uiAccent: '#36A7E0', onAccent: '#0a0e1a' },
      'chargers-powder-blue-1960': { uiAccent: '#36A7E0', onAccent: '#0a0e1a' },
      'chargers-charger-power-2025': { uiAccent: '#FFC20E', onAccent: '#0a0e1a' },
      'chargers-super-chargers-2025': { uiAccent: '#FFC20E', onAccent: '#0a0e1a' },
    });
  });

  it('pairs every kit with its socks and registers the worn pants and socks pairings', () => {
    const white = { helmet: 'white' };
    expect(pairings(catalog)).toEqual({
      home: { ...white, jersey: 'powder', pants: 'gold', socks: 'powder' },
      'home--white-pants': { ...white, jersey: 'powder', pants: 'white', socks: 'powder' },
      'home--powder-pants': { ...white, jersey: 'powder', pants: 'powder', socks: 'white' },
      'home--powder-out': { ...white, jersey: 'powder', pants: 'powder', socks: 'powder' },
      away: { ...white, jersey: 'white', pants: 'gold', socks: 'powder' },
      'away--white-pants': { ...white, jersey: 'white', pants: 'white', socks: 'powder' },
      'away--powder-pants': { ...white, jersey: 'white', pants: 'powder', socks: 'white' },
      'away--powder-out': { ...white, jersey: 'white', pants: 'powder', socks: 'powder' },
      'away--white-out': { ...white, jersey: 'white', pants: 'white', socks: 'white' },
      'powder-blue': { ...white, jersey: 'powder', pants: 'gold', socks: 'powder' },
      'charger-power': { ...white, jersey: 'gold', pants: 'gold', socks: 'gold' },
      'super-chargers': { helmet: 'navy', jersey: 'navy', pants: 'navy', socks: 'navy' },
    });
  });
});

// Pins the catalog to the rows and accents the Colts had before the catalog existed.
describe('Colts catalog conversion', () => {
  const catalog = getTeamCatalog('colts');
  if (!catalog) throw new Error('Colts catalog is not registered');

  it('reproduces the archived rows', () => {
    expect(byId(catalogRows(catalog))).toEqual(
      byId([
        {
          teamId: 'colts',
          slug: 'home',
          constructionKey: 'home',
          kind: 'home',
          name: 'Home',
          yearStart: 2020,
          yearEnd: null,
          isCurrent: true,
          colors: { primary: '#002C5F', secondary: '#A2AAAD', accent: '#A2AAAD' },
        },
        {
          teamId: 'colts',
          slug: 'away',
          constructionKey: 'away',
          kind: 'away',
          name: 'Away',
          yearStart: 2020,
          yearEnd: null,
          isCurrent: true,
          colors: { primary: '#FFFFFF', secondary: '#002C5F', accent: '#A2AAAD' },
        },
        {
          teamId: 'colts',
          slug: 'indiana-nights',
          constructionKey: 'indiana-nights',
          kind: 'alternate',
          name: 'Indiana Nights',
          yearStart: 2023,
          yearEnd: null,
          isCurrent: true,
          colors: { primary: '#002C5F', secondary: '#000000', accent: '#FFFFFF' },
        },
        {
          teamId: 'colts',
          slug: 'rivalries-2026',
          constructionKey: 'rivalries-2026',
          kind: 'alternate',
          name: 'Rivalries',
          yearStart: 2026,
          yearEnd: null,
          isCurrent: true,
          colors: { primary: '#424147', secondary: '#0F3A77', accent: '#FFFFFF' },
        },
      ])
    );
  });

  it('reproduces the frozen legacy accents', () => {
    expect(catalogAccents(catalog)).toEqual({
      'colts-home-2004': { uiAccent: '#A2AAAD', onAccent: '#0a0e1a' },
      'colts-away-2004': { uiAccent: '#A2AAAD', onAccent: '#0a0e1a' },
      'colts-indiana-nights-2023': { uiAccent: '#A2AAAD', onAccent: '#0a0e1a' },
      'colts-rivalries-2026': { uiAccent: '#A2AAAD', onAccent: '#0a0e1a' },
    });
  });

  it('pairs each jersey with its worn helmet, pants and socks', () => {
    expect(pairings(catalog)).toEqual({
      home: { helmet: 'white-horseshoe', jersey: 'navy', pants: 'white', socks: 'navy' },
      away: { helmet: 'white-horseshoe', jersey: 'white', pants: 'white', socks: 'white' },
      'indiana-nights': {
        helmet: 'indiana-nights',
        jersey: 'indiana-nights',
        pants: 'navy',
        socks: 'navy',
      },
      'rivalries-2026': {
        helmet: 'rivalries',
        jersey: 'rivalries',
        pants: 'anthracite',
        socks: 'black',
      },
    });
  });
});

// Pins the catalog to the rows and accents the Jets had before the catalog existed.
describe('Jets catalog conversion', () => {
  const catalog = getTeamCatalog('jets');
  if (!catalog) throw new Error('Jets catalog is not registered');

  const row = (
    slug: string,
    kind: 'home' | 'away' | 'alternate',
    name: string,
    yearStart: number,
    colors: { primary: string; secondary: string; accent: string }
  ) => ({
    teamId: 'jets',
    slug,
    constructionKey: slug,
    kind,
    name,
    yearStart,
    yearEnd: null,
    isCurrent: true,
    colors,
  });

  it('reproduces the archived rows', () => {
    expect(byId(catalogRows(catalog))).toEqual(
      byId([
        row('home', 'home', 'Home', 2024, {
          primary: '#125740',
          secondary: '#FFFFFF',
          accent: '#FFFFFF',
        }),
        row('away', 'away', 'Away', 2023, {
          primary: '#FFFFFF',
          secondary: '#125740',
          accent: '#125740',
        }),
        row('rivalries-2025', 'alternate', 'Rivalries', 2025, {
          primary: '#454A3E',
          secondary: '#000000',
          accent: '#B4B8B0',
        }),
        row('black-alt', 'alternate', 'Black Alternate', 2024, {
          primary: '#000000',
          secondary: '#125740',
          accent: '#FFFFFF',
        }),
      ])
    );
  });

  it('reproduces the frozen legacy accents', () => {
    const pair = { uiAccent: '#4CC38A', onAccent: '#0a0e1a' };
    expect(catalogAccents(catalog)).toEqual({
      'jets-home-2024': pair,
      'jets-away-2024': pair,
      'jets-rivalries-2025-2025': pair,
      'jets-black-alt-2024': pair,
    });
  });

  it("registers each design's own kit with its helmet, pants and socks", () => {
    const kits = pairings(catalog);
    expect(kits.home).toEqual({ helmet: 'green', jersey: 'green', pants: 'green', socks: 'green' });
    expect(kits.away).toEqual({ helmet: 'green', jersey: 'white', pants: 'white', socks: 'white' });
    expect(kits['rivalries-2025']).toEqual({
      helmet: 'riv-black',
      jersey: 'riv',
      pants: 'riv',
      socks: 'black',
    });
    expect(kits['black-alt']).toEqual({
      helmet: 'black',
      jersey: 'black',
      pants: 'black',
      socks: 'black',
    });
  });
});

// Pins the catalog to the rows and accents the 49ers had before the catalog existed.
describe('49ers catalog conversion', () => {
  const catalog = getTeamCatalog('49ers');
  if (!catalog) throw new Error('49ers catalog is not registered');

  it('reproduces the archived rows', () => {
    const row = (
      slug: string,
      kind: 'home' | 'away' | 'alternate' | 'throwback',
      name: string,
      yearStart: number,
      colors: { primary: string; secondary: string; accent: string }
    ) => ({
      teamId: '49ers',
      slug,
      constructionKey: slug,
      kind,
      name,
      yearStart,
      yearEnd: null,
      isCurrent: true,
      colors,
    });
    expect(byId(catalogRows(catalog))).toEqual(
      byId([
        row('home', 'home', 'Home', 2022, {
          primary: '#AA0000',
          secondary: '#B3995D',
          accent: '#B3995D',
        }),
        row('away', 'away', 'Away', 2022, {
          primary: '#FFFFFF',
          secondary: '#AA0000',
          accent: '#B3995D',
        }),
        row('rivalries-2025', 'alternate', 'Rivalries', 2025, {
          primary: '#101820',
          secondary: '#B3995D',
          accent: '#AA0000',
        }),
        row('white-throwback', 'throwback', 'White Throwback', 2018, {
          primary: '#FFFFFF',
          secondary: '#AA0000',
          accent: '#B3995D',
        }),
        row('red-throwback', 'throwback', 'Red Throwback', 2021, {
          primary: '#AA0000',
          secondary: '#FFFFFF',
          accent: '#B3995D',
        }),
      ])
    );
  });

  it('reproduces the frozen legacy accents', () => {
    expect(catalogAccents(catalog)).toEqual({
      '49ers-home-2022': { uiAccent: '#FF4D4D', onAccent: '#0a0e1a' },
      '49ers-away-2022': { uiAccent: '#FF4D4D', onAccent: '#0a0e1a' },
      '49ers-rivalries-2025-2025': { uiAccent: '#B3995D', onAccent: '#0a0e1a' },
      '49ers-white-throwback-2018': { uiAccent: '#FF4D4D', onAccent: '#0a0e1a' },
      '49ers-red-throwback-2021': { uiAccent: '#FF4D4D', onAccent: '#0a0e1a' },
    });
  });

  it('pairs each jersey with its helmet, pants and red socks', () => {
    expect(pairings(catalog)).toEqual({
      home: { helmet: 'gold', jersey: 'red', pants: 'gold', socks: 'red' },
      away: { helmet: 'gold', jersey: 'white', pants: 'gold', socks: 'red' },
      'away--white-socks': { helmet: 'gold', jersey: 'white', pants: 'gold', socks: 'white' },
      'rivalries-2025': { helmet: 'black', jersey: 'black', pants: 'black', socks: 'red' },
      'white-throwback': {
        helmet: 'throwback-gold',
        jersey: 'throwback-white',
        pants: 'white',
        socks: 'white',
      },
      'red-throwback': {
        helmet: 'throwback-gold',
        jersey: 'throwback-red',
        pants: 'white',
        socks: 'red',
      },
    });
  });
});

// Pins the catalog to the rows and accents the Bengals had before the catalog existed.
describe('Bengals catalog conversion', () => {
  const catalog = getTeamCatalog('bengals');
  if (!catalog) throw new Error('Bengals catalog is not registered');

  it('reproduces the archived rows', () => {
    const row = (
      slug: string,
      kind: UniformSeed['kind'],
      name: string,
      yearStart: number,
      yearEnd: number | null,
      colors: UniformSeed['colors']
    ): UniformSeed => ({
      id: `bengals-${slug}-${yearStart}`,
      teamId: 'bengals',
      slug,
      constructionKey: slug,
      kind,
      name,
      yearStart,
      yearEnd,
      isCurrent: yearEnd === null,
      colors,
    });
    expect(byId(catalogRows(catalog))).toEqual(
      byId([
        row('home', 'home', 'Home', 2021, null, {
          primary: '#000000',
          secondary: '#FB4F14',
          accent: '#FFFFFF',
        }),
        row('away', 'away', 'Away', 2021, null, {
          primary: '#FFFFFF',
          secondary: '#FB4F14',
          accent: '#FB4F14',
        }),
        row('orange-alt', 'alternate', 'Orange Alternate', 2021, null, {
          primary: '#FB4F14',
          secondary: '#000000',
          accent: '#FFFFFF',
        }),
        row('color-rush', 'color-rush', 'Color Rush', 2016, 2022, {
          primary: '#FFFFFF',
          secondary: '#000000',
          accent: '#000000',
        }),
      ])
    );
  });

  it('reproduces the frozen legacy accents', () => {
    const pair = { uiAccent: '#FF6A33', onAccent: '#0a0e1a' };
    expect(catalogAccents(catalog)).toEqual({
      'bengals-home-2021': pair,
      'bengals-away-2021': pair,
      'bengals-orange-alt-2021': pair,
      'bengals-color-rush-2016': pair,
    });
  });

  it('registers every kit on the orange helmet except the white-helmet away combination', () => {
    const kits = pairings(catalog);
    const white = Object.keys(kits).filter((key) => kits[key].helmet !== 'orange');
    expect(white).toEqual(['away--white-bengal']);
    expect(kits['away--white-bengal']).toEqual({
      helmet: 'white',
      jersey: 'white',
      pants: 'white',
      socks: 'white',
    });
    expect(kits['color-rush']).toEqual({
      helmet: 'orange',
      jersey: 'color-rush',
      pants: 'white-claws',
      socks: 'white',
    });
  });
});

// Pins the catalog to the rows and accents the Buccaneers had before the catalog existed.
describe('Buccaneers catalog conversion', () => {
  const catalog = getTeamCatalog('buccaneers');
  if (!catalog) throw new Error('Buccaneers catalog is not registered');

  it('reproduces the archived rows', () => {
    const row = (
      slug: string,
      kind: UniformSeed['kind'],
      name: string,
      yearStart: number,
      colors: UniformSeed['colors']
    ): UniformSeed => ({
      id: `buccaneers-${slug}-${yearStart}`,
      teamId: 'buccaneers',
      slug,
      constructionKey: slug,
      kind,
      name,
      yearStart,
      yearEnd: null,
      isCurrent: true,
      colors,
    });
    expect(byId(catalogRows(catalog))).toEqual(
      byId([
        row('home', 'home', 'Home', 2020, {
          primary: '#D50A0A',
          secondary: '#34302B',
          accent: '#FF7900',
        }),
        row('away', 'away', 'Away', 2020, {
          primary: '#FFFFFF',
          secondary: '#D50A0A',
          accent: '#34302B',
        }),
        row('creamsicle', 'throwback', 'Creamsicle', 2023, {
          primary: '#FF8200',
          secondary: '#C8102E',
          accent: '#FFFFFF',
        }),
        {
          ...row('pewter', 'alternate', 'All-Pewter', 2026, {
            primary: '#34302B',
            secondary: '#D50A0A',
            accent: '#FFFFFF',
          }),
          id: 'buccaneers-pewter-2020',
        },
      ])
    );
  });

  it('reproduces the frozen legacy accents', () => {
    expect(catalogAccents(catalog)).toEqual({
      'buccaneers-home-2020': { uiAccent: '#FF4D4D', onAccent: '#0a0e1a' },
      'buccaneers-away-2020': { uiAccent: '#FF4D4D', onAccent: '#0a0e1a' },
      'buccaneers-creamsicle-1976': { uiAccent: '#FF8200', onAccent: '#0a0e1a' },
      'buccaneers-pewter-2020': { uiAccent: '#FF4D4D', onAccent: '#0a0e1a' },
    });
  });

  it('registers the worn pants pairings with their socks', () => {
    const flag = { helmet: 'pewter-flag' };
    expect(pairings(catalog)).toEqual({
      home: { ...flag, jersey: 'red', pants: 'white', socks: 'black' },
      'home--pewter-pants': { ...flag, jersey: 'red', pants: 'pewter', socks: 'black' },
      away: { ...flag, jersey: 'white', pants: 'white', socks: 'black' },
      'away--pewter-pants': { ...flag, jersey: 'white', pants: 'pewter', socks: 'black' },
      creamsicle: {
        helmet: 'white',
        jersey: 'creamsicle',
        pants: 'creamsicle',
        socks: 'creamsicle',
      },
      pewter: { ...flag, jersey: 'pewter', pants: 'pewter', socks: 'pewter' },
    });
  });
});

// Pins the catalog to the rows and accents the Chiefs had before the catalog existed.
describe('Chiefs catalog conversion', () => {
  const catalog = getTeamCatalog('chiefs');
  if (!catalog) throw new Error('Chiefs catalog is not registered');

  it('reproduces the archived rows', () => {
    expect(byId(catalogRows(catalog))).toEqual(
      byId([
        {
          teamId: 'chiefs',
          slug: 'home',
          constructionKey: 'home',
          kind: 'home',
          name: 'Home',
          yearStart: 1963,
          yearEnd: null,
          isCurrent: true,
          colors: { primary: '#E31837', secondary: '#FFB81C', accent: '#FFB81C' },
        },
        {
          teamId: 'chiefs',
          slug: 'away',
          constructionKey: 'away',
          kind: 'away',
          name: 'Away',
          yearStart: 1963,
          yearEnd: null,
          isCurrent: true,
          colors: { primary: '#FFFFFF', secondary: '#E31837', accent: '#FFB81C' },
        },
      ])
    );
  });

  it('reproduces the frozen legacy accents', () => {
    expect(catalogAccents(catalog)).toEqual({
      'chiefs-home-1963': { uiAccent: '#FF4D5E', onAccent: '#0a0e1a' },
      'chiefs-away-1963': { uiAccent: '#FF4D5E', onAccent: '#0a0e1a' },
    });
  });

  it('keeps the away kit on white pants with red pants as the one extra', () => {
    expect(pairings(catalog)).toEqual({
      home: { helmet: 'red-arrowhead', jersey: 'red', pants: 'white', socks: 'red' },
      away: { helmet: 'red-arrowhead', jersey: 'white', pants: 'white', socks: 'white' },
      'away--red-pants': {
        helmet: 'red-arrowhead',
        jersey: 'white',
        pants: 'red',
        socks: 'white',
      },
    });
  });
});

// Pins the catalog to the rows and accents the Commanders had before the catalog existed.
describe('Commanders catalog conversion', () => {
  const catalog = getTeamCatalog('commanders');
  if (!catalog) throw new Error('Commanders catalog is not registered');

  it('reproduces the archived rows', () => {
    expect(
      byId(
        catalogRows(catalog).filter((row) =>
          ['home', 'away', 'red-alt', '70s-burgundy'].includes(row.slug)
        )
      )
    ).toEqual(
      byId([
        {
          teamId: 'commanders',
          slug: 'home',
          constructionKey: 'home',
          kind: 'home',
          name: 'Home',
          yearStart: 2022,
          yearEnd: 2025,
          isCurrent: false,
          colors: { primary: '#5A1414', secondary: '#FFB612', accent: '#FFB612' },
        },
        {
          teamId: 'commanders',
          slug: 'away',
          constructionKey: 'away',
          kind: 'away',
          name: 'Away',
          yearStart: 2022,
          yearEnd: 2025,
          isCurrent: false,
          colors: { primary: '#FFFFFF', secondary: '#5A1414', accent: '#FFB612' },
        },
        {
          teamId: 'commanders',
          slug: '70s-burgundy',
          constructionKey: '70s-burgundy',
          kind: 'throwback',
          name: '70s Burgundy',
          yearStart: 1972,
          yearEnd: 2019,
          isCurrent: false,
          colors: { primary: '#5A1414', secondary: '#FFB612', accent: '#FFFFFF' },
        },
      ])
    );
  });

  it('reproduces the frozen legacy accents', () => {
    expect(catalogAccents(catalog)).toMatchObject({
      'commanders-home-2022': { uiAccent: '#FFB612', onAccent: '#0a0e1a' },
      'commanders-away-2022': { uiAccent: '#FFB612', onAccent: '#0a0e1a' },
      'commanders-70s-burgundy-1972': { uiAccent: '#FFB612', onAccent: '#0a0e1a' },
    });
  });

  it('pairs each jersey with its cataloged pants and socks', () => {
    expect(pairings(catalog)).toMatchObject({
      home: { helmet: 'burgundy-2022', jersey: 'burgundy', pants: 'burgundy', socks: 'burgundy' },
      away: { helmet: 'burgundy-2022', jersey: 'white', pants: 'white', socks: 'burgundy' },
      '70s-burgundy': { helmet: 'burgundy', jersey: 'burgundy', pants: 'burgundy' },
    });
  });
});

// Pins the catalog to the rows and accents the Cowboys had before the catalog existed.
describe('Cowboys catalog conversion', () => {
  const catalog = getTeamCatalog('cowboys');
  if (!catalog) throw new Error('Cowboys catalog is not registered');

  it('reproduces the archived rows', () => {
    expect(byId(catalogRows(catalog))).toEqual(
      byId([
        {
          teamId: 'cowboys',
          slug: 'home',
          constructionKey: 'home',
          kind: 'home',
          name: 'Home',
          yearStart: 1996,
          yearEnd: null,
          isCurrent: true,
          colors: { primary: '#041E42', secondary: '#869397', accent: '#869397' },
        },
        {
          teamId: 'cowboys',
          slug: 'away',
          constructionKey: 'away',
          kind: 'away',
          name: 'Away',
          yearStart: 1964,
          yearEnd: null,
          isCurrent: true,
          colors: { primary: '#FFFFFF', secondary: '#003594', accent: '#869397' },
        },
      ])
    );
  });

  it('reproduces the frozen legacy accents', () => {
    expect(catalogAccents(catalog)).toEqual({
      'cowboys-home-1964': { uiAccent: '#869397', onAccent: '#0a0e1a' },
      'cowboys-away-1964': { uiAccent: '#869397', onAccent: '#0a0e1a' },
    });
  });

  it('pairs the navy jersey with silver or white helmets and the white jersey with silver-blue pants', () => {
    expect(pairings(catalog)).toEqual({
      home: { helmet: 'silver-star', jersey: 'navy', pants: 'white' },
      'home--white-helmet': {
        helmet: 'white-star',
        jersey: 'navy',
        pants: 'arctic',
        socks: 'white',
      },
      away: { helmet: 'silver-star', jersey: 'white', pants: 'silverBlue', socks: 'royal' },
    });
  });
});

// Pins the catalog to the rows and accents the Dolphins had before the catalog existed.
describe('Dolphins catalog conversion', () => {
  const catalog = getTeamCatalog('dolphins');
  if (!catalog) throw new Error('Dolphins catalog is not registered');

  const row = (
    slug: string,
    kind: 'home' | 'away' | 'alternate' | 'throwback',
    name: string,
    yearStart: number,
    colors: { primary: string; secondary: string; accent: string }
  ) => ({
    teamId: 'dolphins',
    slug,
    constructionKey: slug,
    kind,
    name,
    yearStart,
    yearEnd: null,
    isCurrent: true,
    colors,
  });

  it('reproduces the archived rows', () => {
    expect(byId(catalogRows(catalog))).toEqual(
      byId([
        row('home', 'home', 'Home', 2018, {
          primary: '#008E97',
          secondary: '#FC4C02',
          accent: '#FC4C02',
        }),
        row('away', 'away', 'Away', 2018, {
          primary: '#FFFFFF',
          secondary: '#008E97',
          accent: '#FC4C02',
        }),
        row('rivalries-2025', 'alternate', 'Rivalries', 2025, {
          primary: '#101820',
          secondary: '#008E97',
          accent: '#FC4C02',
        }),
        row('1972-throwback', 'throwback', '1972 Throwback', 2015, {
          primary: '#008E97',
          secondary: '#FC4C02',
          accent: '#FFFFFF',
        }),
      ])
    );
  });

  it('reproduces the frozen legacy accents', () => {
    const pair = { uiAccent: '#2DD4D4', onAccent: '#0a0e1a' };
    expect(catalogAccents(catalog)).toEqual({
      'dolphins-home-2018': pair,
      'dolphins-away-2018': pair,
      'dolphins-rivalries-2025-2025': pair,
      'dolphins-1972-throwback-1966': pair,
    });
  });

  it('registers one kit per verified pairing, the away white pants as an extra', () => {
    expect(pairings(catalog)).toEqual({
      home: { helmet: 'white', jersey: 'teal', pants: 'white', socks: 'teal' },
      away: { helmet: 'white', jersey: 'white', pants: 'teal', socks: 'teal' },
      'away--white-pants': { helmet: 'white', jersey: 'white', pants: 'white' },
      'rivalries-2025': { helmet: 'navy', jersey: 'navy', pants: 'navy' },
      '1972-throwback': {
        helmet: 'white1972',
        jersey: '1972',
        pants: 'white1972',
        socks: 'teal1972',
      },
    });
  });
});

// Pins the catalog to the rows and accents the Eagles had before the catalog existed.
describe('Eagles catalog conversion', () => {
  const catalog = getTeamCatalog('eagles');
  if (!catalog) throw new Error('Eagles catalog is not registered');

  it('reproduces the archived rows', () => {
    expect(byId(catalogRows(catalog))).toEqual(
      byId([
        {
          teamId: 'eagles',
          slug: 'home',
          constructionKey: 'home',
          kind: 'home',
          name: 'Home',
          yearStart: 1996,
          yearEnd: null,
          isCurrent: true,
          colors: { primary: '#004C54', secondary: '#A5ACAF', accent: '#A5ACAF' },
        },
        {
          teamId: 'eagles',
          slug: 'kelly-green',
          constructionKey: 'kelly-green-original',
          kind: 'throwback',
          name: 'Kelly Green',
          yearStart: 1987,
          yearEnd: 1995,
          isCurrent: false,
          colors: { primary: '#046A38', secondary: '#A5ACAF', accent: '#FFFFFF' },
        },
        {
          teamId: 'eagles',
          slug: 'kelly-green-modern',
          constructionKey: 'kelly-green-modern',
          kind: 'throwback',
          name: 'Kelly Green (Modern)',
          yearStart: 2023,
          yearEnd: null,
          isCurrent: true,
          colors: { primary: '#046A38', secondary: '#A5ACAF', accent: '#FFFFFF' },
        },
        {
          teamId: 'eagles',
          slug: 'away',
          constructionKey: 'away',
          kind: 'away',
          name: 'Away',
          yearStart: 1996,
          yearEnd: null,
          isCurrent: true,
          colors: { primary: '#FFFFFF', secondary: '#004C54', accent: '#A5ACAF' },
        },
        {
          teamId: 'eagles',
          slug: 'black-alt',
          constructionKey: 'black-alt',
          kind: 'alternate',
          name: 'Black Alternate',
          yearStart: 2003,
          yearEnd: null,
          isCurrent: true,
          colors: { primary: '#000000', secondary: '#004C54', accent: '#A5ACAF' },
        },
      ])
    );
  });

  it('reproduces the frozen legacy accents', () => {
    expect(catalogAccents(catalog)).toEqual({
      'eagles-home-1996': { uiAccent: '#2FA3A3', onAccent: '#0a0e1a' },
      'eagles-kelly-green-1987': { uiAccent: '#2BB673', onAccent: '#0a0e1a' },
      'eagles-kelly-green-modern-2023': { uiAccent: '#2BB673', onAccent: '#0a0e1a' },
      'eagles-away-1996': { uiAccent: '#2FA3A3', onAccent: '#0a0e1a' },
      'eagles-black-alt-2003': { uiAccent: '#2FA3A3', onAccent: '#0a0e1a' },
    });
  });

  it('pairs each jersey with its verified helmet, pants and socks', () => {
    expect(pairings(catalog)).toEqual({
      home: { helmet: 'green', jersey: 'green', pants: 'white', socks: 'white' },
      'kelly-green-original': { helmet: 'kelly', jersey: 'kelly-original', pants: 'kelly' },
      'kelly-green-modern': {
        helmet: 'kelly',
        jersey: 'kelly-modern',
        pants: 'silver',
        socks: 'kelly-hoops',
      },
      away: { helmet: 'green', jersey: 'white', pants: 'white', socks: 'white' },
      'away--green-pants': { helmet: 'green', jersey: 'white', pants: 'green', socks: 'white' },
      'away--black-pants': { helmet: 'green', jersey: 'white', pants: 'black', socks: 'white' },
      'black-alt': { helmet: 'black', jersey: 'black', pants: 'black' },
    });
  });
});

// A strict team's parts come only from its registered TeamSpec; the fixtures in team-spec.test.ts
// prove the checks themselves.
describe('strict teams', () => {
  const strictCatalogs = getAllTeamCatalogs().filter(
    (entry): entry is typeof entry & { strict: NonNullable<(typeof entry)['strict']> } =>
      entry.strict !== undefined
  );

  it('has a directory on disk for every strict team', () => {
    for (const { catalog } of strictCatalogs) {
      expect(existsSync(join(TEAMS_DIR, catalog.teamId))).toBe(true);
    }
  });

  for (const { catalog, parts, strict } of strictCatalogs) {
    describe(catalog.teamId, () => {
      it('expands to exactly the registered parts', () => {
        expect(expandTeamSpec(catalog.teamId, strict)).toEqual({
          helmets: parts.helmets,
          jerseys: parts.jerseys,
          pants: parts.pants,
          socks: parts.socks ?? {},
        });
      });

      it('draws no coordinate outside marks/', () => {
        expect(findCoordinateLiterals(join(TEAMS_DIR, catalog.teamId))).toEqual([]);
      });

      it('resolves every colour ref against its palette', () => {
        expect(findUnresolvedColors(expandTeamSpec(catalog.teamId, strict), parts.palette)).toEqual(
          []
        );
      });

      it('renders every archived kit identically twice', () => {
        const definition = getTeamUniformDefinition(catalog.teamId);
        for (const row of UNIFORMS.filter((r) => r.teamId === catalog.teamId)) {
          const id = rowId(row);
          const first = renderUniformThumbSVG(
            row.colors,
            id,
            definition,
            'full',
            row.constructionKey
          );
          const second = renderUniformThumbSVG(
            row.colors,
            id,
            definition,
            'full',
            row.constructionKey
          );
          expect(second).toBe(first);
        }
      });

      it('renders every extra combination kit key identically twice', () => {
        const definition = getTeamUniformDefinition(catalog.teamId);
        for (const design of catalog.designs) {
          const row = UNIFORMS.find((r) => r.teamId === catalog.teamId && r.slug === design.slug);
          if (!row) continue;
          const id = rowId(row);
          for (const combination of extraCombinations(design)) {
            const key = combinationKitKey(design, combination);
            const first = renderUniformThumbSVG(row.colors, id, definition, 'full', key);
            const second = renderUniformThumbSVG(row.colors, id, definition, 'full', key);
            expect(second).toBe(first);
          }
        }
      });
    });
  }
});

// Pins the catalog to the rows and accents the Falcons had before the catalog existed.
describe('Falcons catalog conversion', () => {
  const catalog = getTeamCatalog('falcons');
  if (!catalog) throw new Error('Falcons catalog is not registered');

  it('reproduces the archived rows', () => {
    expect(
      byId(
        catalogRows(catalog).filter((row) =>
          ['home', 'away', 'red-alt', '70s-burgundy'].includes(row.slug)
        )
      )
    ).toEqual(
      byId([
        {
          teamId: 'falcons',
          slug: 'home',
          constructionKey: 'home',
          kind: 'home',
          name: 'Home',
          yearStart: 2020,
          yearEnd: 2025,
          isCurrent: false,
          colors: { primary: '#000000', secondary: '#A71930', accent: '#A71930' },
        },
        {
          teamId: 'falcons',
          slug: 'away',
          constructionKey: 'away',
          kind: 'away',
          name: 'Away',
          yearStart: 2020,
          yearEnd: 2025,
          isCurrent: false,
          colors: { primary: '#FFFFFF', secondary: '#A71930', accent: '#A71930' },
        },
        {
          teamId: 'falcons',
          slug: 'red-alt',
          constructionKey: 'red-alt',
          kind: 'alternate',
          name: 'Red Alternate',
          yearStart: 2020,
          yearEnd: 2022,
          isCurrent: false,
          colors: { primary: '#A71930', secondary: '#000000', accent: '#FFFFFF' },
        },
      ])
    );
  });

  it('reproduces the frozen legacy accents', () => {
    expect(catalogAccents(catalog)).toMatchObject({
      'falcons-home-2020': { uiAccent: '#FF4D5E', onAccent: '#0a0e1a' },
      'falcons-away-2020': { uiAccent: '#FF4D5E', onAccent: '#0a0e1a' },
      'falcons-red-alt-2020': { uiAccent: '#FF4D5E', onAccent: '#0a0e1a' },
    });
  });

  it('pairs each jersey with its verified helmet, pants and socks', () => {
    expect(pairings(catalog)).toMatchObject({
      home: { helmet: 'black-falcon', jersey: 'black', pants: 'black', socks: 'black' },
      'home--white-pants': {
        helmet: 'black-falcon',
        jersey: 'black',
        pants: 'white',
        socks: 'black',
      },
      away: { helmet: 'black-falcon', jersey: 'white', pants: 'black', socks: 'black' },
      'away--white-pants': {
        helmet: 'black-falcon',
        jersey: 'white',
        pants: 'white',
        socks: 'white',
      },
      'red-alt': { helmet: 'black-falcon', jersey: 'red', pants: 'black', socks: 'black' },
    });
  });
});
