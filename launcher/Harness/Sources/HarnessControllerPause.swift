//
//  HarnessControllerPause.swift
//  CartoucheHarness
//
//  Cartouche's code in the process of a game started in its place, which
//  pauses the game as its last controller disconnects, with Cartouche's
//  screen over it (launcher/Guest/CartoucheControllerPauseScreen.m,
//  docs/decisions/207.md), for the tests (Tests/InPlacePauseTests.swift):
//  on the iPhone, it runs in the game's process, which the harness has none
//  of, so the tests run it in the harness's own scene, with a scene delegate
//  of their own in place of nxnative's, and tell it the controllers as
//  GameController would (CartoucheControllerPause.m).
//

import UIKit

/// The game's scene delegate, as nxnative's is (main.m, SceneDelegate):
/// what it heard of its scene, in order.
final class HarnessGameSceneDelegate: NSObject {
    private(set) var heard: [String] = []

    @objc dynamic func sceneWillResignActive(_ scene: UIScene) {
        heard.append("resignActive")
    }

    @objc dynamic func sceneDidEnterBackground(_ scene: UIScene) {
        heard.append("enterBackground")
    }

    @objc dynamic func sceneWillEnterForeground(_ scene: UIScene) {
        heard.append("enterForeground")
    }

    @objc dynamic func sceneDidBecomeActive(_ scene: UIScene) {
        heard.append("becomeActive")
    }

    /// What iOS says of SCENE, as it says it: through the delegate's own
    /// calls, which the game's process has in its hands.
    func iOSSays(_ selector: String, of scene: UIScene) {
        _ = perform(NSSelectorFromString(selector + ":"), with: scene)
    }
}

enum HarnessControllerPause {
    /// The file the game's process reads in its data folder.
    static var file: String { CartoucheControllerPauseFile }
    /// The record it writes there.
    static var recordFile: String { CartoucheControllerPauseRecordFile }
    static var delay: TimeInterval { CartoucheControllerPauseDelay }

    /// From now on, the game whose scene is SCENE, its delegate DELEGATE,
    /// with CONTROLLERS, as its data folder HOME says: false when nothing
    /// is followed.
    @discardableResult
    static func follow(_ scene: UIWindowScene, delegate: HarnessGameSceneDelegate, home: URL, controllers: Int) -> Bool {
        CartoucheControllerPauseFollow(scene, delegate, home.path, UInt(controllers))
    }

    /// The game has COUNT controllers now.
    static func controllers(_ count: Int) {
        CartoucheControllerPauseControllersChanged(UInt(count))
    }

    /// The game's scene became active, or resigned active.
    static func inFront(_ inFront: Bool) {
        CartoucheControllerPauseInFront(inFront)
    }

    static var isPaused: Bool { CartoucheControllerPauseIsPaused() }

    /// The screen's window while it shows.
    static var window: UIWindow? { CartoucheControllerPauseWindow() as? UIWindow }

    /// The screen's content, as the gallery shows it.
    static func view(game: String?, message: String, resume: String, action: @escaping () -> Void) -> UIView? {
        CartoucheControllerPauseView(game, message, resume, action) as? UIView
    }

    static func end() {
        CartoucheControllerPauseEnd()
    }
}
