import Foundation
import AppsFlyerLib

/// A OneLink that opened the app, or that led to its install (`isDeferred`).
public struct AttributionDeepLink {
    /// `deep_link_value` of the link: what the host routes on.
    public let value: String?
    /// The user installed the app after tapping the link.
    public let isDeferred: Bool
    public let mediaSource: String?
    public let campaign: String?
    /// Every parameter of the click, including `deep_link_sub1`…
    public let parameters: [String: Any]
}

/// Receives the SDK's delegate callbacks, which may arrive on any thread, and hands them to
/// `AppsFlyerManager` on the main queue. The SDK holds its delegates weakly.
@available(iOS 15.0, *)
final class AppsFlyerLinkReceiver: NSObject, AppsFlyerDeepLinkDelegate, AppsFlyerLibDelegate {

    func didResolveDeepLink(_ result: DeepLinkResult) {
        guard result.status == .found, let link = result.deepLink else {
            if let error = result.error { debugPrint("[AppsFlyer] Deep link failed: \(error.localizedDescription)") }
            return
        }
        let deepLink = AttributionDeepLink(value: link.deeplinkValue,
                                           isDeferred: link.isDeferred,
                                           mediaSource: link.mediaSource,
                                           campaign: link.campaign,
                                           parameters: link.clickEvent)
        DispatchQueue.main.async {
            MainActor.assumeIsolated { AppsFlyerManager.shared.onDeepLink?(deepLink) }
        }
    }

    func onConversionDataSuccess(_ conversionInfo: [AnyHashable: Any]) {
        var data: [String: Any] = [:]
        for case let (key as String, value) in conversionInfo { data[key] = value }
        deliver(.success(data))
    }

    func onConversionDataFail(_ error: Error) {
        deliver(.failure(error))
    }

    private func deliver(_ result: Result<[String: Any], Error>) {
        DispatchQueue.main.async {
            MainActor.assumeIsolated { AppsFlyerManager.shared.onConversionData?(result) }
        }
    }
}
