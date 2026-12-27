//
//  CartoucheShareSheet.swift
//  Cartouche
//
//  UIKit's share sheet, for the buttons whose sharing the game measurements
//  hear: Add Cartouche's tunnel, which hands WireGuard its tunnel (decision
//  239, CartoucheWireGuard.swift), and the guide's Send the steps to my
//  Mac, which sends the Mac the page of Cartouche for Mac (decision 242).
//  SwiftUI's ShareLink says nothing of where it sent what it shared;
//  UIKit's sheet says which activity the player chose, which Cartouche
//  turns into a kind of place, never an app's name (CartoucheTunnelShare,
//  CartoucheLinkShare), and the measurements hear the first time for each.
//  On an iPad, the sheet comes out of the button the player tapped.
//

import SwiftUI
import UIKit

@available(iOS 17.0, *)
@MainActor
enum CartoucheShareSheet {
    /// Shows the share sheet with ITEMS over what is on screen, out of
    /// ANCHOR on an iPad. Once the player sent them, DONE has the type of
    /// the activity they chose.
    static func present(_ items: [Any], from anchor: UIView?, done: @escaping @MainActor (String?) -> Void) {
        let sheet = UIActivityViewController(activityItems: items, applicationActivities: nil)
        sheet.completionWithItemsHandler = { activity, completed, _, _ in
            guard completed else { return }
            let type = activity?.rawValue
            Task { @MainActor in done(type) }
        }
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        guard var presenter = (anchor?.window ?? windows.first { $0.isKeyWindow })?.rootViewController else { return }
        while let presented = presenter.presentedViewController, !presented.isBeingDismissed {
            presenter = presented
        }
        if let popover = sheet.popoverPresentationController {
            if let anchor, anchor.window != nil {
                popover.sourceView = anchor
                popover.sourceRect = anchor.bounds
            } else {
                let view = presenter.view!
                popover.sourceView = view
                popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
                popover.permittedArrowDirections = []
            }
        }
        presenter.present(sheet, animated: true)
    }
}

/// A button that shares what ITEMS gives through UIKit's share sheet: each
/// tap is OFFER's at PLACE, and where the sheet sent it, as KIND says it,
/// OFFER's `offer.taken`, the first time on this copy for each kind.
@available(iOS 17.0, *)
struct CartoucheShareButton<Content: View>: View {
    let offer: CartoucheOffer
    let place: CartoucheOffer.Place
    let items: () -> [Any]
    /// The kind of place an activity's type is, nil for none.
    let kind: (String?) -> String?
    @ViewBuilder let label: () -> Content
    /// The button's own view, which the sheet comes out of on an iPad.
    @State private var anchor = CartoucheShareAnchor()

    var body: some View {
        Button {
            offer.tapped(at: place)
            let items = items()
            guard !items.isEmpty else { return }
            CartoucheShareSheet.present(items, from: anchor.view) { type in
                if let kind = kind(type) { offer.noteTaken(kind: kind) }
            }
        } label: {
            label()
                .background(CartoucheShareAnchorView(anchor: anchor))
        }
    }
}

/// The guide's Send the steps to my Mac: the page of Cartouche for Mac,
/// with SUBJECT for a mail, and MESSAGE beside it, except by AirDrop, which
/// opens the page on the Mac at once, and copied, which pastes the page
/// alone (CartoucheLinkShare.sendsMessage).
@available(iOS 17.0, *)
enum CartoucheLinkShareItems {
    static func items(_ url: URL, subject: String, message: String) -> [Any] {
        [Page(url: url, subject: subject), Message(text: message)]
    }

    private final class Page: NSObject, UIActivityItemSource {
        let url: URL
        let subject: String

        init(url: URL, subject: String) {
            self.url = url
            self.subject = subject
        }

        func activityViewControllerPlaceholderItem(_ controller: UIActivityViewController) -> Any { url }

        func activityViewController(_ controller: UIActivityViewController,
                                    itemForActivityType type: UIActivity.ActivityType?) -> Any? { url }

        func activityViewController(_ controller: UIActivityViewController,
                                    subjectForActivityType type: UIActivity.ActivityType?) -> String { subject }
    }

    private final class Message: NSObject, UIActivityItemSource {
        let text: String

        init(text: String) {
            self.text = text
        }

        func activityViewControllerPlaceholderItem(_ controller: UIActivityViewController) -> Any { text }

        func activityViewController(_ controller: UIActivityViewController,
                                    itemForActivityType type: UIActivity.ActivityType?) -> Any? {
            CartoucheLinkShare.sendsMessage(to: type?.rawValue) ? text : nil
        }
    }
}

/// Where a share sheet comes out of, on an iPad: the view under a button's
/// label.
final class CartoucheShareAnchor {
    weak var view: UIView?
}

private struct CartoucheShareAnchorView: UIViewRepresentable {
    let anchor: CartoucheShareAnchor

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        anchor.view = view
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        anchor.view = view
    }
}
