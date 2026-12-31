//
//  CartoucheBridgeRetry.swift
//  CartoucheCore
//
//  Asking LiveContainer's bridge to the built-in SideStore again, by
//  itself, when LiveProcess, which SideStore runs in, did not start: apart
//  from the sign-in, the registration of this iPhone, the update and the
//  renewal that ask it (CartoucheAccount.swift, CartoucheUpdates.swift,
//  CartoucheRenewal.swift), so that it can be tested.
//
//  Platform-independent: tested on its own by launcher/Package.swift.
//

import Foundation

/// LiveContainer's bridge to the built-in SideStore looks LiveProcess, the
/// extension SideStore runs in, up by its identifier before it starts
/// anything (NSExtension(identifier:), in
/// app/LiveContainer/SideStoreSupport/SideStore.swift), and iOS sometimes
/// hands it none: the bridge then answers "Failed to start extension
/// nilError", followed by LiveContainer's advice to other sideloaders'
/// players, in English (CartoucheFailure.Cause.liveProcessFailed). Nothing
/// of SideStore's action ran, and the same call a moment later finds
/// LiveProcess. Up to 0.20.0, the player read those words and tried again:
/// at each version since 0.11.1, copies failed so as they updated, 8 of
/// about 52 from 0.19.0 to 0.20.0, 2 to 5 times in a row, and 7 of them
/// went through at a later try, Cartouche still open; on November 13, a
/// player's report showed 5 tries fail so in 11 seconds, and a renewal 3
/// minutes later went through. Cartouche now asks again by itself, after
/// each of `waits`, once no renewal is under way, as before its first call.
///
/// That was not always enough. From December 9 to 31, 2026, 16 updates went
/// through at the first, second or third of those calls, none at the fourth,
/// and 30, on 22 copies, had all five calls refused; yet the player's next
/// try, nearly always without closing Cartouche, went through 19 times of 25,
/// 15 of them at its first call. An update refused so now starts over by
/// itself, once, whole, as that next try does (startsOver, decision 273).
enum CartoucheBridgeRetry {
    /// How long Cartouche waits before it asks the bridge again, each time:
    /// four more calls, 30 seconds in all at most, which the player spends
    /// on the step they were at, rather than on LiveContainer's words.
    static var waits: [TimeInterval] = [2, 4, 8, 16]

    /// Whether the bridge's ANSWER says that LiveProcess did not start
    /// (CartoucheFailure.bridgeSentences).
    static func liveProcessDidNotStart(_ answer: String?) -> Bool {
        guard let answer else { return false }
        let text = CartoucheSignInMessage.readable(answer)
        return CartoucheFailure.bridgeSentences.contains { $0.cause == .liveProcessFailed && text.hasPrefix($0.prefix) }
    }

    /// How long Cartouche waits before it asks the bridge again, the bridge
    /// having given ANSWER once Cartouche had asked again RETRIES times: nil
    /// when it asks no more, for any other answer, or once `waits` are
    /// spent.
    static func wait(after answer: String?, retries: Int) -> TimeInterval? {
        guard liveProcessDidNotStart(answer), waits.indices.contains(retries) else { return nil }
        return waits[retries]
    }

    /// Whether an update starts over by itself, whole, from the reading of
    /// its source (CartoucheUpdates.run): the bridge gave ANSWER once Cartouche
    /// had asked again after each of `waits`, LiveProcess still not started.
    /// Once: not when it STARTED OVER already. Any other answer ends the
    /// update, as before.
    static func startsOver(after answer: String?, startedOver: Bool) -> Bool {
        !startedOver && liveProcessDidNotStart(answer)
    }

    /// Hands the built-in SideStore an action through the bridge, which ASK
    /// calls, with how many times Cartouche asked again before, giving it
    /// what the bridge answers: once no renewal is under way, as AFTER
    /// RENEWAL runs what it is given, and again, the same way, after each
    /// wait for a LiveProcess that did not start, as WAIT lets the time
    /// pass. Then FINISHED, with the bridge's last answer and how many times
    /// Cartouche asked again. ASK may end the action itself instead, without
    /// the bridge: it then gives no answer, and FINISHED never comes. NOTE
    /// writes each new call in the journal, with WHAT, the action's name
    /// there.
    static func call(_ what: String,
                     afterRenewal: @escaping (@escaping () -> Void) -> Void,
                     wait: @escaping (TimeInterval, @escaping () -> Void) -> Void,
                     note: @escaping (String) -> Void,
                     ask: @escaping (Int, @escaping (String?) -> Void) -> Void,
                     finished: @escaping (String?, Int) -> Void) {
        func attempt(_ retries: Int) {
            afterRenewal {
                ask(retries) { answer in
                    guard let seconds = Self.wait(after: answer, retries: retries) else {
                        finished(answer, retries)
                        return
                    }
                    note(journal(what, asksAgainIn: seconds))
                    wait(seconds) { attempt(retries + 1) }
                }
            }
        }
        attempt(0)
    }

    /// What the journal says as Cartouche asks the bridge again for WHAT,
    /// SECONDS later.
    static func journal(_ what: String, asksAgainIn seconds: TimeInterval) -> String {
        what + ": LiveProcess did not start, asking again in " + String(format: "%g", seconds) + " s"
    }

    /// What the journal says as WHAT starts over, after CALLS of the bridge.
    static func journal(_ what: String, startsOverAfter calls: Int) -> String {
        what + ": LiveProcess did not start after \(calls) calls, starting over by itself"
    }

    /// The field the measurements send it in, with the action's end or its
    /// error, when Cartouche asked again (telemetry/README.md): the calls of
    /// an update that started over count with those before, 5 at its first.
    static let field = "liveProcessRetries"
}
