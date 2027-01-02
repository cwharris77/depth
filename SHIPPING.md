# Shipping (depth)

Depth-specific rules layered on the global `ship-pr` skill (its step 0 reads this file first; where the two conflict, this file wins). The general flow — find the board ticket, branch, verify, shallow review, commit, PR, CI, squash-merge, close the ticket — lives in that skill. This file only carries what is different here. Background: `CLAUDE.md` §3 (conventions) and §5 (quality bar). The PR is not shippable until §5's "Any code PR" checklist passes.

## Verify (skill step 3)

**Run only what your diff touches.** A pull request does not wait for a macOS runner: hosted runners are scarce enough that the queue cost more than the check was worth, so merge evidence is the targeted local tests and Staging `build-for-testing` below, reported in the PR body. The clean-environment check runs after merge — build plus all unit tests on every push to `main`, the whole UI suite on every `ios-v*` tag, before the build is submitted — so a regression your targeted run missed shows up there; fix it forward. The one PR exception is a diff touching config/env or adding a secret-shaped string, which still runs the macOS job (archive secret scan, `project.yml` drift check) before merge. When a change could break an existing journey, run that journey locally.

- **iOS diff:** targeted `xcodebuild … -only-testing:` scoped to the changed suite(s) — invocation in `CLAUDE.md` §5. Swift Testing free functions need the parentheses in the filter (`DepthTests/someTest()`) or the filter silently matches nothing and xcodebuild still prints `** TEST SUCCEEDED **`.
- **Before pushing an iOS diff:** build Staging once with `xcodebuild -project Depth.xcodeproj -scheme 'Depth Stage' -destination 'platform=iOS Simulator,id=…' -configuration Staging build-for-testing`. Targeted Debug tests do not cover Staging/Release type-checker limits. Check `git diff -- Depth.xcodeproj` afterward; regenerate with `xcodegen generate` if Xcode rewrote an unintended scheme.
- **Backend-touching diff** (`backend/`): `npm run format`, `npx tsc --noEmit`, `npm run lint`, and `npm test -- <path-or-pattern>` scoped to the changed area — never a bare `npm test`.
- **UI-visible change:** run it in the simulator, exercise the actual flow, and write one concrete sentence of what you saw, e.g. "on Seahawks the arrows point at Saints and Steelers; tapping next lands on the Steelers page". It goes in the PR body verbatim as `Verified live: …`.
- **False-positive test failures:** before treating a failure as real, confirm the failing file paths are inside the working tree. `.worktrees/` and `.claude/worktrees/` sibling checkouts hold their own copy of the suite and deps; a stale copy failing there says nothing about your change. If every failure traces to one of those paths, the run is a false positive — and if `vitest.config.*`'s `exclude` doesn't already cover the sibling worktree directory in play, fix the config rather than working around it per run.

## Full UI suite before a release

Pushing the `ios-v<version>` tag starts the full suite. Wait for it to pass before submitting the build. Hosted macOS runners are sometimes never assigned; if the run ends without starting, use `gh run rerun <run-id>`. To run it on any other ref, such as a finished UI change that hasn't been cut yet: `gh workflow run ios-ci.yml --ref <branch-or-tag>`.

## iPhone Duo check

Run this on the iPhone Duo simulator at two points: on any PR that adds or changes a screen, and on the release candidate before submission.

1. Launch the app and visit the changed screens (for a release: every tab, plus each screen the train touched and each full-screen view).
2. Check each in the closed, open and half-open postures, and fold and unfold while the screen is showing.
3. Look for clipped or stretched content, controls under bars or safe areas, lost scroll position or selection, and orientation locks that leave the screen unusable.

State in the PR body which postures were checked, or why the change has no layout effect. A release is not submitted with an unchecked or broken posture.

## Feature flags

`main` ships at every release cut, so anything merged reaches the App Store at the next cut.

**When to flag.** Gate the work when any of these hold; otherwise ship it unflagged:

- Any part of it is user-visible before the whole feature is complete and fully tested. The unit is the feature (an epic, or any multi-PR feature), not the PR or ticket: the first visible piece adds the flag, every later piece reads it, and the flag launches only when the last piece is verified.
- It is the train's risky change: a backend contract, navigation/IA, or a new data source (`risky: true` on the ticket).
- It touches sign-in, account state or user data.
- It needs time on real devices before users see it.

