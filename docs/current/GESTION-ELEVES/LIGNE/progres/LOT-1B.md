# LOT 1-B : moteur, journal, compteurs, phrase d'état (13/12/2026)

Branche `claude/lot1b-moteur-1213`. Plage de migrations `20261213350000` à `20261213399999`. Inventaire :
`INVENTAIRE-ACTIONS-2026-12-13.md`, lignes 3 à 8, 16, 25 à 28, 64, 65, 70, 73, 84. Rien n'est installé en production ;
aucune donnée de production n'est corrigée (lectures seules, nombres seulement).

## Ce qui est faux, non prouvé ou bloqué

1. **Rien n'est prouvé en production** : tout est testé sur un Postgres nu (stub + 727 migrations, lot 1-A compris, + tous les scénarios).
2. **Ligne 3 (tests exclus) dépend du lot 1-A** : la branche `claude/lot1a-seuil-1213` (PR #946, non fusionnée) est
   fusionnée dans celle-ci, sur demande du pilote. `20261213358000` branche les moteurs sur sa marque : classes de test
   hors de `moteur_classes` (donc `moteur_candidats`), comptes de test hors des listes de `moteur_sujets`, hors du
   moteur des enseignants et des créneaux en formation ; repli 3 → 4 de `groupe.minimum_lancement` dans
   `moteur_classer` et `regroupements_conseilles`. Les moteurs lisent deux listes d'ensemble
   (`private.moteur_comptes_test`, `private.moteur_classes_test`), miroirs de `est_compte_test` et `est_classe_test` :
   appelées ligne à ligne, ces deux fonctions doublaient le temps de `scenarios_cl_s2` (25 s → 50 s). Le scénario T1
   vérifie que les deux lectures disent la même chose ; si le lot 1-A change sa règle, il faut changer les miroirs.
   Le 13/12, `moteur_classes_test` appelait encore `moteur_comptes_test` une fois par classe (400 appels sur 500
   classes : `classes_conseillees` de 288 ms à 9,7 s dans la mesure H de `scenarios_cl_s2`) ; corrigé en un seul
   appel, la mesure revient au niveau de `main` + 1-A.
   **Ordre d'installation : les trois migrations 2026121330xxxx du lot 1-A d'abord.**
3. **Ligne 16 (phrase d'état)** : le serveur rend `etat` {phase, depuis, jusqua, classe, departPrevu} dans
   `dossier_eleve`, `lister_eleves`, `lire_famille` ; **aucun écran ne la lit encore** (lot 3).
4. **Ligne 27, direction seulement** : un créneau publié compte maintenant ceux qui l'attendent. Les blocages fratrie
   et tranche d'âge, et les critères âge et remplissage, ne valent que pour la direction (corrigé le 13/12 après le
   vérificateur de #947) : un créneau peut donner N classes et la fratrie interdit la même classe, pas le même
   horaire ; la vitrine de la famille garde la carte (scénario C2). Zone voisine du lot 1-A : à relire ensemble.
   Moteur des enseignants : dans « ne convient pas », les candidats se rangent après tous les admis (scénario E6).
   **Aucun écran ne lit encore `enseignants_conseilles`** (le port Flutter existe, sans appelant) : l'état
   « en recrutement » n'est montré nulle part tant que cet écran n'existe pas ; ses libellés fr, en, ar sont prêts.
5. **Ligne 28 côté famille** : la langue de secours reste écartée de la vitrine (réglage
   `moteur.classes.langue_secours_famille`, faux). L'allumer est une décision du directeur.
6. **Ligne 6** : aucune recopie des fiches existantes (la migration `20261213352100` est retirée le 13/12 sur consigne
   du pilote : 0 fiche concernée en production, et aucun UPDATE sur des données de personnes sans décision écrite).
   Le déclencheur couvre les nouvelles demandes.
7. **Lignes 8, 64, 65, 73 : causes non toutes prouvables.** Les diagnostics comptent ; ils ne corrigent rien. La base
   ne garde aucune trace de « l'ouverture des horaires » : pour les admis sans classe, seule l'absence de demande est
   mesurable.
8. **Scénario hors CI** : `scenarios_lot1b_moteur.sql` n'est pas nommé dans `.github/workflows/ci.yml` (zone interdite).
9. Clé `ge.familles.elevesNombre` gardée (ajout seulement) mais plus lue.

## Fait

| Ligne | Fichier | Preuve (scénario) |
| :--- | :--- | :--- |
| 25, 26, 70 | `20261213351000_lot1b_moteur_enseignants.sql` : candidats lus une fois (dernière réponse, heures dédoublonnées, langues, genre, publics), état du dossier, jamais conseillés ni prêts | E1 à E4 |
| 3 | `20261213350000_lot1b_reglages_moteur.sql` : réglages, point d'appel ; `20261213358000_lot1b_marques_test_moteur.sql` : marques du lot 1-A, repli 4 | E5, T1, M1 |
| 6 | `20261213352000_lot1b_langue_cours.sql` (déclencheur, lecture unique) | L1, C3 |
| 27, 28 | `20261213353000_lot1b_moteur_classes.sql` | C1 à C4 |
| 4 | `20261213354000_lot1b_familles_compteurs.sql`, `familles_page.dart`, clés pluriel fr/en/ar | F1, test Flutter |
| 16 | `20261213355000_lot1b_etat_eleve.sql` | S1 |
| 5, 84 | `20261213356000_lot1b_journal_gestes.sql`, `section_journal_dossier.dart` (seule `issue = refuse` dit « refusé ») | J1 à J5, test Flutter |
| 7, 8, 64, 65, 73 | `20261213357000_lot1b_diagnostics.sql` : `public.diagnostics_eleves_direction()` (capacité `eleves.voir`) | D1 |
