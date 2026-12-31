"""Checks that a start found short of room on the disk has iOS free what it
holds for later first, then warns, and that the measurements tell it
(docs/decisions/232.md), and that a start with little more than the game may
need has iOS free a margin too, and never warns (docs/decisions/272.md):

- Play checks the room before anything else, and the check makes room
  before it warns; the start right after the warning goes ahead without
  making room again, and later ones make room again without a warning;
- a start with the room the game may need is checked against the margin,
  and only one found short warns;
- making room happens off the main thread, in Cartouche's temporary
  folder, where Cartouche takes away files left behind as it opens, and
  stops as the player leaves Cartouche;
- the events game.roomShort and game.roomTight, sent only with the
  measurements of iOS 17, are in telemetry/README.md with each of their
  fields and each value of made, and in docs/privacy.md;
- the Mac's console says why it has none of it.

The rule itself, making room, is tested in Swift
(launcher/Tests/CartoucheCoreTests/CartoucheGameRoomMakingTests.swift).

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "launcher" / "Sources"
ROOM = SOURCES / "CartoucheGameRoom.swift"
START = SOURCES / "CartoucheGameStart.swift"
ACTIONS = SOURCES / "CartoucheGameActions.swift"
ROOT_VIEW = SOURCES / "CartoucheRootView.swift"
TELEMETRY = ROOT / "telemetry" / "README.md"
PRIVACY = ROOT / "docs" / "privacy.md"
UNSHARED = ROOT / "builder" / "mac" / "console" / "unshared.json"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def swift_function(source: str, signature: str) -> str:
    """The body of the Swift function whose declaration holds SIGNATURE,
    on one line or more, up to the closing brace at its own indentation."""
    at = source.find(signature)
    if at < 0:
        raise AssertionError(f"no function {signature}")
    line = source.rfind("\n", 0, at) + 1
    indent = re.match(r" *", source[line:]).group(0)
    body = source.index("{\n", at) + 2
    end = source.find("\n" + indent + "}\n", body)
    if end < 0:
        raise AssertionError(f"no end to the function {signature}")
    return source[body:end]


class StartTests(unittest.TestCase):
    def test_play_checks_the_room_first(self) -> None:
        play = swift_function(read(ACTIONS), "func play(_ app: LCAppModel")
        self.assertRegex(play, r"\n        Task \{\n            if isGame, await checkRoom\(of: app, showingSettings: showingSettings\) \{")

    def test_the_check_makes_room_before_it_warns(self) -> None:
        check = swift_function(read(START), "func checkRoom(of app: LCAppModel")
        self.assertLess(check.index("roomAnyway.remove(bundleId)"), check.index("await Self.roomLacking(ofLog: log)"))
        self.assertLess(check.index("await Self.makeRoom("), check.index("notice = CartoucheGameNotice("))
        self.assertIn("made: .skipped", check)
        self.assertIn('let warn = short && making.made != .enough && roomWarned[bundleId] == nil', check)
        warned = check[check.index("guard warn else { return false }"):]
        self.assertIn("roomWarned[bundleId] = showingSettings", warned)
        self.assertIn("roomAnyway.insert(bundleId)", warned)
        self.assertNotIn("roomAnyway.insert", check[:check.index("guard warn else")])

    def test_a_start_with_little_more_is_checked_too_and_never_warned(self) -> None:
        start = read(START)
        room = swift_function(start, "static func roomLacking(ofLog url: URL)")
        self.assertIn("free < files.neededBytes + CartoucheGameRoom.Pace().margin", room)
        self.assertRegex(room, r"guard CartoucheGameRoom\.isShort\(free, for: files\)\s+\|\| CartoucheGameRoom\.isTight\(")
        check = swift_function(start, "func checkRoom(of app: LCAppModel")
        self.assertIn("let short = CartoucheGameRoom.isShort(room.free, for: room.files)", check)
        # After a warning, a start that has the room since waits no more.
        self.assertLess(check.index("guard short || !warnedJustNow else { return false }"), check.index("await Self.makeRoom("))
        self.assertIn("let anyway = short && !warned && making.made != .enough",
                      swift_function(start, "static func noteRoom(of app: LCAppModel"))

    def test_making_room_goes_off_the_main_thread_and_stops_with_cartouche(self) -> None:
        start = read(START)
        self.assertRegex(start, r"nonisolated private static func makeRoom\(")
        make = swift_function(start, "static func makeRoom(needed: Int64")
        self.assertIn("CartoucheGameRoom.RoomFiles(in: FileManager.default.temporaryDirectory)", make)
        self.assertIn("UIApplication.shared.applicationState == .background", make)
        self.assertIn("CartoucheGameRoom.RoomFiles.removeLeftover(in: FileManager.default.temporaryDirectory)",
                      swift_function(read(ROOT_VIEW), "var body: some View"))


class MeasurementTests(unittest.TestCase):
    def test_the_event_goes_with_the_measurements_of_ios_17(self) -> None:
        note = swift_function(read(START), "static func noteRoom(of app: LCAppModel")
        self.assertLess(note.index("guard #available(iOS 17.0, *) else { return }"),
                        note.index("CartoucheTelemetry.shared.event(short ? CartoucheGameRoom.event : CartoucheGameRoom.tightEvent"))
        self.assertEqual(note.count("CartoucheTelemetry.shared.event("), 1)

    def test_the_event_is_documented_with_each_field_and_value(self) -> None:
        room = read(ROOM)
        self.assertIn('public static let event = "game.roomShort"', room)
        self.assertIn('public static let tightEvent = "game.roomTight"', room)

        def named(function: str) -> set[str]:
            return set(re.findall(r'"(\w+)": \.', function)) | set(re.findall(r'fields\["(\w+)"\]', function))

        both = named(swift_function(room, "static func fields(needed: Int64, free: Int64, available: Int64?,\n"))
        self.assertEqual(both, {"needed", "free", "made", "available", "freed", "seconds"})
        short = named(swift_function(room, "static func fields(needed: Int64, free: Int64, available: Int64?, making: Making, warned"))
        self.assertEqual(short, {"warned", "anyway"})
        made = re.search(r"public enum Made: String, Sendable \{(.*?)\n    \}", room, re.S).group(1)
        values = re.findall(r"^\s*case (\w+)$", made, re.M)
        self.assertEqual(values, ["enough", "short", "nothing", "failed", "skipped"])
        for event, words in (("game.roomShort", both | short | set(values)), ("game.roomTight", both | {"enough", "short", "failed"})):
            rows = [line for line in read(TELEMETRY).split("\n") if line.startswith(f"| `{event}` |")]
            self.assertEqual(len(rows), 1, event)
            for word in words:
                self.assertIn(f"`{word}`", rows[0], f"{event}: {word}")
        self.assertIn("each start of a game that found the iPhone short of the room its memory may take on the disk, or with little more,",
                      read(PRIVACY))

    def test_the_mac_says_why_it_has_none(self) -> None:
        why = json.loads(read(UNSHARED))["files"]["CartoucheGameStart.swift"]["why"]
        self.assertIn("decision 232", why)


if __name__ == "__main__":
    unittest.main()
