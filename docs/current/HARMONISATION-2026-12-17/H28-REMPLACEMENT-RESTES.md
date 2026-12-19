# H28 : le remplacement, les derniers restes de H27 (19/12/2026)

Lot confié par le pilote le 19/12/2026 : les restes de H27 (`H27-REMPLACEMENT-BOUT.md`, §0) que H27-BIS n'a pas pris,
avec ses décisions du même jour (règle 8 : elles ne se redemandent pas).

| Point | Décision du pilote (19/12) | Où |
| :--- | :--- | :--- |
| 8 | Celui qui tient la séance et en sort plus que `salle.sorties.delai_secondes` relance un cycle à son nom, titulaire ou remplaçant, avec les règles de tout cycle | serveur |
| 9 | La direction peut désigner un remplaçant pendant une séance commencée, avant `remplacement.seance_non_tenue_minutes`, quand personne qui la tient n'est présent | serveur et écran de la direction |
| 10 | Une famille hors de la salle ne reçoit aucune notification nouvelle | compte rendu seulement, aucun code |
| 12 | Le remplaçant parti qui revient lit une phrase vraie : « Cette séance a été confiée à un autre enseignant pendant votre absence. » | serveur, jeton vidéo, application |
| 7 | Les pushes de remplacement et d'annulation en espagnol et en portugais (le peul garde le français) | fonction des pushes |
| ajout | `private.absence_fuseau` et `public.whatsapp_modeles_eleve` valident le fuseau par `app_private.fuseau_connu` (environ 300 ms la lecture de la vue des fuseaux en production) | serveur |

