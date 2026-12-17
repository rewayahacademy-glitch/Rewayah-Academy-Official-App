# H8 : mesures du site public (17/12/2026)

Méthode : build local (`python3 site-public/build_site.py`), servi en local avec compression brotli (comme Vercel : vérifié en
ligne, `content-encoding: br` sur `site.css`, `motion.js` et le `.ttf` des citations), Chromium (Playwright), profil téléphone
(412×823, DPR 1,75), réseau 4G lente simulée (1,6 Mb/s, 150 ms), processeur ralenti ×4, cache désactivé. LCP, CLS et TBT lus
par PerformanceObserver (TBT = longues tâches − 50 ms). Octets = octets transférés (encodés), 2,5 s après le « load ».
**Limite : la machine est partagée avec d'autres sessions (charge 8 à 10) ; les mesures isolées varient de ±0,5 s sur le LCP.**
Les comparaisons fiables sont celles où avant et après sont alternés (3 passes, médiane).

## 1. Comparaison alternée avant → après (médiane de 3)

| Page | Ko | LCP ms | TBT ms |
| :- | :- | :- | :- |
| fr/index | 321 → 293 (bruit : image différée) | 1572 → 1564 | 832 → 263 |
| en/index | 321 → 322 | 1504 → 1560 | 944 → 318 |
| es/index | 322 → 322 | 1600 → 1684 | 717 → 247 |
| pt/index | 322 → 323 | 1684 → 1588 | 677 → 235 |
| ar/index | 368 → 340 | 1968 → 1836 | 775 → 260 |
| fr/tarifs | 187 → 188 | 1544 → 1568 | 584 → 187 |
| fr/academie | 230 → 230 | 2320 → 1492 | 816 → 222 |
| fr/articles/…seul-sans-enseignant | 445 → 446 | 1660 → 1444 | 148 → 97 |
| pt/articles/…seul-sans-enseignant | 424 → 424 | 1624 → 1564 | 100 → 71 |
| ar/articles/enfant-fatigue | 431 → 432 | 1700 → 1892 | 151 → 139 |

Plus un passage antérieur (charge plus forte) : LCP des articles fr/pt 2,7 s → 1,8–2,0 s. CLS : 0 avant et après sauf ≤ 0,0023.

## 2. Site entier, avant → après (un seul passage chacun, bruité)

Colonnes : Ko, requêtes, LCP (ms), CLS, TBT (ms). « Avant » : première passe, faite sous forte charge, polices des
citations non compressées (les Ko des articles y sont surévalués de ≈ 260 Ko ; réels ≈ 445 Ko, voir §1).

