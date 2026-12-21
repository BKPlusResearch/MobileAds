---
phase: 1
title: "Pod bắn event ad"
status: completed
---

# Phase 1 — Pod bắn event ad

## Files

- Sửa: `MobileAds/AdMobHelper/AdMobHelper+AppOpen.swift`, `+Interstitial.swift`, `+Rewarded.swift`, `+RewardedInterstitial.swift`, `+FullScreenDelegate.swift`, `AdMobHelper.swift` (state).

## Steps

1. Thêm helper trong extension "Standard tracking" của `AdMobHelper+FullScreenDelegate.swift` (bỏ `fileprivate` hoặc thêm helper mới cùng mức truy cập nội bộ):
   `trackAdLifecycle(format: String, state: String, adUnit: String, screen: String? = nil, params: [String: Any] = [:], error: Error? = nil)` → `ScreenTracker.trackFromPod(screen: "ad", action: "\(format)_\(state)", params:)` với `screen` = tham số hoặc `ScreenTracker.current`, `ad_unit_id` = adUnit, `error_code` = `(error as NSError).code`. Format: `aoa`, `inter`, `reward`, `reward_inter`.
2. Trong mỗi hàm `load*`: ghi `let start = Date()` cạnh `trackRequest`; bắn `request` ở đó; bắn `load` kèm `duration_ms` (Int, ms) cạnh `trackLoaded`; bắn `load_fail` kèm error cạnh `trackLoadFailed`. Các nhánh `return` sớm (đang load / đã có ad / ad khác đang show) không bắn gì. Nhánh `throw consentNotGranted` không bắn (chưa có request thật).
3. Thêm `placement: String? = nil` vào `showRewardedAd` và `showRewardedInterstitialAd`, đặt sau `adUnitID`, giữ mặc định để không gãy API. Lưu `rewardedTrackingScreen`/`rewardedTrackingParams` (và bản `rewardedInterstitial…`) trong `AdMobHelper.swift`, chốt lúc ngay trước `present`, giống `interstitialTrackingScreen`: `screen = ScreenTracker.current`, params `placement` (nếu có), `ad_unit_id`.
4. Trong `adDidDismissFullScreenContent`: nhánh `rewardedAd` / `rewardedInterstitialAd` bắn `close` với screen/params đã chốt, rồi xoá state. Trong `didFailToPresent`: bắn `show_fail` kèm `error_code`, rồi xoá state.
5. Không thêm gì cho native/banner, không đụng `AdMetricsTracker`, `AdRevenueManager`.

## Validation

- Build pod qua ios002 ở phase 4 (pod không có scheme build riêng; nếu có `xcodebuild` cho target pod trong repo thì chạy thêm).
- Grep: `rg -n 'trackAdLifecycle' MobileAds/AdMobHelper` cho thấy 3 lời gọi mỗi file load (4 file) và 2 nhánh × 2 format trong delegate.
- Validator (phase 2) phải chấp nhận cả 16 tên; độ dài lớn nhất `ios002_ad_reward_inter_load_fail` = 32 ≤ 40.

## Risk

- `ScreenTracker.current` khi load từ splash/preload = màn lúc load (đã chốt với user).
- App chưa set `AnalyticsConfig.appCode`: pod bỏ qua im lặng, đúng hành vi cũ.
- Đổi chữ ký `show*` thêm tham số có mặc định: source-compatible với app hiện tại.
