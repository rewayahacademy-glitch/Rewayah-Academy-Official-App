# H27 : le remplacement tient jusqu'au bout (19/12/2026)

Lot confié par le pilote le 19/12/2026. Il fait suite à H17 (§5.3, §5.9), H23, H25 (§0, points 7 et 8) et H26 (§6).
Le remplaçant retenu qui ne vient pas, ou qui sort de la salle, est traité comme le titulaire. La direction ne désigne
personne pour une séance sans élève. Une séance annulée dit pourquoi dans la cloche et dans le push. Le repli par
courriel tient compte des alertes coupées sur le téléphone. Enfin, la carte de la journée ne dit plus rien de faux
quand le serveur ne répond pas.

- Branche `claude/h27-remplacement-bout`, partie de `origin/main` à `48a3c08257` (fusion de #1038, H26). `main` n'avait
  pas bougé au dernier `git fetch` du 19/12.
- Production lue en lecture seule (projet `gggmtelinlpseweouyav`, 19/12). Rien n'y a été écrit, installé ni envoyé.

## 0. Ce qui est faux, bloqué ou non prouvé

1. **Rien n'est installé ni fusionné.** La migration `20261221000000_h27_remplacement_bout.sql` attend le pilote. Elle
   est rangée dans la plage donnée par le coordinateur, après H16-BIS (`20261220900000_h16bis_reprise.sql`). Elle ne
   remplace aucune fonction de H16-BIS. Elle a été rejouée sur une base qui porte déjà H16-BIS : le scénario de H16-BIS
   et celui de H27 passent tous les deux (§3.1).
2. **Une empreinte de la production diffère de `main`, et la différence n'est qu'un commentaire.** Il s'agit de
   `public.designer_remplacant_admin`.
   - En production, son corps a pour md5 `10020d9d5b3f2ad5cdc29e3be48e127b`.
   - Dans `main`, il a pour md5 `f756bd97d4e38865b2bbac8ca84e188c`.
   - C'est le même code. Il manque seulement la ligne « `-- R12, regle stricte : libre a l'instant exact de la
     seance.` », vérifié en recalculant le md5 sans cette ligne.

   Le préflight accepte les deux empreintes, et celle d'après H27 (rejouable). Les onze autres empreintes « avant »
   sont exactement celles de la production.
3. **Non prouvé en production** : rien de ce lot n'a tourné chez une vraie personne. Les preuves sont locales (§3).
4. **Le texte du push ne change qu'après le redéploiement de `push-envoi`** (à la fusion). L'ordre de l'installation et
   du redéploiement n'a pas d'importance :
   - l'ancien travailleur ignore le nouveau champ `motif_code` ;
   - le nouveau travailleur, sur l'ancienne base, ne le trouve pas et garde la phrase d'avant.
5. **Le courriel « séance annulée » existant part toujours, sans le motif.** Aujourd'hui, `courriel_depuis_notification`
   l'envoie à l'enseignant et à la famille.
   - Je ne l'ai ni retiré ni enrichi. L'arbitrage du 17/12 (« les incidents de séance ne partent pas par courriel »)
     vise les alertes de la direction et du remplacement, pas l'annulation lue par une famille.
   - Le retirer couperait la seule nouvelle d'une famille sans push.
   - Y ajouter le motif est un petit lot à part : `modeles_*.ts`, et les paramètres sont déjà sur la notification. Ce
     lot ajoute **aucun courriel nouveau**, ce que le scénario vérifie.
6. **Le texte libre de la direction n'est jamais mis dans le push.** Un push se lit sur un écran verrouillé. Il dit
   « le motif est écrit dans l'application », et la cloche le donne en entier. Les motifs « classe fermée »,
   « accès suspendu » et « aucun élève » sont dits dans le push, en fr, ar et en.
7. **Le push existe en fr, ar et en seulement.** Une personne de langue es, pt ou ff le reçoit en français (hors lot,
   comme en H25).
8. **Un titulaire peut « reprendre » la séance, puis sortir : aucun cycle ne s'ouvre.**
   - La règle A3-bis : le premier des deux qui entre après la prise tient la séance.
   - Si le titulaire entre le premier après la prise, puis sort plus que le délai :
     - le cycle du titulaire ne s'ouvre pas, car la séance a déjà un remplacement ;
     - celui du remplaçant ne s'ouvre pas non plus, car ce n'est pas lui qui tient la séance.
   - La direction lit seulement l'alerte de sortie, qui existe déjà.
   - Cas rare, non traité : à trancher par le pilote si on veut qu'un tel cycle reparte au nom du titulaire.
9. **Pendant la séance, la direction est prévenue mais ne peut désigner personne.** C'est une règle existante :
   `designer_remplacant_admin` ne vise qu'une séance à venir (`planned`, pas encore commencée). La reprise passe donc
   par l'équipe (« Je suis prêt »). Si personne n'est prêt, l'offre reste ouverte jusqu'à la fin des
   `seance_non_tenue_minutes` (étape e, inchangée).
10. **Les familles ne reçoivent pas de notification nouvelle quand le remplaçant manque.**
    - Aucune « absence déclarée » n'est écrite : le titulaire n'est pas en cause.
    - Les élèves déjà dans la salle d'attente lisent « un remplaçant est de nouveau recherché » (`salle_etat_attente`,
      état `remplacant_cherche`).
    - C'est un choix du lot : une famille qui n'est pas dans la salle ne reçoit rien de plus que ce que H2 lui envoie
      déjà. Le pilote tranche s'il faut la prévenir.
11. **Un titulaire libre dont la séance a été confiée à un autre reçoit les pré-alertes des autres séances.** C'est la
    règle H2 existante (« libre à l'heure ») : dans le scénario, T4, remplacé dans N, est pré-alerté pour A. Je ne l'ai
    pas changée.
12. **Le remplaçant parti reçoit un refus de jeton générique**, sans phrase propre. Ses offres disent « confiée à un
    collègue ».
13. **Un enseignant qui a coupé les alertes de remplacement sur son téléphone reçoit ces alertes par courriel.** C'est le
    repli de H15, appliqué selon la décision du pilote (point 4 du brief). Avant H27, il n'était joint ni par push ni par
    courriel.
14. **Le pas `Scenario SQL h27_remplacement_bout` n'est pas dans `.github/workflows/ci.yml`.** `.github/` est interdit
    par le garde-fou : au pilote de l'ajouter, après celui de H16-BIS.
15. **Trois anciens scénarios et un test Flutter ont été adaptés exprès** (§3.2) : les trois scénarios désignaient un
    remplaçant pour une classe sans élève, ce qui est désormais refusé. Le test Flutter attendait l'ancienne phrase
    quand le serveur ne répond pas.
16. **Point 5 du brief (la cloche du remplaçant) : rien à faire, H25 l'a livré.** Vérifié : la portée `remplacant` ou
    `remplacant_maintenant`, le jour et l'heure. **Point 7 (`remplacement_designe_admin`) : un seul circuit.**
    - Aucune notification ne porte cet événement : aucune fonction de la base n'écrit une notification
      `remplacement_designe_admin`.
    - La désignation par la direction écrit l'événement sur la séance. Le déclencheur envoie ensuite la notification
      `remplacement_pris` (portée `remplacant`), comme pour « J'accepte ».
    - Le texte de push propre à `remplacement_designe_admin` (H25) existe, mais il ne part jamais. Rien n'est créé.

## 1. La chaîne de chaque point (règle 2 : un seul corps)

### 1.1 Le remplaçant retenu qui ne vient pas, ou qui sort, est traité comme le titulaire

Il n'y a pas de geste de départ : c'est l'absence elle-même qui déclenche. Le remplaçant retenu (après « J'accepte »,
la prise automatique ou une désignation) n'entre jamais dans la salle, ou en sort plus de
`salle.sorties.delai_secondes` (60 s en production).

1. **Lecture, chaque minute.** `private.remplacement_auto_passer` appelle une nouvelle étape, « c-bis » :
   `private.remplacement_remplacant_passer(maintenant, avertissement, perte, alerte_direction)`. Elle prend **les
   mêmes réglages que le titulaire**, lus dans `app_config` (3, 8 et 3 minutes en production). Aucune valeur n'est
   écrite en dur.
2. **Condition (étape a').** Toutes ces conditions doivent tenir :
   - la séance est en cours, sa classe ouverte, hors fermeture ;
   - son dernier événement est une prise ou une désignation ;
   - l'avertissement est passé (3 minutes). Le délai part du plus tard de trois instants : le début, la prise, et
     l'échéance du dernier cycle ;
   - c'est bien ce remplaçant qui tient la séance (`c29_enseignant_effectif_session`) ;
   - ni lui ni le titulaire ne sont présents (`enseignant_present` : une sortie de plus que le délai compte comme une
     absence) ;
   - au moins un élève peut entrer (`seance_sans_eleve` nul) ;
   - l'échéance tombe avant la fin de la séance.

   Relue sous le verrou de la séance (`FOR UPDATE SKIP LOCKED`).
3. **La vérité sur l'objet.** `remplacements_preparation` reçoit une ligne qui dit, en une phrase, qui, quoi et depuis
   quand :
   - `pre_alerte`, cycle n + 1 (quoi) ;
   - `cree_le` (depuis quand) ;
   - **`enseignant_absent_id` = le remplaçant** (qui) : colonne nouvelle, `NULL` pour le cycle du titulaire, refusée
     hors d'une `pre_alerte` par un CHECK.

   Le journal `log_sensitive_access('replacement_pre_alert')` porte `remplacant_absent: true`.
4. **Le remplaçant absent** reçoit `remplacement_avertissement`, la phrase du titulaire (« entrez dans les 5 minutes »),
   dans sa cloche et en push.
5. **L'équipe** reçoit `remplacement_pre_alerte`. Elle part aux enseignants actifs, sauf le titulaire, le remplaçant
   absent et toute personne déjà retenue pour cette séance. Un seul filtre, `private.remplacement_candidat`, retouché :
   « jamais un remplaçant déjà retenu pour cette séance ». La pré-alerte, « Je suis prêt », le choix, les offres et la
   proposition le lisent tous. Le reste ne change pas :
   - le rang se fait par genre, puis par langue, dans la fenêtre de priorité ;
   - `se_declarer_pret_remplacement`, `remplacement_choisir_pret` et `remplacement_fenetres_passer` acceptent le cycle
     d'un remplaçant grâce à `private.remplacement_preparation_vivante`. Pour le titulaire, il ne faut aucun événement
     de remplacement ; pour un remplaçant, il faut que la dernière prise soit encore la sienne.
6. **La direction** :
   - un remplaçant sorti est déjà signalé par l'alerte des sorties (`as_sorties_enseignant`, inchangée). Rien n'est
     ajouté, pour ne pas envoyer deux alertes sur le même fait ;
   - un remplaçant jamais entré, pris après l'alerte de la direction (D + 3), déclenche ici
     `remplacement_personne_en_salle`, portée `direction`. Le circuit est celui de l'étape d existante : cloche et push,
     courriel seulement en repli si son push ne marche pas (H15) ;
   - pris avant D + 3, l'étape d a déjà prévenu la direction que personne n'était dans la salle.
7. **Ce que voient les autres.**
   - Les élèves dans la salle d'attente lisent « un remplaçant est de nouveau recherché »
     (`salle_etat_attente`, état `remplacant_cherche`).
   - Les enseignants candidats lisent une préparation dans leurs offres, **une seule ligne par séance**
     (`offres_remplacement`).
   - Le remplaçant absent lit toujours la séance qu'il a prise, jusqu'à ce qu'elle soit confiée à un autre.
8. **Le retour (étape b').** Si celui qui tient la séance revient et reste présent tout le délai, le cycle est marqué
   `remplacement_inutile`. L'enseignant prêt de ce cycle est prévenu, et la séance reste à celui qui est revenu.
9. **L'échéance (étape c').** Elle tombe à pré-alerte + (perte − avertissement), soit 5 minutes en production. Si
   personne n'est revenu et qu'un enseignant prêt est encore candidat, il prend la séance : une nouvelle ligne
   `remplacement_pris`, origine `auto`, avec une clé d'idempotence par séance et par cycle. **Aucune absence de plus**
   n'est inscrite au titulaire. Ensuite :
   - le déclencheur existant prévient le nouveau remplaçant (« entrez maintenant ») ;
   - les autres lisent « confiée à un collègue » ;
   - le jeton de salle passe au nouveau remplaçant, et l'ancien n'en reçoit plus.

   S'il n'y a personne de prêt, l'offre reste ouverte (étape e inchangée, jusqu'à « séance non tenue »).
10. **La paie (H13, vérifiée, inchangée).** `private.h13_mesures` compte chaque enseignant à ses minutes de présence
    réelle. Dans le scénario : le titulaire 0 minute, R1, parti, ses 4 minutes, et R2 ses 25 minutes.
11. **Une séance sans élève ne relance rien.** Les étapes a' et c' refusent, et la séance suit H18-TER.

### 1.2 Sans élève, aucune désignation

1. **La direction** (`public.designer_remplacant_admin`, avec 4 paramètres ; celle à 3 paramètres appelle celle-ci)
   refuse `RemplacementSansEleve` (22023). Le test vient juste après celui de la séance (`SeanceIndisponible`) et avant
   tout autre contrôle. Rien n'est écrit.
2. **L'écran de la direction** (`feuille_remplacant.dart`) traduit ce refus par `ResultatDesignation.sansEleve`. Il
   affiche alors la phrase « Aucun élève ne peut entrer dans cette séance : elle n'est plus à remplacer. Rien n'a été
   changé. » (fr, en, ar), à la place de la liste. Il ne relit pas les possibles, mais il rafraîchit le planning.
3. **Le choix automatique** (`private.remplacement_choisir`) ne désigne personne pour une séance sans élève. La séance
   suit H18-TER : annulée à son heure, sans report.
4. **« J'accepte »** refusait déjà (H25). Aucune porte de désignation ne reste ouverte pour une séance sans élève.

### 1.3 « Séance annulée » dit pourquoi, dans la cloche et dans le push

1. **Écriture.** `private.notifier_classe` calcule le motif une fois, par `private.seance_motif_annulation`. C'est la
   règle des écrans de H26 et d'ELV-2 :
   - le code de `seances_sans_eleve`, s'il existe ;
   - sinon `classe_fermee`, avec ce que la direction a ajouté, quand la classe est fermée ;
   - sinon le texte de la direction, tel qu'elle l'a écrit.

   Il le pose sur chaque notification `seance_annulee` (`motif_annulation_code`, `motif_annulation`), pour le tuteur,
   l'élève et l'enseignant.
2. **Cloche** (`contenu_notification.dart`, `raisonSeanceAnnuleeDepuis`) :
   - l'enseignant (portée `classe`) lit `phraseRaisonEtSuite(raisonAnnulationEnseignant(...))` ;
   - la famille et l'élève lisent `phraseMotifAnnulation(..., pour: famille)` ;
   - c'est **la même phrase que les écrans de H26**. Sans motif, il n'y a que le titre.

   La ligne de la cloche est coupée à une ligne, et le détail donne le texte entier (règle 7).
3. **Push.** `public.push_reserver` rend `motif_code` : le code, ou `libre` quand la direction a écrit son texte. Le
   travailleur (`texteDuPush`) dit alors, par exemple, « Une séance est annulée : la classe est fermée. » ou « Une
   séance est annulée : le motif est écrit dans l'application. » (fr, ar, en). Un code inconnu garde la phrase
   d'avant.
4. **Courriel** : aucun nouveau (§0, point 5).

### 1.4 Le push respecte la catégorie coupée, puis le repli par courriel

1. `private.push_marche(uuid, text)` est nouvelle. Le push marche si deux conditions tiennent :
   - le push de la personne marche (`push_marche(uuid)`, inchangée) ;
   - la catégorie de cet événement n'est pas coupée dans `push_preferences`. La catégorie est lue dans
     `private.push_evenements`, `classes` par défaut. La portée après « : » est ignorée.
2. `private.courriel_repli_sans_push` la lit. Une alerte de remplacement que la personne a coupée sur son téléphone
   part par courriel (liste `courriels.repli_sans_push`, H15). Les cas inchangés :
   - une alerte d'une autre catégorie ne déclenche pas de repli ;
   - une famille n'est jamais concernée.
3. Dans le scénario, R4 a coupé « remplacements » : son push compte pour une séance annulée, pas pour une
   pré-alerte, et le courriel de repli part. R5 n'a rien coupé : pas de repli.

### 1.5 La carte de la journée avant le geste d'absence

1. **Pendant la première lecture**, une ligne d'attente : `Skeleton.texte`, annoncé « Chargement » aux lecteurs d'écran.
   Il n'y a plus de vide.
2. **Avec réponse** : la phrase vraie de H25, avec ou sans élève.
3. **Sans réponse** (erreur ou réponse vide), une phrase neutre et vraie : « La suite de votre absence n'a pas pu être
   lue, peut-être à cause de la connexion : réessayez pour la lire avant de signaler votre absence. » (fr, en, ar).
   - Le lien « Réessayer » relance la lecture et montre son attente pendant la relance (`LienFleche`, `enCours`).
   - **La phrase d'avant (« Un remplaçant sera recherché… »), qui pouvait être fausse, ne s'affiche plus.**
4. **En démonstration**, sans serveur, la phrase d'avant reste.

## 2. La migration

`supabase/migrations/20261221000000_h27_remplacement_bout.sql`, 1888 lignes, md5 du fichier
**`c50a699f5386e814dfb85ee21ac0958e`**.

- ASCII seulement : les deux phrases accentuées de `remplacement_auto_passer` sont en `U&'...'`.
- Aucun `DROP`, `DELETE` ni `TRUNCATE`, aucun `BEGIN` ni `COMMIT` seul, aucune donnée de personne écrite.
- Rejouable : une seconde application ne donne que l'avis « column already exists ».
- Toute fonction est `SECURITY DEFINER` avec `search_path = ''`.

**Préflight.** Les dépendances (H2, H13, H15, H18-BIS, H25) sont présentes. Le `md5(prosrc)` de chaque fonction
remplacée doit valoir celui de `main`, celui de la production, ou celui d'après H27 ; sinon l'installation s'arrête.

**Postflight.** Il vérifie trois choses :

- les corps installés sont ceux du fichier ;
- `anon` n'exécute rien, et aucun client n'exécute une fonction privée ;
- la colonne et sa contrainte existent.

| Fonction | Avant (`main` ; production identique sauf mention) | Après |
| :-- | :-- | :-- |
| `private.remplacement_auto_passer(timestamptz)` | `4382345f7f5767c3dd4e240028884629` | `02a2e0699aac0178a3c2bec4f7472ce6` |
| `private.remplacement_candidat(uuid,uuid)` | `fe5102cdfffc19facc4433255470dad0` | `14ce0cbbe015050c12192fe8dce306cb` |
| `public.designer_remplacant_admin(uuid,uuid,uuid,boolean)` | `f756bd97d4e38865b2bbac8ca84e188c` (production `10020d9d5b3f2ad5cdc29e3be48e127b`, §0.2) | `a3acd131121a831a3fbf51cb4729d8a9` |
| `private.remplacement_choisir(uuid)` | `5a44abfb08fc7f4fcce3a5c0e96d959b` | `8b2840b5547883e3ee4d166223bb2d06` |
| `private.courriel_repli_sans_push(text,uuid)` | `c90fb302b094c20c864d9251b13d8db4` | `f8c400b0ff0a20d20b97db5cbad3ad91` |
| `private.notifier_classe(uuid,text,uuid,timestamptz,uuid[],uuid[],boolean)` | `e95a724188db846c527de3b730351959` | `422172208fb624303c89e4989523e219` |
| `public.push_reserver(integer)` | `dec115f50c917bcb463e52e9d952422d` | `509daebbda82b1f607a467a676ec5b49` |
| `public.se_declarer_pret_remplacement(uuid)` | `0a03fb75c4efda59d3117b9055b66e5d` | `2077abd8568ae7b9dee66bcb6eb94b86` |
| `private.remplacement_choisir_pret(uuid)` | `278da7122c6ef54700708520b127d564` | `60f1532e7c35e2c836814f6404b22937` |
| `private.remplacement_fenetres_passer()` | `c6cc35567fda309b51744d19c6af29de` | `ed733a4d1ea9555c578a5008cb789af6` |
| `public.offres_remplacement()` | `6d9c580a960d0705488622ac78fb4a13` | `10b8685ac537a49a7d1096a2e1e17367` |
| `public.salle_etat_attente(uuid)` | `59eef0858ac6d3f7b5ffce304b4477c3` | `bca6855f6ad7673a621bc0ede40aabc6` |
| `private.remplacement_preparation_vivante(uuid,uuid)` (nouvelle) | absente | `ca348d0c2f9a4ea2ea6e2e332ba2e237` |
| `private.remplacement_cycle_remplacant_ouvert(uuid)` (nouvelle) | absente | `49fa10400a1afb07dbf7787fadfd9e70` |
| `private.seance_motif_annulation(uuid)` (nouvelle) | absente | `9b7473e19866e5a5688f707bc292d289` |
| `private.push_marche(uuid,text)` (nouvelle ; `push_marche(uuid)` reste `bc7e5879…`) | absente | `d794e53d87d33427eca2e7cdadc6f3ac` |
| `private.remplacement_remplacant_passer(timestamptz,integer,integer,integer)` (nouvelle) | absente | `3d2d61f12f85e252e97dea1b4a42a027` |

**Schéma.**

- `public.remplacements_preparation.enseignant_absent_id uuid NULL REFERENCES profiles(id)`, avec la contrainte
  `remplacements_preparation_absent_check` : `NULL` ou `evenement = 'pre_alerte'`. Colonne ajoutée, aucune ligne
  écrite.
- La RLS de la table ne change pas.

**Droits** (relus avant et après, identiques pour les fonctions existantes) :

- `REVOKE ALL FROM PUBLIC, anon, authenticated, agent_ro` sur chaque fonction ;
- `authenticated` : `designer_remplacant_admin`, `se_declarer_pret_remplacement`, `offres_remplacement` et
  `salle_etat_attente` (`salle_etat_attente` aussi pour `service_role`) ;
- `service_role` : `push_reserver` ;
- fonctions privées, les nouvelles comprises : propriétaire seul.

**Relu en production le 19/12, en lecture seule** :

- les onze empreintes « avant » sont égales à `main`, et celle de `designer_remplacant_admin` est expliquée (§0.2) ;
- la colonne, la contrainte et les fonctions nouvelles sont absentes, comme attendu ;
- les dépendances sont présentes : `seance_sans_eleve`, `enseignant_present`, `enseignant_revenu`,
  `c29_enseignant_effectif_session`, `h13_mesures`, `push_preferences`, `private.push_evenements`,
  `seances_sans_eleve`.

La migration a aussi été appliquée sur une base locale à qui l'on a donné le corps de `designer_remplacant_admin` de la
production : `rc = 0`, puis le md5 d'après H27.

## 3. Les preuves (locales)

### 3.1 Base

- **Chaîne de la CI rejouée en entier** sur un Postgres nu : `stub_auth.sql`, toutes les migrations de `main`, la
  migration H27, puis **les 284 scénarios de `ci.yml` dans leur ordre**, puis `scenarios_h27_remplacement_bout.sql`.
  Résultat : **285 verts, 0 rouge** (fichier de migration `c50a699f…`).
- **Avec H16-BIS** (sa migration prise sur `origin/claude/h16bis-reprise`, puis H27, puis les deux scénarios) :
  - migration H16-BIS : verte ;
  - migration H27 : verte ;
  - `scenarios_h16bis_reprise.sql` : vert ;
  - `scenarios_h27_remplacement_bout.sql` : vert, 36 « H27 OK ».

  H16-BIS n'était pas encore dans `main` au dernier `git fetch` : la branche n'a donc pas été refusionnée.
- `scenarios_h27_remplacement_bout.sql` (horloge simulée, réglages de la production, ROLLBACK) : **36 « H27 OK »,
  0 rouge**.
  - Les réglages, et les préférences de push (point 4).
  - A, en cours : R1 entre, puis sort.
    - Sorti depuis 40 s : rien.
    - Sorti depuis 61 s : le cycle 2 s'ouvre à son nom, R1 est averti, et l'équipe libre est pré-alertée (ni R1, ni
      le titulaire, ni R3, retenu ailleurs).
    - La direction lit une seule alerte, celle de la sortie.
    - L'élève lit « un remplaçant est recherché ». R1 ne peut pas se dire prêt, R2 le peut.
    - À l'échéance, R2 prend la séance : son jeton s'ouvre et celui de R1 se ferme.
    - Paie : 0, 4 et 25 minutes.
  - N, en cours : R3 n'entre jamais.
    - Le cycle 2 s'ouvre à son nom, et la direction est prévenue (cloche et push).
    - Personne n'est prêt : rien n'est confié.
    - R3 arrive enfin : remplacement inutile, et la séance reste à R3.
  - Z et B : la direction ne désigne pas pour Z (`RemplacementSansEleve`), et rien n'est écrit. Elle désigne pour B. Le
    choix automatique ne désigne personne pour Z, et désigne pour B2.
  - Annulations : le texte de la direction, la classe fermée, ou aucun motif. Aucun courriel nouveau. La file des push
    rend `libre`, `classe_fermee` ou rien.
- `deno test --allow-read --allow-env supabase/functions/_shared/push` : **41 verts, 0 rouge**, dont deux nouveaux
  (« H27 »).

### 3.2 Adaptés exprès

- `scenarios_af_l2_01_jeton_remplacant_retrait.sql` et `scenarios_remplacements_direction.sql` : leur classe n'avait
  aucun élève, et la désignation y est désormais refusée. J'ai ajouté **un élève** (et son foyer). Ce que ces
  scénarios vérifient ne change pas : le retrait du jeton, et les gestes de la direction.
- `scenarios_h17_bout_en_bout.sql` : la ligne « H17 ECART H2 point 6 » (le remplaçant sorti ne relançait rien) devient
  une assertion verte. Le cycle 2 s'ouvre avec `enseignant_absent_id` = R1, après au moins une sortie. Le scénario donne
  43 « H17 OK », et les écarts restants ne concernent qu'ELV-2.
- `test/features/journee_test.dart` : le test « le serveur ne répond pas : la phrase d'avant » est **remplacé** par
  « une phrase vraie et Réessayer ». C'est un changement de comportement voulu (§1.5) : la phrase d'avant pouvait être
  fausse.

### 3.3 Application

- `dart run slang`, puis `dart analyze --fatal-infos` sur tout le dépôt : aucun problème.
- `flutter test` de `test/features/journee_test.dart`, `test/features/notifications/`,
  `test/features/admin_planning/` et `test/core/capacites` : **661 verts, 0 rouge** (103 sautés : les groupes de
  captures, sans `CAPTURE_DIR`) ; avec `CAPTURE_DIR`, les groupes « H27 captures » sont verts.
- Nouveaux tests :
  - `h27_seance_annulee_motif_test.dart` : la phrase des écrans en fr, ar et en, le texte libre, l'absence de motif,
    et le filtre des paramètres ;
  - `remplacements_direction_test.dart` : la correspondance de `RemplacementSansEleve`, et le refus affiché sans
    relire la liste ;
  - `journee_test.dart` : la lecture, l'échec et « Réessayer », l'attente de la relance, la démonstration.
- `verifier_jetons`, `verifier_branchement`, `verifier_conversations` et `trier_libelles_sources --verifier` : verts.
  `verifier_revue`, sur les règles de la CI : vert. Aucun fichier nouveau dans `lib/`.

### 3.4 Captures (vraies polices, 1280 et 1440, fr et ar)

`docs/current/captures/E2E/H27/` :

- `journee_avant-geste-echec_*` : la phrase neutre et « Réessayer » ;
- `notification_seance-annulee-enseignant_*` et `notification_seance-annulee-famille_*` : la raison de l'annulation dans
  le détail de la notification.

## 4. Pour le directeur (en mots simples, à reprendre par le pilote)

- **Ce qui change pour les enseignants.**
  - Si l'enseignant qui remplace un collègue ne vient pas, ou quitte la salle plus d'une minute, l'application cherche
    à nouveau un remplaçant, exactement comme pour l'enseignant de la classe : il est averti, ses collègues libres
    reçoivent l'alerte, et le premier prêt reprend la séance au bout de cinq minutes. Celui qui est parti ne peut pas
    reprendre la séance qu'il a laissée.
  - Chacun est payé pour le temps qu'il a vraiment passé avec les élèves.
- **Ce qui change pour les élèves.** Ceux qui attendent dans la salle lisent qu'un remplaçant est de nouveau
  recherché, puis qu'il arrive.
- **Ce qui change pour la direction.**
  - Vous êtes prévenu quand un remplaçant ne vient pas.
  - Vous ne pouvez plus choisir un remplaçant pour une séance où aucun élève ne peut entrer : l'écran vous le dit, et
    rien n'est changé. L'application non plus ne choisit personne pour une telle séance.
- **Ce qui change pour les familles et les enseignants quand une séance est annulée.** Le message sur le téléphone et
  dans la cloche dit pourquoi, avec la même phrase que les écrans. Si vous avez écrit vous-même la raison, le téléphone
  dit seulement qu'elle est à lire dans l'application, pour qu'elle ne s'affiche pas sur un écran verrouillé.
- **Ce qui change pour un enseignant qui a coupé les alertes de remplacement sur son téléphone.** Il les reçoit
  désormais par courriel, pour ne plus rien manquer.
- **Avant de signaler une absence**, si la connexion est mauvaise, l'enseignant ne lit plus une phrase qui peut être
  fausse : il lit que la suite n'a pas pu être lue, avec un lien « Réessayer ».
- **À essayer une fois installé.**
  1. Sur une séance où vous pouvez faire l'essai, avec au moins un élève, laissez un collègue accepter le remplacement.
  2. Faites-le entrer puis sortir de la salle plus d'une minute.
  3. Vérifiez que les autres enseignants reçoivent l'alerte, et que l'élève qui attend lit qu'un remplaçant est
     recherché.
- **À savoir.** Le courriel « séance annulée », qui existait déjà, ne donne pas encore la raison : il faudra un petit
  ajout si vous le voulez.
