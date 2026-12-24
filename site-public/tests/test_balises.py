"""Le lecteur de balises des contrôles (balises.py) lit une page comme un navigateur : casse, espaces, ordre des attributs."""
import json
import re
import unittest
from pathlib import Path

import balises

PAGE = ('<!doctype html>\n<html><head>\n<STYLE media="all">.a { color: red; }</style  >\n'
        '<SCRIPT id="d" type="application/json">{"a": "<b>"}</SCRIPT\n>\n<script src=\'x.js\' defer></script >\n'
        '</head><body><!-- caché --><p title="a > b">Un &amp; deux</p><sCrIpT>if (a < b) c("</p>")</ScRiPt>fin</body></html>')


class LecteurDeBalises(unittest.TestCase):
    def test_la_casse_les_espaces_et_l_ordre_des_attributs_ne_cachent_rien(self) -> None:
        self.assertEqual(balises.contenus(PAGE, "script"), ['{"a": "<b>"}', "", 'if (a < b) c("</p>")'])
        self.assertEqual(json.loads(balises.contenus(PAGE, "script", type="application/json", id="d")[0]), {"a": "<b>"})
        self.assertEqual([a for a, _ in balises.elements(PAGE, "script")],
                         [{"id": "d", "type": "application/json"}, {"src": "x.js", "defer": None}, {}])
        self.assertEqual(balises.contenus(PAGE, "style", media="print"), [])

    def test_retirer_un_element_laisse_le_reste_de_la_page_intact(self) -> None:
        self.assertEqual(balises.sans(PAGE, "script", "style"),
                         '<!doctype html>\n<html><head>\n \n \n \n</head><body><!-- caché --><p title="a > b">Un &amp; deux</p> fin</body></html>')
        self.assertEqual(balises.contenus(balises.sans(PAGE, "script", id="d"), "script"), ["", 'if (a < b) c("</p>")'])

    def test_le_texte_lu_ne_garde_ni_script_ni_style_ni_commentaire(self) -> None:
        self.assertEqual(balises.texte(PAGE).split(), ["Un", "&", "deux", "fin"])

    def test_aucun_controle_ne_lit_un_script_ou_un_style_avec_une_expression(self) -> None:
        # Une expression sensible à la casse passait à côté de <SCRIPT> (contrôle de sécurité, 24/12/2026).
        site = Path(__file__).resolve().parents[1]
        for fichier in sorted([*site.glob("*.py"), *site.glob("tests/test_*.py")]):
            for n, ligne in enumerate(fichier.read_text(encoding="utf-8").split("\n"), 1):
                if re.search(r"\bre\.\w+\(.*</(?:script|style)>|\bre\.\w+\(.*</\\+1>", ligne) and fichier.name != "test_balises.py":
                    self.fail(f"{fichier.name}:{n} : lire la balise avec balises.py")


if __name__ == "__main__":
    unittest.main()
