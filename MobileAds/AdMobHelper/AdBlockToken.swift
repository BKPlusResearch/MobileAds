import Foundation

/// Keeps interstitial and app open ads back while a paywall is on screen.
///
/// Get one from `AdMobHelper.beginBlocking()` when the paywall appears and call `end()` when it
/// closes. `end()` may be called from any thread, and only the first call counts. Releasing the
/// token ends it too, but only as a safety net: a leaked screen would never release it.
public final class AdBlockToken: @unchecked Sendable {
    private let id: UInt64
    private let registry: AdBlockRegistry

    fileprivate init(id: UInt64, registry: AdBlockRegistry) {
        self.id = id
        self.registry = registry
    }

    deinit {
        registry.end(id)
    }

    public func end() {
        registry.end(id)
    }
}

/// Open tokens and the time the last one ended. Lock-protected instead of main-actor bound,
/// because a token can be released on any thread and its end time must be recorded right there.
final class AdBlockRegistry: @unchecked Sendable {
    struct Snapshot: Equatable {
        let isBlocking: Bool
        /// When the last open token ended; nil when none has ended yet.
        let lastEndedAt: TimeInterval?
    }

    private let lock = NSLock()
    private let now: @Sendable () -> TimeInterval
    private var nextID: UInt64 = 0
    private var openIDs: Set<UInt64> = []
    private var lastEndedAt: TimeInterval?

    init(now: @escaping @Sendable () -> TimeInterval) {
        self.now = now
    }

    func begin() -> AdBlockToken {
        lock.lock()
        defer { lock.unlock() }
        nextID += 1
        openIDs.insert(nextID)
        return AdBlockToken(id: nextID, registry: self)
    }

    fileprivate func end(_ id: UInt64) {
        lock.lock()
        defer { lock.unlock() }
        guard openIDs.remove(id) != nil else { return }
        // A paywall followed by an offer popup counts as closed when the last of them closes.
        if openIDs.isEmpty {
            lastEndedAt = now()
        }
    }

    var snapshot: Snapshot {
        lock.lock()
        defer { lock.unlock() }
        return Snapshot(isBlocking: !openIDs.isEmpty, lastEndedAt: lastEndedAt)
    }
}
