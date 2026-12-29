//
//  MacSetup.swift
//  Cartouche Builder
//
//  Readies this Mac for nxnative without a Terminal: what a build needs,
//  checked one by one, and fetched or installed by the app. macOS asks only
//  what it must: Xcode comes from the App Store, Homebrew from its signed
//  installer, and the player's password once, for Xcode's licence. The
//  rest runs out of sight: Xcode's iOS platform and Metal toolchain,
//  Homebrew's tools, nxnative and its Python environment (the engine's
//  `api setup`).
//

import AppKit
import Darwin
import Foundation

public enum SetupItem: String, CaseIterable, Identifiable, Sendable {
    case mac, xcode, xcodeReady, iosPlatform, metal, homebrew, tools, nxnative

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .mac: return tr("common.thisMac", "This Mac")
        case .xcode: return "Xcode"
        case .xcodeReady: return tr("macSetup.xcodesFirstLaunch", "Xcode’s first launch")
        case .iosPlatform: return tr("macSetup.xcodesIosPlatform", "Xcode’s iOS platform")
        case .metal: return tr("macSetup.metalToolchain", "Metal toolchain")
        case .homebrew: return "Homebrew"
        case .tools: return tr("macSetup.nxnativesTools", "nxnative’s tools")
        case .nxnative: return "nxnative"
        }
    }

    public var explanation: String {
        switch self {
        case .mac: return tr("macSetup.macos266OrLater", "macOS 26.6 or later, on Apple silicon.")
        case .xcode: return tr("macSetup.applesFreeDeveloperAppWhich", "Apple’s free developer app, which builds iPhone apps.")
        case .xcodeReady: return tr("macSetup.itsLicenceAgreedAndIts", "Its licence agreed and its parts installed: your Mac’s password, once.")
        case .iosPlatform: return tr("macSetup.whatXcodeBuildsIphoneApps", "What Xcode builds iPhone apps with, a few gigabytes.")
        case .metal: return tr("macSetup.compilesTheGamesShadersFor", "Compiles the games’ shaders for the iPhone.")
        case .homebrew: return tr("macSetup.installsTheFreeToolsBelow", "Installs the free tools below. macOS asks your password in its installer.")
        case .tools: return tr("macSetup.pythonXcodegenZstdAndGlslang", "Python, xcodegen, zstd and glslang, from Homebrew.")
        case .nxnative: return tr("macSetup.projectThatMakesTheGames", "The project that makes the games native, and its Python environment.")
        }
    }

    public var symbol: String {
        switch self {
        case .mac: return "laptopcomputer"
        case .xcode: return "hammer"
        case .xcodeReady: return "checkmark.seal"
        case .iosPlatform: return "iphone"
        case .metal: return "cube.transparent"
        case .homebrew: return "mug"
        case .tools: return "wrench.and.screwdriver"
        case .nxnative: return "shippingbox"
        }
    }
}

public enum SetupState: Equatable, Sendable {
    case checking
    /// What is there.
    case ready(String)
    /// What is missing, and what the button does.
    case missing(String)
    /// What runs now, and how far it is, when known.
    case working(String, Double?)
    /// What the player does now: in the App Store, in the installer.
    case waiting(String)
    case failed(String)
    /// Needs an item above first.
    case blocked

    public var isReady: Bool {
        if case .ready = self { return true }
        return false
    }

    public var isBusy: Bool {
        switch self {
        case .checking, .working, .waiting: return true
        default: return false
        }
    }
}

/// Not final: the tests put a Mac of their own under it (check, fix).
@MainActor
public class MacSetup: ObservableObject {
    /// The Xcode nxnative's shaders are locked with, until nxnative's
    /// checkout says it (wantedXcode).
    public nonisolated static let xcodeVersion = "27.2"
    nonisolated static let wantedKey = "nxnativeXcode"
    public static let xcodeStore = URL(string: "macappstore://apps.apple.com/app/xcode/id497799835")!
    public static let softwareUpdate = URL(string: "x-apple.systempreferences:com.apple.Software-Update-Settings.extension")!
    static let brew = "/opt/homebrew/bin/brew"
    /// Homebrew's formula of each tool nxnative runs.
    nonisolated static let formulae = [("xcodegen", "xcodegen"), ("zstd", "zstd"), ("glslangValidator", "glslang")]

