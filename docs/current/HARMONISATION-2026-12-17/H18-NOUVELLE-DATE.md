# H18 : un cours manqué n'est jamais perdu, la famille prévenue, une nouvelle date toujours fixée (18/12/2026)

> **Amendé le 25/12/2026** : l'application ne fixe plus jamais la nouvelle date elle-même. Tout ce qui dit ici « l'application
> fixe la date » est caduc ; la règle est dans `NOUVELLE-DATE-JAMAIS-SEULE.md`.

Directeur, 18/12 : « Comme les remplacements pour être sûr que l'élève ne manque jamais ses cours. » Règle du 03/11/2026,
non reposée : sans remplaçant prêt, le titulaire garde la séance et l'appel reste ouvert ; le premier qui entre ferme la
porte à l'autre ; à 30 minutes sans enseignant en classe, la séance est repoussée et rattrapée plus tard avec
l'enseignant, sans remboursement ; un élève absent à cette séance la paie quand même. **La facture d'une séance
reportée ne change pas : ce lot ne touche à aucune somme.**

Branche `claude/h18-nouvelle-date`, PR brouillon #1022. Production lue en lecture seule
(projet `gggmtelinlpseweouyav`) ; rien n'y a été écrit, installé ni envoyé.

## 0. Ce qui est faux, bloqué ou non prouvé

1. **Rien n'est installé ni fusionné.** La migration `20261219400000_h18_nouvelle_date.sql` attend le pilote. Elle
   exige H17 (`20261219200000`) installée : son préflight refuse de s'installer sinon, et refuse aussi si l'un des cinq
   corps de production remplacés a changé depuis la lecture du 18/12. Relu en production l'après-midi du 18/12, après la
   fusion de H16 : H17 est installée, les cinq corps sont toujours ceux attendus, 15 reports sans date. Les textes du téléphone et du courriel ne partent
   qu'après le redéploiement des fonctions `push-envoi` et `courriels-envoi` (textes partagés modifiés) ; sans lui, les
   événements nouveaux restent dans la cloche seulement.
2. **Non prouvé en production** : rien de ce lot n'a tourné chez une vraie personne. Preuves locales seulement :
   Postgres 16 nu (`stub_auth`, toutes les migrations, scénario H18 : 40 vérifications), tests Flutter, tests Deno des
   textes du téléphone et des courriels. Le push, la cloche et le courriel de « nouvelle date fixée » ne sont prouvés
   qu'en base locale.
