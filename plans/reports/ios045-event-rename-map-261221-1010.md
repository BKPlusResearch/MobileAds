> **Superseded** by `ios045-event-rename-map-261221-1125.md` (new action list and lifecycle names).

# ios045 — old → new event name map (draft for approval)

Generated from `MonetizationEvent` in `ios045/Glassmo/Integrations/AnalyticsTracker.swift` by rule, then checked against the validator rules (charset, ≤40, allowed action, `show` only in ads). 237 cases: 54 unchanged (`_view`), 179 renamed, 4 removed, 26 flagged GAP. No generated name breaks a rule; the only collision is the three paywall plan clicks, merged on purpose.

Rules applied: `X_click_T` → `X_T_click`; `click_back|close|next|skip` → `X_back|close|next|skip`; paywall/IAP per spec §4–5; in-app ad events per spec §7 (`screen` param); verbs outside the action list (swipe, toggle, change, pick, clear, hold, delete, remove) → `{target}_click`, marked GAP.

Needs more than a rename (code changes, not just names):
- `_view` stays the same name but must go through `ScreenTracker.enter` (otherwise `_view` is logged twice or the pod cannot tell the current screen).
- Paywall: `placement` param → `source`; add `plan`. IAP success must also emit `iap_trial_start` / `iap_intro_purchase` / `iap_paid_purchase` (spec §5) with `value`, `currency`.
- Remove the app's own `ads_aoa_show` / `ads_inter_show` (pod fires them per screen).
- Coin pack events `shop_purchase_*` stay as is (valid names; spec §5 covers subscriptions only).

Summary: total=237 unchanged=54 renamed=179 removed=4 gaps=26 invalid=0
Summary: collisions: {'paywall_plan_click': ['ios045_paywall_click_weekly', 'ios045_paywall_click_monthly', 'ios045_paywall_click_yearly']}

