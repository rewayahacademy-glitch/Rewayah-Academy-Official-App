# Moushaf : l'en-tête de sourate et le numéro de verset, trois propositions (24/12/2026)

Le directeur : « Il faut aussi embellir ces ornements des début de sourate. Pas quelque chose de compliqué mais jolie et
brandé. Ainsi que les numéros des versets. »

Chaque image montre les deux ensemble, sur téléphone : Al-Fâtiha, la page 604, puis de près le verset 286, la sajda et
l'en-tête.

| Proposition | En-tête | Numéro de verset |
| :--- | :--- | :--- |
| 1, la longue porte (recommandée) | un seul filet ; chaque bout est une arche debout, la porte ouverte dedans | une petite arche fermée |
| 2, le cartouche à double filet | deux filets qui se suivent ; chaque bout est une arche couchée | une rosace à huit lobes |
| 3, le médaillon | le nom dans un médaillon ; deux filets fins le relient à la porte de chaque bord | un rond, un petit point en haut et en bas |

Le code d'essai est sur `claude/essai-ornements-moushaf`, qui ne se fusionne pas.

## Décision (24/12/2026)

Le directeur : « L'entête de la 3 mais le conteneur du nom doit avoir la même largeur pour toutes les sourates avec
n'importe quel nom. »

- **En-tête** : la proposition 3. Le médaillon a une seule largeur, celle qu'il faut au nom le plus long des 114 ; les deux
  filets ont donc la même longueur partout. Aucun nom ne se réduit ni ne déborde.
- **Numéro de verset** : le directeur n'en a rien dit ; le pilote a retenu la rosace de la proposition 2. Le rond de la
  proposition 3 reste prêt : une ligne à changer, `formeNumeroVerset` dans `lib/core/widgets/rosace_verset.dart`.
- **Numéro de page** : il garde son rond.
- Le texte du Coran, ses lignes et ses espaces ne bougent pas.

Images : `retenu-clair.png`, `retenu-sombre.png` (rendu du code, pas encore la vraie application) ; le nom le plus long des
114 est Al-Mursalât (page 580).

**Défaut trouvé en faisant ces images, plus ancien que le dessin** : en « Lecture agrandie », quand deux versets
finissaient sur la même ligne, leurs numéros étaient intervertis (le 2 avant le 1). Corrigé dans le même lot ; la page
imprimée n'était pas touchée.
