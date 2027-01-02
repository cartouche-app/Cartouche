//
//  CartoucheGameLogShareTests.swift
//  CartoucheCoreTests
//
//  A game's log as the player shares it (Sources/CartoucheGameLogShare.swift):
//  what the cleaning takes out of what Send to Cartouche sends, rule by
//  rule, and what it leaves; the digest of a log, its start, its end and
//  its problems, and what surrounds its crash; the summary, as the zip has
//  it, the logs as the game wrote them, and as Send to Cartouche sends it,
//  cleaned; what Send to Cartouche sends, within the server's limits; and
//  the zip's name. The lines are written as nxnative's format strings write
//  them (main.m, CloudSaves.m, crash.c, hle_thread.c, hle_account.c,
//  hle_nvn.c, nvn_mtl.m).
//

import Foundation
import XCTest
@testable import CartoucheCore

final class CartoucheGameLogShareTests: XCTestCase {
    private let cleaning = CartoucheLogCleaning()

    /// Cartouche's app folder, and the game's data folder in it, as
    /// LiveContainer names them.
    private let container = "/private/var/mobile/Containers/Data/Application/0F1E2D3C-4B5A-6978-8796-A5B4C3D2E1F0"
    private let dataFolder = "5A3C1B2D-0E4F-4A6B-8C7D-9E0F1A2B3C4D"

    // MARK: What the cleaning takes out

    func testTheDevicesAppFoldersGoAndWhatIsInThemStays() {
        XCTAssertEqual(
            cleaning.clean("boot: game files \(container)/Documents/Data/Application/\(dataFolder)/Documents/romfs.img"),
            "boot: game files <container>/Documents/Data/Application/<id>/Documents/romfs.img")
        XCTAssertEqual(cleaning.clean("[RED] boot: invalid RomFS image \(container)/tmp/romfs.img (errno=2); trying the folders"),
                       "[RED] boot: invalid RomFS image <container>/tmp/romfs.img (errno=2); trying the folders")
    }

    func testAnyOtherPathGoesWhole() {
        // The folder the player picked in Files for the game's cloud saves.
        XCTAssertEqual(cleaning.clean("boot: cloud saves through /private/var/mobile/Library/Mobile Documents/com~apple~CloudDocs/Saves d'Élodie"),
                       "boot: cloud saves through <path>")
        // Google Drive's folder in Files holds the player's e-mail address.
        XCTAssertEqual(
            cleaning.clean("[RED] could not bookmark /private/var/mobile/Library/CloudStorage/GoogleDrive-lou@example.com/My Drive/Switch: The file couldn’t be opened."),
            "[RED] could not bookmark <path>: The file couldn’t be opened.")
        XCTAssertEqual(cleaning.clean("launcher: cloud-save folder set to /var/mobile/Library/Mobile Documents/x (bookmark)"),
                       "launcher: cloud-save folder set to <path> (bookmark)")
        XCTAssertEqual(cleaning.clean("[dm] could not open '/private/var/mobile/Library/Mobile Documents/Ma sauvegarde' (errno 2)"),
                       "[dm] could not open '<path>' (errno 2)")
        XCTAssertEqual(cleaning.clean("[dm] dyld: loaded /Users/lou/nx-work/build/dmhost"), "[dm] dyld: loaded <path>")
    }

    func testTheSystemsOwnFoldersStay() {
        let line = "[dm] Metal: /System/Library/Extensions/AGXMetalG17P.bundle/AGXMetalG17P loaded"
        XCTAssertEqual(cleaning.clean(line), line)
        XCTAssertEqual(cleaning.clean("[dm] save file run/platform/temp/variables.bin"), "[dm] save file run/platform/temp/variables.bin")
    }

    func testIdentifiersGo() {
        XCTAssertEqual(cleaning.clean("[dm] data folder \(dataFolder) ready"), "[dm] data folder <id> ready")
        XCTAssertEqual(cleaning.clean("[dm] install 9f1c2b9e4d3a4c8e9b712a5d8e0f3c47 kept"), "[dm] install <key> kept")
    }

    func testAnythingShapedLikeAKeyGoes() {
        XCTAssertEqual(cleaning.clean("header_key = 0x5a3c1b2d0e4f4a6b8c7d9e0f1a2b3c4d5a3c1b2d0e4f4a6b8c7d9e0f1a2b3c4d"),
                       "header_key = <key>")
        XCTAssertEqual(cleaning.clean("token eyJhbGciOiJIUzI1NiJ9xQ7kLm3pR8sT2vW9yZ1bC4dF6gH0jK5nP accepted"),
                       "token <key> accepted")
        XCTAssertEqual(cleaning.clean("key AKIAIOSFODNN7EXAMPLEwJalrXUtnFEMIK7MDENGbPxRfiCYEXAMPLEKEY+/= set"),
                       "key <key> set")
    }

    func testWhatLooksLikeAKeyButNamesCodeStays() {
        // nxnative names functions by their C++ symbols, builds by their
        // commit and shader chain, games by their title ID.
        let symbol = "[RED] unimplemented _ZN2nn7account11GetNicknameEPNS0_8NicknameERKNS0_3UidE called"
        XCTAssertEqual(cleaning.clean(symbol), symbol)
        let build = "[dm] build: commit 6c3aeb3d70a1, shader chain 844bf1a5ea8f, profile mkw, title 0400C3F00006E000"
        XCTAssertEqual(cleaning.clean(build), build)
        let words = "[dm] kIOGPUCommandBufferCallbackErrorOutOfMemoryWhileSubmitting: retry"
        XCTAssertEqual(cleaning.clean(words), words)
    }

    func testTheNicknameGoes() {
        XCTAssertEqual(cleaning.clean("boot: env DM_NICK=Lou B. (env.txt)"), "boot: env DM_NICK=<name> (env.txt)")
        XCTAssertEqual(cleaning.clean("boot: env DM_NICK=Lou"), "boot: env DM_NICK=<name>")
    }

    /// A mod's folder bears the name the player's file gave it; the line
    /// still says how many mods the game took, and where.
    func testTheModsNamesGo() {
        let documents = "\(container)/Documents/Data/Application/\(dataFolder)/Documents"
        XCTAssertEqual(
            cleaning.clean("boot: env DM_ROMFS_OVERLAY=\(documents)/mods/Lou's HD Pack (v2)/romfs:\(documents)/mods/Musique/RomFS (env.txt)"),
            "boot: env DM_ROMFS_OVERLAY=<container>/Documents/Data/Application/<id>/Documents/mods/<mod>/romfs:"
                + "<container>/Documents/Data/Application/<id>/Documents/mods/<mod>/RomFS (env.txt)")
        XCTAssertEqual(cleaning.clean("[RED] exl: \(documents)/mods/Compass/exefs/subsdk9 left out: mod code plugins are not supported on iOS (signed code pages)"),
                       "[RED] exl: <container>/Documents/Data/Application/<id>/Documents/mods/<mod>/exefs/subsdk9 left out: mod code plugins are not supported on iOS (signed code pages)")
    }

