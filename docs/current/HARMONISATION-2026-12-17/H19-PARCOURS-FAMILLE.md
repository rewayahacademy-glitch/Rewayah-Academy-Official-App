# H19 : les parcours de la famille, geste par geste

Inventaire et diagnostic seulement (cahier H19, 18/12/2026). Aucune ligne de `lib/` ni de `supabase/` n'a été
touchée ; rien n'a été essayé en production. Outil partagé : `tool/inventaire_parcours.py` (voir § 1, « Comment la
carte est faite »).

## 4. Pour le directeur (à lire d'abord)

- J'ai relu un par un les 223 gestes qui font changer d'écran chez les familles et chez les élèves. Je n'ai rien essayé sur l'application : tout vient de la lecture.
- J'ai trouvé 8 défauts graves, 16 moyens et 3 petits.
- Ce qui tient : quand un parent est dans son espace d'élève, le bouton retour ne l'en fait plus sortir.
- Ce qui ne tient pas : six boutons de son espace d'élève l'emmènent dans l'espace de la famille sans le prévenir. Une fois là-bas, le bouton retour ne le ramène pas.
- Premier cas : un parent qui suit aussi des cours touche « Profil » dans son espace d'élève. Il arrive dans le Compte de la famille, avec la barre de la famille, et le retour ne le ramène pas.
- Deuxième cas : dans sa cloche d'élève, il touche une notification sur un de ses enfants. La classe de l'enfant s'ouvre, puis la flèche et le retour du téléphone ne font plus rien. Il doit repasser par l'accueil de la famille.
- Troisième cas : un parent choisit son deuxième enfant dans l'onglet Suivi, passe par l'Accueil puis revient. C'est le premier enfant qui s'affiche, sans qu'il l'ait demandé.
- Ces boutons ramènent aussi dans l'espace de la famille : payer, sortir de la salle de cours, revoir son parcours ou choisir un autre créneau.
- Vous n'avez rien à décider : le pilote choisit l'ordre des corrections.

## 0. Ce qui est faux, bloqué ou non prouvé

- **Non prouvé : rien n'a été essayé.** Aucun clic dans un navigateur, sur un téléphone ou en production (règle du
  cahier). Chaque défaut ci-dessous est lu dans le code, avec son fichier et sa ligne ; « fait » reste à prouver par
  le directeur après correction. Les quatre retours (flèche, bord, navigateur, Échap) sont déduits du code de la garde
  et du routeur, pas observés.
- **Faux dans le code.** Le commentaire de `lib/features/accueil_famille/accueil_famille_page.dart:594` (« L'adresse
  est remplacée : pas de marche de retour par enfant ») est faux sur le web : go_router 18.0.1
  (`information_provider.dart:114-134`) écrit une **nouvelle entrée** d'historique pour `replace()` comme pour
  `pop()` (type `none`, `replace` vaut faux dès la deuxième adresse), et le dépôt ne pose `Router.neglect` que dans
  deux écrans (questionnaire d'inscription, dossier d'un candidat). La garde H5 (`retour_ferme_feuille.dart`)
  compense pour l'enfant de l'Accueil, pas ailleurs : S2-03, S2-04, S2-05.
- **Une hypothèse de départ était fausse, retirée.** Le bandeau « Payer » d'une place suspendue
  (`acces_finance.dart:308-316`) n'est **pas** sur l'accueil de l'élève adulte : seulement sur l'Accueil famille
  (`accueil_famille_page.dart:776`) et la fiche (`foyer/fiche/acces_page.dart:107`). La carte « Mes paiements » de
  l'accueil adulte mène à ses finances (`/eleve/finances`), sans changer d'espace. Le défaut d'espace est dans
  « Recharger », plus loin (S1-02).
- **Inconnu : combien de personnes.** Les S1-01 à S1-06 touchent les parents qui suivent aussi des cours (titulaire
  « élève autonome », usage « famille ») ; S2-11 touche les comptes « pour moi » qui ajoutent un enfant ensuite. Leur
  nombre ne se lit qu'en production, interdit à ce lot.
- **Limites de l'outil.** La colonne « Geste » donne le libellé i18n le plus proche de l'appel : il est revu à la
  main pour toutes les lignes qui portent une note (Après, Autre rôle), pas pour les autres. La cible retenue est la
  première adresse nommée de l'argument : pour `pause_famille/entree_pause.dart:62`, l'outil écrit
  `/eleve/suivi/pause` alors que le tuteur passe par la pause de son enfant (vérifié à la main : bon).
- **Hors de ce lot.** L'enseignant collaborateur qui change d'espace (exemple du directeur) est dans le lot
  ENSEIGNANT ; le détail de l'Interface guidée de l'enfant et les feuilles internes de la salle et du lecteur du Coran
  sont listés dans la carte mais pas relus un à un.

## 1. La carte

### Comment la carte est faite

