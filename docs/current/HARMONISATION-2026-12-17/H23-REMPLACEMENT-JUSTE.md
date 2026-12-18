# H23 : l'alerte de remplacement ne va qu'à qui peut remplacer, et le remplaçant voit sa classe (18/12/2026)

Lot confié par le pilote le 18/12/2026, après la plainte du directeur du même jour : « en rentrant j'avais aussi trouvé
une alerte de remplacement, je me suis proposé comme remplaçant et le système a dit que cette séance n'était pas l'une
des miennes ! alors pourquoi me proposer une séance de remplacement au même moment que ma propre séance […] et pourquoi
proposer un remplacement à la même personne qu'on cherche à remplacer ? »

Branche `claude/h23-remplacement-juste`, partie de `claude/h18bis-sans-eleve` puis fusionnée avec `origin/main`.
Production lue en lecture seule (projet `gggmtelinlpseweouyav`) ; rien n'y a été écrit, installé ni envoyé.

## 0. Ce qui est faux, bloqué ou non prouvé

1. **Rien n'est installé ni fusionné.** La migration `20261220300000_h23_remplacement_juste.sql` attend le pilote. Son
   préflight exige H18-BIS et refuse si l'un des dix-huit corps lus ou remplacés n'est pas celui attendu (§5). Relu le
   18/12 à 19 h 20 UTC : **les dix-huit empreintes « avant » sont exactement celles de la production** (H18, H18-BIS,
   H22 et H20 y sont installées).
2. **Non prouvé en production** : rien de ce lot n'a tourné chez une vraie personne. Preuves locales seulement (§6).
3. **Le cas du directeur, relu en production, n'est pas celui qu'il a cru**, et il faut le lui dire tel quel :
   - la séance proposée n'était **pas** à la même heure que la sienne : la sienne, le 18/12 de 18 h à 19 h 30 UTC
     (21 h à 22 h 30 à La Mecque) ; celle du remplacement, le **19/12** de 16 h à 17 h UTC (19 h à 20 h à La Mecque).
     Le vrai défaut : l'alerte ne disait ni le jour ni l'heure (corrigé, §1, point 6) ;
   - il n'était **pas** la personne remplacée : l'enseignant de la classe est un compte de test ;
   - la classe remplacée n'a **aucun élève** : après H23, cette séance n'aurait été proposée à personne ;
   - « pas l'une des vôtres » venait de la fiche de la classe, qui refusait tout enseignant autre que le titulaire, même
     le remplaçant retenu (corrigé, §1, point 5).
4. **Le remplacement a bien été pris** (le 18/12 à 18 h 11 UTC) : un remplaçant est écrit sur la séance du 19/12 à 16 h
   UTC. H23 ne retire pas un remplacement déjà pris et n'écrit aucune donnée : demain, cette séance reste au remplaçant,
   dans une classe sans élève (H18-BIS ne l'annule pas, puisqu'un remplaçant est en route). Au pilote de décider s'il
   faut la libérer à la main avant 16 h UTC.
5. **Les quatre alertes déjà envoyées pour cette séance restent dans les cloches** : la migration ne retire ni ne relit
   aucune notification passée. Elle ne fait que ne plus proposer la séance dans la liste « Remplacements ».
6. **Le pas `Scenario SQL h23_remplacement_juste` n'est pas dans `.github/workflows/ci.yml`** (`.github/` interdit par
   le garde-fou) : au pilote de l'ajouter après `h9bis_villes` (et celui de H18-BIS, s'il n'y est pas encore).
7. **Quatre anciens scénarios ont reçu un élève qui peut entrer** dans leurs classes vides (§7), pour la même raison
   qu'H18-BIS : sans élève, la règle nouvelle n'y propose plus rien. Ce qu'ils vérifient n'a pas changé.
