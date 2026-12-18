# H12-BIS : le Compte tenu sur ordinateur, une seule façon de changer de ville (18/12/2026)

Directeur, 18/12/2026 : « S'il y a des fonctionnalités doubles dans ces pages, tu les supprimes. […] Il faut permettre
aux gens de modifier leurs infos en toute sécurité. » Règle du 21/11/2026 : « sur ordinateur, jamais une carte ou une
colonne de téléphone étirée sur toute la largeur ». Arbitrage du 17/12 : « le retour ne change jamais de contexte »
(FAM-6). Suite de `H12-PROFILS-REGLAGES.md` §6.1 et §6.4.

Branche `claude/h12bis-compte`, PR brouillon #1013. Statut : **à livrer, rien
n'est prouvé en production. Aucune migration.**

## 0. D'abord ce qui est faux, bloqué ou non prouvé

1. **Rien n'est prouvé en production.** Rien n'est fusionné ni installé. Les captures viennent de tests avec des données
   fictives, pas de la production.
2. **Un doublon reste, hors de ma zone : le « Pays » de l'enseignant.** La ligne « Pays » de l'Identité professionnelle
   écrit un nom (« France », `maj_profil_enseignant(p_country)`), alors que la ville écrit le code du pays (« FR »,
   `enregistrer_ma_ville`). Lu en production le 18/12 (lecture seule) : les 5 enseignants actifs ont une ville, et leur
   pays est le code de la ville (« GN », « FR »). La ligne « Pays » leur affiche donc un code, et la changer à la main
   contredit la ville jusqu'au prochain choix de ville. La zone de ce lot ne couvrait, dans `profil_enseignant`, que la
   ligne Fuseau et la feuille : **non corrigé**. Proposition au pilote : la ligne « Pays » devient une lecture déduite
   de la ville (comme sur les Informations), et son éditeur disparaît.
3. **Le scénario SQL `supabase/tests/scenarios_h12bis_ville.sql` n'est pas dans `ci.yml`** (fichier protégé) : au
   pilote de l'y ajouter. Il passe en local, deux fois de suite (§6).
4. **La suite complète `flutter test` n'a pas été menée à son terme dans cette session** (voir §7 : les suites
   touchées et voisines sont vertes ; la suite entière tourne à environ 90 tests par minute sur 4 processeurs et
   dépassait le temps disponible).
5. **Vu sur les captures, hors zone :** dans la page de la ville, les cartes des villes proposées n'ont pas la même
   largeur (Conakry large, Lyon étroite, à 1280 et 1440). C'est le composant commun du choix de ville
   (`lib/core/lieu/choix_ville.dart`), non touché.
6. **Reste en base et dans le code, sans appelant dans l'application :** le paramètre « fuseau » de la déclaration de
   l'enseignant (`ServiceDeclarationEnseignant.declarer(fuseau:)`, `maj_profil_enseignant(p_timezone)`), qui ne
   servait qu'à la feuille supprimée. `lib/core/profil/` est hors zone : non retiré, inoffensif.
7. **Ce qui disparaît avec la feuille :** la possibilité d'écrire à la main un nom de fuseau international
   (« Asia/Riyadh ») sans choisir de ville. La page de la ville cherche parmi 34 215 villes ; une personne d'un petit
   village choisit la ville voisine, qui a le même fuseau.

## 1. En mots simples (pour le directeur)

**Ce qui a changé.**

- Sur ordinateur, la page « Mon compte » de la direction, du comptable, du contrôleur, de l'associé et de l'élève ne
  s'étale plus sur tout l'écran : elle a la largeur des pages qu'elle ouvre (Informations personnelles, Connexion et
  sécurité), calée à gauche (à droite en arabe). Au téléphone, rien ne change. Les familles et les enseignants gardent
  leurs deux colonnes, déjà validées.
- Changer de ville se fait d'une seule façon. Les familles et les enseignants voient maintenant leur ville dans
  « Informations personnelles », avec, juste dessous, « Changer de ville ». La même page de la ville s'ouvre aussi en
  touchant la ligne « Fuseau » de l'identité professionnelle de l'enseignant, et depuis ses disponibilités quand son
  fuseau manque (« Choisir ma ville »).
- Après avoir enregistré une ville, on revient là d'où l'on venait, avec la nouvelle ville et le nouveau fuseau
  affichés. Avant, on était toujours renvoyé à l'accueil.
- La ville donne en une fois le fuseau des séances, le pays et le lieu des heures de prière. La petite fenêtre qui ne
  changeait que le fuseau de l'enseignant (ni sa ville, ni ses heures de prière) est supprimée : c'était un doublon qui
  laissait la ville et le fuseau se contredire.
