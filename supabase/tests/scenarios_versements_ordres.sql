-- VERSEMENTS AUX ENSEIGNANTS, LOT 1 (24/12/2026, migrations versements_ordres, 20261226390520 à 390535).
-- Un ordre de versement se prépare, se valide, se refuse, s'annule et se lit, quelle que soit la voie. Rien n'envoie
-- d'argent.
--
-- Partie A, une transaction annulée à la fin :
--   1 tout est éteint, réglages ; 2 droits ; 3 préparer ; 4 destination ; 5 point de séance ; 6 refuser, annuler, même
--   personne ; 7 valider, plafonds, ce qui a changé entre-temps ; 8 fichier Wise, dans les deux sens ; 9 rien ne part,
--   même par le propriétaire de la base, puis le suivi jusqu'au retour ; 10 journal ; 11 compte effacé.
-- Partie B, deux vraies sessions (dblink) : même mois préparé deux fois ; même demande validée deux fois ; plafond du
--   jour franchi à deux ; annuler et valider ensemble ; ordre et fichier Wise ensemble, chaque fois dans les deux sens.
--   Ses lignes sont validées, puis retirées par _lignes_retablir.sql.
-- Le montant dû vient du vrai relevé de paie (une prime par enseignant) : aucune fonction n'est remplacée.
-- Aucune donnée réelle : noms inventés, adresses @test.invalid, références de compte fictives.
\o /dev/null

\ir _versements_outils.sql

-- ==================================================================
-- PARTIE A
-- ==================================================================
BEGIN;
SELECT pg_temp.poser();

-- ------------------------------------------------------------------
-- 1. Tout est éteint à l'installation ; un réglage absent refuse
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(
  (SELECT array_agg(key || ' ' || value::text ORDER BY key) FROM public.app_config
    WHERE key LIKE 'versement.%\_actif' OR key LIKE 'versement.plafond%')
    = ARRAY['versement.pawapay_actif false', 'versement.payoneer_actif false', 'versement.stripe_actif false',
            'versement.verto_actif false', 'versement.wise_actif false'],
  '1.1 cinq interrupteurs, tous éteints ; aucun plafond posé');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b1', 'stripe', '01')),
  'versement_voie_eteinte', '1.2 interrupteur éteint : rien ne se prépare');
-- La direction allume elle-même (droits existants de app_config) ; la comptabilité ne peut pas.
SELECT pg_temp.vrai(pg_temp.par('ac', 'accountant',
  $$WITH x AS (UPDATE public.app_config SET value = 'true' WHERE key = 'versement.stripe_actif' RETURNING value) SELECT value FROM x$$) IS NULL,
  '1.3 la comptabilité n''allume pas une voie');
SELECT pg_temp.par('a1', 'admin',
  $$WITH x AS (UPDATE public.app_config SET value = 'true' WHERE key = 'versement.stripe_actif' RETURNING value) SELECT value FROM x$$) AS allume \gset
SELECT pg_temp.vrai(:'allume'::jsonb = 'true'::jsonb
  AND EXISTS (SELECT 1 FROM public.app_config_history WHERE key = 'versement.stripe_actif' AND changed_by = pg_temp.id('a1')),
  '1.4 la direction allume une voie, et l''historique des réglages dit qui');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b1', 'stripe', '01')),
  'versement_plafond_absent', '1.5 allumée mais sans plafond : refus');
INSERT INTO public.app_config(key, value) VALUES ('versement.plafond_unitaire_mineur', '20000');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b1', 'stripe', '01')),
  'versement_plafond_absent', '1.6 un seul plafond sur deux : refus');
SELECT pg_temp.refus_direct($$UPDATE public.app_config SET value = '"oui"' WHERE key = 'versement.stripe_actif'$$,
  '22023', '1.7 un interrupteur est vrai ou faux, rien d''autre');
SELECT pg_temp.refus_direct($$INSERT INTO public.app_config(key, value) VALUES ('versement.autre_actif', 'true')$$,
  '22023', '1.8 pas d''interrupteur pour une voie inconnue');
SELECT pg_temp.refus_direct($$UPDATE public.app_config SET value = '-1' WHERE key = 'versement.plafond_unitaire_mineur'$$,
  '22023', '1.9 un plafond négatif est refusé');
SELECT pg_temp.refus_direct($$UPDATE public.app_config SET value = '200.5' WHERE key = 'versement.plafond_unitaire_mineur'$$,
  '22023', '1.10 un plafond est un entier en centimes');
SELECT pg_temp.refus_direct($$INSERT INTO public.app_config(key, value) VALUES ('versement.plafond_jours_mineur', '25000')$$,
  '22023', '1.11 un nom de plafond mal écrit est refusé, pas ignoré');
SELECT pg_temp.ouvrir();
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b1', 'verto', '01')),
  'versement_voie_eteinte', '1.12 chaque voie a son interrupteur : Verto reste éteinte');

-- ------------------------------------------------------------------
-- 2. Qui peut appeler
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(
  (SELECT bool_and(c.relrowsecurity) AND count(*) = 2 FROM pg_catalog.pg_class c
    WHERE c.oid IN ('public.versement_ordres'::regclass, 'public.versement_beneficiaires'::regclass))
  AND NOT EXISTS (
    SELECT 1 FROM unnest(ARRAY['anon', 'authenticated', 'service_role', 'agent_ro']) r,
                  unnest(ARRAY['public.versement_ordres', 'public.versement_beneficiaires', 'public.versement_journal']) t,
                  unnest(ARRAY['SELECT', 'INSERT', 'UPDATE', 'DELETE']) d
     WHERE pg_catalog.has_table_privilege(r, t, d)),
  '2.1 lecture et écriture directes fermées à tous les rôles, service compris');
SELECT pg_temp.vrai(NOT EXISTS (
  SELECT 1 FROM pg_catalog.pg_proc p, unnest(ARRAY['anon', 'authenticated', 'service_role', 'agent_ro']) r
   WHERE pg_catalog.has_function_privilege(r, p.oid, 'EXECUTE')
     AND (p.pronamespace = 'private'::regnamespace AND p.proname LIKE 'versement\_%'
          OR p.pronamespace = 'public'::regnamespace AND p.proname LIKE 'versement\_ordre%' AND r <> 'authenticated')),
  '2.2 les fonctions internes ne s''appellent pas ; les publiques, seulement par un compte connecté');
