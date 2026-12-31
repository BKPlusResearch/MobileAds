import SwiftUI

/// ViewModifier that presents an interstitial ad when `isPresented` becomes true.
/// Embeds an invisible `ViewControllerResolver` to obtain the hosting VC.
///
/// Usage:
/// ```swift
/// .interstitialAd(
///     isPresented: $showAd,
///     adUnitID: AppAdUnit.interstitial
/// )
/// ```
@available(iOS 15.0, *)
public struct InterstitialModifier: ViewModifier {
    @Binding var isPresented: Bool
    let adUnitID: AdUnitIdentifiable
    var toScreen: String?
    var onStatusChange: ((InterstitialAdStatus) -> Void)?

    @State private var attemptGate = PresentationAttemptGate()

    public func body(content: Content) -> some View {
        content
            .background(
                ViewControllerResolver { vc in
                    debugPrint("[vunt ads] InterstitialModifier.onResolve fired, isPresented=\(isPresented)")
                    guard isPresented else {
                        attemptGate.cancel()
                        return
                    }
                    // nil without the cooldown: every resolve then starts a task, as it always did.
                    var attemptID: Int?
                    if AdMobHelper.shared.isCooldownEnabled {
                        attemptID = attemptGate.begin()
                        guard attemptID != nil else { return }
                    }
                    present(from: vc, attemptID: attemptID)
                }
                .frame(width: 0, height: 0)
            )
    }

    private func present(from vc: UIViewController, attemptID: Int?) {
        Task { @MainActor in
            // Asked before loading, so no ad is requested only to be held back.
            guard AdMobHelper.shared.canShow(.interstitial) else {
                onStatusChange?(.didFailToPresent)
                finish(attemptID)
                return
            }
            debugPrint("[vunt ads] InterstitialModifier Task started — loading ad")
            do {
                try await AdMobHelper.shared.loadInterstitialAd(
                    adUnitID: adUnitID,
                    shouldShowLoadingView: true
                )
                debugPrint("[vunt ads] InterstitialModifier ad loaded — presenting")
                try AdMobHelper.shared.showInterstitialAd(
                    from: vc,
                    shouldShowLoadingView: true,
                    toScreen: toScreen,
                    statusCallback: { status in
                        debugPrint("[vunt ads] InterstitialModifier status=\(status)")
                        onStatusChange?(status)
                        if status == .didDismiss || status == .didFailToPresent {
                            debugPrint("[vunt ads] InterstitialModifier resetting isPresented=false")
                            finish(attemptID)
                        }
                    }
                )
            } catch {
                debugPrint("[vunt ads] InterstitialModifier error: \(error)")
                // Load and show errors were never reported here. Apps without the
                // cooldown keep that behavior.
                if attemptID != nil {
                    onStatusChange?(.didFailToPresent)
                }
                finish(attemptID)
            }
        }
    }

    private func finish(_ attemptID: Int?) {
        isPresented = false
        if let attemptID { attemptGate.end(attemptID) }
    }
}

@available(iOS 15.0, *)
public extension View {
    /// Show an interstitial ad when `isPresented` becomes true.
    /// `toScreen` is the destination screen code, sent as `to_screen` on the ad events.
    func interstitialAd(
        isPresented: Binding<Bool>,
        adUnitID: AdUnitIdentifiable,
        toScreen: String? = nil,
        onStatusChange: ((InterstitialAdStatus) -> Void)? = nil
    ) -> some View {
        modifier(InterstitialModifier(
            isPresented: isPresented,
            adUnitID: adUnitID,
            toScreen: toScreen,
            onStatusChange: onStatusChange
        ))
    }
}
