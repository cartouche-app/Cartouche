//
//  NupCheckCard.swift
//  Cartouche Builder
//
//  A NUP's check on its game's sheet (decision 202): read whole in the
//  background before it is built, each of its files against its size and
//  SHA-256, by nxnative's pack_nup.py. Waiting, being read, sound, damaged
//  (not built until the file changes: what to do, how many files, its log
//  and the file in the Finder) or not told (built anyway, read again
//  later).
//

import BuilderKit
import SwiftUI

struct NupCheckCard: View {
    @EnvironmentObject private var model: AppModel
    let game: Game
    let check: NupCheck

    var body: some View {
        GameDetailView.SheetPart(title: tr("Its NUP", "Son NUP", "Su NUP", "Seine NUP"), trailing: check.date.map { Format.relative($0) } ?? "") {
            VStack(alignment: .leading, spacing: 8) {
                Label {
                    Text(headline)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    if check.state == .checking {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: symbol).foregroundStyle(color)
                    }
                }
                .font(.callout.weight(.medium))
                if !explanation.isEmpty {
                    Text(explanation)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if check.state == .damaged || check.state == .sound {
                    Divider()
                    if check.files > 0 {
                        Fact(tr("Files", "Fichiers", "Archivos", "Dateien"), "\(check.files)")
                    }
                    if check.state == .damaged {
                        Fact(tr("Damaged", "Abîmés", "Dañados", "Beschädigt"), check.files > 0 ? "\(check.damaged)" : tr("its table of contents", "sa table des matières", "su índice", "sein Inhaltsverzeichnis"))
                    }
                    if let date = check.date {
                        Fact(tr("Checked", "Vérifié", "Comprobado", "Geprüft"), Format.date(date))
                    }
                    if let commit = check.commit, !commit.isEmpty {
                        Fact("nxnative", String(commit.prefix(12)), link: model.library?.engine?.page(of: commit))
                    }
                }
                // Side by side, or one under the other in a narrow sheet,
                // never cut.
                ViewThatFits(in: .horizontal) {
                    HStack {
                        Spacer()
                        buttons
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        buttons
                    }
                }
                .controlSize(.small)
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        if let log = check.log, !log.isEmpty, !check.pending {
            Button(tr("Open its log", "Ouvrir son journal", "Abrir su registro", "Sein Protokoll öffnen")) { model.open(log) }
                .fixedSize()
        }
        if check.state == .damaged, let source = game.source, !source.isEmpty {
            Button(tr("Show in the Finder", "Afficher dans le Finder", "Mostrar en el Finder", "Im Finder zeigen")) { model.reveal(source) }
                .fixedSize()
        }
    }

    private var headline: String {
        switch check.state {
        case .waiting: return tr("Read before it is built", "Lu avant d’être construit", "Se lee antes de compilarse", "Wird vor dem Build gelesen")
        case .checking: return tr("Being read now…", "En cours de lecture…", "Leyéndose ahora…", "Wird gerade gelesen …")
        case .sound: return tr("Every file matches", "Tous ses fichiers sont bons", "Todos sus archivos coinciden", "Alle Dateien stimmen")
        case .damaged: return reasonText("damaged")
        case .unknown: return tr("Could not be checked", "N’a pas pu être vérifié", "No se pudo comprobar", "Konnte nicht geprüft werden")
        }
    }

    private var explanation: String {
        switch check.state {
        case .waiting, .checking:
            return tr("In the background, each of its files against its size and SHA-256, while no build runs. A damaged NUP is not built.",
                      "En tâche de fond, chacun de ses fichiers contre sa taille et son SHA-256, quand aucune construction ne tourne. Un NUP abîmé n’est pas construit.",
                      "En segundo plano, cada uno de sus archivos contra su tamaño y su SHA-256, mientras no hay compilación. Un NUP dañado no se compila.",
                      "Im Hintergrund, jede seiner Dateien gegen ihre Größe und ihren SHA-256, solange kein Build läuft. Eine beschädigte NUP wird nicht erstellt.")
        case .sound:
            return ""
        case .damaged:
            let again = tr("It is checked again once the file changes, then built.", "Il sera vérifié de nouveau quand le fichier changera, puis construit.",
                           "Se vuelve a comprobar cuando el archivo cambie, y luego se compila.", "Sie wird erneut geprüft, sobald sich die Datei ändert, und dann erstellt.")
            guard check.files > 0, check.damaged > 0 else {
                return tr("Its NUP is cut short, or its table of contents does not match it (copied or downloaded partly?), and nxnative would stop on it. ",
                          "Son NUP est incomplet, ou sa table des matières ne lui correspond pas (copié ou téléchargé en partie ?), et nxnative s’arrêterait dessus. ",
                          "Su NUP está incompleto, o su tabla de contenido no corresponde (¿copiado o descargado en parte?), y nxnative se detendría en él. ",
                          "Seine NUP ist unvollständig oder ihr Inhaltsverzeichnis passt nicht zu ihr (nur teilweise kopiert oder heruntergeladen?), und nxnative würde daran abbrechen. ") + again
            }
            return tr("\(check.damaged) of its \(check.files) files are not the ones it says it holds, and nxnative would stop on them. ",
                      "\(check.damaged) de ses \(check.files) fichiers ne sont pas ceux qu’il annonce, et nxnative s’arrêterait dessus. ",
                      "\(check.damaged) de sus \(check.files) archivos no son los que dice contener, y nxnative se detendría en ellos. ",
                      "\(check.damaged) seiner \(check.files) Dateien sind nicht die, die sie angibt, und nxnative würde daran abbrechen. ") + again
        case .unknown:
            return tr("It is built anyway, and read again later.", "Il est construit quand même, et relu plus tard.", "Se compila de todos modos y se vuelve a leer más tarde.", "Es wird trotzdem erstellt und später erneut gelesen.")
        }
    }

    private var symbol: String {
        switch check.state {
        case .waiting: return "clock"
        case .checking: return "magnifyingglass"
        case .sound: return "checkmark.seal.fill"
        case .damaged: return "exclamationmark.triangle.fill"
        case .unknown: return "questionmark.circle"
        }
    }

    private var color: Color {
        switch check.state {
        case .sound: return .green
        case .damaged: return .red
        default: return .secondary
        }
    }
}