| Page | Ko | Requêtes | LCP | CLS | TBT |
| :- | :- | :- | :- | :- | :- |
| /ar/academie.html | 300 → 301 | 18 → 18 | 2200 → 2440 | 0.0015 → 0 | 2728 → 325 |
| /ar/accessibilite.html | 254 → 255 | 16 → 16 | 1720 → 1908 | 0 → 0 | 293 → 146 |
| /ar/aide.html | 255 → 256 | 16 → 16 | 1876 → 1644 | 0 → 0 | 523 → 130 |
| /ar/articles.html | 297 → 298 | 18 → 18 | 1812 → 1916 | 0 → 0 | 234 → 145 |
| /ar/articles/apprendre-le-coran-a-son-enfant.html | 723 → 467 | 19 → 19 | 2724 → 2780 | 0 → 0 | 577 → 427 |
| /ar/articles/apprendre-le-coran-en-groupe.html | 692 → 436 | 18 → 18 | 3736 → 2612 | 0 → 0 | 807 → 489 |
| /ar/articles/apprendre-le-coran-seul-sans-enseignant.html | 726 → 470 | 19 → 19 | 3836 → 2896 | 0 → 0 | 764 → 310 |
| /ar/articles/enfant-fatigue-assiduite.html | 688 → 432 | 18 → 18 | 1840 → 2800 | 0 → 0 | 522 → 546 |
| /ar/autres-chemins.html | 248 → 249 | 16 → 16 | 1904 → 1800 | 0 → 0 | 748 → 106 |
| /ar/avis.html | 344 → 344 | 19 → 19 | 2336 → 1736 | 0 → 0 | 862 → 136 |
| /ar/comment-ca-marche.html | 243 → 243 | 17 → 17 | 1460 → 1528 | 0 → 0 | 190 → 182 |
| /ar/contact.html | 250 → 250 | 16 → 16 | 2292 → 2000 | 0 → 0 | 386 → 192 |
| /ar/cours.html | 236 → 237 | 19 → 19 | 1848 → 1620 | 0.0027 → 0.0005 | 2672 → 400 |
| /ar/familles.html | 273 → 274 | 19 → 19 | 2276 → 2016 | 0 → 0 | 1065 → 440 |
| /ar/index.html | 368 → 340 | 20 → 19 | 2148 → 1896 | 0 → 0.0023 | 3925 → 555 |
| /ar/legal/annulation-remboursement.html | 246 → 246 | 16 → 16 | 2140 → 2132 | 0 → 0 | 406 → 325 |
| /ar/legal/conditions.html | 263 → 263 | 16 → 16 | 1800 → 1776 | 0 → 0 | 401 → 303 |
| /ar/legal/confidentialite.html | 250 → 251 | 16 → 16 | 1944 → 1780 | 0 → 0 | 809 → 267 |
| /ar/legal/cookies.html | 247 → 248 | 16 → 16 | 2060 → 1820 | 0 → 0 | 171 → 96 |
| /ar/legal/mentions.html | 250 → 251 | 16 → 16 | 2068 → 1776 | 0 → 0 | 101 → 341 |
| /ar/protection-des-enfants.html | 245 → 246 | 16 → 16 | 1800 → 1884 | 0 → 0 | 344 → 90 |
| /ar/recrutement.html | 322 → 322 | 18 → 18 | 1964 → 1976 | 0 → 0 | 235 → 208 |
| /ar/tarifs.html | 234 → 235 | 18 → 18 | 2260 → 1884 | 0 → 0 | 980 → 488 |
| /en/academie.html | 229 → 230 | 15 → 15 | 3608 → 2364 | 0 → 0 | 1872 → 573 |
| /en/accessibilite.html | 209 → 209 | 14 → 14 | 1804 → 1704 | 0 → 0 | 277 → 85 |
| /en/aide.html | 209 → 210 | 14 → 14 | 1620 → 1752 | 0 → 0 | 177 → 184 |
| /en/articles.html | 251 → 252 | 16 → 16 | 1604 → 1780 | 0 → 0 | 333 → 261 |
| /en/articles/apprendre-le-coran-a-son-enfant.html | 677 → 421 | 17 → 17 | 1908 → 1484 | 0 → 0 | 491 → 121 |
| /en/articles/apprendre-le-coran-en-groupe.html | 646 → 390 | 16 → 16 | 2304 → 1532 | 0 → 0 | 523 → 380 |
| /en/articles/apprendre-le-coran-seul-sans-enseignant.html | 701 → 445 | 18 → 18 | 2736 → 1872 | 0 → 0 | 921 → 196 |
| /en/articles/enfant-fatigue-assiduite.html | 642 → 386 | 16 → 16 | 2196 → 1484 | 0 → 0 | 1010 → 279 |
| /en/autres-chemins.html | 202 → 203 | 14 → 14 | 1876 → 1592 | 0 → 0 | 189 → 44 |
| /en/avis.html | 298 → 299 | 17 → 17 | 1844 → 1624 | 0 → 0 | 546 → 371 |
| /en/comment-ca-marche.html | 197 → 198 | 15 → 15 | 1468 → 1308 | 0 → 0 | 326 → 170 |
| /en/contact.html | 204 → 205 | 14 → 14 | 2076 → 1764 | 0 → 0 | 203 → 204 |
| /en/cours.html | 190 → 191 | 17 → 17 | 1760 → 1540 | 0 → 0 | 2401 → 411 |
| /en/familles.html | 227 → 228 | 17 → 17 | 1684 → 1676 | 0 → 0 | 610 → 225 |
| /en/index.html | 321 → 322 | 18 → 18 | 2000 → 1832 | 0 → 0 | 2416 → 1364 |
| /en/legal/annulation-remboursement.html | 200 → 201 | 14 → 14 | 1924 → 1952 | 0 → 0 | 321 → 228 |
| /en/legal/conditions.html | 217 → 217 | 14 → 14 | 1864 → 1880 | 0 → 0 | 241 → 255 |
| /en/legal/confidentialite.html | 204 → 205 | 14 → 14 | 1992 → 1556 | 0 → 0 | 456 → 379 |
| /en/legal/cookies.html | 202 → 202 | 14 → 14 | 1752 → 1520 | 0 → 0 | 427 → 76 |
| /en/legal/mentions.html | 204 → 205 | 14 → 14 | 2584 → 1476 | 0 → 0 | 537 → 29 |
| /en/protection-des-enfants.html | 199 → 200 | 14 → 14 | 2584 → 1432 | 0 → 0 | 704 → 35 |
| /en/recrutement.html | 276 → 276 | 16 → 16 | 2100 → 1492 | 0 → 0 | 320 → 31 |
| /en/tarifs.html | 188 → 189 | 16 → 16 | 2248 → 1592 | 0 → 0 | 1472 → 116 |
| /es/academie.html | 255 → 255 | 16 → 16 | 4900 → 1476 | 0 → 0 | 2523 → 189 |
| /es/accessibilite.html | 209 → 210 | 14 → 14 | 1780 → 1480 | 0 → 0 | 316 → 26 |
| /es/aide.html | 209 → 210 | 14 → 14 | 2168 → 1524 | 0 → 0 | 659 → 14 |
| /es/articles.html | 252 → 252 | 16 → 16 | 2132 → 1500 | 0 → 0 | 371 → 116 |
| /es/articles/apprendre-le-coran-a-son-enfant.html | 678 → 422 | 17 → 17 | 2496 → 1392 | 0 → 0 | 260 → 91 |
| /es/articles/apprendre-le-coran-en-groupe.html | 647 → 391 | 16 → 16 | 3500 → 1480 | 0 → 0 | 595 → 107 |
| /es/articles/apprendre-le-coran-seul-sans-enseignant.html | 680 → 424 | 17 → 17 | 3532 → 1588 | 0 → 0 | 724 → 68 |
| /es/articles/enfant-fatigue-assiduite.html | 642 → 386 | 16 → 16 | 1920 → 1436 | 0 → 0 | 582 → 91 |
| /es/autres-chemins.html | 203 → 203 | 14 → 14 | 2240 → 1524 | 0 → 0 | 528 → 59 |
| /es/avis.html | 298 → 299 | 17 → 17 | 2372 → 1532 | 0 → 0 | 622 → 59 |
| /es/comment-ca-marche.html | 197 → 198 | 15 → 15 | 3000 → 1524 | 0 → 0 | 492 → 60 |
| /es/contact.html | 204 → 205 | 14 → 14 | 1980 → 1568 | 0 → 0 | 526 → 47 |
| /es/cours.html | 190 → 191 | 17 → 17 | 2600 → 1112 | 0 → 0 | 1561 → 124 |
| /es/familles.html | 227 → 228 | 17 → 17 | 2036 → 1376 | 0 → 0 | 941 → 89 |
| /es/index.html | 322 → 322 | 18 → 18 | 2036 → 1548 | 0 → 0 | 2450 → 317 |
| /es/legal/annulation-remboursement.html | 200 → 201 | 14 → 14 | 1904 → 1536 | 0 → 0 | 411 → 57 |
| /es/legal/conditions.html | 217 → 218 | 14 → 14 | 1648 → 1516 | 0 → 0 | 443 → 47 |
| /es/legal/confidentialite.html | 205 → 206 | 14 → 14 | 1712 → 1544 | 0 → 0 | 424 → 69 |
| /es/legal/cookies.html | 202 → 202 | 14 → 14 | 2476 → 1512 | 0 → 0 | 604 → 60 |
| /es/legal/mentions.html | 204 → 205 | 14 → 14 | 1716 → 1520 | 0 → 0 | 174 → 41 |
| /es/protection-des-enfants.html | 199 → 200 | 14 → 14 | 1680 → 1492 | 0 → 0 | 294 → 61 |
| /es/recrutement.html | 276 → 276 | 16 → 16 | 1956 → 1560 | 0 → 0 | 161 → 77 |
| /es/tarifs.html | 188 → 189 | 16 → 16 | 1628 → 1544 | 0 → 0 | 1229 → 182 |
| /fr/academie.html | 230 → 230 | 15 → 15 | 3408 → 1580 | 0 → 0 | 1581 → 322 |
| /fr/accessibilite.html | 209 → 210 | 14 → 14 | 1716 → 1568 | 0 → 0 | 269 → 80 |
| /fr/aide.html | 209 → 210 | 14 → 14 | 1788 → 1584 | 0 → 0 | 278 → 86 |
| /fr/articles.html | 252 → 252 | 16 → 16 | 1792 → 1788 | 0 → 0 | 354 → 131 |
| /fr/articles/apprendre-le-coran-a-son-enfant.html | 678 → 422 | 17 → 17 | 2024 → 1468 | 0 → 0 | 695 → 180 |
| /fr/articles/apprendre-le-coran-en-groupe.html | 668 → 412 | 17 → 17 | 2236 → 1692 | 0 → 0 | 677 → 164 |
| /fr/articles/apprendre-le-coran-seul-sans-enseignant.html | 702 → 446 | 18 → 18 | 2332 → 1664 | 0 → 0 | 545 → 189 |
| /fr/articles/enfant-fatigue-assiduite.html | 664 → 408 | 17 → 17 | 2084 → 1592 | 0 → 0 | 510 → 184 |
| /fr/autres-chemins.html | 203 → 204 | 14 → 14 | 1816 → 1440 | 0 → 0 | 493 → 116 |
| /fr/avis.html | 298 → 299 | 17 → 17 | 1704 → 1704 | 0 → 0 | 578 → 99 |
| /fr/comment-ca-marche.html | 197 → 198 | 15 → 15 | 1580 → 1208 | 0 → 0 | 537 → 95 |
| /fr/contact.html | 204 → 205 | 14 → 14 | 1692 → 1548 | 0 → 0 | 273 → 32 |
| /fr/cours.html | 191 → 191 | 17 → 17 | 1668 → 1176 | 0 → 0 | 1109 → 148 |
| /fr/familles.html | 227 → 228 | 17 → 17 | 2312 → 1468 | 0 → 0 | 576 → 182 |
| /fr/index.html | 321 → 321 | 18 → 18 | 2128 → 1580 | 0 → 0 | 3475 → 419 |
| /fr/legal/annulation-remboursement.html | 200 → 201 | 14 → 14 | 1924 → 1564 | 0 → 0 | 335 → 82 |
| /fr/legal/conditions.html | 217 → 218 | 14 → 14 | 2076 → 1520 | 0 → 0 | 354 → 57 |
| /fr/legal/confidentialite.html | 205 → 206 | 14 → 14 | 2268 → 1488 | 0 → 0 | 388 → 37 |
| /fr/legal/cookies.html | 202 → 203 | 14 → 14 | 1932 → 1520 | 0 → 0 | 501 → 39 |
| /fr/legal/mentions.html | 205 → 205 | 14 → 14 | 1956 → 1536 | 0 → 0 | 455 → 104 |
| /fr/protection-des-enfants.html | 199 → 200 | 14 → 14 | 1860 → 1536 | 0 → 0 | 296 → 88 |
| /fr/recrutement.html | 276 → 277 | 16 → 16 | 2016 → 1832 | 0 → 0 | 259 → 302 |
| /fr/tarifs.html | 187 → 188 | 16 → 16 | 1848 → 1720 | 0 → 0 | 2750 → 206 |
| /pt/academie.html | 255 → 255 | 16 → 16 | 3980 → 2192 | 0 → 0 | 1987 → 412 |
| /pt/accessibilite.html | 209 → 210 | 14 → 14 | 1996 → 1908 | 0 → 0 | 175 → 251 |
| /pt/aide.html | 209 → 210 | 14 → 14 | 1892 → 1524 | 0 → 0 | 439 → 115 |
| /pt/articles.html | 252 → 252 | 16 → 16 | 2096 → 1804 | 0 → 0 | 885 → 301 |
| /pt/articles/apprendre-le-coran-a-son-enfant.html | 678 → 422 | 17 → 17 | 2060 → 1480 | 0 → 0 | 1548 → 178 |
| /pt/articles/apprendre-le-coran-en-groupe.html | 647 → 391 | 16 → 16 | 2012 → 1768 | 0 → 0 | 446 → 227 |
| /pt/articles/apprendre-le-coran-seul-sans-enseignant.html | 680 → 424 | 17 → 17 | 3700 → 1444 | 0 → 0 | 639 → 101 |
| /pt/articles/enfant-fatigue-assiduite.html | 643 → 387 | 16 → 16 | 1944 → 1280 | 0 → 0 | 1088 → 100 |
| /pt/autres-chemins.html | 203 → 204 | 14 → 14 | 1812 → 1520 | 0 → 0 | 491 → 51 |
| /pt/avis.html | 298 → 299 | 17 → 17 | 1860 → 1512 | 0 → 0 | 706 → 43 |
| /pt/comment-ca-marche.html | 197 → 198 | 15 → 15 | 2536 → 1112 | 0 → 0 | 594 → 65 |
| /pt/contact.html | 204 → 205 | 14 → 14 | 1752 → 1544 | 0 → 0 | 274 → 53 |
| /pt/cours.html | 191 → 191 | 17 → 17 | 1900 → 1200 | 0 → 0 | 2803 → 226 |
| /pt/familles.html | 227 → 228 | 17 → 17 | 1912 → 1436 | 0 → 0 | 1017 → 93 |
| /pt/index.html | 322 → 322 | 18 → 18 | 2024 → 1492 | 0 → 0 | 2477 → 228 |
| /pt/legal/annulation-remboursement.html | 200 → 201 | 14 → 14 | 2032 → 1464 | 0 → 0 | 338 → 15 |
| /pt/legal/conditions.html | 217 → 218 | 14 → 14 | 1584 → 1508 | 0 → 0 | 294 → 40 |
| /pt/legal/confidentialite.html | 205 → 206 | 14 → 14 | 1776 → 1536 | 0 → 0 | 414 → 52 |
| /pt/legal/cookies.html | 202 → 203 | 14 → 14 | 2336 → 1524 | 0 → 0 | 539 → 51 |
| /pt/legal/mentions.html | 205 → 205 | 14 → 14 | 1920 → 1568 | 0 → 0 | 354 → 79 |
| /pt/protection-des-enfants.html | 199 → 200 | 14 → 14 | 1792 → 1584 | 0 → 0 | 287 → 99 |
| /pt/recrutement.html | 276 → 277 | 16 → 16 | 1872 → 1568 | 0 → 0 | 417 → 50 |
| /pt/tarifs.html | 188 → 189 | 16 → 16 | 1528 → 1400 | 0 → 0 | 880 → 189 |

