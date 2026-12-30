import UIKit
import WebKit

/// A web view set up for hands-free voice: the assistant can speak without a tap, and the screen stays on
/// for as long as the page holds the microphone.
final class WebView: WKWebView {
    private var microphoneObservation: NSKeyValueObservation?

    override init(frame: CGRect, configuration: WKWebViewConfiguration) {
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        super.init(frame: frame, configuration: configuration)

        isOpaque = false
        backgroundColor = .background
        #if DEBUG
        isInspectable = true
        #endif

        // The page mutes the microphone while the assistant talks, so "muted" still means a live conversation.
        microphoneObservation = observe(\.microphoneCaptureState) { webView, _ in
            UIApplication.shared.isIdleTimerDisabled = webView.microphoneCaptureState != .none
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
