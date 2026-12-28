//
//  ConsoleScreen.swift
//  Cartouche on the Mac
//
//  The room the Mac's screen leaves a window, between the menu bar and the
//  Dock. A laptop set to the largest text of its settings is 640 or 665
//  points tall and leaves about 540 of them, less than the app's window and
//  its sheets ask elsewhere: their last buttons were under the Dock, and
//  the window could not be made shorter. Each is cut there to that room, its
//  page scrolling; on a screen that holds them, nothing changes.
//

import AppKit

public enum CartoucheMacScreen {
    /// The title and the toolbar of the app's window, over its page.
    public static let toolbar: CGFloat = 52
    /// Its sheets hang under them, with a little room below.
    public static let overSheet: CGFloat = 64
    /// A sheet whose buttons stand in a bar of its own, 65 points tall, under
    /// what it is given a height for.
    static let overForm: CGFloat = 129
    /// What a window keeps whatever its screen says, as one does that is
    /// going to sleep.
    static let least: CGFloat = 400

    /// The room of another screen in the place of this Mac's, for the app's
    /// layout check and its gallery.
    @MainActor public static var pretended: CGFloat?

    /// WANTED, the height of what stands under TAKEN in a window, or what
    /// the lowest of the Mac's screens leaves it.
    @MainActor
    public static func height(_ wanted: CGFloat, under taken: CGFloat) -> CGFloat {
        guard let room = pretended ?? NSScreen.screens.map(\.visibleFrame.height).min() else { return wanted }
        return height(wanted, under: taken, in: room)
    }

    static func height(_ wanted: CGFloat, under taken: CGFloat, in room: CGFloat) -> CGFloat {
        min(wanted, max(room - taken, least))
    }
}
