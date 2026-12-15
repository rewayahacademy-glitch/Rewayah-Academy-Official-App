# WHATSAPP-LIENS : plan (15/12/2026)

Commande du directeur, relayée par le pilote le 15/12/2026 : les fonctions gratuites de WhatsApp, **sans l'API de
Meta**. Quatre parties commandées : (1) le message prêt à envoyer, au choix parmi quelques modèles ; (2) le bouton
WhatsApp sur les écrans où il manque ; (3) le lien du groupe WhatsApp de chaque classe ; (5) la trace « Contacté par
WhatsApp » dans le dossier. **La partie 4 n'est pas dans la commande : rien n'est prévu pour elle.** Le 15/12, le
directeur a ajouté A (une sélection dans un groupe WhatsApp), B (la file d'envoi) et C (envoyer une fiche
imprimable par WhatsApp), planifiés au §6, après les quatre premières parties.

Ce document est un plan. **Aucune ligne de code n'est écrite avant que le directeur ait validé les textes du §8 et
répondu aux questions du §9.** Tous les noms, numéros et classes cités sont fictifs.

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
3. **Corrigé le 15/12 (relevé du pilote)** : les migrations dont ce lot dépend sont installées en production,
   `20261214500000_lot5a_famille_whatsapp.sql` sous la version 20261214090757 et
   `20261214600000_manques_gestes_relance.sql` sous la version 20261214110401. La première version de ce plan les disait
   non prouvées : c'était faux.
4. **L'ouvreur actuel impose WhatsApp Business sur Android** (`paquetWhatsappBusiness`, `whatsapp_direction.dart`) : juste
   pour la direction, faux pour une famille. Le lien du groupe côté famille ne passe donc **pas** par
   `ouvreurWhatsappProvider` tel qu'il est (partie 3).
5. **« Rattraper ce cours » n'existe pas encore dans l'application** (aucune clé i18n) : le modèle « Absence » n'en
   parle pas.
6. **Mots** : « Rejoindre » est le verbe décidé pour entrer dans une séance, et « groupe » est interdit pour dire
   Classe (`mots-rewayah` §2). Le libellé demandé, « Rejoindre le groupe de la classe », croise les deux ; une
   proposition est faite au §5.1 et soumise au directeur (Q11).

## 0 bis. Décisions du directeur du 15/12/2026

Reçues par le coordinateur le 15/12/2026 ; elles prévalent sur toute proposition de ce plan.

1. **Ouverture.** Chaque modèle ouvre par « Assalamou alaykum » : « Assalamou alaykum {prenomTuteur}, » en
   français, « Assalamu alaykum {prenomTuteur}, » en anglais, « السلام عليكم ورحمة الله وبركاته {prenomTuteur}، » en
   arabe (le prénom aussi pour les familles). Jamais « Bonjour » ni « Hello ». Écrit dans `mots-rewayah` §1.
2. **Signature.** Chaque modèle finit par deux lignes : « #RA_STAFF » puis, dessous, « Rewayah Academy ». Q4 est close.
3. **Titre de l'enseignant (tranché le 15/12/2026).** Aucun « Sayyid », « Sayyida » ni « Sayda » écrit en dur dans un modèle : le
   champ `{titre}` est rempli par le mot de l'application (clés i18n `sayyid` / `sayyida` de
   `tc.groupe.enseignant`), le mot restant ainsi à un seul endroit ; genre inconnu : vide, le prénom seul. Jamais
   « cheikh », « الشيخ » ni « الأستاذة ». Le directeur a tranché le 15/12 : le mot publié de l'application, par les clés
   existantes `sayyid` / `sayyida` (Sayyid / Sayyida, « السيد / السيدة »). Le directeur a aussi confirmé les textes des
   modèles le 15/12, avec l'ouverture, la signature et le titre ci-dessus.
4. **Pas de groupe WhatsApp par classe.** L'académie a des groupes de familles, d'enseignants, de l'équipe, etc. Le
   modèle 9 devient « Lien d'un groupe WhatsApp de l'académie » (`{nomGroupe}`, `{lien}`), avec la phrase qui dit que
   les membres voient les numéros les uns des autres. La partie 3 devient le registre des groupes de l'académie (§5) ;
   la section A s'applique à ces groupes. C1 bis demeure : le serveur refuse d'envoyer le lien d'un groupe de familles à
   un enseignant, et celui d'un groupe d'enseignants à une famille. Q2 est close.
5. **Fiches imprimables.** Un bouton sur la **feuille A4 seulement** (Q17), qui ouvre la conversation de la bonne
   personne avec le message et le document par les chemins b et c du §6.3 ; aucun lien hébergé pour l'instant (Q16).
6. **« Fais le mieux possible »** : les recommandations de ce plan sont décidées :
   - Q1 : la trace s'écrit seulement sur « Oui, noter le contact », au retour de WhatsApp (option A du §3.1) ;
   - Q3 : le message part dans la `langue_communication` de la personne ; l'administrateur peut la changer avant
     d'ouvrir ;
   - Q5 : le mois et le jour de suspension, jamais le montant ;
   - Q7 : les modèles sont modifiables par le directeur dans les réglages, remplis au départ par les brouillons du §8.

**Choisi par le pilote, à contester** (questions restées ouvertes, réglées par défaut le 15/12) :
- Q6 : écrire avec un modèle demande `eleves.voir_contact` ou `inscriptions.contacter` (la garde du numéro) ; noter le
  contact demande `eleves.noter` ; modifier un modèle demande la capacité des réglages de la direction.
- Q8 : sur Classes, « Écrire aux familles sur WhatsApp », une famille après l'autre ; pas d'entrée pour l'enseignant.
- Q9, Q10, Q11 : sans objet (plus de groupe par classe).
- Q12 : Classe se dit « فصل » en arabe dans les messages.
- Q13 : la partie 4 n'existe pas.
- Q14 : un groupe de familles montre les numéros des familles entre elles ; accepté par la décision 4, et la phrase du
  modèle 9 le dit à chaque envoi.
