---
phase: 1
title: "MobileAds: luật và API cooldown"
status: completed
priority: P1
dependencies: []
---

# Phase 1: MobileAds: luật và API cooldown

Repo: `/Users/bk02/workspace/MobileAds`. Tạo nhánh mới từ `new-MobileAds`.

## Goal

Pod tự biết ad full-screen và paywall đóng lúc nào, và tự chặn inter/AOA khi chưa hết giờ. App chưa bật thì không có gì thay đổi.

## Files

- Create: `MobileAds/AdMobHelper/FullScreenAdCooldownPolicy.swift`: luật và hàm đổi giá trị thô thành số giây. Chỉ `import Foundation`.
- Create: `MobileAds/AdMobHelper/AdBlockToken.swift`: token và danh sách token có khóa. Chỉ `import Foundation`. (red-team #3, #6)
- Create: `MobileAds/AdMobHelper/AdMobHelper+Cooldown.swift`: API public, nối luật với Remote Config và trạng thái ad.
- Create: `MobileAds/SwiftUI/FullScreenAdBlockScope.swift`
- Modify: `MobileAds/SwiftUI/InterstitialModifier.swift` (red-team #9)
- Create: `scripts/test-fullscreen-ad-cooldown.sh`, `scripts/fullscreen-ad-cooldown-tests/main.swift`
- Create: `docs/full-screen-ad-cooldown.md`
- Modify: `MobileAds/AdMobHelper/AdMobHelper.swift` (biến lưu trữ; `AdMobHelperError` ở cuối file)
- Modify: `AdMobHelper+Interstitial.swift`, `+AppOpen.swift`, `+Rewarded.swift`, `+RewardedInterstitial.swift`, `+FullScreenDelegate.swift`
- Modify: `README.md`, `docs/ads-uikit.md`, `docs/ads-swiftui.md`

`MobileAds.xcodeproj` liệt kê từng file và đã thiếu sẵn vài file. App lấy pod qua podspec nên không bắt buộc sửa; không sửa tay project trong plan này. <!-- Updated: Validation Session 1 - xcodeproj -->

## API

```swift
AdMobHelper.shared.enableCooldown()              // tên key cố định, giống nhau ở mọi app
AdMobHelper.shared.canShow(.interstitial)        // hoặc .appOpen; chưa bật thì luôn true
AdMobHelper.shared.cooldownBlockReason(.appOpen) // nil, .paywallOpen, .adShowing, .coolingDown(remaining:)
let token = AdMobHelper.shared.beginBlocking()   // UIKit: token.end() khi paywall đóng
FullScreenAdBlockScope { end in                  // SwiftUI: gọi end() trong đường đóng paywall
    PaywallView(onDismiss: { end(); dismiss() })
}
```

## Steps

1. **Policy.** Struct giữ giờ đóng gần nhất theo nguồn (inter, reward, rewardInter, appOpen, paywall) và tập token đang mở. Nhận `now` và số giây từ ngoài vào để test được. Thời gian trôi qua âm thì coi như hết giờ.
2. **Đồng hồ.** Dùng `clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)`: chạy cả khi khóa máy và không đổi theo giờ hệ thống. Không dùng `systemUptime` (dừng khi máy ngủ).
3. **Remote Config.** Đọc lại mỗi lần kiểm tra để giá trị mới có hiệu lực ngay. Nếu `FirebaseApp.app() == nil` thì dùng mặc định, vì gọi `RemoteConfig.remoteConfig()` khi chưa configure sẽ crash. Phân biệt thiếu key bằng `RemoteConfigValue.source == .static`. Đọc `stringValue` rồi tự đổi sang số, không dùng `numberValue` vì nó biến `60s` thành `0`. Số không hợp lệ hoặc âm → mặc định; trên 3600 → 3600. (red-team #4)
4. **Ghi giờ đóng** trong `adDidDismissFullScreenContent` (`AdMobHelper+FullScreenDelegate.swift:65`), **trước** khi gọi status callback, vì app có thể hỏi `canShow` ngay trong callback. Không ghi ở nhánh `didFailToPresent`. Vẫn ghi khi chưa bật cooldown.
5. **Chặn inter** trong `showInterstitialAd`, sau kiểm tra `adNotLoaded` và `canPresentFullScreenAd`, trước khi lưu callback (`AdMobHelper+Interstitial.swift:97`): ẩn loading, giữ ad đã load, ném `AdMobHelperError.blockedByCooldown`.
6. **Chặn AOA** trong `showAppOpenAd`, trước khi lưu callback (`AdMobHelper+AppOpen.swift:171`): ẩn loading, giữ ad, gọi `didFailToPresent` đúng một lần.
7. **Cờ bỏ qua AOA.** Chỉ bỏ `shouldSkipNextAppResume = true` lúc show inter, reward, reward inter (`+Interstitial.swift:107`, `+Rewarded.swift:110`, `+RewardedInterstitial.swift:88`) khi cooldown đang hoạt động **và** `aoa_cooldown` > 0. Các trường hợp khác giữ như cũ, để không lúc nào mất cả hai lớp bảo vệ. `confirmSkipNextAppResume()` cho bấm ad và link ra ngoài app không đổi. (red-team #4)
8. **Token.** `AdBlockToken` là class chỉ giữ một ID. `end()` ghi ID và giờ đóng vào danh sách có `NSLock` ngay tại chỗ, từ luồng nào cũng được, không chuyển luồng và không giữ `self`. Gọi nhiều lần chỉ tính lần đầu. `deinit` gọi cùng hàm đó, chỉ là dự phòng. Giờ paywall đóng là lúc token **cuối cùng** kết thúc. (red-team #3)
9. **`FullScreenAdBlockScope`.** Giữ token trong `@StateObject`, tạo khi view xuất hiện lần đầu, không tạo trong giá trị mặc định của `@State` (sẽ sinh token thừa và ghi giờ đóng giả). App gọi `end` tường minh khi đóng. Đã `end` thì không mở lại dù `onAppear` chạy lần nữa. (red-team #2)
10. **Ad khác đang hiện.** Lý do `.adShowing` khi một trong bốn cờ `is*Showing` bật, hoặc khi reward user vừa bấm xem đang load. Thêm cờ "đang yêu cầu reward" bật từ đầu `showRewardedAd`/`showRewardedInterstitialAd`, tắt bằng `defer` để mọi đường `return` và `throw` đều tắt. <!-- Updated: Validation Session 1 - tắt cờ bằng defer --> (red-team #5)
11. **`InterstitialModifier`.** Hỏi `canShow(.interstitial)` trước khi load. Bị chặn hoặc ném lỗi thì gọi `onStatusChange(.didFailToPresent)` đúng một lần rồi đặt `isPresented = false`. (red-team #9)
12. **Log debug** mỗi lần chặn: loại ad, lý do, số giây còn lại, số giây đang áp dụng. Không gửi Firebase.
13. **Test** theo mẫu `scripts/test-analytics-name-validator.sh`, compile `FullScreenAdCooldownPolicy.swift`, `AdBlockToken.swift` và `main.swift`. Danh sách ca bên dưới.
14. **Docs:** bảng luật, API cho UIKit và SwiftUI, checklist migrate một app (tìm và xóa cooldown cũ, chuyển giá trị key cũ sang key chung, thay cờ skip lúc đóng paywall bằng token, hỏi `canShow` trước khi load, xử lý `blockedByCooldown` riêng với lỗi load), ghi chú ios060 đang nhúng bản copy của pod.

## Ca test

- [x] Từng luật: ngay trước hạn thì chặn, đúng hạn thì cho hiện
- [x] AOA đóng cách 40s, inter đóng cách 50s: inter vẫn bị chặn bởi `inter_cooldown`
- [x] Giá trị thô: `0`, thiếu, số âm, `60s`, chuỗi rỗng, số lẻ, trên 3600
- [x] Chưa có lịch sử thì cho hiện
- [x] Paywall đang mở chặn cả khi mọi số giây là `0`
- [x] Paywall nối popup: đóng một token vẫn chặn, giờ tính từ token cuối
- [x] `end()` hai lần, token bị giải phóng mà chưa gọi `end()`, `end()` từ luồng khác
- [x] Đang có ad hiện thì chặn, dù mọi số giây là `0`

Phần nối với SDK (ghi giờ trước callback, `didFailToPresent` đúng một lần, reward không bị chặn) script không chạy tới được. Phần đó kiểm trên simulator ở phase 2. (red-team #6)

## Verification

```bash
cd /Users/bk02/workspace/MobileAds
bash scripts/test-fullscreen-ad-cooldown.sh; echo rc=$?
bash scripts/test-analytics-name-validator.sh; echo rc=$?
bash scripts/test-tracking-audit.sh; echo rc=$?
```

Build pod được kiểm ở phase 2 qua ios046 (pod local).

## Risk

- **Thêm case vào `AdMobHelperError`** chỉ làm lỗi compile app nào `switch` đủ case. Đã xem ios011: dùng nhánh pod riêng, không có `switch` đủ case. Kiểm lại từng app khi migrate.
- **App bật mà chưa xóa cooldown cũ** thì bị chặn hai lớp. Checklist migrate phải nêu.
- **Quên gọi `end()` và view bị leak** thì chặn ad mãi. Log cho thấy lý do `paywallOpen`.

## Rollback

Không gọi `enableCooldown()` là quay về hành vi cũ. Nếu đã phát hành thì cần bản app mới; đặt các số giây về `0` chỉ bỏ khoảng chờ và làm ad dày hơn.

## Ghi chú thực hiện (2026-12-29)

- Bước 11: `.interstitialAd` chỉ báo lỗi load/show khi cooldown đang hoạt động, để app chưa bật không đổi hành vi.
- Sau review: thêm `PresentationAttemptGate` (một lượt mỗi lần hiện), đánh dấu ad đã kết thúc cả khi show lỗi, xét lại cờ bỏ qua AOA lúc ad đóng, `.appOpenAd` tự gọi `confirmSkipNextAppResume()` sau khi bấm ad. Các phần này chỉ có gate được test bằng script; phần còn lại mới qua build.
