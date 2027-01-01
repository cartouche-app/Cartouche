//
//  CartoucheTextCloud.swift
//  Cartouche
//
//  The words of Cartouche Cloud (CartoucheCloudPage.swift,
//  CartoucheCloudLink.swift, CartoucheCloud.swift), in Cartouche.xcstrings
//  with the others (CartoucheText.swift), which says the few the console
//  shares with the Mac: a game built, in the library and on its sheet. What
//  the platform says in codes, Cartouche says in the words the site's pages
//  say it in (build.cartouche.cloud), and a price as the site writes it, in
//  dollars: "$2.50", "2,50 $".
//
//  The iPhone's alone, as Cartouche Cloud is.
//

import Foundation

extension CartoucheText {
    // MARK: System

    static var cloudNotLinked: String { s("cloud.state.notLinked", "Not linked") }
    static var cloudLinked: String { s("cloud.state.linked", "Linked") }
    static var cloudUnderWay: String { s("cloud.state.underWay", "Building") }
    static func cloudBuiltCount(_ count: Int) -> String {
        count == 1 ? s("cloud.state.built.one", "1 game to install") : f("cloud.state.built", "%lld games to install", count)
    }

    // MARK: What it is

    static var cloudHeadline: String { s("cloud.headline", "Your game, built for you, without a Mac.") }
    static var cloudIntro: String { s("cloud.intro", "Cartouche Cloud takes a game you own, builds it on a Mac in the cloud, and gives you back the app Cartouche installs on your iPhone. It provides no game: you send your own copy from a computer, on its site, and it is built for you alone.") }
    /// What a build costs (CartoucheCloudService.costs), as the site's
    /// first page says it: from the cheapest to the dearest, by the size of
    /// the game; or the one price of a platform that says one.
    static func cloudPrice(_ prices: CartoucheCloudPrices) -> String {
        let (from, to) = (cloudMoney(prices.from), cloudMoney(prices.to))
        if prices.isOnePrice { return f("cloud.price", "%@ per game built, nothing for a build that fails.", from) }
        return f("cloud.prices", "From %1$@ to %2$@ per game built, by its size, nothing for a build that fails.", from, to)
    }
    static var cloudInvitation: String { s("cloud.invitation", "Cartouche Cloud is in a closed trial: for now, only invited players can use it.") }
    static var cloudReaching: String { s("cloud.reaching", "Reaching Cartouche Cloud…") }
    static var cloudSignUp: String { s("cloud.signUp", "Make an account on the site") }
    static var cloudSignIn: String { s("cloud.signIn", "Sign in on the site") }
    static var cloudUnlinkedElsewhere: String { s("cloud.unlinkedElsewhere", "Cartouche Cloud no longer knows this iPhone: it was unlinked on the site, or its account deleted. Link it again with a new code.") }

    /// Why no game is built for now, as the site says it above the games.
    static func cloudIdle(_ idle: CartoucheCloudIdle) -> String {
        switch idle {
        case .paused: return s("cloud.idle.paused", "Builds are paused for now: the games in the queue wait.")
        case .unset: return s("cloud.idle.unset", "This copy of Cartouche Cloud builds no game yet: a game you send waits in the queue.")
        case .late: return s("cloud.idle.late", "No Mac is available to build for now: the games in the queue keep their place, and the first Mac back takes them.")
        case .stopped: return s("cloud.idle.stopped", "Builds are stopped for now: no Mac can be started. The games in the queue wait, at their place.")
        case .failing: return s("cloud.idle.failing", "The last builds failed because of Cartouche Cloud’s Macs, not of the games. A game you send now may fail the same way: nothing is then taken from your credits.")
        }
    }

    // MARK: Linking this iPhone

    static var cloudLinkHeader: String { s("cloud.link.header", "Link this iPhone") }
    static var cloudCodePlaceholder: String { s("cloud.code.placeholder", "Code from the site") }
    static var cloudLink: String { s("cloud.link", "Link") }
    static var cloudGetCode: String { s("cloud.getCode", "Get a code on the site") }
    static var cloudLinkFooter: String { s("cloud.link.footer", "On the site, Link Cartouche on your account’s page gives a code valid ten minutes: type it here. Opened on this iPhone, that page fills it in for you with Open in Cartouche.") }

