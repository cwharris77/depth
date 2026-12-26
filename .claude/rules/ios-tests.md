---
paths:
  - "DepthTests/**"
  - "DepthUITests/**"
---

# iOS tests

- `DepthTests` uses Swift Testing; the UI test targets use XCTest.
- UI tests are hermetic by default (`UI_TESTING_FIXTURE_BACKEND`, `Depth/Fixtures/UITestFixtures.json`). Live-backend suites run under the `Depth Stage` scheme; Debug points at local `supabase start`.
- Snapshot references (`DepthTests/__Snapshots__/`) must be recorded on CI's simulator and Xcode, never locally. Push the branch, then run `gh workflow run record-snapshots.yml --ref <branch> -f tests='shareCard blockingUpdate'` (`DepthSnapshotTests` function names). When the run passes, `gh run download <run-id> -n snapshot-references -D <empty-dir>`, copy the PNGs over `DepthTests/__Snapshots__/DepthSnapshotTests/` and commit them. GitHub accepts the dispatch only once the workflow is on `main`, and the branch must contain the file too.
- Domain parity tests load `backend/fixtures/domain/*.json`, generated from the TypeScript implementation.
- Slim the simulator before booting it (`simslim on <udid>`); use a stock boot for push, StoreKit, iCloud, HealthKit, Photos picker or universal links.
