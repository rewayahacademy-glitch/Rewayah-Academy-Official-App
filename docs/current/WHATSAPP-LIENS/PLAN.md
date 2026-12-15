# WHATSAPP-LIENS : plan (15/12/2026)

Commande du directeur, relayée par le pilote le 15/12/2026 : les fonctions gratuites de WhatsApp, **sans l'API de
Meta**. Quatre parties commandées : (1) le message prêt à envoyer, au choix parmi quelques modèles ; (2) le bouton
WhatsApp sur les écrans où il manque ; (3) le lien du groupe WhatsApp de chaque classe ; (5) la trace « Contacté par
WhatsApp » dans le dossier. **La partie 4 n'est pas dans la commande : rien n'est prévu pour elle.**

Ce document est un plan. **Aucune ligne de code n'est écrite avant que le directeur ait validé les textes du §7 et
répondu aux questions du §8.** Tous les noms, numéros et classes cités sont fictifs.

## 0. Ce qui est faux, bloqué ou non prouvé, d'abord

1. **Le lien du groupe WhatsApp de la classe (partie 3) contredit trois décisions écrites.** Il faut que le directeur
   tranche avant tout code (question Q2) :
   - C1 bis (`GESTION-ELEVES/DECISIONS-ARBITREES-2026-11-28.md`, l. 81) : « empêcher l'échange de numéros entre
     enseignants ou membres de la direction et les familles ». Dans un groupe WhatsApp ordinaire, chaque membre voit le
     numéro de tous les autres : l'enseignant, s'il est dans le groupe, a le numéro de toutes les familles, et chaque
     famille celui des autres familles.
   - 16/11 (`BUREAU-EQUIPE/LIRE_D_ABORD.md`, l. 24) : « tout le travail de l'équipe se regroupe dans l'application, pas
     sur WhatsApp » (la règle vise l'équipe ; elle dit l'intention).
   - La Classe a déjà sa conversation dans l'application (`EntreeMessagesContexte`, type `classe`, posée sur
     `classe_tuteur_page.dart` et `ma_classe_adulte_page.dart`) et ses annonces (`AnnoncesDeClasse`). Un groupe
     WhatsApp en fait un second canal, hors du filtre antifuite et hors des archives que la direction lit sur litige
     (C1 amendé).
2. **« Contacté par WhatsApp » ne peut pas être une vérité prouvée.** Sans l'API de Meta, l'application ouvre WhatsApp
   avec le texte ; elle ne sait jamais si le message est parti. Écrire « Contacté » au toucher du bouton serait écrire
   une chose peut-être fausse sur l'objet. Le §3 propose où écrire la trace ; le directeur choisit (Q1).
3. **Les migrations dont ce lot dépend ne sont pas prouvées installées.** `20261214500000_lot5a_famille_whatsapp.sql`
   (`whatsapp_fiche_direction`, `noter_contact_eleve`) est dite « NON INSTALLÉE » au registre (ligne LOT 5A du 14/12) ;
   `20261214600000_manques_gestes_relance.sql` (`relance_manques_eleve`) aussi n'a aucune preuve d'installation dans le
   dépôt. Le pilote le vérifie avant la première PR de ce lot.
4. **L'ouvreur actuel impose WhatsApp Business sur Android** (`paquetWhatsappBusiness`, `whatsapp_direction.dart`) : juste
   pour la direction, faux pour une famille. Le lien du groupe côté famille ne passe donc **pas** par
   `ouvreurWhatsappProvider` tel qu'il est (partie 3).
5. **« Rattraper ce cours » n'existe pas encore dans l'application** (aucune clé i18n) : le modèle « Absence » n'en
   parle pas.
6. **Mots** : « Rejoindre » est le verbe décidé pour entrer dans une séance, et « groupe » est interdit pour dire
   Classe (`mots-rewayah` §2). Le libellé demandé, « Rejoindre le groupe de la classe », croise les deux ; une
   proposition est faite au §5.1 et soumise au directeur (Q11).

## 1. Inventaire de ce qui existe (à réutiliser, jamais à recréer)

Relevé sur `main` `e716ab9c3` (15/12/2026).

### 1.1 Côté écran

