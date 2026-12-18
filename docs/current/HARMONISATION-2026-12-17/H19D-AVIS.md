# H19-D : les avis et les courriels de la direction disent la vérité et ouvrent la bonne page (18/12/2026)

Directeur, 18/12/2026 : « Surtout les interactions entre les entités, les écrans […] » ; règle 2 de `CLAUDE.md` (un
seul corps) et règle 4 (la vérité d'un geste s'écrit sur l'objet, la même partout). Relevé de départ :
`H19-PARCOURS-DIRECTION.md` (branche `claude/h19-direction`, PR #1019), points S1-3, S2-2, S2-3, S2-4, S2-7, S2-14.

Branche `claude/h19d-avis`, PR brouillon (numéro dans le registre). Côté serveur seulement, plus deux adresses dans la
liste des pages que l'application accepte d'ouvrir depuis un avis.

## 0. Ce qui est faux, bloqué ou non prouvé

- **Rien n'est installé, rien n'est prouvé en production.** La migration n'est pas installée, `courriels-envoi` n'est
  pas redéployée, la PR n'est pas fusionnée. « Fait » attend la preuve du directeur.
- **Les empreintes de départ viennent d'un rejeu, pas de la production.** Le préflight compare la définition de sept
  fonctions à celle du rejeu de `main` (475ab3ff77) sur un Postgres nu. Si la production diffère, la migration
  s'arrête avant d'écrire quoi que ce soit ; le pilote relit d'abord les empreintes (requêtes en section 6).
- **S2-5 n'est pas corrigé** (alertes de séance : retard du titulaire, remplaçant en salle, enseignant sorti, absence,
  séance reportée) : la page du planning de la direction ne lit aucune séance dans son adresse
  (`lib/core/router/app_router.dart`, route du planning) ; changer l'adresse côté serveur n'ouvrirait rien de plus.
  Il faut d'abord que la page sache ouvrir une séance (zone `lib/`, H19-E ou lot suivant), puis une migration.
- **S2-6 n'est pas corrigé** (contestation de paie) : « Séances à décider » (`/admin/finance/paie`) n'a pas de page par
  séance et ne lit aucun paramètre. Même suite que S2-5.
- **La demande de suppression d'un compte (seconde moitié de S2-4) ouvre toujours la liste** : il n'existe pas de page
  par demande (`/admin/personnes/suppressions` est la liste, aucune route par identifiant). Rien n'est créé (consigne).
- **S1-1 et S1-2 (avis d'un collaborateur) ne sont pas touchés côté serveur.** L'adresse écrite (`/admin`,
  `/admin/familles/<id>`, …) est juste : c'est le bureau. Le défaut est que la cloche y entre sans le dire ; la règle
  de H19-E (`H19E-ESPACES.md`, règle 3 : « Ouvrir dans le bureau de la direction ») le corrige dans l'application.
  Changer l'adresse ici contredirait cette règle.
- **Il reste un texte faux, côté application** : l'avis « classe validée » dit dans la cloche « La classe est prête et
  attend son enseignant » même quand la classe est créée avec son enseignant (texte choisi par l'application selon
  l'événement seul ; aucun courriel ne part pour cet avis). Non corrigé ici (zone `lib/`). L'adresse, elle, est
  maintenant la même pour tous les tuteurs du foyer (S2-14).
- **Un texte de relance à vérifier** : le courriel `paiement_relance` du premier paiement dit « Il ne reste que
  l'affectation de l'enseignant » ; après « Accepter et placer » dans une classe qui a déjà son enseignant, c'est faux.
  Je ne sais pas s'il part dans ce cas en production : il dépend du réglage `paiement.premier_avant_cours` (lecture
  demandée en section 6). Non corrigé.
- **Le scénario `scenarios_h19d_avis.sql` n'est pas dans la CI** (`.github/workflows/ci.yml` est hors de la zone des
  agents) : le pilote l'ajoute à la liste.
- **Fenêtre entre l'installation et le déploiement de l'application** : tant que l'application d'avant ce lot tourne,
  un avis de remboursement de la famille (adresse nouvelle) ne s'ouvre pas en le touchant (l'application ignore une
  adresse qu'elle ne connaît pas ; la ligne reste lisible). Ordre conseillé en section 7.

## 1. Pour le directeur, en clair

Ce qui change pour les familles :
- Quand la direction accepte une demande et place l'enfant dans une classe du même geste, la famille ne lit plus
  « Choisissez un horaire, nous vous prévenons quand votre classe est prête ». Elle reçoit un seul courriel qui dit :
  « Lina rejoint la classe « … ». Première séance : le … à … » (ou, si la classe attend encore son enseignant, « Il reste
  à lui affecter son enseignant ; vous serez prévenu »), puis qui reste à placer s'il y en a, et que le premier
  paiement se fait au début. Le bouton ouvre la classe. La cloche disait déjà la classe : les deux disent maintenant la
  même chose.
- Une famille remboursée (ou dont un paiement est contesté à la banque) qui touche l'avis arrive sur ses paiements, où
  elle voit le remboursement, et plus sur la page qui sert à payer. Un paiement qui a échoué mène toujours à la page
  pour payer de nouveau.
- Quand une classe est créée ou reçoit son enseignant, tous les parents du foyer arrivent au même endroit (la classe),
  au lieu de « Mes demandes » pour l'un et la classe pour l'autre.

Ce qui change pour la direction :
- « Un remboursement est demandé », « un remboursement n'a pas abouti », « remboursement fait » et les contestations
  ouvrent la Finance à l'onglet Paiements, là où se font les remboursements, et plus la page des prix.
- « Nouvelle demande d'inscription » ouvre la demande elle-même, plus la liste de toutes les arrivées.
- Les courriels de la direction sur un candidat (rappel d'entretien, et les autres avis sur un candidat s'ils partent
  par courriel) ouvrent son dossier, et le bouton le dit (« Voir la candidature »).

À essayer, après installation et déploiement :
1. Accepter et placer une demande d'essai dans une classe qui a son enseignant : lire le courriel reçu par la famille.
2. Rembourser un petit paiement d'essai : toucher l'avis côté famille, puis côté direction.
3. Envoyer une demande d'inscription d'essai : toucher l'avis « nouvelle demande ».

Rien à décider : chaque choix est écrit ci-dessous avec sa raison (règle 8).

## 2. Ce qui est corrigé, avis par avis (avant, après, preuve)

| Point | Avant | Après | Preuve (locale) |
| :--- | :--- | :--- | :--- |
| S1-3 « Accepter et placer » | La famille reçoit « Choisissez un horaire ; nous vous prévenons dès que votre classe est prête », bouton « Choisir un horaire », alors que l'enfant est placé ; la cloche dit la classe | Le même et seul courriel d'acceptation dit, pour chaque élève placé, sa classe, et sa première séance à l'heure du foyer si la classe a son enseignant (sinon « il reste à lui affecter son enseignant ») ; nomme ceux qui restent à placer (eux gardent « Choisissez un horaire ») ; garde la phrase du premier paiement. Bouton : « Voir la classe » (la classe, s'il n'y en a qu'une avec son enseignant ; sinon l'accueil), « Voir les classes », ou « Choisir un horaire » s'il reste quelqu'un à placer. Sans placement : texte inchangé | `scenarios_h19d_avis.sql` (cinq familles : deux classes dont une sans enseignant ; acceptation sans placement inchangée ; une classe avec enseignant ; titulaire adulte ; un enfant placé et un restant ; geste rejoué sans second courriel ; cloche `eleve_inscrit` vers la classe) ; `h19d_avis_test.ts` (rendu dans les cinq langues, mêmes variables, mêmes liens) |
| S2-2 remboursements, direction | `/admin/finance`, que l'application renvoie à « Politiques commerciales » | `/admin/finance/paiements` (avis, push et lien des courriels `remboursement_demande`, `remboursement_echec`, remboursement fait, litiges ; et le paiement échoué côté direction, même fonction) | Scénario (demande, échec, remboursement fait, paiement échoué) ; `h19d_avis_test.ts` (repli des courriels) ; `scenarios_fn115b_remboursements`, `scenarios_push1` verts |
| S2-3 remboursements, famille | La recharge (la page « Payer ») | Le tuteur : `/tuteur/compte/paiements` (ses paiements, la ligne du remboursement) ; l'élève adulte : `/eleve/finances/mouvements`. Le paiement échoué garde la recharge (le geste attendu est de payer) | Scénario (tuteur, élève adulte, paiement échoué) ; contrainte des adresses ; liste de l'application et son test `destinations_h19d_test.dart` |
| S2-4 nouvelle demande d'inscription | `/admin/personnes/demandes` (toutes les arrivées) | `/admin/inscriptions/<référence>` (le dossier de la demande), si la référence a la forme admise ; sinon la liste, comme avant | Scénario (cinq demandes, chaque avis vers son dossier) ; `scenarios_push1` mis à jour |
| S2-7 courriels de la direction sur un candidat | Le lien des courriels ouvre la liste des candidatures (le lien refusait la référence `CAND-…`) | Le lien ouvre `/admin/personnes/candidatures/CAND-…?vue=candidats&depuis=liste` (le dossier) quand l'avis porte la référence ; le bouton dit « Voir la candidature » (rappel d'entretien), « Ouvrir la candidature » ou « Ouvrir le dossier » (autres avis sur un candidat) ; sans référence, la liste et l'ancien bouton | `h19d_avis_test.ts` (cinq langues, avec et sans référence, une référence mal formée refusée) |
| S2-14 « classe validée » et « enseignant affecté » | Le tuteur qui a demandé (ou le tuteur principal) : « Mes demandes » ; l'autre tuteur du foyer : la classe | Tous les tuteurs : la classe si elle a son enseignant, l'accueil sinon (la règle déjà appliquée par le déclencheur des classes) ; l'élève adulte titulaire : son accueil | `scenarios_c11bis_affectation` mis à jour (tuteur principal vers la classe) ; `scenarios_cy_s1`, `scenarios_notifications_classes` verts |

