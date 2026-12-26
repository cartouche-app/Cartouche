//
//  NotificationServiceUITests.swift
//  CartoucheGalleryUITests
//
//  Cartouche on an iPhone whose notification service does not answer, as the
//  simulator's for minutes after it boots on the CI's Macs: the console opens
//  and answers all the same.
//  Cartouche asks that service to clear its icon's badge and to schedule its
//  warnings each time it comes to the screen, and waited for it on the main
//  thread, frozen (CartoucheRenewal.notificationQueue).
//

import XCTest

final class NotificationServiceUITests: ConsoleTestCase {
    /// The simulator's usernotificationsd stopped, for this test alone: the
    /// console opens, comes back from the Home Screen, and the System page
    /// opens and closes.
    @MainActor
    func testTheConsoleAnswersWhileIOSsNotificationServiceDoesNot() throws {
        let service = try XCTUnwrap(Self.service(), "This simulator runs no usernotificationsd")
        addTeardownBlock { kill(service, SIGCONT) }
        XCTAssertEqual(kill(service, SIGSTOP), 0, "usernotificationsd did not stop: \(String(cString: strerror(errno)))")

        let app = openConsole()
        XCUIDevice.shared.press(.home)
        app.activate()
        expect(waitUntil(15) { isOnConsole(app) }, "The console did not come back from the Home Screen", in: app)
        tap(app.buttons[Words.system], "System in the dock", in: app)
        let page = app.navigationBars[Words.system]
        expect(page.waitForExistence(timeout: 15), "The System page did not open", in: app)
        tap(page.buttons[Words.done], "Done of the System page", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "Done did not bring the console back", in: app)
        expectMainThreadAnswered(app)
    }

    /// The simulator's own usernotificationsd, which its launchd started, as
    /// it did these tests: the Mac has another, of its own launchd. A
    /// process's name is its first sixteen letters there.
    private static func service() -> pid_t? {
        var asked = [CTL_KERN, KERN_PROC, KERN_PROC_UID, Int32(getuid())]
        var size = 0
        guard sysctl(&asked, UInt32(asked.count), nil, &size, nil, 0) == 0 else { return nil }
        let stride = MemoryLayout<kinfo_proc>.stride
        // Room for those that start meanwhile.
        var processes = [kinfo_proc](repeating: kinfo_proc(), count: size / stride + 64)
        size = processes.count * stride
        guard sysctl(&asked, UInt32(asked.count), &processes, &size, nil, 0) == 0 else { return nil }
        return processes.prefix(size / stride).first { process in
            let name = withUnsafeBytes(of: process.kp_proc.p_comm) { bytes in
                String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
            }
            return process.kp_eproc.e_ppid == getppid() && name == String("usernotificationsd".prefix(16))
        }?.kp_proc.p_pid
    }
}
