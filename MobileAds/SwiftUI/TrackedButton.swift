import SwiftUI

/// A `Button` that logs `{app}_{current screen}_{target}_click` and then runs its action.
///
/// The event fires on a real tap only and respects `.disabled`, because it runs inside the
/// button's own action.
///
/// ```swift
/// TrackedButton("create") {
///     viewModel.create()
/// } label: {
///     Text("Create")
/// }
/// ```
@available(iOS 15.0, *)
public struct TrackedButton<Label: View>: View {
    private let target: String
    private let params: [String: Any]?
    private let action: () -> Void
    private let label: Label

    /// - Parameters:
    ///   - target: Short noun for the button. The event is `{app}_{screen}_{target}_click`.
    ///   - params: Extra params for the click event.
    ///   - action: Runs after the event is logged.
    ///   - label: The button content.
    public init(
        _ target: String,
        params: [String: Any]? = nil,
        action: @escaping () -> Void,
        @ViewBuilder label: () -> Label
    ) {
        self.target = target
        self.params = params
        self.action = action
        self.label = label()
    }

    public var body: some View {
        Button {
            ScreenTracker.track("\(target)_click", params: params)
            action()
        } label: {
            label
        }
    }
}
