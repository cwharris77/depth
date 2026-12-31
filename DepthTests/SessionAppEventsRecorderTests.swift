import Foundation
import Synchronization
import Testing

@testable import Depth

private final class Sink: Sendable {
    private let sent = Mutex<[(AppEvent, UUID)]>([])
    private let clock = Mutex(Date(timeIntervalSince1970: 0))

    var events: [AppEvent] { sent.withLock { $0.map(\.0) } }
    var installIDs: Set<UUID> { sent.withLock { Set($0.map(\.1)) } }

    func advance(by interval: TimeInterval) {
        clock.withLock { $0 += interval }
    }

    func recorder(_ defaults: UserDefaults) -> SessionAppEventsRecorder {
        SessionAppEventsRecorder(
            defaults: defaults,
            now: { self.clock.withLock { $0 } },
            send: { event, id in self.sent.withLock { $0.append((event, id)) } })
    }
}

private func emptyDefaults() throws -> UserDefaults {
    let suite = "analytics-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defaults.removePersistentDomain(forName: suite)
    return defaults
}

@Test func oneInstallIDIsSentWithEveryEventAcrossLaunches() throws {
    let defaults = try emptyDefaults()
    let sink = Sink()

    sink.recorder(defaults).record(.appLaunch)
    sink.recorder(defaults).record(.appLaunch)

    #expect(sink.events.count == 2)
    #expect(sink.installIDs.count == 1)
}

@Test func emptyPreferencesGetANewInstallID() throws {
    let sink = Sink()

    sink.recorder(try emptyDefaults()).record(.appLaunch)
    sink.recorder(try emptyDefaults()).record(.appLaunch)

    #expect(sink.installIDs.count == 2)
}

@Test func optingOutSendsNothingAndStoresNoID() throws {
    let defaults = try emptyDefaults()
    defaults.set(false, forKey: AnalyticsPreference.enabledKey)
    let sink = Sink()
    let recorder = sink.recorder(defaults)

    recorder.record(.appLaunch)
    recorder.record(.statsOpened)
    recorder.record(.error(category: "offline"))

    #expect(sink.events.isEmpty)
    #expect(defaults.string(forKey: AnalyticsPreference.installIDKey) == nil)

    defaults.set(true, forKey: AnalyticsPreference.enabledKey)
    recorder.record(.statsOpened)
    #expect(sink.events == [.statsOpened])
}

@Test func featureEventsSendOncePerSessionAndCountersEveryTime() throws {
    let sink = Sink()
    let recorder = sink.recorder(try emptyDefaults())

    recorder.record(.feedOpened)
    recorder.record(.feedOpened)
    recorder.record(.overrideSaved)
    recorder.record(.overrideSaved)

    #expect(sink.events == [.feedOpened, .overrideSaved, .overrideSaved])
}

@Test func aLongStayInTheBackgroundStartsANewSession() throws {
    let sink = Sink()
    let recorder = sink.recorder(try emptyDefaults())
    recorder.record(.feedOpened)

    recorder.enteredBackground()
    sink.advance(by: SessionAppEventsRecorder.sessionTimeout - 1)
    recorder.becameActive()
    recorder.record(.feedOpened)
    #expect(sink.events == [.feedOpened])

    recorder.enteredBackground()
    sink.advance(by: SessionAppEventsRecorder.sessionTimeout)
    recorder.becameActive()
    recorder.record(.feedOpened)
    #expect(sink.events == [.feedOpened, .appLaunch, .feedOpened])
}

@Test func aNewSessionCountsTheScreensStillShowing() throws {
    let sink = Sink()
    let recorder = sink.recorder(try emptyDefaults())
    recorder.screenAppeared(.compareOpened)
    recorder.screenDisappeared(.compareOpened)
    recorder.screenAppeared(.feedOpened)

    recorder.enteredBackground()
    sink.advance(by: SessionAppEventsRecorder.sessionTimeout)
    recorder.becameActive()

    #expect(sink.events == [.compareOpened, .feedOpened, .appLaunch, .feedOpened])
}

@Test func aShortStayInTheBackgroundRepeatsNothing() throws {
    let sink = Sink()
    let recorder = sink.recorder(try emptyDefaults())
    recorder.screenAppeared(.feedOpened)

    recorder.enteredBackground()
    recorder.becameActive()

    #expect(sink.events == [.feedOpened])
}
