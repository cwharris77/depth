# depth iOS — agent operating manual

Read this before writing any Swift code. The product is the native SwiftUI app at the repo
root. The Next.js app under `web/` is frozen: it hosts the privacy and support policies and
shares the Supabase backend (`web/supabase/`, ingest scripts, `web/fixtures/`). New work
defaults to iOS unless a ticket says otherwise. The git workflow, commit conventions, and
quality bar in [`web/CLAUDE.md`](web/CLAUDE.md) apply here unchanged; this file covers what is
different about the iOS tree.

**Default search scope is the iOS tree** (`Depth/`, `DepthTests/`, `DepthUITests/`). Unless
the task touches the shared backend or explicitly asks how the web app behaved, don't search
`web/app/`, `web/components/`, `web/lib/`, or `web/public/` — they are the frozen web app and
rarely hold the answer to an iOS question. Read web only as a reference for an existing
behavior, and match its behavior rather than its markup: iOS has its own design system.

## Uniform artwork workflow

For any request to add, audit or correct a uniform, read the current private Depth project `CLAUDE.md` in the canonical project knowledge base before collecting references or editing artwork. Follow its mandatory audit, authoring and recheck sequence; do not substitute an unaudited visual pass. The private instructions and linked current authoring brief govern workflow; `web/lib/uniforms/CLAUDE.md` governs repository integration and deterministic rendering. If the private instructions or required audit service are unavailable, report the specific blocker rather than silently reverting to an older workflow.

Uniform artwork is an explicit exception to the default iOS search scope: its source and raster pipeline live under `web/lib/uniforms/`, `web/scripts/` and `web/public/uniforms/`. Keep private evidence, model configuration, credentials and operational reports outside tracked repository files.

## App Store screenshots

App Store uploads are **1206×2622 with no alpha channel**, for the 6.3-inch iPhone slot. Capture from the code of the build being submitted (its `ios-v<version>` tag) with `scripts/capture-appstore-screenshots.sh` and build the upload set with `scripts/prepare-appstore-upload.sh <export.zip>`; never hand over raw captures, raw editor exports or any other size. Layout: [`app-store-screenshots/README.md`](app-store-screenshots/README.md). Screenshot images are never committed.

## Design direction

Before changing a user-facing screen, information hierarchy, or UI copy, read [PRODUCT.md](PRODUCT.md) and [DESIGN.md](DESIGN.md). The field remains the casual fan's primary answer; analytical surfaces use overview → evidence → reference and must not make a raw ledger the default experience.

## 1. What this app is

Native SwiftUI NFL depth chart viewer backed by the same Supabase project as the web app.
Stack: SwiftUI, Swift 6 strict concurrency, `@Observable` (not Combine/`ObservableObject`),
SwiftData (offline cache only — Supabase is always the source of truth), Supabase Swift SDK,
XcodeGen.

The iOS app lives at the repo root in the same git repo as the web app (under `web/`) — not a
submodule, not a separate clone. One repo, one PR flow, one CI.

## 2. Architecture

```
Depth/
  App/         entry point, root tab view, update-gate
  Data/        DTOs, mappers, repositories (Supabase + cache)
  Domain/      pure model types + pure logic (Team, Player, Formations, …)
  Features/<Name>/   one folder per screen: View + ViewModel pair
  Support/     the shared primitive library — check here before writing a new one
```

1. **`DepthRepository` is the one seam** (`Data/DepthRepository.swift`) — the SwiftUI
   equivalent of web's `RosterSource`. Features never construct a `SupabaseClient` or
   query Supabase directly; every ViewModel takes a `repository: DepthRepository`
   (protocol, not a concrete type — this is what makes ViewModels testable with a fake).
2. **`DepthEnvironment` is the composition root** (`Support/DepthEnvironment.swift`) —
   the one place every service gets wired up (`supabaseClient`, `modelContainer`,
   `repository`, `authService`, stores). Add a new singleton service here, not
   ad hoc inside a View.
3. **MVVM, one ViewModel per screen.** `@Observable @MainActor final class
   <Name>ViewModel`, owns a `LoadState` enum (`.loading` / `.loaded` /
   `.failed(DepthError)`), takes its `DepthRepository` by initializer injection. Views
   read state, never own it. See `Features/Stats/TeamStatsViewModel.swift` as the
   reference shape.