    @Published public internal(set) var states: [SetupItem: SetupState] = [:]
    @Published public private(set) var log: [String] = []
    @Published public private(set) var running = false
    @Published public private(set) var python: URL?
    @Published public private(set) var xcode: String?
    /// The Xcode nxnative builds the shaders with, as the engine's doctor
    /// reads it in nxnative's checkout (own_compilers.py): nxnative refuses
    /// an older Xcode's Metal compiler for every NVN game
    /// (cartouche_builder/causes.py, "metal"), so it is updated first.
    @Published public private(set) var wantedXcode: String
    /// The version of the Xcode found, when it is older than wantedXcode.
    @Published public private(set) var outdatedXcode: String?
    /// The engine, once there is a Python to run it.
    public var makeEngine: (URL) -> Engine? = { _ in nil }
    /// Called when everything is ready.
    public var onReady: () -> Void = {}
    /// Called after each step the app took: the item, how it ended (ready,
    /// waiting, cancelled, failed, missing) and how long it took.
    public var onStep: ((SetupItem, String, TimeInterval) -> Void)?

    private var work: Task<Void, Never>?
    /// The steps that failed, each with what it said: its row says it until
    /// the item is there, or its button is pressed again.
    private var failures: [SetupItem: SetupState] = [:]
    /// Shows sample states and checks nothing: the gallery's pictures.
    private var previewing = false

    public init() {
        wantedXcode = UserDefaults.standard.string(forKey: MacSetup.wantedKey) ?? MacSetup.xcodeVersion
        for item in SetupItem.allCases { states[item] = .checking }
    }

    /// Shows STATES, as they would be, and checks nothing after: for the
    /// gallery's pictures.
    public func preview(_ states: [SetupItem: SetupState], xcode: String? = nil, outdated: String? = nil) {
        previewing = true
        for item in SetupItem.allCases { self.states[item] = states[item] ?? .ready("") }
        self.xcode = xcode
        outdatedXcode = outdated
    }

    public func state(_ item: SetupItem) -> SetupState {
        states[item] ?? .checking
    }

    public var ready: Bool { SetupItem.allCases.allSatisfy { state($0).isReady } }
    public var missingCount: Int { SetupItem.allCases.filter { !state($0).isReady }.count }

    // MARK: Checks

    /// Checks every item, in order: one that needs another waits for it.
    public func refresh() async {
        guard !previewing else { return }
        let wasReady = ready
        // nxnative's checkout, checked last, may name another Xcode than the
        // one Xcode was checked against: once more, with it.
        for _ in 0..<2 {
            let wanted = wantedXcode
            await checkAll()
            if wantedXcode == wanted { break }
        }
        if ready && !wasReady { onReady() }
    }

    private func checkAll() async {
        var blocked = false
        for item in SetupItem.allCases {
            if blocked {
                states[item] = .blocked
                continue
            }
            if !state(item).isBusy || state(item) == .checking {
                let now = await check(item)
                // The page that asked went away as it checked (SwiftUI
                // cancels its .task), or the player stopped: the check's
                // programs were stopped with it, and say nothing of this
                // Mac. Each item is as it was: read as missing, Xcode's
                // first launch would stop every build, those the iPhone asks
                // for too, until a page checks again.
                if Task.isCancelled { return }
                if now.isReady { failures[item] = nil }
                if case .missing = now, let failure = failures[item] {
                    states[item] = failure
                } else {
                    states[item] = now
                }
            }
            if !state(item).isReady && item.blocksTheRest { blocked = true }
        }
    }

