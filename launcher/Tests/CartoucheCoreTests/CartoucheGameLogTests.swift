//
//  CartoucheGameLogTests.swift
//  CartoucheCoreTests
//
//  The measures of a session, read from nxnative's log
//  (Sources/CartoucheGameLog.swift). The lines are written as nxnative's
//  format strings write them (hle_nvn.c, nvn_mtl.m, front_ios.m,
//  hle_audio.c, crash.c, main.m, hle_svc.c at nxnative 6c3aeb3).
//

import Foundation
import XCTest
@testable import CartoucheCore

final class CartoucheGameLogTests: XCTestCase {
    /// Three 300-frame stretches: at 60 fps, at 30, at 60 again, then a crash.
    private let session = """
    boot: DLC from /var/mobile/Containers/Data/Application/0F1E/Documents/Data/Application/5A3C/Documents/DLC
    [dm] build: commit 6c3aeb3d70a1, shader chain 844bf1a5ea8f, profile mkw
    [dm] front end: thermal state 0, brightness 0.50, Low Power Mode off
    [dm] [nvn-mtl] pipeline prepare: 13394 lines (9000 shaders, 13000 render pipelines, 394 compute pipelines) in 21.43 s on 6 workers before the first frame, progress screen shown; bases 100 compiled, 13294 from the archive, 0 reused; 12 specializations
    [dm] front end: layout split, hinge 0, divisions (
    ), picture {{0, 0}, {393, 221}}, controls {{0, 221}, {393, 631}}
    [dm] [nvn] timing up to frame 300: frame time p50 16.67 / p95 18.90 / max 61.00 ms (300 frames); frame work p50 10.00 / p95 12.00 / max 30.00 ms (300 frames); NVN submit+present p50 2.00 / p95 3.00 / max 5.00 ms (300 frames); GPU p50 9.80 / p95 14.20 / max 20.00 ms (292 frames);
    [dm] [nvn] pipelines up to frame 300: on the submit thread pipelines 150.5 ms, shader libraries 0.0 ms, predictions 3 / 1.0 ms; all threads: archive lookups found 10 / 2.0 ms, found none 2 / 0.5 ms, specializations 1 / 0.2 ms, bases compiled 2 / 50.0 ms; draws with a hybrid pipeline 0 (0 pulling pipelines made, 0 misses with no pulling base ready); background builds kicked 0, done 0, made by the draw 0, in flight 0; draws that waited:
    [dm] [nvn] frame interval up to frame 300: >16.7ms 6 / 300 frames, p99 33.40 ms
    [dm] [nvn] on-screen up to frame 300: 300 frames, dropped 5 (discarded 1), p99 33.30 ms; footprint 4100 MiB; brightness 0.50; thermal 0
    [dm] [longframe] frame 412 (21.80 s) whole frame 61.0 ms, submit+present 45.2 ms, GPU 12.0 ms; new pipelines 3 + shader libraries 1, 40.1 ms in all; texture uploads 0 first + 0 re-uploads, 0.0 MB / 0.0 ms; draws with a hybrid pipeline 0
    [dm] [longframe] frame 500 (25.00 s) whole frame 30.0 ms, submit+present 5.0 ms, GPU 25.0 ms; new pipelines 0 + shader libraries 0, 0.0 ms in all; texture uploads 4 first + 1 re-uploads, 12.5 MB / 8.0 ms; draws with a hybrid pipeline 0
    [dm] [longframe] frame 550 (27.00 s) whole frame 40.0 ms, submit+present 5.0 ms, GPU 35.0 ms; new pipelines 0 + shader libraries 0, 0.0 ms in all; texture uploads 0 first + 0 re-uploads, 0.0 MB / 0.0 ms; draws with a hybrid pipeline 0
    [dm] [nvn] timing up to frame 600: frame time p50 33.33 / p95 35.00 / max 70.00 ms (300 frames); frame work p50 20.00 / p95 22.00 / max 40.00 ms (300 frames); GPU p50 20.00 / p95 25.00 / max 30.00 ms (300 frames);
    [dm] [nvn] pipelines up to frame 600: on the submit thread pipelines 29.5 ms, shader libraries 0.0 ms, predictions 0 / 0.0 ms; all threads: archive lookups found 0 / 0.0 ms, found none 0 / 0.0 ms, specializations 0 / 0.0 ms, bases compiled 0 / 0.0 ms; draws with a hybrid pipeline 0 (0 pulling pipelines made, 0 misses with no pulling base ready); background builds kicked 0, done 0, made by the draw 0, in flight 0; draws that waited:
    [dm] [nvn] frame interval up to frame 600: >16.7ms 294 / 300 frames, p99 40.00 ms
    [dm] [nvn] on-screen up to frame 600: 300 frames, dropped 1 (discarded 0), p99 40.00 ms; footprint 4813 MiB; brightness 0.50; thermal 1
    [dm] [nvn] power up to frame 600: CPU energy 4.10 W, 136.7 mJ per frame (30.0 fps); CPU 230% (100 = one core), 85% of it on performance cores; wakeups 1200/s (out of platform idle 300); GPU 610.0 ms/s; thermal 1; top yielders: none
    [dm] [nvn] residency set up to frame 600: 12 objects; draw-pass entry barriers full 0 / saved 0
    [dm] front end: thermal state → 2 (30 s after launch)
    [dm] front end: Low Power Mode → on (40 s after launch)
    [dm] [nvn-mtl] memory up to frame 600: resident 4700 MB, GPU allocated 2910 MB, deferred-release queue 0, residency set 12, serial objects 3; headroom to the system memory limit 1330 MB
    [dm] [nvn-mtl] present command buffer GPU time over 600 presents through MetalFX: p50 1.200 ms, p95 1.500 ms, max 2.000 ms
    [dm] audio #1 device callbacks 4000: 512–512 frames each, 2.5 blocks queued on average at callback; in these 2000, 1 underruns, 10.7 ms zero-padded
    [dm] [nvn] timing up to frame 900: frame time p50 16.67 / p95 18.00 / max 20.00 ms (300 frames); GPU p50 9.00 / p95 13.00 / max 15.00 ms (300 frames);
    [dm] [nvn] pipelines up to frame 900: on the submit thread pipelines 0.0 ms, shader libraries 0.0 ms, predictions 0 / 0.0 ms
    [dm] [nvn] frame interval up to frame 900: >16.7ms 3 / 300 frames, p99 20.00 ms
    [dm] [nvn] on-screen up to frame 900: 300 frames, dropped 0 (discarded 0), p99 20.00 ms; footprint 4500 MiB; brightness 0.50; thermal 2
    [dm] [nvn] power up to frame 900: CPU energy 3.00 W, 50.0 mJ per frame (60.0 fps); CPU 200% (100 = one core), 80% of it on performance cores; wakeups 1100/s (out of platform idle 280); GPU 400.0 ms/s; thermal 2; top yielders: none
    [dm] front end: TV connected (1920x1080 points), the picture moves there at 1920x1080, console mode
    [dm] CRASH sig=11 addr=0x10 pc=main+0x1a2b3c lr=main+0x1a2b00 sp=0x16fdff000
    x0=0x0 x1=0x1 x2=0x2 x3=0x3 x4=0x4 x5=0x5
    """

    private func measures(_ text: String, seconds: Double? = 60, limitMiB: Int? = 6143) -> CartoucheGameMeasures {
        var reader = CartoucheGameLogReader()
        reader.read(text: text)
        return reader.measures(seconds: seconds, limitMiB: limitMiB)
    }

