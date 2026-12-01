"""The list of decisions in README.md, and the decisions' files it is made from.

    python3 -m unittest discover -s docs/decisions -v

Each file has its number, its title, its date and its reasons, as README.md
says; each row of the list says what its file says, by number. A decision
merged since the last version is a file already, which the pull request of
the next version lists (index.py --write), whatever its number: threads take
their numbers before they merge, and merge in any order.
"""

from __future__ import annotations

import re
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import index  # noqa: E402

ROW = re.compile(r"\| \[(\d+)\]\((\d{3})\.md\) \| ")


class TheDecisions(unittest.TestCase):
    def test_each_file_has_its_number_title_date_and_reasons(self) -> None:
        found = index.decisions()
        self.assertGreater(len(found), 90)
        self.assertEqual(len({number for number, _, _ in found}), len(found))

    def test_each_row_of_the_list_says_what_its_file_says(self) -> None:
        readme = index.README.read_text(encoding="utf-8")
        index.check(readme, index.decisions())
        self.assertEqual(tuple(index.listed(readme)[:2]), index.HEADER)

    def test_a_decision_merged_after_a_higher_number_waits_for_the_next_list(self) -> None:
        found = [(198, "2026-12-01", "One"), (199, "2026-12-02", "Two"), (200, "2026-12-01", "Three")]
        readme = index.README.read_text(encoding="utf-8")
        # 200 merged and was listed; 199, whose thread took its number first, merges after.
        index.check(index.write(readme, [found[0], found[2]]), found)
        rows = index.listed(index.write(readme, found))[2:]
        self.assertEqual([ROW.match(line).group(1) for line in rows], ["198", "199", "200"])

    def test_a_row_that_is_not_what_its_file_says_is_named(self) -> None:
        found = [(198, "2026-12-01", "One"), (199, "2026-12-02", "Two")]
        readme = index.write(index.README.read_text(encoding="utf-8"), found)
        for wrong, problem in (
            (readme.replace("| One |", "| Another |"), "row of decision 198"),
            (readme.replace("2026-12-02", "2026-12-03"), "row of decision 199"),
            (readme.replace("| [198](198.md) | 2026-12-01 | One |\n", ""), None),
            (index.write(readme, [*found, (201, "2026-12-03", "Gone")]), "201 is in the list, and has no file"),
            (index.write(readme, [found[1], found[0]]), "by number, each once"),
            (readme.replace("| [199](199.md)", "| [199](198.md)"), "not a row"),
        ):
            with self.subTest(problem=problem):
                if problem is None:
                    index.check(wrong, found)
                else:
                    with self.assertRaisesRegex(index.Problem, problem):
                        index.check(wrong, found)

    def test_a_file_out_of_shape_is_named(self) -> None:
        good = "# 200. A decision\n\n2026-12-01\n\nWhat was decided.\n\n**Why.** Its reasons.\n"
        for text, problem in (
            (good.replace("# 200.", "# 201."), "first line"),
            (good.replace("# 200. A decision", "200. A decision"), "first line"),
            (good.replace("2026-12-01", "1 December"), "third line"),
            (good.replace("\n\n2026-12-01", "\n2026-12-01\n"), "third line"),
            (good.replace("**Why.**", "Why:"), "says why"),
        ):
            with self.subTest(text=text), tempfile.TemporaryDirectory() as folder:
                (Path(folder) / "200.md").write_text(text, encoding="utf-8")
                with self.assertRaisesRegex(index.Problem, problem):
                    index.decisions(Path(folder))
        with tempfile.TemporaryDirectory() as folder:
            (Path(folder) / "200.md").write_text(good.replace("A decision", "A | B"), encoding="utf-8")
            (Path(folder) / "notes.md").write_text("not a decision", encoding="utf-8")
            self.assertEqual(index.decisions(Path(folder)), [(200, "2026-12-01", "A | B")])
            self.assertEqual(index.row(200, "2026-12-01", "A | B"), "| [200](200.md) | 2026-12-01 | A \\| B |")

    def test_writing_the_list_keeps_the_rest_of_the_readme(self) -> None:
        readme = index.README.read_text(encoding="utf-8")
        self.assertEqual(index.write(readme, index.decisions()).split(index.BEGIN)[0], readme.split(index.BEGIN)[0])
        newer = index.write(readme, [*index.decisions(), (999, "2026-12-31", "The newest")])
        self.assertIn("| [999](999.md) | 2026-12-31 | The newest |\n" + index.END, newer)
        with self.assertRaisesRegex(index.Problem, "between its two marks"):
            index.write(readme.replace(index.END, ""), index.decisions())


if __name__ == "__main__":
    unittest.main()
