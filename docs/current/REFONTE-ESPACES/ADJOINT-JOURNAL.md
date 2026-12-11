# Journal de l'adjoint du pilote, refonte des espaces (03/12/2026)

Rôle : relecture et surveillance des PR `claude/jolly-turing-urmofs-*`, propositions d'arbitrage au pilote.
Aucune fusion, aucun push sur un lot, aucune écriture en production. Un test vert n'est pas une preuve.

## 03/12/2026, vers 23 h : état des lieux (envoyé au pilote)

| PR | Lot | CI | Constat principal |
| :-- | :-- | :-- | :-- |
| #805 | C4 CANDIDATS | **échec réel** | `marquer_guide_lu()` hors liste blanche AF-LB (`scenarios_af_liste_blanche_volatiles.sql:916`) ; espace sécable avant « : » dans `guideCandidat.phrase` (`typographie_fr_test.dart:60`). Migration `20261210213000` : 0 mot d'effacement, RLS sans politique, définisseur à chemin vide |
| #804 | C2 VIDÉO | **échec réel** | R3 : `lib/` change sans capture ; AR-COMPLET-1 : domaine `videoSobre` absent de `_domaines`. Voix intacte. Onglet caché = caméra coupée (voulu, à dire) |
| #797 | C5 ICÔNES | verte | La planche porte une lèvre (`planche-familles.html:69`, `.reco`). Arbitrage proposé : Tabler 1,75 |
| #799 | D2 | verte | Règle morte de lèvre `.oblig` (`_style.css:191`, annulée à :344) à supprimer ; drapeau seulement dans le détail du profil : conforme |
| #798, #800, #801, #802, #806, #808, #795 | | verte ou en cours | rien de bloquant relevé |

Conflit prévu : #804 × #805 sur la fin des `assets/i18n/*.json` et `strings*.g.dart`.

Arbitrages proposés au pilote (consigne 34) : A1 Q1 à Q6, D4 §10 Q1 à Q6, D3 (témoin du micro, « +1 », « Ajouter 2 min »,
appui long), D2 (onglet Élèves, Communauté), PFS A6 à reporter dans `DECISION-TARIFS`. Détail dans le message au pilote ;
le pilote les écrit dans leurs sources.

## 03/12/2026, 23 h 20

- **Erreur de l'adjoint, corrigée auprès du pilote** : j'avais proposé U+202F pour l'espace avant « : » ; la règle du dépôt
  est U+00A0 (`test/core/i18n/typographie_fr_test.dart:40-42`, et le test de :66 refuse U+202F).
- #805 : deux rouges de plus. `ar_domaines_test.dart:605` signale le domaine `guideCandidat` sans arabe.
  `garde/ponctuation_fr_test.dart` relève la même chaîne que le test de typographie.
- #808 : le rouge « Flutter (web) » vient d'une annulation par un envoi plus récent (9ca3601a), pas d'un échec.
- Pilote : icônes **Phosphor** (vote 2 contre 1), et non Tabler ; arbitrages A1, D2, D3 et D4 repris dans l'ORCHESTRATION.

## 03/12/2026, 23 h 25

- #797 en conflit avec main (REGISTRE-LOTS.md seul) après la fusion de #803 : signalé.
- #806 d881ce62 : le test retouché est légitime ; écart signalé, l'avatar cerclé du halo ouvre encore la feuille « En ce moment »
  (`nav_shell.dart:1742-1752`) alors que le menu mène tout droit.
- #795 5ce505e1 : DECISION-TARIFS points 5 à 9 contredisent le SPEC PFS §8 (#808) sur A1 (retenue), A6 (seuil de 10 min) et
  A11 (départ de la contestation). Proposé : DECISION-TARIFS seule source, le SPEC y renvoie.
- Rouges sans cause nouvelle : #795 et #808 (annulations par un envoi plus récent), #805 (échecs déjà signalés).

## 03/12/2026, 23 h 50 : tour programmé

Nouvelles PR suivies : #809 chargement des supports, #810 C6, #811 lèvre, #812 L1, #813 C1.

- **#810 C6** : vrais échecs. R3 sans captures, et `chargementPraxis` sans arabe (AR-COMPLET-1). C'est le 3e lot avec cet oubli :
  proposé d'ajouter la règle aux mandats communs.
- **#811 lèvre** : `LisereGroupe` reste dans `espace_groupe_page.dart:694`. La conversation ouverte a le même fond qu'un appui
  (`ligne_conversation.dart`).
- **#813 C1** : migration `20261210211000` saine. 0 mot d'effacement, 4 portes retouchées par ancre, calcul pur fermé aux
  clients ; seuls `standard` et `child` sont des cours. Cas des entretiens à arbitrer : proposé de ne pas y toucher.
- **#812 L1** : sain à la relecture. Preuve attendue du directeur en production.
- **#809, #797** : aucun motif interdit dans le HTML et le CSS.

## 04/12/2026, 00 h 20 (heure de Paris) : tour programmé

- **Arbitrages de la nuit, repris par le pilote** : règles communes des mandats (arabe, U+00A0, R3, liste blanche) ;
  entretiens hors de la règle T-5 ; observation à T-5 ; halo à destination unique ; trois exigences pour FERMETURE-15.
- **#813 C1** : deux vrais rouges (`avantSalle` sans arabe ; `avantSalle.horsLigne` hors `_permises`). Revue du pilote :
  9 points, reprise attendue.
- **#812 L1** : CI verte sur ad5a29c9, puis reprise 3eddb8f8 saine. Preuve attendue du directeur en production.
- **#806 C7** : halo à destination unique, conforme (bb05f733). Le plantage au changement de thème reste NON reproduit.
- **#811 LÈVRE** : corrigé (pastille ronde, fond propre de la conversation ouverte).
- **#810 C6** : captures R3 ajoutées, `chargementPraxis` déclaré.
- **#805 C4** : reprise 5586630d relue. Guide retiré des invitations, comptage unique, `guideCandidat: 5` conforme à la
  règle stricte du test. CI en cours.
- **#797 C5** : glyphe 0xe8f2 partagé par Coran, Apprendre et Pédagogie. Doublon visible dans l'illustration
  Pédagogie (`libelles_talents.dart:164`). Conflit REGISTRE-LOTS deux fois.