Bug fixes, copy changes and small self-contained changes finished in one PR are not flagged. Decide when the work starts (record it as the ticket's `flag:`), not when it ships.

**Testing a flagged feature.** TestFlight builds use the Release configuration, so a flag that isn't launched is off there. Exercise unlaunched work on Debug or Staging builds (simulator, or a device run from Xcode). Its first TestFlight exposure is the train whose cut includes the launch PR; that train's upgrade test is the release-config check before submission.

- **Add:** a case in `FeatureFlag` (`Depth/Support/FeatureFlags.swift`) with `added:` set to today and `launched: false`; gate the UI on `DepthEnvironment.featureFlags.isEnabled(.<flag>)`. Never gate a feature on `#if DEBUG` or a build condition directly. Set the ticket's `flag:` frontmatter to the case name.
- **Exercise it:** Debug and Staging builds default every flag on; Settings → Feature Flags flips one at runtime, and UI tests can pass `-featureFlag.<key> NO` as a launch argument.
- **Launch:** a PR that sets `launched: true`, merged before the cut of the release it ships in.
- **Remove:** in the next release, delete the case and the dead code path. `everyFeatureFlagIsWithinItsLifetime()` fails eight weeks after `added`, so a stale flag blocks CI until it is gone.

## Notification sender environments

**Send team notifications** uses the selected GitHub environment's `SUPABASE_URL`, `SUPABASE_SECRET_KEY`, `APNS_KEY_P8`, `APNS_KEY_ID`, and `APNS_TEAM_ID` secrets, plus its `PUSH_SENDER_ENABLED` variable. Staging uses the existing `STAGING_` prefix for all five secret names; production uses the unprefixed names. Manual runs choose `production` or `staging`; successful ESPN or nflverse ingestion on `main` automatically runs only production. Set `PUSH_SENDER_ENABLED` to exactly `true` to send; missing or other values pause delivery. Missing required credentials fail the enabled sender before it claims deliveries. Repository secrets and variables can supply fallback values, so remove obsolete repository-level copies after configuring both environments if credentials must be environment-only.

Synthetic test sends use only **Test staging push notification**, never **Send team notifications**.

## Staging push-notification proof

Use **Test staging push notification** from the Actions tab only after the physical iPhone has the Staging build installed, has granted notification permission, and has registered its chosen team and notification tier in Settings. The workflow's default `paused` mode creates and removes a synthetic fixture without sending. For one delivery test, choose `send_staging_fixture`; it uses only the `staging` environment's staging Supabase and APNs secrets, sends the one run-scoped fixture event, reruns the sender to show that the delivery ledger prevents a second send, and removes the fixture plus its cascaded delivery records even if the send step fails. Inspect the notification on the iPhone, confirm it opens the selected team's depth chart, and retain the Actions log showing the second sender run reported zero sends. Do not use the shared **Send team notifications** workflow for this proof.

## Commit (skill step 5)

Scope comes from the list in `backend/CLAUDE.md` §3; a new scope only if the area is genuinely new (no `feat(misc):`).

## PR (skill step 6)

`gh pr create --body` bypasses the template, so build the body from a copy of `.github/pull_request_template.md` and fill What / Why / Tests / Verified live / Screenshots.

**The `## Screenshots` section is required, not optional.** There is no screenshot CI gate, but simple UI changes still get a capture:

- **Simple UI change** (single screen, no complex flow or logic): after the PR exists, run `/ios-pr-screenshots` — it captures the changed screen and fills the block between the `screenshots-start` / `screenshots-end` sentinels.
- **Multi-screen or logic-heavy change** you are validating in the simulator yourself: skip the capture and replace the block with one sentence justifying the skip (`gh pr edit <N> --body-file`). Never leave the placeholder text in place.

Stacked PRs use `gh stack` (see the global workflow) — do not retarget by hand.

## What waits for approval (skill step 7)

A PR that introduces a new look or changes how something is used waits for the maintainer. Add the `needs-owner` label (`gh pr edit <N> --add-label needs-owner`), put screenshots of the result in the body, and do not merge it. The Sunday list in Discord shows those screenshots, and a yes there merges the PR. If you push after that, it has to be shown again.

The same label and wait apply to anything that deletes data or touches sign-in, security or money.

Everything else merges after the independent review and passing checks. That includes small changes that follow an approved look; those still get screenshots. A PR with this label always needs screenshots, including multi-screen changes.

## After merge (skill step 8)

- **App-touching PR** (`Depth/`, `project.yml`): when you set the ticket to `Done`, also set `release:` to the open train (the lowest-version release note whose `status` is `planning`). Quote the version (`release: "1.2"`) so `1.10` never reads as `1.1`. Backend-only and web-only PRs don't ride a train and get no `release:`.
- **Flagged work** stays out of `Done` until its launch PR merges: dark merges are progress, not delivery. The ticket's `release:` is the train that carries the launch, because that is when users see it.

- If uncommitted work has to survive `git checkout main && git pull`, never pair an unconditional `git stash` with an unconditional `git stash pop`: the stash is a shared, session-spanning stack, and a no-op push (nothing was dirty) followed by a blind pop can resurrect an unrelated older stash. Check `git status --porcelain` first and skip the pair on a clean tree; otherwise capture the stash's identity (`git stash list` before and after, or `git stash create`) and pop only that ref. A pop that conflicts in a file you never touched means you popped the wrong stash — stop and inspect, don't resolve through it.

## Red flags specific to this repo

- "It's a simple UI tweak, screenshots are overkill" — that is exactly what `/ios-pr-screenshots` is for; skipping is only for multi-screen/logic work, and even then the section needs a sentence, not silence.
- "I'll describe expected behavior in the body" — the body reports observed behavior.
- "I'll run the whole suite to be safe" — main-push CI and the release run already do; a targeted run is the point.
