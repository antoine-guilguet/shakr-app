import HotwireNative
import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    // A voice conversation lives in the page's JavaScript, so the whole app must share one web view:
    // tabs and modals would each open their own.
    private let navigator = Navigator(configuration: .init(name: "main", startLocation: Server.url))
    private lazy var uiController = UIController(delegate: navigator)

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let scene = scene as? UIWindowScene else { return }

        navigator.webkitUIDelegate = uiController

        window = UIWindow(windowScene: scene)
        window?.backgroundColor = .background
        window?.rootViewController = navigator.rootViewController
        window?.makeKeyAndVisible()

        navigator.start()
    }
}
