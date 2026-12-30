"""In French, every program of Cartouche calls it « il ».

A cartouche is « elle » and the app is « il »: the two slip into each other's
texts, and the Installer said « La dernière Cartouche », « Cartouche est
installée », where the iPhone, the Mac, the site and the documentation say
« il ». German says « das » and Spanish « el » in each of them.

This reads the French of every catalog of the repository (test_catalogs.py)
for what says « elle » of Cartouche for sure. A pronoun alone does not: « elle »
may be its version, its update or its IPA.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import json
import re
import unittest

from test_catalogs import CATALOGS, ROOT

# Cartouche's article, its participles, « toute seule » in the same sentence,
# or at the end of a switch that says what it does, and « la » at the start of
# a step that says what is done to it.
ELLE = re.compile(
    r"\b(?:une|la|cette|dernière|nouvelle) Cartouche\b"
    r"|\bCartouche (?:(?:est|sera|a été|s’est) )?"
    r"(?:ré)?(?:installée|signée|renouvelée|ouverte|rouverte|fermée|lancée|expirée|supprimée|mise à jour)\b"
    r"|\bCartouche\b[^.,;!?]*\btoute seule\b"
    r"|^\w+er\b[^.:]*\btoute seule$"
    r"|^La (?:signer|installer|réinstaller|renouveler|mettre à jour)\b",
    re.IGNORECASE,
)


class FrenchCartoucheTest(unittest.TestCase):
    def test_every_program_says_il(self):
        for path in CATALOGS:
            for key, entry in json.loads((ROOT / path).read_text(encoding="utf-8"))["strings"].items():
                with self.subTest(catalog=path, key=key):
                    self.assertNotRegex(entry["localizations"]["fr"]["stringUnit"]["value"], ELLE)

    def test_what_says_elle_of_it(self):
        for text in ("La dernière Cartouche, avec son certificat.", "Cartouche est installée",
                     "Ouvrez Cartouche sur l’iPhone : elle prend votre certificat toute seule.",
                     "Installer les mises à jour toute seule", "La signer et l’installer, avec la mémoire augmentée"):
            self.assertRegex(text, ELLE)
        for text in ("La dernière version de Cartouche, avec son certificat.", "Cartouche installe sa mise à jour.",
                     "Une mise à jour de Cartouche est prête.",
                     "L’Installeur le dépose en installant Cartouche, et cette étape se coche toute seule."):
            self.assertNotRegex(text, ELLE)


if __name__ == "__main__":
    unittest.main()