## 04/12/2026, 00 h 52 (Paris) : tour programmé

- **#804 C2** : la reprise corrige les trois défauts de la coordination vidéo (voix bornée et protégée, compteur des
  reprises, attente de la fin réelle d'une tâche). La boucle de relecture est corrigée par une génération (f2c4d2be).
  CI en attente.
- **#805 C4** : CI entièrement verte, sans conflit. Prête de mon côté. Restent : `ci.yml` (accord du directeur), l'installation
  de la migration et la preuve en production.
- **#812 L1** : CI entièrement verte, sans conflit. Prête de mon côté. Preuve attendue du directeur en production.
- **#797 C5** : Apprendre prend le crayon, Pédagogie la copie notée, Équipe le badge. Le test vérifie un glyphe pour un
  sens, coque de la direction comprise.
- **#811 LÈVRE** : capture « avant » ajoutée. La seule différence au pixel est la pastille de 8 × 24.
- **#806 C7** : feuille à deux lignes au téléphone quand une alerte urgente ou une salle ouverte se combine avec le Compte.
  Une nouveauté mène tout droit.
- **Nouvelles PR** : #814 C3 (rouge R3 ; la sécurité de la lecture est saine ; la cause du CORS reste à prouver), #815
  FLUIDITÉ-0 (rouge B4 : la phrase dépasse 800 px à 1440), #816 FERMETURE-15 (relu, conforme, CI en cours).

## 04/12 00 h 20 UTC

- #816 2bf6caf3 : « Flutter (web) » rouge = agrégat du lot 5 (pluriel arabe `compteTitre`), déjà dans la reprise (point 9). Rien envoyé.
- #814 fa6e6b64 : « Migrations applicables » rouge, réel. `message_images_octets_debit(integer)` (VOLATILE, authenticated) absente de la liste blanche AF-LB. Droit authenticated justifié (appel avec le jeton de l'utilisateur, garde uid, quota propre). Correctif proposé au pilote : une ligne commentée dans `scenarios_af_liste_blanche_volatiles.sql`. Signalé : `scenarios_c3_photos_octets_debit.sql` absent de `ci.yml` (accord du directeur nécessaire). Migration : 0 DELETE/DROP/TRUNCATE.

## 04/12 00 h 25 UTC (tour programmé)

