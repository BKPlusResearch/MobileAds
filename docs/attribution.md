# Attribution: AppsFlyer & Qonversion (subspec tuỳ chọn)

Từ `2.1.0`, AppsFlyer và Qonversion là **subspec tuỳ chọn**. `pod 'MobileAds'` chỉ cài
`Core` — đúng những gì bản trước cài, không kéo thêm SDK nào. App muốn dùng thì ghi tên
subspec trong `Podfile`:

```ruby
# Chỉ Core (mặc định, như cũ)
pod 'MobileAds', :git => "https://github.com/BKPlusResearch/MobileAds.git", :tag => '2.1.0'

# Core + AppsFlyer + Qonversion
pod 'MobileAds', :git => "https://github.com/BKPlusResearch/MobileAds.git", :tag => '2.1.0',
    :subspecs => ['Core', 'AppsFlyer', 'Qonversion']
```

Mọi subspec biên dịch vào cùng module `MobileAds`: vẫn `import MobileAds`, không import SDK.
Không cài subspec thì `AppsFlyerManager` / `QonversionManager` không tồn tại — gọi chúng là
lỗi biên dịch, không phải lỗi runtime.

| Subspec | SDK | Làm gì |
|---|---|---|
| `AppsFlyer` | `AppsFlyerFramework ~> 7.0.4` | Install attribution, session, OneLink, `af_ad_view` kèm ad revenue, `af_start_trial` / `af_purchase` |
| `Qonversion` | `Qonversion ~> 6.18.0` | Subscription analytics ở chế độ `.analytics` |

## Khởi tạo

Trong `application(_:didFinishLaunchingWithOptions:)`, **sau** `EntitlementService.shared.bootstrap()`:

```swift
AppsFlyerManager.shared.configure(
    devKey: "<AppsFlyer dev key>",
    appleAppID: "<App Store ID dạng số>",
    launchOptions: launchOptions
)
QonversionManager.shared.configure(projectKey: "<Qonversion project key>")
```

Gọi AppsFlyer trước: khi cả hai subspec cùng được cài, Qonversion gắn AppsFlyer install ID
(`appsFlyerUserID`) vào user để đối chiếu doanh thu theo nguồn cài đặt.

Không cần forward purchase bằng tay. Mỗi manager tự đăng ký nhận sự kiện từ
`EntitlementService` khi được `configure`.

## Hành vi

### AppsFlyer

- **Chờ ATT.** Session chỉ `start()` khi ATT đã có câu trả lời (hoặc sau 60 giây), để install
  đầu tiên mang IDFA khi user cho phép. App vẫn tự xin ATT như cũ; manager chỉ chờ kết quả.
  Dùng `registerSessionReadyListener` của SDK 7.x — `start()` mỗi lần vào foreground.
- **Consent EU.** `configure` bật `enableTCFDataCollection(true)`: SDK gửi kèm chuỗi TCF mà form
  UMP đã lưu. App không phải gọi gì thêm. App xin UMP trước ATT (như `configAds`) thì session
  đầu tiên thường đã có consent, trừ khi hết 60 giây chờ hoặc ATT đã bị tắt sẵn trên máy.
- **`af_start_trial`** khi bắt đầu một kỳ subscription miễn phí. Từ bản này free trial **không**
  còn gửi `af_purchase` với doanh thu `0`.
- **`af_purchase`** cho mọi giao dịch thu tiền mà `EntitlementService` xử lý, với `af_revenue`,
  `af_currency`, `af_content_id` (product ID), `af_order_id` (transaction ID):
  - lần mua qua `purchase(_:)`: số tiền theo `EntitlementPricing.chargedPrice`;
  - giao dịch đến qua `Transaction.updates` (trial chuyển sang trả phí, gia hạn, Ask to Buy,
    offer code): số tiền StoreKit ghi trên chính transaction.
- **Không gửi:** refund, bản chia sẻ qua Family Sharing, giao dịch đã gửi trên máy này, giao dịch
  `updates` có trước lần `configure` đầu tiên của bản này trên máy (tránh ghi lại doanh thu cũ sau
  khi cài lại hoặc cập nhật), và giao dịch `updates` sandbox / TestFlight khi `debug` là `false`.
- **Giới hạn của việc đo từ thiết bị:** giao dịch xảy ra lúc app đóng chỉ được gửi khi user mở lại
  app, theo giờ mở app. User không mở lại thì không có event. User dùng nhiều thiết bị có thể
  bị đếm trùng vì mỗi máy chống trùng riêng.
- **Đừng bật** integration doanh thu server-to-server từ Qonversion sang AppsFlyer: nó gửi lại
  đúng những giao dịch trên, doanh thu bị đếm hai lần.
