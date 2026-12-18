# H21 : la fiche de l'enseignant parle à la première personne, et l'enseignant modifie sa bio (18/12/2026)

Décision du directeur du 18/12/2026 : maquette B (« un mini CV »), « version 2 », et « tu permets à l'enseignant
accepté de le modifier dans son profil, la bio ». Branche `claude/h21-fiche-enseignant`, PR brouillon #1028.
Migration `20261220010000_h21_fiche_humaine.sql` (0 DROP, 0 DELETE, 0 TRUNCATE), **non installée**.

## 0. D'abord ce qui est faux, bloqué ou non prouvé

1. **Rien n'est prouvé en production.** Rien n'est fusionné, et la migration n'est pas installée. Sans elle :
   - la nouvelle fiche s'affiche, mais sans langue maternelle, sans âges des élèves et sans « débutants » ;
   - une bio déjà écrite reste montrée comme bio : l'écran lit un ancien serveur sans la remplacer ;
   - le refus du téléphone, du courriel et du lien n'existe pas ;
   - l'enseignant ne lit pas sa propre fiche : pas de texte de l'académie prérempli, pas de « Voir ma fiche » ;
     sa bio déjà écrite reste modifiable.

   **Il faut installer la migration avant de livrer l'écran, ou avec lui.**
2. **Les captures viennent de tests, avec des personnes inventées.** Aucune n'est une vraie personne.
3. **« Lire la suite » sur une bio longue : non fait comme demandé.** Le brief demandait 4 lignes puis « Lire la
   suite ». Le seul composant partagé (`TexteToutLire`) montre 3 lignes puis « Tout lire ». Le changer touche
   `lib/core/widgets/`, hors de ma zone. La bio longue se replie donc à 3 lignes, avec « Tout lire ».
4. **Le refus serveur est resserré (reprise du pilote du 18/12).** Une période d'années (« 1998-2005 », « de 2015 à
   2020 », « 2015/2020 ») n'est plus prise pour un numéro de téléphone. Deux mots collés par un point (« p.ex. »,
   « fin.et ») ne sont plus pris pour un site : seul un nom suivi d'une extension connue l'est. Un vrai numéro, un
   courriel et un vrai lien restent refusés. Aucune vraie bio en production n'est touchée : une seule bio existe
   aujourd'hui, 65 caractères, sans chiffre, adresse ni lien (lu en lecture seule).