    /// A cheat's name is its file's; the line still says what went wrong,
    /// and how many cheats the game ran.
    func testTheCheatsNamesGo() {
        XCTAssertEqual(cleaning.clean("[dm] [RED] cheat \"Lou's 999 coins\": unsupported opcode 0xF, turning it off"),
                       "[dm] [RED] cheat \"<cheat>\": unsupported opcode 0xF, turning it off")
        XCTAssertEqual(cleaning.clean("[dm] cheats: \"Max HP\" waits for the game's heap (region 1 has no span opened yet)"),
                       "[dm] cheats: \"<cheat>\" waits for the game's heap (region 1 has no span opened yet)")
        let line = "[dm] cheats: /x/cheats/DF154E1D08E39646.txt: build DF154E1D08E39646: 4 cheats (1 master, 2 on, 0 broken, 4 runnable)"
        XCTAssertEqual(CartoucheCheatsLine.count(inLogLine: cleaning.clean(line)), 2)
        // Quotes elsewhere stay.
        XCTAssertEqual(cleaning.clean("[dm] audio: device \"Speaker\" opened"), "[dm] audio: device \"Speaker\" opened")
    }

    /// An amiibo's name is its file's, and nxnative names the file of a
    /// figure's game data after its tag's UID; the lines still say what the
    /// reader did.
    func testTheAmiibosNamesAndTheirTagsGo() {
        let documents = "\(container)/Documents/Data/Application/\(dataFolder)/Documents"
        XCTAssertEqual(cleaning.clean("boot: env DM_AMIIBO=\(documents)/amiibo/Lou's Wolf (2).bin (env.txt)"),
                       "boot: env DM_AMIIBO=<container>/Documents/Data/Application/<id>/Documents/amiibo/<amiibo>.bin (env.txt)")
        XCTAssertEqual(cleaning.clean("[dm] nfp: amiibo Lou's Wolf (2) on the reader (model 01030000 03520502)"),
                       "[dm] nfp: amiibo <amiibo> on the reader (model 01030000 03520502)")
        XCTAssertEqual(cleaning.clean("[dm] nfp: amiibo Wolf found by the game"), "[dm] nfp: amiibo <amiibo> found by the game")
        XCTAssertEqual(cleaning.clean("[dm] nfp: amiibo Wolf taken off the reader"), "[dm] nfp: amiibo <amiibo> taken off the reader")
        XCTAssertEqual(cleaning.clean("[dm] nfp: \(documents)/amiibo/Knight.bin ignored: Wolf is still active on the reader (remove it or wait for the game to finish)"),
                       "[dm] nfp: <container>/Documents/Data/Application/<id>/Documents/amiibo/<amiibo>.bin ignored: <amiibo> is still active on the reader (remove it or wait for the game to finish)")
        XCTAssertEqual(cleaning.clean("[dm] nfp: OpenApplicationArea(0x1019c800) on Wolf → opened"),
                       "[dm] nfp: OpenApplicationArea(0x1019c800) on <amiibo> → opened")
        XCTAssertEqual(cleaning.clean("[dm] nfp: Flush(0x1019c800) on Wolf: 216 bytes"), "[dm] nfp: Flush(0x1019c800) on <amiibo>: 216 bytes")
        XCTAssertEqual(cleaning.clean("[dm] [RED] nfp: cannot write \(documents)/system/host/amiibo/04A1B2C3D4E5F6.area: No space left on device"),
                       "[dm] [RED] nfp: cannot write <container>/Documents/Data/Application/<id>/Documents/system/host/amiibo/<amiibo>.area: No space left on device")
        // What says how the reader ran stays.
        XCTAssertEqual(cleaning.clean("[dm] nfp::Initialize: one NFC device, which finds a scanned amiibo file"),
                       "[dm] nfp::Initialize: one NFC device, which finds a scanned amiibo file")
    }

    func testThePlayersOwnNamesAndAnyAddressGo() {
        let player = CartoucheLogCleaning(redaction: CartoucheRedaction(servers: ["nas.local"], names: ["NAS d'Élodie"],
                                                                        accounts: ["player@icloud.com"]))
        XCTAssertEqual(player.clean("[dm] save sync: smb://nas.local/Saves failed; NAS d'Élodie offline"),
                       "[dm] save sync: <address> failed; <name> offline")
        XCTAssertEqual(player.clean("[dm] net: 192.168.1.2:445 and fe80::1c2b:3a4d%en0 refused"),
                       "[dm] net: <address>:445 and <address> refused")
        XCTAssertEqual(player.clean("[guest] user player@icloud.com"), "[guest] user <e-mail>")
    }

    /// A player who named a place or a shared folder of their storage
    /// Cartouche, or whose user name is nxnative (cartouche-reports #47, #52
    /// to #54): Cartouche's lines in the game's log, and the folder of the
    /// game's session events, keep Cartouche's and nxnative's names, which
    /// tell nothing of the player; the player's other names still go.
    func testCartouchesAndNxnativesNamesStayWhenThePlayersAreTheSame() {
        let player = CartoucheLogCleaning(redaction: CartoucheRedaction(servers: ["nas.local"], names: ["Cartouche", "NAS d'Élodie"],
                                                                        accounts: ["nxnative", "elodie"]))
        let lines = ["boot: env DM_EVENTS=../Library/Cartouche/session-events.jsonl (env.txt)",
                     "2026-12-18 14:28:14.912 DmIOS[1234:567890] [Cartouche] this game's nxnative lays out its picture in a way Cartouche does not know: the picture keeps its shape, as without the setting",
                     "2026-12-18 22:05:11.403 DmIOS[1234:567890] [Cartouche] nxnative's texts in Cartouche's language: DM_GAME_MENU_TEXT"]
        for line in lines {
            XCTAssertEqual(player.clean(line), line)
        }
        XCTAssertEqual(player.clean("[dm] save sync: smb://nas.local/Saves failed; NAS d'Élodie offline for elodie"),
                       "[dm] save sync: <address> failed; <name> offline for <account>")
        // What Send to Cartouche sends, cleaned the same way.
        let log = CartoucheGameLogDigest.of(text: lines.joined(separator: "\n") + "\n[dm] NAS d'Élodie offline\n", name: "log.txt")
        let share = CartoucheGameLogShare(game: "Mario Kart World", what: "[Cartouche] lines missing on NAS d'Élodie",
                                          environment: environment, logs: [log], cleaning: player)
        XCTAssertEqual(share.cleaned().words, "[Cartouche] lines missing on <name>")
        let excerpt = share.excerpt(limit: 50_000)
        XCTAssertTrue(excerpt.trimmingCharacters(in: .whitespacesAndNewlines)
                        .hasSuffix("\n" + lines.joined(separator: "\n") + "\n[dm] <name> offline"), excerpt)
    }