    func testReadsEveryMeasureOfASession() {
        let measures = measures(session)
        XCTAssertEqual(measures.frames, 900)
        XCTAssertEqual(measures.targetFps, 60)
        XCTAssertEqual(measures.frameMs, CartoucheGameMeasures.Times(p50: 16.67, p95: 18.9, p99: 33.4))
        XCTAssertEqual(measures.gpuMs, CartoucheGameMeasures.Times(p50: 9.8, p95: 14.2, p99: nil))
        XCTAssertEqual(measures.overTargetPercent, 33.67)
        XCTAssertEqual(measures.droppedPercent, 0.67)
        XCTAssertEqual(measures.stutters, CartoucheGameMeasures.Stutters(count: 3, perMinute: 3, shaders: 1, textures: 1, other: 1))
        XCTAssertEqual(measures.shaderStallMsPerMinute, 180)
        XCTAssertEqual(measures.prepare, CartoucheGameMeasures.Prepare(seconds: 21.43, lines: 13394))
        XCTAssertEqual(measures.cpu, CartoucheGameMeasures.CPU(watts: 3.55, percent: 215, performanceCoresPercent: 83))
        XCTAssertEqual(measures.gpuBusyMsPerSecond, 505)
        XCTAssertEqual(measures.thermal, CartoucheGameMeasures.Thermal(nominal: 0.5, fair: 0, serious: 0.5, critical: 0,
                                                                       seriousAfterMinutes: 0.5))
        XCTAssertEqual(measures.lowPowerMinutes, 0.3)
        XCTAssertEqual(measures.memory, CartoucheGameMeasures.Memory(peakMiB: 4813, exactPeak: false, gpuPeakMiB: 2910,
                                                                     lowestHeadroomMiB: 1330))
        XCTAssertNil(measures.guestFile)
        XCTAssertEqual(measures.upscaler, CartoucheGameMeasures.Upscaler(kind: "metalfx", gpuMs: 1.2))
        XCTAssertEqual(measures.audioUnderrunsPerMinute, 1)
        // An iPhone without a fold: nxnative splits it in portrait too.
        XCTAssertEqual(measures.display, CartoucheGameMeasures.Display(tv: true, foldSplit: false))
        XCTAssertEqual(measures.dlc, true)
        XCTAssertEqual(measures.end, CartoucheGameMeasures.End(kind: "crash", signal: 11, pc: "main+0x1a2b3c", lr: "main+0x1a2b00"))
    }

    /// 300 frames at 30 fps last twice as long as at 60: two thirds of the
    /// time went at 30.
    func testTheFrameRateIsWeightedByTime() {
        XCTAssertEqual(measures(session).fps, CartoucheGameMeasures.Rate(median: 30, low5: 30))
        let steady = (1...19).map { "[dm] [nvn] power up to frame \($0 * 300 + 300): CPU energy 3.00 W, 50.0 mJ per frame (60.0 fps); CPU 200% (100 = one core), 80% of it on performance cores; wakeups 1100/s (out of platform idle 280); GPU 400.0 ms/s; thermal 0; top yielders: none" }
        let slow = "[dm] [nvn] power up to frame 6300: CPU energy 3.00 W, 50.0 mJ per frame (20.0 fps); CPU 200% (100 = one core), 80% of it on performance cores; wakeups 1100/s (out of platform idle 280); GPU 400.0 ms/s; thermal 0; top yielders: none"
        let rate = measures((steady + [slow]).joined(separator: "\n")).fps
        XCTAssertEqual(rate?.median, 60)
        // 15 s at 20 fps out of 110 s: the slowest 5% of the time.
        XCTAssertEqual(rate?.low5, 20)
    }

    /// A stretch that held a pause, a frame of a minute while the game was
    /// behind the console, came out at 4.6 fps by the clock: it is left out
    /// of the rate, and a stretch that ran slowly still counts.
    func testAStretchThatHeldAPauseIsLeftOutOfTheFrameRate() {
        func stretch(_ upTo: Int, fps: String, longestMs: String) -> String {
            "[dm] [nvn] timing up to frame \(upTo): frame time p50 16.67 / p95 18.00 / max \(longestMs) ms (300 frames); GPU p50 9.00 / p95 13.00 / max 15.00 ms (300 frames);\n"
                + "[dm] [nvn] pipelines up to frame \(upTo): on the submit thread pipelines 0.0 ms, shader libraries 0.0 ms, predictions 0 / 0.0 ms\n"
                + "[dm] [nvn] power up to frame \(upTo): CPU energy 3.00 W, 50.0 mJ per frame (\(fps) fps); CPU 200% (100 = one core), 80% of it on performance cores; wakeups 1100/s (out of platform idle 280); GPU 400.0 ms/s; thermal 0; top yielders: none"
        }
        // 19 stretches at 60 fps, 95 s, and one at 20 fps, 15 s: the slowest
        // 5% of the time went at 20. A minute behind the console in a third
        // stretch would have made it 4.6.
        var stretches = Array(repeating: (fps: "60.0", longestMs: "20.00"), count: 19)
        stretches.insert((fps: "20.0", longestMs: "70.00"), at: 10)
        stretches.insert((fps: "4.6", longestMs: "60012.00"), at: 15)
        let lines = stretches.enumerated().map { stretch(600 + 300 * $0.offset, fps: $0.element.fps, longestMs: $0.element.longestMs) }
        let rate = measures(lines.joined(separator: "\n")).fps
        XCTAssertEqual(rate, CartoucheGameMeasures.Rate(median: 60, low5: 20))
        // A session whose every stretch held a pause has no rate, rather
        // than one its frame times would make up.
        XCTAssertNil(measures(stretch(600, fps: "4.6", longestMs: "60012.00")).fps)
        XCTAssertGreaterThanOrEqual(CartoucheGameLogReader.version, 2, "the server counts the slowest 5% from this reading on")
    }

    /// Without power lines, the rate comes from the frame times.
    func testTheFrameRateFallsBackOnFrameTimes() {
        let text = "[dm] [nvn] timing up to frame 300: frame time p50 33.33 / p95 35.00 / max 70.00 ms (300 frames);"
        XCTAssertEqual(measures(text).fps, CartoucheGameMeasures.Rate(median: 30, low5: 30))
    }

    func testAGameThatStoppedNearItsLimitMostLikelyRanOutOfMemory() {
        let low = "[dm] [nvn-mtl] memory up to frame 9000: resident 5900 MB, GPU allocated 3000 MB, deferred-release queue 0; headroom to the system memory limit 120 MB"
        XCTAssertEqual(measures(low).end?.kind, "memory-likely")
        let near = "[dm] [nvn] on-screen up to frame 9000: 300 frames, dropped 0 (discarded 0), p99 17.00 ms; footprint 6000 MiB; brightness 0.50; thermal 0"
        XCTAssertEqual(measures(near).end?.kind, "memory-likely")
        XCTAssertEqual(measures(near, limitMiB: nil).end?.kind, "unknown")
        let far = "[dm] [nvn] on-screen up to frame 9000: 300 frames, dropped 0 (discarded 0), p99 17.00 ms; footprint 3000 MiB; brightness 0.50; thermal 0"
        XCTAssertEqual(measures(far).end?.kind, "unknown")
    }

