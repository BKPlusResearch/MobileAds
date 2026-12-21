---
title: "Pod tự bắn event ad full-screen; app không log event ad"
description: "MobileAds bắn request/load/load_fail cho AOA, inter, reward, reward_inter và show_fail/close cho reward; bỏ event trùng với AdMob; lint, validator, spec và ios002 khớp theo."
status: completed
priority: P1
branch: new-MobileAds
tags: [analytics, ads, lint]
blockedBy: []
blocks: []
created: 2026-12-21
---

# Pod tự bắn event ad full-screen

## Contract (user chốt 2026-12-21)

- **Outcome:** chỉ pod bắn event ad. Bộ event:
  - Pod, đã có, giữ nguyên: `{app}_{screen}_{aoa|inter}_{show|close|show_fail}`, `ad_impression_ios`.
  - Pod, mới: `{app}_ad_{aoa|inter|reward|reward_inter}_{request|load|load_fail}`, `{app}_ad_{reward|reward_inter}_{show_fail|close}`.
  - Không log: native, banner (mọi state); click (AdMob `ad_click`); `_reward` (AdMob `ad_reward`); show của reward/reward_inter (AdMob `ad_impression`).
- **Params:** `screen` (lúc load cho event load; lúc show cho reward show_fail/close), `ad_unit_id`, `duration_ms` chỉ ở `_load`, `error_code` ở `_load_fail`/`_show_fail`, `placement` cho reward qua tham số mới `placement:` của `showRewardedAd`/`showRewardedInterstitialAd`. Không `error_message`.
- **Constraints:** working tree đang có thay đổi chưa commit của plan `261221-0949-tracking-standard-app-rollout` trên cùng file, làm tiếp trên đó, không revert. Không sửa xcodeproj sinh tự động bằng tay. Không tag/push pod khi user chưa duyệt. ios002 chưa release bản dùng chuẩn mới nên đổi tên không gãy dữ liệu đã có.
- **Non-goals:** sửa AIKit (rule chỉ nằm trong `docs/tracking-standard.md` của MobileAds), tracking banner cho ios002, migrate app khác, đường doanh thu AppsFlyer/TikTok/Facebook, đổi `ad_impression_ios`.
- **Acceptance:**
  - `scripts/test-tracking-audit.sh` và `scripts/test-analytics-name-validator.sh` pass, có ca mới.
  - `scripts/tracking-audit.sh <ios002> ios002` thoát 0.
  - ios002 build được với pod local.
  - Chạy ios002 trên simulator với `-FIRDebugEnabled`: AOA request/load và reward request/load/close mỗi event bắn đúng một lần, đúng param; không còn event `ios002_ad_*` nào do app bắn.

## Evidence

- Điểm gắn: `AdMetricsTracker.shared.trackRequest/trackLoaded/trackLoadFailed` trong 4 hàm `load*` (`AdMobHelper+AppOpen.swift:47`, `+Rewarded.swift:23`, `+Interstitial.swift`, `+RewardedInterstitial.swift`). `AdMetricsTracker` chỉ đếm trong bộ nhớ.
- Reward dismiss/fail đã có nhánh trong `AdMobHelper+FullScreenDelegate.swift` nhưng chưa track. `trackFullScreenAd` (cùng file, ~line 179) là helper dùng lại được.
- `AdMobHelper` là `@MainActor` (`AdMobHelper.swift:22`) nên đọc `ScreenTracker.current` an toàn.
- `ScreenTracker.trackFromPod(screen: "ad", action: "reward_request")` cho ra `{app}_ad_reward_request`; tự bỏ qua khi app chưa set `AnalyticsConfig.appCode` (`ScreenTracker.swift:119`).
- ios002 dùng pod qua git tag `2.2.3` (`Podfile:19`), không phải path local. Verify phải trỏ tạm sang path local; bản ship cần tag mới.
- Lint `tracking-audit.sh:78` bỏ qua mọi tên có `_ad_`; fixture `clean/App/Good.swift:13-14` đang có literal `_ad_`.

## Phases

| # | Phase | Status |
|---|---|---|
| 1 | [Pod bắn event ad](phase-01-pod-emits-ad-events.md) | completed |
| 2 | [Validator, lint, test](phase-02-validator-lint-tests.md) | completed |
| 3 | [Spec](phase-03-spec-and-rule.md) | completed |
| 4 | [ios002 dọn tracking ad và verify](phase-04-ios002-cleanup-and-verify.md) | completed |

Phase 1 → 2 → 3 → 4, tuần tự. Phase 4 cần 1 và 2 xong.

## Gates for the user

- Sửa tạm `Podfile` của ios002 sang `:path` local để verify (phase 4); trả lại trước khi commit ios002.
- Tag pod mới và đổi ios002 sang tag đó.
- Commit/push ở cả hai repo.

## Result (2026-12-21)

- Lint test 49/49, validator test 62/62. ios002 build `** BUILD SUCCEEDED **` với pod local.
- Simulator iOS 27.0, ios002 Debug: `ios002_ad_aoa_request`/`_load` (`screen=splash`), `ios002_home_aoa_show`/`_close`, `ios002_ad_reward_request`/`_load`/`_close` (`placement=countdown_unlock`, `screen=countdown`), mỗi event một lần; không có event ad nào do app bắn.
- Sửa trong lúc verify: `load`/`load_fail` lúc đầu đọc màn lúc load xong (`home`), khác `request` (`splash`); pod giờ chốt màn lúc request.
- Chưa verify runtime: inter (cooldown không cho hiện), `show_fail` của reward (không tái hiện được).
- Lint ios002 còn 6 lỗi `RemoteKey.swift` có từ trước (user hoãn marker `tracking-lint:disable`).
- `Podfile` ios002 vẫn trỏ `:path => '../MobileAds'`; bản gốc sao lưu ở scratchpad. Chờ tag pod.

## Unresolved questions

- Tag pod mới và đổi ios002 sang tag đó (user quyết).