8. **Laissé tel quel, à savoir :**
   - si un élève retrouve l'accès après une absence déclarée « sans élève », la séance réapparaît dans la liste
     « Remplacements » de ceux qui peuvent la prendre, **sans** cloche ni push (l'alerte ne part qu'à la déclaration) ;
   - le geste « J'accepte » (`public.prendre_remplacement`) ne refuse pas une séance sans élève : il n'est atteignable
     que depuis un écran resté ouvert avant la déclaration ;
   - « Le remplacement est attribué » envoyé au remplaçant lui-même ne porte pas encore le jour et l'heure (les autres
     l'ont) ;
   - pour un enseignant sans fuseau horaire enregistré, l'heure de la cloche, du push et du courriel de repli est celle
     de La Mecque (`private.absence_fuseau`, inchangée) ;
   - le texte d'avant la déclaration, « Un remplaçant sera recherché pour vos élèves », reste affiché même quand la
     séance n'a aucun élève qui peut entrer ; la vérité n'arrive qu'après le geste ;
   - l'état « Absence enregistrée, sans remplacement » n'est gardé que dans la mémoire de l'écran : après un
     rechargement, la carte de la journée ne le montre plus (le serveur l'écrit sur la séance, l'écran ne le relit pas) ;
   - le push en anglais reste en français (comme tous les push d'aujourd'hui) ;
   - la séance du directeur du 18/12 à 18 h UTC est marquée « enseignant absent » en production, sans aucun événement de
     remplacement : hors de ce lot (H17, H18), signalé au pilote.

## 1. Ce qui change, maillon par maillon (règle 2 : un seul corps)

Le geste de départ : un enseignant déclare son absence à une séance (« Je serai absent », carte de la journée).

1. **Écriture.** `public.declarer_absence_seance` écrit l'absence sur la séance (`remplacements_seance` : qui, quoi,
   depuis quand), comme avant. Sa réponse porte désormais `sansEleve` : vrai quand aucun élève ne peut entrer
   (`private.seance_sans_eleve`, H18-BIS).
