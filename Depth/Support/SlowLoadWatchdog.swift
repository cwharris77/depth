// Flags a first load that has run too long, without cancelling the request behind it.

enum SlowLoadWatchdog {
    /// Short of the 15 seconds a screen may spend on placeholders.
    static let defaultDeadline: Duration = .seconds(14)

    /// Calls `onSlow` once `deadline` passes. Cancel the returned task when the load resolves.
    @MainActor
    static func start(
        after deadline: Duration, onSlow: @escaping @MainActor () -> Void
    ) -> Task<Void, Never> {
        Task {
            do { try await Task.sleep(for: deadline) } catch { return }
            onSlow()
        }
    }
}
