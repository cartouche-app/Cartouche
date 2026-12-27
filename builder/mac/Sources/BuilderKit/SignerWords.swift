//
//  SignerWords.swift
//  Cartouche Builder
//
//  What the iPhone page says of the renewal of Cartouche from this Mac
//  (decision 165): the Apple account it renews with, until when Cartouche
//  opens on each iPhone, when this Mac renews it or installs it again over
//  itself, and why it did not, in the player's words. The helper's message, which may name the account or
//  the iPhone, is never shown in place of them: it goes to the log.
//

import Foundation

/// A line of the page, and whether it says something to do.
public struct SignerLine: Equatable, Sendable {
    public var text: String
    public var warning: Bool

    public init(_ text: String, warning: Bool = false) {
        self.text = text
        self.warning = warning
    }
}

public enum SignerWords {
    /// The account's title and the line under it: signed in, Apple having
    /// ended the session (ENDED), or not signed in.
    public static func account(_ session: SignerSession?, ended: Bool, now: Date = Date()) -> (title: String, line: SignerLine) {
        guard let session, session.signedIn else {
            return (tr("common.appleAccount", "Apple Account"),
                    SignerLine(tr("signer.notSignedInSignedIn", "Not signed in. Signed in once, this Mac renews Cartouche on your iPhone in its last two days. Your password goes to Apple alone: this Mac does not keep it.")))
        }
        let title = session.email ?? tr("common.appleAccount", "Apple Account")
        if ended {
            return (title, SignerLine(tr("signer.appleEndedTheSessionSign", "Apple ended the session: sign in again for the next renewal."), warning: true))
        }
        var parts: [String] = []
        if let team = session.teamName { parts.append(trf("signer.team", "Team %@", "\(team)")) }
        if let since = session.since {
            parts.append(trf("signer.signedIn", "signed in %@", "\(Format.relative(since, now: now))"))
        }
        parts.append(tr("signer.passwordIsNotKept", "the password is not kept"))
        let line = parts.joined(separator: " · ")
        return (title, SignerLine(line.prefix(1).uppercased() + line.dropFirst()))
    }

    /// How this Mac reaches the iPhone.
    public static func link(_ link: String) -> String {
        link == "usb"
            ? tr("common.byCable", "by cable")
            : tr("signer.onTheWiFi", "on the Wi-Fi")
    }

    /// Until when COPY opens, what this Mac does about it (PLAN), and what
    /// came of its last try (LAST); WORKING while it renews it, or installs
    /// it again at PROGRESS; this Mac SIGNEDIN to Apple, or not yet.
    public static func lines(for copy: SignerCartouche, plan: SignerPlan, last: SignerAttempt?, working: Bool, progress: SignerProgress? = nil,
                             signedIn: Bool = true, now: Date = Date()) -> [SignerLine] {
        var lines: [SignerLine] = []
        if let expires = copy.expires {
            lines.append(expires > now
                ? SignerLine(trf("signer.cartoucheOpensUntil", "Cartouche opens until %@", "\(Format.date(expires))"))
                : SignerLine(trf("signer.cartoucheExpired", "Cartouche expired %@", "\(Format.relative(expires, now: now))"),
                             warning: true))
        }
        if let last, !last.failed, last.expires == copy.expires {
            let when = Format.relative(last.at, now: now)
            lines.append(last.wasInstall
                ? SignerLine(trf("signer.installedAgainByThisMac", "Installed again by this Mac %@", "\(when)"))
                : SignerLine(trf("signer.renewedByThisMac", "Renewed by this Mac %@", "\(when)")))
        }
        if let progress {
            lines.append(SignerLine(installing(progress)))
            return lines
        }
        if working {
            lines.append(SignerLine(tr("signer.renewing", "Renewing…")))
            return lines
        }
        switch plan {
        case .wait(let until):
            if let last, let kind = last.kind, last.expires == copy.expires {
                lines.append(SignerLine(failure(kind: kind), warning: true))
                lines.append(SignerLine(trf("signer.thisMacTriesAgain", "This Mac tries again %@", "\(Format.relative(until, now: now))")))
            } else if !signedIn {
                lines.append(SignerLine(trf("signer.signedInToAppleThis", "Signed in to Apple, this Mac renews it from %@", "\(Format.date(until))")))
            } else {
                lines.append(SignerLine(trf("signer.thisMacRenewsItFrom", "This Mac renews it from %@", "\(Format.date(until))")))
            }
        case .renew:
            lines.append(SignerLine(tr("signer.thisMacRenewsItNow", "This Mac renews it now")))
        case .askPassword:
            lines.append(SignerLine(tr("signer.signInToAppleAbove", "Sign in to Apple above for this Mac to renew it."),
                                    warning: true))
        case .needsInstall:
            if let last, let kind = last.kind, last.wasInstall, last.expires == copy.expires {
                lines.append(SignerLine(failure(kind: kind), warning: true))
            }
            lines.append(SignerLine(needsInstall, warning: true))
        case .reinstall:
            lines.append(SignerLine(tr("signer.thisMacInstallsItAgain", "This Mac installs it again now, with its games and saves")))
        case .otherTeam:
            lines.append(SignerLine(failure(kind: "other-team")))
        case .teamUnknown:
            lines.append(SignerLine(failure(kind: "team-unknown")))
        }
        return lines
    }

