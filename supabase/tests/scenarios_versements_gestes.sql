-- VERSEMENTS AUX ENSEIGNANTS, LOT 2 (24/12/2026, migrations versements_gestes, 20261226390620 à 390630).
-- Une personne fait le virement elle-même, sur le site du prestataire ; l'application le note une seule fois.
--
-- Partie A, une transaction annulée à la fin :
--   1 droits, et la comptabilité inchangée ; 2 la chaîne entière ; 3 ce qui arrête un virement avant qu'il parte, et au
--   moment de le noter ; 4 qui fait le virement ; 5 date et référence ; 6 l'argent est revenu ; 7 les anciens gestes ;
--   8 où part l'argent, voie par voie ; 9 le tableau dit ce que « préparer » dirait ; 10 « À valider » ; 11 réglages.
-- Partie B, deux vraies sessions (dblink) : double clic ; deux personnes sur le même virement ; un versement noté à la
--   main en même temps ; deux notes à la main ; annuler pendant l'envoi ; deux retours. Ses lignes sont validées, puis
--   retirées par _lignes_retablir.sql.
\o /dev/null

\ir _versements_outils.sql

-- Les textes d'appel de ce lot.
CREATE FUNCTION pg_temp.commencer(p_ordre jsonb, p_reprendre boolean DEFAULT false) RETURNS text LANGUAGE sql AS $$
  SELECT pg_catalog.format('SELECT public.versement_ordre_commencer(%L, %L)', p_ordre ->> 'id', p_reprendre) $$;
CREATE FUNCTION pg_temp.envoi(p_ordre jsonb, p_cle text, p_reference text DEFAULT 'VRT-2026-001', p_jours integer DEFAULT 0)
RETURNS text LANGUAGE sql AS $$
  SELECT pg_catalog.format('SELECT public.versement_ordre_noter_envoi(%L, %L, %L, %L)', p_ordre ->> 'id',
    (pg_catalog.now() AT TIME ZONE 'UTC')::date + p_jours, p_reference, pg_temp.id(p_cle)) $$;
CREATE FUNCTION pg_temp.retour(p_ordre jsonb, p_motif text DEFAULT 'Compte fermé') RETURNS text LANGUAGE sql AS $$
  SELECT pg_catalog.format('SELECT public.versement_ordre_noter_retour(%L, %L)', p_ordre ->> 'id', p_motif) $$;
CREATE FUNCTION pg_temp.noter(p_ens text, p_montant bigint, p_cle text, p_devise text DEFAULT 'USD', p_mois date DEFAULT '2026-10-01')
RETURNS text LANGUAGE sql AS $$
  SELECT pg_catalog.format('SELECT public.versement_paie_noter(%L, %s, %L, DATE ''2026-11-03'', ''virement_bancaire'', ''WISE-1'', %L, NULL, %L)',
    pg_temp.id(p_ens), p_montant, p_devise, p_mois, pg_temp.id(p_cle)) $$;
CREATE FUNCTION pg_temp.annuler_note(p_versement text, p_motif text DEFAULT 'Erreur de saisie') RETURNS text LANGUAGE sql AS $$
  SELECT pg_catalog.format('SELECT public.versement_paie_annuler(%L, %L)', p_versement, p_motif) $$;
CREATE FUNCTION pg_temp.tableau(p_mois date DEFAULT NULL) RETURNS text LANGUAGE sql AS $$
  SELECT pg_catalog.format('SELECT public.versement_tableau_direction(%L)', p_mois) $$;
-- Ce que le tableau dit d'un enseignant pour une voie : « absent », « possible », ou la clé du refus.
CREATE FUNCTION pg_temp.dit(p_tableau jsonb, p_ens text, p_voie text) RETURNS text LANGUAGE sql AS $$
  SELECT coalesce((SELECT coalesce(x -> 'refus' ->> p_voie, 'possible')
                     FROM pg_catalog.jsonb_array_elements(p_tableau -> 'enseignants') x
                    WHERE x ->> 'enseignantId' = pg_temp.id(p_ens)::text), 'absent') $$;
-- Les versements comptés pour un enseignant en octobre : combien, et pour quel total.
CREATE FUNCTION pg_temp.verse(p_ens text) RETURNS text LANGUAGE sql AS $$
  SELECT count(*) || '/' || coalesce(sum(p.montant_minor), 0) FROM public.versements_paie p
   WHERE p.enseignant_id = pg_temp.id(p_ens) AND p.mois = '2026-10-01' AND p.annule_le IS NULL $$;
-- Le même parcours pour plusieurs contrôles : préparé par la comptabilité, validé par la direction, virement commencé.
CREATE FUNCTION pg_temp.jusqua(p_ens text, p_voie text, p_cle text, p_etat text, p_motif text DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql AS $$
DECLARE
  o jsonb := pg_temp.par('ac', 'accountant', pg_temp.preparer(p_ens, p_voie, p_cle, p_motif));
  v jsonb;
BEGIN
  IF p_etat IN ('valide', 'a_confirmer') THEN
    v := pg_temp.par('a1', 'admin', pg_temp.decider(o, 'valider', 'd' || pg_catalog.right(p_cle, 1)));
  END IF;
  IF p_etat = 'a_confirmer' THEN
    v := pg_temp.par('ac', 'accountant', pg_temp.commencer(o));
  END IF;
  IF o ? 'refus' OR coalesce(v ? 'refus', false) THEN
    RAISE EXCEPTION 'VERSEMENTS ROUGE : parcours % % arrêté : % %', p_ens, p_voie, o, v;
  END IF;
  RETURN o;
END $$;

-- ==================================================================
-- PARTIE A
-- ==================================================================
BEGIN;
SELECT pg_temp.poser();

-- ------------------------------------------------------------------
-- 1. Qui peut appeler, et la comptabilité inchangée
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(
  (SELECT bool_and(pg_catalog.has_function_privilege('authenticated', f::regprocedure, 'EXECUTE')
               AND NOT pg_catalog.has_function_privilege('anon', f::regprocedure, 'EXECUTE')
               AND NOT pg_catalog.has_function_privilege('service_role', f::regprocedure, 'EXECUTE')
               AND NOT pg_catalog.has_function_privilege('agent_ro', f::regprocedure, 'EXECUTE'))
     FROM unnest(ARRAY['public.versement_ordre_commencer(uuid,boolean)', 'public.versement_ordre_noter_envoi(uuid,date,text,uuid)',
       'public.versement_ordre_noter_retour(uuid,text)', 'public.versement_tableau_direction(date)',
       'public.versement_paie_noter(uuid,bigint,text,date,text,text,date,text,uuid)',
       'public.versement_paie_annuler(uuid,text)']) f),
  '1.1 six gestes, ouverts à un compte connecté seulement');
SELECT pg_temp.vrai(
  (SELECT array_agg(p.oid::regprocedure::text ORDER BY p.proname) FROM pg_catalog.pg_proc p
    WHERE p.prosrc ~* '(insert\s+into|update|delete\s+from)\s+(only\s+)?(public\.)?versements_paie\M')
    = ARRAY['private.versement_paie_annuler(uuid,text)',
            'private.versement_paie_noter(uuid,bigint,text,date,text,text,date,text,uuid)']
  AND (SELECT array_agg(pg_catalog.md5(regexp_replace(regexp_replace(p.prosrc, '--[^\n]*', '', 'g'), '\s+', '', 'g'))
                        ORDER BY p.proname) FROM pg_catalog.pg_proc p
        WHERE p.pronamespace = 'private'::regnamespace AND p.proname IN ('versement_paie_annuler', 'versement_paie_noter'))
    = ARRAY['4468715d73eac8c978ccd50b1c7aaf81', '5eea48393514d12ab608a60f7290338f']
  AND NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p, unnest(ARRAY['anon', 'authenticated', 'service_role', 'agent_ro']) r
                   WHERE p.pronamespace = 'private'::regnamespace AND p.proname LIKE 'versement\_%'
                     AND pg_catalog.has_function_privilege(r, p.oid, 'EXECUTE')),
  '1.2 deux fonctions seulement écrivent un versement, le même code qu''avant, et personne ne les appelle directement');
SELECT pg_temp.vrai(
  (SELECT bool_and(p.prosecdef AND p.proconfig = ARRAY['search_path=""']) AND count(*) >= 6 FROM pg_catalog.pg_proc p
    WHERE p.pronamespace IN ('public'::regnamespace, 'private'::regnamespace)
      AND p.proname IN ('versement_ordre_commencer', 'versement_ordre_noter_envoi', 'versement_ordre_noter_retour',
                        'versement_tableau_direction', 'versement_paie_noter', 'versement_paie_annuler')),
  '1.3 chemin de recherche vide sur chacune');
