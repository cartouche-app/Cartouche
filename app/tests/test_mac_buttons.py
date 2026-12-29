"""Checks that who does not see the screen, or uses no mouse, can use the
apps' buttons, in Cartouche on the iPhone and in Cartouche for Mac:

- a button, a menu or a link that shows a picture alone has words for
  VoiceOver: an accessibilityLabel, or a help, which the Mac also shows under
  the pointer. Without them VoiceOver has the picture's own name, if Apple
  gave it one: a bin was "Delete", without a word of what it deletes;
- in Cartouche for Mac, what a click opens is a button, which VoiceOver and
  the keyboard press too: the library's games opened their sheet on a tap
  gesture, which only a click makes. On an iPhone, VoiceOver taps for the
  player.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import re
import unittest
from pathlib import Path

from test_mac_words import literal_end

ROOT = Path(__file__).resolve().parents[2]
SWIFT = [ROOT / "launcher" / "Sources", *(ROOT / "builder" / "mac" / "Sources" / part
                                          for part in ("CartoucheBuilder", "CartoucheConsole/Mac"))]
PRESSED = re.compile(r"(?<![\w.])(?:Button|Menu|Link|NavigationLink|SettingsLink|ShareLink) *(?=[({])")
WORDS = re.compile(r"\b(?:Text|Label)\(|\.(?:help|accessibilityLabel|accessibilityHidden)\(")
CLOSES = {"(": ")", "{": "}", "[": "]"}


def bare(text: str) -> str:
    """TEXT with spaces for its comments and for what its strings hold,
    each character where it was."""
    out, i = [], 0
    while i < len(text):
        if text.startswith("//", i):
            end = text.find("\n", i) if "\n" in text[i:] else len(text)
        elif text.startswith("/*", i):
            end = text.index("*/", i) + 2
        elif text.startswith('"""', i):
            end = text.index('"""', i + 3) + 3
        elif text.startswith('#"', i):
            end = text.index('"#', i + 2) + 2
        elif text[i] == '"':
            end = literal_end(text, i)
        else:
            out.append(text[i])
            i += 1
            continue
        out.append(re.sub(r"[^\n]", " ", text[i:end]))
        i = end
    return "".join(out)


def closed(text: str, start: int) -> int:
    """Past the bracket that closes the one at START."""
    open_, i = [], start
    while i < len(text):
        if text[i] in CLOSES:
            open_.append(CLOSES[text[i]])
        elif open_ and text[i] == open_[-1]:
            open_.pop()
            if not open_:
                return i + 1
        i += 1
    raise ValueError(f"a bracket that never closes: {text[start:start + 60]!r}")


def pressed(text: str) -> list[tuple[int, str]]:
    """The buttons, menus and links of a Swift file as bare gave it: the line
    of each, and its source, with its label and its modifiers."""
    found = []
    for match in PRESSED.finditer(text):
        end = closed(text, match.end())
        while more := re.compile(r"\s*(?:label: *)?(?=\{)|\s*\.\w+ *(?=[({])|\s*\.\w+").match(text, end):
            end = more.end()
            if end < len(text) and text[end] in CLOSES:
                end = closed(text, end)
        found.append((text.count("\n", 0, match.start()) + 1, text[match.start():end]))
    return found


class ButtonsForAll(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.files = {path.relative_to(ROOT): bare(path.read_text(encoding="utf-8"))
                     for folder in SWIFT for path in sorted(folder.glob("*.swift"))}

    def test_a_picture_alone_has_words_for_voiceover(self):
        buttons = [(path, line, source) for path, text in self.files.items() for line, source in pressed(text)]
        pictures = [button for button in buttons if "Image(" in button[2]]
        self.assertGreater(len(buttons), 300)
        self.assertGreater(len(pictures), 30)
        self.assertEqual([f"{path}:{line}" for path, line, source in pictures if not WORDS.search(source)], [],
                         "a button that shows a picture alone: give it an accessibilityLabel")

    def test_what_a_click_opens_on_the_mac_is_a_button(self):
        self.assertEqual([f"{path}:{text.count(chr(10), 0, match.start()) + 1}" for path, text in self.files.items()
                          if path.parts[0] == "builder" for match in re.finditer(r"\.onTapGesture\b", text)], [],
                         "a click that VoiceOver and the keyboard cannot make: a Button in the plain style draws the same")


if __name__ == "__main__":
    unittest.main()
