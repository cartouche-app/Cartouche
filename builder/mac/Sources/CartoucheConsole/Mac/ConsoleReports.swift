//
//  ConsoleReports.swift
//  Cartouche Builder
//
//  The reports of what goes wrong in the builder's part of the window, made
//  as the console's and the iPhone's are (CartoucheReporting.swift): with
//  this Mac's state and the last steps, without the names of its account
//  nor those the builder takes out, its folders and the disks they are on.
//  Each problem is a line of the journal as it shows, so that System ›
//  Report a problem has it among the last steps. The measurements know of
//  it from the builder (builder.error, builder.failed): they are not told
//  again.
//

import SwiftUI

/// What went wrong in the builder, as its app says it: BuilderKit's
/// BuilderProblem, which the console does not know.
public struct CartoucheMacProblem: Equatable, Sendable {
    let title: String
    let message: String
    let step: String
    let facts: [CartoucheReport.Fact]

    /// STEP is what the builder was doing; FACTS, by name, are names and
    /// numbers of the builder's own, never the player's.
    public init(title: String, message: String, step: String, facts: [(name: String, value: String)]) {
        self.title = title
        self.message = message
        self.step = step
        self.facts = facts.map { CartoucheReport.Fact($0.name, $0.value, own: true) }
    }

    /// Its report, as this Mac is now.
    @MainActor var report: CartoucheReport {
        CartoucheReport(title: title, message: message, step: "Builder, " + step, facts: facts,
                        environment: CartoucheReports.environment(), journal: CartoucheReports.journal(last: CartoucheReports.journalShown))
    }
}

extension CartoucheMacConsole {
    /// Notes LINE, a problem of the builder's, in the journal.
    public static func noteProblem(_ line: String) {
        CartoucheReports.note(line)
    }

    /// Takes NAMES out of the reports from now on: the builder's folders and
    /// the disks they are on, as its messages write them.
    public static func keepOutOfReports(_ names: [String]) {
        CartoucheReports.redactTyped(names: names)
    }
}

/// Copy the report, under an error of the builder's, on its pages as on the
/// console's: as under the console's own (CartoucheReportButton), but that
/// the report is made as the button is pressed, and that a list's row may
/// show the symbol alone, its words when the pointer is over it.
public struct CartoucheMacReportButton: View {
    private let symbolAlone: Bool
    private let problem: () -> CartoucheMacProblem?
    @State private var copied = false

    public init(symbolAlone: Bool = false, problem: @escaping () -> CartoucheMacProblem?) {
        self.symbolAlone = symbolAlone
        self.problem = problem
    }

    public var body: some View {
        let words = copied ? CartoucheText.reportCopied : CartoucheText.reportCopy
        let symbol = copied ? "checkmark.circle.fill" : "doc.on.doc"
        Button {
            guard let report = problem()?.report else { return }
            CartoucheReports.copy(report)
            copied = true
        } label: {
            if symbolAlone {
                Image(systemName: symbol)
            } else {
                Label(words, systemImage: symbol)
            }
        }
        .help(symbolAlone ? words : CartoucheText.reportHint)
        .accessibilityLabel(words)
        .accessibilityHint(CartoucheText.reportHint)
        .task(id: copied) {
            guard copied else { return }
            try? await CartoucheMoment.wait(2)
            copied = false
        }
    }
}
