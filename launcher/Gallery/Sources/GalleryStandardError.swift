//
//  GalleryStandardError.swift
//  CartoucheGallery
//
//  Where the gallery writes its standard error while the UI tests drive it
//  (-GalleryTest 1): a file of its own, gallery-console.txt in its tmp,
//  which uitests.sh copies into its results, as the harness writes its own
//  (launcher/Harness/Sources/HarnessStandardError.swift). As XCTest starts
//  the app, os_log mirrors every line, UIKit's and QuartzCore's included,
//  to standard error, which the tests' runner reads; when it reads nothing
//  of it for a while, on a busy Mac of the CI, the next line waits, on the
//  thread that writes it. On 1 December, lines QuartzCore logged from the
//  main thread held it 2.5 s of the 4.0 s the watch failed GuideUITests on,
//  and 1.6 s of the 2.6 s it failed the same test on before (run
//  46643420098, GalleryWatch).
//

import Foundation

enum GalleryStandardError {
    /// The file. Each start of the gallery adds to it; uitests.sh empties
    /// it before the tests.
    static let file = FileManager.default.temporaryDirectory.appendingPathComponent("gallery-console.txt")

    private static var descriptor: Int32 = -1
    /// What XCTest gave the app as standard error, kept open, unwritten, so
    /// that its reader never sees it closed.
    private static var tests: Int32 = -1

    /// Points standard error at the file, as the gallery starts for a
    /// test, before it logs anything.
    static func start() {
        guard descriptor < 0 else { return }
        descriptor = open(file.path, O_WRONLY | O_CREAT | O_APPEND, 0o644)
        guard descriptor >= 0 else { return }
        tests = dup(STDERR_FILENO)
        fflush(stderr)
        dup2(descriptor, STDERR_FILENO)
    }

    /// Whether standard error is the file, as the watch's readout says it.
    static var isTheFile: Bool {
        var mine = stat()
        var theirs = stat()
        return descriptor >= 0 && fstat(descriptor, &mine) == 0 && fstat(STDERR_FILENO, &theirs) == 0
            && mine.st_dev == theirs.st_dev && mine.st_ino == theirs.st_ino
    }
}
