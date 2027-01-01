import XCTest
@testable import CartoucheCore

/// Cartouche Cloud as the app reaches it (CartoucheCloud.swift), against a
/// stand-in for its platform in the test's own process: the app's API as
/// the platform answers it, its games in each state, a code valid ten
/// minutes, once, ten devices at most, and its storage, which serves an IPA
/// a part at a time at an address that lasts a quarter of an hour of the
/// stand-in's clock.
final class CartoucheCloudTests: XCTestCase {
    private var client: CartoucheCloudClient!

    override func setUp() {
        super.setUp()
        CartoucheCloudStandIn.reset()
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [CartoucheCloudStandIn.self]
        client = CartoucheCloudClient(platform: CartoucheCloudStandIn.platform,
                                      session: CartoucheCloudClient.makeSession(configuration))
    }

    private var standIn: CartoucheCloudStandIn.State { CartoucheCloudStandIn.state }

    /// Links a device with a code the account's page gave: its token.
    private func linked() async throws -> String {
        let code = standIn.offer()
        return try await client.link(code: code).token
    }

    // MARK: The code

    func testTakesTheCodeAsTheAccountsPageShowsItOrAsTyped() {
        for text in ["ABCD-EFGH", "abcd-efgh", " ABCD EFGH ", "ABCDEFGH", "abCD efGH\n"] {
            XCTAssertEqual(CartoucheCloudCode.typed(text), "ABCDEFGH", text)
        }
        XCTAssertEqual(CartoucheCloudCode.typed("2345-6789"), "23456789")
        // 0, O, 1 and I are none of its letters; nor is anything but eight.
        for text in ["ABCD-EFG0", "ABCD-EFGO", "ABCD-EFG1", "ABCD-EFGI", "ABCD-EFG", "ABCD-EFGHJ", "", "ABCD_EFGH",
                     "ÀBCD-EFGH", String(repeating: " ", count: 30) + "ABCDEFGH"] {
            XCTAssertNil(CartoucheCloudCode.typed(text), text)
        }
        XCTAssertEqual(CartoucheCloudCode.grouped("ABCDEFGH"), "ABCD-EFGH")
    }

    func testTheFieldKeepsTheCodesOwnLettersAsTheyAreTyped() {
        XCTAssertEqual(CartoucheCloudCode.entered("abcd-"), "ABCD")
        XCTAssertEqual(CartoucheCloudCode.entered("ABCD-EFGH-JK"), "ABCDEFGH")
        XCTAssertEqual(CartoucheCloudCode.entered("a0b1c O I d"), "ABCD")
        XCTAssertEqual(CartoucheCloudCode.entered(""), "")
    }

    func testReadsTheCodeOfTheLinkTheAccountsPageOpens() throws {
        let link = try XCTUnwrap(URL(string: "cartouche://cloud/link?code=ABCDEFGH"))
        XCTAssertEqual(CartoucheCloudCode.linked(link), "ABCDEFGH")
        XCTAssertEqual(CartoucheCloudCode.linked(try XCTUnwrap(URL(string: "cartouche://CLOUD/link?code=abcd-efgh"))), "ABCDEFGH")
        for text in ["cartouche://cloud/link?code=ABCDEFG0", "cartouche://cloud/link", "cartouche://cloud/unlink?code=ABCDEFGH",
                     "cartouche://games/link?code=ABCDEFGH", "cartouche://livecontainer-launch?bundle-name=x",
                     "file:///cloud/link?code=ABCDEFGH"] {
            XCTAssertNil(CartoucheCloudCode.linked(try XCTUnwrap(URL(string: text))), text)
        }
    }

    func testTheLinkOfAnAccountsPageAsksBeforeItReplacesTheAccountLinked() throws {
        let link = try XCTUnwrap(URL(string: "cartouche://cloud/link?code=abcd-efgh"))
        // Not linked yet: at once, as the player's own page opened it.
        XCTAssertEqual(CartoucheCloudOpening(link, linked: false), .link("ABCDEFGH"))
        // Linked: anyone's link would take the iPhone from its account.
        XCTAssertEqual(CartoucheCloudOpening(link, linked: true), .ask("ABCDEFGH"))
        for text in ["cartouche://cloud/link?code=ABCDEFG0", "cartouche://cloud/unlink?code=ABCDEFGH",
                     "file:///cloud/link?code=ABCDEFGH"] {
            let url = try XCTUnwrap(URL(string: text))
            XCTAssertNil(CartoucheCloudOpening(url, linked: false), text)
            XCTAssertNil(CartoucheCloudOpening(url, linked: true), text)
        }
    }

    // MARK: Anyone's question

    func testAsksTheServiceWithoutAToken() async throws {
        let service = try await client.service()
        XCTAssertEqual(service, CartoucheCloudService(signup: .invitation, idle: nil, price: 250,
                                                      prices: CartoucheCloudPrices(from: 150, to: 500)))
        standIn.service = #"{"signup":"open","idle":"paused","price":300}"#
        let open = try await client.service()
        XCTAssertEqual(open, CartoucheCloudService(signup: .open, idle: .paused, price: 300))
        // Words this Cartouche does not know.
        standIn.service = #"{"signup":"waitlist","idle":"moving","price":250,"more":1}"#
        let newer = try await client.service()
        XCTAssertEqual(newer, CartoucheCloudService(signup: .invitation, idle: .paused, price: 250))
        let asked = standIn.requests.filter { $0.path == "/api/app/service" }
        XCTAssertEqual(asked.count, 3)
        XCTAssertTrue(asked.allSatisfy { $0.method == "GET" && $0.authorization == nil })
    }

