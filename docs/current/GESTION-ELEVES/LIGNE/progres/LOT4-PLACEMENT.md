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
   part ; la clé est supprimée des trois fichiers de langue (voir plus bas, correction 5 du vérificateur).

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

## Corrections après le vérificateur indépendant (14/12, « non fusionnable » sur d626b664)

1. **Échec ou réussite** : `LocalFeedback` prend `echec:` (avis d'échec : icône d'échec, reste jusqu'à fermeture) et
   `surPlace:` (la salle garde son retour local : `salle/fiche_seance.dart`, `salle_seance/*`,
   `salle_enseignant/panneau_enseignant.dart`) ; un message persistant qui repasse à `null` retire son avis. Échecs
   marqués : cahier, fiche de séance, point de séance, enseignants, réserve (politique), politique KYC, pause de classe,
   partage, notifications push, cloche (« voir plus »), accès des agents, profil enseignant. Tests : quatre de plus dans
   le groupe `LOT 4 : un seul canal de message` de `pe_racine_test.dart`. **Incomplet : remplacé par la correction
   suivante** (le vérificateur a trouvé des échecs restés en réussite : lecture et fermeture d'une annonce dans la
   cloche, conflit du partage, aperçu familial, ressource, comptes).
2. **Avis entier et à sa place** : plus de `maxLines: 1` (le message passe à la ligne) ; la vue et les filtres de la
   page des demandes sont des repères (`RepereNavigationHaut`), l'avis se pose sous le plus bas d'entre eux. Test à 390.
   Reste vrai : à 390, l'avis flotte sur le haut de la première ligne de la liste (contenu, avec son menu « … ») tant
   qu'il est affiché ; le contrat interdit qu'il pousse le contenu.
3. **Le faux port suit le serveur** : la prise en charge change l'état de la ligne ; le filtre « À traiter » ne la
   garde pas, ses compteurs suivent. Test `apres la prise en charge, la ligne quitte « A traiter »`.
4. **La prise en charge reste écrite** après la contre-proposition, le placement ou la fermeture (« Contre-proposée ·
   Prise en charge par …, le … à …. »), dans la ligne et sur la page de la demande. Test.
5. Arabe : « الفصل », « لفتح الفصل », « تكفل به » ; « 1 enseignant libre » partout (phrase d'état du créneau
   comprise) ; point final de la phrase de prise en charge ; données des captures cohérentes (créneau de Yusuf à
   13:00 chez la famille, 19:00 à Paris, dans 02 et 04 ; aucun homme proposé à un créneau de filles) ; le projet
   envoie la minute (le moteur `enseignants_conseilles` ne lit encore que l'heure : à traiter côté lot 1) ; le menu
   « Prendre en charge » sans réponse dit « Résultat inconnu » et « Vérifier la demande » sur la ligne ; plus de trou
   quand « Précédent » n'existe pas (`BarrePrecedentSuivant(garderPlace: false)`) ; clé morte
   `cy.detail.priseNonConfirmee` supprimée.

## Corrections après la seconde vérification (14/12, « non fusionnable » sur 67d2bdd)

1. **La nature du message est obligatoire** (cause racine : `LocalFeedback` montait tout en réussite par défaut).
   `LocalFeedback(nature: …)` est un paramètre requis, sans valeur par défaut : `NatureAvis.reussite`, `echec` ou
   `information` (l'énumération existante de `avis_ephemere.dart`, réexportée). Le compilateur force chaque appel à la
   dire ; aucune comparaison de chaînes. Un écran dont le retour change de nature garde sa nature à côté du message
   (`RetourAvis` et `LocalFeedback.de`, ou un champ `_nature`). Tous les appels de `grep -rn "LocalFeedback(" lib`
   sont classés : échecs (annonces de classe, cloche : lecture, fermeture, « voir plus », fiche de séance, cahier,
   point de séance, enseignants, politique KYC) ; mixtes par nature (aperçu familial, partage de classe et ses
   feuilles, pause de classe, ressource, notifications push, comptes, accès des agents, profil enseignant,
   candidatures, inscriptions et dossier d'inscription, Studio « Enregistrer » : depuis la troisième vérification,
   voir le point 5) ; information neutre (mention de la démonstration, taille du mushaf, créneau d'entretien
   périmé, retours de la salle) ; réussites (le reste).
2. **Un avis qui reste part avec son écran** : un échec ou un message persistant est retiré quand son `LocalFeedback`
   disparaît (dispose), pas seulement quand le message repasse à `null` (cahier `if (_echecEnvoi)`, enseignants
   `if (echecLigne != null)`). Une réussite garde ses six secondes. La mention « Données fictives, aucun envoi. » de la
   démonstration est une information neutre (ni coche ni croix) et ne suit plus la personne hors de la page.
3. **Tests** : un par écran cité (annonces, cloche, partage, aperçu, ressource, comptes, démonstration), sous la
   couche des avis, qui vérifie l'icône d'échec (ou son absence pour l'information) ; un test du retrait au dispose
   dans `pe_racine_test.dart`.
4. Arabe : `cy.dossier.classes` dit « فصل / فصول ». « Enseignante de l'académie » (et « Candidate, … ») au féminin
   quand le genre est connu : celui du compte s'il est rendu (`genre`), sinon celui qu'impose un créneau de femmes ou
   de filles sans blocage de genre (`cy.dossier.dossiersFemme`). Le moteur ne rend pas encore le genre : pour une
   classe sans genre, la forme reste au masculin. Données de test : le créneau c1 compte 3 familles partout.
5. **Troisième vérification (14/12) : trois écrans montraient encore un échec avec la coche.** Corrigé à la racine,
   la nature voyage avec la phrase depuis celui qui sait ce que le serveur a rendu (`RetourAvis`) :
   * Studio « Enregistrer » : « non confirmé » est un échec, « ajouté » ou « retiré » une réussite
     (`studio_page.dart`, `panneau_partages.dart`) ;
   * Inscriptions, liste : `onFait` des panneaux groupés rend `RetourAvis` ; placer : `fait` réussite, `aucun_place`
     et `fait_partiel` (au moins un refus) échec ; écrire : un seul envoi non fait suffit pour un échec
     (`panneaux_groupes.dart`, `panneau_ecrire_groupe.dart`, `inscriptions_page.dart`, qui ne fixe plus de nature) ;
   * Dossier d'inscription : la décision prise ailleurs (`dejaTraitee`) et l'acceptation ou le placement partiels
     sont des échecs ; les gestes accomplis des réussites (`panneau_decision.dart`, `dossier_inscription_page.dart`) ;
   * en plus, trouvés par recherche : le rapport d'un lot de candidatures ou d'enseignants (« N candidatures
     traitées ») n'est une réussite que si le serveur n'a rien refusé et a traité au moins une ligne ; un lot rejoué
     est une information (`natureRapportLot`, `selection_lot.dart`, `candidatures_page.dart`, `enseignants_page.dart`).
   Un même message redit (deux échecs identiques de suite) se remontre : le retour est recréé (clé numérotée) dans
   le Studio, la liste et le dossier d'inscription ; la fiche d'une ressource efface son message au début de chaque
   geste. Tests : un par écran sous la couche des avis (`attendreAvisEchec`), qui échoue si l'échec repasse en
   réussite (vérifié en remettant la nature à `reussite` : les cinq tests tombent), et un test de `natureRapportLot`.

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
