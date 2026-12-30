//
//  CartoucheDeviceWordsTests.swift
//  CartoucheCoreTests
//
//  The launcher's words on an iPad (Sources/CartoucheDeviceWords.swift):
//  the device Cartouche runs on is the iPad, any other iPhone stays.
//

import Foundation
import XCTest
@testable import CartoucheCore

final class CartoucheDeviceWordsTests: XCTestCase {
    private func onIPad(_ text: String) -> String {
        CartoucheDeviceWords.onIPad(text)
    }

    /// The gallery's 13-inch iPad showed "On this iPhone" over the player's
    /// games, "This iPhone has what it needs" on a game's sheet, and "This
    /// iPhone" over the System page's first section.
    func testTheDeviceCartoucheRunsOnIsTheIPad() {
        XCTAssertEqual(onIPad("On this iPhone"), "On this iPad")
        XCTAssertEqual(onIPad("This iPhone has what it needs"), "This iPad has what it needs")
        XCTAssertEqual(onIPad("This iPhone: iOS %@"), "This iPad: iOS %@")
        XCTAssertEqual(onIPad("Never your Apple ID, your iPhone’s name, your files"),
                       "Never your Apple ID, your iPad’s name, your files")
        XCTAssertEqual(onIPad("To play on the iPhone, unplug the TV."), "To play on the iPad, unplug the TV.")
        XCTAssertEqual(onIPad("iPhone language"), "iPad language")
        XCTAssertEqual(onIPad("Starts in %@, the iPhone’s language."), "Starts in %@, the iPad’s language.")

        XCTAssertEqual(onIPad("Sur cet iPhone\u{00A0}: %@"), "Sur cet iPad\u{00A0}: %@")
        XCTAssertEqual(onIPad("Cet iPhone a tout ce qu’il faut"), "Cet iPad a tout ce qu’il faut")
        XCTAssertEqual(onIPad("le nom de votre iPhone"), "le nom de votre iPad")
        XCTAssertEqual(onIPad("Langue de l’iPhone"), "Langue de l’iPad")
        XCTAssertEqual(onIPad("Les testeurs n’ont pas pu le lancer sur ce modèle d’iPhone."),
                       "Les testeurs n’ont pas pu le lancer sur ce modèle d’iPad.")
        XCTAssertEqual(onIPad("Ce modèle d’iPhone"), "Ce modèle d’iPad")

        XCTAssertEqual(onIPad("En este iPhone: %@"), "En este iPad: %@")
        XCTAssertEqual(onIPad("Este iPhone tiene lo que necesita"), "Este iPad tiene lo que necesita")
        XCTAssertEqual(onIPad("el nombre de tu iPhone"), "el nombre de tu iPad")
        XCTAssertEqual(onIPad("Idioma del iPhone"), "Idioma del iPad")
        XCTAssertEqual(onIPad("Para jugar en el iPhone, desconecta la tele."), "Para jugar en el iPad, desconecta la tele.")
        XCTAssertEqual(onIPad("Este modelo de iPhone"), "Este modelo de iPad")

        XCTAssertEqual(onIPad("Auf diesem iPhone: %@"), "Auf diesem iPad: %@")
        XCTAssertEqual(onIPad("Dieses iPhone hat, was es braucht"), "Dieses iPad hat, was es braucht")
        XCTAssertEqual(onIPad("den Namen deines iPhones"), "den Namen deines iPads")
        XCTAssertEqual(onIPad("Sprache des iPhones"), "Sprache des iPads")
        XCTAssertEqual(onIPad("Um auf dem iPhone zu spielen, zieh den Fernseher ab."),
                       "Um auf dem iPad zu spielen, zieh den Fernseher ab.")
        XCTAssertEqual(onIPad("eine Kopie des iPhone-Bildschirms"), "eine Kopie des iPad-Bildschirms")
    }

    func testAnyOtherIPhoneStays() {
        for text in [
            "nxnative’s games need an iPhone 15 Pro or later, or an iPad with an M1 chip or later",
            "iPhone Duo screen (1.43:1)", "Écran de l’iPhone Duo (1,43:1)",
            "Avec la mémoire augmentée, un iPhone de 12\u{00A0}Go accorde environ 8\u{00A0}Gio à Cartouche.",
            "which your other iPhones take too", "que vos autres iPhone prennent aussi",
            "On iPhone", "Sur iPhone", "nxnative plays it on the iPhone and the Mac.",
            "nobody has reported it on an iPhone yet", "sur quel iPhone",
            "Pantalla del iPhone Duo (1,43:1)", "un iPhone de 12\u{00A0}GB", "tus otros iPhone", "en qué iPhone",
            "nxnative lo ejecuta en iPhone y en Mac.", "En iPhone",
            "Bildschirm des iPhone Duo (1,43:1)", "ein iPhone mit 12\u{00A0}GB", "deine anderen iPhones",
            "auf welchem iPhone", "nxnative spielt es auf iPhone und Mac.", "Auf iPhone", "auf der iPhone-Seite",
        ] {
            XCTAssertEqual(onIPad(text), text)
        }
    }