    // MARK: The state of the service

    /// What the platform says of its state, and the word IDLE its answers
    /// keep for the versions of Cartouche from before it said one.
    private func says(_ state: String?, _ why: String? = nil, idle: String? = nil) {
        let quoted = { (word: String?) in word.map { "\"\($0)\"" } ?? "null" }
        let said = state.map { #","service":{"state":"\#($0)","why":\#(quoted(why))}"# } ?? ""
        standIn.service = #"{"signup":"open","idle":\#(quoted(idle)),"price":250\#(said)}"#
        standIn.idle = idle
        standIn.standing = state.map { ["state": $0, "why": why ?? NSNull()] }
    }

    /// Why no game is built for now (decision 274), to an iPhone linked or
    /// not: a service that is late, stopped, and why, or on.
    func testSaysWhyNoGameIsBuiltForNow() async throws {
        let token = try await linked()
        func standstill(_ state: String?, _ why: String? = nil, idle: String? = nil,
                        line: UInt = #line) async throws -> CartoucheCloudIdle? {
            says(state, why, idle: idle)
            let anyone = try await client.service().standstill
            let account = try await client.account(token: token).standstill
            XCTAssertEqual(anyone, account, line: line)
            return account
        }
        // As the platform answers, the word for earlier versions beside it.
        for (state, why, idle, expected) in [
            ("on", nil, nil, nil), ("late", nil, nil, .late), ("stopped", nil, "paused", .stopped),
            ("stopped", "paused", "paused", .paused), ("stopped", "unset", "unset", .unset),
            ("stopped", "failing", nil, .failing),
        ] as [(String, String?, String?, CartoucheCloudIdle?)] {
            let said = try await standstill(state, why, idle: idle)
            XCTAssertEqual(said, expected, "\(state) \(why ?? "")")
        }
        // A reason, then a state, this Cartouche does not know.
        let moved = try await standstill("stopped", "moving", idle: "paused")
        XCTAssertEqual(moved, .stopped)
        let newer = try await standstill("resting", "spring", idle: "paused")
        XCTAssertNil(newer)
        // A platform from before it said its state.
        for (idle, expected) in [(nil, nil), ("paused", .paused), ("unset", .unset)] as [(String?, CartoucheCloudIdle?)] {
            let said = try await standstill(nil, idle: idle)
            XCTAssertEqual(said, expected, idle ?? "null")
        }
    }

    /// A game in the queue says until when it may wait for a Mac while none
    /// takes it, and only then: what until means of a game that failed is
    /// another thing.
    func testAGameInTheQueueSaysUntilWhenItWaitsForAMac() throws {
        let until = CartoucheCloudStandIn.moment("2026-11-19T06:00:00Z")
        func game(_ said: [String: Any]) throws -> CartoucheCloudGame {
            let words: [String: Any] = ["id": String(repeating: "a", count: 32), "title": "0100152000022000",
                                        "name": "Mario Kart 8 Deluxe", "price": 250, "expires_at": "2026-11-19T12:00:00Z"]
            return try CartoucheCloudClient.decoder.decode(
                CartoucheCloudGame.self, from: JSONSerialization.data(withJSONObject: words.merging(said) { $1 }))
        }
        let moment = "2026-11-19T06:00:00Z"
        XCTAssertEqual(try game(["state": "queued", "behind": false, "place": 1, "until": moment]).waitsUntil, until)
        // Its turn comes by itself, or after its account's own build; or a
        // platform from before it said so.
        XCTAssertNil(try game(["state": "queued", "behind": false, "place": 1, "until": NSNull()]).waitsUntil)
        XCTAssertNil(try game(["state": "queued", "behind": true, "place": NSNull(), "until": NSNull()]).waitsUntil)
        XCTAssertNil(try game(["state": "queued", "behind": false, "place": 1]).waitsUntil)
        XCTAssertNil(try game(["state": "building", "step": "build"]).waitsUntil)
        XCTAssertNil(try game(["state": "failed", "cause": "mac", "left": "again", "until": moment]).waitsUntil)
    }

    /// System says that the account's games are in the queue, and not that
    /// one is being built, while none is and no Mac takes them.
    func testTheAccountWaitsWhileNoMacTakesItsGames() async throws {
        says("late")
        var account = try await client.account(token: try await linked())
        let (queued, building, built, failed, open) =
            (account.games[0], account.games[1], account.games[2], account.games[3], account.games[4])
        for (games, waits) in [([queued], true), ([queued, built, failed], true), ([queued, building], false),
                               ([queued, open], false), ([built, failed], false), ([], false)] {
            account.games = games
            XCTAssertEqual(account.isWaiting, waits, "\(games.map(\.state))")
        }
        // Its turn comes: the service builds.
        account.games = [queued]
        account.state = CartoucheCloudState(state: "on")
        XCTAssertFalse(account.isWaiting)
        XCTAssertTrue(account.isBusy)
    }

    // MARK: What a build costs

    /// Since prices went by the size of the game (4 December 2026), the
    /// platform says what a build costs from the cheapest to the dearest,
    /// $1.50 to $5.00, beside what most cost, $2.50, the one price the
    /// versions of Cartouche from before read: to anyone, and to a device
    /// with its account's credits.
    func testSaysWhatABuildCostsFromTheCheapestToTheDearest() async throws {
        let service = try await client.service()
        XCTAssertEqual(service.price, 250)
        XCTAssertEqual(service.costs, CartoucheCloudPrices(from: 150, to: 500))
        XCTAssertFalse(service.costs.isOnePrice)
        let account = try await client.account(token: try await linked())
        XCTAssertEqual(account.credits.price, 250)
        XCTAssertEqual(account.credits.costs, CartoucheCloudPrices(from: 150, to: 500))
        XCTAssertFalse(account.credits.costs.isOnePrice)
    }

    /// A platform from before prices went by size says one price: a build
    /// costs it, as Cartouche said until then; and the account it was read
    /// of, kept as it was, says it too.
    func testAPlatformThatSaysOnePriceIsTakenAtItsWord() async throws {
        standIn.service = #"{"signup":"invitation","idle":null,"price":250}"#
        let service = try await client.service()
        XCTAssertNil(service.prices)
        XCTAssertEqual(service.costs, CartoucheCloudPrices(from: 250, to: 250))
        XCTAssertTrue(service.costs.isOnePrice)
        let kept = #"{"balance":1250,"held":250,"available":1000,"price":250}"#
        let credits = try CartoucheCloudClient.decoder.decode(CartoucheCloudCredits.self, from: Data(kept.utf8))
        XCTAssertNil(credits.prices)
        XCTAssertEqual(credits.costs, CartoucheCloudPrices(from: 250, to: 250))
        // The same price from the cheapest to the dearest is one price too.
        XCTAssertTrue(CartoucheCloudPrices.said(CartoucheCloudPrices(from: 300, to: 300), or: 250).isOnePrice)
        XCTAssertEqual(CartoucheCloudPrices.said(nil, or: 300), CartoucheCloudPrices(from: 300, to: 300))
    }

    // MARK: Linking

    func testLinksWithACodeOnce() async throws {
        let code = standIn.offer()
        let linked = try await client.link(code: code)
        XCTAssertEqual(linked.token.count, 43)
        XCTAssertNotNil(standIn.devices[linked.token])
        let sent = try XCTUnwrap(standIn.requests.last)
        XCTAssertEqual(sent.method, "POST")
        XCTAssertNil(sent.authorization)
        XCTAssertEqual(sent.body as? [String: String], ["code": code])
        // A code is good once; a wrong one says no more.
        await assertRefused(.code) { _ = try await self.client.link(code: code) }
        await assertRefused(.code) { _ = try await self.client.link(code: "ABCDEFGH") }
    }

    func testACodeLastsTenMinutes() async throws {
        let code = standIn.offer()
        standIn.forward(10 * 60 + 1)
        await assertRefused(.code) { _ = try await self.client.link(code: code) }
    }

    func testTenDevicesAtMost() async throws {
        for _ in 0..<10 { _ = try await linked() }
        await assertRefused(.full) { _ = try await self.client.link(code: self.standIn.offer()) }
    }

    // MARK: The account's games

    func testReadsTheAccountsGamesInEachState() async throws {
        let token = try await linked()
        let account = try await client.account(token: token)
        XCTAssertEqual(account.credits, CartoucheCloudCredits(balance: 2500, held: 500, available: 2000, price: 250,
                                                              prices: CartoucheCloudPrices(from: 150, to: 500)))
        XCTAssertNil(account.standstill)
        XCTAssertEqual(account.games.map(\.state), [.queued, .building, .built, .failed, .open, .other])
        let (queued, building, built, failed) = (account.games[0], account.games[1], account.games[2], account.games[3])
        XCTAssertEqual(queued.behind, true)
        XCTAssertNil(queued.place)
        XCTAssertEqual(queued.stage, 0)
        XCTAssertEqual(building.stage, 4)
        XCTAssertEqual(building.step, "build")
        XCTAssertEqual(building.usual, 2700)
        XCTAssertEqual(building.launchedAt, CartoucheCloudStandIn.moment("2026-11-17T12:01:00Z"))
        // And where the build of the game itself is, as the Mac said it.
        XCTAssertEqual(building.currentPhase, .shaders)
        XCTAssertEqual(building.phasedAt, CartoucheCloudStandIn.moment("2026-11-17T12:02:00Z"))
        XCTAssertEqual(building.phaseDone, 0.42)
        XCTAssertEqual(building.phaseLeft, 1500)
        XCTAssertEqual(building.reportedAt, CartoucheCloudStandIn.moment("2026-11-17T12:03:00Z"))
        XCTAssertEqual(building.phases, ["files": 60])
        XCTAssertNil(queued.currentPhase)
        XCTAssertEqual(built.bytes, UInt64(CartoucheCloudStandIn.ipa.count))
        XCTAssertEqual(built.file, "Mario Kart 8 Deluxe [0100152000022000].ipa")
        XCTAssertEqual(built.builtAt, CartoucheCloudStandIn.moment("2026-11-17T12:32:00Z"))
        // Built from nxnative-nobc, for an iPhone 11 to 15: the console
        // installs it on such an iPhone without asking first.
        XCTAssertEqual(built.engine, "nxnative-nobc")
        XCTAssertNil(queued.engine)
        XCTAssertEqual(built.titleId, "0100152000022000")
        XCTAssertEqual([failed.cause, failed.left], ["build", "held"])
        XCTAssertNil(failed.until)
        // Why, and what its build ended with, which the platform quotes.
        XCTAssertEqual(failed.told, .cause("build", error: "shader_split.py exit code 1"))
        XCTAssertNil(built.told)
        XCTAssertTrue(account.isBusy)
        // Only the game built is there to fetch, until it expires.
        XCTAssertEqual(account.built(at: CartoucheCloudStandIn.moment("2026-11-18T12:00:00Z")).map(\.id), [built.id])
        XCTAssertEqual(account.built(at: built.expiresAt).map(\.id), [])
        let sent = try XCTUnwrap(standIn.requests.last)
        XCTAssertEqual([sent.method, sent.path], ["GET", "/api/app/games"])
        XCTAssertEqual(sent.authorization, "Bearer " + token)
    }

    /// How far the account went towards a game, which the game measurements
    /// hear once for each (decision 242): a game sent, one built, one whose
    /// build failed; never which.
    func testSaysHowFarTheAccountWentTowardsAGame() async throws {
        var account = try await client.account(token: try await linked())
        let (queued, built, failed, open) = (account.games[0], account.games[2], account.games[3], account.games[4])
        XCTAssertEqual(account.progress, ["sent", "built", "failed"])
        account.games = []
        XCTAssertEqual(account.progress, [])
        account.games = [open]
        XCTAssertEqual(account.progress, ["sent"])
        account.games = [queued, failed]
        XCTAssertEqual(account.progress, ["sent", "failed"])
        account.games = [built]
        XCTAssertEqual(account.progress, ["sent", "built"])
        // Built once, in a state this Cartouche does not know since: built.
        var words = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(built)) as? [String: Any])
        words["state"] = "gone"
        let since = try JSONDecoder().decode(CartoucheCloudGame.self, from: JSONSerialization.data(withJSONObject: words))
        XCTAssertEqual(since.state, .other)
        account.games = [since]
        XCTAssertEqual(account.progress, ["sent", "built"])
    }

    /// A game built whose title is on this iPhone is installed already: the
    /// page offers no Install for it, and System counts it not among those
    /// to install, whatever the library makes of it.
    func testAGameBuiltWhoseTitleIsOnThisIPhoneIsNotToInstall() async throws {
        let account = try await client.account(token: try await linked())
        let built = account.games[2]
        let now = CartoucheCloudStandIn.moment("2026-11-18T12:00:00Z")
        let other: Set<String> = ["0100A3D008C5C000"]
        XCTAssertEqual(account.toInstall(at: now, installed: other).map(\.id), [built.id])
        XCTAssertTrue(built.isToInstall(at: now, installed: other))
        XCTAssertEqual(account.toInstall(at: now, installed: other.union([built.titleId])).map(\.id), [])
        XCTAssertFalse(built.isToInstall(at: now, installed: [built.titleId]))
        // Still built, and still in the library's list, which leaves the
        // games on this iPhone out by itself.
        XCTAssertTrue(built.isBuilt(at: now))
        XCTAssertEqual(account.toInstall(at: now).map(\.id), [built.id])
        // Not built: nothing to install, installed or not.
        XCTAssertFalse(account.games[0].isToInstall(at: now, installed: []))
    }

    /// At the Mac's build step, the page draws the four phases of the build
    /// of the game itself as the site's list does: those before the current
    /// one done, with how long each took, the current one with how much of
    /// it is done and what is left of it, counted from when the Mac said
    /// it, the others to come; and says since when a Mac that went quiet
    /// said nothing. Nothing of it anywhere else.
    func testThePhasesOfTheBuildOfTheGameItself() async throws {
        let account = try await client.account(token: try await linked())
        let building = account.games[1]
        XCTAssertEqual(building.phaseMarks, [
            CartoucheCloudPhaseMark(phase: .files, at: .done, seconds: 60),
            CartoucheCloudPhaseMark(phase: .shaders, at: .now),
            CartoucheCloudPhaseMark(phase: .app, at: .next),
            CartoucheCloudPhaseMark(phase: .ipa, at: .next),
        ])
        XCTAssertEqual(building.phaseShare, 0.42)
        let reported = try XCTUnwrap(building.reportedAt)
        XCTAssertEqual(building.phaseTimeLeft(at: reported), 1500)
        XCTAssertEqual(building.phaseTimeLeft(at: reported.addingTimeInterval(300)), 1200)
        // A minute at the least, however late the builder is.
        XCTAssertEqual(building.phaseTimeLeft(at: reported.addingTimeInterval(3000)), 60)
        // Ten minutes without a word: the page says so.
        XCTAssertNil(building.quiet(at: reported.addingTimeInterval(599)))
        XCTAssertEqual(building.quiet(at: reported.addingTimeInterval(720)), 720)

        // The last phase: those before it done, with what the Mac said of
        // them; what the builder does not say is not shown.
        var last = building
        last.phase = "ipa"
        last.phaseDone = nil
        last.phaseLeft = nil
        last.phases = ["files": 60, "shaders": 6600, "app": 0]
        XCTAssertEqual(last.phaseMarks, [
            CartoucheCloudPhaseMark(phase: .files, at: .done, seconds: 60),
            CartoucheCloudPhaseMark(phase: .shaders, at: .done, seconds: 6600),
            CartoucheCloudPhaseMark(phase: .app, at: .done),
            CartoucheCloudPhaseMark(phase: .ipa, at: .now),
        ])
        XCTAssertNil(last.phaseShare)
        XCTAssertNil(last.phaseTimeLeft(at: reported))
        // A share out of its bounds is kept in them.
        last.phaseDone = 1.5
        XCTAssertEqual(last.phaseShare, 1)

        // At another step, in another state, or a phase this Cartouche does
        // not know: no phase.
        var other = building
        other.step = "send"
        var unknown = building
        unknown.phase = "linking"
        for game in [other, unknown, account.games[0], account.games[2]] {
            XCTAssertNil(game.currentPhase)
            XCTAssertEqual(game.phaseMarks, [])
            XCTAssertNil(game.phaseShare)
            XCTAssertNil(game.phaseTimeLeft(at: reported))
            XCTAssertNil(game.quiet(at: reported.addingTimeInterval(3600)))
        }
    }

    func testTheTimeLeftOfABuildIsTheUsualTimeSinceItsLaunch() async throws {
        let account = try await client.account(token: try await linked())
        let building = account.games[1]
        let launched = try XCTUnwrap(building.launchedAt)
        XCTAssertEqual(building.timeLeft(at: launched.addingTimeInterval(600)), 2100)
        XCTAssertNil(building.timeLeft(at: launched.addingTimeInterval(2700)))
        XCTAssertNil(account.games[0].timeLeft(at: launched))
    }

    // MARK: A game not built

    /// What the player of a game not built reads of it, as the platform
    /// says it since 6 December 2026, and the site's page of their games
    /// with it: what to do instead, when the platform knows: a version that
    /// is a 32-bit program, which nxnative cannot port, sent again with its
    /// update, or a newer one, those its profile is made for when the
    /// platform knows them; files nxnative found damaged; shaders read
    /// otherwise than the game's profile says. Otherwise its cause, with
    /// what the build ended with when the platform quotes it, as for an
    /// advice this Cartouche does not know. A platform from before says
    /// none of it: the cause reads as it did.
    func testAGameNotBuiltSaysWhatToDoInsteadWhenThePlatformKnows() throws {
        func told(_ fields: [String: Any]) throws -> CartoucheCloudTold? {
            var game: [String: Any] = ["id": "b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1b1", "title": "0100152000022000",
                                       "name": "Mario Kart 8 Deluxe", "state": "failed", "price": 250,
                                       "expires_at": "2026-12-08T15:22:00Z", "cause": "build", "left": "held",
                                       "until": NSNull()]
            game.merge(fields) { _, said in said }
            let data = try JSONSerialization.data(withJSONObject: game)
            return try CartoucheCloudClient.decoder.decode(CartoucheCloudGame.self, from: data).told
        }
        let bits = "0100152000022000 v0 is a 32-bit ARM program (main.npdm: the 64-bit instruction flag is clear)"
        XCTAssertEqual(try told(["advice": "bits", "program": 0, "versions": "4.0.0, 4.0.1", "error": bits]),
                       .bits(program: 0, versions: "4.0.0, 4.0.1"))
        XCTAssertEqual(try told(["advice": "bits", "program": 65536, "versions": "4.0.0, 4.0.1", "error": bits]),
                       .bits(program: 65536, versions: "4.0.0, 4.0.1"))
        XCTAssertEqual(try told(["advice": "bits", "program": 0, "versions": "", "error": bits]),
                       .bits(program: 0, versions: ""))
        XCTAssertEqual(try told(["advice": "damaged", "program": NSNull(), "versions": "",
                                 "error": "some files are damaged"]), .damaged)
        XCTAssertEqual(try told(["advice": "tables", "program": NSNull(), "versions": "1.0.2",
                                 "error": "split shader tables differ"]), .tables(versions: "1.0.2"))
        let split = "shader_split.py exit code 1"
        XCTAssertEqual(try told(["advice": NSNull(), "program": NSNull(), "versions": "", "error": split]),
                       .cause("build", error: split))
        XCTAssertEqual(try told(["advice": "unheard", "program": NSNull(), "versions": "", "error": split]),
                       .cause("build", error: split))
        // Nothing quoted of a cause that is not nxnative's: a NUP found
        // damaged before the build, a build longer than a Mac may take.
        XCTAssertEqual(try told(["cause": "damaged", "advice": NSNull(), "program": NSNull(), "versions": "",
                                 "error": NSNull()]), .cause("damaged", error: nil))
        XCTAssertEqual(try told(["cause": "long", "advice": NSNull(), "program": NSNull(), "versions": "",
                                 "error": NSNull()]), .cause("long", error: nil))
        // A platform from before, and an error the build left empty.
        XCTAssertEqual(try told([:]), .cause("build", error: nil))
        XCTAssertEqual(try told(["error": ""]), .cause("build", error: nil))
        // A game that did not fail is told nothing of the kind.
        XCTAssertNil(try told(["state": "built", "advice": "bits", "program": 0]))
    }

    func testKeepsWhatItReadAsItWasRead() async throws {
        says("late")
        let account = try await client.account(token: try await linked())
        XCTAssertEqual(account.standstill, .late)
        let kept = try CartoucheCloudClient.encoder.encode(account)
        XCTAssertEqual(try CartoucheCloudClient.decoder.decode(CartoucheCloudAccount.self, from: kept), account)
    }

    func testATokenThatLinksNothingIsSaidSo() async throws {
        let token = try await linked()
        for wrong in ["", String(repeating: "A", count: 43), token + "x"] {
            await assertRefused(.unlinked) { _ = try await self.client.account(token: wrong) }
        }
        // Unlinked on the site.
        standIn.devices[token] = nil
        await assertRefused(.unlinked) { _ = try await self.client.account(token: token) }
    }

    func testUnlinks() async throws {
        let token = try await linked()
        try await client.unlink(token: token)
        XCTAssertNil(standIn.devices[token])
        await assertRefused(.unlinked) { _ = try await self.client.account(token: token) }
        await assertRefused(.unlinked) { try await self.client.unlink(token: token) }
    }

    // MARK: The IPA

    func testReadsTheIPAWithoutTheToken() async throws {
        let token = try await linked()
        let opened = try await client.openIPA(CartoucheCloudStandIn.builtGame, token: token)
        let ipa = CartoucheCloudStandIn.ipa
        XCTAssertEqual(opened.source.size, UInt64(ipa.count))
        let head = try await opened.source.read(at: 0, count: 100)
        XCTAssertEqual(head, ipa.prefix(100))
        let tail = try await opened.source.read(at: UInt64(ipa.count - 10), count: 100)
        XCTAssertEqual(tail, ipa.suffix(10))
        let whole = try await opened.source.read(at: 0, count: ipa.count)
        XCTAssertEqual(whole, ipa)
        let stored = standIn.requests.filter { $0.host == CartoucheCloudStandIn.storageHost }
        XCTAssertGreaterThan(stored.count, 0)
        XCTAssertTrue(stored.allSatisfy { $0.authorization == nil && $0.range != nil }, "the token goes to the platform alone")
        let asked = try XCTUnwrap(standIn.requests.first { $0.path == "/api/app/ipa" })
        XCTAssertEqual(asked.body as? [String: String], ["id": CartoucheCloudStandIn.builtGame])
        XCTAssertEqual(asked.authorization, "Bearer " + token)
    }

    func testADownloadThatOutlivesItsAddressAsksAnother() async throws {
        let token = try await linked()
        let opened = try await client.openIPA(CartoucheCloudStandIn.builtGame, token: token)
        let ipa = CartoucheCloudStandIn.ipa
        let part = 4 << 20
        var read = try await opened.source.read(at: 0, count: part)
        // A quarter of an hour later, the storage refuses the address: the
        // platform gives another, and the download goes on from there.
        standIn.forward(15 * 60 + 1)
        read += try await opened.source.read(at: UInt64(part), count: ipa.count - part)
        XCTAssertEqual(read, ipa)
        let asked = standIn.requests.filter { $0.path == "/api/app/ipa" }
        XCTAssertEqual(asked.count, 2)
        // The second address goes on with the same download: the platform
        // counts it once.
        XCTAssertEqual(asked[0].body as? [String: String], ["id": CartoucheCloudStandIn.builtGame])
        let again = try XCTUnwrap(asked[1].body as? [String: Any])
        XCTAssertEqual(again["id"] as? String, CartoucheCloudStandIn.builtGame)
        XCTAssertEqual(again["again"] as? Bool, true)
        XCTAssertEqual(standIn.refusedAddresses, 1)
        XCTAssertEqual((opened.source as? CartoucheCloudIPA)?.renewed, 1)
    }

    func testAnAddressAboutToExpireIsGivenUpFirst() async throws {
        let token = try await linked()
        // Addresses that last less than the margin: each part asks for one.
        standIn.addressSeconds = 30
        let opened = try await client.openIPA(CartoucheCloudStandIn.builtGame, token: token)
        let part = 4 << 20
        _ = try await opened.source.read(at: 0, count: part)
        _ = try await opened.source.read(at: UInt64(part), count: part)
        XCTAssertEqual((opened.source as? CartoucheCloudIPA)?.renewed, 2)
        XCTAssertEqual(standIn.refusedAddresses, 0)
    }

    func testAnInstallGoesOnAfterTheNetworkDroppedAsTheSameDownload() async throws {
        let token = try await linked()
        let source = try await client.ipa(CartoucheCloudStandIn.builtGame, token: token, pauses: [0, 0])
        let ipa = CartoucheCloudStandIn.ipa
        let part = 4 << 20
        var read = try await source.read(at: 0, count: part)
        // The network drops: the IPA opens again, and the install reads on
        // from where it stopped.
        standIn.dropsNext = 1
        read += try await source.read(at: UInt64(part), count: ipa.count - part)
        XCTAssertEqual(read, ipa)
        XCTAssertEqual(source.reopened, 1)
        // The platform counts the download once.
        let asked = standIn.requests.filter { $0.path == "/api/app/ipa" }
        XCTAssertEqual(asked.count, 2)
        XCTAssertEqual(asked[0].body as? [String: String], ["id": CartoucheCloudStandIn.builtGame])
        XCTAssertEqual((asked[1].body as? [String: Any])?["again"] as? Bool, true)
    }

    func testAnIPAGoneOrAnotherIsSaidSo() async throws {
        let token = try await linked()
        await assertRefused(.missing) { _ = try await self.client.openIPA(String(repeating: "0", count: 32), token: token) }
        standIn.storage = false
        await assertRefused(.storage) { _ = try await self.client.openIPA(CartoucheCloudStandIn.builtGame, token: token) }
        standIn.storage = true
        let opened = try await client.openIPA(CartoucheCloudStandIn.builtGame, token: token)
        // Built again meanwhile, at another size: the install cannot go on.
        standIn.forward(15 * 60 + 1)
        standIn.ipaBytes = UInt64(CartoucheCloudStandIn.ipa.count + 1)
        do {
            _ = try await opened.source.read(at: 0, count: 4 << 20)
            XCTFail("read another IPA")
        } catch is CartoucheResumingSource.Changed {
        }
    }

    // MARK: The network

    func testNoRedirectionIsFollowed() async throws {
        standIn.redirects = true
        await assertRefused(.server) { _ = try await self.client.service() }
        XCTAssertFalse(standIn.requests.contains { $0.host == "elsewhere.test" })
    }

    func testOfflineIsSaid() async throws {
        standIn.offline = true
        await assertRefused(.offline) { _ = try await self.client.service() }
    }

    func testAnAnswerItCannotReadIsTheServers() async throws {
        standIn.service = "<html>maintenance</html>"
        await assertRefused(.server) { _ = try await self.client.service() }
    }

    private func assertRefused(_ kind: CartoucheCloudError.Kind, file: StaticString = #filePath, line: UInt = #line,
                               _ call: @escaping () async throws -> Void) async {
        do {
            try await call()
            XCTFail("not refused", file: file, line: line)
        } catch let error as CartoucheCloudError {
            XCTAssertEqual(error.kind, kind, file: file, line: line)
        } catch {
            XCTFail("\(error)", file: file, line: line)
        }
    }
}

