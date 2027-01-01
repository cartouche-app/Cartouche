//
//  CartoucheMotion.swift
//  Cartouche
//
//  Motion, a choice of each game's own in its settings, beside nxnative's:
//  what turns the motion sensor a game reads as the player aims or tilts.
//  Left alone (automatic), nxnative gives the game the controller's own
//  motion while it sends some, else the iPhone's: the camera of a game that
//  aims by motion then follows the iPhone in the player's hands, unless the
//  game has an option of its own against it. The player may keep the
//  iPhone's motion alone, or the controller's alone, have the right stick
//  turn the sensor, for a controller that has none, or turn motion off; on
//  the Mac, which has no motion of its own, the right stick or off
//  (docs/decisions/276.md).
//
//  nxnative has a variable for each (its docs/env_switches.tsv), but none
//  is in its settings list, and it reads a saved choice,
//  "launcher.<variable>", only for a variable of that list. So the choice
//  is kept in the game's preferences under a key of Cartouche's own, as
//  Stretch the picture is (CartoucheStretchedPicture.swift), and written
//  before each start in the game's env.txt, which nxnative reads, as the
//  sheet's mods and cheats are: under a note of Cartouche's, and nothing at
//  all for automatic. On the Mac, it is written as the player chooses too,
//  for a start from the Dock, and a start of Cartouche's says it in its
//  environment.
//
//  A line the player wrote in env.txt for one of these variables, or one of
//  the app's own dm/env.txt, wins over the choice, as it does for
//  nxnative's settings: the page shows what it gives, fixed, and Cartouche
//  writes nothing. Should nxnative list one of these variables one day, its
//  own row takes the place of this one (isOffered).
//
//  Foundation only: tested on its own by launcher/Package.swift; Cartouche
//  Builder starts the Mac's games with it (BuilderKit, MacGames.swift).
//

import Foundation

/// What gives a game its motion.
public enum CartoucheMotion: String, CaseIterable, Sendable {
    /// The controller while it sends its motion, else the iPhone:
    /// nxnative's own default, no variable set.
    case automatic
    /// The iPhone, whatever the controller sends.
    case iPhone
    /// The controller, never the iPhone.
    case controller
    /// The right stick, which turns the sensor in place of the camera.
    case rightStick
    /// Nothing: the sensor lies flat and still.
    case off

    // MARK: nxnative's variables

    /// Whether the iPhone's own motion drives player 1's sensor: auto, 1
    /// for it alone, 0 for never (nxnative's 659c69d3, 28 October 2026). On
    /// the iPhone and the iPad only.
    static let phoneVariable = "DM_PHONE_MOTION"
    /// 0: no live motion at all, a controller's nor the iPhone's (the same
    /// commit).
    static let motionVariable = "DM_MOTION"
    /// 1: player 1's right stick turns the sensor, over any other motion
    /// (nxnative's 96b0cc32, 27 November 2026: a game built before leaves
    /// the stick to the camera).
    static let stickVariable = "DM_STICK_MOTION"
    /// How hard the iPhone is shaken, in G, for the game to see its
    /// controller shaken, 1.5 without it: nxnative plays that shake
    /// whatever the three above say.
    static let shakeVariable = "DM_SHAKE_G"
    /// A shake no hand gives: the iPhone's never reaches the game.
    static let noShake = "1000"

    /// Those that say what gives the motion.
    static let sources = [stickVariable, motionVariable, phoneVariable]

    /// The variables this choice sets on PLATFORM, in the order they are
    /// written: none for automatic, nor for a choice PLATFORM does not
    /// offer. Where the iPhone is not to move the game, nor does a shake of
    /// it.
    public func variables(on platform: CartoucheGameTexts.Platform) -> [(name: String, value: String)] {
        guard Self.offered(on: platform).contains(self) else { return [] }
        let source: (name: String, value: String)
        switch self {
        case .automatic: return []
        case .iPhone: return [(Self.phoneVariable, "1")]
        case .controller: source = (Self.phoneVariable, "0")
        case .rightStick: source = (Self.stickVariable, "1")
        case .off: source = (Self.motionVariable, "0")
        }
        return platform == .iPhone ? [source, (Self.shakeVariable, Self.noShake)] : [source]
    }

    /// The choices on PLATFORM: the iPhone's motion is the iPhone's and the
    /// iPad's alone, and nxnative's Mac app takes a controller's as it is.
    public static func offered(on platform: CartoucheGameTexts.Platform) -> [CartoucheMotion] {
        platform == .iPhone ? allCases : [.automatic, .rightStick, .off]
    }

    // MARK: The player's choice

    /// In the game's preferences: the choice, nothing for automatic. Not a
    /// "launcher." key, which nxnative would read as one of its own.
    static let choiceKey = "cartouche.motion"

    /// The player's choice for the game whose preferences are CHOICES;
    /// automatic for one PLATFORM does not offer.
    public static func chosen(in choices: CartoucheGameChoices, on platform: CartoucheGameTexts.Platform) -> CartoucheMotion {
        guard let motion = choices.string(forKey: choiceKey).flatMap(CartoucheMotion.init(rawValue:)),
              offered(on: platform).contains(motion) else { return .automatic }
        return motion
    }