    /// Why the platform said no, or could not be heard: to a code, to the
    /// account's games, to an IPA, or to Unlink.
    static func cloudRefused(_ kind: CartoucheCloudError.Kind) -> String {
        switch kind {
        case .code: return s("cloud.refused.code", "This code links nothing: it may be mistyped, past its ten minutes, or used already. Your account’s page gives another.")
        case .full: return s("cloud.refused.full", "Your account has as many devices linked as it can: unlink one on its page, then try again.")
        case .unlinked: return s("cloud.refused.unlinked", "This iPhone is no longer linked to your Cartouche Cloud account: link it again in System › Cartouche Cloud.")
        case .missing: return s("cloud.refused.missing", "Cartouche Cloud no longer has this game: it deletes a game two days after building it.")
        case .storage: return s("cloud.refused.storage", "Cartouche Cloud cannot hand out its games for now: try again later.")
        case .expired: return s("cloud.refused.expired", "The download address of this game expired: install it again.")
        case .offline: return s("cloud.refused.offline", "This iPhone is offline: connect it to the internet, then try again.")
        case .network: return s("cloud.refused.network", "Cartouche Cloud could not be reached: try again in a moment.")
        case .server: return s("cloud.refused.server", "Cartouche Cloud did not answer as expected: try again in a moment.")
        }
    }

    // MARK: The account

    static var cloudAccountHeader: String { s("cloud.account.header", "Your account") }
    static var cloudCredits: String { s("cloud.credits", "Credits") }
    static func cloudHeld(_ held: String, _ available: String) -> String {
        f("cloud.credits.held", "%1$@ of them are held for your games under way: you have %2$@ left to send others.", held, available)
    }
    /// What a build costs (CartoucheCloudCredits.costs), and what becomes
    /// of its price, as the site's games page says them.
    static func cloudPriceFooter(_ prices: CartoucheCloudPrices) -> String {
        let (from, to) = (cloudMoney(prices.from), cloudMoney(prices.to))
        if prices.isOnePrice {
            return f("cloud.price.footer", "A build costs %@: held while it runs, taken if it succeeds, given back otherwise.", from)
        }
        return f("cloud.prices.footer", "A build costs from %1$@ to %2$@, by the size of its game. Its price is held while it runs, taken if it succeeds, and given back otherwise.", from, to)
    }

    /// CENTS of a dollar, as the site writes them: "$2.50", "2,50 $".
    static func cloudMoney(_ cents: Int) -> String {
        let amount = (Double(cents.magnitude) / 100).formatted(.number.precision(.fractionLength(2)).locale(locale))
        return (cents < 0 ? "−" : "") + f("cloud.dollars", "$%@", amount)
    }

    // MARK: The account's games

    static var cloudGamesHeader: String { s("cloud.games.header", "Your games") }
    static var cloudGamesReading: String { s("cloud.games.reading", "Reading your games…") }
    static var cloudGamesNone: String { s("cloud.games.none", "You have sent no game yet: send one from a computer, on the site.") }
    static var cloudGamesFooter: String { s("cloud.games.footer", "You get an email as soon as a game is built, and it shows in your library: install it from there or from here.") }
    static var cloudGameInstall: String { s("cloud.game.install", "Install") }
    static var cloudGameOnIPhone: String { s("cloud.game.onIPhone", "On this iPhone") }

    /// Where a game is, in a word or two, as the site's list says it.
    static func cloudGameState(_ state: CartoucheCloudGame.State) -> String {
        switch state {
        case .open: return s("cloud.game.state.open", "Sending")
        case .queued: return s("cloud.game.state.queued", "In the queue")
        case .building: return s("cloud.game.state.building", "Being built")
        case .built: return s("cloud.game.state.built", "Built")
        case .failed: return s("cloud.game.state.failed", "Not built")
        case .other: return s("cloud.game.state.other", "On the site")
        }
    }

    static func cloudGameOpen(_ moment: String) -> String { f("cloud.game.open", "Give the same file again on the site before %@ to go on sending it.", moment) }
    static func cloudGamePlace(_ place: Int) -> String { f("cloud.game.place", "Place %lld in the queue.", place) }
    static func cloudGameWaits(_ moment: String) -> String { f("cloud.game.waits", "It waits for a Mac until %@ at the latest. If none takes it by then, it is not built, and nothing is taken from your credits.", moment) }
    static var cloudGameBehind: String { s("cloud.game.behind", "It is built after your game being built now: one build at a time for an account.") }
    static func cloudGameUsual(_ time: String) -> String { f("cloud.game.usual", "A build of this game usually takes about %@.", time) }
    static func cloudGameLeft(_ time: String) -> String { f("cloud.game.left", "About %@ to go.", time) }
    static var cloudGameLonger: String { s("cloud.game.longer", "It is taking longer than usual.") }
    static func cloudGameKept(_ moment: String) -> String { f("cloud.game.kept", "Kept until %@, then deleted.", moment) }
    static var cloudGameElsewhere: String { s("cloud.game.elsewhere", "Cartouche does not know this state yet: the site says where the game is.") }