/// The stand-in for Cartouche Cloud's platform and its storage, answering
/// as the platform does (its API for the app): one account, with a game
/// in each state, and the IPA of the game built.
final class CartoucheCloudStandIn: URLProtocol {
    static let platform = URL(string: "https://cloud.test")!
    static let storageHost = "storage.test"
    static let builtGame = "b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0"
    /// 9 MiB, so that an install reads it in several parts.
    static let ipa: Data = {
        var bytes = [UInt8](repeating: 0, count: 9 << 20)
        var seed: UInt32 = 2_463_534_242
        for index in bytes.indices {
            seed ^= seed << 13
            seed ^= seed >> 17
            seed ^= seed << 5
            bytes[index] = UInt8(truncatingIfNeeded: seed)
        }
        return Data(bytes)
    }()

    static func moment(_ text: String) -> Date {
        ISO8601DateFormatter().date(from: text)!
    }

    /// A request as the stand-in saw it.
    struct Seen {
        let method: String
        let host: String
        let path: String
        let authorization: String?
        let range: String?
        let body: Any?
    }

    final class State: @unchecked Sendable {
        private let lock = NSLock()
        /// Its clock, which the tests move on: the IPA's addresses expire by it.
        var now = Date()
        var service = #"{"signup":"invitation","idle":null,"price":250,"prices":{"from":150,"to":500}}"#
        /// What it tells an account of its state, and the word of a service
        /// that builds nothing for the earlier versions of Cartouche.
        var standing: [String: Any]? = ["state": "on", "why": NSNull()]
        var idle: String?
        var codes: [String: (expires: Date, used: Bool)] = [:]
        /// The iPhones linked, by token: when each was.
        var devices: [String: Date] = [:]
        var addressSeconds: TimeInterval = 15 * 60
        var addresses: [String: Date] = [:]
        var refusedAddresses = 0
        var storage = true
        var redirects = false
        var offline = false
        /// How many of the storage's next answers the network drops.
        var dropsNext = 0
        var ipaBytes = UInt64(CartoucheCloudStandIn.ipa.count)
        private(set) var seen: [Seen] = []

