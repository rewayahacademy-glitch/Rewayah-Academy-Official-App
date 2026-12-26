"""Les cadres, prets pour l'application : `python verser.py <dossier des png> <dossier web/livres/cadres>`.
Une image webp par type ; son nom porte son empreinte. Les noms affiches se recopient dans `cadreDocument`
(lib/core/tc_bibliotheque/couvertures_livres.dart)."""
import hashlib
import io
import os
import sys

from PIL import Image

source, sortie = sys.argv[1:3]
os.makedirs(sortie, exist_ok=True)
for vieux in os.listdir(sortie):
    os.remove(os.path.join(sortie, vieux))
for sorte in ('document', 'image', 'audio', 'video', 'lien'):
    tampon = io.BytesIO()
    Image.open(os.path.join(source, sorte + '.png')).convert('RGB').save(tampon, 'WEBP', quality=82, method=6)
    octets = tampon.getvalue()
    nom = '%s-%s.webp' % (sorte, hashlib.md5(octets).hexdigest()[:8])
    with open(os.path.join(sortie, nom), 'wb') as f:
        f.write(octets)
    print(nom, len(octets))