    /// A memory line of nxnative: the footprint and the headroom to the
    /// limit, each rounded down to the MiB (nvn_mtl.m, mtl_mem_stat).
    private func memoryLine(_ frame: Int, resident: Int, headroom: String) -> String {
        "[dm] [nvn-mtl] memory up to frame \(frame): resident \(resident) MB, GPU allocated 2000 MB, deferred-release queue 0, residency set 12, serial objects 3; headroom to the system memory limit \(headroom)"
    }

    private func onScreen(_ frame: Int, footprint: Int) -> String {
        "[dm] [nvn] on-screen up to frame \(frame): 300 frames, dropped 0 (discarded 0), p99 17.00 ms; footprint \(footprint) MiB; brightness 0.50; thermal 0"
    }

    /// The limit changes as a game plays: Cartouche read 6,144 MiB as it
    /// read the log, after the game, which had 8,192 at its peak and went
    /// over 6,144 (the telemetry of November 14).
    func testTheLimitIsTheOneTheGameHadAtItsPeak() {
        var reader = CartoucheGameLogReader()
        reader.read(text: [
            memoryLine(300, resident: 2900, headroom: "3243 MB"),
            memoryLine(3300, resident: 6500, headroom: "1691 MB"),
            // Game Mode off again, after the peak.
            memoryLine(6300, resident: 5000, headroom: "1143 MB"),
        ].joined(separator: "\n"))
        XCTAssertEqual(reader.limitAtPeakMiB, 8192)

        // The Mac writes no headroom; nor did a log without memory lines.
        var mac = CartoucheGameLogReader()
        mac.read(memoryLine(300, resident: 2900, headroom: "none"))
        XCTAssertNil(mac.limitAtPeakMiB)
        XCTAssertNil(CartoucheGameLogReader().limitAtPeakMiB)
        var huge = CartoucheGameLogReader()
        huge.read(memoryLine(300, resident: Int.max, headroom: "9223372036854775807 MB"))
        XCTAssertNil(huge.limitAtPeakMiB, "a number past any memory is none")
    }

    /// A game whose footprint ended 300 MiB under the limit Cartouche read
    /// later, but far under its own: the end says nothing of its memory.
    func testAGameFarFromTheLimitItHadDidNotRunOutOfMemory() {
        let far = memoryLine(9000, resident: 5900, headroom: "2291 MB") + "\n" + onScreen(9300, footprint: 5900)
        XCTAssertEqual(measures(far, limitMiB: 6144).end?.kind, "unknown")
        let near = memoryLine(9000, resident: 7000, headroom: "1191 MB") + "\n" + onScreen(9300, footprint: 7950)
        XCTAssertEqual(measures(near, limitMiB: 6144).end?.kind, "memory-likely")
        // Without a headroom, the limit Cartouche read.
        let mac = memoryLine(9000, resident: 5900, headroom: "none") + "\n" + onScreen(9300, footprint: 5900)
        XCTAssertEqual(measures(mac, limitMiB: 6144).end?.kind, "memory-likely")
    }

    /// An iPhone Duo unfolded, upright: nxnative puts the picture above the
    /// fold UIKit reports, and the controls under it (front_ios.m,
    /// DmLayout.h). Each division takes a line of its own.
    private let duoSplit = """
    [dm] front end: layout split, hinge 3, divisions (
        "{{0, 437}, {669, 24}} active=1"
    ), picture {{0, 60}, {669, 376}}, controls {{0, 461}, {669, 490}}
    """

    func testThePictureAndTheControlsOnEitherSideOfTheFold() {
        XCTAssertEqual(measures(duoSplit).display?.foldSplit, true)
        // As nxnative wrote it before its divisions took a line each.
        let oneLine = "[dm] front end: layout split, hinge 3, divisions (\"{{0, 437}, {669, 24}} active=0\"), picture {{0, 60}, {669, 376}}, controls {{0, 461}, {669, 490}}"
        XCTAssertEqual(measures(oneLine).display?.foldSplit, true)
    }

    /// nxnative splits an iPhone without a fold too, upright, at the middle
    /// of its screen: in November, 95 sessions out of 204 said a fold.
    func testAnIPhoneWithoutAFoldHasNone() {
        let upright = """
        [dm] front end: layout split, hinge 0, divisions (
        ), picture {{0, 136}, {402, 226}}, controls {{0, 437}, {402, 437}}
        """
        XCTAssertEqual(measures(upright).display?.foldSplit, false)
        let oneLine = "[dm] front end: layout split, hinge 0, divisions (), picture {{0, 136}, {402, 226}}, controls {{0, 437}, {402, 437}}"
        XCTAssertEqual(measures(oneLine).display?.foldSplit, false)
        // The Duo folded: its outer screen.
        let folded = """
        [dm] front end: layout split, hinge 1, divisions (
        ), picture {{0, 120}, {466, 262}}, controls {{0, 339}, {466, 339}}
        """
        XCTAssertEqual(measures(folded).display?.foldSplit, false)
    }

    /// A division the picture and the controls are not on either side of.
    func testADivisionTheLayoutDidNotSplitAt() {
        // The Duo unfolded on its side: the picture over the whole screen.
        let wide = """
        [dm] front end: layout overlay, hinge 3, divisions (
            "{{463, 0}, {24, 669}} active=1"
        ), picture {{0, 67}, {951, 535}}, controls {{0, 0}, {951, 669}}
        """
        XCTAssertEqual(measures(wide).display?.foldSplit, false)
        // A division taller than wide, upright: split at the middle.
        let tall = """
        [dm] front end: layout split, hinge 3, divisions (
            "{{322, 0}, {24, 951}} active=1",
            "{{0, 100}, {200, 24}} active=0"
        ), picture {{0, 120}, {669, 376}}, controls {{0, 475.5}, {669, 475.5}}
        """
        XCTAssertEqual(measures(tall).display?.foldSplit, false)
        // The picture on the TV.
        let tv = """
        [dm] front end: layout pad only (picture on the TV), hinge 3, divisions (
            "{{0, 437}, {669, 24}} active=1"
        ), picture {{0, 0}, {0, 0}}, controls {{0, 0}, {669, 951}}
        """
        XCTAssertEqual(measures(tv).display?.foldSplit, false)
    }

    /// A line another part of nxnative wrote in the middle of the list:
    /// the layout is left out, the line is read.
    func testAListCutByAnotherLineIsLeftOut() {
        let cut = """
        [dm] front end: layout split, hinge 3, divisions (
        [dm] front end: thermal state → 2 (30 s after launch)
            "{{0, 437}, {669, 24}} active=1"
        ), picture {{0, 60}, {669, 376}}, controls {{0, 461}, {669, 490}}
        """
        let measures = measures(cut, seconds: 60)
        XCTAssertEqual(measures.display?.foldSplit, false)
        XCTAssertEqual(measures.thermal?.serious, 0.5)
        // The next layout reads as before.
        XCTAssertEqual(self.measures(cut + "\n" + duoSplit).display?.foldSplit, true)
    }

    func testABootThatFailedBeforeAnyFrame() {
        let failed = "[RED] boot: Documents/romfs.img is not the image this build needs (verdict 2); not used\n[RED] boot: no RomFS for this game"
        XCTAssertEqual(measures(failed).end?.kind, "boot-failed")
        // A warning at boot, then frames: the game ran.
        let warned = failed + "\n[dm] [nvn] timing up to frame 300: frame time p50 16.67 / p95 18.90 / max 61.00 ms (300 frames);"
        XCTAssertEqual(measures(warned).end?.kind, "unknown")
    }