SELECT pg_temp.vrai(
  (SELECT array_agg(p.proname::text ORDER BY p.proname) FROM pg_catalog.pg_proc p
    WHERE p.pronamespace = 'public'::regnamespace AND p.proname LIKE 'versement\_ordre%')
    = ARRAY['versement_ordre_annuler', 'versement_ordre_commencer', 'versement_ordre_noter_envoi',
            'versement_ordre_noter_retour', 'versement_ordre_preparer', 'versement_ordres_direction']
  AND pg_catalog.pg_get_function_identity_arguments(
        'public.versement_ordre_preparer(uuid,date,text,uuid,text)'::regprocedure) !~ 'montant|devise',
  '2.3 six fonctions publiques, trois depuis le lot 2 ; préparer ne reçoit ni montant ni devise');
SET LOCAL ROLE anon;
SELECT pg_temp.refus_direct($$SELECT public.versement_ordre_preparer('5e100000-0000-4000-8000-0000000000b1', '2026-10-01',
  'stripe', '5e100000-0000-4000-8000-000000000001')$$, '42501', '2.4 non-connecté : préparer refusé');
SELECT pg_temp.refus_direct('SELECT public.versement_ordres_direction()', '42501', '2.4 non-connecté : lire refusé');
RESET ROLE;
SELECT pg_temp.refus(pg_temp.par(NULL, NULL, pg_temp.preparer('b1', 'stripe', '01')),
  'reserve a la direction et a la comptabilite, en double verification', '2.5 un jeton sans personne : refusé');
SELECT pg_temp.refus(pg_temp.par(x.qui, x.role, pg_temp.preparer('b1', 'stripe', '01')),
    'reserve a la direction et a la comptabilite, en double verification', '2.6 préparer : refusé au rôle ' || x.role),
  pg_temp.refus(pg_temp.par(x.qui, x.role, 'SELECT public.versement_ordres_direction()'),
    'reserve a la direction et a la comptabilite', '2.6 lire : refusé au rôle ' || x.role)
  FROM (VALUES ('b1', 'teacher'), ('d1', 'guardian'), ('e1', 'student'), ('c1', 'controller')) AS x(qui, role);
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b1', 'stripe', '01'), 'aal1'),
  'reserve a la direction et a la comptabilite, en double verification', '2.7 préparer exige la seconde étape de connexion, comptabilité comprise');

-- ------------------------------------------------------------------
-- 3. Préparer
-- ------------------------------------------------------------------
SELECT pg_temp.par('ac', 'accountant', pg_temp.preparer('b1', 'stripe', '01', NULL, '2026-10-17')) AS o1 \gset
SELECT pg_temp.vrai(:'o1'::jsonb ->> 'etat' = 'a_valider' AND :'o1'::jsonb -> 'montant' = '{"mineur": 12000, "devise": "USD"}'
  AND :'o1'::jsonb ->> 'mois' = '2026-10-01' AND :'o1'::jsonb ->> 'preparePar' = 'Karima Essai'
  AND pg_temp.etats(:'o1') = 'a_valider/en_attente',
  '3.1 un ordre au montant dû, calculé par le serveur ; une demande attend la direction');
SELECT pg_temp.par('ac', 'accountant', pg_temp.preparer('b1', 'stripe', '01')) AS o1bis \gset
SELECT pg_temp.vrai(:'o1bis'::jsonb = :'o1'::jsonb
  AND (SELECT count(*) = 1 FROM public.versement_ordres WHERE enseignant_id = pg_temp.id('b1'))
  AND (SELECT count(*) = 1 FROM public.finance_validations WHERE objet_id = pg_temp.id('b1')),
  '3.2 la même clé rend le même ordre, sans second ordre');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b2', 'stripe', '01')),
  'versement_cle_deja_utilisee', '3.3 la même clé pour une autre personne : refus');
SELECT pg_temp.refus(pg_temp.par('a1', 'admin', pg_temp.preparer('b1', 'payoneer', '02')),
  'versement_ordre_en_cours', '3.4 double ordre, même par une autre voie : refus');
-- La base le refuse aussi sans passer par la fonction : index unique.
INSERT INTO public.finance_validations(id, nature, objet_id, demandeur, montant_mineur, devise, raison)
VALUES (pg_temp.id('31'), 'versement', pg_temp.id('b1'), pg_temp.id('a1'), 12000, 'USD', 'validation_requise');
SELECT pg_temp.refus_direct(format($$INSERT INTO public.versement_ordres(enseignant_id, mois, voie, montant_minor, devise, cle,
    beneficiaire_id, validation_id, prepare_par)
  SELECT enseignant_id, '2026-10-01', 'payoneer', 12000, 'USD', gen_random_uuid(), id, %L, %L FROM public.versement_beneficiaires
   WHERE voie = 'payoneer' AND enseignant_id = %L$$, pg_temp.id('31'), pg_temp.id('a1'), pg_temp.id('b1')),
  '23505', '3.5 double ordre écrit directement en base : refusé par l''index unique');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b2', 'autre', '03')),
  'versement_voie_inconnue', '3.6 une voie inconnue : refus');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b2', NULL, '03')),
  'versement_voie_inconnue', '3.7 sans voie : refus');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', 'SELECT public.versement_ordre_preparer(NULL, NULL, ''stripe'', NULL)'),
  '22023', '3.8 sans enseignant, sans mois, sans clé : refus');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b2', 'stripe', '03', NULL, m.mois)),
  'versement_mois_non_clos', '3.9 ' || m.nom || ' : refus')
  FROM (VALUES ('le mois en cours', (now() AT TIME ZONE 'Europe/Paris')::date),
               ('un mois à venir', ((now() AT TIME ZONE 'Europe/Paris') + interval '2 months')::date)) AS m(nom, mois);
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('d1', 'stripe', '03')),
  'P0002', '3.10 un tuteur n''est pas payé');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b3', 'stripe', '03')),
  'versement_plafond_unitaire', '3.11 300 $ pour un plafond de 200 $ par versement : refus');
-- Rien à verser : déjà versé en entier, puis versé en trop (montant négatif).
SAVEPOINT rien;
INSERT INTO public.versements_paie(enseignant_id, montant_minor, devise, verse_le, mois, moyen, cle, saisi_par)
VALUES (pg_temp.id('b2'), 9000, 'USD', '2026-11-03', '2026-10-01', 'autre', gen_random_uuid(), pg_temp.id('a1'));
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b2', 'stripe', '03')),
  'versement_rien_a_verser', '3.12 mois déjà versé : refus');
