# HORAIRES-MINUTES-FIN : ce qui est prouvé, et ce qui ne l'est pas

Aucune capture d'écran dans ce dossier, et c'est dit en premier : **personne n'a vu cet écran tourner avec une classe à 18:30**.
Le poste de l'agent n'a pas la pile locale de `tool/e2e/` (navigateur, application servie sur une base amorcée).

Ce que le lot change dans `lib/` (trois fichiers de lecture, un écran) :

- `lib/features/admin_personnes/fiche_eleve_direction_page.dart` : dans la fiche d'un élève (direction), la ligne « Horaire » d'une
  classe passe la minute à `libelleCreneauLu` (déjà minute-aware depuis #855). Une classe à 18:30 se lit 18:30, plus 18:00.
  À rejouer par le pilote : ouvrir la fiche d'un élève inscrit dans une classe à 18:30, à 1280 et 1440.
- `lib/core/admin/fiche_eleve_direction.dart` : `CreneauFiche.minute` (0 si la réponse n'en porte pas).
- `lib/core/admin/pilotage_supabase.dart` : la minute de la ligne de pilotage (aucun écran ne la montre aujourd'hui : le
  port n'est branché que dans `main.dart` et la démonstration).
- `lib/core/planning/service_planning.dart` : `Creneau.depuisJson` lit `minute_local` s'il est là (créneaux pris d'une classe).

Prouvé : tests Dart de lecture (`test/core/contrats_manquants_supabase_test.dart`), scénario SQL
`supabase/tests/scenarios_horaires_minutes_fin.sql` (rouge sans la migration, vert avec). Non prouvé : l'écran, la production.
