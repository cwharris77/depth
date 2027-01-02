import Foundation
import Observation

enum TutorialID: String, CaseIterable, Identifiable {
    case roster
    case schedule
    case compare

    var id: String { rawValue }

    var rootTab: RootTab {
        switch self {
        case .roster, .schedule: .depthCharts
        case .compare: .compare
        }
    }
}

enum TutorialTeamPage: Equatable {
    case roster
    case schedule
}

/// What the first run needs to know to offer its two setup steps, picking a team and
/// turning on notifications about it.
struct OnboardingSetup {
    var hasFavoriteTeam: @MainActor () -> Bool
    /// True while the system has never been asked for notification permission.
    var canAskForNotifications: @MainActor () -> Bool
    var followsTeams: @MainActor () -> Bool = { false }
}

@MainActor
@Observable
final class OnboardingController {
    enum Phase: Equatable {
        case hidden
        case welcome
        case pickTeam
        case notifications
        case coachmark(Int)

        /// The full-screen steps shown before the app itself.
        var isFullScreen: Bool {
            switch self {
            case .welcome, .pickTeam, .notifications: true
            case .hidden, .coachmark: false
            }
        }
    }

    private(set) var phase: Phase = .hidden
    private(set) var activeTutorial: TutorialID?
    private(set) var teamPageRouteToken = 0
    private(set) var requestedTeamPage: TutorialTeamPage?
    var activeTab: RootTab = .depthCharts

    /// Set by the root view. At accessibility text sizes the page has no wristband, so the
    /// tour keeps to the controls that are there.
    var isAccessibilitySize = false

    private let preferences: UserPreferences
    private let setup: OnboardingSetup?
    private let isNewLook: @MainActor () -> Bool
    private let hasFeedTab: @MainActor () -> Bool
    private let resetFieldTab: @MainActor () -> Void
    private var activeSteps: [CoachmarkStep] = []
    /// True while the running tour is the uniform look's walkthrough.
    private(set) var isWalkthrough = false
    /// True from the welcome screen until the tour it leads to ends. Skipping during it
    /// turns off every page's hints, not just the one on screen.
    private var isWelcomeTour = false
    /// True when the welcome screen was reopened from Settings, which goes straight to
    /// the tour.
    private var isReplay = false
    private(set) var hasEvaluatedLaunch = false
    private(set) var isReturningNotificationStep = false

    init(
        preferences: UserPreferences, setup: OnboardingSetup? = nil,
        isNewLook: @escaping @MainActor () -> Bool = { false },
        hasFeedTab: @escaping @MainActor () -> Bool = { false },
        resetFieldTab: @escaping @MainActor () -> Void = {}
    ) {
        self.preferences = preferences
        self.setup = setup
        self.isNewLook = isNewLook
        self.hasFeedTab = hasFeedTab
        self.resetFieldTab = resetFieldTab
    }

    var currentStep: CoachmarkStep? {
        guard case .coachmark(let index) = phase else { return nil }
        return activeSteps.indices.contains(index) ? activeSteps[index] : nil
    }

    var stepNumber: Int {
        guard case .coachmark(let index) = phase else { return 0 }
        return index + 1
    }

    var totalStepCount: Int {
        activeSteps.count
    }

    var isLastStep: Bool {
        guard case .coachmark(let index) = phase else { return false }
        return index == activeSteps.count - 1
    }

    /// True while no welcome step and no coachmark tour is up.
    var isIdle: Bool { phase == .hidden && activeTutorial == nil }

    /// Whether the welcome screen leads into the setup steps rather than straight to the
    /// tour.
    var offersSetup: Bool { !isReplay && setup != nil }

    var canGoBack: Bool { isWalkthrough && stepNumber > 1 }

