# FirebaseLogger

Simple and type-safe Firebase Analytics wrapper for iOS apps.

## Features

✅ Type-safe event names and parameters
✅ Extensible for app-specific events
✅ Debug mode with formatted console output
✅ User properties tracking
✅ Error logging helper
✅ Screen tracking helper

## Architecture

```
MobileAds (Framework)
├── FirebaseLogger.swift          - Main logger class
├── AnalyticsEvent.swift          - Common event names
└── LogParameter.swift            - Common parameter keys

YourApp
├── AnalyticsEvent+YourApp.swift  - App-specific events
└── LogParameter+YourApp.swift    - App-specific parameters
```

## Installation

1. Add `FirebaseAnalytics` to your Podfile
2. Import `MobileAds` in your app
3. Configure Firebase in AppDelegate

```swift
import FirebaseCore

FirebaseApp.configure()
```

To report only App Store installs, use `FirebaseLogger.configureFirebase()` plus the Info.plist key
described in the next section instead.

## Send Analytics Only From App Store Installs

Debug and TestFlight builds would otherwise report to the same Firebase property as real users.
Replace `FirebaseApp.configure()` with `FirebaseLogger.configureFirebase()`, called exactly once at
the start of `didFinishLaunching`:

```swift
import MobileAds

func application(_ application: UIApplication, didFinishLaunchingWithOptions...) -> Bool {
    FirebaseLogger.configureFirebase()   // instead of FirebaseApp.configure()
    return true
}
```

| Environment | Detected by | Analytics collection |
|-------------|-------------|----------------------|
| Debug | `BuildEnvironment.isDebug` | disabled |
| TestFlight (also App Review and Xcode-to-device installs) | `BuildEnvironment.isTestFlight` (sandbox receipt) | disabled |
| App Store | `BuildEnvironment.isAppStore` | enabled |

- TestFlight and the App Store ship the same binary; the install's receipt (`sandboxReceipt`) is the
  only difference. When the receipt URL is nil the install counts as App Store, so real data is never lost.
- `Bundle.appStoreReceiptURL` is deprecated since iOS 18 but still works; the replacement would be
  `AppTransaction.environment`.
- In DEBUG builds `configureFirebase()` prints one line saying whether collection is enabled and why.
- Apps that keep calling `FirebaseApp.configure()` behave exactly as before.

**Required: Info.plist key `FIREBASE_ANALYTICS_COLLECTION_ENABLED = false`.** The app MUST also set
it, next to the `configureFirebase()` call:

```xml
<key>FIREBASE_ANALYTICS_COLLECTION_ENABLED</key>
<false/>
```

- Without the key, Firebase starts with collection on. On a fresh install it logs `first_open`,
  `session_start` and `user_engagement` and schedules an upload in the moment between
  `FirebaseApp.configure()` and the disable, in every environment, TestFlight and Debug included
  (verified in the simulator).
- With the key, a fresh install logs nothing until `configureFirebase()` decides. The call is then
  what turns collection ON for App Store installs: remove it and App Store analytics silently stop.
- Firebase persists the last collection choice in user defaults and that value overrides the plist
  key at startup, so `configureFirebase()` also sets the choice before `FirebaseApp.configure()`.
  A device that once ran a collection-enabled build then no longer starts a Debug/TestFlight launch
  with collection on.
- `first_open_version` (see Standard Tracking) is not marked as set while `configureFirebase()` has
  disabled collection, so a tester who moves from TestFlight to the App Store still gets it.

## Usage

### Basic Event Logging

```swift
import MobileAds

// Simple event
FirebaseLogger.shared.logEvent(.appOpen)

// Event with parameters
FirebaseLogger.shared.logEvent(.purchaseSuccess, params: [
    .productId: "premium_yearly",
    .price: 49.99,
    .currency: "USD"
])
```

### Screen Tracking

```swift
override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    FirebaseLogger.shared.logScreen("HomeViewController")
}
```

### Error Logging

```swift
do {
    try someOperation()
} catch {
    FirebaseLogger.shared.logError(error, context: "Failed to load products")
}
```

### User Properties

```swift
// Set premium status
FirebaseLogger.shared.setUserPremiumStatus(true)

// Custom property
FirebaseLogger.shared.setUserProperty(key: "user_level", value: "advanced")
```

## Standard Tracking (`{app}_{screen}_{action}`)

Spec: `docs/tracking-standard.md`.

