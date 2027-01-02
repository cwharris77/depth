# depth

Know what's changing. Understand why it matters. Depth helps NFL fans go from knowing who's on the field to understanding why their team wins or loses. Start with any of the 32 teams, see its depth chart on a football field, and tap a player for their bio and stats.

**iOS-first.** The product is the native SwiftUI app at the repo root —
see [`CLAUDE.md`](CLAUDE.md) for the operating manual. The web app is gone: [`backend/`](backend/)
holds the shared backend and the uniform art source. New tickets default to iOS-only.

## Development

**iOS (primary):** `xcodegen generate` then open `Depth.xcodeproj` (or build via
`xcodebuild -project Depth.xcodeproj -scheme Depth`). Environment from `xcconfig/`
(Debug → local Supabase, Staging → prod). Run targeted tests only:
`xcodebuild … test -only-testing:<Suite>/<Test>` — see `CLAUDE.md` §5.

**Backend and uniform art (`backend/`):**

```bash
cd backend
npm test            # vitest run
npm run typecheck
```

## Data

Roster, schedule, and stats data live in Supabase Postgres.
Scheduled GitHub Actions ingest ESPN identity/roster data and nflverse
stats, schedules, and market lines twice daily. iOS reads through the `DepthRepository` seam
(`Depth/Data/DepthRepository.swift`). `backend/` holds the backend. Cross-language domain fixtures (`backend/fixtures/domain/*.json`)
keep shared pure logic provably identical between Swift and TypeScript.
## Local Supabase for iOS

Run `scripts/start-local-supabase.sh` from this checkout with Supabase CLI 3.7.0 and `jq` installed. The script starts the stack under `backend/`, then writes the worktree's assigned endpoint and publishable key for Debug builds. It also writes the gitignored connection settings used by the native Auth and RLS integration tests. Run it separately for each worktree.

Use `supabase --workdir backend stop` from the repo root to stop that worktree's local stack and retain its data.
