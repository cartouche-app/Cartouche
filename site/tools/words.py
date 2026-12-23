"""The site's pages with their words, from the site's String Catalog.

    python3 site/tools/words.py site build/site

Every text the site gives in French, English, Spanish and German is in
site/Site.xcstrings, a String Catalog as every program of Cartouche keeps its
words (docs/decisions/196.md): each text under its key, in the four languages,
as HTML, its links and line breaks included, with its values to fill in as
{name}. The pages name each text by its key; this writes them, from the
folder given first into the second, with each language's text in its place,
side by side, as the visitor's browser shows one of them and the publication
writes each language's page from them (tools/languages.py):

- an element with data-text="key" is written once per language, French,
  English, Spanish then German, with lang="…" in place of data-text and that
  language's text inside: side by side, or each on a line of its own when it
  says data-lines; its data-docs="path" is the link to that page of the
  documentation for players in that language;
- data-label="key" is the label in each language (data-label-fr…) and
  aria-label, the English one;
- data-texts="key", on the title and a description, is the text in each
  language (data-fr…), and the English one its content;
- the page's script finds the texts it draws, the keys under "screens.", in
  <script type="application/json" id="words">, each as its four languages.

First, <style data-file="site.css"></style> and <script
data-file="site.js"></script> are written with that file of the page's
folder inside them: the showcase page's styles and its script, kept in
files of their own, are inline in each page the publication writes, as the
pages' Content Security Policy wants them.

A key the catalog does not have, a page that names none, or a file a page
names that its folder lacks, stops it: nothing is written.
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

SITE = Path(__file__).resolve().parents[1]
CATALOG = SITE / "Site.xcstrings"
# The order the pages give the languages in.
LANGUAGES = ("fr", "en", "es", "de")
PAGES = ("index.html", "download/index.html", "404.html")
DOCS = "https://docs.cartouche.cloud/"
SCREENS = "screens."


class Problem(Exception):
    """A page names a text the catalog does not have, or names it wrongly."""


def read_catalog(path: Path = CATALOG) -> dict[str, dict[str, str]]:
    """Each text of the catalog at PATH, by key, then by language."""
    catalog = json.loads(path.read_text(encoding="utf-8"))
    return {key: {language: unit["stringUnit"]["value"] for language, unit in entry["localizations"].items()}
            for key, entry in catalog["strings"].items()}


def docs(path: str, language: str) -> str:
    """The address of PATH in the documentation for players, in LANGUAGE."""
    return DOCS + ("" if language == "en" else language + "/") + path


ELEMENT = re.compile(r'<(\w+)\b([^>]*?)\sdata-text="([^"]+)"( data-lines)?([^>]*)></\1>')
LABEL = re.compile(r'\sdata-label="([^"]+)"')
TEXTS = re.compile(r'<(title|meta)\b([^>]*?)\sdata-texts="([^"]+)"([^>]*)>(?:</title>)?')
WORDS = re.compile(r'(<script type="application/json" id="words">)(</script>)')
FILE = re.compile(r'<(style|script) data-file="([\w-]+\.(?:css|js))"></\1>')


def inline(text: str, folder: Path) -> str:
    """TEXT, a page of FOLDER, with each <style data-file="name.css"> and
    <script data-file="name.js"> holding that file of FOLDER, as it is."""

    def file(match: re.Match[str]) -> str:
        tag, name = match.groups()
        path = folder / name
        if not path.is_file():
            raise Problem(f"the page's {name} is not in {folder}")
        content = path.read_text(encoding="utf-8")
        if f"</{tag}" in content.lower():
            raise Problem(f"{name} closes its <{tag}> itself")
        return f"<{tag}>\n{content}</{tag}>"

    return FILE.sub(file, text)


def fill(text: str, words: dict[str, dict[str, str]]) -> str:
    """TEXT, a page naming its texts by key, with WORDS in their places."""

    def of(key: str) -> dict[str, str]:
        if key not in words:
            raise Problem(f"the catalog has no {key}")
        return words[key]

    def attribute(value: str, key: str) -> str:
        if '"' in value:
            raise Problem(f"{key} has a quote, which an attribute cannot hold")
        return value

    def element(match: re.Match[str]) -> str:
        tag, before, key, lines, after = match.groups()
        texts = of(key)
        line = text.rfind("\n", 0, match.start()) + 1
        indent = text[line:match.start()]
        if lines and indent.strip():
            raise Problem(f"{key}: data-lines, on an element that is not alone on its line")
        between = "\n" + indent if lines else ""
        copies = []
        for language in LANGUAGES:
            attributes = before + f' lang="{language}"' + after
            attributes = re.sub(r'\sdata-docs="([^"]*)"', lambda m: f' href="{docs(m.group(1), language)}"', attributes)
            copies.append(f"<{tag}{attributes}>{texts[language]}</{tag}>")
        return between.join(copies)

    def label(match: re.Match[str]) -> str:
        key = match.group(1)
        texts = of(key)
        said = "".join(f' data-label-{language}="{attribute(texts[language], key)}"' for language in LANGUAGES)
        return said + f' aria-label="{texts["en"]}"'

    def texts_of(match: re.Match[str]) -> str:
        tag, before, key, after = match.groups()
        texts = of(key)
        said = "".join(f' data-{language}="{attribute(texts[language], key)}"' for language in LANGUAGES)
        if tag == "title":
            return f"<title{before}{said}{after}>{texts['en']}</title>"
        return f'<meta{before} content="{texts["en"]}"{said}{after}>'

    def screens(match: re.Match[str]) -> str:
        drawn = {key: [texts[language] for language in LANGUAGES] for key, texts in sorted(words.items())
                 if key.startswith(SCREENS)}
        written = json.dumps(drawn, ensure_ascii=False, indent=0).replace("</", "<\\/")
        return match.group(1) + "\n" + written + "\n" + match.group(2)

    if not (ELEMENT.search(text) or LABEL.search(text) or TEXTS.search(text)):
        raise Problem("the page names no text")
    text = ELEMENT.sub(element, text)
    text = LABEL.sub(label, text)
    text = TEXTS.sub(texts_of, text)
    text = WORDS.sub(screens, text)
    left = re.search(r'\sdata-(?:text|texts|label|docs)="|\sdata-lines\b', text)
    if left:
        raise Problem(f"a text is named where it cannot be: {text[left.start():left.start() + 80]!r}")
    return text


def write(source: Path, destination: Path, catalog: Path = CATALOG) -> list[Path]:
    """Each page of SOURCE, with its words, in DESTINATION: the pages
    written."""
    words = read_catalog(catalog)
    pages = {page: fill(inline((source / page).read_text(encoding="utf-8"), (source / page).parent), words) for page in PAGES}
    written = []
    for page, text in pages.items():
        path = destination / page
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        written.append(path)
    return written


def main(argv: list[str]) -> int:
    if len(argv) != 3:
        print(__doc__.strip().splitlines()[2].strip(), file=sys.stderr)
        return 2
    try:
        for path in write(Path(argv[1]), Path(argv[2])):
            print(f"{path}: {path.stat().st_size:,} bytes")
    except Problem as problem:
        print(f"words.py: {problem}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
