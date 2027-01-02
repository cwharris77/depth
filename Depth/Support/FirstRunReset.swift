#if INTERNAL_BUILD
    import Foundation

    /// Puts an internal build back to a first launch. The wipe waits for the next launch, so no
    /// store is still holding the old values or writing them back.
    enum FirstRunReset {
        private static let pendingKey = "developer.firstRunResetPending"
        private static let notificationStepKey = "developer.showsNotificationStep"

        static func schedule(defaults: UserDefaults = .standard) {
            defaults.set(true, forKey: pendingKey)
        }

        /// Call before anything reads preferences.
        static func applyIfPending(
            defaults: UserDefaults = .standard,
            domain: String = Bundle.main.bundleIdentifier ?? ""
        ) {
            guard defaults.bool(forKey: pendingKey) else { return }
            defaults.removePersistentDomain(forName: domain)
            defaults.set(true, forKey: notificationStepKey)
        }

        /// The system answers its permission prompt once per install, so after a reset the
        /// notification step is shown even though the answer is already known. With permission already
        /// granted, declining that step does not turn notifications off.
        static func showsNotificationStep(defaults: UserDefaults = .standard) -> Bool {
            defaults.bool(forKey: notificationStepKey)
        }
    }
#endif