- Q15 : plafond par export et par file d'envoi : un réglage de la direction, 50 par défaut.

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
| `RelancerFamille` | `lib/features/admin_personnes/dossier/tete_dossier.dart` | « Relancer la famille » pour ce qui manque (dans l'application) | Gardé ; le modèle « Il manque au dossier » lit la même liste de manques |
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
| `relance_manques_eleve(eleve)` | `20261214600000`, `20261214800000` | Ce qui manque et que la famille peut donner (`photo`, `dossier`) | Source du modèle « Il manque au dossier » |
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

- **Table `private.whatsapp_modeles`** (texte validé, jamais saisi par l'écran en v1) : `code text` (les codes des
  modèles du §8 : `bienvenue`, `manque_dossier`, `classe_attribuee`, `premier_cours`, `absence`, `paiement`,
  `seance_reportee`, `changement_horaire`, `lien_groupe`, `en_attente`, `confirmer_numero`, `candidature_manque`,
  `faisons_connaissance`, `bienvenue_equipe`, `point_fin_seance`, `coordonnees_versement`, `libre`), `langue text` (`fr`, `en`, `ar`), `variante text` (ex.
  `paiement` : `avant_suspension`, `suspendu`), `texte text`, `version integer`, `valide_le date`. Clé primaire
  `(code, langue, variante, version)`. RLS activée, aucune politique, `REVOKE ALL` (lue seulement par la fonction).
  Rempli par la migration avec **les textes validés par le directeur** (§8), jamais avant.
- **RPC `preparer_whatsapp_modele(p_eleve uuid, p_modele text, p_langue text default null)`**, `SECURITY DEFINER`,
  `search_path = ''`, garde : la même que `whatsapp_famille_direction` (`eleves.voir_contact` ou
  `inscriptions.contacter`), nulle sous masquage d'identité ; lecture tracée. Rend
  `{numero, langue, langues:[…], modeles:[{code, possible, raison}], propose, texte}`. Le serveur remplit les champs
  (§8.1) depuis ce qu'il sait ; un champ inconnu rend le modèle **impossible** avec sa raison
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
3. Les modèles, en fr, en et ar, sont **exactement** les textes validés du §8 (test qui compare la migration au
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
     est celui du modèle tel qu'il a été ouvert, précédé du nom du modèle (« Paiement attendu : … »). Courant au sens
     de DECISION-FLUIDITE : affiché tout de suite, retour arrière si le serveur refuse.
   - « Non » ferme la feuille, n'écrit rien.
   C'est la règle déjà suivie pour les candidats (`consigner_prevenu_candidat` : la direction consigne après l'envoi).

**Option B** : une écriture au toucher d'« Ouvrir dans WhatsApp », avec une phrase vraie : « Message WhatsApp préparé
par Salma, le 15 déc. à 10 h 20 (Paiement attendu) ». Un geste au lieu de deux ; la phrase ne dit pas « contacté ».

**Option C** : « Contacté par WhatsApp » écrit au toucher d'« Ouvrir dans WhatsApp ». Le plus simple ; la phrase peut
être fausse (message jamais envoyé). Non recommandée : contraire au §0 du contrat.

### 3.2 Chaîne des conséquences (option A)

| Maillon | Ce qui se passe |
| :--- | :--- |
| Toucher | « Oui, noter le contact » dans la feuille de la partie 1, ou dans toute feuille ouverte par la partie 2 |
| Écriture | `private.notes_eleve` (une ligne : `contact_canal = 'whatsapp'`, `contact_le`, auteur, texte) et `ge_journal` (geste `noter_contact_eleve`, sans le texte) : **le geste existant**, aucune table neuve. Capacité `eleves.noter` |
| Objet | La phrase, la même partout : **« Contacté par WhatsApp par Salma, le 15 déc. à 10 h 20 (Paiement attendu). »** Elle s'écrit dans `LigneWhatsappDirection` (sous le numéro, comme la phrase « Numéro ajouté par… »), dans « Notes internes » du dossier (la ligne de contact existante) et dans le journal (« Contact noté ») |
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
  sur les codes du catalogue des modèles) et d'un paramètre facultatif ajouté à **une nouvelle signature** de `noter_contact_eleve`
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
| Élèves filtrés « Paiement en retard » (même page) | Un élève | « Paiement attendu » | C'est l'écran des paiements en retard : aucune page neuve |
| Demandes de créneau (`admin_demandes_creneaux/demandes_creneaux_page.dart`) | Une demande | « Il manque au dossier » si quelque chose manque, sinon conversation sans modèle | L'entrée n'existe que si la demande a un élève (`eleveId`) |
| Classes (`admin_classes/classes_page.dart`) | Une classe | « Rappel premier cours » | Voir 4.2 : une classe a plusieurs familles |

### 4.2 Classes : ce qui est proposé (à confirmer : Q8)

Une classe n'a pas un numéro mais plusieurs familles. Proposition : l'entrée **« Écrire aux familles sur WhatsApp »**
ouvre une feuille qui liste les familles des élèves de la classe (prénom de l'élève, contact, dernière trace), chacune
avec « Ouvrir dans WhatsApp » (modèle « Rappel premier cours » par défaut) et sa trace. WhatsApp ne permet pas d'envoyer à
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
3. Depuis la liste filtrée « Paiement en retard », la feuille s'ouvre sur « Paiement attendu ».
4. La feuille d'une classe liste ses élèves actifs, garde le compte « n sur N notées » et chaque ligne écrit sa trace
   selon la partie 5.
5. Les cinq états ; captures à 390, 1280 et 1440.
6. Preuve du directeur en production : un rappel de paiement envoyé depuis la liste filtrée, la trace vue dans le
   dossier.

## 5. Partie 3 : le lien du groupe WhatsApp de la classe

> **Remplacée par la décision 4 du 15/12** : pas de groupe par classe. La partie 3 devient **le registre des groupes
> WhatsApp de l'académie** : un seul endroit (les réglages de la direction), une ligne par groupe : nom, public
> (`familles`, `enseignants`, `equipe`, `autre`), lien d'invitation (`https://chat.whatsapp.com/…`, forme vérifiée par
> le serveur), qui l'a ajouté et quand. Table `private.whatsapp_groupes` (RLS, aucune politique), gestes `ajouter`,
> `modifier`, `retirer` au catalogue (capacité des réglages), lecture par la direction seulement. Le modèle 9 choisit
> un groupe de ce registre ; le serveur refuse un groupe `familles` pour un enseignant et `enseignants` pour une
> famille (C1 bis). Aucun lien n'est montré aux familles dans l'application. Ce qui suit dans ce § est caduc, gardé
> pour l'historique de la chaîne.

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

## 6. Demandes du 15/12 : A, B, C

Ajoutées par le directeur le 15/12/2026, après les parties 1, 2, 3 et 5. Elles réutilisent la feuille des modèles
(partie 1), la trace (partie 5) et l'ouvreur unique ; elles ne commencent qu'après elles.

### 6.1 A. Ajouter une sélection de personnes à un groupe WhatsApp existant

**Ce qui est faux ou bloqué d'abord.** Sans l'API de Meta, l'application ne peut ajouter personne à un groupe. Et un
groupe WhatsApp montre le numéro de chaque membre à tous les autres : la contrainte C1 bis (pas d'échange de numéros
entre enseignants et familles) s'applique ici comme à la partie 3. **Une sélection qui mêle enseignants et familles
est refusée par le serveur tant que le directeur n'a pas tranché Q2** ; une sélection de familles seules montre aussi
leurs numéros les unes aux autres, ce que le directeur doit accepter en connaissance de cause (Q14).

