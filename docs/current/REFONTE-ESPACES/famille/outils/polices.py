#!/usr/bin/env python3
"""Prepare les polices et images embarquees dans les maquettes (base64).

Lit les polices reelles de l'application (assets/fonts) et n'en garde que les
glyphes utiles, pour que chaque maquette HTML reste autonome. Sortie :
outils/.cache/embarque.json (non versionne ; relancer ce script puis
generer.mjs).
"""
import base64
import io
import json
import os
import re
import subprocess
import sys
import tempfile

ICI = os.path.dirname(os.path.abspath(__file__))
RACINE = os.path.abspath(os.path.join(ICI, '..', '..', '..', '..', '..'))
POLICES = os.path.join(RACINE, 'assets', 'fonts')
os.makedirs(os.path.join(ICI, '.cache'), exist_ok=True)


def sous_ensemble(fichier, unicodes):
    with tempfile.NamedTemporaryFile(suffix='.woff', delete=False) as t:
        sortie = t.name
    cmd = ['pyftsubset', os.path.join(POLICES, fichier), f'--unicodes={unicodes}',
           '--flavor=woff', f'--output-file={sortie}', '--layout-features=*',
           '--no-hinting']
    subprocess.run(cmd, check=True)
    return base64.b64encode(open(sortie, 'rb').read()).decode()


src = open(os.path.join(RACINE, 'lib', 'core', 'icons', 'app_icons.dart')).read()
codes = set(re.findall(r'0x(e[0-9a-f]{3})', src))
codes |= {'e10e', 'e0ae', 'e3e8', 'e4a6', 'e182', 'e2f4', 'e3d6', 'e1b0', 'e4f0', 'e5d0', 'e9a8', 'e2d6'}
icones = ','.join('U+' + c for c in sorted(codes))
latin = ('U+0020-007E,U+00A0-00FF,U+0152,U+0153,U+2013,U+2014,U+2019,U+201C,U+201D,'
         'U+2026,U+203A,U+00B7,U+2192,U+2190,U+2022,U+202F')
res = {
    'phosphor': sous_ensemble('Phosphor-Regular.ttf', icones),
    'phosphorPlein': sous_ensemble('Phosphor-Fill.ttf', icones),
    'dmsans': sous_ensemble('DMSans-Variable.ttf', latin),
    'jakarta': sous_ensemble('PlusJakartaSans-Variable.ttf', latin),
}
try:
    from PIL import Image
    im = Image.open(os.path.join(RACINE, 'assets', 'brand', 'praxis', 'praxis-profil.png')).convert('RGBA')
    im.thumbnail((320, 320))
    b = io.BytesIO()
    im.save(b, 'PNG', optimize=True)
    res['praxis'] = base64.b64encode(b.getvalue()).decode()
except Exception as e:  # sans Pillow : pas de portrait
    print('portrait de Praxis non embarque :', e, file=sys.stderr)
    res['praxis'] = ''
res['logoBlanc'] = open(os.path.join(RACINE, 'assets', 'brand', 'logo', 'blanc', 'symbole-plein.svg')).read()
res['logoViolet'] = open(os.path.join(RACINE, 'assets', 'brand', 'logo', 'violet', 'symbole-plein.svg')).read()
json.dump(res, open(os.path.join(ICI, '.cache', 'embarque.json'), 'w'))
print({k: len(v) for k, v in res.items()})