Choix du lot (règle 8) :
- S1-3 : le courriel de placement existant (`eleve_inscrit`) ne part pas par courriel (réglage `notification_courriel`,
  « application seulement ») ; l'avis de classe dans la cloche dit déjà la classe. Plutôt qu'un second courriel, le
  courriel d'acceptation, encore en attente dans la même transaction, reçoit ce qui vient d'être fait : un seul
  courriel, une seule vérité. Le titulaire qui apprend lui-même garde un compte de tuteur (`admission_fiches_auto`) :
  son bouton ouvre son accueil de tuteur.
- S2-3 : la fonction qui écrit l'avis du remboursement écrit aussi celui du paiement échoué ; ce dernier garde la
  recharge (trouvé par `scenarios_push1`, corrigé avant la PR).
- S2-14 : une seule adresse pour tous les tuteurs, celle du déclencheur des classes ; « Mes demandes » ne montre pas la
  classe. Les deux textes (« classe validée » et « classe créée ») restent différents : voir section 0.

## 3. Fichiers

- `supabase/migrations/20261219900000_h19d_avis_verite.sql` : la migration (section 5).
- `supabase/functions/_shared/courriel/outils.ts` : `lienApp` lit la référence d'un candidat
  (`dossierCandidat`), `ouvreUnDossier`, `admissionPlacee` (le courriel d'acceptation quand des élèves sont placés).
- `supabase/functions/_shared/courriel/modeles_fr.ts`, `_en`, `_ar`, `_es`, `_pt` : variante « placée » de
  `admission_acceptee` (cinq langues), repli des remboursements de la famille, bouton du rappel d'entretien de la
  direction.
- `supabase/functions/_shared/courriel/modeles_quotidien.ts` : repli `/admin/finance/paiements` des deux avis de
  remboursement de la direction ; variante « dossier » de trois avis sur un candidat.
- `supabase/functions/_shared/courriel/h19d_avis_test.ts` : les tests Deno du lot.
- `supabase/tests/scenarios_h19d_avis.sql` : le scénario du lot.
- `supabase/tests/scenarios_push1.sql`, `supabase/tests/scenarios_c11bis_affectation.sql` : l'adresse attendue
  (navigation seulement, rien d'autre de ce qu'ils vérifient).
- **`lib/core/capacites/notifications_supabase.dart`** (seul fichier de `lib/` touché) : deux adresses ajoutées à
  `_destinationsAutorisees` (`/tuteur/compte/paiements`, `/eleve/finances/mouvements`), la même liste que la contrainte
  ; test `test/core/capacites/destinations_h19d_test.dart`. H19-E ne touchait pas ce fichier au 18/12 (sa branche ne
  contenait qu'un document) : fusion triviale si besoin.

## 4. Vérifications faites

- Migration appliquée deux fois sur le rejeu de `main` (préflight, postflight, seconde passe sans effet).
- Rejeu complet sur Postgres 16 nu : `stub_auth.sql`, toutes les migrations (celle-ci comprise), puis **les 491
  scénarios `scenarios_*.sql`, chacun sur une copie fraîche** : 488 verts, 3 rouges, les mêmes avec la même erreur sur
  `main` sans ce lot (`scenarios_fuseaux_connus`, `scenarios_photo_candidature_figee`,
  `scenarios_photo_lecture_courante` : sans rapport avec les avis). Avant ce lot, sur `main` : 487 verts sur 490.
- Le scénario du lot échoue sur `main` sans la migration (premier contrôle, S2-4) et passe avec.
- Deno : `deno test -A supabase/functions/_shared/courriel/` 93 réussis, 0 échec ; `deno check` des modèles et de
  `courriels-envoi/index.ts`.
- Flutter : `destinations_h19d_test.dart` et `destinations_gestion_eleves_test.dart` verts ; `dart analyze
  --fatal-infos` sans remarque sur les deux fichiers.
- Mots interdits (DROP, DELETE, TRUNCATE) dans la migration : un seul, dans la réécriture du CHECK.

## 5. La migration

`supabase/migrations/20261219900000_h19d_avis_verite.sql` (empreinte du fichier dans le registre et la PR).

- Préflight : tables présentes ; contrainte présente ; la clé du courriel d'acceptation inchangée dans
  `accepter_admission` ; empreinte md5 de la définition de chaque fonction retouchée (ou marque H19-D déjà posée).
- 1. Réécriture de `notifications_destination_check` (lecture de la définition installée, ajout de deux pages,
  `NOT VALID` puis `VALIDATE`).
- 2. `private.h19d_admission_placee(uuid, text, jsonb)` (nouvelle, `SECURITY DEFINER`, `search_path` vide, aucun droit
  hors propriétaire ; une erreur n'arrête jamais le geste) ; `public.accepter_et_placer` l'appelle quand au moins un
  élève est placé.
- 3 à 6. Adresses : `private.push1_depuis_remboursement`, `public.remboursement_echec_stripe`,
  `private.fac_notifier_remboursement`, `private.push1_depuis_candidature`, `public.affecter_enseignant_classe_c11bis`,
  `public.creer_classe_depuis_demandes`.
- 6 bis. L'empreinte écrite dans le commentaire de `affecter_enseignant_classe_c11bis` est remise à jour.
- Postflight : marque H19-D dans les sept ; plus d'adresse `/admin/finance` seule dans les remboursements ; la recharge
  seulement pour le paiement échoué ; plus de « Mes demandes » dans les deux gestes de classe ; contrainte complète et
  validée ; RLS active sur les avis et les courriels ; droits de la fonction nouvelle et des gestes inchangés.

Empreintes des définitions (rejeu de `main` 475ab3ff77 ; avant → après) :

| Fonction | Avant (préflight) | Après |
| :--- | :--- | :--- |
| `public.accepter_et_placer(uuid,integer,jsonb,text,uuid)` | `9b19bf59101f553bf9266f69b2cce00a` | `a09a7ea649a7c74ae9b1601ed39558a8` |
| `private.push1_depuis_remboursement()` | `9c399382ccab7aaff7ed37dc5da59504` | `3f1f572619faffc9c0c52ce87b12b2e7` |
| `public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)` | `ebe8ac9633b4e8ce10b2a629b6d5c22c` | `565537a72b02d36b41059d0a3cd9fce2` |
| `private.fac_notifier_remboursement(uuid,text,jsonb)` | `611cbc99e87a1670cc8a5b12ed8d5247` | `3f1262fcaafdf4557a71b0038ac50037` |
| `private.push1_depuis_candidature()` | `48625702581e1ea61bd441abb966f9a2` | `44ee0523f8bfda4e0245892f7289a782` |
| `public.creer_classe_depuis_demandes(uuid[],uuid,text,text,uuid)` | `6ddf6eebf73e7a32e3ced57402c181e8` | `687bdd278c30709556e261186f280e24` |
| `public.affecter_enseignant_classe_c11bis(uuid,uuid)` | `bddac5086a00fc6eac52e19d1003fcd5` | `3d10f7f452823c8b1e134260c73d3463` |
| `private.h19d_admission_placee(uuid,text,jsonb)` (nouvelle) | - | `4de4135691e81001d5542db653246472` |

Lue sans être retouchée : `public.accepter_admission(uuid,integer,text)` `480aacf511a129236c206aaff0bdf469`.

## 6. Lectures de production demandées au pilote (lecture seule, avant d'installer)

```sql
-- 1. Les empreintes : chaque ligne doit valoir la colonne « Avant » de la section 5.
SELECT f, md5(pg_get_functiondef(f::regprocedure)) FROM unnest(ARRAY[
  'public.accepter_et_placer(uuid,integer,jsonb,text,uuid)',
  'private.push1_depuis_remboursement()',
  'public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)',
  'private.fac_notifier_remboursement(uuid,text,jsonb)',
  'private.push1_depuis_candidature()',
  'public.creer_classe_depuis_demandes(uuid[],uuid,text,text,uuid)',
  'public.affecter_enseignant_classe_c11bis(uuid,uuid)',
  'public.accepter_admission(uuid,integer,text)']) AS f;
-- 2. La contrainte des adresses (doit contenir '/admin/finance/paie', '/attente' et la forme des dossiers d'inscription).
SELECT pg_get_constraintdef(oid) FROM pg_constraint WHERE conname = 'notifications_destination_check';
-- 3. Le réglage du premier paiement (section 0, texte de relance).
SELECT key, value FROM public.app_config WHERE key = 'paiement.premier_avant_cours';
-- 4. Après installation : la fonction nouvelle n'est exécutable par aucun rôle de l'API.
SELECT r, has_function_privilege(r, 'private.h19d_admission_placee(uuid,text,jsonb)', 'EXECUTE')
  FROM unnest(ARRAY['anon','authenticated','service_role']) AS r;
```

## 7. Ordre de livraison conseillé

1. Fusionner la PR (déploie l'application, qui accepte les deux adresses nouvelles).
2. Installer la migration (après les lectures de la section 6).
3. Redéployer la fonction Edge `courriels-envoi` (modèles de courriel). Elle peut aussi partir avant la migration : sans
   les données nouvelles, le courriel d'acceptation garde son texte d'avant ; les liens vers le dossier d'un candidat
   marchent dès son déploiement.
