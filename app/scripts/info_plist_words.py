#!/usr/bin/env python3
"""The words of the questions iOS asks for Cartouche, from their catalog.

app/InfoPlist.xcstrings is a String Catalog, as every program of Cartouche
keeps its words (docs/decisions/196.md): each key of the app's Info.plist
that iOS shows the player, in place of LiveContainer's, which speak of a
guest app, in English, French, Spanish and German. package.sh writes the
local network's into the app's Info.plist, in English, and into each
localization's InfoPlist.strings; game_questions.py does for those a game
asks, Bluetooth and Photos, in the app and in LiveProcess.

    python3 app/scripts/info_plist_words.py KEY LANGUAGE

prints KEY's words in LANGUAGE, "en", "fr", "es" or "de", and in English
for any other language. It stops when the catalog has no such key.
"""

from __future__ import annotations

import json
import sys
from functools import lru_cache
from pathlib import Path

CATALOG = Path(__file__).resolve().parents[1] / "InfoPlist.xcstrings"
ENGLISH = "en"


@lru_cache(maxsize=None)
def tables(catalog: Path = CATALOG) -> dict[str, dict[str, str]]:
    """Each key's words, by language."""
    strings = json.loads(catalog.read_text(encoding="utf-8"))["strings"]
    return {key: {language: unit["stringUnit"]["value"] for language, unit in entry["localizations"].items()}
            for key, entry in strings.items()}


def words(key: str, language: str) -> str:
    """KEY's words in LANGUAGE, or in English for a language the catalog
    has none in."""
    found = tables().get(key)
    if found is None:
        raise KeyError(f"{CATALOG.name} has no {key}")
    return found.get(language, found[ENGLISH])


def main(arguments: list[str]) -> int:
    if len(arguments) != 2:
        print("usage: info_plist_words.py KEY LANGUAGE", file=sys.stderr)
        return 2
    try:
        print(words(arguments[0], arguments[1]))
    except KeyError as error:
        print(f"info_plist_words: {error.args[0]}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