- Gọi `configure` ngay trong `didFinishLaunching`. Giao dịch đến trước đó không có ai ghi nhận.
- **Ad revenue (`af_ad_view`).** Mỗi paid event AdMob mà `AdRevenueManager.logRevenue` nhận
  được, AppsFlyer nhận một in-app event `af_ad_view` kèm `af_revenue`, `af_currency` và
  `af_adrev_ad_type` — cùng lúc và cùng giá trị với Facebook `AD_IMPRESSION`, giống cách Adjust
  từng gửi event có revenue. Không dùng `logAdRevenue` (Ad Revenue theo impression của
  AppsFlyer). Không phải sửa call site nào. Test ad unit của Google không phát paid event, nên
  chỉ thấy event này với ad unit thật.
- `AppsFlyerManager.shared.logEvent(_:values:)` cho event khác; `appsFlyerUID` để lấy install ID.

### OneLink

Gán callback **trước** `configure`, rồi chuyển tiếp link hệ thống đưa cho app:

```swift
AppsFlyerManager.shared.onDeepLink = { link in
    // link.value = deep_link_value; link.isDeferred = true khi user cài app từ link
    Router.shared.open(link.value)
}
AppsFlyerManager.shared.onConversionData = { result in /* af_status, media_source, campaign… */ }
AppsFlyerManager.shared.configure(devKey: "...", appleAppID: "...", launchOptions: launchOptions)
```

| App dùng | Gọi |
|---|---|
| `application(_:open:options:)` | `handleOpen(url, options: options)` |
| `application(_:continue:restorationHandler:)` | `handleUserActivity(userActivity)` |
| `SceneDelegate` | hai hàm trên, cho cả `connectionOptions` lúc mở app lần đầu |
| SwiftUI `.onOpenURL` | `handleOnOpenURL(url)` |

Callback chạy trên main actor. Deferred deep link đến ở lần mở đầu tiên, thường khi app còn ở
splash hoặc onboarding: app tự giữ `value` lại đến khi điều hướng được.

App phải tự thêm: OneLink template trên dashboard AppsFlyer, Associated Domains
`applinks:<subdomain>.onelink.me`, và URL scheme nếu template dùng.

### Bản sao postback SKAN / AdAttributionKit

Thêm vào `Info.plist` của **app** (pod không khai thay được) để Apple gửi bản sao postback cho
AppsFlyer. Giá trị lấy theo
[hướng dẫn của AppsFlyer](https://support.appsflyer.com/hc/en-us/articles/4402320969617).
Mỗi app chỉ khai được một endpoint, nên app đang trỏ về bên khác (vd Adjust) phải chọn một.

### Qonversion

- `launchMode: .analytics`: `EntitlementService` vẫn là nơi duy nhất finish transaction và
  quyết định premium. Qonversion chỉ quan sát.
- Gửi đúng transaction vừa xảy ra: lần mua trong app và mọi transaction đến qua
  `Transaction.updates` (gia hạn, Ask to Buy, refund, mua trên thiết bị khác). Restore thành
  công thì sync toàn bộ.
- **Không sync lúc launch.** Qonversion đọc app receipt mỗi lần gửi; máy không có receipt
  (cài từ Xcode, simulator) thì nó yêu cầu refresh receipt — hiện prompt "Sign in to Apple
  Account". Chỉ gửi khi có transaction là tránh được việc này.
- Gia hạn khi app đóng: cấu hình App Store Server Notifications trỏ về Qonversion trên dashboard.

## Kiểm tra

- Log: `🚀 Qonversion initialized with userID: QON_…` khi launch.
- AppsFlyer: request tới `att.conversions.appsflyersdk.com` ngay sau khi trả lời ATT ở lần
  cài đầu, `att.launches.appsflyersdk.com` ở những lần foreground sau
  (`xcrun simctl spawn <udid> log show --predicate 'eventMessage CONTAINS "appsflyersdk.com"'`).
  Dùng SDK Integration Test trên dashboard AppsFlyer để xác nhận install.
- Mua bằng tài khoản sandbox → transaction hiện ở chế độ Sandbox trên dashboard Qonversion,
  event `af_start_trial` (gói có trial) hoặc `af_purchase` hiện trong AppsFlyer. Bản Debug gửi cả
  gia hạn sandbox.
- Quy tắc chọn event: `scripts/test-appsflyer-transaction-policy.sh`.

## Ghi chú cho người bảo trì

Quy tắc trial / trả phí / bỏ qua và chống trùng nằm ở
`MobileAds/AppsFlyer/AppsFlyerTransactionPolicy.swift`, không phụ thuộc StoreKit hay SDK.

Core không phụ thuộc SDK nào ở đây. Liên kết với giao dịch là protocol nội bộ
`EntitlementTransactionObserver` (`MobileAds/IAP/EntitlementTransactionObservers.swift`):
`EntitlementService` thông báo sau khi đã xử lý xong, trên một task riêng, nên observer chậm
không làm trễ kết quả mua hay gia hạn. Thêm SDK attribution mới = một subspec mới với một
class tuân theo protocol này.
