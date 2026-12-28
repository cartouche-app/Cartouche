//
//  BuilderProblem.swift
//  BuilderKit
//
//  What went wrong in the builder, for its report: the one Copy the report
//  copies, under each error of the builder's pages, and System › Report a
//  problem sends, among the last steps. It has what the player read, what
//  the builder was doing, and the facts the measurements take of the same
//  error (BuilderTelemetry), names and numbers alone. The console makes the
//  report of it, with this Mac's state, and takes the player's names out
//  (ConsoleReports.swift).
//

import Foundation

public struct BuilderProblem: Equatable, Sendable {
    /// What went wrong: a game and what it was built for, else the builder.
    public var title: String
    /// Why, as the player read it.
    public var message: String
    /// What the builder was doing, by the measurements' word for it:
    /// "library", "build".
    public var step: String
    /// The error's facts, by the measurements' names for them, in their
    /// alphabetical order.
    public var facts: [Fact]

    public struct Fact: Equatable, Sendable {
        public var name: String
        public var value: String

        public init(_ name: String, _ value: String) {
            self.name = name
            self.value = value
        }
    }

    public init(_ message: String, title: String = "Builder", step: String, fields: [String: TelemetryValue] = [:]) {
        self.title = title
        self.message = message
        self.step = step
        facts = fields.sorted { $0.key < $1.key }.map { Fact($0.key, $0.value.written) }
    }

    /// ERROR, which the app met at STEP and shows as MESSAGE: without the
    /// player's folder or file it names, which no report says.
    public init(_ error: Error, message: String, step: String) {
        var message = message
        if let named = (error as? EngineFailure)?.named { message = message.replacingOccurrences(of: named, with: "…") }
        self.init(message, step: step, fields: BuilderTelemetry.fields(of: error))
    }

    /// FAILURE, of the helper that signs, at STEP: "sign-in", "renew",
    /// "reinstall", or "iphone" for one that did not answer. Its message
    /// stays in the helper's log: it can name the Apple Account or the
    /// iPhone.
    public init(_ failure: SignerFailure, step: String, fields: [String: TelemetryValue] = [:]) {
        var facts: [String: TelemetryValue] = ["kind": .text(failure.kind)]
        if !failure.stage.isEmpty { facts["stage"] = .text(failure.stage) }
        if let code = failure.code { facts["code"] = .count(code) }
        self.init(SignerWords.failure(kind: failure.kind), title: tr("renewal.renewingCartouche", "Renewing Cartouche"), step: step,
                  fields: facts.merging(fields) { _, new in new })
    }

    /// The problem on one line, for the last steps of every report:
    /// "Problem (builder, build): Celeste · Failed for the iPhone: … {cause
    /// app_build, exit 2}".
    public var line: String {
        let facts = facts.map { $0.name + " " + $0.value }.joined(separator: ", ")
        return "Problem (builder, \(step)): \(title): \(message)" + (facts.isEmpty ? "" : " {\(facts)}")
    }
}

extension TelemetryValue {
    /// The value in a report: "app_build", "13", "yes".
    var written: String {
        switch self {
        case .text(let text): return text
        case .number(let number): return Int(exactly: number).map(String.init) ?? String(number)
        case .flag(let flag): return flag ? "yes" : "no"
        }
    }
}

extension BatchStatus {
    /// Why GAME, of this batch, is not built: its IPA, or its app for this
    /// Mac, MAC. Nil for one that is, and for one the batch says nothing of.
    /// LIBRARY says the kind of its files.
    public func problem(of game: GameProgress, mac: Bool = false, library: Library?) -> BuilderProblem? {
        guard let error = mac ? game.shownMacError : game.shownError else { return nil }
        // A game built for this Mac alone says its Mac app's error as its own.
        let forMac = mac || game.macOnly == true
        let ended = (mac ? game.mac : game.state) == "skipped" ? tr("activity.skipped", "Skipped")
            : forMac ? tr("activity.failedForThisMac", "Failed for this Mac") : tr("activity.failedForTheIphone", "Failed for the iPhone")
        let names = forMac ? ["builder.macFailed", "builder.macSkipped"] : ["builder.failed", "builder.skipped"]
        let event = BuilderTelemetry.batchEvents(self, library: library, jobs: 1)
            .first { $0.game == game.titleID && names.contains($0.name) }
        return BuilderProblem(error, title: game.name + " · " + ended, step: "build",
                              fields: (event?.fields ?? [:]).merging(["game": .text(game.titleID)]) { _, new in new })
    }

    /// Why the batch could not go on, or run; nil for one that did.
    public var problem: BuilderProblem? {
        guard let error, !error.isEmpty else { return nil }
        return BuilderProblem(error, title: headline, step: "build", fields: failure.map { BuilderTelemetry.fields(of: $0) } ?? [:])
    }

    /// All the batch did not do: each game that is not built, then why it
    /// ended before its last.
    public func problems(library: Library?) -> [BuilderProblem] {
        games.flatMap { game in
            [problem(of: game, library: library), problem(of: game, mac: true, library: library)].compactMap { $0 }
        } + [problem].compactMap { $0 }
    }
}

extension Game {
    /// Why its last try, ATTEMPT, did not build it, or its app for this Mac,
    /// MAC: all STATUS says of it when the try is of its batch, else what
    /// the game keeps of the try.
    public func problem(after attempt: GameAttempt, mac: Bool = false, in status: BatchStatus?, library: Library?) -> BuilderProblem {
        if let status, let progress = status.games.first(where: { $0.titleID == titleID }), let error = attempt.error,
           let problem = status.problem(of: progress, mac: mac && progress.macOnly != true, library: library), problem.message == error {
            return problem
        }
        var fields = BuilderTelemetry.fields(cause: attempt.cause, exit: nil, failure: nil)
        fields["game"] = .text(titleID)
        fields["tried"] = .text(attempt.at)
        if let commit = BuilderTelemetry.commit(attempt.commit) { fields["nxnative"] = .text(commit) }
        let ended = attempt.result == "skipped" ? tr("activity.skipped", "Skipped")
            : mac ? tr("activity.failedForThisMac", "Failed for this Mac") : tr("activity.failedForTheIphone", "Failed for the iPhone")
        return BuilderProblem(attempt.error ?? tr("gameDetail.buildFailed", "The build failed."), title: name + " · " + ended,
                              step: "build", fields: fields)
    }
}

extension BuilderConfig {
    /// What the builder's messages say of the player's own and its reports
    /// do not: the paths of the folders chosen, and the names of the disks
    /// and the shares they are on, but for the Mac's own.
    public var namesForReports: [String] {
        [sources, games, keys, workspace, macApps].filter { $0.hasPrefix("/") && $0 != "/" }.flatMap { path -> [String] in
            let parts = path.split(separator: "/", maxSplits: 2).map(String.init)
            return parts.count > 1 && parts[0] == "Volumes" ? [path, parts[1]] : [path]
        }
    }
}