INSERT INTO public.versements_paie(enseignant_id, montant_minor, devise, verse_le, mois, moyen, cle, saisi_par)
VALUES (pg_temp.id('b2'), 500, 'USD', '2026-11-04', '2026-10-01', 'autre', gen_random_uuid(), pg_temp.id('a1'));
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b2', 'stripe', '03')),
  'versement_rien_a_verser', '3.13 versé en trop, montant négatif : refus');
ROLLBACK TO SAVEPOINT rien;
INSERT INTO public.versements_paie(enseignant_id, montant_minor, devise, verse_le, mois, moyen, cle, saisi_par)
VALUES (pg_temp.id('b2'), 9000, 'EUR', '2026-11-03', '2026-10-01', 'autre', gen_random_uuid(), pg_temp.id('a1'));
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b2', 'stripe', '03')),
  'versement_autre_devise', '3.14 versement noté dans une autre monnaie : le reste ne se calcule pas, refus');
ROLLBACK TO SAVEPOINT rien;

-- ------------------------------------------------------------------
-- 4. La destination : un compte vérifié, jamais un numéro de compte dans ces tables
-- ------------------------------------------------------------------
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b5', 'stripe', '04')),
  'versement_beneficiaire_absent', '4.1 aucun compte chez Stripe : refus');
INSERT INTO public.versement_beneficiaires(enseignant_id, voie, environnement, reference_prestataire, etat_prestataire, valide_par, valide_le)
VALUES (pg_temp.id('b5'), 'stripe', 'essai', 'stripe_essai_b5', 'pret', pg_temp.id('a1'), now());
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b5', 'stripe', '04')),
  'versement_beneficiaire_absent', '4.2 un compte d''essai ne reçoit jamais d''ordre');
INSERT INTO public.versement_beneficiaires(id, enseignant_id, voie, environnement, reference_prestataire)
VALUES (pg_temp.id('45'), pg_temp.id('b5'), 'stripe', 'reel', 'stripe_reel_b5');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b5', 'stripe', '04')),
  'versement_beneficiaire_incomplet', '4.3 compte pas encore prêt chez le prestataire : refus');
UPDATE public.versement_beneficiaires SET etat_prestataire = 'pret' WHERE id = pg_temp.id('45');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b5', 'stripe', '04')),
  'versement_beneficiaire_a_valider', '4.4 compte pas encore validé par la direction : refus');
SELECT pg_temp.refus_direct(format($$UPDATE public.versement_beneficiaires SET reference_prestataire = 'stripe_autre' WHERE id = %L$$, pg_temp.id('45')),
  'versement_beneficiaire_fige', '4.5 un compte ne se change pas sur place : un changement est une ligne neuve, à valider');
SELECT pg_temp.refus_direct(format($$UPDATE public.versement_beneficiaires SET valide_par = %L, valide_le = now() WHERE id = %L$$,
  pg_temp.id('b5'), pg_temp.id('45')), '23514', '4.6 un enseignant ne valide pas son propre compte');
SELECT pg_temp.refus_direct(format($$INSERT INTO public.versement_beneficiaires(enseignant_id, voie, environnement, reference_prestataire)
  VALUES (%L, 'payoneer', 'reel', %L)$$, pg_temp.id('b5'), x.valeur), '23514', '4.7 ' || x.nom || ' : refusé')
  FROM (VALUES ('un numéro de compte', '00123456789012'), ('un IBAN', 'FR7630006000011234567890189'),
               ('un IBAN avec des espaces', 'FR76 3000 6000 0112 3456 7890 189')) AS x(nom, valeur);
SELECT pg_temp.refus_direct(format($$INSERT INTO public.versement_beneficiaires(enseignant_id, voie, environnement, reference_prestataire, quatre_derniers)
  VALUES (%L, 'payoneer', 'reel', 'payoneer_b5', '12345')$$, pg_temp.id('b5')), '23514', '4.8 quatre derniers caractères, pas cinq');
-- Une voie bancaire prend les coordonnées déjà validées, si leurs champs exigés sont connus et remplis.
UPDATE public.app_config SET value = 'true' WHERE key = 'versement.verto_actif';
SAVEPOINT verto;
UPDATE public.versement_champs_requis SET obligatoire = false;
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b7', 'verto', '05')),
  'versement_beneficiaire_incomplet', '4.9 aucun champ exigé connu : refus');
ROLLBACK TO SAVEPOINT verto;
SELECT pg_temp.vrai(pg_temp.par('ac', 'accountant', pg_temp.preparer('b7', 'verto', '05')) ->> 'voie' = 'verto',
  '4.10 Verto : même compte bancaire que Wise, rien à ressaisir');
ROLLBACK TO SAVEPOINT verto;
UPDATE public.versement_coordonnees SET valide_le = NULL, valide_par = NULL WHERE profile_id = pg_temp.id('b7');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b7', 'wise', '05')),
  'versement_beneficiaire_a_valider', '4.11 coordonnées pas encore validées : refus');
ROLLBACK TO SAVEPOINT verto;
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b6', 'wise', '05')),
  'versement_beneficiaire_absent', '4.12 aucune coordonnée : refus');

-- ------------------------------------------------------------------
-- 5. Un point de fin de séance manque : le mois attend (guide de l'enseignant, P7)
-- ------------------------------------------------------------------
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana)
VALUES (pg_temp.id('51'), pg_temp.id('b4'), 'enfant', 6, 'Classe VO', 1, 8, 'Europe/Paris');
INSERT INTO public.groupe_membres(groupe_id, student_id, joined_at)
VALUES (pg_temp.id('51'), pg_temp.id('e1'), TIMESTAMPTZ '2026-10-01 00:00+02');
UPDATE public.app_config SET value = to_jsonb(TIMESTAMPTZ '2026-11-01 00:00+01') WHERE key = 'point_seance.debut';
SELECT pg_temp.seance('52', '2026-11-10 08:00+01');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b4', 'stripe', '06', NULL, '2026-11-01')),
  'versement_attente_point', '5.1 point de séance manquant : rien ne se prépare');
SELECT pg_temp.par('b4', 'teacher', format('SELECT public.point_seance_envoyer(%L)', pg_temp.id('52'))) AS point \gset
SELECT pg_temp.par('ac', 'accountant', pg_temp.preparer('b4', 'stripe', '06', NULL, '2026-11-01')) AS o4 \gset
SELECT pg_temp.vrai(:'o4'::jsonb ->> 'etat' = 'a_valider' AND :'o4'::jsonb -> 'montant' ->> 'mineur' = '5000',
  '5.2 le point écrit, le versement se prépare');
