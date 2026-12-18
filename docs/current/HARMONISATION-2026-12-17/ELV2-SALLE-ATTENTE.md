# ELV-2-BIS : dans la salle, l'élève lit ce qui se passe vraiment ; une séance annulée dit pourquoi, partout (18/12/2026)

Lot confié par le pilote le 18/12/2026 : la pancarte de l'élève (et celle du tuteur qui observe) dit la vérité lue au
serveur (enseignant attendu, remplaçant recherché, remplaçant qui arrive, séance reportée, séance annulée) ; le motif
de l'annulation (H18-BIS) se lit sous « Annulée » partout où l'enseignant, la famille ou l'élève voient la séance.

Branche `claude/elv2-salle-attente`, partie de `main` à `44f842da4a`. Production lue en lecture seule (projet
`gggmtelinlpseweouyav`) ; rien n'y a été écrit, installé ni envoyé.

**La pull request n'a pas pu être ouverte par l'agent** : l'outil GitHub de création de PR a répondu deux fois
« 403 Resource not accessible by integration ». La branche est poussée ; au pilote d'ouvrir la PR brouillon vers
`main` (aucun contournement tenté).

## 0. Ce qui est faux, bloqué ou non prouvé

1. **Rien n'est installé ni fusionné.** La migration `20261220400000_elv2_salle_attente.sql` attend le pilote. Tant
   qu'elle n'est pas installée, l'application se comporte comme avant : la salle garde sa phrase d'avant (la lecture
   échoue, l'écran se replie, rien ne casse) et les séances annulées gardent « Motif non communiqué ».
2. **Non prouvé en production.** Preuves locales seulement : Postgres 16 nu (`stub_auth`, toutes les migrations, la
   migration du lot deux fois de suite, le scénario du lot : 30 vérifications vertes ; 33 scénarios voisins rejoués),
   tests Flutter, captures.
3. **Le scénario `supabase/tests/scenarios_elv2_salle_attente.sql` n'est pas dans `.github/workflows/ci.yml`**
   (`.github/` interdit) : au pilote de l'ajouter.
4. **Trois anciens scénarios retouchés, exprès** : `scenarios_age_genre_classe.sql`, `scenarios_drapeaux.sql`,
   `scenarios_historique_classe_seance.sql` vérifiaient « telle colonne est la dernière de la vue » ; les deux colonnes
   ajoutées à la fin (`motif_annulation`, `motif_annulation_code`) sont exclues de ce contrôle, comme les colonnes
   ajoutées avant elles. Ce qu'ils vérifient n'a pas changé ; chacun est vert avant et après la migration.
5. **Le texte libre de la direction devient lisible** par l'enseignant et par les familles, tel qu'il a été tapé.
   Relevé de production du 18/12 (lecture seule) : 28 séances annulées portent un motif (13 de fermeture de classe,
   15 en texte libre), 82 n'en ont pas. Parmi les textes libres, quelques fautes de frappe (`nnnn`, `LLLL`) ; elles
   appartiennent toutes à des classes fermées, que les familles ne voient plus (la vue des familles s'arrête à la date
   de fermeture de la classe) ; un enseignant pourrait encore les lire. Rien n'a été corrigé en base (aucune écriture).
   Le texte libre n'est pas traduit : en arabe ou en anglais, il reste dans la langue où la direction l'a écrit.
6. **Laissé tel quel, à savoir** (hors du lot ou hors d'atteinte sans changer autre chose) :
   - la page **Classes** de l'enseignant n'affiche pas les séances annulées (elle les écarte déjà) : rien à y ajouter ;
   - la **fiche de séance** de l'enseignant n'existe pas pour une séance annulée (la salle la refuse) ; l'enseignant
     qui ouvre une salle annulée lit « Ce cours ne vous est pas ouvert en ce moment » et « Cette séance est annulée. »,
     sans le motif (la lecture du lot est réservée à l'élève et à son tuteur ; le serveur refuse l'enseignant, l'écran
     garde alors sa phrase) ;
   - l'**historique de l'enseignant** (la vue de l'historique d'une classe) ne liste que les séances tenues ;
   - l'**Espace Classe** (`tc_espace_groupe`) dit toujours « non annulée » : ce module lit une valeur figée, pas la
     séance ; non branché sur ce lot ;
   - l'**espace de l'élève adulte** n'affiche aucune séance annulée ; rien à y ajouter ;
   - dans les **listes de l'historique** (famille, élève), la ligne garde sa pastille « Annulée » sans le motif : la
     ligne entière ouvre le détail, et un lien « Lire la suite » dans une ligne qui se touche serait un bouton dans un
     bouton. Le **détail** de la séance (famille) dit le motif ;
   - **dans la salle**, le motif s'affiche en entier sous le titre de l'attente, sans « Lire la suite » (la scène
     d'attente n'a pas de lien ; le motif fait au plus 300 signes) ;
   - la salle relit l'état toutes les **20 secondes**, seulement tant que l'élève ou le tuteur y est seul ; une valeur
     écrite dans le code, pas un réglage de la direction : c'est un rythme technique de lecture, pas une durée que la
     direction règle (règle 1 : aucune durée de la direction n'est concernée) ;
   - **es et pt** n'existent pas dans `assets/i18n/` (seuls fr, en, ar existent) : les phrases nouvelles ne sont écrites
     qu'en français, anglais et arabe ;
   - **mots-rewayah** (`.claude/` interdit hors de mon arbre) : aucun mot nouveau, seulement des phrases avec des mots
     déjà en usage (« accès suspendu », « remplaçant », « Séance reportée · Nouvelle date à venir »).

## 1. Pour le directeur

**Ce qui change pour l'élève et sa famille, dans la salle.** Quand l'élève attend seul dans la salle, Praxis tient une
pancarte qui dit ce qui se passe vraiment, vérifié à l'instant puis toutes les vingt secondes :

- l'enseignant de la classe n'est pas encore là et rien d'autre ne se passe : la phrase d'avant (« Votre enseignant
  arrive bientôt. ») ;
- l'enseignant n'est pas là et l'école cherche un remplaçant : « L'enseignant n'est pas encore dans la salle : un
  remplaçant est recherché. » La salle ne nomme plus l'enseignant attendu ;
- un remplaçant a accepté : « Un remplaçant arrive : restez dans la salle. » ; à un enfant : « Un remplaçant arrive :
  reste dans la salle. » ;
- la séance est reportée : « Séance reportée · Nouvelle date à venir », ou « Séance reportée · Nouvelle date fixée »
  avec la date quand elle est connue ;
- la séance est annulée : « Séance annulée », avec son motif dessous.

Aucun délai n'est promis, le mot « rattrapage » n'apparaît nulle part, et un enfant n'entend jamais parler d'argent.
Le tuteur qui regarde la séance lit les mêmes faits, avec le rappel que son micro et sa caméra restent fermés.

**Ce qui change partout ailleurs : une séance annulée dit pourquoi.** Sous « Annulée », la raison écrite sur la séance :

- pour l'enseignant, dans « Aujourd'hui » ;
- pour la famille, sur l'accueil (le bloc de la séance et la dernière séance), dans la page de la classe (la carte de
  la prochaine séance et le planning) et dans le détail d'une séance de l'historique ;
- pour l'élève, sur son accueil.

Une raison connue de l'application se dit dans la langue de la personne, avec ses mots : par exemple, quand l'accès
de tous les élèves était suspendu, l'enseignant lit « Aucun élève de la classe ne pouvait entrer (accès suspendu) :
pas de remplacement ni de report. », la famille « L'accès à cette classe était suspendu : pas de remplacement ni de
report. » et un enfant « L'accès à cette classe était fermé : il n'y a pas eu de cours. Ton tuteur peut gérer
l'accès. ». Quand une classe est fermée, on lit « La classe est fermée : » suivi de votre motif. Un motif que vous avez
écrit vous-même se lit tel quel. Un texte long montre trois lignes, puis « Lire la suite » ouvre le texte entier.

L'aide sous le champ du motif, dans les réglages d'une classe, dit maintenant : « L'enseignant et les familles le
lisent avec les séances annulées ; il est aussi gardé dans le journal. »

**À essayer, une fois installé.** Sur une séance annulée d'une classe que vous fermez avec un motif : ouvrir
« Aujourd'hui » comme enseignant, l'accueil et la page de la classe comme parent ; lire le motif, toucher « Lire la
suite » s'il est long. Pour la salle : la prochaine fois qu'un enseignant est en retard et qu'un remplaçant est
recherché, regarder ce que lit l'élève qui attend.

**À décider.** Rien. Les fautes de frappe des anciens motifs (point 5 du §0) peuvent être corrigées dans les réglages
de la classe si vous le souhaitez ; elles ne sont visibles que de l'enseignant.

## 2. La chaîne du geste (règle 2)

| Maillon | Avant | Après |
| :--- | :--- | :--- |
| Ce que le serveur sait | remplacements, reports, annulations et motifs, en base | inchangé (aucune écriture) |
| Ce que la salle lit | rien (la phrase ne dépendait que de qui est là) | `salle_etat_attente(p_session)`, lecture seule, réservée à l'élève de la séance et à un tuteur de son foyer |
| Pancarte de l'élève, du tuteur | « enseignant bientôt » quoi qu'il arrive | l'état servi, relu toutes les 20 s tant qu'il est seul ; s'arrête dès que quelqu'un entre, à la fin, et avec la page |
| Salle refusée « annulée » | « Cette séance est annulée. » | la même phrase en titre, le motif dessous quand le serveur le dit |
| Vues des séances (famille, élève, enseignant) | `motif_annulation` absent | deux colonnes à la fin : le texte (sans le préfixe technique de fermeture) et le code |
| Écrans | « Motif non communiqué » | le motif, traduit s'il a un code, tel quel sinon ; résumé puis « Lire la suite » |
| Ce que voient les autres rôles | inchangé | l'agent de contrôle masqué ne lit pas le motif (`agent_identite_masquee()`), comme les autres données de personnes ; une séance « sans élève » ne livre que son code, jamais un texte |

## 3. Serveur

Migration `supabase/migrations/20261220400000_elv2_salle_attente.sql` (387 lignes, ASCII seulement, rejouable,
**0 DROP, 0 DELETE, 0 TRUNCATE**, aucun BEGIN ni COMMIT de premier niveau, aucune donnée écrite).

**Préflight** (refuse et s'arrête sinon) : tables `seances_sans_eleve`, `seances_reportees`, `remplacements_seance`,
`remplacements_preparation` ; colonnes `seances_reportees.seance_nouvelle_id`, `remplacements_preparation.cycle`,
`groupes.nature_fermeture`, `sessions.motif_annulation` ; fonctions `app_role()`, `app_account_valid()`,
`agent_identite_masquee()` ; empreintes md5 des corps lus :

| Objet | md5 attendu |
| :--- | :--- |
| `private.acces_eleves_seance(uuid)` (`prosrc`) | `6ef8c50c7c1443bb6e7acdb6be8520af` |
| `public.est_du_foyer(uuid)` (`prosrc`) | `1ba5b091a750892c41259d3b3d26c282` |
| `public.mes_seances_v` (`pg_get_viewdef(oid, true)`) avant | `30b1225362c7bfec187e2d0270b0559b` |
| `public.mes_seances_enseignant_v` (`pg_get_viewdef(oid, true)`) avant | `9b2d1554151de5dde36d82df96d9b242` |

Les empreintes « avant » des deux vues sont celles de la production, lues le 18/12 (identiques à `main`). Le préflight
accepte aussi l'empreinte « après » (migration rejouée).

**Vues** (`CREATE OR REPLACE VIEW … WITH (security_barrier = true)`, corps de `20261213200100_age_genre_classe.sql`
recopié mot pour mot, deux colonnes ajoutées à la fin ; le diff des `pg_get_viewdef` avant/après ne montre que ces
deux colonnes) :

| Vue | md5 après | Colonnes ajoutées |
| :--- | :--- | :--- |
| `public.mes_seances_v` | `14bd21f3c64eec6822f7c3b993235b4e` | `motif_annulation`, `motif_annulation_code` (le motif masqué à l'agent de contrôle) |
| `public.mes_seances_enseignant_v` | `c9ac9ab2e33e7ca4fbbeb4980b7f5875` | `motif_annulation`, `motif_annulation_code` |

`motif_annulation` : NULL hors annulation ; NULL pour une séance « sans élève » (le code suffit) ; pour une fermeture
de classe, le texte de la direction après « ) : » (sans le préfixe technique) ; sinon le texte, sans espaces au bord.
`motif_annulation_code` : le code de `seances_sans_eleve` (`acces_suspendu`, `aucun_eleve`), `classe_fermee` pour une
fermeture, sinon NULL.

**Fonction** `public.salle_etat_attente(p_session uuid) RETURNS jsonb`, `plpgsql STABLE SECURITY DEFINER`,
`SET search_path = ''`, md5 du corps (`prosrc`) : **`59eef0858ac6d3f7b5ffce304b4477c3`**. `REVOKE ALL … FROM PUBLIC,
anon, agent_ro` ; `GRANT EXECUTE … TO authenticated`.

- Porte (exigence positive) : compte valide, et soit l'élève inscrit à la séance (`private.acces_eleves_seance`),
  soit un tuteur dont le foyer a un élève de la séance (`public.est_du_foyer`). Sinon, et aussi pour une séance
  inconnue ou supprimée : `SalleAttenteNonAutorisee` (42501), la même erreur (on ne devine pas qu'une séance existe).
- États, dans cet ordre : `annulee` (`motif`, `motif_code`, `depuis`) ; `reportee` (`depuis`, `nouvelle_debut` si la
  nouvelle séance existe, n'est ni supprimée ni annulée) ; `terminee` ; dernier événement de remplacement `pris` ou
  `designe_admin` → `remplacant_arrive`, `absence_declaree` → `remplacant_cherche` ; pré-alerte ouverte du cycle
  courant → `remplacant_cherche` ; sinon `attente_titulaire`. Aucun délai n'est rendu.

**Postflight** : les deux colonnes sont les dernières, `security_barrier` gardé, `anon` sans SELECT, `authenticated`
avec SELECT, empreintes après exactes, droits de la fonction exacts, empreinte de la fonction exacte.

**Scénario** `supabase/tests/scenarios_elv2_salle_attente.sql` : A. les droits (enseignant, direction, élève d'une
autre classe, tuteur d'un autre foyer, non-participant d'une classe fermée, appel anonyme, séance inconnue : tous
refusés, même erreur) ; B. chaque état, lu par l'élève (aussi sous `authenticated`) et par le tuteur ; C. place des
colonnes, vue des familles et de l'enseignant, un tuteur d'un autre foyer ne voit pas la séance, la salle et la vue de
l'enseignant disent la même chose ; D. aucune écriture.

## 4. Application

- `lib/core/salle_attente/port_salle_attente.dart` : `EtatAttenteSalle` (lu du serveur, un état inconnu est une erreur,
  jamais une attente inventée), le port, la source « indisponible » par défaut, `etatAttenteSalleProvider` (sans
  nouvel essai automatique). `salle_attente_supabase.dart` : l'appel ; branché dans `lib/main.dart`.
- `lib/core/seance_annulee/motif_annulation.dart` : `MotifAnnulation` (code ou texte), la phrase par lecteur
  (enseignant, famille, enfant) ; un code connu se traduit, un texte libre se montre tel quel (isolé dans son sens).
- `lib/features/salle/salle_page.dart`, `scene_classe.dart` : la pancarte et la scène lisent l'état servi pour l'élève et
  le tuteur qui observe ; relecture toutes les 20 s tant que la salle attend ; le refus « annulée » dit le motif.
- Modèles : `Seance`, `SeanceEnseignant`, `SeanceFamille` et `AffichageSeance` portent le motif.
- Écrans : `journee_page.dart` (les deux cartes), `bloc_seance.dart`, `ligne_derniere_seance.dart`,
  `carte_seance_classe.dart`, `planning_classe_page.dart`, `detail_seance_page.dart`, `accueil_eleve_page.dart`.
- Composants partagés améliorés, non recréés : `LigneRaisonSeance(repliable:)` passe par `TexteToutLire`, qui sait
  dire « Lire la suite » pour un aperçu (`lireLaSuite`).
- Textes : `etat.motifs.*` (six phrases), `salle.pancarte.remplacantArriveTutoie`, et l'aide du motif dans les réglages
  d'une classe, en fr, en, ar ; sources dans `tool/libelles_sources.json` (trié).

## 5. Vérifications

| Contrôle | Résultat |
| :--- | :--- |
| `dart run slang` | fait |
| `dart run build_runner build --delete-conflicting-outputs` | fait |
| `dart analyze --fatal-infos` | aucune remarque |
| `flutter test` (dossiers touchés) | verts ; `entree_1c_test.dart` et `fin_1d_test.dart` n'ont pas fini pendant une première passe chargée (captures en parallèle), verts relancés seuls |
| `flutter test` (suite complète, sur le code du commit du lot) | 26 984 réussis, 12 437 sautés (captures sans `CAPTURE_DIR`, etc.), 0 échec |
| `dart run tool/verifier_jetons.dart` | aucune violation |
| `dart run tool/verifier_branchement.dart` | aucun fichier nouveau non atteint |
| `dart run tool/verifier_conversations.dart` | conforme |
| `dart run tool/trier_libelles_sources.dart --verifier` | trié |
| `dart run tool/verifier_revue.dart` (règles de la CI) | aucune violation |
| Postgres 16 nu : migration deux fois, scénario du lot | 30 vérifications vertes |
| 33 scénarios voisins (vues, motifs, remplacement, H18, H2) | verts après correction des 3 contrôles de position |

Tests Flutter nouveaux (chacun rouge sans le lot : ils ne compilent pas sans lui) :
`test/features/salle/salle_attente_test.dart` (15 : lecture du serveur, phrases du motif, chaque pancarte, l'enfant
tutoyé, le tuteur, la relecture et son arrêt, le refus « annulée », le repli sans source) ;
`test/features/accueil_famille/motif_annulation_famille_test.dart` (6 : la famille, la Classe, « Lire la suite ») ;
deux cas dans `test/features/journee_test.dart` (l'enseignant) et deux dans `test/features/accueil_eleve_test.dart`
(l'élève, l'enfant).

Captures (vraies polices, 390, 1280, 1440, fr et ar), `docs/current/captures/E2E/elv2-salle-attente/` : la salle
(remplaçant recherché, remplaçant qui arrive à l'enfant, séance reportée à une date fixée, séance annulée), le bloc de
la séance de la famille (motif long, « Lire la suite »), « Aujourd'hui » de l'enseignant (motif long). Fichiers de
capture : `test/capture/elv2_salle_attente_capture_test.dart` et le groupe « ELV-2-BIS captures » de
`test/features/journee_test.dart`, sautés sans `CAPTURE_DIR`.

## 6. Ce qui bouge par rapport à l'application actuelle

| Élément | Avant | Après | Phrase du pilote |
| :--- | :--- | :--- | :--- |
| Pancarte de l'élève seul | « enseignant bientôt » | l'état servi | « l'élève lit ce qui se passe vraiment » |
| Ligne sous « Annulée » | « Motif non communiqué » | le motif | « le motif H18-BIS sous l'état « annulée » partout » |
| Bloc de la séance (famille), dernière séance, planning de la classe, détail de l'historique, accueil de l'élève | pastille seule | pastille, puis le motif dessous | idem |

Rien d'autre ne bouge : ni place, ni couleur, ni bouton.