| Élément | Chemin | Ce qu'il fait | Réutilisation |
| :--- | :--- | :--- | :--- |
| `lienWhatsapp(numero)` | `lib/core/admin/whatsapp_direction.dart` | `https://wa.me/<chiffres>` | Gardé ; reçoit un texte facultatif (`?text=`) |
| `lienOuvertureWhatsapp(numero, systeme)` | même fichier | Android : `intent://send/?phone=…` vers WhatsApp Business, repli wa.me ; iOS : wa.me ; ordinateur : `web.whatsapp.com/send?phone=…` | Gardé ; reçoit un texte facultatif (`&text=` dans les trois formes). Aucune seconde fonction |
| `ouvreurWhatsappProvider` (`OuvreurWhatsapp`) | même fichier | L'ouvreur unique de la direction ; copie le lien si rien ne s'ouvre | Gardé ; sa signature prend un texte facultatif. Tous les appels actuels restent valides |
| `systemeAppareilProvider`, `systemeDeLAgent` | même fichier | Android, iOS ou ordinateur | Gardés |
| `PortWhatsappDirection`, `whatsappDirectionProvider`, `FicheWhatsapp` | même fichier | Lecture `whatsapp_fiche_direction` : numéro, faits sur l'objet, `peutDemander`, `peutAjouter`, raison | Gardés ; la fiche reçoit le dernier contact noté (partie 5) |
| `LigneWhatsappDirection` | `lib/features/admin_admissions/ligne_whatsapp_direction.dart` | **Le** composant WhatsApp de la direction : numéro, « Ouvrir WhatsApp », phrase sur l'objet, « Demander le numéro », « Ajouter / Corriger le numéro », cinq états | Gardé ; reçoit « Écrire avec un modèle » (partie 1) et la phrase du dernier contact (partie 5). Posé aujourd'hui dans : `reponses_admission.dart:146`, `demande_creneau_page.dart:525`, `famille_page.dart:415`, `panneau_decision.dart:553`, `dossier/tete_dossier.dart:462`, `fiche_eleve_direction_page.dart:648`. Aucun de ces emplacements ne bouge |
| `BoutonWhatsappDossier` | `lib/features/admin_candidature/blocs_candidature.dart:1160` | WHATSAPP-ENSEIGNANT : le bouton de la tête de la fiche d'un enseignant ; numéro lu au toucher (`lire_contact_candidature`, journalisé) | Gardé tel quel ; modèle à suivre pour une entrée de menu de liste (lecture au toucher, rien à l'ouverture) |
| `LigneWhatsappFamille`, `monWhatsappProvider`, `PortWhatsappFamille` | `lib/features/accueil_famille/ligne_whatsapp_famille.dart`, `lib/core/dossier/whatsapp_famille.dart` | La famille donne ou corrige son numéro | Hors de ce lot |
| `ChampWhatsapp` | `lib/features/inscription/etapes/champ_whatsapp.dart` | Le champ du numéro (longueur par pays) | Hors de ce lot |
| `SectionNotesDossier` (« Un contact hors de l'application ») | `lib/features/admin_personnes/dossier/section_notes_dossier.dart` | Saisie d'un contact (canal `whatsapp` compris) ; liste « WhatsApp, le … » | Gardée ; la trace de la partie 5 y apparaît sans second affichage |
| `SectionJournalDossier` | `lib/features/admin_personnes/dossier/section_journal_dossier.dart` | Le journal des gestes (`journal_gestes`), libellé « Contact noté » pour `noter_contact_eleve` | Gardé ; la trace y figure déjà par le geste réutilisé |
| `RelancerFamille` | `lib/features/admin_personnes/dossier/tete_dossier.dart` | « Relancer la famille » pour ce qui manque (dans l'application) | Gardé ; le modèle « Documents » lit la même liste de manques |
| Menus des listes (`MenuActions`, `EntreeAction`) | `admin_eleves/eleves_page.dart:1161` (« Supprimer ce compte » seul), `admin_classes/classes_page.dart:1068` (« Ouvrir » + gestes de classe), `admin_demandes_creneaux/demandes_creneaux_page.dart:988` (Voir, Dossier, Prendre en charge, Placer…) | Une action par ligne, menu à trois points | La partie 2 y ajoute une entrée, **à la fin** du menu, sans déplacer les autres |
| Filtre « Paiement en retard » | `admin_eleves/eleves_page.dart:770-780` (signal `paiement_retard`) | Les paiements en retard se lisent dans la liste Élèves filtrée | C'est l'écran « paiements en retard » de la partie 2 : aucune page neuve |
| `EntreeMessagesContexte` (classe) | `classe_tuteur/classe_tuteur_page.dart:251`, `ma_classe_adulte/ma_classe_adulte_page.dart:324` | La conversation de la Classe | Repère de placement du lien du groupe (partie 3), juste dessous |
| `AvisEphemere` (`avisEphemereProvider`) | `lib/core/fraicheur/avis_ephemere.dart` | L'avis en haut, seul canal de message | Gardé |
| `FeuilleConfirmation`, `AppBottomSheet` | `admin_personnes/dossier/feuille_confirmation.dart`, `core/widgets/app_bottom_sheet.dart` | Les feuilles | La feuille des modèles est une `AppBottomSheet` ; aucun composant de feuille neuf |
| `dateHeureDuGeste` | `lib/core/i18n/dates_appareil.dart` | « le 15 déc. à 10 h 20 » | Gardé pour la phrase de la trace |

### 1.2 Côté serveur

| Élément | Migration | Ce qu'il fait | Réutilisation |
| :--- | :--- | :--- | :--- |
| `whatsapp_famille_direction(candidature, profil)` | `20261201018500`, garde `20261210130000` | Le numéro, lecture tracée ; `eleves.voir_contact` ou `inscriptions.contacter` | Garde de référence |
| `whatsapp_fiche_direction(candidature, profil)` | `20261214500000` | La lecture du composant unique ; faits lus au journal | Remplacée une fois, avec empreinte md5 (partie 5), pour rendre le dernier contact |
| `demander_whatsapp_famille`, `ajouter_whatsapp_famille` | `20261214500000` | Les deux gestes du numéro | Inchangés |
| `noter_contact_eleve(eleve, canal, texte, contact_le, cle)` et `private.notes_eleve.contact_canal`, `contact_le` | `20261214500000` | Un contact hors de l'application devient une note interne (canal, moment), journal `ge_conclure` | **C'est la trace de la partie 5.** Aucune table neuve pour elle |
| `relance_manques_eleve(eleve)` | `20261214600000`, `20261214800000` | Ce qui manque et que la famille peut donner (`photo`, `dossier`) | Source du modèle « Documents » |
| `private.fac_traiter_relances`, journal `relances_paiement`, `acces_du_foyer()` | `20261018170000` | Les relances automatiques J-7, J-3, J-1, la suspension au jour de la politique | Source du modèle « Paiement » (mois, jour de suspension) ; le modèle ne remplace pas ces relances |
| `public.etat_presence`, `presence_seance_v` | `0007`, `0033`… | L'état `absente` d'un élève à une séance | Source du modèle « Absence » ; seul `absente` compte, jamais une présence pas encore connue (invariant J3) |
| `dossier_classe`, `regler_classe` (capacité `classes.gerer`) | `20261210200100`, `20261210201200` | Le dossier et les réglages d'une classe (`public.groupes`) | Modèle du geste neuf de la partie 3 ; `regler_classe` n'est pas modifié |
| `consigner_prevenu_candidat` | `20261022000600` | Précédent : la direction consigne qu'un candidat a été prévenu par WhatsApp, après l'envoi, canal `whatsapp`, date non future, « le module n'envoie jamais » | Précédent de la règle de la partie 5 (option A) |
| `profiles.langue_communication`, `profiles.timezone`, `households.timezone` | `20261023140000`… | La langue et le fuseau de la personne | Langue et heure du message |
| `private.ge_ouvrir`, `ge_conclure`, `ge_refuser`, `ge_verrouiller`, `gestes_catalogue` | socle GE | Le socle de tout geste (clé d'idempotence, journal, refus nommés) | Tous les gestes neufs y passent |

### 1.3 Ce qui n'existe pas

- **Aucun lien de groupe WhatsApp de classe**, nulle part (recherche de `chat.whatsapp`, `lien_groupe`, `groupe_whatsapp`,
  `lienGroupe` dans `lib/`, `supabase/` et `docs/current/` : rien).
- **Aucun texte prérempli** : `?text=` n'apparaît nulle part ; tous les boutons ouvrent une conversation vide.
- **Aucune entrée WhatsApp dans les menus de liste** (Élèves, Classes, Demandes de créneau).
- **Aucun réglage WhatsApp dans `app_config`** (relu : la migration LOT 5A l'écrit aussi, « AUCUN réglage de relance
  n'existe dans app_config »). Ce lot n'invente aucun seuil ni aucune durée.

## 2. Partie 1 : écrire avec un modèle

### 2.1 Chaîne des conséquences

| Maillon | Ce qui se passe |
| :--- | :--- |
| Toucher | Dans `LigneWhatsappDirection`, sous « Ouvrir WhatsApp » (qui reste à sa place), un lien `LienFleche` **« Écrire avec un modèle »**, seulement quand le numéro est connu **et** que la cible désigne un élève (dossier, fiche, demande de créneau, famille). Une demande d'admission sans élève garde « Ouvrir WhatsApp » seul |
| Feuille | `AppBottomSheet` « Écrire sur WhatsApp à {prénom du contact} » : la liste des modèles **qui ont un sens pour cet élève** (le serveur le dit), le premier proposé selon la situation (paiement en retard, manques, absence récente, placé depuis peu) ; un toucher choisit ; le texte complet s'affiche en dessous, en lecture, dans la langue de la famille, avec « Écrire en français / en anglais / en arabe » pour changer de langue ; un bouton **« Ouvrir dans WhatsApp »** |
| Ouverture | `ouvreurWhatsappProvider(numero, texte: …)` : WhatsApp s'ouvre sur la conversation avec le texte dans la zone de saisie ; **l'administrateur relit, corrige au besoin et envoie lui-même dans WhatsApp** |
| Écriture | **Aucune** au toucher d'« Ouvrir dans WhatsApp » (la trace est la partie 5). La lecture des faits est tracée côté serveur comme la lecture du numéro aujourd'hui |
| Objet | Inchangé par la partie 1 seule (la phrase vient avec la partie 5) |
| Autres rôles | Rien : la famille ne voit rien dans l'application (le message arrive sur son WhatsApp, s'il est envoyé) |
| Listes, compteurs | Aucun changement |
| Où l'on se retrouve | Sur la même page ; la feuille reste ouverte au retour (partie 5) |

### 2.2 Base de données

- **Table `private.whatsapp_modeles`** (texte validé, jamais saisi par l'écran en v1) : `code text` (`documents`,
  `paiement`, `absence`, `bienvenue`, `debut_classe`), `langue text` (`fr`, `en`, `ar`), `variante text` (ex.
  `paiement` : `avant_suspension`, `suspendu`), `texte text`, `version integer`, `valide_le date`. Clé primaire
  `(code, langue, variante, version)`. RLS activée, aucune politique, `REVOKE ALL` (lue seulement par la fonction).
  Rempli par la migration avec **les textes validés par le directeur** (§7), jamais avant.
- **RPC `preparer_whatsapp_modele(p_eleve uuid, p_modele text, p_langue text default null)`**, `SECURITY DEFINER`,
  `search_path = ''`, garde : la même que `whatsapp_famille_direction` (`eleves.voir_contact` ou
  `inscriptions.contacter`), nulle sous masquage d'identité ; lecture tracée. Rend
  `{numero, langue, langues:[…], modeles:[{code, possible, raison}], propose, texte}`. Le serveur remplit les champs
  (§7.1) depuis ce qu'il sait ; un champ inconnu rend le modèle **impossible** avec sa raison
  (`sans_classe`, `sans_absence`, `rien_ne_manque`, `paiement_a_jour`, `sans_premiere_seance`), jamais un texte à
  trous. Jours et mois écrits dans la langue du message (table de noms dans la fonction, pas de `to_char` localisé),
  heure dans le fuseau de la famille puis à La Mecque.
- Aucun geste au catalogue (c'est une lecture), aucune notification, aucune colonne ajoutée à une table publique.
- `REVOKE` à `anon`, `GRANT EXECUTE` à `authenticated` ; scénario `supabase/tests/scenarios_whatsapp_modeles.sql`
  (garde, masquage, chaque raison d'impossibilité, chaque langue, aucun numéro au journal).

### 2.3 États de la feuille

| État | Ce qu'on voit |
| :--- | :--- |
| Chargement | Squelette des lignes de modèles après 180 ms, explication à 8 s, « Réessayer » à 20 s (DESIGN-GOV) |
| Contenu | Les modèles ; ceux qui sont impossibles restent visibles, grisés, avec leur raison en une phrase (« Aucune absence notée ces 30 derniers jours ») |
| Vide | Aucun modèle possible : « Aucun modèle ne convient à ce dossier aujourd'hui. » et « Ouvrir WhatsApp » sans texte |
| Erreur | « Les modèles n'ont pas pu être lus. » + « Réessayer » ; « Ouvrir WhatsApp » sans texte reste possible |
| Hors connexion | Le lien « Écrire avec un modèle » n'est pas proposé (comme les gestes du composant aujourd'hui) |

### 2.4 Critères d'acceptation (PR 1)

1. `lienOuvertureWhatsapp` et `lienWhatsapp` prennent un texte facultatif, encodé (`Uri`), dans les trois formes
   (intent Android, wa.me, WhatsApp Web) ; sans texte, le lien est **identique** à aujourd'hui (tests existants verts
   sans modification).
2. « Écrire avec un modèle » apparaît dans `LigneWhatsappDirection` sous « Ouvrir WhatsApp », aux six emplacements
   actuels, sans qu'aucun autre élément ne bouge (capture avant / après à 390, 1280 et 1440).
3. Les cinq modèles, en fr, en et ar, sont **exactement** les textes validés du §7 (test qui compare la migration au
   fichier `TEXTES-VALIDES/WHATSAPP-MODELES.md` créé à la validation).
4. Un modèle dont un champ manque est impossible et dit pourquoi ; aucun texte avec un champ vide ou `{…}` ne peut être
   ouvert (test serveur par raison).
5. La langue proposée est `langue_communication` du contact ; à défaut, la langue de l'interface de l'administrateur.
6. Rien n'est écrit en base au toucher d'« Ouvrir dans WhatsApp » (scénario : nombre de lignes de `notes_eleve` et de
   `ge_journal` inchangé).
7. Les cinq états de la feuille sont testés ; captures R3 dans `docs/current/captures/E2E/WHATSAPP-LIENS-1/`.
8. Preuve du directeur en production : il ouvre un modèle sur son téléphone Android (WhatsApp Business) et sur
   l'ordinateur (WhatsApp Web), le texte est dans la zone de saisie, dans la bonne langue.

## 3. Partie 5 : la trace dans le dossier

### 3.1 Quand la trace s'écrit (proposition, à trancher : Q1)

Le contrat (§1.1) : regarder n'écrit jamais ; seul un toucher sur un bouton qui porte son verbe écrit. « Ouvrir dans
WhatsApp » porte le verbe **ouvrir**, pas **contacter** : l'application ne sait pas si le message est parti.

**Option A (recommandée)** : deux gestes, chacun avec son verbe.
1. « Ouvrir dans WhatsApp » ouvre, n'écrit rien.
2. Au retour dans l'application (l'onglet redevient visible, ou l'application revient au premier plan), la feuille,
   restée ouverte, dit : « Le message est-il parti ? » avec **« Oui, noter le contact »** et **« Non »**.
   - « Oui, noter le contact » appelle `noter_contact_eleve(eleve, 'whatsapp', texte, maintenant, clé)` ; le texte noté
     est celui du modèle tel qu'il a été ouvert, précédé du nom du modèle (« Rappel de paiement : … »). Courant au sens
     de DECISION-FLUIDITE : affiché tout de suite, retour arrière si le serveur refuse.
   - « Non » ferme la feuille, n'écrit rien.
   C'est la règle déjà suivie pour les candidats (`consigner_prevenu_candidat` : la direction consigne après l'envoi).

**Option B** : une écriture au toucher d'« Ouvrir dans WhatsApp », avec une phrase vraie : « Message WhatsApp préparé
par Salma, le 15 déc. à 10 h 20 (Rappel de paiement) ». Un geste au lieu de deux ; la phrase ne dit pas « contacté ».

**Option C** : « Contacté par WhatsApp » écrit au toucher d'« Ouvrir dans WhatsApp ». Le plus simple ; la phrase peut
être fausse (message jamais envoyé). Non recommandée : contraire au §0 du contrat.

### 3.2 Chaîne des conséquences (option A)

| Maillon | Ce qui se passe |
| :--- | :--- |
| Toucher | « Oui, noter le contact » dans la feuille de la partie 1, ou dans toute feuille ouverte par la partie 2 |
| Écriture | `private.notes_eleve` (une ligne : `contact_canal = 'whatsapp'`, `contact_le`, auteur, texte) et `ge_journal` (geste `noter_contact_eleve`, sans le texte) : **le geste existant**, aucune table neuve. Capacité `eleves.noter` |
| Objet | La phrase, la même partout : **« Contacté par WhatsApp par Salma, le 15 déc. à 10 h 20 (Rappel de paiement). »** Elle s'écrit dans `LigneWhatsappDirection` (sous le numéro, comme la phrase « Numéro ajouté par… »), dans « Notes internes » du dossier (la ligne de contact existante) et dans le journal (« Contact noté ») |
| Avis | En haut : « Le contact est noté. » (clé existante `contactNote`), 6 s, sans « Annuler » (la note se retire par « Retirer la note », qui existe) |
| Autres rôles | Rien : les notes internes sont lues par la direction seulement (C3). La famille et l'enseignant ne voient rien |
| Listes, compteurs | Aucun compteur ne change. Le volet de la liste Élèves montre la même phrase s'il montre le composant |
| Refus | Sans `eleves.noter` : le bouton n'est pas proposé ; la feuille dit « Votre compte ne peut pas noter ce contact. » Refus du serveur : le bouton revient, l'avis reste jusqu'à fermeture, avec la cause (`phraseDuCode`) |
| Pas de réponse | « Résultat inconnu » sur le bouton, avec « Vérifier » (relit les notes) ; la clé d'idempotence évite un double |
| Hors connexion | « Oui, noter le contact » attend la connexion : « Ce geste sera possible quand la connexion reviendra » (phrase existante de FINITIONS2) |

### 3.3 Base de données

- `whatsapp_fiche_direction` est remplacée une fois (préflight md5 de sa définition actuelle, comme LOT 5A) pour rendre
  `contact: {par, le, modele}` : la dernière note `contact_canal = 'whatsapp'` des élèves du foyer de la cible, lue
  sous la même garde. `modele` vient d'une colonne nulle ajoutée à `private.notes_eleve` (`contact_modele text`, CHECK
  sur les cinq codes) et d'un paramètre facultatif ajouté à **une nouvelle signature** de `noter_contact_eleve`
  (l'ancienne reste et l'appelle) ; à défaut, le nom du modèle reste dans le texte et la phrase s'écrit sans parenthèse.
  Choix final à la revue du serveur, sans changer la phrase vue.
- Aucune notification, aucun courriel.

### 3.4 Critères d'acceptation (PR 2)

1. Option retenue par le directeur écrite dans ce document, datée, avant le code.
2. (Option A) Ouvrir WhatsApp puis revenir propose « Le message est-il parti ? » ; « Non » n'écrit rien (scénario) ;
   « Oui, noter le contact » écrit **une** note et **une** ligne de journal, même après deux touchers (idempotence).
3. La phrase « Contacté par WhatsApp par …, le … (…) » est la même dans le composant, les notes et le volet (test de
   chaîne qui compare les trois textes).
4. Sans `eleves.noter`, le bouton n'existe pas et la phrase dit pourquoi.
5. La phrase ne dit jamais « Contacté » sans un toucher sur « Oui, noter le contact » (test).
6. Preuve du directeur en production : un contact noté depuis son téléphone, la phrase vue dans le dossier sur
   l'ordinateur.

## 4. Partie 2 : le bouton sur les écrans où il manque

### 4.1 Chaîne des conséquences

Une seule entrée, la même partout : **« Écrire sur WhatsApp »**, ajoutée **à la fin** du menu à trois points de la
ligne (rien ne bouge dans les menus existants). Le toucher lit le numéro **à ce moment-là** (comme
`BoutonWhatsappDossier`, rien n'est lu à l'affichage de la liste), puis ouvre la feuille de la partie 1 sur cet élève,
avec le modèle proposé selon la liste d'où l'on vient. La trace suit la partie 5.

| Écran | Ligne | Modèle proposé en premier | Remarque |
| :--- | :--- | :--- | :--- |
| Élèves (`admin_eleves/eleves_page.dart`) | Un élève | Selon sa situation (le serveur choisit) | Une action par ligne, comme demandé |
| Élèves filtrés « Paiement en retard » (même page) | Un élève | « Rappel de paiement » | C'est l'écran des paiements en retard : aucune page neuve |
| Demandes de créneau (`admin_demandes_creneaux/demandes_creneaux_page.dart`) | Une demande | « Documents » si quelque chose manque, sinon conversation sans modèle | L'entrée n'existe que si la demande a un élève (`eleveId`) |
| Classes (`admin_classes/classes_page.dart`) | Une classe | « Début de la classe » | Voir 4.2 : une classe a plusieurs familles |

### 4.2 Classes : ce qui est proposé (à confirmer : Q8)

Une classe n'a pas un numéro mais plusieurs familles. Proposition : l'entrée **« Écrire aux familles sur WhatsApp »**
ouvre une feuille qui liste les familles des élèves de la classe (prénom de l'élève, contact, dernière trace), chacune
avec « Ouvrir dans WhatsApp » (modèle « Début de la classe » par défaut) et sa trace. WhatsApp ne permet pas d'envoyer à
plusieurs numéros en un geste sans l'API : on passe d'une famille à la suivante, la feuille garde où l'on en est
(« 3 sur 7 notées »). Si la partie 3 est retenue, l'entrée « Ouvrir le groupe WhatsApp » s'y ajoute. L'enseignant de la
classe : la fiche de l'enseignant a déjà son bouton (WHATSAPP-ENSEIGNANT) ; aucune seconde entrée n'est ajoutée ici
sans l'accord du directeur.

### 4.3 Base de données

Aucune migration en propre : la partie 2 emploie `preparer_whatsapp_modele` (partie 1) et `noter_contact_eleve`
(partie 5). Pour la feuille d'une classe, une lecture `familles_classe_whatsapp(p_classe)` (garde `classes.voir` **et**
`eleves.voir_contact`, nulle sous masquage, lecture tracée) rend les élèves actifs de la classe et le dernier contact ;
elle ne rend **aucun numéro** (le numéro est lu au toucher de chaque ligne).

### 4.4 États

Le menu suit l'état de sa liste. Au toucher : en cours sur l'entrée ; numéro absent : l'avis dit « Aucun numéro
WhatsApp donné. » (clé existante `whatsapp.absent`) et propose d'ouvrir le dossier où « Demander le numéro » existe ;
masqué (droits) : l'entrée n'existe pas ; hors connexion : l'entrée n'est pas proposée ; erreur de lecture : avis qui
reste, « Réessayer ».

### 4.5 Critères d'acceptation (PR 3)

1. « Écrire sur WhatsApp » est la **dernière** entrée du menu de chaque ligne des trois listes ; l'ordre des autres
   entrées est inchangé (test qui lit les menus avant et après).
2. Afficher une liste n'appelle aucune lecture de numéro (test sur le port : zéro appel avant un toucher).
3. Depuis la liste filtrée « Paiement en retard », la feuille s'ouvre sur « Rappel de paiement ».
4. La feuille d'une classe liste ses élèves actifs, garde le compte « n sur N notées » et chaque ligne écrit sa trace
   selon la partie 5.
5. Les cinq états ; captures à 390, 1280 et 1440.
6. Preuve du directeur en production : un rappel de paiement envoyé depuis la liste filtrée, la trace vue dans le
   dossier.

## 5. Partie 3 : le lien du groupe WhatsApp de la classe

**Rien ne se code avant la réponse à Q2** (§0, point 1).

### 5.1 Chaîne des conséquences

| Maillon | Ce qui se passe |
| :--- | :--- |
| Toucher (direction) | Dans le dossier de la classe, une ligne « Groupe WhatsApp » sous les réglages existants, avec **« Ajouter le lien »**, ou, s'il existe, **« Changer le lien »** et **« Retirer le lien »**. Feuille : un champ « Lien d'invitation » (`https://chat.whatsapp.com/…`, copié depuis WhatsApp), « Enregistrer le lien » |
| Écriture | `public.groupes.lien_groupe_whatsapp` (texte nul, CHECK de forme), journal du geste |
| Objet | La ligne dit : « Lien ajouté par Salma, le 15 déc. à 10 h 20. » (ou « changé », « retiré ») ; sans lien : « Aucun lien de groupe WhatsApp. » |
| Famille (tuteur) | Sur la page de la Classe de l'enfant (`classe_tuteur_page.dart`), **juste sous la conversation de la Classe** (`EntreeMessagesContexte`), un lien `LienFleche` « Rejoindre le groupe WhatsApp de la classe » (libellé à valider, Q11). Seulement si un enfant du foyer est **placé et actif** dans cette classe et que le lien existe. Sans lien : rien ne s'affiche (aucun vide qui promet) |
| Élève adulte | Même lien, même place, sur `ma_classe_adulte_page.dart`, sous la conversation de la Classe |
| Enfant (Interface guidée) | Rien. Jamais |
| Enseignant | Selon Q9 (proposé : rien, en raison de C1 bis) |
| Ouverture côté famille | `https://chat.whatsapp.com/<code>` dans un nouvel onglet, **sans** imposer WhatsApp Business : un ouvreur de lien ordinaire (`ouvreurOngletProvider`), jamais `ouvreurWhatsappProvider` |
| Regarder | Ouvrir la page ou toucher le lien n'écrit rien |
| Départ d'un élève | Retrait, transfert, pause, départ : le lien disparaît de sa page aussitôt. Mais la personne **reste dans le groupe WhatsApp** : l'application ne peut pas l'en retirer. Proposition (Q10) : le dossier de la classe dit « À retirer du groupe WhatsApp : Yusuf Benali, parti le 12 janv. », avec « C'est fait » (un geste, une trace) |
| Lien changé dans WhatsApp | L'ancien ne marche plus ; la direction le change ici ; les familles voient le nouveau à leur prochaine ouverture |
| Notification | Aucune en v1 (Q9) : une notification informerait seulement, la page de la classe porte le lien |

### 5.2 Base de données

- `ALTER TABLE public.groupes ADD COLUMN lien_groupe_whatsapp text CHECK (lien_groupe_whatsapp IS NULL OR
  lien_groupe_whatsapp ~ '^https://chat\.whatsapp\.com/[A-Za-z0-9]{20,24}$')`. La colonne n'entre dans **aucune** vue
  lue par les familles ou les enseignants ; les droits de colonne sont vérifiés (`REVOKE SELECT (lien_groupe_whatsapp)`
  si une politique de lecture de `groupes` existe pour d'autres rôles).
- Geste `regler_lien_groupe_classe(p_classe uuid, p_lien text, p_cle uuid)` au catalogue, capacité `classes.gerer`
  (celle de `regler_classe`), socle GE : idempotence, verrou de classe, journal (`ajoute`, `change`, `retire`, sans le
  lien), refus `lien_illisible`, `classe_fermee`, `deja_fait`. `p_lien` nul retire.
- Lecture `lien_groupe_classe(p_classe uuid)` : direction (`classes.voir`) : `{lien, fait:{par, le, action},
  peutModifier}` ; tuteur d'un élève placé actif ou élève adulte placé actif : `{lien}` seul ; tout autre compte :
  nul, sans erreur qui révèle l'existence de la classe. `SECURITY DEFINER`, `REVOKE` à `anon`.
- (Si Q10 est oui) lecture des départs depuis l'ajout du lien, au journal des placements, et geste
  `noter_retrait_groupe_whatsapp(p_classe, p_eleve, p_cle)`.
- Scénario `scenarios_whatsapp_groupe_classe.sql` : chaque rôle, classe fermée, élève parti, enfant, enseignant, forme
  du lien, aucun lien au journal.

### 5.3 États

| Surface | Chargement | Vide | Erreur | Hors connexion |
| :--- | :--- | :--- | :--- | :--- |
| Dossier de la classe | Ligne en squelette | « Aucun lien de groupe WhatsApp. » + « Ajouter le lien » | « Le lien n'a pas pu être lu. » + « Réessayer » | Lien lu en dernier affiché, gestes non proposés |
| Page de la Classe (famille) | Rien tant que rien n'est lu (la page ne saute pas : place réservée seulement après lecture) | Rien | Rien (une ligne d'erreur pour un lien facultatif serait du bruit ; la page ne tombe pas) | Le lien déjà lu reste ; WhatsApp gère l'absence de réseau |

### 5.4 Critères d'acceptation (PR 4)

1. Réponse datée du directeur à Q2, Q9, Q10, Q11 écrite dans ce document avant le code.
2. Un lien mal formé est refusé par le serveur avec la phrase « Ce lien n'est pas une invitation de groupe WhatsApp. »
3. Un tuteur dont aucun enfant n'est placé actif dans la classe ne reçoit pas le lien (scénario) ; l'enfant en Interface
   guidée ne le voit jamais ; un élève parti ne le voit plus.
4. Le lien côté famille s'ouvre sans imposer WhatsApp Business (test de l'ouvreur sur Android).
5. Le lien est placé sous la conversation de la Classe ; aucun autre élément des deux pages ne bouge (captures avant /
   après à 390, 1280, 1440).
