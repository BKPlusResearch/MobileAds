---
phase: 3
title: "Chờ new user dùng xong chức năng đầu tiên"
status: completed
priority: P1
dependencies: [1, 2]
---

# Phase 3: Chờ new user dùng xong chức năng đầu tiên

## Goal

Ở lần mở app đầu tiên, inter và AOA không load, không hiện cho tới khi user quay xong 1 video hoặc lưu/xuất
xong 1 lần edit. Từ lần mở thứ 2 chạy như trước.

## User chốt (2026-12-29)

- "Dùng xong" là có kết quả thành công. Mở tính năng rồi thoát, quay lỗi, mới bấm Record: không tính.
- Chỉ áp dụng ở lần mở đầu, dù lần mở thứ 2 user vẫn chưa dùng gì.
- Pod chặn, app báo "đã dùng". Không thêm key Remote Config.

## Non-goals

Reward, paywall, native, banner không đổi.

## Files

- MobileAds: `FirstUseHold.swift` (mới), `FullScreenAdCooldownPolicy.swift` (lý do `.waitingForFirstUse`),
  `AdMobHelper+Cooldown.swift` (`holdAdsUntilFirstUse()`, `markFirstUse()`), `AdMobHelper.swift`,
  `AppOpenModifier.swift` (không preload khi đang chờ), script test, `docs/full-screen-ad-cooldown.md`.
- ios046: `RecordScreenApp.swift` (bật chặn ngay sau `noteLaunch`), `AdStartup.swift`, `AdGate.swift`,
  `AdCoordinator.swift` (`noteFeatureUsed()`), `AppDependencies+Live.swift`, `RetentionNotifications.swift` và
  `RetentionHistory.swift` (`isCompletedFeatureUse`), test, `docs/ios046-monet.md`.

App bị tắt trong lúc quay rồi mở lại không tăng số phiên, nên trạng thái "đã dùng" được pod lưu xuống máy.

## Verification (iPhone 17 Pro, iOS 27.2, ad test)

- [x] Test luật pod 75/75; ios046 1000/1000; `tracking-audit.sh` và `check-integration-boundary.sh` mã 0
- [x] Cài mới, phiên 1, chưa dùng: đổi tab và quay lại app đều bị chặn, không có request inter hay AOA
- [x] Mở Video to Audio rồi thoát: vẫn chặn
- [x] Convert xong: app load inter; lần về đầu hiện rating; đổi tab kế tiếp hiện inter; quay lại app sau 33s hiện AOA
- [x] Phiên 2, chưa dùng (giả lập bằng launch argument): AOA splash vẫn hiện
- [ ] iPhone thật: quay xong video đầu tiên rồi quay lại app thì không có AOA ngay lúc đó
- [ ] iPhone thật: app bị tắt trong lúc quay ở lần mở đầu

## Rollback

Bỏ lời gọi `holdAdsUntilFirstUse` ở `RecordScreenApp.swift`. Sau khi release thì cần bản app mới.
