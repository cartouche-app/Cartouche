//
//  Theme.swift
//  Cartouche Builder
//
//  Cartouche's colours (app/icon/make_icon.py: indigo to pink), the cards
//  the pages are made of, and a game's state as the library shows it.
//

import BuilderKit
import CartoucheCore
import SwiftUI

enum Theme {
    static let indigo = Color(red: 0x4F / 255, green: 0x46 / 255, blue: 0xE5 / 255)
    static let pink = Color(red: 0xEC / 255, green: 0x48 / 255, blue: 0x99 / 255)
    static let gradient = LinearGradient(colors: [indigo, pink], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let corner: CGFloat = 14
}

struct Card<Content: View>: View {
    var padding: CGFloat = 18
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.07))
            )
    }
}

/// The window's columns: the sidebar, the page, and the game's sheet beside
/// the library. The sheet is a column of the library's own, of one width,
/// not the system's inspector: on macOS 27 the inspector, inside the split
/// view's page, made the page wider than the window at each update, the
/// page and the sidebar spilled past both edges, and AppKit went round its
/// constraint passes until it ended the app (11 November). The window's
/// least width holds the sidebar at its widest, a page and the sheet; each
/// page lays itself out to fit (PageHeader, DueCard), and the layout check
/// (LayoutCheck.swift) holds them to it.
enum Columns {
    static let sidebar: (least: CGFloat, ideal: CGFloat, most: CGFloat) = (200, 220, 280)
    static let page: CGFloat = 340
    static let sheet: CGFloat = 320
    static let window = CGSize(width: sidebar.most + page + sheet, height: 620)
}