    func testTheMemoryACrashWritesOutGoesAndWhereItCrashedStays() {
        let crash = """
        [dm] CRASH sig=11 addr=0x10 pc=main+0x1a2b3c lr=main+0x1a2b00 sp=0x16fdff000
        x0=0x0 x1=0x16fdff120 x2=0x2 x3=0x3 x4=0x4 x5=0x5
        [dm] *x1: 0x16fdff200 main+0x40 0 0x6c6c6548206f6c6c 0x1 0x16fdff300
        [dm] bt: main+0x1a2b00 main+0x1a0000 0x1a2b3c4d5e nnSdk+0x1234
        [dm] fp=0x16fdff100  0x100 bytes below sp:
        [dm]   16fdff200 0 6c6c6548206f6c6c 1
        [dm]   0 0 0 0
        [dm] stack scan sp=0x16fdff000: [+8]main+0x1a2b00 [+24]nnSdk+0x1234
        [dm]   0x10a registers pc=main+0x2000 x19=0x16fdff400 x20=0x1
        [dm]   0x10a x19 → 128 bytes from 0x16fdff400 (first 8 bytes = main+0x10): 6c6c6548 206f6c6c 00000000 00000001
        [dm]   0x10a stack sp+0x000: 0000000000000000 000000016fdff200 6c6c6548206f6c6c 0000000000000001 0000000000000000 0000000000000000 0000000000000000 0000000000000000
        [dm]   0x10a backtrace: main+0x2000 main+0x1000
        """
        let cleaned = crash.split(separator: "\n").map { cleaning.clean(String($0)) }
        XCTAssertEqual(cleaned, [
            "[dm] CRASH sig=11 addr=0x10 pc=main+0x1a2b3c lr=main+0x1a2b00 sp=0x16fdff000",
            "x0=0x0 x1=0x16fdff120 x2=0x2 x3=0x3 x4=0x4 x5=0x5",
            "[dm] *x1: <memory> main+0x40 0 <memory> 0x1 <memory>",
            "[dm] bt: main+0x1a2b00 main+0x1a0000 0x1a2b3c4d5e nnSdk+0x1234",
            "[dm] fp=0x16fdff100  0x100 bytes below sp:",
            "[dm]   <memory> 0 <memory> 1",
            "[dm]   0 0 0 0",
            "[dm] stack scan sp=0x16fdff000: [+8]main+0x1a2b00 [+24]nnSdk+0x1234",
            "[dm]   0x10a registers pc=main+0x2000 x19=0x16fdff400 x20=0x1",
            "[dm]   0x10a x19 → 128 bytes from 0x16fdff400 (first 8 bytes = main+0x10): <memory>",
            "[dm]   0x10a stack sp+0x000: <memory>",
            "[dm]   0x10a backtrace: main+0x2000 main+0x1000",
        ])
    }

    func testWhatSaysHowTheGameRanStays() {
        // Each of these feeds the game's measures (CartoucheGameLog.swift):
        // the cleaning leaves them as they are.
        let lines = [
            "[dm] [nvn] timing up to frame 300: frame time p50 16.67 / p95 18.90 / max 61.00 ms (300 frames); GPU p50 9.80 / p95 14.20 / max 20.00 ms (292 frames);",
            "[dm] [nvn] frame interval up to frame 300: >16.7ms 6 / 300 frames, p99 33.40 ms",
            "[dm] [nvn] on-screen up to frame 300: 300 frames, dropped 5 (discarded 1), p99 33.30 ms; footprint 4100 MiB; brightness 0.50; thermal 0",
            "[dm] [nvn] power up to frame 600: CPU energy 4.10 W, 136.7 mJ per frame (30.0 fps); CPU 230% (100 = one core), 85% of it on performance cores; wakeups 1200/s (out of platform idle 300); GPU 610.0 ms/s; thermal 1; top yielders: none",
            "[dm] [longframe] frame 412 (21.80 s) whole frame 61.0 ms, submit+present 45.2 ms, GPU 12.0 ms; new pipelines 3 + shader libraries 1, 40.1 ms in all; texture uploads 0 first + 0 re-uploads, 0.0 MB / 0.0 ms",
            "[dm] [nvn-mtl] memory up to frame 600: resident 4700 MB, GPU allocated 2910 MB, deferred-release queue 0, residency set 12, serial objects 3; headroom to the system memory limit 1330 MB",
            "[dm] front end: thermal state → 2 (30 s after launch)",
            "[dm] audio #1 device callbacks 4000: 512–512 frames each, 2.5 blocks queued on average at callback; in these 2000, 1 underruns, 10.7 ms zero-padded",
            "[dm] front end: layout split, hinge 0, divisions (), picture {{0, 0}, {393, 221}}, controls {{0, 221}, {393, 631}}",
            "boot: env DM_LAUNCHER=0 (env.txt)",
        ]
        for line in lines {
            XCTAssertEqual(cleaning.clean(line), line)
        }
    }

    func testAVeryLongLineLosesItsEnd() {
        let line = "[dm] " + String(repeating: "é", count: 20_000)
        let cleaned = cleaning.clean(line)
        XCTAssertTrue(cleaned.hasSuffix(" bytes cut]"), String(cleaned.suffix(40)))
        XCTAssertLessThan(cleaned.utf8.count, CartoucheLogCleaning.longestLine + 40)
        XCTAssertFalse(cleaned.contains("\u{FFFD}"))
    }

    // MARK: A log

    /// A session of COUNT lines, a [RED] line at the start and a crash at
    /// its end, its paths those of the device.
    private func session(lines count: Int) -> String {
        var lines = ["boot: game files \(container)/Documents/Data/Application/\(dataFolder)/Documents/romfs.img",
                     "[RED] boot: Documents/romfs.img is not the image this build needs (verdict 2); not used"]
        for frame in stride(from: 300, through: (count - 4) * 300, by: 300) {
            lines.append("[dm] [nvn] frame interval up to frame \(frame): >16.7ms 6 / 300 frames, p99 33.40 ms")
        }
        lines.append("[dm] CRASH sig=11 addr=0x10 pc=main+0x1a2b3c lr=main+0x1a2b00 sp=0x16fdff000")
        lines.append("[dm] *x1: 0x16fdff200 main+0x40 0 0x6c6c6548206f6c6c 0x1 0x16fdff300")
        return lines.joined(separator: "\n") + "\n"
    }

    func testADigestKeepsTheStartTheEndAndTheProblems() {
        let digest = CartoucheGameLogDigest.of(text: session(lines: 2_000), name: "log.txt")
        XCTAssertEqual(digest.lines, 2_000)
        XCTAssertEqual(digest.head.count, CartoucheGameLogDigest.headKept)
        XCTAssertEqual(digest.lastLines.count, CartoucheGameLogDigest.tailKept)
        XCTAssertEqual(digest.firstOfLast, 2_000 - CartoucheGameLogDigest.tailKept + 1)
        // As the game wrote them.
        XCTAssertEqual(digest.head.first, "boot: game files \(container)/Documents/Data/Application/\(dataFolder)/Documents/romfs.img")
        XCTAssertEqual(digest.lastLines.last, "[dm] *x1: 0x16fdff200 main+0x40 0 0x6c6c6548206f6c6c 0x1 0x16fdff300")
        XCTAssertEqual(digest.crash, "[dm] CRASH sig=11 addr=0x10 pc=main+0x1a2b3c lr=main+0x1a2b00 sp=0x16fdff000")
        XCTAssertEqual(digest.notable, ["[RED] boot: Documents/romfs.img is not the image this build needs (verdict 2); not used",
                                        "[dm] CRASH sig=11 addr=0x10 pc=main+0x1a2b3c lr=main+0x1a2b00 sp=0x16fdff000"])
        // Cleaned, the lines it keeps.
        let cleaned = digest.cleaned(by: cleaning.cleaner())
        XCTAssertEqual(cleaned.lines, 2_000)
        XCTAssertEqual(cleaned.head.first, "boot: game files <container>/Documents/Data/Application/<id>/Documents/romfs.img")
        XCTAssertEqual(cleaned.lastLines.count, CartoucheGameLogDigest.tailKept)
        XCTAssertEqual(cleaned.lastLines.last, "[dm] *x1: <memory> main+0x40 0 <memory> 0x1 <memory>")
        XCTAssertEqual(cleaned.crash, digest.crash)
        XCTAssertEqual(cleaned.notable, digest.notable)
    }

