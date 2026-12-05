#if UITEST_FIXTURES
    import Foundation
    import Testing
    @testable import Depth

    /// Verifies the fixture bundle the hermetic UI suite depends on: it decodes, it serves the
    /// teams the journeys open, and a missing entry fails loudly rather than rendering empty.
    ///
    /// `FixtureDepthRepository.load()` reads `Bundle.main` — under a hosted unit test that is
    /// the Depth app, so this also proves the JSON is actually bundled, not just present on disk.
    struct FixtureDepthRepositoryTests {
        @Test func bundledFixtureDecodesDirectly() throws {
            let url = try #require(
                Bundle.main.url(forResource: "UITestFixtures", withExtension: "json"))
            _ = try JSONDecoder().decode(UITestFixtureBundle.self, from: Data(contentsOf: url))
        }

        @Test func bundleDecodesAndServesTheJourneyTeams() async throws {
            let repo = FixtureDepthRepository.load()

            let teams = try await repo.teams()
            #expect(teams.count == 32)

            // The two teams the hermetic journeys open and the fields they assert on.
            let bills = try await repo.teamSnapshot(teamId: "bills")
            #expect(bills.team.id == "bills")
            #expect(!bills.players.isEmpty)
            #expect(try await repo.teamSnapshot(teamId: "seahawks").team.id == "seahawks")

            #expect(!(try await repo.listUniforms()).isEmpty)

            let schedule = try await repo.teamSchedule(teamId: "bills", season: nil)
            #expect(!schedule.games.isEmpty)
        }

        @Test func missingTeamFailsLoudlyRatherThanRenderingEmpty() async {
            let repo = FixtureDepthRepository.load()
            await #expect(throws: DepthError.notFound) {
                _ = try await repo.teamSnapshot(teamId: "no-such-team")
            }
        }

        @Test(arguments: ["teamSchedule", "teamStats", "playerStats"])
        func namedFailureThrowsOfflineOnEveryCallAndLeavesOtherReadsAlone(call: String)
            async throws
        {
            let repo = FixtureDepthRepository.load(arguments: ["UI_TESTING_FIXTURE_FAIL=\(call)"])
            let reads: [String: () async throws -> Void] = [
                "teamSchedule": { _ = try await repo.teamSchedule(teamId: "bills", season: nil) },
                "teamStats": { _ = try await repo.teamStats(teamId: "bills") },
                "playerStats": { _ = try await repo.playerStats(playerId: "any", teamId: nil) },
            ]

            for (name, read) in reads {
                if name == call {
                    await #expect(throws: DepthError.offline) { try await read() }
                    await #expect(throws: DepthError.offline) { try await read() }
                } else {
                    await #expect(throws: Never.self) { try await read() }
                }
            }
            #expect(try await repo.teamSnapshot(teamId: "bills").team.id == "bills")
        }

        @Test func noFailureArgumentLeavesNamedReadsServingFixtures() async throws {
            let repo = FixtureDepthRepository.load(arguments: [])

            #expect(!(try await repo.teamSchedule(teamId: "bills", season: nil)).games.isEmpty)
            _ = try await repo.teamStats(teamId: "bills")
            _ = try await repo.playerStats(playerId: "any", teamId: nil)
        }
    }
#endif
