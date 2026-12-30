import HotwireNative
import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        Hotwire.loadPathConfiguration(from: [
            .file(Bundle.main.url(forResource: "path-configuration", withExtension: "json")!)
        ])
        Hotwire.config.applicationUserAgentPrefix = "Shakr;"
        Hotwire.config.makeCustomWebView = { WebView(frame: .zero, configuration: $0) }
        Hotwire.config.defaultNavigationController = { NavigationController() }
        Hotwire.config.defaultViewController = { WebViewController(url: $0) }
        #if DEBUG
        Hotwire.config.debugLoggingEnabled = true
        #endif
        return true
    }

    func application(
        _ application: UIApplication,
        configurationForConnecting session: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}
