---
phase: 3
title: "Spec"
status: completed
---

# Phase 3 — Spec

## Files

- Sửa: `docs/tracking-standard.md`. Đây là nguồn rule duy nhất, nằm trong MobileAds để mọi dev dùng pod đều thấy. Không sửa AIKit.

## Steps

1. §2 bảng action: dòng "Ad khác" → `request`, `load`, `load_fail` chỉ trong `{app}_ad_*`, do pod bắn; bỏ `reward` khỏi danh sách action (pod không bắn nữa). Kiểm lại validator/lint `allowedActions` cho khớp (bỏ `reward` ở phase 2 nếu bỏ ở đây).
2. §6: giữ; thêm câu app không log event ad nào.
3. §7 viết lại "Vòng đời ad full-screen (pod bắn)": hai pattern, thời điểm từng state (request = gọi `*.load` của SDK; load/load_fail = kết quả; show_fail = `didFailToPresent`; close = `adDidDismissFullScreenContent`), `screen` lúc load vs lúc show, bảng "AdMob tự log" (`ad_click`, `ad_impression`, `ad_reward`, `ad_query` + nơi xem được) giải thích vì sao bỏ, câu "native và banner không có event". Sửa bảng tính 500 tên: pod ad = 4×3 + 2×2 = 16.
4. §8 param: thêm `ad_unit_id`, `duration_ms`; ghi `placement` = vị trí ad (`splash`, `resume`, `chat_unlock`…), không phải ad unit ID.
5. Mục API tracking trong pod (~line 290–313): thêm `showRewardedAd(..., placement:)`, `showRewardedInterstitialAd(..., placement:)`; ghi validator kiểm cả tên `_ad_*` pod ghép.
6. Mục Tracking lint (~line 353): thêm lỗi "literal `{app}_ad_*` trong code app".
7. Bảng ví dụ (~line 368): đổi `ios099_ad_native_show` thành `ios099_ad_reward_load` kèm `screen`, `ad_unit_id`, `duration_ms`.

## Validation

- `rg -n "native|banner|_click|error_message" docs/tracking-standard.md` không còn chỗ nào mâu thuẫn với bộ event mới.
- Đọc lại link nội bộ `[mục 6]`, `[mục 7]` còn đúng anchor.
