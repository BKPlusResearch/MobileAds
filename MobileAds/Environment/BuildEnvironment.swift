//
//  BuildEnvironment.swift
//  MobileAds
//
//  Tells an App Store install apart from a TestFlight or Debug build at runtime.
//

import Foundation

/// Describes the environment the app was installed from.
///
/// TestFlight and the App Store ship the same binary, so only the install can tell them apart:
/// a TestFlight install carries a sandbox receipt, an App Store install a production one.
/// App Review and a build run from Xcode onto a device also carry a sandbox receipt, so they
/// count as TestFlight. When the receipt URL is nil the install is treated as App Store, so real
/// user data is never lost.
///
/// `Bundle.appStoreReceiptURL` is deprecated since iOS 18 but still works; the replacement would
/// be `AppTransaction.environment` (StoreKit 2, async).
public enum BuildEnvironment {

    /// True when the pod was compiled with the `DEBUG` flag.
    public static let isDebug: Bool = {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }()

    /// True when the App Store receipt of this install is a sandbox receipt.
    public static let isTestFlight: Bool =
        Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"

    /// True only for a release build installed from the App Store.
    public static var isAppStore: Bool {
        !isDebug && !isTestFlight
    }
}
