//
//  StretchedPictureTests.swift
//  CartoucheHarnessTests
//
//  Stretch the picture, in a game's settings (docs/decisions/229.md), in
//  the game's process (launcher/Guest/CartoucheStretchedPictureView.m): in
//  landscape, the game's view keeps the size nxnative gives it, its
//  drawable with it, and shows stretched over the whole screen, and the
//  gamepad maps a finger on the game to the whole screen, where the
//  stretched picture shows it. Upright, above the controls, placed by the
//  player (Custom viewport), filling the screen already or on a TV, the
//  picture keeps its shape, as nxnative lays it out. The harness has no
//  game's process, nor nxnative's views: these tests run that code with
//  views that stand in for them, laid out as nxnative's front end lays its
//  own out at each change of the screen (HarnessStretchedPicture.swift).
//  What Play tells the game is in PlayTests.
//
//  Without it, the picture keeps its shape between two black bands, and
//  so does a finger on the game.
//

import UIKit
import XCTest
@testable import CartoucheHarness

final class StretchedPictureTests: HarnessCase {
    /// An iPhone 17 Pro's screen in landscape, in points.
    private let screen = CGRect(x: 0, y: 0, width: 874, height: 402)

    /// Rectangles and sizes the same to a hundredth of a point: UIKit and
    /// Core Animation compute a view's frame through its transform.
    private func assertEqual(_ found: CGRect, _ expected: CGRect, _ message: String = "the picture's rectangle",
                             file: StaticString = #filePath, line: UInt = #line) {
        for (a, b) in [(found.minX, expected.minX), (found.minY, expected.minY), (found.width, expected.width),
                       (found.height, expected.height)] {
            XCTAssertEqual(a, b, accuracy: 0.01, "\(message): \(found), not \(expected)", file: file, line: line)
        }
    }

    private func assertEqual(_ found: CGSize, _ expected: CGSize, _ message: String = "the size the game draws at",
                             file: StaticString = #filePath, line: UInt = #line) {
        for (a, b) in [(found.width, expected.width), (found.height, expected.height)] {
            XCTAssertEqual(a, b, accuracy: 0.01, "\(message): \(found), not \(expected)", file: file, line: line)
        }
    }

    /// The views of a game whose gamepad is of nxnative's layout, stretched
    /// as the player chose.
    private func stretched(_ layout: HarnessNxnativeViews.Layout = .current, width: CGFloat = 874,
                           height: CGFloat = 402) -> HarnessNxnativeViews {
        let views = HarnessNxnativeViews(width: width, height: height, layout: layout)
        XCTAssertTrue(views.stretch(), "Cartouche's code knows the layout of nxnative's gamepad")
        return views
    }

    // MARK: In landscape

    func testInLandscapeThePictureFillsTheScreenStretchedAndAFingerFollowsIt() {
        let views = stretched()
        let picture = HarnessNxnativeViews.fit(screen)
        XCTAssertEqual(picture.width, 714.67, accuracy: 0.01, "nxnative's 16:9 picture, between two bands")
        views.layOut(picture: picture)
        assertEqual(views.shown, screen, "the picture fills the screen")
        assertEqual(views.drawn, picture.size, "the game draws at the size nxnative gave its view")
        assertEqual(views.touched, screen, "a finger on the game lands where the stretched picture shows it")
        XCTAssertEqual(views.game.transform.b, 0)
        XCTAssertEqual(views.game.transform.c, 0, "stretched, never turned")
    }

    /// nxnative lays its views out again at each change of the screen,
    /// setting the game's view's frame over the stretch: the picture keeps
    /// its size and fills the screen still, and turning the iPhone over
    /// changes nothing.
    func testLaidOutAgainThePictureStaysStretched() {
        let views = stretched()
        let picture = HarnessNxnativeViews.fit(screen)
        for _ in 0..<3 {
            views.layOut(picture: picture)
            assertEqual(views.shown, screen, "the picture fills the screen")
            assertEqual(views.drawn, picture.size, "the game draws at the size nxnative gave its view")
            assertEqual(views.touched, screen, "a finger follows the stretched picture")
        }
    }

