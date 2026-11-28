//
//  App.swift
//  BluetoothQuestion
//
//  Screenshots of the question iOS asks before an app first uses Bluetooth,
//  as a game asks it in Cartouche's place when the player turned on its
//  Switch 2 controllers: with LiveContainer's words, as Cartouche 0.17.0 has
//  them, and with Cartouche's, which app/scripts/bluetooth_question.py writes
//  into this app as package.sh writes them into Cartouche. For the pull
//  request's review alone, removed before it merges.
//
//  Arguments: -mode system (a CBCentralManager, which makes iOS ask) or
//  -mode words (the words iOS finds in this app for the iPhone's language,
//  in an alert of the app's own, should the Simulator not ask).
//

import CoreBluetooth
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

final class SceneDelegate: UIResponder, UIWindowSceneDelegate, CBCentralManagerDelegate {
    var window: UIWindow?
    private var central: CBCentralManager?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        let controller = UIViewController()
        controller.view.backgroundColor = .black
        window.rootViewController = controller
        window.makeKeyAndVisible()
        self.window = window
        let mode = UserDefaults.standard.string(forKey: "mode") ?? "system"
        let words = Bundle.main.object(forInfoDictionaryKey: "NSBluetoothAlwaysUsageDescription") as? String ?? "(none)"
        NSLog("bluetooth-question mode=%@ languages=%@ words=%@", mode,
              Bundle.main.preferredLocalizations.joined(separator: ","), words)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            if mode == "words" {
                let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Cartouche"
                let alert = UIAlertController(title: "“\(name)” · Bluetooth", message: words, preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "OK", style: .default))
                controller.present(alert, animated: false)
            } else {
                self.central = CBCentralManager(delegate: self, queue: nil)
            }
        }
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        NSLog("bluetooth-question state=%ld authorization=%ld", central.state.rawValue, CBManager.authorization.rawValue)
    }
}