SAVEPOINT point;
SELECT pg_temp.seance('53', '2026-11-17 08:00+01');
SELECT pg_temp.refus(pg_temp.par('a1', 'admin', pg_temp.decider(:'o4', 'valider', '61')),
  'versement_attente_point', '5.3 un point manque au moment de valider : refus');
ROLLBACK TO SAVEPOINT point;

-- ------------------------------------------------------------------
-- 6. Même personne, refuser, annuler
-- ------------------------------------------------------------------
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.decider(:'o1', 'valider', '61')),
  'RV001', '6.1 la comptabilité ne valide pas ce qu''elle a préparé');
SELECT pg_temp.refus(pg_temp.par('ad', 'accountant', pg_temp.decider(:'o1', 'valider', '61')),
  'decision reservee a la direction', '6.2 une autre comptable ne valide pas non plus : la direction seule');
SELECT pg_temp.par('a1', 'admin', pg_temp.preparer('b2', 'stripe', '07')) AS o2 \gset
SELECT pg_temp.refus(pg_temp.par('a1', 'admin', pg_temp.decider(:'o2', 'valider', '62')),
  'RV001', '6.3 même la direction ne valide pas son propre ordre');
SELECT pg_temp.refus(pg_temp.par('a2', 'admin', pg_temp.decider(:'o2', 'valider', '62'), 'aal1'),
  'validation reservee a une session en double verification', '6.4 valider exige la seconde étape de connexion');
SELECT pg_temp.refus(pg_temp.par('a2', 'admin', pg_temp.decider(:'o2', 'refuser', '62')),
  'RV002', '6.5 un refus sans motif est refusé');
SELECT pg_temp.par('a2', 'admin', pg_temp.decider(:'o2', 'refuser', '62', 'Montant à revoir')) AS d2 \gset
SELECT pg_temp.vrai(:'d2'::jsonb ->> 'etat' = 'refusee' AND pg_temp.etats(:'o2') = 'refuse/refusee'
  AND (SELECT x ->> 'motifRefus' = 'Montant à revoir' AND x ->> 'decidePar' = 'Khadija Essai'
         FROM jsonb_array_elements(pg_temp.par('ac', 'accountant', 'SELECT public.versement_ordres_direction(DATE ''2026-10-01'')')) x
        WHERE x ->> 'id' = :'o2'::jsonb ->> 'id'),
  '6.6 refusé : l''ordre et sa demande le disent, avec qui et pourquoi');
SELECT pg_temp.refus(pg_temp.par('a2', 'admin', pg_temp.decider(:'o2', 'valider', '63')),
  'RV003', '6.7 une demande refusée ne se valide plus');
SELECT pg_temp.par('a1', 'admin', pg_temp.preparer('b2', 'stripe', '08')) AS o2 \gset
SELECT pg_temp.vrai(pg_temp.etats(:'o2') = 'a_valider/en_attente', '6.8 après un refus, une nouvelle préparation est possible');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.annuler(:'o2', '  ')),
  'versement_motif_invalide', '6.9 annuler demande un motif');
SELECT pg_temp.refus(pg_temp.par('b2', 'teacher', pg_temp.annuler(:'o2', 'Je préfère Wise')),
  'reserve a la direction et a la comptabilite', '6.10 un enseignant n''annule pas un ordre');
SELECT pg_temp.par('ac', 'accountant', pg_temp.annuler(:'o2', 'Mauvaise voie')) AS n2 \gset
SELECT pg_temp.vrai(:'n2'::jsonb ->> 'etat' = 'annule' AND :'n2'::jsonb ->> 'motifAnnulation' = 'Mauvaise voie'
  AND :'n2'::jsonb ->> 'annulePar' = 'Karima Essai' AND pg_temp.etats(:'o2') = 'annule/annulee'
  AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(pg_temp.par('a2', 'admin', 'SELECT public.finance_validations_lister(''en_attente'')')) v
                   WHERE v ->> 'id' = :'o2'::jsonb ->> 'validationId'),
  '6.11 annulé : la demande quitte « À valider »');
SELECT pg_temp.vrai(pg_temp.par('a1', 'admin', pg_temp.annuler(:'o2', 'Encore')) = :'n2'::jsonb,
  '6.12 annuler deux fois rend la même réponse');
SELECT pg_temp.refus(pg_temp.par('a2', 'admin', pg_temp.decider(:'o2', 'valider', '64')),
  'RV003', '6.13 une demande annulée ne se valide plus');

-- ------------------------------------------------------------------
-- 7. Valider : plafonds, et ce qui a changé depuis la préparation
-- ------------------------------------------------------------------
SAVEPOINT avant;
UPDATE public.app_config SET value = 'false' WHERE key = 'versement.stripe_actif';
SELECT pg_temp.refus(pg_temp.par('a1', 'admin', pg_temp.decider(:'o1', 'valider', '71')),
  'versement_voie_eteinte', '7.1 éteinte après la préparation : rien ne se valide');
SELECT pg_temp.vrai(pg_temp.par('a1', 'admin', pg_temp.decider(:'o1', 'refuser', '71', 'Arrêt')) ->> 'etat' = 'refusee',
  '7.2 éteinte : refuser reste possible');
ROLLBACK TO SAVEPOINT avant;
UPDATE public.app_config SET value = 'false' WHERE key = 'versement.stripe_actif';
SELECT pg_temp.vrai(pg_temp.par('ac', 'accountant', pg_temp.annuler(:'o1', 'Arrêt d''urgence')) ->> 'etat' = 'annule',
  '7.3 éteinte : annuler reste possible');
ROLLBACK TO SAVEPOINT avant;
UPDATE public.app_config SET key = 'essai.plafond_retire' WHERE key = 'versement.plafond_jour_mineur';
SELECT pg_temp.refus(pg_temp.par('a1', 'admin', pg_temp.decider(:'o1', 'valider', '71')),
  'versement_plafond_absent', '7.4 plafond retiré après la préparation : refus');
ROLLBACK TO SAVEPOINT avant;
UPDATE public.app_config SET value = '11999' WHERE key = 'versement.plafond_unitaire_mineur';
SELECT pg_temp.refus(pg_temp.par('a1', 'admin', pg_temp.decider(:'o1', 'valider', '71')),
  'versement_plafond_unitaire', '7.5 plafond par versement baissé d''un centime sous le montant : refus');