/// A page's title and what it is about, above its cards, with its button
/// or its picker beside it, or under it when the page is too narrow.
struct PageHeader<Accessory: View>: View {
    let title: String
    var subtitle: String = ""
    @ViewBuilder var accessory: Accessory

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                titles
                Spacer(minLength: 12)
                accessory
            }
            VStack(alignment: .leading, spacing: 14) {
                titles
                accessory
            }
        }
    }

    private var titles: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.largeTitle.weight(.bold))
            if !subtitle.isEmpty {
                Text(subtitle)
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

extension PageHeader where Accessory == EmptyView {
    init(title: String, subtitle: String = "") {
        self.init(title: title, subtitle: subtitle) { EmptyView() }
    }
}

/// How a game is, in the library: its words, its colour and its symbol.
struct GameLook {
    let text: String
    let color: Color
    let symbol: String

    init(_ game: Game, progress: GameProgress?) {
        if let progress {
            if progress.state == "building" {
                let percent = (progress.overall ?? progress.frac).map { " " + Format.percent($0) } ?? ""
                // What it makes now: its IPA, for the iPhone, or its app for
                // this Mac, after its IPA or alone (decision 127).
                switch progress.targets?.now {
                case .mac?:
                    text = tr("theme.buildingForThisMac", "Building for this Mac") + percent
                    symbol = "macbook"
                case .iPhone?:
                    text = tr("theme.buildingForTheIphone", "Building for the iPhone") + percent
                    symbol = "iphone"
                case nil:
                    text = tr("common.building", "Building") + percent
                    symbol = "hammer.fill"
                }
                color = Theme.indigo
            } else {
                text = tr("theme.waitingItsTurn", "Waiting its turn")
                color = .secondary
                symbol = "clock.fill"
            }
            return
        }
        // Of no use as it is, whatever else its state says (Crashing.swift).
        if game.crashes, [GameState.due, .upToDate, .notFollowed, .noSource].contains(game.state) {
            text = reasonText(game.onlyMacAppCrashes ? "mac_crashing" : "crashing")
            color = game.onlyMacAppCrashes ? .orange : .red
            symbol = "exclamationmark.triangle.fill"
            return
        }
        switch game.state {
        case .due:
            let own = game.changeCounts?.own ?? 0
            if game.reasons == ["new"] {
                text = tr("common.neverBuilt", "Never built")
            } else if game.dueForMacAppAlone {
                // Its IPA up to date, its app for this Mac to build.
                text = tr("theme.toBuildForThisMac", "To build for this Mac")
                color = .orange
                symbol = "macbook"
                return
            } else if own > 0 {
                text = (own == 1 ? trf("theme.improvedChanges.one", "Improved: %@ change", "\(own)") : trf("theme.improvedChanges", "Improved: %@ changes", "\(own)"))
            } else {
                text = tr("common.toRebuild", "To rebuild")
            }
            color = .orange
            symbol = "sparkles"
        case .upToDate where game.mac?.failed == true:
            // Its IPA up to date, its Mac app failed at this nxnative commit.
            text = tr("theme.macAppFailed", "Mac app failed")
            color = .orange
            symbol = "exclamationmark.triangle.fill"
        case .upToDate:
            text = tr("common.upToDate", "Up to date")
            color = .green
            symbol = "checkmark.circle.fill"
        case .failed:
            text = tr("theme.buildFailed", "Build failed")
            color = .red
            symbol = "exclamationmark.triangle.fill"
        case .damaged:
            // Its NUP, read whole before its build: not built until it changes.
            text = tr("theme.damagedFile", "Damaged file")
            color = .red
            symbol = "exclamationmark.triangle.fill"
        case .notFollowed:
            text = tr("theme.notFollowed", "Not followed")
            color = .secondary
            symbol = "pause.circle.fill"
        case .noProfile:
            text = tr("theme.noNxnativeProfile", "No nxnative profile")
            color = .secondary
            symbol = "questionmark.circle.fill"
        case .noSource:
            text = tr("theme.ipaOnly", "IPA only")
            color = .teal
            symbol = "shippingbox.fill"
        case .building:
            text = tr("common.building", "Building")
            color = Theme.indigo
            symbol = "hammer.fill"
        case .queued:
            text = tr("theme.waitingItsTurn", "Waiting its turn")
            color = .secondary
            symbol = "clock.fill"
        case .unknown:
            text = "—"
            color = .secondary
            symbol = "circle"
        }
    }
}

/// A reason a game is due, in the player's words.
func reasonText(_ reason: String) -> String {
    switch reason {
    case "new": return tr("common.neverBuilt", "Never built")
    case "missing": return tr("theme.itsIpaIsMissing", "Its IPA is missing")
    case "source": return tr("theme.newFilesInItsFolder", "New files in its folder")
    case "profile": return tr("theme.nxnativeChangedItsProfile", "nxnative changed its profile")
    case "named": return tr("theme.fixOfNxnativeNamesIt", "A fix of nxnative names it")
    case "shared": return tr("theme.nxnativesSharedCodeChanged", "nxnative’s shared code changed")
    case "toolchain": return tr("theme.xcodeChanged", "Xcode changed")
    case "unknown_base": return tr("theme.builtFromACommitMain", "Built from a commit main no longer has")
    case "crashing": return tr("theme.crashesAsItStarts", "Crashes as it starts")
    case "mac_crashing": return tr("theme.macAppCrashes", "Mac app crashes")
    case "engine": return tr("theme.builtFromAnotherNxnativeThan", "Built from another nxnative than the one for this iPhone")
    case "damaged": return tr("theme.damagedFileCopyTheGame", "Damaged file: copy the game again or make its NUP again")
    case "failed_here": return tr("theme.failedAtThisCommitOf", "Failed at this commit of nxnative")
    case "up_to_date": return tr("common.upToDate", "Up to date")
    case "forced": return tr("theme.askedFor", "Asked for")
    case "not_selected": return tr("theme.notFollowedRebuiltOnlyWhen", "Not followed: rebuilt only when asked")
    case "no_profile": return tr("theme.nxnativeHasNoProfileFor", "nxnative has no profile for it yet: built once it has one")
    case "no_source": return tr("theme.itsDumpIsNotIn", "Its dump is not in the sources folder: its IPA is shown, and rebuilt once the dump is back")
    case "mac_new": return tr("theme.notOnThisMacYet", "Not on this Mac yet: its Mac app is built")
    case "mac_missing": return tr("theme.itsMacAppIsMissing", "Its Mac app is missing")
    case "mac_behind": return tr("theme.itsMacAppIsOlder", "Its Mac app is older than its IPA")
    case "no_platform": return tr("theme.builtNeitherForTheIphone", "Built neither for the iPhone nor for this Mac: turn one of the two on below")
    default: return reason
    }
}

/// A reason a game is due, with how many of nxnative's commits it comes
/// from: never a commit's own words, which are English and long (the
/// sheet lists the commits below).
func whyText(_ reason: String, counts: ChangeCounts?) -> String {
    switch reason {
    case "profile":
        let count = counts?.profile ?? 0
        guard count > 1 else { return reasonText(reason) }
        return trf("theme.nxnativeChangedItsProfileCommits", "nxnative changed its profile (%@ commits)", "\(count)")
    case "named":
        let count = counts?.named ?? 0
        guard count > 1 else { return reasonText(reason) }
        return trf("theme.fixesOfNxnativeNameIt", "%@ fixes of nxnative name it", "\(count)")
    case "shared":
        let count = counts?.shared ?? 0
        guard count > 1 else { return reasonText(reason) }
        return trf("theme.nxnativesSharedCodeChangedCommits", "nxnative’s shared code changed (%@ commits)", "\(count)")
    default:
        return reasonText(reason)
    }
}

/// A commit's kind, as a small label.
func changeKindText(_ kind: String) -> String {
    switch kind {
    case "profile": return tr("theme.profile", "Profile")
    case "named": return tr("theme.fix", "Fix")
    default: return tr("theme.shared", "Shared")
    }
}

/// A batch step's name, in the player's words: ON_IPHONE, as an iPhone
/// shows it, which names "the Mac", not "this Mac". What the build makes,
/// the iPhone's IPA, this Mac's app or both, its own line says (TargetLabel).
func stageText(_ stage: String?, onIPhone: Bool = false) -> String {
    if onIPhone, let mac = macStageOnIPhone(stage ?? "") { return mac }
    switch stage ?? "" {
    case "": return tr("theme.gettingReady", "Getting ready")
    case "unpack": return tr("theme.unpackingTheGame", "Unpacking the game")
    case "extract": return tr("theme.extractingTheGame", "Extracting the game")
    case "shaders", "shader": return tr("theme.compilingShadersForTheIphone", "Compiling shaders for the iPhone")
    case "build", "xcode": return tr("theme.buildingTheApp", "Building the app")
    case "pack", "package", "ipa": return tr("theme.packingTheIpa", "Packing the IPA")
    case "deliver": return tr("theme.copyingToTheGamesFolder", "Copying to the games folder")
    // Its app for this Mac (nxnative's --platform mac-app, then macapps.py).
    case "Mac shaders": return tr("theme.compilingShadersForThisMac", "Compiling shaders for this Mac")
    case "Mac host": return tr("theme.buildingTheGameForThis", "Building the game for this Mac")
    case "Pipeline prebuild", "Pipeline archive", "Prewarm pipelines":
        return tr("theme.preparingItsGraphicsForThis", "Preparing its graphics for this Mac")
    case "Mac app": return tr("theme.packingTheMacApp", "Packing the Mac app")
    case "mac_deliver": return tr("theme.puttingTheAppOnThis", "Putting the app on this Mac")
    default: return stage ?? ""
    }
}

/// The steps of its app for the Mac whose words name this Mac, as an iPhone
/// shows them: "the Mac".
private func macStageOnIPhone(_ stage: String) -> String? {
    switch stage {
    case "Mac shaders": return tr("theme.compilingShadersForTheMac", "Compiling shaders for the Mac")
    case "Mac host": return tr("theme.buildingTheGameForThe", "Building the game for the Mac")
    case "Pipeline prebuild", "Pipeline archive", "Prewarm pipelines":
        return tr("theme.preparingItsGraphicsForThe", "Preparing its graphics for the Mac")
    case "mac_deliver": return tr("theme.puttingTheAppOnThe", "Putting the app on the Mac")
    default: return nil
    }
}

/// What a build makes, the iPhone's IPA, this Mac's app or both, and the
/// part it makes now, in this window's words (decision 127): on the
/// activity page, the queue, a game's sheet and the menu bar.
struct TargetLabel: View {
    let targets: CartoucheBuildTargets

    var body: some View {
        Label(targetText(targets.line), systemImage: targetSymbol(targets.line))
    }
}

func targetText(_ line: CartoucheBuildTargets.Line) -> String {
    switch line {
    case .iPhone: return tr("theme.forTheIphone", "For the iPhone")
    case .mac: return tr("theme.forThisMac", "For this Mac")
    case .both: return tr("theme.forTheIphoneAndThis", "For the iPhone and this Mac")
    case .iPhoneThenMac: return tr("theme.forTheIphoneThenThis", "For the iPhone, then this Mac")
    case .macAfterIPhone: return tr("theme.doneForTheIphoneNow", "Done for the iPhone, now for this Mac")
    }
}

func targetSymbol(_ line: CartoucheBuildTargets.Line) -> String {
    switch line {
    case .iPhone, .iPhoneThenMac: return "iphone"
    case .mac, .macAfterIPhone: return "macbook"
    case .both: return "macbook.and.iphone"
    }
}
