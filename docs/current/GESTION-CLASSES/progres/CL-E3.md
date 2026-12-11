# CL-E3 DOSSIER D'UNE CLASSE : progrès (11/12/2026)

Lot écran sur les contrats serveur `CL-S2.md` (`dossier_classe`) et `CL-S3.md` (les gestes), tous deux déjà dans `main`.
Réécrit sur `main` le 11/12/2026 ; la PR #786 et la branche `claude/student-management-redesign-c8uhaq-cl-e3-sauvegarde`
n'ont servi que de référence (aucun fichier repris en bloc). Branche : `claude/cl-e3-dossier`.

## Ce qui est faux, non fait ou non prouvé

1. **Rien n'est prouvé en production.** Preuve = tests locaux et captures seulement ; la preuve est celle du directeur, après fusion.
2. **Aucune migration** : les RPC existent dans `main` (`dossier_classe`, `regler_classe`, `fermer_classe`,
   `fixer_date_seance`, `changer_enseignant_classe`). Leur installation en production n'a pas été relue par ce lot (aucune
   requête distante) : `changer_enseignant_classe` sert déjà en production depuis #823, ce qui laisse penser que CL-S3 l'est.
3. **Pas d'écran séparé par geste** (la PR #786 en faisait une page chacun) : les gestes restent des feuilles du bas, comme
   tous les gestes de la direction dans `main` (`FeuilleGesteDirection`). Choix du plus simple, faute de décision écrite.
4. **Non fait ici** : le moteur inverse « élèves conseillés » dans le dossier, la désignation d'un remplaçant depuis le dossier,
   la modification des créneaux par `modifier_creneaux_classe` (la feuille « Créneaux et genre » garde ses anciennes
   fonctions), la page « Séances » de la direction. La partie argent de la fermeture reste bloquée (D3, D4, voir CL-S3).
5. **« Fixer la date »** : l'heure saisie est celle de l'appareil (la feuille le dit), envoyée en UTC.

## Livré

- La fiche `/admin/classes/:id` (même page, corrigée sur place : aucune seconde page) lit la classe par `dossier_classe`.
  Une classe sans enseignant s'ouvre maintenant par un lien direct (dette « `groupes_admin()` joint l'enseignant »).
- Sections ajoutées : séances à reprogrammer (« Fixer la date », capacité `seances.gerer`), prochaines séances, journal
  de la classe (5 derniers gestes).
- Gestes (capacité `classes.gerer`, lue dans `droits` du dossier) :
  - « Changer d'enseignant » : la feuille de CL-SANS-PROF, élargie à une classe qui a déjà son enseignant.
  - « Régler la classe » (`regler_classe`) : nom, capacité, langue de cours ; n'envoie que ce qui change. Remplace
    « Modifier le seuil » et « Changer le nom » (feuilles supprimées). Le genre reste dans « Créneaux et genre ».
  - « Fermer la classe » (`fermer_classe`) : raison (fin, trop peu d'élèves, fusionnée, scindée, erreur) et motif. Remplace
    « Clôturer » (`cloturer_groupe`, feuille supprimée). La classe change d'état, rien n'est supprimé.
  - « Fixer la date » (`fixer_date_seance`) : jour, heure, motif facultatif.
- Même ensemble de gestes dans le menu d'une ligne de la liste des classes.
- Clé d'envoi tirée à l'ouverture, renouvelée après un refus ; une phrase par code (`ge.codes`, 9 codes ajoutés).
- Capacité `seances.gerer` ajoutée à l'énumération du client (43 codes, comme le catalogue serveur).
- Démonstration : le dossier lu des classes fictives ; gestes « indisponibles ».

## Fichiers

- `lib/core/gestion_eleves/dossier_classe.dart` : modèles, port, adaptateur Supabase, provider.
- `lib/features/admin_groupes/dossier_classe_sections.dart` : sections et feuilles des gestes.
- `lib/features/admin_groupes/groupes_page.dart`, `affecter_enseignant_classe.dart`, `niveau_classe.dart` (motif facultatif,
  bouton destructif) : corrigés sur place.
- `lib/features/demo/dossier_classe_demo.dart`.
- Tests : `test/features/admin_groupes/dossier_classe_test.dart` (et captures), `classes_adm09_test.dart` (fermer),
  `cl_sans_prof_ecrans_test.dart` (changer). Captures : `docs/current/captures/E2E/CL-E3/`.
