---
paths:
  - "DepthTests/**"
  - "DepthUITests/**"
---

# iOS tests

- `DepthTests` uses Swift Testing; the UI test targets use XCTest.
- UI tests are hermetic by default (`UI_TESTING_FIXTURE_BACKEND`, `Depth/Fixtures/UITestFixtures.json`). Live-backend suites run under the `Depth Stage` scheme; Debug points at local `supabase start`.
- Domain parity tests load `web/fixtures/domain/*.json`, generated from the TypeScript implementation.
- Slim the simulator before booting it (`simslim on <udid>`); use a stock boot for push, StoreKit, iCloud, HealthKit, Photos picker or universal links.
