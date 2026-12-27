"""Checks that a start found short of room on the disk has iOS free what it
holds for later first, then warns, and that the measurements tell it
(docs/decisions/232.md):

- Play checks the room before anything else, and the check makes room
  before it warns; the start right after the warning goes ahead without
  making room again, and later ones make room again without a warning;
- making room happens off the main thread, in Cartouche's temporary
  folder, where Cartouche takes away files left behind as it opens, and
  stops as the player leaves Cartouche;
- the event game.roomShort, sent only with the measurements of iOS 17,
  is in telemetry/README.md with each of its fields and each of its
  values of made, and in docs/privacy.md;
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
        self.assertLess(check.index("roomAnyway.remove(bundleId)"), check.index("await Self.roomShort(ofLog: log)"))
        self.assertLess(check.index("await Self.makeRoom("), check.index("notice = CartoucheGameNotice("))
        self.assertIn("made: .skipped", check)
        self.assertIn('let warn = making.made != .enough && roomWarned[bundleId] == nil', check)
        warned = check[check.index("guard warn else { return false }"):]
        self.assertIn("roomWarned[bundleId] = showingSettings", warned)
        self.assertIn("roomAnyway.insert(bundleId)", warned)
        self.assertNotIn("roomAnyway.insert", check[:check.index("guard warn else")])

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
                        note.index("CartoucheTelemetry.shared.event(CartoucheGameRoom.event"))

    def test_the_event_is_documented_with_each_field_and_value(self) -> None:
        room = read(ROOM)
        self.assertIn('public static let event = "game.roomShort"', room)
        fields = set(re.findall(r'"(\w+)": \.', swift_function(room, "static func fields(needed: Int64")))
        fields |= set(re.findall(r'fields\["(\w+)"\]', swift_function(room, "static func fields(needed: Int64")))
        self.assertEqual(fields, {"needed", "free", "made", "warned", "anyway", "available", "freed", "seconds"})
        made = re.search(r"public enum Made: String, Sendable \{(.*?)\n    \}", room, re.S).group(1)
        values = re.findall(r"^\s*case (\w+)$", made, re.M)
        self.assertEqual(values, ["enough", "short", "nothing", "failed", "skipped"])
        rows = [line for line in read(TELEMETRY).split("\n") if line.startswith("| `game.roomShort` |")]
        self.assertEqual(len(rows), 1)
        for word in fields | set(values):
            self.assertIn(f"`{word}`", rows[0], word)
        self.assertIn("each start of a game that found the iPhone short of the room its memory may take", read(PRIVACY))

    def test_the_mac_says_why_it_has_none(self) -> None:
        why = json.loads(read(UNSHARED))["files"]["CartoucheGameStart.swift"]["why"]
        self.assertIn("decision 232", why)


if __name__ == "__main__":
    unittest.main()