6. La phrase « Lien ajouté par …, le … » est la même dans le dossier de la classe et au journal.
7. Preuve du directeur en production : un lien ajouté sur une classe de test, vu et ouvert depuis le compte d'un tuteur
   de test.

## 6. Ordre des PR

| PR | Partie | Dépend de | Migration | Estimation (agent, hors attente du directeur) |
| :--- | :--- | :--- | :--- | :--- |
| 1 | Partie 1 : écrire avec un modèle | Textes validés (§7), Q3, Q4, Q5, Q7 ; LOT 5A et MANQUES-GESTES installés | Oui (`whatsapp_modeles`, `preparer_whatsapp_modele`) | 2 jours |
| 2 | Partie 5 : la trace | PR 1 ; Q1, Q6 | Oui (remplacement de `whatsapp_fiche_direction`, colonne `contact_modele`) | 1 jour |
| 3 | Partie 2 : les listes | PR 1 et PR 2 ; Q8 | Seulement la lecture de la feuille d'une classe | 1 jour et demi |
| 4 | Partie 3 : le groupe de la classe | Q2 (bloquant), Q9, Q10, Q11 | Oui (colonne, geste, lecture) | 2 jours (2 et demi avec les départs, Q10) |

La partie 5 passe avant la partie 2 : chaque entrée neuve des listes écrit alors la trace dès le premier jour, au lieu
d'être reprise après. Une PR par partie ; les agents ouvrent les PR, le pilote fusionne et installe les migrations.