SELECT pg_temp.refus(pg_temp.par(x.qui, x.role, f.appel), '42501', '1.4 ' || f.nom || ' : refusé au rôle ' || coalesce(x.role, 'aucun'))
  FROM (VALUES ('b1', 'teacher'), ('d1', 'guardian'), ('e1', 'student'), ('c1', 'controller'), (NULL, NULL)) AS x(qui, role),
       (VALUES ('commencer', pg_temp.commencer('{"id": "5e100000-0000-4000-8000-000000000001"}')),
               ('noter l''envoi', pg_temp.envoi('{"id": "5e100000-0000-4000-8000-000000000001"}', '02')),
               ('noter le retour', pg_temp.retour('{"id": "5e100000-0000-4000-8000-000000000001"}')),
               ('lire le tableau', pg_temp.tableau()), ('lire le mois', pg_temp.tableau('2026-10-01')),
               ('noter à la main', pg_temp.noter('b1', 100, '02')),
               ('annuler à la main', pg_temp.annuler_note(pg_temp.id('01')::text))) AS f(nom, appel);
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', f.appel, 'aal1'),
    'reserve a la direction et a la comptabilite, en double verification', '1.5 ' || f.nom || ' : la seconde étape de connexion est exigée')
  FROM (VALUES ('commencer', pg_temp.commencer('{"id": "5e100000-0000-4000-8000-000000000001"}')),
               ('noter l''envoi', pg_temp.envoi('{"id": "5e100000-0000-4000-8000-000000000001"}', '02')),
               ('noter le retour', pg_temp.retour('{"id": "5e100000-0000-4000-8000-000000000001"}'))) AS f(nom, appel);
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', f.appel), 'P0002', '1.6 ' || f.nom || ' : un ordre inconnu est refusé')
  FROM (VALUES ('commencer', pg_temp.commencer('{"id": "5e100000-0000-4000-8000-000000000001"}')),
               ('noter l''envoi', pg_temp.envoi('{"id": "5e100000-0000-4000-8000-000000000001"}', '02')),
               ('noter le retour', pg_temp.retour('{"id": "5e100000-0000-4000-8000-000000000001"}'))) AS f(nom, appel);

-- ------------------------------------------------------------------
-- 2. La chaîne entière, par une voie qui n'est pas Wise
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.par('ac', 'accountant', pg_temp.tableau()) = '{"voies": [], "refus": "versement_voie_eteinte", "ordres": []}'::jsonb,
  '2.1 à l''installation, aucune voie : le tableau le dit, et rien d''autre');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b1', 'verto', '01', NULL, date_trunc('month', now())::date)),
  'versement_voie_eteinte', '2.1 voie éteinte et mois pas terminé : la première raison dite est la voie');
SELECT pg_temp.ouvrir();
UPDATE public.app_config SET value = 'true' WHERE key IN ('versement.verto_actif', 'versement.pawapay_actif');
SELECT pg_temp.par('a1', 'admin', 'SELECT public.releve_paie_mensuel(DATE ''2026-10-01'')') AS releve \gset
SELECT pg_temp.par('ac', 'accountant', pg_temp.preparer('b1', 'verto', '01')) AS o1 \gset
SELECT pg_temp.vrai(:'o1'::jsonb ->> 'voie' = 'verto' AND :'o1'::jsonb -> 'montant' = '{"mineur": 12000, "devise": "USD"}'
  AND :'o1'::jsonb -> 'compte' = '{"titulaire": "Fatou Essai", "lienTitulaire": null, "numeroMasque": "••••1234", "pays": "SN"}'::jsonb,
  '2.2 préparé par Verto : l''ordre dit sur quel compte, le numéro reste masqué');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.commencer(:'o1')),
  'versement_sans_validation', '2.3 pas encore validé : le compte à payer ne se lit pas');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.envoi(:'o1', '02')),
  'versement_sans_validation', '2.4 pas encore validé : rien ne se note');
SELECT pg_temp.par('a1', 'admin', pg_temp.decider(:'o1', 'valider', '71')) AS d1 \gset
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.envoi(:'o1', '02')),
  'versement_etat_interdit', '2.5 validé mais pas commencé : rien ne se note');
SELECT pg_temp.par('ac', 'accountant', pg_temp.commencer(:'o1')) AS c1 \gset
SELECT pg_temp.vrai(:'c1'::jsonb -> 'compte' ->> 'numeroCompte' = '0000911234' AND :'c1'::jsonb -> 'compte' ->> 'swift' = 'ABCDSNDA'
  AND :'c1'::jsonb -> 'compte' ->> 'titulaire' = 'Fatou Essai' AND :'c1'::jsonb -> 'compte' ->> 'ville' = 'Dakar'
  AND :'c1'::jsonb -> 'compte' ->> 'libelle' = 'Rewayah paie 2026-10'
  AND :'c1'::jsonb -> 'ordre' ->> 'etat' = 'a_confirmer' AND :'c1'::jsonb -> 'ordre' ->> 'commencePar' = 'Karima Essai'
  AND (:'c1'::jsonb -> 'ordre' ->> 'commenceLe') IS NOT NULL AND pg_temp.verse('b1') = '0/0'
  AND (:'c1'::jsonb -> 'ordre' ->> 'commenceParMoi')::boolean
  AND NOT (pg_temp.par('a1', 'admin', pg_temp.tableau()) -> 'ordres' -> 0 ->> 'commenceParMoi')::boolean
  AND NOT (:'o1'::jsonb ->> 'commenceParMoi')::boolean,
  '2.6 validé : la personne lit le compte à payer, l''ordre dit qui fait le virement, et si c''est elle ; rien n''est encore versé');
SELECT pg_temp.vrai(
  (SELECT count(*) = 1 AND bool_and(a.actor = pg_temp.id('ac') AND a.payload::text !~ '0000911234') FROM public.audit_logs a
    WHERE a.action = 'versement_compte_lu' AND a.row_id = :'o1'::jsonb ->> 'id')
  AND pg_temp.par('ac', 'accountant', 'SELECT public.versement_ordres_direction()')::text !~ '0000911234',
  '2.7 la lecture du compte est dans le journal, sans le numéro ; la liste ne montre jamais le numéro entier');
SELECT pg_temp.par('ac', 'accountant', pg_temp.envoi(:'o1', '02')) AS e1 \gset
SELECT pg_temp.vrai(:'e1'::jsonb ->> 'etat' = 'parti' AND NOT (:'e1'::jsonb ->> 'enCours')::boolean
  AND :'e1'::jsonb ->> 'reference' = 'VRT-2026-001' AND :'e1'::jsonb ->> 'notePar' = 'Karima Essai'
  AND (:'e1'::jsonb ->> 'verseLe')::date = (now() AT TIME ZONE 'UTC')::date AND pg_temp.verse('b1') = '1/12000',
  '2.8 « J''ai envoyé l''argent » : l''ordre est parti, un seul versement, du montant de l''ordre');
SELECT pg_temp.vrai(
  (SELECT p.moyen = 'virement_bancaire' AND p.devise = 'USD' AND p.reference = 'VRT-2026-001' AND p.saisi_par = pg_temp.id('ac')
          AND o.versement_id = p.id AND o.reference_prestataire = p.reference AND o.parti_le IS NOT NULL
     FROM public.versement_ordres o JOIN public.versements_paie p ON p.id = o.versement_id WHERE o.id = (:'o1'::jsonb ->> 'id')::uuid)
  AND (SELECT count(*) = 1 AND bool_and(m.sens = 'sortie' AND m.montant_minor = 12000) FROM public.tresorerie_mouvements m
        WHERE m.source_type = 'payout' AND m.source_id = (SELECT versement_id::text FROM public.versement_ordres WHERE id = (:'o1'::jsonb ->> 'id')::uuid)),
  '2.9 noté par la fonction de toujours : la trésorerie bouge une fois, et le versement et l''ordre se connaissent');
SELECT pg_temp.vrai(pg_temp.par('ac', 'accountant', pg_temp.envoi(:'o1', '02')) = :'e1'::jsonb AND pg_temp.verse('b1') = '1/12000',
  '2.10 la même demande rejouée rend la même réponse, sans second versement');
SELECT pg_temp.refus(pg_temp.par('a1', 'admin', pg_temp.envoi(:'o1', '03', 'VRT-2026-002')),
  'versement_deja_parti', '2.11 une autre personne note le même envoi : refus');
