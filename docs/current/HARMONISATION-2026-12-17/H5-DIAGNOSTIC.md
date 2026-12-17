# H5-H6 : diagnostic (temps 1), 17/12/2026

Cahier : `H5-H6-STUDIO-CONTEXTES.md`. Sources : le code de `main` au 17/12 (commit `7385d5c27`), la production en
lecture seule (`edge_logs`, `pg_proc`, `mission_*`). Aucun nom de personne n'est recopié ici.

## 0. Ce qui est faux, non prouvé ou bloqué, d'abord

- Le mot « Studio » du directeur ne désigne pas le même objet dans le code. Le Studio (`com_studio`) est l'atelier des
  communications de la direction ; l'espace de travail du collaborateur s'appelle « Bureau de la direction »
  (`t.compte.espaceBureau`). Ce lot garde ce nom (il est déjà écrit dans le cercle Compte) ; le renommer serait une
  décision de vocabulaire, non prise.
- Les refus du 17/12 cités par le cahier ne viennent pas d'un collaborateur : ils viennent du compte de la direction au
  premier facteur (`aal1`), avant la seconde étape (MFA-ADMIN). Voir §2.2. Ils ne relèvent pas de ce lot.
- La photo d'un candidat reste invisible au collaborateur (politique du stockage `photos`, réservée à la direction, au
  propriétaire et à la famille). L'ouvrir aux missions demande une décision du directeur.
- Toute la production est une PWA : le retour d'Android y est le retour du navigateur. C'est par lui que l'on sortait
  d'un espace sans le vouloir (§4).

## 1. Qui est un collaborateur, par où il entre, où il travaille, comment il revient

| Question | Réponse | Fichier ou objet |
| :--- | :--- | :--- |
| Qui | Un enseignant ou un comptable (son rôle ne change pas) qui porte des capacités de la direction (`mes_capacites`) ou une mission sur les candidatures (`mission_porteuse()`, gestes `lire`, `valider_piece`, `planifier_entretien`…). En production, une seule personne porte une mission active, un enseignant (16 gestes, périmètre « hommes », étapes vérifications et confirmée). | `lib/core/gestion_eleves/porte_bureau.dart` (`CapacitesDirection`, `capacitesBureauProvider`) ; `private.mission_*` |
| Invitation | `inviter_collaborateur_inscrit` (ou `inviter_collaborateur`), puis `mon_invitation_equipe` et `repondre_invitation_equipe` (bandeau de la Journée) ; une mission par `accorder_mission`. L'invité garde son compte et son rôle. | `lib/core/gestion_eleves/equipe_direction_supabase.dart`, `lib/features/admin_equipe_direction/bandeau_invitation_equipe.dart`, `lib/core/equipe/equipe_supabase.dart` |
| Porte d'entrée | Le cercle Compte, ligne « Bureau de la direction » (`entreeBureauDeLaDirection`), ou Compte, « Mon espace », ou l'icône ⇄ de l'en-tête (`RaccourciEspaces`), qui ouvre le même sélecteur. Les trois existaient. | `lib/core/router/app_router.dart` ; `lib/features/compte/espaces_compte.dart` |
| Espace vu | La coquille de la direction réduite à ses rubriques (`domainesDuBureau`), sans cloche, messages ni Studio ; première page : `premierePageBureau` (candidatures pour une mission). | `_CoquilleAdmin` dans `app_router.dart` |
| Retour à l'espace personnel | Cercle Compte, ligne « Mon espace enseignant » (`entreeMonEspace`). | `porte_bureau.dart` |

## 2. Ce qui ne se charge pas, appel par appel

### 2.1 La session d'un collaborateur (14/12/2026 vers 22 h UTC, `edge_logs`, sujet relié au rôle enseignant et à sa mission)

