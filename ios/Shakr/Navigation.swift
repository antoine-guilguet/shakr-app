import HotwireNative
import UIKit

/// The pages have their own navigation bar, so the native one is hidden. Swiping back still works.
final class NavigationController: HotwireNavigationController, UIGestureRecognizerDelegate {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .background
        setNavigationBarHidden(true, animated: false)
        interactivePopGestureRecognizer?.delegate = self
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1
    }
}

/// Keeps the app's dark background while a page loads.
final class WebViewController: HotwireWebViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .background
    }
}
