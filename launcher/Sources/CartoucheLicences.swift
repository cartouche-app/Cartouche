//
//  CartoucheLicences.swift
//  Cartouche
//
//  The free software Cartouche is built with, and the text of each licence,
//  which most of them ask to go with every copy (docs/decisions/271.md). The
//  build gathers them from the sources it builds (app/licences/collect.py)
//  and puts them in the app, as CartoucheLicences.json: the iPhone's and
//  Cartouche for Mac's each have their own. System › Licences shows them
//  (CartoucheLicencesView.swift). Foundation only, so that swift test checks
//  it on a Mac (launcher/Package.swift).
//

import Foundation

/// The app's own licence, and those of the works it is built with.
struct CartoucheLicences: Decodable, Equatable, Sendable {
    struct Work: Decodable, Hashable, Identifiable, Sendable {
        let name: String
        /// Its version, or its versions when the app has several, between
        /// commas; empty when its sources give none.
        let version: String
        /// Its licence, as SPDX names it, such as "MIT OR Apache-2.0".
        let licence: String
        /// The page of its project, or empty.
        let url: String
        /// The texts of its licence, by their number in the list's.
        let texts: [Int]

        var id: String { name + " " + version + " " + licence }

        var project: URL? { URL(string: url) }
    }

    let app: Work
    /// By name.
    let works: [Work]
    let texts: [String]

    /// The file the build puts in the app.
    static let resource = "CartoucheLicences"

    /// Where it is in this copy; nil in one built without it, as swift test
    /// builds the launcher's parts.
    static var file: URL? { Bundle.main.url(forResource: resource, withExtension: "json") }

    /// Those this copy carries, read from its file: most of a megabyte, not
    /// for the main thread.
    static func carried() -> CartoucheLicences? {
        guard let file, let data = try? Data(contentsOf: file) else { return nil }
        return try? read(data)
    }

    static func read(_ data: Data) throws -> CartoucheLicences {
        try JSONDecoder().decode(CartoucheLicences.self, from: data)
    }

    /// A work and the texts of its licence, which its page shows.
    struct Page: Hashable, Sendable {
        let work: Work
        let texts: [String]
    }

    func page(of work: Work) -> Page {
        Page(work: work, texts: work.texts.filter(texts.indices.contains).map { texts[$0] })
    }

    /// TEXT in paragraphs, each line cut to a page's width joined to the one
    /// it carries on, so that a screen as narrow as an iPhone's cuts them at
    /// its own. The words are the text's, all of them; a line that starts an
    /// item, or a copyright, stays apart, as does what follows a short one,
    /// such as a title.
    static func paragraphs(of text: String) -> [String] {
        let lines = text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
        var paragraphs: [String] = []
        for block in lines.split(separator: "") {
            // The width its lines were cut to.
            let width = block.map(\.count).max() ?? 0
            var last: String?
            for line in block {
                if let last, isCut(last, to: width, before: line), !startsApart(line) {
                    paragraphs[paragraphs.count - 1] += " " + line
                } else {
                    paragraphs.append(line)
                }
                last = line
            }
        }
        return paragraphs
    }

    /// Whether LINE was cut to a page's width, not ended there: it is as
    /// long as one, or, in a text cut narrower, WIDTH wide, it had no room
    /// for the first word of NEXT. A copyright that comes to its end was not.
    static func isCut(_ line: String, to width: Int, before next: String) -> Bool {
        if line.hasPrefix("Copyright"), line.hasSuffix(".") || line.hasSuffix(">") { return false }
        if line.count >= 50 { return true }
        let word = next.prefix { !$0.isWhitespace }
        return line.count >= 40 && line.count + 1 + word.count > width
    }

    /// Whether LINE starts an item of a list, such as "1.", "(a)" or "-", or
    /// names who has the copyright.
    static func startsApart(_ line: String) -> Bool {
        if line.hasPrefix("Copyright") { return true }
        guard let mark = line.split(separator: " ", maxSplits: 1).first, mark.count < line.count else { return false }
        if ["-", "*", "•", "o"].contains(mark) { return true }
        guard let last = mark.last, last == "." || last == ")" else { return false }
        let number = mark.dropLast().drop(while: { $0 == "(" })
        return (1...3).contains(number.count)
            && (number.count == 1 || number.allSatisfy(\.isNumber) || number.allSatisfy { "ivx".contains($0) })
    }
}