UPDATE public.app_config SET value = '12000' WHERE key = 'versement.plafond_unitaire_mineur';
SELECT pg_temp.vrai(pg_temp.par('a1', 'admin', pg_temp.decider(:'o1', 'valider', '71')) ->> 'etat' = 'validee',
  '7.6 au centime près, le plafond atteint passe');
ROLLBACK TO SAVEPOINT avant;
INSERT INTO public.versements_paie(enseignant_id, montant_minor, devise, verse_le, mois, moyen, cle, saisi_par)
VALUES (pg_temp.id('b1'), 100, 'USD', '2026-11-03', '2026-10-01', 'autre', gen_random_uuid(), pg_temp.id('a1'));
SELECT pg_temp.refus(pg_temp.par('a1', 'admin', pg_temp.decider(:'o1', 'valider', '71')),
  'versement_montant_change', '7.7 un versement noté à la main entre-temps : l''ancien montant ne part pas');
ROLLBACK TO SAVEPOINT avant;
UPDATE public.versement_beneficiaires SET actif = false, retire_le = now() WHERE enseignant_id = pg_temp.id('b1') AND voie = 'stripe';
INSERT INTO public.versement_beneficiaires(enseignant_id, voie, environnement, reference_prestataire, etat_prestataire, valide_par, valide_le)
VALUES (pg_temp.id('b1'), 'stripe', 'reel', 'stripe_autre_compte', 'pret', pg_temp.id('a1'), now());
SELECT pg_temp.refus(pg_temp.par('a1', 'admin', pg_temp.decider(:'o1', 'valider', '71')),
  'versement_beneficiaire_change', '7.8 compte changé entre-temps, même revalidé : refus');
ROLLBACK TO SAVEPOINT avant;

SELECT pg_temp.par('a1', 'admin', pg_temp.decider(:'o1', 'valider', '71')) AS d1 \gset
SELECT pg_temp.vrai(:'d1'::jsonb ->> 'etat' = 'validee' AND pg_temp.etats(:'o1') = 'valide/validee',
  '7.9 une autre personne valide : l''ordre est validé, rien n''est parti');
SELECT pg_temp.vrai(pg_temp.par('a1', 'admin', pg_temp.decider(:'o1', 'valider', '71')) = :'d1'::jsonb,
  '7.10 la même décision rejouée rend la même réponse');
SELECT pg_temp.refus(pg_temp.par('a2', 'admin', pg_temp.decider(:'o1', 'valider', '72')),
  'RV003', '7.11 une demande validée ne se valide pas deux fois');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b1', 'stripe', '09')),
  'versement_ordre_en_cours', '7.12 validé, le mois reste pris : pas de second ordre');
-- Plafond du jour : 250 $ ; 120 $ sont validés, 150 $ de plus dépassent.
SELECT pg_temp.par('ac', 'accountant', pg_temp.preparer('b6', 'stripe', '10')) AS o6 \gset
SELECT pg_temp.refus(pg_temp.par('a1', 'admin', pg_temp.decider(:'o6', 'valider', '73')),
  'versement_plafond_jour', '7.13 le plafond du jour compte ce qui est déjà validé aujourd''hui');
SELECT pg_temp.vrai(pg_temp.etats(:'o6') = 'a_valider/en_attente', '7.14 l''ordre refusé par le plafond attend toujours');
SAVEPOINT jour;
UPDATE public.app_config SET value = '27000' WHERE key = 'versement.plafond_jour_mineur';
SELECT pg_temp.vrai(pg_temp.par('a1', 'admin', pg_temp.decider(:'o6', 'valider', '73')) ->> 'etat' = 'validee',
  '7.15 plafond du jour relevé à 270 $ : 120 $ et 150 $ passent, au centime près');
ROLLBACK TO SAVEPOINT jour;
SELECT pg_temp.par('ac', 'accountant', pg_temp.annuler(:'o1', 'Trop tôt')) AS n1 \gset
SELECT pg_temp.vrai(pg_temp.par('a1', 'admin', pg_temp.decider(:'o6', 'valider', '73')) ->> 'etat' = 'validee'
  AND pg_temp.etats(:'o1') = 'annule/validee',
  '7.16 un ordre validé puis annulé libère le plafond du jour');
ROLLBACK TO SAVEPOINT jour;
UPDATE public.finance_validations SET decide_le = decide_le - interval '2 days' WHERE id = (:'o1'::jsonb ->> 'validationId')::uuid;
SELECT pg_temp.vrai(pg_temp.par('a1', 'admin', pg_temp.decider(:'o6', 'valider', '73')) ->> 'etat' = 'validee',
  '7.17 ce qui a été validé un autre jour ne compte pas aujourd''hui');
ROLLBACK TO SAVEPOINT jour;

-- ------------------------------------------------------------------
-- 8. Le fichier Wise et les ordres ne paient jamais le même mois deux fois
-- ------------------------------------------------------------------
SELECT pg_temp.par('ac', 'accountant', pg_temp.export()) AS x1 \gset
SELECT pg_temp.vrai(pg_temp.place(:'x1', 'b1') = 'ordre_en_cours' AND pg_temp.place(:'x1', 'b6') = 'ordre_en_cours'
  AND pg_temp.place(:'x1', 'b2') = 'fichier' AND pg_temp.place(:'x1', 'b7') = 'fichier'
  AND (:'x1'::jsonb -> 'total' ->> 'mineur')::int = 16000 AND jsonb_array_length(:'x1'::jsonb -> 'lignes') = 2
  AND (SELECT m -> 'montant' ->> 'mineur' = '12000' FROM jsonb_array_elements(:'x1'::jsonb -> 'manquants') m
        WHERE m ->> 'enseignantId' = pg_temp.id('b1')::text),
  '8.1 un ordre en cours chez Stripe sort l''enseignant du fichier Wise, à part avec son montant');
ROLLBACK TO SAVEPOINT jour;
SELECT pg_temp.par('ac', 'accountant', pg_temp.annuler(:'o1', 'On revient à Wise')) AS n1 \gset
SELECT pg_temp.vrai(pg_temp.place(pg_temp.par('ac', 'accountant', pg_temp.export()), 'b1') = 'fichier',
  '8.2 l''ordre annulé, l''enseignant revient dans le fichier Wise');