**La sélection.** Une page de la direction, « Inviter dans un groupe WhatsApp », ouverte depuis Élèves (pas de page
neuve à côté d'une ancienne : c'est un mode de la liste existante, avec sa barre de sélection, comme « Supprimer ces
comptes » et la relance groupée). Filtres lus par le serveur : genre (hommes, femmes), type (famille, élève adulte,
enseignant), âge (borne basse, borne haute ; l'âge de l'élève, celui de la fiche). Les enseignants ne sont dans cette
liste que si Q2 l'autorise. Le serveur rend la sélection sans numéro.

**Chemin a : le lien du groupe, une personne après l'autre.** L'administrateur colle le lien d'invitation du groupe
(ou choisit le lien d'une classe, partie 3), puis la file d'envoi (6.2) ouvre chaque conversation avec le modèle 9
prérempli. « Envoyer » dans WhatsApp, puis « Suivant » dans l'application. La trace s'écrit par personne (partie 5).
Bloqué avec le modèle 9 tant que Q2 n'est pas tranchée.

**Chemin b : l'export vCard (.vcf).** Un fichier de contacts de la sélection (prénom, nom, numéro), que
l'administrateur importe dans son téléphone, puis ajoute au groupe depuis WhatsApp.
- Réservé au rôle direction le plus haut (super administrateur, comme l'argent et la correction des comptes : C5),
  parce qu'il contient des numéros ; double vérification de la session (AAL2), comme les autres gestes sensibles.
- Écrit par le serveur : RPC `exporter_contacts_vcf(p_filtre jsonb, p_motif text, p_cle uuid)`, geste au catalogue,
  plafond par export (Q15), journal **à chaque export** (qui, quand, combien de personnes, filtre, motif ; jamais les
  numéros). Le fichier part directement au téléchargement, il n'est gardé nulle part côté serveur.
- Sur l'objet : la page dit « Dernier export : 23 contacts, par Salma, le 15 déc. à 10 h 20 » ; le journal de la
  direction porte chaque export.
- Ce qui n'est pas maîtrisé, à dire au directeur : une fois sur le téléphone, le fichier et les contacts échappent à
  l'application (aucune trace de leur usage, aucun effacement possible).

### 6.2 B. Un message à plusieurs personnes : la file d'envoi

**La chaîne.** L'administrateur filtre une liste (Élèves, ses filtres actuels, ou la sélection de 6.1), coche des
lignes, choisit « Écrire sur WhatsApp » dans la barre de sélection, choisit un modèle. La feuille devient une file :
« 1 sur 12 : Karim (famille de Yusuf) », le texte prérempli de cette personne, « Ouvrir dans WhatsApp ». Après
« Envoyer » dans WhatsApp, l'administrateur revient : « Le message est-il parti ? » puis **« Oui, noter et
suivant »**, « Non, suivant » ou « Arrêter ». La trace s'écrit par personne (partie 5) ; la file garde où l'on en est
(« 5 sur 12 notées »), dans la page tant qu'elle est ouverte. Une personne sans numéro est sautée avec sa raison,
lisible à la fin (« 2 sans numéro : Yusuf Benali, Maryam Diallo »). Un modèle impossible pour une personne (un champ
inconnu) la saute de même ; aucun texte à trous ne part.

**Base de données.** Aucune table neuve : la file vit dans la page. `preparer_whatsapp_modele` (partie 1) est appelée
par personne au moment de son tour ; `noter_contact_eleve` écrit la trace. Plafond de la file (Q15).

**Option b : la liste de diffusion WhatsApp Business.** Le même export vCard (6.1, mêmes droits, même journal) sert à
créer une liste de diffusion dans WhatsApp Business. Limite de WhatsApp, à dire en clair à côté du bouton : seules les
personnes qui ont enregistré le numéro de l'académie dans leurs contacts reçoivent les messages d'une liste de
diffusion. L'application ne peut ni le savoir ni le vérifier ; aucune trace « contacté » n'est écrite pour une
diffusion (rien ne prouve qu'elle est arrivée).

### 6.3 C. Envoyer une fiche par WhatsApp

Réécrite le 15/12/2026 : le directeur veut **un bouton**, comme sur les fiches imprimables du LOT 7, qui ouvre la
conversation WhatsApp de la bonne personne avec le document et un message prérempli. Ce n'est pas un QR code (la
version précédente de cette section était un contresens).

**Faits relevés dans le dépôt (15/12/2026).**
- **L'application en production est une PWA Flutter web, seulement.** `flutter-deploy.yml` ne construit que
  `flutter build web` (Vercel, `app.rewayahacademy.com`). Les dossiers `android/`, `ios/`, `windows/` existent et la CI
  compile `apk` et `windows` sur `main` pour vérifier que le code compile, mais aucune version native n'est
  distribuée. Tout ce qui suit est donc fait par le navigateur.
- **Comment le LOT 7 partage aujourd'hui** (`lib/features/fiche_partage/fiche_partage_page.dart`) : trois boutons,
  « Imprimer » (la feuille A4 peinte en PNG puis la fenêtre d'impression du navigateur,
  `lib/core/fiche_partage/impression_fiche_web.dart`), « Enregistrer l'image » (téléchargement,
  `core/tc_telechargement/port_enregistrement_fichier.dart`) et « Partager » (la story, par le port
  `core/partage_offre/port_partage_offre.dart` et son adaptateur `core/partage_offre/partage_appareil_web.dart`,
  **l'API Web Share du navigateur** écrite en interopérabilité JS, sans `share_plus` ; elle sait dire si le navigateur
  partage un fichier, du texte seulement, ou rien : `NiveauPartage`). La fiche est peinte dans le navigateur à partir
  de `fiche_eleve_direction` et `dossier_eleve` ; **elle n'est stockée nulle part** côté serveur.
- **Le lien de conversation directe ne porte que du texte.** `wa.me/<numéro>?text=…`, `web.whatsapp.com/send?…` et
  l'adresse `intent://send/?phone=…&text=…` n'ont aucun paramètre de fichier ; c'est vrai aussi depuis une PWA, qui
  n'a pas d'autre moyen d'ouvrir une conversation précise. **Un seul toucher qui ouvre la bonne conversation avec le
  fichier déjà joint est impossible sans l'API de Meta.**
- **Les liens signés existent** : `supabase/functions/_shared/r2/signature.ts` est le seul fichier autorisé à signer une
  requête R2 ; `message-images-lecture` en est le modèle (l'autorisation est jugée en base, puis un GET signé valable
  1 heure). Aucun dépôt de fiche dans R2 n'existe.
- **Le presse-papiers d'image** : Flutter (`Clipboard`) ne copie que du texte. Aucun `ClipboardItem` n'existe dans
  `lib/`. Il faut une petite interopérabilité JS (`navigator.clipboard.write` avec un `ClipboardItem` `image/png`),
  comme `partage_appareil_web.dart` le fait pour le partage. Elle demande une page sûre (HTTPS) et un geste de la
  personne ; elle est connue sur Chrome et Edge, plus récente sur Safari et Firefox. **Non essayée par l'agent** : à
  prouver sur l'ordinateur du directeur avant d'être promise.

**Les trois chemins, et ce qu'ils valent.**

| Chemin | Ce que fait le bouton | Bonne conversation ? | Document joint ? | Ce qui manque |
| :--- | :--- | :--- | :--- | :--- |
| a. Lien vers le document | Ouvre la conversation de la bonne personne (ouvreur unique) avec le message et un lien vers la fiche | Oui | Non : un lien, pas un fichier | Le stockage de la fiche (PNG déposé dans R2 par une fonction neuve, autorisée en base) et un lien privé : soit un lien signé à durée courte, soit une page de l'application qui demande la connexion du tuteur (elle n'existe pas : la fiche n'est montrée qu'à la direction). Un lien signé qui expire en 1 heure sera mort quand la famille l'ouvrira le lendemain ; un lien long se transfère à n'importe qui (Q16) |
| b. Partage du téléphone | Web Share avec le fichier et le texte : la feuille de partage du système s'ouvre, la personne choisit WhatsApp puis le contact | Non : il faut choisir le contact | Oui | Le choix du contact à la main. Et WhatsApp ne garde pas toujours le texte avec une image (selon le téléphone et la version) : à essayer sur le téléphone du directeur |
| c. Ordinateur : image copiée | Un toucher copie l'image dans le presse-papiers et ouvre WhatsApp Web sur la bonne conversation avec le texte ; l'administrateur colle l'image (Ctrl+V) puis envoie | Oui | Oui, après Ctrl+V | Un collage à la main ; l'interopérabilité du presse-papiers à écrire et à prouver ; l'image doit être prête avant le toucher (peinte à l'affichage de la page), sinon le navigateur perd le geste et refuse la copie |

