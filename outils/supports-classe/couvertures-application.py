"""Les couvertures des six livres, pour l'application.

Les images viennent de la session des couvertures (style « Le jardin », choisi par le directeur le 23/12/2026) :
branche `claude/peaceful-babbage-kw51qm`, dossier `outils/couvertures/images/`. Ici, on les ramene a la taille
d'un telephone, on nomme chaque fichier par son empreinte, et on ecrit leur catalogue.

    python3 couvertures-application.py <images> <copie de l'application>
"""
import hashlib
import io
import pathlib
import sys

from PIL import Image

NOMS = ["moushaf", "amma", "apprendre", "ablutions", "priere", "invocations"]
LARGEUR, HAUTEUR = 750, 1000

images, application = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
sortie = application / "web/livres/couvertures"
sortie.mkdir(parents=True, exist_ok=True)
for vieux in sortie.glob("*.webp"):
    vieux.unlink()

entrees = []
for nom in NOMS:
    image = Image.open(images / f"{nom}.webp").convert("RGB")
    assert image.size == (1500, 2000), (nom, image.size)
    tampon = io.BytesIO()
    image.resize((LARGEUR, HAUTEUR), Image.LANCZOS).save(tampon, "WEBP", quality=86, method=6)
    octets = tampon.getvalue()
    empreinte = hashlib.sha256(octets).hexdigest()
    fichier = f"livres/couvertures/{nom}-{empreinte[:8]}.webp"
    (application / "web" / fichier).write_bytes(octets)
    entrees.append((nom, fichier, empreinte, len(octets)))
    print(nom, len(octets))

corps = "".join(
    f"""  '{nom}': RessourceLivre(
    id: 'classe/couverture-{nom}',
    nature: NatureRessource.page,
    source: SourceWeb('{fichier}'),
    empreinte:
        '{empreinte}',
    taille: {taille},
  ),
"""
    for nom, fichier, empreinte, taille in entrees
)
(application / "lib/core/livres_classe/couvertures_classe.g.dart").write_text(
    f"""// Fichier ecrit par outils/supports-classe/couvertures-application.py (branche
// claude/supports-vivants), depuis les images de la branche
// claude/peaceful-babbage-kw51qm. Ne pas le modifier a la main.
//
// Fichiers : web/livres/couvertures/*.webp. Empreintes et tailles relues sur les
// fichiers par test/core/livres_classe/catalogue_classe_test.dart.

import '../livres/ressource_livre.dart';

/// Les couvertures des six livres (« Le jardin », choix du directeur,
/// 23/12/2026) : la meme image dans toutes les langues et dans les deux themes.
/// Le nom du livre s'ecrit dans leur bande vide.
const Map<String, RessourceLivre> couverturesLivres = <String, RessourceLivre>{{
{corps}}};
""",
    encoding="utf-8",
)