    /// An iPad's window, in Split View or Stage Manager, takes another size:
    /// the picture fills it, as tall as it is wider, bands above and below
    /// stretched away; upright, it keeps its shape above the controls; on
    /// its side again, it fills the window again.
    func testAWindowOfAnotherSizeIsFilledAndUprightThePictureKeepsItsShape() {
        let views = stretched(width: 1180, height: 820)
        var window = CGRect(x: 0, y: 0, width: 1180, height: 820)
        var picture = HarnessNxnativeViews.fit(window)
        XCTAssertEqual(picture.width, 1180, accuracy: 0.01, "an iPad's picture: as wide as the window")
        views.layOut(picture: picture)
        assertEqual(views.shown, window, "the picture fills the window")
        assertEqual(views.drawn, picture.size)

        window = CGRect(x: 0, y: 0, width: 820, height: 1180)
        views.resize(width: window.width, height: window.height)
        picture = HarnessNxnativeViews.fit(CGRect(x: 0, y: 0, width: 820, height: 590))
        views.layOut(picture: picture, separated: true)
        XCTAssertFalse(views.isTransformed, "upright, the picture is above the controls")
        assertEqual(views.shown, picture, "and keeps its shape")
        assertEqual(views.drawn, picture.size)
        assertEqual(views.touched, picture, "a finger on the game as nxnative maps it")

        window = CGRect(x: 0, y: 0, width: 1366, height: 1024)
        views.resize(width: window.width, height: window.height)
        picture = HarnessNxnativeViews.fit(window)
        views.layOut(picture: picture)
        assertEqual(views.shown, window, "on its side again, the picture fills the window")
        assertEqual(views.drawn, picture.size)
        assertEqual(views.touched, window)
    }

    // MARK: Where the picture keeps its shape

    func testUprightThePictureKeepsItsShapeAboveTheControls() {
        let views = stretched(width: 402, height: 874)
        let picture = HarnessNxnativeViews.fit(CGRect(x: 0, y: 62, width: 402, height: 380))
        views.layOut(picture: picture, separated: true)
        XCTAssertFalse(views.isTransformed)
        assertEqual(views.shown, picture, "upright, the picture keeps its shape")
        assertEqual(views.touched, picture)
    }

    /// An iPhone Duo half open, sideways: the picture above the fold, the
    /// controls under it, as upright.
    func testAboveTheFoldOfAnIPhoneDuoHalfOpenThePictureKeepsItsShape() {
        let views = stretched(width: 890, height: 626)
        let picture = HarnessNxnativeViews.fit(CGRect(x: 0, y: 0, width: 890, height: 300))
        views.layOut(picture: picture, separated: true)
        XCTAssertFalse(views.isTransformed)
        assertEqual(views.shown, picture, "above the fold, the picture keeps its shape")
        assertEqual(views.touched, picture)
    }

    /// Custom viewport, nxnative's: the player sized and placed the
    /// picture themselves.
    func testAPictureThePlayerPlacedKeepsItsShapeAndPlace() {
        let views = stretched()
        let fitted = HarnessNxnativeViews.fit(screen)
        let placed = CGRect(x: fitted.minX + 40, y: 30, width: fitted.width * 0.8, height: fitted.height * 0.8)
        views.layOut(picture: fitted)
        XCTAssertTrue(views.isTransformed)
        views.layOut(picture: placed, custom: true)
        XCTAssertFalse(views.isTransformed, "the stretch goes as the player places the picture")
        assertEqual(views.shown, placed, "where the player placed it")
        assertEqual(views.drawn, placed.size)
        assertEqual(views.touched, placed)
    }

