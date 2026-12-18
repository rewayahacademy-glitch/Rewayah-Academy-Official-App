# H14 : redemander au bon moment, la ligne du Compte, les candidats, le QR code sur ordinateur

Lot H14 (« les notifications atteignent les gens »), la PR qui suit H14-A (#1007, les iPhone), H14-B (#1008, la page
`/installer`) et H14-C (#1009, les liens). Ordre du pilote du 18/12/2026 : « redemander au bon moment, avec une phrase
qui dit pourquoi » ; « une ligne du Compte, Notifications sur ce téléphone, avec Activer » ; « les candidats reçoivent
le push de leur seul dossier ». Ajout du pilote du même jour : « Sur ordinateur, `/installer` montre un code QR du lien
d'installation, au-dessus du lien en texte, qui reste » ; « sur l'accueil du candidat seulement, garde une ligne
discrète « Installer l'application sur votre téléphone » qui ouvre /installer ».

## 0. Ce qui est faux, bloqué ou non prouvé, d'abord

- **Rien n'est prouvé en production.** La preuve est le directeur qui reçoit la question au bon moment, la ligne du
  Compte, et une notification de candidat sur un vrai appareil.
- **Les candidats ne reçoivent rien tant que la migration `20261218800100_h14_push_candidats_moments.sql` n'est pas
  installée** (le pilote l'installe ; DROP 0, DELETE 0, TRUNCATE 0). Sans elle, le serveur ne rend ni `moments` ni
  `candidat` : l'application ne pose que la question de la première connexion (le comportement d'avant), et un
  candidat reste refusé.
- **La migration vérifie le corps de production de cinq fonctions** (empreintes lues le 18/12) : si un autre lot les a
  changées depuis, elle s'arrête sans rien écrire et le dit ; il faut alors la reprendre sur le corps du jour.
- **Le scénario `supabase/tests/scenarios_h14_push.sql` n'est pas dans `ci.yml`** (`.github/` est interdit à
  l'agent) : il se rejoue par la pile locale (28 cas réussis le 18/12).
- **Les libellés d'iOS 26 de la phrase « Réglages, Notifications, Rewayah, puis Autoriser les notifications » ne sont
  pas vérifiés sur un appareil.**
- **Les iPhone ne reçoivent toujours rien tant que le sujet du jeton (H14-A, §2.4 de `H14-PUSH.md`) n'est pas
  vérifié** : ce lot fait poser la question, il ne répare pas Apple.
- **Le QR code n'a pas été scanné par un vrai téléphone** : il est rendu par la même bibliothèque et les mêmes
  couleurs que le QR d'appairage, lu en production ; seul un essai du directeur le prouve.

## 1. La chaîne du geste (règle 2)

### 1.1 Les moments de la question

| Maillon | Ce qui se passe | Où |
| :--- | :--- | :--- |
| Le serveur dit le moment | `push_mes_reglages` rend `moments` : `equipe` (enseignant actif, pièce approuvée : il reçoit les alertes de remplacement), `premiere_classe` (enseignant qui a une classe en cours), `classe_enfant` (famille dont un enfant a une classe en cours), `classe` (élève adulte dans une classe en cours), `candidature` (candidat enseignant) ; et `candidat` | migration `20261218800100` |
| L'application lit | Au démarrage, puis au retour au premier plan (au plus toutes les 10 minutes) ; jamais sur un appareil sans push | `veilleInvitationPushProvider`, `InvitationPush.verifier`, `reverifier` |
| Le moment en attente | La première connexion, plus chaque moment du serveur pas encore répondu **sur cet appareil et pour cette forme** ; on retient la réponse, jamais l'affichage (regarder n'écrit rien) | `formesRepondues`, mémoire de l'appareil `rewayah.notifications.invitation.<moment>` |
| La phrase | La plus précise : classe d'un enfant, classe d'un élève, première classe, équipe de remplacement, candidature, sinon la première connexion. Exemple : « Votre enfant a sa classe : si une séance est annulée, déplacée ou confiée à un remplaçant, vous le savez sur cet appareil, même application fermée. » | `push1.invitation.moments.*` |
| La forme | Appareil prêt : « Activer » (la demande du système part au geste) et « Plus tard ». iPhone ou iPad hors de l'écran d'accueil : « Installer l'application » ouvre `/installer` (les gestes de Safari d'abord). Notifications refusées : « Les notifications sont bloquées » et une phrase pour les rouvrir (iPhone : Réglages, Notifications, Rewayah ; ailleurs : l'icône à côté de l'adresse du site), « Compris » | `BandeauInvitationPush`, `FormeInvitationPush` |
| Une fois | Une réponse (Activer, Plus tard, Compris, Installer) couvre tous les moments en attente pour cette forme ; un nouveau moment (l'enfant a sa classe, l'enseignant entre dans l'équipe) repose la question une fois ; jamais en boucle | `_retenir` |
| Où elle ne vient pas | Dans la salle (`/salle`) et sur `/installer` | `BandeauInvitationPush.pageSansInvitation` |
| Activée | L'avis en haut ; l'appareil est abonné (`push_inscrire`) ; la question ne revient plus | `InvitationPush.activer` |
| Refusée par le système | La forme « bloquée » est retenue avec « Activer » : on ne la repose pas aussitôt | idem |
| Déconnexion | Un appareil abonné oublie ses réponses (la personne suivante a sa question) | `desactiverPushSiPossible`, `oublierInvitationsPush` |
| Chrome et Edge | **Plus aucune demande au chargement** : avant, la page abonnait l'appareil sans geste (règle 3) | `InvitationPush.verifier` |

### 1.2 La ligne du Compte

| Maillon | Ce qui se passe | Où |
| :--- | :--- | :--- |
| Où | Compte de l'élève adulte, de la famille, de l'enseignant, et Réglages du candidat (onglet Académie), sous « Notifications » | `ligneAppareilPushCompte`, `GroupePreferences.notificationsAppareil` |
| Libellé | « Notifications sur ce téléphone », « sur cette tablette » ou « sur cet ordinateur » ; icône de l'appareil | `push1.ligne.*` |
| Pas encore activées | Valeur « Activer » ; le toucher ouvre la demande du système, la ligne montre son anneau d'attente jusqu'à la réponse (règle 9), puis l'avis en haut | `_activerDepuisCompte`, `gestesPushCompteProvider` |
| Activées | « Activées » ; ouvre les réglages des notifications | `ouvrirReglagesPush` |
| iPhone hors de l'écran d'accueil | « Installer » ; ouvre `/installer` | `Routes.installer` |
| Refusées | « Les rouvrir » ; ouvre les réglages (la phrase de l'appareil y dit comment) | idem |
| Absente | Compte sans push (enfant), appareil sans push, lecture en cours | `null` |

### 1.3 Les candidats (serveur)

`private.push_compte_autorise` ne change pas ; `push_peut_s_abonner` laisse un candidat enseignant (`pending_kyc`)
s'abonner, `push_destinataire_autorise` ne lui pousse que les événements de son dossier (retenu pour un entretien,
refusée, en pause, entretien réservé, rappel, tenu, à replanifier, essai). Les quatre événements d'entretien passent de
la catégorie « classes » à « admissions » (Demandes et dossiers), la seule que le candidat voit et peut couper.

### 1.4 Le QR code sur ordinateur et la ligne du candidat

| Maillon | Ce qui se passe | Où |
| :--- | :--- | :--- |
| Ligne du candidat | Sur ordinateur, dans le dossier, au même endroit qu'au téléphone : « Installer l'application sur votre téléphone ». Famille, élève, enseignant : rien de plus sur ordinateur | `LienInstallerApplication(aussiSurOrdinateur: true)` dans `OngletDossier` |
| `/installer` sur ordinateur | Dans tous les états lus : « Visez ce code avec l'appareil photo de votre téléphone. », le QR code (noir sur blanc dans les deux thèmes, 200 points, marge de quatre modules, filet du thème ; lu par sa phrase au lecteur d'écran), « Ou ouvrez ce lien sur votre téléphone : » et le lien en texte, qui reste | `_VersLeTelephone`, `_QrInstallation` |
| Puis l'ordinateur | Chrome, Edge : « Installer sur cet ordinateur », seul bouton plein, en bas ; autre navigateur : rien de nécessaire ; application de l'ordinateur : « installée sur cet ordinateur » | `_SurOrdinateur` |
| Au téléphone | Aucun QR code (on ne vise pas son propre écran) | `versTelephone` |

