import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        window.rootViewController = SesameViewController()
        window.makeKeyAndVisible()
        self.window = window
        if let activity = connectionOptions.userActivities.first(where: { $0.activityType == NSUserActivityTypeBrowsingWeb }) {
            self.scene(scene, continue: activity)
        }
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        guard let host = window?.rootViewController as? SesameViewController, host.isViewLoaded else { return }
        host.resetBridge()
    }

    func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
        guard userActivity.activityType == NSUserActivityTypeBrowsingWeb, let url = userActivity.webpageURL else { return }
        _ = AppNavigation.openAssistantLink(url)
    }
}
