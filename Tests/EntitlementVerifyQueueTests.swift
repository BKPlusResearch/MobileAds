import Foundation

// Deterministic concurrency tests for `EntitlementVerifyQueue`.
// Run from repo root:
//   swiftc -parse-as-library MobileAds/IAP/EntitlementVerifyQueue.swift Tests/EntitlementVerifyQueueTests.swift -o /tmp/entitlement_verify_tests && /tmp/entitlement_verify_tests

private func expect(_ condition: Bool, _ message: String, file: StaticString = #file, line: UInt = #line) {
    if !condition {
        fputs("FAIL \(file):\(line): \(message)\n", stderr)
        exit(1)
    }
}

@available(macOS 12.0, *)
@MainActor
private final class ControlledPassHarness {
    let queue = EntitlementVerifyQueue()
    var envActive = false
    var publishedValues: [Bool] = []
    var inProgressCount = 0
    var maxConcurrentPasses = 0
    var startedPasses = 0
    var enteredCallers = 0
    private var continuations: [CheckedContinuation<Void, Never>] = []

    func runPass() async -> Bool {
        enteredCallers += 1
        return await queue.run { [self] in
            self.startedPasses += 1
            self.inProgressCount += 1
            if self.inProgressCount > self.maxConcurrentPasses {
                self.maxConcurrentPasses = self.inProgressCount
            }
            // Verify pass must never inherit cancellation before OR after suspension.
            expect(!Task.isCancelled, "verify pass must not be cancelled before await")

            await withCheckedContinuation { cont in
                self.continuations.append(cont)
            }

            expect(!Task.isCancelled, "verify pass must not be cancelled after caller cancels mid-flight")

            let snapshot = self.envActive
            self.publishedValues.append(snapshot)
            self.inProgressCount -= 1
            return snapshot
        }
    }

    func waitForPassToSuspend(count expected: Int) async {
        for _ in 0..<200 {
            if continuations.count >= expected { return }
            await Task.yield()
        }
        expect(false, "timed out waiting for \(expected) suspended pass(es), got \(continuations.count)")
    }

    func waitForCallersToEnter(count expected: Int) async {
        for _ in 0..<200 {
            if enteredCallers >= expected { return }
            await Task.yield()
        }
        expect(false, "timed out waiting for \(expected) caller(s) to enter, got \(enteredCallers)")
    }

    func resumeNextPass() {
        expect(!continuations.isEmpty, "no suspended pass to resume")
        let cont = continuations.removeFirst()
        cont.resume()
    }
}

@available(macOS 12.0, *)
@main
@MainActor
struct EntitlementVerifyQueueTests {
    static func main() async {
        await testCancelledRefreshDoesNotPoisonInFlightBootstrap()
        await testCancelledPurchaseMidFlightStillPublishesEntitlement()
        await testPreCancelledCallerStillCompletesPass()
        await testRestoreWithConcurrentListenerGetsPostSyncResult()
        await testOverlappingCallersCoalesceAndThreeWaveSerialization()
        await testHandoffWindowBetweenPassCompletionAndFollowUpStart()
        print("PASS: 6/6 EntitlementVerifyQueue concurrency tests passed")
    }

    /// Bug 1a (NoStuckTimeout / Converged):
    /// Bootstrap starts verifying, a view `.task` calls refresh and is cancelled mid-flight.
    /// Bootstrap must still publish its verified state and never be discarded.
    static func testCancelledRefreshDoesNotPoisonInFlightBootstrap() async {
        let h = ControlledPassHarness()
        h.envActive = true

        let boot = Task { await h.runPass() }
        await h.waitForPassToSuspend(count: 1)

        let viewRefresh = Task { await h.runPass() }
        await h.waitForCallersToEnter(count: 2)
        viewRefresh.cancel()
        await Task.yield()

        // Complete bootstrap pass (checks !Task.isCancelled after resume as well).
        h.resumeNextPass()
        let bootResult = await boot.value
        expect(bootResult == true, "bootstrap must observe true")
        expect(h.publishedValues.first == true, "bootstrap must publish its result")

        // Coalesced follow-up pass runs cleanly despite viewRefresh being cancelled.
        await h.waitForPassToSuspend(count: 1)
        h.resumeNextPass()
        _ = await viewRefresh.value

        expect(h.publishedValues == [true, true], "both serialized passes publish accurately")
        expect(h.maxConcurrentPasses == 1, "passes must never overlap")
    }

    /// Bug 1b (BuyerOK — mid-flight cancel):
    /// User completes purchase (`envActive = true`) and the paywall dismisses while
    /// post-purchase verification is suspended. The unstructured pass must stay
    /// uncancelled after resume and publish `true`.
    static func testCancelledPurchaseMidFlightStillPublishesEntitlement() async {
        let h = ControlledPassHarness()
        h.envActive = false

        let initial = Task { await h.runPass() }
        await h.waitForPassToSuspend(count: 1)
        h.resumeNextPass()
        _ = await initial.value
        expect(h.publishedValues == [false], "initial publish should be false")

        h.envActive = true
        let purchaseTask = Task { await h.runPass() }
        await h.waitForPassToSuspend(count: 1)
        purchaseTask.cancel()
        await Task.yield()

        h.resumeNextPass()
        let result = await purchaseTask.value

        expect(result == true, "mid-flight cancelled purchase must still return true")
        expect(h.publishedValues.last == true, "buyer entitlement must be published even if caller cancels mid-flight")
    }