    /// A game nxnative draws with Vulkan writes no [nvn] line, but a [vk]
    /// frame line for its first three frames and every 300, with the draws
    /// since the line before (frame_end in hle_vk.m at nxnative 2dacca8):
    /// Super Mario Galaxy's sessions drew no frame for Cartouche until it
    /// read them, as nxnative told us to (seedds/nxnative#2998). They time
    /// nothing, so the frame figures and the stutters stay out.
    func testAGameDrawnWithVulkanCountsItsFramesFromItsFrameLines() {
        func line(_ frame: Int, draws: Int, frames: Int) -> String {
            "[dm] [vk] frame \(frame): draws \(draws) (skipped 0), dispatches 0 (skipped 0), passes 2, submits 1, copies 3 (since the last record, \(frames) frames); pipelines so far 41, buffer memory 96.0 MB"
        }
        let galaxy = measures("""
        [dm] [vk] CreateDevice: 1 queues; extensions VK_KHR_swapchain
        \(line(1, draws: 0, frames: 1))
        \(line(2, draws: 14, frames: 1))
        \(line(3, draws: 14, frames: 1))
        \(line(300, draws: 251_220, frames: 300))
        \(line(600, draws: 248_013, frames: 300))
        """)
        XCTAssertEqual(galaxy.frames, 600)
        XCTAssertNil(galaxy.fps)
        XCTAssertNil(galaxy.frameMs)
        XCTAssertNil(galaxy.stutters)
        XCTAssertEqual(galaxy.end?.kind, "unknown")
        // Lines without a draw say nothing was drawn: a boot that failed
        // stays one.
        let black = measures("[RED] boot: no RomFS for this game\n" + line(1, draws: 0, frames: 1) + "\n" + line(2, draws: 0, frames: 1))
        XCTAssertNil(black.frames)
        XCTAssertEqual(black.end?.kind, "boot-failed")
        XCTAssertEqual(measures(line(300, draws: 9, frames: 300) + "\n[RED] boot: no RomFS for this game").end?.kind, "unknown")
    }

    func testTheGuestFileGivesTheExactPeak() {
        let line = "[dm] [mem] guest file: 2.10 GB allocated on disk, 1.50 GB dirty in memory (12 ms to count, every 10 s), 0.20 GB given back as holes; process read 3.00 GB, 1200 page-ins, logical writes 2.50 GB; footprint 4.20 GB (internal 3.90, compressed 0.30, peak so far 4.75), file pages mapped (external) 1.10 GB; 40.0 GB free on its disk (42.0 with what the system can purge)"
        let measures = measures(line)
        XCTAssertEqual(measures.guestFile, true)
        XCTAssertEqual(measures.memory?.peakMiB, 4864)
        XCTAssertEqual(measures.memory?.exactPeak, true)
    }

    func testACrashKeepsOnlyModuleOffsets() {
        let raw = measures("[dm] CRASH sig=10 (stderr held for 1 s, no dump) pc=0x1048f3a10 lr=subsdk0+0x4c10")
        XCTAssertEqual(raw.end, CartoucheGameMeasures.End(kind: "crash", signal: 10, pc: nil, lr: "subsdk0+0x4c10"))
        XCTAssertNil(CartoucheGameLogReader.location("/var/mobile/x+0x10"))
        XCTAssertNil(CartoucheGameLogReader.location("main+0x"))
        XCTAssertEqual(CartoucheGameLogReader.location("_ZN2nn2os4WaitEv+0x3c"), "_ZN2nn2os4WaitEv+0x3c")
    }

    /// The system took the GPU away from the game for the GPU errors it
    /// caused, and nxnative stopped it (gpu_lost_check in nvn_mtl.m, and
    /// front_gpu_lost in front_mac.m, at nxnative 8857684): an iPhone or an
    /// iPad aborts it, as Fire Emblem's on an iPad Pro did twice on
    /// 15 November; a Mac tells the player and quits it, without a crash
    /// line. Any other abort says no cause.
    func testAGameThatLostTheGPUSaysWhy() {
        let iPad = measures("""
        [dm] [nvn-mtl] [RED] command buffer execution error: The operation couldn’t be completed. (MTL4CommandQueueErrorDomain error 1.)
        [dm] [nvn-mtl] [RED] GPU access revoked: the segment command buffer was ignored (fences back 7127 of 7127); macOS runs none of this process's GPU work any more, so the game stops
        [dm] [nvn-mtl] FATAL GPU access revoked: macOS runs none of this process's GPU work any more
        [dm] CRASH sig=6 addr=__pthread_kill+0x8 pc=__pthread_kill+0x8 lr=pthread_kill+0x10c sp=0x16beaa1b0
        """)
        XCTAssertEqual(iPad.end, CartoucheGameMeasures.End(kind: "crash", signal: 6, pc: "__pthread_kill+0x8",
                                                           lr: "pthread_kill+0x10c", cause: "gpuLost"))
        let mac = measures("""
        [dm] [nvn-mtl] [RED] GPU access revoked: the display command buffer was ignored (fences back 812 of 815); macOS runs none of this process's GPU work any more, so the game stops
        [dm] front end: the GPU no longer runs the game's work; telling the player and quitting
        """)
        XCTAssertEqual(mac.end, CartoucheGameMeasures.End(kind: "crash", cause: "gpuLost"))
        let abort = measures("[dm] CRASH sig=6 addr=__pthread_kill+0x8 pc=__pthread_kill+0x8 lr=pthread_kill+0x10c sp=0x16beaa1b0")
        XCTAssertEqual(abort.end, CartoucheGameMeasures.End(kind: "crash", signal: 6, pc: "__pthread_kill+0x8", lr: "pthread_kill+0x10c"))
    }

    /// nxnative stopped the game, whose memory it kept in files, once the
    /// room on their disk ran out (exit code 87, CartoucheGameRoom): from
    /// the sixth reading on, its end says so, close to the memory limit as
    /// well, where it read as iOS's stop for the memory before. Its going
    /// on while iOS counts enough is no stop.
    func testAGameNxnativeStoppedForLackOfRoomSaysWhy() {
        let stop = "[dm] [RED] [mem] guest file: 2.4 GB free on its disk (47.2 with what the system can purge), 1.8 GB of it still to be taken by dirty pages: under 2.0 GB left, stopping the game"
        XCTAssertGreaterThanOrEqual(CartoucheGameLogReader.version, 6)
        XCTAssertEqual(measures(stop).end, CartoucheGameMeasures.End(kind: "unknown", cause: "diskFull"))
        let near = """
        [dm] [nvn-mtl] memory up to frame 300: resident 5900 MB, GPU allocated 2100 MB, deferred-release queue 8; headroom to the system memory limit 243 MB
        \(stop)
        """
        XCTAssertEqual(measures(near).end, CartoucheGameMeasures.End(kind: "unknown", cause: "diskFull"))
        let behind = measures(stop).with(CartoucheGameProcess(limitMiB: 6144, peakMiB: 6000, lastAvailableMiB: 100, quit: false, screens: []),
                                         nearLimit: true)
        XCTAssertEqual(behind.end, CartoucheGameMeasures.End(kind: "unknown", cause: "diskFull"))
        let goingOn = "[dm] [mem] guest file: 4.9 GB free on its disk, less 2.9 GB for dirty pages, is under 2.0 GB, but 47.2 GB with what the system can purge: going on (stopping under 1.0 GB of f_bavail)"
        XCTAssertEqual(measures(goingOn).end, CartoucheGameMeasures.End(kind: "unknown"))
    }

