//
//  CheatsCarryTests.swift
//  BuilderKitTests
//
//  The engine's answer once it made a game's cheats of an old build for the
//  one installed (cheats.py, decision 215), as the app reads it: the
//  fixture is what builder/tests/test_cheats.py got.
//

import Foundation
import XCTest
@testable import BuilderKit

final class CheatsCarryTests: XCTestCase {
    func testTheAnswerSaysWhatWasMadeFromWhat() throws {
        var output = Data("Making the cheats for the version installed…\n".utf8)
        output.append(try Fixture.answer("cheats-carry"))
        output.append(10)
        let answer = try Engine.decode(CheatsCarryAnswer.self, from: RunResult(status: 0, output: output))
        XCTAssertEqual(answer.build, "F3B1A6E2C49D0857")
        XCTAssertEqual(answer.old, "8A41C2F09B3D7E15")
        XCTAssertEqual(answer.source, "8A41C2F09B3D7E15.cheats.toml")
        XCTAssertTrue(answer.imported)
        XCTAssertEqual(answer.compiled, 2)
        XCTAssertEqual(answer.skipped, 1)
        XCTAssertEqual(answer.ticks, 3)
    }

    func testABlockedAnswerIsThePlayersSentence() throws {
        let line = "{\"error\": {\"kind\": \"blocked\", \"message\": \"The version of the game installed has its cheats already.\"}}\n"
        XCTAssertThrowsError(try Engine.decode(CheatsCarryAnswer.self, from: RunResult(status: 3, output: Data(line.utf8)))) { error in
            XCTAssertEqual((error as? EngineFailure)?.kind, "blocked")
            XCTAssertEqual((error as? EngineFailure)?.message, "The version of the game installed has its cheats already.")
        }
    }
}