    /// Bug 1c (BuyerOK — pre-cancelled caller):
    /// Caller Task is already cancelled *before* invoking forced `verify()`.
    /// Because `EntitlementVerifyQueue` runs in an unstructured Task, the pass still
    /// executes uncancelled and publishes `true`.
    static func testPreCancelledCallerStillCompletesPass() async {
        let h = ControlledPassHarness()
        h.envActive = true

        var gate: CheckedContinuation<Void, Never>?
        let preCancelled = Task {
            await withCheckedContinuation { cont in gate = cont }
            expect(Task.isCancelled, "caller must already be cancelled before entering queue")
            return await h.runPass()
        }
        while gate == nil { await Task.yield() }
        preCancelled.cancel()
        gate?.resume()

        await h.waitForPassToSuspend(count: 1)
        h.resumeNextPass()
        let result = await preCancelled.value

        expect(result == true, "pre-cancelled caller's unstructured pass must still return true")
        expect(h.publishedValues == [true], "pre-cancelled caller's pass must still publish true")
    }

    /// Bug 2 (RestoreFresh):
    /// A pre-sync pass is already in flight reading `false`. `AppStore.sync()` completes
    /// (`envActive = true`) and both `restore()` and the `Transaction.updates` listener
    /// invoke `verify()` concurrently. `restore()` must wait for the post-sync pass and
    /// receive `true` (`.restored`), never stale `false` (`.nothingToRestore`).
    static func testRestoreWithConcurrentListenerGetsPostSyncResult() async {
        let h = ControlledPassHarness()
        h.envActive = false

        let preSyncBoot = Task { await h.runPass() }
        await h.waitForPassToSuspend(count: 1)

        let restoreCall = Task { await h.runPass() }
        let listenerCall = Task { await h.runPass() }
        await h.waitForCallersToEnter(count: 3)

        // Pre-sync pass finishes with stale false.
        h.envActive = false
        h.resumeNextPass()
        let bootResult = await preSyncBoot.value
        expect(bootResult == false, "pre-sync pass reads stale false")

        // Post-sync coalesced pass runs with envActive = true.
        h.envActive = true
        await h.waitForPassToSuspend(count: 1)
        h.resumeNextPass()

        let restoreResult = await restoreCall.value
        let listenerResult = await listenerCall.value
        expect(restoreResult == true, "restore() must receive true from the post-sync pass")
        expect(listenerResult == true, "listener must also receive true")
        expect(h.startedPasses == 2, "restore and listener must coalesce into 1 follow-up pass, got \(h.startedPasses)")
        expect(h.publishedValues == [false, true], "final published state must be true")
    }

    /// Serialization, coalescing & 3-wave progression (NoStalePublish):
    /// Wave 1 runs; 3 waiters coalesce into Wave 2; while Wave 2 is in flight, a Wave 3
    /// caller arrives and triggers a fresh Pass 3 with updated state. Max concurrency == 1.
    static func testOverlappingCallersCoalesceAndThreeWaveSerialization() async {
        let h = ControlledPassHarness()
        h.envActive = false

        let w1 = Task { await h.runPass() }
        await h.waitForPassToSuspend(count: 1)

        let w2a = Task { await h.runPass() }
        let w2b = Task { await h.runPass() }
        let w2c = Task { await h.runPass() }
        await h.waitForCallersToEnter(count: 4)

        h.resumeNextPass()
        _ = await w1.value

        h.envActive = true
        await h.waitForPassToSuspend(count: 1)

        // Wave 3 arrives while Wave 2 is in flight; env flips back to false (revoked).
        let w3 = Task { await h.runPass() }
        await h.waitForCallersToEnter(count: 5)

        h.resumeNextPass()
        let wave2Results = [await w2a.value, await w2b.value, await w2c.value]
        expect(wave2Results == [true, true, true], "all wave-2 waiters must observe true")

        h.envActive = false
        await h.waitForPassToSuspend(count: 1)
        h.resumeNextPass()
        let wave3Result = await w3.value

        expect(wave3Result == false, "wave-3 caller must observe updated false")
        expect(h.startedPasses == 3, "expected exactly 3 passes across 3 waves, got \(h.startedPasses)")
        expect(h.maxConcurrentPasses == 1, "max concurrent passes must be 1, got \(h.maxConcurrentPasses)")
        expect(h.publishedValues == [false, true, false], "published sequence must match waves")
    }

    /// Handoff window (`inFlight == nil && queued != nil`):
    /// Fires a new caller inside `onInFlightCleared` — the exact synchronous point after
    /// Pass 1 clears `inFlight` and before `followUp` resumes to start Pass 2 — proving
    /// the caller joins `queued` cleanly with no extra or overlapping pass.
    static func testHandoffWindowBetweenPassCompletionAndFollowUpStart() async {
        let h = ControlledPassHarness()
        h.envActive = false

        let p1 = Task { await h.runPass() }
        await h.waitForPassToSuspend(count: 1)

        let queuedCaller = Task { await h.runPass() }
        await h.waitForCallersToEnter(count: 2)

        var handoffCaller: Task<Bool, Never>?
        var hookFired = false
        h.queue.onInFlightCleared = {
            guard !hookFired else { return }
            hookFired = true
            // Enter synchronously while `inFlight == nil && queued != nil`.
            handoffCaller = Task { await h.runPass() }
        }

        h.envActive = true
        h.resumeNextPass()
        _ = await p1.value

        expect(hookFired, "onInFlightCleared hook must fire")
        await h.waitForPassToSuspend(count: 1)
        h.resumeNextPass()

        let rQueued = await queuedCaller.value
        let rHandoff = await handoffCaller!.value
        expect(rQueued == true && rHandoff == true, "both callers must receive true")
        expect(h.startedPasses == 2, "handoff caller must coalesce into Pass 2, got \(h.startedPasses)")
        expect(h.maxConcurrentPasses == 1, "handoff window must never allow overlapping passes")
    }
}
