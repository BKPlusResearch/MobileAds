import Foundation

/// Keeps interstitial and app open ads back until the user has completed one feature.
/// The completion is stored, so an app that is killed and relaunched does not hold ads again.
struct FirstUseHold {
    static let completedKey = "MobileAds.firstUseCompleted"

    private let defaults: UserDefaults
    private var isRequested = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var isActive: Bool {
        isRequested && !defaults.bool(forKey: Self.completedKey)
    }

    mutating func begin() {
        isRequested = true
    }

    func complete() {
        guard !defaults.bool(forKey: Self.completedKey) else { return }
        defaults.set(true, forKey: Self.completedKey)
    }
}
