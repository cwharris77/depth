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
    case personalChart
    case fieldAvailability
    case playerPlayoffStats
    case historicalFormations
    /// The Stats page's Season Identity told from the team file's storyline signals.
    case seasonStorylines
    /// The team-uniform look: team-colored surfaces, uniform stripes, flat buttons and visor
    /// tabs. Every screen of it reads this one flag until the whole look launches.
    case uniformLook
    /// The Feed root tab. Needs `uniformLook` too.
    case feedTab
    /// The league bracket opened from the Schedule page's Playoffs tab.
    case playoffBracket
    /// The bracket redrawn in team colors, projected before the field is set, with cards for it
    /// on the Feed and the Schedule. Needs `uniformLook` too.
    case bracketRedesign
    /// Settings led by the team, the wall of followed teams, themed email sign-in, and the feed
    /// without its title menu. Needs `uniformLook` too.
    case settingsRedesign
    /// The feed follows the reader's teams and adds league highlights. Needs `settingsRedesign`.
    case leagueHighlights
    case postgameStories

    var definition: FeatureFlagDefinition {
        switch self {
        case .fieldAvailability:
            FeatureFlagDefinition(
                key: "fieldAvailability", summary: "Listed players and next up on the field",
                kind: .release, added: "2026-12-30", launched: false)
        case .personalChart:
            FeatureFlagDefinition(
                key: "personalChart", summary: "Separate Team and My Chart",
                kind: .release, added: "2026-12-30", launched: false)
        case .rosterRoles:
            FeatureFlagDefinition(
                key: "rosterRoles",
                summary: "Nickel mark and past-season returners",
                kind: .release,
                added: "2026-12-01",
                launched: true)
        case .historicalFormations:
            FeatureFlagDefinition(
                key: "historicalFormations",
                summary: "Charted formations in historical seasons",
                kind: .release,
                added: "2026-12-02",
                launched: true)
        case .seasonStorylines:
            FeatureFlagDefinition(
                key: "seasonStorylines",
                summary: "Season storylines on team Stats",
                kind: .release,
                added: "2026-12-07",
                launched: true)
        case .uniformLook:
            FeatureFlagDefinition(
                key: "uniformLook",
                summary: "Team uniform look: colors, stripes, visor tabs",
                kind: .release,
                added: "2026-12-21",
                launched: true)
        case .feedTab:
            FeatureFlagDefinition(
                key: "feedTab",
                summary: "Feed tab: what changed around the league",
                kind: .release,
                added: "2026-12-23",
                launched: true)
        case .playoffBracket:
            FeatureFlagDefinition(
                key: "playoffBracket",
                summary: "League playoff bracket on the Playoffs tab",
                kind: .release,
                added: "2026-12-24",
                launched: true)
        case .bracketRedesign:
            FeatureFlagDefinition(
                key: "bracketRedesign",
                summary: "Team-colored bracket, playoff projections and cards",
                kind: .release,
                added: "2026-12-28",
                launched: true)
        case .settingsRedesign:
            FeatureFlagDefinition(
                key: "settingsRedesign",
                summary: "Redesigned Settings, followed teams and sign-in",
                kind: .release,
                added: "2026-12-25",
                launched: true)
        case .leagueHighlights:
            FeatureFlagDefinition(
                key: "leagueHighlights",
                summary: "Feed redesign: followed teams, league highlights, longer history",
                kind: .release,
                added: "2026-12-28",
                launched: false)
        case .postgameStories:
            FeatureFlagDefinition(
                key: "postgameStories",
                summary: "Game stories under Around the league",
                kind: .release,
                added: "2026-12-29",
                launched: false)
        case .playerPlayoffStats:
            FeatureFlagDefinition(
                key: "playerPlayoffStats",
                summary: "Playoff season stats on player profiles",
                kind: .release,
                added: "2026-12-02",
                launched: true)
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
