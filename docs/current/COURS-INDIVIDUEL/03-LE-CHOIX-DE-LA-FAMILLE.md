# « En classe » ou « Cours individuel » : le choix de la famille (24/12/2026)

Directeur, 23/12/2026 : « il faut instaurer sur l'inscription, l'onboarding, que les parents puissent choisir leur type de cours ». Constat et
chaîne : PR #1084. Décisions du pilote du 24/12/2026.

## 0. Ce qui manque ou n'est pas prouvé, d'abord

- La migration n'est pas installée ; rien n'a été essayé en production. Tant qu'elle ne l'est
  pas, l'application demande au serveur s'il reçoit les cours individuels, lit que non, et ne propose que la classe, même si le prix est déjà public.
- Les messages hors de l'application (courriel, notification du téléphone) ne parlent d'un cours individuel qu'après la mise en ligne des
  fonctions `push` et `courriel`. L'ordre avec la migration est sans importance : à défaut, l'ancien texte part.
- Les avis de l'enseignant et de la famille à la création du cours : corrigés par le lot suivant (§7).
- **La paie de l'enseignant en individuel attend la réponse du directeur.** Rien ici ne la fixe, ne la change ni ne la montre.
- **Aucun avis automatique si la recherche d'un enseignant dure.** La direction voit depuis combien de temps chaque demande attend ; la famille
  lit « Recherche d'un enseignant », sans délai promis. L'avis demande un délai, donc un réglage à décider.
- Passer d'une classe à un cours individuel, pour un élève déjà placé, reste un geste de la direction : retirer, puis placer.
- La direction ne voit pas encore, dans « Arrivées », le choix fait à l'inscription : elle le voit quand la demande est envoyée.

## 1. Ce que vit la famille

| Moment | Ce qu'elle voit |
| :-- | :-- |
| Inscription, début de « Vos cours », une fois par élève | « En classe » est déjà choisi : « Continuer » suffit. Dessous, « Cours individuel », sur demande |
| « Demander un cours individuel » | Une page qui dit tout avant : le prix, les séances, la recherche d'un enseignant, quand on paie. « Rester en classe » ramène au choix par défaut |
| Après l'acceptation, « Choisir un créneau » | Le choix est rappelé au-dessus des jours et se change d'un toucher. En individuel, elle propose ses jours et son heure ; aucune place de classe n'est cherchée |
| Demande envoyée | « Recherche d'un enseignant », puis « Cours confirmé », le nom de l'enseignant, le premier cours |
| Payer | Rien avant que l'enseignant soit trouvé. Ensuite, le prix montré le jour de la demande, jamais plus |

Tous les nombres viennent des réglages. Un nombre qui n'a pas pu être lu ne s'écrit pas.

## 2. Ce que vit la direction

- « Demandes de créneaux » dit combien de cours individuels attendent, et y mène ; un filtre « Cours individuels » dans la liste.
- La page d'une demande montre les séances, la durée et le prix lus par la famille, et combien d'enseignants sont libres.
- « Créer le cours individuel » : on choisit l'enseignant, et tout se fait d'un coup : le cours, l'élève placé, la demande fermée, la famille
  prévenue. Deux touchers ne font qu'un cours.
- Pour chaque enseignant, la liste dit s'il est libre à cet horaire, les libres d'abord. Un enseignant déjà pris se voit et ne se choisit
  pas ; s'il vient d'être pris, rien n'est écrit et la phrase nomme son autre cours, le jour et l'heure.
- Un autre créneau peut être proposé, comme pour une classe ; le cours ne se crée qu'après la réponse de la famille.

## 3. Les règles

| Règle | Où |
| :-- | :-- |
| Une demande individuelle n'est jamais regroupée, n'ouvre pas une classe et ne prend aucune place | Base |
| Un élève n'a qu'une demande vivante : l'un remplace l'autre | Base |
| Un prix spécial accordé reste le prix payé, en individuel comme en classe ; la remise de fratrie aussi. Cette PR n'y change rien | Comme aujourd'hui |
| Une famille qui a un prix accordé lit le sien sur la page du choix, jusqu'à quand il vaut, puis le prix public. Le serveur le calcule comme la mensualité ; un élève mineur ne le reçoit pas | Base et écran |
| Un cours individuel ne compte pas comme une classe pour l'enseignant ; ses heures comptent dans ses heures de la semaine | Base |
| La demande part avec le prix, la durée et les séances lus. Si l'un a changé, le serveur refuse ; l'écran relit, dit le nouveau prix, et la famille confirme | Base et écran |
| Un élève mineur ne reçoit aucun prix, ni le sien ni celui de sa demande | Base |
| Une demande individuelle ne compte pas parmi les classes à ouvrir ; accepter un créneau de classe proposé ramène le choix à « En classe » | Base |
| Les messages à la famille disent « votre cours individuel », jamais « votre classe » | Base et écran |
| Il n'est jamais signalé « sous le minimum d'élèves » | Base |
| Un premier mois déjà payé pour une classe suit la demande individuelle, au solde de la famille | Comme aujourd'hui |