    /// The pipeline archive nxnative made on the Mac, as the game found it
    /// at its start (pso_bundle_open in nvn_mtl.m, at nxnative 2f959ede):
    /// one for another GPU is what decision 174 counts, and the bases the
    /// device then built itself, how long it waited. Never the path, nor
    /// the GPUs the archive has.
    func testThePipelineArchiveTheGameFoundAndTheBasesTheDeviceBuilt() throws {
        let otherGPU = measures("""
        [dm] [nvn-mtl] archive admission: 1 files, 622.8 MiB; free address space 61000.0 MiB, largest gap 60000.0 MiB, runtime reserve 2048.0 MiB: Metal 4
        [dm] [nvn-mtl] pipeline archive bundled with the app: none for this GPU (applegpu_g19p; /private/var/containers/Bundle/Application/5A3C/ZeldaBreathOfTheWild.app/pso has applegpu_g18p.mtl4a): the bases are built on the device
        [dm] [nvn-mtl] pipeline prebuild: 15767 shader pairs of /var/mobile/Containers/Data/Application/0F1E/Documents/shader_pairs.tsv, 6 workers (prepare step, before the first frame)
        [dm] [nvn-mtl] pipeline prebuild: 8000 of 15767 pairs, 8000 built, 0 already archived, 0 left to the draws, 0 failed, 201 s
        [dm] [nvn-mtl] pipeline prebuild done: 15767 pairs, 15700 bases built, 0 already archived, 67 left to the draws, 0 failed, 412.3 s; 3 times a pair was put back while another capture had one of its shader functions (fn_claim)
        [dm] [nvn-mtl] pipeline archive bundled with the app: /private/var/containers/Bundle/Application/5A3C/ZeldaBreathOfTheWild.app/pso/applegpu_g18p.mtl4a, 622.8 MB, opened in 555.0 ms
        """)
        XCTAssertEqual(otherGPU.pipelineArchive, "otherGPU", "the first line of a start says it")
        XCTAssertEqual(otherGPU.prebuild, CartoucheGameMeasures.Prebuild(seconds: 412.3, built: 15700, archived: 0))
        let json = String(decoding: try JSONEncoder().encode(otherGPU), as: UTF8.self)
        XCTAssertFalse(json.contains("g18p") || json.contains("g19p") || json.contains("/var/"), "no GPU, no path")

        let opened = measures("""
        [dm] [nvn-mtl] pipeline archive bundled with the app: /private/var/containers/Bundle/Application/5A3C/Zelda, Breath.app/pso/applegpu_g18p.mtl4a, 622.8 MB, opened in 555.0 ms
        [dm] [nvn-mtl] pipeline prebuild done: 15767 pairs, 0 bases built, 15767 already archived, 0 left to the draws, 0 failed, 0.4 s; 0 times a pair was put back while another capture had one of its shader functions (fn_claim)
        """)
        XCTAssertEqual(opened.pipelineArchive, "opened")
        XCTAssertEqual(opened.prebuild, CartoucheGameMeasures.Prebuild(seconds: 0.4, built: 0, archived: 15767))
        XCTAssertEqual(measures("[dm] [nvn-mtl] pipeline archive bundled with the app: this system cannot open /private/var/containers/Bundle/Application/5A3C/Z.app/pso/applegpu_g18p.mtl4a (applegpu_g18p found in archive is not compatible with current OS; made for another system version, or an OS update changed the GPU compiler): the bases are built on the device").pipelineArchive,
                       "otherSystem")
        XCTAssertEqual(measures("[dm] [nvn-mtl] [RED] pipeline archive bundled with the app: /private/var/containers/Bundle/Application/5A3C/Z.app/pso/applegpu_g18p.mtl4a is not a pipeline archive: the bases are built on the device").pipelineArchive,
                       "unreadable")
        // The prewarm lists' archive is another one; a game built without
        // an archive says nothing of it.
        let none = measures("[dm] [nvn-mtl] prewarm archive bundled with the app: 2 of 2 files, 2 with an index of 300 bases, 40.0 MB, opened in 3.0 ms")
        XCTAssertNil(none.pipelineArchive)
        XCTAssertNil(none.prebuild)
        XCTAssertGreaterThanOrEqual(CartoucheGameLogReader.version, 7, "before 7, the archive was absent whatever the game found")
    }

    /// The bundled archive as nxnative's 2ef7b9c57 (15 December 2026) and
    /// the later ones write it once opened: with an index of its pipelines,
    /// one that holds the compute pipelines alone, and one in several files.
    func testAnArchiveOpenedWithItsIndex() {
        for held in [
            ", 622.8 MB, indexed 14022 pipelines, opened in 41.0 ms",
            ", 3.1 MB (compute only), opened in 2.4 ms",
            ", 3.1 MB (compute only), indexed 300 pipelines, opened in 2.4 ms",
            " and 1 more file, 4200.6 MB, 2 indexed (28044 pipelines), opened in 96.3 ms",
            " and 3 more files, 9001.2 MB (3 with render bases), 4 indexed (61200 pipelines), opened in 180.7 ms",
        ] {
            let line = "[dm] [nvn-mtl] pipeline archive bundled with the app: /private/var/containers/Bundle/Application/5A3C/Zelda, Breath.app/pso/applegpu_g18p.mtl4a" + held
            XCTAssertEqual(measures(line).pipelineArchive, "opened", held)
        }
        XCTAssertGreaterThanOrEqual(CartoucheGameLogReader.version, 11, "before 11, such an archive was absent")
    }

    /// A Mac's game says nothing of its add-on content as it starts: only
    /// how many of them it was told of, once it asks.
    func testAddOnContentOnAMac() {
        let bundle = "/Users/x/Games/Zelda.app/Contents/PlugIns/AddOnContent.bundle/Contents/Resources/aoc"
        XCTAssertEqual(measures("[dm] aoc: reporting 2 add-on contents {1,2} (\(bundle))").dlc, true)
        XCTAssertEqual(measures("[dm] aoc: reporting 10 add-on contents {1,2,3,4,5,6,7,8,9,10} (\(bundle))").dlc, true)
        XCTAssertEqual(measures("[dm] aoc: reporting 0 add-on contents {} (no DM_AOC_DIR)").dlc, false)
        XCTAssertGreaterThanOrEqual(CartoucheGameLogReader.version, 11, "before 11, dlc was false for every game of a Mac")
    }

    /// The picture's line as nxnative's 9143b6ff6 (23 November 2026) and the
    /// later ones write it, with its intervals before the footprint. Nothing
    /// else tells the dropped frames, nor the memory's peak on a Mac.
    func testThePicturesLineWithItsIntervals() {
        let measures = measures("""
        [dm] [nvn] on-screen up to frame 300: 300 frames, dropped 12 (discarded 2), p99 50.10 ms; intervals at the hold / one vsync longer / two or more 286 / 9 / 3; footprint 4100 MiB; brightness 0.50; thermal 0
        [dm] [nvn] on-screen up to frame 600: 300 frames, dropped 3 (discarded 0), p99 33.40 ms; intervals at the hold / one vsync longer / two or more 297 / 3 / 0; footprint 4813 MiB; brightness -1.00; thermal 2
        [dm] [nvn] power up to frame 600: CPU energy 4.10 W, 136.7 mJ per frame (30.0 fps); CPU 230% (100 = one core), 85% of it on performance cores; wakeups 1200/s (out of platform idle 300); GPU 610.0 ms/s; thermal 1; top yielders: main 3
        """, seconds: 120)
        XCTAssertEqual(measures.frames, 600)
        XCTAssertEqual(measures.droppedPercent, 2.5)
        XCTAssertEqual(measures.memory, CartoucheGameMeasures.Memory(peakMiB: 4813, exactPeak: false, gpuPeakMiB: nil,
                                                                     lowestHeadroomMiB: nil))
        XCTAssertEqual(measures.thermal, CartoucheGameMeasures.Thermal(nominal: 1, fair: 0, serious: 1, critical: 0,
                                                                       seriousAfterMinutes: 1))
        XCTAssertGreaterThanOrEqual(CartoucheGameLogReader.version, 11, "before 11, droppedPercent was absent for such a game")
    }

