# H24 : cinq défauts visibles relevés par les lots de la journée (18/12/2026)

Lot H24 du pilote. Branche `claude/h24-petits-defauts`, PR brouillon #1031 vers `main`. **Aucune migration** (aucun des
cinq défauts ne demande le serveur), donc aucun scénario SQL. Captures avec les vraies polices :
`docs/current/captures/E2E/h24-petits-defauts/`.

## 0. Ce qui est faux, bloqué ou non prouvé

- **Rien n'est prouvé en production.** Les quatre corrections ne se voient qu'après fusion ; « fait » attend l'essai
  du directeur (§1).
- **Défaut 1 : le constat de départ est faux, rien n'est changé.** La carte « Impayés » de la vue globale de la
  Finance n'apparaît **pas** en production : en production, la Finance n'a pas d'onglet « Vue globale », et l'adresse
  de la Finance ouvre « Politiques commerciales ». La carte et ses chiffres d'exemple n'existent que dans la
  démonstration, qui n'est pas construite en production. Preuve : le test existant « production (port neutre) : la
  racine de la Finance tombe sur Politiques commerciales, sans Vue globale ni chiffre »
  (`test/features/admin_finance/finance_domaine_test.dart`), et le réglage de construction de production
  (`ENVIRONNEMENT=production` dans `.github/workflows/flutter-deploy.yml`, qui retire la démonstration). La phrase de
  H22 (« La carte "Impayés" … est une démonstration ») était vraie, mais ne voulait pas dire qu'on la voit en
  production. **Ce qui reste vrai :** la direction n'a pas de vue d'ensemble chiffrée de la Finance. La construire
  demande que ses sept indicateurs soient lus au serveur (lot FI-BR-12) ; c'est un lot entier, pas un petit défaut,
  et cela ajouterait un onglet sans ordre du directeur. Au pilote de le placer dans le plan s'il le faut.
- **Les autres cartes d'exemple, cherchées (défaut 1, audit)** : le tableau de bord de la direction ne lit que des
  données réelles (son code le dit et ses tests le vérifient) ; « Chiffres de l'académie » lit le serveur en
  production ; dans la Finance, « Politiques commerciales », « Paiements » et « À valider » lisent le serveur ;
  « Réserve et délégation » est cachée en production comme la vue globale. L'« exemple » de la page des politiques est
  un calcul fait à partir de la politique affichée, pas une donnée inventée. **Aucune carte de démonstration n'est
  visible en production** sur ces pages.
- **Les textes nouveaux n'ont été relus ni par le directeur ni par un arabophone** (photo en arabe, rangs en arabe
  « المسجَّل الثاني »…). L'application n'a que trois langues (français, anglais, arabe) ; l'espagnol et le portugais
  n'existent que sur le site public, que ce lot ne touche pas.
- **Ce que j'ai vu sans le corriger (hors de ce lot)** : sur la page de paiement en arabe, la ligne « En attente du
  paiement » du récapitulatif reste en français dans la capture (`h24_rang_famille_ar_390.png`). Elle vient d'une
  constante du jeu de démonstration des tests (`statutAvantPaiement`) ; la production a sa clé traduite
  (`adulte.recharge.source.avantPaiement`), mais je n'ai pas vérifié l'écran en production.
- **Vérifications** : voir §4. La suite complète des tests Flutter est indiquée là, avec son résultat réel.

## 1. Pour le directeur

**Ce qui change pour les familles et les élèves**

1. **La présentation d'un enseignant** (« Nos enseignants », puis un enseignant) : quand l'enseignant a écrit une
   longue présentation, la famille en lit quatre lignes, puis « Lire la suite » ouvre le texte entier, et
   « Réduire » le referme. Avant : trois lignes et « Tout lire ».
2. **La photo d'un élève adulte** : quand un élève adulte pose sa propre photo, le texte sous la photo lui parle
   directement : « Une photo de votre visage. Ce n'est pas une pièce d'identité. Votre enseignant, les élèves de
   votre classe et la direction la voient. » Avant, il lisait « Une photo du visage de [son prénom] … Son
   enseignant … », comme s'il parlait d'un autre. En Interface guidée, c'est « ton visage », « ton enseignant ». Un
   parent qui pose la photo de son enfant lit toujours le texte avec le prénom de l'enfant.
3. **La remise de famille sur la page de paiement** : le détail d'un mois dit « Remise de famille, deuxième
   inscrit ». Avant, l'écran montrait « 2≡ inscrit » : le petit « e » en exposant ne s'affichait pas. Tous les rangs
   s'écrivent maintenant en lettres (premier, deuxième… dixième ; au-delà, « inscrit numéro 11 »). Il n'y avait pas
   d'autre lettre en exposant ailleurs : ni dans les écrans, ni dans les courriels, ni sur le site.
