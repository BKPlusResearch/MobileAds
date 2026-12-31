# MobileAds — Cooldown cho ad full-screen

Pod nhớ lúc ad full-screen và paywall đóng, rồi chặn interstitial và App Open (AOA) nếu
chưa đủ thời gian. Rewarded, rewarded interstitial và paywall **không bao giờ** bị chặn.

Mặc định tắt. App chỉ nâng pod mà không gọi `enableCooldown()` thì chạy như cũ.

## Luật

Tên key Remote Config giống nhau ở mọi app, không thêm tiền tố app.

| Remote key | Mặc định | Ý nghĩa |
|---|---|---|
| `inter_cooldown` | 60 | Inter chờ sau khi đóng inter, rewarded, rewarded interstitial |
| `inter_after_aoa_gap` | 30 | Inter chờ sau khi đóng AOA |
| `inter_after_paywall_gap` | 30 | Inter chờ sau khi đóng paywall |
| `aoa_cooldown` | 30 | AOA chờ sau khi đóng bất kỳ ad full-screen hoặc paywall |

- Đơn vị là giây. `0` tắt riêng luật đó. Thiếu key, số âm hoặc chữ không phải số (`60s`) thì
  dùng mặc định. Tối đa 3600.
- Mỗi luật tính riêng theo lần đóng gần nhất. Còn một luật chưa hết giờ là còn chặn.
- Paywall đang mở thì **luôn** chặn inter và AOA, không có key nào tắt được. Tương tự khi ad full-screen khác đang hiện, và khi
  rewarded user vừa bấm xem đang load.