Après, 115 pages : maximum 470 Ko (article arabe), 19 requêtes, CLS ≤ 0,0023, 0 image sans width/height, 0 script externe
bloquant. LCP : toutes sous 2,5 s sauf, dans ce passage, les 4 articles arabes (2,6 à 2,9 s) ; ces mêmes pages font 1,7 à 1,9 s
dans la comparaison alternée du §1 : **non stable, non prouvé sous 2,5 s pour les articles arabes.**

## 3. Ce qui a changé

1. `styles/motion.js` : la mesure complète du fil de lumière (zones occupées, 1 688 appels `getPointAtLength`, titres qui
   s'atténuent) bloquait le fil principal avant le premier écran et se refaisait au « load ». Désormais : mesure légère
   (teinte, lumières, arches) au chargement du script, mesure complète une fois la page chargée ; pas d'échantillonnage 6 → 16 px.
   Effet : TBT accueil divisé par ≈ 3 (832 → 263 ms, mesurerVoyage 3 041 → ≈ 240 ms de temps propre).
2. `styles/site.css` + `motion.js` : les deux polices des citations arabes (KFGQPC, 466 Ko non compressés, licence : ni
   sous-ensemble ni woff2) ne se demandent qu'après le « load » avec JavaScript, sauf en arabe (là, le report allongeait le LCP de
   0,6 à 0,8 s : mesuré, écarté). Sans JavaScript : inchangé.