    func startIfNeeded() {
        guard !hasEvaluatedLaunch else { return }
        hasEvaluatedLaunch = true
        guard !preferences.hasSeenOnboarding else {
            preferences.markTutorialSeen(TutorialID.roster.id)
            // Nothing moved at accessibility text sizes, so it waits.
            if isNewLook(), !preferences.hasSeenNewLook, !isAccessibilitySize {
                beginTutorial(.roster, mode: .whatChanged)
            } else {
                offerReturningNotifications()
            }
            return
        }
        preferences.returningNotificationOfferHandled = true
        isWelcomeTour = true
        isReplay = false
        activeTab = .depthCharts
        phase = .welcome
    }

    /// Reopens the welcome screen and the roster tour, and lets the other pages' hints
    /// show again on the next visit.
    func replay() {
        isReplay = true
        restoreWelcome()
    }

    /// Puts the controller back into the state of a genuine first launch: welcome, setup
    /// steps, and the roster tour, with every page's hint due again. The onboarding and
    /// new-look flags are cleared too, so the launch gate treats the install as new.
    func replayFirstLaunch() {
        preferences.clearOnboardingSeen()
        preferences.clearNewLookSeen()
        isReplay = false
        restoreWelcome()
    }

    /// The first-run state both replay actions share: every page's hint due again, the
    /// depth charts tab active, and the welcome screen up.
    private func restoreWelcome() {
        hasEvaluatedLaunch = true
        isWelcomeTour = true
        preferences.clearTutorialsSeen()
        activeTab = .depthCharts
        // A page pushed over the depth chart would hide what the tour points at.
        resetFieldTab()
        requestTeamPage(.roster)
        phase = .welcome
    }

    func skipWelcome() {
        preferences.markAllTutorialsSeen()
        finish()
    }

    /// The welcome screen's main action.
    func continueFromWelcome() {
        guard offersSetup else {
            beginCoachmarks()
            return
        }
        if setup?.hasFavoriteTeam() == true {
            continueFromTeam()
        } else {
            phase = .pickTeam
        }
    }

    /// The team step ended, with a team picked or not. Notifications are about the
    /// favorite team, so without one there is nothing to offer.
    func continueFromTeam() {
        if let setup, setup.hasFavoriteTeam(), setup.canAskForNotifications() {
            phase = .notifications
        } else {
            beginCoachmarks()
        }
    }

    func continueFromNotifications() {
        if isReturningNotificationStep {
            isReturningNotificationStep = false
            phase = .hidden
        } else {
            beginCoachmarks()
        }
    }

    private func offerReturningNotifications() {
        guard isIdle, !preferences.returningNotificationOfferHandled,
            let setup, setup.followsTeams(), setup.canAskForNotifications()
        else { return }
        isReturningNotificationStep = true
        phase = .notifications
    }

    /// "Not Now" answers the question, so the later Big moments prompt doesn't ask it again.
    func declineNotifications() {
        preferences.bigMomentPromptShown = true
        continueFromNotifications()
    }

    func notificationStepDidAppear() {
        if isReturningNotificationStep { preferences.returningNotificationOfferHandled = true }
    }

    func beginCoachmarks() {
        isWelcomeTour = true
        beginTutorial(.roster)
    }

    func pageDidAppear(_ tutorial: TutorialID) {
        guard hasEvaluatedLaunch, phase == .hidden, !isWelcomeTour,
            !preferences.hasSeenTutorial(tutorial.id)
        else { return }
        beginTutorial(tutorial)
    }

    func consumeTeamPageRequest() -> TutorialTeamPage? {
        defer { requestedTeamPage = nil }
        return requestedTeamPage
    }

    func advance() {
        guard let tutorial = activeTutorial, case .coachmark(let index) = phase else { return }
        if index + 1 < activeSteps.count {
            showStep(index + 1)
            return
        }
        preferences.markTutorialSeen(tutorial.id)
        finish()
    }

    func goBack() {
        guard canGoBack, case .coachmark(let index) = phase else { return }
        showStep(index - 1)
    }