## 2. Fichiers

- Serveur : `supabase/migrations/20261218800100_h14_push_candidats_moments.sql`, `supabase/tests/scenarios_h14_push.sql`.
- `lib/core/push/port_push.dart` (`MomentPush`), `push_supabase.dart`, `reglages_push.dart`, `invitation_push.dart`,
  `bandeau_invitation_push.dart` ; `lib/app.dart`.
- `lib/features/compte/lignes_compte.dart`, `compte_page.dart`, `compte_tuteur_page.dart`,
  `lib/core/widgets/groupe_preferences.dart`, `lib/features/profil_enseignant/profil_enseignant_page.dart`,
  `lib/features/candidature/onglet_academie.dart`.
- `lib/features/installer/installer_page.dart` (QR code, ligne du candidat), `lib/features/candidature/onglet_dossier.dart`.
- Textes `push1.invitation.*`, `push1.ligne.*`, `installer.qr.*`, `installer.*Ordinateur` (fr, en, ar) ; sources dans
  `tool/libelles_sources.json`.
- Tests : `test/features/notifications/h14_moments_test.dart`, `push1_reglages_test.dart`,
  `test/features/installer/installer_page_test.dart`, `lien_installer_test.dart`,
  `test/features/candidature/accueil_candidat_test.dart`.