-- Dans l'autre sens : le mois est maintenant dans un fichier Wise.
SAVEPOINT fichier;
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b1', 'stripe', '11')),
  'versement_deja_exporte_wise', '8.3 déjà dans un fichier Wise : pas d''ordre par une autre voie sans explication');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b1', 'stripe', '11', 'ok')),
  'versement_motif_invalide', '8.4 une explication de deux lettres ne suffit pas');
SELECT pg_temp.vrai(pg_temp.par('ac', 'accountant', pg_temp.preparer('b1', 'stripe', '11', 'Fichier jamais importé dans Wise'))
    ->> 'motifAutreVoie' = 'Fichier jamais importé dans Wise',
  '8.5 avec une explication écrite, l''ordre se prépare et la seconde personne la lit');
ROLLBACK TO SAVEPOINT fichier;
SELECT pg_temp.par('ac', 'accountant', pg_temp.preparer('b1', 'wise', '11')) AS ow \gset
SELECT pg_temp.vrai(:'ow'::jsonb ->> 'voie' = 'wise'
  AND pg_temp.place(pg_temp.par('ac', 'accountant', pg_temp.export()), 'b1') = 'fichier',
  '8.6 un ordre par Wise laisse l''enseignant dans le fichier Wise');
ROLLBACK TO SAVEPOINT fichier;
SELECT pg_temp.par('ac', 'accountant', pg_temp.annuler(:'o6', 'Reprise')) AS n6 \gset
SELECT pg_temp.vrai(pg_temp.par('ac', 'accountant', pg_temp.preparer('b6', 'stripe', '12')) ->> 'etat' = 'a_valider',
  '8.7 un enseignant mis à part dans le fichier peut avoir un ordre ailleurs');
ROLLBACK TO SAVEPOINT fichier;
-- Un fichier fait avant ce lot ne dit pas qui il contient : tout le mois demande une explication.
SELECT pg_temp.par('ac', 'accountant', pg_temp.annuler(:'o4', 'Reprise')) AS n4 \gset
INSERT INTO public.versement_journal(objet, auteur, mois, lignes, manquants, total_minor, devise)
VALUES ('export_wise', pg_temp.id('a1'), '2026-11-01', 3, 0, 9000, 'USD');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b4', 'stripe', '13', NULL, '2026-11-01')),
  'versement_deja_exporte_wise', '8.8 un ancien fichier, sans la liste des personnes, bloque aussi');
ROLLBACK TO SAVEPOINT avant;

-- ------------------------------------------------------------------
-- 9. Rien ne part : même le propriétaire de la base ne passe pas outre
-- ------------------------------------------------------------------
SELECT pg_temp.par('a1', 'admin', pg_temp.decider(:'o1', 'valider', '71')) AS d1 \gset
SELECT pg_temp.refus_direct(pg_temp.passer(:'o4', 'valide'), 'versement_sans_validation',
  '9.1 un ordre ne devient pas « validé » sans la décision d''une autre personne');
SELECT pg_temp.refus_direct(format($$INSERT INTO public.versement_ordres(enseignant_id, mois, voie, montant_minor, devise, etat, cle, beneficiaire_id, validation_id, prepare_par)
  SELECT enseignant_id, '2026-10-01', 'stripe', 9000, 'USD', 'valide', gen_random_uuid(), id, %L, %L FROM public.versement_beneficiaires
   WHERE voie = 'stripe' AND enseignant_id = %L$$, pg_temp.id('31'), pg_temp.id('a1'), pg_temp.id('b2')),
  'versement_etat_interdit', '9.2 un ordre ne naît pas « validé »');
SELECT pg_temp.refus_direct(pg_temp.passer(:'o1', 'envoye'), 'versement_etat_interdit', '9.3 de « validé » à « envoyé » sans confirmation : refus');
SELECT pg_temp.refus_direct(format('UPDATE public.versement_ordres SET %s WHERE id = %L', x.quoi, :'o1'::jsonb ->> 'id'),
  'versement_ordre_fige', '9.4 un ordre préparé ne change pas : ' || x.nom)
  FROM (VALUES ('montant', 'montant_minor = 1'), ('mois', 'mois = ''2026-09-01'''), ('devise', 'devise = ''EUR'''),
               ('clé', 'cle = gen_random_uuid()'), ('explication', 'motif_autre_voie = ''autre chose''')) AS x(nom, quoi);
SAVEPOINT parti;
UPDATE public.app_config SET value = 'false' WHERE key = 'versement.stripe_actif';
SELECT pg_temp.refus_direct(pg_temp.passer(:'o1', 'a_confirmer'), 'versement_voie_eteinte', '9.5 éteinte : rien n''avance vers l''envoi');
ROLLBACK TO SAVEPOINT parti;
UPDATE public.app_config SET key = 'essai.plafond_retire' WHERE key = 'versement.plafond_unitaire_mineur';
SELECT pg_temp.refus_direct(pg_temp.passer(:'o1', 'a_confirmer'), 'versement_plafond_absent', '9.6 plafond absent : rien n''avance vers l''envoi');
ROLLBACK TO SAVEPOINT parti;
UPDATE public.versement_ordres SET etat = 'a_confirmer' WHERE id = (:'o1'::jsonb ->> 'id')::uuid;
SAVEPOINT confirme;
UPDATE public.app_config SET value = 'false' WHERE key = 'versement.stripe_actif';
SELECT pg_temp.refus_direct(pg_temp.passer(:'o1', 'envoye'), 'versement_voie_eteinte', '9.7 éteinte juste avant l''envoi : refus');
ROLLBACK TO SAVEPOINT confirme;
UPDATE public.app_config SET value = '11999' WHERE key = 'versement.plafond_jour_mineur';
SELECT pg_temp.refus_direct(pg_temp.passer(:'o1', 'envoye'), 'versement_plafond_jour', '9.8 plafond du jour revu au moment de l''envoi : refus');
ROLLBACK TO SAVEPOINT confirme;
-- Le suivi, écrit ici sans passer par les gestes du lot 2 : les gardes de la table suffisent à tenir « parti » et « retourné ».
UPDATE public.versement_ordres SET etat = 'envoye' WHERE id = (:'o1'::jsonb ->> 'id')::uuid;
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.annuler(:'o1', 'Trop tard')),
  'versement_ordre_non_annulable', '9.9 un ordre envoyé ne s''annule plus d''ici');