## 4. Ce qui bouge par rapport à l'application actuelle

| Élément | Avant | Maintenant |
| :-- | :-- | :-- |
| Inscription, « Vos cours » | Commence par la langue | Commence par le choix, puis la langue |
| Récapitulatif de l'inscription | | Une ligne « Cours » par élève |
| « Choisir un créneau » | Commence par les jours | Le choix au-dessus des jours |
| « Demandes de créneaux » | | Un lien quand un cours individuel attend, et un filtre |

Rien d'autre ne bouge.

## 5. La migration

Quatorze morceaux à installer dans l'ordre (tableau plus bas), au lieu d'un fichier de 186 Ko qu'une faute de copie aurait pu abîmer sans
qu'on le voie. Réunis, ils redonnent ce fichier : md5 `99f0120a39d471d1c91686b8a04e405a`. 0 DELETE, 0 DROP, 0 TRUNCATE. Des colonnes nouvelles, aucune ligne existante changée. Chaque
fonction remplacée est comparée à celle attendue ; si une seule diffère, rien n'est installé.

Contrôles : `scenarios_choix_individuel.sql`, `test/features/cours_individuel/choix_cours_test.dart`,
`demande_creneau_page_test.dart`. Images : `docs/current/captures/E2E/CHOIX-DU-COURS/`.

Chaque morceau vérifie son propre texte avant d'écrire, refuse de s'installer si le précédent manque, et refuse de se rejouer. Les morceaux 12 et
13 s'installent l'un derrière l'autre : le douzième ouvre le choix aux familles, le treizième le leur fait relire. L'inscription et la fonction
qu'elle appelle sont dans le même morceau, sinon une inscription échouerait entre les deux.

| | Fichier | md5 du fichier |
| :-- | :-- | :-- |
| 1 | `20261226370800_choix_individuel_01.sql` | `794fe151087e1d389c760ea052e79a3c` |
| 2 | `20261226370805_choix_individuel_02.sql` | `70f23e3f8acd757dfc30659a347cb9bc` |
| 3 | `20261226370810_choix_individuel_03.sql` | `6aa209f87355a7ac8b4b5f7f7aa111a9` |
| 4 | `20261226370815_choix_individuel_04.sql` | `1f28d7322dcf7aaae407463d90ac56b9` |
| 5 | `20261226370820_choix_individuel_05.sql` | `a654a3651a53d90c92f9c160c00f5841` |
| 6 | `20261226370825_choix_individuel_06.sql` | `d9cb98d158c2897618d025189e71f058` |
| 7 | `20261226370830_choix_individuel_07.sql` | `cbcfd799765506c88a04cf93139a7122` |
| 8 | `20261226370835_choix_individuel_08.sql` | `cee7f9c9d4094d6ff3a867c8c28e3629` |
| 9 | `20261226370840_choix_individuel_09.sql` | `ab7a8321d6076f0bb983c937036c2276` |
| 10 | `20261226370845_choix_individuel_10.sql` | `1f208534a1e3d575de5c1addd9e2e1ce` |
| 11 | `20261226370850_choix_individuel_11.sql` | `39ac7a6c06d7b03bdc05a300675cd0c4` |
| 12 | `20261226370855_choix_individuel_12.sql` | `87d3d1de55296bea5a2a7fc859854db9` |
| 13 | `20261226370860_choix_individuel_13.sql` | `27da4970439ef5dd3be765a6dbba56d0` |
| 14 | `20261226370865_choix_individuel_14.sql` | `a41f0639050cb749eacf0d068a4a1860` |

## 6. Jointe à cette PR : la règle des visites d'un parent, pour le site

`20261226370900_tarifs_publics_observation.sql`, md5 `752ae633d782f6ae90647e07a4a6a875`, à installer après la précédente. 0 DELETE, 0 DROP,
0 TRUNCATE. Le site lit combien de visites et de secondes sont permises, dans les réglages de la direction. Observation fermée, ou un
nombre manquant : aucun nombre. Les prix et les droits ne changent pas ; l'application ignore cette clé. Contrôle :
`scenarios_pub_tarifs_publics.sql`, partie 4 bis.

## 7. Le lot suivant : le prix sur les places, et les avis (24/12/2026)

- **Une place montre le prix de la famille** quand la direction lui en a accordé un, le même que sur la page du choix.
- **L'enseignant reçoit un seul avis** : « Un cours individuel vous est confié », avec l'élève, les jours et l'heure chez lui. Dans la cloche et
  sur le téléphone, sans courriel ; sur l'écran verrouillé, sans le prénom (pilote, 24/12/2026).