2. **À qui on propose.** Une seule définition, `private.remplacement_proposable(séance, enseignant)` : la règle du geste
   lui-même (`private.remplacement_candidat` : pas le titulaire, éligible par genre puis langue, **libre à l'heure de la
   séance** par `private.remplacant_libre_a_l_heure`, la fonction que « J'accepte » applique déjà) **et** un élève au
   moins peut entrer. Elle est lue par la cloche et le push (`public.remplacements_seance_notifier_enseignants`) et par
   la liste « Remplacements » (`public.offres_remplacement`). Aucune règle recopiée ; ce qui est proposé peut être pris.
3. **Ce que dit l'alerte.** La proposition porte `debut_local`, l'heure de la séance dans le fuseau de l'enseignant
   (`private.seance_debut_local`). Cloche : « Un remplacement vous est proposé pour la séance du samedi 19 décembre à
   19:00. » Push : « Un remplacement vous est proposé le samedi 19 décembre à 19:00 : répondez dans l'application. »
   (`public.push_reserver` rend l'heure au travailleur du push.) Courriel de repli : la même date. Une ancienne
   notification sans `debut_local` garde le texte d'avant.
4. **Le choix du remplaçant.** `private.remplacement_choisir` et `private.remplacement_choisir_pret` ne retiennent que
   les enseignants **encore** candidats (un enseignant qui a dit « J'accepte » puis a reçu un autre remplacement à la même
   heure n'est plus retenu : jamais deux classes à la fois). Le rang reste genre, puis langue, puis la fenêtre décidée.
   « En tête » (`public.prendre_remplacement`) se lit sur le même ordre (`private.remplacement_ordre_absence`).
5. **Ce que voient les autres.** « Le remplacement est attribué » ne va qu'aux enseignants à qui la séance avait été
   proposée (proposition ou pré-alerte), avec le jour et l'heure ; toutes les propositions de la séance sont closes par
   une seule fonction (`private.remplacement_clore_propositions`), celle du remplaçant comprise.
6. **Où l'on se retrouve : « Voir la classe ».** Le remplaçant d'une séance à venir ou en cours lit les élèves de la
   classe (`public.mon_groupe_detail`, `private.remplacant_de_la_classe`) ; un autre enseignant, toujours pas. L'écran
   (`lib/features/fiche_groupe/fiche_groupe_page.dart`) ne dit plus « Cette classe n'est pas l'une des vôtres » à qui
   remplace :
   - séance assurée : le nom de la classe, « Remplacement », « Vous assurez cette séance en remplacement de l'enseignant
     de la classe. », le jour, l'heure locale, la durée, et la liste des élèves (sans revue, les lignes ne s'ouvrent
     pas : la fiche d'un élève reste à son enseignant) ;
   - séance proposée, pas encore prise : seulement ce que montre la carte de « Remplacements » (jour, heure, durée,
     nombre d'élèves), la phrase « Cette séance vous est proposée en remplacement : l'enseignant de la classe est
     absent. » et le lien « Répondre dans Remplacements » ; aucun nom d'élève ;
   - les états : chargement (squelette et « Chargement du remplacement. »), erreur avec « Réessayer », hors ligne
     (bandeau de la page), et la classe d'un collègue reste « introuvable », comme avant.
7. **Séance sans élève.** L'absence reste écrite ; elle n'est proposée à personne, aucune notification ne part (ni à
   l'équipe, ni à la famille, ni à la direction : `private.notifier_classe_remplacements`), et la séance suit H18-BIS
   (annulée à son heure avec sa phrase, sans report). Le titulaire lit sur sa carte : « Absence enregistrée, sans
   remplacement » et « Aucun élève ne peut entrer dans cette séance : elle n'est proposée à aucun remplaçant. Si rien ne
   change, elle sera annulée, sans report. »
8. **Ce qui ne change pas** (règle 1, décisions déjà prises) : rang par genre puis langue, fenêtre de 5 à 10 s, aucun
   courriel pour ces alertes sauf le repli d'H15 (un enseignant actif sans push qui marche, une fois par alerte), la
   paie, la pré-alerte d'H18-BIS (elle lisait déjà `private.remplacement_candidat` et `private.seance_sans_eleve`).

## 2. Pour le directeur

**Ce qui s'est passé hier soir.** L'alerte que vous avez trouvée ne concernait pas votre séance : elle parlait d'une
séance du **samedi 19 décembre à 19 h (heure de La Mecque)**, le lendemain de la vôtre, dans une classe d'essai sans
aucun élève, dont l'enseignant est un compte de test. Vous ne pouviez pas le savoir : l'alerte ne disait ni le jour ni
l'heure. Puis la page de la classe vous a dit « pas l'une des vôtres » alors que vous veniez de la prendre : c'était une
erreur de cette page.

**Ce qui change, une fois installé :**

- une alerte de remplacement ne part qu'aux enseignants qui peuvent vraiment remplacer : jamais à l'enseignant absent
  lui-même, jamais à un enseignant qui a son propre cours à cette heure-là, jamais à un enseignant qui remplace déjà
  ailleurs à cette heure-là ;
- l'alerte dit le jour et l'heure, à votre heure : « Un remplacement vous est proposé pour la séance du samedi
  19 décembre à 19:00. » ;
- si personne ne peut entrer dans la séance (aucun élève, ou tous suspendus), elle n'est proposée à personne et
  personne n'est dérangé ; l'enseignant absent lit sur sa carte qu'il n'y aura pas de remplacement ;
- quand vous prenez un remplacement, « Voir la classe » vous montre la classe : le jour, l'heure, la durée, et les
  élèves que vous allez recevoir. Tant que vous n'avez pas encore pris la séance, vous voyez seulement le jour, l'heure
  et le nombre d'élèves, avec un lien pour répondre ;
- si deux remplacements à la même heure vous sont proposés et que vous acceptez les deux, vous n'en recevez qu'un.

**Ce qui ne change pas.** La priorité au même genre que la classe, puis à la même langue ; la fenêtre de quelques
secondes ; pas de courriel pour ces alertes, sauf à un enseignant qui ne reçoit pas les notifications sur son téléphone
(il reçoit alors un seul courriel par alerte, qui dit lui aussi le jour et l'heure).

**À décider (vraie question).** Le remplacement d'hier est pris : samedi 19/12 à 19 h (La Mecque), la séance de cette
classe sans élève est à vous. Voulez-vous la garder, ou que le pilote la libère ?

**À essayer, une fois installé :**

1. Avec le compte enseignant du directeur, ouvrez « Remplacements » : une séance d'une classe sans élève ne doit plus y
   être proposée.
2. Avec un compte de test, déclarez une absence à une séance d'une classe qui a au moins un élève : vous, s'il n'y a pas
   d'autre cours à cette heure-là, devez recevoir une alerte qui dit le jour et l'heure ; le compte de test, non.
3. Acceptez-la, puis touchez « Voir la classe » : la page doit dire « Vous assurez cette séance en remplacement de
   l'enseignant de la classe. » et montrer les élèves.
4. Avec le même compte de test, déclarez une absence à une séance d'une classe sans élève : personne ne doit rien
   recevoir, et la carte doit dire « Absence enregistrée, sans remplacement ».

## 3. Captures

`docs/current/captures/E2E/h23-remplacement-juste/` : « Voir la classe » du remplaçant, séance assurée et séance
proposée, à 390 et 1440 de large, en français et en arabe (8 images, vraies polices du dépôt) :
`h23-fiche-{assuree|proposee}-{390|1440}-{fr|ar}.png`. À 1440, le bandeau de la classe prend la largeur de son contenu et
la séance et les élèves sont sur deux colonnes (règle du 21/11 : jamais une colonne de téléphone étirée).

## 4. Fichiers

- Base : `supabase/migrations/20261220300000_h23_remplacement_juste.sql` ; scénario
  `supabase/tests/scenarios_h23_remplacement_juste.sql`.
- Push : `supabase/functions/_shared/push/textes.ts` (`quandDuPush`, texte daté de `remplacement_propose`),
  `travailleur.ts` (`debut_local`), `push_test.ts`.
- Courriel de repli : `supabase/functions/_shared/courriel/modeles_{fr,ar,en,es,pt}.ts`, `courriel_test.ts`.
- Écrans : `lib/features/fiche_groupe/fiche_groupe_page.dart` (vue du remplaçant),
  `lib/features/notifications/contenu_notification.dart` (cloche datée), `lib/core/enseignant/absence_remplacement.dart`,
  `lib/core/enseignant/remplacements_supabase.dart`, `lib/features/journee/absence_remplacement_vue.dart`,
  `lib/features/journee/journee_page.dart` (état « sans élève »).
- Textes : `assets/i18n/{fr,ar,en}.i18n.json`, `tool/libelles_sources.json`.
- Tests : `test/features/fiche_groupe/remplacant_fiche_test.dart` (nouveau), `test/features/fiche_groupe_test.dart`
  (la fiche « introuvable » reçoit une liste de remplacements vide : la navigation, pas ce qu'elle vérifie),
  `test/features/journee/absence_remplacement_test.dart` (« les sept états » compte l'état nouveau),
  `test/core/enseignant/remplacements_supabase_test.dart`, `test/features/notifications/contenu_notification_test.dart`.

## 5. Empreintes (md5 de `prosrc`)

« Avant » relu en production le 18/12 à 19 h 20 UTC : identique pour les dix-huit fonctions.

| Fonction | Avant (production) | Après (ce lot) |
| :--- | :--- | :--- |
| `public.remplacements_seance_notifier_enseignants()` | `26b4dd2affe2d6f856f8d905f64894af` | `210585c5fb481e836fedf17f076968e3` |
| `public.offres_remplacement()` | `c03979dec9c079e2c56ab109b4b05797` | `6d9c580a960d0705488622ac78fb4a13` |
| `private.remplacement_choisir(uuid)` | `5dee39860167c312f92a33188dc099a1` | `5a44abfb08fc7f4fcce3a5c0e96d959b` |
| `private.remplacement_choisir_pret(uuid)` | `0dff5e6462d4852558e64f18357420db` | `278da7122c6ef54700708520b127d564` |
| `public.prendre_remplacement(uuid,uuid)` | `304f9ad5c54fb66d0b01b40720f39dd6` | `9108df1fd44faeae7c3ea77f4cd2d2cf` |
| `private.notifications_clore_gestes()` | `31c0291da1267ad7daa8fca556ce2fbd` | `fa8be74a2afcd70448a077ea5f8e6845` |
| `public.mon_groupe_detail(uuid)` | `e5ce8db3efdacf49a9662fa8b50813c7` | `0cccc70385f4e3cb3c4256a2a0301925` |
| `public.push_reserver(integer)` | `829a116dd5d4ecce8a54251206b47846` | `eb3d560b2977dce94c3b5b01e7a3efaa` |
| `public.declarer_absence_seance(uuid,uuid)` | `ecfecd0658612aa2a4ee84c543390c37` | `4aff8bf3736bd5b8abf0aa440f321c57` |
| `private.notifier_classe_remplacements()` | `4c49fa0031b60504bae78aefcc3e60c7` | `2729cedf5e16db0679de03cc81c72f55` |
| `private.remplacement_proposable(uuid,uuid)` | (nouvelle) | `e050bf2f4d5751f5f88bab3a57ee013c` |
| `private.seance_debut_local(uuid,uuid)` | (nouvelle) | `7a9c467ddc75507e81ddc36d998bb046` |
| `private.remplacement_clore_propositions(text)` | (nouvelle) | `626a368ba07d2f359cc49685ea13e3ad` |
| `private.remplacement_ordre_absence(uuid)` | (nouvelle) | `5de2082b7a9ac3eeef0686a3a404b082` |
| `private.remplacant_de_la_classe(uuid,uuid)` | (nouvelle) | `50908ba25059a914b8346b3e56c35961` |

Lues, pas remplacées (le préflight les exige telles quelles) : `private.remplacant_libre_a_l_heure(uuid,uuid)`
`1187d58dcaa2d3ce85de75aa0299a7b9`, `private.remplacement_candidat(uuid,uuid)` `fe5102cdfffc19facc4433255470dad0`,
`private.remplacant_eligible_sans_genre(uuid,uuid)` `08b7965f43e7398ab096c1a1f6792929`,
`private.c29_enseignant_effectif_session(uuid)` `129bdb7209368834a5e7019454f8d3c8`, `private.seance_sans_eleve(uuid)`
`0c5be2c9ccbf0766ab19caef32255556`, `private.absence_fuseau(uuid)` `a5511e2107dae5ba896b67ff910d82b5`,
`private.remplacement_ordre(uuid[],smallint[],timestamptz[])` `53e106dcafa7655805e9aa1976dcd262`,
`private.remplacement_auto_passer(timestamptz)` `3b5e3bb9053341deb00dfdedcf31c41e`.

Les commentaires de fonction qui portent `md5_functiondef=` (F86) suivent le corps installé (§10 de la migration).
Mots d'effacement (`DROP`, `DELETE`, `TRUNCATE`) : 0. Aucun `BEGIN` ni `COMMIT` de premier niveau. Aucune donnée de
personne écrite. Rejouable (appliquée deux fois de suite sur la même base : vert).

## 6. Preuves locales

- Postgres nu : `stub_auth.sql`, toutes les migrations, puis le scénario du lot : **36 « H23 OK »**. Le scénario est
  rouge sur la base d'avant (il échoue au bloc A) et le bloc F2 est rouge sans le point 8 bis de la migration.
- Après la fusion de `main` (H20 et H22 comprises), sur une base migrée neuve : tous les scénarios nommés dans
  `ci.yml`, puis celui du lot, **274 verts, 0 rouge** ; la migration appliquée une seconde fois : verte.
- Sur une autre base neuve, les 22 scénarios du remplacement, des notifications et du push, d'H18, H18-BIS, H20 et H22
  (dont `scenarios_notifs_l6`, `scenarios_contrats_remplacements`, `scenarios_roster_remplacant`,
  `scenarios_cahier_remplacant`) : **22 verts**.
- Push : `deno test --allow-read supabase/functions/_shared/push/` : 35 verts (dont deux nouveaux : textes exacts,
  repli sans heure, aucune date de 2028 au-delà de 120 caractères). Courriel : `deno test --allow-read --allow-env
  supabase/functions/_shared/courriel/` : 94 verts. `deno check` des fonctions `push-envoi` et `courriels-envoi` : vert.
- Flutter : `test/features/fiche_groupe/remplacant_fiche_test.dart` (chargement, assurée, proposée, prêt, vide, erreur
  et « Réessayer », hors ligne, 1440 sur deux colonnes, arabe de droite à gauche) et les tests touchés : verts ;
  `dart analyze --fatal-infos`, `verifier_jetons`, `verifier_branchement`, `verifier_conversations`,
  `trier_libelles_sources --verifier`, `verifier_revue` (règles de la CI) : verts, avant et après la fusion de `main`.
  La suite Flutter entière n'a pas été menée à son terme ici (arrêtée après 57 minutes sur une machine partagée, sans
  aucun échec relevé) : c'est la CI de la PR qui la prouve.

## 7. Anciens scénarios dont l'attente change

Leurs classes n'avaient aucun élève ; la règle nouvelle n'y propose plus rien. Chacun reçoit un élève qui peut entrer,
et vérifie la même chose qu'avant : `scenarios_absence_periode.sql`, `scenarios_h17_bout_en_bout.sql`,
`scenarios_remplacement_temps_reel.sql`, `scenarios_b09_remplacements.sql`. `scenarios_contrats_remplacements.sql` est
inchangé (vert grâce au rafraîchissement des empreintes F86).