SELECT pg_temp.refus_direct(pg_temp.passer(:'o1', 'parti'), 'versement_note_incoherente', '9.10 « parti » exige le versement noté');
SAVEPOINT envoye;
INSERT INTO public.versements_paie(id, enseignant_id, montant_minor, devise, verse_le, mois, moyen, cle, saisi_par)
VALUES (pg_temp.id('98'), pg_temp.id('b1'), 11000, 'USD', '2026-11-03', '2026-10-01', 'autre', gen_random_uuid(), pg_temp.id('a1')),
       (pg_temp.id('99'), pg_temp.id('b2'), 12000, 'USD', '2026-11-03', '2026-10-01', 'autre', gen_random_uuid(), pg_temp.id('a1'));
SELECT pg_temp.refus_direct(pg_temp.passer(:'o1', 'parti', format(', versement_id = %L', x.v)), 'versement_note_incoherente', '9.11 ' || x.nom || ' : refus')
  FROM (VALUES ('noté pour un autre montant', pg_temp.id('98')), ('noté pour une autre personne', pg_temp.id('99'))) AS x(nom, v);
ROLLBACK TO SAVEPOINT envoye;
INSERT INTO public.versements_paie(id, enseignant_id, montant_minor, devise, verse_le, mois, moyen, cle, saisi_par)
VALUES (pg_temp.id('97'), pg_temp.id('b1'), 12000, 'USD', '2026-11-03', '2026-10-01', 'autre', gen_random_uuid(), pg_temp.id('a1'));
UPDATE public.versement_ordres SET etat = 'parti', versement_id = pg_temp.id('97') WHERE id = (:'o1'::jsonb ->> 'id')::uuid;
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b1', 'stripe', '14')),
  'versement_rien_a_verser', '9.12 parti : le mois est soldé, rien de plus à verser');
INSERT INTO public.revenus_enseignant_autres(enseignant_id, mois, nature, libelle, montant_minor, devise, cle_idempotence, attribue_par)
VALUES (pg_temp.id('b1'), '2026-10-01', 'prime', 'Prime tardive', 1000, 'USD', 'vo-prime-tardive', pg_temp.id('a1'));
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b1', 'payoneer', '14', 'Malgré tout')),
  'versement_autre_voie', '9.13 un mois parti par une voie ne se complète pas par une autre, même avec une explication');
SELECT pg_temp.vrai(pg_temp.place(pg_temp.par('ac', 'accountant', pg_temp.export()), 'b1') = 'autre_voie',
  '9.14 le fichier Wise ne complète pas non plus un mois parti par une autre voie');
SELECT pg_temp.refus_direct(pg_temp.passer(:'o1', 'retourne'), 'versement_note_incoherente', '9.15 « retourné » exige que le versement noté soit annulé');
UPDATE public.versements_paie SET annule_le = now(), annule_par = pg_temp.id('a1'), annule_motif = 'Argent revenu' WHERE id = pg_temp.id('97');
UPDATE public.versement_ordres SET etat = 'retourne' WHERE id = (:'o1'::jsonb ->> 'id')::uuid;
SELECT pg_temp.vrai((pg_temp.par('ac', 'accountant', pg_temp.preparer('b1', 'payoneer', '14')) -> 'montant' ->> 'mineur') = '13000',
  '9.16 l''argent revenu redevient dû, par la voie choisie');
ROLLBACK TO SAVEPOINT avant;

-- ------------------------------------------------------------------
-- 10. Le journal : chaque étape, son auteur, jamais réécrit
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(
  (SELECT array_agg(j.etat_ordre || ' ' || right(j.auteur::text, 2) ORDER BY j.le, j.etat_ordre) = ARRAY['a_valider a1', 'annule ac']
          AND bool_and(j.total_minor = 9000 AND j.devise = 'USD' AND j.mois = '2026-10-01' AND j.profile_id = pg_temp.id('b2'))
     FROM public.versement_journal j WHERE j.objet = 'ordre_versement' AND j.ordre_id = (:'o2'::jsonb ->> 'id')::uuid),
  '10.1 préparé par la direction, annulé par la comptabilité : deux lignes, avec leur auteur, le mois et le montant');
SELECT pg_temp.refus_direct($$UPDATE public.versement_journal SET auteur = NULL WHERE objet = 'ordre_versement'$$,
  '42501', '10.2 le journal ne se réécrit pas');
SELECT pg_temp.vrai(pg_temp.par('b2', 'teacher', 'SELECT public.mon_journal_coordonnees_versement()') = '[]'::jsonb,
  '10.3 l''enseignant ne voit pas ces lignes dans son journal de coordonnées');
SELECT pg_temp.vrai(
  (SELECT bool_and((x ->> 'enCours')::boolean) AND count(*) FILTER (WHERE x ->> 'id' IN (:'o1'::jsonb ->> 'id', :'o4'::jsonb ->> 'id')) = 2
     FROM jsonb_array_elements(pg_temp.par('a1', 'admin', 'SELECT public.versement_ordres_direction()')) x)
  AND (SELECT count(*) FILTER (WHERE x ->> 'id' = :'o2'::jsonb ->> 'id') = 1 AND bool_and(x ->> 'mois' = '2026-10-01')
         FROM jsonb_array_elements(pg_temp.par('a1', 'admin', 'SELECT public.versement_ordres_direction(DATE ''2026-10-20'')')) x),
  '10.4 sans mois : tout ce qui est en cours ; avec un mois : tous ses ordres, annulés compris');

-- ------------------------------------------------------------------
-- 11. Un compte effacé ne laisse pas ses références de paiement
-- ------------------------------------------------------------------
SELECT private.cpt_anonymiser_suite(pg_temp.id('b1'));
SELECT pg_temp.vrai(
  (SELECT count(*) = 2 AND bool_and(NOT actif AND retire_le IS NOT NULL
            AND coalesce(reference_prestataire, reference_moyen, pays, devise, quatre_derniers) IS NULL)
     FROM public.versement_beneficiaires WHERE enseignant_id = pg_temp.id('b1'))
  AND private.cpt_anonymiser_suite(pg_temp.id('b1')) = 0
  AND (SELECT bool_and(actif) FROM public.versement_beneficiaires WHERE enseignant_id = pg_temp.id('b2')),
  '11.1 références vidées, une seule fois ; la voisine ne bouge pas');
SELECT pg_temp.refus(pg_temp.par('a1', 'admin', pg_temp.decider(:'o1', 'valider', '71')),
  'versement_beneficiaire_absent', '11.2 son ordre en attente ne se valide plus');
ROLLBACK;

-- ==================================================================
-- PARTIE B : deux sessions en même temps
-- ==================================================================
\ir _lignes_photo.sql
SELECT pg_temp.poser();
SELECT pg_temp.ouvrir();

