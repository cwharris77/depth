# Uniform art — agent guide

How a team's uniform art is built and changed. Read this before touching `teams/`. The rules in `backend/CLAUDE.md` still apply; this file covers the art pipeline only.

Draw on the [flat figure](#flat-figure). It is the only format for new work.

## Required workflow before authoring

Before adding, auditing or correcting a uniform, read the private Depth project `CLAUDE.md` in the canonical project knowledge base plus its linked current authoring brief. Complete the mandatory reference/render audit before authoring and the regression recheck after rendering. Preserve a private feature ledger and matched reference/before/final comparisons. Do not silently skip a required audit when its service or private instructions are unavailable; report the blocker. This guide describes deterministic integration and geometry, not a replacement for that workflow.

## How the art is put together

- Every team is a module in `teams/<team>/`: `source.ts` (raw path data such as decals and wordmarks), `parts.ts` (palette, helmets built with `expandHelmet()`, pants, socks), `jerseys/<name>.ts` (one file per jersey), `index.ts` (assembles the `TeamPartsDefinition` and calls `compileParts`).
- A part is a base colour plus ordered layers (`PartLayer`). Later layers paint over earlier ones. Coordinates are the shared mannequin space: jersey crop `viewBox="20 372 560 452"`, neck at y≈384, sleeve hems at y≈589.
- Colours in layers are palette keys, never hexes. `hex()` throws on an unknown key. The one team-independent paint is `outline` (the mannequin's grey, `FIGURE_OUTLINE`), for keylines that separate a band from a body of the same colour.
- Geometry that is a fact about the mannequin, not about a team, lives in `teams/core/shared.ts` (collars, the helmet crown stripe, the helmet numeral). Team modules own everything team-specific.
- The silhouette and the collar geometry are shared by every team. Don't chase a reference's collar width or depth in a team module; that is a catalog change affecting everyone. The numeral is always a `3`: the shared block glyph by default, or a team's own glyph from `teams/<team>/marks/numbers.ts` when its number font differs (see `number.glyphPath`).

## Jerseys are specs first

A jersey's construction (body, collar, sleeve cap, sleeve stripes, cuff, numeral colours) is written as a `JerseySpec` (`teams/core/jersey-spec.ts`) and expanded with `expandJersey()`. The spec names primitives and palette keys; it holds no coordinates. `teams/broncos/jerseys/orange.ts` is the worked example.

```ts
const spec = expandJersey('<team>-<jersey>', {
  body: 'orange',
  collar: {
    style: 'inset-v',
    color: 'orange',
    inside: 'orangeNeck',
    lining: 'navy',
    outline: true,
    backBar: 'navy',
  },
  shoulderPanel: {
    bands: [
      { color: 'white', size: 'l' },
      { color: 'navy', size: 'm' },
    ],
  },
  number: { fill: 'white', outline: 'navy', outlineWeight: 'thin' },
});
```

Anything the spec cannot describe is appended as ordinary layers after `spec.layers`: chest wordmarks, patches, printed pattern fields. On a strict team these go in the spec's `marks` instead (`teams/seahawks/jerseys/rivalries-2025.ts` carries its printed field as an `under` mark).

### Spec vocabulary

| Field                                   | Meaning                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| --------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `body`                                  | Torso colour.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| `collar.style`                          | `inset-v` (modern V with a band down to a point), `narrow-v` (a narrower, deeper V whose sides run down to a point, with a separate back band across the neck between them), `shallow-v`, `rounded` (period crew neck), `none`.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| `collar.color` / `trim`                 | Collar band and, for `inset-v`, its centre inset; for `narrow-v`, the trim down each side and straight across the back band.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| `collar.inside`                         | Fill inside the V (defaults to the body). Use a darker shade of the body (a `<colour>Neck` palette key) when the reference shows one, or when a body-coloured collar disappears without it.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| `collar.trimEdge`                       | `narrow-v` only: hairlines of this colour along both edges of the trim (often the body showing between the trim and the band); `'none'` when there is no trim.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| `collar.lining` / `backBar` / `outline` | `inset-v` only (`outline` on `narrow-v` too): a band on the inner half of the collar; the bar across the back of the neck (always drawn, in the collar colour unless `backBar` sets another); grey keylines on both collar edges and under the back bar (on `narrow-v`, between the back band and each side).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| `shoulderPanel.bands`                   | Colour blocks from the top of the sleeve down. The first is the cap, filling to the shoulder seam with a curved inner edge; every edge slopes down toward the body.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| `shoulderStripes`                       | Canted stripes running down the sleeve from the shoulder line, listed from the collar outward, each leaning its lower end toward the body. Same `gap` steps as `sleeveStripes`.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| `shoulderNumber`                        | The numeral lying along the top of each shoulder, in `fill` with an optional thin `outline`. On a reference sheet it often reads as a short bar. See the orientation rule below.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     |
| `sleeveStripes`                         | Horizontal stripes lower on the sleeve, with `gap` `none` / `hairline` / `narrow` / `wide` / `broad`. `edge` pipes every stripe with a thin band of that colour above and below it; the gap is then measured between pipings. `position: 'hem'` ends the stack at the sleeve hem instead of starting it on the upper arm.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            |
| `cuff`                                  | A solid band at the sleeve hem.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| `sleeveNumber`                          | The numeral, small and upright on the lower outer face of each sleeve (TV numbers), in `fill` with an optional thin `outline`.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| `number`                                | Numeral fill, outline colour and `outlineWeight` (`none` / `thin` / `regular` / `heavy` / `x-heavy`: 0 / 8 / 14 / 20 / 26 units). `outline` is required even with `none`. `texture` is `mesh` (the default: the shared mesh overlay) or `plain` (drawn flat). `height` optionally sets chest-only height, extending down from the authored top while preserving width and TV-number proportions; patterned fills must be fitted to the same height. `glyphPath` replaces the shared block `3` with the team's own, written with explicit x,y pairs (M/L/Q/C/Z, no H/V) in the chest numeral's space; `glyphLabel` is its accessible label. `outerOutline` adds a second, wider outline in that colour outside `outline`; `outerOutlineWeight` optionally sets its total stroke width using the same weight scale. The shoulder and sleeve numerals use the same glyph. Outline a font-based glyph with `outline-wordmark.py --pairs` (`--x-scale` widens it). |

**Shoulder number orientation** (a frequent mistake): seen from above, the two numerals' tops point at each other, toward the collar (`→ ←`). Each is the printed numeral rotated into place, never reflected — a reflected `3` reads backwards. The open side of a `3` (its tips) therefore faces the back on the wearer's right shoulder (the left of the front view) and the front on the wearer's left shoulder. On the front view this puts the open side toward the top of the shoulder on the left sleeve and toward the chest on the right sleeve. Team shoulder art containing a numeral must follow the same rule. `placeMarkOnPair` reflects, so a numeral inside a mark carries `handed: true` on its path (drawn for the right sleeve; the left is turned half a turn about its own centre), and hand-authored numeral pairs derive the second from the first with `numeralMate`. `teams/__tests__/numerals.test.ts` fails any pair that is a reflection.

Sizes are `s` / `m` / `l` (11 / 16 / 28 mannequin units); gaps are `none` / `hairline` / `narrow` / `wide` / `broad` (0 / 3 / 6 / 12 / 18). Pick the nearest step. A stripe with a contrasting border is one band with `edge` piping, not three bands. If a reference sits well between steps and the difference is visible at 390px, add a step (see below) rather than faking it with extra bands. Each primitive is drawn on both sleeves with unique layer ids.

### Pants and socks

Pants and socks are specs too (`teams/core/pants-spec.ts`), expanded with `expandPants()` and `expandSocks()` into ordinary parts. A kit names its socks with `socks:` in its `KitRef` and the team registers them under `socks`; a kit without socks paints them in the pants colour.

```ts
pants: { navy: expandPants('<team>-navy-pants', { body: 'navy', stripes: { position: 'leg-edge', bands: [{ color: 'orange', size: 'm' }], gap: 'none', edge: 'white' } }) },
socks: { navy: expandSocks('<team>-navy-socks', { color: 'navy', stripes: { bands: [{ color: 'orange', size: 's' }], gap: 'none' } }) },
```

| Field               | Meaning                                                                                                                                                                                                                                                                                                  |
| ------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `PantsSpec.body`    | Pants colour.                                                                                                                                                                                                                                                                                            |
| `PantsSpec.stripes` | Stripes from the waist to the hem, listed from the outer edge inward, with the jersey's `gap` and `edge` rules; a band's own `edge` pipes that band alone (a teal stripe piped in gold between two unpiped black ones). `position: 'leg-edge'` follows the leg's outer silhouette (how a side-seam stripe reads from the front); `'center'` is a straight stack on the leg's seam line. Stripes stop at the hem. |
| `PantsSpec.marks`   | Leg art the stripes cannot describe (panels, logos), as placed marks painted `under` or `over` the stripes.                                                                                                                                                                                              |
| `SocksSpec.color`   | Sock colour, painted on both shins below the hem.                                                                                                                                                                                                                                                        |
| `SocksSpec.stripes` | Hoops around the calf, listed from the top down.                                                                                                                                                                                                                                                         |

When a team moves to these specs, any shin art it had drawn as pants layers on `leg-left`/`leg-right` (such as full-shin sock rectangles) moves into its socks part instead — leg layers paint over the sock colour, so leaving them in place would hide it.

Pants and socks use the same step names as the jersey with narrower widths: sizes `s` / `m` / `l` are 8 / 16 / 24 units, gaps `none` / `hairline` / `narrow` / `wide` / `broad` are 0 / 2 / 4 / 8 / 12, and `edge` piping is 2. A reference sheet often draws the leg stripe in a swatch beside the figure; the swatch beside the socks is the sock, not the pant.

## Helmets

Every helmet is built with `expandHelmet()` (`teams/core/helmet-spec.ts`) from a `HelmetSpec`, and `teams/__tests__/helmets.test.ts` fails if one isn't.

```ts
const HELMET_WHITE = expandHelmet('<team>-white-helmet', {
  shell: 'white',
  facemask: 'gold', // or 'neutral' for the shared grey cage
  decal: placed(decalLayers), // or 'none'
  number: { fill: 'powderBlue' }, // or 'none'
});
```

| Field      | Meaning                                                                                                                                                                                                                                                                     |
| ---------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `shell`    | Shell colour.                                                                                                                                                                                                                                                               |
| `facemask` | Cage colour, or `'neutral'` for the shared grey cage.                                                                                                                                                                                                                       |
| `decal`    | The shell's finished art, crown stripes included (a few older helmet parts also carry collar or sleeve layers, which pass through the same way), as a placed mark: `placed(layers)` emits the layers exactly as written. Existing helmet art is never redrawn or re-fitted. |
| `number`   | The athletic 3 on the side panel, in `fill`, or `'none'`. It fits the one shared shell, so adding a missing number is this one field.                                                                                                                                       |

## Marks

Marks are fixed vector art such as a helmet decal, a sleeve logo or a team's own shoulder shapes. `teams/<team>/marks/<name>.ts` exports a `Mark` whose paths use absolute M/L/H/V/C/Q/Z commands (each coordinate group with its own command letter) in the art's own space, one per colour slot in paint order, plus a `box`: the box must contain every slot, so use `boundsOf` of the slot whose bounds contain all the others, or state the anchor's span when the art is drawn in mannequin space for that anchor. `placeMark(idPrefix, mark, anchor, slots)` in `teams/core/marks.ts` fits the box to a named anchor and emits ordinary layers; `placeMarkOnPair` does both sleeves, both shoulders or both sleeve tops, the left mirrored so both face outward. The fit is a scale and a shift, so curves survive it unchanged. `slots` maps each slot to a palette key, or to `null` to drop it (a body colour that would vanish into the garment). An unmapped slot throws. `placed(layers)` is the pass-through form for art that is already in mannequin space, used when a helmet's decal is a fixed layer set rather than a mark placed by anchor.

Logo marks are extracted from a supplied SVG by a script in `scripts/uniform-draw/` and never hand-edited; construction shapes such as a shoulder band are drawn directly as a mark. Scripts emit the mark only; placement belongs to the anchor. A mark that needs a position no anchor gives is a new anchor in `ANCHORS`, not per-team coordinates.

Anchors today: `helmet-side`, `chest-left` (a small badge over the wearer's heart), `chest-center` (a small logo on the centreline between the collar point and the chest numeral), `sleeve-left`, `sleeve-right`, `shoulder-left`, `shoulder-right` (the front of the shoulder from the collar's edge out past the sleeve's outer edge; a shoulder mark is drawn for the right shoulder, so art drawn in mannequin space within `[356, 360, 576, 532]` places there unchanged), `sleeve-top-left`/`sleeve-top-right` (the upper outer sleeve above the stripes, where the manufacturer mark sits; the pair is `sleeve-tops`), `sleeve-logo-left`/`sleeve-logo-right` (a team logo worn large on the lower outer sleeve, running past the outer edge so the jersey clip crops it; the pair is `sleeve-logos`), `collar-back` (a small logo on the inside back of the neck, on the inset V collar's back bar), and `pants-shield`, `pants-nike` and `collar-narrow-v` for the shared league marks.

A team's own shape at a known spot on the garment (a shoulder band, a sleeve logo, a patch) is an anchored mark: the shape is the team's, the anchor says where it goes, and moving it is a change to the anchor or the shape, not to baked coordinates. Art that has to follow a garment edge the whole way (a feathered collar, a stripe hugging the leg's silhouette, an all-over print) stays a placed mark on its surface.

## Strict teams

A team becomes strict when its accuracy conversion registers a `TeamSpec` (`teams/core/team-spec.ts`) — complete specs for every helmet, jersey, pants and socks part — as `strict` in `teams/catalogs.ts`.

Strict means:

- every spec field is stated, with `'none'` or a named default for absence (`teams/core/complete.ts`'s `Complete*` types make a skipped field a type error instead of a silent omission);
- parts come only from `expandTeamSpec`;
- no drawn geometry outside `marks/` (see the check below);
- kits render identically twice.

Jersey art goes in `marks`: placed, or anchored to the sleeves, sleeve tops or shoulders with `anchoredMark()`, which makes an unmapped or unknown slot a type error; `under`/`over`. Pants art the stripes can't draw goes in the pants spec's `marks` the same way. A new anchor is a reviewed change to `core/marks.ts`, never a per-team nudge.

The no-coordinates check (`findCoordinateLiterals`) flags, outside `marks/`: path literals, `placed(` and `fromGeneric(` calls, layer literals (`kind: 'fill'`/`'stroke'`) and literal `[x, y]` pairs. Art in mannequin space is exported from a `marks/` file as a `PlacedMark` and referenced from the spec.

`QUESTIONS` in `core/complete.ts` is the per-field checklist for authoring a complete spec.

## Flat figure

**This is the format for all uniform art work.** A new, redrawn or corrected uniform is drawn on the flat figure, and a team's left, front and right views come only from its `FlatKit`. Teams still on the shared mannequin move over when they are next worked on. Do not add mannequin view art (`teams/<team>/views/art.ts`, `wrapSleevesOntoFront`, or an entry in the `authoring` map of `gen-uniform-views`). The mannequin sections above describe how the remaining teams' published art is built.

A team is on the flat figure when `teams/<team>/views/flat.ts` and `teams/<team>/marks/flat.ts` exist, the team is in `FLAT_TEAMS`, and every catalog combination has been regenerated with `gen:uniform-thumbs` and then `gen:uniform-views`.

`teams/flat-kits.ts` lists the teams drawn with the flat figure (`teams/core/flat-figure.ts`) instead of the shared mannequin. For those teams `renderUniformThumbSVG` and `gen-uniform-views` draw every raster from a `FlatKit`: the full front, the left and right views, and the jersey crop.

- A team's `views/flat.ts` turns a catalog design and combination into a `FlatKit` (paints, chest art, sleeve art, side stripes, bumper). Path data and placements stay in the team's `marks/`. `teams/falcons/` is the worked example.
- The body the clothes sit on (silhouettes, sleeve nubs, neck, lighting) is `teams/core/flat-body.ts`, shared by every team. Team art is authored on the flat garment template in `flat-figure.ts`, the shape the empty jersey is drawn from; the `FRONT_*` and `SIDE_*` placements there carry each part (chest, shoulders, collar, pants, socks) onto the body. Change a placement or a silhouette for every team at once, never to suit one kit. Vertical positions on the template and the figure therefore differ.
- Side stripes stretch with the leg. A logo laid over the stripe goes in `pantsBadge` instead, which keeps its proportions.
- Chest numerals and wordmarks are centred on the front and never appear in profile.
- Sleeve swooshes go through `flatSleeveSwoosh`, which fixes how far forward they sit on every team. A team supplies only the height, width and colour.
- Blur whole groups with one filter, as `flat-body.ts` does. A filter per stroke makes each render several times slower.
- Use `jerseyFront` for shoulder panels and yokes on the full figure and empty jersey. It spans both shoulders in front coordinates and paints beneath seams, collar trim, the shield, chest art, and numbers. Match its height in `jerseyPanel` or its per-profile overrides, accounting for the front viewBox's 45-unit vertical offset.
- Horizontal sleeve bands go in `jerseyFront` through `flatFrontBands`, which ends them where they stop head on. Keep them out of `sleeveFront`; only marks on the outside of the sleeve wrap from there.
- `armholeSeam` replaces the front sleeve seam when a jersey's own panels move it. `frontArmholeX` gives the default seam's position at a height, for bands that run all the way to it.
- Profile art that runs unbroken from the chest across the sleeve is drawn once in side figure space, then placed in `sleeveArt` and `jerseyPanel` through `FIGURE_TO_SIDE_SLEEVE` and `FIGURE_TO_SIDE_BODY`.
- Pants, socks and swoosh colors come from the catalog combination. Front pants art spans both legs. Front sock art is authored on the sock at the left of the drawing and reflected onto the other sock. The renderer clips each layer to the garment.
- Collar paths can change with the jersey cut. The front inner path meets the shared neck at the same shoulder points as the default. Front trim appears on the full and empty jerseys. Lettering inside the back band goes in `collarLettering` and appears only on the empty jersey.
- Profile art uses the right-facing template's coordinates on both sides. `profiles` selects overrides by the wearer's side, including which sleeve art wraps to the front. Front sleeve art stops at the curved sleeve seams. The front shoulder numerals turn toward the collar and preserve their handedness, including per-side overrides. Center lettering or numerals in profile overrides about their own anchor with `flatProfileReadable` so they read correctly after the left profile is reflected. The default `shoulderSide` has this correction about x = 278.
- Set the helmet `outline` separately from its `facemask` color. A subtle shade near the shell should remain visible on light and dark backgrounds. The front helmet clips `frontArt` to the shell and paints the outline over it, below the hardware and bumper. The side helmet uses mannequin shell geometry and defaults to the mannequin decals. `sideArt` replaces those decals by wearer side in the mannequin's helmet coordinates, clipped to the shell with cutouts for its hardware. An empty override clears them.
- Shoes are the shared white pair. Set `cleats` when the catalog combination names another colour.
- Omit `pantsNike` or set `jerseyShield` and `pantsShield` to false to suppress the corresponding default garment marks. Sleeve branding is supplied by the team art.
- The team's jersey and pants specs still register its kits, but they no longer decide the published pixels.

## Review sheet

`npm run review:uniforms -- --team <teamId> [--base origin/main] [--refs <dir>] [--out <file.html>]` builds a standalone HTML page comparing every one of a team's rows against its reference photos: before (the committed raster at `--base`), after (the current render), extra combinations, and — when a refs directory is given via `--refs` or `UNIFORM_REFS_DIR` — the team's own reference images. The sheet and every reference image are never committed: it writes to `os.tmpdir()` by default, and `--out` refuses a path inside the repo.

A refs directory holds `<refs>/<teamId>/` with the team's reference photos plus an optional `review.json`, both private and never committed. `review.json`'s fields are all optional: `crops` maps a row id to `{ file, box: [x, y, w, h] }` to crop a reference photo down to that design; `missing` lists a construction detail not yet drawn (`design`, `surface`, `detail`, `resolution` of `added`/`dismissed`/`open`, optional `note`); `absentMarks` lists a jersey mark with no vector source (`design`, `mark`, optional `note`).

## Team catalog

A converting team's rows come from `teams/<team>/catalog.ts` instead of hand-written `data.ts` entries: `catalogRow` (in `data.ts`) reads a design's canonical row from it, at that design's original position, so a converted team's archive order never changes. The same catalog is also the source for that team's frozen legacy accent pairs and for the kits the renderer registers.

A design's `periods` are its wear span: `from`/`to` per period, chronological, and only the last may be open (`to` omitted means still current). A closed period needs a `source` — a provenance id, or `needs-source` until one is recorded.

A design's `combinations` are verified pairings only, canonical first. The canonical combination is the design's own kit — `constructionKey` (or the slug, if unset) — and renders the row's own two rasters. Every combination after it is an extra: it registers as kit `<constructionKey>--<key>` and, once rendered, its own full-figure raster at `<rowId>--<key>-full.webp`, listed in the manifest's `combinations` for that row (jersey crops are never duplicated — an extra combination shares the row's).

A team registers itself in `teams/catalogs.ts`. Row ids (`<teamId>-<slug>-<yearStart>`) never change once seeded, catalog or not.

To add a design to a converted team:

1. add the design to `teams/<team>/catalog.ts`;
2. add its `catalogRow` line to the end of `data.ts`'s array (append-only);
3. regenerate the seed migration and the rasters.

A converting team whose kits list several pants options must turn each verified one into a combination and drop the rest, because the registered kits must equal the catalog's.

## Growing the catalog

When a jersey shows a construction detail the spec cannot express, add it to the catalog instead of drawing it once in a team module:

1. Add an optional field to `JerseySpec`, or an option to the shared primitive it expands to (the inset-V collar's `lining`, `backBar` and `outline` were added this way).
2. The new option must add layers only when it is set. Every other team's rasters must stay byte-identical: check `git status backend/public/uniforms` after regenerating.
3. Cover it in `jersey-spec.test.ts`: the layers appear when set, are absent when not, and resolve to the expected paint.
4. Sleeve primitives go through `bothSleeves()`, which calls the shape once per sleeve with that sleeve's outer and inner x, so one function draws both; add new ones in paint order inside `expandJersey()` (shoulder, stripes, cuff, then collar on top).
5. Add the new field to the vocabulary table above.

A new palette-independent colour is a new reserved paint in `teams/core/shared.ts`, handled in `hex()` and `isResolvablePaint`; it is never a per-team hex.

## Authoring a team

1. Read the team's current module and its committed renders (`ls public/uniforms | grep <team>`; year starts are the kit's first season, not the reference's). Rasters are `backend/public/uniforms/<team>-<kitSlug>-<yearStart>[-full].webp`; kits map to jerseys in `<team>/parts.ts` (`kits: { home: { jersey: 'navy', … } }`), so `colts-home-2004` wears `jerseys/navy.ts`. A `-full` raster is 560×1535 px of viewBox `20 45 560 1535`; the jersey crop (`20 372 560 452`) is pixel rows 327–779. The rasters are transparent: composite them on white before comparing.
2. Read the jersey facts from the reference: body, collar cut and colours (outside, inside, lining, back of neck), sleeve cap bands top to bottom, stripes, cuff, numeral fill and outline. League and manufacturer marks are shared, never drawn in a team module: every `inset-v` and `narrow-v` collar draws the NFL shield, and a combination's `pantsNike` draws the hip shield and swoosh. A sleeve swoosh the reference shows is `anchoredMark()` with `NIKE_MARK` on `sleeve-tops`. Inventory verified manufacturer marks, collar-tab lettering, numeral fill and texture, sleeve undersides and torso-side inserts separately. Include construction-specific details supported by period-matched evidence; never inherit another team’s numeral texture. Distinguish recurring artwork from one-game or commemorative patches using dated evidence and the archive’s scope. Unresolved or out-of-scope details need an explicit outcome in the private review ledger. Generic reference-sheet seams are not evidence of construction-specific artwork. The grey keylines along a same-colour collar are the exception: keep them with `collar.outline`.

   A kit the reference doesn't show keeps its existing construction and colours: re-express it in the spec rather than recolouring a sibling jersey, and leave anything the spec can't express as it was.

3. Write one spec per jersey in `jerseys/<name>.ts`. Reuse parts the reference does not show (helmets, decals, pants); never replace them with empty parts.
4. Wordmarks are outlined from a font, never drawn by hand: `python scripts/uniform-draw/outline-wordmark.py --text … --font … --size … --center-x 294 --baseline-y … --tracking …` (needs `fontTools`). Put the path in `source.ts` and append it as a layer.
5. Move spec-covered paths out of `source.ts` and delete anything left unused, including comments that describe removed code or point at files that no longer exist.
6. Regenerate and compare (below): reference crop · before · after, one row per jersey, about 390px wide. Fix the largest difference against the reference first; repeat.

Colours come from the team palette. Never sample a colour from a reference image; if the palette looks wrong against the reference, say so in the PR instead of changing it.

Never add reference images to the repo. One team per PR.

## Commands (from `backend/`)

A fresh worktree needs `npm ci` first.

```bash
npm run gen:uniform-thumbs          # rasters + public/uniforms/manifest.json
npx vitest run lib/uniforms         # spec, manifest and art tests
npx tsc --noEmit
npm run format:check
npm run check:public-comments -- --changed-since origin/main
```

Run `gen:uniform-thumbs` after `format` too: the manifest digest covers the source text, so a reformat after generating leaves it stale. The `current environment` suite in `toolchain.test.ts` fails locally when installed font hashes differ from `toolchain.lock.json`; CI skips it.

## Comments

Comments in these modules describe construction and geometry only; `check:public-comments` enforces the rest of the policy.
