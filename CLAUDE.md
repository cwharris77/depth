# depth iOS — agent operating manual

Depth is a native iOS app that helps fans know what's changing across the NFL and understand why it matters. The depth chart on a football field is the starting point. [PRODUCT.md](PRODUCT.md) describes the mission, audience and pillars. The app uses Swift 6, SwiftUI, `@Observable`, SwiftData, Supabase and XcodeGen. The web app is gone: `backend/` holds the shared backend and the uniform art source. The git workflow, commit conventions and quality bar in [`backend/CLAUDE.md`](backend/CLAUDE.md) apply here too.

**Search the iOS tree by default** (`Depth/`, `DepthTests/`, `DepthUITests/`). Read `backend/` only for the shared backend.

Path-scoped detail lives in [`.claude/rules/`](.claude/rules): `swift.md` for app code, `ios-tests.md` for tests. Read the matching file before editing those paths if your tool does not load it for you.

## Uniform artwork

Before adding, auditing or correcting a uniform, read the private Depth project `CLAUDE.md` in the project knowledge base and follow its audit, authoring and recheck sequence. If it or the audit service is unavailable, report the blocker instead of using an older workflow. Source and rasters live in `backend/lib/uniforms/`, `backend/scripts/` and `backend/public/uniforms/`; keep private evidence, model configuration, credentials and reports out of tracked files.

## App Store screenshots

See [`app-store-screenshots/README.md`](app-store-screenshots/README.md). Screenshot images are never committed.

## Design direction

Before changing a screen, information hierarchy or UI copy, read [PRODUCT.md](PRODUCT.md) and [DESIGN.md](DESIGN.md).

## 2. Architecture

- Every data read goes through the injected `DepthRepository`. No `SupabaseClient` outside it.
- Before adding or changing a read, write or table, follow [`.claude/rules/data.md`](.claude/rules/data.md): no request per season, player or row, and nothing fetched that isn't shown.
- Only the publishable Supabase key reaches the app bundle.
- Supabase is the source of truth; the SwiftData cache is disposable.
- Each table has listed writers in `backend/lib/utils/ingest/table-ownership.ts`; a new write path goes there, and a source never takes over another's columns.

## 3. Conventions

- `project.yml` is the source of truth. After changing it or adding files, run `xcodegen generate` and commit `Depth.xcodeproj` with it; CI fails on drift. Never hand-edit `project.pbxproj`, and check `git status` for scheme rewrites before committing.
- This repo is public. Never put a person's name, a machine name, a home folder path or quoted private conversation in PR titles, descriptions, comments, commit messages or tracked files. Write "the maintainer" and use repo-relative paths. When a PR body draws on a private ticket, rewrite it instead of pasting it. CI runs `npm run check:pr-text` on the title, description and commit messages.
- Decide on a feature flag before writing the work: anything on `main` ships at the next cut. See `SHIPPING.md` → Feature flags.
- Changed `formations.ts` or `roster.ts`? Run `npx tsx fixtures/generate.mts` from `backend/` and commit `backend/fixtures/domain/*.json`.
- Changed a shared web color token? Update `DesignTokens.swift` in the same PR.

## 4. Backend compatibility

Installed App Store builds read production directly. Backend changes are expand/contract: never drop, rename, retype or tighten anything a supported build decodes until a compatible build is live and `app_config.minimum_supported_build` blocks older ones. New DTO fields decode leniently. Contract: [`ios-release-compatibility.md`](ios-release-compatibility.md).

## 5. Quality bar (iOS PRs)

- `backend/CLAUDE.md` §5 "Any code PR" checklist applies.
- Don't add UI tests (`DepthUITests`) unless they cover a very core flow. Cover everything else in `DepthTests`, and check screen changes with a throwaway test you don't commit.
- Targeted tests only, never the full suite: `xcodebuild -project Depth.xcodeproj -scheme Depth -destination 'platform=iOS Simulator,id=…' test -only-testing:'DepthTests/someTest()'`. Swift Testing free functions need the `()`, or zero tests run and it still reports success.
- Domain or fixture change: run `scripts/test-domain.sh` first.
- Before push, `build-for-testing` once with `-scheme 'Depth Stage' -configuration Staging`.
- Screen changes fill the PR's `## Screenshots` section (`/ios-pr-screenshots`) or say why not. Screen changes are also checked on iPhone Duo (`SHIPPING.md` → iPhone Duo check). Full steps: [`SHIPPING.md`](SHIPPING.md).

## 6. Merging

Once a PR is approved, run `gh pr merge --auto --squash` and move on; do not poll CI.
