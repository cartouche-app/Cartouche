#!/usr/bin/env python3
"""Cartouche's own words in the questions iOS asks before a game first uses
Bluetooth or the microphone, and before a picture first goes to Photos.

nxnative plays Joy-Con 2 and Pro Controller 2 over Bluetooth on the iPhone
and the iPad since its commit 479e440b (27 November 2026), in a game whose
Switch 2 controllers the player turns on (DM_SW2). A game that listens to
the microphone may hear the player's there since its commit 384f7c91
(27 December 2026), once they turn it on (DM_MIC). Since its commit
dc9d8284, it adds the screenshot the player takes in a game, with Take
Screenshot in the gear menu or a controller's Capture button, to Photos,
and keeps it in the game's album folder only when Photos is denied; and
Cartouche adds the pictures of a game's album to Photos when the player
asks it to (decision 186). Before the first time, iOS asks the player, with
the words of NSBluetoothAlwaysUsageDescription,
NSMicrophoneUsageDescription or NSPhotoLibraryAddUsageDescription of the
app the game runs in: Cartouche, in Cartouche's place, or LiveContainer's
LiveProcess extension, behind the console. Both Info.plists held LiveContainer's words, in English whatever
the iPhone's language, "The guest app is requesting for this permission.":
LiveProcess's still did for Photos in Cartouche 0.20.0, which wrote
Cartouche's in the app alone, and both did for the microphone up to 0.26.0.

    python3 app/scripts/game_questions.py APP

writes Cartouche's words into APP, the app package.sh assembles: into its
Info.plist and LiveProcess's, in English, and into their localizations'
InfoPlist.strings, in French, Spanish and German, and in English in the
app's other languages. LiveProcess has no localization of LiveContainer's:
it gets the four of Cartouche's, which hold these words alone. A
localization's other words, Cartouche's name among them, stay, in the
format the file had. The words are those of app/InfoPlist.xcstrings, the
catalog of every question iOS asks for Cartouche.
"""

from __future__ import annotations

import plistlib
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import info_plist_words  # noqa: E402

BLUETOOTH = "NSBluetoothAlwaysUsageDescription"
MICROPHONE = "NSMicrophoneUsageDescription"
# Adding to Photos alone: Cartouche never asks to read the library, and
# nxnative's documentation asks a host for this question alone.
PHOTOS = "NSPhotoLibraryAddUsageDescription"
QUESTIONS = (BLUETOOTH, MICROPHONE, PHOTOS)
LANGUAGES = ("en", "fr", "es", "de")

# Cartouche's words, by question and language, English first: those of
# app/InfoPlist.xcstrings, which holds every question iOS asks for Cartouche
# (info_plist_words.py).
WORDS = {key: {language: info_plist_words.words(key, language) for language in LANGUAGES}
         for key in QUESTIONS}

# The extension a game runs in behind the console (app/patches/livecontainer/0008).
LIVE_PROCESS = Path("PlugIns") / "LiveProcess.appex"


def words(key: str, localization: str) -> str:
    """The words of the question KEY in LOCALIZATION, a folder's name
    without .lproj: fr, fr_CA, es_419, de and their regions read as theirs,
    any other language as English."""
    language = localization.replace("-", "_").split("_", 1)[0].lower()
    return WORDS[key].get(language, WORDS[key]["en"])


def _read(path: Path) -> tuple[dict, plistlib.PlistFormat]:
    data = path.read_bytes()
    form = plistlib.FMT_BINARY if data.startswith(b"bplist") else plistlib.FMT_XML
    value = plistlib.loads(data)
    if not isinstance(value, dict):
        raise SystemExit(f"{path} holds no dictionary")
    return value, form


def _write(path: Path, value: dict, form: plistlib.PlistFormat) -> None:
    path.write_bytes(plistlib.dumps(value, fmt=form))


def set_words(bundle: Path, localizations: list[str] | None = None) -> list[str]:
    """Writes the words of each question into BUNDLE's Info.plist and into
    the InfoPlist.strings of each of its localizations, and of
    LOCALIZATIONS, made when BUNDLE has none of its own. Returns the
    localizations written, in order."""
    info = bundle / "Info.plist"
    plist, form = _read(info)
    for key in QUESTIONS:
        plist[key] = WORDS[key]["en"]
    _write(info, plist, form)
    folders = sorted(bundle.glob("*.lproj"))
    if not folders and localizations:
        folders = [bundle / f"{name}.lproj" for name in localizations]
    written = []
    for folder in folders:
        folder.mkdir(exist_ok=True)
        name = folder.name[: -len(".lproj")]
        strings = folder / "InfoPlist.strings"
        # Xcode writes them as binary property lists, which iOS reads as it
        # reads any .strings file; a new one as XML.
        table, table_form = _read(strings) if strings.is_file() else ({}, plistlib.FMT_XML)
        for key in QUESTIONS:
            table[key] = words(key, name)
        _write(strings, table, table_form)
        written.append(name)
    return written


def main(arguments: list[str]) -> int:
    if len(arguments) != 1:
        print("usage: game_questions.py APP", file=sys.stderr)
        return 2
    app = Path(arguments[0])
    if not (app / "Info.plist").is_file():
        print(f"{app} is no app: it has no Info.plist", file=sys.stderr)
        return 2
    written = set_words(app)
    print(f"the Bluetooth, microphone and Photos questions in Cartouche's words, in {len(written)} localizations of the app")
    live_process = app / LIVE_PROCESS
    if (live_process / "Info.plist").is_file():
        written = set_words(live_process, list(LANGUAGES))
        print(f"and in LiveProcess's, in {', '.join(written)}")
    else:
        print("no LiveProcess extension: the app's questions alone")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