    /// Keeps the player's choice in the game's preferences CHOICES:
    /// automatic, no key at all.
    static func choose(_ motion: CartoucheMotion, in choices: CartoucheGameChoices) {
        choices.set(motion == .automatic ? nil : motion.rawValue, forKey: choiceKey)
    }

    // MARK: Its place on the settings page

    /// The section of nxnative's settings the choice shows in, and the
    /// setting it shows before there: with what the player holds.
    static let section = "Controls"
    static let before = "DM_RUMBLE"

    /// Whether a game whose settings are ROWS has the choice: one with
    /// settings, none of which is one of the variables it sets.
    static func isOffered(among rows: [CartoucheGameSetting]) -> Bool {
        !rows.isEmpty && !rows.contains { sources.contains($0.env) }
    }

    /// The section the choice shows in, for a game whose settings are ROWS:
    /// Controls, else the first; none for a game that does not have it.
    static func section(among rows: [CartoucheGameSetting]) -> String? {
        guard isOffered(among: rows) else { return nil }
        return rows.contains { $0.sectionTitle == section } ? section : rows.first?.sectionTitle
    }

    /// Where the choice goes among ROWS, the rows of its section on screen:
    /// before Game rumble, else after them all.
    static func index(among rows: [CartoucheGameSetting]) -> Int {
        rows.firstIndex { $0.env == before } ?? rows.count
    }

    // MARK: The env files

    /// What VALUES, the variables a game's env files set, make of its
    /// motion, as nxnative reads them; nil when they say nothing of it, and
    /// the player's choice holds.
    static func fixed(by values: [String: String], on platform: CartoucheGameTexts.Platform) -> CartoucheMotion? {
        // The right stick wins, and nxnative asks for 1 exactly.
        if values[stickVariable] == "1" { return .rightStick }
        if let motion = values[motionVariable], number(motion) == 0 { return .off }
        if platform == .iPhone, let phone = values[phoneVariable], phone != "auto" {
            return number(phone) == 0 ? .controller : .iPhone
        }
        return sources.contains { values[$0] != nil } ? .automatic : nil
    }

    /// TEXT's number as nxnative reads it, C's atoi: 0 for no number.
    private static func number(_ text: String) -> Int {
        let digits = text.drop(while: \.isWhitespace)
        let sign = digits.first == "-" || digits.first == "+" ? 1 : 0
        return Int(digits.prefix(sign) + digits.dropFirst(sign).prefix { $0.isASCII && $0.isNumber }) ?? 0
    }

    /// Over Cartouche's lines in env.txt.
    static let note = "# Cartouche: what gives the game its motion, chosen in the game's settings."

    /// The choice as lines of an env file, none for automatic.
    private func lines(on platform: CartoucheGameTexts.Platform) -> [String] {
        variables(on: platform).map { $0.name + "=" + $0.value }
    }

    /// The lines of TEXT, an env file, without Cartouche's: its note, and
    /// under it the line of a choice, and the one that stills a shake. Any
    /// other is the player's, one they wrote right after Cartouche's, or
    /// changed there, among them.
    static func linesOfOthers(in text: String) -> [String] {
        var lines = text.components(separatedBy: .newlines)
        let sources = Set(allCases.compactMap { $0.lines(on: .iPhone).first })
        while let place = lines.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces) == note }) {
            lines.remove(at: place)
            for own in [sources, [shakeVariable + "=" + noShake]]
                where place < lines.count && own.contains(lines[place].trimmingCharacters(in: .whitespaces)) {
                lines.remove(at: place)
            }
        }
        return lines
    }

    /// Writes the choice in the env.txt of DOCUMENTS, as PLATFORM's
    /// nxnative reads it, in place of the one before; nothing for
    /// automatic. Every other line of the file stays, before it: nxnative
    /// keeps the first line that sets a variable.
    public func write(documents: URL, on platform: CartoucheGameTexts.Platform) throws {
        let own = lines(on: platform)
        try CartoucheEnvLine.write(own.isEmpty ? [] : [Self.note] + own, documents: documents, after: Self.linesOfOthers)
    }

    // MARK: Before a start

    /// What a start of the game in BUNDLE gives it, with the env.txt of
    /// DOCUMENTS: the player's choice in its preferences CHOICES, but where
    /// an env file says it, or nxnative's own row does.
    public static func starting(choices: CartoucheGameChoices, documents: URL, bundle: URL,
                                on platform: CartoucheGameTexts.Platform) -> CartoucheMotion {
        let files = [documents.appendingPathComponent("env.txt"), bundle.appendingPathComponent("dm/env.txt")]
        guard fixed(by: CartoucheGameSetting.fixedValues(files: files), on: platform) == nil,
              isOffered(among: CartoucheGameSetting.rows(inBundle: bundle) ?? []) else { return .automatic }
        return chosen(in: choices, on: platform)
    }
}
