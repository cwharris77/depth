import { renderToStaticMarkup } from 'react-dom/server';
import UniformFigure, { type UniformArtVariant } from '@/components/UniformFigure';
import type { JerseyColors } from '@/lib/types';
import { flatFront, flatJersey, flatSide } from '@/lib/uniforms/teams/core/flat-figure';
import type { ProfileView } from '@/lib/uniforms/teams/core/front-wrap';
import { flatKitFor } from '@/lib/uniforms/teams/flat-kits';
import type { TeamUniformDefinition } from '@/lib/uniforms/teams/core/types';

// Art pipeline: deterministic, prerendered uniform rasters for the native iOS
// app (and, when image_path is populated, the web). SwiftUI has no SVG decoder and the
// web's figures are React-rendered, not static files, so the one renderer both platforms
// already share (UniformFigure) is server-rendered once per kit and rasterized to WebP by
// scripts/gen-uniform-thumbs.mts. This module is the pure half: the URL scheme a kit's
// image lives at, and the SVG string that becomes the raster. Art is committed under
// public/uniforms/<id>.webp (jersey crop, picker) and public/uniforms/<id>-full.webp
// (full mannequin, archive) — the same committed-raster precedent as scripts/gen-icons.mts.

// Uniform art paths are origin-relative, so each consumer chooses the host that serves
// them. The DB's image_path column stores these same relative paths, so a host change never
// touches it.
// iOS cannot use a relative URL (URLSession needs an absolute one) — UniformListing.swift's
// UniformArt.baseURL mirrors this scheme against the canonical production origin.

// A uniform row's id is explicitly pinned independently of corrected wearing dates, so the artifact name is
// fully determined by the row. Rows without an artifact (a future kit whose WebP hasn't
// been generated yet) simply keep the text-only fallback — degrade, don't fake.
//
// `revision` is the row's cache-busting identity from public/uniforms/manifest.json (see
// lib/uniforms/manifest.ts). A client that cached an old artifact re-requests the same
// origin-relative path with `?rev=<revision>`, so corrected bytes miss the stale cache entry.
// Omitted, the path stays the unversioned committed URL — the pre-manifest behaviour.
function withArtifactRevision(path: string, revision?: string): string {
  return revision ? `${path}?rev=${encodeURIComponent(revision)}` : path;
}

export function uniformArtURL(id: string, revision?: string): string {
  return withArtifactRevision(`/uniforms/${id}.webp`, revision);
}

// The full-mannequin raster (helmet → cleats) backing the archive, distinct from the
// jersey crop above. UniformArchive passes its kit's `-full` URL to the figure so the
// archive shows the whole uniform; pointing the archive at the square jersey crop
// stretches it into the broken mannequin (see UniformFigure's imagePath short-circuit).
export function uniformArtFullURL(id: string, revision?: string): string {
  return withArtifactRevision(`/uniforms/${id}-full.webp`, revision);
}

// Renders a kit's SVG to the deterministic WebP raster. `variant` selects which the
// caller wants: 'jersey' (the web picker swatch — viewBox 20 372 560 452) or 'full'
// (the archive mannequin — viewBox 20 45 560 1535). Render size 560 keeps the raster
// crisp at the picker's @3x row size and beyond. Colors come from the uniform row itself
// (a kit's colors, not the team's), and the team's definition supplies construction
// geometry resolved against those colors — exactly the inputs the web renders, so the
// raster can't diverge from the fallback it replaces.
export function renderUniformThumbSVG(
  colors: JerseyColors,
  kitId: string,
  definition?: TeamUniformDefinition,
  variant: UniformArtVariant = 'jersey',
  constructionKey?: string
): string {
  const flat = flatKitFor(kitId, constructionKey);
  if (flat) return variant === 'full' ? flatFront(flat) : flatJersey(flat);
  return renderMannequinSVG(colors, kitId, definition, variant, constructionKey);
}

// The flat figure's left or right side. Its helmet reuses the mannequin's shell and decal.
export function renderFlatSideSVG(
  view: ProfileView,
  colors: JerseyColors,
  kitId: string,
  definition: TeamUniformDefinition,
  constructionKey: string
): string {
  const flat = flatKitFor(kitId, constructionKey);
  if (!flat) throw new Error(`${kitId} is not drawn with the flat figure`);
  return flatSide(
    flat,
    view,
    renderMannequinSVG(colors, kitId, definition, 'full', constructionKey)
  );
}

function renderMannequinSVG(
  colors: JerseyColors,
  kitId: string,
  definition: TeamUniformDefinition | undefined,
  variant: UniformArtVariant,
  constructionKey: string | undefined
): string {
  return renderToStaticMarkup(
    <UniformFigure
      colors={colors}
      variant={variant}
      size={560}
      kitId={kitId}
      constructionKey={constructionKey}
      definition={definition}
    />
  );
}
