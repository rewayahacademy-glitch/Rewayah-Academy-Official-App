# Lot 6 · POINT-DE-SEANCE (et ligne P7 du guide de l'enseignant)

> Branche `claude/point-de-seance-2`, ouverte le 11/12/2026 sur `main` (après PAIE-SUITE, #880). Elle reprend la branche `claude/point-de-seance` du 13/11/2026, jamais fusionnée, en la refaisant sur `main` : rien n'y est fusionné tel quel.
> Plan : `PLAN-DE-CONSTRUCTION.md`, lot 6. Charte, partie 5 ; moteur, règle 35 ; arbitrages n° 96, 97, 101, 104, 105, 107 ; `decisions/ARBITRAGES-2026-11-13.md` n° 1.
> Guide de l'enseignant (`CANDIDATURES/LETTRE-CANDIDATS/LETTRE-fr.md`, partie 5) : « Tant que ce point manque, la paie du mois attend. »
> Statut : **présent dans le code, testé localement (base neuve, tests du lot), NON installé, NON prouvé par le directeur en production.**

## D'abord : ce qui est faux, bloqué ou non prouvé

1. **Rien n'est installé.** La migration `20261211294000_point_de_seance.sql` attend le pilote. Tant qu'elle n'est pas en production, la page du point dit qu'elle n'a pas pu être lue, et « À terminer » une ligne « n'ont pas pu être lus ».
2. **Le lot 5 (PLAN-DE-CLASSE) n'existe toujours pas.** Donc pas de séance prévue, pas de « Vu comme prévu / On a vu moins / On a vu plus », pas de glissement du plan. « Ce qui a été travaillé » se lit par **la page où la classe s'est arrêtée** (proposée par la salle, corrigeable) et par l'étape de chaque élève. Une classe qui n'est pas encore dans le Coran laisse la page vide.
3. **Aucun message** : ni notification, ni push, ni courriel (règle 35 : lot 11). L'alerte de la direction « au troisième jour » de l'arbitrage du 03/12 n'est pas construite : la direction voit l'attente dans son relevé.
4. **Le travail ciblé n'est pas écrit dans `learning_assignment`** (la table exige un document). « Stable » n'est pas calculé (lot 8).
5. **Aucun écran de la direction pour les réglages** : `point_seance.*` se changent dans `app_config`. **Fermé par REGLAGES-PAIE (PR #890, 11/12/2026)** : Finance > Paie des enseignants, « Changer les réglages du point » (délai de correction 1 à 168 h, « A suivi » 0 à 7 par semaine, le point tient lieu de cahier ; migration `20261211297100`). `point_seance.debut` reste hors écran : c'est l'instant de l'installation.
6. **Une conception parallèle existe** : PR #808 (PFS, « point de fin de séance, moteur de révision », brouillon, non fusionnée). Elle prévoyait de reprendre la table `point_seance` : ce lot garde ce nom. Les deux doivent être réconciliés par le pilote avant toute suite de PFS.
7. **La carte « Prochaine séance » de la Journée** parle encore du cahier quand une séance n'a ni cahier ni point. Elle n'est pas touchée (rien ne se déplace sans ordre) ; le point est à la sortie de la salle et en tête de « À terminer ».

## Arbitrages de l'agent (11/12/2026, le directeur ne répond plus : la règle écrite la plus récente, le guide d'abord)

- **P7, ce qui attend** : le **versement** de la paie du mois, pas le calcul. Le montant de chaque séance reste écrit et lu ; rien ne se perd. Source : guide, partie 5, qui prime (directeur, 11/12/2026) sur l'arbitrage du 03/12 (point 6). Écrit aussi dans `DECISION-TARIFS-2026-10-18.md`, section du 11/12.
- **Quelles séances font attendre le mois** : celles du mois de paie (les mêmes bornes que `private.pai_releve_seances`), dont la personne est l'enseignant effectif (remplaçant compris), closes, commencées depuis l'installation (`point_seance.debut` : **rien de rétroactif**), avec au moins un élève présent. Une séance sans aucun présent n'a pas de point possible : elle ne bloque pas le mois.
- **Le point tient lieu de cahier** (arbitrage du 13/11/2026, n° 1, réglage `point_seance.tient_lieu_de_cahier`, vrai) : une séance qui a son point n'attend plus son cahier ; elle sort de « Cahiers à remplir ». Une même séance n'a donc qu'une ligne dans « À terminer », celle du point.
- **Ce que le serveur refuse** : la direction ne peut pas noter le versement d'un mois en attente du point (`versement_attente_point`) ; le fichier Wise met l'enseignant à part, sans ligne.
- **La sortie de la salle** mène au point, plus au cahier (directeur, 13/11/2026 : « le cahier me fatigue » ; il est remplacé par le point). Le cahier reste ouvert depuis « À terminer » et la carte de la séance.

## Ce que le lot crée

- **Tables** (RLS, aucun droit direct, écrites par fonction seule) : `point_seance` (une ligne par séance : qui, quand, élève tiré, **page d'arrêt**, note), `point_seance_eleves` (une ligne par élève **présent**), `point_seance_journal` (chaque envoi).
- **Fonctions** : `point_seance_lire`, `point_seance_envoyer(séance, réponses, note, page)`, `points_seance_a_faire` ; `historique_seances_eleve` (le hub) ; privées : `pai_points_manquants`, `pai_point_attente_json`, `point_seance_couvre`.
- **La paie**, par remplacement d'ancres d'une ligne (comme PAIE-SUITE, dont les ancres restent) : `cahier_semaine_couvert`, `mes_revenus_enseignant` (`attentePoint`), `releve_paie_seances` (`attentePoint`), `releve_paie_mensuel` (`attentePoint` par enseignant), `versement_paie_noter` (refus), `versement_export_wise` (mis à part).
- **Réglages** (`app_config`) : `point_seance.modifiable_heures` (24, proposé), `point_seance.a_suivi_par_semaine` (1), `point_seance.debut` (l'installation), `point_seance.tient_lieu_de_cahier` (vrai).
- **Écrans** : la page « Point de fin de séance » (`/enseignant/seance/:id/point`) ; les points à écrire en tête de « À terminer » ; le bloc « Versement en attente du point de fin de séance » dans les revenus de l'enseignant ; le statut « En attente du point » et la phrase dans le relevé de la direction ; le bloc « Historique des séances » (fiche de l'élève chez l'enseignant, suivi du tuteur, suivi de l'élève de 10 ans et plus, menu d'un élève dans la fiche de classe de la direction).

## Ce qui bouge par rapport à l'application actuelle (`DECISION-ANTI-GENERIQUE-2026-12-03.md` §3)

| Élément | Avant → après | Phrase du directeur, ou maquette, qui le demande |
| :--- | :--- | :--- |
| Action pleine de la fin de séance de l'enseignant (même place) | « Ouvrir le cahier de transmission » → « Écrire le point de fin de séance », qui ouvre le point | « le cahier me fatigue » (13/11/2026, le point le remplace) ; guide, partie 5 ; maquette `maquette-programme-vivant-v2.html`, vue « point » |
| Ligne « Cahier de transmission · À compléter » du récapitulatif de fin (même place) | → « Point de fin de séance · À écrire » | idem |
| « À terminer » (Journée et sa page) | les points à écrire s'ajoutent en tête ; la même séance n'a plus de ligne de cahier | guide, partie 5 ; « un hub, jamais de doublons » (directeur, 12/11/2026, n° 8) |
| Revenus de l'enseignant | un bloc neuf sous le résumé, seulement quand un point manque | guide, partie 5 (P7) ; ordre du pilote du 11/12/2026 (« montré à l'enseignant, avec la liste des séances concernées et l'action pour écrire le point ») |
| Relevé de paie de la direction | statut « En attente du point » ; phrase dans le détail ; source « Point de fin de séance à écrire » par séance ; Wise : section à part | ordre du pilote du 11/12/2026 (« et à la direction ») |
| Historique des séances | un bloc neuf, sous les cartes existantes | plan, lot 6 (« l'historique des séances se remplit seul ») ; branche du 13/11 |

Contrôle anti-générique fait sur les fichiers touchés : aucune lèvre (`Border(left:`, `BorderDirectional(start:`), aucun dégradé, aucune ombre au repos, aucun `BackdropFilter`, aucune capitale espacée, aucun emoji dans les textes ajoutés. Les cartes sont `AppCard`, les listes `GroupeReglages`, les alertes `BandeauAttention` (fond entier teinté).

## Comparaison avec la maquette (critère d'acceptation, `REPRISE-PROGRAMME-PEDAGOGIQUE.md` §5)

| Maquette, vue « point » | Application | Écart justifié |
| :--- | :--- | :--- |
| « Prévu : … », puis « Vu comme prévu / On a vu moins / On a vu plus » | « Où la classe s'est arrêtée » : la page notée par la salle, corrigeable, et la page du point précédent | Le plan de la classe (lot 5) n'existe pas : rien de « prévu » à afficher. Rien n'est inventé |
| Chaque élève « A suivi », un toucher pour « À renforcer » ; l'absente dite à part | Identique (présence mesurée par le serveur) ; l'élève tiré en tête | — |
| « Valider la séance » | « Envoyer le point » | `mots-rewayah` interdit « Valider la séance » |
| « La paie de la séance est libérée » | « Tant que ce point manque, la paie du mois attend » | Le guide prime (P7) |
| Le tuteur prévenu, travail ciblé créé | Le travail se lit dans l'historique ; aucun message | Lot 11 (messages) ; `learning_assignment` exige un document |

## Preuves

- SQL, sur Postgres 16 nu après toutes les migrations : `supabase/tests/scenarios_point_de_seance.sql` (80 contrôles : droits par rôle, mineurs, tirage, rejouabilité, correction, rattrapage, hub, le point tient lieu de cahier, la page d'arrêt) ; `supabase/tests/scenarios_point_de_seance_paie.sql` (26 contrôles : le mois attend, l'enseignant et la direction le voient, le montant reste calculé, le versement ne se note pas, Wise le met à part, puis tout se libère ; rien de rétroactif ; PAIE-SUITE intacte). La migration est rejouée deux fois sans erreur. Scénarios voisins rejoués verts : `paie_suite`, `paie_suite_minimum`, `guide_prime_paie`, `paie_45_47`, `cahier_c3_*`, `cahier_hebdomadaire`, `cahier_remplacant`, `revenus_verite`, `versements_paie`, `versement_wise`, `paie_direction`, `fac_e_paie_par_eleve`, `cahier_c1_position_reprise`, `autres_revenus`, `be_versement`, `garde_versements`, `af_liste_blanche_volatiles`. Ces scénarios ne sont pas dans `ci.yml` (interdit aux agents).
- Flutter : `test/features/point_seance/point_seance_test.dart`, `test/features/point_seance/point_seance_paie_test.dart`.
- Captures : `docs/current/captures/E2E/POINT-DE-SEANCE/` (données de démonstration).

## Ordre d'installation

Migration `20261211294000_point_de_seance.sql` **après** `20261211261000_paie_suite_minimum_remplacant.sql` et **avant** la fusion. Zéro mot d'effacement. Entre la migration et la fusion : les relevés gagnent un champ `attentePoint` qu'aucun écran ne lit encore, et le versement d'un mois qui attend un point ne peut plus être noté ; comme `point_seance.debut` vaut l'instant de l'installation, aucun mois n'attend avant la première séance close après l'installation.
