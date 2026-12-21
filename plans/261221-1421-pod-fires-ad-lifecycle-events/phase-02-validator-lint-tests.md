---
phase: 2
title: "Validator, lint, test"
status: completed
---

# Phase 2 — Validator, lint, test

## Files

- Sửa: `MobileAds/FirebaseLogger/AnalyticsNameValidator.swift`, `scripts/tracking-audit.sh`, `scripts/test-tracking-audit.sh`, `scripts/analytics-name-validator-tests/main.swift`, `scripts/tracking-audit-fixture/{clean,dirty}/App/*.swift`.

## Rules

Validator (tên pod ghép, screen == `ad`) chỉ chấp nhận:
- `{aoa|inter|reward|reward_inter}_{request|load|load_fail}`
- `{reward|reward_inter}_{show_fail|close}`

Mọi action khác dưới screen `ad` là lỗi, với lý do rõ: click ("AdMob logs ad_click"), `_reward` ("AdMob logs ad_reward"), `native_`/`banner_` ("native and banner are not tracked"), show của reward ("AdMob logs ad_impression"), aoa/inter khác request/load/load_fail ("pod fires {screen}_{aoa|inter}_*").

Lint (literal trong code app):
- Mọi literal `{app}_ad_*` là lỗi: "ad lifecycle events are fired by the MobileAds pod". Luật này thay cho nhánh bỏ qua `_ad_` ở dòng 78 và đi trước các luật action.
- Literal `_aoa_`/`_inter_` ngoài `_ad_`: giữ luật hiện tại (chỉ show/close/show_fail).
- Bỏ `reward` khỏi `allowedActions` của validator và danh sách action của lint (dòng 50), cùng `adOnlyActions`, cho khớp spec §2 (phase 3).
- Ước lượng tên event: `estimate = events + screens * 7 + 16` (16 tên `_ad_*` của pod), cập nhật comment dòng 12 và dòng `SUMMARY` mong đợi trong test (chờ user xác nhận, xem plan.md).

## Steps

1. Sửa validator, thêm ca test dương (16 tên hợp lệ) và âm (`ad_native_show`, `ad_banner_load`, `ad_reward_click`, `ad_reward_reward`, `ad_reward_show`, `ad_aoa_show`, `ad_inter_close`) vào `main.swift`.
2. Sửa lint; chuyển `ios099_ad_native_load_fail`, `ios099_ad_aoa_request` khỏi fixture `clean` sang `dirty`, thêm literal `ios099_ad_aoa_click`, `ios099_ad_reward_reward`; cập nhật số `events`/`estimate` trong `SUMMARY` của `clean` và thêm `e '…' '…'` cho từng dòng mới.

## Validation

```bash
cd /Users/shjn/work_space/BKPlus/MobileAds && bash scripts/test-tracking-audit.sh && bash scripts/test-analytics-name-validator.sh
```
Báo mã thoát và dòng tổng kết của từng script.

## Risk

- Đổi `SUMMARY` của fixture: test so khớp chính xác, phải tính lại tay.