        var requests: [Seen] {
            lock.lock()
            defer { lock.unlock() }
            return seen
        }

        func forward(_ seconds: TimeInterval) {
            now = now.addingTimeInterval(seconds)
        }

        /// A code, as the account's page gives it.
        func offer() -> String {
            let letters = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
            let code = String((0..<8).map { _ in letters.randomElement()! })
            codes[code] = (now.addingTimeInterval(10 * 60), false)
            return code
        }

        func note(_ seen: Seen) {
            lock.lock()
            self.seen.append(seen)
            lock.unlock()
        }
    }

    nonisolated(unsafe) static var state = State()

    static func reset() {
        state = State()
    }

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        let state = Self.state
        let url = request.url!
        let body = Self.body(of: request)
        state.note(Seen(method: request.httpMethod ?? "GET", host: url.host ?? "", path: url.path,
                        authorization: request.value(forHTTPHeaderField: "Authorization"),
                        range: request.value(forHTTPHeaderField: "Range"),
                        body: body.flatMap { try? JSONSerialization.jsonObject(with: $0) }))
        if state.offline {
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        }
        if url.host == Self.storageHost, state.dropsNext > 0 {
            state.dropsNext -= 1
            client?.urlProtocol(self, didFailWithError: URLError(.networkConnectionLost))
            return
        }
        let (status, headers, data) = url.host == Self.storageHost ? stored(url, state) : answer(url, body, state)
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

