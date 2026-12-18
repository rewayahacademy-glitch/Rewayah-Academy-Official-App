# H25 : remplacement, les défauts qui restent (18/12/2026)

Lot confié par le pilote le 18/12/2026, à la suite de H23 (§0, point 8 de
`H23-REMPLACEMENT-JUSTE.md`, « Laissé tel quel ») : six défauts que le directeur verrait encore après H23.

Branche `claude/h25-remplacement-suite`, partie de `origin/main` à jour (`f35d7e262c`, avec H23, H18-TER et ELV-2-BIS).
Production lue en lecture seule (projet `gggmtelinlpseweouyav`, 18/12 vers 23 h UTC) ; rien n'y a été écrit, installé
ni envoyé.

## 0. Ce qui est faux, bloqué ou non prouvé

1. **Rien n'est installé ni fusionné.** La migration `20261220700000_h25_remplacement_suite.sql` attend le pilote.
   Relu en production le 18/12 : **les sept empreintes « avant » de son préflight sont exactement celles de la
   production** (quatre corps lus, trois remplacés, et la vue de la journée telle qu'ELV-2-BIS l'a laissée, §2).
2. **Non prouvé en production** : rien de ce lot n'a tourné chez une vraie personne. Preuves locales seulement (§3).
3. **Le texte du push et du courriel ne change qu'après le redéploiement** des fonctions `push-envoi` et
   `courriels-envoi` (`deploy.yml`, à la fusion). L'ordre est indifférent : l'ancien travailleur ignore le nouveau champ
   `heure_mecque` ; le nouveau travailleur sur l'ancienne base le lit faux.
4. **`remplacement_designe_admin` n'est émis par aucune notification.** Un remplaçant désigné par la direction reçoit
   `remplacement_pris`, portée `remplacant` : c'est cette phrase-là qui porte désormais le jour et l'heure (cloche, push,
   courriel). Le texte du push propre à `remplacement_designe_admin` est écrit et daté (fr, ar, en), mais ne part jamais
   aujourd'hui.