4. **Offline cache is disposable, Supabase is truth.** `CachingDepthRepository` wraps
   `SupabaseDepthRepository` with a SwiftData-backed `CachedSnapshotStore`. A cache
   read failure (corrupt store, schema mismatch after an app update) must degrade to a
   live fetch, never crash — `DepthEnvironment.modelContainer`'s retry-after-wipe
   pattern is the model for "cache can always be thrown away and rebuilt."
5. **Only the publishable Supabase key ever reaches the app bundle.** `SUPABASE_URL`/
   `SUPABASE_PUBLISHABLE_KEY` come from the active `.xcconfig` via Info.plist
   (`Support/DepthEnvironment.swift`). The secret key is never referenced anywhere
   in the app target — same invariant as web's `SUPABASE_SECRET_KEY` (server/CI only).
6. **Cross-language domain fixtures keep formation/roster logic provably identical
   to web.** `web/fixtures/domain/*.json` is generated by
   `npx tsx fixtures/generate.mts` (from `web/`) against the real TypeScript implementation
   (`web/lib/utils/depth-chart/formations.ts`, `web/lib/utils/roster/roster.ts`) — TS is the
   oracle. `DepthTests/FixtureLoading.swift` loads the *same* JSON and Swift's output
   must match exactly. **Re-run `generate.mts` and commit the regenerated JSON whenever
   `formations.ts`/`roster.ts` changes.**

## 3. Conventions

- **Custom depth orders go through `OverrideSyncService`.** It saves per-position edits and resets locally with their timestamps and account ownership. The device-wide sync preference lives in UserDefaults and remains available while signed out. Use `setSyncEnabled(_:userId:)` to persist a change and reconcile the current account when enabling sync.

- **`Support/` is checked before writing a new primitive.** `ls Depth/Support/` first:
  `Card` (`.depthCard()` view modifier — the one bounded-surface treatment),
  `DepthSegmentedControl`, `SeasonPicker` (`SeasonPickerTrigger`/`SeasonPickerSheet`),
  `TeamListPickerSheet`, `DepthTopNavToolbar`, `DepthUnitTabBar`, `DepthBrandMark`,
  `TeamIconView`. Extend an existing primitive with a parameter before forking a new view.
- **`DesignTokens.swift` is a hand-maintained port of `web/components/ui/tokens.ts`.**
  Colors that exist on both surfaces must match exactly, and nothing generates one from the
  other. If you change a shared color on web, update `DesignTokens.swift` in the same PR.
  Only add a token when a screen actually needs it. `Spacing` is an 8-point scale
  (`xs`/`sm`/`md`/`lg`/`xl`); `Radius` is `sm`/`md`/`lg`/`full` — a new
  `cornerRadius:`/`RoundedRectangle` literal that doesn't fit an existing step means naming
  a new step, never an unnamed literal.
- **Public-source comments explain implementation, not internal process.** New types and
  files may have a concise role comment; inline comments may explain concrete behavior,
  constraints, API or library choices, workarounds, stable contracts, and cross-file
  technical couplings. Never include ticket IDs, private documentation paths, people's
  names, model or agent names, legal or sourcing stance, product-decision history, or
  review provenance. `npm run check:public-comments` (from `web/`) enforces this in CI and
  the pre-commit hook; sensitive terms come from a denylist kept out of the repo
  (`PUBLIC_COMMENT_DENYLIST` in CI, `~/.config/depth/public-comment-denylist.json` locally).
- **XcodeGen: `project.yml` is the source of truth, `Depth.xcodeproj` is generated
  but still committed.** After any `project.yml` change (new file, new target setting,
  new dependency), run `xcodegen generate` from the repo root and commit the regenerated
  `Depth.xcodeproj` in the same PR — **CI fails if `xcodegen generate` would produce a
  diff** (`.github/workflows/ios-ci.yml`). Never hand-edit `project.pbxproj`.
- **Swift 6 strict concurrency is on.** `@MainActor` on anything touching UI state;
  services/repositories are `Sendable`. Don't add `@unchecked Sendable` or
  `nonisolated(unsafe)` to silence a warning without understanding why it fired.
- **Swift style is fixed by tool, never gated.** `.swift-format` (4-space indent, 100
  columns) is the only authority: `.githooks/pre-commit` rewrites and re-stages staged
  `.swift` files, and `scripts/format-swift.sh [files]` does the same by hand — run it,
  don't hand-format. There is deliberately **no CI format check**. `.swiftlint.yml` is a
  small set of bug-pattern rules (force unwrap/try/cast, unhandled throwing `Task`, weak
  delegates, unused closure parameters) that only warn — a new force unwrap needs a reason
  or a rewrite, not a `swiftlint:disable`. Enable the hook once per clone (shared by all
  worktrees): `git config core.hooksPath .githooks`, and `brew install swiftlint`.
