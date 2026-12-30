import HotwireNative
import WebKit

/// Lets Shakr's own pages use the microphone without a second prompt: iOS already asks once for the app.
final class UIController: WKUIController {
    func webView(
        _ webView: WKWebView,
        requestMediaCapturePermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo,
        type: WKMediaCaptureType,
        decisionHandler: @escaping (WKPermissionDecision) -> Void
    ) {
        let trusted = type == .microphone && origin.host == Server.url.host
        decisionHandler(trusted ? .grant : .deny)
    }
}
