---
paths:
  - "Depth/**"
  - "project.yml"
---

# iOS app code

Layout: `App/`, `Data/` (DTOs, mappers, repositories), `Domain/` (pure types and logic), `Features/<Name>/` (View + ViewModel), `Support/` (shared primitives).

- `DepthEnvironment` is the composition root; wire new services there.
- One `@Observable @MainActor` ViewModel per screen with a `LoadState` enum and an injected `DepthRepository`. `TeamStatsViewModel` is the reference shape.
- A cache read failure must fall back to a live fetch, never crash (see `DepthEnvironment.modelContainer`).
- Custom depth orders go through `OverrideSyncService`; change the sync preference with `setSyncEnabled(_:userId:)`.
- Check `Support/` before writing a primitive, and extend one before forking it.
- `DesignTokens.swift` mirrors `backend/components/ui/tokens.ts`. Use the `Spacing` and `Radius` steps, not literals.
- Don't silence concurrency warnings with `@unchecked Sendable` or `nonisolated(unsafe)` without understanding why they fired.
- Formatting is `scripts/format-swift.sh` (also the pre-commit hook). SwiftLint only warns; a new force unwrap needs a reason.
- Tap targets: put `.contentShape` on the button label after padding. For padded text fields, route container taps to a `@FocusState`. Verify with coordinate taps at the padding edges.
- Comments explain implementation only: no ticket IDs, private paths, names or decision history (`npm run check:public-comments` from `backend/`).