| Appel | Réponse | Nombre | Qui l'appelait | Cause | Correction |
| :--- | :--- | ---: | :--- | :--- | :--- |
| `photo_dossier_candidat` | 403 | 29 | En-tête du dossier, liste | Fonction et stockage réservés à la direction | Plus d'appel pour un collaborateur : l'en-tête montre les initiales (`CapaciteIndisponible`, jamais « Aucune photo », qui serait faux). L'ouverture aux missions : décision du directeur |
| `compteurs_gestion_eleves` | 403 | 11 | Coquille (compteurs de la barre latérale) | Lecture de la direction faite sans capacité | Plus d'appel sans `inscriptionsVoir`, `elevesVoir` ni `classesVoir` (`port_compteurs.dart`) |
| `signalements_ouverts_direction` | 400 | 11 | Coquille (`alertesUrgentesProvider`, la cloche) | Lecture de la direction ; la fonction refuse par un `RAISE` sans code (P0001, d'où 400) | Plus lue quand la coquille est réduite (la cloche y était déjà cachée) |
| `piece_dossier_candidat` | 403 | 5 | Dossier, rubrique pièce | Refus voulu : décision BE-2a, la pièce n'est jamais lisible par une mission (scénario 7 de `scenarios_be2a_mission.sql`) | Plus d'appel ; une phrase vraie à la place (`pieceDirection`) |
| `direction_praxis_propositions` | 403 | 5 | Dossier, blocs de Praxis | Travail de Praxis réservé à la direction | Plus d'appel, blocs non montrés |
| `direction_praxis_impressions` | 403 | 4 | Idem | Idem | Idem |
| `direction_praxis_rangements` | 403 | 2 | Idem | Idem | Idem |
| `historique_candidature` | 403 | 2 | Dossier, historique | **Refus à tort** : la fonction ne connaissait que la direction | Migration `20261217400000` : ouverte au porteur d'une mission qui peut `lire` ce dossier |
| `attentes_recrutement` | 403 | 2 | Liste des candidatures (attentes de l'équipe) | Lecture de la direction | Plus d'appel pour un collaborateur |
| `personnel_pour_entretien` | 403 | 1 | Planifier un entretien | **Refus à tort** : le geste `planifier_entretien` de la mission n'y était pas lu | Migration `20261217400000` : ouverte au geste `planifier_entretien` sur ce dossier |
| `accords_sorties` | 403 | 1 | Compte (`accordSortiesProposeProvider`) | Sonde d'une capacité de famille ; le refus est rendu comme « non proposé », sans erreur visible | Inchangé (une seule lecture, aucune relance) ; noté pour le lot du Compte |

Ont répondu 200 : `lister_candidatures`, `lire_candidature`, `voisins_candidature`, `lire_contact_candidature`,
`capacites_candidatures`, `options_paiement_confirmees`, `com_conversations_pour_objet`, `mes_capacites`,
`mon_invitation_equipe`. Les corps des fonctions de production sont identiques au dépôt (`md5(prosrc)` égal pour les onze
fonctions touchées ou lues).

Note hors lot : `lire_candidature` écrit `ouverte_par_equipe_le` à la première lecture (« regarder n'écrit jamais »,
CONTRAT-COMPORTEMENT règle 3). Signalé au pilote, non modifié.

### 2.2 Les refus du 17/12 cités par le cahier

`mon_horloge`, `ma_preference_theme`, `ma_langue_communication`, `ma_capacite_eleve`, `mon_nom_a_corriger`,
`accords_sorties`, `ma_situation_suppression`, `mes_coordonnees_versement` : sujet = le compte de la direction, jeton
`aal1`. `public.agent_pre_request` ne laisse passer au premier facteur que la lecture de `profiles` ; la coquille lance
ces lectures personnelles avant la seconde étape. Avant ce lot : onze appels chacun (relances) ; après : un. Le reste (ne
pas les lancer avant `aal2`) relève de MFA-ADMIN, hors zone. `horloge_classe` : un enseignant, lot H2. `mon_horloge` des
candidats en attente de pièce (16/12) : hors zone.

## 3. Les relances sans fin

| Où | Avant | Après |
| :--- | :--- | :--- |
| Toute l'application (`ProviderScope` de `racine_reelle.dart`) | Relance par défaut de Riverpod 3 : dix relances (200 ms doublées jusqu'à 6,4 s), **refus du serveur compris** ; un droit refusé partait onze fois et l'écran restait en chargement environ 30 s avant de dire l'échec | `relanceBornee` (`lib/core/widgets/bloc_asynchrone.dart`) : trois relances au plus (1 s, 3 s, 8 s, jeton `AppDelais.relancesAutomatiques`), aucune sur un refus définitif (droit, donnée, contrainte, garde, refus de l'API, `CapaciteIndisponible`) ; un jeton expiré (`PGRST3xx`) et une coupure du réseau restent relancés |
| `BlocAsynchrone` (composant commun) | « Réessayer » déjà borné à trois appuis (`reessaisMax`) | Inchangé |
| `entretiens_du_jour.dart` | `Timer.periodic` de 30 s | Ne fait que redessiner l'heure ; aucun appel. Inchangé |

Les providers qui déclarent leur propre `retry:` le gardent.

## 4. Les sorties accidentelles, rôle par rôle

Production = PWA : « Android » et « navigateur » y sont le même retour (l'historique du navigateur, reçu par
`didPushRouteInformation`). La colonne « Android natif » vaut pour une application installée hors navigateur.

| Rôle et contexte | Geste | Avant | Après | Fichier |
| :--- | :--- | :--- | :--- | :--- |
| Collaborateur, racine du bureau | Bouton retour de l'écran (téléphone) | Disque de retour affiché ; il menait à `/admin`, qui renvoyait à la même page : un bouton qui ne fait rien | Pas de disque à la racine | `app_router.dart` (`_CoquilleAdmin`, `aLaRacine`) |
| Collaborateur, racine du bureau | Android natif | Même boucle | Le système quitte, comme à toute racine | Idem (`BackButtonListener`) |
| Collaborateur, bureau | Navigateur / PWA Android | Revenait à `/enseignant/...` (l'espace d'où il venait) **sans le dire** | Refusé : l'adresse est remise, on reste dans le bureau | `lib/core/navigation/retour_ferme_feuille.dart` |
| Collaborateur, bureau | Compte | Ouvrait Compte dans la coquille de l'enseignant : changement d'espace silencieux | Compte s'ouvre dans le bureau ; « Mon espace » marque « Bureau » actif | `app_router.dart` (`_CoquilleSecondaire`), `espaces_compte.dart` |
| Collaborateur, espace enseignant | Navigateur / PWA Android | Revenait au bureau sans le dire | Refusé | `retour_ferme_feuille.dart` |
| Collaborateur | Geste iOS du bord, Échap | Rien (la coquille de la direction n'a pas de geste ; Échap ne ferme que feuilles et panneaux) | Inchangé | `app_router.dart`, `app_bottom_sheet.dart` |
| Enseignant (un seul espace) | Tous | Retour vers le parent, puis l'Accueil ; à l'Accueil, sortie | Inchangé ; l'espace est écrit sous le nom dans le pied de la barre latérale (1280 et plus) | `_CoquilleNavigation.avecRetour` |
| Tuteur, Accueil famille, enfant choisi (A2) | Navigateur / PWA Android | Revenait à `?eleve=A1` : **l'enfant changeait** sans toucher le sélecteur | Refusé : A2 reste ; changer d'enfant = toucher le sélecteur | `retour_ferme_feuille.dart` (`retourChangeDEnfant`), `accueil_famille_page.dart` |
| Tuteur, Accueil famille | Android natif, geste du bord | Sortie à l'Accueil, enfant gardé | Inchangé (prouvé par test) | `_CoquilleNavigation.avecRetour` |
| Adulte aussi tuteur, dans son espace d'élève | Navigateur / PWA Android | Revenait à l'Accueil famille **sans le dire** (la plainte du directeur) | Refusé ; le retour volontaire reste la carte « Revenir à l'accueil de la famille » | `retour_ferme_feuille.dart`, `accueil_adulte_page.dart` (`retourAccueilFamilleKey`) |
| Adulte aussi tuteur, espace d'élève | Android natif, geste du bord, Échap | La coquille de l'élève n'a pas d'écouteur : sortie de l'application à la racine | Inchangé | `app_router.dart` (`_CoquilleNavigation`, rôle élève) |

Un contexte se reconnaît à sa racine d'adresse : `/admin`, `/enseignant`, `/comptable`, `/controleur`, `/tuteur`, `/eleve`
(`racinesDesContextes`). Une page commune (`/compte`) garde le contexte d'où l'on est venu.
