import Foundation

/// Lets one presentation run at a time. SwiftUI re-resolves the hosting controller on every view
/// update, so a single `isPresented = true` can ask to present the same ad several times.
final class PresentationAttemptGate {
    private var lastID = 0
    private var currentID: Int?

    /// Returns the attempt's ID, or nil when another attempt is still running.
    func begin() -> Int? {
        guard currentID == nil else { return nil }
        lastID += 1
        currentID = lastID
        return lastID
    }

    /// Ignores an attempt that is no longer the current one.
    func end(_ id: Int) {
        if currentID == id { currentID = nil }
    }

    /// The caller withdrew the presentation, so the next one must not wait for a status that
    /// may never arrive.
    func cancel() {
        currentID = nil
    }
}
