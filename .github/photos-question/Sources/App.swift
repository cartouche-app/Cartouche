//
//  App.swift
//  PhotosQuestion
//
//  Screenshots of the question iOS asks before an app first adds a picture
//  to Photos, as a game behind the console asks it when the player takes a
//  screenshot: with LiveContainer's words, as LiveProcess has them in
//  Cartouche 0.20.0, and with Cartouche's, which app/scripts/game_questions.py
//  writes into this app as package.sh writes them into LiveProcess. For the
//  pull request's review alone, removed before it opens.
//
//  Arguments: -mode system (PHPhotoLibrary's add-only authorization, which
//  makes iOS ask) or -mode words (the words iOS finds in this app for the
//  iPhone's language, in an alert of the app's own, should the Simulator
//  not ask).
//

import Photos
import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        true
    }

    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        let controller = UIViewController()
        controller.view.backgroundColor = .black
        window.rootViewController = controller
        window.makeKeyAndVisible()
        self.window = window
        let mode = UserDefaults.standard.string(forKey: "mode") ?? "system"
        let words = Bundle.main.object(forInfoDictionaryKey: "NSPhotoLibraryAddUsageDescription") as? String ?? "(none)"
        NSLog("photos-question mode=%@ languages=%@ words=%@", mode,
              Bundle.main.preferredLocalizations.joined(separator: ","), words)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            if mode == "words" {
                let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Cartouche"
                let alert = UIAlertController(title: "“\(name)” · Photos", message: words, preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "OK", style: .default))
                controller.present(alert, animated: false)
            } else {
                PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
                    NSLog("photos-question authorization=%ld", status.rawValue)
                }
            }
        }
    }
}
