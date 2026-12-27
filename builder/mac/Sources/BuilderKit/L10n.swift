//
//  L10n.swift
//  Cartouche Builder
//
//  The app speaks English, French, Spanish or German: the Mac's language,
//  or the one chosen in its settings; English when the Mac speaks another.
//  Its words are in its String Catalog, builder/mac/Resources/Mac.xcstrings,
//  as every program of Cartouche keeps them (docs/decisions/196.md): each
//  text under its key, in the four languages. The code names a text by its
//  key, with its English, which shows if the catalog lacks it:
//  tr("common.library", "Library"); and trf("library.games", "%@ games",
//  "\(count)") for one with values, each %@ in turn, or %1$@, %2$@ by
//  their place.
//

import Foundation

public enum L10n {
    /// The languages the app speaks, English first, which it speaks when
    /// the Mac speaks none of them.
    public static let languages = ["en", "fr", "es", "de"]

    /// The language chosen in the settings: one of `languages`, or "" for
    /// the Mac's.
    public private(set) static var chosen = ""
    /// The language in use, one of `languages`: for the engine and the
    /// formatters.
    public private(set) static var code = systemLanguage

    /// The Mac's language, as the app speaks it: its first preferred
    /// language, or CARTOUCHE_BUILDER_LANG, the tests'.
    public static var systemLanguage: String {
        if let forced = ProcessInfo.processInfo.environment["CARTOUCHE_BUILDER_LANG"], !forced.isEmpty {
            return language(of: forced)
        }
        return language(of: Locale.preferredLanguages.first ?? "en")
    }

    /// The app's language for TAG, a language as macOS writes it: "fr-CA"
    /// is French, "es-419" Spanish, "de-CH" German, "it" English.
    public static func language(of tag: String) -> String {
        let base = String(tag.lowercased().prefix { $0.isLetter })
        return languages.contains(base) ? base : "en"
    }

    public static func use(_ language: String) {
        chosen = languages.contains(language) ? language : ""
        code = chosen.isEmpty ? systemLanguage : chosen
    }

    public static var french: Bool { code == "fr" }
    /// Whether numbers take a decimal comma, as in "4,7": every language
    /// but English.
    public static var decimalComma: Bool { code != "en" }
    public static var locale: Locale {
        Locale(identifier: ["fr": "fr_FR", "es": "es_ES", "de": "de_DE"][code] ?? "en_US")
    }
}

extension L10n {
    /// The app's words, by key, then by language: its catalog, which
    /// bundle.sh puts in the app's resources. swift test and swift run,
    /// which build for debugging and have no app around them, read it where
    /// it is in the sources; the app bundle.sh builds holds no path of them.
    static let words: [String: [String: String]] = {
        guard let url = catalog, let data = try? Data(contentsOf: url) else { return [:] }
        return L10n.texts(ofCatalog: data)
    }()

    static var catalog: URL? {
        if let url = Bundle.main.url(forResource: "Mac", withExtension: "xcstrings") {
            return url
        }
        #if DEBUG
        return URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources/Mac.xcstrings")
        #else
        return nil
        #endif
    }

    /// The texts of a String Catalog, by key, then by language: the app's,
    /// and the engine's, which the gallery shows (GalleryRefusals.swift).
    public static func texts(ofCatalog data: Data) -> [String: [String: String]] {
        struct Catalog: Decodable {
            struct Entry: Decodable {
                struct Localization: Decodable {
                    struct Unit: Decodable { let value: String }
                    let stringUnit: Unit
                }
                let localizations: [String: Localization]
            }
            let strings: [String: Entry]
        }
        guard let catalog = try? JSONDecoder().decode(Catalog.self, from: data) else { return [:] }
        return catalog.strings.mapValues { entry in entry.localizations.mapValues(\.stringUnit.value) }
    }

    /// The text KEY in the app's language, if the catalog has it.
    static func text(_ key: String) -> String? {
        words[key]?[code]
    }
}

/// The text KEY of the app's catalog in its language; ENGLISH, its English,
/// if the catalog lacks it.
public func tr(_ key: String, _ english: String) -> String {
    L10n.text(key) ?? english
}

/// The text KEY of the app's catalog in its language, with VALUES in place
/// of its %@, each in turn, or of %1$@, %2$@ by their place; ENGLISH, its
/// English, if the catalog lacks it.
public func trf(_ key: String, _ english: String, _ values: String...) -> String {
    let arguments: [CVarArg] = values.map { $0 as NSString }
    return String(format: L10n.text(key) ?? english, arguments: arguments)
}