    /// Whatever nxnative adds to the picture's line, or takes from it, each
    /// measure left there is read; a line the game's end cut short gives
    /// those it had finished.
    func testThePicturesLineIsReadPieceByPiece() {
        let start = "[dm] [nvn] on-screen up to frame 300: 300 frames, dropped 6 "
        let added = measures(start + "(discarded 1, late 5); a new measure 7; footprint 3000 MiB (peak 3100); another 8; thermal 1; the last 9")
        XCTAssertEqual(added.droppedPercent, 2)
        XCTAssertEqual(added.memory?.peakMiB, 3000)
        XCTAssertEqual(added.thermal?.fair, 1)
        let taken = measures(start + "(discarded 1), p99 33.30 ms")
        XCTAssertEqual(taken.droppedPercent, 2)
        XCTAssertNil(taken.memory)
        XCTAssertNil(taken.thermal)
        // What the system did not tell nxnative, which writes -1.
        let untold = measures(start + "(discarded 1), p99 33.30 ms; footprint -1 MiB; brightness -1.00; thermal -1")
        XCTAssertEqual(untold.droppedPercent, 2)
        XCTAssertNil(untold.memory)
        XCTAssertNil(untold.thermal)
        XCTAssertNil(measures("[dm] [nvn] on-screen up to frame 300: 300 frames, dropped 1").droppedPercent, "a count cut short")
        XCTAssertNil(measures(start + "(discarded 1), p99 33.30 ms; footprint 30").memory, "a footprint cut short")
    }

    /// Lines it does not know, and numbers it cannot read, leave the
    /// measures out rather than wrong.
    func testUnknownLinesAndBadNumbersAreLeftOut() {
        let text = """
        [dm] something else entirely
        [dm] [nvn] power up to frame 600: CPU energy 18446744073.71 W, nan mJ per frame (nan fps); CPU 230% (100 = one core), 85% of it on performance cores; wakeups 1/s (out of platform idle 1); GPU 610.0 ms/s; thermal 0
        [dm] [nvn] on-screen up to frame 300: 300 frames, dropped 400 (discarded 0), p99 33.30 ms; footprint -1 MiB; brightness 0.50; thermal 0
        """
        let measures = measures(text, seconds: nil)
        XCTAssertNil(measures.fps)
        XCTAssertNil(measures.cpu)
        XCTAssertNil(measures.droppedPercent)
        XCTAssertNil(measures.memory)
        XCTAssertNil(measures.thermal)
        XCTAssertEqual(measures.end?.kind, "unknown")
        XCTAssertEqual(measures.dlc, false)
    }

    /// The mods the game took, from the line nxnative writes as it reads
    /// the env.txt Cartouche wrote them in (CartoucheMods): their number,
    /// never their names.
    func testTheModsTheGameTookAreCounted() {
        let iPhone = "boot: env DM_ROMFS_OVERLAY=/var/mobile/Containers/Data/Application/0F1E/Documents/Data/Application/5A3C/Documents/mods/HD (v2)/romfs:/var/mobile/Containers/Data/Application/0F1E/Documents/Data/Application/5A3C/Documents/mods/Music/romfs (env.txt)"
        XCTAssertEqual(measures(iPhone + "\n" + session).mods, 2)
        let mac = "launcher: env DM_ROMFS_OVERLAY=/Users/player/Library/Application Support/nxnative/0100F2C0115B6000/mods/HD/romfs (/Users/player/Library/Application Support/nxnative/0100F2C0115B6000/env.txt)"
        XCTAssertEqual(measures(mac).mods, 1)
        XCTAssertNil(measures(session).mods)
    }

    /// The cheats the game ran, from the line nxnative writes once it read
    /// the file of its build (CartoucheCheats): their number, never their
    /// names; the last count after "Reload cheats" on the Mac.
    func testTheCheatsTheGameRanAreCounted() {
        let read = "[dm] cheats: /var/mobile/Containers/Data/Application/5A3C/Documents/cheats/DF154E1D08E39646.txt: build DF154E1D08E39646: 6 cheats (1 master, 3 on, 1 broken, 5 runnable)"
        XCTAssertEqual(measures(read + "\n" + session).cheats, 3)
        let reloaded = read + "\n" + read.replacingOccurrences(of: "3 on", with: "2 on")
        XCTAssertEqual(measures(reloaded).cheats, 2)
        XCTAssertNil(measures("[dm] cheats: off (neither DM_CHEATS nor DM_ROOT is set)\n" + session).cheats)
        XCTAssertNil(measures(session).cheats)
    }

    /// The Miis of a game, from nxnative's lines (hle_mii.c, hle_fs.c):
    /// heads from the player's own console files, or from nxnative's blank
    /// stand-in; the console's Miis it listed, 0 without them; nothing for a
    /// game that never asked for a Mii.
    func testTheMiisOfAGameSayWhoseHeadsTheyHad() {
        let own = "fs mount system data MiiResource: 0100000000000802 from /var/mobile/Containers/Data/Application/0F1E/Documents/system/sysdata/0100000000000802\n"
            + "mii: 12 Miis of the console's database from /var/mobile/Containers/Data/Application/0F1E/Documents/system/save/8000000000000030/MiiDatabase.dat\n"
            + "mii: Database::Initialize (the six default Miis, 12 of the console's own, 0 made in the host's editor)"
        XCTAssertEqual(measures(own + "\n" + session).mii, CartoucheGameMeasures.Mii(heads: "console", miis: 12))
        let blank = "mii: Mii model system data is the host's stand-in (every texture part one blank 8x4 texture, every shape one degenerate triangle: Mii heads draw nothing) in /tmp/x_sysdata/mii\n"
            + "mii: Database::Initialize (the six default Miis, 0 of the console's own, 0 made in the host's editor)"
        XCTAssertEqual(measures(blank).mii, CartoucheGameMeasures.Mii(heads: "blank", miis: 0))
        // A Switch 2 game's own heads, on the Mac; another system data is not the Miis'.
        XCTAssertEqual(measures("fs mount system data MiiResource: 0400000000000849 from /Users/player/Library/Application Support/nxnative/system/sysdata/0400000000000849").mii,
                       CartoucheGameMeasures.Mii(heads: "console", miis: nil))
        XCTAssertNil(measures("fs mount system data NgWord: 0100000000000806 from /x/sysdata/0100000000000806").mii)
        XCTAssertNil(measures("[RED] fs mount system data MiiResource: the host has no 0400000000000849 (a console's own goes in <DM_SYSTEM_DIR>/sysdata/0400000000000849)").mii)
        XCTAssertNil(measures(session).mii)
    }