```swift
// Once at launch. While unset, no standard event is sent and DEBUG asserts.
AnalyticsConfig.appCode = "ios099"

// UIKit (main thread)
override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    ScreenTracker.enter("home")          // logs ios099_home_view
}
override func viewDidDisappear(_ animated: Bool) {
    super.viewDidDisappear(animated)
    ScreenTracker.leave("home")
}

// SwiftUI
HomeView().trackedScreen("home")

// Actions
ScreenTracker.track("create_click")                       // ios099_{current}_create_click
ScreenTracker.track(screen: "paywall", action: "buy_click", params: ["plan": "yearly"])

// User properties: at launch and when premium or the A/B branch changes
FirebaseLogger.shared.setStandardUserProperties(isPremium: false, abBranch: "b")
```

- `ScreenTracker.current` is the top of a screen stack (`"unknown"` when empty), so closing a sheet
  returns it to the screen underneath.
- Names are checked by an internal validator: `[a-z0-9_]`, at most 40 characters, action from the
  allowed list. DEBUG hits `assertionFailure`; release still logs, truncated to 40 characters.
- `setStandardUserProperties` also sets `first_open_version` once (guarded by a UserDefaults flag).
- AOA and interstitial show / close / show_fail events are sent by the pod, using the screen that was
  current when the ad was presented. On splash call `ScreenTracker.enter("splash")` before AOA.
- `FirebaseLogger.shared.logEvent(name:params:)` sends a raw string-named event; the debug log is kept.

## Extending for Your App

### 1. Create App-Specific Events

```swift
// AnalyticsEvent+XmasCall.swift
import MobileAds

extension AnalyticsEvent {
    static let callStart = AnalyticsEvent(rawValue: "call_start")
    static let callEnd = AnalyticsEvent(rawValue: "call_end")
    static let chatMessageSend = AnalyticsEvent(rawValue: "chat_message_send")
}
```

### 2. Create App-Specific Parameters

```swift
// LogParameter+XmasCall.swift
import MobileAds

extension LogParameter {
    static let callType = LogParameter(rawValue: "call_type")
    static let callMode = LogParameter(rawValue: "call_mode")
    static let characterId = LogParameter(rawValue: "character_id")
}
```

### 3. Use in Your App

```swift
FirebaseLogger.shared.logEvent(.callStart, params: [
    .callType: "video",
    .characterId: "santa_1"
])
```

## Debug Mode

Debug mode automatically prints formatted logs to console in DEBUG builds:

```
🔥 [10:30:45 AM] call_start
   📊 Parameters:
      • call_type: video
      • character_id: santa_1
```

Toggle debug mode:
```swift
FirebaseLogger.shared.isDebugMode = false // Disable in production
```

## Common Events (Included)

**App Lifecycle**: `appOpen`, `appBackground`, `appTerminate`
**Screen Tracking**: `screenView`
**Errors**: `error`
**Ads**: `adRequest`, `adLoaded`, `adShown`, `rewardedAdEarned`
**IAP**: `paywallView`, `purchaseSuccess`, `purchaseFailed`
**Onboarding**: `onboardingStart`, `onboardingComplete`
**Settings**: `languageSelect`, `notificationPermissionRequest`, `rateAppPrompt`

## Common Parameters (Included)

**Screen**: `screenName`, `screenClass`, `previousScreen`
**Errors**: `errorMessage`, `errorContext`, `errorCode`
**Ads**: `adType`, `adFormat`, `adPlacement`, `rewardType`
**IAP**: `productId`, `price`, `currency`, `transactionId`
**Actions**: `actionName`, `buttonName`, `itemId`
**Content**: `contentType`, `contentId`
**Generic**: `value`, `count`, `duration`, `source`

## Best Practices

1. **Use type-safe enums** - Never use raw strings
2. **Extend for app-specific events** - Keep common events in MobileAds
3. **Add context to errors** - Use the `context` parameter
4. **Log screen views** - Track user navigation flow
5. **Set user properties** - Track user segments
6. **Keep event names consistent** - Use snake_case
7. **Don't over-log** - Log meaningful events only

## Example Integration

```swift
// AppDelegate.swift
func application(_ application: UIApplication, didFinishLaunchingWithOptions...) -> Bool {
    FirebaseApp.configure()
    FirebaseLogger.shared.logEvent(.appOpen)
    return true
}

// ViewController.swift
override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    FirebaseLogger.shared.logScreen("HomeViewController")
}

// PremiumVC.swift
func purchaseProduct() {
    Task {
        switch await EntitlementService.shared.purchase("premium_yearly") {
        case .purchased(let receipt):
            FirebaseLogger.shared.logEvent(.purchaseSuccess, params: [
                .productId: receipt.productID,
                .price: 49.99
            ])
        case .cancelled, .pending:
            break   // Neither is an error; do not log one.
        case .failed(let failure):
            FirebaseLogger.shared.logEvent(.purchaseFailed, params: [
                .productId: "premium_yearly",
                .errorMessage: String(describing: failure)
            ])
        }
    }
}
```
