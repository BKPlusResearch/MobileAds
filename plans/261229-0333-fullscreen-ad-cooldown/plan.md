---
title: "Cooldown cho ad full-screen trong MobileAds, áp dụng đầu tiên cho ios046"
description: "Pod giữ toàn bộ luật cooldown giữa inter, AOA, reward và paywall, đọc Remote Config và chặn ngay lúc show; ios046 là app đầu tiên bật."
status: in-progress
priority: P1
branch: new-MobileAds
tags: [feature, ads, remote-config]
blockedBy: []
blocks: []
created: 2026-12-29
---

# Cooldown cho ad full-screen

## Contract

- **Outcome:** inter và AOA không hiện sát một ad full-screen hoặc paywall khác, và không đè lên paywall đang mở. Số giây chỉnh được từ Firebase.
- **Constraints:**
  - Mặc định tắt. App chỉ nâng pod mà không bật thì chạy như cũ.
  - Pod không bao giờ chặn reward, reward inter hay paywall.
  - Inter bị chặn thì app vẫn chuyển màn bình thường.
  - iOS 15 trở lên, Swift 5.5 (`MobileAds.podspec`).
  - Mọi app dùng chung tên key, không có key riêng theo app (user chốt 2026-12-29). `ios046_inter_cooldown` bị bỏ.
  - Không thêm event ad: chuẩn tracking chỉ cho 16 tên `{app}_ad_*` (`docs/tracking-standard.md` mục 7).
- **Non-goals:** migrate các app còn lại, giới hạn số ad mỗi ngày, đổi thứ tự AOA → paywall lúc mở app, lưu cooldown qua lần tắt app.

## Luật

| Remote key | Mặc định | Ý nghĩa |
|---|---|---|
| `inter_cooldown` | 60 | Inter chờ sau khi đóng inter, reward, reward inter |
| `inter_after_aoa_gap` | 30 | Inter chờ sau khi đóng AOA |
| `inter_after_paywall_gap` | 30 | Inter chờ sau khi đóng paywall (user đổi từ 60, 2026-12-29) |
| `aoa_cooldown` | 30 | AOA chờ sau khi đóng bất kỳ ad full-screen hoặc paywall |

- Không có công tắc tổng từ xa: user bỏ `fullscreen_ad_cooldown_enabled` ngày 2026-12-29, vì paywall đang mở thì luôn không hiện ad.
- `0` là tắt luật đó. Thiếu key, số âm, hoặc chữ không phải số (ví dụ `60s`) thì dùng mặc định. Tối đa 3600 giây.
- Mỗi luật tính riêng theo lần đóng gần nhất của loại đó; còn một luật chưa hết giờ là còn chặn.
- Paywall đang mở (còn ít nhất một token) thì chặn inter và AOA.
- Ad full-screen khác đang hiện, hoặc reward user vừa bấm xem đang load, thì chặn inter và AOA.
- Chỉ tính giờ khi ad đã hiện rồi đóng. Load lỗi và show lỗi không tính.
- Lần mở đầu, app có thể chặn inter và AOA tới khi user dùng xong 1 chức năng (phase 3, user chốt 2026-12-29).
- AOA splash không cần ngoại lệ: mở app lạnh thì chưa có lịch sử nên luôn qua.

## Phases

| # | Phase | Status |
|---|-------|--------|
| 1 | [MobileAds: luật và API cooldown](./phase-01-mobileads-cooldown.md) | Completed |
| 2 | [ios046: bật cooldown và kiểm tra](./phase-02-ios046-adoption.md) | In progress |
| 3 | [Chờ new user dùng xong chức năng đầu tiên](./phase-03-first-use-hold.md) | Completed |

Tuần tự, phase 2 cần phase 1 xong. Phase 3 thêm sau theo yêu cầu của user, phát hành cùng bản pod.

## App tiếp theo có dùng lại được không

Lấy ios002 làm phép thử. **Giữ nguyên:** luật, API, cách chặn lúc show. **Phải đổi ở app:** gọi `enableCooldown()` (key `inter_cooldown` và `inter_after_aoa_gap` đã trùng tên), giữ token trong 3 màn UIKit, xóa phần cooldown trong `AdsCooldownCoordinator`. Luật "chưa gọi lần đầu thì không hiện inter" và cờ `inter_reset_after_reward` là của riêng ios002, để lại ở app hoặc bỏ khi migrate. Phase 1 chứng minh phần UIKit bằng test token nối tiếp.

## Success Criteria

- [x] Script test của pod đạt, có ca cho từng luật
- [x] ios046 build và test đạt với pod local; `tracking-audit.sh` trả mã 0
- [x] Simulator: inter bị chặn rồi hiện lại đúng giờ sau inter, reward, AOA, paywall
- [x] Simulator: AOA không đè lên paywall mở từ Home, Recording Setting, Save sheet
- [x] Chưa bật cooldown thì hành vi pod không đổi, kiểm bằng ios046 với pod mới trước khi bật
- [ ] Đổi `inter_cooldown` trên Firebase thì app nhận số mới
- [x] New user chưa dùng chức năng nào thì không có inter hay AOA ở lần mở đầu (simulator)
- [ ] iPhone thật: quay xong video đầu tiên rồi quay lại app thì không có AOA ngay
- [ ] ios046 build và test đạt lại với pod đã tag