    /// The page of Settings that frees some room has the iPad's name on an
    /// iPad (Check my installation, decision 243).
    func testTheStoragePageOfSettingsIsTheIPads() {
        for (text, shown) in [
            ("free some space in Settings › General › iPhone Storage.", "free some space in Settings › General › iPad Storage."),
            ("libérez de la place dans Réglages › Général › Stockage iPhone.", "libérez de la place dans Réglages › Général › Stockage iPad."),
            ("libera espacio en Ajustes › General › Almacenamiento del iPhone.", "libera espacio en Ajustes › General › Almacenamiento del iPad."),
            ("Gib Speicher frei unter Einstellungen › Allgemein › iPhone-Speicher.", "Gib Speicher frei unter Einstellungen › Allgemein › iPad-Speicher."),
        ] {
            XCTAssertEqual(onIPad(text), shown)
        }
    }

    /// The setting of Cartouche Builder keeps the name the Mac shows.
    func testCartoucheBuildersSettingKeepsItsName() {
        XCTAssertEqual(
            onIPad("On your Mac, open Cartouche and turn on Share with Cartouche on the iPhone, on the Builder’s iPhone page. This iPhone and the Mac must be on the same Wi-Fi."),
            "On your Mac, open Cartouche and turn on Share with Cartouche on the iPhone, on the Builder’s iPhone page. This iPad and the Mac must be on the same Wi-Fi.")
        XCTAssertEqual(
            onIPad("Ouvrez-y Cartouche avec Partager avec Cartouche sur l’iPhone activé\u{00A0}: Cartouche réessaie dès que l’iPhone retrouve son Wi-Fi."),
            "Ouvrez-y Cartouche avec Partager avec Cartouche sur l’iPhone activé\u{00A0}: Cartouche réessaie dès que l’iPad retrouve son Wi-Fi.")
        XCTAssertEqual(
            onIPad("Abre Cartouche en él con Compartir con Cartouche en el iPhone activado: Cartouche vuelve a intentarlo en cuanto el iPhone vuelva a su red Wi-Fi."),
            "Abre Cartouche en él con Compartir con Cartouche en el iPhone activado: Cartouche vuelve a intentarlo en cuanto el iPad vuelva a su red Wi-Fi.")
        XCTAssertEqual(
            onIPad("Öffne dort Cartouche mit eingeschaltetem „Mit Cartouche auf dem iPhone teilen“: Cartouche versucht es erneut, sobald das iPhone wieder in seinem WLAN ist."),
            "Öffne dort Cartouche mit eingeschaltetem „Mit Cartouche auf dem iPhone teilen“: Cartouche versucht es erneut, sobald das iPad wieder in seinem WLAN ist.")
        XCTAssertEqual(onIPad("die App, die Cartouche auf deinem iPhone installiert"),
                       "die App, die Cartouche auf deinem iPad installiert")
    }

    /// Every text of Cartouche.xcstrings, in each of its languages, as an
    /// iPad shows it: none calls the iPad an iPhone, and those that still
    /// say iPhone are these, of another iPhone. A new text that says iPhone
    /// another way joins them, or is worded so that the iPad calls itself
    /// the iPad.
    func testEveryTextOfCartoucheOnAnIPad() throws {
        let keeps: Set<String> = [
            "gpu.build", "reason.gpu", "results.measured", "saves.putBack.footer", "setting.option.duoScreen",
            "status.iphone.long", "status.iphone.short", "status.mac.long", "storage.mac.address.unanswered",
            "storage.mac.busy", "storage.mac.how", "storage.mac.offline", "storage.mac.offline.tailscale",
            "storage.mac.offline.tailscaleOff", "storage.saves.footer", "switchSave.import.sending",
            "system.memory.footer",
            "system.memory.footer.behind", "telemetry.footer",
            // The iPhones Cartouche Cloud's page names for a game built from
            // nxnative-nobc, an iPad with an A14 to A16 chip among them
            // (gpu.build too).
            "work.install.gpu.cloud",
        ]
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../Sources/Cartouche.xcstrings").standardizedFileURL
        let catalog = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]
        let strings = try XCTUnwrap(catalog?["strings"] as? [String: Any])
        XCTAssertGreaterThan(strings.count, 500)

        var stillIPhone: [String: Set<String>] = [:]
        var turned = 0
        for (key, entry) in strings {
            let localizations = (entry as? [String: Any])?["localizations"] as? [String: Any] ?? [:]
            for (language, localization) in localizations {
                let unit = (localization as? [String: Any])?["stringUnit"] as? [String: Any]
                guard let text = unit?["value"] as? String else { continue }
                let shown = onIPad(text)
                if shown != text { turned += 1 }
                for device in ["this iPhone", "This iPhone", "your iPhone", "Your iPhone",
                               "cet iPhone", "Cet iPhone", "votre iPhone", "Votre iPhone",
                               "este iPhone", "Este iPhone", "tu iPhone", "Tu iPhone",
                               "dieses iPhone", "Dieses iPhone", "diesem iPhone", "Diesem iPhone",
                               "dein iPhone", "Dein iPhone", "deinem iPhone", "Deinem iPhone", "deines iPhone"] {
                    XCTAssertFalse(shown.contains(device), "\(key) (\(language)) on an iPad: \(shown)")
                }
                if shown.contains("iPhone") { stillIPhone[key, default: []].insert(language) }
            }
        }
        XCTAssertEqual(Set(stillIPhone.keys), keeps, "texts that still say iPhone on an iPad")
        for (key, languages) in stillIPhone {
            XCTAssertEqual(languages, ["en", "fr", "es", "de"], "\(key) says iPhone on an iPad in some languages only")
        }
        XCTAssertGreaterThan(turned, 300, "the texts an iPad turns, in each language")
    }
}