**Recommandation : un seul bouton « Envoyer par WhatsApp », qui choisit selon l'appareil.**
- **Sur ordinateur : chemin c.** C'est le plus proche de « un bouton, le document plus le message, sur la bonne
  conversation » : la conversation est la bonne, le texte est prérempli, l'image est dans le presse-papiers, l'avis en
  haut dit « L'image est copiée : collez-la dans la conversation (Ctrl+V). » Si la copie échoue, le bouton ouvre quand
  même la conversation avec le texte et l'avis dit « L'image n'a pas pu être copiée : enregistrez-la puis joignez-la. »
  (« Enregistrer l'image » existe déjà sur la page).
- **Sur téléphone : chemin b**, parce qu'il est le seul qui joint le fichier ; l'avis dit avant d'ouvrir « Choisissez
  WhatsApp, puis Karim (famille de Yusuf). » Le texte part dans le partage ; s'il est perdu par WhatsApp, le bouton
  secondaire « Ouvrir la conversation de Karim » (chemin sans fichier, ouvreur unique) envoie le texte seul.
- **Chemin a : non recommandé pour la première PR.** Il demande un stockage de fiches d'enfants hors de l'application
  et un lien qui se transfère ; il ne vient qu'après une décision du directeur sur la durée et la protection (Q16).
- **Impossible, dit en clair** : ouvrir la bonne conversation **avec le fichier déjà joint**, en un toucher, sans
  geste de plus (collage ou choix du contact). Seule l'API de Meta le permettrait.

**Chaîne des conséquences.** Le bouton se pose dans la rangée des boutons existants de la fiche (Imprimer, Enregistrer
l'image, Partager), à la fin, sans rien déplacer. La personne visée : le tuteur titulaire, ou l'élève adulte (même
lecture que `whatsapp_fiche_direction`, au toucher, journalisée côté serveur). Le texte est un modèle (« Fiche de
{prenom} », à valider avec les autres, §8) dans la langue de la famille. La trace suit la partie 5 (« Le message
est-il parti ? »). États : pas de numéro (l'avis le dit, « Enregistrer l'image » reste) ; hors connexion (bouton non
proposé) ; navigateur sans partage de fichier sur téléphone (seul le chemin texte est proposé, dit en une phrase).
Rien n'est écrit à l'ouverture de la page ni à l'impression.

**Critères d'acceptation (PR C).** Sur l'ordinateur du directeur (Chrome) : un toucher ouvre WhatsApp Web sur la
conversation de la famille de test avec le texte, et Ctrl+V colle l'image de la fiche ; sur son téléphone Android : le
partage propose WhatsApp avec l'image, et l'on vérifie si le texte suit ; les refus disent leur cause ; aucun nouveau
stockage de fiche ; captures en fr, en et ar.

## 7. Ordre des PR et estimation

Demande du directeur (15/12/2026) : **2 à 3 jours pour les parties 1, 2, 3 et 5 ; A, B et C ensuite.**

| PR | Partie | Dépend de | Migration | Estimation de l'agent |
| :--- | :--- | :--- | :--- | :--- |
| 1 | Partie 1 : écrire avec un modèle | Textes validés (§8), Q3, Q4, Q5, Q7 | Oui (`whatsapp_modeles`, `preparer_whatsapp_modele`) | 2 jours |
| 2 | Partie 5 : la trace | PR 1 ; Q1, Q6 | Oui (remplacement de `whatsapp_fiche_direction`, colonne `contact_modele`) | 1 jour |
| 3 | Partie 2 : les listes | PR 1 et PR 2 ; Q8 | Seulement la lecture de la feuille d'une classe | 1 jour et demi |
| 4 | Partie 3 : le groupe de la classe | Q2 (bloquant), Q9, Q10, Q11 | Oui (colonne, geste, lecture) | 2 jours (2 et demi avec Q10) |
| 5 | B : la file d'envoi (sans export) | PR 1 et PR 2 | Non | 1 jour et demi |
| 6 | A : la sélection, chemin a ; et l'export vCard (A et B, option b) | PR 5 ; Q2, Q14, Q15 | Oui (lecture de la sélection, geste d'export) | 2 jours |
| 7 | C : envoyer une fiche par WhatsApp (chemins b et c) | PR 1 et PR 2 ; essai du presse-papiers sur l'ordinateur du directeur | Non | 1 jour et demi |

**Écart à dire au directeur** : l'estimation de l'agent pour 1, 2, 3 et 5 est d'environ **6 jours et demi**, pas 2 à
3. Tenir 2 à 3 jours demande de couper : la partie 3 attend Q2 de toute façon ; sans elle, 1 + 5 + 2 font environ
4 jours et demi. Ces chiffres sont des estimations de travail d'agent, sans l'attente des validations ni la preuve en
production. A, B et C ajoutent environ 5 jours.

La partie 5 passe avant la partie 2 : chaque entrée neuve des listes écrit alors la trace dès le premier jour. Une PR
par partie ; les agents ouvrent les PR, le pilote fusionne et installe les migrations.

## 8. Les modèles (textes confirmés par le directeur le 15/12/2026)

Les 17 modèles, en fr, en et ar. Une seule version par modèle : elle reprend la liste des modèles et leurs champs
donnés au directeur par le coordinateur, et les faits vérifiés par l'agent (Classe se dit « فصل » en arabe, jamais
« حلقة » ; aucun message ne dit que le travail du cours est dans l'application ; le paiement se fait dans l'application,
rubrique « Paiements » ; l'ouverture « Assalamou alaykum » et les titres Sayyid, Sayyida décidés le 15/12, §0 bis ; la
signature de l'académie, proposition de Q4). Le directeur les a confirmés le
15/12/2026 ; la migration WHATSAPP-MODELES les sème, et ils restent modifiables dans les réglages.

### 8.1 Les champs

| Champ | D'où il vient (lu par le serveur) | Exemple fictif |
| :--- | :--- | :--- |
| `{prenomTuteur}` | Le prénom de la personne à qui l'on écrit : tuteur titulaire, élève adulte, enseignant ou candidat | Karim |
| `{prenom}` | Le prénom de l'élève | Yusuf |
| `{classe}` | Le nom de la classe | Al-Fajr 3 |
| `{jour}` | Le ou les jours de la semaine, dans la langue du message | lundi et jeudi |
| `{heure}` | L'heure dans le fuseau de la personne | 18:00 |
| `{heureMecque}` | La même heure à La Mecque (« Heure de La Mecque », toujours en second) | 20:00 |
| `{date}` | La date que le modèle nomme (séance, premier cours, suspension, début d'un horaire) | lundi 5 janvier |
| `{mois}` | Le mois de la facture non financée | décembre |
| `{manque}` | Ce qui manque, en mots (`relance_manques_eleve`, ou la candidature) | sa photo et la fiche d'inscription à terminer |
| `{lien}` | Le lien d'invitation du groupe de la classe (partie 3) | https://chat.whatsapp.com/AbCdEfGhIjKlMnOpQrStUv |
| `{titre}` | Modèles 12 à 16 : le mot de l'application pour le titre (clés i18n `sayyid` / `sayyida` de `tc.groupe.enseignant`, dans la langue du message) ; vide si le genre est inconnu ; jamais écrit en dur (décision 3, tranchée le 15/12) | (mot de l'application) |
| `{nomGroupe}` | Le nom d'un groupe WhatsApp de l'académie (registre du §5) | Parents des classes d'enfants |

**Crochets** : `[A / B]` donne la forme A pour le tuteur et la forme B pour l'élève adulte ; le serveur garde l'une
ou l'autre. Un modèle dont un champ est inconnu n'est pas proposé (partie 1) : aucun texte à trous ne part.

Règles communes : aucun montant, aucune coordonnée de paiement, aucun lien externe sauf `{lien}` (modèle 9) ; ferme et
bienveillant ; accords de genre évités quand le serveur ne rend pas le genre ; « Rejoindre » / « Join » / « انضمام »,
les mots de l'application ; deux dernières lignes : « #RA_STAFF » puis « Rewayah Academy » (décision 2).

### 8.2 Familles et élèves adultes

**1. Bienvenue**
- fr : Assalamou alaykum {prenomTuteur},
  Bienvenue à Rewayah Academy. [Le compte de {prenom} est prêt / Votre compte est prêt]. Ce qu'il reste à faire est sur votre accueil, dans l'application.
  #RA_STAFF
  Rewayah Academy
- en : Assalamu alaykum {prenomTuteur},
  Welcome to Rewayah Academy. [{prenom}'s account is ready / Your account is ready]. What is left to do is on your home page, in the app.
  #RA_STAFF
  Rewayah Academy
- ar : السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
  مرحبًا بكم في Rewayah Academy. [حساب {prenom} جاهز / حسابك جاهز]. ما بقي تجدونه في الصفحة الرئيسية في التطبيق.
  بارك الله فيكم.
  #RA_STAFF
  Rewayah Academy

**2. Il manque au dossier**
- fr : Assalamou alaykum {prenomTuteur},
  Il manque encore [au dossier de {prenom} / à votre dossier] : {manque}. Cela se fait en quelques minutes dans l'application, depuis votre accueil.
  Merci.
  #RA_STAFF
  Rewayah Academy
- en : Assalamu alaykum {prenomTuteur},
  [{prenom}'s file / Your file] is still missing: {manque}. It takes a few minutes in the app, from your home page.
  Thank you.
  #RA_STAFF
  Rewayah Academy
- ar : السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
  ما زال [ملف {prenom} / ملفك] ينقصه: {manque}. يتمّ ذلك في دقائق من التطبيق، من الصفحة الرئيسية.
  بارك الله فيكم.
  #RA_STAFF
  Rewayah Academy

**3. Classe attribuée**
- fr : Assalamou alaykum {prenomTuteur},
  [{prenom} a sa place / Vous avez votre place] dans la classe {classe} : le {jour} à {heure} ({heureMecque} à La Mecque). Le jour du cours, le bouton « Rejoindre » est sur votre accueil, dans l'application.
  #RA_STAFF
  Rewayah Academy
- en : Assalamu alaykum {prenomTuteur},
  [{prenom} has a place / You have a place] in the {classe} class: {jour} at {heure} ({heureMecque} in Makkah). On class day, the "Join" button is on your home page, in the app.
  #RA_STAFF
  Rewayah Academy
- ar : السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
  [لـ{prenom} مكانٌ / لك مكانٌ] في فصل {classe}: يوم {jour} الساعة {heure} ({heureMecque} بتوقيت مكة المكرمة). يوم الحصة تجدون زرّ «انضمام» في الصفحة الرئيسية في التطبيق.
  بارك الله فيكم.
  #RA_STAFF
  Rewayah Academy

**4. Rappel premier cours**
- fr : Assalamou alaykum {prenomTuteur},
  [Le premier cours de {prenom} / Votre premier cours] dans la classe {classe} a lieu le {date} à {heure} ({heureMecque} à La Mecque). Le bouton « Rejoindre » apparaît sur votre accueil, dans l'application. Merci d'être à l'heure.
  #RA_STAFF
  Rewayah Academy
- en : Assalamu alaykum {prenomTuteur},
  [{prenom}'s first class / Your first class] in {classe} is on {date} at {heure} ({heureMecque} in Makkah). The "Join" button appears on your home page, in the app. Please be on time.
  #RA_STAFF
  Rewayah Academy
- ar : السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
  [أوّل حصة لـ{prenom} / أوّل حصة لك] في فصل {classe} يوم {date} الساعة {heure} ({heureMecque} بتوقيت مكة المكرمة). يظهر زرّ «انضمام» في الصفحة الرئيسية في التطبيق. نرجو الحضور في الموعد.
  بارك الله فيكم.
  #RA_STAFF
  Rewayah Academy

**5. Absence** (proposé seulement quand la présence de la séance est `absente`, jamais une présence pas encore connue)
- fr : Assalamou alaykum {prenomTuteur},
  [{prenom} n'a pas assisté / Vous n'avez pas assisté] à la séance de {classe} du {date}. Chaque séance compte pour la progression. Si quelque chose empêche de venir, dites-le-nous ici.
  #RA_STAFF
  Rewayah Academy
- en : Assalamu alaykum {prenomTuteur},
  [{prenom} did not attend / You did not attend] the {classe} session on {date}. Every session counts for progress. If something is getting in the way, tell us here.
  #RA_STAFF
  Rewayah Academy
- ar : السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
  [سُجِّل غياب {prenom} / سُجِّل غيابك] عن حصة {classe} يوم {date}. كلّ حصة لها أثرها في التقدّم. وإن كان هناك ما يمنع من الحضور فأخبرونا هنا.
  بارك الله فيكم.
  #RA_STAFF
  Rewayah Academy

**6a. Paiement attendu, avant la suspension** (`{date}` : le jour de suspension de la politique en vigueur)
- fr : Assalamou alaykum {prenomTuteur},
  Le paiement de {mois} [pour {prenom} / ] n'est pas encore reçu. Il se règle dans l'application, rubrique « Paiements ». Sans paiement, l'accès aux cours est suspendu le {date}.
  Merci.
  #RA_STAFF
  Rewayah Academy
- en : Assalamu alaykum {prenomTuteur},
  The {mois} payment [for {prenom} / ] has not been received yet. It is paid in the app, under "Payments". Without payment, access to classes is suspended on {date}.
  Thank you.
  #RA_STAFF
  Rewayah Academy
- ar : السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
  لم يصلنا بعدُ دفعُ شهر {mois} [لـ{prenom} / ]. يتمّ الدفع من التطبيق، في صفحة «المدفوعات». وإن لم يتمّ الدفع يُعلَّق الوصول إلى الحصص يوم {date}.
  بارك الله فيكم.
  #RA_STAFF
  Rewayah Academy

**6b. Paiement attendu, après la suspension**
- fr : Assalamou alaykum {prenomTuteur},
  [L'accès de {prenom} aux cours / Votre accès aux cours] est suspendu : le paiement de {mois} n'est pas reçu. Dès qu'il l'est, dans l'application, rubrique « Paiements », l'accès revient aussitôt.
  #RA_STAFF
  Rewayah Academy
- en : Assalamu alaykum {prenomTuteur},
  [{prenom}'s access / Your access] to classes is suspended: the {mois} payment has not been received. As soon as it is paid in the app, under "Payments", access comes back right away.
  #RA_STAFF
  Rewayah Academy
- ar : السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
  [عُلِّق وصول {prenom} / عُلِّق وصولك] إلى الحصص لأنّ دفع شهر {mois} لم يصل. وبمجرّد الدفع من التطبيق، في صفحة «المدفوعات»، يعود الوصول فورًا.
  #RA_STAFF
  Rewayah Academy

**7. Séance reportée** (aucun mot de rattrapage : `mots-rewayah`, lot SNT)
- fr : Assalamou alaykum {prenomTuteur},
  La séance de {classe} du {date} est reportée. La nouvelle date sera dans l'application dès qu'elle est fixée.
  #RA_STAFF
  Rewayah Academy
- en : Assalamu alaykum {prenomTuteur},
  The {classe} session on {date} is postponed. The new date will be in the app as soon as it is set.
  #RA_STAFF
  Rewayah Academy
- ar : السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
  أُجِّلت حصة {classe} يوم {date}. سيظهر الموعد الجديد في التطبيق فور تحديده.
  #RA_STAFF
  Rewayah Academy

**8. Changement d'horaire**
- fr : Assalamou alaykum {prenomTuteur},
  À partir du {date}, [le cours de {prenom} / votre cours] dans la classe {classe} a lieu le {jour} à {heure} ({heureMecque} à La Mecque). L'horaire à jour est dans l'application.
  #RA_STAFF
  Rewayah Academy
- en : Assalamu alaykum {prenomTuteur},
  From {date}, [{prenom}'s class / your class] in {classe} takes place on {jour} at {heure} ({heureMecque} in Makkah). The updated schedule is in the app.
  #RA_STAFF
  Rewayah Academy
- ar : السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
  ابتداءً من {date}، تكون [حصة {prenom} / حصتك] في فصل {classe} يوم {jour} الساعة {heure} ({heureMecque} بتوقيت مكة المكرمة). الموعد المحدَّث في التطبيق.
  #RA_STAFF
  Rewayah Academy

**9. Lien d'un groupe WhatsApp de l'académie** (le serveur refuse un groupe de familles pour un enseignant et un groupe d'enseignants pour une famille, C1 bis)
- fr : Assalamou alaykum {prenomTuteur},
  Voici le lien du groupe WhatsApp « {nomGroupe} » de Rewayah Academy : {lien}
  Dans ce groupe, chaque membre voit le numéro des autres.
  #RA_STAFF
  Rewayah Academy
- en : Assalamu alaykum {prenomTuteur},
  Here is the link to the Rewayah Academy WhatsApp group "{nomGroupe}": {lien}
  In this group, every member can see the others' numbers.
  #RA_STAFF
  Rewayah Academy
- ar : السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
  هذا رابط مجموعة واتساب «{nomGroupe}» التابعة لـRewayah Academy: {lien}
  في هذه المجموعة يرى كلّ عضو أرقام الآخرين.
  #RA_STAFF
  Rewayah Academy

**10. Toujours en attente** (élève « À placer » ; aucune place promise)
- fr : Assalamou alaykum {prenomTuteur},
  Il n'y a pas encore de place [pour {prenom} / pour vous] à l'horaire demandé. Les horaires ouverts sont dans l'application : vous pouvez en choisir un autre.
  #RA_STAFF
  Rewayah Academy
- en : Assalamu alaykum {prenomTuteur},
  There is no place yet [for {prenom} / for you] at the requested time. The open times are in the app: you can choose another one.
  #RA_STAFF
  Rewayah Academy
- ar : السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
  لا يوجد بعدُ مكانٌ [لـ{prenom} / لك] في الموعد المطلوب. المواعيد المتاحة في التطبيق، ويمكنكم اختيار موعد آخر.
  #RA_STAFF
  Rewayah Academy

**11. Confirmer le numéro**
- fr : Assalamou alaykum {prenomTuteur},
  Ce numéro WhatsApp est celui que nous avons [pour la famille de {prenom} / pour vous]. Pouvez-vous confirmer qu'il est le bon, en répondant ici ?
  #RA_STAFF
  Rewayah Academy
- en : Assalamu alaykum {prenomTuteur},
  This is the WhatsApp number we have [for {prenom}'s family / for you]. Can you confirm it is the right one by replying here?
  #RA_STAFF
  Rewayah Academy
- ar : السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
  هذا رقم الواتساب المسجَّل لدينا [لعائلة {prenom} / لك]. هل تؤكدون أنه الرقم الصحيح بالردّ هنا؟
  #RA_STAFF
  Rewayah Academy

### 8.3 Candidats et enseignants

`{prenomTuteur}` est ici le prénom du candidat ou de l'enseignant ; `{titre}` est le mot de l'application (clé i18n `sayyid` / `sayyida`), vide quand le genre est inconnu ; jamais écrit en dur (décision 3 du 15/12). Mots du candidat : « Votre candidature » (طلب
ترشحك), « Faisons connaissance » (لنتعارف), « Bienvenue dans l'équipe » (مرحبًا بك في الفريق), jamais un nom de salle.

**12. Candidature : il manque**
- fr : Assalamou alaykum {titre} {prenomTuteur},
  Il manque encore à votre candidature : {manque}. Vous pouvez l'ajouter dans l'application, dans « Votre candidature ».
  #RA_STAFF
  Rewayah Academy
- en : Assalamu alaykum {titre} {prenomTuteur},
  Your application is still missing: {manque}. You can add it in the app, under "Your application".
  #RA_STAFF
  Rewayah Academy
- ar : السلام عليكم ورحمة الله وبركاته {titre} {prenomTuteur}،
  ما زال ينقص طلب ترشحك: {manque}. يمكنك إضافته من التطبيق، في «طلب ترشحك».
  بارك الله فيك.
  #RA_STAFF
  Rewayah Academy

**13. Faisons connaissance** (aucune date promise que le serveur ne tient pas)
- fr : Assalamou alaykum {titre} {prenomTuteur},
  Votre candidature avance : nous aimerions faire connaissance. La suite est dans l'application, dans « Faisons connaissance ».
  #RA_STAFF
  Rewayah Academy
- en : Assalamu alaykum {titre} {prenomTuteur},
  Your application is moving forward: we would like to get to know you. The next step is in the app, under "Let's get to know each other".
  #RA_STAFF
  Rewayah Academy
- ar : السلام عليكم ورحمة الله وبركاته {titre} {prenomTuteur}،
  تقدّم طلب ترشحك، ونودّ أن نتعارف. الخطوة التالية في التطبيق، في «لنتعارف».
  بارك الله فيك.
  #RA_STAFF
  Rewayah Academy

**14. Bienvenue dans l'équipe**
- fr : Assalamou alaykum {titre} {prenomTuteur},
  Bienvenue dans l'équipe de Rewayah Academy. Il vous reste à configurer votre espace, dans l'application.
  #RA_STAFF
  Rewayah Academy
- en : Assalamu alaykum {titre} {prenomTuteur},
  Welcome to the Rewayah Academy team. You still need to set up your space, in the app.
  #RA_STAFF
  Rewayah Academy
- ar : السلام عليكم ورحمة الله وبركاته {titre} {prenomTuteur}،
  مرحبًا بك في فريق Rewayah Academy. بقي أن تهيّئ مساحتك في التطبيق.
  بارك الله فيك.
  #RA_STAFF
  Rewayah Academy

**15. Point de fin de séance à remplir**
- fr : Assalamou alaykum {titre} {prenomTuteur},
  Le point de fin de séance de {classe} du {date} n'est pas encore rempli. Il se remplit dans l'application.
  Merci.
  #RA_STAFF
  Rewayah Academy
- en : Assalamu alaykum {titre} {prenomTuteur},
  The end-of-session check for {classe} on {date} is not filled in yet. It is filled in in the app.
  Thank you.
  #RA_STAFF
  Rewayah Academy
- ar : السلام عليكم ورحمة الله وبركاته {titre} {prenomTuteur}،
  لم يُملأ بعدُ ملخّص نهاية الحصة لفصل {classe} يوم {date}. يُملأ من التطبيق.
  بارك الله فيك.
  #RA_STAFF
  Rewayah Academy

**16. Coordonnées de versement manquantes**
- fr : Assalamou alaykum {titre} {prenomTuteur},
  Vos coordonnées de versement manquent encore. Sans elles, la paie ne peut pas être versée. Elles se saisissent dans l'application, dans « Mes coordonnées de versement ».
  #RA_STAFF
  Rewayah Academy
- en : Assalamu alaykum {titre} {prenomTuteur},
  Your payment details are still missing. Without them, your pay cannot be sent. You can enter them in the app, under "My payment details".
  #RA_STAFF
  Rewayah Academy
- ar : السلام عليكم ورحمة الله وبركاته {titre} {prenomTuteur}،
  ما زالت بيانات التحويل الخاصة بك ناقصة، ولا يمكن تحويل مستحقاتك دونها. تُدخَل من التطبيق، في «بيانات التحويل الخاصة بي».
  بارك الله فيك.
  #RA_STAFF
  Rewayah Academy

### 8.4 Tous

**17. Message libre** (l'ouverture et la signature seulement ; l'administrateur écrit le reste dans WhatsApp)
- fr : Assalamou alaykum {prenomTuteur},
  (votre message)
  #RA_STAFF
  Rewayah Academy
- en : Assalamu alaykum {prenomTuteur},
  (your message)
  #RA_STAFF
  Rewayah Academy
- ar : السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
  (رسالتكم)
  #RA_STAFF
  Rewayah Academy

### 8.5 À vérifier avant validation

- « Le jour du cours, le bouton « Rejoindre » est sur votre accueil » (3, 4) : vrai d'après l'accueil actuel du tuteur
  et de l'adulte ; le moment exact où il apparaît n'est pas dit ; le directeur le relit en production.
- 6a : le jour de suspension vient de la politique en vigueur (`jour_suspension`) ; le modèle n'est pas proposé s'il est
  passé (6b prend la place) ni si une bourse de 100 % couvre le mois.
- 10 : « vous pouvez en choisir un autre » suppose que la famille voit les horaires ouverts (LOT 3B,
  `relancer_eleves_a_placer`) ; à vérifier en production.
- 16 : « la paie ne peut pas être versée » : vrai d'après FINANCE-ENSEIGNANT (« Coordonnées manquantes ») ; à relire.
- Suggestion de l'agent, hors des 17 : le texte du bouton « Envoyer par WhatsApp » des fiches (§6.3), par exemple
  « Assalamou alaykum {prenomTuteur}, voici la fiche de {prenom}. » / « Assalamu alaykum {prenomTuteur}, here is
  {prenom}'s sheet. » / « السلام عليكم ورحمة الله وبركاته، هذه بطاقة {prenom}. » ; à valider avec les autres.
- 12, 13, 14, 15, 16 visent un enseignant ou un candidat : leur numéro vient de `lire_contact_candidature`
  (WHATSAPP-ENSEIGNANT), pas de `whatsapp_fiche_direction` ; la feuille de la partie 1 y est posée seulement si le
  directeur le veut (Q8).

## 9. Questions que seul le directeur peut trancher

Cherchées d'abord dans `docs/current/`, les migrations et `app_config` : aucune n'y a de réponse.

| N° | Question | Proposition | Ce qui a été relu |
| :--- | :--- | :--- | :--- |
| Q1 | Quand la trace s'écrit-elle : A (« Oui, noter le contact » au retour), B (« préparé » au toucher), C (« contacté » au toucher) ? | A | CONTRAT-COMPORTEMENT §0, §1 ; précédent `consigner_prevenu_candidat` |
| Q2 | Le groupe WhatsApp de classe contredit C1 bis (numéros des familles visibles de tous, et de l'enseignant s'il y est), le 16/11 (« pas sur WhatsApp ») et double la conversation de Classe : confirmez-vous la partie 3 ? Si oui, faut-il des communautés WhatsApp à groupe d'annonces (les numéros y seraient moins exposés ; non vérifié par l'agent, à vérifier dans WhatsApp) ? Et pour les classes d'adultes mixtes ? | Ne pas coder avant la réponse | DECISIONS-ARBITREES C1, C1 bis, C1 quater ; BUREAU-EQUIPE 16/11 ; MESSAGERIE-MATRICE |
| Q3 | Le message part-il dans la langue de la famille (`langue_communication`), changeable dans la feuille ? | Oui | A-FAIRE-LANGUES ; aucune règle sur les messages sortants |
| Q4 | Ouverture : **TRANCHÉ le 15/12** (« Assalamou alaykum », §0 bis). Reste la signature : aucune, « Rewayah Academy », ou « RA_STAFF » ? | « Rewayah Academy » | `voix-directeur` ; SOURCE-ANNONCES (signature RA_STAFF des annonces) |
| Q5 | Le rappel de paiement dit-il le mois et le jour de suspension ? Le montant ? | Mois et jour oui ; montant non | DECISION-TARIFS ; FAC-F-01 ; SOURCE-ANNONCES §2 |
| Q6 | Qui peut écrire avec un modèle et noter le contact : `eleves.voir_contact` ou `inscriptions.contacter` pour écrire, `eleves.noter` pour noter ? (La ligne 91 de l'inventaire, « une capacité par mission », est NON FAITE) | Les capacités existantes, sans en créer | CONTRAT-V1 §capacités ; INVENTAIRE ligne 91 |
| Q7 | Les textes des modèles se changent-ils par une PR (validés, figés), ou voulez-vous les modifier vous-même dans les réglages ? | Par PR en v1 | Règle 1 de CLAUDE.md (valeurs réglées) ; TEXTES-VALIDES |
| Q8 | Sur Classes : « Écrire aux familles sur WhatsApp » une par une (feuille de la classe), est-ce ce que vous voulez ? Faut-il aussi l'enseignant de la classe ? | Familles une par une ; enseignant non (il a son bouton) | WHATSAPP-ENSEIGNANT (« seulement le bouton en haut et c'est tout ») |
| Q9 | Le lien du groupe : visible du tuteur et de l'élève adulte placés ; et de l'enseignant ? Une notification aux familles quand il est ajouté ? | Enseignant non ; pas de notification | C1 bis ; CONTRAT-COMPORTEMENT §1.2 |
| Q10 | Quand un élève quitte la classe, le dossier de la classe doit-il dire « À retirer du groupe WhatsApp » avec « C'est fait » ? | Oui | Aucune règle existante |
| Q11 | Libellé côté famille : « Rejoindre le groupe WhatsApp de la classe » (le mot WhatsApp lève la confusion avec « Rejoindre » la séance et avec « groupe » pour Classe) ? À ajouter à `mots-rewayah` | Oui | `mots-rewayah` §2 |
| Q12 | En arabe, Classe se dit « فصل » dans l'application ; un message WhatsApp suit-il les mêmes mots que l'application (et non « حلقة ») ? | Oui, « فصل » | `mots-rewayah` ; `ar.i18n.json` |
| Q13 | La partie 4 n'est pas dans la commande : est-ce voulu ? | | Commande du 15/12 |
| Q14 | A : une sélection de familles seules dans un même groupe WhatsApp montre leurs numéros les unes aux autres. L'acceptez-vous ? Et avec des enseignants (C1 bis) ? | Familles seules, après votre accord ; jamais avec des enseignants sans réponse à Q2 | DECISIONS-ARBITREES C1 bis, C1 quater |
| Q15 | A et B : combien de personnes au plus par export vCard et par file d'envoi ? (Un plafond que vous réglez, dans `app_config`, jamais une constante) | Un réglage, valeur à fixer par vous | Aucun réglage existant ; la relance groupée a son plafond (`ElevesPage.plafondRelance`) |
| Q16 | C, chemin a (un lien vers la fiche dans le message) : le voulez-vous plus tard ? Il faut alors stocker la fiche d'un enfant hors de l'application, et choisir entre un lien qui expire vite (mort le lendemain) et un lien long (qui se transfère à n'importe qui) | Non pour la première PR ; chemins b et c | `_shared/r2/signature.ts`, `message-images-lecture` (liens d'1 heure) |
| Q17 | C : la story aussi, ou la feuille A4 seulement, avec le bouton « Envoyer par WhatsApp » ? | Les deux, au choix du format déjà affiché | LOT 7 |

## 10. Hors périmètre

- L'API WhatsApp de Meta, l'envoi automatique, les messages en masse.
- Les candidats enseignants (WHATSAPP-ENSEIGNANT livré) et les demandes d'admission sans élève (elles gardent
  « Ouvrir WhatsApp »).
- Toute modification des relances automatiques de paiement.