4. **La liste « Nos enseignants »** : « Une autre langue » ne s'affiche plus, ni sur la ligne d'un enseignant ni dans
   le menu « Langue ». Le candidat coche seulement « une autre langue » sans dire laquelle ; l'application ne la
   connaît donc pas, et ces mots n'apprenaient rien à une famille. La fiche de l'enseignant ne la montrait déjà pas.
   (Décision prise par l'agent selon votre règle des « vraies questions » : c'est l'intérêt évident de la famille.)

**Ce qui ne change pas** : la carte « Impayés » dont on vous a parlé n'est pas visible en production (voir §0). Pour
voir ce qu'une famille doit, la page Finance › Paiements montre, élève par élève, ce qui est « À régulariser ».

**Ce que vous pouvez essayer, après la mise en ligne**

- Ouvrez « Nos enseignants », puis un enseignant qui a écrit une longue présentation : quatre lignes, puis « Lire la
  suite ».
- Ouvrez la liste « Nos enseignants », puis le menu « Langue » : « Une autre langue » n'y est plus.
- Avec le compte d'un élève adulte, posez sa photo : le texte dit « votre visage ».
- Avec le compte d'un parent de deux enfants ou plus, ouvrez la page de paiement, puis « Voir le détail » : « Remise
  de famille, deuxième inscrit ».

**Rien à décider.**

## 2. Ce qui bouge par rapport à l'application actuelle

| Élément | Avant → après | Phrase du directeur qui le demande |
| :--- | :--- | :--- |
| Fiche d'un enseignant, présentation longue | 3 lignes puis « Tout lire » → 4 lignes puis « Lire la suite » (puis « Réduire ») ; même place, même carte | CLAUDE.md règle 7 (18/12) : « écrire une portion et proposer un lien pour lire le reste » ; brief H24 : « quatre lignes puis Lire la suite » |
| Texte sous la photo, élève adulte qui pose sa propre photo | « Une photo du visage de [prénom] … Son enseignant, les élèves de sa classe … » → « Une photo de votre visage … Votre enseignant, les élèves de votre classe … » (« ton » en Interface guidée) ; rien d'autre ne bouge | Relevé de H19-F, brief H24 |
| Détail d'un mois sur la page de paiement | « Remise de famille, 2ᵉ inscrit (8 %) » (affiché « 2≡ ») → « Remise de famille, deuxième inscrit (8 %) » ; quand le serveur ne donne pas de rang : « Remise de famille (8 %) » au lieu de « 0ᵉ inscrit » | Relevé de H22, brief H24 |
| Liste « Nos enseignants », colonne Langues et menu « Langue » | « Une autre langue » apparaissait → retirée | Relevé de H21, brief H24 ; décision du lot (règle 8) |
| Finance, carte « Impayés » | Rien (déjà invisible en production) | — |

## 3. Détail pour les agents

### Défaut 1 (carte « Impayés »)

- Production : `portFinanceDirectionProvider` vaut `FinanceDirectionIndisponible` (aucune lecture serveur, FI-BR-12) ;
  `vueGlobaleFinanceOuverteProvider` est faux, l'onglet « Vue globale » est absent et `/admin/finance` redirige vers
  `Routes.adminFinancePolitiques` (`lib/core/router/app_router.dart`, PORTS-DIRECTION du 11/11/2026). Les données
  d'exemple (`FinanceDirectionDemo`, `impayesDemo()`) ne vivent que dans `lib/features/demo/`, non construit quand
  `ENVIRONNEMENT=production` (`Env.demoCompilee` faux).
- Aucun code changé. Ouvrir une vraie vue globale = brancher les sept indicateurs au serveur (lot FI-BR-12).

### Défaut 2 (bio en portion)

- `lib/core/widgets/texte_tout_lire.dart` : nouveau constructeur `TexteToutLire.portion` (4 lignes,
  `TexteToutLire.lignesPortion`, lien « Lire la suite » = clé existante `commun.texteLong.lireLaSuite`, « Réduire »
  pour refermer). Les deux autres formes (`TexteToutLire`, `.resume`) ne changent pas. Le texte se replie avec
  `maxLines`, sans cadre de hauteur fixe : la page reste la seule à défiler.
- `lib/features/nos_enseignants/fiche_enseignant_vitrine_page.dart` : la bio passe par `TexteToutLire.portion`.
- Tests : `test/core/widgets/texte_tout_lire_test.dart` (portion longue, courte, arabe),
  `test/features/nos_enseignants/fiche_humaine_h21_test.dart` (« une bio longue : quatre lignes, puis Lire la
  suite », rouge sans la correction : `maxLines` 3 et « Tout lire »).

### Défaut 3 (légende de la photo)

- `lib/features/foyer/photo_eleve.dart` : la légende suit le même test que l'envoi (`_profil.eleveId` égal au
  `profileId` de la session) ; Interface guidée lue par `AppMetriques.of(context).estEnfant`. Clés nouvelles
  `ficheEleve.informations.photoLegendeSoi` et `photoLegendeSoiTu` (fr, en, ar).
