import Foundation

/// Serializes entitlement verification passes on the main actor so two passes
/// never race or overwrite each other, and isolates each pass from caller task
/// cancellation.
///
/// - Callers arriving while a pass is in flight coalesce onto a single follow-up
///   pass that begins strictly *after* the in-flight pass completes. A caller such
///   as `restore()` (after `AppStore.sync()`) or `purchase()` therefore always
///   observes a snapshot taken after it entered `run(_:)`.
/// - All callers must supply equivalent idempotent verification work (coalesced
///   callers share the follow-up pass's execution and return value).
/// - Each pass executes inside an unstructured `@MainActor` `Task` so cancelling
///   a caller (such as a SwiftUI `.task { await refresh() }` when a view disappears)
///   can never truncate `Transaction.currentEntitlements` into a false negative or
///   discard an unrelated caller's verification.
@available(iOS 15.0, macOS 12.0, *)
@MainActor
final class EntitlementVerifyQueue {
    private var inFlight: Task<Bool, Never>?
    private var queued: Task<Bool, Never>?
    /// Test-only hook invoked right after `inFlight` clears and before a queued
    /// follow-up resumes, allowing deterministic coverage of the handoff window.
    var onInFlightCleared: (() -> Void)?

    @discardableResult
    func run(_ pass: @escaping @MainActor () async -> Bool) async -> Bool {
        if let running = inFlight {
            let followUp: Task<Bool, Never>
            if let existing = queued {
                followUp = existing
            } else {
                followUp = Task<Bool, Never> { @MainActor in
                    _ = await running.value
                    self.queued = nil
                    return await self.startPass(pass)
                }
                queued = followUp
            }
            return await followUp.value
        }

        if let existing = queued {
            return await existing.value
        }

        return await startPass(pass)
    }

    private func startPass(_ pass: @escaping @MainActor () async -> Bool) async -> Bool {
        if inFlight != nil {
            return await run(pass)
        }
        let task = Task<Bool, Never> { @MainActor in
            defer {
                self.inFlight = nil
                self.onInFlightCleared?()
            }
            return await pass()
        }
        inFlight = task
        return await task.value
    }
}