-- L'extension ne vit que dans cette transaction, annulée ; les autres sessions valident les leurs.
BEGIN;
CREATE EXTENSION IF NOT EXISTS dblink;
SELECT pg_catalog.set_config('search_path', 'public, ' || n.nspname, true)
  FROM pg_catalog.pg_extension e JOIN pg_catalog.pg_namespace n ON n.oid = e.extnamespace WHERE e.extname = 'dblink';

SELECT pg_temp.croiser(pg_temp.texte('ac', 'accountant', pg_temp.preparer('b1', 'stripe', '01')),
                       pg_temp.texte('a1', 'admin', pg_temp.preparer('b1', 'payoneer', '02'))) AS r \gset
SELECT :'r'::jsonb -> 'un' AS o1 \gset
SELECT pg_temp.vrai((:'r'::jsonb ->> 'attend')::boolean AND :'o1'::jsonb ->> 'etat' = 'a_valider'
  AND :'r'::jsonb -> 'deux' ->> 'refus' = 'versement_ordre_en_cours'
  AND (SELECT count(*) = 1 FROM public.versement_ordres WHERE enseignant_id = pg_temp.id('b1')),
  'B1 deux préparations en même temps, deux voies : la seconde attend, puis est refusée ; un seul ordre');

SELECT pg_temp.croiser(pg_temp.texte('a1', 'admin', pg_temp.decider(:'o1', 'valider', '71')),
                       pg_temp.texte('a2', 'admin', pg_temp.decider(:'o1', 'valider', '72'))) AS r \gset
SELECT pg_temp.vrai((:'r'::jsonb ->> 'attend')::boolean AND :'r'::jsonb -> 'un' ->> 'etat' = 'validee'
  AND :'r'::jsonb -> 'deux' ->> 'code' = 'RV003' AND pg_temp.etats(:'o1') = 'valide/validee'
  AND (SELECT count(*) = 1 FROM public.versement_journal WHERE ordre_id = (:'o1'::jsonb ->> 'id')::uuid AND etat_ordre = 'valide'),
  'B2 deux validations de la même demande en même temps : une seule passe, l''autre lit « déjà décidée »');

-- 120 $ sont validés sur 250 $ : 90 $ ou 70 $ passent, pas les deux.
SELECT pg_temp.seul('ac', 'accountant', pg_temp.preparer('b2', 'stripe', '03')) AS o2 \gset
SELECT pg_temp.seul('ac', 'accountant', pg_temp.preparer('b7', 'stripe', '04')) AS o7 \gset
SELECT pg_temp.croiser(pg_temp.texte('a1', 'admin', pg_temp.decider(:'o2', 'valider', '73')),
                       pg_temp.texte('a2', 'admin', pg_temp.decider(:'o7', 'valider', '74'))) AS r \gset
SELECT pg_temp.vrai((:'r'::jsonb ->> 'attend')::boolean AND :'r'::jsonb -> 'un' ->> 'etat' = 'validee'
  AND :'r'::jsonb -> 'deux' ->> 'refus' = 'versement_plafond_jour' AND pg_temp.etats(:'o7') = 'a_valider/en_attente',
  'B3 deux ordres validés en même temps : ensemble ils dépassent le plafond du jour, le second est refusé');

SELECT pg_temp.croiser(pg_temp.texte('ac', 'accountant', pg_temp.annuler(:'o7', 'Reprise')),
                       pg_temp.texte('a2', 'admin', pg_temp.decider(:'o7', 'valider', '75')), true) AS r \gset
SELECT pg_temp.vrai((:'r'::jsonb ->> 'attend')::boolean AND :'r'::jsonb -> 'un' ->> 'etat' = 'annule'
  AND :'r'::jsonb -> 'deux' ->> 'code' = 'RV003' AND pg_temp.etats(:'o7') = 'annule/annulee',
  'B4 annuler et valider en même temps, l''annulation d''abord : elle gagne, sans blocage mutuel');

SELECT pg_temp.seul('ac', 'accountant', pg_temp.annuler(:'o2', 'Reprise')) AS n2 \gset
SELECT pg_temp.seul('ac', 'accountant', pg_temp.preparer('b2', 'stripe', '07')) AS o2 \gset
SELECT pg_temp.croiser(pg_temp.texte('a1', 'admin', pg_temp.decider(:'o2', 'valider', '76')),
                       pg_temp.texte('ac', 'accountant', pg_temp.annuler(:'o2', 'Arrêt')), true) AS r \gset
SELECT pg_temp.vrai((:'r'::jsonb ->> 'attend')::boolean AND :'r'::jsonb -> 'un' ->> 'etat' = 'validee'
  AND :'r'::jsonb -> 'deux' ->> 'etat' = 'annule' AND pg_temp.etats(:'o2') = 'annule/validee',
  'B5 la validation d''abord : l''annulation passe après elle, l''ordre finit annulé');

SELECT pg_temp.croiser(pg_temp.texte('ac', 'accountant', pg_temp.preparer('b7', 'stripe', '05')),
                       pg_temp.texte('a1', 'admin', pg_temp.export())) AS r \gset
SELECT pg_temp.vrai((:'r'::jsonb ->> 'attend')::boolean AND :'r'::jsonb -> 'un' ->> 'etat' = 'a_valider'
  AND pg_temp.place(:'r'::jsonb -> 'deux', 'b7') = 'ordre_en_cours',
  'B6 un ordre se prépare pendant l''export Wise : le fichier attend et laisse cet enseignant à part');

SELECT pg_temp.seul('ac', 'accountant', pg_temp.annuler(:'r'::jsonb -> 'un', 'Reprise')) AS n7 \gset
SELECT pg_temp.croiser(pg_temp.texte('a1', 'admin', pg_temp.export()),
                       pg_temp.texte('ac', 'accountant', pg_temp.preparer('b7', 'stripe', '06'))) AS r \gset
SELECT pg_temp.vrai((:'r'::jsonb ->> 'attend')::boolean AND pg_temp.place(:'r'::jsonb -> 'un', 'b7') = 'fichier'
  AND :'r'::jsonb -> 'deux' ->> 'refus' = 'versement_deja_exporte_wise',
  'B7 l''export Wise d''abord : l''ordre attend, puis demande une explication');
ROLLBACK;
\ir _lignes_retablir.sql
\o
SELECT 'VERSEMENTS LOT 1 : ' || last_value || ' controles verts' AS resultat FROM controles;