- **Decide whether work needs a feature flag before writing it, not at ship time.**
  Every release cuts whatever is on `main`, so anything merged reaches the App Store at
  the next cut. The unit is the feature, not the PR or ticket: if a user could see any
  part of a feature (a whole epic, not just this ticket) before the feature is complete
  and fully tested, every user-visible piece goes behind one `FeatureFlag` until the
  last piece lands. Also gate it when it is the train's risky change (a backend
  contract, navigation/IA, a new data source), touches sign-in, account or user data,
  or needs real-device soak time before users see it.
  Bug fixes, copy, and small self-contained changes finished in one PR ship unflagged.
  How to add, launch and remove a flag: `SHIPPING.md` → Feature flags.
- **Two test frameworks, split by target.** `DepthTests` (data/domain, unit-level) uses
  **Swift Testing** (`import Testing`, `@Test func …`, `#expect(...)`) — not XCTest.
  `DepthUITests`/`AccessibilityUITests`/`ShareUITests` use **XCTest**
  (`XCTestCase`/`XCUIApplication`) because XCUITest doesn't support Swift Testing yet.
  Match whichever framework the target you're adding to already uses.
- **UI tests: hermetic by default, staging for the rest.** Most `DepthUITests` journeys
  launch with `UI_TESTING_FIXTURE_BACKEND` and replay the checked-in fixture bundle
  (`Depth/Fixtures/UITestFixtures.json`) — no backend at all. The suites that must hit
  a live backend (`AuthUITests`, `PerformanceUITests`, the bare `testAppLaunches`) run
  under Staging (`Depth Stage` scheme, `xcconfig/Staging.xcconfig`). Debug points at
  the local `supabase start` stack.

## 4. Mistakes you will make here unless you follow these rules

1. **Editing `project.yml` without regenerating.** CI fails with "`Depth.xcodeproj`
   is out of sync with `project.yml`." *Rule: `xcodegen generate` at the repo root,
   commit both files together, every time.* The same failure comes from the other
   direction: `xcodebuild` runs can re-serialize
   `Depth.xcodeproj/xcshareddata/xcschemes/Depth.xcscheme`, and a later `git add -A`
   commits that rewrite. *Rule: re-run `xcodegen generate` right before committing, and
   never `git add -A` over `Depth.xcodeproj` — if `git status` shows a scheme change your
   diff didn't intend, `git checkout` it.*
2. **Changing `formations.ts`/`roster.ts` without regenerating fixtures.** Swift tests
   keep passing against stale JSON while web's actual output has silently diverged.
   *Rule: `npx tsx fixtures/generate.mts` (from `web/`) and commit
   `web/fixtures/domain/*.json` in the same PR.*
3. **Changing a web token without touching `DesignTokens.swift`.** Nothing catches this.
   *Rule: grep `DesignTokens.swift` for the token name whenever you touch
   `web/components/ui/tokens.ts`.*
4. **Running the full test suite on every change.** The full run is minutes long.
   **A Swift Testing free function needs its parentheses in the filter**
   (`DepthTests/teamSurfacesParity()`); without them the filter matches nothing and
   xcodebuild prints `Executed 0 tests` **followed by `** TEST SUCCEEDED **`**, which reads
   as a pass. *Rule: targeted `-only-testing:` runs scoped to the suites your diff
   touches — see §5.*
5. **A View reaching around `DepthRepository`** to construct its own `SupabaseClient`
   "just to fetch one thing." *Rule: every data read goes through the injected
   repository — no exceptions for "it's just one field."*
6. **Porting a web component's literal structure instead of its behavior.** *Rule: read
   web's component for what it does, then build the SwiftUI-native way to do that,
   checking `Support/` first for an existing primitive.*
7. **A cache-read failure crashing the app.** SwiftData is disposable; a
   `ModelContainer` open failure or a decode failure must degrade to a live fetch, not
   `fatalError`. *Rule: only a genuinely unrecoverable environment failure (disk full,
   sandbox issue) after a retry is fatal — see `DepthEnvironment.modelContainer`'s
   wipe-and-retry pattern.*
8. **Visible padding that does not accept taps.** A plain Button can expose a large
   accessibility/layout frame while only its label glyphs accept touches. Put
   `.contentShape(...)` on the **label**, after its padding/frame, matching the intended
   surface. A shape outside Button is not equivalent. For padded text fields, bind
   `@FocusState` to the field and route taps on the drawn container to that focus state
   (see `DepthSearchField`). Keep this an ordering convention in existing primitives,
   not a blanket modifier. Verify with coordinate taps in padding at opposite edges,
   assert the action/focus, and retain screenshots. `XCUIElement.tap()` and screenshots
   alone miss this.