    /// What stopped a renewal or a sign-in, by its kind, in the player's
    /// words.
    public static func failure(kind: String) -> String {
        switch kind {
        case "no-session":
            return tr("signer.thisMacIsNotSigned", "This Mac is not signed in to Apple.")
        case "session-ended":
            return tr("signer.appleEndedTheSessionSign2", "Apple ended the session: sign in again.")
        case "wrong-password":
            return tr("signer.wrongPassword", "Wrong password.")
        case "wrong-code":
            return tr("signer.wrongCode", "Wrong code.")
        case "cancelled":
            return tr("signer.signInClosed", "Sign-in closed.")
        case "account-refused":
            return tr("signer.appleRefusesThisAccountFor", "Apple refuses this account for now: appleid.apple.com says why.")
        case "machine-refused":
            return tr("signer.appleRefusedThisSignIn", "Apple refused this sign-in before it checked the password, which is not the problem. Wait a few minutes, then sign in again.")
        case "too-many-requests":
            return tr("signer.appleAsksToWaitBefore", "Apple asks to wait before trying again.")
        case "anisette":
            return tr("signer.serverThatIntroducesThisMac", "The server that introduces this Mac to Apple does not answer.")
        case "apple":
            return tr("signer.appleRefusedTheRequest", "Apple refused the request.")
        case "network":
            return tr("signer.appleDoesNotAnswerCheck", "Apple does not answer: check the Internet connection.")
        case "no-iphone":
            return tr("signer.iphoneIsNoLongerPlugged", "The iPhone is no longer plugged into this Mac nor on its Wi-Fi.")
        case "iphone-refused":
            return tr("signer.unlockTheIphoneAndTrust", "Unlock the iPhone, and trust this Mac if it asks.")
        case "no-cartouche":
            return tr("signer.cartoucheIsNotOnThis", "Cartouche is not on this iPhone.")
        case "other-team":
            return tr("signer.installedWithAnotherAppleAccount", "Installed with another Apple Account: this Mac leaves it alone.")
        case "team-unknown":
            return tr("signer.itDoesNotSayWhich", "It does not say which Apple Account installed it: this Mac leaves it alone.")
        case "certificate-gone":
            return tr("signer.itsCertificateIsNoLonger", "Its certificate is no longer on your Apple Account: only an install over it opens it again.")
        case "no-app-ids":
            return tr("signer.yourAccountUsedIts10", "Your account used its 10 App IDs of the week: this Mac tries again later.")
        case "no-certificate-left":
            return tr("signer.yourAppleAccountHasAs", "Your Apple Account has as many certificates as Apple allows: revoke one you no longer use in the Cartouche Installer’s Certificates page.")
        case "max-devices":
            return tr("signer.appleWillNotRegisterThis", "Apple will not register this iPhone with your Apple Account: its team has as many iPhones as Apple allows. With a paid developer account, manage its devices in Certificates, Identifiers & Profiles, where a place only comes back when the membership renews; or install Cartouche with another Apple Account, in the Cartouche Installer, and sign in with it here.")
        case "download":
            return tr("signer.downloadOfCartoucheFromGithub", "The download of Cartouche from GitHub did not go through: check the Internet connection.")
        case "profile-refused":
            return tr("signer.iphoneRefusedTheNewProfile", "The iPhone refused the new profile.")
        case "iphone":
            return tr("signer.iphoneDidNotAnswerAs", "The iPhone did not answer as expected.")
        default:
            return trf("signer.renewalStopped", "The renewal stopped (%@).", "\(kind)")
        }
    }

