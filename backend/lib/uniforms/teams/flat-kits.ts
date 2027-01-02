import {
  combinationKitKey,
  designConstructionKey,
  type CatalogDesign,
  type Combination,
  type TeamCatalog,
} from './core/catalog';
import type { FlatKit } from './core/flat-figure';
import { BUCCANEERS_CATALOG } from './buccaneers/catalog';
import { buccaneersFlatKit } from './buccaneers/views/flat';
import { CARDINALS_CATALOG } from './cardinals/catalog';
import { cardinalsFlatKit } from './cardinals/views/flat';
import { CHIEFS_CATALOG } from './chiefs/catalog';
import { chiefsFlatKit } from './chiefs/views/flat';
import { CHARGERS_CATALOG } from './chargers/catalog';
import { chargersFlatKit } from './chargers/views/flat';
import { COLTS_CATALOG } from './colts/catalog';
import { coltsFlatKit } from './colts/views/flat';
import { BEARS_CATALOG } from './bears/catalog';
import { bearsFlatKit } from './bears/views/flat';
import { BENGALS_CATALOG } from './bengals/catalog';
import { BRONCOS_CATALOG } from './broncos/catalog';
import { broncosFlatKit } from './broncos/views/flat';
import { BROWNS_CATALOG } from './browns/catalog';
import { brownsFlatKit } from './browns/views/flat';
import { bengalsFlatKit } from './bengals/views/flat';
import { BILLS_CATALOG } from './bills/catalog';
import { billsFlatKit } from './bills/views/flat';
import { COMMANDERS_CATALOG } from './commanders/catalog';
import { commandersFlatKit } from './commanders/views/flat';
import { COWBOYS_CATALOG } from './cowboys/catalog';
import { cowboysFlatKit } from './cowboys/views/flat';
import { DOLPHINS_CATALOG } from './dolphins/catalog';
import { dolphinsFlatKit } from './dolphins/views/flat';
import { EAGLES_CATALOG } from './eagles/catalog';
import { eaglesFlatKit } from './eagles/views/flat';
import { FALCONS_CATALOG } from './falcons/catalog';
import { falconsFlatKit } from './falcons/views/flat';
import { GIANTS_CATALOG } from './giants/catalog';
import { giantsFlatKit } from './giants/views/flat';
import { SEAHAWKS_CATALOG } from './seahawks/catalog';
import { seahawksFlatKit } from './seahawks/views/flat';
import { NINERS_CATALOG } from './49ers/catalog';
import { ninersFlatKit } from './49ers/views/flat';

// Teams drawn with the flat figure. Every other team still renders on the shared mannequin.
const FLAT_TEAMS: ReadonlyArray<{
  catalog: TeamCatalog;
  kit: (design: CatalogDesign, combination: Combination) => FlatKit;
}> = [
  { catalog: FALCONS_CATALOG, kit: falconsFlatKit },
  { catalog: BILLS_CATALOG, kit: billsFlatKit },
  { catalog: COWBOYS_CATALOG, kit: cowboysFlatKit },
  { catalog: COLTS_CATALOG, kit: coltsFlatKit },
  { catalog: CHARGERS_CATALOG, kit: chargersFlatKit },
  { catalog: GIANTS_CATALOG, kit: giantsFlatKit },
  { catalog: SEAHAWKS_CATALOG, kit: seahawksFlatKit },
  { catalog: NINERS_CATALOG, kit: ninersFlatKit },
  { catalog: CARDINALS_CATALOG, kit: cardinalsFlatKit },
  { catalog: BEARS_CATALOG, kit: bearsFlatKit },
  { catalog: BENGALS_CATALOG, kit: bengalsFlatKit },
  { catalog: BRONCOS_CATALOG, kit: broncosFlatKit },
  { catalog: BROWNS_CATALOG, kit: brownsFlatKit },
  { catalog: BUCCANEERS_CATALOG, kit: buccaneersFlatKit },
  { catalog: CHIEFS_CATALOG, kit: chiefsFlatKit },
  { catalog: COMMANDERS_CATALOG, kit: commandersFlatKit },
  { catalog: DOLPHINS_CATALOG, kit: dolphinsFlatKit },
  { catalog: EAGLES_CATALOG, kit: eaglesFlatKit },
];

/** The flat kit for a catalog row and construction, or undefined for a mannequin team. */
export function flatKitFor(rowId: string, constructionKey?: string): FlatKit | undefined {
  for (const { catalog, kit } of FLAT_TEAMS) {
    const design = catalog.designs.find((entry) => entry.id === rowId);
    if (!design) continue;
    const combination =
      constructionKey === undefined || constructionKey === designConstructionKey(design)
        ? design.combinations[0]
        : design.combinations.find((entry) => combinationKitKey(design, entry) === constructionKey);
    if (!combination) throw new Error(`No flat ${rowId} combination for ${constructionKey}`);
    return kit(design, combination);
  }
  return undefined;
}

/** Catalog rows that render on the flat figure. */
export const FLAT_ROW_IDS: readonly string[] = FLAT_TEAMS.flatMap(({ catalog }) =>
  catalog.designs.map((design) => design.id)
);
