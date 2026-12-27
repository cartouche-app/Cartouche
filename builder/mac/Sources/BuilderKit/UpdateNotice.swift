//
//  UpdateNotice.swift
//  Cartouche Builder
//
//  What the window says of the app's own update once it is ready, on one
//  line at its bottom, under the console as under the builder's pages
//  (UpdateLine.swift). An update downloaded goes in place by itself as the
//  app quits, or while no window is open: a player who never closes the
//  window, nor opens the settings or looks at the menu bar, stayed on the
//  version they had without knowing that another waited (decision 252).
//

import Foundation

public enum UpdateNotice: Equatable, Sendable {
    /// The release is downloaded and checked: it waits for `Wait`.
    case ready(BuilderRelease, Wait)
    /// It goes in place of the app now.
    case installing

    /// What an update ready waits for.
    public enum Wait: Equatable, Sendable {
        /// The app quitting, or Restart.
        case quitting
        /// Restart alone: the app is in a folder that takes the password of
        /// an administrator, which the app does not ask for as it quits
        /// (Updater.installsAtQuit).
        case restart
        /// The end of the build that runs, as it runs the engine inside the
        /// app: until then, Restart does nothing.
        case build
    }

    /// What the window says of an update in STATE: nothing until it is
    /// ready, nor of the version whose line the player closed (CLOSED).
    /// BUILDING: a build runs. ASKSPASSWORD: replacing the app asks for an
    /// administrator's password.
    public init?(_ state: Updater.State, closed: String?, building: Bool, asksPassword: Bool) {
        switch state {
        case let .ready(release):
            guard release.version != closed else { return nil }
            self = .ready(release, building ? .build : asksPassword ? .restart : .quitting)
        case .installing:
            self = .installing
        case .idle, .upToDate, .checking, .available, .downloading, .failed:
            return nil
        }
    }

    public var words: String {
        switch self {
        case let .ready(release, .quitting):
            return trf("updateNotice.readyWhenYouQuit", "Version %@ is ready: it installs when you quit the app.", "\(release.version)")
        case let .ready(release, .restart):
            return trf("updateNotice.readyOnceRestarted", "Version %@ is ready: restart Cartouche to install it.", "\(release.version)")
        case let .ready(release, .build):
            return trf("updateNotice.readyAfterTheBuild", "Version %@ is ready: it waits for the build to end.", "\(release.version)")
        case .installing:
            return tr("updateNotice.installingTheUpdate", "Installing the update…")
        }
    }
}
