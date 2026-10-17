import Flutter
import UIKit

// Fenêtre de l'application dans sa scène, affichant le moteur Flutter créé par AppDelegate
class SceneDelegate: UIResponder, UIWindowSceneDelegate {
  var window: UIWindow?

  func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    guard let windowScene = scene as? UIWindowScene,
          let app = UIApplication.shared.delegate as? AppDelegate else { return }
    let fenetre = UIWindow(windowScene: windowScene)
    fenetre.rootViewController = FlutterViewController(engine: app.moteur, nibName: nil, bundle: nil)
    fenetre.makeKeyAndVisible()
    window = fenetre
    // Certains plugins (appareil photo…) cherchent la fenêtre via l'AppDelegate
    app.window = fenetre
  }
}
