# H11-SUITE : attente visible et gestes posés tout de suite, suite de H11 (18/12/2026)

Directeur, 18/12/2026 (`DIRECTEUR-2026-12-18-MATIN.md`) : « Il faut que tout soit fluide, rapide. […] Comme pour envoyer
un message, on voit directement le signe que le message a été envoyé, même si c'est travail en arrière-plan. […] Et les
états de chargement partout, il faut les ajouter. Ils existaient avant, mais tu en as supprimé quelques-uns. »
Règle 9 de `CLAUDE.md`, `DECISION-FLUIDITE-2026-11-07.md`. Suite des 102 gestes laissés par H11 (`H11-GESTES.md` §5).

Branche `claude/h11-suite`, PR #1001 (brouillon) vers `main`. **Aucune migration. Aucun fichier neuf sous `lib/`**
(le premier essai en créait un, `bascule_anticipee.dart`, refusé par la règle « corriger, pas recréer » : son code vit
maintenant dans `lib/core/fluidite/action_anticipee.dart`, à côté de l'outil qu'il branche).

## 0. D'abord : ce qui est faux, bloqué ou non prouvé

- **Rien n'est prouvé en production.** Tests de widgets, captures et outil d'inventaire seulement ; « fait » attend la
  preuve du directeur.
- **26 gestes restent sans attente reconnue, tous hors de ma zone** (§5) : la salle (15, dont 3 hors de `salle/` mais
  qui servent son état), la candidature (5), la paie et les finances (3), la page Élèves (1), le dossier d'une personne
  (1), le guide (1). Je ne les ai pas touchés.
- **Les « lignes de lien des dossiers de la direction »** que H11 citait (§5 de `H11-GESTES.md`) sont presque toutes dans
  `admin_personnes/dossier/`, zone de H4-BIS : non touchées. Ce qui était dans ma zone est fait (§2).
- **L'outil d'inventaire reste une heuristique.** Je l'ai affiné (§4) et j'ai ajouté une table de 16 gestes relus à la
  main, chacun avec sa raison : la table dit ce que j'ai vu, pas ce qu'une exécution prouve.
- **Deux réglages de la direction restent « attente visible » et non « posés tout de suite »** : la politique de revue
  des dossiers (décision Q32 écrite dans la page : « sans optimisme ») et le placement direct des familles (une règle des
  inscriptions de toutes les familles). Ce sont des gestes sensibles au sens de la décision du 07/11 (droits,
  inscriptions) ; je n'ai pas changé leur nature, seulement montré l'attente.
- **La page « Pauses » sur ordinateur** (capture `pause-large-*`) montre des cartes de mois de tailles inégales : c'est
  l'existant, hors de ce lot, à signaler au pilote.
- **Un test de la salle dépend de l'heure de la machine** (non corrigé, hors de ma zone) :
  `test/features/salle/fin_seance_salle_reduite_test.dart`, « second passage (2) », a été rouge sur la tête `a879ab50`
  (lot 3 de la CI, lancé à 05:34:10 UTC). Cause : `test/support/salle_chrono.dart`, ligne 94, fait commencer la séance à
  l'heure réelle moins 52 minutes quand le test ne donne pas `maintenant` ; quand la minute réelle vaut 34, la séance
  commence à « :42 » et le test, qui interdit tout « 42 » dans les libellés, lit « Séance pas encore commencée, début à
  04:42 ». Preuve sur `main`, sans mes changements : même échec avec l'heure fixée à 05:34 UTC, succès à 05:35. Correctif
  proposé au propriétaire de la salle : donner un `maintenant` fixe dans ce test, ou dans la fixture.

## 1. Ce qui change, en mots simples (pour la page du directeur)

- Les familles : « Annuler la pause » montre un petit cercle qui tourne tant que l'académie n'a pas répondu, et on ne
  peut pas l'envoyer deux fois. L'interrupteur de la caméra de l'élève et ceux des notifications changent au toucher,
  sans attendre ; si l'académie refuse ou si la connexion coupe, ils reviennent comme avant et une phrase en haut de
  l'écran dit pourquoi.