    /// The pictures the game saved to its album, from the line nxnative
    /// writes for each (hle_album.c), and those it asked for that nxnative
    /// did not save: their number, never their names or their folder.
    func testThePicturesTheGameSavedToItsAlbumAreCounted() throws {
        let iPhone = """
        [dm] album::SaveScreenshot 1920x1080 (orient=0) -> /var/mobile/Containers/Data/Application/0F1E/Documents/Data/Application/5A3C/Documents/album/20261128_214502_0100F2C0115B6000.png
        [dm] album::SaveScreenshot 1920x1080 (orient=0) -> /var/mobile/Containers/Data/Application/0F1E/Documents/Data/Application/5A3C/Documents/album/20261128_214502_0100F2C0115B6000_01.png
        [dm] [RED] album::SaveScreenshot cannot create temp file in /var/mobile/x/album (errno=28: No space left on device)
        """
        let measures = measures(iPhone + "\n" + session)
        XCTAssertEqual(measures.album, CartoucheGameMeasures.Album(saved: 2, failed: 1))
        let json = String(decoding: try JSONEncoder().encode(measures), as: UTF8.self)
        XCTAssertFalse(json.contains("album/"), json)
        XCTAssertFalse(json.contains(".png"), json)
        let mac = "[dm] album::SaveScreenshot 1280x720 (orient=0) -> /Users/player/Pictures/nxnative/0100F2C0115B6000/20261128_214502_0100F2C0115B6000.png"
        XCTAssertEqual(self.measures(mac).album, CartoucheGameMeasures.Album(saved: 1, failed: 0))
        // A picture of the screen itself, which nxnative does not take.
        XCTAssertEqual(self.measures("[dm] album::SaveCurrentScreenshot (not implemented)").album,
                       CartoucheGameMeasures.Album(saved: 0, failed: 1))
        XCTAssertNil(self.measures(session).album)
        XCTAssertGreaterThanOrEqual(CartoucheGameLogReader.version, 8, "before 8, the album was absent whatever the game saved")
    }

    /// The newest prewarm list of nxnative's, which Cartouche put beside the
    /// saves, as the game read it at its start (warm_parse_cap in nvn_mtl.m,
    /// at nxnative c3ff3e79): its lines, not those of the list the app
    /// carries, of the same name in its dm folder, nor this device's own;
    /// and the rows an iPhone's bounded prewarm left out. Never a path.
    func testTheNewestPrewarmListTheGameRead() throws {
        let iPhone = """
        [dm] [nvn-mtl] pipeline prewarm list /var/mobile/Containers/Data/Application/0F1E/Documents/Data/Application/5A3C/Documents/pso_user.tsv: 2132 lines
        [dm] [nvn-mtl] pipeline prewarm list /private/var/containers/Bundle/Application/5A3C/Zelda, Breath.app/dm/pso_manifest.tsv.gz: 16029 lines
        [dm] [nvn-mtl] pipeline prewarm list /var/mobile/Containers/Data/Application/0F1E/Documents/Data/Application/5A3C/Documents/pso_manifest.tsv.gz: 16412 lines
        [dm] [nvn-mtl] pipeline prewarm: capped at 6000 rows (12544 more skipped; user list prioritized; DM_PSO_WARM_MAX=0 disables)
        """
        let measures = measures(iPhone + "\n" + session)
        XCTAssertEqual(measures.prewarmLists, CartoucheGameMeasures.PrewarmLists(downloaded: 16412, skipped: 12544))
        let json = String(decoding: try JSONEncoder().encode(measures), as: UTF8.self)
        XCTAssertFalse(json.contains("/var/") || json.contains("pso_"), json)
        // On the Mac, every row is prepared.
        let mac = """
        [dm] [nvn-mtl] pipeline prewarm list /Users/player/Applications/Zelda.app/Contents/Resources/dm/pso_manifest.tsv.gz: 16029 lines
        [dm] [nvn-mtl] pipeline prewarm list /Users/player/Library/Application Support/nxnative/01007EF00011E000/pso_manifest.tsv.gz: 16412 lines
        [dm] [nvn-mtl] pipeline prewarm list /Users/player/Library/Application Support/nxnative/01007EF00011E000/pso_user.tsv: 812 lines
        """
        XCTAssertEqual(self.measures(mac).prewarmLists, CartoucheGameMeasures.PrewarmLists(downloaded: 16412, skipped: nil))
        // A game that read only the list it carries, as one built before
        // nxnative's 5ffc5907 does.
        XCTAssertNil(self.measures("[dm] [nvn-mtl] pipeline prewarm list /x/Z.app/dm/pso_manifest.tsv.gz: 16029 lines").prewarmLists)
        XCTAssertNil(self.measures(session).prewarmLists)
        XCTAssertGreaterThanOrEqual(CartoucheGameLogReader.version, 9, "before 9, prewarmLists was absent whatever the game read")
    }

    /// The shaders the game asked for that its build does not have, such as
    /// those a mod brings, from the line nxnative writes for each, in the
    /// three ways it draws a game (nvn_mtl.m, hle_vk.m and hle_gl.m at
    /// nxnative 7ee2867f): how many, each once however often the game asks
    /// for it, never which.
    func testTheShadersTheGamesBuildDoesNotHave() throws {
        let nvn = """
        [dm] [nvn-mtl] [RED] shader 00a1b2c3d4e5f607 is not in the shader map (DM_NVN_SHDUMP=directory saves its control section and code area)
        [dm] [nvn-mtl] [RED] shader f0a1b2c3d4e5f607 is not in the shader map (DM_NVN_SHDUMP=directory saves its control section and code area)
        [dm] [nvn-mtl] [RED] shader 00a1b2c3d4e5f607 is not in the shader map (DM_NVN_SHDUMP=directory saves its control section and code area)
        """
        let measures = measures(nvn + "\n" + session)
        XCTAssertEqual(measures.missingShaders, 2)
        let json = String(decoding: try JSONEncoder().encode(measures), as: UTF8.self)
        XCTAssertFalse(json.contains("a1b2c3d4e5f607"), json)
        // With Vulkan, the device tries to translate it itself first, and
        // may say why it could not.
        let vulkan = """
        [dm] [vk] [RED] shader 10a1b2c3d4e5f607 (2188 bytes of SPIR-V) is not in the library
        [dm] [vk] [RED] shader 20a1b2c3d4e5f607 (960 bytes of SPIR-V) is not in the library (runtime compile failed: program_source:12:9: error: use of undeclared identifier)
        [dm] [vk] [RED] draws skipped: the pipeline of shaders 10a1b2c3d4e5f607 30a1b2c3d4e5f607 was not built
        """
        XCTAssertEqual(self.measures(vulkan).missingShaders, 2)
        let openGL = """
        [dm] [gl] [RED] vertex shader 40a1b2c3d4e5f607 (552 bytes of GLSL) is not in the library (DM_GL_CAPTURE collects it)
        [dm] [gl] [RED] fragment shader 50a1b2c3d4e5f607 (1310 bytes of GLSL) is not in the library (DM_GL_CAPTURE collects it)
        [dm] [gl] [RED] fragment shader 60a1b2c3d4e5f607 (98 bytes of GLSL) is not in the library (DM_GL_CAPTURE collects it)
        """
        XCTAssertEqual(self.measures(openGL).missingShaders, 3)

        // Not the rows of a prewarm list made with another version of the
        // game, nor a shader its build knows and left out, as one built for
        // a Mac with --seen-shaders does, nor a line whose key is none.
        let others = """
        [dm] [nvn-mtl] pipeline prewarm done: shaders 12405 / render pipelines 11665 (specialized fragment skipped 0) / compute pipelines 61, background time 158.2 ms; shader keys not in the shader map (another game version) 13
        [dm] [nvn-mtl] [RED] failed to load shader 70a1b2c3d4e5f607_b: cannot open
        [dm] [nvn-mtl] [RED] shader 70a1b2c3d4e5f607 (fragment) failed to load: build the shaders with dm/gfx/tools/dmsh_build.py first
        [dm] [nvn-mtl] [RED] shader 70a1b2c3 is not in the shader map (DM_NVN_SHDUMP=directory saves its control section and code area)
        [dm] [nvn-mtl] [RED] shader the-key-of-none! is not in the shader map (DM_NVN_SHDUMP=directory saves its control section and code area)
        """
        XCTAssertNil(self.measures(others).missingShaders)
        // A build that has every shader the game asked for.
        XCTAssertNil(self.measures(session).missingShaders)
        XCTAssertGreaterThanOrEqual(CartoucheGameLogReader.version, 12, "before 12, missingShaders was absent whatever the game's build lacked")
    }

