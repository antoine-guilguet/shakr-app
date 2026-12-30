import Foundation

enum Server {
    static let url: URL = {
        #if DEBUG
        // Set SHAKR_URL in the Xcode scheme to use a local server, e.g. http://localhost:3000/
        if let override = ProcessInfo.processInfo.environment["SHAKR_URL"].flatMap(URL.init(string:)) {
            return override
        }
        #endif
        return URL(string: "https://shakr-app-production.up.railway.app/")!
    }()
}
