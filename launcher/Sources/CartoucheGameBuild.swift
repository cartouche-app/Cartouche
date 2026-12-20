//
//  CartoucheGameBuild.swift
//  Cartouche
//
//  Which build of a game an IPA, or an installed game, is: the game's
//  version, the nxnative commit and shader chain it was built from, which
//  nxnative writes into the app's Info.plist (DMCommit, DMChain), and when
//  it was built, which the IPA says by the time of its Info.plist, written
//  by the build, by the clock of the computer that built it, without a
//  time zone. Cartouche Builder and nxnative's own build script make
//  IPAs alike: a game built again after a change to nxnative, or with an
//  update of the game, is a newer build of it, which the console offers to
//  install over the one on the iPhone.
//
//  The same Info.plist says whether an IPA of the games folder is one of
//  nxnative's games at all (CartoucheNxnativeApp), whatever its bundle ID
//  and its name.
//
//  Platform-independent: tested on its own by launcher/Package.swift.
//

import Foundation

struct CartoucheGameBuild: Codable, Hashable {
    /// The game's version, CFBundleShortVersionString.
    var version: String?
    /// The nxnative commit, 12 hexadecimal digits or more, with "+dirty"
    /// after it when the build had changes of its own.
    var commit: String?
    /// The shader chain of that commit.
    var chain: String?
    /// When the IPA was built.
    var builtAt: Date?
    /// That time by the clock of the computer that built the IPA,
    /// "2026-12-18 21:40:12", when it comes from the IPA itself: the time
    /// of its Info.plist there, an MS-DOS time, which has no time zone
    /// (CartoucheZipEntry.clock), as nxnative's IPAs keep it. builtAt reads
    /// it as this iPhone's own, hours off for an IPA built in another zone,
    /// as a game of Cartouche Cloud taken from a games folder is: a report
    /// says this one instead (reportBuilt). Nil when builtAt is exact, as
    /// Cartouche Cloud's platform gives it, or unknown.
    var builtClock: String?

    init(version: String? = nil, commit: String? = nil, chain: String? = nil, builtAt: Date? = nil,
         builtClock: String? = nil) {
        self.version = Self.text(version)
        self.commit = Self.text(commit)?.lowercased()
        self.chain = Self.text(chain)?.lowercased()
        self.builtAt = builtAt
        self.builtClock = builtClock
    }

    /// From the app's Info.plist, and the time it has in the IPA.
    init(info: [String: Any], builtAt: Date?) {
        self.init(info: info, built: CartoucheBuildTime(at: builtAt))
    }

    /// From the app's Info.plist, and the time it has in the IPA, with the
    /// clock that time was read from (CartoucheBuildTime(of:)).
    init(info: [String: Any], built: CartoucheBuildTime) {
        self.init(version: info["CFBundleShortVersionString"] as? String, commit: info["DMCommit"] as? String,
                  chain: info["DMChain"] as? String, builtAt: built.at, builtClock: built.clock)
    }

    /// When it was built, as the install learnt it: builtAt and builtClock.
    var built: CartoucheBuildTime {
        get { CartoucheBuildTime(at: builtAt, clock: builtClock) }
        set {
            builtAt = newValue.at
            builtClock = newValue.clock
        }
    }

    /// When it was built, as a report says it: the moment, in this iPhone's
    /// time zone, "2026-12-18 21:40:12 +0100"; or, when it is the IPA's own
    /// time, that time as the computer that built it showed it, without a
    /// time zone the IPA never kept: "2026-12-18 21:40:12 by the clock of
    /// the computer that built it". Nil when it is not known.
    var reportBuilt: String? {
        if let builtClock { return builtClock + " by the clock of the computer that built it" }
        return builtAt.map(CartoucheReport.timestamp)
    }

    /// The build of the app installed at BUNDLE, as the Info.plist in it
    /// says, without when it was built; nil when it has none to read.
    static func installed(atBundle bundle: URL) -> CartoucheGameBuild? {
        guard let data = try? Data(contentsOf: bundle.appendingPathComponent("Info.plist")),
              let info = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        else { return nil }
        return CartoucheGameBuild(info: info, builtAt: nil)
    }

    /// The record Cartouche wrote of a game's install, RECORDED, when it is
    /// of the build INSTALLED, with when that build was made; nil for a
    /// record of another build. Cartouche 0.9.0 to 0.11.2 recorded no
    /// version, commit nor chain, as it read them from LiveContainer's
    /// settings for the game: such a record, of the build installed then,
    /// takes them from the game's Info.plist and keeps when it was built.
    static func record(_ recorded: CartoucheGameBuild, of installed: CartoucheGameBuild) -> CartoucheGameBuild? {
        if recorded.version == nil, recorded.commit == nil, recorded.chain == nil {
            return CartoucheGameBuild(version: installed.version, commit: installed.commit, chain: installed.chain,
                                      builtAt: recorded.builtAt, builtClock: recorded.builtClock)
        }
        guard recorded.version == installed.version, recorded.commit == installed.commit else { return nil }
        return recorded
    }

    /// Whether nxnative says it was built from changed files, so that its
    /// commit does not tell what it holds.
    var isDirty: Bool { commit?.hasSuffix("+dirty") ?? false }