5. **« Sans fuseau » est rare, et c'est un défaut à part.** `teacher_profiles.timezone_iana` est `NOT NULL DEFAULT
   'Europe/Paris'` : un enseignant qui n'a jamais choisi son fuseau lit **l'heure de Paris, sans le savoir**, pas celle de
   La Mecque. « à La Mecque » ne s'écrit que s'il n'a pas de fiche d'enseignant, ou si la valeur enregistrée n'est pas un
   fuseau connu (vide, valeur fausse). Corriger ce défaut demande de savoir qui a vraiment choisi Paris : décision et
   données hors de ce lot, signalé au pilote.
6. **Push en anglais : fr, ar et en seulement.** Une personne de langue `es`, `pt` ou `ff` reçoit toujours le français.
   La langue est bien lue : `push_reserver` rend `coalesce(profiles.langue_communication, 'fr')`, que l'application écrit
   quand la personne choisit sa langue (`ma_langue_communication_regler`). Qui n'a jamais choisi reçoit le français.
7. **Le refus « sans élève » n'est posé que sur « J'accepte »** (`public.prendre_remplacement`). La désignation par la
   direction (`public.designer_remplacant_admin`) et le choix du serveur parmi ceux qui ont accepté
   (`private.remplacement_choisir`) ne le reçoivent pas : après H25, personne ne peut plus entrer dans la file d'une
   séance sans élève, mais une personne déjà dans la file (un élève qui a perdu l'accès après coup) peut encore être
   retenue. À décider par le pilote.
8. **Avant le geste, si le serveur ne répond pas**, la carte garde la phrase d'avant (« Un remplaçant sera recherché pour
   vos élèves. »), qui peut être fausse pour une séance sans élève ; pendant la lecture, aucune phrase.
9. **Le pas `Scenario SQL h25_remplacement_suite` n'est pas dans `.github/workflows/ci.yml`** (`.github/` interdit par le
   garde-fou) : au pilote de l'ajouter après celui de H23.
10. **Trois anciens scénarios adaptés exprès** (§3.2) : deux contrôles de « dernière colonne » de la vue, et une classe
    sans élève dans `scenarios_classes_plafond_par_enseignant.sql` où « J'accepte » est désormais refusé.
11. **Défauts trouvés, antérieurs à H25, non corrigés** : `scenarios_calendrier_pauses.sql` échoue aussi sur `main` ;
    `deno test supabase/functions` signale une erreur de type antérieure dans `kyc-confirme/traiter_test.ts:23` ;
    `deno test` des courriels exige `--allow-read` ; le test Flutter « H23 : arabe » de `contenu_notification_test.dart`
    n'attendait pas `LocaleSettings.setLocale` et ne vérifiait donc pas vraiment l'arabe (les tests H25 l'attendent).
12. **Le push `seance_terminee`** n'a pas de texte propre : il part avec la phrase générale (inchangé).

## 1. La chaîne de chaque point (règle 2 : un seul corps)

### 1.1 Le remplaçant retenu lit le jour et l'heure

Geste de départ : le serveur retient un remplaçant (« J'accepte », choix du serveur, ou désignation par la direction).

1. **Écriture** : l'événement `remplacement_pris` sur la séance, comme avant.
2. **Notification** (`public.remplacements_seance_notifier_enseignants`, corps de H23 recopié) : la notification du
   remplaçant porte `session_id`, `portee`, et pour une séance à venir (`portee = 'remplacant'`) `debut_local`, l'heure
   de début chez lui (`private.seance_debut_local`, H23), et `heure_mecque` quand cette heure est celle de La Mecque
   faute de fuseau. Séance commencée (`remplacant_maintenant`) : ni date ni heure, la phrase dit d'entrer.
3. **Cloche** (`contenu_notification.dart`) : « La séance du samedi 19 décembre 2026 à 19:00 vous est confiée en
   remplacement. » ; sans date : « Une séance vous est confiée en remplacement. » ; séance commencée : « La séance vous
   est confiée : entrez dans la salle maintenant, la classe vous attend. » L'équipe garde sa phrase (« sera assurée par un
   enseignant remplaçant »).
4. **Push** (`push_reserver` rend `debut_local`, puis `texteDuPush`) : « Une séance vous est confiée en remplacement le
   samedi 19 décembre à 19:00 : consultez votre journée. » (fr, ar, en ; 120 signes au plus, vérifié pour chaque jour de
   2028, avec et sans La Mecque).
5. **Courriel de repli** (H17, `modeles_*.ts`) : « Une séance vous est confiée en remplacement, le … Retrouvez-la dans
   votre journée. » (fr, ar, en, es, pt).
6. **Ce que voient les autres** : rien de nouveau ; la famille et la direction gardent leurs messages.

### 1.2 Le push de l'enseignant en anglais

1. `push_reserver` rendait déjà la langue ; `texteDuPush` ne connaissait que fr et ar.
2. `textes.ts` : une ligne `en` **pour chacun des 77 événements** (pas seulement le remplacement), la date en anglais
   (`quandDuPush`), le texte général en anglais. Masculin générique, vouvoiement, aucun nom, aucun montant ; vocabulaire
   de l'application (session, replacement, class, the management, Makkah time).
3. `push_test.ts` : chaque texte anglais est en ASCII et différent du français ; une langue inconnue retombe sur le
   français.

### 1.3 « J'accepte » refuse une séance sans élève

1. `public.prendre_remplacement` : après la vérification « dernier événement = absence déclarée », la règle de H18-BIS
   (`private.seance_sans_eleve`, réutilisée, pas recopiée) ; si aucun élève ne peut entrer, refus `RemplacementSansEleve`.
2. L'adaptateur (`refusPriseServeur`) le lit `ResultatPriseRemplacement.sansEleve`.
3. L'écran « Remplacements » écrit sur l'offre : « Aucun élève ne peut entrer dans cette séance : elle n'est plus à
   remplacer. » ; le bouton disparaît, rien n'est confirmé.
4. Rien n'est écrit sur la séance ; personne d'autre n'est prévenu.

### 1.4 La carte de la journée garde « Absence enregistrée, sans remplacement »

1. La vue `mes_seances_enseignant_v` (corps d'ELV-2-BIS recopié mot pour mot) gagne **une dernière colonne**,
   `absence_etat`, lue du dernier événement de remplacement de la séance, **pour le titulaire seulement** (nulle pour le
   remplaçant et pour une séance annulée, dont le motif dit déjà tout) : `sans_eleve`, `enregistree` ou
   `remplacant_confirme`, les mêmes états que la réponse du geste.
2. `SeanceEnseignant.absence` la lit ; la carte prend d'abord la réponse du geste de cette session, sinon l'état du
   serveur : après un rechargement, la pastille « Absence enregistrée, sans remplacement » et sa phrase restent, le bouton
   « Signaler mon absence » ne revient pas.
3. La vue des familles (`mes_seances_v`) n'est pas touchée.

### 1.5 Avant le geste, la vérité

1. `public.ma_seance_sans_eleve(p_session)` : vrai quand aucun élève ne peut entrer, pour le titulaire de la séance
   seulement (nul pour tout autre).
2. Sous « Signaler mon absence à cette séance », la carte dit, quand aucun élève ne peut entrer : « Aucun élève ne peut
   entrer dans cette séance : votre absence sera enregistrée, sans recherche de remplaçant. Si rien ne change, la séance
   sera annulée à son heure, sans report. » Sinon : « Un remplaçant sera recherché pour vos élèves. » Pendant la
   lecture : rien (jamais une suite fausse).

### 1.6 Enseignant sans fuseau : « à La Mecque »

1. `private.enseignant_heure_mecque(p)` : vrai quand `private.absence_fuseau` retombe sur La Mecque **et** que ce n'est
   pas le fuseau enregistré.
2. Le drapeau `heure_mecque` part avec la proposition (cloche, push, courriel) et avec la notification du remplaçant.
3. Les textes : cloche « 19:00 à La Mecque » (ar « بتوقيت مكة المكرمة », en « Makkah time ») ; push « … à 19:00 à La
   Mecque » ; courriel « heure de La Mecque » (es « hora de La Meca », pt « hora de Meca »). Un fuseau de ville connu
   l'emporte toujours. Limite : §0, point 5.

## 2. La migration

`supabase/migrations/20261220700000_h25_remplacement_suite.sql` — md5 du fichier `3c1fe91f79742efb1950feafed6214a4`.
ASCII seulement, aucun `DROP`, `DELETE`, `TRUNCATE`, ni `BEGIN`/`COMMIT` seul, aucune écriture de données. Toute
fonction `SECURITY DEFINER` a `search_path = ''`, `REVOKE … FROM PUBLIC, anon`, et le postflight le prouve par
`has_function_privilege`.

| Objet | Avant (production, 18/12) | Après |
| :-- | :-- | :-- |
| `public.remplacements_seance_notifier_enseignants` | `210585c5fb481e836fedf17f076968e3` | `a0fa8b03800983d96b42aadee262401c` |
| `public.prendre_remplacement` | `9108df1fd44faeae7c3ea77f4cd2d2cf` | `9ab3d46134c9bd967c3acb6f8ce636de` |
| `public.push_reserver` | `eb3d560b2977dce94c3b5b01e7a3efaa` | `dec115f50c917bcb463e52e9d952422d` |
| `private.enseignant_heure_mecque` (nouvelle) | absente | `409c6b57b668099b44415bc3699be604` |
| `public.ma_seance_sans_eleve` (nouvelle) | absente | `6f3c4eab4e4160b4fdb1b40c66705569` |
| vue `mes_seances_enseignant_v` (`md5(pg_get_viewdef(oid, true))`) | `c9ac9ab2e33e7ca4fbbeb4980b7f5875` | `3cf2a649d3e611268640b6281abf4915` |
| lus, inchangés : `private.seance_sans_eleve`, `private.absence_fuseau`, `private.seance_debut_local`, `private.remplacement_proposable` | `0c5be2c9…`, `a5511e21…`, `7a9c467d…`, `e050bf2f…` | identiques |

Droits : `private.enseignant_heure_mecque` fermée à `PUBLIC`, `anon`, `authenticated`, `agent_ro`.
`public.ma_seance_sans_eleve` fermée à `PUBLIC` et `anon`, ouverte à `authenticated`, `service_role` et `agent_ro` :
**la vue l'appelle, et Postgres exige ce droit de celui qui lit la vue** (prouvé : sans lui, la lecture de la colonne
par `agent_ro` échoue, « permission denied for function ma_seance_sans_eleve ») ; elle ne rend rien à qui n'est pas le
titulaire. La vue garde `security_barrier`, `anon` n'y lit rien. Les commentaires d'empreinte F86 sont rafraîchis.

## 3. Les preuves (locales)

### 3.1 Base (Postgres nu : `stub_auth.sql`, toutes les migrations, puis le scénario)

- Migration rejouée **deux fois** de suite : sans erreur.
- `scenarios_h25_remplacement_suite.sql` (instants fixes, ROLLBACK) : **25 « H25 OK »**, sections A (La Mecque faute de
  fuseau, fuseau vide, fuseau faux, sans fiche, La Mecque choisie), B (la proposition porte `heure_mecque` pour les seuls
  sans fuseau), C (le remplaçant retenu lit jour, heure, La Mecque ; courriel de repli), D (le push le rend), E
  (« J'accepte » refusé sans élève, accepté avec un élève), F (la journée relue : rien, `sans_eleve`, rien pour une séance
  annulée), G (avant le geste : vrai pour le titulaire, nul pour un autre), H (droits).
- Voisins demandés, sur la base avec H25 : `scenarios_h23_remplacement_juste.sql`, `scenarios_h18bis_sans_eleve.sql`
  (porte aussi H18-TER), `scenarios_h17_bout_en_bout.sql`, `scenarios_h2_presence.sql`,
  `scenarios_remplacement_auto.sql` : **tous verts**. Plus `scenarios_snt_seance_non_tenue.sql`,
  `scenarios_h18_nouvelle_date.sql`, `scenarios_b18_security_definer.sql`, et les 39 scénarios qui nomment un objet
  retouché : verts, sauf `scenarios_calendrier_pauses.sql` (rouge aussi sur `main`, antérieur).

### 3.2 Scénarios adaptés exprès

- `scenarios_age_genre_classe.sql`, `scenarios_elv2_salle_attente.sql` : leur contrôle « telle colonne est la dernière
  de la vue des enseignants » tolère `absence_etat`, ajoutée après.
- `scenarios_classes_plafond_par_enseignant.sql` : sa section (g) faisait prendre un remplacement dans une classe sans
  élève, désormais refusé ; un élève y est ajouté. Ce que la section vérifie (le plafond par enseignant) ne change pas.

### 3.3 Fonctions Edge (Deno)

- `deno test --allow-read --allow-env _shared/push _shared/courriel` : 134 verts.
- `deno test --no-check supabase/functions` : 464 verts, 0 rouge.
- `deno check` de `push-envoi`, `courriels-envoi`, `push-cle` : vert.

### 3.4 Application (Flutter)

- `dart run slang`, `dart analyze --fatal-infos` (tout le dépôt) : aucun problème.
- `flutter test` de `test/features/journee_test.dart`, `test/features/journee/`, `test/features/remplacements/`,
  `test/core/enseignant/`, `test/features/notifications/` : 479 verts ; `test/i18n`, `test/garde`, `test/tool`,
  `test/accessibilite`, `test/features/demo`, `test/raccordement` : 2779 verts.
- Nouveaux tests : `journee_test.dart`, groupe « H25 » (rechargement, avant le geste avec et sans élève, pendant la
  lecture, serveur muet, lecture de la vue) ; `remplacements_page_test.dart` (refus sans élève) ;
  `prendre_jusqu_au_choix_test.dart` (`RemplacementSansEleve`) ; `contenu_notification_test.dart`, groupe « H25 ».
- `verifier_jetons`, `verifier_branchement`, `verifier_conversations`, `trier_libelles_sources --verifier` : verts ;
  `verifier_revue` sur les règles de la CI : vert.

### 3.5 Captures (vraies polices, 1280 et 1440, fr et ar)

`docs/current/captures/E2E/h25-remplacement-suite/` :

- `journee_avant-geste-sans-eleve_*` : la phrase vraie sous « Signaler mon absence à cette séance » ;
- `journee_apres-rechargement-sans-eleve_*` : la carte relue du serveur, « Absence enregistrée, sans remplacement » ;
- `remplacements_refus_sans_eleve_*` : le refus de « J'accepte », écrit sur l'offre ;
- `cloche_remplacant_*` : la cloche du remplaçant (jour et heure ; « à La Mecque »).

## 4. Pour la page du directeur (à reprendre par le pilote, en mots simples)

- Quand un enseignant est retenu pour remplacer un collègue, son message dit désormais le jour et l'heure de la séance,
  à son heure à lui ; s'il n'a pas enregistré son fuseau, le message dit que c'est l'heure de La Mecque.
- Les messages sur le téléphone partent en anglais aux personnes qui ont choisi l'anglais.
- Personne ne peut plus accepter de remplacer une séance où aucun élève ne peut entrer.
- Avant de signaler son absence, l'enseignant lit ce qui va vraiment se passer ; après, sa carte garde l'état même si
  la page est rechargée.
- À essayer, une fois installé : signaler une absence sur une séance d'une classe sans élève, recharger la page, et
  vérifier que la carte dit toujours « Absence enregistrée, sans remplacement ».
- À savoir : un enseignant qui n'a jamais choisi son fuseau lit l'heure de Paris, pas celle de La Mecque (§0, point 5).
