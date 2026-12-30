import Foundation
import XCTest
@testable import CartoucheCore

/// The licences of what Cartouche is built with, as the build's file has them
/// (app/licences/collect.py) and as their page shows them.
final class CartoucheLicencesTests: XCTestCase {
    private static let file = Data("""
    {"app": {"name": "Cartouche", "version": "", "licence": "AGPL-3.0", "url": "https://github.com/cartouche-app/Cartouche", "texts": [0]},
     "works": [{"name": "ellekit", "version": "1.1.3", "licence": "BSD-3-Clause", "url": "", "texts": [1, 2]},
               {"name": "rand", "version": "0.8.5, 0.9.2", "licence": "MIT OR Apache-2.0", "url": "https://github.com/rust-random/rand", "texts": [2, 7]}],
     "texts": ["The first.", "The second.", "The third."]}
    """.utf8)

    func testAWorksPageHasItsOwnTexts() throws {
        let licences = try CartoucheLicences.read(Self.file)
        XCTAssertEqual(licences.app.name, "Cartouche")
        XCTAssertEqual(licences.app.project?.absoluteString, "https://github.com/cartouche-app/Cartouche")
        XCTAssertEqual(licences.works.map(\.name), ["ellekit", "rand"])
        XCTAssertEqual(licences.page(of: licences.app).texts, ["The first."])
        XCTAssertEqual(licences.page(of: licences.works[0]).texts, ["The second.", "The third."])
        XCTAssertNil(licences.works[0].project, "a work without a page of its project shows a link to nothing")
        // A number the file has no text for, which the build never writes.
        XCTAssertEqual(licences.page(of: licences.works[1]).texts, ["The third."])
    }

    /// The lines of a file are cut to a page's width: a screen as narrow as
    /// an iPhone's would cut each again, a few words further.
    func testLinesCutToAPageAreJoined() {
        let text = """
        MIT License

        Copyright (c) 2023 Someone
        Copyright (c) 2024 Someone who has a longer name than the first, and others

        Permission is hereby granted, free of charge, to any person obtaining a copy
        of this software and associated documentation files (the "Software"), to deal
        in the Software without restriction.
        THE SOFTWARE IS PROVIDED "AS IS".
        """
        XCTAssertEqual(CartoucheLicences.paragraphs(of: text), [
            "MIT License",
            "Copyright (c) 2023 Someone",
            "Copyright (c) 2024 Someone who has a longer name than the first, and others",
            "Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the \"Software\"), to deal in the Software without restriction.",
            "THE SOFTWARE IS PROVIDED \"AS IS\".",
        ])
    }

    /// Most of Rust's libraries have the MIT licence cut to 56 columns, where
    /// "Software without restriction, including without" is a whole line.
    func testLinesCutNarrowerAreJoinedToo() {
        let text = """
        Permission is hereby granted, free of charge, to any
        person obtaining a copy of this software and associated
        documentation files (the "Software"), to deal in the
        Software without restriction, including without
        limitation the rights to use, copy, modify, merge,
        publish, distribute, sublicense, and/or sell copies of
        the Software, and to permit persons to whom the Software
        is furnished to do so, subject to the following
        conditions:

        The above copyright notice
        """
        let paragraphs = CartoucheLicences.paragraphs(of: text)
        XCTAssertEqual(paragraphs.count, 2)
        XCTAssertTrue(paragraphs[0].hasSuffix("is furnished to do so, subject to the following conditions:"), paragraphs[0])
    }

    /// Items, titles and copyrights stay on their own; a line that only goes
    /// on about the copyright does not.
    func testItemsTitlesAndCopyrightsStayApart() {
        let text = """
                                       Apache License
                                 Version 2.0, January 2004
                              http://www.apache.org/licenses/

           4. Redistribution. You may reproduce and distribute copies of the Work,
              provided that You meet the following conditions of this paragraph:
              (a) You must give any other recipients of the Work a copy of this one,
                  copyright notices included; and
              (iv) You must cause any modified files to carry prominent notices that
              - one of its lines names, or
              * another
        """
        XCTAssertEqual(CartoucheLicences.paragraphs(of: text), [
            "Apache License",
            "Version 2.0, January 2004",
            "http://www.apache.org/licenses/",
            "4. Redistribution. You may reproduce and distribute copies of the Work, provided that You meet the following conditions of this paragraph:",
            "(a) You must give any other recipients of the Work a copy of this one, copyright notices included; and",
            "(iv) You must cause any modified files to carry prominent notices that",
            "- one of its lines names, or",
            "* another",
        ])
    }

    /// The head of the GNU licences, Cartouche's own first: the sentence
    /// after the copyright is not its end. One cut on the way goes on.
    func testWhatFollowsAWholeCopyrightStaysApart() {
        let text = """
         Copyright (C) 2007 Free Software Foundation, Inc. <https://fsf.org/>
         Everyone is permitted to copy and distribute verbatim copies
         of this license document, but changing it is not allowed.

        Copyright (c) 1991, 1993 The Regents of the University of California. All
        rights reserved.
        Copyright (c) 2015-2020 The authors of a library. All rights reserved.
        Distributed under the terms its page has.
        """
        XCTAssertEqual(CartoucheLicences.paragraphs(of: text), [
            "Copyright (C) 2007 Free Software Foundation, Inc. <https://fsf.org/>",
            "Everyone is permitted to copy and distribute verbatim copies of this license document, but changing it is not allowed.",
            "Copyright (c) 1991, 1993 The Regents of the University of California. All rights reserved.",
            "Copyright (c) 2015-2020 The authors of a library. All rights reserved.",
            "Distributed under the terms its page has.",
        ])
    }

    /// The licences are to be read as they are: every word of the texts of
    /// the repository, Cartouche's own first, in its order.
    func testNoWordIsLost() throws {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<4 { root.deleteLastPathComponent() }
        let folder = root.appendingPathComponent("app/licences/texts", isDirectory: true)
        let texts = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        XCTAssertGreaterThan(texts.count, 5)
        for file in [root.appendingPathComponent("LICENSE")] + texts {
            let text = try String(contentsOf: file, encoding: .utf8)
            let paragraphs = CartoucheLicences.paragraphs(of: text)
            XCTAssertEqual(paragraphs.joined(separator: " ").split(whereSeparator: \.isWhitespace),
                           text.split(whereSeparator: \.isWhitespace), file.lastPathComponent)
            XCTAssertFalse(paragraphs.contains(""), file.lastPathComponent)
        }
    }
}
