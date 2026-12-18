# H20 : la ville choisie et le pays déclaré disent la même chose (18/12/2026)

Directeur, 18/12/2026 vers 13 h 50 UTC : « [un candidat] que je pense Gambien mais le système lit son pays
"Costa-Rica" ». Constat du pilote : la personne a déclaré vivre au Libéria, puis a choisi la ville « Liberia », qui est
au Costa Rica. Son fuseau horaire et son pays d'enseignant ont suivi la ville : ses heures sont décalées de six heures.
Environ 34 personnes ont une ville hors du pays qu'elles ont déclaré.

Décision du pilote (brief H20), appliquée ici. Branche `claude/h20-ville-pays`, PR brouillon #1025.
Migration `supabase/migrations/20261219700000_h20_ville_pays.sql`, **non installée** (le pilote installe).

## 0. D'abord ce qui est faux, bloqué ou non prouvé

1. **Rien n'est prouvé en production.** Rien n'est fusionné et la migration n'est pas installée. Les captures viennent
   de tests avec des données inventées.
2. **Les personnes déjà en écart gardent leurs heures décalées tant qu'elles n'agissent pas.** C'est voulu (consigne :
   ne jamais corriger leur ville à leur place). La migration n'écrit rien chez elles. Elles voient une ligne sur leur
   accueil, et la direction voit la même phrase dans leur dossier, jusqu'à leur geste.
3. **Pour un candidat, l'adresse `/ville` reste fermée par le routeur.** Le routeur est une zone interdite à ce lot.
   La page de la ville s'ouvre donc par-dessus l'accueil du candidat, sans adresse propre. Conséquence non vérifiée
   dans un vrai navigateur : sur le web, le bouton « retour » du navigateur pendant que cette page est ouverte recule
   dans l'historique au lieu de fermer seulement la page. La flèche de la page, l'enregistrement et « Plus tard » la
   ferment bien (testé). Pour le pilote : ouvrir `/ville` aux candidats dans la porte de l'attente
   (`lib/core/router/redirection.dart`) supprimerait cet écart. C'est un changement d'une ligne, mais il est dans la
   zone interdite : je ne l'ai pas fait.
4. **Le questionnaire du candidat change d'ordre.** Le pays où l'on vit se pose maintenant juste avant la ville. Avant,
   il venait avec les questions du versement. Le directeur ne l'a pas demandé mot pour mot ; c'est la seule façon de
   mettre les villes du pays déclaré en tête (décision du pilote). Voir §3.
5. **Un déclencheur nouveau fait suivre la ville au fuseau de la candidature.** Quand une personne change elle-même sa
   ville, le fuseau de sa candidature prend celui de la nouvelle ville. La direction lit les heures déclarées d'une
   candidature avec ce fuseau. Sans cela, « Corriger ma ville » n'aurait pas corrigé les heures lues par la direction.
   Il n'écrit qu'au geste de la personne, jamais dans la migration. Le brief ne le nommait pas : décision prise selon
   la règle 8 (intérêt évident de la personne), à confirmer par le pilote.
6. **La suite complète `flutter test` n'a pas tourné jusqu'au bout sur la machine de l'agent** ; elle est verte dans la
   CI (six lots) aux têtes `6f984ce6f7` et `0fd6d094ea`. **Un test s'arrête parfois sur cette machine chargée** :
   « francais, 320 x2 : le parcours alternatif se lit », du fichier de lisibilité du questionnaire. **Il s'arrête de la
   même façon sur `main` sans ce lot** (prouvé le 18/12, §6) : l'arrêt n'est pas causé par H20 ; sa cause n'est pas
   trouvée. Il passe dans la CI.
7. **Le scénario SQL n'est pas ajouté à `ci.yml`.** Il est rejoué ici sur un Postgres nu (§5).
8. **La liste « Villes à vérifier » de la direction (Comptes) n'est pas touchée.** Elle compare le pays libre du profil
   de l'enseignant, que la ville réécrit déjà depuis le 23/11 : elle ne voit pas cet écart. H20 lit le pays déclaré
   (question de la candidature, ou pays de résidence du profil), que la ville ne réécrit jamais. Ajouter l'écart H20 à
   cette liste serait une suite possible, non faite.
