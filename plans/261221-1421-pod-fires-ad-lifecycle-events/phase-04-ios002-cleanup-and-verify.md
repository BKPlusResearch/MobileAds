---
phase: 4
title: "ios002 dọn tracking ad và verify"
status: completed
---

# Phase 4 — ios002 dọn tracking ad và verify

Repo: `/Users/shjn/work_space/BKPlus/ios002-santa-call-message`.

## Files

- Sửa: `xmascall/Helper/Logger/AppAnalytics.swift` (bỏ `trackAd`, `adEvent`, `AdFormat`/`AdState` nếu không còn dùng), `xmascall/Helper/Logger/AnalyticsEvent+XmasCall.swift` (bỏ hằng ad dòng 114–143), `xmascall/Helper/Ads/RewardedUnlockFlow.swift`, `xmascall/Presentation/FunChat/FunChatCoordinator.swift`, `xmascall/Helper/Ads/NativeAdContainerView.swift`, `xmascall/Presentation/Splash/SplashCoordinator.swift`, mọi chỗ khác `rg -n "trackAd\(" xmascall` tìm ra, `docs/event-tracking.md` (§3.2, §6.3, bảng param ~line 267–274, mục 7 ghi chú).
- Tạm thời: `Podfile` (`:path => '../MobileAds'`), chỉ để verify; trả về tag trước khi commit.

## Steps

1. Truyền `placement: "chat_unlock"` / `"character_unlock"` vào `showRewardedAd` ở `FunChatCoordinator`, `RewardedUnlockFlow` (lấy từ biến `placement` đang có).
2. Xoá mọi lời gọi `trackAd` và code chỉ phục vụ chúng (biến `adScreen`, `unitId` nếu không còn dùng). Giữ status callback cho logic app.
3. `rg -n "ios002_ad_|trackAd|adNative|adReward|adAoa|adInter" xmascall` → không còn kết quả.
4. Cập nhật `docs/event-tracking.md` theo bộ event mới; mục 6.3 map `app002_ad_*` cũ sang event pod hoặc "AdMob tự log".
5. Gate user: đổi Podfile sang path local, `pod install`.
6. Build: `xcodebuild -workspace xmascall.xcworkspace -scheme <scheme> -destination 'platform=iOS Simulator,name=<device>' build` → kiểm `^\*\* BUILD SUCCEEDED`.
7. Lint: `bash /Users/shjn/work_space/BKPlus/MobileAds/scripts/tracking-audit.sh . ios002; echo rc=$?` → `rc=0`, báo dòng `SUMMARY`.
8. Runtime: launch với `-FIRDebugEnabled`, lọc log `FirebaseAnalytics` "Logging event", driver bằng idb (`ios-simulator-automation.md`). Kịch bản: mở app user cũ (AOA splash: `ios002_ad_aoa_request`, `ios002_ad_aoa_load`, `ios002_home_aoa_show`), vào FunChat hết quota → xem reward → đóng (`ios002_ad_reward_request/load/close` kèm `placement=chat_unlock`). Mỗi event đúng một lần; không có `ios002_ad_native_*`, `_click`.
9. Trả Podfile về tag cũ (hoặc tag mới nếu user đã tag), `pod install`.

## Validation

Bằng chứng: dòng build, mã thoát lint, trích log Firebase cho từng event kèm param, kết quả grep bước 3.

## Risk

- `show_fail` reward khó tái hiện; nếu không tái hiện được, báo rõ là chưa verify runtime.
- Test ad AdMob có thể no-fill → thấy `load_fail` thay vì `load`; cũng là bằng chứng hợp lệ cho đường lỗi, nhưng phải thử lại để có đường thành công.
