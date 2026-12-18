# H19-F : la famille et l'élève restent là où ils sont (18/12/2026)

Lot H19-F du pilote : défauts graves S1-02, S1-04, S1-05, S1-06, S1-07, S1-08 du rapport
`H19-PARCOURS-FAMILLE.md`. Branche `claude/h19f-famille`, PR brouillon vers `main`. Aucune migration.
Hors lot : S1-01 et S1-03 (H19-E : routeur, coquilles, cloche), tout S2 et S3.

Directeur, 18/12 : « quand le tuteur rentre dans son propre profil élève, il peut accidentellement en ressortir […]
Je t'avais dit de ratisser large. » ; 17/12 : « ça doit être facile de revenir, mais pas accidentellement ».

## 0. Faux, bloqué, non prouvé

- **Rien n'est prouvé en production.** Les six défauts sont corrigés dans le code et prouvés par des tests (un
  test par défaut, qui échoue sur `main` et passe ici) et par des captures ; « fait » attend l'essai du directeur
  après fusion.
- **La suite complète `flutter test`** : verte dans la CI de la PR (run 50327513479, commit `73f894f65e` : les six
  lots de tests, la construction web, les captures R3, les migrations). En local, la suite entière n'a pas été
  menée à son terme (trop longue ici : arrêtée à 3787 tests passés, 1645 sautés, aucun échec) ; les groupes touchés
  ont été relancés en entier (§3). L'aperçu Vercel de la PR a été sauté par son flux (PR en brouillon).
- **La recharge de l'élève adulte ne propose plus de régulariser un autre membre** : ouverte depuis ses paiements
  d'élève, elle coche son seul profil et ne lit aucune finance d'un autre membre (comme la démonstration adulte,
  FI-9b). Payer pour un enfant reste dans l'espace de la famille. Choix de l'agent (l'intérêt évident : on paie
  pour soi depuis son espace) ; à confirmer par le directeur s'il voulait autre chose.
- **Le retour du prestataire de paiement** (Stripe) est construit d'après l'adresse affichée au moment du
  paiement : payé depuis `/eleve/finances/recharge`, le résultat s'ouvre sous `/eleve/finances/recharge/result`.
  Testé en logique pure et en écran ; **jamais essayé avec un vrai paiement** (rien de payant en test).
- **L'étape « photo » de son propre parcours** montre l'éditeur de photo sur place. Son texte d'aide reste celui
  écrit pour un enfant, à la troisième personne (« Une photo du visage de Bocar […] Son enseignant […] ») : pas
  changé (nouveau texte à faire valider ; hors des six défauts). Captures `h19f_s105_photo_soi_*`.
- **« Choisir un autre créneau » depuis le suivi d'ATTENTE de l'adulte** (`CheminsAttente.adulte`) n'existe pas :
  seul le suivi d'une demande close (S1-06) a ce lien. Non ajouté (pas un défaut nommé ; à décider).
- **Le libellé « Choisir un autre créneau pour {prénom} »** se lit avec son propre prénom quand c'est l'adulte
  lui-même : inchangé (texte, pas de navigation).
- **L'aide de la salle** (`onAide` vers `/compte`) relève de S1-01 (H19-E) : non touchée.
- **Deux textes nouveaux** (« Votre profil élève est introuvable », « Revenez à votre accueil, puis rouvrez votre
  parcours. ») et un troisième (« Revenir à vos paiements ») : écrits en français, anglais et arabe, déclarés dans
  `tool/libelles_sources.json` ; ni relus par le directeur ni par un arabophone.