| Old | New | Note |
|---|---|---|
| `ios045_app_open` | `ios045_app_start` | LIFECYCLE gap |
| `ios045_app_resume` | `ios045_app_resume_start` | LIFECYCLE gap |
| `ios045_onb1_click_continue` | `ios045_onb1_continue_click` |  |
| `ios045_onb1_click_skip` | `ios045_onb1_skip` |  |
| `ios045_onb2_click_continue` | `ios045_onb2_continue_click` |  |
| `ios045_onb2_click_skip` | `ios045_onb2_skip` |  |
| `ios045_onb3_click_get_started` | `ios045_onb3_get_started_click` |  |
| `ios045_onb3_click_skip` | `ios045_onb3_skip` |  |
| `ios045_paywall_click_weekly` | `ios045_paywall_plan_click` | param plan=weekly (merged) |
| `ios045_paywall_click_monthly` | `ios045_paywall_plan_click` | param plan=monthly (merged) |
| `ios045_paywall_click_yearly` | `ios045_paywall_plan_click` | param plan=yearly (merged) |
| `ios045_paywall_click_continue` | `ios045_paywall_buy_click` |  |
| `ios045_paywall_purchase_success` | `ios045_iap_purchase_success` | spec 5; also needs trial_start/intro/paid |
| `ios045_paywall_purchase_fail` | `ios045_iap_purchase_fail` | spec 5; add error_code |
| `ios045_paywall_purchase_cancel` | `ios045_iap_purchase_cancel` | spec 5 |
| `ios045_paywall_click_close` | `ios045_paywall_close` |  |
| `ios045_paywall_click_restore` | `ios045_paywall_restore_click` |  |
| `ios045_paywall_click_terms` | `ios045_paywall_terms_click` |  |
| `ios045_paywall_click_privacy` | `ios045_paywall_privacy_click` |  |
| `ios045_notif_permission_allow` | `ios045_notif_permission_success` | GAP allow->success |
| `ios045_notif_permission_deny` | `ios045_notif_permission_cancel` | GAP deny->cancel |
| `ios045_checkin_click_claim` | `ios045_checkin_claim_click` |  |
| `ios045_checkin_click_x2` | `ios045_checkin_x2_click` |  |
| `ios045_checkin_click_close` | `ios045_checkin_close` |  |
| `ios045_checkin_streak_reset` | `ios045_checkin_streak_fail` | GAP system event |
| `ios045_earn_click_checkin` | `ios045_earn_checkin_click` |  |
| `ios045_earn_click_watch_ad` | `ios045_earn_watch_ad_click` |  |
| `ios045_earn_click_share` | `ios045_earn_share_click` |  |
| `ios045_earn_click_open_shop` | `ios045_earn_open_shop_click` |  |
| `ios045_earn_click_upgrade_pro` | `ios045_earn_upgrade_pro_click` |  |
| `ios045_earn_click_back` | `ios045_earn_back` |  |
| `ios045_shop_click_small` | `ios045_shop_small_click` |  |
| `ios045_shop_click_medium` | `ios045_shop_medium_click` |  |
| `ios045_shop_click_large` | `ios045_shop_large_click` |  |
| `ios045_shop_click_premium` | `ios045_shop_premium_click` |  |
| `ios045_shop_click_back` | `ios045_shop_back` |  |
| `ios045_unlock_click_unlock` | `ios045_unlock_unlock_click` |  |
| `ios045_unlock_click_premium` | `ios045_unlock_premium_click` |  |
| `ios045_unlock_click_watch_ad` | `ios045_unlock_watch_ad_click` |  |
| `ios045_unlock_click_coin_packs` | `ios045_unlock_coin_packs_click` |  |
| `ios045_unlock_click_close` | `ios045_unlock_close` |  |
| `ios045_header_click_coin` | `ios045_header_coin_click` |  |
| `ios045_header_click_premium` | `ios045_header_premium_click` |  |
| `ios045_header_click_library` | `ios045_header_library_click` |  |
| `ios045_navbar_click_themes` | `ios045_navbar_themes_click` |  |
| `ios045_navbar_click_icons` | `ios045_navbar_icons_click` |  |
| `ios045_navbar_click_widgets` | `ios045_navbar_widgets_click` |  |
| `ios045_navbar_click_wallpapers` | `ios045_navbar_wallpapers_click` |  |
| `ios045_home_click_category` | `ios045_home_category_click` |  |
| `ios045_home_swipe_card` | `ios045_home_swipe_card_click` | GAP verb->click |
| `ios045_home_click_card` | `ios045_home_card_click` |  |
| `ios045_home_click_locked_theme` | `ios045_home_locked_theme_click` |  |
| `ios045_home_click_preview` | `ios045_home_preview_click` |  |
| `ios045_home_click_see_all` | `ios045_home_see_all_click` |  |
| `ios045_seeall_click_theme` | `ios045_seeall_theme_click` |  |
| `ios045_seeall_change_sort_order` | `ios045_seeall_change_sort_order_click` | GAP verb->click |
| `ios045_seeall_click_back` | `ios045_seeall_back` |  |
| `ios045_theme_toggle_home_lock` | `ios045_theme_toggle_home_lock_click` | GAP verb->click |
| `ios045_theme_click_get_theme` | `ios045_theme_get_theme_click` |  |
| `ios045_theme_click_whats_inside` | `ios045_theme_whats_inside_click` |  |
| `ios045_theme_click_try_on` | `ios045_theme_try_on_click` |  |
| `ios045_theme_click_back` | `ios045_theme_back` |  |
| `ios045_inside_click_get_theme` | `ios045_inside_get_theme_click` |  |
| `ios045_inside_click_close` | `ios045_inside_close` |  |
| `ios045_tryon_click_get_theme` | `ios045_tryon_get_theme_click` |  |
| `ios045_tryon_click_close` | `ios045_tryon_close` |  |
| `ios045_wpstep_click_save` | `ios045_wpstep_save_click` |  |
| `ios045_wpstep_click_next` | `ios045_wpstep_next` |  |
| `ios045_wpstep_click_back_step` | `ios045_wpstep_back` |  |
| `ios045_wpstep_click_close` | `ios045_wpstep_close` |  |
| `ios045_photos_permission_allow` | `ios045_photos_permission_success` | GAP allow->success |
| `ios045_photos_permission_deny` | `ios045_photos_permission_cancel` | GAP deny->cancel |
| `ios045_profile_click_next` | `ios045_profile_next` |  |
| `ios045_profile_click_back` | `ios045_profile_back` |  |
| `ios045_profile_click_download` | `ios045_profile_download_click` |  |
| `ios045_profile_click_open_settings` | `ios045_profile_open_settings_click` |  |
| `ios045_profile_return_app` | `ios045_profile_return_click` | GAP not a click |
| `ios045_profile_click_close` | `ios045_profile_close` |  |
| `ios045_themedone_click_done` | `ios045_themedone_done_click` |  |
| `ios045_themedone_click_browse_more` | `ios045_themedone_browse_more_click` |  |
| `ios045_themedone_click_bonus_ad` | `ios045_themedone_bonus_ad_click` |  |
| `ios045_icons_click_category` | `ios045_icons_category_click` |  |
| `ios045_icons_click_pack` | `ios045_icons_pack_click` |  |
| `ios045_icons_click_make_yours` | `ios045_icons_make_yours_click` |  |
| `ios045_icons_click_see_all_packs` | `ios045_icons_see_all_packs_click` |  |
| `ios045_pack_click_install` | `ios045_pack_install_click` |  |
| `ios045_pack_click_customize` | `ios045_pack_customize_click` |  |
| `ios045_pack_click_more_icons` | `ios045_pack_more_icons_click` |  |
| `ios045_pack_click_back` | `ios045_pack_back` |  |
| `ios045_install_click_unlock_icon` | `ios045_install_unlock_icon_click` |  |
| `ios045_install_click_app` | `ios045_install_app_click` |  |
| `ios045_install_click_edit_icon` | `ios045_install_edit_icon_click` |  |
| `ios045_install_click_add_app` | `ios045_install_add_app_click` |  |
| `ios045_install_click_install_all` | `ios045_install_install_all_click` |  |
| `ios045_install_click_install` | `ios045_install_install_click` |  |
| `ios045_install_click_back` | `ios045_install_back` |  |
| `ios045_editicon_click_change_app` | `ios045_editicon_change_app_click` |  |
| `ios045_editicon_toggle_source` | `ios045_editicon_toggle_source_click` | GAP verb->click |
| `ios045_editicon_click_icon` | `ios045_editicon_icon_click` |  |
| `ios045_editicon_click_photo` | `ios045_editicon_photo_click` |  |
| `ios045_editicon_click_done` | `ios045_editicon_done_click` |  |
| `ios045_editicon_click_cancel` | `ios045_editicon_cancel_click` |  |
| `ios045_diy_change_option` | `ios045_diy_change_option_click` | GAP verb->click |
| `ios045_diy_click_use_icons` | `ios045_diy_use_icons_click` |  |
| `ios045_diy_click_back` | `ios045_diy_back` |  |
| `ios045_icondone_click_done` | `ios045_icondone_done_click` |  |
| `ios045_icondone_click_hide_old` | `ios045_icondone_hide_old_click` |  |
| `ios045_icondone_click_share` | `ios045_icondone_share_click` |  |
| `ios045_icondone_click_bonus_ad` | `ios045_icondone_bonus_ad_click` |  |
| `ios045_widgets_click_category` | `ios045_widgets_category_click` |  |
| `ios045_widgets_click_widget` | `ios045_widgets_widget_click` |  |
| `ios045_widget_click_size` | `ios045_widget_size_click` |  |
| `ios045_widget_click_unlock` | `ios045_widget_unlock_click` |  |
| `ios045_widget_click_add` | `ios045_widget_add_click` |  |
| `ios045_widget_click_premium` | `ios045_widget_premium_click` |  |
| `ios045_widget_click_back` | `ios045_widget_back` |  |
| `ios045_addwidget_click_next` | `ios045_addwidget_next` |  |
| `ios045_addwidget_click_back` | `ios045_addwidget_back` |  |
| `ios045_addwidget_click_close` | `ios045_addwidget_close` |  |
| `ios045_widgetdone_click_show_how` | `ios045_widgetdone_show_how_click` |  |
| `ios045_widgetdone_click_done` | `ios045_widgetdone_done_click` |  |
| `ios045_widgetdone_click_bonus_ad` | `ios045_widgetdone_bonus_ad_click` |  |
| `ios045_diy_widget_change_size` | `ios045_diy_widget_change_size_click` | GAP verb->click |
| `ios045_diy_widget_pick_photos` | `ios045_diy_widget_pick_photos_click` | GAP verb->click |
| `ios045_diy_widget_clear_photos` | `ios045_diy_widget_clear_photos_click` | GAP verb->click |
| `ios045_diy_widget_change_font` | `ios045_diy_widget_change_font_click` | GAP verb->click |
| `ios045_diy_widget_change_color` | `ios045_diy_widget_change_color_click` | GAP verb->click |
| `ios045_diy_widget_click_save` | `ios045_diy_widget_save_click` |  |
| `ios045_wallpapers_toggle_type` | `ios045_wallpapers_toggle_type_click` | GAP verb->click |
| `ios045_wallpapers_click_category` | `ios045_wallpapers_category_click` |  |
| `ios045_wallpapers_swipe_card` | `ios045_wallpapers_swipe_card_click` | GAP verb->click |
| `ios045_wallpapers_click_card` | `ios045_wallpapers_card_click` |  |
| `ios045_viewer_hold_preview` | `ios045_viewer_hold_preview_click` | GAP verb->click |
| `ios045_viewer_click_unlock` | `ios045_viewer_unlock_click` |  |
| `ios045_viewer_click_save` | `ios045_viewer_save_click` |  |
| `ios045_viewer_click_back` | `ios045_viewer_back` |  |
| `ios045_saved_click_how_to_set` | `ios045_saved_how_to_set_click` |  |
| `ios045_saved_click_done` | `ios045_saved_done_click` |  |
| `ios045_saved_click_bonus_ad` | `ios045_saved_bonus_ad_click` |  |
| `ios045_library_click_tab` | `ios045_library_tab_click` |  |
| `ios045_library_click_my_icons` | `ios045_library_my_icons_click` |  |
| `ios045_library_click_item` | `ios045_library_item_click` |  |
| `ios045_library_click_remove_profile` | `ios045_library_remove_profile_click` |  |
| `ios045_library_click_settings` | `ios045_library_settings_click` |  |
| `ios045_library_click_back` | `ios045_library_back` |  |
| `ios045_library_click_browse` | `ios045_library_browse_click` |  |
| `ios045_library_click_make_widget` | `ios045_library_make_widget_click` |  |
| `ios045_library_click_edit_widgets` | `ios045_library_edit_widgets_click` |  |
| `ios045_library_delete_widget` | `ios045_library_delete_widget_click` | GAP verb->click |
| `ios045_library_remove_history` | `ios045_library_remove_history_click` | GAP verb->click |
| `ios045_favourite_click_tab` | `ios045_favourite_tab_click` |  |
| `ios045_favourite_click_item` | `ios045_favourite_item_click` |  |
| `ios045_favourite_remove_item` | `ios045_favourite_remove_item_click` | GAP verb->click |
| `ios045_favourite_click_browse` | `ios045_favourite_browse_click` |  |
| `ios045_favourite_click_back` | `ios045_favourite_back` |  |
| `ios045_settings_click_upgrade` | `ios045_settings_upgrade_click` |  |
| `ios045_settings_click_language` | `ios045_settings_language_click` |  |
| `ios045_settings_click_help` | `ios045_settings_help_click` |  |
| `ios045_settings_click_restore` | `ios045_settings_restore_click` |  |
| `ios045_settings_click_share` | `ios045_settings_share_click` |  |
| `ios045_settings_click_rate` | `ios045_settings_rate_click` |  |
| `ios045_settings_click_privacy` | `ios045_settings_privacy_click` |  |
| `ios045_settings_click_terms` | `ios045_settings_terms_click` |  |
| `ios045_language_click_select` | `ios045_language_select_click` |  |
| `ios045_language_click_back` | `ios045_language_back` |  |
| `ios045_help_click_article` | `ios045_help_article_click` |  |
| `ios045_help_click_back` | `ios045_help_back` |  |
| `ios045_guide_click_next` | `ios045_guide_next` |  |
| `ios045_guide_click_back` | `ios045_guide_back` |  |
| `ios045_guide_click_done` | `ios045_guide_done_click` |  |
| `ios045_coin_earn` | `ios045_coin_earn_complete` | GAP |
| `ios045_coin_spend` | `ios045_coin_spend_complete` | GAP |
| `ios045_ads_aoa_show` | `(remove)` | pod fires {screen}_aoa_show |
| `ios045_ads_aoa_skip` | `(remove)` | GAP: no skip state in spec 6 |
| `ios045_ads_inter_show` | `(remove)` | pod fires {screen}_inter_show |
| `ios045_ads_inter_skip` | `(remove)` | GAP: no skip state in spec 6 |
| `ios045_ads_rewarded_show` | `ios045_ad_reward_show` | spec 7, param screen |
| `ios045_ads_rewarded_complete` | `ios045_ad_reward_reward` | spec 7, param screen |
| `ios045_ads_rewarded_fail` | `ios045_ad_reward_show_fail` | spec 7, param screen |
| `ios045_ads_native_show` | `ios045_ad_native_show` | spec 7, param screen |
| `ios045_ads_native_click` | `ios045_ad_native_click` | spec 7, param screen |
| `ios045_ads_native_fail` | `ios045_ad_native_load_fail` | spec 7 (assumes load failure) |
| `ios045_rating_show` | `ios045_rating_view` | spec 2: show only in ads |
