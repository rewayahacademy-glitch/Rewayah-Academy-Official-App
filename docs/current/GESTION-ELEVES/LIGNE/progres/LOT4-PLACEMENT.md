# LOT 4 : demandes et placement, style B (14/12/2026)

Branche `claude/lot4-placement-1214`. Plan maître §2 (« Prise en charge par un bouton ; placer en 3 gestes ; chaque
créneau montre ses élèves, ses enseignants possibles, ce qui manque (4/5) ; les retours suivent CONTRAT-COMPORTEMENT
§2 (refonte de la PR #942) ») ; inventaire `INVENTAIRE-ACTIONS-2026-12-13.md`, lignes 29 à 35, 38 à 40, 50, 52, 66 à
69, 76 à 79, 87, 89. **Aucune migration.** Rien n'est prouvé en production.

## Ce qui est faux, non prouvé ou pas fait

1. **Rien n'est prouvé par le directeur en production.** Tests locaux seulement.
2. **« Placer en 3 gestes » n'est pas fait** : le tableau de placement élève par élève (ligne 31) et « où le placer »
   classé (ligne 29) ne sont pas touchés ; le placement d'un élève reste celui du dossier de l'élève (zone du lot 3-B,
   `lib/features/admin_eleves/*`, interdite à ce lot).
3. **Lignes NON FAITES**, chacune avec sa raison dans l'inventaire : 29, 30, 32, 33, 34, 38, 66, 67, 69, 76, 77, 78,
   79, 87, 89. Ligne 68 : existant (CY-S2), non retouché.
4. **Lignes à moitié** : 31 (dossier du créneau dans la page, pas de tableau de placement), 35 (élèves et enseignants
   ensemble par créneau, pas au placement d'un élève seul), 52 (un seul canal pour `LocalFeedback` et les pages des
   demandes ; les textes de retour en ligne des autres écrans restent : dossier de l'élève, page Classe, feuilles).
5. Ligne 50 : un créneau hors de la première page lue (plus de 50 créneaux) n'est pas retrouvé par `?creneau=` : la
   liste s'affiche sans dossier ouvert.
6. Au retour du dossier d'un créneau, la position de défilement de la liste n'est pas gardée.
7. Les candidats montrés dans le dossier du créneau n'ont aucun geste (« proposer la classe », « envoyer en
   entretien ») : aucun circuit d'accord de l'enseignant n'existe côté serveur (ligne 69).
8. Le texte `cy.detail.priseNonConfirmee` (« Elle sera refaite à la prochaine ouverture ») n'est plus affiché nulle
   part ; il est laissé dans les fichiers de langue (aucune suppression de clé dans ce lot).

## Corrections après relecture des captures par le pilote (14/12)

1. **Seuil** : le nombre vient du serveur seul. `demandes_par_creneau_direction`, `demande_creneau_direction`,
   `demandes_creneaux_direction` et `cy_verifier_seuil` lisent `public.app_config_int('groupe.minimum_lancement', 4)`
   (migration `20261213300200_lot1a_seuil_unique.sql`, lot 1-A) ; Flutter lit `seuil` tel quel (`GroupeCreneau`,
   aucun repli : 0 si absent). Les données de test étaient fausses (seuil 2) : elles sont au réglage réel
   (`seuilDeTest = 4`) ; la capture `lot4_05` montre « 2 sur 4 pour ouvrir » et « Il manque 2 demandes ».
2. **Attente** : une seule durée, celle du serveur (`attente_minutes = now() - created_at`, la même colonne que
   « Reçue »), affichée par `attenteEnMots` dans la file et la page. La contradiction venait des données de test
   (reçue le 28/11, attente 1 h ; 2 j dans la file) : elles calculent maintenant la réception depuis l'attente.
3. **Avis sous la navigation** : `RepereNavigationHaut` (dans `avis_flottant.dart`) mesure le bas de la
   sous-navigation des domaines (`SousNavigationDomaine`, toutes les pages qui la portent) ; l'avis se pose dessous
   tant qu'elle est à l'écran, toujours par-dessus le contenu, sans rien pousser, et remonte en haut quand la page a
   défilé. Il peut encore couvrir le haut du contenu de la page (les vues « Par créneau / Une par une » au téléphone).
4. **Enseignants en une phrase** : « 1 enseignant libre, 1 candidat à recevoir » (`phraseEnseignantsCreneau`) : la
   même dans la colonne de la liste, le dossier du créneau et la page d'une demande. La ligne de la liste ne dit que
   les enseignants libres : le nombre de candidats vient du moteur, lu seulement à l'ouverture du dossier (une
   lecture par ligne serait une lecture par créneau). « Libre » est le nombre du serveur
   (`enseignants_possibles`) ; la carte liste les enseignants que le moteur juge compatibles : les deux mesures
   peuvent différer en production.
5. « Résultat inconnu » ne suppose plus de cause côté service (« n'est pas encore confirmée »).

## Ce qui est fait (présent dans le code, testé localement)

| Ligne | Quoi | Où | Test |
| :--- | :--- | :--- | :--- |
| 40 | Ouvrir une demande n'écrit rien ; « Prendre en charge » est un bouton (le seul plein tant que la demande est à traiter) et une entrée du menu de la ligne ; refus : avis d'échec qui reste ; sans réponse : « Résultat inconnu » et « Vérifier » | `demande_creneau_page.dart`, `demandes_creneaux_page.dart` | `Prise en charge par un bouton` (5 tests), `LOT 4 : ouvrir une demande n'ecrit rien`, `LOT 4 : « Prendre en charge » du menu` |
| 40 | La vérité sur l'objet : « Prise en charge par <nom>, le <date> à <heure>. », la même dans la carte du créneau et dans la file | `libelles_demandes_creneaux.dart` `phraseEtatDemande` | `la demande prise montre qui la suit` |
| 39, 31, 35 | Dossier d'un créneau dans la page (maquette B) : phrase d'état, seuil et taille lus du serveur (réglages), ce qui manque en mots, ses élèves, ses enseignants possibles (`enseignants_conseilles`, candidats compris), Précédent / Suivant, retour ; lecture seule | `dossier_creneau.dart` (nouveau, autorisé) | groupe `Dossier d'un creneau (LOT 4, maquette B)` (11 tests) |
| 50 | « La classe peut ouvrir » ouvre le dossier de son créneau (`params.cle`) | `notifications_supabase.dart` `destinationDemandeCreneau` | `destination_creneaux_test.dart` |
| 52 | Un seul canal : réussite 6 s (suspendue au survol, au focus, onglet caché), croix, « Annuler » ; échec qui reste ; `LocalFeedback` monte dans l'avis quand la couche existe | `avis_ephemere.dart`, `avis_flottant.dart` (`PorteeAvis`), `local_feedback.dart`, `app_mouvement.dart` (`avisMaintien`) | groupe `LOT 4 : un seul canal de message` de `pe_racine_test.dart` (6 tests) |

## Réutilisé, rien recréé

`enseignants_conseilles` (lot 1) via `PortConseils` ; `AvisFlottant`, `CoucheAvis`, `avisEphemereProvider` ;
`AppCard`, `LigneCleValeur`, `LienFleche`, `BarrePrecedentSuivant`, `DisqueRetour`, `AvatarNom`, `EtatSysteme`,
`Skeleton`, `StatusPill`, `PileCartes` ; la feuille « Créer la classe » existante. PR #942 : relue, refondue (le canal
de l'avis porte la règle, `LocalFeedback` n'affiche plus rien sous la couche), non fusionnée telle quelle.

## Captures (vraies polices)

`docs/current/captures/E2E/LOT4-PLACEMENT/` : `lot4_01` vue par créneau, `lot4_02` dossier du créneau, `lot4_03` avis
après « Prendre en charge », `lot4_04` page d'une demande à traiter et son bouton, `lot4_05` un créneau en attente (2 sur 4) ; chacune à 390, 1280 et 1440.
Données fictives.
