import Foundation

var passed = 0
var failed = 0

func expect<T: Equatable>(_ name: String, _ actual: T, _ expected: T, line: UInt = #line) {
    if actual == expected {
        passed += 1
    } else {
        failed += 1
        print("FAIL line \(line): \(name): got \(actual), expected \(expected)")
    }
}

final class TestClock: @unchecked Sendable {
    private let lock = NSLock()
    private var value: TimeInterval = 1_000
    var now: TimeInterval {
        get { lock.lock(); defer { lock.unlock() }; return value }
        set { lock.lock(); defer { lock.unlock() }; value = newValue }
    }
}

typealias Policy = FullScreenAdCooldownPolicy
typealias Settings = FullScreenAdCooldownSettings

func settings(_ raw: [FullScreenAdCooldownKey: String] = [:]) -> Settings {
    Settings { raw[$0] }
}

let allZero: [FullScreenAdCooldownKey: String] = [
    .interCooldown: "0", .interAfterAppOpenGap: "0", .interAfterPaywallGap: "0", .appOpenCooldown: "0"
]
let noPaywall = AdBlockRegistry.Snapshot(isBlocking: false, lastEndedAt: nil)
let openPaywall = AdBlockRegistry.Snapshot(isBlocking: true, lastEndedAt: nil)

func reason(
    _ policy: Policy,
    _ format: CooldownAdFormat,
    now: TimeInterval,
    settings values: Settings = settings(),
    paywall: AdBlockRegistry.Snapshot = noPaywall,
    isAdShowing: Bool = false,
    isWaitingForFirstUse: Bool = false
) -> CooldownBlockReason? {
    policy.blockReason(for: format, settings: values, paywall: paywall, isAdShowing: isAdShowing,
                       isWaitingForFirstUse: isWaitingForFirstUse, now: now)
}

// MARK: Rules, just before and exactly at the limit

func checkLimit(
    _ name: String, _ policy: Policy, _ format: CooldownAdFormat, limit: TimeInterval,
    paywall: AdBlockRegistry.Snapshot = noPaywall
) {
    expect("\(name) before limit", reason(policy, format, now: 100 + limit - 1, paywall: paywall),
           .coolingDown(remaining: 1))
    expect("\(name) at limit", reason(policy, format, now: 100 + limit, paywall: paywall), nil)
}

for source in Policy.AdSource.allCases {
    var policy = Policy()
    policy.recordAdClosed(source, at: 100)
    checkLimit("inter after \(source)", policy, .interstitial, limit: source == .appOpen ? 30 : 60)
    checkLimit("aoa after \(source)", policy, .appOpen, limit: 30)
}
let paywallClosed = AdBlockRegistry.Snapshot(isBlocking: false, lastEndedAt: 100)
checkLimit("inter after paywall", Policy(), .interstitial, limit: 30, paywall: paywallClosed)
checkLimit("aoa after paywall", Policy(), .appOpen, limit: 30, paywall: paywallClosed)

// MARK: Rules are independent

var both = Policy()
both.recordAdClosed(.interstitial, at: 50)
both.recordAdClosed(.appOpen, at: 60)
expect("inter closed 50s ago still blocks after the aoa gap ran out",
       reason(both, .interstitial, now: 100), .coolingDown(remaining: 10))
expect("blocking rule is reported",
       both.activeCooldown(for: .interstitial, settings: settings(), paywallClosedAt: nil, now: 100)?.key,
       .interCooldown)
expect("longest remaining rule wins",
       both.activeCooldown(for: .interstitial, settings: settings([.interAfterAppOpenGap: "300"]),
                           paywallClosedAt: nil, now: 100)?.key,
       .interAfterAppOpenGap)

var repeated = Policy()
repeated.recordAdClosed(.interstitial, at: 10)
repeated.recordAdClosed(.interstitial, at: 100)
expect("latest close counts", reason(repeated, .interstitial, now: 101), .coolingDown(remaining: 59))

expect("one rule set to 0 leaves the others on",
       reason(both, .interstitial, now: 70, settings: settings([.interCooldown: "0"])),
       .coolingDown(remaining: 20))
expect("all zero", reason(both, .interstitial, now: 60, settings: settings(allZero)), nil)
expect("remote value is used", reason(both, .interstitial, now: 100, settings: settings([.interCooldown: "90"])),
       .coolingDown(remaining: 40))

// MARK: No history, odd clock

expect("no history inter", reason(Policy(), .interstitial, now: 5), nil)
expect("no history aoa", reason(Policy(), .appOpen, now: 5), nil)
expect("negative elapsed counts as expired", reason(both, .interstitial, now: 1), nil)

// MARK: Raw values

