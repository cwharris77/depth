// A curated row whose construction key is not a registered kit renders as the generic fallback,
// which is acceptable at runtime and never acceptable for a published raster. The generator
// calls this before writing anything.
export function findUnresolvedConstructions(
  rows: ReadonlyArray<{ id: string; teamId: string; constructionKey: string }>,
  kitsForTeam: (teamId: string) => Record<string, unknown> | undefined
): Array<{ id: string; teamId: string; constructionKey: string }> {
  return rows.filter((row) => {
    const kits = kitsForTeam(row.teamId);
    return !kits || !Object.prototype.hasOwnProperty.call(kits, row.constructionKey);
  });
}
