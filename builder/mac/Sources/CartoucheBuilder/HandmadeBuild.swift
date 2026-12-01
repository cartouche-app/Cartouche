//
//  HandmadeBuild.swift
//  Cartouche Builder
//
//  What a game's sheet says of a build the player made with nxnative's own
//  commands, in Terminal (decision 209, Handmade.swift): that it was made
//  there, the file beside the game's, which stays as it is, and, while it
//  goes to the games folder, the copy under way, or why it waits.
//

import BuilderKit
import SwiftUI

/// Where a build comes from, made with nxnative's commands: the file beside
/// the game's, which the Finder shows when it is not the one above.
struct HandmadeOrigin: View {
    @EnvironmentObject private var model: AppModel
    let source: String
    var reveal = true

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(tr("Made with nxnative’s commands, in Terminal", "Faite avec les commandes de nxnative, dans le Terminal",
                     "Hecha con los comandos de nxnative, en Terminal", "Mit den Befehlen von nxnative erstellt, im Terminal"),
                  systemImage: "terminal")
                .font(.callout)
            Text((source as NSString).abbreviatingWithTildeInPath)
                .font(.caption)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
            if reveal {
                Button(tr("Show the original", "Afficher l’original", "Mostrar el original", "Original zeigen")) { model.reveal(source) }
                    .controlSize(.small)
            }
        }
    }
}

/// A build made with nxnative's commands on its way to the games folder:
/// copied now, or why it waits.
struct HandmadeTakeIn: View {
    let made: GameHandmade.Made
    let copying: Bool
    /// Its Mac app, else its IPA.
    let app: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if copying {
                ProgressView()
                    .controlSize(.small)
            } else {
                Image(systemName: waits ? "exclamationmark.triangle.fill" : "clock")
                    .foregroundStyle(waits ? Color.orange : Color.secondary)
            }
            Text(text)
                .font(.callout)
                .foregroundStyle(waits ? Color.primary : Color.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The last copy did not end there.
    private var waits: Bool { !copying && made.last != nil }

    private var text: String {
        if copying {
            return app ? tr("Its app goes to the games folder now…", "Son app part dans le dossier des jeux…",
                            "Su app va ahora a la carpeta de juegos…", "Seine App kommt jetzt in den Spieleordner …")
                       : tr("Its IPA goes to the games folder now…", "Son IPA part dans le dossier des jeux…",
                            "Su IPA va ahora a la carpeta de juegos…", "Seine IPA kommt jetzt in den Spieleordner …")
        }
        guard let last = made.last else {
            return tr("Goes to the games folder in a moment, for your iPhones and this Mac.",
                      "Part dans un instant dans le dossier des jeux, pour vos iPhone et ce Mac.",
                      "Va en un momento a la carpeta de juegos, para tus iPhone y este Mac.",
                      "Kommt gleich in den Spieleordner, für deine iPhones und diesen Mac.")
        }
        switch last.result {
        case "no_room":
            let needed = last.needed ?? 0, free = last.free ?? 0
            return tr("Not enough room in the games folder: \(needed) GB needed, \(free) GB free. Copied once there is.",
                      "Pas assez de place dans le dossier des jeux : \(needed) Go nécessaires, \(free) Go libres. Copiée dès qu’il y en aura.",
                      "No hay espacio suficiente en la carpeta de juegos: se necesitan \(needed) GB, hay \(free) GB libres. Se copia en cuanto lo haya.",
                      "Nicht genug Platz im Spieleordner: \(needed) GB nötig, \(free) GB frei. Wird kopiert, sobald genug da ist.")
        case "open":
            return tr("The game is open from its app in the games folder: copied once you quit it.",
                      "Le jeu est ouvert depuis son app du dossier des jeux : copiée une fois le jeu quitté.",
                      "El juego está abierto desde su app de la carpeta de juegos: se copia cuando lo cierres.",
                      "Das Spiel ist aus seiner App im Spieleordner geöffnet: Wird kopiert, sobald du es beendest.")
        default:
            let error = last.error ?? ""
            return tr("The copy to the games folder failed (\(error)): tried again at the next look.",
                      "La copie dans le dossier des jeux a échoué (\(error)) : nouvel essai au prochain coup d’œil.",
                      "La copia a la carpeta de juegos falló (\(error)): se vuelve a intentar en la próxima revisión.",
                      "Das Kopieren in den Spieleordner ist fehlgeschlagen (\(error)): Neuer Versuch beim nächsten Blick.")
        }
    }
}

/// Its Mac app made with nxnative's commands, not in the games folder yet,
/// nor on this Mac: what it is, where, and the copy.
struct HandmadeApp: View {
    @EnvironmentObject private var model: AppModel
    let made: GameHandmade.Made
    let copying: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Fact(tr("Built", "Construite", "Compilada", "Erstellt"), made.date.map { Format.date($0) } ?? made.builtAt)
            if !made.commit.isEmpty {
                Fact("nxnative", String(made.commit.prefix(12)), link: model.library?.engine?.page(of: made.commit))
            }
            HandmadeOrigin(source: made.path)
            HandmadeTakeIn(made: made, copying: copying, app: true)
        }
    }
}