- La direction : répondre à une question de Praxis, placer un élève dans une classe, prendre en charge une demande,
  retirer une invitation ou un accès, demander un paiement, changer un réglage des inscriptions ou de la revue des
  dossiers, retirer une vignette ou annuler un dépôt de la Bibliothèque, « Afficher la suite » d'une liste : chacun
  montre maintenant qu'il attend, et ne part qu'une fois.
- À essayer : sur le téléphone d'une famille, annuler une pause et basculer la caméra d'un enfant ; côté direction,
  placer un élève depuis une demande de créneau et regarder la ligne pendant l'envoi.

## 2. La chaîne de chaque geste corrigé (règle 2, « un seul corps »)

Composants communs d'abord (`lib/core`, une fois) :

- `LienFleche.enCours` : l'anneau (`AttenteVivante`, celui d'`ActionPrincipale`) prend la place de la flèche, à sa
  taille ; le lien ne se presse plus ; l'attente est dite au lecteur d'écran.
- `BasculeAnticipee` et `phraseChangementNonConfirme` (dans `action_anticipee.dart`) : l'interrupteur et tout ce que
  l'écran construit avec sa valeur changent au toucher ; l'écriture part ensuite par `ActionAnticipee` ; un second
  toucher pendant l'envoi part à la fin de l'envoi en vol ; en échec, la valeur revient à la dernière confirmée et
  l'avis en haut dit la cause (connexion, indisponible, session expirée, refus, inconnue), même si l'écran a été quitté.
- `SettingRow.enCours` et `LigneRubrique.enCours` sur une ligne à interrupteur : l'anneau se pose devant
  l'interrupteur, qui garde la valeur relue (réglages sensibles) ; `SettingRow.enCours` sans interrupteur : l'anneau
  prend la place du chevron et la ligne ne se presse plus.

