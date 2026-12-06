# NFL player-award data sources

Availability notes for annual player honors (Pro Bowl, All-Pro, MVP and the other AP
awards), checked 2026-12-05. Documents which sources carry the data and which do not; adds
no schema or ingest.

## Summary

No free, structured, complete source publishes annual NFL award honors. Two parts can be
built from data Depth already ingests: stat-derived honors (league leader, triple crown)
and Super Bowl rings.

## Sources checked

| Source | Annual awards? | Notes |
| --- | --- | --- |
| nflverse | No | No awards release in the loader index or the `nflverse-data` release tags; the PFR-sourced releases cover snap counts, combine, draft picks and advanced stats only. |
| Pro Football Reference | Data exists, not fetchable | Player pages carry the honors, but the site is bot-walled (HTTP 403, no API), and nflverse — the accepted PFR route — does not scrape awards. A direct scrape would be new infrastructure with a worse terms-of-use posture than the accepted route. |
| Wikidata | Partial | "Award received" statements exist but are incomplete and inconsistent (recent All-Pro and Pro Bowl selections are missing for some players); no ESPN-id crosswalk. |
| Wikipedia infoboxes | Partial | Hand-maintained free text; no structured infobox API; attribution required. |
| Sportradar / PFF / Stathead | Yes (paid) | The only route to complete award data; paid, quote-based, with redistribution limits. |

## Derivable with no new source

- Stat-derived honors (league leader, triple crown) from nflverse `stats_player` season
  totals.
- Super Bowl rings: nflverse `games` gives each season's champion; nflverse `rosters` gives
  season membership, so a ring is membership on that season's champion.

## What would change this

An nflverse awards release, or a redistributable vendor feed.