    /// The step of a build, as the track names it, from 0
    /// (CartoucheCloud.trackSteps).
    static func cloudTrackStep(_ number: Int, _ count: Int, _ name: String) -> String {
        f("cloud.track.step", "Step %1$lld of %2$lld · %3$@", number, count, name)
    }
    static func cloudTrackName(_ stage: Int) -> String {
        switch stage {
        case ...0: return s("cloud.track.wait", "Waiting")
        case 1: return s("cloud.track.ready", "Getting ready")
        case 2: return s("cloud.track.fetch", "Fetching")
        case 3: return s("cloud.track.unpack", "Unpacking")
        case 4: return s("cloud.track.build", "Building")
        default: return s("cloud.track.back", "Sending back")
        }
    }

    /// The phases of the build of the game itself, under the track, as the
    /// site's list names them.
    static var cloudPhasesHeader: String { s("cloud.phases.header", "Where the build is") }
    static func cloudPhaseName(_ phase: CartoucheCloudPhase) -> String {
        switch phase {
        case .files: return s("cloud.phase.files", "Preparing the game’s files")
        case .shaders: return s("cloud.phase.shaders", "Compiling shaders for the iPhone")
        case .app: return s("cloud.phase.app", "Building the app")
        case .ipa: return s("cloud.phase.ipa", "Packing the IPA")
        }
    }
    static func cloudPhaseLeft(_ time: String) -> String { f("cloud.phase.left", "about %@ left", time) }
    static func cloudPhaseQuiet(_ time: String) -> String { f("cloud.phase.quiet", "The Mac last said where it is %@ ago.", time) }
    /// What a phase is, for who listens to the page.
    static func cloudPhaseSaid(_ at: CartoucheCloudPhaseMark.At, _ name: String) -> String {
        switch at {
        case .done: return f("cloud.phase.done", "Done: %@", name)
        case .now: return f("cloud.phase.now", "Under way: %@", name)
        case .next: return f("cloud.phase.next", "Next: %@", name)
        }
    }

    /// What the player of a game that failed reads of it, NAME its name, as
    /// the site's page of their games says it (CartoucheCloudGame.told):
    /// what to do instead, when the platform knows; otherwise why, and what
    /// the build ended with, quoted.
    static func cloudTold(_ told: CartoucheCloudTold, name: String) -> [String] {
        switch told {
        case let .bits(program, versions):
            let what = program == 0 ? f("cloud.advice.bits.base", "The base game of %@", name) : "\(name) v\(program)"
            let instead: String
            if versions.isEmpty {
                instead = s("cloud.advice.bits.any", "Send the game again with a 64-bit update, if it has one.")
            } else if program == 0 {
                instead = f("cloud.advice.bits.update", "Send the game again with its update: nxnative’s profile of it is made for %@.", versions)
            } else {
                instead = f("cloud.advice.bits.newer", "Send the game again with a newer update: nxnative’s profile of it is made for %@.", versions)
            }
            return [f("cloud.advice.bits", "%1$@ is a 32-bit program, which nxnative cannot port: Apple’s chips run no 32-bit ARM code. %2$@", what, instead)]
        case .damaged:
            return [s("cloud.advice.damaged", "Some of the files you sent are damaged: nxnative does not build from them, as the game would not run well. Copy the game again from your console, then send it again.")]
        case let .tables(versions):
            if versions.isEmpty {
                return [s("cloud.advice.tables.any", "nxnative reads this game’s shaders otherwise than its profile says: either nxnative changed how it reads them, which one of its next versions will mend, or the files you sent are not a version its profile is made for.")]
            }
            return [f("cloud.advice.tables", "nxnative reads this game’s shaders otherwise than its profile says: either nxnative changed how it reads them, which one of its next versions will mend, or the files you sent are not a version its profile is made for (%@).", versions)]
        case let .cause(cause, error):
            guard let error else { return [cloudCause(cause)] }
            return [cloudCause(cause), f("cloud.error", "The build’s last error: “%@”", error)]
        }
    }