- Branche `claude/h28-remplacement-restes`. Le travail interrompu par erreur a été commis par le pilote (`8e9e727c7f`)
  puis repris. `origin/main` a été fusionné deux fois : après H27-BIS (#1042) et après H19-G (#1041). Seuls les
  fichiers de traduction générés étaient en conflit ; slang les a régénérés depuis les sources fusionnées.
- Production lue en lecture seule (projet `gggmtelinlpseweouyav`, 19/12). Rien n'y a été écrit, installé ni envoyé.

## 0. Ce qui est faux, bloqué ou non prouvé

1. **Rien n'est installé ni fusionné, rien n'est prouvé en production.** Les preuves sont locales (§3) : Postgres 16
   rejoué de zéro, tests Deno, tests Flutter, captures.
2. **Le scénario `scenarios_h28_remplacement_restes.sql` n'est pas dans `.github/workflows/ci.yml`**, que le garde-fou
   interdit : c'est au pilote de l'ajouter après `h27bis_choix_motif`. **`scenarios_fuseaux_connus.sql` n'y est pas
   non plus** : il échoue sur `main` aujourd'hui (deux fonctions lisaient encore la vue des fuseaux) et passe sur
   cette branche. Le pilote a dit qu'il l'ajouterait.
3. **Les fonctions Edge doivent être redéployées** pour le point 12 et pour le point 7 :
   - `create-room-token` : sans redéploiement, le motif `confiee_autre` n'est pas reconnu et le remplaçant parti lit
     le refus générique d'avant ;
   - `push-envoi` : sans redéploiement, les pushes restent en français pour l'espagnol et le portugais.

   `deploy.yml` les redéploie à la fusion dans `main`. L'ordre avec la migration ne casse rien : sans elle,
   `motif_refus_salle` ne rend jamais `confiee_autre`.
4. **Les préflights de H23 (`20261220300000`) et de H25 (`20261220700000`) attendent l'empreinte d'avant ce lot** pour
   `private.absence_fuseau` (`a5511e21…`). Cette empreinte est relue en production le 19/12 et ces deux lots sont
   installés : ils ne se rejouent pas après H28 et le rejeu complet passe. Rejouer à la main H23 ou H25 après H28
   s'arrêterait sur leur préflight. C'est voulu : le préflight protège contre un corps inattendu.
5. **Une famille peut recevoir deux fois « Un remplaçant arrive pour donner le cours » pour la même séance.**
   - Pourquoi : le déclencheur existant de `remplacements_seance` prévient la classe à chaque prise ou désignation
     après le début. C'est l'avis `remplacant_arrive`, en push au tuteur depuis H18.
   - Quand : après une première prise, un cycle de ce lot (point 8) ou une désignation de la direction (point 9) ajoute
     une prise. En production, chaque geste est sa propre transaction ; le scénario, joué en une seule transaction, ne
     le voit qu'une fois.
   - Décision : le point 10 interdit toute notification nouvelle, et ce lot n'en ajoute aucune. Ce double avis existait
     déjà quand un remplaçant automatique en suivait un autre (H27).
6. **R1, le remplaçant parti, lit encore « prise par moi » dans la liste des offres** tant que le titulaire tient la
   séance. C'est la règle A3-bis existante, que ce lot ne touche pas. En revanche, la salle lui dit la vérité (point 12).
7. **Le titulaire peut rentrer tant que personne n'est entré depuis la dernière prise** (A3-bis, inchangé). Rentré le
   premier, il tient la séance ; s'il ressort, le point 8 s'applique à lui.
8. **Le bouton de la direction s'affiche pendant toute la séance.** Le serveur refuse après
   `remplacement.seance_non_tenue_minutes` (30 en production) ou quand quelqu'un qui tient la séance est présent. La
   feuille dit alors pourquoi, en une phrase, et ne change rien (§1.2). Le choix de l'agent (règle 8) : l'écran ne
   recalcule pas une règle du serveur.
9. **Le texte générique des pushes et ses pluriels restent en français** pour l'espagnol et le portugais. Seuls les
   avis de remplacement et d'annulation (point 7) sont traduits ; un autre avis retombe sur le français, comme avant.
10. **La ligne de séance de la direction (`LigneSeanceDirection`) passe à la ligne au lieu de déborder.** C'est un
    composant partagé. À 320 px avec le texte agrandi deux fois, la pastille « En direct » et le menu débordaient de
    57 px : le test du point 9 l'a montré, une rangée à retour à la ligne (`Wrap`) le corrige. Les autres usages
    gardent une seule ligne quand la place suffit.
11. **`verifier_revue` sort en erreur (1 382 écarts hors socle), sans qu'aucun écart ne vienne de ce lot.** Aucun écart
    ne nomme une clé de ce lot ni un fichier touché, sauf deux lignes de `salle_page.dart` (6289 et 6298, micro et
    caméra) que ce lot ne touche pas. Le script ne fait pas partie des vérifications de `CLAUDE.md`.
12. **`scenarios_absence_periode.sql` échoue sur `main` comme sur cette branche, avec la même erreur.** Le scénario
    est hors `ci.yml`. L'erreur (ligne 96) est `conflicting key value violates exclusion constraint
    "sessions_no_teacher_overlap"` : ses données de départ se chevauchent. Elle vient d'avant ce lot. Les fonctions
    d'absence qui lisent le fuseau sont prouvées par les scénarios H23 et H25 (dans `ci.yml`, verts) et par la
    section F du scénario de ce lot.
13. **`scenarios_cy_s1.sql` a été rouge une fois dans le rejeu complet, puis vert.** Il a échoué pendant que la suite
    Flutter entière tournait en même temps sur la machine ; ses mesures de temps étaient alors trois fois plus lentes.
    Rejoué seul sur la même base, il est vert (14 cas sur 14), et vert aussi sur une autre base qui porte ce lot. Le
    rejeu complet n'a pas été refait sur une machine au repos : le pilote a demandé de finir.
14. **La suite Flutter complète n'est pas allée au bout avant la remise** : arrêtée à la demande du pilote, elle en
    était à 13 593 tests verts, 5 852 sautés et 0 rouge, après 55 minutes. Les dossiers touchés par ce lot sont verts
    en entier (§3.3).

## 1. La chaîne de chaque point (règle 2 : un seul corps)

### 1.1 Point 8 : celui qui tient la séance et la quitte relance le cycle à son nom

Le circuit est le même que H27, sans second circuit. `private.remplacement_auto_passer`, inchangé, appelle chaque
minute son étape c-bis, `private.remplacement_remplacant_passer`, que ce lot généralise.

1. **Qui tient la séance.** Après une prise ou une désignation, c'est `private.c29_enseignant_effectif_session` : le
   premier entré depuis la dernière prise (A3-bis), sinon le remplaçant. Avant ce lot, seul un remplaçant absent
   ouvrait un cycle ; le titulaire qui avait repris la séance puis la quittait n'en ouvrait aucun.
2. **Le fait.** Celui qui tient la séance n'est pas présent, c'est-à-dire qu'il n'est jamais entré ou qu'il est sorti
   depuis plus de `salle.sorties.delai_secondes` (60 s). Le titulaire et le dernier remplaçant ne sont pas présents non
   plus. Cela dure depuis `remplacement.avertissement_minutes` (3), compté depuis le plus tard du début, de la prise et
   de l'échéance du dernier cycle.
3. **L'écriture sur l'objet.** Une pré-alerte `remplacements_preparation` porte :
   - `enseignant_absent_id`, le nom de celui qui tenait la séance, titulaire compris désormais ;
   - `remplacement_id`, colonne nouvelle : la prise ou la désignation dont le cycle parle.

   Un événement de remplacement plus récent ferme ce cycle (`private.remplacement_preparation_vivante`). Une pré-alerte
   écrite avant ce lot, sans `remplacement_id`, garde la règle de H27. La contrainte
   `remplacements_preparation_remplacement_check` n'admet `remplacement_id` que sur une pré-alerte nommée.
4. **Qui est prévenu.**
   - Celui qui tenait la séance reçoit l'avertissement (`remplacement_avertissement`), avec l'échéance.
   - L'équipe libre reçoit la pré-alerte (`private.remplacement_candidat`). Elle ne va jamais à lui, au titulaire, ni
     à un remplaçant déjà retenu pour cette séance qui l'a laissée.
   - La direction est prévenue une fois par fait : une sortie l'est déjà par `private.as_sorties_enseignant`, et un
     remplaçant jamais entré l'est une fois par personne et par séance.
5. **À l'échéance** (`remplacement.perte_minutes`, 8) : l'enseignant prêt et encore candidat prend la séance (une prise
   automatique de plus, sans absence déclarée). Le retour de celui qui tenait la séance rend le cycle inutile
   (`remplacement_inutile` à l'enseignant prêt).
6. **Rien sans élève.** Si aucun élève ne peut entrer (`private.seance_sans_eleve`), rien ne s'ouvre. Dès qu'un élève
   peut entrer, le cycle s'ouvre.
7. **La paie ne change pas** (H13) : `private.h13_mesures` paie chaque enseignant de la séance à ses minutes de
   présence réelle.

Preuves (scénario, séances A, N et X) :
- A : T reprend la séance puis sort, le cycle s'ouvre à son nom, R2 prend la séance à l'échéance, R1 n'est jamais
  pré-alerté ;
- N : R4, désigné par la direction, ne vient pas, et son cycle s'ouvre (cycle 3) ;
- X : rien sans élève, puis le cycle s'ouvre quand un élève peut entrer ;
- la direction n'est prévenue qu'une fois ;
- paie : T 6 minutes, R2 23 minutes, R1 0.

### 1.2 Point 9 : la direction désigne un remplaçant pendant la séance

1. **Le geste.** Dans le planning de la direction, sur une séance en cours, le menu de la ligne propose « Remplaçant
   pour la séance de … » (`_designable` : `peutDesigner`, et la séance est en cours ou à venir et pas déjà remplacée).
   La feuille (`feuille_remplacant.dart`) lit la séance en cours (`SeancePlanning.enCoursA`). Au-dessus de la liste,
   elle dit : « La séance a commencé : l'enseignant désigné est prévenu d'entrer tout de suite. Seuls les enseignants
   libres à cette heure sont proposés, jamais un enseignant déjà retenu pour cette séance. »
2. **La liste.** `public.remplacants_possibles_seance` suit la même fenêtre que la désignation et écarte les remplaçants
   déjà retenus pour cette séance. Liste vide pendant la séance : « Personne ne peut reprendre cette séance maintenant
   : aucun enseignant n'est libre à cette heure, ou la séance a commencé depuis trop longtemps. Si personne n'entre,
   prévenez les familles de la classe. »
3. **L'attente.** Pendant l'envoi, le bouton « Désigner ce remplaçant » montre son attente (`BasDeFeuille`,
   `enCours`).
4. **Le serveur** (`public.designer_remplacant_admin`). La séance est désignable si elle est en cours au sens de
   `private.remplacement_seance_en_cours` : commencée (prévue, salle ouverte ou en cours), avant sa fin et avant
   `remplacement.seance_non_tenue_minutes`, classe ouverte, hors fermeture, non reportée. S'y ajoutent les conditions
   d'avant la séance. Chaque refus a son mot et sa phrase :

   | Refus du serveur | Phrase de la feuille |
   | :--- | :--- |
   | `SeanceIndisponible` | « Cette séance ne peut plus recevoir de remplaçant : elle est terminée, annulée ou reportée, ou elle a commencé depuis trop longtemps. Rien n'a été changé. » |
   | `SeanceTenue` (quelqu'un qui tient la séance est présent) | « Un enseignant est dans la salle de cette séance : elle n'a pas besoin de remplaçant. Rien n'a été changé. » Le planning est relu. |
   | `RemplacantDejaRetenu` | « Cet enseignant a déjà été retenu pour cette séance et l'a laissée : la liste a été relue. Choisissez un autre enseignant. » Le choix est effacé et la liste est relue. |
   | `RemplacantIncompatible`, `RemplacantOccupe`, `RemplacementSansEleve` | phrases d'avant (H27), inchangées |

   Le titulaire n'est jamais proposé.
5. **L'écriture.**
   - Une ligne `remplacement_designe_admin` dans `remplacements_seance`.
   - Le journal (`audit_logs`) porte la séance dans `row_id` et `pendant_la_seance` dans `payload`.
   - Le déclencheur, inchangé, prévient :
     - le remplaçant désigné, avec la portée `remplacant_maintenant` : « La séance vous est confiée : entrez
       maintenant » ;
     - la classe (voir le §0, point 5).
   - Le cycle ouvert se ferme, parce que la désignation est le dernier événement. L'enseignant prêt de ce cycle ne
     prend pas la séance à l'échéance.
6. **Où l'on se retrouve.** La feuille se ferme. L'avis en haut dit : « {nom} reprend cette séance et reçoit
   l'invitation à entrer maintenant dans la salle. » Le planning est relu, et la ligne dit « Remplacé par … ».
7. **Avant la séance, rien ne change** (contrôle B du scénario).

Preuves :
- scénario, séances N, L et B :
  - les six refus (dont `SeanceIndisponible` après 30 minutes) ;
  - la désignation pendant la séance ;
  - le cycle fermé ;
  - le prêt du cycle fermé qui ne prend pas la séance ;
  - la ligne du journal ;
- Flutter (`remplacements_direction_test.dart`, groupe « H28 : pendant la seance », 5 tests) : le menu, la feuille et
  l'avis ; `refusTenue` sans relecture de la liste ; `refusDejaRetenu` avec relecture ; liste vide sans bouton ;
  320 px avec le texte agrandi deux fois ;
- captures `feuille_direction_en_cours_*`.

### 1.3 Point 12 : le remplaçant parti lit pourquoi la salle lui est fermée

1. **Le serveur** (`public.motif_refus_salle`) rend le motif `confiee_autre` à un enseignant qui :
   - a été retenu pour cette séance (une prise ou une désignation à son nom) ;
   - n'en est ni le titulaire, ni le dernier remplaçant, ni celui qui la tient ;
   - et la séance n'est ni finie, ni annulée, ni reportée.

   Tous les autres motifs sont inchangés.
2. **Le jeton** (`create-room-token`). `autoriser_jeton_video` refuse cet enseignant (`non inscrit a cette seance`).
   La fonction lit alors le motif (`lireMotifSalle`, liste `MOTIFS_SALLE`, `confiee_autre` ajouté) et rend un 403
   `{motif: "confiee_autre"}`.
3. **L'application.**
   - `DetailRefusSalle.depuis` lit `MotifServeurSalle.confieeAutre`. Le motif est définitif (`motifsDefinitifs`) :
     l'application ne réessaie pas.
   - La salle (`_Impasse._ditAcces`) affiche « Séance confiée à un autre enseignant » et « Cette séance a été confiée à
     un autre enseignant pendant votre absence. Rien n'est attendu de vous pour elle ; vos autres séances restent dans
     votre journée. », en français, anglais et arabe.
   - Un seul bouton : « Revenir à mon accueil ».

Preuves :
- scénario : `confiee_autre` pour R1 et R3 ; rien pour celui qui tient la séance ni pour le titulaire ; le jeton de R3
  refusé, R4 reçoit le jeton d'enseignant ;
- Deno (`motif_salle_test.ts`) : `confiee_autre` passe ;
- Flutter (`detail_refus_salle_test.dart`, `fermeture_salle_test.dart`, `salle_test.dart` FN-025) ;
- captures `salle_remplacant_confiee_autre_*`.

### 1.4 Point 7 : les pushes de remplacement et d'annulation en espagnol et en portugais

1. `supabase/functions/_shared/push/textes.ts` porte l'espagnol et le portugais pour seize avis :
   - `seance_annulee` et ses motifs ;
   - `enseignante_absente`, `remplacement_propose` ;
   - `remplacement_pris`, avec ses trois portées ;
   - `remplacement_designe_admin`, `remplacement_pre_alerte`, `remplacement_avertissement`, `remplacement_inutile` ;
   - `remplacement_personne_en_salle`, `titulaire_en_retard`, `remplacant_arrive`, `enseignant_sorti_salle` ;
   - `seance_reportee`, `seance_reportee_fixee`, `seance_reportee_sans_date`.

   Les jours, les mois et « heure de La Mecque » sont écrits dans les deux langues : `sábado 19 de diciembre a las
   19:00, hora de La Meca` et `sábado, 19 de dezembro, às 19:00, hora de Meca`.
2. Les mots suivent ceux de l'application : sesión, clase, sustituto, la dirección ; sessão, turma, substituto, a
   direção. On garde les mots de H27-BIS : « La clase está cerrada », « A turma está encerrada ».
3. **Le repli.** Un avis sans ligne dans la langue retombe sur le français, comme avant. Le peul (`ff`) garde le
   français : son réglage dit qu'il n'a pas de textes écrits.

Preuves (Deno, `push_test.ts`) :
- la parité : l'espagnol et le portugais existent toujours ensemble, sur ces seize avis seulement, et diffèrent du
  français et l'un de l'autre ;
- les portées sont les mêmes ;
- le peul égale le français ;
- les motifs d'annulation ;
- les dates sur toute une année, 120 lettres au plus, avec La Mecque.

### 1.5 Point 10 : la famille hors de la salle (rien de nouveau)

Aucun code. Ce lot n'ajoute aucune notification aux familles. Hors de la salle, le tuteur reçoit seulement ce qui
existait déjà :
- « Un remplaçant arrive pour donner le cours. » à chaque prise ou désignation après le début (H18, voir le §0,
  point 5) ;
- « Une séance est annulée » ou « reportée » quand c'est le cas.

Un cycle qui s'ouvre (avertissement, pré-alerte) ne concerne que l'équipe et la direction. Dans la salle, la pancarte
d'attente (ELV-2-BIS) dit déjà « un remplaçant arrive » ou « on cherche un remplaçant ».

### 1.6 Ajout du pilote : le fuseau sans lire la vue des fuseaux

1. **Le constat** (pilote, `pg_stat_statements` en production) : une lecture de `pg_catalog.pg_timezone_names` coûte
   environ 300 ms (284 appels, 296 ms en moyenne). Or `private.absence_fuseau` est appelée par :
   - `private.seance_debut_local` et `private.enseignant_heure_mecque`, sur le chemin des alertes de remplacement ;
   - `public.declarer_absence_periode` ;
   - `public.mes_absences_periode`.
2. **La correction** (section 7 bis de la migration) :
   - `private.absence_fuseau` : `CREATE OR REPLACE`, même signature, mêmes droits (postgres seul). Le test devient
     `app_private.fuseau_connu(tp.timezone_iana)`.
   - `public.whatsapp_modeles_eleve` est remplacée par ancre, selon le motif de `20261120200500`. La seule lecture de la
     vue devient une sélection du même nom gardée par `app_private.fuseau_connu`, avec le même repli vers La Mecque. Le
     reste du corps est garanti identique : l'ancre est trouvée une seule fois, et le remplacement se reverse à
     l'identique.
   - `CREATE OR REPLACE` garde le propriétaire et les droits (authenticated seul).
3. **Le comportement ne change pas.** Un fuseau connu donne le sien ; un fuseau inconnu, vide ou sans profil donne La
   Mecque. Un fuseau valide absent de la table passe par le repli de `fuseau_connu`.
4. **Ce que vérifie le postflight :**
   - l'empreinte de chaque fonction ;
   - les droits d'avant ;
   - plus aucune fonction de `public`, `private` ou `app_private` ne lit la vue, hors de `app_private.fuseau_connu`.

Preuves :
- `scenarios_fuseaux_connus.sql` : vert sur cette branche, rouge sur `main` (« seule fuseau_connu lit encore
  pg_timezone_names »). La mesure locale donne 7,3 ms pour la vue contre 0,014 ms pour `fuseau_connu` ;
- section F du scénario de ce lot : 3 contre-tests ;
- `scenarios_whatsapp_modeles.sql` et `scenarios_whatsapp_famille.sql` : verts ;
- scénarios H23 et H25, qui lisent `absence_fuseau` et La Mecque à défaut : verts.

## 2. La migration et ses empreintes

`supabase/migrations/20261221300000_h28_remplacement_restes.sql` :
- md5 du fichier `99fcc243c8320470ee2d1879030484e4`, 946 lignes ;
- ASCII seulement, 0 `DROP`, 0 `DELETE`, 0 `TRUNCATE`, sans `BEGIN` ni `COMMIT` de premier niveau ;
- aucune donnée de personne écrite ; une colonne et une contrainte ajoutées ;
- rejouable (rejouée deux fois de suite sur la même base).

Empreintes `md5(prosrc)`. La colonne « avant » est relue en production en lecture seule le 19/12, après
l'installation de H27-BIS ; elle est identique à une base rejouée depuis `main`. Le préflight accepte « avant » ou
« après » ; le postflight exige « après ».

| Fonction | Avant (production) | Après |
| :--- | :--- | :--- |
| `private.remplacement_preparation_vivante(uuid,uuid)` | `ca348d0c2f9a4ea2ea6e2e332ba2e237` | `34c1062d78c12ac61eaf04c4f7c9022d` |
| `private.remplacement_remplacant_passer(timestamptz,int,int,int)` | `3d2d61f12f85e252e97dea1b4a42a027` | `10f8df6be6eabdc9cd51d72ccccfed56` |
| `public.designer_remplacant_admin(uuid,uuid,uuid,boolean)` | `a3acd131121a831a3fbf51cb4729d8a9` | `93f62078506626698efda9138af9664f` |
| `public.remplacants_possibles_seance(uuid)` | `eb2ac900ba5e47028372032f99753418` | `eb8cdaf775d4a24d419b2443c46efd87` |
| `public.motif_refus_salle(uuid,uuid,uuid)` | `bcc20911c59fbbceeabe877a678d7f01` | `411f5121d82744863716dbd3c770db73` |
| `private.absence_fuseau(uuid)` | `a5511e2107dae5ba896b67ff910d82b5` | `589cf67ddaa6e679e2e5d2a6c186ee45` |
| `public.whatsapp_modeles_eleve(uuid,text)` | `4bddd200f14e59bd512b3cc3206fdffc` | `70103765e805109369f3034a9b7cfdfd` |
| `private.remplacement_seance_en_cours(uuid,timestamptz)` (nouvelle) | absente | `f7a236cd4a12978124a40d6153c233db` |

L'ancienne `public.designer_remplacant_admin(uuid,uuid,uuid)` à trois arguments n'est pas touchée : elle délègue à
celle à quatre arguments. Droits :
- jamais à `PUBLIC`, `anon` ni `agent_ro` ;
- `designer_remplacant_admin` et `remplacants_possibles_seance` : authenticated ;
- `motif_refus_salle` : service_role ;
- les fonctions privées : aucun client.

## 3. Les preuves

### 3.1 Base (Postgres 16 local, base neuve)

- **Rejeu complet** : `stub_auth.sql`, toutes les migrations (H27-BIS et H19-G compris), les 287 scénarios de
  `ci.yml` dans leur ordre, puis celui de H28 et quatre scénarios hors `ci.yml`, soit 292 scénarios. 290 verts.
  Deux rouges :
  - `scenarios_cy_s1.sql` : rouge sous la charge, vert seul (§0 point 13) ;
  - `scenarios_absence_periode.sql` : rouge, comme sur `main` (§0 point 12).
- **Scénario H28** (`scenarios_h28_remplacement_restes.sql`) : 46 vérifications « H28 OK », dont une par décision et
  son contre-test. `BEGIN` … `ROLLBACK`.
- **Hors `ci.yml`, rejoués en plus** :
  - `scenarios_fuseaux_connus.sql`, `scenarios_whatsapp_modeles.sql` et `scenarios_whatsapp_famille.sql` : verts ;
  - `scenarios_absence_periode.sql` : rouge, comme sur `main` (§0 point 12).
- **Aucun scénario existant n'a été modifié.**

### 3.2 Fonctions Edge (Deno)

- `supabase/functions/_shared/push/push_test.ts` : 44 tests verts. Ils comptent trois tests nouveaux (parité es/pt,
  motifs, dates) et deux assertions adaptées : le test du repli vers le français visait l'espagnol (`'es'`), qui a
  maintenant ses textes, et vise désormais le peul (`'ff'`). Un cas `paiement_recu` en espagnol prouve que le repli
  tient pour un avis non traduit.
- `supabase/functions/_shared/motif_salle_test.ts` : 12 tests verts.
- `deno check` : `create-room-token`, `push-envoi`, `push-cle` sans erreur.

### 3.3 Application (Flutter)

- `dart run slang`, `dart analyze --fatal-infos` (aucun problème), `verifier_jetons`, `verifier_branchement`,
  `verifier_conversations` et `trier_libelles_sources --verifier` : tous verts sur la tête finale.
- `test/features/admin_planning/` : 71 tests verts, dont les 5 nouveaux de H28 et les cas d'adaptateur `SeanceTenue`
  et `RemplacantDejaRetenu`.
- `test/features/salle_test.dart`, `test/core/video/`, `test/features/journee_test.dart` : verts.
- Suite complète : 13 593 tests verts, 5 852 sautés et 0 rouge au moment de l'arrêt (§0 point 14).
- **Captures** (`docs/current/captures/E2E/h28-remplacement-restes/`, polices réelles, données de test), tirées de
  `test/capture/h28_remplacement_restes_capture_test.dart` : `feuille_direction_en_cours` et
  `salle_remplacant_confiee_autre`, chacune à 1280 et 1440, en français et en arabe, soit 8 images.

## 4. Pour le directeur

**Ce qui change, quand ce sera installé :**

- **Pour les enseignants.** Si l'enseignant qui fait le cours quitte la salle plus d'une minute, l'école cherche tout
  de suite quelqu'un d'autre. C'est vrai même si c'est l'enseignant habituel de la classe, revenu après un premier
  remplaçant. Il est prévenu qu'il doit revenir ; les collègues libres sont avertis ; si personne ne revient à temps,
  un collègue prêt reprend la classe. Ni l'enseignant parti, ni un remplaçant déjà parti, ne sont sollicités.
- **Pour un remplaçant parti qui revient.** S'il essaie de rentrer alors qu'un autre a repris la classe, il lit :
  « Cette séance a été confiée à un autre enseignant pendant votre absence. » Avant, il voyait un refus sans
  explication.
- **Pour vous et la direction.** Pendant un cours déjà commencé, vous pouvez désigner un remplaçant depuis le planning
  quand personne n'est dans la salle pour enseigner, pendant la première demi-heure du cours. L'application ne propose
  que des enseignants libres à cette heure. L'enseignant choisi reçoit « entrez maintenant ». Si un enseignant est déjà
  dans la salle, ou s'il est trop tard, l'écran vous le dit et ne change rien.
- **Pour les familles.** Rien de nouveau : comme aujourd'hui, le tuteur reçoit « Un remplaçant arrive pour donner le
  cours ». Il peut le recevoir deux fois pour un même cours si un second remplaçant prend la classe.
- **Pour les enseignants qui lisent l'espagnol ou le portugais.** Les alertes de remplacement et d'annulation arrivent
  dans leur langue.
- **Pour tout le monde.** Les alertes de remplacement et l'écran des absences seront plus rapides : un calcul de fuseau
  horaire qui prenait environ un tiers de seconde à chaque fois devient presque instantané.

**Ce que vous pourrez essayer, une fois installé :**

1. Pendant un cours de test, faites entrer puis sortir l'enseignant plus d'une minute : les collègues libres doivent
   recevoir l'alerte, et lui l'avertissement.
2. Pendant un cours commencé depuis moins de 30 minutes, sans enseignant dans la salle : ouvrez le planning, puis le
   menu « … » de la ligne, puis « Remplaçant pour la séance ». Choisissez un enseignant libre ; il doit recevoir
   « entrez maintenant ».
3. Avec l'enseignant qui a été remplacé, essayez de rentrer dans la salle : la phrase ci-dessus doit s'afficher.

**Rien à décider de votre côté pour ce lot.**