- Nouvelles PR : #818 (CHARGEMENT-CODE-1) et #819 (FLUIDITE-1), abonnement fait.
- #818 f34d44eb : sur le web, une `ClientException` (refus CORS d'un 403) est encore rangée en « réseau », c'est-à-dire K-59 que le lot veut corriger ; proposé : `inconnue` sous `kIsWeb`. `_relue` ne se remet jamais à faux. 511 (portail captif) vaut réseau.
- #819 a7a8e19b : le rebond ne corrige pas la vitesse de lancer (la PR le dit elle-même) ; écart Material 3 (étirement) ; pavé tactile au bureau ; rebond malgré « réduire les animations ». Arbitrages proposés au pilote.
- #810 ce051c30 : la description de la PR est le texte « @/tmp/…/pr.md », sans contenu. Code de la reprise conforme. J'avais signalé à tort une fuite de `GardeFermeture.suivi` entre tests : rectifié auprès du pilote (`remettre()` passe par `_poser`).
- #815 b9ff19d3 : titre de `SettingRow` borné (B4), conforme.
- 00 h 30 : #818 f34d44eb, CI rouge réelle (lots 2 et 5). (a) `service_coran.dart:334` relance aussi EchecLivre(inconnue), contre sa propre doc → garde `when motif != inconnue`. (b) `SocketException` brute rangée `inconnue` → import conditionnel `estCoupure`. (c) arabe : 7 `{page}` non isolés dans `tc.coran.echecPage`. Envoyé au pilote. Arbitrages du pilote reçus : #818 web `inconnue` sauf hors ligne ; #819 PageView gardent leur butée, bureau et mouvement réduit sans rebond, PR présentée comme étape ; #810 description remplacée par un commentaire de l'agent (garde-fou du PATCH).
- 00 h 50 : #816 e5520f66 (reprise 10, 3, 5, 6, 8, 9). Aucune CI n'a tourné sur cette tête (0 run). Défauts : (1) tout 403 sans motif tenu pour définitif → sortie forcée possible en plein cours, proposé : liste blanche tirée de `MOTIFS_SALLE` ; (2) `coupure_a` servi mais lu par aucun écran ; (3) points 1, 4 et 7 de la revue du pilote non cités. Migration : rejouable, 0 DELETE/DROP/TRUNCATE, `v_seance` et `v_grace` vérifiés ; scénario absent de ci.yml, rejeu local recommandé avant installation.
- 00 h 55 : CI non déclenchée sur #816 e5520f66 et #813 dca8ab29 (0 run ; seul Supabase Preview, ignoré). #813 : retouche de la migration (`entrer_observation` rend `ouverture_utc`) conforme (variables existantes, F86 recalculé, 0 DELETE/DROP/TRUNCATE) ; scénario C1 hors ci.yml. Nouvelle PR #821 (fluidite-2), abonnement fait. #817 (doc) fusionnée dans main par le compte du directeur, hors lots.
- 00 h 48 : erreur de ma part, corrigée auprès du pilote. La CI « non déclenchée » était en retard (file d'attente des runners, 5 runs en parallèle) : le run de #816 e5520f66 a été créé à 00:46:46. #813 dca8ab29 et #819 5352e9d8 : toujours sans run à 00:48, on attend 20 min avant de parler de blocage. #819 5352e9d8 : reprise conforme aux arbitrages (Android seul, pas de rebond sous mouvement réduit ni sur les défilements paginés, repli plafonné non branché, trace des lancers bornée à 8000).
- 00 h 53 : #818 f8c671ca, les 4 causes rouges et mes 3 points sont corrigés (code relu ; CI pas encore lancée). #816 786998b6 : liste blanche des 403 (9 motifs), coupure servie lue par l'écran, sortie locale sur l'heure du serveur (+5 s), capacité `peutModerer` : conformes ; CI pas encore lancée ; preuve SQL locale toujours due avant installation.

## 04/12 00 h 58 UTC (tour programmé)

- 22 PR ouvertes ; pas de nouvelle PR au-delà de #821.
- #821 e62a9e15 (FLUIDITE-2) : le commentaire attribue à DECISION-DEFILEMENT une exception pour les feuilles modales que le texte ne contient pas ; le mode `hauteurPleine` (Expanded sous un en-tête fixe) demande un arbitrage écrit du pilote. `AnimatedPadding` du clavier aussi sur natif (double amorti) : proposé `kIsWeb` seul. Le reste est conforme (pas de carte étirée au bureau, mouvement réduit, R3).
- 01 h 10 : #821 lot 2 rouge réel (`calendrier_page_test` : `calendrier-enregistrer` introuvable après « Modifier », lié à la feuille commune) ; #816 e5520f66 « rouge » = annulation. #816 f14ad8e4 : **grave**, la règle « aucun jeton dans la dernière seconde » est retirée ; `ttl_seconds` arrondi à 0, et `livekit-server-sdk@2.13.1` fait `options.ttl || '6h'` (vérifié dans le paquet), d'où un jeton de 6 h qui recrée la salle après la coupure. Proposé : refus en base sous 1 s, plus une garde `ttl >= 1` dans `signerJeton` ; intervalle semi-ouvert [ouverture, coupure[ pour C1 F4. #810 : zone sûre retirée (pied à 24 px sur iPhone PWA), proposé une réserve commune.
- 01 h 25 : #816 2926ad29, serveur conforme (refus sous 1 s, `floor`, porte en `>=` dans 4 fonctions, `JetonSansDuree` dans `signerJeton`, tâche bornée à la séance, 0 DELETE/DROP/TRUNCATE) ; arbitrages client encore absents ; CI pas encore lancée. #810 dbb0021e : zone sûre `max(24, zone + 8)` des deux côtés, mesure partagée par `window.rewayahZoneSureBas`, conforme. #814 d201bc06 : seau à fuite conforme ; prod vérifiée par le pilote (rien d'installé). #819 lot 4 rouge : `debugPrint` au lieu de `journalDev`.

## 04/12 01 h 30 UTC (tour programmé)

- Pas de nouvelle PR. Vertes sur la tête actuelle : #818 f8c671ca, #813 dca8ab29. Rouges annulées (têtes remplacées) : #816 e5520f66, 786998b6 et f14ad8e4 ; #810 8c0a9495.
- #819 97b960b8 : butée élastique posée sur le seul `PageShell`, lancer de Clamping gardé, conforme. Mais la trace des lancers est réservée au debug : la mesure promise sur le téléphone du directeur (build release) est impossible. Signalé au pilote avec deux pistes.
- 01 h 37 : #820 (autre session) fusionnée dans main à 01:35 ; #818 et #816 en conflit sur `strings.g.dart` et `tool/libelles_sources.json` (mécanique : fusionner main, relancer slang). #814 d201bc06 lot 0 rouge : espace ordinaire avant « : » dans `com.messages.images.refus.limiteLecture` (U+00A0 attendu). Pilote : la trace des lancers de #819 reste réservée au debug, promesse au directeur retirée.
- 02 h 00 : cascade de conflits. #818 a fusionné main (f25ace85), puis #827 est entrée dans main et #818 est de nouveau en conflit sur `strings.g.dart` (ligne « Strings: N » de l'en-tête slang). Proposé : `statistics: false` dans `slang.yaml`, option vérifiée dans slang 4.19.1 (`raw_config_builder.dart:114`), en petite PR fusionnée en premier. #821 ec9e11a3 : reprise conforme (arbitrage cité, clavier animé sur le web seul, calendrier : `AnimatedSize` rognait le formulaire et le toucher fermait la boîte). #819 97b960b8 lot 1 rouge : position de retour 180 au lieu de 181,54 (be_liste_test). #814 lots 0 et 1 rouges : espace ordinaire avant « : ».

## 04/12 02 h 02 UTC (tour programmé)

- #828 (slang `statistics: false`) relue : conforme, rien ne lit la ligne retirée ; abonnement fait. #816 e9b67a84 a fusionné main : les 4 migrations apportées (CL-SANS-PROF, HORAIRES-MINUTES) ne touchent aucune fonction retouchée par ancre.
- Contre main e8804446 : #812 et #805 sans conflit ; #813, #815, #818 et #816 en conflit sur `strings.g.dart` seul (réglé par #828) ; #810 verte mais en conflit. Rouges : #819 (lot 1), #814 (lots 0 et 1).
- 02 h 33 : #824 (drapeaux, autre lot) fusionnée dans main avant #828. #828 elle-même en conflit sur `strings.g.dart`. Les `strings_*.g.dart` par langue entrent aussi en conflit (#818, #816, #815, #814, #810, #805) ; #812 et #805 ne sont plus prêtes. #821 : vrai conflit sur `presentation_familles_page.dart`. Nouvelle PR #829 (avatar sans cercle vide) : `gaplessPlayback` peut montrer la photo d'une autre personne quand un emplacement de liste change de personne ; proposé une clé par identité. #816 : E (avertissement en temps réel) et J (cloche une fois, rechargement compris) conformes ; le bandeau sous l'en-tête reste à faire. #814 ff867189 : U+00A0 corrigé, heure lue après le verrou.

## 04/12 02 h 34 UTC (tour programmé)

- Pas de nouvelle PR au-delà de #829. #828, #812 et #805 ont refusionné main (0fcd7a19) : sans conflit, CI en cours. #828 ne touche toujours que `slang.yaml` et l'en-tête (+4/−3). #819 5a0c200f verte : la position transitoire venait du ressort, désormais critique et plus ferme.

## 04/12 03 h 05 UTC (tour programmé)

- Pas de nouvelle PR. #828 verte et sans conflit, mais pas encore fusionnée. #812 verte et sans conflit. #829 c83deceb : la clé par objet photo (URL sans signature) règle le risque d'un autre visage. #818 1e6b4dd8 : « 604 » écrit en dur. #821 1b2e4617 : main (#824) fusionnée correctement (pays de résidence seul, feuille en hauteur pleine). #816 11c13fb1 : D, bandeau sous l'en-tête et le chrono (`zone_protegee.dart`, test de position), donc les 4 arbitrages côté client sont présents ; sans conflit ; CI en attente.

## 04/12 03 h 36 UTC (tour programmé)

- Pas de nouvelle PR. Fusions d'autres sessions dans main : #831 (03:08), puis #822 (03:32), toujours avant #828. Dix PR de lots en conflit (`strings.g.dart`, `libelles_sources.json`, pour certaines les `strings_*.g.dart`), dont #828, #812 et #805. Signalé au pilote : #828 doit passer en premier, et `libelles_sources.json` devient un conflit systématique.
- Registre tenu par le pilote seul (règle adoptée à 03:12). #797 et #829 l'appliquent ; #814 7070fee3 modifie encore le registre (signalé).
- #813 25dba3c0, lot 4 rouge : `verifier_revue`, deux boutons pleins à `avant_salle.dart:553`. #816 11c13fb1 verte, mais la revue finale du pilote a trouvé 2 défauts importants (salle réduite démontée, scénario hors ci.yml) : reprise en cours.
- Prêtes sans conflit à 03:36 : #797, #829 (CI à confirmer), #819, #821.

## #813 lot 5 (tête 25dba3c0)

- Le test etat_sans_donnees_test.dart:232 refuse `avantSalle.tu.horsLigne`.
- Cause : la variante tutoyée, ajoutée par f45471906, est absente de `_permises`.
- Correctif proposé au pilote : ajouter cette clé à `_permises` et un test de la forme tutoyée.

## 03:50 : #818, puis proposition sur libelles_sources.json

- #818, tête 1f78724c : aucune CI Flutter n'a tourné, la PR est en conflit avec main. Signalé au pilote.
- libelles_sources.json : chaque lot ajoute ses clés en fin de fichier, d'où un conflit à chaque fois.
- Simulation, toutes versions triées : 0 conflit pour #818, #813, #816, #814 et #810.
- Proposé au pilote : outil de tri des lignes brutes, un test du tri, une PR dédiée après #828.

## 03:55 : prototype trier.py (adopté, ORCHESTRATION 72fbd051), à transposer en tool/trier_libelles_sources.dart

- Usage : `python3 -I trier.py entree.json sortie.json`.
- Il trie les lignes brutes par clé décodée, sans réencoder le JSON.

```python
import json,sys
s=open(sys.argv[1]).read(); L=s.split('\n')
body=[l.rstrip(',') for l in L[1:-2] if l.strip()]
body.sort(key=lambda l: json.loads('{'+l+'}').popitem()[0])
open(sys.argv[2],'w').write('{\n'+',\n'.join(body)+'\n}\n')
```

- Vérifié sur main b2c4aeed : 12 634 clés, contenu identique après tri.
- Vérifié sur #818, #813, #816, #814 et #810, en fusionnant base, main et la PR toutes triées : 0 conflit.
- #795, tête dff8a616, « Flutter (web) » rouge : les lots ont été annulés par une tête plus récente, ce n'est pas un échec réel.
- #816, tête b90259dc :
  - Défaut 1 (salle réduite) corrigé dans la structure : le pilote de la fin de séance vit avec SeanceVivante.
  - Défaut 2 (ci.yml) toujours ouvert.
  - Détail signalé : catchError manquant dans _sonner.
  - Aucune CI Flutter : la PR est en conflit avec main.

## Tour de 04:07

- Aucune nouvelle PR. main est toujours b2c4aeed, #828 n'est pas encore fusionnée.
- #828 (1fd0f122) : CI verte, PR clean. Signalée prête au pilote, qui garde #828 en premier.
- #812 (f5492f5a) et #805 (735d632e) : CI verte, PR clean. Toutes deux entreront en conflit avec #828 sur strings.g.dart : un rafraîchissement sera à faire après #828.
- #829 (3467100f) et #821 (c11e3d69) : remises sur main. CI en cours pour #829 ; #821 est verte mais sur une base ancienne.
- #816 (3a35de83) :
  - la cloche qui lève une exception est corrigée ;
  - point 8 relu, aucun effet sur la paie ni sur la présence ;
  - 0 DELETE, DROP ou TRUNCATE dans la migration ;
  - scenarios_fermeture_15 toujours absent de ci.yml.
- #818 (e3cff431) : main fusionnée, CI en cours.
- Prochain tour à 04:39 (trig_014sy6Akbtq7ToiMceiYxPWG).

## 04:10 à 04:33

- 04:09 : #823 est fusionnée dans main (a732a86b) par une autre session. Les conflits sur strings.g.dart et libelles_sources.json reviennent sur 9 PR, et #795 a un conflit sur le registre. Signalé au pilote.
- #816, tête 50d6d626 : CI verte sur main a732a86b. Restent l'ajout du scénario à ci.yml (directeur), le rafraîchissement après #828 et la migration à installer.
- #814, tête a076e997 : lot 5 rouge. Deux clés com.messages.images.* disent « vérifiez la connexion ». Correctif proposé au pilote : reformuler les deux textes.
- #828, tête b25f31ec : CI verte (11 succès, 2 sautées), PR clean sur a732a86b. Le garde-fou de l'environnement du pilote a refusé la fusion ; le pilote demande au directeur de la fusionner. L'adjoint ne fusionne pas.

## Tour de 04:39

- Aucune nouvelle PR. main est toujours a732a86b. #828 n'est pas fusionnée : le directeur l'a passée en « prête à relire », et la relecture de Codex a échoué faute de quota.
- #813, tête 51829580 : main a732a86b fusionnée. La cause du lot 5 est corrigée (`avantSalle.tu.horsLigne` ajoutée à `_permises`). Pour le lot 4, le code commente « un seul bouton plein » (K-56). CI en cours.
- #821, tête 6d6bbd36 : CI verte sur la base b2c4aeed, pas sur a732a86b. Signalé au pilote.
- #795, tête 5309aa83 : le registre a été corrigé sur #829 (« verte sur b2c4aeed, pas sur a732a86b »), après mon signalement.
- Prochain tour à 05:10.

- 04:39:30 : #828 fusionnée dans main (2176cfa6), vérifiée sur main (statistics: false, plus de ligne « Strings: »). Le pilote a été prévenu, avec la liste des conflits restants.

- 04:42 : le pilote rapporte une délégation du directeur (04:45, ORCHESTRATION 1bf07613). Il fusionnera lui-même une PR quand sa CI est verte sur le main du moment et que sa revue finale ne garde aucun défaut important. L adjoint continue de signaler chaque PR verte et clean, en précisant le main sur lequel la CI a tourné. Non vérifié par l adjoint : le message du directeur ne m est parvenu que par le pilote.

## Tour de 05:10

- main est 6ca6ddeb : #828 a été fusionnée à 04:39, et #832 (docs, fusionnée par une autre session) à 04:47.
- Nouvelle PR #833 (tri de libelles_sources.json), abonnement fait. Vérifiée en local contre main 6ca6ddeb :
  - 12 680 clés de part et d'autre ;
  - 0 ajoutée, 0 retirée, 0 valeur changée ;
  - clés triées ;
  - lignes brutes identiques, sans réencodage.
  CI en file.
- #804 (65ed8b8c) : CI verte (11 succès, 2 sautées), PR clean, contient le code de main. Signalée au pilote.
- Les autres PR rafraîchies (#805, #810, #812, #813, #814, #815, #816, #818, #819, #821, #829) ont leur CI en cours.
- Prochain tour à 05:41.

## 05:28 : état transmis par le pilote

- Vertes et clean sur le code de main, signalées par l'adjoint : #804, #805, #810, #814, #816, #818.
- #814 n'est pas prête : la revue finale a trouvé 4 défauts importants. Une CI verte n'est donc pas une preuve.
- #816 : 3 points restent en cours, puis une revue finale portera sur la tête finale.
- #818 : revue finale en cours.
- #810 : revue finale lancée sur 833774c5.
- Les fusions restent bloquées par les droits de la session du pilote, malgré la délégation du directeur. Le directeur est informé.

## Tour de 05:42

- main est toujours 6ca6ddeb. Aucune nouvelle PR, aucune fusion depuis 04:47.
- Vertes et clean (CI sur le code de 2176cfa6 ou sur 6ca6ddeb) : #804, #805, #810, #812, #813, #815, #816, #819, #821, #829, #833.
  - #814 est verte aussi, mais exclue : 4 défauts importants relevés par la revue du pilote.
  - Une CI verte n'est pas une preuve de fusion : chaque PR attend sa revue finale.
- #833 (tri) : verte, garde R3 réglée (consigne déplacée au CLAUDE.md racine). Conseillé : la fusionner avant les PR qui touchent libelles_sources.json.
- #818 : nouvelle tête 969183f6, CI en cours.
- Fusions toujours bloquées par les droits de la session du pilote.
- Prochain tour à 06:13.

## Tour de 06:14 : vide (1/3)

- main est toujours 6ca6ddeb. Aucune nouvelle tête depuis 05:42, aucune nouvelle PR.
- #818 (969183f6) est verte et clean, signalée au pilote à 05:50.
- Aucune fusion : les droits de la session du pilote les bloquent toujours.

## 06:35 : #804, voyant de la caméra

- Tête 6e068f1e : CI verte, PR clean, contient main 6ca6ddeb.
- Point signalé : à la coupure automatique, la caméra continue de filmer (stopCameraCaptureOnMute: false), donc son voyant reste allumé.
- Le pilote a retenu deux règles et les a confiées à l'agent :
  - l'écran dit « l'image n'est pas envoyée », jamais « caméra éteinte » ;
  - une coupure automatique de plus de 2 min arrête la capture, avec tests et contre-épreuves.
- Le décompte des tours vides repart à 0.

## Tour de 06:48 (non vide)

- main est toujours 6ca6ddeb.
- Nouvelles têtes vertes et clean, signalées au pilote :
  - #804 (6e068f1e). Point voyant de la caméra retenu par le pilote : limite de 2 min, texte « l'image n'est pas envoyée ».
  - #815 (08934667), #821 (f3435119), #819 (80283a68), #818 (969183f6).
- #810 (11dc581f) : CI en cours.
- #814 (1081b4ab), qui corrige les défauts de la revue : CI en cours. Relue côté serveur :
  - nouvelle RPC message_image_abandonner_contenu_refuse : SECURITY DEFINER, search_path vide, REVOKE à PUBLIC, anon et authenticated, GRANT au seul service_role, agent_ro révoqué ;
  - l'UPDATE est restreint à l'auteur tiré du jeton et à l'état en_attente ;
  - l'échec du débit renvoie maintenant la vraie cause (refusBase), jamais « stockage indisponible » ;
  - 0 DELETE, DROP ou TRUNCATE.
- Prochain tour à 07:19.

## Tour de 07:20 (non vide)

- main est toujours 6ca6ddeb. Aucune nouvelle PR. Fusions toujours bloquées.
- #814 (1081b4ab), après correction des 7 points : CI verte, PR clean, relue côté serveur et signalée.
- #816 (72ed8e09), arbitrage de 05:20 a, b, c : CI verte, PR clean, signalée. scenarios_fermeture_15 toujours hors de ci.yml.
- #804 (2a62d087), règles du voyant de la caméra : CI en cours.
- #810 (e4f644e5) : CI en cours.
- #813 (ea9ec9d3) : lot 0 rouge, salle_test.dart:1977, bouton « Rejoindre » introuvable.
  - Cause probable : avant_salle compare ancre.a(DateTime.now réel), et tester.pump n'avance pas l'horloge réelle.
  - Correctif proposé au pilote : surcharger horlogeAppareilProvider dans le test.
- Prochain tour à 07:51.

## Tour de 07:52 (non vide)

- main est toujours 6ca6ddeb. Aucune nouvelle PR.
- Vertes et clean, signalées au pilote :
  - #810 (e4f644e5) ;
  - #804 (2a62d087), règles du voyant de la caméra et revue ;
  - #819 (b2079601), plafond de lancer 4000 px/s, à valider sur une longue liste. Depuis, nouvelle tête 98e5096a (ScrollConfiguration autour de PageShell), CI en cours.
- #813 (0dec9021) :
  - lots 0 et 1 verts : le correctif de l'horloge pilotée est prouvé ;
  - lot 3 rouge : espace sécable avant « ; » et « : » dans 3 clés avantSalle.
- Erreur de l'adjoint, corrigée auprès du pilote : j'avais affirmé « lot 0 vert » avant de le vérifier.
- Prochain tour à 08:23.

## 07:54 : bilan des revues finales du pilote

Défauts confirmés et renvoyés aux agents. Une CI verte ne prouvait donc pas la qualité.
- #804 : 8 défauts, dont la caméra rouverte sans geste après l'arrêt de 2 min, et « Image non envoyée » jamais affiché sur les documents nommés.
- #810 : 11 défauts, dont un code PKCE retiré avant l'échange, et une mise à jour différée qui peut effacer une saisie.
- #816 : 11 défauts. #814 : 8 défauts. #821 : 6 défauts.
- #819 : revue de b2079601 renvoyée. À signaler : 98e5096a quand sa CI sera verte.
- #813 : à signaler dès que la CI sera verte après les U+00A0.

Règle du pilote : un lot n'est vert qu'une fois tous ses jobs terminés et vérifiés par l'adjoint.

## 04/12 08:13Z
- #819 98e5096a : 13 contrôles terminés, tous verts (Vercel/Supabase Preview skipped), clean, sur main 6ca6ddeb (0 retard). Signalé au pilote.
- #813 b8392267 (U+00A0) : 6 lots de tests en cours ; le reste vert. À signaler une fois terminé.

## 04/12 08:25Z (tour)
- main inchangé (6ca6ddeb). Aucune nouvelle PR.
- #813 b8392267 : lot 1 encore en cours, le reste vert.
- #821 nouvelle tête 82a04da9 (vue basse au clavier, en-tête réduit au champ, boîte du bureau à la taille du contenu) : 0 DELETE/DROP/TRUNCATE ; CI à attendre.

- 08:26Z : #813 b8392267 : 13 contrôles terminés et verts, clean, sur main 6ca6ddeb ; U+00A0 vérifiées. Signalé au pilote.

- 08:38Z : #821 82a04da9 : 13 contrôles terminés et verts, clean, sur main 6ca6ddeb ; aucune migration. Signalé au pilote.

- 08:50Z : #810 nouvelle tête 246aeb34 (seconde reprise) : lot 3 ROUGE, 2 échecs dans logo_coquilles_test.dart:455 (phrase à 92/110 au lieu de 24/42 ; test resté sur l ancienne mise en page après suiteDessous dans scene_pleine.dart). Signalé au pilote avec un correctif. Lots 0, 1, 2 et 4 en cours.

- 08:52Z : #804 bacc6b0c (revue finale caméra) : 13 contrôles terminés et verts, clean, sur main 6ca6ddeb, aucune migration. Relecture des points 1, 5 et 6 sans défaut trouvé. Signalé au pilote.

- 08:50Z : #829 fusionnée (main 64935f21). merge-tree : aucun conflit sur les 23 PR ouvertes. Les CI vertes signalées (#819, #813, #821, #804) ont tourné sur 6ca6ddeb : 1 commit de code de retard. Signalé au pilote.

- 08:55Z : #833 fusionnée (main d7d54016). 9 PR en conflit sur tool/libelles_sources.json seulement : #804, #805, #810, #812, #813, #814, #815, #816, #818. La recette --union de CLAUDE.md : 0 collision, mais elle laisse orphelines les clés supprimées par #818 (1) et #805 (5). Signalé au pilote (nombre corrigé de 10 à 9).

- 08:54Z : règle du pilote (08:52) : avant toute fusion, la branche est mise à jour avec le main du moment, puis CI verte vérifiée job par job ; recette de conflit : strings*.g.dart = main puis slang, libelles = main puis --union, REGISTRE-LOTS = main. #805 sortie du brouillon mais « dirty », 15 commits de retard (base 2176cfa6) : rappel de mise à jour envoyé au pilote.

- 08:55Z : #818 7e683033 : 13 contrôles verts sur 6ca6ddeb, mais « dirty », 14 commits de retard : rappel de mise à jour envoyé (plus la clé orpheline à retirer).

- 08:53Z : pilote : proposition sur les clés supprimées adoptée et transmise aux agents (#805, #812, #815 ; #818) ; #804, #810, #813, #814, #816 mis à jour au push de leur reprise ; aucun lien au directeur avant ma vérification sur d7d54016. Le directeur attend la mise à jour de #805.

- 08:57Z : #814 3683ab31 = revue adverse finale 2 (177f808d) + fusion de main d7d54016 ; clean, 0 retard. Migration : 0 DELETE/DROP/TRUNCATE ; poser_abandon limité à l auteur (FOR UPDATE, search_path vide, authenticated) ; abandonner_contenu_refuse réservé à service_role ; purge_lire et purge_marquer gardent leurs droits (CREATE OR REPLACE ; service_role seul depuis 20261129100200). CI en cours.
- #815 et #812 sorties du brouillon, « dirty » : signalé.

- 08:58Z : #819 827a1781 : 13 contrôles verts, clean, mais 14 commits de retard (CI lancée 08:28) : rappel de mise à jour. #814 177f808d : Flutter (web) en échec = lot 1 annulé par la tête suivante, pas un vrai échec.

## 04/12 08:58Z (tour)
- main d7d54016. #818 nouvelle tête 106682ed : à jour avec main (0 retard), clé orpheline retirée, libelles trié ; CI en cours. #814 3683ab31 : CI en cours.

- 09:23Z : #814 3683ab31 et #818 106682ed : 13 contrôles terminés et verts, clean, à jour avec d7d54016 (CI sur ce main). Signalées prêtes au pilote ; #814 a une migration à installer après fusion.
- #810 246aeb34 : CI finie, seul le lot 3 est rouge (déjà signalé) ; correction du test et mise à jour avec main dans le même push.

- 09:25Z : #816 a42f79ea (revue finale 1 à 11 + fusion de d7d54016) : 13 contrôles verts, clean, 0 retard. Migration : 0 DELETE/DROP/TRUNCATE, motif_refus_salle à now()+1s (point 9) avec garde. Signalée prête ; migration à installer après fusion.

- 09:27Z : #805 9f01c3dc : 13 contrôles verts, clean, à jour avec d7d54016. libelles vérifié (5 suppressions retirées, ajouts présents, rien de main perdu, trié). Signalée prête.

## 04/12 09:28Z (tour)
- main d7d54016. Prêtes signalées : #805, #814, #816, #818. Mises à jour avec main, CI en cours : #804 679b2d0e, #812 6e04ec86, #813 4f5860e4, #819 f76c1ced. Restent : #810 (dirty, et lot 3), #815 (dirty), #821 (14 de retard).

- 09:44Z : #804 679b2d0e (777cdbc4 + fusion de d7d54016) : 13 contrôles verts, clean, 0 retard, libelles trié. Signalée prête. #812, #813 et #819 : un lot encore en cours chacune.

- 09:47Z : #813 4f5860e4 (26696606, f19a8e66 + fusion de d7d54016) : 13 contrôles verts, clean, 0 retard ; migration : commentaire seul ; typographie avantSalle juste. Signalée prête.

- 09:48Z : #819 f76c1ced (827a1781 + fusion de d7d54016) : 13 contrôles verts, clean, 0 retard. Signalée prête.

- 09:52Z : #830 fusionnée (main 77f59f6e). Les 7 prêtes ont 1 commit de retard. Conflits i18n (*.i18n.json, strings_*.g.dart, ar_domaines_test) pour #804, #805, #810, #813 : deux ajouts au même endroit, garder les deux, slang. Sans conflit : #814, #816, #818, #819 (merge simple). Proposé au pilote : fusions en série, ou dérogation à arbitrer.

- 09:54Z : NOUVELLE RÈGLE (directeur via pilote) : « il faut livrer » ; une PR est livrable dès qu elle est sans conflit et que sa CI est entièrement verte ; un retard sans conflit est accepté ; plus de revue adverse. Livrables : #812 6e04ec86, #816 a42f79ea, #818 106682ed, #819 f76c1ced. CI en cours : #814 2625247e, #815 6e0b94c6, #821 4fcaae11. En conflit i18n : #804, #805, #810, #813.

- 09:57Z : livrables aussi : #821 4fcaae11, #815 6e0b94c6 (13 contrôles verts, clean, 1 de retard sans conflit). Reste en CI : #814 2625247e.

- 10:05Z : #814 2625247e (revue finale 3) livrable : 13 contrôles verts, clean. Livrables : #812, #814, #815, #816, #818, #819, #821. En conflit i18n : #804, #805, #810, #813 (CI verte pour chacune).

- 10:12Z : #819 fusionnée (main e1abc23a). merge-tree : aucun conflit sur les 21 PR ouvertes. Nouvelles têtes avec la résolution i18n, CI en cours : #804 800140d0, #805 728fd917, #810 23e81f27, #813 bc978834 (GitHub affiche encore « dirty » pour #805 et #810, sans doute pendant son recalcul ; merge-tree local : sans conflit).

- 10:14Z : #812 fusionnée (main 6fb00eb6). Conflits strings_*.g.dart pour #805, #810, #814 (et RETOURS-TERRAIN), #815, #816, #818 : recette main puis slang. Livrable sans conflit : #821. CI en cours sans conflit : #804, #813. Signalé.

- 10:15Z : #821 fusionnée (main e1695957). Aucun conflit nouveau : mêmes conflits strings_*.g.dart pour #805, #810, #814, #815, #816, #818 ; #804 et #813 sans conflit, CI en cours.

- 10:15Z : décision du pilote : PR groupée claude/jolly-turing-urmofs-livraison-04-12 depuis main après #821, reprenant #816 a42f79ea, #818 106682ed, #815 6e0b94c6, #814 2625247e, #805 728fd917, #813 bc978834, #804 800140d0, slang régénéré une fois, une seule CI ; #810 suivra seule. À vérifier : présence exacte de chaque tête, CI job par job.

- 10:28Z : #813 bc978834 et #804 800140d0 : 13 contrôles verts, clean avec e1695957 (livrables seules). PR groupée pas encore ouverte.

## 04/12 10:32Z (tour)
- main e1695957. #814 nouvelle tête ad1c3433 (fusion de 77f59f6e), toujours en conflit .g.dart et RETOURS-TERRAIN avec e1695957. Nouvelle PR #834 (docs : CLAUDE.md et LOTS-MAQUETTES-SUITE), sans conflit. PR groupée pas encore ouverte. Signalé au pilote.

## 04/12 11:05Z (tour)
- PR groupée #835 64976ae8 : les 7 têtes prévues et main e1695957 y sont (merge-base) ; clean ; 13 contrôles verts. LIVRABLE, signalée. Les têtes de #814 postérieures à 2625247e ne sont que des fusions de main. Migrations à installer après fusion : 20261210211000, 20261210212000, 20261210215000.
- #834 402c453e (docs) : clean, 11 success, 1 skipped : livrable. #810 23e81f27 : verte mais dirty.

## 04/12 20:59Z (tour de 11:36 livré avec 9 h de retard)
- main inchangé (e1695957). #835 et #834 toujours clean et vertes, non fusionnées. Avis de conflit reçus pour #805, #810, #815, #816, #818 : déjà connus (ces lots passent par #835, sauf #810). Tour vide n° 1.

- 21:08Z : #835 fusionnée (main 06fc3335) ; #804, #805, #813, #815, #816, #818 fermées comme fusionnées ; #814 reste ouverte (tête 43a6ef75 hors de #835), à fermer. Migrations à installer : 20261210211000, 20261210212000, 20261210215000 (rappelé au pilote). Déploiement de main en file. #834 sans conflit ; #810 en conflit (i18n, .g.dart, ar_domaines_test, app_delais.dart).

- 21:09Z : #806 (C7, brouillon, rien depuis le 03/12 23:28) en conflit avec 06fc3335 sur test/features/salle_test.dart. À signaler avec le résultat du déploiement.

- 21:09Z : #834 (docs) fusionnée.

- 21:10Z : #795 (plan d orchestration, brouillon) en conflit avec main sur CLAUDE.md (modifié par #834). À signaler avec le déploiement.

- 21:24Z : déploiement de 06fc3335 : Vercel success (21:14Z), Edge Functions success ; Supabase Preview failure ancienne (« Remote migration versions not found », déjà sur e1695957 et 6fb00eb6). main est maintenant 4217ea8f (#834, #837). Migrations non confirmées : rappel envoyé. En conflit : #810, #806, #795, #814 (à fermer).

- 21:24Z (pilote) : 4 migrations installées et vérifiées en production : c1_salle_ouvre_5_minutes_avant, c3_photos_octets_debit, c4_guide_lectures (#805 : je l avais omise dans ma liste de 3), fermeture_15_toutes_salles. Le pilote fusionne désormais lui-même tout lot vert sans conflit. #814 : fermeture demandée au directeur. #810 et les suites de #816 et #818 en cours chez un agent.

## 04/12 21:32Z (tour)
- main 4217ea8f (#837 docs). Nouvelles PR : #836 (suite FERMETURE-15, touche des fonctions Edge : fermeture_salle.ts, livekit.ts, livekit-webhook ; 0 DELETE/DROP/TRUNCATE) et #838 (suite CHARGEMENT-CODE-1, sans supabase). #810 nouvelle tête 4da5b025. Les trois : CI en cours, sans conflit.

- 21:43Z : #838 eb63d78e : lot 2 ROUGE, 1 échec (service_coran_livres_test.dart:144, MissingPluginException connectivity) : pageMushafProvider lit maintenant le relais réseau (moteur_mushaf.dart:158 et 335), et le test n a pas d override de serviceReseauProvider. Correctif proposé au pilote.

- 21:45Z : #836 31bb991a LIVRABLE (clean, 13 contrôles verts) ; fonctions Edge (livekit-webhook : room_started après coupure, deleteRoom) relues. Signalée.

- 21:46Z : #810 4da5b025 LIVRABLE (clean, 13 contrôles verts). Signalée.

- 21:46Z : #836 (7ea5a452) puis #810 fusionnées. Contrôle du déploiement programmé à 21:58Z.

- 21:59Z : 7ea5a452 (#836) : Edge Functions success (21:46Z), Vercel success (21:53Z). b9074f6d (#810) : Edge Functions success, Vercel en cours. Supabase Preview : ancienne failure. #838 : conflit .g.dart et lot 2 rouge.

- 22:04Z : b9074f6d (#810) : Vercel success (22:00Z). #838 nouvelle tête 02c78c6e, CI en cours.

- 22:21Z : #838 02c78c6e LIVRABLE (clean, 13 contrôles verts, lot 2 réparé). Signalée.

- 22:21Z : #838 fusionnée. Contrôle du déploiement programmé à 22:33Z.

## 04/12 22:36Z
- f32bb1d9 (#838) : Vercel success (22:28Z), Edge Functions success.
- #839 : description FAUSSE (« aucune migration ») ; contient 20261210218000_relance_inscriptions_04_12.sql, déjà installée en production (22:18Z), 11 courriels réels envoyés à 22:19Z. Rejouer est sans danger (cle_idempotence UNIQUE, ON CONFLICT DO NOTHING). Signalé au pilote.
- #840 : conflit .g.dart ; migration 20261210216000 sans DELETE/DROP/TRUNCATE. #841 : brouillon, sans supabase. Abonné aux trois.

- 22:53Z : #841 fusionnée (main 69054c6c) ; sa tête feb15328 avait ses 13 contrôles verts (11 success, 2 skipped). #839 et #840 sans conflit avec 69054c6c (#840 a donc réglé son conflit .g.dart).

- 22:54Z : #839 fusionnée avec sa description fausse (« aucune migration ») ; la migration 20261210218000 (relance de 11 courriels, déjà jouée) est dans main. Proposé de corriger la trace dans REGISTRE-LOTS.

- 23:03Z : #840 fusionnée (13 contrôles verts). Migration 20261210216000 À INSTALLER (relue : additive, gardes md5, mes_groupes_v garde security_barrier). Signalé.

- 23:04Z : 69054c6c (#841) : Vercel success (22:59Z), Edge success. 92f0b014 (#839) : Edge success. e1b248ce (#840) : Edge success, Vercel en cours.

- 23:08Z (pilote) : migration 20261210216000 (#840) installée en production vers 23:00Z et vérifiée (16 fonctions au md5 « après », mes_groupes_v c020cec3, 2 colonnes minute_local).

- 23:13Z : e1b248ce (#840) : Vercel success (23:11Z). #842 c9708bea (docs seulement) LIVRABLE. Signalé.

## 04/12 23:41Z (tour)
- main 4815f555 (#842 fusionnée, docs). #843 f538ec40 (brouillon) : nouvelle tête, CI en cours. Rien d autre. Tour vide n° 1.

- 23:59Z : #843 f538ec40 (brouillon) LIVRABLE (clean, 13 contrôles verts, ni supabase ni web/index). Signalée.

- 00:00Z : #843 fusionnée (Codex en échec, limite d usage). Contrôle du déploiement programmé à 00:10Z.

- 00:11Z : 9e90bc03 (#843) : Vercel success (00:08Z), Edge success. Nouvelle PR #844 (état final de la pause, docs seulement, brouillon) : suivie.

- 00:27Z : #844 (état final de la pause, docs) fusionnée.

## 05/12 00:28Z : fin de la surveillance active
- Pilote : tout ce qui était en cours est livré (#840 avec sa migration, #842, #843, #844 ; main cb26aa4b). Pause jusqu au jeudi 10/12 ou jusqu à l ordre « réactiver » du directeur : rien à lancer ni à fusionner.
- Tours de 30 min arrêtés (dernier tour programmé annulé). Restent ouvertes, hors pause, non suivies activement : #795, #797 à #802, #806, #808, #809, #811, #814 (à fermer, contenu livré par #835).
- Un événement GitHub ou un message du pilote me réveille.

## 11/12 02:15Z : cinq fusions par le compte du directeur

- 02:07–02:08Z : #798 (D3 salle), #802 (D4 mushaf), #799 (D2 enseignant), #801 (D1 famille), #800 (A1 audit) passées hors brouillon puis fusionnées. `main` = 1d0b26e3.
- Vérifié : 284 fichiers, tous sous `docs/current/`, ajouts seuls (aucune suppression). Aucune migration, rien sous `supabase/`, `.github/`, `pubspec`.
- CI des têtes : 11 réussis et 0 ou 1 ignoré, aucun échec.
- `main` 1d0b26e3 : Edge Functions réussi ; Migrations ignoré (manuel) ; Supabase Preview en échec, échec déjà connu (« Remote migration versions not found »). Aucune construction Vercel lancée : le filtre `paths` de flutter-deploy.yml exclut `docs/`. L'application en production n'a donc pas changé.