## 7. Brouillons des modèles (À VALIDER PAR LE DIRECTEUR AVANT TOUT CODE)

### 7.1 Les champs

| Champ | D'où il vient | Exemple fictif |
| :--- | :--- | :--- |
| `{contact}` | Prénom du tuteur titulaire, ou de l'élève adulte | Karim |
| `{eleve}` | Prénom de l'élève | Yusuf |
| `{classe}` | Nom de la classe | Al-Fajr 3 |
| `{horaire}` | Jours et heure dans le fuseau du contact, puis La Mecque | le lundi et le jeudi à 18:00 (20:00 à La Mecque) |
| `{premiere_seance}` | Date et heure de la première séance | lundi 5 janvier à 18:00 (20:00 à La Mecque) |
| `{enseignant}` | Prénom de l'enseignant ; masculin générique si le genre est inconnu | Ilyas |
| `{manques}` | Liste de `relance_manques_eleve`, en mots | sa photo et la fiche d'inscription à terminer |
| `{seance_absente}` | Date et heure de la dernière séance où la présence est `absente` | lundi 14 décembre à 18:00 |
| `{mois}` | Mois de la facture non financée | décembre |
| `{jour_suspension}` | Jour de suspension de la politique en vigueur, pour ce mois | 4 décembre |

Règles : aucun montant, aucune coordonnée de paiement (`SOURCE-ANNONCES-2026` §2), aucun lien externe ; ferme et
bienveillant ; pas de signature tant que Q4 n'est pas tranchée (la ligne `Rewayah Academy` est entre crochets).

