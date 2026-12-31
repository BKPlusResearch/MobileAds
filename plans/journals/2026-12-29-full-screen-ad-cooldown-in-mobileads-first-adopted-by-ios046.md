---
title: "Full-screen ad cooldown in MobileAds, first adopted by ios046"
date: 2026-12-29
summary: "Pod now owns the gaps between inter, AOA, rewarded and paywall; ios046 dropped its own cooldown"
---

# Full-screen ad cooldown in MobileAds, first adopted by ios046

The pod blocks interstitial and app open ads at show time, driven by five shared Remote Config keys. Off by default; ios046 enables it.

- Review found that `ViewControllerResolver` fires on every SwiftUI update, so reporting errors from `.interstitialAd` produced two terminal statuses. One attempt per presentation now, only while the cooldown is active.
- A new pod file needs `pod install` in the consuming app even with a `:path` pod; the first rebuild failed on that. `pod install` also needs the tracking lint symlink checked again.
- `xcodebuild test` does not install the app here: the test bundle has no host app.
- A rewarded ad that finishes loading while the app is in background is cancelled, and an app open ad then shows on return.

Open: Firebase Console checks, purchase and restore, early-closed reward, release tag.

> Historical work record — not durable authority. Prefer docs/specs/ADRs for current decisions.

## Later the same day

- `fullscreen_ad_cooldown_enabled` was removed (an open paywall always blocks ads) and `inter_after_paywall_gap` went to 30, so there are four shared keys, not five.
- Added a first-use hold: in the first launch, ios046 shows no interstitial or app open ad until one recording, edit or export succeeds. The pod blocks and stores the completion; the app decides which launch is covered and what counts as a use.