`python3 tool/inventaire_parcours.py --role tuteur --json` puis `--role eleve` et `--role commun` : chaque appel
qui change d'écran ou de surface (go, push, pushReplacement, replace, pop, retour de bureau, Navigator, feuille, boîte,
lien externe), avec sa cible résolue, son libellé et la route qui construit l'écran. 1 172 appels dans 397 fichiers
pour toute l'application ; ici, la famille (tuteur), l'élève (adulte et mineur) et les pages communes qu'elles
traversent (Compte, salle, sélecteur d'espaces), soit **223 gestes**. Les mécanismes partagés (feuilles, boîtes de
confirmation, en-tête du bureau, fil d'Ariane) sont relus une fois dans les règles ci-dessous plutôt que ligne à
ligne ; le lecteur du Coran et les cartes de classe de l'enseignant sont laissés de côté.

### Les règles du retour (lues dans le code)

| Règle | Geste | Flèche de l'écran | Geste du bord | Bouton du navigateur (retour du téléphone dans l'application installée) | Échap |
| :--- | :--- | :--- | :--- | :--- | :--- |
| R1 | Empile (coquille de la famille) | Recule dans l'historique : la page d'origine (`retour_bureau.dart:21-30`) | Le même que la flèche (`app_router.dart:4338-4380`) | La page d'origine | Rien (S2-15) |
| R1, sans bord | Empile (coquille de l'élève) | Comme R1 | **Rien** : le bord n'est écouté que chez le tuteur et l'enseignant (R7, S2-01) | La page d'origine | Rien |
| R2 | Remplace la pile (`go`) | Le parent logique de la page atteinte (son repli, sinon la racine de l'onglet, sinon l'Accueil) | Comme la flèche (famille), rien (élève) | La page d'avant (le `go` a laissé une entrée), sauf si elle est dans un autre espace (R6) | Rien |
| R3 | Remplace la page (`replace`, `pushReplacement`) | Recule d'une entrée : l'état d'avant de la même page (S2-04) | Comme la flèche | L'état d'avant (une entrée par remplacement) | Rien |
| R4 | Ferme (`pop` brut) | (c'est la flèche) | Sans objet | Une entrée neuve est écrite : le navigateur peut rouvrir la page fermée (S2-03) | Rien |
| R5 | Retour de bureau | Recule si la pile le permet, sinon le repli, sinon le parent logique (`retour_bureau.dart:21-43`) | | | |
| R6 | Garde des contextes | Tout recul qui changerait d'espace (`/tuteur`, `/eleve`, `/enseignant`, `/admin`...) ou d'enfant sur l'Accueil est **refusé** : la page reste et l'entrée est remplacée par l'adresse courante (`retour_ferme_feuille.dart:98-119, 151-172`). Une flèche qui « recule » vers un autre espace ne fait donc **rien**. | | | |
| R7 | Coquille de l'élève | Pas de `BackButtonListener` ni de glissement du bord (`app_router.dart:4338-4341`) | | | |
| R8 | Feuille, boîte | Le navigateur, le glissement et Échap ferment la feuille d'abord ; la page dessous reste (`retour_ferme_feuille.dart:101`, `app_bottom_sheet.dart:1913-1921`) | | | |

### Les barres de navigation

| Espace | Destination | Mène à | Comment | Fichier:ligne |
| :--- | :--- | :--- | :--- | :--- |
| Famille | Accueil | `/tuteur` (`?eleve=` garde l'enfant) | Onglet, garde sa pile | `nav_shell.dart:214-218` |
| Famille | Messages | `/tuteur/messages` | Onglet | `nav_shell.dart:219-223` |
| Famille | Suivi | `/tuteur/suivi` | Onglet ; l'enfant est celui gardé en mémoire, pas dans l'adresse (S1-07) | `nav_shell.dart:224-228` |
| Famille | Compte (cercle) | `/tuteur/compte` | Onglet ; le Foyer est une branche cachée rangée sous Compte | `nav_shell.dart:230-235`, `app_router.dart:4235-4244` |
| Famille | Cloche | `/tuteur/notifications` (panneau ou feuille) | Une notification de la famille s'**empile** | `ouvrir_cloche.dart:33-43` |
| Élève adulte | Aujourd'hui | `/eleve` → `/eleve/adulte` | Onglet | `nav_shell.dart:153-157` |
| Élève adulte | Apprendre | `/eleve/apprendre` | Onglet | `nav_shell.dart:158-162` |
| Élève adulte | Suivi | `/eleve/suivi` | Onglet | `nav_shell.dart:163-167` |
| Élève adulte | Profil (cercle) | `/compte` → **`/tuteur/compte`** pour un titulaire | `go`, sans branche : **change d'espace** (S1-01) | `nav_shell.dart:168-173`, `app_router.dart:4266-4271`, `redirection.dart:559-561` |
| Élève adulte | Cloche | `/eleve/notifications` | Contient aussi les notifications des enfants (S1-03) | `app_router.dart:4194-4196` |
| Élève mineur | Accueil, Ma classe, Apprendre | `/eleve`, `/eleve/suivi`, `/eleve/apprendre` | Onglets ; pas de cloche (décision Q5) | `nav_shell.dart:179-198` |
| Élève mineur | Mon espace (cercle) | `/compte` | `go`, coquille secondaire | `nav_shell.dart:199-204` |
| Famille → élève | Ouvrir mon espace élève | `/eleve/adulte?retour=/tuteur` | Lien sous la rangée des profils, **seulement** quand la ligne choisie est celle du parent | `accueil_famille_page.dart:615-627`, `accueil_famille_relie.dart:31-33` |
| Élève → famille | Retour à l'accueil de la famille | `/tuteur?retour=/eleve/adulte` | Carte en bas de l'accueil adulte ; cachée pour l'usage « pour moi » | `accueil_adulte_page.dart:376-385`, `routes_accueil_adulte.dart:180-190` |

### Les gestes, écran par écran

Les colonnes « Le retour » renvoient aux règles R1 à R8 quand rien ne s'en écarte ; une phrase quand le geste a sa
propre conduite. « La page visée » dans « Après l'action » : pure navigation. « Aucun » dans « Ce que voit l'autre rôle » : rien
n'est écrit, aucun autre rôle n'est touché (règle 3 : regarder n'écrit jamais).

#### 1.1 Espace de la famille (coquille du tuteur)

| Écran | Geste (libellé) | Mène à | Empile ou remplace | Le retour (flèche, bord, navigateur, Échap) | Après l'action, on atterrit sur | Ce que voit l'autre rôle | Fichier:ligne |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| app_router | Recharger (Compte > Paiements) | Routes.rechargeDepuisCompte | remplace la pile | R2 | La recharge ; abandon et fin ramènent à Compte > Paiements | aucun | core/router/app_router.dart:1427 |
| app_router | (onRetour) | /tuteur/compte | retour | (c'est le retour : R5) | la page visée | aucun | core/router/app_router.dart:1487 |
| app_router | (onRetour) | /tuteur/foyer | retour | (c'est le retour : R5) | la page visée | aucun | core/router/app_router.dart:1537 |
| app_router | Flèche de la recharge (abandon) | compte | remplace la pile | (c'est le retour) mène au Foyer, ou à Compte > Paiements si l'on en vient ; jamais à la page d'origine (S2-08) | la page visée | aucun | core/router/app_router.dart:1568 |
| app_router | Flèche après une commande rendue | /tuteur/foyer | remplace la pile | R2 | Le Foyer, même si l'on venait de l'Accueil, d'une fiche ou de l'espace élève (S2-08, S1-02) | aucun | core/router/app_router.dart:1581 |
| app_router | Payer (paiement accepté) | /tuteur/foyer/recharge/result | remplace la pile | R2 | Le résultat du paiement | La direction et la comptabilité voient la commande ; la famille reçoit « paiement reçu » | core/router/app_router.dart:1585 |
| app_router | Revenir (page du résultat) | /tuteur/foyer | remplace la pile | R2 | Le Foyer de la famille, quel que soit le point de départ (S1-02, S2-08) | aucun | core/router/app_router.dart:1612 |
| app_router | Réessayer (page du résultat) | /tuteur/foyer/recharge | remplace la pile | R2 | la page visée | aucun | core/router/app_router.dart:1615 |
| acces_finance (BandeauPlace) | Payer (bandeau « place suspendue ») | /tuteur/foyer/recharge | empile | R1 | La recharge ; après paiement, le Foyer (S2-08) | La direction voit la place rétablie quand le paiement arrive | features/acces_finance/acces_finance.dart:314 |
| accueil_eleve_page | Rejoindre (accueil de l'élève) | /salle | remplace la pile | La salle rend la page d'origine (adresse de retour dans le billet) : bon | La salle | L'enseignant voit l'élève entrer | features/accueil_eleve/accueil_eleve_page.dart:535 |
| accueil_eleve_page | (ouvrir) | /eleve/coran | remplace la pile | R2 | la page visée | aucun | features/accueil_eleve/accueil_eleve_page.dart:900 |
| accueil_famille_page | Une notification (Accueil, en-tête) | chemin | empile | R1 | la page visée | aucun | features/accueil_famille/accueil_famille_page.dart:252 |
| accueil_famille_page | Ajouter un profil élève | /tuteur/foyer/ajouter | empile | R1 | la page visée | aucun | features/accueil_famille/accueil_famille_page.dart:271 |
| accueil_famille_page | Sélecteur des profils (changer d'enfant) | /tuteur | remplace la page | Navigateur : refusé s'il ramène un autre enfant (garde), une entrée consommée par appui (S2-05) ; flèche et bord : rien à l'Accueil ; Échap : rien | L'Accueil de l'enfant choisi ; l'adresse porte l'enfant | aucun | features/accueil_famille/accueil_famille_page.dart:599 |
| accueil_famille_page | (onAjouter) | /tuteur/foyer/ajouter | empile | R1 | la page visée | aucun | features/accueil_famille/accueil_famille_page.dart:608 |
| accueil_famille_page | Voir les horaires | /tuteur/parcours/:eleveId | empile | R1 | la page visée | aucun | features/accueil_famille/accueil_famille_page.dart:741 |
| accueil_famille_page | (onConnecter) | /tuteur/foyer/appairer/:eleveId | empile | R1 | la page visée | aucun | features/accueil_famille/accueil_famille_page.dart:836 |
| accueil_famille_page | Voir la classe | /tuteur/classes/:classeId | empile | R1 | la page visée | aucun | features/accueil_famille/accueil_famille_page.dart:861 |
| accueil_famille_page | Voir tout (sous-page de la classe) | /tuteur/classes/:classeId/:segment | empile | R1 | la page visée | aucun | features/accueil_famille/accueil_famille_page.dart:927 |
| accueil_famille_page | Voir l'historique | /tuteur/suivi | remplace la pile | Change d'onglet (Suivi) : le navigateur revient à l'Accueil ; la flèche de Suivi mène à l'Accueil | Suivi, mais l'enfant affiché est le dernier choisi dans Suivi (S1-07) | aucun | features/accueil_famille/accueil_famille_page.dart:940 |
| accueil_famille_page | (onDetails) | /tuteur/seances/:seanceId | empile | R1 | la page visée | aucun | features/accueil_famille/accueil_famille_page.dart:947 |
| accueil_famille_page | Finances de l'enfant (carte) | /tuteur/foyer/:eleveId/:segment | empile | R1 | la page visée | aucun | features/accueil_famille/accueil_famille_page.dart:968 |
| accueil_famille_relie (AccueilFamilleRelie) | Ouvrir mon espace élève | /eleve/adulte?retour=%2Ftuteur | remplace la pile | Flèche : aucune sur l'accueil adulte ; bord : rien (S2-01) ; navigateur : refusé (garde) ; Échap : rien. Sortie volontaire : la carte « Retour à l'accueil de la famille » | L'accueil de l'élève adulte (barre Aujourd'hui, Apprendre, Suivi, Profil) | aucun | features/accueil_famille/accueil_famille_relie.dart:32 |
| feuille_autre_appareil | Utiliser un autre appareil | context, titre: t.tuteur.accueil.autreAppareil, constructeur: (BuildCo | feuille par-dessus | R8 | la page visée | aucun | features/accueil_famille/feuille_autre_appareil.dart:33 |
| ligne_bibliotheque_classe (LigneBibliothequeClasse) | Toutes vos ressources de révision, au même endroit. | /tc/bibliotheque | empile | R1 | la page visée | aucun | features/accueil_famille/ligne_bibliotheque_classe.dart:41 |
| ligne_whatsapp_famille (LigneWhatsappFamille) | Ajoutez votre numéro WhatsApp | context, titre: t.whatsapp.titreFeuille, constructeur: (BuildContext _ | feuille par-dessus | R8 | la page visée | aucun | features/accueil_famille/ligne_whatsapp_famille.dart:58 |
| ligne_whatsapp_famille | (_enregistrer) |  | ferme la feuille | R8 | la page visée | aucun | features/accueil_famille/ligne_whatsapp_famille.dart:116 |
| accueil_inscrits_page (AccueilInscritsPage) | Continuer (premier accueil) | /eleve/adulte | remplace la pile | R2 | L'accueil de l'élève adulte s'il est élève autonome, sinon l'Accueil famille | aucun | features/accueil_inscrits/accueil_inscrits_page.dart:75 |
| accueil_inscrits_page (AccueilInscritsPage) | (onAjouter) | /tuteur/foyer/ajouter | remplace la pile | R2 | la page visée | aucun | features/accueil_inscrits/accueil_inscrits_page.dart:94 |
| ajouter_enfant_page (AjouterEnfantPage) | (aller) | chemin | remplace la pile | R2 | la page visée | aucun | features/appareils/ajouter_enfant_page.dart:37 |
| appairage_page | (_retour) | context, repli: _cheminRetour() | retour | (c'est le retour : R5) | la page visée | aucun | features/appareils/appairage_page.dart:498 |
| appairage_page | Voir les appareils | /tuteur/foyer/:eleveId/:segment | remplace la pile | R2 | la page visée | aucun | features/appareils/appairage_page.dart:627 |
| appareils_eleve_page | (_retour) | /tuteur/foyer/appareils | remplace la pile | R2 | la page visée | aucun | features/appareils/appareils_eleve_page.dart:82 |
| appareils_eleve_page | (_connecter) | /tuteur/foyer/appairer/:eleveId | empile | R1 | la page visée | aucun | features/appareils/appareils_eleve_page.dart:91 |
| appareils_eleve_page | Voir les appareils du foyer | /tuteur/foyer/appareils | remplace la pile | R2 | la page visée | aucun | features/appareils/appareils_eleve_page.dart:184 |
| carte_suivi_attente (CarteSuiviAttente) | Suivre ma demande | chemins.detail(s.demandeId) | remplace la pile | R2 | la page visée | aucun | features/attente_classe/carte_suivi_attente.dart:134 |
| carte_suivi_attente | Choisir un autre créneau | choisir(suivi.eleveId) | remplace la pile | R2 | la page visée | aucun | features/attente_classe/carte_suivi_attente.dart:168 |
| entree_demandes_attente (EntreeDemandesAttente) | (build) | chemin | remplace la pile | R2 | la page visée | aucun | features/attente_classe/entree_demandes_attente.dart:77 |
| suivi_attente_page (SuiviAttentePage) | L'académie confirme chaque étape. Vous êtes prévenu à chaque passage. | context, repli: chemins.accueil | retour | (c'est le retour : R5) | la page visée | aucun | features/attente_classe/suivi_attente_page.dart:135 |
| suivi_attente_page | Choisir une classe | choisir | remplace la pile | R2 | la page visée | aucun | features/attente_classe/suivi_attente_page.dart:205 |
| suivi_attente_page | Retour | chemins.accueil | remplace la pile | R2 | la page visée | aucun | features/attente_classe/suivi_attente_page.dart:224 |
| suivi_attente_page | Choisir un autre créneau | choisirPour(suivi.eleveId) | remplace la pile | R2 | la page visée | aucun | features/attente_classe/suivi_attente_page.dart:325 |
| bloc_observation_classe (BlocObservationClasse) | (onReessayer) | /tc/observation/:seanceId | remplace la pile | R2 | la page visée | aucun | features/classe_tuteur/bloc_observation_classe.dart:211 |
| classe_tuteur_page | {prenom} · {enseignant} | /tuteur | retour | (c'est le retour : R5) | la page visée | aucun | features/classe_tuteur/classe_tuteur_page.dart:82 |
| classe_tuteur_page | Progression | cheminClasse(classeId, eleveId, segment) | empile | R1 | la page visée | aucun | features/classe_tuteur/classe_tuteur_page.dart:185 |
| classe_tuteur_page | Historique (de cet enfant dans cette classe) | /tuteur/suivi | remplace la pile | Change d'onglet ; le navigateur revient à la Classe | Suivi ; si l'onglet Suivi a déjà été ouvert, l'enfant et la classe demandés sont ignorés (S1-08) | aucun | features/classe_tuteur/classe_tuteur_page.dart:194 |
| classe_tuteur_page | Bibliothèque | cheminClasse(classeId, eleveId, 'ressources'), | empile | R1 | la page visée | aucun | features/classe_tuteur/classe_tuteur_page.dart:213 |
| contexte_classe (CadreClasse) | Elle a peut-être pris fin, ou elle concerne un autre élève du foyer. | /tuteur | remplace la pile | R2 | la page visée | aucun | features/classe_tuteur/contexte_classe.dart:179 |
| planning_classe_page (PlanningClassePage) | Planning | /tuteur/classes/:classeId | retour | (c'est le retour : R5) | la page visée | aucun | features/classe_tuteur/planning_classe_page.dart:142 |
| progression_classe_page (ProgressionClassePage) | Progression | /tuteur/classes/:classeId | retour | (c'est le retour : R5) | la page visée | aucun | features/classe_tuteur/progression_classe_page.dart:64 |
| rejoindre_avec_eleve (BoutonRejoindreAvecEleve) | Rejoindre la salle avec {prenom} | /salle | empile | La salle rend la Classe (adresse de retour dans le billet) : bon | La salle | L'enseignant voit l'élève entrer | features/classe_tuteur/rejoindre_avec_eleve.dart:167 |
| ressources_classe_page (RessourcesClassePage) | Bibliothèque | /tuteur/classes/:classeId | retour | (c'est le retour : R5) | la page visée | aucun | features/classe_tuteur/ressources_classe_page.dart:67 |
| ressources_classe_page | Les supports choisis par l'enseignant apparaîtront ici. | /tc/bibliotheque/:resourceId | remplace la pile | R2 | la page visée | aucun | features/classe_tuteur/ressources_classe_page.dart:100 |
| travail_classe_page (TravailClassePage) | Avant le prochain cours | /tuteur/classes/:classeId | retour | (c'est le retour : R5) | la page visée | aucun | features/classe_tuteur/travail_classe_page.dart:105 |
| annonce_detail (AnnonceDetail) | (onOuvrirClasse) | destination | remplace la pile | R2 | la page visée | aucun | features/com_annonces/annonce_detail.dart:55 |
| apercu_profil_candidat (ApercuProfilCandidat) | (onPress) | chemin, extra: l.id | empile | R1 | la page visée | aucun | features/com_messages/apercu_profil_candidat.dart:228 |
| barre_conversation (BarreConversation) | (build) | context | feuille par-dessus | R8 | la page visée | aucun | features/com_messages/barre_conversation.dart:141 |
| entete_fil_contexte (EnteteFilContexte) | (_raccourciContexte) | context, | feuille par-dessus | R8 | la page visée | aucun | features/com_messages/entete_fil_contexte.dart:197 |
| entree_messages_contexte | (_montrer) | valide == null ? chemin : Uri( path: chemin, queryParameters: <String, | remplace la pile | R2 | la page visée | aucun | features/com_messages/entree_messages_contexte.dart:354 |
| entree_messages_contexte | @:com.socle.lexique.messagesMetier | liste | remplace la pile | R2 | la page visée | aucun | features/com_messages/entree_messages_contexte.dart:413 |
| entree_messages_contexte | (onPress) | liste | remplace la pile | R2 | la page visée | aucun | features/com_messages/entree_messages_contexte.dart:499 |
| messages_page (MessagesPage) | (_ouvrirFil) | '$liste/${Uri.encodeComponent(id)}' | remplace la pile | R2 | la page visée | aucun | features/com_messages/messages_page.dart:143 |
| messages_page (MessagesPage) | (_retour) |  | ferme la feuille | R8 | la page visée | aucun | features/com_messages/messages_page.dart:150 |
| messages_page (MessagesPage) | (_retour) | origine ?? chemin | remplace la pile | R2 | la page visée | aucun | features/com_messages/messages_page.dart:155 |
| panneau_contexte_fil (PanneauContexteFil) | (_ouvrir) | chemin | remplace la pile | R2 | la page visée | aucun | features/com_messages/panneau_contexte_fil.dart:100 |
| acces_page (AccesComptePage) | Le statut de l'accès de chaque profil élève. | /tuteur/compte | retour | (c'est le retour : R5) | la page visée | aucun | features/compte/acces_page.dart:59 |
| carte_a_regler | Payer pour plusieurs profils | /tuteur/foyer/recharge | empile | R1 | la page visée | aucun | features/compte/carte_a_regler.dart:174 |
| carte_a_regler | Voir le détail | /tuteur/foyer | remplace la pile | R2 | la page visée | aucun | features/compte/carte_a_regler.dart:213 |
| compte_tuteur_page | (aller) | chemin | empile | R1 | la page visée | aucun | features/compte/compte_tuteur_page.dart:87 |
| compte_tuteur_page | Gérer les profils de vos enfants | /tuteur/foyer | remplace la pile | R2 | la page visée | aucun | features/compte/compte_tuteur_page.dart:192 |
| feuille_courriel | (_envoyer) | demande | ferme la feuille | R8 | la page visée | aucun | features/compte/feuille_courriel.dart:85 |
| informations_page | Modifier mes informations | context, titre: t.compte.tuteur.pageInformations.modifier, constructeu | feuille par-dessus | R8 | la page visée | aucun | features/compte/informations_page.dart:202 |
| informations_page | Modifier mes informations |  | ferme la feuille | R8 | la page visée | aucun | features/compte/informations_page.dart:208 |
| informations_page | Modifier mes informations | context, titre: t.compte.tuteur.pageInformations.changerCourriel, cons | feuille par-dessus | R8 | la page visée | aucun | features/compte/informations_page.dart:222 |
| informations_page | Informations personnelles | /tuteur/compte | retour | (c'est le retour : R5) | la page visée | aucun | features/compte/informations_page.dart:272 |
| informations_page | Changer de ville | /ville | empile | R1 | la page visée | aucun | features/compte/informations_page.dart:412 |
| informations_page | (_enregistrer) |  | ferme la feuille | R8 | la page visée | aucun | features/compte/informations_page.dart:566 |
| lignes_compte | Pour l'application et pour les e‑mails de l'académie | context, titre: t.compte.langue, constructeur: (BuildContext _) => con | feuille par-dessus | R8 | la page visée | aucun | features/compte/lignes_compte.dart:85 |
| lignes_compte | (onPress) | /installer | empile | R1 | la page visée | aucun | features/compte/lignes_compte.dart:242 |
| lignes_compte | Animations, effets et raccourcis clavier de la salle | context, titre: t.compte.accessibilite, constructeur: (BuildContext _) | feuille par-dessus | R8 | la page visée | aucun | features/compte/lignes_compte.dart:294 |
| lignes_compte (FeuilleAccessibiliteCompte) | Conditions et confidentialité | /juridique | empile | R1 | la page visée | aucun | features/compte/lignes_compte.dart:416 |
| mes_donnees_page | (_retour) |  | ferme | R4 | la page visée | aucun | features/compte/mes_donnees_page.dart:302 |
| mes_donnees_page | (_retour) | /compte | remplace la pile | R2 | la page visée | aucun | features/compte/mes_donnees_page.dart:304 |
| paiements_page (PaiementsComptePage) | Paiements | /tuteur/compte | retour | (c'est le retour : R5) | la page visée | aucun | features/compte/paiements_page.dart:133 |
| securite_page | Comment vous accédez à votre compte. | /tuteur/compte | retour | (c'est le retour : R5) | la page visée | aucun | features/compte/securite_page.dart:106 |
| consentement_observation_page | (_retour) | /tuteur/compte | remplace la pile | R2 | la page visée | aucun | features/consentements/consentement_observation_page.dart:75 |
| consentement_observation_page (InviteConsentementObservation) | Réessayer | /tuteur/compte/consentements | remplace la pile | R2 | la page visée | aucun | features/consentements/consentement_observation_page.dart:281 |
| creer_mon_profil_page | (_retour) | /tuteur/foyer | remplace la pile | R2 | la page visée | aucun | features/foyer/creer_mon_profil_page.dart:100 |
| creer_mon_profil_page | Ouvrir mon espace élève (depuis le Foyer) | /eleve/adulte | remplace la pile | R2 | L'accueil de l'élève adulte, avec retour vers le Foyer | aucun | features/foyer/creer_mon_profil_page.dart:110 |
| creer_mon_profil_page | Créer mon profil élève | /tuteur/parcours/:eleveId | remplace la pile | R2 | Son parcours dans l'espace famille, pas dans son espace élève (S2-14) | La direction voit un nouvel élève à placer | features/foyer/creer_mon_profil_page.dart:158 |
| finances_page | Payer pour {prenom} | /tuteur/foyer/recharge | empile | R1 | la page visée | aucun | features/foyer/fiche/finances_page.dart:190 |
| finances_page | Les absences ordinaires n'entraînent pas de réduction sur le mois une  | /tuteur/foyer/:eleveId/:segment | empile | R1 | la page visée | aucun | features/foyer/fiche/finances_page.dart:200 |
| finances_page | Voir tout : mouvements {dePrenom} | /tuteur/foyer/:eleveId/:segment | empile | R1 | la page visée | aucun | features/foyer/fiche/finances_page.dart:348 |
| inscription_page | Questionnaire | /tuteur/parcours/:eleveId | empile | R1 | la page visée | aucun | features/foyer/fiche/inscription_page.dart:145 |
| inscription_page | Classe | destinationClasse | remplace la pile | R2 | la page visée | aucun | features/foyer/fiche/inscription_page.dart:152 |
| mouvements_page (MouvementsElevePage) | Mouvements | /tuteur/foyer/:eleveId/:segment | retour | (c'est le retour : R5) | la page visée | aucun | features/foyer/fiche/mouvements_page.dart:98 |
| mouvements_page | Filtre par personne (mouvements) | /tuteur/foyer/:eleveId/:segment | remplace la page | Chaque filtre laisse une entrée (S2-04) | la page visée | aucun | features/foyer/fiche/mouvements_page.dart:415 |
| mouvements_page | Reçu | context, titre: t.ficheEleve.mouvements.recu.titre, sousTitre: recu.re | feuille par-dessus | R8 | la page visée | aucun | features/foyer/fiche/mouvements_page.dart:444 |
| fiche_eleve_page (PageFiche) | Retour au foyer | /tuteur/foyer | remplace la pile | R2 | la page visée | aucun | features/foyer/fiche_eleve_page.dart:138 |
| fiche_eleve_page (FilArianeFiche) | (retourVersFiche) | /tuteur/foyer/:eleveId | retour | (c'est le retour : R5) | la page visée | aucun | features/foyer/fiche_eleve_page.dart:203 |
| fiche_eleve_page (FicheElevePage) | (onRetour) | /tuteur/foyer | retour | (c'est le retour : R5) | la page visée | aucun | features/foyer/fiche_eleve_page.dart:357 |
| fiche_eleve_page | (onAller) | chemin | empile | R1 | la page visée | aucun | features/foyer/fiche_eleve_page.dart:386 |
| fiche_eleve_page (OngletsFiche) | Onglets de la fiche (Informations, Finances...) | chemin | remplace la page | Chaque onglet laisse une entrée : flèche et navigateur reviennent à l'onglet précédent au lieu de sortir de la fiche (S2-04) | la page visée | aucun | features/foyer/fiche_eleve_page.dart:562 |
| formulaire_profil_eleve | (_ouvrirMonProfil) | /tuteur/foyer/ajouter?pour=moi | remplace la pile | R2 | la page visée | aucun | features/foyer/formulaire_profil_eleve.dart:298 |
| foyer_page (FoyerPage) | (_aProposForfait) | /tuteur/foyer/a-propos-forfait | empile | R1 | la page visée | aucun | features/foyer/foyer_page.dart:161 |
| foyer_page (FoyerPage) | (aller) | chemin | empile | R1 | la page visée | aucun | features/foyer/foyer_page.dart:176 |
| foyer_page (FoyerPage) | Foyer | /tuteur/compte | retour | (c'est le retour : R5) | la page visée | aucun | features/foyer/foyer_page.dart:399 |
| recharge_foyer | Remboursement et contestation : lire les conditions | TexteJuridique.annulation.chemin | empile | R1 | la page visée | aucun | features/foyer/recharge_foyer.dart:1431 |
| routes_n2_foyer_adulte (RoutesN2) | (onVoirRessources) | /tuteur/foyer | remplace la pile | R2 | la page visée | aucun | features/foyer/routes_n2_foyer_adulte.dart:78 |
| routes_n2_foyer_adulte (RoutesN2) | Retour au Foyer | /tuteur/foyer | retour | (c'est le retour : R5) | la page visée | aucun | features/foyer/routes_n2_foyer_adulte.dart:80 |
| routes_n2_foyer_adulte (RoutesN2) | (onRetour) | /tuteur/foyer | retour | (c'est le retour : R5) | la page visée | aucun | features/foyer/routes_n2_foyer_adulte.dart:101 |
| routes_n2_foyer_adulte (RoutesN2) | (onRetour) | /tuteur/foyer | retour | (c'est le retour : R5) | la page visée | aucun | features/foyer/routes_n2_foyer_adulte.dart:107 |
| routes_n2_foyer_adulte (RoutesN2) | (onRetour) | /tuteur/foyer | retour | (c'est le retour : R5) | la page visée | aucun | features/foyer/routes_n2_foyer_adulte.dart:116 |
| routes_n2_foyer_adulte | (onRefusee) | /tuteur/foyer | remplace la pile | R2 | la page visée | aucun | features/foyer/routes_n2_foyer_adulte.dart:133 |
| routes_n2_foyer_adulte | (onTerminee) | /tuteur/foyer | remplace la pile | R2 | la page visée | aucun | features/foyer/routes_n2_foyer_adulte.dart:155 |
| routes_n2_foyer_adulte | Invitation envoyée | /tuteur/foyer | retour | (c'est le retour : R5) | la page visée | aucun | features/foyer/routes_n2_foyer_adulte.dart:161 |
| routes_n2_foyer_adulte | Invitation envoyée | /tuteur/foyer | retour | (c'est le retour : R5) | la page visée | aucun | features/foyer/routes_n2_foyer_adulte.dart:170 |
| accord_sorties_page | Le texte vient de changer. Relisez-le, puis cochez de nouveau. | /tuteur/compte | remplace la pile | R2 | la page visée | aucun | features/journal_sorties/accord_sorties_page.dart:70 |
| ligne_nos_enseignants | Les enseignants de l'académie, leurs langues et leur parcours | chemin | empile | R1 | la page visée | aucun | features/nos_enseignants/ligne_nos_enseignants.dart:37 |
| ligne_nos_enseignants | (ouvrirNosEnseignants) | genre == null ? base : Uri( path: base, queryParameters: <String, Stri | empile | R1 | la page visée | aucun | features/nos_enseignants/ligne_nos_enseignants.dart:68 |
| routes_nos_enseignants (RoutesNosEnseignants) | (onRetour) | context, repli: retour | retour | (c'est le retour : R5) | la page visée | aucun | features/nos_enseignants/routes_nos_enseignants.dart:59 |
| routes_nos_enseignants (RoutesNosEnseignants) | (onRetour) | :base/? | empile | R1 | la page visée | aucun | features/nos_enseignants/routes_nos_enseignants.dart:61 |
| routes_nos_enseignants (RoutesNosEnseignants) | (onRetour) |  | ferme | R4 | la page visée | aucun | features/nos_enseignants/routes_nos_enseignants.dart:75 |
| routes_nos_enseignants (RoutesNosEnseignants) | (onRetour) | cheminAbsolu | remplace la pile | R2 | la page visée | aucun | features/nos_enseignants/routes_nos_enseignants.dart:77 |
| notifications_page (NotificationsPage) | Notifications | /tuteur | retour | (c'est le retour : R5) | la page visée | aucun | features/notifications/notifications_page.dart:76 |
| notifications_page (NotificationsPage) | Une notification (page complète, bureau) | chemin | empile | R1 | la page visée | aucun | features/notifications/notifications_page.dart:103 |
| notifications_page (NotificationsPage) | Une notification (page complète) | chemin | remplace la pile | Une destination de la famille ouverte depuis l'espace élève change d'espace ; navigateur refusé (S1-03) | L'objet de la notification | aucun | features/notifications/notifications_page.dart:105 |
| reglages_push | Notifications sur cet appareil | context, titre: t.push1.reglages.titre, constructeur: (BuildContext _) | feuille par-dessus | R8 | la page visée | aucun | features/notifications/reglages_push.dart:45 |
| bloc_parcours | (onPress) | /tuteur/parcours/:eleveId | empile | R1 | la page visée | aucun | features/parcours_offres/bloc_parcours.dart:192 |
| choisir_classe_page | Choisir ce créneau | chemins.detail(suivi.demandeId) | remplace la page | La page du choix est remplacée : le retour du détail mène à la page d'avant le parcours | Le détail de la demande (dans l'espace de qui l'a faite) | La direction voit la demande dans sa file ; si une classe se forme, l'enseignant la voit | features/parcours_offres/choisir_classe_page.dart:360 |
| choisir_classe_page | Paiements (parcours bloqué par une dette) | /tuteur/foyer/:eleveId/:segment | empile | Depuis l'espace élève : BLOQUÉ (garde) ; depuis la famille : R1 | La fiche, onglet Finances, dans l'espace famille (S1-05) | aucun | features/parcours_offres/choisir_classe_page.dart:451 |
| choisir_classe_page | Il manque la photo : l'ajouter | /tuteur/foyer/:eleveId/:segment | empile | Depuis l'espace élève : BLOQUÉ (garde) ; depuis la famille : R1 | La fiche, onglet Informations, dans l'espace famille (S1-05) | aucun | features/parcours_offres/choisir_classe_page.dart:1029 |
| parcours_offres_page | Flèche du parcours (quitter) | /tuteur | retour | (c'est le retour) recule ; sans pile, l'Accueil famille, même pour l'adulte dans son espace (S1-05) | la page visée | aucun | features/parcours_offres/parcours_offres_page.dart:160 |
| parcours_offres_page | Retour au Foyer (profil introuvable) | /tuteur/foyer | remplace la pile | R2 | Le Foyer de la famille, même depuis l'espace élève (S1-05) | aucun | features/parcours_offres/parcours_offres_page.dart:292 |
| parcours_offres_page | Retour au Foyer (récapitulatif) | /tuteur/foyer | remplace la pile | R2 | Le Foyer de la famille, même depuis l'espace élève (S1-05) ; libellé faux si l'on venait de l'Accueil (S3-01) | aucun | features/parcours_offres/parcours_offres_page.dart:450 |
| entree_pause (EntreePause) | Demander une pause d'un mois | /eleve/suivi/pause | empile | R1 | la page visée | aucun | features/pause_famille/entree_pause.dart:62 |
| demandes_presentation_page | Un enfant de votre foyer demande la présentation standard. C'est vous  | /tuteur | retour | (c'est le retour : R5) | la page visée | aucun | features/presentation_tuteur/demandes_presentation_page.dart:119 |
| demandes_presentation_page (CarteDemandePresentation) | Répondre | /tuteur/presentation | remplace la pile | R2 | la page visée | aucun | features/presentation_tuteur/demandes_presentation_page.dart:280 |
| carte_suivi_demandes (CarteSuiviDemandes) | Voir le suivi des demandes | /tuteur/demandes | remplace la pile | R2 | la page visée | aucun | features/suivi_demandes/carte_suivi_demandes.dart:76 |
| changement_classe_page (ChangementClassePage) | Flèche du changement de classe |  | ferme | (c'est le retour) fermeture brute (S2-03) | la page visée | aucun | features/suivi_demandes/changement_classe_page.dart:58 |
| changement_classe_page (ChangementClassePage) | (_retour) | /tuteur/demandes | remplace la pile | R2 | la page visée | aucun | features/suivi_demandes/changement_classe_page.dart:60 |
| bloc_compte_rendu (BlocCompteRendu) | Voir la progression (compte rendu) | cheminClasse(classeId!, eleveId, segment) | empile | R1 | La progression de la classe ; le choix d'enfant passe à cet enfant sans le dire (S2-06) | aucun | features/suivi_foyer/bloc_compte_rendu.dart:131 |
| composants_historique (EnteteHistorique) | Séances / Observations | /tuteur/suivi | remplace la pile | R2 | la page visée | aucun | features/suivi_foyer/composants_historique.dart:134 |
| detail_observations_page (DetailObservationsPage) | (retour) | /tuteur/suivi/observations | retour | (c'est le retour : R5) | la page visée | aucun | features/suivi_foyer/detail_observations_page.dart:80 |
| detail_observations_page (DetailObservationsPage) | Retour à l'historique | /tuteur/suivi/observations | remplace la pile | R2 | la page visée | aucun | features/suivi_foyer/detail_observations_page.dart:102 |
| detail_seance_page (DetailSeancePage) | Détail de la séance | /tuteur/suivi | retour | (c'est le retour : R5) | la page visée | aucun | features/suivi_foyer/detail_seance_page.dart:94 |
| detail_seance_page (DetailSeancePage) | Retour à l'historique | /tuteur/suivi | remplace la pile | R2 | la page visée | aucun | features/suivi_foyer/detail_seance_page.dart:120 |
| observations_page | Observations du {date}, {classe}, {etat} | ? | empile | R1 | la page visée | aucun | features/suivi_foyer/observations_page.dart:248 |
| suivi_foyer_page | Séance du {date}, {classe}, {etat} | /tuteur/seances/:seanceId | empile | R1 | la page visée | aucun | features/suivi_foyer/suivi_foyer_page.dart:356 |
| routes_tc_b | (build) | cheminApprendre(groupe: widget.groupeId) | remplace la pile | R2 | la page visée | aucun | features/tc_catalogue/routes_tc_b.dart:154 |
| routes_tc_a | Rejoindre (adulte : accueil, Ma classe, lumière du cercle) | /salle | remplace la pile | La salle n'a pas d'adresse de retour : en sortant, la racine du compte, c'est-à-dire l'Accueil FAMILLE pour un parent élève (S1-04) | La salle | L'enseignant voit l'élève entrer | features/tc_mes_groupes/routes_tc_a.dart:82 |

#### 1.2 Espace de l'élève (adulte et mineur)

| Écran | Geste (libellé) | Mène à | Empile ou remplace | Le retour (flèche, bord, navigateur, Échap) | Après l'action, on atterrit sur | Ce que voit l'autre rôle | Fichier:ligne |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| planche_documents | (_ouvrir) | chemin | remplace la pile | R2 | la page visée | aucun | core/apprendre/planche_documents.dart:324 |
| app_router | (onRetour) | /eleve | remplace la pile | R2 | la page visée | aucun | core/router/app_router.dart:1024 |
| app_router | (onRetour) | /eleve | remplace la pile | R2 | la page visée | aucun | core/router/app_router.dart:1106 |
| app_router | (onRetour) |  | ferme | R4 | la page visée | aucun | core/router/app_router.dart:1106 |
| accueil_adulte_page (CartePersonnaliserAdulte) | Personnaliser le parcours | /eleve/adulte/parcours | empile | R1, sans geste du bord (R7) | Son parcours, dans son espace | aucun | features/accueil_adulte/accueil_adulte_page.dart:627 |
| routes_accueil_adulte | Ressources de la classe | cheminApprendre(groupe: groupeId) | remplace la pile | R2 | la page visée | aucun | features/accueil_adulte/routes_accueil_adulte.dart:68 |
| routes_accueil_adulte | (onVoirDernieresSeances) | /eleve/adulte/seances | remplace la pile | R2 | la page visée | aucun | features/accueil_adulte/routes_accueil_adulte.dart:70 |
| routes_accueil_adulte | Mes finances | /eleve/finances | remplace la pile | R2 | la page visée | aucun | features/accueil_adulte/routes_accueil_adulte.dart:71 |
| routes_accueil_adulte | Voir ma classe | /eleve/adulte/classe | remplace la pile | R2 | la page visée | aucun | features/accueil_adulte/routes_accueil_adulte.dart:74 |
| routes_accueil_adulte | (onRetour) | /eleve/adulte | remplace la pile | R2 | la page visée | aucun | features/accueil_adulte/routes_accueil_adulte.dart:109 |
| routes_accueil_adulte | (onRetour) | /eleve/adulte | remplace la pile | R2 | la page visée | aucun | features/accueil_adulte/routes_accueil_adulte.dart:143 |
| routes_accueil_adulte | Recharger (Mes finances de l'élève adulte) | /tuteur/foyer/recharge | remplace la pile | Change d'espace ; flèche de la recharge : le Foyer de la famille ; navigateur refusé (garde) | Après paiement : le Foyer de la famille (S1-02) | aucun | features/accueil_adulte/routes_accueil_adulte.dart:147 |
| routes_accueil_adulte | (onMouvements) | /eleve/finances/mouvements | remplace la pile | R2 | la page visée | aucun | features/accueil_adulte/routes_accueil_adulte.dart:149 |
| routes_accueil_adulte | (onNosPrix) | /eleve/finances/prix | remplace la pile | R2 | la page visée | aucun | features/accueil_adulte/routes_accueil_adulte.dart:150 |
| routes_accueil_adulte | (onRetour) | /eleve/finances | remplace la pile | R2 | la page visée | aucun | features/accueil_adulte/routes_accueil_adulte.dart:156 |
| routes_accueil_adulte | (onRetour) | /eleve/finances | remplace la pile | R2 | la page visée | aucun | features/accueil_adulte/routes_accueil_adulte.dart:162 |
| accueil_eleve_selon_presentation (AccueilEleveSelonPresentation) | (aller) | chemin | remplace la pile | R2 | la page visée | aucun | features/accueil_eleve/accueil_eleve_selon_presentation.dart:36 |
| accueil_eleve_selon_presentation (AccueilEleveSelonPresentation) | (onRejoindreEspace) | /salle | remplace la pile | R2 | la page visée | aucun | features/accueil_eleve/accueil_eleve_selon_presentation.dart:74 |
| carte_choisir_classe (CarteChoisirClasse) | Choisir un créneau (adulte) | /eleve/adulte/parcours | empile | R1, sans geste du bord (R7) | Son parcours, dans son espace | aucun | features/accueil_famille/carte_choisir_classe.dart:120 |
| onglet_bibliotheque | Continuer | /eleve/coran | remplace la pile | R2 | la page visée | aucun | features/apprendre/onglet_bibliotheque.dart:202 |
| aide_page (AideComptePage) | Aide et support | /tuteur/compte | retour | (c'est le retour : R5) | la page visée | aucun | features/compte/aide_page.dart:40 |
| espaces_compte (SelecteurEspaces) | Sélecteur d'espaces (Compte > Espaces) | adresses.de(espace) | remplace la pile | R2 | L'espace choisi ; ni la famille ni l'espace élève n'y figurent (S2-02) | aucun | features/compte/espaces_compte.dart:447 |
| espaces_compte (SelecteurEspaces) | Espaces | context, titre: t.compte.espaces, constructeur: (BuildContext feuille) | feuille par-dessus | R8 | la page visée | aucun | features/compte/espaces_compte.dart:493 |
| espaces_compte (SelecteurEspaces) | Espaces |  | ferme la feuille | R8 | la page visée | aucun | features/compte/espaces_compte.dart:498 |
| routes_n2_foyer_adulte (RoutesN2) | (onVoirRessources) | cheminApprendre(groupe: groupeId) | remplace la pile | R2 | la page visée | aucun | features/foyer/routes_n2_foyer_adulte.dart:68 |
| ma_classe_adulte_page | Ressources de la classe | /tc/bibliotheque | remplace la pile | R2 | la page visée | aucun | features/ma_classe_adulte/ma_classe_adulte_page.dart:316 |
| entree_recherche (EntreeRechercheSupports) | Rechercher dans les supports | /recherche | empile | R1, sans geste du bord (R7) | la page visée | aucun | features/recherche/entree_recherche.dart:50 |
| entree_recherche (LoupeRecherche) | Rechercher | /recherche | empile | R1, sans geste du bord (R7) | la page visée | aucun | features/recherche/entree_recherche.dart:99 |
| entree_recherche | (_surTouche) | /recherche | empile | R1, sans geste du bord (R7) | la page visée | aucun | features/recherche/entree_recherche.dart:148 |
| bloc_garantie_demande (BlocGarantieDemande) | (onPayer) | /tuteur/foyer/recharge | empile | BLOQUÉ : flèche et navigateur refusés par la garde des contextes (R6) | la page visée | aucun | features/suivi_demandes/bloc_garantie_demande.dart:160 |
| suivi_demandes_page (SuiviDemandesPage) | Flèche du suivi des demandes |  | ferme | (c'est le retour) fermeture brute : le navigateur peut rouvrir la page fermée (S2-03) | la page visée | aucun | features/suivi_demandes/suivi_demandes_page.dart:93 |
| suivi_demandes_page (SuiviDemandesPage) | Chaque demande avance étape par étape. Vous êtes prévenu à chaque pass | /tuteur | remplace la pile | Change d'espace ; navigateur refusé (R6) | la page visée | aucun | features/suivi_demandes/suivi_demandes_page.dart:95 |
| suivi_demandes_page (CarteDemande) | Voir la nouvelle classe {dePrenom} | /tuteur/demandes/:demandeId/changement | empile | BLOQUÉ : flèche et navigateur refusés par la garde des contextes (R6) | la page visée | aucun | features/suivi_demandes/suivi_demandes_page.dart:275 |
| suivi_demandes_page (CarteDemande) | Choisir un autre créneau pour {prenom} | /tuteur/parcours/:eleveId | empile | BLOQUÉ : flèche et navigateur refusés par la garde des contextes (R6) | la page visée | aucun | features/suivi_demandes/suivi_demandes_page.dart:286 |
| entree_bibliotheque (EntreeBibliothequeMaClasse) | Toutes vos ressources de révision, au même endroit. | /tc/bibliotheque | empile | R1, sans geste du bord (R7) | la page visée | aucun | features/suivi_eleve/entree_bibliotheque.dart:61 |
| entree_bibliotheque (EntreeBibliothequeMaClasse) | Toutes vos ressources de révision, au même endroit. | chemin! | remplace la pile | R2 | la page visée | aucun | features/suivi_eleve/entree_bibliotheque.dart:62 |
| suivi_famille_page (SuiviDemandesEntree) | Flèche du suivi (frise) |  | ferme | (c'est le retour) fermeture brute (S2-03) | la page visée | aucun | features/suivi_famille/suivi_famille_page.dart:104 |
| suivi_famille_page (SuiviDemandesEntree) | (_retour) | repli | remplace la pile | R2 | la page visée | aucun | features/suivi_famille/suivi_famille_page.dart:106 |
| suivi_famille_page (SuiviFamillePage) | Faire une demande | demander | remplace la pile | R2 | la page visée | aucun | features/suivi_famille/suivi_famille_page.dart:175 |
| suivi_famille_page | Voir le suivi | chemins.detail(frise.demandeId) | remplace la pile | R2 | la page visée | aucun | features/suivi_famille/suivi_famille_page.dart:223 |
| suivi_famille_page | Retour aux demandes | liste | remplace la pile | R2 | la page visée | aucun | features/suivi_famille/suivi_famille_page.dart:300 |
| suivi_famille_page | Choisir un autre créneau pour {prenom} (demande close) | /tuteur/parcours/:eleveId | empile | Depuis l'espace élève : BLOQUÉ (garde) ; depuis la famille : R1 | Le parcours dans l'espace FAMILLE, même pour l'adulte dans le sien (S1-06) | aucun | features/suivi_famille/suivi_famille_page.dart:564 |

#### 1.3 Pages communes vues par la famille (Compte, salle, espaces)

| Écran | Geste (libellé) | Mène à | Empile ou remplace | Le retour (flèche, bord, navigateur, Échap) | Après l'action, on atterrit sur | Ce que voit l'autre rôle | Fichier:ligne |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| compte_page | Toutes vos ressources de révision, au même endroit. | /tc/bibliotheque | empile | R1 | la page visée | aucun | features/compte/compte_page.dart:175 |
| compte_page | Gérer les profils de vos enfants | /tuteur/foyer | remplace la pile | R2 | la page visée | aucun | features/compte/compte_page.dart:185 |
| compte_page | (onPress) | /compte/informations | empile | R1 | la page visée | aucun | features/compte/compte_page.dart:212 |
| compte_page | (onPress) | /compte/connexion | empile | R1 | la page visée | aucun | features/compte/compte_page.dart:219 |
| compte_page | Votre accord | /compte/sorties | empile | R1 | la page visée | aucun | features/compte/compte_page.dart:231 |
| compte_page | La double vérification de chaque connexion de la direction | /compte/securite | empile | R1 | la page visée | aucun | features/compte/compte_page.dart:240 |
| compte_page | Téléchargez vos données ou demandez la suppression de votre compte. | /compte/mes-donnees | empile | R1 | la page visée | aucun | features/compte/compte_page.dart:250 |
| compte_page | Aide et contact | /eleve/aide | empile | R1 | la page visée | aucun | features/compte/compte_page.dart:261 |
| preparation_eleve | Micro | context, titre: t.salle.micro, constructeur: (BuildContext contexte) = | feuille par-dessus | R8 | la page visée | aucun | features/salle/preparation_eleve.dart:121 |
| preparation_eleve | Le micro est bloqué dans les réglages de cet appareil. | _Choix.continuer | ferme la feuille | R8 | la page visée | aucun | features/salle/preparation_eleve.dart:135 |
| preparation_eleve | Le micro est bloqué dans les réglages de cet appareil. | _Choix.reglages | ferme la feuille | R8 | la page visée | aucun | features/salle/preparation_eleve.dart:136 |
| salle_page | (_quitterControle) | adresseCompteRendu(widget.cheminCompteRenduControle, widget.seanceId) | remplace la pile | R2 | la page visée | aucun | features/salle/salle_page.dart:1747 |
| salle_page | (_ouvrirCahier) | retour == null ? chemin : Uri.parse(chemin) .replace( queryParameters: | remplace la pile | R2 | la page visée | aucun | features/salle/salle_page.dart:2024 |
| salle_page | Flèche de la salle (quitter l'écran) | retour | remplace la pile | (c'est le retour) l'adresse du billet si elle existe | La page d'où l'on est entré | aucun | features/salle/salle_page.dart:2047 |
| salle_page | (_quitterLEcran) | /enseignant/groupe/:groupeId | remplace la pile | R2 | la page visée | aucun | features/salle/salle_page.dart:2052 |
| salle_page | Retour à la Classe (salle) | /tc/groupes | remplace la pile | R2 | Pour un tuteur : l'Accueil famille, même pour l'adulte entré depuis son espace (S1-04) | aucun | features/salle/salle_page.dart:2063 |
| salle_page | Rentrer (fin ou impasse) | retour | remplace la pile | R2 | L'adresse du billet si elle existe | aucun | features/salle/salle_page.dart:2086 |
| salle_page | Rentrer, sans adresse de retour | / | remplace la pile | R2 | La racine du compte : pour un parent élève, l'Accueil FAMILLE (S1-04) | aucun | features/salle/salle_page.dart:2090 |
| salle_page | Élèves | context, titre: t.tc.classe.roster.titre, constructeur: (BuildContext  | feuille par-dessus | R8 | la page visée | aucun | features/salle/salle_page.dart:2231 |
| salle_page | Élèves |  | ferme la feuille | R8 | la page visée | aucun | features/salle/salle_page.dart:2239 |
| salle_page | (_voirFiche) | context, titre: eleve.firstName, constructeur: (BuildContext _) => Fic | feuille par-dessus | R8 | la page visée | aucun | features/salle/salle_page.dart:2264 |
| salle_page | Présence | context, titre: t.presence.titre, constructeur: (BuildContext _) => _L | feuille par-dessus | R8 | la page visée | aucun | features/salle/salle_page.dart:2390 |
| salle_page | Bibliothèque | context, // Plan de composition du 26/10/2026 : « Bibliotheque » parto | feuille par-dessus | R8 | la page visée | aucun | features/salle/salle_page.dart:3500 |
| salle_page | La page s'ouvre pour toute la classe. | true | ferme la feuille | R8 | la page visée | aucun | features/salle/salle_page.dart:3513 |
| salle_page | (onRetour) | / | remplace la pile | R2 | la page visée | aucun | features/salle/salle_page.dart:3830 |
| salle_page | (onNaviguer) | route | remplace la pile | R2 | la page visée | aucun | features/salle/salle_page.dart:3863 |
| salle_page | (onRevenirJournee) | /enseignant/journee | remplace la pile | R2 | la page visée | aucun | features/salle/salle_page.dart:3871 |
| salle_page | (onRetourClasse) | /eleve/suivi | remplace la pile | R2 | la page visée | aucun | features/salle/salle_page.dart:3896 |
| salle_page | (onClasse) | /eleve/suivi | remplace la pile | R2 | la page visée | aucun | features/salle/salle_page.dart:3897 |
| salle_page | Aide (salle de l'élève) | /compte | remplace la pile | R2 | la page visée | aucun | features/salle/salle_page.dart:3903 |


## 2. Les défauts

### 2.0 Les deux exemples du directeur, cas par cas

**A. Le parent entre dans son propre espace d'élève.** Accueil famille, il choisit sa propre ligne dans la rangée des
profils, puis « Ouvrir mon espace élève » (`accueil_famille_relie.dart:31-33`, adresse
`/eleve/adulte?retour=/tuteur`, `routes.dart:204-205`). Il est sur son accueil d'élève (barre Aujourd'hui, Apprendre,
Suivi, Profil).

| Retour | Ce qui se passe | Verdict | Preuve |
| :--- | :--- | :--- | :--- |
| Flèche de l'écran | Aucune flèche sur l'accueil adulte (racine de l'onglet). Sortie volontaire : la carte « Retour à l'accueil de la famille » | Bon | `accueil_adulte_page.dart:376-385` |
| Geste du bord | Rien : la coquille de l'élève n'écoute pas le bord | S2-01 | `app_router.dart:4338-4341` |
| Bouton du navigateur | Refusé : il reculerait de `/eleve` vers `/tuteur` ; la page reste | Bon (FAM-6) ; une entrée consommée (S2-05) | `retour_ferme_feuille.dart:106-119, 151-162` |
| Échap | Rien | S2-15 | `app_bottom_sheet.dart:1913-1921` (seul Échap des pages de la famille) |

Le retour ne le fait donc plus sortir. **Mais six gestes de son espace le font sortir sans le dire** (S1-01 à
S1-06), et, une fois dans la famille, la même garde l'empêche de revenir : le navigateur est refusé dans l'autre
sens, et une flèche qui « recule » vers l'espace élève ne fait rien.

| Sortie sans le vouloir | Flèche | Bord | Navigateur | Échap | Défaut |
| :--- | :--- | :--- | :--- | :--- | :--- |
| « Profil » (cercle) | Aucune (racine de l'onglet Compte de la famille) | L'Accueil famille | Refusé | Rien | S1-01 |
| « Recharger » (Mes finances) | Le Foyer de la famille | Recule simplement (S2-16) ; refusé vers l'espace élève | Refusé | Rien | S1-02 |
| Une notification d'un enfant (cloche) | Recule : **refusé, ne fait rien** | Le même : rien | Refusé | Rien | S1-03 |
| Sortir de la salle | Arrive sur l'Accueil famille (racine) : aucune flèche | Rien | Revient à l'adresse de la salle (page commune, sans billet : non vérifié), puis refusé vers l'espace élève | Rien | S1-04 |
| « Retour au Foyer », « Paiements », photo (son parcours) | Foyer : Compte ; fiche empilée : **rien** | Le même | Refusé | Rien | S1-05 |
| « Choisir un autre créneau » (sa demande close) | Recule : **refusé, ne fait rien** | Le même | Refusé | Rien | S1-06 |

**B. Le tuteur change d'enfant sans le vouloir.** Le sélecteur de l'Accueil remplace l'adresse par
`/tuteur?eleve=<enfant>` et écrit le choix en mémoire (`accueil_famille_page.dart:594-604`).

| Retour | Ce qui se passe | Verdict | Preuve |
| :--- | :--- | :--- | :--- |
| Flèche | Aucune à l'Accueil | Bon | |
| Geste du bord | À l'Accueil : rien | Bon | `app_router.dart:4352-4354` |
| Bouton du navigateur | Une entrée par enfant choisi ; un retour vers un autre enfant est refusé | Bon pour l'enfant (FAM-6) ; un appui « mort » par changement (S2-05) | `retour_ferme_feuille.dart:163-172` |
| Échap | Rien | S2-15 | |

Le retour ne change donc plus d'enfant sur l'Accueil. **Mais l'enfant change sans le vouloir par trois autres
chemins** : l'onglet Suivi et l'Accueil se contredisent (S1-07), « Historique » depuis une Classe ignore l'enfant
demandé (S1-08), et deux liens changent le choix en silence (S2-06). Les notifications qui ouvrent l'Accueil sans
nommer l'enfant (S2-09) montrent l'enfant choisi en dernier, pas celui dont elles parlent.

### 2.1 S1 : graves

**S1-01. « Profil » fait sortir le parent de son espace d'élève.**
- Scénario : le parent qui suit aussi des cours est dans son espace d'élève ; il touche le cercle « Profil » pour
  changer sa photo : il se retrouve dans le **Compte de la famille**, sous la barre de la famille (Accueil, Messages,
  Suivi, Compte). Le retour du navigateur est refusé ; la page, racine d'onglet, n'a pas de flèche ; le geste du bord
  mène à l'Accueil famille. Pour revenir : Accueil, choisir sa ligne, « Ouvrir mon espace élève ».
- Loi : FAM-6 et § 5.5 de `00-LIRE-D-ABORD` (on change de contexte par le sélecteur qui nomme le contexte cible) ;
  CONTRAT-NAVIGATION § 3 (la rubrique qui possède la page).
- Code : `nav_shell.dart:168-173` (Profil = `/compte`), `app_router.dart:4266-4271` (destination sans branche :
  `go`), `redirection.dart:559-561` (`/compte` → `/tuteur/compte` pour un titulaire).
- Correction : le cercle de l'espace élève ouvre un Compte rangé dans la coquille de l'élève (ou un Compte commun qui
  garde la coquille d'où l'on vient), jamais `/tuteur/compte`.
- Zone : `lib/core/router/app_router.dart` (coquille de l'élève), `lib/core/router/redirection.dart`,
  `lib/core/widgets/nav_shell.dart`.

**S1-02. « Recharger » emmène l'élève adulte payer dans l'espace de la famille et l'y laisse.**
- Scénario : dans « Mes finances » de son espace d'élève, il touche « Recharger » : la page de paiement s'ouvre sous
  la barre de la famille. Il paie : le prestataire le renvoie sur le résultat, puis « Revenir » le pose sur le
  **Foyer de la famille**. S'il abandonne, la flèche le pose aussi sur le Foyer. Le navigateur refuse de revenir à
  son espace.
- Loi : FAM-6 ; CONTRAT-NAVIGATION § 7 (après une action, on reste où l'on est).
- Code : `routes_accueil_adulte.dart:146-147` (`go`), `app_router.dart:1566-1572` (abandon), `1576-1582` (fin),
  `1604-1613` (« Revenir »), `lib/main.dart:959-962` (retour du prestataire, toujours sous `/tuteur/foyer/recharge`).
- Correction : la recharge reçoit son origine (`?depuis=` existe déjà pour le Compte) et y revient, résultat compris,
  pour l'espace élève comme pour l'Accueil et la fiche.
- Zone : `lib/core/router/app_router.dart` (route de la recharge et du résultat), `lib/main.dart`,
  `lib/features/accueil_adulte/routes_accueil_adulte.dart`, `lib/core/router/routes.dart`.

**S1-03. La cloche de l'espace d'élève ouvre les objets de la famille, et la flèche ne ramène plus.**
- Scénario : le parent, dans son espace d'élève, ouvre sa cloche : elle liste **toutes** ses notifications, celles de
  ses enfants comprises. Il touche « Une séance est annulée » d'un enfant : la Classe de l'enfant s'empile, sous la
  barre de la famille. La flèche recule dans l'historique vers l'espace élève : la garde refuse, **rien ne se passe** ;
  le geste du bord et le navigateur pareil. Impasse : il doit passer par l'Accueil famille. Même chose depuis la page
  complète des notifications (en `go`), et pour « Des créneaux sont ouverts » qui le concerne lui-même (adresse
  `/tuteur/parcours/<lui>`).
- Loi : FAM-6 ; S1 « impasse » du cahier ; CONTRAT-NAVIGATION § 4 (un seul ordre de retour).
- Code : `ouvrir_cloche.dart:33-43` (toute adresse `/tuteur/...` est empilée), `notifications_page.dart:100-106`,
  `notifications_supabase.dart:401-406` (une liste par destinataire, sans tenir compte de l'espace),
  `app_router.dart:4194-4196` (la cloche de l'élève adulte), `retour_ferme_feuille.dart:106-119` (le refus).
- Correction : dans l'espace élève, la cloche ne montre que les notifications de portée « soi » et dit, sur les
  autres, « dans l'espace de la famille » en ouvrant ce changement par le sélecteur nommé ; ou bien l'objet de la
  famille s'ouvre avec un retour explicite vers l'espace élève.
- Zone : `lib/features/notifications/cloche/`, `lib/features/notifications/notifications_page.dart`,
  `lib/core/capacites/notifications_supabase.dart`.

**S1-04. Sortir de la salle ramène le parent élève à l'accueil de la famille.**
- Scénario : il rejoint son cours depuis son accueil d'élève, depuis « Ma classe » ou par la lumière du cercle. À la
  fin, « Rentrer », la flèche de la salle ou « Retour à la Classe » le posent sur **l'Accueil de la famille** : le
  billet de la salle n'a pas d'adresse de retour et la racine d'un titulaire est `/tuteur`. Le compte « pour moi »
  n'est pas touché (`/tuteur` le renvoie vers son accueil adulte).
- Loi : CONTRAT-NAVIGATION § 4 (revenir d'où l'on vient) ; FAM-6.
- Code : `routes_tc_a.dart:76-92` (billet sans `retour`), utilisé par `routes_accueil_adulte.dart:66`,
  `routes_n2_foyer_adulte.dart:66`, `halo_salle.dart:226` ; `salle_page.dart:2042-2056`, `2058-2064`, `2078-2091`.
  Les entrées de l'enfant et du tuteur portent bien leur retour (`rejoindre_avec_eleve.dart:162-176`,
  `accueil_eleve_page.dart:524-545`).
- Correction : `preparerSalleEleve` met dans le billet l'adresse courante comme retour, comme les deux autres entrées.
- Zone : `lib/features/tc_mes_groupes/routes_tc_a.dart` (une ligne), à vérifier dans `lib/features/salle/`.

**S1-05. Son propre parcours renvoie le parent élève dans le Foyer de la famille.**
- Scénario : depuis son accueil d'élève, « Personnaliser le parcours » ou « Choisir un créneau » ouvre son parcours
  (`/eleve/adulte/parcours`). Sur le récapitulatif, « Retour au Foyer » le pose sur le **Foyer de la famille**. Si
  le parcours est bloqué par une dette, « Paiements » empile sa fiche (onglet Finances) **dans la famille** ; s'il
  manque sa photo, le lien empile sa fiche (Informations) dans la famille : dans ces deux cas, la flèche ne fait plus
  rien (refus de la garde). Sans pile (rechargement), la flèche du parcours va à l'Accueil famille.
- Loi : FAM-6 ; S1 « un bouton qui mène à un écran qui ne correspond pas à son verbe » ; § 4.
- Code : `parcours_offres_page.dart:160` (repli `/tuteur`), `288-293` et `446-451` (« Retour au Foyer »),
  `choisir_classe_page.dart:448-452` (Paiements), `1029-1031` (photo) ; la page est la même pour la famille et pour
  soi (`routes_accueil_adulte.dart:92-104`, paramètre `soi`).
- Correction : quand `soi` est vrai, ces trois gestes et le repli visent l'espace élève (son accueil, ses finances,
  son Profil) ; « Retour au Foyer » devient le retour d'où l'on vient.
- Zone : `lib/features/parcours_offres/`.

**S1-06. « Choisir un autre créneau » d'une demande close l'emmène dans la famille et la flèche s'y bloque.**
- Scénario : dans son espace d'élève, il suit sa demande ; elle est close ; il touche « Choisir un autre créneau » :
  le parcours de la **famille** s'empile (`/tuteur/parcours/<lui>`). La flèche du parcours recule vers l'espace
  élève : refusée, rien ne se passe. Impasse.
- Loi : FAM-6 ; impasse.
- Code : `suivi_famille_page.dart:557-567` (adresse en dur `Routes.parcoursPour`, alors que la page connaît ses
  chemins `CheminsSuivi.adulte`, `66-84`).
- Correction : `CheminsSuivi` porte aussi l'adresse du parcours (famille : `/tuteur/parcours/<id>` ; adulte :
  `/eleve/adulte/parcours`) et le lien la lit.
- Zone : `lib/features/suivi_famille/suivi_famille_page.dart`.

**S1-07. L'onglet Suivi et l'Accueil se contredisent sur l'enfant choisi.**
- Scénario : sur l'Accueil, le parent regarde son enfant A (adresse `?eleve=A`). Il passe dans Suivi et choisit l'enfant B
  dans le sélecteur de l'historique. Il touche l'onglet Accueil : l'onglet rouvre sa dernière adresse, `?eleve=A`, et dès que
  l'Accueil se redessine (le retour sur un onglet relit ses données, `app_router.dart:4273-4277`) l'adresse
  **réécrit le choix** à A. Il revient dans Suivi : c'est l'historique de A. Son choix de B est annulé sans qu'il
  l'ait voulu, et il ne le voit qu'en lisant le prénom.
- Loi : FAM-6 (on ne change d'enfant que par le sélecteur) ; S1 « une donnée vue... contredit » (deux vérités du même
  choix : l'adresse de l'Accueil et la mémoire).
- Code : `accueil_famille_page.dart:436-449` (l'adresse l'emporte et réécrit la mémoire après l'affichage),
  `composants_historique.dart:118` (le sélecteur de Suivi n'écrit que la mémoire), `suivi_foyer_page.dart:64-94`.
- Non prouvé : le moment exact du redessin ; si l'Accueil, gardé en arrière-plan, se redessine pendant que le parent
  est dans Suivi (relecture de ses données), le choix de B peut revenir à A sous ses yeux. À voir en navigateur.
- Correction : un seul détenteur du choix : le sélecteur de Suivi écrit aussi l'adresse de l'Accueil (ou l'Accueil
  ne réécrit plus la mémoire au retour d'onglet, seulement au chargement).
- Zone : `lib/features/accueil_famille/accueil_famille_page.dart`, `lib/features/suivi_foyer/`.

**S1-08. « Historique » depuis la Classe d'un enfant ignore l'enfant et la classe dès la deuxième fois.**
- Scénario : le parent ouvre la Classe de l'enfant B (par une notification, alors que l'enfant A est choisi) et
  touche « Historique » : l'adresse demande `?eleve=B&classe=<classe>`, mais l'onglet Suivi, déjà ouvert une fois, ne
  relit pas l'adresse : il montre **l'historique de A, toutes classes**. Le bouton dit « cet enfant, cette classe » et ne
  le fait pas.
- Loi : S1 « un bouton mène à un écran qui ne correspond pas à son verbe » ; CONTRAT-NAVIGATION § 5 (l'adresse dit la
  page et ses filtres).
- Code : `classe_tuteur_page.dart:191-201` (`go` avec `eleve` et `classe`), `suivi_foyer_page.dart:64-94` (la
  demande n'est lue qu'une fois, `_requeteLue`), `app_router.dart:1345-1349` (même clé de page : l'état est gardé).
- Correction : la page relit `eleve` et `classe` à chaque changement d'adresse (comparer à la dernière demande lue
  au lieu d'un booléen).
- Zone : `lib/features/suivi_foyer/suivi_foyer_page.dart`.

### 2.2 S2 : moyens

| N° | Scénario | Loi | Fichier:ligne | Correction proposée | Zone |
| :--- | :--- | :--- | :--- | :--- | :--- |
| S2-01 | L'élève (adulte ou enfant) glisse du bord sur une page empilée de son espace : rien ; chez le tuteur, le même geste revient. | CN § 4 (le bord vaut la flèche) | `app_router.dart:4338-4341` | Poser `avecRetour` aussi pour la coquille de l'élève (accueil de l'élève comme racine). | `lib/core/router/app_router.dart` |
| S2-02 | Le parent cherche à passer de la famille à son espace d'élève par le cercle Compte > Espaces : ni la famille ni l'espace élève n'y sont ; il faut choisir sa ligne sur l'Accueil puis un lien, et revenir par une carte en bas de page. | § 5.5 de 00-LIRE-D-ABORD (le sélecteur au même endroit partout, qui écrit le contexte cible) | `espaces_compte.dart:42-60` (`EspaceTravail` sans famille ni élève), `accueil_famille_page.dart:615-627`, `accueil_adulte_page.dart:376-385` | Ajouter « Famille » et « Mon espace élève » au sélecteur d'espaces quand la capacité est servie, et nommer l'espace courant. | `lib/features/compte/espaces_compte.dart` |
| S2-03 | Il ferme le suivi des demandes (ou le changement de classe, Mes données, Nos enseignants, l'aide de l'élève) par la flèche ; le bouton du navigateur **rouvre** la page fermée. | CN § 4 (ce qu'on vient de fermer ne se rouvre jamais) | `suivi_famille_page.dart:100-107`, `suivi_demandes_page.dart:90-96`, `changement_classe_page.dart:56-61`, `mes_donnees_page.dart:302`, `routes_nos_enseignants.dart:75`, `app_router.dart:1104-1106`, `page_shell.dart:281-287` (retour par défaut) | Remplacer ces `pop()` par `retourBureau` (qui recule dans l'historique). | ces fichiers |
| S2-04 | Dans la fiche d'un enfant, il passe d'Informations à Finances puis à Accès ; la flèche le ramène à Finances, puis à Informations, au lieu de sortir de la fiche. Même chose avec le filtre des mouvements. | CN § 4 et § 5 (remplacer : seulement pour changer de rubrique) | `fiche_eleve_page.dart:562`, `foyer/fiche/mouvements_page.dart:415` | Changer d'onglet ou de filtre par `Router.neglect` (adresse mise à jour sans entrée d'historique). | `lib/features/foyer/` |
| S2-05 | Il change d'enfant quatre fois sur l'Accueil, puis veut quitter l'application au téléphone : quatre appuis sur retour « ne font rien » avant que l'application se ferme. | CN § 4.5 (à l'Accueil, au téléphone, on quitte) | `accueil_famille_page.dart:594-604`, `retour_ferme_feuille.dart:116-118` | Changer d'enfant sans entrée d'historique (`Router.neglect`), ce qui rend la garde d'enfant presque inutile. | `lib/features/accueil_famille/`, `lib/core/navigation/` |
| S2-06 | Dans le détail d'une séance de Suivi, « Voir la progression » choisit l'enfant de la séance pour toute l'application, sans le dire ; l'adresse `?eleve=` de Suivi fait de même. | FAM-6 (on change d'enfant par le sélecteur) | `bloc_compte_rendu.dart:128-134`, `suivi_foyer_page.dart:86-89` | Passer l'enfant dans l'adresse de la page ouverte, sans écrire le choix global. | `lib/features/suivi_foyer/` |
| S2-07 | Un élève adulte de rôle « élève » (sans tuteur) ouvre son Compte : la coquille secondaire lui montre la barre de l'élève **mineur** (Accueil, Ma classe, Apprendre, Mon espace) au lieu de la sienne. | CN § 3 | `app_router.dart:4054-4058` (`destinationsPour` sans `eleveAdulte`) | Passer `eleveAdulte` comme dans `_CoquilleNavigation` (`4177-4188`). | `lib/core/router/app_router.dart` |
| S2-08 | Le parent paie depuis l'Accueil ou depuis la fiche d'un enfant ; abandon, fin ou « Revenir » le posent toujours sur le Foyer (ou Compte > Paiements). | CN § 7 | `app_router.dart:1566-1582`, `1604-1613` | Même correction que S1-02 : la recharge revient à son origine. | `lib/core/router/app_router.dart` |
| S2-09 | Une notification ou un courriel de la famille ouvre l'Accueil ou une liste au lieu de l'objet : « élève retiré », « classe supprimée », compte corrigé, enfant ajouté, départ enregistré, ce qui manque (foyer), demande WhatsApp, pause acceptée ou refusée, horaire ouvert (Accueil, enfant choisi en dernier) ; compte rendu transmis (Suivi sans l'enfant) ; demandes (la liste, pas la demande). | CN § 2 (une notification ouvre l'objet ; jamais une liste où chercher ; un courriel jamais l'Accueil) | § 3 ci-dessous, ligne par ligne | Écrire l'enfant (et la demande, la séance) dans la destination, et admettre ces formes dans le contrôle des destinations (serveur et `notifications_supabase.dart:155-250`). | `supabase/migrations/` (nouvelle migration), `lib/core/capacites/notifications_supabase.dart` |
| S2-10 | Dans l'espace famille, le parent touche une notification de sa propre classe (portée « soi », adresse `/eleve`) : il passe dans son espace d'élève sans que rien ne le dise ; le navigateur refuse d'en revenir. | FAM-6, § 5.5 | `ouvrir_cloche.dart:41` (`go`), `20261108100000_courriels_ux.sql:164` | Annoncer le changement d'espace (« Ouvrir dans votre espace élève ») ou ouvrir l'objet dans l'espace courant. | `lib/features/notifications/cloche/` |
| S2-11 | Un compte inscrit « pour moi » ajoute ensuite un enfant : toute demande de `/tuteur` le renvoie à son accueil d'élève, et la carte « Retour à l'accueil de la famille » est cachée pour cet usage : l'Accueil famille de l'enfant est inatteignable (sauf adresse avec `retour`). Nombre de comptes concernés inconnu. | FAM-4 (aucun écran vide), § 5.5 | `redirection.dart:237-246`, `atterrissage_adulte.dart:25-35`, `retour_accueil_famille.dart:20-26` | Ne renvoyer vers l'accueil adulte qu'à l'arrivée (connexion), comme le dit le commentaire, et montrer la carte dès qu'un enfant existe. | `lib/core/router/redirection.dart`, `lib/features/accueil_adulte/` |
| S2-12 | Les notifications de l'adulte sur lui-même n'ouvrent jamais son objet dans son espace : ses demandes (`/tuteur/demandes`), « des créneaux sont ouverts » (`/tuteur/parcours/<lui>`), ses séances (`/eleve`, l'accueil, pas le planning). Un élève adulte de rôle « élève » est renvoyé par le routeur de `/tuteur/...` vers son accueil. | CN § 2 ; FAM-6 | `20261210207200_cy_s1_gestes_notifications.sql:331, 503, 571, 618, 780`, `20261213430000_lot3b_eleves_relance_vues.sql:151`, `20261210115000_ge_socle.sql` (`ge_notifier_famille` : une seule adresse pour tous) | Étendre `mg_notifier_famille_portee` (déjà écrite pour « ce qui manque ») à ces événements, avec les adresses de l'espace élève (`/eleve/adulte/demandes`, `/eleve/adulte/parcours`). | `supabase/migrations/` (nouvelle migration), contrôle des destinations |
| S2-13 | « Paiement reçu », « accès rétabli », « remboursement effectué », litiges : la notification et le courriel ouvrent la page **Recharge** (payer) au lieu du reçu ou des mouvements. | CN § 2 ; S1 du cahier « un bouton... son verbe » (classé S2 : lien de notification) | `20261217100000_h1_paiement.sql:166`, `20261104400000_remboursements_litiges_stripe.sql:321`, `20261018170000_fac_f_relances_suspension.sql:180` | Destination « mouvements » de l'enfant (ou de l'adulte) pour ce qui informe ; la recharge seulement pour ce qui demande de payer (relance, accès suspendu). | `supabase/migrations/`, `notifications_supabase.dart` |
| S2-14 | Deux chemins pour sa propre fiche d'élève : dans la famille (choisir sa ligne, « Voir les horaires », « Créer mon profil élève » qui mène à `/tuteur/parcours/<lui>`) et dans son espace (`/eleve/adulte/parcours`). Selon la porte, il n'est pas dans le même espace. | Invariant « une seule page pour la même chose » ; § 5.5 | `creer_mon_profil_page.dart:158`, `accueil_famille_page.dart:741, 754`, `routes_accueil_adulte.dart:92-104` | Pour le profil du parent, ces portes mènent à son espace élève (ou l'Accueil famille montre seulement le lien « Ouvrir mon espace élève »). | `lib/features/foyer/`, `lib/features/accueil_famille/` |
| S2-15 | Sur ordinateur, Échap sur une page empilée (Classe, fiche, demande) ne fait rien. | CN § 4 (un seul ordre pour les quatre retours) et § 9 | `app_bottom_sheet.dart:1913-1921` (seul Échap côté famille) | Un raccourci Échap dans les coquilles, branché sur le même retour que la flèche. | `lib/core/router/app_router.dart` |
| S2-16 | Le geste du bord appelle le retour générique, pas la flèche de la page : sur la recharge après une commande, la flèche mène où l'on vérifie le paiement, le bord recule simplement (sans passer par le garde-fou de la page, qui n'écoute que la fermeture). Même écart pour le parcours (repli). | CN § 4 (le bord et la flèche font exactement la même chose) | `app_router.dart:4352-4356` et `4392`, `recharge_foyer.dart:426-435, 491-496` | Le bord déclenche la flèche de la page affichée (le `onRetour` de son en-tête), sinon le retour générique. | `lib/core/router/app_router.dart`, `lib/core/widgets/page_shell.dart` |

### 2.3 S3 : cohérence

| N° | Scénario | Loi | Fichier:ligne | Correction proposée | Zone |
| :--- | :--- | :--- | :--- | :--- | :--- |
| S3-01 | Le parent arrive au récapitulatif du parcours depuis l'Accueil : le bouton dit « Retour au Foyer » et mène au Foyer, pas d'où il vient. | CN § 4 ; « aucun libellé ambigu » | `parcours_offres_page.dart:288-293, 446-451` | « Retour » vers l'origine (retour de bureau), libellé qui nomme la page d'origine. | `lib/features/parcours_offres/` |
| S3-02 | Le cercle de l'élève adulte s'appelle « Profil » et ouvre une page titrée « Compte » ; celui de l'enfant s'appelle « Mon espace ». | Libellé égal à l'en-tête | `nav_shell.dart:168-173, 199-204` | Un seul nom pour le cercle et sa page. | `lib/core/widgets/nav_shell.dart`, i18n |
| S3-03 | Courriels dont l'adresse manque (repli du modèle) : « Voir la classe » ouvre la liste des demandes (classe validée, enseignant affecté, changement de classe). Le repli ne sert que sans destination. | Libellé égal à la page | `supabase/functions/_shared/courriel/modeles_fr.ts:254-277, 312` (et les autres langues) | Repli « Voir les demandes », ou adresse de la Classe dans les données. | `supabase/functions/_shared/courriel/` |

## 3. Les notifications et les courriels qui visent la famille

Une seule adresse par notification : la cloche, la poussée et le courriel l'ouvrent tous les trois. Le courriel prend
la destination de la notification (`courriel_notification` ajoute `destination` aux données,
`20261218500000_h15_repli_sans_push.sql:350` ; `lienApp`, `supabase/functions/_shared/courriel/outils.ts:79-83`) ;
l'adresse du modèle n'est qu'un repli (S3-03). L'application n'ouvre que les adresses admises
(`notifications_supabase.dart:155-250` : liste fixe et formes `/tuteur/classes/<id>(/planning)`,
`/tuteur/parcours/<id>`). Un lien de courriel ouvre l'adresse après la connexion, sans la perdre
(`redirection.dart:144-157`).

Ouverte depuis la cloche : une adresse de la famille s'**empile**, les autres remplacent (`ouvrir_cloche.dart:33-43`) ;
depuis la page complète, tout remplace (`notifications_page.dart:100-106`). Ouverte depuis l'autre espace (élève ↔
famille), elle change d'espace : S1-03 et S2-10, pour toutes les lignes.

| Événement | Qui | Ce qu'il ouvre | Bon ? | Source |
| :--- | :--- | :--- | :--- | :--- |
| `classe_creee`, `enseignant_affecte`, `enseignant_change`, `creneau_change`, `eleve_inscrit` | Tuteurs (foyer) ; l'adulte (soi) | Foyer : la Classe de l'enfant `/tuteur/classes/<classe>` ; soi : `/eleve` (son accueil) | Foyer : oui. Soi : l'accueil, pas la classe (S2-12) | `20261108100000_courriels_ux.sql:164-169` (dernière version de `notifier_classe`) |
| `seance_annulee`, `seance_deplacee`, `seance_reportee`, `seance_reportee_nouvelle_date`, `seances_reportees`, `enseignante_absente`, `absence_declaree`, `titulaire_en_retard` | Tuteurs ; soi | Foyer : le planning de la Classe ; soi : `/eleve` | Foyer : oui. Soi : l'accueil (S2-12) | même fonction, branche « séance » ; appelants : `20261102500000`, `20261106500000`, `20261123940000`, `20261217200000` |
| `eleve_retire`, `classe_supprimee` | Tuteurs ; soi | Foyer : `/tuteur` sans l'enfant ; soi : `/eleve` | Non : l'Accueil montre l'enfant choisi en dernier (S2-09) | `20261108100000_courriels_ux.sql:167` |
| `seance_terminee` (fin de séance, travail) | Tuteurs ; soi | Foyer : planning de la Classe ; soi : `/eleve` | Foyer : oui. Soi : l'accueil (S2-12) | `20261103600000_seance_terminee_avis.sql:321-323` |
| Annonce de classe (horloge des annonces) | Tuteurs ; soi | Foyer : la Classe ; soi : `/eleve` | Foyer : oui | `20261123940100_horloge_annonces.sql:273-275` |
| Compte rendu transmis (D1 ter) | Tuteurs ; soi | `/tuteur/suivi` ; soi : `/eleve/suivi` | Non : Suivi sans l'enfant ni la séance (S2-09, et S1-07 pour l'enfant affiché) | `20261107200001_d1ter_evenement_notification.sql:20-21, 46-53` |
| Pause posée sur la classe (calendrier) | Tuteurs ; l'élève | Titulaire : planning de la Classe ; élève : `/eleve` | Oui pour un enfant ; un parent élève reçoit l'adresse de la famille pour sa propre classe (S2-12) | `20261123910000_calendrier_pauses.sql:721-730` |
| Pause acceptée ou refusée | Tuteurs ; l'adulte autonome | `/tuteur` ; `/eleve` | Non : ni l'enfant ni la pause (S2-09) | `20261123910000_calendrier_pauses.sql:1807-1812` |
| `tout_est_pret`, `premier_cours_demain` | Tuteurs ; soi | `/tuteur/demandes` ; `/eleve` | À moitié : une liste, pas la demande (S2-09) | `20261123962000_suivi_attente_pret.sql:132` |
| Place réservée dans une classe (verrou) | Tuteurs ; soi | La Classe ; `/eleve` | Foyer : oui | `20261210207300_cy_s1_courriels_verrou_reserve.sql:177` |
| `demande_prise_en_charge`, `creneau_contre_propose`, `demande_close`, placement dans une classe | Tuteurs, sinon l'élève autonome | `/tuteur/demandes` | Liste, pas la demande (S2-09) ; pour l'adulte lui-même : espace famille (S2-12) | `20261210207200_cy_s1_gestes_notifications.sql:331, 503, 571, 780` ; `20261210207300...:392` ; `20261211150000_restes_cl_demande_classe_sans_prof.sql:508` |
| `places_disponibles` (invitation, relance du jour) | Tuteurs, sinon l'élève autonome | `/tuteur/parcours/<élève>` | Oui pour un enfant ; pour l'adulte lui-même : le parcours de la famille (S2-12) ; depuis l'espace élève : impasse (S1-03) | `20261210207200...:618`, `20261210207300...:385`, `20261213430000_lot3b_eleves_relance_vues.sql:151` |
| `famille_manques` (ce qui manque à la fiche) | Tuteurs (foyer) ; soi | `/tuteur` ; `/eleve` | Foyer : l'Accueil, pas la fiche de l'enfant (S2-09). Soi : bon (son accueil porte « Personnaliser le parcours ») | `20261214800000_famille_manques_soi.sql:170-174` |
| `compte_corrige` (identité, profil retiré ou rétabli, doublon), `enfant_ajoute` | Tuteurs | `/tuteur` | Non : l'Accueil sans l'enfant (S2-09) | `20261210120000_ge_comptes.sql:747, 815, 878, 1008, 1012, 1103` ; `20261210198100_ge_profil_double.sql:517, 599` ; `20261210198000_ge_famille_gestes.sql:286` |
| `eleve_depart_enregistre` | Tuteurs | `/tuteur` | Non : l'Accueil sans l'enfant (S2-09) | `20261210141000_ge_placement.sql:469-470` |
| `whatsapp_demande` et rappels WhatsApp, photo, langue | Tuteurs | `/tuteur` | Oui pour WhatsApp (la ligne est sur l'Accueil) ; photo et langue : l'Accueil, pas la fiche (S2-09) | `20261214500000_lot5a_famille_whatsapp.sql:333, 394, 525, 578` |
| `annonce_direction` sur un horaire ouvert pour une demande | Le demandeur | `/tuteur` | Non : la demande n'est pas ouverte (S2-09) | `20261201013000_famille_horaire_ouvert_avis.sql:79-82` |
| `contact_masque` (coordonnées retirées d'un message) | L'auteur | `/tuteur` ; `/eleve` | Non : ni le fil ni le message (S2-09) | `20261210160000_ge_antifuite.sql:551-556` |
| `paiement_relance`, `acces_suspendu_paiement` | Les payeurs du foyer | `/tuteur/foyer/recharge` | Oui : il faut payer | `20261018170000_fac_f_relances_suspension.sql:180` |
| `paiement_recu`, `acces_retabli_paiement`, `remboursement_effectue`, `litige_ouvert`, `litige_clos` | Les payeurs | `/tuteur/foyer/recharge` | Non : la page pour payer, pas le reçu ni les mouvements (S2-13) | `20261217100000_h1_paiement.sql:166`, `20261103400000_paiement_recu_courriel.sql:153`, `20261104400000_remboursements_litiges_stripe.sql:321` |

Non vérifié : ce que voit un élève adulte de rôle « élève » (sans tuteur) pour les paiements : s'il reçoit une adresse
`/tuteur/foyer/recharge`, le routeur le renvoie à son accueil (`redirection.dart:476-498` n'ouvre `/eleve/*` qu'au
tuteur élève autonome, pas l'inverse). À lire en production par le pilote.