SELECT pg_temp.refus(pg_temp.par('a1', 'admin', pg_temp.commencer(:'o1', true)),
  'versement_deja_parti', '2.12 un virement parti ne se recommence pas');
SELECT pg_temp.vrai(pg_temp.par('a1', 'admin', 'SELECT public.releve_paie_mensuel(DATE ''2026-10-01'')') = :'releve'::jsonb,
  '2.13 la paie calculée n''a pas bougé');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b1', x.voie, '03', 'Malgré tout')), x.attendu, '2.14 le mois est soldé, par ' || x.voie || ' : rien de plus')
  FROM (VALUES ('verto', 'versement_rien_a_verser'), ('wise', 'versement_autre_voie'), ('stripe', 'versement_autre_voie')) AS x(voie, attendu);
SELECT pg_temp.refus(pg_temp.par('a1', 'admin', pg_temp.noter('b1', 12000, '04')),
  'versement_depasse_reste', '2.15 le même mois noté à la main ensuite : refus');
SAVEPOINT fichier;
SELECT pg_temp.vrai(pg_temp.place(pg_temp.par('ac', 'accountant', pg_temp.export()), 'b1') IS NULL,
  '2.16 le fichier Wise ne le contient plus');
ROLLBACK TO SAVEPOINT fichier;
-- Ce que l'enseignant voit : comme pour un versement noté à la main.
SELECT pg_temp.par('ac', 'accountant', pg_temp.noter('b2', 9000, '05')) AS n2 \gset
SELECT pg_temp.vrai(
  (SELECT count(*) = 1 AND bool_and(x ->> 'moyen' = 'virement_bancaire' AND x ->> 'reference' = 'VRT-2026-001' AND x ->> 'annule' = 'false'
            AND x -> 'montant' = '{"mineur": 12000, "devise": "USD"}')
     FROM jsonb_array_elements(pg_temp.par('b1', 'teacher', 'SELECT public.mes_versements_paie()')) x)
  AND (SELECT array_agg(k ORDER BY k) FROM jsonb_object_keys(pg_temp.par('b1', 'teacher', 'SELECT public.mes_versements_paie()') -> 0) k)
    = (SELECT array_agg(k ORDER BY k) FROM jsonb_object_keys(pg_temp.par('b2', 'teacher', 'SELECT public.mes_versements_paie()') -> 0) k),
  '2.17 l''enseignant voit son versement comme avant : ni plus, ni moins');
SELECT pg_temp.vrai(
  (SELECT array_agg(j.etat_ordre || ' ' || right(j.auteur::text, 2) ORDER BY j.le, j.id) FROM public.versement_journal j
    WHERE j.ordre_id = (:'o1'::jsonb ->> 'id')::uuid)
    = ARRAY['a_valider ac', 'valide a1', 'a_confirmer ac', 'envoye ac', 'parti ac'],
  '2.18 le journal garde chaque étape avec son auteur');

-- ------------------------------------------------------------------
-- 3. Ce qui arrête un virement : avant qu'il parte, puis au moment de le noter
-- ------------------------------------------------------------------
SELECT pg_temp.jusqua('b7', 'verto', '06', 'valide') AS o7 \gset
SAVEPOINT avant;
CREATE FUNCTION pg_temp.arrets(p_ordre jsonb, p_etape text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  r record;
  v_appel text := CASE p_etape WHEN 'commencer' THEN pg_temp.commencer(p_ordre) ELSE pg_temp.envoi(p_ordre, '07') END;
  v_etat text := (SELECT etat FROM public.versement_ordres WHERE id = (p_ordre ->> 'id')::uuid);
BEGIN
  FOR r IN SELECT * FROM (VALUES
    ('voie éteinte', 'versement_voie_eteinte', $q$UPDATE public.app_config SET value = 'false' WHERE key = 'versement.verto_actif'$q$),
    ('plafond retiré', 'versement_plafond_absent', $q$UPDATE public.app_config SET key = 'essai.plafond' WHERE key = 'versement.plafond_jour_mineur'$q$),
    ('plafond par versement baissé d''un centime sous le montant', 'versement_plafond_unitaire', $q$UPDATE public.app_config SET value = '6999' WHERE key = 'versement.plafond_unitaire_mineur'$q$),
    ('plafond du jour déjà pris par le premier virement', 'versement_plafond_jour', $q$UPDATE public.app_config SET value = '18999' WHERE key = 'versement.plafond_jour_mineur'$q$),
    ('il reste moins à verser', 'versement_montant_change', $q$INSERT INTO public.versements_paie(enseignant_id, montant_minor, devise, verse_le, mois, moyen, cle, saisi_par)
       VALUES (pg_temp.id('b7'), 1, 'USD', '2026-11-03', '2026-10-01', 'autre', gen_random_uuid(), pg_temp.id('a1'))$q$),
    ('plus rien à verser', 'versement_rien_a_verser', $q$INSERT INTO public.versements_paie(enseignant_id, montant_minor, devise, verse_le, mois, moyen, cle, saisi_par)
       VALUES (pg_temp.id('b7'), 7000, 'USD', '2026-11-03', '2026-10-01', 'autre', gen_random_uuid(), pg_temp.id('a1'))$q$),
    ('coordonnées changées, même revalidées', 'versement_beneficiaire_change', $q$UPDATE public.versement_coordonnees SET active = false, retire_le = now() WHERE profile_id = pg_temp.id('b7');
       INSERT INTO public.versement_coordonnees(profile_id, prestataire, devise_cible, titulaire, numero_compte, swift, adresse_pays, adresse_ville, adresse_ligne, valide_le, valide_par)
       VALUES (pg_temp.id('b7'), 'wise', 'USD', 'Leila Essai', '9999999999', 'ABCDSNDA', 'SN', 'Dakar', 'Plateau', now(), pg_temp.id('a1'))$q$),
    ('coordonnées retirées', 'versement_beneficiaire_absent', $q$UPDATE public.versement_coordonnees SET active = false, retire_le = now() WHERE profile_id = pg_temp.id('b7')$q$)
    ) AS x(nom, attendu, changement)
  LOOP
    BEGIN
      EXECUTE r.changement;
      PERFORM pg_temp.refus(pg_temp.par('ac', 'accountant', v_appel), r.attendu, '3. ' || p_etape || ', ' || r.nom || ' : refus');
      PERFORM pg_temp.vrai((SELECT o.etat = v_etat AND o.versement_id IS NULL FROM public.versement_ordres o WHERE o.id = (p_ordre ->> 'id')::uuid),
        '3. ' || p_etape || ', ' || r.nom || ' : l''ordre n''a pas bougé, rien n''est noté');
      RAISE EXCEPTION 'defaire' USING ERRCODE = 'ZZ001';
    EXCEPTION WHEN SQLSTATE 'ZZ001' THEN NULL;
    END;
  END LOOP;
END $$;
SELECT pg_temp.arrets(:'o7', 'commencer');
SELECT pg_temp.vrai(pg_temp.par('ac', 'accountant', pg_temp.commencer(:'o7')) -> 'ordre' ->> 'etat' = 'a_confirmer',
  '3.1 rien n''a changé : le virement commence');
SELECT pg_temp.arrets(:'o7', 'noter');
-- 120 $ sont partis et 70 $ sont engagés aujourd'hui : 190 $, au centime près.
UPDATE public.app_config SET value = '19000' WHERE key = 'versement.plafond_jour_mineur';
SELECT pg_temp.vrai(pg_temp.par('ac', 'accountant', pg_temp.envoi(:'o7', '07')) ->> 'etat' = 'parti', '3.2 plafond du jour atteint au centime près : noté');
ROLLBACK TO SAVEPOINT avant;
-- Un point de fin de séance manque : le mois attend, même après la validation.
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana)
VALUES (pg_temp.id('51'), pg_temp.id('b4'), 'enfant', 6, 'Classe VO', 1, 8, 'Europe/Paris');
INSERT INTO public.groupe_membres(groupe_id, student_id, joined_at) VALUES (pg_temp.id('51'), pg_temp.id('e1'), TIMESTAMPTZ '2026-10-01 00:00+02');
UPDATE public.app_config SET value = to_jsonb(TIMESTAMPTZ '2026-11-01 00:00+01') WHERE key = 'point_seance.debut';
SELECT pg_temp.par('ac', 'accountant', pg_temp.preparer('b4', 'stripe', '08', NULL, '2026-11-01')) AS o4 \gset
SELECT pg_temp.par('a1', 'admin', pg_temp.decider(:'o4', 'valider', '72')) AS d4 \gset
SELECT pg_temp.seance('52', '2026-11-10 08:00+01');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.commencer(:'o4')),
  'versement_attente_point', '3.3 un point de fin de séance manque : le virement ne commence pas');
