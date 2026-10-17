import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  // iOS récent impose le cycle de vie par scènes (UIScene) : le moteur Flutter est créé ici,
  // la fenêtre qui l'affiche est créée par SceneDelegate.
  lazy var moteur = FlutterEngine(name: "teranga")

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    moteur.run()
    GeneratedPluginRegistrant.register(with: moteur)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