3. **Les 15 séances déjà reportées (lues le 18/12) restent à la direction seule (décision du pilote, 18/12).** Elles
   n'ont pas d'échéance (la colonne naît avec ce lot) : l'application ne leur a promis aucune date. Après installation,
   ni leur enseignant (« Aujourd'hui ») ni leur famille (accueil) ne les lisent ; la direction les lit dans le planning,
   comme avant ce lot, et peut toujours fixer une date (la famille lit alors la nouvelle date). Raison : quatre d'entre
   elles sont celles d'une vraie famille (vendredis 20/11, 27/11, 04/12 et 11/12) et l'on ne sait pas si ces cours ont
   eu lieu hors de la salle ; montrer « Nouvelle date à venir » sans mécanisme qui la fixe serait une promesse fausse.
   Question posée au directeur. Contrôle : section « D bis » du scénario.
4. **Les deux réglages nouveaux ne se règlent pas encore depuis l'application.** `seances_reportees.delai_heures` (48)
   et `seances_reportees.preavis_heures` (24) sont dans les réglages de la direction en base, validés par un
   déclencheur, mais la page des réglages de la direction est hors de ma zone (H16) : à y ajouter.
5. **Hors de ma zone, à faire par le pilote** :
   - ajouter `supabase/tests/scenarios_h18_nouvelle_date.sql` à la liste de `.github/workflows/ci.yml` (`.github/`
     interdit) ;
   - ajouter à la compétence `mots-rewayah` (`.claude/` interdit) : « Confirmer cette date », « Choisir une autre
     date », « Choisir la nouvelle date », « Date proposée », « Nouvelle date fixée » (gestes de l'enseignant et de la
     direction sur une séance reportée ; jamais « rattrapage ») ;
   - la page des règles (H16) dit encore, au point de la séance non tenue, que la direction fixe la nouvelle date : c'est
     maintenant l'enseignant, la direction, ou l'application à l'échéance ;
   - l'introduction de la section « Séances reportées » du planning n'a pas changé (sa source dit « ne pas modifier
     sans nouvel accord ») : elle reste vraie pour la direction.
6. **Connu, non changé** : pour une absence automatique (un remplaçant prêt, pris dans la même seconde), la direction
   reçoit toujours « l'enseignant n'est pas dans la salle, un remplaçant est recherché » alors qu'il est déjà trouvé.
   Comportement antérieur, texte de la direction ; la famille, elle, ne reçoit plus que « un remplaçant arrive ».
7. **ELV-2 n'est pas dans ce lot** : dans la salle, l'élève lit toujours « Votre enseignant arrive bientôt. »
8. **Neuf scénarios SQL échouent avant comme après ce lot** (aucun ne passe de vert à rouge) : `calendrier_pauses`,
   `cand_l1_socle`, `fuseaux_connus`, `ge_socle`, `mix_s1`, `photo_candidature_figee`, `photo_lecture_courante`,
   `reglages_classes`, `x2_15_incidents`. Comparaison complète des 489 scénarios, base sans H18 contre base avec H18.
9. **Quatre anciens scénarios ont été réécrits** parce que le comportement change exprès (§5).
10. **Captures** : données de démonstration, pas la production (`docs/current/captures/E2E/h18-nouvelle-date/`).

## 1. Pour le directeur

**Ce qui change pour les familles et les élèves.**

- Quand l'enseignant n'est pas dans la salle et qu'aucun collègue ne s'est encore proposé, la famille (le parent, ou
  l'élève adulte) reçoit **un seul** message : « L'enseignant n'est pas encore dans la salle : un remplaçant est
  recherché. » L'élève dans la salle lit qu'il doit y rester. Si l'enseignant entre à l'heure, personne ne reçoit rien.
- Quand un remplaçant prend le cours, la famille reçoit : « Un remplaçant arrive pour donner le cours. » Jamais deux
  messages pour la même chose : si un remplaçant est trouvé tout de suite, la famille ne lit pas d'abord « on cherche ».
- Si personne n'entre à 30 minutes, la séance est reportée, comme avant. **Nouveau** : sur l'accueil de la famille, une
  carte dit « Séance reportée · Nouvelle date à venir », puis, dès que la date est fixée, « Séance reportée · Nouvelle
  date fixée : la séance aura lieu le …, avec l'enseignant de la classe, date fixée par l'enseignant (ou la direction,
  ou l'application) le … ». La famille reçoit aussi un message et un courriel le jour où la date est fixée. La carte
  reste jusqu'à la fin de la nouvelle séance.

**Ce qui change pour l'enseignant.** Le jour où sa séance est reportée, une carte apparaît dans « Aujourd'hui » :
l'application lui **propose une date** (même heure que la classe, premier jour où lui et tous ses élèves sont libres,
au moins trois jours plus tard) et lui dit : « Sans geste de votre part avant le …, l'application fixe cette date et
prévient la classe. » Il touche « Confirmer cette date », ou « Choisir une autre date » (au moins 24 heures à l'avance).
La nouvelle séance entre dans sa journée comme une autre.

**Ce qui change pour vous.** Le planning garde la liste « Séances reportées » et son nombre (le tableau de bord avait
déjà ce nombre : aucune case ajoutée). Chaque ligne dit maintenant ce qui va se passer : « L'application fixera le …
si personne ne le fait avant le … ». Vous pouvez toujours fixer la date vous-même. Si l'application ne trouve aucun
moment libre dans les quatre semaines, ou si l'enseignant n'a plus la classe, vous recevez une seule fois « Une séance
reportée attend sa nouvelle date : fixez-la dans le planning ».

**Deux valeurs choisies pour vous, réglables plus tard** : 48 heures laissées à l'enseignant pour confirmer ou choisir
avant que l'application fixe la date ; jamais une nouvelle date à moins de 24 heures (sur le modèle du préavis
d'absence d'un jour). Aujourd'hui elles ne se changent pas depuis votre page des réglages (à ajouter).

**Ce que vous devez décider** : les 14 séances déjà reportées depuis le 20/11 n'ont pas de délai. Voulez-vous que
l'application leur applique la même règle (fixées seules dans 48 heures si l'enseignant ne fait rien) ? Sans réponse,
elles restent proposées à l'enseignant et dans votre planning, et rien ne se fixe seul.

**À essayer vous-même, après l'installation** (une classe d'essai, deux téléphones, un enseignant qui n'entre pas) :

1. Quelques minutes après le début, le téléphone du parent affiche « L'enseignant n'est pas encore dans la salle : un
   remplaçant est recherché. » Une seule fois.
2. À 30 minutes, la séance est reportée. Sur l'accueil du parent : « Séance reportée · Nouvelle date à venir ».
3. Sur le téléphone de l'enseignant, « Aujourd'hui » montre la carte avec la date proposée. Il touche « Confirmer
   cette date ».
4. Le parent reçoit « Séance reportée : la nouvelle date est fixée au … » et la carte de son accueil le dit. Le
   planning n'a plus la ligne.

## 2. Carte des conséquences (écrite avant le code, vérifiée maillon par maillon)

Ordre de chaque ligne : serveur → objet → listes → compteurs → famille → enseignant → direction → emploi du temps et
salle → où l'on se retrouve.

### G1. Le titulaire a perdu la séance, personne n'est prêt (échéance de la pré-alerte, avant T+30)

- **Serveur** : étape c de `private.remplacement_auto_passer`, branche « aucun prêt » → `private.seance_attente_prevenir`.
- **Objet** : une ligne dans `public.seances_attente_prevenue` (une par séance, clé primaire : jamais deux fois).
- **Listes, compteurs** : inchangés.
- **Famille** : `titulaire_en_retard`, portée `foyer` (tuteurs) et `soi` (élève) ; cloche et push ; aucun courriel
  (H3). Texte : « L'enseignant n'est pas encore dans la salle : un remplaçant est recherché. » (élève : restez dans la
  salle).
- **Enseignant** : inchangé (H17 : le titulaire est prévenu, l'appel aux remplaçants reste ouvert).
- **Direction** : inchangée (son alerte de l'étape d reste).
- **Emploi du temps, salle** : inchangés ; la salle reste ouverte.
- **Où l'on se retrouve** : la cloche ouvre la séance de la famille.
- **Absence déclarée à la main après le début** : la même fonction, le même marqueur : une seule phrase par séance.
- **Le titulaire entre avant** : l'étape c ne le touche pas : aucun message.

### G2. Un remplaçant prend le cours après le début

- **Serveur** : `private.notifier_classe_remplacements` (déclencheur différé), branche « séance commencée ».
- **Objet** : la prise (circuit existant, H17).
- **Famille** : `remplacant_arrive`, portées `foyer` et `soi` ; cloche et push. « Un remplaçant arrive pour donner le
  cours. » L'absence automatique (un prêt, pris dans la même transaction) ne dit plus d'abord « personne ».
- **Enseignant** : H17 (« La séance vous est confiée »).
- **Direction** : inchangée.
- **Salle** : le premier qui entre ferme la porte (H2).

### G3. T+30 sans enseignant : le report

- **Serveur** : étape e de `private.remplacement_auto_passer`.
- **Objet** : `public.seances_reportees` porte maintenant `echeance` (report + `seances_reportees.delai_heures`, 48 h)
  et `date_proposee` (même heure locale de la classe, premier jour libre à partir de report + délai + préavis, soit
  72 h, dans une borne de recherche de 28 jours ; libre = ni jour fermé, ni autre séance de l'enseignant ou d'un élève,
  ni déjà une séance de la classe ce jour-là).
- **Listes** : la ligne entre dans « Séances reportées » du planning (`public.lister_seances_reportees`, qui rend aussi
  la proposition, l'échéance et la relance) ; dans « Aujourd'hui » de l'enseignant titulaire qui a toujours la classe
  (`public.mes_seances_reportees`) ; sur l'accueil de la famille (`public.seances_reportees_famille`).
- **Compteurs** : le nombre de la section du planning ; le compteur existant du tableau de bord
  (`classes.seancesReportees`, séances reportées sans nouvelle date).
- **Famille** : `seance_reportee` (existant : cloche, push, courriel) ; carte « Nouvelle date à venir ».
- **Enseignant** : `seance_reportee` (existant, texte de l'équipe « fixez la nouvelle date dans l'application », vrai
  désormais) ; carte avec la date proposée et l'échéance.
- **Direction** : courriel existant ; ligne « L'application fixera le … si personne ne le fait avant le … ».
- **Emploi du temps** : l'ancienne séance est non tenue (existant). Aucune somme ne bouge.
- **Où l'on se retrouve** : enseignant, sa carte dans « Aujourd'hui » ; famille, son accueil.

### G4. L'enseignant confirme la date proposée, ou en choisit une autre

- **Serveur** : `public.fixer_nouvelle_date_seance(report, début)`, la même fonction que la direction : la garde
  admet l'enseignant titulaire qui enseigne toujours la classe, et exige le préavis
  (`seances_reportees.preavis_heures`). Écriture par `private.seance_reportee_fixer`.
- **Objet** : une nouvelle séance (même classe, même durée, l'enseignant de la classe, les élèves inscrits) ; le report
  porte `seance_nouvelle_id`, `fixee_le`, `fixee_par`, `fixee_par_role = 'enseignant'` : la phrase « date fixée par
  l'enseignant le … » se lit sur l'objet, la même partout.
- **Listes** : la ligne quitte le planning et la carte de l'enseignant ; la carte de la famille passe à « Nouvelle date
  fixée » jusqu'à la fin de la nouvelle séance.
- **Compteurs** : −1 au planning et au tableau de bord.
- **Famille** : `seance_reportee_fixee`, portées `foyer` et `soi` ; cloche, push, courriel (tuteur et élève majeur,
  comme `seance_reportee`) ; remplace `seance_deplacee` pour ce cas.
- **Enseignant** : la carte affiche « Nouvelle date fixée par vous : … La classe est prévenue. » ; la séance entre
  dans sa journée.
- **Direction** : la ligne disparaît.
- **Emploi du temps et salle** : la nouvelle séance s'ouvre comme une autre.
- **Refus** (rien n'est écrit, une phrase sur la carte ou dans la feuille) : trop proche (avec le nombre d'heures),
  vous n'enseignez plus cette classe, chevauchement, date passée, déjà fixée, classe close, jour fermé.
- **Hors ligne** : la carte le dit, aucun bouton.

### G5. La direction fixe la date

Comme G4, `fixee_par_role = 'direction'` ; la famille lit « date fixée par la direction ». La feuille de la direction
est préremplie avec la date proposée.

### G6. L'échéance passe sans geste

- **Serveur** : nouvelle étape f de `private.remplacement_auto_passer` (sortie rapide dans
  `private.remplacement_auto_a_faire`).
- **Si** la classe est ouverte, a toujours le même titulaire actif, et une date libre existe : l'application fixe la
  date (`fixee_par` vide, `fixee_par_role = 'application'`), puis tout G4 ; la famille lit « date fixée par
  l'application ».
- **Sinon** : `relance_le` est écrit (une seule fois) ; la direction reçoit `seance_reportee_sans_date` (cloche et
  push) ; la ligne du planning dit « Aucun moment libre trouvé par l'application : fixez la date vous-même » ; la carte
  de l'enseignant dit que la direction est prévenue et qu'il peut encore la fixer.

### G7. Les reports d'avant H18

Sans échéance : pas d'étape f. L'enseignant voit une proposition calculée au moment de la lecture ; la direction, « Date
proposée : … » ; la famille, « Nouvelle date à venir ». Voir §0, point 3.

## 3. Migration

| Ordre | Fichier | DELETE | DROP | TRUNCATE |
| :--- | :--- | :--- | :--- | :--- |
| 1 | `supabase/migrations/20261219400000_h18_nouvelle_date.sql` (md5 du fichier `21a61d977cf0b7b5cfee765af9aabc25`) | 0 | 2 | 0 |

Les deux `DROP` sont des réécritures de CHECK, seule exception admise, nommées en tête du fichier :
`seances_reportees_fixee_check` (l'application fixe une date sans personne) et `notifications_evenement_check` (deux
événements nouveaux). Le mot `DELETE` et le mot `TRUNCATE` n'apparaissent qu'une fois, dans l'en-tête qui les compte.
Aucune donnée de personne écrite : des lignes de réglage (`public.app_config`) et de routage
(`private.notification_courriel`, `private.push_evenements`). Table nouvelle `public.seances_attente_prevenue` : RLS
active, aucune politique, aucun droit d'API. Sans `BEGIN`/`COMMIT` de premier niveau ; rejouable.

Préflight : H17 installée ; fonctions appelées présentes ; `md5(prosrc)` de chaque corps remplacé égal à la production
du 18/12 (« avant ») ou à ce lot (« après ») ; forme du CHECK attendue.

| Fonction remplacée | md5(prosrc) production avant |
| :--- | :--- |
| `private.remplacement_auto_passer(timestamptz)` | `bced947c83a10bc81ba7349d9b9e7507` |
| `private.remplacement_auto_a_faire(timestamptz,integer,integer,integer)` | `4f221e8e26541c564527d13ffc6e0c0c` |
| `private.notifier_classe_remplacements()` | `384c513c48ece75b3ffa239c95520a39` |
| `public.fixer_nouvelle_date_seance(uuid,timestamptz)` | `8925c785310fb7ed090a88e7e2b88e07` |
| `public.lister_seances_reportees()` | `626198a2f148f0bacd227c1d53935c87` |

Attendu après installation (relevé sur la base locale) :

| Fonction | md5(prosrc) | md5(pg_get_functiondef) | proacl |
| :--- | :--- | :--- | :--- |
| `private.notifier_classe_remplacements()` | `4c49fa0031b60504bae78aefcc3e60c7` | `964e0b60dfddeb524e66bd14a4eaafb1` | `{postgres=X/postgres}` |
| `private.remplacement_auto_a_faire(timestamptz,int,int,int)` | `17175cb04a54944f6d413745cef417a9` | `1bb52cdbea7d1dbf85ee80b6a3187cfd` | `{postgres=X/postgres}` |
| `private.remplacement_auto_passer(timestamptz)` | `2ab819630d7e4b8265924f67c9833a5b` | `ff123d55fcda47f312fac33a9760c74d` | `{postgres=X/postgres}` |
| `private.seance_attente_prevenir(uuid)` | `e9c7d0eba5b4251044fa4ccfde1bb1c7` | `e2af8f6842def5ad1061f580216fe2df` | `{postgres=X/postgres}` |
| `private.seance_reportee_fixer(uuid,timestamptz,uuid,text)` | `a8c47ed9275f043566433cf0a515a2fd` | `64fa87a9f6e69a3c6d6781857ca8e566` | `{postgres=X/postgres}` |
| `private.seance_reportee_libre(uuid,timestamptz)` | `e32b2fa27d00a7f7bd76f935e7ecdd17` | `e60b61e693af9a1fb0818587c171d6b5` | `{postgres=X/postgres}` |
| `private.seance_reportee_proposer(uuid,timestamptz)` | `3a87bf9b798b5c1f81ccf3812ffe5956` | `7baae626a22985f7cd257b1aa73d5bb9` | `{postgres=X/postgres}` |
| `private.seance_reportee_proposition(uuid,timestamptz)` | `66558f6fe7eb007f4c4797bbf9c31df5` | `f3b8127b72b37595db5704d5fc6d02ba` | `{postgres=X/postgres}` |
| `private.seances_reportees_reglage(text)` | `e3efd6ba53cbef43b021722d3b957500` | `c670beeeb2a3780257faf2ee288743a0` | `{postgres=X/postgres}` |
| `private.seances_reportees_reglages_valider()` | `cc8e0ca0d732df6a25145acab8bac3f2` | `caffc0b0db0f308977b3abb151e6a1de` | `{postgres=X/postgres}` |
| `public.fixer_nouvelle_date_seance(uuid,timestamptz)` | `cdfc1ec678383d85fbaa890bf80d9e41` | `d35f49ca6322cd9fd3bec8c11148023b` | `{postgres=X/postgres,authenticated=X/postgres,service_role=X/postgres}` |
| `public.lister_seances_reportees()` | `c986cdb28c50dec486dedc7387aeaa17` | `78767df5731d1d686e2b7ed4817a8881` | idem |
| `public.mes_seances_reportees()` | `35d9e794a8c65d64ea843d944f5bec9a` | `5abbefba604a35ca417a26b7da97df5e` | idem |
| `public.seances_reportees_famille()` | `c3ec72293cb0b5f5a51b89f8b0c3a39b` | `02e9d2b4434fcbf252f195cd36d8b9f3` | idem |

Le propriétaire en production peut différer de `postgres` dans `proacl` : comparer les droits (`anon` jamais,
`agent_ro` jamais, `authenticated` seulement sur les quatre fonctions `public`).

## 4. Décisions prises par l'agent (règle 8 : la réponse est dans une règle écrite ou l'intérêt évident de l'élève)

- **48 heures** laissées à l'enseignant : assez pour qu'il voie sa journée du lendemain, assez court pour que la
  famille ait sa date dans la semaine. Réglage de la direction, pas une constante.
- **24 heures de préavis** au moins pour une nouvelle date : modèle existant du préavis d'absence d'un jour
  (`absence_periode.preavis_jours = 1`). Réglage de la direction.
- **Même heure locale de la classe** pour la proposition : la famille a déjà organisé cette heure-là.
- **28 jours** de recherche : borne technique, pas une valeur de la direction ; au-delà, la direction est relancée.
- **« La classe est prévenue »** dans les phrases de l'enseignant (pas « la famille ») : vrai aussi pour une classe
  d'adultes, et le mot de la section existante du planning.
- **Aucune case nouvelle au tableau de bord** : le compteur existant dit déjà « séances reportées sans nouvelle date ».
- **Avant T+30, une seule phrase à la famille**, réutilisant les événements existants (`titulaire_en_retard`,
  `remplacant_arrive`) ; aucun courriel (arbitrage du 17/12 : incidents de séance par push et cloche).

## 5. Anciens scénarios réécrits (le comportement change exprès)

- `scenarios_h17_bout_en_bout.sql`, maillon 2 : la famille reçoit 0 `titulaire_en_retard` et 1 `remplacant_arrive`
  pour une absence automatique (une phrase par fait).
- `scenarios_h2_presence.sql`, cycle 3 : au plus un `titulaire_en_retard` à la famille, `remplacant_arrive` des deux
  côtés.
- `scenarios_remplacement_auto.sql`, minute 8 : la famille n'est plus prévenue de `titulaire_en_retard` pour une
  absence automatique ; la direction l'est toujours.
- `scenarios_snt_seance_non_tenue.sql` §7 : l'« autre enseignant » est R4 ; le tuteur reçoit `seance_reportee_fixee`
  au lieu de `seance_deplacee`.

## 6. Écrans et textes

- Enseignant, « Aujourd'hui » : carte « Séance reportée · Nouvelle date à venir » (`lib/features/journee/carte_nouvelle_date.dart`),
  placée après les remplacements ; bouton secondaire à trois formes (repos, attente, réussite) ; erreur, vide (rien),
  hors ligne.
- Famille et élève adulte, accueil : `lib/features/accueil_famille/seances_reportees_famille.dart` ; erreur avec
  phrase, vide (rien).
- Direction, planning : phrase de proposition sur chaque ligne ; feuille préremplie.
- Cloche : quatre textes (`contenu_notification.dart`) ; push : `remplacant_arrive`, `seance_reportee_fixee`,
  `seance_reportee_sans_date`, `titulaire_en_retard` portée `foyer` ; courriel `seance_reportee_fixee` en fr, en, ar,
  es, pt.
- 33 clés `h18.*` en fr, en, ar, déclarées dans `tool/libelles_sources.json` ; nombre et unité liés par une espace
  insécable.

Captures R3 (vraies polices, `docs/current/captures/E2E/h18-nouvelle-date/`, `test/features/h18_captures_test.dart`) :
enseignant, famille, direction ; 390 en français ; 1280 et 1440 en français et en arabe.

## 7. Vérifications locales

- Base : scénario H18 « H18 OK » ; H17, H2, H15, notifications des classes, SNT, remplacement automatique rejoués
  verts ; comparaison des 489 scénarios avant/après : aucun ne passe de vert à rouge (§0, point 8).
- Deno `supabase/functions/_shared/` : 401 réussis, 0 échec.
- Base après fusion de `main` (H16 compris) : H18, H17, H16, SNT, remplacement automatique, H2, H15, notifications des
  classes, fuseau de sortie, A3-bis, absence par période : verts ; empreintes des 14 fonctions identiques au tableau §3.
- Flutter : `dart analyze --fatal-infos` sans remarque ; suite complète en deux passes (la première arrêtée par la
  limite de temps vers les tests du Coran, la seconde a repris à partir de là) : deux échecs trouvés, tous deux dus à
  ce lot et corrigés (unités insécables, domaine arabe `h18`), puis rejoués verts ; tests H18, planning, i18n rejoués
  verts après la fusion de `main`.
- `verifier_jetons`, `verifier_conversations`, `trier_libelles_sources --verifier` : verts.
