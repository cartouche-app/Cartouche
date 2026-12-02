//
//  CartoucheTextShortcuts.swift
//  Cartouche
//
//  The words of Siri and the Home Screen: the page of a game's sheet that
//  says how to start the game with Siri, from an icon of its own or when
//  the controller connects (CartoucheGameShortcutsView.swift), and what
//  Siri says when Cartouche cannot start it (CartoucheShortcuts.swift), in
//  Cartouche.xcstrings with the others (CartoucheText.swift). The words
//  Siri and Shortcuts show of Cartouche's action, its title and phrases,
//  are the action's own, with their French, Spanish and German in
//  launcher/AppIntents: the steps below name the action as Shortcuts does.
//

import Foundation

extension CartoucheText {
    // MARK: Siri and the Home Screen

    static var shortcutsTitle: String { s("shortcuts.title", "Siri and Home Screen") }
    static func shortcutsIntro(_ name: String) -> String {
        f("shortcuts.intro", "Siri and Shortcuts start %@ as Play does, behind the console or in Cartouche’s place.", name)
    }
    static var shortcutsSiri: String { s("shortcuts.siri", "Say to Siri") }
    /// The sentence Siri takes, with the game's NAME.
    static func shortcutsPhrase(_ name: String) -> String { f("shortcuts.phrase", "“Play %@ in Cartouche”", name) }
    /// Another sentence Siri takes, with a shorter NAME of the game.
    static func shortcutsShorter(_ name: String) -> String { f("shortcuts.shorter", "“Play %@ in Cartouche” works too.", name) }
    static var shortcutsSiriFooter: String {
        s("shortcuts.siri.footer", "Siri needs Cartouche’s name in the sentence. To say the game’s name alone, give it to a shortcut, below.")
    }
    static var shortcutsHome: String { s("shortcuts.home", "An icon on the Home Screen") }
    static var shortcutsStepNew: String { s("shortcuts.step1", "In Shortcuts, tap + to make a new shortcut.") }
    static var shortcutsStepAction: String { s("shortcuts.step2", "Tap Add Action, search for Cartouche, and choose Play a Game.") }
    static func shortcutsStepGame(_ name: String) -> String { f("shortcuts.step3", "Tap Game, then choose %@.", name) }
    static func shortcutsStepName(_ name: String) -> String {
        f("shortcuts.step4", "Tap the shortcut’s name at the top and rename it as you will say it to Siri, such as “%@”.", name)
    }
    static var shortcutsStepHome: String {
        s("shortcuts.step5", "Tap the Share button, then Add to Home Screen. Its icon starts the game as Play does.")
    }

    // MARK: When the controller connects

    static var shortcutsController: String { s("shortcuts.controller", "When the controller connects") }
    /// The automation's trigger, as Shortcuts shows it once made.
    static var shortcutsControllerTrigger: String { s("shortcuts.controller.trigger", "Your controller connects") }
    /// Its action, with the game's NAME, as Shortcuts shows Play a Game.
    static func shortcutsControllerAction(_ name: String) -> String { f("shortcuts.controller.action", "Play %@", name) }
    /// iOS 27: an automation is a trigger at the top of a shortcut.
    static func shortcutsControllerOpen(_ name: String) -> String {
        f("shortcuts.controller.open", "In Shortcuts, open the shortcut of %@ you made above, or make it, steps 1 to 3.", name)
    }
    static var shortcutsControllerBluetooth: String { s("shortcuts.controller.bluetooth", "Tap Edit, then Automation, and choose Bluetooth.") }
    static var shortcutsControllerDevice: String {
        s("shortcuts.controller.device", "Choose your controller, by its name in Settings › Bluetooth, for when it connects.")
    }
    static var shortcutsControllerConfirm: String { s("shortcuts.controller.confirm", "Turn off Confirm Before Run, then tap Done.") }
    /// Before iOS 27, after Open Automation, then +, as for the nightly
    /// renewal (dailyStepAutomation).
    static var shortcutsControllerBluetoothBefore27: String {
        s("shortcuts.controller.bluetooth.ios26", "Choose Bluetooth, then your controller, by its name in Settings › Bluetooth, for when it connects. Choose Run Immediately, then tap Next.")
    }
    static func shortcutsControllerActionBefore27(_ name: String) -> String {
        f("shortcuts.controller.action.ios26", "Tap New Blank Automation, add Play a Game, among Cartouche’s actions, choose %@, then tap Done.", name)
    }
    static func shortcutsControllerFooter(_ name: String) -> String {
        f("shortcuts.controller.footer", "Each time the controller connects by Bluetooth, the iPhone unlocked, Cartouche opens and starts %@ as Play does, even from another app. Joy-Con 2 and Pro Controller 2, which pair during the game, do not start it.", name)
    }

    // MARK: What Siri says

    static func shortcutNotInstalled(_ name: String) -> String { f("shortcut.notInstalled", "%@ is no longer installed in Cartouche.", name) }
    /// WORK: what Cartouche does, "Installing Mario Kart World".
    static func shortcutBusy(_ work: String) -> String { f("shortcut.busy", "Cartouche is busy: %@. Try again once it is over.", work) }
}