ROLLBACK TO SAVEPOINT avant;
-- Le montant a monté depuis : l'ordre part pour son montant, le complément suit par la même voie.
SELECT pg_temp.par('ac', 'accountant', pg_temp.commencer(:'o7')) AS c7 \gset
INSERT INTO public.revenus_enseignant_autres(enseignant_id, mois, nature, libelle, montant_minor, devise, cle_idempotence, attribue_par)
VALUES (pg_temp.id('b7'), '2026-10-01', 'prime', 'Prime tardive', 1000, 'USD', 'vo-prime-tardive', pg_temp.id('a1'));
SELECT pg_temp.par('ac', 'accountant', pg_temp.envoi(:'o7', '07')) AS e7 \gset
SELECT pg_temp.vrai(:'e7'::jsonb ->> 'etat' = 'parti' AND pg_temp.verse('b7') = '1/7000'
  AND pg_temp.par('ac', 'accountant', pg_temp.preparer('b7', 'verto', '09')) -> 'montant' ->> 'mineur' = '1000',
  '3.4 le montant noté est celui de l''ordre ; le complément est un nouvel ordre, par la même voie');
ROLLBACK TO SAVEPOINT avant;

-- ------------------------------------------------------------------
-- 4. Qui fait le virement : deux personnes ne le font pas sans se voir
-- ------------------------------------------------------------------
SELECT pg_temp.par('ac', 'accountant', pg_temp.commencer(:'o7')) AS c7 \gset
SELECT pg_temp.refus(pg_temp.par('a2', 'admin', pg_temp.commencer(:'o7')),
  'versement_deja_pris', '4.1 quelqu''un fait déjà ce virement : une autre personne ne lit pas le compte sans le savoir');
SELECT pg_temp.vrai(pg_temp.par('ac', 'accountant', pg_temp.commencer(:'o7')) = :'c7'::jsonb
  AND (SELECT count(*) = 1 FROM public.versement_journal WHERE ordre_id = (:'o7'::jsonb ->> 'id')::uuid AND etat_ordre = 'a_confirmer'),
  '4.2 la même personne rouvre son virement : même réponse, aucune étape de plus');
SELECT pg_temp.par('a2', 'admin', pg_temp.commencer(:'o7', true)) AS r7 \gset
SELECT pg_temp.vrai(:'r7'::jsonb -> 'ordre' ->> 'commencePar' = 'Khadija Essai' AND :'r7'::jsonb -> 'compte' ->> 'numeroCompte' = '0000971234'
  AND (SELECT array_agg(right(j.auteur::text, 2) ORDER BY j.le, j.id) = ARRAY['ac', 'a2'] FROM public.versement_journal j
        WHERE j.ordre_id = (:'o7'::jsonb ->> 'id')::uuid AND j.etat_ordre = 'a_confirmer'),
  '4.3 elle le reprend en le disant : l''ordre et le journal portent les deux noms');
SELECT pg_temp.par('ac', 'accountant', pg_temp.annuler(:'o7', 'Aucun virement fait')) AS n7 \gset
SELECT pg_temp.par('ac', 'accountant', pg_temp.preparer('b7', 'payoneer', '09')) AS s7 \gset
SELECT pg_temp.vrai(:'n7'::jsonb ->> 'etat' = 'annule' AND NOT (:'n7'::jsonb ->> 'enCours')::boolean
  AND :'s7'::jsonb ->> 'etat' = 'a_valider' AND :'s7'::jsonb -> 'precedent' ->> 'etat' = 'annule'
  AND :'s7'::jsonb -> 'precedent' ->> 'par' = 'Karima Essai' AND :'s7'::jsonb -> 'precedent' ->> 'motif' = 'Aucun virement fait',
  '4.4 commencé mais pas fait : l''ordre s''annule, le mois est libre, et l''ordre suivant dit qu''un virement avait été commencé');
SELECT pg_temp.par('ac', 'accountant', pg_temp.annuler(:'s7', 'Pas commencé')) AS s7 \gset
SELECT pg_temp.vrai(pg_temp.par('ac', 'accountant', pg_temp.preparer('b7', 'stripe', '08')) -> 'precedent' ->> 'motif' = 'Aucun virement fait',
  '4.4 un ordre annulé avant tout virement ne masque pas celui qui avait été commencé');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', f.appel), 'versement_etat_interdit', '4.5 un ordre annulé : ' || f.nom || ' refusé')
  FROM (VALUES ('commencer', pg_temp.commencer(:'o7')), ('noter l''envoi', pg_temp.envoi(:'o7', '07'))) AS f(nom, appel);
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.annuler(:'o1', 'Trop tard')),
  'versement_ordre_non_annulable', '4.6 un ordre parti ne s''annule pas : il revient');
ROLLBACK TO SAVEPOINT avant;

-- ------------------------------------------------------------------
-- 5. La date et la référence du prestataire
-- ------------------------------------------------------------------
SELECT pg_temp.par('ac', 'accountant', pg_temp.commencer(:'o7')) AS c7 \gset
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.envoi(:'o7', '07', x.reference)),
    'versement_reference_invalide', '5.1 référence ' || x.nom || ' : refus')
  FROM (VALUES ('absente', NULL), ('vide', '  '), ('avec des espaces', 'virement du 24'), ('de 61 caractères', repeat('A', 61)),
               ('qui est le numéro de compte', '0000971234')) AS x(nom, reference);
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.envoi(:'o7', '07', 'VRT-7', x.jours)),
    'versement_date_invalide', '5.2 date ' || x.nom || ' : refus')
  FROM (VALUES ('absente', NULL), ('dans deux jours', 2), ('d''avant la validation', -2)) AS x(nom, jours);
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_catalog.format('SELECT public.versement_ordre_noter_envoi(%L, CURRENT_DATE, ''VRT-7'', NULL)', :'o7'::jsonb ->> 'id')),
  '22023', '5.3 sans clé : refus');
SAVEPOINT date;
SELECT pg_temp.vrai(pg_temp.par('ac', 'accountant', pg_temp.envoi(:'o7', '07', ' VRT-7 ')) ->> 'reference' = 'VRT-7',
  '5.4 le jour de la validation, des espaces autour de la référence : noté sans eux');
ROLLBACK TO SAVEPOINT date;
UPDATE public.finance_validations SET decide_le = decide_le - interval '3 days' WHERE id = (:'o7'::jsonb ->> 'validationId')::uuid;
SELECT pg_temp.vrai(pg_temp.par('ac', 'accountant', pg_temp.envoi(:'o7', '07', 'VRT-7', -3)) ->> 'verseLe' = ((now() AT TIME ZONE 'UTC')::date - 3)::text,
  '5.5 validé il y a trois jours, viré le jour même, noté aujourd''hui : la vraie date est gardée');
ROLLBACK TO SAVEPOINT date;
-- La clé d'un autre versement ne relie pas ce versement à l'ordre.
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.envoi(:'o7', '05', 'VRT-7')),
  'versement_note_incoherente', '5.6 une demande qui a déjà servi pour un autre versement : refus, rien n''est écrit');
SELECT pg_temp.vrai(pg_temp.etats(:'o7') = 'a_confirmer/validee' AND pg_temp.verse('b7') = '0/0', '5.7 après ces refus, l''ordre attend toujours');
ROLLBACK TO SAVEPOINT avant;

-- ------------------------------------------------------------------
-- 6. L'argent est revenu
-- ------------------------------------------------------------------
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.retour(:'o7')), 'versement_pas_parti', '6.1 rien n''est parti : rien ne revient');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.retour(:'o1', x.motif)), 'versement_motif_invalide', '6.2 ' || x.nom || ' : refus')
  FROM (VALUES ('sans motif', NULL), ('motif vide', '  '), ('motif de deux lettres', 'ok'), ('motif trop long', repeat('a', 501))) AS x(nom, motif);
