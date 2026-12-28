#if UITEST_FIXTURES
    import SnapshotTesting
    import SwiftUI
    import Testing
    import UIKit
    @testable import Depth

    // SwiftUI visual-regression snapshots for the primary data-driven surfaces. They render a
    // view synchronously from the checked-in fixture
    // bundle, so a visual change is a fast, deterministic unit-test failure rather than a
    // booted-simulator screenshot uploaded to Cloudinary.
    //
    // Scope note: only views that render from plain data or an injected view model are covered.
    // Views that load in `.task` are deliberately excluded — a synchronous snapshot would
    // capture their loading skeleton, which is not the regression we care about.
    //
    // References live in DepthTests/__Snapshots__/DepthSnapshotTests/ and are recorded on
    // the simulator/OS CI uses (swift-snapshot-testing requires the same renderer to compare).
    // A missing or changed reference fails the test; nothing is silently updated. Re-record
    // intentionally by deleting the reference (or running with the record trait).
    //
    // Serialized because some tests override a feature flag that every test in the process
    // shares: run in parallel, one test clears the override while another is still loading.
    @MainActor
    @Suite(.serialized) struct DepthSnapshotTests {
        /// The fixture bundle the hermetic UI suite also runs on.
        private var repository: FixtureDepthRepository { FixtureDepthRepository.load() }

        /// A current-flagship logical size; `SwiftUISnapshotLayout.fixed` keeps the output
        /// independent of whatever simulator the test happens to run on.
        private static let phone = SwiftUISnapshotLayout.fixed(width: 393, height: 852)

        /// Pinned so the render does not inherit the host simulator's appearance or scale:
        /// the app forces dark at its root, but snapshots host views below that root, so an
        /// unpinned trait collection renders light on a light-mode simulator and fails
        /// against the dark CI references with a large perceptual mismatch.
        private static let traits = UITraitCollection { traits in
            traits.userInterfaceStyle = .dark
            traits.displayScale = 3
        }

        /// The blocking update gate's backdrop — the launch-screen mark on the launch background.
        /// The update alert itself is a system presentation a synchronous image snapshot cannot
        /// capture; `testForcedUpdateAlertIsRepresentedAfterTappingUpdate` covers it.
        @Test func blockingUpdate() {
            assertSnapshot(
                of: BlockingUpdateView(
                    maintenanceMessage: "Depth is getting an update. Update to keep watching."
                ),
                as: .image(perceptualPrecision: 0.98, layout: Self.phone, traits: Self.traits)
            )
        }

        /// The signature surface: the depth-chart field with a real fixture roster on it.
        @Test func depthChartFieldOffense() async throws {
            let snapshot = try await repository.teamSnapshot(teamId: "bills")
            assertSnapshot(
                of: DepthChartFieldView(
                    snapshot: snapshot, unit: .offense, onSelectPlayer: { _ in }),
                as: .image(
                    perceptualPrecision: 0.98, layout: .fixed(width: 393, height: 760),
                    traits: Self.traits)
            )
        }

        @Test func depthChartFieldDefense() async throws {
            let snapshot = try await repository.teamSnapshot(teamId: "bills")
            assertSnapshot(
                of: DepthChartFieldView(
                    snapshot: snapshot, unit: .defense, onSelectPlayer: { _ in }),
                as: .image(
                    perceptualPrecision: 0.98, layout: .fixed(width: 393, height: 760),
                    traits: Self.traits)
            )
        }

        @Test func depthChartFieldSpecialTeams() async throws {
            let snapshot = try await repository.teamSnapshot(teamId: "bills")
            assertSnapshot(
                of: DepthChartFieldView(
                    snapshot: snapshot, unit: .special, onSelectPlayer: { _ in }),
                as: .image(
                    perceptualPrecision: 0.98, layout: .fixed(width: 393, height: 760),
                    traits: Self.traits)
            )
        }

        /// The off-screen share card (600×315, half the web OG raster).
        @Test func shareCard() async throws {
            let snapshot = try await repository.teamSnapshot(teamId: "bills")
            assertSnapshot(
                of: ShareCardView(team: snapshot.team, starters: featuredStarters(from: snapshot)),
                as: .image(
                    perceptualPrecision: 0.98, layout: .fixed(width: 600, height: 315),
                    traits: Self.traits)
            )
        }

        /// The references show the initials that stand in while a photo loads. A photo another
        /// test has already downloaded is drawn on the first frame, so this one never loads.
        private func withUnloadedPhoto(_ player: Player?) throws -> Player {
            let player = try #require(player, "the Bills fixture should include a QB")
            var fields = try #require(
                JSONSerialization.jsonObject(with: JSONEncoder().encode(player))
                    as? [String: Any])
            fields["photoUrl"] = "unavailable:photo"
            return try JSONDecoder().decode(
                Player.self, from: JSONSerialization.data(withJSONObject: fields))
        }

        /// The merged player profile as the depth chart pushes it: jersey band, vitals, and the
        /// read-only DEPTH CHART section. Stats resolve in `.task`, so the ledger renders its
        /// skeleton here — the section order and depth rows are what this guards.
        @Test func playerProfileWithDepth() async throws {
            // Test builds default every flag on; this reference shows the shipped profile.
            let flags = DepthEnvironment.featureFlags
            flags.setOverride(false, for: FeatureFlag.uniformLook.definition)
            defer { flags.setOverride(nil, for: FeatureFlag.uniformLook.definition) }
            let snapshot = try await repository.teamSnapshot(teamId: "bills")
            let quarterbacks = snapshot.players.filter { $0.position == .qb }
            let starter = try withUnloadedPhoto(quarterbacks.first)
            #expect(quarterbacks.count >= 2)
            assertSnapshot(
                of: NavigationStack {
                    PlayerProfileView(
                        player: starter,
                        team: snapshot.team,
                        repository: repository,
                        depthContext: PlayerDepthContext(
                            jobs: { _ in [DepthJob(position: .qb, players: quarterbacks)] },
                            customPositions: [])
                    )
                },
                as: .image(perceptualPrecision: 0.98, layout: Self.phone, traits: Self.traits)
            )
        }

        /// The same profile at an accessibility content size. This is the real guard on the
        /// vitals strip reflowing to one vital per line: a UI test can only measure
        /// the strip's total height (a two-line wrap and a full stack both clear any threshold),
        /// because the strip is a single accessibility element with no per-vital children to
        /// query. A rendered reference compares the actual arrangement.
        @Test func playerProfileAccessibilitySize() async throws {
            // Test builds default every flag on; this reference shows the shipped profile.
            let flags = DepthEnvironment.featureFlags
            flags.setOverride(false, for: FeatureFlag.uniformLook.definition)
            defer { flags.setOverride(nil, for: FeatureFlag.uniformLook.definition) }
            let snapshot = try await repository.teamSnapshot(teamId: "bills")
            let quarterbacks = snapshot.players.filter { $0.position == .qb }
            let starter = try withUnloadedPhoto(quarterbacks.first)
            assertSnapshot(
                of: NavigationStack {
                    PlayerProfileView(
                        player: starter,
                        team: snapshot.team,
                        repository: repository,
                        depthContext: PlayerDepthContext(
                            jobs: { _ in [DepthJob(position: .qb, players: quarterbacks)] },
                            customPositions: [])
                    )
                }
                .environment(\.dynamicTypeSize, .accessibility3),
                // Taller than `phone`: at AX3 the jersey band alone pushes the vitals strip past
                // an 852-point frame, and a clipped strip would prove nothing.
                as: .image(
                    perceptualPrecision: 0.98, layout: .fixed(width: 393, height: 1200),
                    traits: Self.traits)
            )
        }

        /// Edit mode's reorder surface for one position: drag rows, no CUSTOM state yet.
        @Test func positionReorderSheet() async throws {
            let snapshot = try await repository.teamSnapshot(teamId: "bills")
            let quarterbacks = snapshot.players.filter { $0.position == .qb }
            let starter = try #require(quarterbacks.first, "the Bills fixture should include a QB")
            assertSnapshot(
                of: PositionReorderSheet(
                    position: .qb, players: quarterbacks, defaultOrder: quarterbacks,
                    isCustom: false,
                    highlightedPlayerID: starter.id, accent: DesignTokens.Colors.accent,
                    onReorder: { _ in }, onReset: {}
                ),
                as: .image(perceptualPrecision: 0.98, layout: Self.phone, traits: Self.traits)
            )
        }

        /// A reordered position: CUSTOM tag and Reset above the drag rows.
        @Test func positionReorderSheetCustom() async throws {
            let snapshot = try await repository.teamSnapshot(teamId: "bills")
            let quarterbacks = snapshot.players.filter { $0.position == .qb }
            let starter = try #require(quarterbacks.first, "the Bills fixture should include a QB")
            assertSnapshot(
                of: PositionReorderSheet(
                    position: .qb, players: Array(quarterbacks.reversed()),
                    defaultOrder: quarterbacks,
                    isCustom: true, highlightedPlayerID: starter.id,
                    accent: DesignTokens.Colors.accent,
                    onReorder: { _ in }, onReset: {}
                ),
                as: .image(perceptualPrecision: 0.98, layout: Self.phone, traits: Self.traits)
            )
        }
    }
#endif