    /// Picture shape › Match screen, on an iPad, for a game that draws a
    /// picture of the screen's shape: no band to stretch away.
    func testAPictureThatFillsTheScreenAlreadyIsLeftAsItIs() {
        let views = stretched(width: 1180, height: 820)
        let window = CGRect(x: 0, y: 0, width: 1180, height: 820)
        views.layOut(picture: window)
        XCTAssertFalse(views.isTransformed)
        assertEqual(views.shown, window, "the picture fills the window already")
        assertEqual(views.touched, window)
    }

    /// A TV, by cable or AirPlay: nxnative moves the game's view there, and
    /// fits the picture to the TV, whichever of the TV's view and the
    /// iPhone's is laid out first; the TV's view lays itself out again once
    /// the stretch is taken away; the iPhone is all gamepad, with no game to
    /// touch. Back on the iPhone, the picture fills its screen again.
    func testOnATVThePictureKeepsItsShapeAndBackOnTheIPhoneItFillsItsScreenAgain() {
        let views = stretched()
        let picture = HarnessNxnativeViews.fit(screen)
        views.layOut(picture: picture)
        XCTAssertTrue(views.isTransformed)
        let tv = HarnessTVView(frame: CGRect(x: 0, y: 0, width: 1920, height: 1080))
        let onTV = HarnessNxnativeViews.fit(tv.bounds)

        // The iPhone's views first, then the TV's.
        views.moveToTV(tv)
        views.layOut(picture: .zero)
        views.layOutTV(tv)
        XCTAssertFalse(views.isTransformed, "on the TV, the picture keeps its shape")
        assertEqual(views.shown, onTV, "fitted to the TV")
        assertEqual(views.drawn, onTV.size, "the game draws at the TV's size")
        XCTAssertEqual(views.touched, .zero, "the iPhone is all gamepad")

        views.moveBack()
        views.layOut(picture: picture)
        assertEqual(views.shown, screen, "back on the iPhone, the picture fills its screen again")
        assertEqual(views.drawn, picture.size)
        assertEqual(views.touched, screen)

        // The TV's view first, over the stretch, then the iPhone's, then the
        // TV's again.
        views.moveToTV(tv)
        views.layOutTV(tv)
        views.layOut(picture: .zero)
        XCTAssertFalse(views.isTransformed, "on the TV, the picture keeps its shape")
        views.layOutTV(tv)
        assertEqual(views.shown, onTV, "fitted to the TV")
        assertEqual(views.drawn, onTV.size, "the game draws at the TV's size")
        XCTAssertEqual(views.touched, .zero, "the iPhone is all gamepad")
    }

    // MARK: nxnative's builds

    /// A game built from nxnative between 4 November and 3 December 2026,
    /// whose layout has no Custom viewport.
    func testAGameOfAnOlderLayoutIsStretchedToo() {
        let views = stretched(.older)
        let picture = HarnessNxnativeViews.fit(screen)
        views.layOut(picture: picture)
        assertEqual(views.shown, screen, "the picture fills the screen")
        assertEqual(views.drawn, picture.size)
        assertEqual(views.touched, screen, "a finger follows the stretched picture")
    }

    /// A gamepad Cartouche's code does not know the layout of is left as
    /// nxnative made it: the picture keeps its shape, rather than a finger
    /// landing away from where the game shows it.
    func testAGamepadOfAnotherLayoutIsLeftAlone() {
        let views = HarnessNxnativeViews(width: 874, height: 402, layout: .other)
        XCTAssertFalse(views.stretch(), "a layout Cartouche's code does not know")
        let picture = HarnessNxnativeViews.fit(screen)
        views.layOut(picture: picture)
        XCTAssertFalse(views.isTransformed)
        assertEqual(views.shown, picture, "the picture keeps its shape")
        assertEqual(views.touched, picture)
    }

    /// Asked twice, as by two starts' code in one process, it stretches
    /// once.
    func testStretchingTwiceStretchesOnce() {
        let views = stretched()
        XCTAssertTrue(views.stretch())
        let picture = HarnessNxnativeViews.fit(screen)
        views.layOut(picture: picture)
        assertEqual(views.shown, screen, "the picture fills the screen")
        assertEqual(views.touched, screen)
    }
}
