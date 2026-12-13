//
//  HarnessStretchedPicture.swift
//  CartoucheHarness
//
//  Cartouche's code in the game's process that stretches the game's
//  picture to fill the screen in landscape, when the player turns on
//  Stretch the picture (launcher/Guest/CartoucheStretchedPictureView.m,
//  docs/decisions/229.md), for the tests (Tests/StretchedPictureTests.swift,
//  Tests/PlayTests.swift): on the iPhone, it runs in the game's process,
//  among nxnative's views, which the harness has none of, so the tests run
//  it in the harness's own, with views that stand in for nxnative's
//  (HarnessGameViews.h), laid out as nxnative's front end lays its own out
//  (front_ios.m, DmRootVC viewDidLayoutSubviews).
//

import UIKit

enum HarnessStretchedPicture {
    /// The file the game's process reads in its data folder.
    static var file: String { CartoucheStretchedPictureFile }

    /// Whether the game's process, its data folder HOME, stretches the
    /// picture, as it reads the file there.
    static func isOn(home: URL) -> Bool {
        CartoucheStretchedPictureIsOn(home.path)
    }
}

/// A game's views, as nxnative's front end makes them: its root view, the
/// game's view of Metal at the bottom, and the gamepad's view over the
/// whole root view, of one of nxnative's layouts.
final class HarnessNxnativeViews {
    enum Layout {
        /// nxnative's since its 6e416dc7, with Custom viewport.
        case current
        /// nxnative's before.
        case older
        /// An arrange: that takes another layout.
        case other
    }

    let root: UIView
    let game: UIView
    let pad: UIView

    init(width: CGFloat, height: CGFloat, layout: Layout) {
        root = UIView(frame: CGRect(x: 0, y: 0, width: width, height: height))
        game = HarnessGameView(frame: root.bounds)
        switch layout {
        case .current: pad = HarnessPad(frame: root.bounds)
        case .older: pad = HarnessOlderPad(frame: root.bounds)
        case .other: pad = HarnessOtherPad(frame: root.bounds)
        }
        root.addSubview(game)
        root.addSubview(pad)
    }

    /// From now on, Cartouche's code stretches the picture of the games
    /// whose gamepad is of this one's class: false when it does not know
    /// its layout.
    @discardableResult
    func stretch() -> Bool {
        CartoucheStretchedPictureStretch(type(of: pad))
    }

    /// The root view turns, or an iPad's window takes another size.
    func resize(width: CGFloat, height: CGFloat) {
        root.frame = CGRect(x: 0, y: 0, width: width, height: height)
    }

    /// The largest rectangle of the picture's shape, ASPECT its width over
    /// its height, centered in BOUNDS, as nxnative places the picture
    /// (DmLayout.h, dm_aspect_fit).
    static func fit(_ bounds: CGRect, aspect: CGFloat = 16.0 / 9.0) -> CGRect {
        var width = bounds.width, height = bounds.height
        if width / height > aspect { width = height * aspect } else { height = width / aspect }
        return CGRect(x: (bounds.midX - width / 2).rounded(.down), y: (bounds.midY - height / 2).rounded(.down),
                      width: width, height: height)
    }

    /// The views laid out as nxnative's front end lays them out: the game's
    /// view to PICTURE, unless a TV shows it, the gamepad over the whole
    /// root view, then the gamepad given the layout, the picture SEPARATED
    /// from the controls, or placed by the player (CUSTOM).
    func layOut(picture: CGRect, separated: Bool = false, custom: Bool = false) {
        if game.superview === root { game.frame = picture }
        pad.frame = root.bounds
        let controls = root.bounds
        switch pad {
        case let pad as HarnessPad:
            pad.arrange(HarnessPadLayout(game: picture, controls: controls, separated: ObjCBool(separated),
                                         topSafeOnly: false, customPicture: ObjCBool(custom)))
        case let pad as HarnessOlderPad:
            pad.arrange(HarnessOlderPadLayout(game: picture, controls: controls, separated: ObjCBool(separated),
                                              topSafeOnly: false))
        case let pad as HarnessOtherPad:
            pad.arrange(picture)
        default:
            break
        }
    }

    /// The picture's rectangle the gamepad maps a finger on the game to, as
    /// it was given it.
    var touched: CGRect {
        switch pad {
        case let pad as HarnessPad: return pad.picture
        case let pad as HarnessOlderPad: return pad.picture
        case let pad as HarnessOtherPad: return pad.picture
        default: return .null
        }
    }

    /// The picture as Core Animation shows it, in its view's superview:
    /// the view's size, stretched by its transform about its center.
    var shown: CGRect {
        let transform = game.transform
        let width = game.bounds.width * transform.a, height = game.bounds.height * transform.d
        return CGRect(x: game.center.x + transform.tx - width / 2, y: game.center.y + transform.ty - height / 2,
                      width: width, height: height)
    }

    /// Whether the game's view is stretched or turned at all.
    var isTransformed: Bool { !game.transform.isIdentity }

    /// The size the game draws at: its view's own, which its drawable
    /// takes (front_ios.m, DmGameView layoutSubviews).
    var drawn: CGSize { game.bounds.size }

    /// A TV connected: nxnative moves the game's view into the TV's view,
    /// to be laid out (front_ios.m, tv_attach).
    func moveToTV(_ tv: HarnessTVView) {
        tv.addSubview(game)
        tv.setNeedsLayout()
    }

    /// The TV's view lays the picture out, if it is to.
    func layOutTV(_ tv: HarnessTVView) {
        tv.layoutIfNeeded()
    }

    /// The TV gone: the game's view back at the bottom of the root view.
    func moveBack() {
        root.insertSubview(game, at: 0)
    }
}

/// The view of nxnative's view controller for a TV (front_ios.m, DmTVVC
/// viewDidLayoutSubviews): as it lays itself out, it fits the game's view,
/// its subview, to the TV.
final class HarnessTVView: UIView {
    override func layoutSubviews() {
        super.layoutSubviews()
        for view in subviews { view.frame = HarnessNxnativeViews.fit(bounds) }
    }
}
