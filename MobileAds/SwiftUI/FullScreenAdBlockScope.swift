import SwiftUI

/// Wraps a paywall and keeps interstitial and app open ads back while it is on screen.
///
/// Call `end` in the paywall's close path. The block also ends when SwiftUI releases the view, but
/// that moment is not guaranteed, so do not rely on it.
///
/// ```swift
/// FullScreenAdBlockScope { end in
///     PaywallView(onDismiss: { end(); dismiss() })
/// }
/// ```
@available(iOS 15.0, *)
public struct FullScreenAdBlockScope<Content: View>: View {
    @StateObject private var holder = AdBlockTokenHolder()
    private let content: (_ end: @escaping @MainActor () -> Void) -> Content

    public init(@ViewBuilder content: @escaping (_ end: @escaping @MainActor () -> Void) -> Content) {
        self.content = content
    }

    public var body: some View {
        // Weak, so a paywall that leaks its close closure does not keep the token alive.
        content { [weak holder] in holder?.end() }
            .onAppear { holder.begin() }
    }
}

@MainActor
private final class AdBlockTokenHolder: ObservableObject {
    private var token: AdBlockToken?
    private var hasEnded = false

    /// `onAppear` can run again, even after the paywall closed; only the first one opens a block.
    func begin() {
        guard token == nil, !hasEnded else { return }
        token = AdMobHelper.shared.beginBlocking()
    }

    func end() {
        hasEnded = true
        token?.end()
        token = nil
    }
}
