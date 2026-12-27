//
//  BuilderReports.swift
//  Cartouche Builder
//
//  Copy the report, under each error of the builder's pages, as under the
//  console's: what the player read and why, as names and numbers
//  (BuilderProblem.swift), with this Mac's state and the last steps, without
//  the player's names, their folders or an address (ConsoleReports.swift).
//

import BuilderKit
import CartoucheConsole
import Combine
import SwiftUI

/// Copy the report, under an error of the builder's pages: the console's own
/// button, with SYMBOLALONE its symbol without its words, in a list's row.
struct ReportButton: View {
    private let symbolAlone: Bool
    /// What went wrong, read as the button is pressed.
    private let problem: () -> BuilderProblem?

    init(symbolAlone: Bool = false, _ problem: @escaping () -> BuilderProblem?) {
        self.symbolAlone = symbolAlone
        self.problem = problem
    }

    var body: some View {
        CartoucheMacReportButton(symbolAlone: symbolAlone) { problem().map { ConsoleLink.problem($0) } }
    }
}

extension ConsoleLink {
    /// PROBLEM as the console reports it, with the Xcode this Mac builds
    /// with.
    static func problem(_ problem: BuilderProblem) -> CartoucheMacProblem {
        let xcode = reportsModel?.setup.foundVersion.map { ("Xcode", $0) }
        return CartoucheMacProblem(title: problem.title, message: problem.message, step: problem.step,
                                   facts: problem.facts.map { ($0.name, $0.value) } + [xcode].compactMap { $0 })
    }

    /// Notes PROBLEM as it shows, for System › Report a problem.
    static func note(_ problem: BuilderProblem) {
        CartoucheMacConsole.noteProblem(problem.line)
    }

    /// Notes what a batch did not do, PROBLEMS: the first five, then how
    /// many more, a batch with no keys failing each of its games alike.
    static func note(_ problems: [BuilderProblem]) {
        for problem in problems.prefix(5) { note(problem) }
        if problems.count > 5 { CartoucheMacConsole.noteProblem("Problem (builder, build): \(problems.count - 5) more") }
    }

    /// Keeps the builder's folders, and the disks they are on, out of the
    /// reports: at once and at each change.
    static func startReports(_ model: AppModel) {
        reportsModel = model
        reportsWatch = model.$config
            .compactMap { $0?.namesForReports }
            .removeDuplicates()
            .sink { CartoucheMacConsole.keepOutOfReports($0) }
    }

    private static weak var reportsModel: AppModel?
    private static var reportsWatch: AnyCancellable?
}
