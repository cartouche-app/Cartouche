//
//  CoversTests.swift
//  BuilderKitTests
//
//  Which cover of the covers list a game of the library shows (Covers.swift).
//

import Foundation
import XCTest
@testable import BuilderKit

final class CoversTests: XCTestCase {
    /// Hollow Knight: Silksong and Super Mario Bros. Wonder on the Switch, the
    /// latter's Nintendo Switch 2 Edition, and a game of the Switch 2's own.
    private let list = CoverSource.parse(Data("""
    {"covers": [
        {"titleId": "010013C00E930000", "cover": "silksong"},
        {"titleId": "010015100b514000", "cover": "wonder"},
        {"titleId": "040015100B514001", "cover": "wonder2"},
        {"titleId": "0400C3F00006E000", "cover": "mkw"},
        {"titleId": "0100A0000E2F0000"},
        {"titleId": "0100000000010000", "cover": "../odyssey"}
    ]}
    """.utf8))

    func testItsOwn() {
        XCTAssertEqual(CoverSource.cover("010015100B514000", in: list), "wonder")
        XCTAssertEqual(CoverSource.cover("040015100b514001", in: list), "wonder2")
        XCTAssertEqual(CoverSource.cover("0400C3F00006E000", in: list), "mkw")
        // None in the list, and what no cover of IGDB's is named.
        XCTAssertNil(CoverSource.cover("0100A0000E2F0000", in: list))
        XCTAssertNil(CoverSource.cover("0100000000010000", in: list))
    }

    /// The library names a Switch 2 Edition by its own title ID, as nxnative
    /// does: it keeps the cover it had under the Switch game's.
    func testTheSwitchGamesForItsSwitch2Program() {
        XCTAssertEqual(CoverSource.cover("040013C00E930000", in: list), "silksong")
        XCTAssertEqual(CoverSource.cover("040013C00E930001", in: list), "silksong")
        XCTAssertNil(CoverSource.cover("040013C00E940000", in: list))
        // Not the other way round.
        XCTAssertNil(CoverSource.cover("0100C3F00006E000", in: list))
    }
}