- **La famille en reçoit un seul** quand le cours est créé : « Tout est prêt pour … », aussi par courriel. S'il ne peut pas partir (aucune
  séance à venir), « votre cours individuel est prêt ».
- Tous les avis d'un cours individuel le disent : enseignant, horaire, élève inscrit ou parti, arrêt. Les classes gardent leurs mots.
- Une demande individuelle fermée garde ses mots dans le suivi de la famille.
- La demande part aussi avec le prix accordé que la famille a lu : s'il a changé, elle relit et confirme.
- La liste des enseignants compare une séance ponctuelle à la minute : une séance finie à la demie ne rend plus l'enseignant « déjà en cours ».

La règle : un avis se vérifie après la validation de l'opération, quand il part vraiment (`scenarios_avis_cours_individuel.sql`). Le premier lot ne
regardait pas jusque-là, et disait à tort que l'enseignant ne recevait rien.

Migration en trois morceaux qui se vérifient, après toutes les précédentes. 0 DELETE, 0 DROP, 0 TRUNCATE ; sept fonctions réécrites, chacune
comparée à celle attendue. Les fonctions `push` et `courriel` se remettent en ligne seules à la fusion.

| Fichier | md5 du fichier |
| :-- | :-- |
| `20261226371000_avis_cours_individuel_01.sql` | `0a667ea0e5d5094b4a8bb15aa8c68edd` |
| `20261226371005_avis_cours_individuel_02.sql` | `459d4a8a688e5b705822b741439adbd9` |
| `20261226371010_avis_cours_individuel_03.sql` | `91e77b91931192644b5d9ab22179d486` |

## 8. Le lot suivant : la direction lit le choix (24/12/2026)

Le directeur ne voyait ce choix nulle part. Et un vide voulait dire deux choses : « a choisi la classe » et « on ne lui a pas demandé ».

- **La direction lit une phrase**, la même partout : « A choisi : en classe », « A choisi : un cours individuel », « N'a pas encore choisi : classe
  ou cours individuel ». Dans Arrivées (liste et dossier), dans la liste des élèves, dans l'aperçu et dans le dossier de l'élève. Elle se tait quand
  l'élève est déjà dans une classe, ou parti.
- **L'inscription enregistre aussi « En classe »**, quand les deux cours ont été montrés.
- **Qui n'a pas encore choisi choisit** sur « Choisir un créneau » : les deux cours côte à côte (l'un sous l'autre au téléphone), la classe en
  premier, rien de retenu d'avance (pilote, 24/12/2026). Toucher n'écrit rien ; « Continuer » l'enregistre. Pour les autres, rien ne change.
- Cette page reste fermée tant que l'inscription n'est pas acceptée.
- Limite : les vides d'avant ce lot disent « N'a pas encore choisi », même pour qui avait gardé la classe ; rien ne permet de les distinguer. Une
  demande en cours, elle, dit déjà le choix.

Migration `20261226371100_choix_du_cours_lu.sql`, 4 Ko, à installer après celles du §7 : une fonction nouvelle, quatre lectures qui gagnent une clé,
chacune comparée à celle attendue. 0 DELETE, 0 DROP, 0 TRUNCATE, aucune donnée écrite. md5 `b128e22069dae10b0480ba83ccd180e1`. Contrôle :
`scenarios_choix_individuel.sql`, partie 11. Sans elle, l'application se tait et rien ne change.

## 9. Le lot suivant : les mots d'un cours individuel, et la fin d'un prix accordé (24/12/2026)

Trois points de la relecture de la PR 1126.

- **La demande dit aussi jusqu'à quand vaut le prix accordé** que la famille a lu. S'il a été raccourci au même prix, elle relit et confirme.
- **Un cours individuel ne se dit plus « classe »** dans les courriels d'une séance annulée, d'une nouvelle date et du premier cours, dans les
  alertes et dans l'application : cinq langues pour les courriels et les alertes, trois pour l'application. Sa fermeture se dit « Le cours individuel
  est arrêté » ; une classe garde « La classe est fermée ».
- Deux motifs changent de mots **pour tous**, parce qu'ils sont vrais dans les deux cas : « L'accès aux cours était suspendu » et « Aucun élève
  n'était inscrit ».

Migration `20261226371200_mots_cours_individuel.sql`, 4 Ko, md5 `fdb99b0cb5720135b19bbb695edd8079`, à installer après celle du §8. Quatre fonctions et deux vues, chacune comparée
à celle attendue ; mêmes colonnes, mêmes droits. 0 DELETE, 0 DROP, 0 TRUNCATE, aucune donnée écrite. Contrôle : `scenarios_avis_cours_individuel.sql`,
parties 4 et 5.