- Tests : `test/features/foyer/legende_photo_soi_h24_test.dart` (parent inchangé, soi « votre visage », Interface
  guidée « ton visage », arabe « لوجهك ») ; `test/features/foyer/fiche_eleve_test.dart` (sa propre fiche) ;
  `test/parcours/parcours_soi_espace_test.dart` (l'adulte dans son parcours).

### Défaut 4 (lettres en exposant)

- Recherche faite dans `assets/`, `lib/`, `supabase/`, `site-public/`, `web/`, `tool/` (lettres modificatrices
  U+02B0 à U+02FF et U+1D2C à U+1D7F) : deux occurrences seulement, toutes deux dans `fr.i18n.json`
  (`remiseFamille`, `factureRemiseRang`). Aucune dans les courriels ni le SQL.
- `lib/core/finance/explication_recharge.dart` : `inscritDeRang(int?)` rend le rang en mots
  (`adulte.recharge.explication.inscrit.n1` à `n10`, puis `autre` « inscrit numéro {rang} ») ; sans rang, la ligne
  dit « Remise de famille » (clés `ligne.remiseFamilleSansRang`, `dette.factureRemiseFamille`) au lieu de « 0ᵉ ».
- Garde : `test/core/finance/explication_recharge_test.dart` échoue si une lettre en exposant revient dans
  `fr`, `en` ou `ar.i18n.json`. Attentes mises à jour dans `recharge_explication_test.dart` et
  `recharge_un_mois_test.dart`.
- Mot ajouté à `.claude/skills/mots-rewayah/SKILL.md` §2 (rang en lettres, jamais de lettre en exposant).

### Défaut 5 (langue « autre »)

- Décision (règle 8, intérêt évident de la famille) : le serveur ne connaît pas le nom de la langue cochée « une
  autre langue » (aucun texte libre n'est demandé ni rendu, H21) ; on ne la montre pas.
- `lib/features/nos_enseignants/libelles_nos_enseignants.dart` : `nomLangueVitrine('autre')` rend `null` ; la
  colonne Langues (`languesVitrine`) et le menu (`_langues` de `nos_enseignants_page.dart`) l'omettent donc tous deux.
- Tests : `test/features/nos_enseignants/nos_enseignants_test.dart` (« la langue autre n a pas de nom a montrer »,
  « la langue autre : ni sur la ligne, ni dans le menu », 1440 et 390). Rouges sans la correction (vérifié).

### Mots

`.claude/skills/mots-rewayah/SKILL.md` §2 : « fiche » (la présentation publique d'un enseignant), « Ma bio », « Ma
bio et ma fiche » (source H21, directeur 18/12/2026), et le rang en lettres (H24).

### Captures (vraies polices), `docs/current/captures/E2E/h24-petits-defauts/`

| Défaut | Fichiers (fr et ar, 390, 1280, 1440) |
| :--- | :--- |
| 2 | `h24_bio_portion_*` (replié), `h24_bio_ouverte_*` (ouvert) |
| 3 | `h24_photo_soi_*` (élève adulte, sa propre photo) |
| 4 | `h24_rang_famille_*` (détail ouvert, « deuxième inscrit », « المسجَّل الثاني ») |
| 5 | `h24_langue_autre_liste_*`, `h24_langue_autre_menu_*` (menu « Langue » ouvert) |

Commandes (jamais sans `CAPTURE_DIR`) : `CAPTURE_DIR=docs/current/captures/E2E/h24-petits-defauts flutter test
--no-pub <fichier> --plain-name h24`, pour `fiche_humaine_h21_test.dart`, `parcours_soi_espace_test.dart`,
`recharge_un_mois_test.dart` et `nos_enseignants_test.dart`.

## 4. Vérifications faites (local)

- `dart run slang` : passé.
- `dart run build_runner build --delete-conflicting-outputs` : passé, aucun fichier généré changé.
- `dart analyze --fatal-infos` (tout le projet) : aucune remarque.
- `dart run tool/verifier_jetons.dart` : aucune violation.
- `dart run tool/verifier_branchement.dart` : aucun fichier nouveau non atteint.
- `dart run tool/verifier_conversations.dart` : passé.
- `dart run tool/trier_libelles_sources.dart --verifier` : trié.
- `flutter test` sur les dossiers touchés et voisins (`test/core`, `test/features/nos_enseignants`, `foyer`,
  `attente_classe`, `admin_personnes`, `fiche_eleve`, `photos`, `finance_recette`, `accueil_adulte`,
  `ma_classe_adulte`, `admin_finance`, `test/parcours`, `test/i18n`, `test/tool`, `test/garde`) : 8 060 réussis,
  1 094 sautés (captures sans `CAPTURE_DIR`), aucun échec.
- **Non lancé en entier** : la suite complète (environ 18 600 tests, plus de deux heures sur cette machine) a été
  arrêtée par moi après 2 749 tests réussis et aucun échec ; le seul « échec » du journal est l'arrêt lui-même. Les
  dossiers non couverts (salle, séance, enseignant, direction hors Finance…) ne touchent à aucun fichier de ce lot
  sauf par `TexteToutLire`, dont les deux formes existantes ne changent pas. La CI de la PR rejoue tout.
- `test/capture` (352 fichiers) n'a été lancé que pour les quatre groupes « h24 » avec `CAPTURE_DIR` ; sans
  `CAPTURE_DIR`, ces fichiers sont sautés, et `dart analyze` vérifie qu'ils compilent.
