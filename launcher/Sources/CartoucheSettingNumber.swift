//
//  CartoucheSettingNumber.swift
//  Cartouche
//
//  An option of a game's settings list that is a number alone, as nxnative
//  writes it in English in its dm/games/settings.tsv: a share, "15%" (a
//  stick's dead zone, since nxnative's commit 06ae23e6 of 4 December 2026),
//  or a count, "12000" (Startup shader limit). Cartouche writes it in the
//  reader's digits and signs, as its own numbers: "15 %" and "12 000" in
//  French, "12.000" in German (CartoucheText.gameSettingText), with no
//  words to translate, whatever number nxnative offers next. The settings
//  page shows it on the iPhone, the iPad and in the console of the Mac.
//
//  Foundation only: tested on its own by launcher/Package.swift.
//

import Foundation

enum CartoucheSettingNumber {
    /// NAME in LOCALE's digits and signs when it is a share or a count, as
    /// nxnative writes them, digits with a percent sign after a share's;
    /// nil for any other name, which has words.
    static func text(_ name: String, locale: Locale) -> String? {
        let share = name.hasSuffix("%")
        let digits = share ? name.dropLast() : Substring(name)
        guard !digits.isEmpty, digits.unicodeScalars.allSatisfy({ ("0"..."9").contains($0) }),
              let number = Int(digits) else { return nil }
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = share ? .percent : .decimal
        formatter.maximumFractionDigits = 0
        return formatter.string(from: share ? NSNumber(value: Double(number) / 100) : NSNumber(value: number))
    }
}
