# H16 : la caisse des familles ne passe jamais sous zéro (18/12/2026)

Décision du directeur du 18/12/2026, Q11 (`DIRECTEUR-2026-12-18-MATIN.md`) : « le coffre "fonds des clients
engagés" ne passe jamais sous zéro ; ce qui manque est pris sur la trésorerie libre ; s'il n'y a pas assez, la paie
est refusée avec une phrase vraie à la direction ». Avec la consigne du pilote : aucun enseignant ne doit pouvoir dire
« j'ai enseigné et je n'ai pas été payé » sans trace.

Branche `claude/h16-caisse`, PR #1015 (brouillon). Migration `supabase/migrations/20261219100000_h16_caisse_plancher.sql`.

## 0. Ce qui est faux, bloqué ou non prouvé

- **Rien n'est installé, rien n'est prouvé en production.** La migration n'est pas installée, la PR n'est pas
  fusionnée. « Fait » attend la preuve du directeur.
- **La caisse est presque vide et rien n'y entre depuis un mois.** Lu en production le 18/12 (lecture seule) : les
  fonds clients engagés valent 15,59 $ ; la trésorerie libre n'a aucune écriture (0 $) ; le dernier encaissement
  écrit dans la caisse date du 15/11 ; 7 paies en sont sorties en 30 jours (7,88 $). Au même rythme, la caisse tient
  environ deux mois ; avec plus de classes en janvier, moins. Dès qu'elle ne couvre plus une séance, **la paie de cette
  séance est refusée** et attend dans « Séances à décider ». Si les paiements des familles ne sont pas écrits dans
  cette caisse (aucun depuis le 15/11), ce lot fera attendre les enseignants : c'est voulu par la règle, mais le
  directeur doit le savoir avant l'installation.
