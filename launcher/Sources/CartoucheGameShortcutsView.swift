//
//  CartoucheGameShortcutsView.swift
//  Cartouche
//
//  Siri and Home Screen, from the sheet of a game the player has installed:
//  what to say to Siri for the game to start, with its shorter name when
//  it has one, the steps that give it an icon of its own on the Home
//  Screen, through a shortcut, and those of an automation that starts it
//  when the controller connects, which Cartouche cannot make itself. All
//  start the game as Play does (CartoucheShortcuts.swift).
//
//  Shortcuts has no trigger of its own for a game controller; its Bluetooth
//  trigger, for a device the player chooses as it connects, is the one a
//  controller sets off (docs/decisions/208.md). From iOS 27, an automation
//  is a trigger at the top of a shortcut, which the game's shortcut takes;
//  before, it is a page of its own, made from Automation as the nightly
//  renewal is (CartoucheNightlyRenewalView).
//

import SwiftUI

@available(iOS 17.0, *)
struct CartoucheGameShortcutsView: View {
    /// The game's bundle identifier.
    let id: String
    /// The game's name, as the console shows it and Siri knows it.
    let name: String

    /// The shorter names Siri also takes, as Siri is told them: none that
    /// another of the player's games could take (CartoucheGameNames).
    private var shorter: [String] {
        CartoucheGameShortcuts.games().first { $0.id == id }?.synonyms ?? []
    }

    /// The steps in Shortcuts, which name the shortcut SHORT, as the player
    /// would say it.
    private func steps(naming short: String) -> [String] {
        [
            CartoucheText.shortcutsStepNew,
            CartoucheText.shortcutsStepAction,
            CartoucheText.shortcutsStepGame(name),
            CartoucheText.shortcutsStepName(short),
            CartoucheText.shortcutsStepHome,
        ]
    }

    /// The steps of the automation that starts the game when the
    /// controller connects, as Shortcuts makes it on this iOS.
    private var controllerSteps: [String] {
        if #available(iOS 27.0, *) {
            return [
                CartoucheText.shortcutsControllerOpen(name),
                CartoucheText.shortcutsControllerBluetooth,
                CartoucheText.shortcutsControllerDevice,
                CartoucheText.shortcutsControllerConfirm,
            ]
        }
        return [
            CartoucheText.dailyStepAutomation,
            CartoucheText.shortcutsControllerBluetoothBefore27,
            CartoucheText.shortcutsControllerActionBefore27(name),
        ]
    }

    /// Whether the page opens scrolled down to the controller's automation:
    /// the launcher's gallery (launcher/Gallery); never in Cartouche.
    #if CARTOUCHE_GALLERY
    static var opensOnController = false
    #else
    static let opensOnController = false
    #endif

    /// The page's last row, Open Shortcuts: the gallery opens the page
    /// down to it, the controller's automation whole above it.
    private static let lastRow = "openShortcuts"

    /// Numbered steps, as the nightly renewal's page has them.
    private func numbered(_ steps: [String]) -> some View {
        ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(String(index + 1))
                    .font(.subheadline.monospacedDigit().weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .background(Color.accentColor, in: Circle())
                    .accessibilityHidden(true)
                Text(step)
            }
            .padding(.vertical, 2)
        }
    }

    var body: some View {
        let short = shorter.first
        ScrollViewReader { reader in
            List {
                Section {
                    Text(CartoucheText.shortcutsIntro(name))
                }
                Section {
                    Label {
                        Text(CartoucheText.shortcutsPhrase(name))
                            .font(.headline)
                    } icon: {
                        Image(systemName: "mic.fill")
                    }
                    if let short {
                        Text(CartoucheText.shortcutsShorter(short))
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text(CartoucheText.shortcutsSiri)
                } footer: {
                    Text(CartoucheText.shortcutsSiriFooter)
                }
                Section(CartoucheText.shortcutsHome) {
                    numbered(steps(naming: short ?? name))
                }
                // The automation as Shortcuts shows it once made, its
                // trigger then its action, and the steps that make it.
                Section {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(CartoucheText.shortcutsControllerTrigger)
                                .font(.headline)
                            Text(verbatim: "Bluetooth")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        CartoucheNightlyTile(symbol: "gamecontroller.fill", color: .blue)
                    }
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(CartoucheText.shortcutsControllerAction(name))
                            Text(verbatim: "Cartouche")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        CartoucheNightlyTile(symbol: "play.fill", color: .purple)
                    }
                    numbered(controllerSteps)
                } header: {
                    Text(CartoucheText.shortcutsController)
                } footer: {
                    Text(CartoucheText.shortcutsControllerFooter(name))
                }
                Section {
                    Link(destination: CartoucheRenewal.shortcutsURL) {
                        Label(CartoucheText.openShortcuts, systemImage: "square.2.layers.3d")
                    }
                    .id(Self.lastRow)
                }
            }
            .cartoucheStageBackground()
            .task {
                guard Self.opensOnController else { return }
                // Once the list has laid out its rows: down to its end, which
                // a row's own anchor higher up stopped short of, the list
                // guessing the heights of the rows it had not drawn yet.
                try? await Task.sleep(for: .milliseconds(500))
                reader.scrollTo(Self.lastRow, anchor: .bottom)
            }
        }
        .navigationTitle(CartoucheText.shortcutsTitle)
        .navigationBarTitleDisplayMode(.inline)
    }
}
