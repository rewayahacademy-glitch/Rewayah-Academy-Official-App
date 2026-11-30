# OF-E0 : l'écran « Entretiens à faire en premier » (29/11/2026)

Lecture serveur : `public.entretiens_a_faire(p_limite, p_curseur)` (migration `20261210198600_of_s1_entretiens.sql`,
installée en production le 29/11, PR 764). Aucune migration, aucune écriture en base dans ce lot.

Pourquoi : en production, 4 enseignants recrutés (tous des hommes), 369 candidats qui n'attendent plus que l'entretien
(63 femmes), aucun entretien jamais planifié. Une classe de filles ou de femmes ne s'ouvre qu'avec une enseignante.

## Où c'est, et comment on y arrive

- Écran : la liste des candidatures de la direction, route `/admin/personnes/candidatures`, en **vue** :
  `/admin/personnes/candidatures?vue=entretiens`. Aucune page nouvelle : la vue prend la place de la liste.
- Téléphone et bureau : sous-navigation de l'Équipe, « Candidatures », puis le menu « File », entrée
  « Entretiens en premier » (visible quand au moins un candidat attend l'entretien, comptage des attentes).
- « Planifier l'entretien » ouvre `FeuillePlanifierEntretien`, la planification du dossier, sur le dossier relu à
  l'instant (version du jour, geste recontrôlé). Le bouton n'existe pas si `peutPlanifier` est faux : une phrase dit pourquoi.
- « Voir les N » mène à la liste complète filtrée sur « Entretien à planifier » (le filtre existait). N = le nombre
  de cette liste (attentes de recrutement), jamais le total de la vue.

## Fichiers

- `lib/core/candidature/entretiens_a_faire.dart` : modèles purs, port, adaptateur de la RPC, providers.
- `lib/features/admin_candidatures/entretiens_premier.dart` : la vue (en-tête, tableau, cartes, vide, erreur, pagination).
- `lib/features/admin_candidatures/candidatures_page.dart`, `adresse_candidatures.dart`, `files_candidatures.dart` :
  l'entrée de menu, `vue=entretiens` dans l'adresse, le filtre de « Voir les N ».
- `lib/main.dart` : branchement du port de production.
- i18n `admin.candidatures.entretiensPremier.*` (fr, en, ar) et `tool/libelles_sources.json`.
- Tests : `test/features/admin_candidatures/entretiens_premier_test.dart` (décodage, états, pagination, chemin,
  planification, 390 et 1440, texte x1 et x2, clair et sombre) ; captures R3 :
  `test/features/admin_candidatures/captures_entretiens_premier_test.dart` vers `docs/current/captures/E2E/OF-E0/`.

## Reste, dit tel quel

- Rien n'est prouvé en production : la preuve est celle du directeur, après fusion.
- La maquette de référence (`GESTION-CLASSES/maquettes/classes.html`) n'est pas dans `main` au 29/11 ; elle a été lue
  sur la branche qui la porte (commit `c895137fb7`).
- Les heures des familles sont presque toutes « non données » en production (relevé du 29/11) : la ligne le dit, elle ne classe pas à tort.
