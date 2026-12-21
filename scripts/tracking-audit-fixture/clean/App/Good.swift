import SwiftUI

// A comment that names "ios099_home_tap" must be ignored.
enum Good {
    static let names = [
        "ios099_home_view",
        "ios099_home_create_click",
        "ios099_eve_pass_purchase",
        "ios099_app_launch",
        "ios099_app_resume",
        "ios099_create_inter_close",
        "ios099_splash_aoa_show",
        "ios099_home_card_swipe",
        "ios099_iap_purchase_success"
    ]
    static let trailing = "ios099_home_back" // "ios099_home_tap" in a trailing comment is ignored
}

struct GoodView: View {
    var body: some View {
        TrackedButton("create") { } label: { Text("x") }
            .trackedScreen("home")
            .onAppear { ScreenTracker.track("create_click") }
    }
}
