# MobileAds — Chuẩn tracking Firebase Analytics

Spec duy nhất cho tên event, param và user property của mọi app BKPlus iOS. Dev, QA và AI agent đọc rồi làm theo.

Phạm vi: chỉ Firebase Analytics. Không gồm AppsFlyer, Qonversion hay SDK attribution khác.

Rule AIKit trỏ tới spec này: `/Users/shjn/work_space/My App/AIKit/rules/analytics-tracking.md`.

Tên event, param và định danh code giữ tiếng Anh.

## Mục lục

- [1. Format tên event](#1-format-tên-event) · [2. Danh sách action cố định](#2-danh-sách-action-cố-định) ·
  [3. Event bắt buộc cho mỗi màn](#3-event-bắt-buộc-cho-mỗi-màn) · [4. Paywall](#4-paywall) ·
  [5. Kết quả mua](#5-kết-quả-mua) · [6. Ad full-screen (AOA, inter)](#6-ad-full-screen-aoa-inter) ·
  [7. Vòng đời ad full-screen](#7-vòng-đời-ad-full-screen) · [8. Param chuẩn và custom dimension](#8-param-chuẩn-và-custom-dimension) ·
  [9. User property bắt buộc](#9-user-property-bắt-buộc) · [10. Tracking plan của mỗi app](#10-tracking-plan-của-mỗi-app) ·
  [11. Checklist release](#11-checklist-release) · [12. Migrate app cũ](#12-migrate-app-cũ) ·
  [Ví dụ ios099](#ví-dụ-ios099)
- API pod: [API tracking trong pod](#api-tracking-trong-pod) · [SwiftUI và hybrid](#swiftui-và-hybrid) · [Tracking lint](#tracking-lint)

## 1. Format tên event

```
{app}_{screen}_{action}
```

- `{app}` = `iosNNN`, lấy theo tên repo. Ví dụ repo `ios099-demo` → `ios099`.
- Chỉ dùng ký tự `[a-z0-9_]`. Không chữ hoa, không dấu cách, không dấu gạch ngang.
- Tổng độ dài ≤ 40 ký tự (giới hạn Firebase).
- Mã màn (`{screen}`) ≤ 14 ký tự. Với `iosNNN_` chiếm 7 ký tự, còn 33 ký tự cho `{screen}_{action}`.
- Mã màn là danh từ ngắn, ổn định, không đổi theo bản release. Ví dụ `splash`, `home`, `paywall`, `settings`.

Ví dụ: `ios099_home_view`, `ios099_paywall_buy_click`.

## 2. Danh sách action cố định

Chỉ dùng các action sau. Lint build-phase (lỗi làm fail build) và validator runtime (DEBUG `assertionFailure`) từ chối action ngoài danh sách. Action khớp theo hậu tố nên dạng ghép được phép: `{target}_click`, `{target}_select`, `aoa_show`, `reward_load_fail`.

| Nhóm | Action | Khi nào |
|---|---|---|
| Điều hướng | `view` | Màn xuất hiện |
| | `back` | User quay lại |
| | `close` | User đóng màn/sheet/popup |
| | `next` | User sang bước kế (onboarding) |
| | `skip` | User bỏ qua bước |
| Bấm nút | `{target}_click` | User bấm một nút. `{target}` là danh từ ngắn, ví dụ `create_click`. Nút luôn là `{target}_click`, không có biến thể khác |
| Thao tác | `select` | Chọn một mục trong danh sách/lưới/segment. Ví dụ `home_card_select` |
| | `swipe` | Vuốt chuyển mục. Ví dụ `home_card_swipe` |
| | `toggle` | Bật/tắt một công tắc. Ví dụ `theme_lock_toggle` |
| | `change` | Đổi một giá trị (sắp xếp, ngôn ngữ). Ví dụ `seeall_sort_change` |
| | `claim` | Nhận thưởng. Ví dụ `checkin_claim` |
| | `unlock` | Mở khoá nội dung. Ví dụ `theme_unlock` |
| Luồng tác vụ | `start`, `complete`, `success`, `fail`, `cancel` | Vòng đời của một tác vụ |
| Vòng đời app | `launch`, `resume` | Chỉ với mã màn `app`: `{app}_app_launch` (mở app lạnh), `{app}_app_resume` (vào lại từ nền) |
| Ad | `show`, `show_fail`, `close` | Chỉ trong tên ad. Chỉ trong tên ad do pod bắn. Xem [mục 6](#6-ad-full-screen-aoa-inter) và [mục 7](#7-vòng-đời-ad-full-screen) |
| Mua | `purchase` | Mua trên **bất kỳ màn nào**: `{app}_{screen}_purchase`, ví dụ `ios002_eve_pass_purchase`. Mọi event mua (kể cả `{app}_iap_*`) mang param `screen` = mã màn nơi mua. Xem [mục 5](#5-kết-quả-mua) |
| Vòng đời ad | `request`, `load`, `load_fail` | Chỉ trong `{app}_ad_*`, do pod bắn. Xem [mục 7](#7-vòng-đời-ad-full-screen) |

Không dùng:

- `tap` → dùng `{target}_click`.
- `open` → dùng `view`.
- `impression` → dùng `view` (màn). Impression của ad do AdMob tự log (`ad_impression`).
- `show` ngoài ad → dùng `view`.
- `reward` → AdMob tự log `ad_reward`. Click ad → AdMob tự log `ad_click`.
- `dismiss` → dùng `close`.
- Dạng cũ `{screen}_click_{target}`, `_tap_`, `_open_` (hậu tố khác có thể hợp lệ, nhưng tên chứa `_click_`, `_tap_`, `_open_` ở giữa bị từ chối). Dạng `click_{target}` đứng đầu cũng không đạt vì action không nằm cuối tên.
- Động từ ngoài danh sách (`pick`, `clear`, `hold`, `delete`, `remove`, `allow`, `deny`…) → dùng `{target}_click` hoặc action gần nghĩa nhất ở trên. Cần action mới thì sửa danh sách này, lint và validator cùng một PR.

Ước lượng số tên event cho trần 500 của Firebase (app 40 màn): mỗi action mới thêm tối đa 1 tên mỗi `{target}` có dùng, tức vài chục tên; `launch`/`resume` thêm đúng 2 tên (màn `app` duy nhất). Đã tính vào ước lượng của lint (`estimate`, xem [Tracking lint](#tracking-lint)).

## 3. Event bắt buộc cho mỗi màn

- `_view` khi màn xuất hiện. Một lần mỗi lần xuất hiện.
- `_{target}_click` cho mỗi nút dẫn sang màn khác.
- `_back` hoặc `_close` cho mỗi đường thoát.
- Onboarding đánh số theo thứ tự: `onb1`, `onb2`, `onb3`…

Ví dụ màn `home` có nút "Tạo" dẫn sang màn `create`:

- `ios099_home_view`
- `ios099_home_create_click`

Màn `create` có nút back:

- `ios099_create_view`
- `ios099_create_back`

Màn nào thay đổi nội dung theo state mà user thấy là màn khác (ví dụ kết quả) thì cho mã màn riêng.

**Mã màn là `String` enum hoặc `static let` literal, liệt kê ở cột "Mã" của tracking plan.** Không ghép từ dữ liệu (slug danh mục, ID item): mỗi giá trị khác nhau thành một tên event mới và ăn vào trần 500. Thể loại đi vào param, không đi vào tên.

## 4. Paywall

Mã màn là `paywall`. Event:

| Event | Khi nào |
|---|---|
| `{app}_paywall_view` | Paywall hiện |
| `{app}_paywall_plan_click` | User chọn một gói |
| `{app}_paywall_buy_click` | User bấm mua |
| `{app}_paywall_close` | User đóng paywall |
| `{app}_paywall_restore_click` | User bấm khôi phục |

- Bắt buộc param `source` = mã màn gốc đã mở paywall (ví dụ `home`, `settings`, `splash`).
- `source` không được rỗng và không được là `unknown`.
- Không đặt tên gói vào tên event. Tên gói đi vào param `plan`.

## 5. Kết quả mua

Mã màn là `iap`. Event:

| Event | Khi nào |
|---|---|
| `{app}_iap_trial_start` | Bắt đầu dùng thử |
| `{app}_iap_intro_purchase` | Mua với giá giới thiệu |
| `{app}_iap_paid_purchase` | Mua trả tiền đầy đủ |
| `{app}_iap_purchase_success` | Giao dịch thành công (mọi loại) |
| `{app}_iap_purchase_fail` | Giao dịch lỗi |
| `{app}_iap_purchase_cancel` | User huỷ ở hộp thoại mua |

Param kèm theo:

- `plan`: mã gói.
- `source`: mã màn gốc, lấy từ paywall.
- `screen`: mã màn nơi user mua (bắt buộc cho mọi event mua, kể cả `{app}_{screen}_purchase` ở màn không phải `iap`).
- `value`: số tiền thực.
- `currency`: mã tiền tệ ISO, ví dụ `USD`.

`purchase_fail` thêm `error_code`.

## 6. Ad full-screen (AOA, inter)

Màn nằm trong tên event:

```
{app}_{screen}_{aoa|inter}_{show|close|show_fail}
```

- Pod tự bắn. App không gọi log cho các event này, và không log event ad nào khác ([mục 7](#7-vòng-đời-ad-full-screen)).
- Màn lấy từ `ScreenTracker.current` lúc ad được show.
- "show" là thời điểm SDK gọi `adWillPresentFullScreenContent`. Không phải lúc gọi `show*` hay lúc ad load xong.
- `close` là lúc ad đóng. `show_fail` là lúc SDK báo present lỗi.
- Ví dụ: `ios099_splash_aoa_show`, `ios099_create_inter_close`.

Param gửi kèm tự động:

| Param | Áp dụng | Giá trị |
|---|---|---|
| `to_screen` | inter | Màn đích, từ `showInterstitialAd(..., toScreen:)`. Có thể bỏ |
| `placement` | AOA | `splash` hoặc `resume`, từ `showAppOpenAd(..., placement:)` |

App chỉ cần giữ màn hiện tại đúng. Xem [API tracking trong pod](#api-tracking-trong-pod).

**Splash:** gọi `ScreenTracker.enter("splash")` trước khi SHOW AOA (màn được chốt lúc show, không phải lúc load). Nếu không, event AOA có màn `unknown`.

## 7. Vòng đời ad full-screen

Pod tự bắn. **App không log event ad nào**: không gọi `Analytics.logEvent`, `FirebaseLogger` hay helper riêng cho ad. Lint báo lỗi mọi literal `{app}_ad_*` trong code app.

```
{app}_ad_{aoa|inter|reward|reward_inter}_{request|load|load_fail}
{app}_ad_{reward|reward_inter}_{show_fail|close}
```

Tổng cộng 16 tên. Màn đi vào param `screen`, không vào tên.

| State | Lúc bắn | `screen` | Param thêm |
|---|---|---|---|
| `request` | Pod gọi `*.load` của SDK. Không bắn khi ad đã có sẵn, đang load, hoặc chưa có consent | Màn lúc bắt đầu load | `ad_unit_id` |
| `load` | SDK trả ad | Màn lúc bắt đầu load (như `request`) | `ad_unit_id`, `duration_ms` |
| `load_fail` | SDK báo lỗi load | Màn lúc bắt đầu load (như `request`) | `ad_unit_id`, `error_code` |
| `show_fail` | SDK báo present lỗi (reward, reward_inter) | Màn lúc show | `ad_unit_id`, `placement`, `error_code` |
| `close` | Ad đóng (reward, reward_inter) | Màn lúc show | `ad_unit_id`, `placement` |

- Ad load sẵn (splash, màn trước) mang `screen` của màn lúc bắt đầu load, kể cả khi load xong ở màn khác. Màn lúc hiện ad của AOA và inter nằm trong tên event ở [mục 6](#6-ad-full-screen-aoa-inter).
- `placement` của reward lấy từ `showRewardedAd(..., placement:)` / `showRewardedInterstitialAd(..., placement:)`, ví dụ `chat_unlock`.
- Ví dụ: `ios099_ad_reward_load` kèm `screen=create`, `ad_unit_id=…`, `duration_ms=820`.

**Không log, vì AdMob đã tự log** (Firebase thu tự động khi app có Google Mobile Ads SDK, [nguồn](https://support.google.com/analytics/answer/9234069)):

| Event của AdMob | Thay cho | Xem ở đâu |
|---|---|---|
| `ad_click` | Click mọi format | Báo cáo GA4. Không export BigQuery |
| `ad_impression` | Show/impression của reward, reward_inter, native, banner | Báo cáo GA4, không có màn. Không export BigQuery. Doanh thu theo impression: `ad_impression_ios` của pod |
| `ad_reward` | User nhận thưởng | Báo cáo GA4 và BigQuery, có `ad_unit_code` |
| `ad_query` | — | Không có trong báo cáo hay BigQuery, nên pod vẫn bắn `request` để tính fill rate |

**Native và banner không có event nào.** Số liệu của chúng lấy từ `ad_impression`, `ad_click` và `ad_impression_ios`.

**Vì sao không đặt màn vào tên:** Firebase giữ tối đa 500 tên event mỗi app. Bảng tính cho một app 40 màn:

| Cách đặt tên | Số tên event |
|---|---|
| AOA + inter show/close/show_fail, màn trong tên: 2 × 3 × 40 | 240 |
| Vòng đời ad, màn trong tên: 16 × 40 | 640 |
| Vòng đời ad dùng tên chung + param `screen` | 16 |

Chỉ AOA và inter show/close/show_fail (doanh thu cao, cần soi theo màn) đặt màn vào tên.

## 8. Param chuẩn và custom dimension

Param chuẩn:

| Param | Ý nghĩa |
|---|---|
| `source` | Mã màn hoặc điểm vào dẫn tới event này |
| `screen` | Mã màn chứa ad (cho ad dùng tên chung), hoặc mã màn nơi user mua (event mua) |
| `to_screen` | Mã màn đích (inter) |
| `feature` | Mã tính năng đang dùng |
| `plan` | Mã gói IAP |
| `placement` | Vị trí ad, ví dụ `splash`, `resume`, `chat_unlock`. Không phải ad unit ID |
| `ad_unit_id` | Ad unit ID của event vòng đời ad (pod gửi) |
| `duration_ms` | Thời gian load ad, chỉ ở `{app}_ad_*_load` |
| `ab_branch` | Nhánh A/B của user |
| `error_code` | Mã lỗi dạng số hoặc chuỗi ngắn |

Quy tắc:

- BigQuery export có đủ mọi param của mọi event mà không cần đăng ký gì.
- Chỉ đăng ký custom dimension trong GA4 cho **các param chuẩn ở bảng trên**, để xem trực tiếp trên giao diện GA4.
- Param riêng của app chỉ cần có trong BigQuery. Không đăng ký.
- Mỗi event tối đa 25 param. Giá trị chuỗi tối đa 100 ký tự.
- Tên param cũng theo `[a-z0-9_]`.
- **Dữ liệu cá nhân:** giá trị param chỉ lấy từ mã cố định hoặc enum. Không đưa vào text user gõ, tên, email, ID định danh user hay giao dịch, thông báo lỗi tự do (chỉ `error_code`). Lint không kiểm tra param; người review kiểm.

## 9. User property bắt buộc

| Property | Giá trị |
|---|---|
| `is_premium` | `true` hoặc `false` |
| `ab_branch` | Nhánh A/B hiện tại |
| `first_open_version` | Version app lúc mở lần đầu. Pod tự set một lần, và chỉ đánh dấu đã set khi Firebase đã configure |

Với user cài app trước khi app áp dụng chuẩn này, `first_open_version` là version đầu tiên chạy đoạn code này, không phải version lúc cài. Muốn thời điểm cài thật, dùng `first_open_time` tự động của Firebase.

Gọi `FirebaseLogger.shared.setStandardUserProperties(isPremium:abBranch:)` khi trạng thái premium hoặc nhánh A/B thay đổi, và lúc khởi động.

## 10. Tracking plan của mỗi app

- Mỗi app có một tracking plan.
- Đặt ở `docs/event-tracking.md`. App mới dùng `docs/tracking-plan.md`.
- Bảng gồm các cột: màn → mã → event → param.
- Tracking plan phải khớp code. Thêm màn hoặc event thì sửa plan trong cùng PR.

Mẫu:

| Màn | Mã | Event | Param |
|---|---|---|---|
| Trang chủ | `home` | `ios099_home_view`, `ios099_home_create_click` | — |
| Paywall | `paywall` | `ios099_paywall_view`, `ios099_paywall_buy_click` | `source`, `plan` |

## 11. Checklist release

Làm trước mỗi bản release:

- [ ] Lint tracking đã có trong build phase của app và sạch (không lỗi): xem [Tracking lint](#tracking-lint). Chạy tay: `Pods/MobileAds/scripts/tracking-audit.sh <repo-path> <app-code>`; báo mã thoát và dòng `SUMMARY`, không báo "đã kiểm".
- [ ] Firebase chỉ gửi từ bản App Store: app gọi `configureFirebase()` và đặt `FIREBASE_ANALYTICS_COLLECTION_ENABLED = NO` trong Info.plist; không có `setAnalyticsCollectionEnabled(true)` hay `FirebaseApp.configure()` trong code app (lint báo lỗi).
- [ ] Chạy funnel chính trên simulator, đọc log `🔥`. Thấy đủ chuỗi event từ splash tới mua.
- [ ] Không còn `source=unknown` ở event paywall và IAP.
- [ ] Không còn màn `unknown` trong tên event AOA, inter.
- [ ] Tracking plan ([mục 10](#10-tracking-plan-của-mỗi-app)) khớp code.
- [ ] Custom dimension của các param chuẩn đã đăng ký trong GA4.

## 12. Migrate app cũ

Mọi app, kể cả app đã release, chuyển sang chuẩn này; không có ngoại lệ. Đổi tên event làm gãy liên tục dữ liệu (`app002_*` và `ios002_*` là hai tên khác nhau), nên mỗi app chạy đúng quy trình dưới đây. Thứ tự migrate giữa các app và ai báo Monet do từng app quyết.

**Chuẩn bị (không đổi code):**

1. Kiểm kê tên event cũ và mọi param (gán loại dữ liệu cá nhân cho từng param, theo [mục 8](#8-param-chuẩn-và-custom-dimension)).
2. Lập bảng cũ → mới, gồm đổi tên param (ví dụ `placement` → `source` ở paywall). Nạp bảng thành view ánh xạ trong BigQuery để dashboard nối tên cũ và mới qua giai đoạn nhiều phiên bản cùng chạy.
3. Cổng trần 500 trước release: `COUNT(DISTINCT event_name)` toàn thời gian trong BigQuery cộng số tên mới, cộng ước lượng pod-composed của lint. Chưa xác nhận được tên cũ có tiếp tục tính trên mỗi cài đặt sau khi nâng cấp hay không (tài liệu Firebase không nói); coi như có tính.
4. Hỏi team Monet về dashboard/conversion dựa trên tên cũ, báo trước ngày release để họ đổi.

**Trong app, một nhánh release, theo thứ tự:**

1. Thêm Run Script build phase của lint.
2. Sửa mọi lỗi lint (đổi tên, Firebase gate). Dòng không phải tên event (khoá Remote Config, ID quảng cáo, cache key) đánh dấu `// tracking-lint:disable:next <lý do>`. Xoá mọi code app tự log event ad (kể cả ad click, native, banner): pod bắn phần cần thiết, AdMob log phần còn lại ([mục 7](#7-vòng-đời-ad-full-screen)). Load và show ad qua `AdMobHelper` để pod thấy.
3. Đặt `AnalyticsConfig.appCode` cuối cùng.

**Sau release:**

- Không log song song tên cũ và tên mới.
- So sánh số liệu trước/sau bằng `app_version` trong BigQuery.
- Không có đường rollback cho user đã cập nhật: bản revert vẫn giữ tên mới.
- `dismiss` đổi thành `close` cùng đợt đổi tên.

Bản đồ đổi tên mẫu của ios045: `plans/reports/ios045-event-rename-map-261221-1125.md`.

## API tracking trong pod

App đặt mã app một lần lúc khởi động:

```swift
AnalyticsConfig.appCode = "ios099"
```

Chưa đặt thì event chuẩn không được gửi. Lời gọi của app (`enter`, `track`) báo `assert` trong DEBUG. Event do pod tự bắn (ad AOA/inter) bỏ qua im lặng, nên app nâng pod mà chưa áp dụng chuẩn không bị crash.

Theo dõi màn:

| API | Việc làm |
|---|---|
| `ScreenTracker.enter(_ screen: String)` | Đẩy màn vào stack, log `{app}_{screen}_view` |
| `ScreenTracker.enter(_ screen: String, params:)` | Như `enter(_:)`, kèm params cho event `_view` |
| `ScreenTracker.leave(_ screen: String)` | Gỡ màn khỏi stack |
| `ScreenTracker.current` | Màn trên cùng stack. `"unknown"` khi stack rỗng |
| `ScreenTracker.track(_ action: String, params:)` | Log `{app}_{current}_{action}` |
| `ScreenTracker.track(screen:action:params:)` | Log `{app}_{screen}_{action}` |

Cách gọi:

- UIKit: `ScreenTracker.enter` trong `viewDidAppear`, `ScreenTracker.leave` trong `viewDidDisappear`.
- SwiftUI: modifier `.trackedScreen("home")` và `TrackedButton` (xem [SwiftUI và hybrid](#swiftui-và-hybrid)).
- Splash gọi `ScreenTracker.enter("splash")` trước khi show AOA.
- `enter`, `leave`, `track` chỉ gọi trên main thread (DEBUG kiểm bằng `dispatchPrecondition`).

Hai màn xếp chồng trực tiếp lên nhau không được dùng chung mã màn. Pod không push trùng khi màn đó đang ở đỉnh stack (để chịu được vuốt back bị huỷ, vốn gọi `viewDidAppear` lại mà không có `viewDidDisappear`), nên nếu hai màn chung mã thì `leave` của màn trên làm stack rỗng.

Ad full-screen làm các màn bên dưới disappear rồi appear lại. Trong SwiftUI không chỉ màn trên cùng: tab nằm dưới một popup overlay cũng nhận cặp `onDisappear`/`onAppear` (đo trên ios019: rewarded mở từ popup `unlock_popup` đè lên `home`). Pod giữ mọi màn đang có trong stack lúc ad bắt đầu suốt thời gian ad hiện và bỏ qua lần `enter` của chúng khi ad đóng, nên không có `_view` thứ hai và `current` không thành `unknown`. Màn bị `leave` trong lúc ad hiện chỉ bị gỡ khi có `enter` của màn khác (hoặc ad mới bắt đầu), nên stack không giữ màn đã đóng. `leave` của màn không có trong stack không làm gì (SwiftUI có thể gọi lặp, ví dụ `.task` chạy lại khi view hiện lại sau ad).

Mọi màn user có thể tới đều phải được track. Màn không track được push lên trong lúc ad che một màn đã track có thể làm `_view` kế tiếp của màn đã track đó bị bỏ qua.

Stack giúp khi sheet `pageSheet` đóng: màn bên dưới không nhận `viewDidAppear`, nhưng sau `leave` của sheet thì `current` quay về màn đó.

Param ad:

- `showInterstitialAd(..., toScreen: String? = nil)` → param `to_screen`.
- `showAppOpenAd(..., placement: String? = nil)` (`splash` hoặc `resume`) → param `placement`.
- `showRewardedAd(..., placement: String? = nil)`, `showRewardedInterstitialAd(..., placement: String? = nil)` → param `placement` của `show_fail`/`close`.
- `load*` của pod tự bắn `request`/`load`/`load_fail` ([mục 7](#7-vòng-đời-ad-full-screen)). App chỉ cần load và show ad qua `AdMobHelper`.

User property: `FirebaseLogger.shared.setStandardUserProperties(isPremium:abBranch:)`.

**Firebase send gate:** app gọi `FirebaseLogger.configureFirebase()` (chỉ gửi khi cài từ App Store) và đặt `FIREBASE_ANALYTICS_COLLECTION_ENABLED = NO` trong Info.plist. Không gọi `setAnalyticsCollectionEnabled(true)` hay `FirebaseApp.configure()` trong code app. Khoảng hở đã biết: `BuildEnvironment.isAppStore` (`!isDebug && !isTestFlight`) dựa vào tên file receipt. Đã đo: bản Release chạy trên simulator có receipt `.../StoreKit/receipt` (không phải `sandboxReceipt`) nên `isAppStore` = true và vẫn gửi analytics thật. Bản Release cài từ Xcode lên máy thật hoặc ad hoc chưa đo (code pod giả định máy thật cho `sandboxReceipt`). Sửa việc này là quyết định riêng.

**Validator runtime** chỉ kiểm tên do pod ghép (`ScreenTracker.enter/track`, `TrackedButton`, event ad của pod). Lỗi: DEBUG `assertionFailure`; Release log tên đã cắt còn 40 ký tự. Quy tắc: tên `[a-z0-9_]`, ≤ 40, mã màn ≤ 14, action thuộc [danh sách](#2-danh-sách-action-cố-định), không chứa `_click_`/`_tap_`/`_open_`, `show` và `request/load/load_fail` đúng chỗ, `{app}_ad_*` chỉ là một trong 16 tên ([mục 6](#6-ad-full-screen-aoa-inter), [7](#7-vòng-đời-ad-full-screen)). `purchase` hợp lệ trên mọi màn. Gọi `ScreenTracker.track(...)` từ app khi stack rỗng (màn `unknown`) cũng assert trong DEBUG. Tên mà app tự ghép và gọi thẳng `Analytics.logEvent` không qua validator: lint build-phase lo phần đó.

## SwiftUI và hybrid

- **Nút:** dùng `TrackedButton("create") { … } label: { … }`. Nó log `{app}_{màn hiện tại}_create_click` rồi chạy action; chỉ bắn khi user thực sự bấm và tôn trọng `.disabled`. Không có modifier `.trackClick` (SwiftUI không cho modifier chen vào action của `Button`).
- **Màn:** `.trackedScreen("home")` đặt ở gốc nội dung của: đích `NavigationStack` (`navigationDestination`), gốc mỗi tab, nội dung `sheet`/`fullScreenCover`. Không đặt ở container (TabView, NavigationStack) vì sẽ chiếm stack cả khi màn con hiện.
- Màn mount phía sau một modal (ví dụ tab ẩn dưới paywall lúc mở app) không mang `.trackedScreen` cho tới khi nó thực sự hiện, nếu không `_view` bắn sai và `ScreenTracker.current` sai.
- Màn `UIHostingController` dùng đúng một cơ chế: hoặc `ScreenTracker.enter/leave` trong view controller, hoặc `.trackedScreen` trong SwiftUI root, không cả hai (sẽ ra `_view` kép).
- Kết quả đo hành vi stack trong simulator (thứ tự `onAppear`/`onDisappear` với TabView, push/pop, đóng sheet, view sau modal, ad full-screen trên màn hosting): xem [kết quả đo](#kết-quả-đo-stack-swiftui).

### Kết quả đo stack SwiftUI

Đo ngày 2026-12-21 trên simulator iOS 27.0 (iPhone 17e), app thử gắn đúng `ScreenTracker`, `TrackedScreenModifier` và `AnalyticsNameValidator` của pod. Mỗi bước chờ 1 giây rồi đọc `ScreenTracker.current` và các event đã log.

| # | Tình huống | Event đã log | `current` sau bước | Kết quả |
|---|---|---|---|---|
| 1 | `TabView`, mỗi tab một `.trackedScreen` | chọn tab B: `tab_b_view`; chọn lại tab A: `home_view` | `tab_b`, rồi `home` | Đạt: mỗi lần chuyển tab một `_view`, không trùng |
| 2 | `NavigationStack`: push rồi pop | push: `detail_view`; pop: `home_view` | `detail`, rồi `home` | Đạt: màn gốc log `_view` lại khi quay về (đúng ví dụ ios099) |
| 3 | `.sheet` rồi đóng | present: `sheet_view`; đóng: không có event | `sheet`, rồi `home` | Đạt: màn bên dưới không nhận `onAppear` lại nhưng `leave` của sheet đưa `current` về `home` |
| 4 | Tab nằm sau `.fullScreenCover` paywall lúc mở app | không guard: `home_view` rồi `paywall_view`; đóng cover: không có event | `paywall`, rồi `home` | **Không đạt nếu không guard**: màn bị che vẫn log `_view`. Có guard (xem dưới): chỉ `paywall_view`; đóng cover: `home_view` một lần, `current` = `home` |
| 5 | Ad full-screen present từ `UIViewController` lên root `UIHostingController` (`beginFullScreenAd`/`endFullScreenAd`) | không có `_view` nào thêm | `home` trong và sau khi ad hiện | Đạt: không `_view` thứ hai, `current` không thành `unknown` |

**Quy tắc đặt chỗ rút ra từ ca 4:** màn nằm sau modal lúc mở app chỉ gắn `.trackedScreen` khi nó thực sự hiện, ví dụ `if !showPaywall { content.trackedScreen("home") } else { content }`. Đã đo: với guard này không có `_view` của màn bị che, và `home_view` bắn đúng một lần khi cover đóng.

Giới hạn của phép đo: một phiên bản iOS (27.0), dùng `fullScreenCover`/UIKit `present` giả lập ad, chưa chạy với SDK AdMob thật.

## Tracking lint

`scripts/tracking-audit.sh` kiểm tên event literal của mọi app, dù app log qua API nào (`FirebaseLogger`, `Analytics.logEvent` trực tiếp, enum riêng). Nó chạy hai cách với cùng một bộ luật.

Build phase của app (Run Script, đặt trước Compile Sources):

```sh
"${PODS_ROOT}/MobileAds/scripts/tracking-audit.sh" "${SRCROOT}" iosNNN
```

Chạy tay (checklist release): `Pods/MobileAds/scripts/tracking-audit.sh [-v] <repo-path> <app-code>`.

Đầu ra mỗi lỗi là `<file tuyệt đối>:<dòng>: error: <tên> — <lý do>` (Xcode hiện ngay tại dòng; `warning:` cùng dạng), rồi `SUMMARY events=<n> errors=<n> warnings=<n> skipped_files=<n> disabled_lines=<n> estimate=<n>`. Mã thoát: 0 sạch, 1 có lỗi (fail build), 2 gọi sai. Cảnh báo không làm fail. `-v` liệt kê file bỏ qua và dòng bị tắt.

Lint báo lỗi: prefix khác mã app; ký tự ngoài `[a-z0-9_]`; dài > 40; action ngoài danh sách; hậu tố `_tap/_open/_impression/_dismiss`; chứa `_click_`/`_tap_`/`_open_`; mọi literal `{app}_ad_*` trong code Swift của app (pod bắn); trong tracking plan, tên `{app}_ad_*` ngoài 16 tên của pod; `request/load/load_fail` ngoài `_ad_`; literal `_aoa_`/`_inter_` có action khác `show|close|show_fail`; `show`/`show_fail` ngoài ad; mã màn > 14 (cột "Mã" của tracking plan và literal `enter("…")`, `.trackedScreen("…")`, `track(screen: "…")`); `source` truyền `"unknown"`; `setAnalyticsCollectionEnabled(true)` hoặc `FirebaseApp.configure()` trong code app; dòng `disable` thiếu lý do hoặc nằm trên dòng có lời gọi log.

Cảnh báo: tên ghép lúc chạy (`\(`) không kiểm được; literal `TrackedButton("…")` có thể vượt 40 ký tự khi mã màn dài 14; `estimate` (số tên literal duy nhất + số mã màn × 7: một `_view` và sáu tên AOA/inter của pod + 16 tên vòng đời ad của pod) vượt 400, tức 80% trần 500.

Bỏ qua: comment, thư mục `Pods`, `build`, `DerivedData`, `.build`, thư mục tên `*Tests`, file tên `*AdUnit*` và `*ProductID*`. Dòng không phải tên event (khoá Remote Config, cache key…) đánh dấu `// tracking-lint:disable:next <lý do>` ở dòng trước, hoặc `// tracking-lint:disable:this <lý do>` cùng dòng. Chưa phủ: tên app ghép lúc chạy, mã màn lấy từ dữ liệu (luật ở [mục 3](#3-event-bắt-buộc-cho-mỗi-màn)), param.

## Ví dụ ios099

App giả định `ios099` có 5 màn: `splash`, `onb1`, `home`, `create`, `paywall`.

Chuỗi event của một user từ mở app tới mua:

| # | Event | Param | Ghi chú |
|---|---|---|---|
| 1 | `ios099_splash_view` | | App gọi `ScreenTracker.enter("splash")` |
| 2 | `ios099_splash_aoa_show` | `placement=splash` | Pod tự bắn |
| 3 | `ios099_splash_aoa_close` | `placement=splash` | Pod tự bắn |
| 4 | `ios099_onb1_view` | | |
| 5 | `ios099_onb1_next` | | Sang bước kế |
| 6 | `ios099_home_view` | | |
| 7 | `ios099_ad_inter_load` | `screen=home`, `ad_unit_id=…`, `duration_ms=640` | Pod load sẵn inter. Pod tự bắn |
| 8 | `ios099_home_create_click` | | Nút dẫn sang `create` |
| 9 | `ios099_create_view` | | |
| 10 | `ios099_create_start` | `feature=filter` | Bắt đầu tác vụ |
| 11 | `ios099_create_success` | `feature=filter` | Tác vụ xong |
| 12 | `ios099_create_inter_show` | `to_screen=home` | Inter khi thoát. Pod tự bắn |
| 13 | `ios099_create_inter_close` | `to_screen=home` | Pod tự bắn |
| 14 | `ios099_create_back` | | Đường thoát |
| 15 | `ios099_home_view` | | Quay lại, `view` bắn lại |
| 16 | `ios099_paywall_view` | `source=home` | |
| 17 | `ios099_paywall_plan_click` | `plan=yearly`, `source=home` | |
| 18 | `ios099_paywall_buy_click` | `plan=yearly`, `source=home` | |
| 19 | `ios099_iap_trial_start` | `plan=yearly`, `source=home`, `value=0`, `currency=USD` | |
| 20 | `ios099_iap_purchase_success` | `plan=yearly`, `source=home`, `value=0`, `currency=USD` | |
| 21 | `ios099_paywall_close` | `source=home` | |

Các event dài nhất trong ví dụ: `ios099_iap_purchase_success` (27 ký tự), `ios099_create_inter_close` (25 ký tự). Đều ≤ 40.