    func check(_ item: SetupItem) async -> SetupState {
        switch item {
        case .mac:
            let version = ProcessInfo.processInfo.operatingSystemVersion
            let text = "macOS \(version.majorVersion).\(version.minorVersion)" + (version.patchVersion > 0 ? ".\(version.patchVersion)" : "")
            guard MacSetup.sysctl("hw.optional.arm64") == 1 else {
                return .failed(tr("macSetup.nxnativeBuildsOnAMac", "nxnative builds on a Mac with Apple silicon (M1 or later)."))
            }
            guard version.majorVersion > 26 || (version.majorVersion == 26 && version.minorVersion >= 6) else {
                return .missing(trf("macSetup.nxnativeNeedsMacos266", "%@: nxnative needs macOS 26.6 or later.", "\(text)"))
            }
            return .ready(text + tr("macSetup.appleSilicon", ", Apple silicon"))
        case .xcode:
            guard let found = MacSetup.findXcode(wanted: wantedXcode) else {
                xcode = nil
                outdatedXcode = nil
                return .missing(tr("macSetup.notInstalledYet", "Not installed yet."))
            }
            xcode = found.path
            guard !MacSetup.older(found.version, than: wantedXcode) else {
                outdatedXcode = found.version
                return .missing(trf("macSetup.xcodeNxnativeBuildsTheGames", "Xcode %@: nxnative builds the games’ shaders with the Metal compiler of Xcode %@, which it tested them with. Update Xcode in the App Store.", "\(found.version)", "\(wantedXcode)"))
            }
            outdatedXcode = nil
            return .ready("Xcode \(found.version)")
        case .xcodeReady:
            guard let xcode else { return .blocked }
            let selected = (try? await Run.program("/usr/bin/xcode-select", ["-p"], timeout: 30))?.text.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard selected.hasPrefix(xcode) else {
                return .missing(tr("macSetup.xcodeIsInstalledButNot", "Xcode is installed but not chosen for builds yet."))
            }
            let launched = try? await Run.program("/usr/bin/xcodebuild", ["-checkFirstLaunchStatus"], timeout: 60)
            let licence = try? await Run.program("/usr/bin/xcodebuild", ["-license", "check"], timeout: 60)
            guard launched?.succeeded == true, licence?.succeeded == true else {
                return .missing(tr("macSetup.itsLicenceIsToAgree", "Its licence is to agree to, once."))
            }
            return .ready(tr("macSetup.licenceAgreed", "Licence agreed"))
        case .iosPlatform:
            guard let result = try? await Run.program("/usr/bin/xcrun", ["--sdk", "iphoneos", "--show-sdk-version"], timeout: 120), result.succeeded,
                  let version = result.text.split(whereSeparator: \.isNewline).last.map(String.init), !version.isEmpty else {
                return .missing(tr("macSetup.toDownloadAFewGigabytes", "To download, a few gigabytes."))
            }
            return .ready("iOS \(version)")
        case .metal:
            guard let result = try? await Run.program("/usr/bin/xcrun", ["-sdk", "iphoneos", "metal", "--version"], timeout: 120), result.succeeded,
                  let first = result.text.split(whereSeparator: \.isNewline).first.map(String.init) else {
                return .missing(tr("macSetup.toDownload", "To download."))
            }
            return .ready(MacSetup.shortMetal(first))
        case .homebrew:
            guard FileManager.default.isExecutableFile(atPath: MacSetup.brew) else {
                return .missing(tr("macSetup.notInstalledYet", "Not installed yet."))
            }
            return .ready(tr("macSetup.installed", "Installed"))
        case .tools:
            let missing = MacSetup.missingFormulae()
            let found = await PythonFinder.find()
            if Task.isCancelled { return state(item) }
            python = found
            var wanted = missing.map(\.1)
            if python == nil { wanted.insert("python@3.13", at: 0) }
            guard wanted.isEmpty else {
                return .missing(tr("macSetup.toInstall", "To install: ") + wanted.joined(separator: ", ") + ".")
            }
            var version = "3"
            if let python, let found = await PythonFinder.version(python.path) { version = found }
            return .ready("Python \(version), xcodegen, zstd, glslang")
        case .nxnative:
            guard let python, let engine = makeEngine(python) else { return .blocked }
            do {
                let doctor = try await engine.doctor()
                if let wanted = doctor.xcode, !wanted.isEmpty, wanted != wantedXcode {
                    wantedXcode = wanted
                    UserDefaults.standard.set(wanted, forKey: MacSetup.wantedKey)
                }
                return nxnative(doctor)
            } catch is CancellationError {
                // Its page went away as it checked (SwiftUI cancels its
                // .task): nxnative is as it was, and checked again next time.
                return state(item)
            } catch {
                return .failed(error.localizedDescription)
            }
        }
    }

