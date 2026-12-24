"""Les images de la page de maquettes, en webp légers. python3 images.py <ecrans> <jeux> <classe> <aperçus des couvertures> <sortie>"""
import sys,os
from PIL import Image
E,J,C,A,S=sys.argv[1:6];os.makedirs(S,exist_ok=True)
def f(src,nom,l,q=82):
    i=Image.open(src).convert('RGB')
    if i.width>l:i=i.resize((l,round(i.height*l/i.width)),Image.LANCZOS)
    i.save(f'{S}/{nom}.webp',quality=q,method=6);print(nom,i.size,os.path.getsize(f'{S}/{nom}.webp')//1024,'Ko')
for a,b in [('eleve-tel','cat-eleve-tel'),('eleve-tel-entier','cat-eleve-tel-entier'),('famille-tel','cat-famille-tel'),('prof-tel','cat-prof-tel'),('parent-tel','parent-tel'),('lire-lettres','lire-lettres'),('lire-ablutions','lire-ablutions'),('lire-priere','lire-priere'),('lire-invocations','lire-invocations'),('lire-amma','lire-amma'),('lire-invocations-1','lire-invocations-1')]:f(f'{E}/{a}.png',b,824)
for a,b in [('eleve-ordi','cat-eleve-ordi'),('famille-ordi','cat-famille-ordi'),('prof-ordi','cat-prof-ordi'),('salle-prof','salle-prof')]:f(f'{E}/{a}.png',b,2160,80)
f(f'{E}/couvertures.png','couvertures',1720,84)
for l in ('fr','en','es','pt','ar'):f(f'{A}/{l}/jardin-ablutions.png',f'langue-{l}',600,86)
for a,b in [('L2/v-001','jeu-1'),('L2/v-007','jeu-2'),('L2/v-023','jeu-3'),('L2/v-061','jeu-4'),('D2/v-045','jeu-5'),('L2/v-096','jeu-6'),('L2/v-106','gagne-1'),('D2/v-085','gagne-2')]:f(f'{J}/{a}.png',b,780)
f(f'{C}/lettres-enfants-ordi.webp','salle-eleve-ordi',2160,82);f(f'{C}/lettres-enfants-tel.webp','salle-eleve-tel',780)