UPDATE public.app_config SET value = 'false' WHERE key = 'versement.verto_actif';
SELECT pg_temp.par('ac', 'accountant', pg_temp.retour(:'o1', 'Compte fermé, argent rendu')) AS t1 \gset
SELECT pg_temp.vrai(:'t1'::jsonb ->> 'etat' = 'retourne' AND :'t1'::jsonb ->> 'motifRetour' = 'Compte fermé, argent rendu'
  AND :'t1'::jsonb ->> 'retourPar' = 'Karima Essai' AND (:'t1'::jsonb ->> 'retourLe') IS NOT NULL
  AND pg_temp.verse('b1') = '0/0'
  AND (SELECT p.annule_motif = 'Compte fermé, argent rendu' AND p.annule_par = pg_temp.id('ac') FROM public.versements_paie p
         JOIN public.versement_ordres o ON o.versement_id = p.id WHERE o.id = (:'o1'::jsonb ->> 'id')::uuid)
  AND (SELECT sum(CASE m.sens WHEN 'sortie' THEN m.montant_minor ELSE -m.montant_minor END) = 0 AND count(*) = 2
         FROM public.tresorerie_mouvements m WHERE m.source_type = 'payout'
          AND m.source_id = (SELECT versement_id::text FROM public.versement_ordres WHERE id = (:'o1'::jsonb ->> 'id')::uuid)),
  '6.3 voie éteinte ou non, le retour se note : versement annulé avec son motif, trésorerie remise');
SELECT pg_temp.vrai(pg_temp.par('a1', 'admin', pg_temp.retour(:'o1', 'Encore')) - 'commenceParMoi' = :'t1'::jsonb - 'commenceParMoi',
  '6.4 noté deux fois : même réponse, rien de plus');
SELECT pg_temp.vrai(pg_temp.par('ac', 'accountant', pg_temp.envoi(:'o1', '02')) ->> 'etat' = 'retourne' AND pg_temp.verse('b1') = '0/0',
  '6.5 l''ancien envoi rejoué ne note pas un second versement');
SELECT pg_temp.vrai((SELECT x ->> 'annule' = 'true' FROM jsonb_array_elements(pg_temp.par('b1', 'teacher', 'SELECT public.mes_versements_paie()')) x),
  '6.6 l''enseignant voit ce versement annulé, comme pour toute annulation');
SELECT pg_temp.par('ac', 'accountant', pg_temp.preparer('b1', 'payoneer', '10')) AS p1 \gset
SELECT pg_temp.vrai(:'p1'::jsonb -> 'montant' ->> 'mineur' = '12000' AND :'p1'::jsonb ->> 'voie' = 'payoneer'
  AND :'p1'::jsonb -> 'precedent' ->> 'etat' = 'retourne' AND :'p1'::jsonb -> 'precedent' ->> 'motif' = 'Compte fermé, argent rendu'
  AND :'p1'::jsonb -> 'precedent' ->> 'par' = 'Karima Essai' AND :'p1'::jsonb -> 'precedent' ->> 'voie' = 'verto',
  '6.7 le reste dû est remonté : un nouvel ordre, par une autre voie, et il dit qu''un premier virement est revenu');
ROLLBACK TO SAVEPOINT avant;

-- ------------------------------------------------------------------
-- 7. Les anciens gestes ne contournent pas un ordre
-- ------------------------------------------------------------------
SELECT pg_temp.refus(pg_temp.par('a1', 'admin', pg_temp.annuler_note((SELECT versement_id::text FROM public.versement_ordres WHERE id = (:'o1'::jsonb ->> 'id')::uuid))),
  'versement_lie_a_un_ordre', '7.1 un versement lié à un ordre ne s''annule pas par l''ancien geste');
SELECT pg_temp.par('a1', 'admin', pg_temp.annuler_note(:'n2'::jsonb ->> 'id')) AS x2 \gset
SELECT pg_temp.vrai(:'x2'::jsonb ->> 'annuleMotif' = 'Erreur de saisie' AND pg_temp.verse('b2') = '0/0',
  '7.2 un versement noté à la main s''annule comme avant');
SELECT pg_temp.vrai(pg_temp.par('a1', 'admin', pg_temp.noter('b2', 9001, '13')) ? 'id' AND pg_temp.verse('b2') = '1/9001',
  '7.2 annulé, il ne compte plus : le versement suivant se note comme un premier');
SELECT pg_temp.refus(pg_temp.par('a1', 'admin', pg_temp.annuler_note(pg_temp.id('01')::text)), 'P0002', '7.3 un versement inconnu : même refus qu''avant');
SELECT pg_temp.refus(pg_temp.par('b1', 'teacher', f.appel), '42501', '7.3 un enseignant qui ' || f.nom || ' : refusé, sans apprendre qu''un ordre existe')
  FROM (VALUES ('note un mois dont l''ordre est en cours', pg_temp.noter('b7', 7000, '12')),
               ('annule le versement de son ordre', pg_temp.annuler_note((SELECT versement_id::text FROM public.versement_ordres WHERE id = (:'o1'::jsonb ->> 'id')::uuid)))) AS f(nom, appel);
ROLLBACK TO SAVEPOINT avant;
-- À chaque étape de l'ordre : a_valider, valide, a_confirmer.
SELECT pg_temp.par('ac', 'accountant', pg_temp.preparer('b6', 'stripe', '11')) AS o6 \gset
SELECT pg_temp.refus(pg_temp.par('a1', 'admin', pg_temp.noter('b6', 15000, '12')),
  'versement_ordre_en_cours', '7.4 un ordre attend sa validation : le mois ne se note pas à la main');
SELECT pg_temp.refus(pg_temp.par('a1', 'admin', pg_temp.noter('b7', x.montant, '12')),
  'versement_ordre_en_cours', '7.5 un ordre est validé : ni le mois entier, ni ' || x.nom)
  FROM (VALUES (7000, 'le même montant'), (1, 'un centime')) AS x(montant, nom);
SELECT pg_temp.par('ac', 'accountant', pg_temp.commencer(:'o7')) AS c7 \gset
SELECT pg_temp.refus(pg_temp.par('a1', 'admin', pg_temp.noter('b7', 7000, '12')),
  'versement_ordre_en_cours', '7.6 un virement est commencé : même refus');
SELECT pg_temp.vrai(pg_temp.par('a1', 'admin', pg_temp.noter('b7', 7000, '12', 'USD', '2026-11-01')) ->> 'mois' = '2026-11-01',
  '7.7 un autre mois de la même personne se note comme avant');
SELECT pg_temp.vrai(pg_temp.par('ac', 'accountant', pg_temp.noter('b2', 9000, '05')) = :'n2'::jsonb AND pg_temp.verse('b2') = '1/9000',
  '7.8 la même demande rejouée rend le même versement');
SELECT pg_temp.refus(pg_temp.par('a1', 'admin', pg_temp.noter('b2', 9000, '13')),
  'versement_depasse_reste', '7.9 deux personnes notent le même virement Wise : la seconde est refusée');
ROLLBACK TO SAVEPOINT avant;
-- En deux fois : une avance, puis la suite, qui tient dans ce qui reste.
SELECT pg_temp.vrai(pg_temp.par('a1', 'admin', pg_temp.noter('b3', 20000, '14')) ->> 'moyen' = 'virement_bancaire', '7.10 une avance se note comme avant');
SELECT pg_temp.refus(pg_temp.par('a1', 'admin', pg_temp.noter('b3', 10001, '15')), 'versement_depasse_reste', '7.11 un centime de trop : refus');
SELECT pg_temp.par('a1', 'admin', pg_temp.noter('b3', 10000, '15')) AS n3 \gset
SELECT pg_temp.vrai(:'n3'::jsonb ? 'id' AND pg_temp.verse('b3') = '2/30000',
  '7.12 le complément exact passe');
SELECT pg_temp.refus(pg_temp.par('a1', 'admin', pg_temp.noter('b3', 100, '16', 'EUR')), 'versement_autre_devise', '7.13 une autre monnaie ne se compare pas : refus');
SELECT pg_temp.vrai(pg_temp.par('a1', 'admin', pg_temp.noter('b5', 9999, '17')) ->> 'id' IS NOT NULL, '7.14 le premier versement d''un mois se note comme avant');
SELECT pg_temp.refus(pg_temp.par('a1', 'admin', f.appel), f.attendu, '7.15 ' || f.nom || ' : même refus qu''avant')
  FROM (VALUES ('sans clé', replace(pg_temp.noter('b6', 100, '18'), quote_literal(pg_temp.id('18')), 'NULL'), '22023'),
               ('montant nul', pg_temp.noter('b6', 0, '18'), '22023'), ('un tuteur', pg_temp.noter('d1', 100, '18'), 'P0002')) AS f(nom, appel, attendu);
ROLLBACK TO SAVEPOINT avant;