9. **Breaking a build that is live in the App Store.** Installed App Store builds read the
   production Supabase project directly, and users can't be moved off one instantly. A
   Swift change that looks self-contained can still depend on a backend change that
   breaks older builds. *Rule: backend changes are expand/contract. Add tables, columns
   and values freely. Never drop, rename, retype or tighten anything a supported build
   decodes until a compatible build is live **and**
   `app_config.minimum_supported_build` blocks the older ones. New DTO fields decode
   leniently. [`ios-release-compatibility.md`](ios-release-compatibility.md) is the
   contract and records the live build; `check:ios-compat` enforces the migration side
   (`web/CLAUDE.md` invariant 11).*

## 5. Quality bar (iOS PRs)

Everything in `web/CLAUDE.md` §5's "Any code PR" checklist applies. Additionally:

- [ ] `xcodegen generate` run at the repo root if `project.yml` changed; `git status`
      shows no diff in `Depth.xcodeproj` beyond what you intended
- [ ] `npx tsx fixtures/generate.mts` run (from `web/`) and `web/fixtures/domain/*.json`
      committed if `formations.ts`/`roster.ts` changed
- [ ] `DesignTokens.swift` updated in the same PR if a shared web token changed
- [ ] **Targeted test runs only, never the full suite**:
      ```
      xcodebuild -project Depth.xcodeproj -scheme Depth \
        -destination 'platform=iOS Simulator,id=…' test \
        -only-testing:<Suite>/<Test>          # XCTest
        -only-testing:'DepthTests/someTest()'  # Swift Testing free function -- KEEP THE ()
      ```
      scoped to the suites the diff touches — `DepthTests` for data/domain,
      `DepthUITests`/`AccessibilityUITests`/`ShareUITests` for the flows changed.
- [ ] **Domain or fixture change: `scripts/test-domain.sh` first.** It runs the TS/Swift
      parity suites and the other Foundation-only `DepthTests` through SwiftPM in seconds,
      on any Swift 6 toolchain — Linux and cloud sessions included, where `xcodebuild`
      doesn't exist. A fast first gate, not a substitute for the targeted run above; a
      suite that grows a dependency outside `Depth/Domain` comes off its list.
- [ ] **Before push, build Staging once:** `xcodebuild -project Depth.xcodeproj -scheme 'Depth Stage' -destination 'platform=iOS Simulator,id=…' -configuration Staging build-for-testing`. Debug tests can pass while Staging/Release optimization hits different type-checker limits. Inspect `git diff -- Depth.xcodeproj` afterward and regenerate with `xcodegen generate` if Xcode rewrote an unintended scheme.
- [ ] **Slim the simulator before booting it for anything that doesn't need full system
      services** (UI tests, screenshots, layout checks, manual runs). `simslim` (Homebrew,
      `mobai-app/tap/simslim`) disables background daemons a simulator doesn't need:
      roughly 245 processes / 3.1 GB down to 88 / 1.0 GB on an iPhone 17. Find the UDID
      with `xcrun simctl list devices`, then:
      ```
      simslim on <udid>                  # persist + reboot slim; `simslim off <udid>` reverts
      simslim on <udid> --except store   # keep push + StoreKit
      simslim watch                      # slim parallel-testing clones as they boot
      ```
      Use a stock boot for push-notification, StoreKit/paywall, iCloud/Keychain, HealthKit,
      Photos-picker, or universal-link work, or keep just the needed category with
      `--except` (`simslim profiles` lists them). `simslim doctor <udid>` confirms nothing
      you need broke.
- [ ] **Visual/screen-touching change: fill the PR's `## Screenshots` section.** A simple
      single-screen UI change gets `/ios-pr-screenshots`; a multi-screen or logic-heavy
      change you verify in the simulator instead gets one sentence justifying the skip.
      Full shipping steps: [`SHIPPING.md`](SHIPPING.md).

## 6. Merging

`main` requires status checks (`test`, `ios-ci`, `ios-compat`, `agents-symlink`, `label`,
`Vercel`). Once a PR is approved to merge, enable GitHub's native auto-merge —
`gh pr merge --auto --squash` — and move on. Do not poll CI or wait on a human to click
merge; GitHub merges when the required checks pass. If a check fails, the CI monitor
reports it.