- **`dart run tool/verifier_revue.dart`, toutes règles, sort en échec (1384 signalements)** : aucun ne vient de ce
  lot (textes sans source, phrases d'échec réseau, boutons de la salle exclus, une case de la page des enseignants).
  Les règles de la CI et de `test/tool/garde_fous_test.dart` sont vertes. Le socle (`tool/revue_socle.txt`) change de
  trois lignes : `routes_accueil_adulte.dart` (le même `go` vers la recharge, avec `eleve: true`), le `go` vers le
  résultat de la recharge, déplacé d'`app_router.dart` (non lu par la règle) vers `recharge_selon_espace.dart`
  (inchangé : le résultat est une sous-route de la recharge, la pile se refait par l'arbre des routes), et
  `parcours_offres_page.dart` passe de 4 à 3 boutons pleins.
- **Règle H19-E** : lue sur sa branche (`origin/claude/h19e-espaces`, encore non fusionnée). Ce lot reste dans
  l'espace de l'élève sans `go` vers la famille ; un conflit de fusion est possible dans `app_router.dart` (ce lot
  n'y change que la route de la recharge).

## 1. En mots simples (pour la page du directeur)

- Un parent qui suit aussi des cours et qui est dans **son espace d'élève** n'en sort plus sans le vouloir :
  - « Recharger » depuis **ses paiements** ouvre le paiement **dans son espace** ; annuler, payer ou revenir le
    ramène à ses paiements, jamais au Foyer de la famille.
  - À la **fin d'un cours**, « Revenir à la classe » le ramène à **sa classe d'élève**, plus à la page des classes
    de la famille.
  - **Son parcours** (choisir un créneau) : « Retour à l'accueil », « Voir les paiements », la photo qui manque et
    la flèche restent dans son espace. La photo se pose **sur place**, sans ouvrir la fiche de la famille.
  - Une **demande close** : « Choisir un autre créneau » ouvre son parcours, plus une page vide de la famille.
- Pour toutes les familles : **l'enfant choisi reste choisi**. Choisir un enfant dans « Suivi » puis revenir sur
  « Accueil » ne remet plus l'enfant d'avant. Et « Historique » depuis la classe d'un enfant montre **cet enfant et
  cette classe**, même si « Suivi » avait déjà été ouvert.
- À essayer (compte d'un parent qui suit aussi des cours) : Profil élève, Mes finances, Recharger, puis la flèche ;
  sur l'accueil de la famille avec deux enfants : Accueil sur le premier, Suivi, choisir le second, revenir sur
  Accueil (le second reste choisi) ; ouvrir la classe d'un enfant, toucher « Historique ».

## 2. Les chaînes de gestes (règle 2), écrites avant le code

### S1-02 : « Recharger » depuis Mes finances (élève adulte)

Geste : sur `/eleve/finances`, toucher « Recharger ».
- Forme : bouton inchangé. Écriture : aucune avant le paiement.
- Où l'on se retrouve : **avant** `go('/tuteur/foyer/recharge?profils=…')`, barre de la famille, abandon et fin
  vers le Foyer. **Après** `go('/eleve/finances/recharge?profils=<lui>')`, la MÊME page `RechargeFoyerPage`, sous la
  barre de l'élève (Aujourd'hui allumé), son seul profil coché, aucune finance d'un autre membre lue.
- Abandon (flèche, « Revenir à vos paiements » si le paiement est indisponible) : `/eleve/finances`.
- Paiement : le prestataire revient sur `/eleve/finances/recharge/result?commande=…` (adresse de retour calculée
  d'après l'adresse affichée, `resultatApresPaiement`). « Retour aux soldes » / reprise : restent sous
  `/eleve/finances/…` ; les finances de l'élève (`mesFinancesProvider`, `mesMouvementsProvider`) et du foyer sont
  relues.
- Ce que voient les autres rôles : inchangé (même commande, même serveur).
- Code : `routes.dart` (`eleveFinancesRecharge`, `eleveFinancesRechargeResultat`, paramètre `eleve:`),
  `recharge_selon_espace.dart` (le constructeur commun aux deux routes, sorti d'`app_router.dart`),
  `routes_accueil_adulte.dart` (deux sous-routes de `/eleve/finances`), `recharge_foyer.dart`
  (`libelleRevenirPaiements`), `main.dart` (adresse de retour). Aucune page dupliquée.

### S1-04 : la sortie de la salle

Geste : l'élève adulte entre en salle depuis sa classe (`/eleve/adulte/classe`) ou ses finances ; la séance finit
(ou la salle se ferme) ; il touche « Revenir à la classe ».
- Avant : `preparerSalleEleve` créait le billet sans adresse de retour ; la salle allait à `/tc/groupes`, alias de
  `/tuteur` pour un tuteur : l'espace de la famille.
- Après : le billet porte l'adresse d'où l'on entre (`cheminCourant`) ; la salle, si cette adresse est dans
  l'espace de l'élève adulte (`/eleve/adulte…`, `/eleve/finances…`), revient à `/eleve/adulte/classe`, sinon comme
  avant (`/tc/groupes`). L'Interface guidée est inchangée.
- Écriture : aucune. Autres rôles : inchangés (l'entrée par la cloche `halo_salle.dart` reçoit aussi l'adresse).

### S1-05 : son propre parcours (`/eleve/adulte/parcours`)

- « Retour au Foyer » (récapitulatif et profil introuvable) devient « Retour à l'accueil » vers `/eleve/adulte`.
- La flèche sans page dessous : `retourBureau(repli: /eleve/adulte)`, plus le Foyer.
- Profil introuvable : titre et phrase pour soi (« Votre profil élève est introuvable », « Revenez à votre accueil,
  puis rouvrez votre parcours. »).
- Bloqué par une dette, « Voir les paiements » : `/eleve/finances`, plus la fiche Finances de la famille.
- La photo manque (son profil n'est pas dans la liste des enfants du foyer) : l'éditeur de photo s'affiche sur
  place (pose sur son propre profil, `poserMaPhoto`) ; « Continuer » apparaît dès que la photo relue existe. Plus
  de lien vers la fiche de la famille.
- « Mes finances », flèche : `retourBureau(repli: /eleve/adulte)`.

### S1-06 : « Choisir un autre créneau » sur une demande close

- Avant : `push('/tuteur/parcours/<id>')` depuis `/eleve/adulte/demandes/…` : une page de la famille, en impasse.
- Après : `CheminsSuivi.choisirPour` ; pour l'adulte, `/eleve/adulte/parcours`. La famille garde
  `/tuteur/parcours/<id>`.

### S1-07 : l'enfant choisi a un seul détenteur

Avant : l'Accueil relisait SON adresse (`?eleve=A`) à chaque redessin et réécrivait le choix ; le sélecteur de
Suivi n'écrivait que la mémoire. Choisir B dans Suivi, revenir sur l'onglet Accueil : A revenait.

Après (`enfant_de_l_adresse.dart`, utilisé par l'Accueil, le Suivi et ses observations) :
- **Une ouverture est une demande** : un `go`, un `push`, un lien, une notification ou une adresse tapée qui arrive
  sur la page avec `?eleve=` fait de cet enfant le choix (et, pour Suivi, `?classe=` pose le filtre).
- **Revenir n'est pas demander** : le retour sur l'onglet (restauration de sa branche) et une marche du navigateur
  gardent le choix ; l'adresse est réalignée dessus (FAM-6 : on ne change d'enfant que par le sélecteur).
- **L'adresse le dit** : quand le choix change (sélecteur de l'Accueil ou de Suivi) et que la page est à l'écran,
  son adresse est remplacée (`replace`, aucune marche de retour par enfant) : `/tuteur?eleve=B`,
  `/tuteur/suivi?eleve=B`. Un rechargement garde l'enfant.
- Le sélecteur de l'Accueil n'écrit plus l'adresse lui-même : un seul écrivain.
- Écriture serveur : aucune. Autres rôles : aucun.

### S1-08 : « Historique » depuis une Classe

- Avant : `_requeteLue` : la demande `?eleve=&classe=` n'était lue qu'à la première ouverture de Suivi.
- Après : relue à chaque ouverture (même mécanisme que S1-07) : l'enfant devient le choix, la classe le filtre.

## 3. Preuves

Un test par défaut, qui échoue sur le code de `main` et passe ici :

| Défaut | Test | Avant (code de `main`) | Après |
| :--- | :--- | :--- | :--- |
| S1-02 | `test/features/accueil_adulte/recharge_adulte_espace_test.dart` (3) | 2 échecs : `Expected '/eleve/finances/recharge' Actual '/tuteur/foyer/recharge'` ; résultat introuvable sous `/eleve/finances` | 3/3 |
| S1-04 | `test/features/salle_test.dart` (« S1-04 », 3) et `test/teaching_core/a/routes_tc_a_test.dart` | 2 + 2 échecs (`retour` nul ; la salle mène aux classes de la famille) | verts |
| S1-05 | `test/parcours/parcours_soi_espace_test.dart` (5) | 5/5 échecs | 5/5 |
| S1-06 | `test/features/suivi_famille/suivi_famille_test.dart` (« demande close : choisir un autre creneau reste chez l eleve ») | 1 échec (aucun témoin `/eleve/adulte/parcours`) | vert |
| S1-07 | `test/router/nav_famille_enseignant_test.dart` (« H19-F S1-07 ») | adresse : `Expected '/tuteur/suivi?eleve=foyer-a-eleve-1' Actual '/tuteur/suivi'` ; sans cette vérification : au retour sur l'Accueil `Expected 'foyer-a-eleve-2' Actual 'foyer-a-eleve-1'` | vert |
| S1-08 | même fichier (« H19-F S1-08 ») | `Expected 'foyer-a-eleve-2' Actual 'foyer-a-eleve-1'` | vert |

Garde mise à jour (la navigation, pas ce qu'elle vérifie) : `recette_fi_test.dart` §13-1, « un seul écran de
recharge » : il est construit par `recharge_selon_espace.dart` (commun aux deux routes) au lieu d'`app_router.dart`.

Contrôles : `dart run slang`, `build_runner` (aucun écart), `dart analyze --fatal-infos` (aucun),
`verifier_jetons` (aucune violation), `verifier_branchement` (les deux fichiers nouveaux inscrits avec leur
justification dans `tool/nouveaux_fichiers_autorises.txt`), `verifier_conversations`, `trier_libelles_sources
--verifier`, `test/tool/garde_fous_test.dart` (dont `bouton-grise`, après la mise à jour du socle dite au §0),
règles de la revue lancées par la CI. Groupes relancés verts : `test/features/{finance_recette,foyer,accueil_adulte,mon_espace_adulte,demo}`,
`test/core/capacites` (+1342) ; `test/features/{historique,accueil_famille,classe_tuteur,notifications}`,
`test/router` (+1144).

Captures (vrais écrans, vrai routeur, polices du dépôt), `docs/current/captures/E2E/h19f-famille/`, à 390, 1280
et 1440, en français et en arabe : `h19f_s102_recharge_eleve_*` (la recharge sous la barre de l'élève),
`h19f_s105_photo_soi_*` (la photo sur place), `h19f_s107_accueil_garde_a2_*` (l'Accueil garde l'enfant choisi
dans Suivi), `h19f_s108_suivi_depuis_classe_a1_*` (Historique depuis la Classe : l'enfant et sa classe).
Outil : `test/capture/h19f_famille_capture_test.dart`.

## 4. Fichiers

Nouveaux : `lib/features/foyer/recharge_selon_espace.dart`, `lib/features/accueil_famille/enfant_de_l_adresse.dart`
(aucune page nouvelle), tests et captures ci-dessus. Modifiés : `app_router.dart` (route de la recharge seulement),
`routes.dart`, `routes_accueil_adulte.dart`, `routes_n2_foyer_adulte.dart`, `recharge_foyer.dart`, `main.dart`,
`salle_page.dart`, `routes_tc_a.dart`, `parcours_offres_page.dart`, `choisir_classe_page.dart`,
`suivi_famille_page.dart`, `accueil_famille_page.dart`, `suivi_foyer_page.dart`, `observations_page.dart`, textes
(fr, en, ar). Rien sous `lib/core/navigation/`, `redirection.dart`, `lib/features/notifications/`, `supabase/`.