    /// Wherever a log's crash is, from its first line to past all the
    /// digest keeps of its start and its end, the digest keeps the lines
    /// around it, each under its own number.
    func testADigestKeepsTheLinesAroundTheCrashWhereverItIs() {
        let before = CartoucheGameLogDigest.beforeCrashKept, after = CartoucheGameLogDigest.afterCrashKept
        for crash in [1, 2, 120, 300, 301, 302, 421, 899, 1_499, 1_500, 1_501, 5_000] {
            func line(_ number: Int) -> String { number == crash ? "[dm] CRASH sig=11 at \(number)" : "line \(number)" }
            let digest = CartoucheGameLogDigest.of(text: (1...(crash + 900)).map(line).joined(separator: "\n"), name: "log.txt")
            XCTAssertEqual(digest.crash, line(crash))
            XCTAssertEqual(digest.crashNumber, crash)
            XCTAssertEqual(digest.beforeCrash, (max(crash - before, 1)..<crash).map(line), "crash at \(crash)")
            XCTAssertEqual(digest.afterCrash, ((crash + 1)...(crash + after)).map(line), "crash at \(crash)")
            let kept = digest.kept
            XCTAssertTrue(kept.allSatisfy { $1 == line($0) }, "crash at \(crash)")
            let wanted = Set(1...CartoucheGameLogDigest.headKept)
                .union(max(crash - before, 1)...(crash + after))
                .union((digest.lines - CartoucheGameLogDigest.tailKept + 1)...digest.lines)
            XCTAssertEqual(Set(kept.keys), wanted, "crash at \(crash)")
        }
        // Those after it stop where nxnative writes the state of the
        // threads, and none is kept further on.
        let threads = CartoucheGameLogDigest.of(text: """
        [dm] CRASH sig=11
        x0=0 x1=0
        [dm] bt: main+0x10
        [dm] thread 0x1001 'main thread' priority 44
        [dm]   0x1001 backtrace: main+0x20
        """, name: "log.txt")
        XCTAssertEqual(threads.afterCrash, ["x0=0 x1=0", "[dm] bt: main+0x10"])
        // Without a crash, the first lines and the last.
        let quiet = CartoucheGameLogDigest.of(text: (1...2_000).map { "line \($0)" }.joined(separator: "\n"), name: "log.txt")
        XCTAssertNil(quiet.crashNumber)
        XCTAssertEqual(quiet.kept.count, CartoucheGameLogDigest.headKept + CartoucheGameLogDigest.tailKept)
    }

    /// An error of the GPU, as nxnative writes it on several lines: what
    /// caused it, one line for each error under it, is after the line it
    /// marks as a problem.
    private static let gpuError = "[dm] [nvn-mtl] [RED] command buffer error details fence=7124: "
        + "Error Domain=MTL4CommandQueueErrorDomain Code=1 \"(null)\" UserInfo={NSMultipleUnderlyingErrorsKey=("
    private static let gpuCause = "    \"Error Domain=MTLCommandBufferErrorDomain Code=3 "
        + "\\\"Caused GPU Hang Error (00000003:kIOGPUCommandBufferCallbackErrorHang)\\\" "
        + "UserInfo={NSLocalizedDescription=Caused GPU Hang Error (00000003:kIOGPUCommandBufferCallbackErrorHang)}\""
    private static let gpuEnd = ")} | GPU 35.120→35.920"

    /// Two reports of a lost GPU did not say what lost it, a hang, a page
    /// fault or the memory (cartouche-reports #9 and #67): their summaries
    /// had the line nxnative marks, which ends where the cause begins.
    func testAProblemKeepsTheLinesItsTextGoesOnWith() {
        let state = "[dm] [nvn-mtl] [RED] state of the failed submission fence=7124: frame 983"
        let quiet = "[dm] [nvn] frame interval up to frame 300: >16.7ms 6 / 300 frames, p99 33.40 ms"
        let once = [Self.gpuError, Self.gpuCause, Self.gpuEnd, quiet, state, quiet]
        let digest = CartoucheGameLogDigest.of(text: Array(repeating: once, count: 15).joined().joined(separator: "\n"), name: "log.txt")
        // As many problems as without these lines, which the first errors
        // alone keep: a log full of errors leaves the rest of the summary
        // its room.
        let whole = CartoucheGameLogDigest.notableRestKept / 2
        XCTAssertEqual(digest.notable, Array(repeating: [Self.gpuError, Self.gpuCause, Self.gpuEnd, state], count: whole).flatMap { $0 }
                        + Array(repeating: [Self.gpuError, state], count: CartoucheGameLogDigest.notableKept / 2 - whole).flatMap { $0 })
        // Cleaned, the cause stays, in what Send to Cartouche sends and in
        // the zip's summary.
        let share = CartoucheGameLogShare(game: "Pixel Quest", environment: environment, logs: [digest])
        for summary in [share.summary, share.cleaned().summary] {
            XCTAssertTrue(summary.contains("\n    log.txt: " + [Self.gpuError, Self.gpuCause, Self.gpuEnd, state].joined(separator: "\n    log.txt: ")
                                           + "\n"), summary)
        }
    }

    func testAProblemKeepsOnlyItsOwnText() {
        func notable(_ lines: [String]) -> [String] {
            CartoucheGameLogDigest.of(text: lines.joined(separator: "\n"), name: "log.txt").notable
        }
        // Another line of the log, before the list closed: the text ends.
        let other = "[dm] audio #0 Start (call site host)"
        XCTAssertEqual(notable([Self.gpuError, Self.gpuCause, other, Self.gpuCause, Self.gpuEnd]), [Self.gpuError, Self.gpuCause])
        // Two errors under it, and a list that never closes.
        XCTAssertEqual(notable([Self.gpuError, Self.gpuCause + ",", Self.gpuCause, Self.gpuEnd, Self.gpuEnd]),
                       [Self.gpuError, Self.gpuCause + ",", Self.gpuCause, Self.gpuEnd])
        XCTAssertEqual(notable([Self.gpuError] + Array(repeating: Self.gpuCause, count: 50)),
                       [Self.gpuError] + Array(repeating: Self.gpuCause, count: CartoucheGameLogDigest.notableRestKept))
        // A problem said in one line, and a line that is not one.
        XCTAssertEqual(notable(["[RED] boot: no RomFS for this game (verdict 2)", Self.gpuCause, Self.gpuEnd]),
                       ["[RED] boot: no RomFS for this game (verdict 2)"])
        XCTAssertEqual(notable(["[dm] front end: layout split, hinge 0, divisions (", "), picture {{0, 105}, {402, 226}}"]), [])
        // A problem right after another's text is a problem of its own.
        XCTAssertEqual(notable([Self.gpuError, Self.gpuError, Self.gpuCause, Self.gpuEnd]), [Self.gpuError, Self.gpuError, Self.gpuCause, Self.gpuEnd])
    }

