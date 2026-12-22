//
//  CartoucheLinkShare.swift
//  CartoucheCore
//
//  Where the share sheet of the guide's Mac step sent the page of Cartouche
//  for Mac, Send the steps to my Mac, as the game measurements hear it
//  (decision 242): by AirDrop, which is how most players reach their own
//  Mac, by a message or a mail they send themselves, copied, or anything
//  else. Never the app's name, nor the extension's identifier. Foundation
//  only, so that swift test checks it (launcher/Package.swift); the sheet
//  itself is CartoucheShareSheet.swift.
//

import Foundation

/// Where Send the steps to my Mac sent the page, as the `kind` of
/// buildSend's `offer.taken` (decision 242).
enum CartoucheLinkShare {
    static let kinds = ["airDrop", "message", "copy", "other"]

    /// From the activity iOS says the player chose (TYPE): `airDrop`;
    /// `message`, Messages or Mail; `copy`, copied for another app; `other`,
    /// anything else, an app's own extension among them. Nil when the sheet
    /// sent nothing.
    static func kind(_ type: String?) -> String? {
        guard let type, !type.isEmpty else { return nil }
        switch type {
        case "com.apple.UIKit.activity.AirDrop": return "airDrop"
        case "com.apple.UIKit.activity.Message", "com.apple.UIKit.activity.Mail": return "message"
        case "com.apple.UIKit.activity.CopyToPasteboard": return "copy"
        default: return "other"
        }
    }

    /// Whether the sheet sends the message beside the page to TYPE: not by
    /// AirDrop, which opens the page on the Mac at once, and not copied,
    /// which would put the words where the page is pasted.
    static func sendsMessage(to type: String?) -> Bool {
        switch kind(type) {
        case "airDrop", "copy": return false
        default: return true
        }
    }
}
