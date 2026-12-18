# H12 : profils et réglages (18/12/2026)

Directeur, 18/12/2026 : « Il faut revoir […] toutes les pages de profil et de paramètres. Ils ne sont pas complets.
S'il y a des fonctionnalités doubles dans ces pages, tu les supprimes. Et s'il y en a qui ne servent à rien, tu actives
leur logique ou bien tu les supprimes. Il faut permettre aux gens de modifier leurs infos en toute sécurité. » Et :
« les états de chargement partout ».

Branche `claude/h12-profils-reglages`, PR brouillon. Statut : **à livrer, rien n'est prouvé en production.**

## 0. D'abord ce qui est faux, bloqué ou non prouvé

1. **Le changement d'adresse n'est sûr que si « Secure email change » est activé dans le projet de production**
   (Authentication, Providers, Email). Activé, le service exige l'ouverture d'un lien envoyé à l'adresse actuelle ET
   d'un lien envoyé à la nouvelle : une session volée ne suffit pas à détourner le compte. Désactivé, le seul lien part
   à la nouvelle adresse, et quiconque tient une session ouverte peut changer l'adresse. Ce réglage ne se lit pas en SQL :
   **non vérifié**. `supabase/config.toml` (local) l'a activé (`double_confirm_changes = true`). À vérifier par le
   pilote ou le directeur avant la fusion. L'écran dit vrai dans les deux cas (« Si un lien arrive aussi à …,
   ouvrez-le aussi »).
2. **Les modèles de courriel `email_change` et `email_changed_notification` existent dans le dépôt**
   (`supabase/templates/`), mais leur présence dans le projet de production n'est **pas vérifiée** (ils se collent à la
   main, `docs/current/COURRIELS/SUPABASE-AUTH-A-COLLER.md`, qui dit encore qu'aucun écran ne propose ce changement :
   c'est faux après ce lot). Sans eux, le courriel part avec le modèle anglais par défaut de Supabase.
3. **Il n'y a pas de mot de passe à changer** : en production on entre par un code ou un lien reçu par courriel, ou par
   Google (`service_auth.dart`, mot de passe seulement sous `DEMO_AUTH`). Aucun écran de mot de passe n'est donc ajouté ;
   la page « Connexion et sécurité » le dit déjà (méthode de connexion).
4. **Le téléphone n'existe nulle part en base** (`profiles`, `teacher_profiles`, `households`, `student_profiles` lus
   en production le 18/12) : rien n'est ajouté. Le porter demande une décision du directeur (colonne, usage, qui le voit).
5. **La migration `20261218400000_h12_trace_compte.sql` n'est pas installée** : c'est le pilote qui l'installe.
6. Le changement de ville (et donc de fuseau) du tuteur et de l'enseignant n'est pas repris dans ce lot (§6) : il a
   deux éditeurs qui n'écrivent pas la même chose. Ce lot ne l'a pas corrigé, il le signale.

## 1. Inventaire, page par page (lu dans `lib/core/router/routes.dart` et `app_router.dart`)

« Branché » : l'élément écrit vraiment en production (un port branché dans `main.dart`) ou ouvre une page qui le fait.
« Inerte » : rien ne se passe, ou il n'est jamais vu.

### Compte commun `/compte` (`ComptePage`) : élève standard, direction, comptable, contrôleur, associé (et l'enseignant qui y arrive par adresse)

| Élément | Ce qu'il fait | État avant H12 | Après H12 |
| :--- | :--- | :--- | :--- |
| Photo de l'en-tête | change sa photo (`photo_adulte_moi`) | branché | inchangé |
| Bibliothèque, Nos enseignants, sélecteur d'espaces | ouvrent leurs pages | branchés | inchangés |
| « Mes profils » (Foyer) | seulement `aUnFoyer` (tuteur) ; or `/compte` renvoie le tuteur à `/tuteur/compte` | jamais vu | inchangé (signalé, inoffensif) |
| « Appareils » | menait au **Foyer** (même cible que « Mes profils »), seulement pour le tuteur, jamais vu | **inerte, doublon** | **retiré** |
| Recevoir mes paiements | capacité du port | branché | inchangé |
| Préférences : langue, notifications, accessibilité | écrivent la langue du compte, les réglages push, ouvrent l'accessibilité | branchés | inchangés |
| Accord du journal des sorties, Sécurité (double vérification), Mes données | capacités servies | branchés | inchangés |
| **Informations personnelles** | — | **manquait** : la direction, le comptable, le contrôleur, l'associé ne voyaient ni ne changeaient leur nom ni leur adresse | **ajouté** (capacité adulte), ouvre `/compte/informations` |
| **Méthode de connexion** | — | **manquait** | **ajouté**, ouvre `/compte/connexion` |
| Aide, Informations légales, Se déconnecter, version | | branchés | inchangés |