- Captures : `docs/current/captures/E2E/h14-moments/` (la question, la ligne du Compte),
  `h14-installer/` (08, 09, 14 à 18 : le QR code), `h14-liens/` (02, candidat sur ordinateur).

## 3. Ce que le directeur essaie après la fusion et l'installation de la migration

1. Avec le compte d'une famille dont l'enfant a une classe, sur un téléphone : une petite fenêtre explique pourquoi
   recevoir les notifications ; « Activer », puis plus jamais cette question sur ce téléphone.
2. Dans « Mon compte » : la ligne « Notifications sur ce téléphone » dit « Activer » ou « Activées ».
3. Avec un compte de candidat : la même fenêtre parle du dossier ; après « Activer », une notification d'essai arrive.
4. Sur l'ordinateur, dans le dossier d'un candidat : « Installer l'application sur votre téléphone » ouvre une page avec
   un code carré ; le viser avec l'appareil photo de l'iPhone ouvre la page dans Safari.

## 4. Installation de la migration (le pilote)

- Fichier : `supabase/migrations/20261218800100_h14_push_candidats_moments.sql`. Mots d'effacement : DROP 0, DELETE 0,
  TRUNCATE 0. Prérequis : H4-BIS (destination `/attente`) et H14-A (`push_essai`), installées.
- Empreintes du préflight relues en production le 18/12 (lecture seule) : les cinq corps sont ceux attendus
  (`push_inscrire`, `push_mes_reglages`, `push_regler_categorie`, `private.push_depuis_notification`, `push_essai`) ;
  aucune des trois fonctions nouvelles n'existe encore.
- Écritures sur des lignes existantes : `private.push_evenements` reçoit la colonne `candidat` (faux par défaut) ;
  l'`INSERT … ON CONFLICT DO UPDATE` met `candidat` à vrai sur quatre lignes existantes (`retenu_entretien`,
  `candidature_refusee`, `candidature_en_pause`, `push_essai` : catégorie et étiquette inchangées) et ajoute quatre
  lignes (`entretien_reserve`, `entretien_rappel`, `entretien_tenu`, `entretien_a_replanifier`, catégorie
  « admissions », jusque-là « classes » par défaut). Aucune donnée de personne n'est écrite.
- Ne touche ni ne lit `courriel_enfiler`, `courriel_depuis_notification`, `courriels.modeles_jamais` ni
  `private.notification_courriel` ; `private.push_depuis_notification` et `push_essai` écrivent dans `push_sortants`,
  comme avant (seule la garde du destinataire change).
