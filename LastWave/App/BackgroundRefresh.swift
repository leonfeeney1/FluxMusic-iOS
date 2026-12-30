@preconcurrency import BackgroundTasks
import Foundation

/// Background App Refresh + background processing.
///
/// The `fetch` and `processing` background modes (project.yml) are what make
/// FluxMusic appear under Settings → General → Background App Refresh; the
/// `audio` mode is what keeps playback running with the screen off. iOS
/// decides when these tasks actually run — the dates below are the earliest
/// we would like, never a promise — and a sideloaded install gets the same
/// treatment as any other app, no better and no worse.
enum BackgroundRefresh {
    static let refreshID = "me.starford.fluxmusic.refresh"
    static let maintenanceID = "me.starford.fluxmusic.maintenance"

    /// Must run before the app finishes launching, so this is called from
    /// `LastWaveApp.init`. Registering twice is refused by the system, so
    /// the result is deliberately ignored.
    static func register(services: AppServices) {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: refreshID, using: nil) { task in
            guard let task = task as? BGAppRefreshTask else { return task.setTaskCompleted(success: false) }
            schedule(replacing: refreshID)
            run(task) {
                // A release check is small and quick, which is all an app
                // refresh window (about 30 seconds) is good for.
                await UpdateChecker.shared.checkIfDue()
            }
        }
        BGTaskScheduler.shared.register(forTaskWithIdentifier: maintenanceID, using: nil) { task in
            guard let task = task as? BGProcessingTask else { return task.setTaskCompleted(success: false) }
            schedule(replacing: maintenanceID)
            run(task) {
                // Housekeeping that should not compete with playback:
                // trim the play cache back inside its size limit.
                services.playCache.prune()
            }
        }
    }

    /// Asks iOS for the next refresh and maintenance windows. Safe to call
    /// often (launch, entering the background, after each run) — but only
    /// submits what is not already pending. Resubmitting replaces the
    /// pending request and pushes its earliest date out again, so calling
    /// this on every backgrounding used to defer both windows forever
    /// for anyone who opened the app daily. `replacing` names the task
    /// that is running right now, whose next window is always re-armed.
    static func schedule(replacing running: String? = nil) {
        BGTaskScheduler.shared.getPendingTaskRequests { pending in
            let waiting = Set(pending.map(\.identifier))
            if running == refreshID || !waiting.contains(refreshID) {
                let refresh = BGAppRefreshTaskRequest(identifier: refreshID)
                refresh.earliestBeginDate = Date(timeIntervalSinceNow: 6 * 60 * 60)
                try? BGTaskScheduler.shared.submit(refresh)
            }
            if running == maintenanceID || !waiting.contains(maintenanceID) {
                let maintenance = BGProcessingTaskRequest(identifier: maintenanceID)
                maintenance.requiresNetworkConnectivity = false
                maintenance.requiresExternalPower = false
                maintenance.earliestBeginDate = Date(timeIntervalSinceNow: 24 * 60 * 60)
                try? BGTaskScheduler.shared.submit(maintenance)
            }
        }
    }

    /// Runs the work, honouring the system's expiration handler: if iOS
    /// reclaims the window, the work is cancelled and the task is reported
    /// unfinished rather than the app being killed for overrunning.
    private static func run(_ task: BGTask, work: @escaping @MainActor () async -> Void) {
        // Exactly one completion, whichever side wins: work that ignores
        // cancellation must not report success after expiration already
        // reported failure (the system allows a single call).
        let completion = Completion(task)
        let job = Task { @MainActor in
            await work()
            if !Task.isCancelled { completion.finish(success: true) }
        }
        task.expirationHandler = {
            job.cancel()
            completion.finish(success: false)
        }
    }

    private final class Completion: @unchecked Sendable {
        private let task: BGTask
        private let lock = NSLock()
        private var finished = false

        init(_ task: BGTask) { self.task = task }

        func finish(success: Bool) {
            lock.lock()
            let first = !finished
            finished = true
            lock.unlock()
            if first { task.setTaskCompleted(success: success) }
        }
    }
}