    /// nxnative's frame generation, for a game held at 30 fps with Frame
    /// generation on (nvn_fg.inc and nvn_mtl.m at nxnative b9191435): the
    /// frames it made and showed, as its last count on the display link
    /// says, the presents it showed without theirs while frames dropped, and
    /// its GPU time per frame; or why it made none. Never the picture's size.
    func testTheFramesNxnativesFrameGenerationMade() throws {
        let made = """
        [dm] [nvn-mtl] frame generation (DM_FRAMEGEN=1): synthesizes a halfway frame between each two 30 fps presents on the display link
        [dm] [nvn-mtl] frame generation: present snapshots on with a ring of 3 (DM_PRESENT_SNAP=0)
        [dm] [nvn-mtl] frame generation: synthesizer 1920x1080 format 80 (motion 480x270, pick 960x540), ready in 3.2 ms
        [dm] [nvn-mtl] frame generation: GPU time over 600 generated frames: p50 4.850 ms, p95 5.900 ms, max 7.100 ms (1920x1080)
        [dm] [nvn-mtl] frame generation: GPU time over 600 generated frames: p50 5.100 ms, p95 6.200 ms, max 9.000 ms (1920x1080)
        [dm] [nvn-mtl] frame generation: GPU time over 600 generated frames: p50 4.950 ms, p95 6.000 ms, max 8.000 ms (1920x1080)
        [dm] [nvn-mtl] frame generation on the display link: 1800 generated frames shown, each followed by its present's own picture; 12 of those skipped for a newer present; presents shown without theirs while frames dropped: 30 late or after a late one, 9 taken over dropped ones or after them
        [dm] [nvn-mtl] frame generation: 1800 frames generated, history reset 2 times
        [dm] [nvn-mtl] frame generation on the display link: 3600 generated frames shown, each followed by its present's own picture; 20 of those skipped for a newer present; presents shown without theirs while frames dropped: 41 late or after a late one, 15 taken over dropped ones or after them
        """
        let measures = measures(made + "\n" + session)
        XCTAssertEqual(measures.frameGeneration,
                       CartoucheGameMeasures.FrameGeneration(state: "on", shown: 3600, skipped: 20, paused: 56, gpuMs: 4.95))
        // The upscaler's own line is still the upscaler's.
        XCTAssertEqual(measures.upscaler, CartoucheGameMeasures.Upscaler(kind: "metalfx", gpuMs: 1.2))
        let json = String(decoding: try JSONEncoder().encode(measures), as: UTF8.self)
        XCTAssertFalse(json.contains("1920") || json.contains("1080"), json)

        // A session shorter than its first count.
        let on = "[dm] [nvn-mtl] frame generation (DM_FRAMEGEN=1): synthesizes a halfway frame between each two 30 fps presents on the display link"
        XCTAssertEqual(self.measures(on).frameGeneration, CartoucheGameMeasures.FrameGeneration(state: "on"))
        // None made: a GPU without Metal 4, a picture's format the
        // synthesizer does not take, or a part of it it could not make.
        XCTAssertEqual(self.measures("[dm] [nvn-mtl] [RED] frame generation (DM_FRAMEGEN): this GPU lacks Metal 4; frames are shown as the game draws them").frameGeneration,
                       CartoucheGameMeasures.FrameGeneration(state: "noMetal4"))
        XCTAssertEqual(self.measures(on + "\n[dm] [nvn-mtl] [RED] frame generation: snapshot format 554 is not supported for synthesis; frames are shown as the game draws them").frameGeneration,
                       CartoucheGameMeasures.FrameGeneration(state: "otherFormat"))
        XCTAssertEqual(self.measures(on + "\n[dm] [nvn-mtl] [RED] frame generation: no fgw_interp pipeline (Compiler encountered an internal error)").frameGeneration,
                       CartoucheGameMeasures.FrameGeneration(state: "failed"))
        // A game that ran without it.
        XCTAssertNil(self.measures(session).frameGeneration)
        XCTAssertGreaterThanOrEqual(CartoucheGameLogReader.version, 10, "before 10, frameGeneration was absent whatever the game made")
    }

    func testAnEmptyLogMeasuresNothing() {
        let measures = measures("", seconds: nil, limitMiB: nil)
        XCTAssertEqual(measures, CartoucheGameMeasures(dlc: false, end: CartoucheGameMeasures.End(kind: "unknown")))
        let json = String(decoding: try! JSONEncoder().encode(measures), as: UTF8.self)
        XCTAssertFalse(json.contains("null"))
    }

    /// Without the state at launch, the state of each 300 frames gives the
    /// share of time in each.
    func testThermalStatesFromTheSummariesAlone() {
        let lines = [0, 0, 1, 2].enumerated().map { index, state in
            "[dm] [nvn] on-screen up to frame \(index * 300 + 300): 300 frames, dropped 0 (discarded 0), p99 17.00 ms; footprint 3000 MiB; brightness 0.50; thermal \(state)"
        }
        let thermal = measures(lines.joined(separator: "\n"), seconds: 240).thermal
        XCTAssertEqual(thermal, CartoucheGameMeasures.Thermal(nominal: 2, fair: 1, serious: 1, critical: 0, seriousAfterMinutes: 3))
    }

    /// A log is read from its file in pieces: lines across the pieces count once.
    func testReadsALongLogFromItsFile() throws {
        let filler = String(repeating: "[dm] [nvn] residency set up to frame 1: nothing of interest here, only padding\n", count: 40_000)
        let text = filler + session + "\n" + filler
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("cartouche-log-\(UUID().uuidString).txt")
        try Data(text.utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let reader = try XCTUnwrap(CartoucheGameLogReader.read(contentsOf: url))
        XCTAssertEqual(reader.measures(seconds: 60, limitMiB: 6143), measures(session))
        XCTAssertNil(CartoucheGameLogReader.read(contentsOf: url.appendingPathExtension("missing")))
    }

    func testPercentiles() {
        XCTAssertEqual(CartoucheGameLogReader.median([3, 1, 2]), 2)
        XCTAssertEqual(CartoucheGameLogReader.median([4, 1, 2, 3]), 2.5)
        XCTAssertNil(CartoucheGameLogReader.median([]))
        XCTAssertEqual(CartoucheGameLogReader.percentile([(1, 1), (2, 1), (3, 2)], 0.5), 2)
        XCTAssertEqual(CartoucheGameLogReader.percentile([(1, 1), (2, 1), (3, 2)], 0.75), 3)
        XCTAssertNil(CartoucheGameLogReader.percentile([(1, 0)], 0.5))
        XCTAssertEqual(CartoucheGameLogReader.rounded(16.666, 2), 16.67)
    }
}