## Cần user duyệt trước khi làm

- Commit, push ở từng repo.
- Tạo và sửa key trên Firebase Console của ios046 (user làm, hoặc cho phép).
- Tag MobileAds bản mới và đổi Podfile ios046 sang tag đó. ios046 đang ở 2.2.4 nên sẽ nhận cả thay đổi IAP của 2.2.5.

## Chưa kiểm chứng

- `aoa_cooldown` 30s do user chốt, chưa có số liệu. So doanh thu AOA và retention ở ios046 trước/sau rồi mới áp dụng rộng.
- Hành vi trên iOS 17.0/17.1. Không có máy để thử, user chấp nhận bỏ qua. Dự phòng: `end()` tường minh.

## Unresolved questions

Không còn.

## Red Team Review

### Session: 2026-12-29
**Findings:** 11 sau khi gộp từ 16 (11 accepted, 0 rejected). User duyệt cả 11.
**Severity breakdown:** 1 Critical, 6 High, 4 Medium

| # | Finding | Severity | Disposition | Applied To |
|---|---------|----------|-------------|------------|
| 1 | Pod `:path` làm mất script lint, ios046 không build | Critical | Accept | Phase 2 |
| 2 | Bỏ chặn paywall phụ thuộc SwiftUI giải phóng view | High | Accept (modified) | Phase 1, 2 |
| 3 | `deinit` không an toàn luồng | High | Accept | Phase 1 |
| 4 | Rollback bằng `0` làm ad dày hơn; giá trị sai thành `0` | High | Accept | Phase 1, 2 |
| 5 | Không chặn khi ad khác đang hiện hoặc reward đang load | High | Accept | Phase 1, 2 |
| 6 | Script test không tới được token và Remote Config | High | Accept | Phase 1 |
| 7 | Không chứng minh chỉnh được từ Firebase | High | Accept | Phase 2 |
| 8 | Không kiểm đường chưa bật | Medium | Accept | Phase 2 |
| 9 | `InterstitialModifier` load rồi mới bị chặn, không báo app | Medium | Accept | Phase 1 |
| 10 | `RootView` không được import MobileAds | Medium | Accept | Phase 2 |
| 11 | Commit ios046 không build được với Podfile đi kèm | Medium | Accept | Phase 2 |

Sửa đổi ở #2: kết thúc token tường minh trong `onDismiss` của `makePaywall`, thay vì gắn riêng 3 nơi. `PaywallViewModel` gọi `onDismiss` ở cả ba đường thoát: mua, khôi phục, đóng (`PaywallViewModel.swift:158, 186, 220`).

### Whole-Plan Consistency Sweep
- Files reread: plan.md, phase-01, phase-02
- Decision deltas checked: 13 (11 finding, một tên key chung, bỏ `interCooldownKey`)
- Unresolved contradictions: 0

## Validation Log

### Session 1: 2026-12-29
**Câu hỏi:** 4

| Quyết định | Trả lời của user |
|---|---|
| Lưu cooldown qua lần tắt app | Không, đếm lại từ đầu |
| `aoa_cooldown` | 30 giây |
| `ios046_inter_cooldown` trên Console | 60 hoặc chưa tạo, nên không cần chuyển giá trị |
| Thử trên iOS 17.0/17.1 | Không có máy, bỏ qua; báo cáo phải ghi rõ phần này chưa kiểm |

### Verification Results
- **Tier:** Light. Phần lớn claim đã được hai reviewer kiểm ở Red Team Review; phiên này kiểm thêm 5.
- **Claims checked:** 5
- **Verified:** 4 | **Failed:** 0 | **Unverified:** 1
- VERIFIED: bản Debug của ios046 dùng ad unit test (`AppAdUnitID.swift`, `testID`).
- VERIFIED: mua, khôi phục, đóng đều gọi `onDismiss` (`PaywallViewModel.swift:158, 186, 220`).
- VERIFIED: `AppOpenModifier` của pod chịu được AOA bị chặn, vì đã xử lý qua `statusCallback` (`AppOpenModifier.swift:60-63`).
- VERIFIED: `showRewardedInterstitialAd` có nhiều đường thoát bằng `throw` (`AdMobHelper+RewardedInterstitial.swift:72-85`), nên cờ "đang yêu cầu reward" phải tắt bằng `defer`.
- UNVERIFIED: hành vi trên iOS 17.0/17.1. User chấp nhận.
- Ghi chú: `MobileAds.xcodeproj` đã thiếu sẵn `TrackedButton.swift` và `NativeAdWeakMap.swift`. App dùng pod qua podspec nên không ảnh hưởng.

### Whole-Plan Consistency Sweep
- Files reread: plan.md, phase-01, phase-02
- Decision deltas checked: 4
- Reconciled stale references: 4
- Unresolved contradictions: 0

<!-- slug: fullscreen-ad-cooldown -->