expect("missing", Settings.seconds(from: nil, default: 60), 60)
expect("zero", Settings.seconds(from: "0", default: 60), 0)
expect("negative", Settings.seconds(from: "-5", default: 60), 60)
expect("60s", Settings.seconds(from: "60s", default: 30), 30)
expect("empty", Settings.seconds(from: "", default: 60), 60)
expect("fraction", Settings.seconds(from: "12.5", default: 60), 12.5)
expect("padded", Settings.seconds(from: " 45\n", default: 60), 45)
expect("over maximum", Settings.seconds(from: "99999", default: 60), 3_600)
expect("maximum", Settings.seconds(from: "3600", default: 60), 3_600)
expect("nan", Settings.seconds(from: "nan", default: 60), 60)
expect("infinity", Settings.seconds(from: "inf", default: 60), 60)
expect("default inter_cooldown", settings().interCooldown, 60)
expect("default inter_after_aoa_gap", settings().interAfterAppOpenGap, 30)
expect("default inter_after_paywall_gap", settings().interAfterPaywallGap, 30)
expect("default aoa_cooldown", settings().appOpenCooldown, 30)
expect("remote key names", FullScreenAdCooldownKey.allCases.map(\.rawValue),
       ["inter_cooldown", "inter_after_aoa_gap",
        "inter_after_paywall_gap", "aoa_cooldown"])

// MARK: Hard blocks

for format in [CooldownAdFormat.interstitial, .appOpen] {
    expect("open paywall blocks at zero", reason(Policy(), format, now: 5, settings: settings(allZero), paywall: openPaywall),
           .paywallOpen)
    expect("showing ad blocks at zero", reason(Policy(), format, now: 5, settings: settings(allZero), isAdShowing: true),
           .adShowing)
}

// MARK: Tokens

let clock = TestClock()
func makeRegistry() -> AdBlockRegistry {
    clock.now = 1_000
    return AdBlockRegistry(now: { clock.now })
}

do {
    let registry = makeRegistry()
    expect("fresh registry", registry.snapshot, noPaywall)
    let paywall = registry.begin()
    let popup = registry.begin()
    clock.now = 1_010
    paywall.end()
    expect("popup still blocks", registry.snapshot, .init(isBlocking: true, lastEndedAt: nil))
    clock.now = 1_020
    popup.end()
    expect("closed at the last token", registry.snapshot, .init(isBlocking: false, lastEndedAt: 1_020))
    clock.now = 1_050
    popup.end()
    paywall.end()
    expect("second end changes nothing", registry.snapshot, .init(isBlocking: false, lastEndedAt: 1_020))
}

do {
    let registry = makeRegistry()
    var token: AdBlockToken? = registry.begin()
    expect("token held", token != nil && registry.snapshot.isBlocking, true)
    clock.now = 1_030
    token = nil
    expect("release ends the token", registry.snapshot, .init(isBlocking: false, lastEndedAt: 1_030))
}

do {
    let registry = makeRegistry()
    var token: AdBlockToken? = registry.begin()
    clock.now = 1_005
    token?.end()
    clock.now = 1_040
    token = nil
    expect("release after end keeps the first time", registry.snapshot, .init(isBlocking: false, lastEndedAt: 1_005))
}

do {
    let registry = makeRegistry()
    let tokens = (0..<200).map { _ in registry.begin() }
    clock.now = 1_060
    DispatchQueue.concurrentPerform(iterations: tokens.count) { tokens[$0].end() }
    expect("end from other threads", registry.snapshot, .init(isBlocking: false, lastEndedAt: 1_060))
}

// MARK: First use

for format in [CooldownAdFormat.interstitial, .appOpen] {
    expect("\(format) waits for the first use", reason(Policy(), format, now: 100, isWaitingForFirstUse: true),
           .waitingForFirstUse)
    expect("\(format) waits even with every gap at 0",
           reason(Policy(), format, now: 100, settings: settings(allZero), isWaitingForFirstUse: true),
           .waitingForFirstUse)
    expect("\(format) reports the first use before an open paywall",
           reason(Policy(), format, now: 100, paywall: openPaywall, isAdShowing: true, isWaitingForFirstUse: true),
           .waitingForFirstUse)
}

do {
    let suite = "first-use-hold-tests-\(getpid())"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }

    var hold = FirstUseHold(defaults: defaults)
    expect("no hold unless the app asks", hold.isActive, false)
    hold.begin()
    expect("held until the first use", hold.isActive, true)
    var relaunched = FirstUseHold(defaults: defaults)
    relaunched.begin()
    expect("still held after a relaunch without a use", relaunched.isActive, true)
    hold.complete()
    expect("first use ends the hold", hold.isActive, false)
    var later = FirstUseHold(defaults: defaults)
    later.begin()
    expect("a use in an earlier launch counts", later.isActive, false)
}

do {
    let suite = "first-use-hold-early-\(getpid())"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }

    var hold = FirstUseHold(defaults: defaults)
    hold.complete()
    hold.begin()
    expect("a use before the hold counts", hold.isActive, false)
}

// MARK: One presentation at a time

do {
    let gate = PresentationAttemptGate()
    let first = gate.begin()
    expect("first attempt runs", first != nil, true)
    expect("view update during an attempt is ignored", gate.begin(), nil)
    gate.end(first!)
    let second = gate.begin()
    expect("next presentation runs", second != nil, true)
    gate.cancel()
    let third = gate.begin()
    expect("withdrawn attempt does not hold the gate", third != nil, true)
    gate.end(second!)
    expect("late end of a withdrawn attempt is ignored", gate.begin(), nil)
}

print("\(passed) passed, \(failed) failed")
exit(failed == 0 ? 0 : 1)