    /// The engine's checks that a row above tells, with its button: Xcode's
    /// iOS platform and its Metal compiler, which an update of Xcode takes
    /// away, and which keep no other row from being checked.
    nonisolated static let told: [String: SetupItem] = ["ios_sdk": .iosPlatform, "metal": .metal]

    /// nxnative's row, by what the engine's DOCTOR says of this Mac: what
    /// stops a build and that no row above says already, or, when one does,
    /// that nxnative waits for it, as each row waits for those above.
    func nxnative(_ doctor: Doctor) -> SetupState {
        let venv = doctor.checks.first { $0.key == "venv" }
        guard doctor.engine == true, venv?.ok ?? false else {
            return .missing(tr("macSetup.toDownloadWithItsPython", "To download, with its Python environment."))
        }
        let stops = doctor.checks.filter { !$0.ok && $0.blocking }
        guard let first = stops.first(where: { check in MacSetup.told[check.key].map { state($0).isReady } ?? true }) else {
            return stops.isEmpty ? .ready(tr("macSetup.downloadedEnvironmentReady", "Downloaded, environment ready")) : .blocked
        }
        return .failed("\(first.label) : \(first.fix)")
    }

    // MARK: Fixes

    /// Readies everything, item after item, waiting for the player where
    /// macOS needs them.
    public func fixAll() {
        run { setup in
            await setup.refresh()
            for item in SetupItem.allCases {
                if Task.isCancelled { return }
                if setup.state(item).isReady { continue }
                guard await setup.step(item) else { return }
            }
            await setup.refresh()
        }
    }

    public func fixOne(_ item: SetupItem) {
        run { setup in
            _ = await setup.step(item)
            await setup.refresh()
        }
    }

    /// Runs STEPS, unless others run. Once the player stopped them, this Mac
    /// is looked at again, by a task that their Stop does not reach.
    private func run(_ steps: @escaping @MainActor (MacSetup) async -> Void) {
        guard work == nil else { return }
        running = true
        work = Task { [weak self] in
            guard let self else { return }
            await steps(self)
            self.running = false
            self.work = nil
            if Task.isCancelled { Task { await self.refresh() } }
        }
    }

    /// Fixes ITEM, and says how it went. One the player stopped did not
    /// fail: its program was stopped, and the check after it with it.
    private func step(_ item: SetupItem) async -> Bool {
        let started = Date()
        failures[item] = nil
        let done = await fix(item)
        if Task.isCancelled, !done { states[item] = .checking }
        let outcome: String
        switch state(item) {
        case .ready: outcome = "ready"
        case .waiting: outcome = "waiting"
        case .failed:
            outcome = "failed"
            failures[item] = state(item)
        case .missing(let text): outcome = text.hasPrefix(tr("macSetup.cancelled", "Cancelled")) ? "cancelled" : "missing"
        default: outcome = Task.isCancelled ? "cancelled" : "missing"
        }
        onStep?(item, outcome, Date().timeIntervalSince(started))
        return done
    }

    /// Why ITEM could not be made ready, for its report; nil for one that
    /// did not fail.
    public func problem(_ item: SetupItem) -> BuilderProblem? {
        guard case let .failed(said) = state(item) else { return nil }
        return BuilderProblem(said, title: item.title, step: "setup", fields: ["item": .text(item.rawValue)])
    }

    public func cancel() {
        work?.cancel()
    }