### `/compte/reglages` (`ReglagesComptePage`)

Aucune ligne ne l'ouvrait (relevé : `Routes.compteReglages` n'est poussé nulle part). Thème, accessibilité, langue,
notifications : **doublon** des Préférences du Compte. **L'adresse revient au Compte** (le tuteur, comme avant, à
`/tuteur/compte`). La classe reste : elle est le corps de « Mon espace » de l'Interface guidée
(`MonEspaceAccessibilite`). Sa ligne « Appareils » (Foyer, seulement pour un tuteur, qui n'arrive jamais à « Mon espace »)
est **retirée**.

### Compte du tuteur `/tuteur/compte` (`CompteTuteurPage`) et ses sous-pages

| Page | État | Après H12 |
| :--- | :--- | :--- |
| `/tuteur/compte` : photo, Foyer, Paiements (capacité), Préférences, Informations personnelles, Méthode de connexion, Consentements, Sorties, Mes données, Aide (ligne du canal), Informations légales, Se déconnecter | branchés | inchangé |
| `informations` (`InformationsComptePage`) | prénom et nom modifiables (EDIT-INFOS-PERSO) ; adresse en lecture ; **langue en lecture seule = doublon** de Préférences > Langue ; fuseau et pays en lecture | **langue retirée** ; **adresse modifiable** par confirmation (§3) |
| `securite` (`SecuriteComptePage`) | méthode, adresse, deux phrases | **« Déconnecter mes autres appareils »** ajouté |
| `acces`, `paiements`, `consentements`, `sorties`, `mes-donnees` | branchés | inchangés |
| `aide` (`AideComptePage`) | **aucune ligne ne l'ouvrait** ; répétait la ligne du canal (« Aide et contact ») du Compte | **l'adresse revient au Compte** ; la classe reste pour `/eleve/aide` |
| `preferences`, `preferences/apparence`, `informations-legales` | déjà redirigées | inchangées |

### Foyer et fiche d'un élève (`/tuteur/foyer`, `/tuteur/foyer/:eleveId/...`)

Informations, inscription, interface, couleur, caméra, accès, finances, mouvements, appareils : relus, aucun doublon avec
le Compte (ce sont les réglages de l'enfant, pas du titulaire). Hors des corrections de ce lot.

### Enseignant `/enseignant/profil` (`ProfilEnseignantPage`)

| Élément | État | Après H12 |
| :--- | :--- | :--- |
| Photo, Présentation, Absences, Prière, Créneaux, Revenus, Contrats, Publication | branchés | inchangés |
| Identité pro : **Pays**, **Langues** | écrivaient après la fermeture de la feuille **sans aucune attente visible**, et un second appui ouvrait une seconde feuille (second envoi possible) | **attente visible** sur la valeur ; un second appui sur l'une des deux lignes ne fait rien pendant l'écriture (la ligne n'est pas grisée) |
| Identité pro : Fuseau (`FeuilleFuseau`, `maj_profil_enseignant(p_timezone)`) | branché, mais **n'écrit que le fuseau**, alors que `/ville` écrit la ville ET le fuseau | **signalé** (§6) |
| Informations personnelles, Méthode de connexion | pages communes | reçoivent le changement d'adresse et la déconnexion des autres appareils |
| Double vérification | capacité `peutActiverDoubleVerification` (direction seulement) | inchangé |
| Deux « Pays » (déclaré dans Identité pro, celui du fuseau dans Informations) | deux sens différents, tous deux vrais | signalé, non changé (décision des drapeaux du 03/12) |

### Élève mineur en Interface guidée : « Mon espace » (`MonEspaceAccessibilite` autour de `ReglagesComptePage`)

Identité, demande de présentation standard, thème, accessibilité, langue, lecture en grand, Mes données, se déconnecter :
branchés. Aucune information personnelle modifiable (règle du serveur : jamais un mineur). Seule la ligne
« Appareils » (jamais vue) est retirée.

### Candidat (`/attente/...`) et Studio du collaborateur

Hors de la zone de ce lot (H4-BIS pour `lib/features/candidature/`). Le candidat n'atteint ni `/compte` ni les pages
communes. Rien n'est changé.

## 2. Ce qui manque, par rôle (après H12)

| | Tuteur | Enseignant | Direction, comptable, contrôleur, associé | Élève adulte (rôle élève) | Élève mineur |
| :--- | :--- | :--- | :--- | :--- | :--- |
| Nom | modifiable | modifiable | **modifiable (ajouté)** | modifiable si autonome | lecture (règle serveur) |
| Photo | oui | oui | oui | oui | par le tuteur |
| Téléphone | **aucune colonne** | **aucune colonne** | **aucune colonne** | **aucune colonne** | — |
| Adresse de connexion | **modifiable (ajouté)** | **modifiable (ajouté)** | **modifiable (ajouté)** | **modifiable (ajouté)** | non |
| Mot de passe | aucun en production | idem | idem | idem | idem |
| Langue | Préférences | Préférences | Préférences | Préférences | Mon espace |
| Fuseau | lecture ; ville seulement par l'avertissement ou l'étape forcée (§6) | Identité pro (§6) | lecture (« Heure de cet appareil » : aucune colonne) | lecture | — |
| Notifications push | oui (si autorisées) | oui | oui | oui | — |
| Appareils | **déconnecter les autres (ajouté)** ; aucune liste (pas d'API de sessions) | idem | idem | idem | — |
| Se déconnecter | oui | oui | oui | oui | oui |
| Fermer son compte | Mes données | Mes données | Mes données | Mes données | par le tuteur |

## 3. Chaîne de chaque geste (règle 2), écrite avant le code

### Changer d'adresse de connexion

1. Forme : lien « Changer d'adresse de connexion » sous l'adresse, page Informations ; seulement pour un compte adulte
   (`photo_adulte_moi`, capacité servie) qui entre par lien reçu par courriel, en ligne, adaptateur branché. Google et
   méthode inconnue gardent « Votre adresse de connexion se change avec l'académie ».
2. Feuille : phrase de ce qui va se passer, champ « Nouvelle adresse », « Envoyer le lien de confirmation ». Une adresse
   vide, mal formée ou identique ne part pas (phrase sous le champ).
3. Écriture : `updateUser(email)` du service d'authentification (gotrue 2.27.2, vérifié) ; le bouton attend (sensible :
   le compte), un second appui n'envoie rien. **Rien ne s'écrit sur le compte côté client.**
4. Serveur : `auth.users.email_change` se remplit ; le déclencheur `h12_trace_courriel` écrit
   `courriel_compte_changement_demande` dans `audit_logs` (sans adresse). Un ou deux liens partent.
5. Objet : sous l'adresse, la phrase « Un lien de confirmation a été envoyé à X le … Si un lien arrive aussi à Y,
   ouvrez-le aussi. Jusqu'à la confirmation, Y reste l'adresse de votre compte. » (lue dans la session :
   `new_email`, `email_change_sent_at`). Le lien devient « Renvoyer le lien » (feuille préremplie, corrigeable).
6. Refus : une phrase par cause dans la feuille (adresse déjà prise, trop de liens, adresse refusée, sans réponse) ;
   rien en attente.
7. Confirmation (hors de l'application) : `auth.users.email` change ; trace `courriel_compte_change`. Les courriels de
   l'académie partent à la nouvelle adresse (aucune autre table ne copie l'adresse : relevé du 18/12, seules des
   invitations et des journaux d'envoi la portent).
8. Ce que voient les autres rôles : la direction voit la nouvelle adresse dans le dossier (lue dans `auth.users`).
9. Où l'on se retrouve : sur la page Informations, jamais ailleurs.

### Déconnecter mes autres appareils

1. Forme : bouton discret sur « Connexion et sécurité », en ligne, adaptateur branché.
2. Confirmation (`ConfirmDestructive`) : question, conséquence (« Chaque autre appareil où votre compte est ouvert devra
   se reconnecter. Cet appareil reste connecté. »).
3. Écriture : `signOut(scope: others)` ; attente visible, aucun second envoi.
4. Serveur : les jetons de renouvellement des autres sessions sont révoqués ; elles se ferment à leur prochain
   renouvellement.
5. Objet : la phrase « Vos autres appareils sont déconnectés : ils devront se reconnecter. », ou l'échec en une phrase.

### Changer son prénom ou son nom (existant, EDIT-INFOS-PERSO)

Inchangé à l'écran (affiché tout de suite, retour en arrière si refus). **Ajouté au serveur** : la trace
`identite_modifiee` (champs changés, par soi, par un autre compte ou par le serveur ; sans les noms) ; un nom ne change
plus sans sa trace.

### Pays et langues de l'enseignant (Identité pro)

Feuille de choix, puis écriture ; **ajouté** : pendant l'écriture, la valeur de la ligne montre sa forme d'attente et un
second appui sur l'une des deux lignes ne fait rien (aucun second envoi ; la ligne n'est pas grisée, règle
`bouton-grise`) ; ensuite relecture du profil et l'avis existant.

## 4. Ce qui bouge par rapport à l'application actuelle

| Ce qui bouge | Phrase du directeur qui l'ordonne |
| :--- | :--- |
| Compte commun : deux lignes ajoutées en tête de « Compte et sécurité » (Informations personnelles, Méthode de connexion) | « Ils ne sont pas complets » ; « permettre aux gens de modifier leurs infos » |
| Compte commun : ligne « Appareils » retirée (jamais vue) | « s'il y en a qui ne servent à rien, tu […] les supprimes » |
| `/compte/reglages` et `/tuteur/compte/aide` reviennent au Compte | « S'il y a des fonctionnalités doubles […] tu les supprimes » |
| Informations : la ligne « Langue de l'interface » (lecture seule) disparaît ; la langue reste au Compte | idem |
| Informations : lien « Changer d'adresse de connexion » sous l'adresse, et la phrase de la demande en attente ; la phrase « se change avec l'académie » disparaît pour qui change lui-même | « en toute sécurité » |
| Connexion et sécurité : bouton « Déconnecter mes autres appareils » sous les deux phrases | « Ils ne sont pas complets » |
| Identité pro de l'enseignant : forme d'attente sur Pays et Langues pendant l'écriture | « les états de chargement partout » |

Rien d'autre ne change de place.

## 5. Sécurité des modifications

- Adresse : seul le service d'authentification la change, après confirmation par lien ; aucun champ sensible écrit par
  le client. Voir §0.1 pour la seule condition non vérifiée.
- Noms : écrits par la politique `profiles_self_update` et refusés à un mineur par la garde serveur ; désormais tracés.
- Trace : `public.audit_logs` (ajout seulement), par la fonction existante `public.log_sensitive_access` (appelée,
  jamais recopiée ; md5 de prosrc lu en production le 18/12 : `6aac2a9bbdde8750450b29f6448d2a3c`). Aucune adresse ni
  aucun nom dans la trace (une donnée personnelle n'y serait jamais effacée). Une trace en échec ne bloque jamais le
  service d'authentification ; elle annule un changement de nom.
- Aucun calcul d'argent ni de droit dans Flutter ; chaque geste se lit sur une capacité, jamais sur un rôle.

## 6. Ce qui reste (pas fait dans ce lot)

1. **Ville et fuseau, deux éditeurs** : l'enseignant change son fuseau dans Identité pro (`FeuilleFuseau`, n'écrit que
   `teacher_profiles.timezone_iana`), alors que `/ville` écrit la ville (`lieux`) ET le fuseau. Le tuteur n'a aucune
   entrée volontaire vers `/ville` (seulement l'avertissement de fuseau et l'étape forcée), et `/ville` renvoie toujours
   à l'accueil du rôle après l'enregistrement (le retour change de contexte). Correction proposée : une seule entrée
   « Changer de ville » sur Informations pour qui a une ville à donner (`etatLieuProvider`), `/ville` qui revient d'où
   l'on vient quand elle n'est pas exigée, et la ligne Fuseau de l'Identité pro qui ouvre la même page (la feuille reste
   pour les disponibilités). Touche `features/ville`, `profil_enseignant`, `creneaux` et leurs tests : un lot à part.
2. **Téléphone** : aucune colonne ; décision du directeur nécessaire.
3. **Liste des appareils connectés** : aucune API côté client (`auth.sessions` n'est pas exposé) ; « Déconnecter mes
   autres appareils » couvre le geste de sécurité.
4. **Composants partagés (zone H11, non touchés)** : `LienFleche` n'a pas d'état d'attente ; « Renvoyer le lien » ouvre
   donc la feuille, où le bouton attend. `LigneRubrique` n'a pas d'état d'attente : l'Identité pro pose un `Skeleton`
   dans `marque`. À reprendre dans le composant par H11 si le pilote le juge utile.
   **Vu sur les captures** : le Compte commun (`PageCompte`, `lib/core/widgets/page_compte.dart`) occupe toute la
   largeur du contenu sur ordinateur (environ 930 points à 1280, 1090 à 1440), alors que ses sous-pages (Informations,
   Connexion et sécurité) sont tenues à 760. Ce n'est pas ce lot qui l'a élargi ; la règle du 21/11 (« jamais une carte
   ou une colonne de téléphone étirée sur toute la largeur ») vise ce composant, hors de la zone de H12.
5. `docs/current/COURRIELS/SUPABASE-AUTH-A-COLLER.md` (« aucun écran ne propose de changer d'adresse ») est à corriger
   par le lot des courriels, avec la vérification de §0.2.
6. Prénom et nom affichés tout de suite (action instantanée de DECISION-FLUIDITE) : inchangé ; la trace serveur suffit.

## 7. Vérifications

- Migration `supabase/migrations/20261218400000_h12_trace_compte.sql` : deux fonctions `SECURITY DEFINER`
  `search_path = ''`, `REVOKE ALL … FROM PUBLIC, anon, authenticated`, aucune table nouvelle, aucun `DROP`, `DELETE`,
  `TRUNCATE`, aucune transaction de premier niveau. Rejouée sur un Postgres nu (stub_auth, puis les 748 migrations) :
  verte. Scénario `supabase/tests/scenarios_h12_trace_compte.sql` : 17 cas verts ; contre-preuve (déclencheurs
  désactivés) : rouge au premier cas.
- Aucune fonction de production remplacée.
- md5 du fichier de migration : `15680e420cb5f0e6e3eba87dc59d4944`.
- Tests : `test/features/compte/h12_profils_reglages_test.dart` (27 cas, chacun avec sa contre-preuve), et dans
  `test/features/profil_enseignant_test.dart` l'attente de l'Identité pro (contre-preuve : sans la garde de `_editer`,
  le second appui ouvre la feuille des langues, le test rougit) ; tests de navigation et du Compte mis à jour
  (navigation seulement).
- La feuille « Changer d'adresse de connexion » vit dans `lib/features/compte/feuille_courriel.dart` : un fichier, un
  bouton plein (règle `plein-multiple`) ; `informations_page.dart` garde la feuille des noms. `verifier_revue` : 1415,
  aucune violation ajoutée.
- Captures R3 : `docs/current/captures/E2E/h12-profils-reglages/` (test `test/capture/h12_profils_reglages_capture_test.dart`,
  vraies polices) : Informations avec une demande en attente, la feuille de changement d'adresse, Connexion et sécurité,
  le Compte de la direction avec ses deux lignes ; 390x844 @3, 1280x800 et 1440x900, français et arabe. Regardées : les
  sous-pages restent à 760 sur ordinateur ; l'adresse reste de gauche à droite dans la phrase arabe.
