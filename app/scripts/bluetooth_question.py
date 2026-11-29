#!/usr/bin/env python3
"""Cartouche's own words in the question iOS asks before a game first uses
Bluetooth.

nxnative plays Joy-Con 2 and Pro Controller 2 over Bluetooth on the iPhone
and the iPad since its commit 479e440b (27 November 2026), in a game whose
Switch 2 controllers the player turns on (DM_SW2). Before the game first
reaches them, iOS asks the player, with the words of the app's
NSBluetoothAlwaysUsageDescription. A game runs in Cartouche's place, in
Cartouche's own process, or behind its console, in LiveContainer's
LiveProcess extension: both Info.plists held LiveContainer's words, in
English whatever the iPhone's language, "The guest app is requesting for
this permission."

    python3 app/scripts/bluetooth_question.py APP

writes Cartouche's words into APP, the app package.sh assembles: into its
Info.plist and LiveProcess's, in English, and into their localizations'
InfoPlist.strings, in French, Spanish and German, and in English in the
app's other languages. LiveProcess has no localization of LiveContainer's:
it gets the four of Cartouche's, which hold these words alone. A
localization's other words, Cartouche's name among them, stay, in the
format the file had.
"""

from __future__ import annotations

import plistlib
import sys
from pathlib import Path

KEY = "NSBluetoothAlwaysUsageDescription"

# Cartouche's words, by localization; English in any other. The setting's
# name is the one its page shows (Cartouche.xcstrings, setting.switch2).
WORDS = {
    "en": "Cartouche connects your Joy-Con 2 and Pro Controller 2 over Bluetooth, in the games where you turn on "
          "“Switch 2 controllers”.",
    "fr": "Cartouche connecte vos Joy-Con 2 et votre manette Pro 2 en Bluetooth, dans les jeux où vous activez "
          "«\u00a0Manettes Switch 2\u00a0».",
    "es": "Cartouche conecta tus Joy-Con 2 y tu Pro Controller 2 por Bluetooth en los juegos en los que activas "
          "«Mandos de Switch 2».",
    "de": "Cartouche verbindet deine Joy-Con 2 und deinen Pro Controller 2 über Bluetooth in den Spielen, in denen du "
          "„Switch 2-Controller“ einschaltest.",
}

# The extension a game runs in behind the console (app/patches/livecontainer/0008).
LIVE_PROCESS = Path("PlugIns") / "LiveProcess.appex"


def words(localization: str) -> str:
    """The question's words in LOCALIZATION, a folder's name without
    .lproj: fr, fr_CA, es_419, de and their regions read as theirs."""
    language = localization.replace("-", "_").split("_", 1)[0].lower()
    return WORDS.get(language, WORDS["en"])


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
    """Writes the words into BUNDLE's Info.plist and into the InfoPlist.strings
    of each of its localizations, and of LOCALIZATIONS, made when BUNDLE has
    none of its own. Returns the localizations written, in order."""
    info = bundle / "Info.plist"
    plist, form = _read(info)
    plist[KEY] = WORDS["en"]
    _write(info, plist, form)
    folders = sorted(bundle.glob("*.lproj"))
    if not folders and localizations:
        folders = [bundle / f"{name}.lproj" for name in localizations]
    written = []
    for folder in folders:
        folder.mkdir(exist_ok=True)
        strings = folder / "InfoPlist.strings"
        # Xcode writes them as binary property lists, which iOS reads as it
        # reads any .strings file; a new one as XML.
        table, table_form = _read(strings) if strings.is_file() else ({}, plistlib.FMT_XML)
        table[KEY] = words(folder.name[: -len(".lproj")])
        _write(strings, table, table_form)
        written.append(folder.name[: -len(".lproj")])
    return written


def main(arguments: list[str]) -> int:
    if len(arguments) != 1:
        print("usage: bluetooth_question.py APP", file=sys.stderr)
        return 2
    app = Path(arguments[0])
    if not (app / "Info.plist").is_file():
        print(f"{app} is no app: it has no Info.plist", file=sys.stderr)
        return 2
    written = set_words(app)
    print(f"the Bluetooth question in Cartouche's words, in {len(written)} localizations of the app")
    live_process = app / LIVE_PROCESS
    if (live_process / "Info.plist").is_file():
        written = set_words(live_process, list(WORDS))
        print(f"and in LiveProcess's, in {', '.join(written)}")
    else:
        print("no LiveProcess extension: the app's question alone")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