-- Par Wise : le fichier garde un ordre validé, et laisse à part celui dont quelqu'un fait le virement à la main.
SELECT pg_temp.par('ac', 'accountant', pg_temp.annuler(:'o7', 'Passer par Wise')) AS n7 \gset
SELECT pg_temp.jusqua('b7', 'wise', '19', 'valide') AS w7 \gset
SELECT pg_temp.par('ac', 'accountant', pg_temp.export()) AS fichier \gset
SELECT pg_temp.par('ac', 'accountant', pg_temp.commencer(:'w7')) AS c7 \gset
SELECT pg_temp.vrai(pg_temp.place(:'fichier', 'b7') = 'fichier' AND (:'c7'::jsonb -> 'ordre' ->> 'fichierWiseLe') IS NOT NULL,
  '7.16 un ordre Wise validé reste dans le fichier, et la personne qui commence le virement apprend qu''il y est déjà');
SELECT pg_temp.vrai(pg_temp.place(pg_temp.par('ac', 'accountant', pg_temp.export()), 'b7') = 'ordre_en_cours',
  '7.17 le virement est commencé à la main : le fichier suivant le laisse à part, il ne part pas deux fois');
SELECT pg_temp.par('ac', 'accountant', pg_temp.envoi(:'w7', '18')) AS e7 \gset
SELECT pg_temp.vrai(:'e7'::jsonb ->> 'etat' = 'parti' AND pg_temp.place(pg_temp.par('ac', 'accountant', pg_temp.export()), 'b7') IS NULL,
  '7.18 noté : il n''est plus dans le fichier');
SELECT pg_temp.par('ac', 'accountant', pg_temp.retour(:'w7')) AS t7 \gset
SELECT pg_temp.vrai(:'t7'::jsonb ->> 'etat' = 'retourne' AND pg_temp.place(pg_temp.par('ac', 'accountant', pg_temp.export()), 'b7') = 'fichier',
  '7.19 revenu : le fichier le reprend');
ROLLBACK TO SAVEPOINT avant;

-- ------------------------------------------------------------------
-- 8. Où part l'argent, voie par voie
-- ------------------------------------------------------------------
UPDATE public.app_config SET value = '90000' WHERE key LIKE 'versement.plafond%';
SELECT pg_temp.par('ac', 'accountant', pg_temp.annuler(:'o7', 'Autre voie')) AS n7 \gset
SAVEPOINT voie;
SELECT pg_temp.par('ac', 'accountant', pg_temp.preparer('b7', 'payoneer', '20')) AS p7 \gset
SELECT pg_temp.vrai(
  (SELECT o.voie = 'payoneer' AND o.coordonnees_id = pg_temp.id('97') AND o.beneficiaire_id IS NULL FROM public.versement_ordres o WHERE o.cle = pg_temp.id('20')),
  '8.1 sans compte chez Payoneer, c''est le compte bancaire donné par l''enseignant et validé par la direction');
SELECT pg_temp.jusqua('b7', 'payoneer', '20', 'valide') AS p7 \gset
INSERT INTO public.versement_beneficiaires(enseignant_id, voie, environnement, reference_prestataire, etat_prestataire, valide_par, valide_le)
VALUES (pg_temp.id('b7'), 'payoneer', 'reel', 'payoneer_compte_b7', 'pret', pg_temp.id('a1'), now());
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.commencer(:'p7')),
  'versement_beneficiaire_change', '8.2 un compte Payoneer vérifié apparaît après la validation : l''ordre est à refaire');
ROLLBACK TO SAVEPOINT voie;
SELECT pg_temp.par('ac', 'accountant', pg_temp.preparer('b7', 'stripe', '21')) AS s7 \gset
SELECT pg_temp.vrai((SELECT o.beneficiaire_id IS NOT NULL AND o.coordonnees_id IS NULL FROM public.versement_ordres o WHERE o.id = (:'s7'::jsonb ->> 'id')::uuid)
  AND :'s7'::jsonb -> 'compte' = '{"titulaire": null, "lienTitulaire": null, "numeroMasque": "••••0001", "pays": "SN"}'::jsonb,
  '8.3 un compte vérifié chez le prestataire passe devant');
ROLLBACK TO SAVEPOINT voie;
UPDATE public.versement_beneficiaires SET etat_prestataire = 'bloque' WHERE enseignant_id = pg_temp.id('b7') AND voie = 'stripe';
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b7', 'stripe', '21')),
  'versement_beneficiaire_incomplet', '8.4 bloqué chez le prestataire : refus, sans repli sur le compte bancaire');
ROLLBACK TO SAVEPOINT voie;
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b7', 'pawapay', '21')),
  'versement_beneficiaire_absent', '8.5 PawaPay paie un téléphone, pas un compte bancaire : refus tant qu''aucun numéro n''est donné');
UPDATE public.versement_coordonnees SET swift = NULL WHERE profile_id = pg_temp.id('b7');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b7', 'verto', '21')),
  'versement_beneficiaire_incomplet', '8.6 coordonnées bancaires incomplètes : refus par toute voie');
ROLLBACK TO SAVEPOINT voie;
UPDATE public.versement_coordonnees SET valide_le = NULL, valide_par = NULL WHERE profile_id = pg_temp.id('b7');
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.preparer('b7', 'verto', '21')),
  'versement_beneficiaire_a_valider', '8.7 coordonnées pas encore validées par la direction : refus par toute voie');
ROLLBACK TO SAVEPOINT avant;

-- ------------------------------------------------------------------
-- 9. Le tableau de la direction dit ce que « préparer » dirait
-- ------------------------------------------------------------------
-- b4 n'a rien en octobre ; b1 et b2 sont soldés ; b3 dépasse le plafond ; b5 et b6 n'ont pas de coordonnées ; b7 a un ordre.
SELECT pg_temp.par('ac', 'accountant', pg_temp.tableau('2026-10-20')) AS t \gset
SELECT pg_temp.vrai(:'t'::jsonb ->> 'mois' = '2026-10-01' AND :'t'::jsonb ->> 'devise' = 'USD' AND :'t'::jsonb -> 'refus' = 'null'::jsonb
  AND :'t'::jsonb -> 'voies' = '["wise", "stripe", "verto", "payoneer", "pawapay"]'::jsonb
  AND :'t'::jsonb -> 'plafondUnitaire' = '{"mineur": 20000, "devise": "USD"}'::jsonb AND :'t'::jsonb -> 'plafondJour' = '{"mineur": 25000, "devise": "USD"}'::jsonb
  AND (SELECT array_agg(right(x ->> 'enseignantId', 2) ORDER BY x ->> 'enseignantId') FROM jsonb_array_elements(:'t'::jsonb -> 'enseignants') x) = ARRAY['b3', 'b5', 'b6', 'b7']
  AND jsonb_array_length(:'t'::jsonb -> 'ordres') = 2,
  '9.1 le mois : ses voies allumées, ses plafonds, les personnes à payer, ses ordres');
SELECT pg_temp.vrai(pg_temp.dit(:'t', x.ens, x.voie) = x.attendu, '9.2 ' || x.ens || ' par ' || x.voie || ' : ' || x.attendu)
  FROM (VALUES ('b3', 'stripe', 'versement_plafond_unitaire'), ('b3', 'verto', 'versement_beneficiaire_absent'),
               ('b5', 'wise', 'versement_beneficiaire_absent'), ('b6', 'stripe', 'possible'), ('b6', 'payoneer', 'versement_beneficiaire_absent'),
               ('b7', 'verto', 'versement_ordre_en_cours'), ('b1', 'verto', 'absent')) AS x(ens, voie, attendu);