    /// Why a game was not built, by the platform's code: a code this
    /// Cartouche does not know reads as the Mac's, as on the site.
    static func cloudCause(_ cause: String?) -> String {
        switch cause {
        case "unpack": return s("cloud.cause.unpack", "The Mac could not unpack the game you sent. Send it again from your game’s files.")
        case "damaged": return s("cloud.cause.damaged", "Its NUP is damaged: some of its files are not the ones it says it holds, and nxnative would stop on them. Copy the game again from your console, or make its NUP again, then send it again.")
        case "plan": return s("cloud.cause.plan", "Cartouche Cloud cannot build this game as it was sent: its dump may be incomplete, or its version may be one nxnative does not build yet.")
        case "build": return s("cloud.cause.build", "nxnative did not manage to build this game. This happens with some games and some of their versions: it may build after an update of nxnative.")
        case "ipa": return s("cloud.cause.ipa", "The build ended without the app it should have made.")
        case "long": return s("cloud.cause.long", "Its build takes longer than a Mac of Cartouche Cloud may build a game: it was stopped before the end, as another would be. Your game has nothing to do with it.")
        case "late": return s("cloud.cause.late", "Cartouche Cloud did not get to build it before the time it deletes it.")
        case "stopped": return s("cloud.cause.stopped", "Cartouche Cloud stopped this build before its end. Your game has nothing to do with it.")
        default: return s("cloud.cause.mac", "The Mac that was building it stopped before the end. Your game has nothing to do with it.")
        }
    }

    /// What is left to the player of a build that failed, until MOMENT.
    static func cloudLeft(_ left: String?, _ moment: String) -> String? {
        switch left {
        case "again": return f("cloud.left.again", "You can start the build again on the site until %@.", moment)
        case "mended": return f("cloud.left.mended", "Cartouche Cloud now builds with another version of nxnative: you can start the build again on the site until %@.", moment)
        case "held": return f("cloud.left.held", "What you sent is kept until %@, then deleted.", moment)
        case "over": return f("cloud.left.over", "What you sent is kept until %@, then deleted. To try again, send it again.", moment)
        default: return nil
        }
    }

    // MARK: The site, and Unlink

    static var cloudSiteGames: String { s("cloud.site.games", "Your games on the site") }
    static var cloudSiteAccount: String { s("cloud.site.account", "Your account on the site") }
    static var cloudSiteFooter: String { s("cloud.site.footer", "You send a game from a computer, on the site, where your credits and your account are too.") }
    static var cloudUnlink: String { s("cloud.unlink", "Unlink this iPhone") }
    static var cloudUnlinkQuestion: String { s("cloud.unlink.question", "Unlink this iPhone?") }
    static var cloudUnlinkMessage: String { s("cloud.unlink.message", "Cartouche no longer follows your account’s games here, and your account’s page no longer lists this iPhone. The games installed stay.") }
    static var cloudUnlinkConfirm: String { s("cloud.unlink.confirm", "Unlink") }
    static var cloudUnlinkFooter: String { s("cloud.unlink.footer", "Linked, this iPhone reads your account’s games and fetches those built, nothing more: sending a game, your credits and your account stay on the site.") }

    // MARK: The link of another account's page

    /// Asked as the link of an account's page opens Cartouche while this
    /// iPhone is linked (decision 237).
    static var cloudReplaceQuestion: String { s("cloud.replace.question", "Link this iPhone to another account?") }
    static var cloudReplaceMessage: String { s("cloud.replace.message", "This iPhone is already linked to a Cartouche Cloud account. The link opened would link it to the account of the page it comes from instead, and the account linked now would no longer list this iPhone. Say yes only to a link from your own account’s page. The games installed stay.") }
    static var cloudReplaceConfirm: String { s("cloud.replace.confirm", "Link to the other account") }
    static var cloudReplaceKeep: String { s("cloud.replace.keep", "Keep the current account") }
    static var cloudReplaceLinking: String { s("cloud.replace.linking", "Linking this iPhone to the other account…") }
    /// Under why the platform refused the code of that link.
    static var cloudReplaceKept: String { s("cloud.replace.kept", "This iPhone stays linked to its account.") }
}