9. **Les familles n'ont aucun pays déclaré** (lecture en production le 18/12) : rien ne change pour elles.
10. Lecture en production le 18/12, lecture seule : les personnes en écart sont toutes des candidats en attente (et un
    compte désactivé), toutes avec une ville. Les 5 enseignants actifs n'ont aucun écart.

## 1. En mots simples (pour le directeur)

- **Un candidat qui remplit le questionnaire** dit d'abord dans quel pays il vit, puis cherche sa ville. Les villes de
  son pays viennent en tête, et chaque ville montre son pays en toutes lettres (« Liberia, Guanacaste, Costa Rica »).
  S'il touche une ville d'un autre pays, rien n'est enregistré : une phrase lui demande « Liberia (Costa Rica) n'est
  pas dans le pays où vous avez indiqué vivre (Libéria). Est-ce bien votre ville ? ». Il répond « Oui, c'est ma
  ville » ou « Choisir une autre ville ».
- **Un candidat ou un enseignant déjà inscrit avec une ville hors de son pays** lit une ligne sur son accueil :
  « Votre ville, Liberia (Costa Rica), n'est pas dans le pays où vous avez indiqué vivre (Libéria). », avec deux
  gestes : « Corriger ma ville » (la page de la ville s'ouvre, puis on revient) et « Oui, c'est ma ville ». La ligne
  disparaît dès que la ville est dans son pays, ou après « Oui ». La réponse est gardée avec sa date et ne se redemande
  pas, sauf si la personne change encore de ville.
- **La direction** lit la même chose dans le dossier, sous la ligne du pays : « Ville : Liberia (Costa Rica) ; pays
  déclaré : Libéria. La personne doit corriger sa ville ou la confirmer. » Après la réponse : « Confirmée par la
  personne le 18 décembre 2026. » La direction n'a aucun bouton pour corriger à la place de la personne.
- **Quand la personne corrige sa ville**, son fuseau horaire et celui de sa candidature suivent : ses heures sont
  relues au bon endroit.
- **Les familles et les élèves** : rien ne change.

**Ce que vous pouvez essayer, une fois la mise à jour installée** : ouvrez le dossier de la personne que vous pensiez
gambienne ; sous la ligne du pays, la phrase doit dire sa ville et son pays déclaré. Puis, avec un compte de candidat
d'essai, déclarez un pays, cherchez une ville du même nom dans un autre pays, et vérifiez que la question se pose
avant tout enregistrement.

**Rien à décider de votre côté.** Une seule question est pour le pilote (§0, point 3).

## 2. La chaîne du geste, maillon par maillon (règle 2)

| Maillon | Ce qui se voit | Ce qui s'écrit | Où l'on se retrouve | Preuve |
| :--- | :--- | :--- | :--- | :--- |
| A. Questionnaire : le pays avant la ville | « Dans quel pays vivez-vous ? », puis la ville | rien (réponse locale du questionnaire) | l'écran de la ville | `controleur_parcours_test.dart`, `candidature_page_test.dart` |
| B. Taper un nom de ville | les villes du pays déclaré d'abord, puis les autres ; le pays en toutes lettres sur chaque carte | rien | la liste | `h20_ville_pays_test.dart` (ordre, pays en toutes lettres, fr et ar, 320 et 1440, texte ×2) |
| C. Toucher une ville du pays | la ville retenue tout de suite | la ville (fonction existante `enregistrer_ma_ville`) ; le fuseau du lieu, du profil et de la candidature suivent | l'étape suivante du questionnaire, ou le retour | `ville_etape_test.dart` (H20, ville du pays) ; scénario « une ville dans le pays efface l'écart » |
| D. Toucher une ville d'un autre pays | la liste se replie sur cette ville ; la phrase de la question dessous ; « Choisir une autre ville » et « Oui, c'est ma ville » au bord de fin ; pas de boîte au milieu de l'écran | **rien** | la même page | `h20_ville_pays_test.dart`, `ville_etape_test.dart` (rien ne part avant la réponse) |
| E. « Choisir une autre ville » | la liste revient, le curseur dans le champ | rien | la même page | `h20_ville_pays_test.dart`, `ville_etape_test.dart` |
| F. « Oui, c'est ma ville » | l'attente sur le bouton qui enregistre, puis l'étape suivante (questionnaire) ou la page précédente | la ville, puis sur le lieu : la date de la réponse, la ville et le pays déclaré qu'elle nomme ; une ligne au journal des accès sensibles | l'étape suivante, ou d'où l'on venait | scénario « Oui écrit la réponse » ; `ville_page_test.dart` (la ville part avec la réponse, jamais seule) |
| G. Accueil du candidat (onglet Dossier) | la ligne et ses deux gestes, sous le guide de l'enseignant ; rien quand il n'y a rien à corriger ; rien pour une candidature retirée ou fermée | rien en regardant | l'accueil | `h20_ville_pays_test.dart` (ligne) ; captures |
| H. Accueil de l'enseignant (Aujourd'hui) | la même ligne, sous l'invitation de l'équipe | rien en regardant | l'accueil | captures `h20_journee_*` |
| I. « Corriger ma ville » | la page de la ville (par-dessus l'accueil pour un candidat, `/ville` pour un enseignant) ; au retour, la ligne est relue | ce que fait C ou F | l'accueil, la ligne relue | `ville_page_test.dart` (par-dessus : la page se retire après l'enregistrement et par la flèche) ; `h20_ville_pays_test.dart` (la ligne se relit au retour) |
| J. « Oui, c'est ma ville » sur la ligne | l'attente sur le bouton, puis la ligne disparaît ; un échec dit « Votre ville n'est pas confirmée. Réessayez dans un instant. » sous la phrase | comme F | l'accueil | `h20_ville_pays_test.dart` (attente, disparition, échec) |
| K. Dossier, côté direction | sous la ligne du pays : la phrase à corriger, ou la réponse avec sa date (encre discrète) ; la phrase du fuseau quand il n'y a pas de ville ; rien sans écart ; aucun bouton | rien | le dossier | `ecart_ville_dossier_test.dart` ; scénario « la direction lit » et « hors portée, rien » |
| L. Changer encore de ville | la question revient si la nouvelle ville est hors du pays | la réponse précédente est effacée par le serveur (elle ne valait que pour l'ancienne ville) | — | scénario « une nouvelle ville se confirme de nouveau » |
| M. Changer de pays déclaré | la ligne revient | rien (la réponse ne vaut que pour le pays qu'elle nomme) | — | scénario « un autre pays déclaré redemande la réponse » |

Ce que voient les autres rôles : la direction lit la phrase (K) ; une famille ne voit rien ; aucune notification
n'est envoyée (une notification informe, elle n'agit pas ; ici rien n'est à annoncer).

## 3. Ce qui bouge par rapport à l'application actuelle

| Ce qui bouge | Avant | Après | Phrase qui l'autorise |
| :--- | :--- | :--- | :--- |
| Ordre du questionnaire du candidat | le pays où l'on vit venait avec les questions du versement | il vient juste avant la ville | brief H20 du pilote, d'après le directeur (18/12) : « que je pense Gambien mais le système lit son pays "Costa-Rica" » ; « les villes du pays déclaré viennent en tête » demande de connaître le pays avant |
| Liste des villes (questionnaire et `/ville`) | ordre du serveur seul | les villes du pays déclaré d'abord | même phrase |
| Toucher une ville d'un autre pays | enregistrée tout de suite | une question dans la liste, rien n'est enregistré avant « Oui » | même phrase |
| Accueil du candidat et de l'enseignant | rien | une ligne et deux gestes, seulement en cas d'écart | même phrase |
| Dossier, côté direction | la ligne du pays seule | une phrase dessous, seulement en cas d'écart | même phrase |

Rien d'autre ne bouge : ni couleur, ni navigation, ni la place des blocs existants. Aucune lèvre, aucune bordure d'un
seul côté, aucune boîte au milieu de l'écran.

## 4. Serveur : la migration

`supabase/migrations/20261219700000_h20_ville_pays.sql`

- **md5** : `cb5a648a181a13700dbd1f014a3dc27c`
- **Mots d'effacement** : DROP 0, DELETE 0, TRUNCATE 0 (ces trois mots n'apparaissent que dans la ligne de commentaire
  de l'en-tête qui les compte). Sans BEGIN ni COMMIT de premier niveau. Rejouable (appliquée deux fois sans erreur).
- **Aucune donnée de personne écrite par la migration.** Le seul INSERT remplit la table de référence des fuseaux
  (518 lignes). Les deux UPDATE du fichier sont dans le corps de fonctions qui ne s'exécutent qu'au geste de la personne
  (`confirmer_ma_ville` écrit la réponse sur son lieu ; le déclencheur recopie le fuseau de sa nouvelle ville dans sa
  candidature).
- **Contrôle d'entrée** : `enregistrer_ma_ville(bigint)` inchangée (md5 `502b5ec45363bd679a4e10a33c781ddd`, lu en
  production le 18/12) ; tables, colonnes et fonctions de garde présentes.
- **Ajouté** :
  - `public.lieux` : `pays_confirme_le`, `pays_confirme_ville_id`, `pays_confirme_declare`, et une contrainte « tout ou
    rien ».
  - `private.fuseaux_pays` : RLS active, fermée à tous les clients ; la même table que l'application
    (`lib/core/i18n/fuseaux_iana_pays.dart`), parité vérifiée par `test/core/lieu/ville_pays_test.dart`.
  - `private.ecart_ville_pays(profil)` : l'écart, calculé une fois. Pays de la ville par `villes_ref` ; sans ville, pays
    du fuseau de la candidature. Fuseau partagé ou générique (UTC) : pas d'écart. Pays déclaré : celui du profil
    d'enseignant, sinon celui de la dernière candidature.
  - `public.mon_ecart_ville_pays()`, `public.confirmer_ma_ville(bigint, text)`,
    `public.ecart_ville_pays_direction(uuid)` : `SECURITY DEFINER`, `search_path = ''`, gardes positives, fermées à
    `anon` et à `PUBLIC`, ouvertes à `authenticated` seulement. La porte de la direction est celle de
    `lire_candidature` (administration ou mission, genre, permission de lire).
  - `confirmer_ma_ville` reprend mot pour mot la garde du compte de `enregistrer_ma_ville` : un compte valide, ou le
    candidat enseignant (compte en attente de vérification, non supprimé), pour son propre lieu seulement. Un compte
    désactivé ne confirme rien (prouvé par le scénario). Elle est la seule des trois à écrire : elle entre dans la
    liste blanche des fonctions volatiles ouvertes à `authenticated` (`scenarios_af_liste_blanche_volatiles.sql`), avec
    sa justification, comme les lots précédents.
  - Déclencheurs `lieux_candidature_fuseau` (le fuseau de la candidature suit la ville) et `lieux_pays_confirme_suit`
    (une nouvelle ville efface la réponse donnée pour l'ancienne).
- **Contrôle de sortie** : `prosecdef`, `search_path`, droits de `anon` et de `authenticated`, RLS de la table privée,
  518 fuseaux, colonnes et déclencheurs présents, `enregistrer_ma_ville` toujours identique.

## 5. Vérifications

| Vérification | Résultat |
| :--- | :--- |
| Rejeu sur un Postgres 16 nu : `stub_auth.sql`, puis les 766 migrations du dépôt, puis, dans l'ordre de `ci.yml`, ses 273 scénarios, puis `scenarios_h20_ville_pays.sql` | toutes les migrations sans erreur ; les 273 scénarios de la CI verts (liste blanche des fonctions volatiles comprise) ; scénario H20 : 20 « H20 OK », sortie 0 (les rôles du stub existaient déjà sur la grappe locale : 4 erreurs « role already exists » attendues sur `stub_auth`) |
| CI « Migrations applicables (Postgres 17) » | rouge à la tête `2b8917a2c3` : `confirmer_ma_ville` manquait à la liste blanche des fonctions volatiles ; corrigé par `6f984ce6f7` (liste blanche et garde du compte), rejoué en local ci-dessus |
| Migration appliquée une seconde fois | sans erreur |
| `dart run slang`, `dart run build_runner build --delete-conflicting-outputs` | faits |
| `dart analyze --fatal-infos` | aucune remarque |
| `dart run tool/verifier_jetons.dart` | aucune violation |
| `dart run tool/verifier_branchement.dart` | vert, après la justification des deux fichiers nouveaux dans `tool/nouveaux_fichiers_autorises.txt` |
| `dart run tool/verifier_conversations.dart` | vert |
| `dart run tool/trier_libelles_sources.dart --verifier` | trié |
| `dart run tool/verifier_revue.dart` avec les règles de la CI | aucune violation ; toutes règles confondues, les violations déjà présentes sur `main` restent, aucune dans les fichiers de ce lot |
| Tests ciblés | `test/core/lieu/` (58), `test/features/ville/` (12), `test/features/candidature/ville_etape_test.dart` et `ville_etape_serveur_test.dart` (10), `test/features/admin_candidature/ecart_ville_dossier_test.dart` (5) : verts |
| Suite complète `flutter test` | voir §6 |
| Mots interdits (`mots-rewayah`) dans le diff | aucun |

## 6. Suite complète

- **Sur la machine de l'agent, la suite complète n'a pas tourné jusqu'au bout** (plus de 2 000 fichiers de tests,
  machine partagée avec d'autres agents) : lancée puis arrêtée par l'agent vers 2 250 tests, sans échec relevé
  jusque-là.
- **Dans la CI, la suite complète a tourné en six lots** sur la tête `6f984ce6f7`, puis sur `0fd6d094ea` (après la
  fusion de H19-F) : les six lots sont verts les deux fois, comme « Migrations applicables (Postgres 17) », « Flutter
  (build web) » et « Captures R3 ». Les têtes suivantes (fusion de H21, compte rendu) sont à relire dans la PR.
- **Suites ciblées, ensemble** (`test/features/candidature`, `test/features/admin_candidature`, `test/core/lieu`,
  `test/features/ville`, `test/features/journee`, `test/features/journee_test.dart`, `test/tool/garde_fous_test.dart`) :
  1 358 réussis, 235 sautés (captures sans `CAPTURE_DIR`), aucun échec ; avant et après la fusion de H19-F.
- **Un arrêt qui existait déjà sur `main`.** Le processus de test s'arrête parfois pendant le même test,
  « francais, 320 x2 : le parcours alternatif se lit » (`test/features/candidature/candidature_lisibilite_test.dart`),
  et les tests suivants du fichier sont marqués « did not complete », sans aucune vérification en échec. Sur cette
  machine partagée (charge de 8 à 10 sur 4 cœurs) : 3 passages de plusieurs dossiers ensemble sur 5 ; ce fichier seul,
  1 fois sur 7 ; ce fichier lancé trois fois en même temps, 2 fois sur 3. **Le même essai sur `main` à `5a00231fda`
  (sans H20)** : ce fichier lancé trois fois en même temps s'arrête 2 fois sur 3, au même test (la troisième fois, le
  compilateur s'est arrêté). L'arrêt n'est donc pas causé par ce lot ; sa cause n'est pas trouvée (charge de la
  machine, vraisemblablement). Ce test seul passe en 6 s, les deux passages complets des suites ciblées passent
  (1 358 réussis), la CI le passe à chaque tête.

## 7. Captures, PR, fichiers

Captures (vraies polices, données inventées) : `docs/current/captures/E2E/h20-ville-pays/`

- page de la ville, la question dans la liste : `h20_ville_390x844@3_fr.png`, `..._ar.png`, `h20_ville_1280x800@1_fr.png`,
  `h20_ville_1440x900@1_fr.png`, `..._ar.png` ;
- accueil du candidat : `h20_accueil_candidat_{390,1440}_{fr,ar}.png` ;
- Aujourd'hui de l'enseignant : `h20_journee_{390,1440}_{fr,ar}.png` ;
- dossier côté direction : `h20_dossier_direction_{390,1440}_{fr,ar}.png`.

Fichiers nouveaux : `lib/core/lieu/ville_pays.dart` (l'écart et son port), `lib/core/lieu/ligne_ecart_ville.dart` (la
ligne de l'accueil), la migration, le scénario, les tests et la capture. Fichiers corrigés sur place : `choix_ville.dart`,
`ville_etape.dart`, `question_etape.dart`, `controleur_parcours.dart`, `ville_page.dart`, `journee_page.dart`,
`onglet_dossier.dart`, `dossier_trois_etages.dart`, les trois fichiers de textes et `tool/libelles_sources.json`.
Aucun écran nouveau, aucune page en double.

Réutilisé, rien de recréé : `ChoixVille` (H5, H12-TER), `VillePage` (H12-BIS), `enregistrer_ma_ville` (appelée telle
quelle), `nomDuPays`, `paysDesFuseaux`, `ActionPrincipale` avec son attente, `LienFleche`, `RangeeActions`.