3. Textes (vérité) : suppression, dans les 5 langues, de « votre banque convertit si besoin » et de « les taxes éventuelles sont
   calculées à l'achat selon votre pays » (pages.*.json, ui.*.json, `build_site.py`, `bloc_tarifs.py`). « Le montant final et les
   taxes… » devient « Le montant final… ».
4. `tests/test_allegement_h8.py` (6 tests) : scripts différés, images dimensionnées, polices, mesure du fil, phrases interdites.

Captures : `docs/current/captures/E2E/h8-site/` (accueil 390 et 1440, DPR 2, scroll 0 et 1400, avant/après). Écart de pixels
avant/après : 0 pixel au-dessus de 24/765 (max 23) : aucun aspect modifié.

## 4. Non fait, et pourquoi

- Les 466 Ko de polices des citations : impossible de les alléger (licence). Compressées par Vercel : ≈ 203 Ko.
- CSS 284 Ko brut / 53 Ko brotli, bloquant : pas scindé par page (refonte, hors d'une revue d'allègement) ; minification
  non faite (gain estimé < 7 Ko).
- Cache : tous les actifs sont servis `max-age=0, must-revalidate` (vérifié en ligne). Pas de noms à empreinte, donc pas
  d'`immutable` sans risque de CSS périmé avec un HTML neuf : à décider avec le directeur (touche la construction du `vercel.json`).
- TBT accueil encore ≈ 260–580 ms : l'animation du tapis (`dessiner`) et les commits de peinture ; non touchée (aspect).
- Accueil ≈ 293–323 Ko, déjà sous 500 Ko avant ce lot ; images déjà en WebP, `srcset`, `width/height`, `lazy` hors premier écran.
- Lighthouse (`npx`) non utilisé : mesure Playwright équivalente, non identique aux scores Lighthouse.