- App có thể chặn inter và AOA tới khi user dùng xong chức năng đầu tiên, xem [bên dưới](#chờ-user-dùng-xong-chức-năng-đầu-tiên).
- Chỉ tính giờ khi ad đã hiện rồi đóng. Load lỗi và show lỗi không tính.
- Không lưu qua lần tắt app. Mở app lạnh thì chưa có lịch sử, nên AOA splash luôn qua.
- App không cần khai báo default: pod đọc key mỗi lần kiểm tra, giá trị vừa activate có hiệu lực ngay.

## API

```swift
AdMobHelper.shared.enableCooldown()              // một lần lúc mở app, trước hay sau Firebase đều được

AdMobHelper.shared.canShow(.interstitial)        // hoặc .appOpen; chưa bật thì luôn true
AdMobHelper.shared.cooldownBlockReason(.appOpen) // nil, .waitingForFirstUse, .paywallOpen, .adShowing, .coolingDown(remaining:)
```

Hỏi `canShow` **trước khi load**, để không request một ad rồi bỏ. Lúc show pod tự kiểm tra lại:

- `showInterstitialAd` ném `AdMobHelperError.blockedByCooldown`.
- `showAppOpenAd` gọi `statusCallback(.didFailToPresent)` đúng một lần.
- Cả hai giữ lại ad đã load cho lần sau.

Bị chặn không phải lỗi: app vẫn chuyển màn bình thường.

Mỗi lần chặn, console in một dòng `AdMobHelper cooldown: blocked …` kèm lý do, số giây còn lại, key và
số giây đang áp dụng. Pod không gửi event nào cho việc này.

### Chờ user dùng xong chức năng đầu tiên

```swift
if isFirstLaunch { AdMobHelper.shared.holdAdsUntilFirstUse() }   // trước khi load ad đầu tiên

AdMobHelper.shared.markFirstUse()                                // user có kết quả thành công đầu tiên
```

- Chỉ chặn inter và AOA, và chỉ khi app đã gọi `enableCooldown()`.
- App tự chọn lần mở nào bị chặn, và thế nào là "dùng xong". Chặn chỉ có hiệu lực trong lần mở đó, nên lần mở
  nào cần thì gọi lại.
- `markFirstUse()` được lưu xuống máy: app bị tắt rồi mở lại thì không chặn lần nữa. Gọi nhiều lần không sao.
- Đang chờ thì đừng load inter hay AOA: kiểm tra `cooldownBlockReason(…) == .waitingForFirstUse`. `.appOpenAd`
  và `.interstitialAd` tự kiểm tra.
- Không có key Remote Config. Quên gọi `markFirstUse()` thì ad bị chặn hết lần mở đó.

### Paywall trên UIKit

```swift
final class PaywallViewController: UIViewController {
    private var adBlock: AdBlockToken?

    override func viewDidLoad() {
        super.viewDidLoad()
        adBlock = AdMobHelper.shared.beginBlocking()
    }

    private func close() {
        adBlock?.end()
        dismiss(animated: true)
    }
}
```

Paywall mở tiếp một popup offer thì popup giữ token riêng. Giờ đóng tính từ token **cuối cùng** kết thúc.
`end()` gọi được từ mọi luồng, gọi nhiều lần chỉ tính lần đầu.

### Paywall trên SwiftUI

```swift
FullScreenAdBlockScope { end in
    PaywallView(onDismiss: { end(); dismiss() })
}
```

Gọi `end()` ở **mọi** đường thoát: đóng, mua xong, khôi phục xong. Paywall mở bằng sheet còn đóng được
bằng cách vuốt xuống, không đi qua nút đóng: gọi `end()` trong `onDisappear` của paywall (SwiftUI),
`presentationControllerDidDismiss` (UIKit), hoặc chặn vuốt bằng `interactiveDismissDisabled()` /
`isModalInPresentation`. Token cũng tự kết thúc khi bị giải
phóng, nhưng đó chỉ là dự phòng: màn bị leak thì ad bị chặn mãi.

### `.interstitialAd` và cờ bỏ qua resume

- `.interstitialAd` hỏi `canShow` trước khi load. Khi app đã bật cooldown, bị chặn hoặc lỗi
  đều báo `onStatusChange(.didFailToPresent)` một lần rồi đặt `isPresented = false`. Khi chưa bật, lỗi
  load vẫn chỉ đặt `isPresented = false` như trước.
- Hiện inter hoặc rewarded không còn bật `shouldSkipNextAppResume` khi app đã bật cooldown và
  `aoa_cooldown` lớn hơn 0, vì `aoa_cooldown` đã lo việc đó. `confirmSkipNextAppResume()` khi user bấm
  ad rời app vẫn hoạt động như cũ; `.appOpenAd` tự gọi, app UIKit tự gọi trong handler background.

## Migrate một app

1. Gọi `enableCooldown()` lúc mở app.
2. Tìm và **xóa cooldown cũ của app** (biến giờ hiện gần nhất, cờ bỏ inter kế tiếp). Để lại thì ad bị chặn
   hai lớp.
3. Key riêng của app (`iosNNN_inter_cooldown`) đang có giá trị khác mặc định trên Console thì chép sang
   `inter_cooldown`. Giữ key cũ tới khi không còn ai dùng bản app cũ.
4. Bọc mọi paywall bằng token hoặc `FullScreenAdBlockScope`, thay cho cờ skip đặt lúc đóng paywall.
5. Hỏi `canShow` trước khi load inter và AOA.
6. Bắt `blockedByCooldown` riêng với lỗi load: đừng load lại, đừng ghi là lỗi ad.
7. Có `switch` đủ case trên `AdMobHelperError` thì thêm case mới.
8. Chạy app, đọc dòng `AdMobHelper cooldown:` để chắc ad bị chặn do luật chứ không phải do không có fill.

ios060 đang nhúng bản copy của pod, nên nâng tag không đưa tính năng này tới app đó.

## Tắt từ xa

Đặt số giây của luật cần tắt về `0`. Ad sẽ hiện dày hơn, vì app đã bỏ cooldown riêng. Việc chặn khi paywall
đang mở vẫn giữ, nên quên gọi `end()` mà màn bị leak thì chỉ sửa được bằng bản app mới hoặc khi user mở lại app.
