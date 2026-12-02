"""The questions macOS asks for Cartouche for Mac, in its words.

    python3 builder/mac/info_plist.py CATALOG APP

CATALOG, Resources/InfoPlist.xcstrings, is a String Catalog, as every program
of Cartouche keeps its words (docs/decisions/196.md): each key of the app's
Info.plist that macOS shows the player, in English, French, Spanish and
German. As bundle.sh makes APP, this sets each key's English in
APP/Contents/Info.plist, and writes each language's words into
APP/Contents/Resources/<language>.lproj/InfoPlist.strings, where macOS finds
them for a Mac in that language.
"""

from __future__ import annotations

import json
import plistlib
import sys
from pathlib import Path

LANGUAGES = ("en", "fr", "es", "de")
DEVELOPMENT = "en"


def tables(catalog: dict) -> dict[str, dict[str, str]]:
    """Each language's words, by key."""
    return {language: {key: entry["localizations"][language]["stringUnit"]["value"]
                       for key, entry in sorted(catalog["strings"].items())}
            for language in LANGUAGES}


def strings(words: dict[str, str]) -> str:
    """WORDS as a .strings file: one "key" = "value"; a line."""
    def quoted(text: str) -> str:
        return '"' + text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'
    return "".join(f"{quoted(key)} = {quoted(value)};\n" for key, value in words.items())


def write(catalog_path: Path, app: Path) -> list[Path]:
    """Sets the English in APP's Info.plist and writes each language's
    InfoPlist.strings: the files written."""
    words = tables(json.loads(catalog_path.read_text(encoding="utf-8")))
    info = app / "Contents" / "Info.plist"
    with info.open("rb") as file:
        plist = plistlib.load(file)
    plist.update(words[DEVELOPMENT])
    with info.open("wb") as file:
        plistlib.dump(plist, file, sort_keys=False)
    written = [info]
    for language in LANGUAGES:
        path = app / "Contents" / "Resources" / f"{language}.lproj" / "InfoPlist.strings"
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(strings(words[language]), encoding="utf-8")
        written.append(path)
    return written


def main(arguments: list[str]) -> int:
    if len(arguments) != 2:
        print(__doc__.strip().splitlines()[2].strip(), file=sys.stderr)
        return 2
    for path in write(Path(arguments[0]), Path(arguments[1])):
        print(path)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