    /// The user used a control on the page. Moves on when it is the one the step asked for.
    func didTap(_ target: CoachmarkID) {
        guard let step = currentStep, step.advancesOnTap, step.id == target else { return }
        advance()
    }

    /// The wristband was closed by something other than the walkthrough; goes back to the
    /// step that asks for it to be opened.
    func wristbandDidClose() {
        guard currentStep?.needsWristband == true,
            let index = activeSteps.firstIndex(where: { $0.id == .overflowMenu })
        else { return }
        phase = .coachmark(index)
    }

    func skipCoachmarks() {
        if isWelcomeTour {
            preferences.markAllTutorialsSeen()
        } else if let activeTutorial {
            preferences.markTutorialSeen(activeTutorial.id)
        }
        finish()
    }

    private func beginTutorial(_ tutorial: TutorialID, mode: WalkthroughMode = .tour) {
        isWalkthrough = tutorial == .roster && isNewLook() && !isAccessibilitySize
        activeSteps =
            isWalkthrough
            ? CoachmarkStep.walkthrough(mode, includesFeed: hasFeedTab())
            : Self.steps(for: tutorial)
        guard !activeSteps.isEmpty else {
            finish()
            return
        }
        activeTutorial = tutorial
        activeTab = tutorial.rootTab
        if tutorial == .roster { requestTeamPage(.roster) }
        if tutorial == .schedule { requestTeamPage(.schedule) }
        phase = .coachmark(0)
    }

    /// Also selects the step's tab, so Back, and Next past a missing control, land on the
    /// screen the step describes.
    private func showStep(_ index: Int) {
        if let tab = activeSteps[index].tab { activeTab = tab }
        phase = .coachmark(index)
    }

    private func requestTeamPage(_ page: TutorialTeamPage) {
        requestedTeamPage = page
        teamPageRouteToken += 1
    }

    private func finish() {
        let finishedReturningWalkthrough = isWalkthrough && !isWelcomeTour
        if isNewLook(), isWelcomeTour || isWalkthrough {
            preferences.markNewLookSeen()
        }
        phase = .hidden
        activeTutorial = nil
        activeSteps = []
        isWalkthrough = false
        preferences.markOnboardingSeen()
        isWelcomeTour = false
        isReplay = false
        if finishedReturningWalkthrough { offerReturningNotifications() }
    }

    private static func steps(for tutorial: TutorialID) -> [CoachmarkStep] {
        switch tutorial {
        case .roster: CoachmarkStep.roster
        case .schedule: CoachmarkStep.schedule
        case .compare: CoachmarkStep.compare
        }
    }
}

/// The two sets of words for the walkthrough: a first run, or a user who knew the old look.
enum WalkthroughMode {
    case tour
    case whatChanged
}

struct CoachmarkStep {
    /// The control the step points at; nil for a card that points at nothing.
    let id: CoachmarkID?
    let title: String
    let message: String
    var fallbackMessage: String? = nil
    /// The user moves on by using the highlighted control.
    var advancesOnTap = false
    /// The highlighted control can be used while the step is up.
    var allowsInteraction = false
    var needsWristband = false
    var showsJerseys = false
    var buttonTitle: String? = nil
    /// The root tab to select when the step comes up; nil leaves the current one.
    var tab: RootTab? = nil

    static let roster: [CoachmarkStep] = [
        CoachmarkStep(
            id: .playerDot,
            title: "Tap any player",
            message: "Every dot on the field opens that player's stats and spot on the depth chart."
        ),
        CoachmarkStep(
            id: .overflowMenu,
            title: "More lives in here",
            message:
                "Uniforms, past seasons, formations, and edit mode are all one tap away in this menu."
        ),
    ]

    static let schedule: [CoachmarkStep] = [
        CoachmarkStep(
            id: .scheduleGame,
            title: "Compare a matchup",
            message: "Tap a game to compare these teams.",
            fallbackMessage:
                "When a current-season game is available, tap it to compare these teams."
        )
    ]

