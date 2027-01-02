import Foundation
import Testing

@testable import Depth

#if INTERNAL_BUILD
    @Suite struct FirstRunResetTests {
        @Test func wipesEverySettingOnlyOnceScheduled() throws {
            let domain = "FirstRunResetTests"
            let defaults = try #require(UserDefaults(suiteName: domain))
            defer { defaults.removePersistentDomain(forName: domain) }
            defaults.removePersistentDomain(forName: domain)
            let preferences = UserPreferences(defaults: defaults)
            preferences.favoriteTeamId = "seahawks"
            preferences.markOnboardingSeen()

            FirstRunReset.applyIfPending(defaults: defaults, domain: domain)
            #expect(preferences.favoriteTeamId == "seahawks")

            FirstRunReset.schedule(defaults: defaults)
            FirstRunReset.applyIfPending(defaults: defaults, domain: domain)
            #expect(preferences.favoriteTeamId == nil)
            #expect(!preferences.hasSeenOnboarding)
            #expect(FirstRunReset.showsNotificationStep(defaults: defaults))
        }
    }
#endif