    /// The commit as nxnative shows it: its first 12 digits.
    var shortCommit: String? { Self.shortHex(commit) }

    /// The shader chain as nxnative writes it: its first 12 digits.
    var shortChain: String? { Self.shortHex(chain) }

    /// The first 12 hexadecimal digits of TEXT, nil when it starts with none.
    private static func shortHex(_ text: String?) -> String? {
        guard let text else { return nil }
        let digits = text.prefix { $0.isHexDigit }
        return digits.isEmpty ? nil : String(digits.prefix(12))
    }

    /// Whether this build is newer than INSTALLED, the one on the iPhone: a
    /// later version of the game, or the same version built later from
    /// another commit of nxnative, or from changed files.
    ///
    /// A build that names no commit is newer only by its version: its date
    /// alone would not tell it from a copy of the installed game, such as
    /// the one Cartouche writes to the games folder, made after it.
    func isNewer(than installed: CartoucheGameBuild) -> Bool {
        if let version, let other = installed.version {
            switch version.compare(other, options: .numeric) {
            case .orderedDescending: return true
            case .orderedAscending: return false
            case .orderedSame: break
            }
        }
        guard let commit else { return false }
        // The same commit, without changes of either's own: the same build.
        if !isDirty, !installed.isDirty, let other = installed.commit, Self.sameCommit(commit, other) {
            return false
        }
        guard let builtAt, let installedAt = installed.builtAt else { return false }
        return builtAt > installedAt
    }

    /// Whether this one is newer than OTHER, both builds of the games
    /// folder: by version, then by when they were built.
    func isNewerCopy(than other: CartoucheGameBuild) -> Bool {
        if let version, let otherVersion = other.version {
            switch version.compare(otherVersion, options: .numeric) {
            case .orderedDescending: return true
            case .orderedAscending: return false
            case .orderedSame: break
            }
        }
        return (builtAt ?? .distantPast) > (other.builtAt ?? .distantPast)
    }

    /// When a game of Cartouche Cloud was built, as its install records it:
    /// the moment the platform says (CLOUD, its built_at), and only without
    /// it the time of the Info.plist in its IPA (IPA). An IPA keeps that
    /// time as zip archives do, an MS-DOS time without its time zone, which
    /// Cartouche reads as the iPhone's own (CartoucheZip.date(dosTime:day:)):
    /// the Mac that built the game wrote it in its own zone, so that an
    /// iPhone hours away from that Mac said the game was built hours off,
    /// even after it was first played. The platform's moment is exact.
    static func builtAt(cloud: Date?, ipa: Date?) -> Date? {
        cloud ?? ipa
    }

    /// The same, with the clock of the IPA's time, which the platform's
    /// moment, exact, leaves out.
    static func built(cloud: Date?, ipa: CartoucheBuildTime) -> CartoucheBuildTime {
        CartoucheBuildTime(at: builtAt(cloud: cloud, ipa: ipa.at), clock: cloud == nil ? ipa.clock : nil)
    }

    /// The same commit, one written longer than the other: nxnative writes
    /// 12 digits, a full hash has 40.
    static func sameCommit(_ a: String, _ b: String) -> Bool {
        let a = a.lowercased(), b = b.lowercased()
        let length = min(a.count, b.count)
        return length >= 7 && a.prefix(length) == b.prefix(length)
    }

    private static func text(_ value: String?) -> String? {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }
}

/// When a build was made, as an install learns it (CartoucheGameBuild's
/// builtAt and builtClock): the moment, and, when it is the time an IPA
/// gives its Info.plist, that time by the clock of the computer that built
/// the IPA, which keeps no time zone.
struct CartoucheBuildTime: Hashable {
    var at: Date?
    var clock: String?

    init(at: Date? = nil, clock: String? = nil) {
        self.at = at
        self.clock = clock
    }

    /// The time ENTRY, the Info.plist of an IPA, has there.
    init(of entry: CartoucheZipEntry?) {
        self.init(at: entry?.modified, clock: entry?.clock)
    }
}

/// What nxnative writes in the Info.plist of the apps it builds: it tells
/// one of its games from another app, built with any bundle ID, under a
/// name the catalog does not know.
enum CartoucheNxnativeApp {
    /// The keys nxnative writes, any one of which makes the app its own.
    static let infoKeys = ["DMLanguage", "DMTitleID", "DMCommit"]

    /// Whether INFO, an app's Info.plist, is one nxnative wrote.
    static func isNxnative(_ info: [String: Any]) -> Bool {
        infoKeys.contains { info[$0] != nil }
    }

    /// The game's title ID as DMTitleID gives it, as Cartouche Builder reads
    /// it: for an app built with another bundle ID than
    /// org.nxnative.<title ID>.
    static func titleId(in info: [String: Any]) -> String? {
        guard let value = info["DMTitleID"] as? String else { return nil }
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count == 16, text.allSatisfy(\.isHexDigit) else { return nil }
        return text.uppercased()
    }

    /// Whether an IPA of INFO is a game: one whose title ID Cartouche found
    /// (TITLEID), one nxnative built, or one built without its game files,
    /// whose romfs.id names their image (NEEDSGAMEFILES).
    static func isGame(info: [String: Any], titleId: String?, needsGameFiles: Bool) -> Bool {
        titleId != nil || isNxnative(info) || needsGameFiles
    }
}