| Geste (qui) | Bouton | Écriture | État de l'objet | Ce que voient les autres | Où l'on reste |
| :- | :- | :- | :- | :- | :- |
| Annuler la pause (famille) | lien, anneau, un seul envoi | annulation de la pause | pause annulée, relue | la direction voit la pause annulée | page Pauses ; échec : avis en haut (refus nommé, ou cause) |
| Caméra pendant les séances (famille) | interrupteur et légende posés tout de suite | réglage caméra du profil | caméra permise ou non | l'élève a ou non le bouton caméra à sa prochaine entrée | page Caméra ; échec : revient, avis |
| Catégories de notifications (tous) | interrupteur posé tout de suite | réglage de la catégorie | catégorie active ou non | les notifications de cette catégorie arrivent ou non | page Notifications ; échec : revient, avis |
| Ma photo (tous) | « Choisir une photo » reste, anneau pendant l'envoi | photo du profil | nouvelle photo | les autres voient la photo | page Compte |
| Mes données (tous) | liens « Demander » et « Annuler la demande » avec anneau (sensible) | demande de suppression du compte | demande posée ou retirée | la direction voit la demande | page Mes données |
| Présentation dans « Mon espace » (élève) | ligne avec anneau | demande de présentation | demandée | l'académie la reçoit | page Accessibilité |
| Garder une publication (communauté) | posé tout de suite | enregistrement | gardée ou non | personne d'autre | publication ; échec : revient, avis |
| Garder un enregistrement (Studio) | posé tout de suite | enregistrement | gardé ou non | personne d'autre | Studio ; échec : revient, message |
| Marquer comme lu (Studio, Aujourd'hui) | posé tout de suite | lecture | lu | personne d'autre | Aujourd'hui ; échec : revient, avis |
| Lieux de prière (la personne qui règle son lieu) | poser, corriger, retirer : anneau, un seul geste à la fois | lieu de prière | lieu posé, corrigé, retiré | heures de prière de la classe | page Lieux |
| Règle de prière (direction) | feuille : anneau et « Enregistrement du choix en cours » | réglage de l'académie | règle changée | heures de toutes les classes | la feuille se ferme au succès |
| Répondre à Praxis (direction) | la ligne montre l'anneau et « Réponse en cours d'envoi à Praxis », « Répondre » disparaît pendant l'envoi | réponse | question répondue | Praxis revient vers la personne | bloc Questions ; message en haut du bloc |
| Placer dans la classe choisie (direction) | bouton ou lien avec anneau ; dans la liste, la ligne montre l'anneau et « Placement dans la classe en cours d'envoi » | inscription dans la classe | demande placée | la famille et l'enseignant voient l'élève dans la classe | demande ; avis en haut |
| Prendre en charge (direction, liste) | la ligne montre l'anneau et « Prise en charge en cours d'envoi » | prise en charge | « Prise en charge par … » | la famille sait que la direction étudie | liste ; avis en haut |
| Afficher la suite (demandes, partage, cahiers) | lien avec anneau | aucune (lecture) | — | — | même liste |
| Retirer un jeton d'agent, une clé de Praxis, une invitation (direction) | bouton avec anneau (sensible) | retrait | retiré | l'agent ou l'invité perd l'accès | même page |
| Demander le paiement (direction) | ligne avec anneau (argent) | demande de paiement | demandée | la famille reçoit la demande | fiche de l'élève |
| Placement direct des familles, revue des dossiers (direction) | anneau devant l'interrupteur, interrupteur inactif pendant l'envoi | règle de l'académie | règle changée, relue | toutes les familles, ou la file de revue | page Configuration |
| Nombre de courriels par jour aux candidats (direction) | lien avec anneau | réglage | changé | rythme des courriels | feuille Prévenir |
| Retirer la vignette, annuler un dépôt (Bibliothèque, direction) | lien ou bouton avec anneau | retrait, annulation | sans vignette, dépôt annulé | — | page d'ajout |
| Copie signée du contrat (enseignant) | lien avec anneau | aucune (adresse signée) | — | — | page Contrat |

## 3. Textes ajoutés (fr, en, ar ; `mots-rewayah` lu)

`commun.changementNonConfirme.{reseau, indisponible, session, refuse, autre}` (une phrase vraie par cause, « non
confirmé », jamais « connexion » pour un refus), `admin.praxis.questions.statutEnvoi`, `cy.ligne.priseEnvoi`,
`cy.ligne.placementEnvoi`, `priere.enregistrement`. Arabe : aucune chadda sur « رد », aucune espace avant « : ».

## 4. L'inventaire, avant et après

`python3 tool/inventaire_gestes.py --resume` (le même outil, affiné, lancé sur `main` puis sur la branche) :

| | gestes | a (attente) | b (tout de suite) | c (rien) | ? (à vérifier) |
| :- | -: | -: | -: | -: | -: |
| `main`, outil de H11 (H11-GESTES.md) | 343 | 218 | 11 | 58 | 56 |
| `main`, outil affiné (sans compter les gestes de cette branche) | 312 | 251 | 12 | 31 | 18 |
| `claude/h11-suite` | 309 | 269 | 14 | 19 | 7 |

Affinages de l'outil (H11-SUITE, tous écrits en tête de `tool/inventaire_gestes.py`) : les appels à l'appareil seul
(choisir un fichier ou une photo, le code de l'appareil, une permission, libérer le cache) ne comptent plus ;
`onError`, `onResume` et les relectures (`_charger*`, `_lire*`, `_relire*`) ne sont pas des gestes ; une feuille commune
qui attend elle-même (`FeuilleConfirmation`, `FeuilleGesteDirection`, `SectionRevisionEtape`, `FeuilleRegleEleve`,
`_FeuilleAction`) vaut a ; la fermeture `envoi:` d'`ActionAnticipee` vaut b ; `xxxEnCours:` et
`enCours: switch (...)` sont lus ; et la table `RELUS_A_LA_MAIN` (16 gestes, chacun avec sa raison).

Gestes « ? » de H11 vérifiés à la main et qui avaient déjà leur attente (rien recodé) : `feuille_absence_periode._avancer`
(aide `_faire`), `panneau_decision` ×4 (aide `_faire`), `reglage_partage._definir`, `reglages_classes._envoyer`,
`dossier_classe_sections._envoyer` ×3, `affecter_enseignant_classe._envoyer` (feuilles qui attendent),
`ligne_whatsapp_direction._ajouter` (`FeuilleConfirmation`), `supprimerComptes` (`onDebut`), `lot_candidatures._lire`
(squelette), `visionneuse_piece._charger`, `flux_mfa._charger`, `echanges_controleur._ouvrir` (états de chargement),
`detail_ressource._liberer` (cache de l'appareil), `appareils_eleve._retirer`, `appairage._demarrer`, `cahier._ajuster`,
`sourates_retirables._retirer`, `fiche_page._deposerVignette`, `publication_page._publier`, `programmes_page` ×2,
`carte_feedback_seance._repondre` (déjà posé tout de suite), les choix de fichiers et de photos (appareil seul).

## 5. Ce qui reste, et pourquoi (hors de ma zone : listé, rien touché)

| Fichier:ligne | Geste | Zone, raison |
| :- | :- | :- |
| `salle/salle_page.dart` 1215, 1755, 1789, 1838, 1892, 3069, 3303, 3337, 3365, 3465, 3484 ; `salle/avant_salle.dart:513` | entrer, gestes de séance, réciter, réadmettre, pause, présenter, cacher, ranger, tourner la page, écouter le son | `salle/**` interdite (H4-BIS) ; commandes en direct dont la forme se décide avec le lot de la salle |
| `salle_enseignant/panneau_enseignant.dart:152, 182` ; `salle_seance/ecriture_seance.dart:144` | présenter une page ou un verset, annuler un trait | hors de `salle/` mais nourrissent l'état de `salle_page.dart` (`presentateurCoranProvider`, historique d'écriture) : à faire avec le lot de la salle ; le panneau garde déjà un geste à la fois (commandes inactives), sans anneau |
| `candidature/lettre/interactions_guide.dart:58, 233` ; `candidature/majorite_etape.dart:90` ; `candidature/pays_versement_portail.dart:250` ; `candidature/ville_etape.dart:50` | commenter le guide, déclarer la majorité, pays de versement, ville | `candidature/**` interdite (H4-BIS) |
| `admin_finance/reserve_delegation/*` ×2 ; `comptable/paiements/autres_revenus_paie.dart:238` | enregistrer une politique de réserve, annuler un revenu | zone de la paie (H13) |
| `admin_eleves/eleves_page.dart:1661` | retirer une vue | `admin_eleves/**` interdite |
| `admin_personnes/dossier/corrections_eleve_dossier.dart:590` | relancer | `admin_personnes/dossier/**` interdite |
| `admin_guide/commentaires_guide_page.dart:323` | répondre à un commentaire | `admin_guide/**` interdite |

## 6. Captures R3 (vraies polices)

`docs/current/captures/E2E/h11-suite/`, téléphone 390×844 et ordinateur 1440×900 (`test/capture/h11_suite_capture_test.dart`,
`CAPTURE_DIR=docs/current/captures/E2E/h11-suite flutter test --no-pub test/capture/h11_suite_capture_test.dart`) :

- `pause-*-1-repos`, `pause-*-2-attente` : « Annuler la pause de février 2027 », puis l'anneau à la place de la flèche ;
- `camera-*-1-repos`, `camera-*-2-pose-tout-de-suite`, `camera-*-3-revenu-apres-echec` : l'interrupteur et sa légende
  posés avant la réponse, puis revenus après un refus, l'avis en haut disant la cause.

## 7. Vérifications lancées

`dart run slang`, `dart run build_runner build --delete-conflicting-outputs` (aucune divergence), `dart analyze
--fatal-infos` (aucun problème), `verifier_jetons`, `verifier_branchement` (aucun fichier neuf sous `lib/`),
`verifier_conversations`, `trier_libelles_sources --verifier`, `verifier_revue` (règles de la CI) ; tests des écrans
touchés, des composants (`lien_fleche_attente`, `bascule_anticipee`, `attente_reglage_sensible`, `ligne_rubrique_attente`)
et tests de langue (`test/i18n`, `ar_*`, `com_rc7_lot_l_arabe`). Dernière série locale : 1 854 tests des écrans touchés,
des composants partagés, de la garde d'interface et des langues, tous verts ; 54 tests des composants d'attente, verts.
Résultats de la CI dans le compte rendu de la PR.
