# VT-D : écran de la direction de la vitrine (30/11/2026)

Branche `claude/student-management-redesign-c8uhaq-vt-d`. Cahier : `../../VITRINE.md` §4 et §6. Migration `20261210195000`.
Rien n'est installé en production (le pilote le fait). Aucune donnée supprimée.

## Ce qui est faux, non prouvé ou bloqué

1. **`regroupements_c11bis_admin` n'est PAS remplacé par `regroupements_conseilles`, et l'ancienne liste reste.** Cause : le
   serveur n'a aucune fonction qui crée une classe à partir d'une proposition de `regroupements_conseilles`
   (`creer_classe_depuis_regroupement` ne prend que la clé de regroupement de `c11bis`, et `MOTEURS.md` §5.6 range « créer la
   classe avec la sélection » dans un lot futur). Remplacer la liste aurait supprimé « Créer la classe » et « Choisir
   l'enseignant ». Il manque donc, côté serveur : une porte « créer la classe avec cette proposition » (même verrous que
   `placer_eleve`, journal, idempotence). La page n'a pas pour autant d'ancienne liste doublée : la file des choix de classe
   (nouvelle) montre autre chose (des élèves qui ont déjà une classe choisie), la liste des regroupements reste la seule liste de
   regroupements.
2. **Une demande « classe » apparaît encore comme un regroupement d'un seul élève** dans la liste existante tant qu'elle est
   ouverte (la fonction de production `regroupements_c11bis_admin` ne filtre pas `source = 'classe'`). Une fois l'élève placé par
   « Placer », la demande passe à `classe_validee` et sort des deux listes. Filtrer la fonction de production n'a pas été fait ici
   (retouche d'une fonction installée, hors du cahier).
3. **Placer ailleurs que dans la classe choisie** (depuis le dossier de l'élève) ne ferme pas la demande « classe » : elle reste
   `envoyee`. La file le dit (« Cet élève est déjà dans une classe ») et n'offre plus « Placer ». Fermer la demande dans ce cas est
   à décider avec le directeur.
4. **« Publier ce créneau »** : le serveur ne dit pas si un regroupement vient de vœux personnalisés ou d'une offre. L'écran propose
   le geste sur tout regroupement sans classe, de deux familles ou plus, à une seule heure ronde ; le serveur refuse un doublon
   (phrase « Ce créneau est déjà dans la vitrine ») et tout nombre de jours hors règle. Il manque, côté serveur, un champ
   `source` (offre ou personnalisée) sur le regroupement pour n'afficher le geste que sur les vœux personnalisés.
5. **Le placement direct par la famille n'est pas branché** (VT-S1, note 2) : l'interrupteur de Configuration le dit en une phrase
   et ne rend aucune commande tant que `lire_reglages_vitrine` répond `placementDirectBranche: false`.
6. **« Même cartes » côté écran** : le test SQL (`scenarios_vitrine_apercu.sql`) prouve que `apercu_vitrine_eleve` rend les mêmes
   cartes que `vitrine_pour_eleve`. Le test d'écran prouve que l'aperçu rend le JSON de la projection dans son ordre ; il ne peut pas
   encore partager un port factice avec l'écran de la famille (VT-F, `lib/core/offres`, autre agent, pas encore fusionné).
7. **La famille n'est pas prévenue par ce lot** : `placer_choix_classe` passe la demande à `classe_validee` ; si un déclencheur
   existant prévient la famille à ce changement d'état, le lot ne l'a pas vérifié en production. L'écran dit « Sa demande est
   validée », jamais « la famille est prévenue ».
8. **Preuve du directeur** : un placement de test par ce chemin en production reste à faire par le directeur.

## Fait

| Fichier | Contenu |
| :--- | :--- |
| `supabase/migrations/20261210195000_ge_vitrine_direction.sql` | `apercu_vitrine_eleve` (`classes.voir`, même `private.vitrine_pour`), `choix_classe_vitrine` (file, lecture), `placer_choix_classe` (`classes.placer`, porte `private.ge_pl_placer`, demande à `classe_validee`), catalogue des gestes ; 0 mot d'effacement |
| `supabase/tests/scenarios_vitrine_apercu.sql` | 4 cas : mêmes cartes, refus sans capacité, file, un clic, refus nommé, rejeu, droits |
| `supabase/tests/scenarios_af_liste_blanche_volatiles.sql` | une ligne : `placer_choix_classe` |
| `lib/core/gestion_eleves/port_vitrine_direction.dart`, `vitrine_direction_supabase.dart` | port, modèles, adaptateur |
| `lib/features/admin_regroupements/file_choix_classe.dart` | la file, en tête de « Classes à ouvrir » (ligne de tableau au bureau, carte au téléphone) |
| `lib/features/admin_regroupements/apercu_vitrine_feuille.dart` | « Ce que la famille voit » |
| `lib/features/admin_regroupements/publier_creneau.dart` | « Publier ce créneau » (menu de la ligne) |
| `lib/features/admin_configuration_fonctionnalites/ligne_placement_direct.dart` | l'interrupteur |
| `assets/i18n/*.i18n.json`, `lib/core/i18n/*.g.dart`, `tool/libelles_sources.json` | `ge.vitrine.*`, `ge.codes.demande_deja_traitee`, `ge.codes.non_branche` |
| `test/features/admin_regroupements/vitrine_direction_test.dart`, `test/support/demo/vitrine_direction_demo.dart` | 29 tests d'écran |
| `test/capture/ge_vt_d_capture_test.dart`, `docs/current/captures/E2E/VT-D/` | 24 captures R3 |

Fichiers supprimés : aucun. Redirections : aucune (aucune adresse ne change ; la file s'ajoute à `/admin/...` « Classes à ouvrir »).

## Ce que le directeur fait en production pour placer un élève de test

1. Avoir (ou publier) au moins un créneau ou une classe avec une place pour un élève de test (adulte ou enfant avec photo).
2. Depuis le compte de l'élève de test, choisir une carte « Une place vous attend » (écran VT-F) : la demande arrive.
3. « Classes à ouvrir » : la ligne apparaît en tête avec la classe choisie. « Ce que la famille voit » ouvre la vitrine de l'élève.
4. « Placer » : un clic. Ouvrir ensuite le dossier de l'élève : il est dans la classe.
5. Essai de refus : remplir la classe jusqu'au maximum, puis « Placer » : phrase « Cette classe est pleine » et les autres classes du moteur.
