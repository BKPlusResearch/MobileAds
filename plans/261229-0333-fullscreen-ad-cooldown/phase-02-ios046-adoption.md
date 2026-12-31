---
phase: 2
title: "ios046: bật cooldown và kiểm tra"
status: in-progress
priority: P1
dependencies: [1]
---

# Phase 2: ios046: bật cooldown và kiểm tra

Repo: `/Users/bk02/workspace/ios046-screen-record`. Tạo nhánh mới từ `main`.

## Goal

ios046 dùng cooldown của pod thay cho bản tự viết, và sửa các lỗ hổng đã tìm thấy.

## Hiện trạng cần sửa

Từ đọc code, chưa chạy:

- Đóng AOA hoặc paywall xong, inter hiện được ngay (`Sources/Integrations/AdCoordinator.swift:65-89`).
- AOA có thể đè lên paywall mở từ `RecordingSettingSheet.swift:60` và `SaveVideoSheet.swift:60`, vì `RootView.swift:38-43` chỉ kiểm tra `activePaywall`.
- Inter show lỗi vẫn mất cooldown (`AdCoordinator.swift:86-87`).
- Reward đóng giữa chừng không tính cooldown (`AdCoordinator.swift:48`).
- Xem reward xong, inter kế tiếp bị bỏ dù đã qua bao lâu (`AdCoordinator.swift:50, 69-72`).

## Files

