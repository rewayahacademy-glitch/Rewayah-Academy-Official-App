# H8 : revue finale du site public (léger, fluide, vrai)

Directeur, 17/12/2026 : « Le site public aussi, il a besoin d'une revue finale pour l'alléger, le fluidifier. »

Le site est généré par `site-public/build_site.py` (Python), construit dans `build/web` par la CI à côté de
l'application, servi sur `rewayahacademy.com` (`DECISION-DOMAINE-2026-10-23.md`). Lire `site-public/DESIGN.md`,
`site-public/PRODUCT.md`, `SITE-REFONTE-2026-11-03.md`, `SITE-LANGUES-2026-11-05.md`, la compétence `marque-rewayah`.

## 1. Mesurer d'abord (`H8-MESURES.md`)

Construire le site en local (`python3 site-public/build_site.py`, voir le pas « Teste et construit le site public » de
`.github/workflows/flutter-deploy.yml` sans le recopier), servir `build/web` en local, et mesurer chaque page de chaque
langue avec Lighthouse (Chromium est installé : `npx lighthouse` avec `--chrome-flags="--headless --no-sandbox"`, ou
Playwright) en profil téléphone : octets transférés, LCP, CLS, TBT, nombre de requêtes, polices chargées, images non
dimensionnées. Comparer aussi avec le site en ligne (lecture seule).

## 2. Corriger

- Objectif SIT-1 : accueil sous 500 Ko transférés, LCP sous 2,5 s en 4G simulée, CLS sous 0,1, aucun JavaScript
  bloquant ; les autres pages au même niveau.
- Images : format moderne, tailles `srcset` justes, `width`/`height` posés, chargement différé hors du premier écran.
- Polices : sous-ensembles, `font-display: swap`, une seule graisse par usage, préchargement de la seule police du premier
  écran.
- **Vérité des textes** (E6) : aucune promesse que l'application ne tient pas. Arbitrages déjà pris : prix en dollars
  américains, aucune taxe ajoutée aujourd'hui (la phrase des taxes et des autres devises disparaît) ; aucun délai chiffré
  promis aux candidats ; prix et règles lus à la construction par `tarifs_publics()`, jamais recopiés à la main.
- Rien ne change d'aspect sans raison mesurée : c'est une revue d'allègement, pas une refonte.

## 3. Zone et preuves

`site-public/` seulement. Tests Python existants (`site-public/tests/`) verts, mesures avant / après par page, captures
390 et 1440 de l'accueil avant / après.