    /// Fixes ITEM; false when it is not ready after.
    func fix(_ item: SetupItem) async -> Bool {
        say("— \(item.title)")
        switch item {
        case .mac:
            NSWorkspace.shared.open(MacSetup.softwareUpdate)
            states[item] = .waiting(tr("macSetup.updateMacosInSystemSettings", "Update macOS in System Settings, then come back here."))
            return false
        case .xcode:
            NSWorkspace.shared.open(MacSetup.xcodeStore)
            if outdatedXcode != nil {
                states[item] = .waiting(trf("macSetup.updateXcodeInTheApp", "Update Xcode in the App Store: Cartouche goes on by itself once Xcode %@ or later is there.", "\(wantedXcode)"))
            } else {
                states[item] = .waiting(tr("macSetup.installXcodeFromTheApp", "Install Xcode from the App Store: Cartouche goes on by itself once it is there."))
            }
            return await wait(for: item, every: 15)
        case .xcodeReady:
            guard let xcode else { return false }
            states[item] = .working(tr("macSetup.macosAsksYourPassword", "macOS asks your password…"), nil)
            let developer = "\(xcode)/Contents/Developer"
            let tool = "\(developer)/usr/bin/xcodebuild"
            let command = "/usr/bin/xcode-select -s \(MacSetup.quoted(developer)) && \(MacSetup.quoted(tool)) -license accept && \(MacSetup.quoted(tool)) -runFirstLaunch"
            let result = await administrator(command, prompt: tr("macSetup.cartoucheReadiesXcodeToBuild", "Cartouche readies Xcode to build your games."))
            return await finish(item, result)
        case .iosPlatform:
            return await runStep(item, "/usr/bin/xcodebuild", ["-downloadPlatform", "iOS"], working: tr("macSetup.downloadingTheIosPlatform", "Downloading the iOS platform…"))
        case .metal:
            return await runStep(item, "/usr/bin/xcodebuild", ["-downloadComponent", "MetalToolchain"], working: tr("common.downloadingTheMetalToolchain", "Downloading the Metal toolchain…"))
        case .homebrew:
            states[item] = .working(tr("macSetup.downloadingHomebrewsInstaller", "Downloading Homebrew’s installer…"), nil)
            do {
                let package = try await MacSetup.downloadHomebrew()
                say(package.lastPathComponent)
                NSWorkspace.shared.open(package)
                states[item] = .waiting(tr("macSetup.followHomebrewsInstallerCartoucheGoes", "Follow Homebrew’s installer: Cartouche goes on by itself after."))
                return await wait(for: item, every: 5)
            } catch {
                states[item] = .failed(error.localizedDescription)
                say(error.localizedDescription)
                return false
            }
        case .tools:
            var formulae = MacSetup.missingFormulae().map(\.1)
            if await PythonFinder.find() == nil { formulae.insert("python@3.13", at: 0) }
            guard !formulae.isEmpty else { return true }
            return await runStep(item, MacSetup.brew, ["install"] + formulae,
                                 working: tr("macSetup.installing", "Installing ") + formulae.joined(separator: ", ") + "…")
        case .nxnative:
            guard let python = await PythonFinder.find(), let engine = makeEngine(python) else { return false }
            self.python = python
            states[item] = .working(tr("macSetup.downloadingNxnative", "Downloading nxnative…"), nil)
            do {
                _ = try await engine.setup { [weak self] line in
                    Task { @MainActor in
                        self?.say(line)
                        self?.states[.nxnative] = .working(line, nil)
                    }
                }
                states[item] = await check(item)
                return state(item).isReady
            } catch {
                states[item] = .failed(error.localizedDescription)
                say(error.localizedDescription)
                return false
            }
        }
    }

    /// Runs a step's command, its progress from the percentages it writes.
    private func runStep(_ item: SetupItem, _ program: String, _ arguments: [String], working: String) async -> Bool {
        states[item] = .working(working, nil)
        let result = try? await Run.program(program, arguments, timeout: 4 * 3600) { [weak self] line in
            let fraction = MacSetup.percentage(in: line)
            Task { @MainActor in
                guard let self else { return }
                self.say(line)
                if let fraction { self.states[item] = .working(working, fraction) }
            }
        }
        if let result, !result.text.isEmpty {
            for line in result.text.split(whereSeparator: \.isNewline).suffix(20) { say(String(line)) }
        }
        return await finish(item, result)
    }