    private static func body(of request: URLRequest) -> Data? {
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { return nil }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else { break }
            data.append(buffer, count: count)
        }
        return data
    }

    private typealias Answer = (Int, [String: String], Data)

    private func json(_ status: Int, _ object: Any) -> Answer {
        (status, ["Content-Type": "application/json", "Cache-Control": "no-store"],
         (try? JSONSerialization.data(withJSONObject: object)) ?? Data())
    }

    private func answer(_ url: URL, _ body: Data?, _ state: State) -> Answer {
        let method = request.httpMethod ?? "GET"
        if state.redirects {
            return (302, ["Location": "https://elsewhere.test/api/app/service"], Data())
        }
        let sent = body.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
        switch (method, url.path) {
        case ("GET", "/api/app/service"):
            return (200, ["Content-Type": "application/json"], Data(state.service.utf8))
        case ("POST", "/api/app/link"):
            guard let sent else { return json(400, ["error": "body"]) }
            guard let code = sent["code"] as? String, let offered = state.codes[code], !offered.used,
                  offered.expires > state.now else { return json(422, ["error": "code"]) }
            state.codes[code]?.used = true
            guard state.devices.count < 10 else { return json(409, ["error": "full"]) }
            let token = String((0..<43).map { _ in Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_").randomElement()! })
            state.devices[token] = state.now
            return json(200, ["device": String(repeating: "d", count: 32), "token": token])
        case (_, "/api/app/games"), (_, "/api/app/ipa"), (_, "/api/app/unlink"):
            guard let header = request.value(forHTTPHeaderField: "Authorization"), header.hasPrefix("Bearer "),
                  state.devices[String(header.dropFirst(7))] != nil else {
                return (401, ["Content-Type": "application/json", "WWW-Authenticate": #"Bearer realm="Cartouche Cloud""#],
                        Data(#"{"error":"token"}"#.utf8))
            }
            switch url.path {
            case "/api/app/games":
                var account = Self.account
                account["service"] = state.standing
                account["idle"] = state.idle ?? NSNull()
                return json(200, account)
            case "/api/app/ipa":
                guard state.storage else { return json(503, ["error": "storage"]) }
                guard sent?["id"] as? String == Self.builtGame else { return json(404, ["error": "missing"]) }
                let name = UUID().uuidString
                let expires = state.now.addingTimeInterval(state.addressSeconds)
                state.addresses[name] = expires
                return json(200, ["url": "https://\(Self.storageHost)/cartouche-cloud/builds/\(Self.builtGame)/game.ipa?X-Amz-Signature=\(name)",
                                  "expires_at": ISO8601DateFormatter().string(from: expires),
                                  "bytes": state.ipaBytes, "file": "Mario Kart 8 Deluxe [0100152000022000].ipa"])
            default:
                state.devices[String(header.dropFirst(7))] = nil
                return json(200, ["ok": true])
            }
        default:
            return json(404, ["error": "missing"])
        }
    }

    /// The storage: the IPA, a range of it, at an address of the platform's
    /// that has not expired.
    private func stored(_ url: URL, _ state: State) -> Answer {
        let name = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?
            .first { $0.name == "X-Amz-Signature" }?.value ?? ""
        guard let expires = state.addresses[name], expires > state.now else {
            state.refusedAddresses += 1
            return (403, [:], Data("<Error><Code>AccessDenied</Code></Error>".utf8))
        }
        let ipa = Self.ipa
        guard let range = request.value(forHTTPHeaderField: "Range"), range.hasPrefix("bytes="),
              let dash = range.firstIndex(of: "-"),
              let start = Int(range[range.index(range.startIndex, offsetBy: 6) ..< dash]),
              let end = Int(range[range.index(after: dash)...]) else {
            return (200, [:], ipa)
        }
        let last = min(end, ipa.count - 1)
        return (206, ["Content-Range": "bytes \(start)-\(last)/\(ipa.count)"], ipa.subdata(in: start ..< last + 1))
    }

    /// The account's games, as the platform's tests show them.
    private static var account: [String: Any] {
        let expires = "2026-11-19T12:32:00Z"
        return [
            "games": [
                ["id": "a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1", "title": "0100152000022000", "name": "Mario Kart 8 Deluxe",
                 "state": "queued", "price": 250, "expires_at": expires, "stage": 0, "usual": NSNull(), "behind": true,
                 "place": NSNull(), "until": NSNull()],
                ["id": "a2a2a2a2a2a2a2a2a2a2a2a2a2a2a2a2", "title": "0100152000022000", "name": "Mario Kart 8 Deluxe",
                 "state": "building", "price": 250, "expires_at": expires, "stage": 4, "usual": 2700, "step": "build",
                 "launched_at": "2026-11-17T12:01:00Z", "phase": "shaders", "phased_at": "2026-11-17T12:02:00Z",
                 "phase_done": 0.42, "phase_left": 1500, "reported_at": "2026-11-17T12:03:00Z", "phases": ["files": 60]],
                ["id": builtGame, "title": "0100152000022000", "name": "Mario Kart 8 Deluxe", "state": "built",
                 "price": 250, "expires_at": expires, "bytes": ipa.count,
                 "file": "Mario Kart 8 Deluxe [0100152000022000].ipa", "built_at": "2026-11-17T12:32:00Z",
                 "engine": "nxnative-nobc"],
                ["id": "a3a3a3a3a3a3a3a3a3a3a3a3a3a3a3a3", "title": "01006F8002326000", "name": "Animal Crossing",
                 "state": "failed", "price": 250, "expires_at": expires, "cause": "build", "left": "held",
                 "until": NSNull(), "advice": NSNull(), "program": NSNull(), "versions": "",
                 "error": "shader_split.py exit code 1"],
                ["id": "a4a4a4a4a4a4a4a4a4a4a4a4a4a4a4a4", "title": "0100000000010000", "name": "Super Mario Odyssey",
                 "state": "open", "price": 250, "expires_at": expires],
                ["id": "a5a5a5a5a5a5a5a5a5a5a5a5a5a5a5a5", "title": "0100000000010000", "name": "Super Mario Odyssey",
                 "state": "archived", "price": 250, "expires_at": expires],
            ],
            "credits": ["balance": 2500, "held": 500, "available": 2000, "price": 250,
                        "prices": ["from": 150, "to": 500]],
        ]
    }
}