    /// A copy whose certificate is gone: what Reinstall does, and when this
    /// Mac does it by itself.
    public static var needsInstall: String {
        tr("signer.reinstallPutsTheNewestCartouche", "Reinstall puts the newest Cartouche over it, with its games and saves. This Mac does it by itself once it expires.")
    }

    /// Where an install over Cartouche is: its step, and how much of it is
    /// done.
    public static func installing(_ progress: SignerProgress) -> String {
        let percent = Int((progress.fraction * 100).rounded(.down))
        // Its steps, never a kind of failure (builder/tests/test_signer.py).
        if progress.step == "download" {
            return trf("signer.installingAgainDownloadingCartouche", "Installing again: downloading Cartouche, %@%%", "\(percent)")
        }
        if progress.step == "sign" {
            return tr("signer.installingAgainSigningWithYour", "Installing again: signing with your Apple Account")
        }
        return trf("signer.installingAgainInstallingOnThe", "Installing again: installing on the iPhone, %@%%", "\(percent)")
    }

    /// When this Mac reaches no iPhone.
    public static var noIphone: String {
        tr("signer.noIphoneReachedPlugIt", "No iPhone reached: plug it into this Mac, or turn on Wi-Fi sync for it in the Finder, for this Mac to renew Cartouche on it.")
    }

    /// Under the section: what a renewal does, and does not.
    public static var footnote: String {
        tr("signer.renewalInstallsNothingAgainCartouche", "A renewal installs nothing again: Cartouche keeps its games, its saves and its increased memory. An install over it, when its certificate is gone, keeps them too, and never revokes a certificate.")
    }

    /// The notification that says a renewal waits for the password, Apple
    /// having ended the session, for a copy that EXPIRES then: discreet,
    /// at most once a day, and nothing opens by itself.
    public static func passwordNotice(expires: Date?, now: Date = Date()) -> (title: String, body: String) {
        let title = expires.map { $0 <= now } ?? false
            ? tr("signer.cartoucheExpiredOnYourIphone", "Cartouche expired on your iPhone")
            : tr("signer.cartoucheExpiresSoonOnYour", "Cartouche expires soon on your iPhone")
        return (title, tr("signer.appleEndedThisMacsSession", "Apple ended this Mac’s session: sign in again on the iPhone page for this Mac to renew it."))
    }

    /// The notification that says only an install opens Cartouche again.
    public static var installNotice: (title: String, body: String) {
        (tr("signer.cartoucheNeedsToBeInstalled", "Cartouche needs to be installed again"),
         tr("signer.itsCertificateIsNoLonger2", "Its certificate is no longer on your Apple Account. Reinstall, on the iPhone page, keeps its games and saves; this Mac does it by itself once it expires."))
    }

    /// The notification that says this Mac installed Cartouche VERSION
    /// again by itself, and that it opens again.
    public static func reinstalledNotice(version: String) -> (title: String, body: String) {
        (tr("signer.cartoucheOpensAgainOnYour", "Cartouche opens again on your iPhone"),
         trf("signer.thisMacInstalledCartoucheOver", "This Mac installed Cartouche %@ over it: its games and saves are kept.", "\(version)"))
    }

    /// Where Apple sent the code, or will.
    public static func codeLine(_ request: SignerCodeRequest) -> String {
        if request.bySms, let number = request.numbers.first(where: { $0.id == request.selectedNumber }) ?? request.numbers.first,
           let digits = number.lastTwoDigits {
            return trf("signer.typeTheCodeAppleSent", "Type the code Apple sent by text message to the number ending in %@.", "\(digits)")
        }
        return tr("signer.typeTheCodeYourApple", "Type the code your Apple devices show.")
    }
}
