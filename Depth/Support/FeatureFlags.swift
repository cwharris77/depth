import Foundation
import Observation

/// Every feature flag in the app. A flag exists only as a case here, with its metadata in
/// `definition`; code reads it through `FeatureFlagStore.isEnabled(_:)`.
///
/// To add one: add a case, give it a definition dated today, and gate the unfinished UI
/// on it. To launch: set `launched: true` so Release builds turn it on. Then delete the
/// case and its dead code path in the next release.
/// `everyFeatureFlagIsWithinItsLifetime()` fails once a flag outlives `maximumLifetime`.
enum FeatureFlag: CaseIterable, Sendable {
    /// Roles a player holds on top of his position: the nickel back's on-field mark, and
    /// past-season kick and punt returners.
    case rosterRoles
    case feedbackReports
    case playerPlayoffStats
    case historicalFormations
    case defensePersonnelDetail
    /// Custom depth orders sync by edit time, with unsent changes retried.
    case overrideSync
    /// The Stats page's Season Identity told from the team file's storyline signals.
    case seasonStorylines

    var definition: FeatureFlagDefinition {
        switch self {
        case .rosterRoles:
            FeatureFlagDefinition(
                key: "rosterRoles",
                summary: "Nickel mark and past-season returners",
                kind: .release,
                added: "2026-12-01",
                launched: false)
        case .historicalFormations:
            FeatureFlagDefinition(
                key: "historicalFormations",
                summary: "Charted formations in historical seasons",
                kind: .release,
                added: "2026-12-02",
                launched: false)
        case .defensePersonnelDetail:
            FeatureFlagDefinition(
                key: "defensePersonnelDetail",
                summary: "Charted defense personnel on the field",
                kind: .release,
                added: "2026-12-02",
                launched: false)
        case .overrideSync:
            FeatureFlagDefinition(
                key: "overrideSync",
                summary: "Depth order sync that keeps offline edits",
                kind: .release,
                added: "2026-12-04",
                launched: true)
        case .seasonStorylines:
            FeatureFlagDefinition(
                key: "seasonStorylines",
                summary: "Season storylines on team Stats",
                kind: .release,
                added: "2026-12-07",
                launched: false)
        case .feedbackReports:
            FeatureFlagDefinition(
                key: "feedbackReports",
                summary: "Feedback and data reports",
                kind: .release,
                added: "2026-11-10",
                launched: false)
        case .playerPlayoffStats:
            FeatureFlagDefinition(
                key: "playerPlayoffStats",
                summary: "Playoff season stats on player profiles",
                kind: .release,
                added: "2026-12-02",
                launched: false)
        }
    }

    /// How long a flag may exist, counted from `FeatureFlagDefinition.added`.
    static let maximumLifetime: TimeInterval = 56 * 24 * 60 * 60
}

struct FeatureFlagDefinition: Sendable, Equatable {
    enum Kind: String, Sendable {
        /// Hides merged-but-unfinished work. Compiled in, never fetched.
        case release
    }

    /// Stable identifier, also the suffix of the internal-build override key
    /// (`featureFlag.<key>`), so it can be set from a launch argument:
    /// `-featureFlag.<key> YES`.
    let key: String
    /// One line shown on the internal flag screen.
    let summary: String
    let kind: Kind
    /// The day the flag was added, `yyyy-MM-dd`. Starts the lifetime clock.
    let added: String
    /// True once the feature has shipped. Release builds read only this value.
    let launched: Bool

    var addedDate: Date? {
        try? Date(added, strategy: .iso8601.year().month().day())
    }

    var removeBy: Date? {
        addedDate?.addingTimeInterval(FeatureFlag.maximumLifetime)
    }

    /// Internal builds default every flag on so unfinished work can be exercised, and
    /// honor a local override. Release builds ignore overrides entirely.
    func isEnabled(internalBuild: Bool, override: Bool?) -> Bool {
        guard internalBuild else { return launched }
        return override ?? true
    }
}

@MainActor
@Observable
final class FeatureFlagStore {
    nonisolated static let isInternalBuild: Bool = {
        #if INTERNAL_BUILD
            return true
        #else
            return false
        #endif
    }()

    let isInternalBuild: Bool
    let definitions: [FeatureFlagDefinition]
    private(set) var overrides: [String: Bool]
    @ObservationIgnored private let defaults: UserDefaults

    init(
        definitions: [FeatureFlagDefinition] = FeatureFlag.allCases.map(\.definition),
        defaults: UserDefaults = .standard,
        isInternalBuild: Bool = FeatureFlagStore.isInternalBuild
    ) {
        self.definitions = definitions
        self.defaults = defaults
        self.isInternalBuild = isInternalBuild
        var overrides: [String: Bool] = [:]
        if isInternalBuild {
            for definition in definitions {
                let key = Self.overrideKey(definition.key)
                if defaults.object(forKey: key) != nil {
                    overrides[definition.key] = defaults.bool(forKey: key)
                }
            }
        }
        // Store-listing captures show only shipped behavior, whatever the build's defaults.
        if isInternalBuild,
            ProcessInfo.processInfo.arguments.contains("UI_TESTING_APPSTORE_SCREENSHOTS")
        {
            for definition in definitions {
                overrides[definition.key] = definition.launched
            }
        }
        self.overrides = overrides
    }

    func isEnabled(_ flag: FeatureFlag) -> Bool {
        isEnabled(flag.definition)
    }

    func isEnabled(_ definition: FeatureFlagDefinition) -> Bool {
        definition.isEnabled(
            internalBuild: isInternalBuild, override: overrides[definition.key])
    }

    /// Sets or clears (`nil`) a local override. A no-op outside internal builds.
    func setOverride(_ value: Bool?, for definition: FeatureFlagDefinition) {
        guard isInternalBuild else { return }
        let key = Self.overrideKey(definition.key)
        if let value {
            defaults.set(value, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
        overrides[definition.key] = value
    }

    static func overrideKey(_ flagKey: String) -> String {
        "featureFlag.\(flagKey)"
    }
}
