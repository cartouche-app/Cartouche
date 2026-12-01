//
//  Handmade.swift
//  Cartouche on the Mac
//
//  The builds a player made with nxnative's own commands, in Terminal,
//  beside a game's files (cartouche_builder/handmade.py, decision 209). The
//  engine counts the newest as the game's build, whoever made it, and
//  copies it into the games folder in the background, as it puts its own
//  there, for the iPhones and this Mac's console; the files beside the
//  game's stay as the player left them. The game's sheet says where its
//  build comes from, and where the copy is at.
//

import Foundation

public struct GameHandmade: Codable, Equatable {
    /// An IPA or a Mac app nxnative's commands made beside the game's
    /// files: where, when, from which commit of nxnative, and whether it is
    /// on its way to the games folder, with why the last copy did not end
    /// there.
    public struct Made: Codable, Equatable {
        public var path: String
        public var name: String
        public var builtAt: String
        public var commit: String
        public var due: Bool
        public var last: Last?

        enum CodingKeys: String, CodingKey {
            case path, name, commit, due, last
            case builtAt = "built_at"
        }

        public init(path: String, name: String = "", builtAt: String = "", commit: String = "", due: Bool = false, last: Last? = nil) {
            self.path = path
            self.name = name.isEmpty ? (path as NSString).lastPathComponent : name
            self.builtAt = builtAt
            self.commit = commit
            self.due = due
            self.last = last
        }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            path = try c.decode(String.self, forKey: .path)
            name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? (path as NSString).lastPathComponent
            builtAt = (try? c.decodeIfPresent(String.self, forKey: .builtAt)) ?? ""
            commit = (try? c.decodeIfPresent(String.self, forKey: .commit)) ?? ""
            due = (try? c.decodeIfPresent(Bool.self, forKey: .due)) ?? false
            last = try? c.decodeIfPresent(Last.self, forKey: .last)
        }

        public var date: Date? { ISODate.parse(builtAt) }
    }

    /// Why the last copy did not end in the games folder: "no_room", with
    /// the gigabytes it needs there and those free; "open", the game played
    /// from the app it replaces; "failed", with the system's words. Each is
    /// tried again at the library's next look.
    public struct Last: Codable, Equatable {
        public var result: String
        public var needed: Int?
        public var free: Int?
        public var error: String?

        public init(result: String, needed: Int? = nil, free: Int? = nil, error: String? = nil) {
            self.result = result
            self.needed = needed
            self.free = free
            self.error = error
        }
    }

    public var ipa: Made?
    public var app: Made?
    /// What of the game is copied now: "ipa", "app" or "".
    public var now: String

    private enum CodingKeys: String, CodingKey { case ipa, app, now }

    public init(ipa: Made? = nil, app: Made? = nil, now: String = "") {
        self.ipa = ipa
        self.app = app
        self.now = now
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ipa = try? c.decodeIfPresent(Made.self, forKey: .ipa)
        app = try? c.decodeIfPresent(Made.self, forKey: .app)
        now = (try? c.decodeIfPresent(String.self, forKey: .now)) ?? ""
    }

    /// Its IPA, on its way to the games folder.
    public var ipaDue: Made? { ipa?.due == true ? ipa : nil }
    /// Its Mac app, on its way to the games folder.
    public var appDue: Made? { app?.due == true ? app : nil }
}

extension GameBuild {
    /// The file beside the game's it is, made with nxnative's commands.
    public var handmadeSource: String? {
        guard origin == "handmade", let source, !source.isEmpty else { return nil }
        return source
    }
}