- Modify tạm: `Podfile` → `:path => '../MobileAds'`, giữ nguyên `:subspecs`. Đổi sang tag mới ở bước cuối.
- Modify: `Sources/Integrations/AppRemoteConfig.swift`, `RemoteConfigKey.swift`, `AdCoordinator.swift`, `AdStartup.swift`
- Create: `Sources/Integrations/PaywallAdBlock.swift` (red-team #10)
- Modify: `Sources/App/RootView.swift`
- Modify: `Sources/Domain/Protocols/MonetizationProtocols.swift`, `Sources/Services/Stubs/StubMonetization.swift`
- Modify: `docs/ios046-monet.md`

## Chuẩn bị

- Copy `/Users/bk02/Downloads/GoogleService-Info.plist` vào `Resources/` (target app gom thư mục này) trước khi chạy `bootstrap.sh`, rồi xác nhận file có trong `.app` sau khi build. Đã kiểm: `BUNDLE_ID` là `com.moboco.record`, đúng app. File nằm trong `.gitignore`, không commit, không in nội dung ra log.
- Tạo một simulator iOS 27.2 (máy chưa có máy ảo nào).

## Steps

1. Đổi Podfile sang path local, chạy `Scripts/bootstrap.sh`. CocoaPods không tạo `Pods/MobileAds` khi dùng `:path`, nên bước Tracking Lint (`project.yml:206`) sẽ lỗi. Tạo symlink tạm rồi kiểm tra file tồn tại (red-team #1):
   ```bash
   mkdir -p Pods/MobileAds && ln -sfn /Users/bk02/workspace/MobileAds/scripts Pods/MobileAds/scripts \
     && test -x Pods/MobileAds/scripts/tracking-audit.sh && echo lint-ok
   ```
2. **Kiểm đường chưa bật** với pod mới, trước khi sửa code app (red-team #8): build đạt; đóng inter → ra nền → quay lại thì AOA bị bỏ qua như cũ; log không có dòng chặn nào của pod.
3. Gọi `enableCooldown()` trong `AppRemoteConfig.configureIfPossible()`, **trước** `guard` kiểm tra `GoogleService-Info.plist`, để không có Firebase thì vẫn chạy mặc định.
4. Bỏ key riêng: xóa `ios046_inter_cooldown` khỏi `RemoteConfigKey` (kèm `isBooleanFlag` nếu không còn dùng), xóa `interstitialCooldownSeconds` và nhánh gán 60 trong `setDefaults`. Pod tự đọc key chung, app không khai báo gì.
5. `AdCoordinator`: xóa `lastInterstitialShownAt`, `isNextInterstitialSuppressed`, `suppressNextInterstitial()`. `showInterstitialIfReady` hỏi `canShow(.interstitial)` rồi mới đi tiếp. Khi bị chặn vẫn preload nếu chưa có ad.
6. Xóa `suppressNextInterstitial` khỏi protocol, stub và `RootView.swift:265`. Xóa được vì:
   - Luật "lưu bằng Watch Ad thì không hiện inter" đã có ở từng màn: `ViewVideoViewModel.swift:164`, `MyFileView+Sheets.swift:117`.
   - Sau khi mua, `AdGate.allows` đã tắt ad cho user premium.
7. Thêm `PaywallAdBlock` trong `Sources/Integrations`, bọc `FullScreenAdBlockScope` của pod. `RootView.makePaywall` (`RootView.swift:254`) dùng nó và gọi `end()` ngay đầu closure `onDismiss`. Cả ba nơi mở paywall đều đi qua hàm này, và mọi đường thoát của paywall đều gọi `onDismiss`. `RootView` không import MobileAds. (red-team #2, #10)
8. `ResumeAppOpenAdModifier` (`AdStartup.swift:131`): không load AOA lúc vào nền nếu paywall đang mở. Lúc quay lại, hỏi `canShow(.appOpen)` trước khi show.
9. Cập nhật `docs/ios046-monet.md`: bốn khoảng chờ, và đóng reward giữa chừng cũng tính cooldown. Ghi tên key chung.
10. **Bước cuối, sau khi user duyệt tag** (red-team #11): tag MobileAds, đổi Podfile sang tag đó, xóa symlink tạm, `pod install`, build và test lại, chạy lại một ca simulator. Sau đó mới commit ios046 cùng `Podfile.lock`.

## Verification

Build và test (chạy qua `ak host gate --`), dùng simulator đã tạo ở phần Chuẩn bị:

```bash
xcodebuild test -workspace RecordScreen.xcworkspace -scheme RecordScreen \
  -destination 'platform=iOS Simulator,name=<device>' > <scratch>/test.log 2>&1; echo rc=$?
grep -E '^\*\* TEST (SUCCEEDED|FAILED)' <scratch>/test.log
bash ../MobileAds/scripts/tracking-audit.sh . ios046; echo rc=$?
bash Scripts/check-integration-boundary.sh; echo rc=$?
```

Simulator, điều khiển bằng idb, chụp màn hình và đọc log chặn của pod:

- [x] Inter đổi tab → đóng → đổi tab trong 60s: không hiện; sau 60s: hiện
- [x] AOA đóng → đổi tab trong 30s: không có inter; sau 30s: có
- [x] Paywall Home đóng → đổi tab trong khoảng chờ: không có inter; sau đó: có (thử với mặc định cũ 60s, sau đó user đổi thành 30s)
- [ ] Reward xem hết, và reward đóng giữa chừng: đều tính cooldown
- [x] Mở paywall từ Home, Recording Setting, Save sheet → ra nền → quay lại: không có AOA
- [x] Ra nền rồi quay lại lần hai trong 30s sau khi đóng AOA: không có AOA; sau 30s: có
- [ ] Đóng paywall bằng nút X, mua, khôi phục: token nhả ngay
- [x] Bấm Watch Ad, ra nền rồi quay lại khi reward còn đang load: không có AOA
- [ ] Firebase: đổi `inter_cooldown` trên Console, mở lại app, log chặn in đúng số mới (red-team #7)
- [ ] Lưu bằng Watch Ad: không có inter khi rời màn kết quả
- [x] Bấm vào ad ra ngoài app rồi quay lại: không có AOA
- [x] Phiên lẻ mở app: AOA → paywall vẫn như cũ

Muốn test nhanh thì đặt số giây nhỏ qua mặc định trong bản Debug tạm thời, và phải chạy lại ít nhất một ca với giá trị thật.

## Risk

- **Key cũ:** Console đang là 60 hoặc chưa tạo, nên không cần chuyển giá trị. Giữ key cũ cho tới khi các bản app cũ hết người dùng. <!-- Updated: Validation Session 1 - key cũ -->
- **iOS 17.0/17.1 chưa kiểm:** không có máy. Báo cáo cuối phải ghi rõ, không được ghi là đã kiểm. <!-- Updated: Validation Session 1 - iOS 17 -->
- **Test ad không có fill:** không kết luận là bị chặn. Phải thấy log chặn của pod.
- **Nâng từ 2.2.4** kéo theo thay đổi IAP của 2.2.5: thử lại mua và khôi phục trên sandbox trước khi release.

## Rollback

Trả Podfile về tag cũ và revert nhánh. Sau khi release thì cần bản app mới.

## Kết quả (2026-12-29, iPhone 17 Pro, iOS 27.2, ad test)

- Xong bước 1 đến 9. Build đạt, 999/999 test, `tracking-audit.sh` và `check-integration-boundary.sh` mã 0. Bước 2 kiểm bằng bản build tạm không gọi `enableCooldown()`: hành vi như cũ, không có log chặn.
- Reward xem hết tính cooldown (inter và AOA). Reward đóng giữa chừng chưa thử: ad test không cho đóng sớm.
- Watch Ad rồi quay lại khi reward còn load: chặn, `reason=adShowing`. Reward load xong khi app còn ở nền thì lượt reward bị hủy và AOA hiện lúc quay lại. User chốt 2026-12-29: giữ nguyên, AOA vẫn hiện như bình thường.
- Lưu bằng Watch Ad: không có inter khi rời màn, nhưng lần đó popup rating cũng đang hiện nên chưa tách được nguyên nhân.
- Token nhả ngay: đã thử nút X. Mua và khôi phục chưa thử.
- Bấm native ad rồi quay lại: không có AOA. Chưa thử bấm vào inter.
- Còn lại: ca Firebase `inter_cooldown`, bước 10.