    func testAShortLogIsAllHeadAndTail() {
        let digest = CartoucheGameLogDigest.of(text: "a\nb\nc", name: "log.prev.txt")
        XCTAssertEqual(digest.lines, 3)
        XCTAssertEqual(digest.head + digest.lastLines, ["a", "b", "c"])
        XCTAssertEqual(digest.bytes, 5)
        XCTAssertEqual(CartoucheGameLogDigest.of(text: "", name: "log.txt").lines, 0)
        XCTAssertEqual(CartoucheGameLogDigest.of(text: "a\n\nb\n", name: "log.txt").head, ["a", "", "b"])
    }

    func testReadingALogFile() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let log = folder.appendingPathComponent("log.txt")
        let text = session(lines: 1_500)
        try Data(text.utf8).write(to: log)
        let digest = try XCTUnwrap(CartoucheGameLogDigest.read(log, name: "log.txt"))
        XCTAssertNotNil(digest.modified)
        XCTAssertFalse(digest.isCut)
        var read = digest
        read.created = nil
        read.modified = nil
        XCTAssertEqual(read, CartoucheGameLogDigest.of(text: text, name: "log.txt"))
        XCTAssertNil(CartoucheGameLogDigest.read(folder.appendingPathComponent("none.txt"), name: "log.txt"))
        // The game's folder, and the logs it holds, the last session's first.
        let games = CartoucheGameLogFolder(game: "Mario Kart World", documents: folder)
        XCTAssertEqual(games.files.map(\.lastPathComponent), ["log.txt"])
        try Data("x\n".utf8).write(to: folder.appendingPathComponent("log.prev.txt"))
        XCTAssertEqual(games.files.map(\.lastPathComponent), ["log.txt", "log.prev.txt"])
    }

    func testAMacsLogsAreNamedByTheGamesTitleID() throws {
        // nxnative's app for the Mac writes every game's logs in one folder,
        // by title ID (dm/mac/launcher.c); the summary knows them by the
        // iPhone's names.
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let mac = CartoucheGameLogFolder(game: "Mario Kart World", titleId: "0400C3F00006E000", documents: folder,
                                         names: ["0400C3F00006E000.log", "0400C3F00006E000.prev.log"])
        XCTAssertTrue(mac.logs.isEmpty)
        try Data("x\n".utf8).write(to: folder.appendingPathComponent("0400C3F00006E000.prev.log"))
        // Another game's.
        try Data("x\n".utf8).write(to: folder.appendingPathComponent("0100152000022000.log"))
        XCTAssertEqual(mac.files.map(\.lastPathComponent), ["0400C3F00006E000.prev.log"])
        XCTAssertEqual(mac.logs.map { $0.name }, ["log.prev.txt"])
        try Data("y\n".utf8).write(to: folder.appendingPathComponent("0400C3F00006E000.log"))
        XCTAssertEqual(mac.files.map(\.lastPathComponent), ["0400C3F00006E000.log", "0400C3F00006E000.prev.log"])
        XCTAssertEqual(mac.logs.map { $0.name }, ["log.txt", "log.prev.txt"])
    }

    // MARK: What the player shares

    private let environment = CartoucheReport.Environment(
        cartouche: "0.12.1 (5ee6a80)", basedOn: "LiveContainer 3.8.11, SideStore 0.7.0", system: "27.1 (25B72)",
        device: "iPhone19,4 (A19 Pro, 12 GB)", language: "fr (fr-FR)",
        facts: [.init("Memory", "limit 8192 MiB, used 210 MiB, Increased Memory Limit on"),
                .init("Storage", "games on SMB, saves on SMB")])

    private func share(lines: [Int], what: String = "") -> CartoucheGameLogShare {
        let logs = lines.enumerated().map { index, count in
            CartoucheGameLogDigest.of(text: session(lines: count), name: CartoucheGameLogShare.names[index],
                                      created: Date(timeIntervalSince1970: 1_794_600_000 + Double(index) * -3_600),
                                      modified: Date(timeIntervalSince1970: 1_794_601_200 + Double(index) * -3_600))
        }
        return CartoucheGameLogShare(game: "Mario Kart World", titleId: "0400C3F00006E000",
                                     build: CartoucheGameBuild(version: "1.0.0", commit: "7bddb8c1e2f3", chain: "adec7d81d970"),
                                     what: what, environment: environment, logs: logs,
                                     date: Date(timeIntervalSince1970: 1_794_601_500))
    }

    func testTheSummarySaysWhatTheLogsHold() {
        let share = share(lines: [120, 40], what: "  Freezes at the second race  \n")
        let summary = share.summary
        XCTAssertTrue(summary.hasPrefix("Cartouche game log, " + CartoucheReport.timestamp(share.date)), summary)
        XCTAssertTrue(summary.contains("Game: Mario Kart World (0400C3F00006E000)"), summary)
        XCTAssertTrue(summary.contains("Build: 1.0.0, nxnative 7bddb8c1e2f3, shader chain adec7d81d970"), summary)
        XCTAssertTrue(summary.contains("What happened: Freezes at the second race\n"), summary)
        XCTAssertTrue(summary.contains("Cartouche: 0.12.1 (5ee6a80), LiveContainer 3.8.11, SideStore 0.7.0"), summary)
        XCTAssertTrue(summary.contains("Device: iPhone19,4 (A19 Pro, 12 GB)"), summary)
        XCTAssertTrue(summary.contains("Storage: games on SMB, saves on SMB"), summary)
        XCTAssertTrue(summary.contains("log.txt: the last session, " + CartoucheReport.timestamp(Date(timeIntervalSince1970: 1_794_600_000))),
                      summary)
        XCTAssertTrue(summary.contains("log.prev.txt: the session before"), summary)
        XCTAssertTrue(summary.contains(", 120 lines, "), summary)
        XCTAssertTrue(summary.contains("    Crash: [dm] CRASH sig=11 addr=0x10 pc=main+0x1a2b3c"), summary)
        XCTAssertTrue(summary.contains("    log.prev.txt: [RED] boot: Documents/romfs.img is not the image"), summary)
        // The zip's: the logs beside it are as the game wrote them.
        XCTAssertTrue(summary.hasSuffix("\n\n" + CartoucheGameLogShare.rawNote), summary)
    }

    /// An IPA keeps no time zone: a game log's summary said its time, by
    /// the clock of the Mac that built it, with the offset of an iPhone in
    /// another zone, hours off (cartouche-reports #55 and #56). It says
    /// whose clock it is; a moment Cartouche Cloud's platform gave keeps
    /// its zone.
    func testTheBuildTimeOfAnIPAIsTheClockOfTheComputerThatBuiltIt() {
        var share = share(lines: [20, 10])
        share.build = CartoucheGameBuild(version: "1.1.0", commit: "7bddb8c1e2f3", chain: "adec7d81d970",
                                         builtAt: Date(timeIntervalSince1970: 1_797_630_012), builtClock: "2026-12-18 21:40:12")
        XCTAssertTrue(share.summary.contains("\nBuild: 1.1.0, nxnative 7bddb8c1e2f3, shader chain adec7d81d970, "
                                             + "built 2026-12-18 21:40:12 by the clock of the computer that built it\n"), share.summary)
        XCTAssertTrue(share.cleaned().summary.contains("built 2026-12-18 21:40:12 by the clock of the computer that built it\n"))
        let exact = Date(timeIntervalSince1970: 1_797_626_412)
        share.build = CartoucheGameBuild(version: "1.1.0", commit: "7bddb8c1e2f3", chain: "adec7d81d970", builtAt: exact)
        XCTAssertTrue(share.summary.contains("\nBuild: 1.1.0, nxnative 7bddb8c1e2f3, shader chain adec7d81d970, built "
                                             + CartoucheReport.timestamp(exact) + "\n"), share.summary)
    }

    /// What the player touched before Send to Cartouche goes in the
    /// report's own words, English whatever the language of the page: in
    /// the summary before what they wrote, in the issue's title, and first
    /// in what the issue says happened, which said "_No response_" of a log
    /// that came without a word (telemetry/worker.js).
    func testWhatWentWrongIsInTheSummaryTheTitleAndTheIssue() throws {
        var share = share(lines: [20, 10])
        XCTAssertFalse(share.summary.contains("What went wrong"), share.summary)
        XCTAssertEqual(try XCTUnwrap(share.submission(id: CartoucheProblemSubmission.newID())).what, "")

        share.trouble = .freeze
        XCTAssertTrue(share.summary.contains("\nWhat went wrong: freeze or endless loading\nCartouche: 0.12.1"), share.summary)
        let touched = try XCTUnwrap(share.submission(id: CartoucheProblemSubmission.newID()))
        XCTAssertEqual(touched.title, "Mario Kart World log, freeze or endless loading, Cartouche 0.12.1 on iPhone19,4, iOS 27.1")
        XCTAssertEqual(touched.what, "Freeze or endless loading")
        XCTAssertTrue(touched.logs.contains("\nWhat went wrong: freeze or endless loading\nCartouche: 0.12.1"), touched.logs)

        share.what = " At the second race, saves on 192.168.1.2\nEvery time\n"
        let written = try XCTUnwrap(share.submission(id: CartoucheProblemSubmission.newID()))
        XCTAssertEqual(written.title, "Mario Kart World log, freeze or endless loading: At the second race, saves on <address>")
        XCTAssertEqual(written.what, "Freeze or endless loading\n\nAt the second race, saves on <address>\nEvery time")
        XCTAssertTrue(written.logs.contains("\nWhat went wrong: freeze or endless loading\n"
                                            + "What happened: At the second race, saves on <address>\n    Every time\n"), written.logs)

        // Both together, no longer than the server takes.
        share.what = String(repeating: "Ça gèle encore\n", count: 1_100)
        let long = try XCTUnwrap(share.submission(id: CartoucheProblemSubmission.newID()))
        XCTAssertEqual(long.what.utf16.count, CartoucheProblemReport.submissionWhatLimit)
        XCTAssertTrue(long.what.hasPrefix("Freeze or endless loading\n\nÇa gèle encore\n"), String(long.what.prefix(60)))
        XCTAssertTrue(long.what.hasSuffix("…"))
    }

    /// The words the reports are looked up by.
    func testEachAnswerHasItsWordsInAReport() {
        XCTAssertEqual(CartoucheGameTrouble.allCases.map(\.rawValue),
                       ["crash", "freeze or endless loading", "picture", "sound", "slowness", "all is well"])
        for trouble in CartoucheGameTrouble.allCases {
            var share = share(lines: [10])
            share.trouble = trouble
            XCTAssertEqual(share.title, "Mario Kart World log, \(trouble.rawValue), Cartouche 0.12.1 on iPhone19,4, iOS 27.1")
            XCTAssertEqual(share.cleaned().trouble, trouble)
        }
    }

    /// Send to Cartouche waits for what went wrong: one touch says it, and
    /// so does a word, when none of the answers fits.
    func testSendToCartoucheWaitsForWhatWentWrong() {
        var share = share(lines: [10], what: " \n")
        XCTAssertFalse(share.saysWhatWentWrong)
        share.trouble = .allIsWell
        XCTAssertTrue(share.saysWhatWentWrong)
        share.trouble = nil
        share.what = "The stick turns the wrong way"
        XCTAssertTrue(share.saysWhatWentWrong)
    }

    func testWhatSendToCartoucheSendsIsCleaned() {
        let share = share(lines: [50, 30], what: "Freezes, my NAS is at 192.168.1.2\nsaves in /private/var/mobile/Library/Mobile Documents/Lou")
        // The zip's summary says what the player wrote as they wrote it.
        XCTAssertTrue(share.summary.contains("my NAS is at 192.168.1.2"), share.summary)
        let cleaned = share.cleaned()
        XCTAssertEqual(cleaned.words, "Freezes, my NAS is at <address>\nsaves in <path>")
        XCTAssertTrue(cleaned.summary.hasSuffix("\n\n" + CartoucheGameLogShare.cleanedNote), cleaned.summary)
        XCTAssertEqual(cleaned.cleaned().words, cleaned.words, "cleaned once")
        for text in [share.excerpt(limit: 50_000), cleaned.summary] {
            XCTAssertFalse(text.contains("192.168"), text)
            XCTAssertFalse(text.contains("/private/var"), text)
            XCTAssertFalse(text.contains(dataFolder), text)
            XCTAssertFalse(text.contains("6c6c6548206f6c6c"), text)
            XCTAssertTrue(text.contains("[dm] CRASH sig=11 addr=0x10 pc=main+0x1a2b3c"), text)
        }
        XCTAssertTrue(share.excerpt(limit: 50_000).contains("boot: game files <container>/Documents/Data/Application/<id>/"))
        // Facts are cleaned too, though a report's have nothing to take out.
        var withPath = share
        withPath.environment.facts.append(.init("Saves", "/private/var/mobile/Library/Mobile Documents/Lou"))
        XCTAssertTrue(withPath.cleaned().summary.contains("Saves: <path>"), withPath.cleaned().summary)
    }

    func testTheFactsKeepCartouchesWordsWhenThePlayersNamesAreTheSame() {
        // A player whose user name is "games" and whose shared folder is
        // "SMB": the Storage fact, Cartouche's own words, read
        // "<account> on <name>"; what the player wrote still loses them.
        var share = share(lines: [20, 10], what: "games cannot sign in to SMB")
        share.cleaning = CartoucheLogCleaning(redaction: CartoucheRedaction(names: ["SMB"], accounts: ["games"]))
        let cleaned = share.cleaned()
        XCTAssertTrue(cleaned.summary.contains("\nStorage: games on SMB, saves on SMB\n"), cleaned.summary)
        XCTAssertEqual(cleaned.words, "<account> cannot sign in to <name>")
        XCTAssertTrue(share.excerpt(limit: 50_000).hasPrefix(cleaned.summary))
    }

    func testASummaryWithoutLog() {
        let share = CartoucheGameLogShare(game: "Pixel Quest", environment: environment, logs: [])
        XCTAssertTrue(share.summary.contains("Game: Pixel Quest\n"), share.summary)
        XCTAssertTrue(share.summary.hasSuffix("No log: the game has not written one yet."), share.summary)
        XCTAssertFalse(share.summary.contains("Build:"), share.summary)
    }

    func testShortLogsGoWhole() {
        let share = share(lines: [30, 20])
        let excerpt = share.excerpt(limit: 50_000)
        XCTAssertTrue(excerpt.hasPrefix(share.cleaned().summary), excerpt)
        XCTAssertTrue(excerpt.contains("--- log.txt, the last session"), excerpt)
        XCTAssertTrue(excerpt.contains("--- log.prev.txt, the session before"), excerpt)
        XCTAssertFalse(excerpt.contains("left out here"), excerpt)
        XCTAssertEqual(excerpt.components(separatedBy: "[dm] [nvn] frame interval up to frame").count - 1, 26 + 16)
    }

    func testLongLogsKeepTheirStartAndTheirEndWithinTheLimit() {
        let share = share(lines: [5_000, 3_000])
        for limit in [12_000, 30_000, 56_000] {
            let excerpt = share.excerpt(limit: limit)
            XCTAssertLessThanOrEqual(excerpt.utf8.count, limit)
            let parts = excerpt.components(separatedBy: "--- log.")
            XCTAssertEqual(parts.count, 3, "two logs, each with its heading")
            for part in parts.dropFirst() {
                // The start, how many lines went, and the end with the crash.
                XCTAssertTrue(part.contains("boot: game files <container>/"), String(part.prefix(400)))
                XCTAssertTrue(part.contains(" lines left out here. " + CartoucheGameLogShare.leftOutNote), String(part.prefix(400)))
                XCTAssertTrue(part.trimmingCharacters(in: .whitespacesAndNewlines)
                                .hasSuffix("[dm] *x1: <memory> main+0x40 0 <memory> 0x1 <memory>"), String(part.suffix(200)))
            }
            // The last session gets more of its lines.
            XCTAssertGreaterThan(parts[1].count, parts[2].count)
        }
    }

    /// The last lines of the game before it crashed, with a folder of the
    /// player's in them.
    private static let lastWords = [
        "[dm] [nvn] on-screen up to frame 9000: 300 frames, dropped 5 (discarded 1), p99 33.30 ms; footprint 5900 MiB; brightness 0.50; thermal 2",
        "[dm] save: /private/var/mobile/Library/Mobile Documents/com~apple~CloudDocs/Saves d'Élodie/main.sav written",
        gpuError, gpuCause, gpuEnd,
        "[dm] [nvn-mtl] FATAL GPU access revoked: macOS runs none of this process's GPU work any more",
    ]
    /// What nxnative writes of the crash itself (crash.c).
    private static let crashItself = [
        "[dm] CRASH sig=6 addr=__pthread_kill+0x8 pc=__pthread_kill+0x8 lr=pthread_kill+0x10c sp=0x16fdff000",
        "x0=0 x1=0x16fdff120 x2=0 x3=0 x4=0 x5=0",
        "[dm] *x1: 0x16fdff200 main+0x40 0 0x6c6c6548206f6c6c 0x1 0x16fdff300",
        "[dm] bt: abort+0x94 gpu_lost_check+0x1c4 guest_main+0x120 _pthread_start+0x88",
        "[dm] fp=0x16fdff100  0x100 bytes below sp:",
        "[dm]   16fdff200 0 6c6c6548206f6c6c 1",
        "[dm] stack scan sp=0x16fdff000: [+8]main+0x1a2b00 [+24]nnSdk+0x1234",
    ]

    /// A session of COUNT lines before its last ones, that crashed: after
    /// the crash itself, nxnative writes the state of THREADS threads, four
    /// lines each (hle_thread.c).
    private func crashedSession(lines count: Int, threads: Int) -> CartoucheGameLogDigest {
        var lines = ["boot: game files \(container)/Documents/Data/Application/\(dataFolder)/Documents/romfs.img"]
        for frame in stride(from: 300, to: count * 300, by: 300) {
            lines.append("[dm] [nvn] frame interval up to frame \(frame): >16.7ms 6 / 300 frames, p99 33.40 ms")
        }
        lines += Self.lastWords + Self.crashItself
        for thread in (1...threads).reversed() {
            let id = "0x" + String(0x1000 + thread, radix: 16)
            lines += [
                "[dm] thread \(id) 'PoolThread \(thread)' priority 44 core 0 mask 0x1 CPU 0.05s svc 204  created at tick 0 (37.4 s ago) waits:condvar addr=0x1445b16cc lock word 0",
                "[dm]   \(id) waited-for object, 64 bytes from 0x1445b16c0: 6c6c6548 206f6c6c 00000000 00000001",
                "[dm]   \(id) guest stack: [8]nnSdk+0x151660 [24]nnSdk+0x143f58 [40]nnSdk+0x143f24 [72]main+0x5acc170",
                "[dm]   \(id) backtrace: nnSdk+0x143f58 main+0x5acc170 main+0x1129424",
            ]
        }
        return CartoucheGameLogDigest.of(text: lines.joined(separator: "\n") + "\n", name: "log.txt")
    }

    /// The lines of a log an excerpt shows, and how many each of its cuts
    /// says it leaves out.
    private func shown(in excerpt: String, of name: String) throws -> (lines: [String], cuts: [Int]) {
        let part = try XCTUnwrap(excerpt.components(separatedBy: "--- \(name), ").dropFirst().first?
                                    .components(separatedBy: "\n\n--- log.").first, "no \(name)")
        var lines: [String] = []
        var cuts: [Int] = []
        for line in part.trimmingCharacters(in: .newlines).components(separatedBy: "\n").dropFirst() {
            if line.hasPrefix("--- "), line.hasSuffix(CartoucheGameLogShare.leftOutNote + " ---") {
                let number = line.dropFirst(4).prefix { $0 != " " }.filter(\.isNumber)
                cuts.append(try XCTUnwrap(Int(number), line))
            } else {
                lines.append(line)
            }
        }
        return (lines, cuts)
    }

    /// Twelve of the first twenty crashes sent to Cartouche had lost their
    /// crash line, and all that came before it: the state of the threads,
    /// which nxnative writes after it, took all the end's room.
    func testACrashKeepsTheLinesAroundItHoweverLongTheStateOfTheThreadsAfterIt() throws {
        for threads in [30, 90, 250] {
            let last = crashedSession(lines: 900, threads: threads)
            var before = crashedSession(lines: 200, threads: threads)
            before.name = "log.prev.txt"
            let share = CartoucheGameLogShare(game: "Pixel Quest", environment: environment, logs: [last, before])
            for limit in [16_000, 30_000, 56_000] {
                let excerpt = share.excerpt(limit: limit)
                XCTAssertLessThanOrEqual(excerpt.utf8.count, limit)
                for log in share.logs {
                    let (lines, cuts) = try shown(in: excerpt, of: log.name)
                    let what = "\(log.name), \(threads) threads, \(limit) bytes"
                    // What the game last said and the crash itself, one
                    // after the other, cleaned.
                    let around = (Self.lastWords + Self.crashItself).map(cleaning.cleaner())
                    let crash = try XCTUnwrap(lines.firstIndex(of: Self.crashItself[0]), what)
                    XCTAssertGreaterThanOrEqual(crash, Self.lastWords.count, what)
                    XCTAssertEqual(Array(lines[(crash - Self.lastWords.count)...].prefix(around.count)), around, what)
                    // The log's start and its end, as before.
                    XCTAssertEqual(lines.first, "boot: game files <container>/Documents/Data/Application/<id>/Documents/romfs.img", what)
                    XCTAssertEqual(lines.last, "[dm]   0x1001 backtrace: nnSdk+0x143f58 main+0x5acc170 main+0x1129424", what)
                    // Each cut says how many lines are missing.
                    XCTAssertEqual(lines.count + cuts.reduce(0, +), log.lines, what)
                    XCTAssertTrue((1...2).contains(cuts.count), what)
                }
                for secret in ["/private/var", "Élodie", dataFolder, "6c6c6548"] {
                    XCTAssertFalse(excerpt.contains(secret), secret)
                }
            }
        }
    }

    /// However long what nxnative writes of the crash is, the lines that
    /// came before it keep their room.
    func testWhatIsWrittenOfACrashLeavesTheLinesBeforeItTheirRoom() throws {
        let frames = (1...900).map { "[dm] [nvn] frame interval up to frame \($0 * 300): >16.7ms 6 / 300 frames, p99 33.40 ms" }
        let long = "[dm] bt:" + String(repeating: " main+0x1a2b3c4", count: 30)
        let log = CartoucheGameLogDigest.of(text: (frames + [Self.crashItself[0]] + Array(repeating: long, count: 900)).joined(separator: "\n"),
                                            name: "log.txt")
        let excerpt = CartoucheGameLogShare(game: "Pixel Quest", environment: environment, logs: [log]).excerpt(limit: 20_000)
        XCTAssertLessThanOrEqual(excerpt.utf8.count, 20_000)
        let (lines, _) = try shown(in: excerpt, of: "log.txt")
        let crash = try XCTUnwrap(lines.firstIndex(of: Self.crashItself[0]))
        XCTAssertEqual(Array(lines[(crash - 40)..<crash]), Array(frames.suffix(40)))
        XCTAssertEqual(Array(lines[(crash + 1)...].prefix(5)), Array(repeating: long, count: 5))
        XCTAssertEqual(lines.last, long)
    }

    /// A crash as the game starts, in a log too long to go whole.
    func testACrashAtTheStartKeepsTheLinesAroundItToo() throws {
        let log = crashedSession(lines: 60, threads: 90)
        let share = CartoucheGameLogShare(game: "Pixel Quest", environment: environment, logs: [log])
        let excerpt = share.excerpt(limit: 20_000)
        XCTAssertLessThanOrEqual(excerpt.utf8.count, 20_000)
        let (lines, cuts) = try shown(in: excerpt, of: "log.txt")
        // From the start to the crash without a cut, then the threads'.
        XCTAssertEqual(Array(lines.prefix(60 + Self.lastWords.count + Self.crashItself.count)),
                       (1...(60 + Self.lastWords.count + Self.crashItself.count)).compactMap { log.kept[$0] }.map(cleaning.cleaner()))
        XCTAssertEqual(cuts, [log.lines - lines.count])
        // Whole when it fits.
        XCTAssertFalse(share.excerpt(limit: 200_000).contains("left out here"))
    }

    func testOneLogTakesTheRoomTheOtherDoesNotNeed() {
        let share = share(lines: [5_000, 10])
        let excerpt = share.excerpt(limit: 40_000)
        XCTAssertLessThanOrEqual(excerpt.utf8.count, 40_000)
        XCTAssertGreaterThan(excerpt.utf8.count, 36_000)
        XCTAssertEqual(excerpt.components(separatedBy: "left out here").count - 1, 1)
    }

    func testWhatSendToCartoucheSendsFitsTheServer() throws {
        // Lines of quotes and accents, which JSON writes longer.
        var long = share(lines: [20_000, 20_000], what: String(repeating: "« Ça gèle » ", count: 2_000))
        long.logs[0].tail = long.logs[0].tail.map { $0 + " \"é\" \\ \t" }
        let submission = try XCTUnwrap(long.submission(id: "0f1e2d3c-4b5a-6978-8796-a5b4c3d2e1f0"))
        let json = try submission.json()
        XCTAssertLessThanOrEqual(json.count, CartoucheProblemReport.submissionLimit)
        XCTAssertGreaterThan(json.count, CartoucheProblemReport.submissionLimit * 8 / 10, "most of the room is used")
        XCTAssertLessThanOrEqual(submission.logs.utf16.count, 60_000)
        XCTAssertLessThanOrEqual(submission.what.utf16.count, CartoucheProblemReport.submissionWhatLimit)
        XCTAssertLessThanOrEqual(submission.title.utf16.count, 256)
        XCTAssertTrue(submission.logs.hasPrefix("Cartouche game log, "), String(submission.logs.prefix(80)))
        XCTAssertTrue(submission.logs.contains("[dm] CRASH sig=11"))
        XCTAssertFalse(submission.logs.contains("/private/var"))
        XCTAssertEqual(submission.device, "iPhone19,4 (A19 Pro, 12 GB)")
        XCTAssertEqual(submission.ios, "27.1 (25B72)")
        XCTAssertEqual(submission.version, "0.12.1 (5ee6a80)")
        // The server's own check of the fields (telemetry/worker.js).
        let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: json) as? [String: Any])
        XCTAssertEqual(Set(fields.keys), ["schema", "id", "title", "what", "device", "ios", "version", "logs"])
    }

    func testAMacsSummaryNamesCartoucheBuilderAndMacOS() {
        var share = share(lines: [30, 20])
        share.environment = CartoucheReport.Environment(
            cartouche: "0.6.2", basedOn: nil, system: "26.1 (25B72)", device: "Mac16,10 (M4, 16 GB)", language: "fr (fr-FR)",
            facts: [.init("Free on this Mac", "412.00 GB (412,000,000,000 bytes)")], app: "Cartouche for Mac", systemName: "macOS")
        for summary in [share.summary, share.cleaned().summary] {
            XCTAssertTrue(summary.contains("\nCartouche for Mac: 0.6.2\nmacOS: 26.1 (25B72)\nDevice: Mac16,10 (M4, 16 GB)\n"), summary)
            XCTAssertFalse(summary.contains("\niOS: "), summary)
        }
        XCTAssertEqual(share.title, "Mario Kart World log, Cartouche for Mac 0.6.2 on Mac16,10, macOS 26.1")
    }

    func testTheIssuesTitle() {
        XCTAssertEqual(share(lines: [10]).title, "Mario Kart World log, Cartouche 0.12.1 on iPhone19,4, iOS 27.1")
        XCTAssertEqual(share(lines: [10], what: "\nFreezes at 192.168.1.2\nthen quits").title,
                       "Mario Kart World log: Freezes at <address>")
        let long = share(lines: [10], what: String(repeating: "🏎️", count: 200)).title
        XCTAssertTrue(long.hasSuffix("…"))
        XCTAssertLessThanOrEqual(long.utf16.count, 120)
    }

    func testTheZipsName() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let date = calendar.date(from: DateComponents(year: 2026, month: 11, day: 13, hour: 21, minute: 5))!
        XCTAssertEqual(CartoucheGameLogShare.fileName(game: "Mario Kart World", date: date),
                       "Mario Kart World log 2026-11-13 2105.zip")
        XCTAssertEqual(CartoucheGameLogShare.fileName(game: "Zelda: TotK / v1.2", date: date, word: "journal"),
                       "Zelda TotK v1.2 journal 2026-11-13 2105.zip")
        XCTAssertEqual(CartoucheGameLogShare.fileName(game: "..", date: date), "Game.. log 2026-11-13 2105.zip")
    }
}