-- Mot pour mot : pour chaque personne et chaque voie, ce que le tableau dit est ce que le serveur répond.
SELECT pg_temp.par('ac', 'accountant', pg_temp.annuler(:'o7', 'Comparer')) AS n7 \gset
SELECT pg_temp.par('ac', 'accountant', pg_temp.export()) AS fichier \gset
SELECT pg_temp.par('ac', 'accountant', pg_temp.tableau('2026-10-01')) AS t \gset
CREATE FUNCTION pg_temp.essayer(p_ens text, p_voie text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE
  v jsonb;
BEGIN
  BEGIN
    v := pg_temp.par('ac', 'accountant', pg_temp.preparer(p_ens, p_voie, '22'));
    IF v ->> 'refus' = 'versement_deja_exporte_wise' THEN
      v := pg_temp.par('ac', 'accountant', pg_temp.preparer(p_ens, p_voie, '22', 'Fichier jamais importé'));
      v := CASE WHEN v ? 'refus' THEN v ELSE '{"refus": "versement_deja_exporte_wise"}'::jsonb END;
    END IF;
    RAISE EXCEPTION 'defaire' USING ERRCODE = 'ZZ001';
  EXCEPTION WHEN SQLSTATE 'ZZ001' THEN NULL;
  END;
  RETURN coalesce(v ->> 'refus', 'possible');
END $$;
SELECT pg_temp.vrai(count(*) = 20 AND bool_and(pg_temp.dit(:'t', e, v) = pg_temp.essayer(e, v))
    AND count(DISTINCT pg_temp.dit(:'t', e, v)) = 4, '9.3 vingt cas : le tableau et « préparer » disent la même chose')
  FROM unnest(ARRAY['b3', 'b5', 'b6', 'b7']) e, unnest(private.versement_voies()) v;
SELECT pg_temp.vrai(pg_temp.dit(:'t', 'b7', 'verto') = 'versement_deja_exporte_wise' AND pg_temp.dit(:'t', 'b7', 'wise') = 'possible'
  AND (SELECT (x ->> 'fichierWiseLe') IS NOT NULL FROM jsonb_array_elements(:'t'::jsonb -> 'enseignants') x WHERE x ->> 'enseignantId' = pg_temp.id('b7')::text)
  AND (SELECT (x ->> 'fichierWiseLe') IS NULL FROM jsonb_array_elements(:'t'::jsonb -> 'enseignants') x WHERE x ->> 'enseignantId' = pg_temp.id('b6')::text),
  '9.4 déjà dans un fichier Wise : possible ailleurs avec une explication, et la date du fichier est dite');
ROLLBACK TO SAVEPOINT avant;
SELECT pg_temp.vrai(
  (SELECT array_agg(x ->> 'id') = ARRAY[:'o7'::jsonb ->> 'id'] FROM jsonb_array_elements(pg_temp.par('a1', 'admin', pg_temp.tableau()) -> 'ordres') x)
  AND NOT pg_temp.par('a1', 'admin', pg_temp.tableau()) ? 'enseignants',
  '9.5 sans mois : seulement ce qui est en cours');
SELECT pg_temp.vrai(pg_temp.par('a1', 'admin', pg_temp.tableau((now() AT TIME ZONE 'Europe/Paris')::date)) ->> 'refus' = 'versement_mois_non_clos'
  AND pg_temp.par('a1', 'admin', pg_temp.tableau((now() AT TIME ZONE 'Europe/Paris')::date)) -> 'enseignants' = '[]'::jsonb,
  '9.6 le mois en cours : il n''est pas terminé, personne n''est proposé');
UPDATE public.app_config SET key = 'essai.plafond' WHERE key = 'versement.plafond_unitaire_mineur';
SELECT pg_temp.vrai(pg_temp.par('a1', 'admin', pg_temp.tableau('2026-10-01')) ->> 'refus' = 'versement_plafond_absent', '9.7 un plafond manque : le tableau le dit');
ROLLBACK TO SAVEPOINT avant;

-- ------------------------------------------------------------------
-- 10. « À valider » : ce que la seconde personne lit
-- ------------------------------------------------------------------
SELECT pg_temp.par('ac', 'accountant', pg_temp.annuler(:'o7', 'Autre voie')) AS n7 \gset
SELECT pg_temp.par('ac', 'accountant', pg_temp.export()) AS fichier \gset
SELECT pg_temp.par('ac', 'accountant', pg_temp.preparer('b7', 'payoneer', '23', 'Fichier jamais importé')) AS v7 \gset
SELECT x AS demande FROM jsonb_array_elements(pg_temp.par('a1', 'admin', 'SELECT public.finance_validations_lister(''en_attente'', ''versement'')')) x
 WHERE x ->> 'id' = :'v7'::jsonb ->> 'validationId' \gset
SELECT pg_temp.vrai(:'demande'::jsonb ->> 'demandeur' = 'Karima Essai' AND :'demande'::jsonb ->> 'objet' = 'Leila Essai (VO-B7)'
  AND :'demande'::jsonb -> 'montant' = '{"mineur": 7000, "devise": "USD"}'::jsonb AND :'demande'::jsonb -> 'actions' = '["approuver"]'::jsonb
  AND :'demande'::jsonb -> 'versement' ->> 'mois' = '2026-10-01' AND :'demande'::jsonb -> 'versement' ->> 'voie' = 'payoneer'
  AND :'demande'::jsonb -> 'versement' ->> 'motifAutreVoie' = 'Fichier jamais importé'
  AND (:'demande'::jsonb -> 'versement' ->> 'fichierWiseLe') IS NOT NULL
  AND :'demande'::jsonb -> 'versement' -> 'compte' ->> 'titulaire' = 'Leila Essai',
  '10.1 enseignant, mois, montant, voie, qui a préparé, l''explication et le compte : tout est dit');
SELECT pg_temp.vrai(
  (SELECT x -> 'actions' = '[]'::jsonb AND x -> 'blocages' = '{"approuver": "auto_paiement"}'::jsonb
     FROM jsonb_array_elements(pg_temp.par('ac', 'accountant', 'SELECT public.finance_validations_lister(''en_attente'')')) x
    WHERE x ->> 'id' = :'v7'::jsonb ->> 'validationId'),
  '10.2 la personne qui a préparé ne peut pas valider, et la raison est dite');
INSERT INTO public.finance_validations(id, nature, objet_id, demandeur, montant_mineur, devise, raison)
VALUES (pg_temp.id('31'), 'paiement_recu', pg_temp.id('d1'), pg_temp.id('ac'), 5500, 'USD', 'paiement_hors_application');
SELECT pg_temp.vrai(
  (SELECT array_agg(k ORDER BY k) FROM jsonb_array_elements(pg_temp.par('a1', 'admin', 'SELECT public.finance_validations_lister(NULL, ''paiement_recu'')')) x,
          jsonb_object_keys(x) k WHERE x ->> 'id' = pg_temp.id('31')::text)
    = ARRAY['actions', 'blocages', 'date', 'dateDecision', 'decideur', 'demandeur', 'etat', 'id', 'montant', 'motif', 'nature', 'objet', 'objetId', 'raison', 'reference'],
  '10.3 une demande de famille garde exactement ses champs');
ROLLBACK TO SAVEPOINT avant;

-- ------------------------------------------------------------------
-- 11. Les réglages disent qui, dès la première pose
-- ------------------------------------------------------------------
UPDATE public.app_config SET key = 'essai.plafond' WHERE key = 'versement.plafond_unitaire_mineur';
-- L'écriture de l'écran des réglages, telle que la passerelle la compose.
CREATE FUNCTION pg_temp.regler(p_valeur text, p_auteur text) RETURNS text LANGUAGE sql AS $$
  SELECT pg_catalog.format('WITH x AS (INSERT INTO public.app_config(key, value, updated_by) VALUES (''versement.plafond_unitaire_mineur'', %L, %L)
    ON CONFLICT (key) DO UPDATE SET key = EXCLUDED.key, value = EXCLUDED.value, updated_by = EXCLUDED.updated_by RETURNING value) SELECT value FROM x', p_valeur, pg_temp.id(p_auteur)) $$;
SELECT pg_temp.refus(pg_temp.par('ac', 'accountant', pg_temp.regler('15000', 'ac')), '42501', '11.1 la comptabilité ne pose pas un plafond');
SELECT pg_temp.vrai(pg_temp.par('a1', 'admin', pg_temp.regler('15000', 'a2')) = '15000'::jsonb, '11.2 la direction pose le premier plafond');
SELECT pg_temp.vrai(pg_temp.par('a2', 'admin', pg_temp.regler('16000', 'a1')) = '16000'::jsonb, '11.3 puis le change');
SELECT pg_temp.vrai(
  (SELECT array_agg(coalesce(h.old_value::text, 'rien') || ' > ' || h.new_value::text || ' ' || right(h.changed_by::text, 2) ORDER BY h.id)
     FROM public.app_config_history h WHERE h.key = 'versement.plafond_unitaire_mineur' AND h.new_value <> '20000'::jsonb)
    = ARRAY['rien > 15000 a1', '15000 > 16000 a2']
  AND (SELECT updated_by = pg_temp.id('a2') FROM public.app_config WHERE key = 'versement.plafond_unitaire_mineur'),
  '11.4 l''historique garde la première pose et le changement, chacun avec la personne connectée');
INSERT INTO public.app_config(key, value) VALUES ('essai.autre', '1');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.app_config_history h WHERE h.key = 'essai.autre')
  AND (SELECT updated_by IS NULL FROM public.app_config WHERE key = 'essai.autre'), '11.5 les autres réglages se posent comme avant');
ROLLBACK;

