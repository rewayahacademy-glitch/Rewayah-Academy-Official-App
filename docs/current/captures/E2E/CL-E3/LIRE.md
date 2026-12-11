# CL-E3 : captures du dossier d'une classe (11/12/2026)

Produites par `test/features/admin_groupes/dossier_classe_test.dart`, groupe « captures R3 » :

```
CAPTURE_DIR=docs/current/captures/E2E/CL-E3 flutter test test/features/admin_groupes/dossier_classe_test.dart
```

Vraies pages, polices du dépôt, densité 1. Largeurs 390, 768, 1280 et 1440 ; thèmes clair et sombre.

| Fichier | Ce qu'il montre |
| :--- | :--- |
| `dossier_contenu_<largeur>_<thème>.png` | La fiche lue par `dossier_classe` : enseignant et « Changer d'enseignant », séance à reprogrammer et « Fixer la date », prochaines séances, journal de la classe |
| `geste_changer_…` | « Changer d'enseignant » (`changer_enseignant_classe`) |
| `geste_regler_…` | « Régler la classe » (`regler_classe`) : nom, capacité, motif |
| `geste_date_…` | « Fixer la nouvelle date » (`fixer_date_seance`) : jour, heure de l'appareil, motif facultatif |
| `geste_fermer_…` | « Fermer la classe » (`fermer_classe`) : raison, motif, bouton destructif |

## Ce que les captures ne prouvent pas

- Données de test, pas la production. Les blocs voisins qui ne sont pas servis par le faux du test (étape, partage,
  prières) affichent leur phrase d'échec de lecture : c'est le harnais, pas une régression.
- La langue de cours n'apparaît pas dans « Régler la classe » : le faux ne rend pas la liste des langues (la feuille
  ne montre le choix que quand la liste est lue).
- La fiche garde la mise en page de `main` (lignes clé-valeur sur toute la largeur de la page à 1280 et 1440) ; ce lot ne
  l'a pas refaite. Les feuilles des gestes sont bornées en largeur sur ordinateur.