    private func finish(_ item: SetupItem, _ result: RunResult?) async -> Bool {
        let after = await check(item)
        states[item] = after
        if after.isReady { return true }
        if let result, !result.succeeded {
            let tail = result.tail(3)
            if tail.contains("-128") || tail.localizedCaseInsensitiveContains("User canceled") {
                states[item] = .missing(tr("macSetup.cancelledTheButtonStartsAgain", "Cancelled: the button starts again."))
            } else {
                states[item] = .failed(tail.isEmpty ? tr("macSetup.itDidNotWork", "It did not work.") : tail)
            }
        }
        return false
    }

    /// Checks ITEM every SECONDS until it is ready, or the work is cancelled.
    private func wait(for item: SetupItem, every seconds: Double) async -> Bool {
        let waiting = state(item)
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            let now = await check(item)
            if now.isReady {
                states[item] = now
                return true
            }
            states[item] = waiting
        }
        states[item] = await check(item)
        return false
    }

    /// Runs COMMAND as the Mac's administrator, macOS asking the password with PROMPT.
    private func administrator(_ command: String, prompt: String) async -> RunResult? {
        let script = "do shell script \"\(MacSetup.escaped(command))\" with prompt \"\(MacSetup.escaped(prompt))\" with administrator privileges"
        say("sudo: \(command)")
        return try? await Run.program("/usr/bin/osascript", ["-e", script], timeout: 3600)
    }

    func say(_ line: String) {
        log.append(line)
        if log.count > 800 { log.removeFirst(log.count - 800) }
    }

    // MARK: Helpers

    nonisolated static func sysctl(_ name: String) -> Int {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname(name, &value, &size, nil, 0) == 0 else { return 0 }
        return Int(value)
    }

    /// The Xcode to build with: the one chosen for the Mac, unless it is
    /// older than WANTED, the one nxnative builds the shaders with; else
    /// WANTED itself, else the newest. One older than WANTED is found only
    /// when no other is there, to say it is to update.
    nonisolated static func findXcode(wanted: String = xcodeVersion) -> (path: String, version: String)? {
        var found: [(path: String, version: String)] = []
        let applications = (try? FileManager.default.contentsOfDirectory(atPath: "/Applications")) ?? []
        for name in applications where name.hasPrefix("Xcode") && name.hasSuffix(".app") {
            let path = "/Applications/\(name)"
            guard let version = version(ofXcode: path),
                  FileManager.default.fileExists(atPath: path + "/Contents/Developer") else { continue }
            found.append((path, version))
        }
        let link = (try? FileManager.default.destinationOfSymbolicLink(atPath: "/var/db/xcode_select_link")) ?? ""
        return pick(found, chosen: link, wanted: wanted)
    }

    /// The version of the Xcode at PATH: "27.2".
    nonisolated static func version(ofXcode path: String) -> String? {
        NSDictionary(contentsOfFile: path + "/Contents/Info.plist")?["CFBundleShortVersionString"] as? String
    }

    /// The version of the Xcode found, for the measurements and the reports.
    public var foundVersion: String? { xcode.flatMap { MacSetup.version(ofXcode: $0) } }

    /// Of FOUND, the Xcode to build with (findXcode): CHOSEN is where
    /// xcode-select points.
    nonisolated static func pick(_ found: [(path: String, version: String)], chosen: String, wanted: String) -> (path: String, version: String)? {
        let newest = { (xcodes: [(path: String, version: String)]) in
            xcodes.max { $0.version.compare($1.version, options: .numeric) == .orderedAscending }
        }
        let recent = found.filter { !older($0.version, than: wanted) }
        if let selected = recent.first(where: { !chosen.isEmpty && chosen.hasPrefix($0.path) }) { return selected }
        if let exact = recent.first(where: { $0.version == wanted }) { return exact }
        if let other = newest(recent) { return other }
        if let selected = found.first(where: { !chosen.isEmpty && chosen.hasPrefix($0.path) }) { return selected }
        return newest(found)
    }

    /// Whether VERSION ("27.1") is older than THAN ("27.2"), number by
    /// number: 27.10 is newer than 27.2. False when either has no number.
    public nonisolated static func older(_ version: String, than: String) -> Bool {
        func numbers(_ text: String) -> [Int] {
            let head = text.trimmingCharacters(in: .whitespaces).prefix { $0.isNumber || $0 == "." }
            return head.split(separator: ".").compactMap { Int($0) }
        }
        let mine = numbers(version), theirs = numbers(than)
        guard !mine.isEmpty, !theirs.isEmpty else { return false }
        for index in 0..<max(mine.count, theirs.count) {
            let a = index < mine.count ? mine[index] : 0
            let b = index < theirs.count ? theirs[index] : 0
            if a != b { return a < b }
        }
        return false
    }

    nonisolated static func missingFormulae() -> [(String, String)] {
        formulae.filter { tool, _ in Run.which(tool) == nil }
    }

    /// "Apple metal version 32023.404" → "metal 32023.404".
    nonisolated static func shortMetal(_ line: String) -> String {
        if let range = line.range(of: "version "), let number = line[range.upperBound...].split(separator: " ").first {
            return "Metal \(number)"
        }
        return line
    }

    /// "45.3%" in LINE, as 0.453.
    nonisolated static func percentage(in line: String) -> Double? {
        guard let match = line.range(of: #"(\d{1,3}(?:\.\d+)?)\s?%"#, options: .regularExpression) else { return nil }
        let number = line[match].filter { $0.isNumber || $0 == "." }
        guard let value = Double(number), value >= 0, value <= 100 else { return nil }
        return value / 100
    }

    nonisolated static func quoted(_ text: String) -> String {
        "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    nonisolated static func escaped(_ text: String) -> String {
        text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
    }

    /// Homebrew's installer, the newest from its releases, checked by
    /// Gatekeeper before it is opened.
    nonisolated static func downloadHomebrew() async throws -> URL {
        struct Release: Decodable {
            struct Asset: Decodable {
                var name: String
                var browser_download_url: String
            }
            var assets: [Asset]
        }
        var request = URLRequest(url: URL(string: "https://api.github.com/repos/Homebrew/brew/releases/latest")!)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 30
        let (data, _) = try await URLSession.shared.data(for: request)
        let release = try JSONDecoder().decode(Release.self, from: data)
        guard let asset = release.assets.first(where: { $0.name.hasSuffix(".pkg") }), let url = URL(string: asset.browser_download_url),
              url.host == "github.com" || url.host?.hasSuffix(".githubusercontent.com") == true else {
            throw SetupError(tr("macSetup.homebrewsInstallerWasNotFound", "Homebrew’s installer was not found."))
        }
        let (downloaded, _) = try await URLSession.shared.download(from: url)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Cartouche Builder", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let package = folder.appendingPathComponent(asset.name.replacingOccurrences(of: "/", with: "_"))
        try? FileManager.default.removeItem(at: package)
        try FileManager.default.moveItem(at: downloaded, to: package)
        let assessed = try await Run.program("/usr/sbin/spctl", ["--assess", "--type", "install", package.path], timeout: 120)
        guard assessed.succeeded else {
            throw SetupError(tr("macSetup.macosDidNotAcceptHomebrews", "macOS did not accept Homebrew’s installer: ") + assessed.tail(2))
        }
        return package
    }
}

public struct SetupError: LocalizedError {
    public var message: String
    public init(_ message: String) { self.message = message }
    public var errorDescription: String? { message }
}

extension SetupItem {
    /// Whether nothing after it can be checked until it is ready.
    var blocksTheRest: Bool {
        switch self {
        case .mac, .xcode, .xcodeReady, .homebrew: return true
        case .iosPlatform, .metal: return false
        case .tools: return true
        case .nxnative: return false
        }
    }
}
