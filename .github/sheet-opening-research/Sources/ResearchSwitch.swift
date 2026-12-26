//
//  ResearchSwitch.swift
//  CartoucheGallery
//
//  Research only, never merged (.github/sheet-opening-research): what the
//  launch arguments ask of the research, its log, which goes to the
//  gallery's standard error (gallery-console.txt), and what one question
//  the Swift runtime has not answered yet takes here: whether a type
//  conforms to a protocol.
//

import Combine
import Foundation
import MachO
import SwiftUI

enum ResearchSwitch {
    /// The main thread looked at every 4 ms rather than every 100
    /// (-ResearchLooks 1).
    static let looks = UserDefaults.standard.bool(forKey: "ResearchLooks")
    /// What SwiftUI asks as the sheet first opens, asked before, off the
    /// main thread (-ResearchAhead 1).
    static let ahead = UserDefaults.standard.bool(forKey: "ResearchAhead")
    /// The sheet with each part a view of its own (-ResearchLighter 1).
    static let lighter = UserDefaults.standard.bool(forKey: "ResearchLighter")
    /// What a question costs (-ResearchCosts 1).
    static let costs = UserDefaults.standard.bool(forKey: "ResearchCosts")

    static func start() {
        ResearchLog.note("start \(ProcessInfo.processInfo.arguments.dropFirst().joined(separator: " "))")
        ResearchImages.watch()
        guard ahead || costs else { return }
        // Once the home is on screen, before the test opens the sheet.
        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 3) {
            if costs { ResearchCosts.measure() }
            if ahead, #available(iOS 17.0, *) { CartoucheGameSheetView.researchAhead() }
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

enum ResearchAsk {
    /// Runs QUESTION, and writes down what it took, in microseconds.
    static func timed(_ kind: String, _ name: String, _ question: () -> Bool) {
        let from = clock_gettime_nsec_np(CLOCK_UPTIME_RAW)
        let answer = question()
        let took = Double(clock_gettime_nsec_np(CLOCK_UPTIME_RAW) - from) / 1000
        ResearchLog.note("ask \(kind) \(String(format: "%.1f", took)) us \(answer ? "yes" : "no") \(name)")
    }

    /// Whether TYPE is a DynamicProperty, as SwiftUI asks of each field.
    static func field(_ type: Any.Type) {
        timed("field", "\(type)") { type is any DynamicProperty.Type }
    }

    static func object(_ type: Any.Type) {
        timed("object", "\(type)") { type is any ObservableObject.Type }
    }

    /// Whether TYPE is a View, then the type of its body, by its witness.
    static func view<V: View>(_ type: V.Type) {
        timed("view", "\(V.self)") { (type as Any.Type) is any View.Type }
        timed("body", "\(V.self)") { _ = V.Body.self; return true }
        timed("bodyIsView", "\(V.self)") { (V.Body.self as Any.Type) is any View.Type }
        // What its body is made of, whole: which types SwiftUI meets there.
        if ResearchSwitch.costs { ResearchLog.note("made of \(V.self): \(String(reflecting: V.Body.self))") }
    }
}

struct ResearchBox<T> {}
enum ResearchMark0 {}
enum ResearchMark1 {}
enum ResearchMark2 {}
enum ResearchMark3 {}
enum ResearchMark4 {}
enum ResearchMark5 {}
enum ResearchMark6 {}
enum ResearchMark7 {}

enum ResearchCosts {
    static func measure() {
        let boxes: [Any.Type] = [ResearchBox<ResearchMark0>.self, ResearchBox<ResearchMark1>.self, ResearchBox<ResearchMark2>.self,
                                 ResearchBox<ResearchMark3>.self, ResearchBox<ResearchMark4>.self, ResearchBox<ResearchMark5>.self]
        for _ in 0..<2 {
            for box in boxes { ResearchAsk.timed("cost.none", "\(box)") { box is any DynamicProperty.Type } }
        }
        let states: [Any.Type] = [State<ResearchMark0>.self, State<ResearchMark1>.self, State<ResearchMark2>.self, State<ResearchMark3>.self]
        for state in states { ResearchAsk.timed("cost.state", "\(state)") { state is any DynamicProperty.Type } }
        let sections: [Any.Type] = [ModifiedContent<Text, ResearchPlain0>.self, ModifiedContent<Text, ResearchPlain1>.self,
                                    ModifiedContent<Image, ResearchPlain0>.self]
        for section in sections { ResearchAsk.timed("cost.modified", "\(section)") { section is any View.Type } }
        for box in boxes { ResearchAsk.timed("cost.equatable", "\(box)") { box is any Equatable.Type } }
        // The functions a view holds, and what else a field may be.
        let fields: [Any.Type] = [((ResearchMark0) -> Void).self, ((ResearchMark1) -> Void).self, Optional<ResearchMark2>.self,
                                  Array<ResearchMark3>.self]
        for field in fields { ResearchAsk.timed("cost.other", "\(field)") { field is any DynamicProperty.Type } }
    }
}

struct ResearchPlain0: ViewModifier { func body(content: Content) -> some View { content } }
struct ResearchPlain1: ViewModifier { func body(content: Content) -> some View { content } }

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