    static let compare: [CoachmarkStep] = [
        CoachmarkStep(
            id: .compareSwitcher,
            title: "Choose a view",
            message: "By team lines up unit metrics. By position compares depth at each spot."
        )
    ]
}

extension CoachmarkStep {
    static func walkthrough(_ mode: WalkthroughMode, includesFeed: Bool = false)
        -> [CoachmarkStep]
    {
        let isTour = mode == .tour
        let first =
            isTour
            ? CoachmarkStep(
                id: .playerDot, title: "Tap any player",
                message: "Every dot opens that player’s card, stats and spot on the depth chart.")
            : CoachmarkStep(
                id: nil, title: "The Sticks has a new look",
                message:
                    "Same depth charts. A few things moved, so here is a quick walk through them.",
                buttonTitle: "Show me")
        let feed =
            includesFeed
            ? [
                CoachmarkStep(
                    id: .feedTab,
                    title: isTour ? "Keep up with your team" : "New: the Feed",
                    message: isTour
                        ? "Tap Feed."
                        : "Lineup changes, moves and injuries have their own tab. Tap Feed.",
                    fallbackMessage: "Your team’s news is in the Feed tab.",
                    advancesOnTap: true, allowsInteraction: true, tab: .depthCharts),
                CoachmarkStep(
                    id: .feedField, title: isTour ? "Who stepped in" : "See who stepped in",
                    message: "A lineup change plays out on the field.",
                    fallbackMessage: "Lineup changes play out at the top of the Feed.", tab: .feed),
                CoachmarkStep(
                    id: nil, title: "Only what’s new to you",
                    message:
                        "The Feed draws a line where you left off. Above it is new since then.",
                    tab: .feed),
            ] : []
        let start = [
            first,
            CoachmarkStep(
                id: .overflowMenu,
                title: isTour ? "This is your wristband" : "The ••• menu is now your wristband",
                message: isTour
                    ? "Everything about this team is strapped to it. Tap it."
                    : "It sits at the edge of the field. Tap it.",
                advancesOnTap: true, allowsInteraction: true, tab: .depthCharts),
            CoachmarkStep(
                id: .wristbandPages,
                title: isTour ? "Schedule and Stats" : "Schedule and Stats moved here",
                message: isTour
                    ? "Turn to the schedule or stats from here. Tap Field to come back."
                    : "They used to sit above the field. Tap Field on the wristband to come back.",
                needsWristband: true, tab: .depthCharts),
            CoachmarkStep(
                id: .wristbandFormations,
                title: isTour ? "Run a formation" : "Formations are on the card",
                message: isTour
                    ? "Pick a row and the field lines up in it. Most-used first."
                    : "No menu to open. Pick a row and the field lines up in it.",
                needsWristband: true, tab: .depthCharts),
            CoachmarkStep(
                id: .wristbandUniforms,
                title: isTour ? "Change the uniform" : "Uniforms are in here too",
                message: "Tap Uniforms.", advancesOnTap: true, allowsInteraction: true,
                needsWristband: true, tab: .depthCharts),
            CoachmarkStep(
                id: .wristbandJerseys, title: "Swipe to change kits",
                message: "The field wears whatever is in the middle.", allowsInteraction: true,
                needsWristband: true, showsJerseys: true, tab: .depthCharts),
            CoachmarkStep(
                id: .wristbandActions,
                title: isTour ? "Make it yours" : "Edit, past seasons, share",
                message: isTour
                    ? "Edit the lineup, look back at a past season or share the chart."
                    : "The same actions the ••• menu had. Report an issue is along the bottom edge.",
                needsWristband: true, showsJerseys: true, tab: .depthCharts),
        ]
        let last = CoachmarkStep(
            id: nil, title: "You’re set", message: "Replay this any time from Settings.",
            buttonTitle: "Done", tab: includesFeed ? .depthCharts : nil)
        return start + feed + [last]
    }
}
