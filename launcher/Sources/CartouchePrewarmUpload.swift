//
//  CartouchePrewarmUpload.swift
//  Cartouche
//
//  nxnative's own sending of the shaders a game prepared. Since nxnative's
//  ab8ba46f (27 November 2026), a game drawn with NVN that its packing gave
//  nxnative's prewarm inbox (DMPrewarmUploadURL in its Info.plist, which a
//  build writes unless DM_PREWARM_UPLOAD_URL says otherwise) sends its
//  pso_user.tsv, the pipelines it built on the spot, with its title ID and
//  version, to that inbox: as it starts, and on the iPhone each time it
//  comes to the front again. It does so unless prewarm.upload, a Bool of
//  the game's own preferences, is false, which nxnative's settings screen
//  and the iPhone's gear menu set; it is on by default
//  (dm/ios/Sources/PrewarmUpload.swift, docs/settings.md "Prewarm
//  contributions").
//
//  Cartouche has one switch for what leaves the iPhone or the Mac with the
//  games, System › Game measurements (the console's on the Mac): before
//  each start, and as the player turns that switch, Cartouche makes each
//  game's own sending follow it. Off, it turns the game's sending off and
//  marks that it did; on again, it takes back only what it turned off, so
//  that a game the player turned off in its gear menu stays off
//  (docs/decisions/185.md).
//

import Foundation

/// A game's preferences, as the sending of its shader list reads them: Bools,
/// as nxnative reads prewarm.upload (an "0" would be no Bool, and count as
/// on).
public protocol CartouchePrewarmChoices: AnyObject {
    func flag(forKey key: String) -> Bool?
    /// nil removes the key.
    func setFlag(_ value: Bool?, forKey key: String)
}

public enum CartouchePrewarmUpload {
    /// nxnative's switch in the game's preferences (PrewarmUpload.setting).
    public static let key = "prewarm.upload"
    /// Cartouche's mark beside it: true while the switch is off because
    /// Cartouche turned it off.
    public static let mark = "cartouche.prewarmUploadOff"

    /// What following the measurements switch did to a game's preferences.
    public enum Change: String, Equatable {
        /// Nothing: as it should be already.
        case none
        /// Cartouche turned the game's sending off.
        case turnedOff
        /// Cartouche took back its own turning off: nxnative's default, on,
        /// holds again.
        case givenBack
    }

    /// Makes the sending of the game whose preferences are CHOICES follow
    /// ALLOWED, the measurements switch: off, the game sends nothing,
    /// whatever its own switch said; on, the game's own switch holds, as
    /// the player last left it, unless Cartouche had turned it off.
    @discardableResult
    public static func follow(allowed: Bool, in choices: CartouchePrewarmChoices) -> Change {
        let turnedOffByCartouche = choices.flag(forKey: mark) == true
        if allowed {
            guard turnedOffByCartouche else { return .none }
            // The player may have turned it on again in the gear menu
            // meanwhile: on either way.
            choices.setFlag(nil, forKey: key)
            choices.setFlag(nil, forKey: mark)
            return .givenBack
        }
        // Off already, by the player or by Cartouche: it stays so, and
        // stays the player's when it was.
        guard choices.flag(forKey: key) != false else { return .none }
        choices.setFlag(false, forKey: key)
        choices.setFlag(true, forKey: mark)
        return .turnedOff
    }
}