- **Aucune reprise automatique.** Rien ne relance une paie refusée quand l'argent arrive (aucune tâche planifiée,
  relu le 18/12). La direction clique « Réessayer la paie de cette séance » dans la file (ou la reprise groupée
  existante). Une relance automatique à chaque encaissement serait un lot à part. *(Lot H16-BIS du 19/12,
  `H16BIS-REPRISE.md` : relance automatique à chaque entrée d'argent, une fois installé.)*
- **Les remboursements aux familles sortent encore de cette caisse sans plancher** (hors lot, consigne du pilote) :
  le remboursement d'une recharge (branche remboursement de `public.x217_alimenter_wallet_entry`) et sa reprise
  (`_reprise`). Ils ne prennent pas non plus le verrou de la caisse : un remboursement simultané d'une paie pourrait,
  en théorie, faire passer la caisse sous zéro. *(Lot H16-BIS du 19/12, `H16BIS-REPRISE.md` : plancher et verrou
  pour les remboursements, une fois installé.)*
- **Le scénario `scenarios_h16_caisse.sql` n'est pas dans la CI** : `.github/workflows/ci.yml` est interdit d'écriture
  aux agents. Le pilote l'ajoute à la liste. Les 19 scénarios de paie existants modifiés (15 tournent en CI)
  reçoivent une entrée de fixture dans la caisse (une base neuve n'a rien encaissé) ; ils passent.
- **Fenêtre entre l'installation et le déploiement de l'application** : un écran d'avant le lot lit la cause nouvelle
  comme « autre cause » (« Relancer le calcul de cette séance », qui fait la même chose) et le refus d'une décision
  d'examen comme « montant invalide ». Ordre conseillé : fusionner (déploiement de l'application) puis installer ;
  l'application nouvelle lit sans erreur une base d'avant le lot (aucune clé `fonds`, aucune attente nouvelle).
- **Une paie écrite en retard compte dans le mois du cours** (comportement existant de H1-SUITE et H13, pas changé
  ici) : si l'argent arrive après la fenêtre de contestation de ce mois, l'enseignant ne peut plus contester ce cours ;
  si le fichier de versement du mois est déjà fait, la paie n'y figure pas. Non vérifié de bout en bout.
- **Une ligne de la file fermée par la direction (abandonnée) ne se rouvre pas** si un essai ultérieur manque
  d'argent : la séance n'a alors plus de ligne ouverte. Cas rare (la direction a décidé de ne pas payer).
- **La correction de décembre** (`pai_corriger_politique_paie`, déjà lancée une fois par `20261211260000`) compte
  une séance refusée faute d'argent parmi « sans nouveau montant calculable » dans sa NOTICE : le mot est inexact
  pour ce cas ; rien n'est écrit, aucun effet en production tant qu'elle n'est pas relancée.
- **Arabe et anglais** : textes écrits par l'agent, non relus par une personne de langue maternelle.
- **Captures** : données de démonstration, pas la production.

## 1. En mots simples (pour le directeur)

**Ce qui change pour vous.** L'argent que les familles ont payé pour leurs cours est rangé dans une caisse à part.
Jusqu'ici, quand l'application payait un enseignant, elle prenait dans cette caisse même si elle était vide : la
caisse pouvait devenir négative sans que personne ne le voie. Désormais :

1. si la caisse suffit, l'enseignant est payé comme avant ;
2. si elle ne suffit pas, l'application prend ce qui manque sur l'argent libre de l'académie, et l'écrit ;
3. si cela ne suffit pas non plus, **rien n'est versé** et la séance apparaît dans « Finance, Paie des enseignants,
   Séances à décider » avec une phrase : « Séance du mercredi 16 décembre 2026 à 16:00 : 1,90 $ sont dus à
   (l'enseignant), mais les fonds clients engagés et la trésorerie libre ne suffisent pas, il manque 0,80 $. Rien
   n'est versé ; la séance attend depuis le mercredi 16 décembre 2026 à 17:00. » Le lien « Réessayer la paie de
   cette séance » refait le calcul : si l'argent est arrivé, la paie s'écrit et la séance sort de la liste ; sinon,
   une phrase dit ce qui manque encore, et rien n'est versé.

Quand vous fixez vous-même le montant d'un cours contesté ou signalé, la même règle s'applique : s'il manque de
l'argent, votre décision n'est pas écrite et une phrase dit combien il manque ; vous décidez de nouveau quand
l'argent est là.

**Ce qui change pour les enseignants.** Une séance dont la paie attend l'argent ne disparaît jamais de leur page
« Mes revenus » : elle porte « Due, versement en attente » et la phrase « Cette séance vous est due : 1,90 $. Ce
montant n'est pas encore versé ; il attend la direction depuis le 16 décembre. » Jamais « payée », jamais rien.

**Ce qui change pour les élèves et les familles.** Rien.

**Deux réglages retirés de vos écrans (décidé le 18/12).** La ligne « Seuil d'absence » de vos réglages n'avait aucun
effet : elle est retirée. La « durée minimale payée » réglée élève par élève, dans la feuille des règles d'un élève,
n'avait aucun effet non plus (aucune n'était posée) : elle est retirée de la feuille. Rien n'est effacé.

**Ce que vous pouvez essayer, une fois installé.** Ouvrez Finance, Paie des enseignants, Séances à décider : tant que
la caisse a de l'argent, rien ne change. Le jour où une séance y apparaît avec « il manque », notez le montant, puis,
après un encaissement, touchez « Réessayer la paie de cette séance » : la séance doit sortir de la liste, et
l'enseignant doit lire la séance payée dans « Mes revenus ».

**Ce que vous devez décider.** Rien de neuf pour la règle. Une question vraie, que ce lot ne tranche pas : voulez-vous
que l'application réessaie seule les paies en attente à chaque encaissement d'une famille ? Aujourd'hui, c'est la
direction qui réessaie.

## 2. Carte des conséquences (un seul corps)

Les chemins de paie qui font sortir de l'argent des fonds clients engagés, lus dans `pg_proc` de production le 18/12
(corps qui écrivent `fonds_clients_engages` en sortie) :

| Chemin | Avant | Après | Écrit sur l'objet | Direction lit | Enseignant lit |
| :- | :- | :- | :- | :- | :- |
| 1. Séance normale, remplaçant (enseignant effectif), cours partagé au prorata H13, montant fixé ou durée retenue par la direction : `private.pai_due_seance` | sortie sans plancher | essai noté ; `h16_couvrir` : caisse suffit, sinon complément libre écrit (transfert interne `h16_complement_paie`), sinon rien n'est écrit, `RETURN NULL` | ligne `tresorerie_a_reprendre` raison `fonds_insuffisants` : dû, devise, manque (USD), constaté le, créée le ; la décision de la direction (montant, durée) reste écrite sur sa propre ligne de la file, qui reste ouverte | cause `fonds_insuffisants` avec dû, enseignant, manque, depuis ; geste « Réessayer la paie » ; une décision écrite non versée se lit « … : pas encore versé » | « Due, versement en attente », sa part (prorata) ou tout le dû (effectif), depuis quand |
| 2. Ancien calcul horaire : `private.x217_remuneration_horaire` (aucune règle en production) | idem | idem (même fonction de plancher, même ligne de file) | idem | idem | idem |
| 3. Décision sur un cours contesté ou signalé (écart positif) : `public.paie_examen_decider` | sortie sans plancher | complément libre sinon refus `22023` `fonds_insuffisants`, DETAIL `{manqueMineur, devise}` ; rien n'est écrit, l'examen reste ouvert | rien (l'examen reste ouvert, sa ligne de file aussi) | « Rien n'est écrit : … il manque 0,60 $. L'examen reste ouvert : décidez de nouveau quand l'argent sera là. » | rien de nouveau (l'examen reste ouvert) |
| 4. Correction de décembre (écart positif) : `private.pai_corriger_politique_paie` | sortie sans plancher | sous-bloc : complément libre sinon la séance n'est pas corrigée (échec compté, NOTICE), rien n'est écrit | rien | rien (fonction lancée par migration) | rien |
| Hors lot : remboursement d'une recharge (`x217_alimenter_wallet_entry`, `_reprise`) | sortie sans plancher | inchangé | | | |

Ce qui découle : une séance en file faute d'argent garde la contestation fermée (règle H13 existante : rien à
contester tant que la paie n'est pas écrite) ; quand la paie s'écrit, la ligne se ferme comme toute ligne de la file
(`h1s_traiter_seance`, « Paie de la séance écrite. ») ; les listes et compteurs de la file comptent la séance tant
qu'elle attend ; un essai interrompu par une autre cause rend cette autre cause (la ligne « fonds » cesse d'être la
cause en cours, `h16_fonds_actuel`).

Où l'on se retrouve après « Réessayer » : argent arrivé, coche de réussite puis retour à la liste, la séance porte
« Payée 1,90 $ : paie écrite le … » ; argent toujours insuffisant, pas de coche, le bouton revient prêt, la phrase
« Rien n'est versé : il manque encore 0,30 $. La séance attend toujours dans cette liste. » s'écrit sous le détail et
la cause de la séance se met à jour (nouveau manque).

Fluidité (règle 9) : « Réessayer la paie » est une action d'argent, attendue : `ActionPrincipale` avec
`libelleAttente` (« Écriture de la décision… »), coche de réussite seulement sur la confirmation du serveur.

## 3. Migration, dans l'ordre

| Fichier | DELETE | DROP | TRUNCATE |
| :- | :-: | :-: | :-: |
| `supabase/migrations/20261219100000_h16_caisse_plancher.sql` (637 lignes, md5 du fichier `bb8f5a8587c6f53c92f6d28c0e0c21be`) | 0 | 1 | 0 |

Le seul `DROP` est `DROP CONSTRAINT IF EXISTS tresorerie_a_reprendre_raison_check` (section 1), réécriture du CHECK
des raisons de la file pour y ajouter `fonds_insuffisants` ; nommé en tête du fichier. Aucune ligne existante n'est
modifiée, aucune donnée de personne n'est écrite.

Contenu : préflight (tables et fonctions attendues ; empreinte `md5(pg_get_functiondef)` de chaque fonction retouchée,
relue en production le 18/12 et identique au dépôt) ; cinq colonnes nullables sur `public.tresorerie_a_reprendre`
(`fonds_du_minor`, `fonds_devise`, `fonds_manque_ref_minor`, `fonds_constate_le`, `fonds_essai_le`) et le CHECK
`tresorerie_a_reprendre_fonds_check` ; six fonctions privées nouvelles ; six fonctions existantes retouchées en place
(remplacement d'ancres, comme `20261218600100`) ; droits ; postflight.

Corps de production relus avant retouche (le 18/12) : identiques au dépôt pour les six fonctions (`md5(prosrc)`,
`md5(pg_get_functiondef)` et `proacl`).

### Empreintes attendues après installation

Relues sur la base locale migrée (Postgres nu, `stub_auth`, toutes les migrations). Les fonctions retouchées gardent
leurs droits de production (un remplacement en place ne touche pas `proacl`) ; les droits locaux sont donnés pour
comparaison.

| Fonction | md5(prosrc) | md5(pg_get_functiondef) | proacl (local) |
| :- | :- | :- | :- |
| `private.pai_due_seance(uuid,politiques_commerciales)` | `c86cf8213381e2e6beb92b4f1de3d027` | `ff5dc4e7ac22de73da1e0dd866779868` | inchangé (`{postgres=X/postgres}`) |
| `private.x217_remuneration_horaire(uuid)` | `6f3d91d0273d9655686992455fd8cf85` | `7a590485b02c630c858887f299708deb` | inchangé (`{postgres=X/postgres}`) |
| `public.paie_examen_decider(uuid,bigint,text)` | `1bb52e4bd1f3e1ad1c2d265cf438cb61` | `1806ec1d1ea95734524d1f85c2cf86c7` | inchangé (`{postgres=X/postgres,authenticated=X/postgres,service_role=X/postgres}`) |
| `private.pai_corriger_politique_paie(date)` | `1e7d3b2cc97e04d26c58c606780a4f9d` | `69477fe3d8ce11486b1617992dba2a6a` | inchangé (`{postgres=X/postgres}`) |
| `private.h1s_seance_json(uuid)` | `01fe4d49a02626f8b3fb46123d42ed3b` | `f7904edd027db6fd6951962e92cecb26` | inchangé (`{postgres=X/postgres}`) |
| `public.mes_revenus_enseignant(date)` | `c16ffd779a4c08830e5cc6c49aca00b0` | `3a8f4f9466bf4da3d2c2f09b6eff3357` | inchangé (`{postgres=X/postgres,authenticated=X/postgres}`) |
| `private.h16_solde_ref(text)` | `339502b783b79567518952b00920906a` | `4fbce322146989e2956ec8fd996b760c` | `{postgres=X/postgres}` |
| `private.h16_couvrir(bigint,text,text,text)` | `c797b4540fa9aac656d9f467de8635d6` | `4dff9145efe34eef7217003a88a25b8d` | `{postgres=X/postgres}` |
| `private.h16_mettre_en_file_fonds(uuid,bigint,text,bigint)` | `98171bf84ece7be78d9cff8e48a34d2d` | `230025735b70e7cbad4f8a1c36503a60` | `{postgres=X/postgres}` |
| `private.h16_essai(uuid)` | `d7e3c0d06b97d1dfe37daff703e4efd5` | `846b4603bd9aa234fbe0e5ce02470252` | `{postgres=X/postgres}` |
| `private.h16_fonds_actuel(uuid)` | `8fb031ce801ff045bc142ae34ad44ac0` | `cec316a1966bff9fdfb44b55e1af3e9d` | `{postgres=X/postgres}` |
| `private.h16_attente_fonds_json(uuid,uuid)` | `fddcfed2ca06b5a6393aff8815af49d6` | `c108c9e08f86e2a7877de764da82a1e7` | `{postgres=X/postgres}` |

Vérifier aussi après installation : `anon`, `authenticated` et `service_role` n'ont `EXECUTE` sur aucune fonction
`private.h16_*` (`has_function_privilege`) ; les colonnes `fonds_*` existent ; le CHECK des raisons contient
`fonds_insuffisants`.

## 4. Preuves locales

- **Scénario du lot** `supabase/tests/scenarios_h16_caisse.sql` : passe sur la base migrée, échoue sur la base d'avant
  (la caisse descend à -0,86 $ à la correction), comme attendu. Il couvre : la caisse qui suffit ; le complément pris
  sur la trésorerie libre (rejeu sans double écriture) ; les deux insuffisants (file, cause, dû, manque, attente de
  l'enseignant, refus de « reprendre » à l'enseignant, à la comptabilité et à la direction sans double facteur,
  contestation fermée, réessai encore insuffisant, puis argent arrivé et paie écrite, ligne fermée) ; le montant fixé
  par la direction ; le cours partagé au prorata ; le remplacement complet ; la décision d'examen refusée (`22023`,
  manque 0,60 $) puis acceptée ; la correction ; l'ancien calcul horaire et la reprise groupée ; les droits. Un
  déclencheur témoin, posé par le scénario seul, refuse toute écriture qui ferait passer la caisse sous zéro (il a
  vérifié plus de 20 écritures).
- **Tous les scénarios du dépôt rejoués** sur une copie de la base migrée (les 487 existants, puis celui du lot) : aucune régression. Échouent avant
  comme après, sur base neuve : `scenarios_cand_l1_socle`, `scenarios_fuseaux_connus`,
  `scenarios_photo_candidature_figee`, `scenarios_photo_lecture_courante`. Échouaient seulement en rejeu cumulé sur la
  même base (état laissé par un scénario précédent) et passent sur base neuve avant et après : `scenarios_cy_s1`,
  `scenarios_mix_s1`, `scenarios_reglages_classes`, `scenarios_vt_admin`.
- **Application** : `dart analyze --fatal-infos` sans remarque ; `verifier_jetons`, `verifier_branchement`,
  `verifier_conversations`, `trier_libelles_sources --verifier` et les règles de revue de la CI (`verifier_revue`
  cartes-collees, bouton-recompose, libelle-ambigu, mot-interne, erreur-sans-action) verts ; tests de la file, des
  revenus de l'enseignant, de l'examen, des réglages, de la feuille des règles et des gardes d'accessibilité.
- **Captures R3** (vraies polices) : `docs/current/captures/E2E/h16-caisse/` : `h16_file_*`, `h16_decision_*`,
  `h16_issue_*` (la direction) et `h16_enseignant_*` (l'enseignant), en français à 390, 1280 et 1440, en arabe à 1280
  et 1440. Test : `test/features/admin_finance/h16_caisse_capture_test.dart`.

## 5. Fichiers

Base : la migration ; `supabase/tests/scenarios_h16_caisse.sql` ; une entrée de fixture dans 19 scénarios de paie.

Application : `lib/core/capacites/port_reglages_paie.dart`, `reglages_paie_supabase.dart` (cause et constat
`fonds`) ; `lib/features/admin_finance/seances_paie_a_decider.dart` (phrase, « Réessayer la paie », issue) ;
`lib/core/capacites/port_examens_paie.dart`, `examens_paie_supabase.dart`,
`lib/features/admin_finance/examen_paie_decision.dart` (refus faute d'argent) ;
`lib/core/capacites/port_revenus_enseignant.dart`, `revenus_enseignant_supabase.dart`,
`lib/features/revenus_enseignant/revenus_enseignant_page.dart` (la ligne de l'enseignant) ;
`lib/features/admin_configuration_regles/regles_page.dart`, `lib/core/admin/service_configuration.dart` (« Seuil
d'absence » retiré ; la valeur `absence_threshold_minutes` reste en base, la proposition de valeur de
`lib/core/admin/config_edition.dart` reste, lue par un test existant) ;
`lib/features/admin_personnes/feuille_regles_eleve.dart` (durée minimale payée retirée de la feuille ; aucune fonction
de paie ne lit cette surcharge, 0 ligne en production) ; textes fr, en, ar et leurs sources
(`tool/libelles_sources.json`) ; deux lignes caduques du socle de revue retirées (`tool/revue_socle.txt`).

Aucun fichier des zones interdites n'a été touché.
