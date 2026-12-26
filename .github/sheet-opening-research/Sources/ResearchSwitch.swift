//
//  ResearchSwitch.swift
//  CartoucheGallery
//
//  Research only, never merged (.github/sheet-opening-research): what the
//  launch arguments ask of the research, and its log, which goes to the
//  gallery's standard error (gallery-console.txt).
//

import Combine
import Foundation
import MachO
import SwiftUI
import UIKit

enum ResearchSwitch {
    /// The main thread looked at every 4 ms rather than every 100
    /// (-ResearchLooks 1).
    static let looks = UserDefaults.standard.bool(forKey: "ResearchLooks")
    /// The sheet whose sections under the first screen come once it shows
    /// (-ResearchLater 1, ResearchLaterSheet.swift).
    static let later = UserDefaults.standard.bool(forKey: "ResearchLater")
    /// The Mac's builds and the album said only as they change
    /// (-ResearchQuiet 1).
    static let quiet = UserDefaults.standard.bool(forKey: "ResearchQuiet")
    /// Each time the home and the sheet are read again, and for what
    /// (-ResearchChanges 1).
    static let changes = UserDefaults.standard.bool(forKey: "ResearchChanges")
    /// The sheet's technical details open from the start (-ResearchDetails 1).
    static let details = UserDefaults.standard.bool(forKey: "ResearchDetails")

    static func start() {
        ResearchLog.note("start \(ProcessInfo.processInfo.arguments.dropFirst().joined(separator: " "))")
        ResearchImages.watch()
        if let gaps = UserDefaults.standard.string(forKey: "ResearchKeyboard") {
            Task { @MainActor in await ResearchKeyboard.run(gaps) }
        }
        if changes {
            // What SwiftUI prints goes to the same file as the rest.
            dup2(STDERR_FILENO, STDOUT_FILENO)
            setvbuf(stdout, nil, _IONBF, 0)
        }
    }
}

enum ResearchLog {
    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS'Z'"
        return formatter
    }()

    static func note(_ text: String) {
        fputs("RESEARCH \(formatter.string(from: Date())) \(text)\n", stderr)
    }

    /// NAME's body is read: when, then what SwiftUI says changed.
    @MainActor
    static func changes(_ name: String, _ changed: @MainActor () -> Void) {
        note("body \(name)")
        changed()
    }
}

/// The images iOS loads from then on: each one ends what the Swift runtime
/// remembers of the types that do not conform to a protocol.
enum ResearchImages {
    nonisolated(unsafe) private static var telling = false

    static func watch() {
        _dyld_register_func_for_add_image { header, _ in
            guard ResearchImages.telling, let header else { return }
            var info = Dl_info()
            guard dladdr(header, &info) != 0, let name = info.dli_fname else { return }
            ResearchLog.note("image \(String(cString: name))")
        }
        telling = true
        ResearchLog.note("images \(_dyld_image_count())")
    }
}

// MARK: The looks, whole

/// Each look at a wait, in a line of JSON of research-looks.jsonl: the
/// frames once, by name, then what each look saw, innermost first.
enum ResearchLooks {
    static let file = FileManager.default.temporaryDirectory.appendingPathComponent("research-looks.jsonl")

    static func write(_ looks: [(at: TimeInterval, addresses: [UInt])], clock: String, wait: TimeInterval, cpu: UInt64) {
        var index: [UInt: Int] = [:]
        var frames: [String] = []
        var seen: [[Any]] = []
        for look in looks {
            var stack: [Int] = []
            for (place, address) in look.addresses.enumerated() {
                let address = place == 0 ? address : address &- 1
                if let known = index[address] {
                    stack.append(known)
                } else {
                    index[address] = frames.count
                    stack.append(frames.count)
                    frames.append(name(of: address))
                }
            }
            seen.append([(look.at * 10_000).rounded() / 10, stack])
        }
        let test = UserDefaults.standard.string(forKey: "GalleryTestName") ?? "?"
        let line: [String: Any] = ["test": test, "clock": clock, "wait": Int(wait * 1000), "cpu": Int(cpu / 1000),
                                   "frames": frames, "looks": seen]
        guard var data = try? JSONSerialization.data(withJSONObject: line) else { return }
        data.append(0x0A)
        guard let handle = try? FileHandle(forWritingTo: file) else {
            try? data.write(to: file)
            return
        }
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: data)
    }

    private static func name(of address: UInt) -> String {
        var info = Dl_info()
        guard dladdr(UnsafeRawPointer(bitPattern: address), &info) != 0, let file = info.dli_fname else {
            return String(format: "0x%lx", address)
        }
        let image = (String(cString: file) as NSString).lastPathComponent
        guard let symbol = info.dli_sname, let start = info.dli_saddr else {
            return "\(image) + \(address &- UInt(bitPattern: info.dli_fbase))"
        }
        return "\(image) \(String(cString: symbol)) + \(address &- UInt(bitPattern: start))"
    }
}

/// The console's own keyboard (CartoucheConsoleKeyboard) taken, kept GAP
/// milliseconds with the main thread free, then let go, round after round
/// in one launch (-ResearchKeyboard 0,0,50,400): how long letting it go
/// holds the main thread. In the harness, a game resumed as soon as the
/// console showed held it 16 to 26 s, three times in four weeks.
@MainActor
enum ResearchKeyboard {
    private static var now: Double { Double(clock_gettime_nsec_np(CLOCK_UPTIME_RAW)) / 1_000_000 }

    static func run(_ gaps: String) async {
        try? await Task.sleep(for: .seconds(4))
        guard let window = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first else {
            ResearchLog.note("keyboard: no window")
            return
        }
        for (round, gap) in gaps.split(separator: ",").compactMap({ Int($0) }).enumerated() {
            let start = now
            CartoucheConsoleKeyboard.take(in: window, from: nil)
            let taken = now
            if gap > 0 { try? await Task.sleep(for: .milliseconds(gap)) }
            let leaving = now
            CartoucheConsoleKeyboard.leave()
            let left = now
            ResearchLog.note(String(format: "keyboard round %ld gap %ld ms: taken in %.1f ms, kept %.1f ms, left in %.1f ms",
                                    round, gap, taken - start, leaving - taken, left - leaving))
            try? await Task.sleep(for: .milliseconds(700))
        }
        ResearchLog.note("keyboard done")
    }
}