5. **La suite complète `flutter test` n'a pas été lancée.** Passées : `test/features/nos_enseignants/`,
   `test/features/attente_classe/`, `test/features/drapeaux_enseignants/`, `test/features/profil_enseignant/`,
   `test/features/profil_enseignant_test.dart`, `test/features/compte/` (deux fichiers touchant l'enseignant),
   `test/i18n/`, `test/router/nav_famille_enseignant_test.dart`, `test/router/parcours_enseignant_test.dart`,
   `test/core/garde_interface_test.dart`, `test/tool/garde_fous_test.dart` et les tests de capture qui montent ces
   pages.
6. **`verifier_revue` sans filtre sort en code 1** : 1384 violations, dont **aucune** dans un fichier ou un texte
   de ce lot (vérifié avec `--detail`). Les règles que la CI lance (cartes collées, bouton recomposé, libellé
   ambigu, mot interne, erreur sans action) sortent « aucune violation ».
7. **Le scénario SQL du lot n'est pas dans `ci.yml`** (zone interdite) : à ajouter par le pilote.

## 1. Pour le directeur

**Ce qui change pour les familles et les élèves.** En ouvrant un enseignant depuis « Nos enseignants », ils lisent
une petite présentation, comme un court CV. En haut, « Assalamou alaykum », puis quelques phrases à la première
personne. C'est la bio que l'enseignant a écrite. S'il n'en a pas écrit, c'est un texte de l'académie fait à partir
de ses réponses, par exemple : « Je m'appelle Sahura. J'habite au Nigéria et j'enseigne le Coran à Rewayah
Academy. Je parle arabe depuis l'enfance ; en cours, j'explique en anglais, arabe et haoussa. »

Viennent ensuite quatre parties :
- **Qui je suis** : le pays avec son drapeau, la langue maternelle, les langues du cours.
- **Le Coran** : la mémorisation, le tajwid, l'ijaza.
- **Les riwayat que je récite** : un petit tableau, avec pour chacune l'imam d'origine.
- **Mes élèves** : les âges, et s'il a déjà eu des débutants.

En bas, une phrase dit qui a écrit quoi : la bio par l'enseignant, ou toute la présentation par l'académie.

**Ce qui n'apparaît jamais :**
- le nom de famille (seulement l'initiale), la ville, l'âge ;
- le téléphone, le courriel ;
- les disponibilités, la paie ;
- l'état de la candidature, les notes de la direction ;
- le pays d'origine.

Une réponse négative ne fait pas de ligne. Un enseignant sans ijaza, par exemple, n'a pas de ligne « Ijaza ».

**Ce qui change pour l'enseignant accepté.** Dans son profil, la ligne s'appelle maintenant « Ma bio et ma fiche ».
La page s'ouvre sur « Ma bio ». S'il n'a encore rien écrit, le champ contient déjà le texte de l'académie, et une
petite phrase le dit. Il peut le garder tel quel : dans ce cas, rien n'est enregistré à son nom, et la fiche
continue de dire que le texte vient de l'académie. Il peut aussi le changer, dans la limite de 500 caractères. Le
bouton « Enregistrer » montre qu'il travaille. « Voir ma fiche » lui montre sa fiche telle que les familles la
voient.

Une bio qui contient un numéro de téléphone, une adresse de courriel ou un lien est refusée. Sous le champ, il lit :
« Votre bio ne peut contenir ni numéro de téléphone, ni adresse de courriel, ni lien : les familles vous écrivent
dans l'application. »

**Ce que vous pouvez essayer**, une fois la mise à jour livrée :
1. Connecté comme enseignant : Compte, puis « Ma bio et ma fiche ».
2. Touchez « Voir ma fiche ».
3. Changez une phrase de la bio, enregistrez, puis rouvrez la fiche.
4. Essayez d'écrire un numéro de téléphone dans la bio.

Connecté comme famille, ouvrez « Nos enseignants » et touchez un enseignant.

**Ce que j'ai décidé à votre place** (rien ne vous est demandé) :
- **La bio se voit toujours sur la fiche, même si l'enseignant décoche la case du bas.** Cette case ne concerne que
  la carte de suivi des familles qui attendent une classe. C'est déjà ainsi aujourd'hui, et la page le dit en
  haut.
- **Les riwayat suivent l'ordre des dix lecteurs** (Nafi d'abord, Khalaf en dernier), pas l'ordre de la maquette
  qui mettait Hafs en premier. C'est l'ordre du brief, le même pour tous.

## 2. Ce qui bouge par rapport à l'application actuelle

| Élément | Avant → après | Phrase du directeur, ou maquette, qui le demande |
| :--- | :--- | :--- |
| Fiche, haut | « Mot de présentation » (s'il existe) → carte « Assalamou alaykum » avec la bio, ou à défaut le texte de l'académie à la première personne | Maquette B, directeur 18/12 : « un mini CV » |
| Fiche, corps | Lignes « Langues », « Genre », bloc « Parcours coranique déclaré » → rubriques « Qui je suis », « Le Coran », « Les riwayat que je récite » (tableau riwaya / imam), « Mes élèves » | Maquette B |
| Fiche, ligne « Genre » | Retirée : le rôle sous le nom (« Enseignante de l'académie ») le dit déjà | Maquette B (pas de ligne genre) |
| Fiche, réponses négatives | « Aucune », « Non », « lecture sans règles » s'affichaient → aucune ligne | Brief du pilote : « rien de négatif n'est écrit » |
| Fiche, pied | Rien → une phrase : qui a écrit la bio, qui a écrit le reste | Décision du pilote sur la bio (18/12) |
| Fiche et liste, prénom en écriture arabe | « .M عائشة » dans une interface en français → « عائشة M. » | Brief : capture d'un prénom en écriture arabe |
| Profil de l'enseignant, ligne | « Ce que les familles voient de vous » → « Ma bio et ma fiche », avec une légende | Directeur 18/12 : « dans son profil, la bio » ; décision du pilote sur le nom de la ligne |
| Page « Ma bio et ma fiche », champ | « Mon mot de présentation » en bas, vide → « Ma bio » en premier, prérempli par le texte de l'académie | Directeur 18/12 ; décision du pilote (préremplissage, K-57) |
| Page, en-tête | Paragraphe de quatre lignes → une phrase courte, puis « Lire la suite » | CLAUDE.md, règle 7 (directeur, 18/12) |
| Page, lien | Rien → « Voir ma fiche » sous le champ | Décision du pilote sur la bio |
| Page, refus | Échec général « non confirmé » → phrase précise sous le champ quand la bio contient un téléphone, un courriel ou un lien | Décision du pilote sur la bio |

Rien d'autre ne bouge : la case « Montrer mon pays de résidence et ma bio sur la carte du suivi », le pays de
résidence et « Enregistrer » restent à leur place.

## 3. Détail pour les agents

### Serveur

Migration `supabase/migrations/20261220010000_h21_fiche_humaine.sql` (md5 du fichier :
`c9a374a3c3a35842dc5896af603dadde`). Relue en entière : **0 DROP, 0 DELETE, 0 TRUNCATE**, aucun BEGIN ni COMMIT
seul, aucune donnée de personne écrite, aucun GRANT à `anon`. Elle commence par un contrôle des empreintes. Si une
fonction a changé depuis la lecture de la production, elle s'arrête. Si elle est déjà installée, elle refuse de
tourner une seconde fois.

| Fonction | md5(prosrc) avant (production = `main`) | après |
| :--- | :--- | :--- |
| `public.nos_enseignants_fiche(uuid)` | `a60f0930816da507ca8a7d7abf8af167` | `5d05532277a6be03f609531d7a2ae0fa` |
| `public.regler_presentation_aux_familles(...)` | `f84c22697012a84f713060c31a8a930e` | `f81982dcdf56b020bf52875b585d7185` |
| `public.ma_presentation_aux_familles()` | `ce46fed59ddb586e7f366f2ebcc90019` | inchangée |

**`nos_enseignants_fiche`**
- Garde : un lecteur de la page, ou l'enseignant lui-même pour sa propre fiche (compte valide, rôle `teacher`).
  Il ne lit ni la fiche d'un collègue, ni la liste.
- Ajouts : `bio_ecrite`, et dans `parcours` :
  - `langue_maternelle` : un code, jamais `autre` ;
  - `publics` : codes connus seulement ;
  - `debutants` : `oui` ou `non`.

**`regler_presentation_aux_familles`**
- Refus `RWBIO` (code propre) pour :
  - un téléphone : 7 chiffres ou plus, latins ou arabes, séparés au plus par deux espaces, points ou tirets. Avant
    de compter, une période d'années est retirée : `19xx` ou `20xx`, puis `-`, `–`, `—`, `/`, « à », « a », « au »
    ou une espace, puis `19xx` ou `20xx`. Une année seule ne fait jamais 7 chiffres ;
  - un courriel (inchangé) ;
  - un lien : `http(s)://`, `ftp://`, `www.`, ou un nom suivi d'un point et d'une extension de la liste fermée
    `com org net fr sa sn gn ma dz tn ml ci eg uk us io me co info app link ly gl be ch ca` (minuscules ou
    majuscules), suivie d'une fin de mot. « p.ex. » et « fin.et » passent.
- Le reste est inchangé.

Droits : `anon` n'a pas EXECUTE, `authenticated` l'a.

**Scénario `supabase/tests/scenarios_h21_fiche.sql`** (transaction annulée, données inventées) :
- forme de la fiche (10 clés, 7 clés de parcours), rien de sensible ;
- l'enseignant lit sa propre fiche, pas celle d'un collègue, pas la liste, pas un identifiant nul ;
- un candidat ou un enseignant désactivé est refusé ;
- 12 textes refusés avec `RWBIO`, sans écriture : `+234 803 123 4567`, `0803.123.45.67`, chiffres arabes,
  un courriel, `www.exemple.org`, `https://exemple.net/coran`, `wa.me/moi`, `Ma page Exemple.com`,
  `wa.me/221771234567`, `www.exemple.com`, `exemple.com`, `771234567` (9 chiffres) ;
- 4 textes acceptés et écrits tels quels : « 1998-2005 », « de 2015 à 2020 », « 2015/2020, p.ex. », « fin.et » ;
  ce bloc passe au rouge sur la version précédente de la migration ;
- une bio ordinaire passe ; 501 caractères donnent `22023` ;
- l'effacement marche ; un candidat ou un tuteur reçoit `42501` ;
- avec la case décochée, la fiche montre toujours la bio.

Rejeu complet sur Postgres nu (`tool/rejouer_scenarios.sh`) :
- avant H21 : 487 verts, 3 rouges ;
- après H21 : 488 verts, les **mêmes** 3 rouges, déjà rouges sur `main` (`scenarios_fuseaux_connus.sql`,
  `scenarios_photo_candidature_figee.sql`, `scenarios_photo_lecture_courante.sql`) ;
- aucun scénario ne passe du vert au rouge.

Après la reprise du refus (18/12), sur un Postgres nu neuf (stub, puis les 766 migrations de la branche) :
`scenarios_h21_fiche`, `scenarios_nos_enseignants` et `scenarios_suivi_attente` verts ; empreintes « après » relues
dans la base : celles du tableau ci-dessus. Aucun contrôle côté écran ne cherche un téléphone ou un lien : l'écran
ne vérifie que la longueur et traduit le refus `RWBIO` du serveur par sa phrase, qui reste juste.

### Application

- **`lib/core/i18n/prepositions_pays.dart` (nouveau)** : la forme du lieu par code ISO. En français : en, au, aux,
  à, à la, à l'. En anglais : in, in the. Ce fichier ne contient aucun texte visible. Il est inscrit dans
  `tool/nouveaux_fichiers_autorises.txt` avec sa justification : aucune table de ce genre n'existait.
- **`lib/features/nos_enseignants/libelles_nos_enseignants.dart`** :
  - `texteAcademie`, la seule fonction pour la fiche et le profil ;
  - `lieuDuPays`, `agesEnLigne`, `riwayatEnTable`, `piedDeFiche` ;
  - `nomVitrine` : un prénom en écriture arabe, dans une interface de gauche à droite.
- **`fiche_enseignant_vitrine_page.dart`** :
  - réécrite d'après la maquette B ;
  - colonnes qui s'empilent comme `LigneCleValeur`, à 320 points avec un texte deux fois plus grand ;
  - composants existants seulement : `AvatarNom`, `AppCard`, `TitreGroupeReglages`, `FiletCarte`,
    `LigneCleValeur`, `PaysEnseignant.duFuseau`, `TexteToutLire`.
- **`port_nos_enseignants.dart`** :
  - `bioEcrite` et les nouveaux champs du parcours ; un serveur d'avant H21, sans `bio_ecrite`, fait lire un mot
    présent comme une bio (ordre de livraison sans danger) ;
  - `peutOuvrirFicheVitrineProvider` : l'enseignant ouvre sa propre fiche.
- **`presentation_familles_page.dart`** :
  - « Ma bio » en premier, préremplie ;
  - le texte de l'académie gardé tel quel n'est pas écrit ;
  - `BioRefusee` donne la phrase sous le champ ;
  - « Voir ma fiche » ouvre `/compte/nos-enseignants/<id>` (chemin commun à tous les rôles).
- **`attente_supabase.dart`** : `RWBIO` devient `BioRefusee`.
- **`profil_enseignant_page.dart`** : légende de la ligne.
- **Textes** :
  - `nosEnseignants.fiche.*`, `suiviAttente.presentation.*` et `enseignant.profil.bioDetail`, en fr, en et ar ;
  - 14 clés supprimées, 55 ajoutées, déclarées dans `tool/libelles_sources.json`.
- **Tests** :
  - `test/features/nos_enseignants/fiche_humaine_h21_test.dart` :
    - contrat ;
    - prépositions NG, GN, FR, US, AE, MU, MA, SN, ML, CI et d'autres ;
    - phrases exactes en fr, en et ar ;
    - rien de négatif ;
    - les quatre personnes ;
    - bio longue ;
    - sa propre fiche, mais pas celle d'un collègue ;
    - 320 points avec un texte deux fois plus grand, et 1440 points ;
  - `test/features/attente_classe/bio_enseignant_h21_test.dart` :
    - texte de l'académie prérempli, qui n'est pas écrit s'il est gardé tel quel ;
    - bio propre ;
    - refus du téléphone ;
    - plus de 500 caractères ;
    - attente ;
    - « Voir ma fiche » ;
    - sans fiche ;
    - « Lire la suite » ;
    - 320 points avec un texte deux fois plus grand, et 1440 points.
  - Mis à jour (navigation et clés, pas ce qu'ils vérifient) : `nos_enseignants_test.dart`,
    `enseignant_attente_test.dart`, `suivi_attente_capture_test.dart`, `fluidite_2_feuilles_capture_test.dart`.

Vérifications passées :
- `dart run slang` et `build_runner` (aucun écart) ;
- `dart analyze --fatal-infos` (aucune remarque) ;
- `verifier_jetons`, `verifier_branchement`, `verifier_conversations`, `trier_libelles_sources --verifier` ;
- `verifier_revue` sur les règles de la CI ;
- recherche de « lèvre » : aucune bordure d'un seul côté, aucun dégradé, aucune ombre ajoutée.

### Captures (vraies polices) : `docs/current/captures/E2E/H21/`

- Fiche, à 412, 1280 et 1440 : `fiche-1-femme-quatre-riwayat-*`, `fiche-2-homme-hafs-seul-*`,
  `fiche-3-prenom-arabe-avec-bio-*`, `fiche-4-sans-reponse-*`.
- Fiche en arabe, thème sombre, à 412 : `fiche-1-femme-quatre-riwayat-412-arabe`.
- « Ma bio et ma fiche », à 412 et 1280 : `bio-1-texte-academie-*`, `bio-2-bio-ecrite-*`,
  `bio-3-telephone-refuse-*`.

## 4. Hors de ma zone, pour le pilote

1. Installer la migration en production, après fusion, selon la liste de `supabase/CLAUDE.md`. Le contrôle des
   empreintes s'arrête si une fonction a changé entre-temps.
2. Ajouter `supabase/tests/scenarios_h21_fiche.sql` à `.github/workflows/ci.yml`.
3. Ajouter à la compétence `mots-rewayah` les mots « Ma bio », « Ma bio et ma fiche » et « fiche » (la présentation
   publique d'un enseignant).
4. Si le directeur veut « 4 lignes puis Lire la suite » pour la bio : il faut une option dans `TexteToutLire`
   (`lib/core/widgets/`), pour tous les écrans.
5. Le refus reste une règle de forme. Une adresse écrite en toutes lettres (« wa point me ») ou un domaine avec une
   extension hors de la liste passe : la lecture humaine de la direction reste le dernier filet.
6. La liste « Nos enseignants » montre encore la langue `autre` comme « Une autre langue ». C'était déjà le cas
   avant H21 ; ce lot ne l'a pas changé.