- La première fois, quand la ville est obligatoire, rien ne change : on la choisit, puis on arrive à son accueil.

**Ce que vous pouvez essayer (après la mise en ligne).**

1. Sur ordinateur, en direction : « Mon compte ». La page a la largeur de « Informations personnelles ».
2. En enseignant : « Mon compte », « Informations personnelles », « Changer de ville », choisir une ville, « Enregistrer
   ma ville ». Vous revenez sur « Informations personnelles », qui montre la nouvelle ville et son fuseau.
3. En enseignant : « Identité professionnelle », toucher « Fuseau ». La page de la ville s'ouvre ; la flèche de retour
   ramène à l'identité professionnelle sans rien changer.
4. En famille : « Mon compte », « Informations personnelles », « Changer de ville », même chose.

**Ce que vous devez décider.** La ligne « Pays » de l'identité professionnelle de l'enseignant (§0.2) : la garder
modifiable à la main, ou la laisser déduite de la ville comme partout ailleurs (proposition du pilote à venir).

## 2. Carte des conséquences, écrite avant le code (règle 2)

| Geste | Forme | Écriture | État de l'objet | Listes, compteurs, autres rôles | Ce qui en découle | Où l'on se retrouve |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| A. Ouvrir « Mon compte » sur ordinateur (direction, comptable, contrôleur, associé, élève) | colonne de 760 calée au début (`AppPage.largeurReglages`, la même que les sous-pages), à droite en arabe ; téléphone inchangé | aucune (regarder n'écrit jamais) | aucun | aucun | aucun | sur la page |
| B. Toucher « Changer de ville » (Informations du tuteur et de l'enseignant ; ni la direction, ni hors ligne) | lien avec flèche (`LienFleche`), jamais un bouton plein | aucune | aucun | aucun | la page de la ville s'ouvre par-dessus (empilée) | `/ville`, flèche de retour visible |
| C. Enregistrer une ville (page de la ville, hors étape obligatoire) | bouton plein « Enregistrer ma ville », qui montre son attente (`ActionPrincipale.enCours`) ; sur ordinateur, tenu à la colonne de 640 | `enregistrer_ma_ville` : une ligne de `lieux` (remplacée, jamais dupliquée) ; tuteur : `households.timezone` ; enseignant : `teacher_profiles.timezone_iana` et `country` (code) ; déclencheur : lieu de prière `auto` de l'enseignant ; la vérification de la direction tombe | la ville et le fuseau de la personne | la direction lit la nouvelle ville d'un enseignant (non vérifiée) ; le foyer lit le nouveau fuseau | `mon_horloge` et `mon_fuseau` rendent le nouveau fuseau : emploi du temps, séances, heures de prière ; l'enseignant qui a des disponibilités lit la phrase « relire mes disponibilités » (inchangé) | d'où l'on venait (Informations, Identité pro, disponibilités), qui relit la ville, le fuseau et le pays ; rien à dépiler (lien direct) : l'accueil du rôle |
| D. Revenir sans enregistrer (flèche de retour) | disque de retour | aucune | aucun | aucun | aucun | d'où l'on venait |
| E. Toucher la ligne « Fuseau » de l'Identité pro (enseignant, en ligne) | la ligne elle-même (inchangée) ; hors ligne, une lecture | aucune avant l'enregistrement | aucun | aucun | comme B | `/ville`, puis retour à l'Identité pro |
| F. « Choisir ma ville » dans les disponibilités (fuseau manquant) | lien inchangé, mot changé (« Régler mon fuseau horaire » devient « Choisir ma ville ») | aucune avant l'enregistrement | aucun | aucun | comme B ; la ville pose le fuseau, les disponibilités deviennent possibles | `/ville`, puis retour aux disponibilités |
| G. Étape obligatoire (première fois, ou ville à fournir) | inchangée : pas de retour, « Plus tard » si un report reste, phrase « obligatoire » sinon | comme C | comme C | comme C | comme C | l'accueil du rôle (inchangé) |

Le candidat n'atteint ni le Compte ni la page de la ville (portail d'attente, inchangé, vérifié par le routeur dans
les tests).

## 3. Ce qui bouge par rapport à l'application actuelle

| Ce qui bouge | Avant | Après | Phrase du directeur qui l'autorise |
| :--- | :--- | :--- | :--- |
| Largeur du Compte commun sur ordinateur | toute la largeur du contenu (environ 930 à 1280, 1090 à 1440) | 760, calée au début, comme ses sous-pages | 21/11/2026 : « sur ordinateur, jamais une carte ou une colonne de téléphone étirée sur toute la largeur » |
| Ligne « Ville » dans les Informations du tuteur et de l'enseignant | absente | la ville choisie, ou « Ville non choisie » ; un squelette pendant la lecture | 18/12/2026 : « Il faut permettre aux gens de modifier leurs infos en toute sécurité » |
| Lien « Changer de ville » sous les Informations | absent (le tuteur n'avait aucune entrée volontaire) | présent en ligne, pour qui a une ville à donner | 18/12/2026 : « Il faut permettre aux gens de modifier leurs infos en toute sécurité » |
| Ligne « Fuseau » de l'Identité pro | ouvrait une feuille qui n'écrivait que le fuseau | ouvre la page de la ville | 18/12/2026 : « S'il y a des fonctionnalités doubles dans ces pages, tu les supprimes » |
| Feuille du fuseau (Identité pro et disponibilités) | présente | supprimée, avec son fichier et ses textes | 18/12/2026 : « S'il y a des fonctionnalités doubles dans ces pages, tu les supprimes » |
| Mot du lien des disponibilités sans fuseau | « Régler mon fuseau horaire » | « Choisir ma ville » (la phrase dit que la ville donne le fuseau) | même phrase (le lien mène maintenant à la ville) |
| Où l'on se retrouve après la page de la ville (hors étape obligatoire) | toujours l'accueil du rôle | d'où l'on venait | 17/12/2026 (arbitrage FAM-6) : « le retour ne change jamais de contexte » |
| Largeur du bouton de la page de la ville sur ordinateur | toute la largeur (environ 1136 à 1440) | la colonne du texte et des villes (640) | 21/11/2026 : « sur ordinateur, jamais une carte ou une colonne de téléphone étirée sur toute la largeur » |

Rien d'autre ne bouge : ni couleur, ni ordre des rubriques, ni navigation, ni les deux colonnes du tuteur et de
l'enseignant (maquette L8). Aucun motif interdit (lèvre, bordure d'un seul côté) n'est ajouté.

## 4. Doublons du Compte, dans la zone

| Information | Endroits où elle se modifiait | Après |
| :--- | :--- | :--- |
| Fuseau de l'enseignant | feuille du fuseau (Identité pro, disponibilités) et page de la ville | la page de la ville seule |
| Ville du tuteur | page de la ville, atteinte seulement par l'étape obligatoire et l'avertissement de fuseau de l'accueil | la page de la ville, atteinte aussi par « Changer de ville » |
| Pays de l'enseignant | ligne « Pays » de l'Identité pro et page de la ville | **inchangé, hors zone (§0.2)** |

Le téléphone n'existe pas en base : rien n'est fait (consigne du pilote).

## 5. Fichiers et textes supprimés

- `lib/features/profil_enseignant/feuille_fuseau.dart`
- `test/features/profil_enseignant/feuille_fuseau_test.dart`
- 8 clés de texte, en français, anglais et arabe, et leurs sources dans `tool/libelles_sources.json` :
  `enseignant.profil.modifierFuseau`, `fuseauConsigne`, `fuseauDuPays`, `fuseauExpert`, `fuseauExpertAide`,
  `fuseauRequis`, `fuseauInconnu`, `fuseauErreur`.

Ajoutées ou changées : `compte.tuteur.pageInformations.changerVille` (« Changer de ville »),
`enseignant.creneaux.reglerFuseau` (« Choisir ma ville »), `enseignant.creneaux.fuseauManquant` (« … choisissez
d'abord votre ville, elle donne votre fuseau. »). La ligne « Ville » réemploie `lieu.colonneVille` et
`lieu.villeAbsente`.

`ColonneSousPage` (la colonne de 760 des sous-pages) passe de `lib/features/compte/carte_rubriques.dart` à
`lib/core/widgets/page_compte.dart`, réexportée par `carte_rubriques.dart` : un seul composant pour le Compte et ses
sous-pages, aucune valeur inventée.

## 6. Serveur : aucune migration

Lu en production le 18/12 (projet `gggmtelinlpseweouyav`, `SELECT` seulement) :

| Fonction | `md5(prosrc)` | `md5(pg_get_functiondef)` |
| :--- | :--- | :--- |
| `public.enregistrer_ma_ville(bigint)` | `502b5ec45363bd679a4e10a33c781ddd` | `0c23e1c5637f6c335fc56d6c0d75b137` |
| `public.mon_lieu()` | `e2695f230da46dae41c1c4502c50666a` | |
| `public.mon_lieu_a_fournir()` | `0fbe2a2ed77fbe295efeef6d4f8e9d6b` | |
| `public.reporter_ma_ville()` | `bc75394897eb12a841c81b3890715d16` | |
| `public.mon_horloge()` | `3caac023d17a4179e3ffd1f74742b4f8` | |
| `public.mon_fuseau()` | `1761a10090ae3b203788f935a9590b71` | |

`proacl` de `enregistrer_ma_ville` : `{postgres=X/postgres,authenticated=X/postgres,service_role=X/postgres}`.
Les six `md5(prosrc)` sont identiques sur la base rejouée en local (même code que la production).

`enregistrer_ma_ville` écrit `lieux`, puis `households.timezone` (tuteur) ou `teacher_profiles.timezone_iana` et
`country` (enseignant) ; `mon_horloge` et `mon_fuseau` lisent d'abord `households.timezone`, puis
`teacher_profiles.timezone_iana` ; le déclencheur `lieux_priere_auto` relaie la ville de l'enseignant à son lieu de
prière. Données de production (18/12) : 5 enseignants actifs, tous avec une ville, fuseau égal à celui de la ville ;
36 foyers, 26 sans ville, aucun fuseau en désaccord.

Rejeu local (Postgres 16) : `createdb -T base_nue h12bis` (base du 17/12, jusqu'à `20261215200000`), puis les 27
migrations de `main` de `20261217100000` à `20261218900200`, toutes passées ; puis `scenarios_h12bis_ville.sql`, deux
fois : « H12BIS OK » × 2 à chaque passage. Après la fusion de `main` dans la branche (H17, #1012), la migration `20261219200000_h17_remplacant_prevenu.sql` a été rejouée sur la même base et le scénario repassé : « H12BIS OK » × 2. Le scénario prouve, pour l'enseignant et pour le tuteur, au premier choix
puis à un changement de ville, que `mon_horloge` et `mon_fuseau` rendent le fuseau de la ville, qu'une seule ligne de
ville existe, et, pour l'enseignant, que le lieu de prière suit. Constat écrit (pas un contrôle) : le pays du profil
devient le code « FR » (§0.2). Mots d'effacement : DROP 0, DELETE 0, TRUNCATE 0.

## 7. Vérifications

| Commande | Résultat |
| :--- | :--- |
| `dart run slang` | passé |
| `dart run build_runner build --delete-conflicting-outputs` | passé, aucun fichier changé |
| `dart analyze --fatal-infos` | « No issues found! » |
| `dart run tool/verifier_jetons.dart` | aucune violation |
| `dart run tool/verifier_branchement.dart` | aucun nouveau fichier non atteint |
| `dart run tool/verifier_conversations.dart` | passé |
| `dart run tool/trier_libelles_sources.dart --verifier` | trié |
| `dart run tool/verifier_revue.dart --detail --regle=…` (règles de la CI), puis `plein-multiple`, `wrap-filtres`, `bouton-grise` | aucune violation ; aucun fichier de ce lot dans le relevé complet |
| `flutter test` sur les suites touchées et voisines (Compte, `page_compte`, ligne de version, disponibilités, maquettes L5 à L8, profil de l'enseignant, ville, galerie, routeur) | 1082 passés, 0 échec |
| `flutter test test/features/compte/h12bis_compte_ville_test.dart` (nouveau) | 26 passés |
| `flutter test` complet | voir §0.4 |

Le nouveau fichier de tests prouve, sur le vrai routeur : la colonne de 760 calée au début pour l'élève, la direction,
le comptable, le contrôleur et l'associé à 1280 et 1440 (la zone disponible dépasse 860 : la borne agit), la même
colonne que leurs Informations, à droite en arabe, toute la largeur au téléphone ; les deux colonnes du tuteur et de
l'enseignant ; « Changer de ville » puis l'enregistrement qui revient aux Informations avec la nouvelle ville, pour le
tuteur et pour l'enseignant, et le retour sans rien écrire ; ni ville ni lien pour la direction ; la ville lue, sans
lien, hors ligne ; « Ville non choisie » ; l'étape obligatoire inchangée pour les deux rôles ; le candidat renvoyé au
portail d'attente. Les tests de la ligne Fuseau (Identité pro) et du lien des disponibilités prouvent l'ouverture de
`/ville`, le retour, et qu'aucune écriture de fuseau ne part plus.

Captures R3, polices réelles, `docs/current/captures/E2E/h12bis-compte/` (`test/capture/h12bis_compte_capture_test.dart`,
40 images, regardées) : Compte de la direction, du tuteur et de l'enseignant ; Informations du tuteur et de
l'enseignant avec « Changer de ville » ; page de la ville ouverte depuis les Informations ; retour aux Informations
avec Lyon, son fuseau (Paris) et son pays (France). 1280x800 et 1440x900 en français et en arabe, 390x844 en français.