-- ==================================================================
-- PARTIE B : deux sessions en même temps
-- ==================================================================
\ir _lignes_photo.sql
SELECT pg_temp.poser();
SELECT pg_temp.ouvrir();
UPDATE public.app_config SET value = 'true' WHERE key = 'versement.verto_actif';
UPDATE public.app_config SET value = '90000' WHERE key LIKE 'versement.plafond%';

BEGIN;
CREATE EXTENSION IF NOT EXISTS dblink;
SELECT pg_catalog.set_config('search_path', 'public, ' || n.nspname, true)
  FROM pg_catalog.pg_extension e JOIN pg_catalog.pg_namespace n ON n.oid = e.extnamespace WHERE e.extname = 'dblink';
-- Un ordre préparé et validé, par des sessions qui valident chacune leur transaction.
CREATE FUNCTION pg_temp.pret(p_ens text, p_voie text, p_cle text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  o jsonb := pg_temp.seul('ac', 'accountant', pg_temp.preparer(p_ens, p_voie, p_cle));
  v jsonb := pg_temp.seul('a1', 'admin', pg_temp.decider(o, 'valider', 'd' || pg_catalog.right(p_cle, 1)));
BEGIN
  IF o ? 'refus' OR v ? 'refus' THEN
    RAISE EXCEPTION 'VERSEMENTS ROUGE : ordre % % arrêté : % %', p_ens, p_voie, o, v;
  END IF;
  RETURN o;
END $$;

SELECT pg_temp.pret('b1', 'verto', '01') AS o1 \gset
SELECT pg_temp.croiser(pg_temp.texte('ac', 'accountant', pg_temp.commencer(:'o1')), pg_temp.texte('a2', 'admin', pg_temp.commencer(:'o1'))) AS r \gset
SELECT pg_temp.vrai((:'r'::jsonb ->> 'attend')::boolean AND :'r'::jsonb -> 'un' -> 'ordre' ->> 'commencePar' = 'Karima Essai'
  AND :'r'::jsonb -> 'deux' ->> 'refus' = 'versement_deja_pris',
  'B1 deux personnes ouvrent le même virement en même temps : une seule lit le compte, l''autre apprend qu''il est pris');
SELECT pg_temp.croiser(pg_temp.texte('ac', 'accountant', pg_temp.envoi(:'o1', '02')), pg_temp.texte('ac', 'accountant', pg_temp.envoi(:'o1', '02'))) AS r \gset
SELECT pg_temp.vrai((:'r'::jsonb ->> 'attend')::boolean AND :'r'::jsonb -> 'un' ->> 'etat' = 'parti' AND :'r'::jsonb -> 'deux' = :'r'::jsonb -> 'un'
  AND pg_temp.verse('b1') = '1/12000',
  'B2 double clic sur « J''ai envoyé l''argent » : deux fois la même réponse, un seul versement');

SELECT pg_temp.pret('b2', 'verto', '03') AS o2 \gset
SELECT pg_temp.seul('ac', 'accountant', pg_temp.commencer(:'o2')) AS c2 \gset
SELECT pg_temp.croiser(pg_temp.texte('ac', 'accountant', pg_temp.envoi(:'o2', '04')), pg_temp.texte('a2', 'admin', pg_temp.envoi(:'o2', '05', 'VRT-AUTRE')), true) AS r \gset
SELECT pg_temp.vrai((:'r'::jsonb ->> 'attend')::boolean AND :'r'::jsonb -> 'un' ->> 'etat' = 'parti'
  AND :'r'::jsonb -> 'deux' ->> 'refus' = 'versement_deja_parti' AND pg_temp.verse('b2') = '1/9000',
  'B3 deux personnes notent le même envoi : la seconde est refusée, un seul versement');
SELECT pg_temp.croiser(pg_temp.texte('ac', 'accountant', pg_temp.retour(:'o2')), pg_temp.texte('a2', 'admin', pg_temp.retour(:'o2', 'Autre motif'))) AS r \gset
SELECT pg_temp.vrai((:'r'::jsonb ->> 'attend')::boolean AND :'r'::jsonb -> 'un' ->> 'etat' = 'retourne'
  AND (:'r'::jsonb -> 'deux') - 'commenceParMoi' = (:'r'::jsonb -> 'un') - 'commenceParMoi'
  AND (SELECT count(*) = 2 FROM public.tresorerie_mouvements m WHERE m.source_type = 'payout'
        AND m.source_id = (SELECT versement_id::text FROM public.versement_ordres WHERE id = (:'o2'::jsonb ->> 'id')::uuid)),
  'B4 deux personnes notent le même retour : une seule annulation, la même réponse');

SELECT pg_temp.pret('b7', 'verto', '06') AS o7 \gset
SELECT pg_temp.seul('ac', 'accountant', pg_temp.commencer(:'o7')) AS c7 \gset
SELECT pg_temp.croiser(pg_temp.texte('ac', 'accountant', pg_temp.envoi(:'o7', '07')), pg_temp.texte('a2', 'admin', pg_temp.noter('b7', 7000, '08'))) AS r \gset
SELECT pg_temp.vrai((:'r'::jsonb ->> 'attend')::boolean AND :'r'::jsonb -> 'un' ->> 'etat' = 'parti'
  AND :'r'::jsonb -> 'deux' ->> 'refus' = 'versement_depasse_reste' AND pg_temp.verse('b7') = '1/7000',
  'B5 le même mois noté à la main pendant l''envoi : la note attend, puis est refusée');

SELECT pg_temp.croiser(pg_temp.texte('ac', 'accountant', pg_temp.noter('b3', 30000, '09')), pg_temp.texte('a2', 'admin', pg_temp.noter('b3', 30000, '10'))) AS r \gset
SELECT pg_temp.vrai((:'r'::jsonb ->> 'attend')::boolean AND :'r'::jsonb -> 'un' ->> 'moyen' = 'virement_bancaire'
  AND :'r'::jsonb -> 'deux' ->> 'refus' = 'versement_depasse_reste' AND pg_temp.verse('b3') = '1/30000',
  'B6 deux personnes notent à la main le même virement Wise : la seconde est refusée');
SELECT pg_temp.croiser(pg_temp.texte('ac', 'accountant', pg_temp.noter('b5', 4000, '11')), pg_temp.texte('ac', 'accountant', pg_temp.noter('b5', 4000, '11'))) AS r \gset
SELECT pg_temp.vrai((:'r'::jsonb ->> 'attend')::boolean AND :'r'::jsonb -> 'un' ? 'id' AND :'r'::jsonb -> 'deux' = :'r'::jsonb -> 'un' AND pg_temp.verse('b5') = '1/4000',
  'B7 double clic sur la note à la main : la même réponse, un seul versement');

SELECT pg_temp.pret('b6', 'stripe', '12') AS o6 \gset
SELECT pg_temp.seul('ac', 'accountant', pg_temp.commencer(:'o6')) AS c6 \gset
SELECT pg_temp.croiser(pg_temp.texte('ac', 'accountant', pg_temp.envoi(:'o6', '13')), pg_temp.texte('a2', 'admin', pg_temp.annuler(:'o6', 'Arrêt'))) AS r \gset
SELECT pg_temp.vrai((:'r'::jsonb ->> 'attend')::boolean AND :'r'::jsonb -> 'un' ->> 'etat' = 'parti'
  AND :'r'::jsonb -> 'deux' ->> 'refus' = 'versement_ordre_non_annulable' AND pg_temp.verse('b6') = '1/15000',
  'B8 annuler pendant que l''envoi se note : l''envoi gagne, l''annulation est refusée');
SELECT pg_temp.seul('ac', 'accountant', pg_temp.retour(:'o6')) AS t6 \gset
SELECT pg_temp.pret('b6', 'stripe', '14') AS o6 \gset
SELECT pg_temp.seul('ac', 'accountant', pg_temp.commencer(:'o6')) AS c6 \gset
SELECT pg_temp.croiser(pg_temp.texte('a2', 'admin', pg_temp.annuler(:'o6', 'Arrêt')), pg_temp.texte('ac', 'accountant', pg_temp.envoi(:'o6', '15')), true) AS r \gset
SELECT pg_temp.vrai((:'r'::jsonb ->> 'attend')::boolean AND :'r'::jsonb -> 'un' ->> 'etat' = 'annule'
  AND :'r'::jsonb -> 'deux' ->> 'refus' = 'versement_etat_interdit' AND pg_temp.verse('b6') = '0/0',
  'B9 dans l''autre sens : l''annulation gagne, l''envoi est refusé, rien n''est noté');
ROLLBACK;
\ir _lignes_retablir.sql
\o
SELECT 'VERSEMENTS LOT 2 : ' || last_value || ' controles verts' AS resultat FROM controles;
