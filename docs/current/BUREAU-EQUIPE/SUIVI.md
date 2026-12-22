# Suivi du Bureau de l'équipe

Statuts permis : `pas commencé`, `en cours` (agent, branche), `PR ouverte` (numéro),
`dans main` (numéro), `prouvé par le directeur` (date). Aucun autre mot. Mis à jour le 16/11/2026, 19 h UTC.

## Le Studio (directeur, 22/12/2026)

Une personne qui porte une mission arrive au Studio (`/admin/studio`), plus sur la liste entière des candidatures, qui
reste ouverte par « Voir tout le dossier ». La direction confie et suit depuis Équipe, « Le Studio »
(`/admin/equipe/studio`). Décisions : trois réponses au plus, jamais « refuser » ; les dossiers déjà acceptés n'entrent
dans « À faire » que si la direction en a rendu la personne responsable ; ouvrir une page ne note rien ; une couleur par
espace. Compte rendu : `docs/current/REGISTRE-LOTS.md`.

## Vague 0 et vague 1 (ordre du directeur du 16/11)

| Lot | Contenu | Cahier | Statut |
| :--- | :--- | :--- | :--- |
| BE-0a | Message en double | aucun : corrigé par le pilote hors de ce chantier. Cause prouvée par lui : la liste des messages présents à l'ouverture était lue trop tard dans une conversation vide (pas le rapprochement par texte, que la stratégie supposait) | dans main (#503) |
| BE-0b serveur | L'historique renvoie le détail et le nom du responsable | `CAHIER-BE-S1.md` | dans main (#505) ; migration installée en production le 16/11 par le coordinateur, sur ordre du directeur ; à prouver par le directeur |
| BE-1a | Ordre des dossiers (précédent, suivant), filtres sur les réponses, « pièce en attente », « mes dossiers » | `CAHIER-BE-S1.md` | dans main (#505) ; migration installée en production le 16/11 par le coordinateur, sur ordre du directeur ; à prouver par le directeur |
| BE-0b écran + BE-1d | Dossier en trois étages, rubriques repliées avec leurs gestes, photo et pièce qui s'ouvrent au toucher, rien de fixe (arbitrage du 16/11), résumé en tableau | `CAHIER-BE-DOSSIER.md` | dans main (#508) |
| BE-0c + BE-1c | Retours qui ramènent d'où l'on vient, filtres dans l'adresse, entrée de « Personnes » sur Candidatures, en-tête de liste réduit, une seule file | `CAHIER-BE-LISTE.md` | dans main (#506) |
| BE-VERSEMENT | Le moyen de versement se valide seul quand le pays est pris en charge ; la direction décide une fois par pays, pas par candidat (directeur, 16/11) | `CAHIER-BE-VERSEMENT.md` | dans main (#509) ; installé en production le 16/11 |
| BE-LISTE-2 | Un seul système de filtres (titre-sélecteur, recherche avec Filtres et Trier, une rangée de files avec leurs nombres), bandeau des deux côtés fermable (directeur, 16/11, captures de production) | `CAHIER-BE-LISTE-2.md` | en cours (agent BE-LISTE, `claude/be-liste-2`) ; révision du 16/11 : les files deviennent un menu « File » (PR #515, cible 300 pt non prouvée) |
| BADGE-NOUVEAU | Badge « Nouveau » commun (`lib/core/widgets/badge_nouveau.dart`), sur la ligne de la liste des candidatures, et file « Nouveaux · N » dans le menu File (filtre serveur `nouveau`, `compteurNouveaux`) (directeur, 16/11 ; SPEC-LISTE-PERSONNES §2.1 bis) | ordre du pilote, 16/11 | PR ouverte (agent BE-LISTE, `claude/badge-nouveau`) ; bandeau « deux côtés » branché sur `lire_vus` / `marquer_vu` (#541, clé `bandeau.deux_cotes`, plus aucune mémoire d'appareil) par un adaptateur commun `lib/core/vus` ; reste : le panneau des conversations et les autres listes de personnes (même composant) |
| LP-2 écran | La liste des enseignants (section « Enseignants » de Personnes) : phase, résumé par phase, badge « Nouveau », menu « … » et sélection servis par `lister_enseignants` (SPEC-LISTE-PERSONNES §2, §3) | ordre du pilote, 16/11 | PR ouverte (agent BE-LISTE, `claude/lp2-enseignants`) ; `actionsPhase` non affiché (aucun écran d'affectation dans main) ; Candidatures n'est pas supprimée |
| PAYS-RECHERCHE | Le Ghana introuvable : la recherche de pays ne lisait que la langue de l'interface ; liste courte des vrais pays (directeur, 16/11) | `CAHIER-BE-PAYS-MAJEUR.md` | PR ouverte (#513) |
| MAJEUR | Attestation « 18 ans ou plus » avant de continuer ; les candidats déjà avancés cochent à leur prochaine visite (directeur, 16/11) | `CAHIER-BE-PAYS-MAJEUR.md` | PR ouverte (#517) ; migration `20261128400000` à installer juste après la fusion |
| BE-LISTE-2 | Un seul système de filtres (titre-sélecteur, recherche avec Filtres et Trier, une rangée de files avec leurs nombres), bandeau des deux côtés fermable (directeur, 16/11, captures de production) | `CAHIER-BE-LISTE-2.md` | dans main (#515) ; bandeau mémorisé par compte avec #541 et #543 |
| PAYS-RECHERCHE | Le Ghana introuvable : la recherche de pays ne lisait que la langue de l'interface ; liste courte des vrais pays (directeur, 16/11) | `CAHIER-BE-PAYS-MAJEUR.md` | dans main (#513) |
| MAJEUR | Attestation « 18 ans ou plus » avant de continuer ; les candidats déjà avancés cochent à leur prochaine visite (directeur, 16/11) | `CAHIER-BE-PAYS-MAJEUR.md` | dans main (#517) ; migrations 400000 et 400100 installées le 16/11 |
| BE-COLONNES | Les critères de la synthèse en colonnes dans la liste, sur ordinateur, triables (directeur, 16/11) | `CAHIER-BE-COLONNES.md` | pas commencé (après BE-LISTE-2, même zone ; la PR 508 est dans main) |
| BE-DOSSIER-2 | Corrections du dossier en production : page vide au bout, moins de rubriques repliées, carte de profil avec la messagerie, heures en plages sans mélange arabe et latin (directeur, 16/11) | `CAHIER-BE-DOSSIER-2.md` | dans main (#518) |
| BE-1b | « Précédent / Suivant », compteur, passage au suivant après une décision | `CAHIER-BE-SUIVANT.md` | dans main (#516) |
| VERSEMENT-QUESTIONS | Compte bancaire oui/non d'abord, puis le pays ; bloc entier modifiable par le candidat jusqu'à la validation du dossier ; geste « Débloquer le versement » de la direction ; correction tracée de CAND-00013 (directeur, 16/11) | `../DECISION-QUESTIONS-VERSEMENT-2026-11-16.md` | dans main (#528) ; installé ; rattrapage des 4 bloqués #542 installé |
| PIECE-DANS-DOSSIER | La pièce visible dans le dossier (vignette, icône image ou PDF), pastille vraie, lien vers « Fichiers à valider » retiré, bandeau jaune fermable (directeur, 16/11) | message au BE-DOSSIER | dans main (#532) |
| DEBLOQUER-VERSEMENT-ECRAN | Le geste « Débloquer le versement » au dossier et au menu d'une ligne, montré seulement quand le serveur l'ouvre ; phrases des refus d'accueil (pièce non validée, complément en cours) (pilote, 16/11) | message du pilote | PR ouverte (brouillon, `claude/debloquer-versement-ecran`) |
| LP-0 à LP-7 | La liste des personnes pour toute leur vie : phases, colonnes par vue, gestes par ligne et groupés, imprimables, élèves (directeur, 16/11) | `SPEC-LISTE-PERSONNES-2026-11-16.md` | LP-0 réponses retenues par le pilote (spéc. §9) ; LP-1 dans main (#544), installé ; LP-2 PR ouverte (#547) ; LP-3 à LP-7 pas commencé |
| BE-1e | Panier de demandes (serveur, écran, côté candidat) | à écrire ; touche la machine à états : cahier par le grand modèle | pas commencé |
| BE-1f | Grille des disponibilités, deux fuseaux, sens arabe | à écrire après BE-1d | pas commencé |
| BE-1g | Impression ; dispense d'entretien ; accueil d'un fondateur | à écrire ; touche la machine à états | dispense d’entretien : PR ouverte (#548) ; écran confié à BE-DOSSIER ; impression et accueil d’un fondateur : pas commencé |
## Lots ajoutés le 16/11 (après-midi et soir)

| Lot | Contenu | Statut |
| :--- | :--- | :--- |
| NOUVEAU-LISTE | Badge « Nouveau » côté serveur | dans main (#539), installé |
| VU-UNE-FOIS | « Déjà vu » mémorisé par compte | dans main (#541 serveur, #543 écran), installé |
| BADGE-NOUVEAU | Composant commun, file « Nouveaux » | dans main (#543) |
| RATTRAPAGE-PAIEMENT | 4 dossiers restés « versement impossible » après correction | dans main (#542), installé |
| GESTES-RAISON | Pourquoi un geste manque ; Accepter masqué sans versement possible ; flèches aux bords | dans main (#545) |
| COMPLEMENT-EN-COURS | La ligne dit si un complément est ouvert (serveur) | PR ouverte (#549) |
| CLORE-COMPLEMENT-VRAI | « Clore le complément » seulement s’il y en a un (écran) | PR ouverte (#550), après #549 installée |
| MOBILE-MONEY-GH-KE | Opérateurs Wise du Ghana et du Kenya | en cours (BE-S1) |
| PIECE-TYPE | Vrai type de la pièce (image ou PDF) | en cours (BE-S1, après le précédent) |
| DISPENSE-ECRAN, DEBLOQUER-VERSEMENT-ECRAN | Écrans des deux gestes serveur | en cours (BE-DOSSIER, après #550) |

## Vagues 2 à 5 (aucun ordre du directeur)

| Vague | Statut |
| :--- | :--- |
| 2. La mission (droits à la carte, associés invités, suspendre et rétablir) | pas commencé |
| 3. La liste (filtres enregistrés, écrire à une liste) | pas commencé |
| 4. Le Studio (après la messagerie refaite et après la vague 2) | pas commencé |
| 5. L'agent IA qui propose (après les vagues 2 et 3) | pas commencé |

## Le secrétaire IA (vision du directeur du 16/11, `SECRETAIRE-IA.md`)

| Lot | Contenu | Statut |
| :--- | :--- | :--- |
| SEC-0 | Les cinq compétences du secrétaire (`voix-directeur`, `repondre-rewayah`, `annoncer-rewayah`, `savoir-rewayah`, `agir-rewayah`) ; annonces WhatsApp reçues le 16/11 et analysées dans `SOURCE-ANNONCES-2026.md` | pas commencé |
| SEC-1 | Connecteur : messages et annonces en envoi direct (boîte, fil, écrire, annoncer, calendrier, alerter) | pas commencé |
| SEC-2 | Connecteur : dossiers (file, impression, listes, propositions) | pas commencé |
| SEC-3 | Connecteur : objectifs, check-listes, assignation, alertes, point du jour | pas commencé |
| SEC-4 | Connecteur : matching (besoins et ressources, classes proposées) | pas commencé |
| SEC-5 | Connecteur : état de l'application, chiffres, rapports | pas commencé |

## Journal

- 16/11 : trois agents lancés (BE-S1, BE-DOSSIER, BE-LISTE). Un quatrième agent du projet
  travaille déjà sur la messagerie (BULLES-MESSAGERIE) : le plafond de quatre est atteint.
- 16/11 : le directeur donne au coordinateur de ce chantier le droit de fusionner les PR de ses agents, « tant que ça ne met pas en conflit avec l'autre ».
- 16/11 : vision du secrétaire IA écrite (`SECRETAIRE-IA.md`) ; elle amende R3 de la stratégie.
- 16/11 : le directeur tranche : messages et annonces en envoi direct, sans aperçus ; le secrétaire propose aussi les fonctions et corrections à venir ; calendrier des annonces ; jouer le secrétaire sans code : pas maintenant.
- 16/11 : PR 505 (BE-S1) fusionnée par le coordinateur, CI verte. Le pilote signale que la migration porte BEGIN; et COMMIT; seuls sur une ligne (refusés par la page à coller) : retirés dans la PR 504.
- 16/11 : sur ordre du directeur (« installe la migration 505 »), `20261128100000_be_s1_lectures.sql` installée en production par `apply_migration` (version sans BEGIN ni COMMIT). Avant : les six ancres trouvées une fois chacune. Après, lu en production : `voisins_candidature` présente, cinq aides `private.be_*`, les trois fonctions retouchées, `anon` sans droit d'exécution. Non prouvé : l'écran (aucun n'appelle encore ces lectures).
- 16/11 : identité du secrétaire : Praxis, `#RA_PRAXIS` en italique ; le compte de l'administration prend la même marque (`SECRETAIRE-IA.md` §9 et §10).
- 16/11 : le directeur conteste la confirmation du versement candidat par candidat ; lu en production : 125 candidatures `a_verifier` avec un pays déjà `confirme`. Arbitrage : automatique si le pays est pris en charge, décision une fois par pays sinon (`CAHIER-BE-VERSEMENT.md`).
- 16/11 : directeur, sur les captures du dossier : le résumé doit être un tableau de synthèse (mots-clés, pas les phrases du candidat), « imagine lire ce paragraphe pour plus de 1 000 personnes » ; écrans pliables : penser aux deux états, ni chevauchement, ni débordement, ni page qui saute quand une rubrique s'ouvre. Transmis à BE-DOSSIER (PR 508). Les deux barres du haut de sa capture étaient deux captures mises côte à côte par le coordinateur, pas un doublon de l'application.
- 16/11 : le directeur autorise le coordinateur à installer **toutes les migrations nécessaires** à ce chantier (« je t'autorise de faire toutes les migrations nécessaires »). Chaque installation est vérifiée avant (ancres) et après (lecture en production), et notée ici.
- 16/11 : BE-VERSEMENT fusionné (#509) et installé en production (`be_versement_regle`, puis `be_versement_recalcul`). Lu après : plus aucune candidature en cours `a_verifier` ; 176 en examen avec un versement valide ; `paiement_non_disponible` passe de 53 à 51 (2 ramenés, avec l'avis au candidat).
- 16/11 : le directeur, sur la liste en production : sept blocs et quatre façons de filtrer avant le premier nom ; bandeau jaune à rendre fermable ; rangée « Sélectionner / Trier » cassée. Cahier BE-LISTE-2.
- 16/11 : un candidat ne trouve pas le Ghana. Vérifié : le pays existe ; la recherche ne lit que le nom dans la langue de l'interface (`motsCles` jamais rempli). Et le directeur demande l'attestation « 18 ans ou plus ». Cahier BE-PAYS-MAJEUR.
- 16/11 : le directeur, sur la PR 515 (pas encore en production) : filtres sur cinq lignes et recherche trop haute ; les files doivent tenir dans un menu déroulant. Et sur le dossier en production : page vide au bout (faute du coordinateur, qui avait accepté ce blanc), trop de replis, carte de profil voulue, heures mélangées en arabe. Cahier BE-DOSSIER-2 ; BE-LISTE-2 revu.
- 16/11 : le garde-fou refuse au coordinateur de relancer un job de CI ; un test du lundi matin (`scenarios_fac_f_relances_suspension.sql`) fait échouer « Migrations applicables » entre 06:50 et 08:00 UTC, signalé au pilote.