### 7.2 Documents (code `documents`)

**fr**
> Bonjour {contact},
> Il manque encore au dossier de {eleve} : {manques}. Cela se fait en quelques minutes dans l'application, depuis votre accueil.
> Merci.
> [Rewayah Academy]

**en**
> Hello {contact},
> {eleve}'s file is still missing: {manques}. It takes a few minutes in the app, from your home page.
> Thank you.
> [Rewayah Academy]

**ar**
> السلام عليكم ورحمة الله وبركاته {contact}،
> ما زال ملف {eleve} ينقصه: {manques}. يتمّ ذلك في دقائق من التطبيق، من صفحتك الرئيسية.
> بارك الله فيكم.
> [Rewayah Academy]

### 7.3 Paiement (code `paiement`)

Variante `avant_suspension` (le jour de suspension n'est pas passé) :

**fr**
> Bonjour {contact},
> Le paiement de {mois} pour {eleve} n'est pas encore reçu. Il se règle dans l'application, rubrique Paiements. Sans paiement, l'accès aux cours est suspendu le {jour_suspension}.
> Merci.
> [Rewayah Academy]

**en**
> Hello {contact},
> The {mois} payment for {eleve} has not been received yet. It is paid in the app, in Payments. Without payment, access to classes is suspended on {jour_suspension}.
> Thank you.
> [Rewayah Academy]

**ar**
> السلام عليكم ورحمة الله وبركاته {contact}،
> لم يصلنا بعدُ دفعُ شهر {mois} لـ{eleve}. يتمّ الدفع من التطبيق، في صفحة المدفوعات. وإن لم يتمّ الدفع يُعلَّق الوصول إلى الحصص يوم {jour_suspension}.
> بارك الله فيكم.
> [Rewayah Academy]

Variante `suspendu` (l'accès est déjà suspendu pour paiement) :

**fr**
> Bonjour {contact},
> L'accès de {eleve} aux cours est suspendu : le paiement de {mois} n'est pas reçu. Dès qu'il l'est, dans l'application, rubrique Paiements, l'accès revient aussitôt.
> [Rewayah Academy]

**en**
> Hello {contact},
> {eleve}'s access to classes is suspended: the {mois} payment has not been received. As soon as it is paid in the app, in Payments, access comes back right away.
> [Rewayah Academy]

**ar**
> السلام عليكم ورحمة الله وبركاته {contact}،
> عُلِّق وصول {eleve} إلى الحصص لأنّ دفع شهر {mois} لم يصل. وبمجرّد الدفع من التطبيق، في صفحة المدفوعات، يعود الوصول فورًا.
> [Rewayah Academy]

### 7.4 Absence (code `absence`)

Proposé seulement quand la présence de la séance est `absente` (jamais une présence pas encore connue).

**fr**
> Bonjour {contact},
> {eleve} n'a pas assisté à la séance de {classe} du {seance_absente}. Chaque séance compte pour sa progression. Si quelque chose l'empêche de venir, dites-le-nous ici.
> [Rewayah Academy]

**en**
> Hello {contact},
> {eleve} did not attend the {classe} session on {seance_absente}. Every session counts for progress. If something is keeping {eleve} from coming, tell us here.
> [Rewayah Academy]

**ar**
> السلام عليكم ورحمة الله وبركاته {contact}،
> سُجِّل غياب {eleve} عن حصة {classe} يوم {seance_absente}. كلّ حصة لها أثرها في التقدّم. وإن كان هناك ما يمنع من الحضور فأخبرونا هنا.
> بارك الله فيكم.
> [Rewayah Academy]

### 7.5 Bienvenue (code `bienvenue`)

Proposé quand l'élève est placé dans une classe active.

**fr**
> Bonjour {contact},
> Bienvenue à Rewayah Academy. {eleve} a sa place dans la classe {classe}, {horaire}. Le jour du cours, le bouton « Rejoindre » est sur votre accueil dans l'application.
> [Rewayah Academy]

**en**
> Hello {contact},
> Welcome to Rewayah Academy. {eleve} has a place in the {classe} class, {horaire}. On class day, the "Join" button is on your home page in the app.
> [Rewayah Academy]

**ar**
> السلام عليكم ورحمة الله وبركاته {contact}،
> مرحبًا بكم في Rewayah Academy. لـ{eleve} مكانٌ في فصل {classe}، {horaire}. يوم الحصة تجدون زرّ «انضمام» في صفحتكم الرئيسية في التطبيق.
> بارك الله فيكم.
> [Rewayah Academy]

### 7.6 Début de la classe (code `debut_classe`)

Proposé quand la première séance de la classe est à venir.

**fr**
> Bonjour {contact},
> La classe {classe} de {eleve} commence le {premiere_seance}, avec son enseignant {enseignant}. Le bouton « Rejoindre » apparaît sur votre accueil dans l'application. Merci d'être à l'heure.
> [Rewayah Academy]

**en**
> Hello {contact},
> {eleve}'s {classe} class starts on {premiere_seance}, with the teacher {enseignant}. The "Join" button appears on your home page in the app. Please be on time.
> [Rewayah Academy]

**ar**
> السلام عليكم ورحمة الله وبركاته {contact}،
> يبدأ فصل {classe} لـ{eleve} يوم {premiere_seance}، مع المعلّم {enseignant}. يظهر زرّ «انضمام» في صفحتكم الرئيسية في التطبيق. نرجو الحضور في الموعد.
> بارك الله فيكم.
> [Rewayah Academy]

### 7.7 Ce qui reste à vérifier dans ces textes avant validation

- « Le jour du cours, le bouton « Rejoindre » est sur votre accueil » : vrai pour le tuteur et l'adulte d'après
  l'accueil actuel ; à relire en production par le directeur (le moment exact où le bouton apparaît n'est pas dit).
- En arabe, Classe se dit « فصل », le mot déjà employé par l'application (`ar.i18n.json` : « الفصل », « فصلي ») ;
  « حلقة » n'est pas employé, à confirmer (Q12).
- Les textes évitent l'accord selon le genre de l'élève (« a sa place », « n'a pas assisté », « سُجِّل غياب ») : le
  serveur ne rend pas toujours le genre.
- « Avec son enseignant {enseignant} » : masculin générique tant que le serveur ne rend pas le genre ; « son
  enseignante » quand il le rend.
- Le fuseau : l'heure du contact d'abord, La Mecque ensuite (`mots-rewayah`, « Heure de La Mecque »).

## 8. Questions que seul le directeur peut trancher

Cherchées d'abord dans `docs/current/`, les migrations et `app_config` : aucune n'y a de réponse.

| N° | Question | Proposition | Ce qui a été relu |
| :--- | :--- | :--- | :--- |
| Q1 | Quand la trace s'écrit-elle : A (« Oui, noter le contact » au retour), B (« préparé » au toucher), C (« contacté » au toucher) ? | A | CONTRAT-COMPORTEMENT §0, §1 ; précédent `consigner_prevenu_candidat` |
| Q2 | Le groupe WhatsApp de classe contredit C1 bis (numéros des familles visibles de tous, et de l'enseignant s'il y est), le 16/11 (« pas sur WhatsApp ») et double la conversation de Classe : confirmez-vous la partie 3 ? Si oui, faut-il des communautés WhatsApp à groupe d'annonces (les numéros y seraient moins exposés ; non vérifié par l'agent, à vérifier dans WhatsApp) ? Et pour les classes d'adultes mixtes ? | Ne pas coder avant la réponse | DECISIONS-ARBITREES C1, C1 bis, C1 quater ; BUREAU-EQUIPE 16/11 ; MESSAGERIE-MATRICE |
| Q3 | Le message part-il dans la langue de la famille (`langue_communication`), changeable dans la feuille ? | Oui | A-FAIRE-LANGUES ; aucune règle sur les messages sortants |
| Q4 | Formule d'ouverture en français et en anglais : « Bonjour » ou « Assalamu alaykum » ? Signature : aucune, « Rewayah Academy », ou « RA_STAFF » ? | « Bonjour » / « Hello » ; signature « Rewayah Academy » | `voix-directeur` §4-5 (« Assalamu alaykum » seulement en réponse) ; SOURCE-ANNONCES (signature RA_STAFF des annonces) |
| Q5 | Le rappel de paiement dit-il le mois et le jour de suspension ? Le montant ? | Mois et jour oui ; montant non | DECISION-TARIFS ; FAC-F-01 ; SOURCE-ANNONCES §2 |
| Q6 | Qui peut écrire avec un modèle et noter le contact : `eleves.voir_contact` ou `inscriptions.contacter` pour écrire, `eleves.noter` pour noter ? (La ligne 91 de l'inventaire, « une capacité par mission », est NON FAITE) | Les capacités existantes, sans en créer | CONTRAT-V1 §capacités ; INVENTAIRE ligne 91 |
| Q7 | Les textes des modèles se changent-ils par une PR (validés, figés), ou voulez-vous les modifier vous-même dans les réglages ? | Par PR en v1 | Règle 1 de CLAUDE.md (valeurs réglées) ; TEXTES-VALIDES |
| Q8 | Sur Classes : « Écrire aux familles sur WhatsApp » une par une (feuille de la classe), est-ce ce que vous voulez ? Faut-il aussi l'enseignant de la classe ? | Familles une par une ; enseignant non (il a son bouton) | WHATSAPP-ENSEIGNANT (« seulement le bouton en haut et c'est tout ») |
| Q9 | Le lien du groupe : visible du tuteur et de l'élève adulte placés ; et de l'enseignant ? Une notification aux familles quand il est ajouté ? | Enseignant non ; pas de notification | C1 bis ; CONTRAT-COMPORTEMENT §1.2 |
| Q10 | Quand un élève quitte la classe, le dossier de la classe doit-il dire « À retirer du groupe WhatsApp » avec « C'est fait » ? | Oui | Aucune règle existante |
| Q11 | Libellé côté famille : « Rejoindre le groupe WhatsApp de la classe » (le mot WhatsApp lève la confusion avec « Rejoindre » la séance et avec « groupe » pour Classe) ? À ajouter à `mots-rewayah` | Oui | `mots-rewayah` §2 |
| Q12 | En arabe, Classe se dit « فصل » dans l'application ; un message WhatsApp suit-il les mêmes mots que l'application (et non « حلقة ») ? | Oui, « فصل » | `mots-rewayah` ; `ar.i18n.json` |
| Q13 | La partie 4 n'est pas dans la commande : est-ce voulu ? | | Commande du 15/12 |

## 9. Hors périmètre

- L'API WhatsApp de Meta, l'envoi automatique, les messages en masse.
- Les candidats enseignants (WHATSAPP-ENSEIGNANT livré) et les demandes d'admission sans élève (elles gardent
  « Ouvrir WhatsApp »).
- Toute modification des relances automatiques de paiement.
