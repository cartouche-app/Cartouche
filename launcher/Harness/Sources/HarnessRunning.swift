//
//  HarnessRunning.swift
//  CartoucheHarness
//
//  The test that runs now, in a file of the app's that harness.sh reads
//  for each line it says while the tests run. GitHub cancels a job on a Mac
//  short of memory without a word of the test that ran, and Xcode's log
//  names none: on 1 December the Mac's memory free fell from 48 to 20 %
//  within a minute, 2.9 GB of it held by SimRenderServer, some time among
//  the last 60 tests (run 46614209630).
//

import Foundation

enum HarnessRunning {
    /// The file, beside the standard error's (HarnessStandardError.swift).
    static let file = HarnessStandardError.file.deletingLastPathComponent()
        .appendingPathComponent("running.txt")

    /// None yet, as the app starts for a run of the tests: what the file
    /// said is a run's before.
    static func start() {
        try? FileManager.default.removeItem(at: file)
    }

    /// NAME runs now, "-[TVTests testQuitClosesTheGamesSceneOnTheTV]".
    static func say(_ name: String) {
        try? Data(name.utf8).write(to: file, options: .atomic)
    }
}
