-- DONNEES-1223, 1 (23/12/2026 ; migration 20261226200000) : les pièces d'identité s'effacent à la fin de leur durée.
--   A. essai à blanc (valeur de départ) : la tâche compte juste, n'efface rien, et la porte du service reste vide ;
--   B. les droits : anon, un compte connecté, un enseignant ; le déposant ne soustrait pas sa pièce à l'effacement ;
--   C. la règle : le délai court depuis la vérification ; une pièce encore nécessaire ou gelée n'est jamais due ;
--   D. une fiche n'est notée que si le fichier a quitté le coffre ; la décision reste ; rejouable ;
--   E. ce que lisent la direction et la fiche du candidat ; les bornes du réglage ; le gel.
-- Compte toute la base : à rejouer seul (« isole »). Tout est annulé à la fin.
\o /dev/null
BEGIN;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'EFFACEMENT ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.refus(p_sql text, p_code text, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v_code text := 'aucun refus';
BEGIN
  BEGIN
    EXECUTE p_sql;
  EXCEPTION WHEN OTHERS THEN
    v_code := SQLSTATE;
  END;
  PERFORM pg_temp.vrai(v_code = p_code, p_label || ' (' || v_code || ')');
END $$;

CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text, p_aal text DEFAULT 'aal1') RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v_jwt text := pg_catalog.json_build_object('sub', p_id, 'role', 'authenticated', 'aal', p_aal,
  'app_metadata', pg_catalog.json_build_object('role', p_role))::text;
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', p_id::text, true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
  PERFORM pg_catalog.set_config('test.uid', p_id::text, true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt, true);
END $$;

-- p : la personne ; d : sa pièce (d'autres numéros pour une seconde pièce).
CREATE FUNCTION pg_temp.p(n integer) RETURNS uuid
LANGUAGE sql IMMUTABLE AS $$ SELECT ('eff00000-0000-4000-8000-' || pg_catalog.lpad(n::text, 12, '0'))::uuid $$;
CREATE FUNCTION pg_temp.d(n integer) RETURNS uuid
LANGUAGE sql IMMUTABLE AS $$ SELECT ('effd0000-0000-4000-8000-' || pg_catalog.lpad(n::text, 12, '0'))::uuid $$;
CREATE FUNCTION pg_temp.dues() RETURNS uuid[]
LANGUAGE sql AS $$ SELECT coalesce(array_agg(o.piece ORDER BY o.piece), '{}') FROM private.effacement_objets_dus() o WHERE o.nature = 'piece' $$;
GRANT EXECUTE ON FUNCTION pg_temp.vrai(boolean, text), pg_temp.refus(text, text, text), pg_temp.qui(uuid, text, text),
  pg_temp.p(integer), pg_temp.d(integer) TO authenticated, anon;

-- Le Storage du Postgres nu n'a pas de date de dépôt.
ALTER TABLE storage.objects ADD COLUMN IF NOT EXISTS created_at timestamptz DEFAULT now();
INSERT INTO storage.buckets (id, name) VALUES ('kyc', 'kyc'), ('avatars', 'avatars'), ('photos_enseignants', 'photos_enseignants')
ON CONFLICT (id) DO NOTHING;

SET LOCAL session_replication_role = replica;
INSERT INTO auth.users (id, email) SELECT pg_temp.p(n), 'eff-' || n || '@test.invalid' FROM generate_series(1, 12) n;
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender)
SELECT pg_temp.p(n), 'EFF-' || lpad(n::text, 4, '0'), (CASE n WHEN 12 THEN 'admin' ELSE 'teacher' END)::public.app_role,
       'Essai' || n, 'Fictif', (CASE n WHEN 12 THEN 'active' ELSE 'pending_kyc' END)::public.account_status, 'male'
  FROM generate_series(1, 12) n;
INSERT INTO public.candidatures (type_code, profile_id, genre, nom_complet, etape, etat, issue, source)
SELECT 'enseignant', pg_temp.p(n), 'male', 'Essai' || n || ' Fictif', 'verifications', 'entretien_a_planifier',
       CASE n WHEN 5 THEN 'refusee' WHEN 6 THEN 'retiree' WHEN 9 THEN 'retiree' ELSE 'en_cours' END, 'lien_public'
  FROM unnest(ARRAY[1, 2, 3, 4, 5, 6, 7, 8, 9]) n;
-- 9 : compte effacé ; 10 : aucun parcours de candidature, pièce en attente.
INSERT INTO private.retraits_comptes (profile_id, role_au_retrait, source, acteur, retire_le, anonymiser_le, anonymise_le)
VALUES (pg_temp.p(9), 'teacher', 'direction', pg_temp.p(12), now() - interval '31 days', now() - interval '1 day', now());

INSERT INTO public.kyc_documents (id, profile_id, doc_type, gender, object_key, status, created_at, verified_at, purge_at, rejection_reason)
SELECT pg_temp.d(x.n), pg_temp.p(x.p), 'passport', 'male', pg_temp.p(x.p) || '/' || x.n || '.jpg', x.st::public.kyc_doc_status,
       now() - make_interval(days => x.depose), now() - make_interval(days => x.verifie),
       now() - make_interval(days => x.depose) + interval '90 days', CASE x.st WHEN 'rejected' THEN 'Photo floue' END
  FROM (VALUES
    (1, 1, 'approved', 100, 91),        -- vérifiée il y a 91 jours : due
    (2, 2, 'approved', 170, 89),        -- déposée il y a 170 jours, vérifiée il y a 89 : pas due
    (3, 3, 'rejected', 95, 91),         -- refusée il y a 91 jours : due
    (4, 4, 'pending', 200, NULL),       -- candidature en cours, jamais décidée : encore nécessaire
    (5, 5, 'pending', 91, NULL),        -- candidature refusée : due
    (6, 6, 'pending', 10, NULL),        -- candidature retirée, dépôt récent : pas encore
    (7, 7, 'pending', 100, NULL),       -- remplacée par la suivante : due
    (17, 7, 'approved', 5, 4),
    (8, 8, 'approved', 100, 95),        -- gelée pour un litige
    (9, 9, 'pending', 3, NULL),         -- compte effacé : due tout de suite
    (10, 10, 'pending', 200, NULL)      -- à regarder par la direction : encore nécessaire
  ) AS x(n, p, st, depose, verifie);
UPDATE public.kyc_documents SET effacement_gele_le = now(), effacement_gele_motif = 'Litige fictif' WHERE id = pg_temp.d(8);
INSERT INTO storage.objects (bucket_id, name, created_at) SELECT 'kyc', k.object_key, k.created_at FROM public.kyc_documents k;
INSERT INTO storage.objects (bucket_id, name, created_at) VALUES
  ('kyc', pg_temp.p(1) || '/sans-fiche-ancien.jpg', now() - interval '91 days'),
  ('kyc', pg_temp.p(1) || '/sans-fiche-recent.jpg', now() - interval '10 days'),
  ('avatars', pg_temp.p(9) || '/avatar.jpg', now()), ('avatars', pg_temp.p(1) || '/avatar.jpg', now() - interval '300 days'),
  ('photos_enseignants', pg_temp.p(9) || '/photo.jpg', now());
INSERT INTO private.kyc_contenus_confirmes (object_key, depose_par, type_contenu, confirme_le)
SELECT k.object_key, k.profile_id, 'image/jpeg', k.created_at FROM public.kyc_documents k;
SET LOCAL session_replication_role = origin;

CREATE TEMP TABLE avant AS SELECT md5(string_agg(to_jsonb(k)::text, '|' ORDER BY k.id)) AS pieces FROM public.kyc_documents k;

\o
-- A. Essai à blanc ---------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai((SELECT value = 'false'::jsonb FROM public.app_config WHERE key = 'conservation.effacement_actif'),
  'a1 : l''effacement est éteint à l''installation');
SELECT private.effacement_passer();
SELECT pg_temp.vrai((SELECT mode = 'a_blanc' AND pieces_dues = 5 AND sans_fiche_dus = 1 AND comptes_effaces_dus = 2
                            AND pieces_effacees = 0 AND autres_effaces = 0 AND fini_le IS NOT NULL
                       FROM private.effacements_passages ORDER BY id DESC LIMIT 1),
  'a2 : à blanc, la tâche compte 5 pièces, 1 fichier sans fiche, 2 fichiers d''un compte effacé');
SELECT pg_temp.vrai(public.effacement_lire(200) = '[]'::jsonb, 'a3 : à blanc, la porte du service ne donne aucun fichier');
SELECT pg_temp.vrai((SELECT pieces FROM avant) = (SELECT md5(string_agg(to_jsonb(k)::text, '|' ORDER BY k.id)) FROM public.kyc_documents k),
  'a4 : à blanc, aucune fiche n''a changé');

-- B. Les droits ------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(NOT EXISTS (
    SELECT 1 FROM unnest(ARRAY['anon', 'authenticated']) r,
                  unnest(ARRAY['public.effacement_lire(integer)', 'public.effacement_marquer(bigint,uuid[],integer,integer)',
                               'private.effacement_passer()', 'private.effacement_objets_dus()']) f
     WHERE has_function_privilege(r, f, 'EXECUTE'))
  AND NOT has_function_privilege('anon', 'public.effacement_etat()', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.geler_effacement_piece(uuid,boolean,text)', 'EXECUTE'),
  'b1 : ni anon ni un compte connecté n''ouvrent les portes du service');
SELECT pg_temp.vrai(NOT has_table_privilege('authenticated', 'private.effacements_passages', 'SELECT'),
  'b2 : la trace ne se lit pas directement');
SELECT pg_temp.qui(pg_temp.p(2), 'teacher');
SELECT pg_temp.refus('SELECT public.effacement_etat()', '42501', 'b3 : un enseignant ne lit pas l''état');
SELECT pg_temp.refus(format('SELECT public.geler_effacement_piece(%L, true, ''x'')', pg_temp.d(2)), '42501', 'b4 : ni ne gèle');
INSERT INTO public.kyc_documents (id, profile_id, doc_type, gender, object_key, fichier_efface_le, effacement_gele_le, effacement_gele_motif)
VALUES (pg_temp.d(20), pg_temp.p(2), 'passport', 'male', pg_temp.p(2) || '/20.jpg', now(), now(), 'soustraite');
SELECT pg_temp.vrai((SELECT fichier_efface_le IS NULL AND effacement_gele_le IS NULL AND effacement_gele_motif IS NULL
                       FROM public.kyc_documents WHERE id = pg_temp.d(20)),
  'b5 : un dépôt ne se déclare ni effacé ni gelé');

-- C. La règle --------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.dues() = ARRAY[pg_temp.d(1), pg_temp.d(3), pg_temp.d(5), pg_temp.d(7), pg_temp.d(9)],
  'c1 : dues : vérifiée et refusée depuis 91 jours, candidature refusée, pièce remplacée, compte effacé ; pas les autres');
SELECT pg_temp.vrai((SELECT private.kyc_piece_echeance(k) = k.verified_at + interval '90 days' FROM public.kyc_documents k WHERE k.id = pg_temp.d(2)),
  'c2 : le délai court depuis la vérification, pas depuis le dépôt');
UPDATE public.app_config SET value = '30'::jsonb WHERE key = 'kyc_retention_days';
SELECT pg_temp.vrai(pg_temp.d(2) = ANY (pg_temp.dues()) AND NOT pg_temp.d(4) = ANY (pg_temp.dues()),
  'c3 : une durée plus courte vaut tout de suite, jamais pour une pièce encore nécessaire');
UPDATE public.app_config SET value = '90'::jsonb WHERE key = 'kyc_retention_days';
SELECT pg_temp.refus('UPDATE public.app_config SET value = ''120''::jsonb WHERE key = ''kyc_retention_days''', 'P0001',
  'c4 : plus de 90 jours est refusé, la page Confidentialité le promet');
SELECT pg_temp.refus('UPDATE public.app_config SET value = ''"oui"''::jsonb WHERE key = ''conservation.effacement_actif''', 'P0001',
  'c5 : le réglage est vrai ou faux');

-- D. Le passage réel -------------------------------------------------------------------------------------------------
UPDATE public.app_config SET value = 'true'::jsonb WHERE key = 'conservation.effacement_actif';
CREATE TEMP TABLE passage AS SELECT private.effacement_passer() AS id;
SELECT pg_temp.vrai((SELECT p.mode = 'reel' AND p.pieces_dues = 5 AND p.comptes_completes = 1 FROM private.effacements_passages p JOIN passage USING (id))
  AND (SELECT nom_complet = 'Compte supprimé' FROM public.candidatures WHERE profile_id = pg_temp.p(9)),
  'd1 : actif, le passage est réel ; il complète le compte effacé avant ce lot');
SELECT pg_temp.vrai((SELECT count(*) = 8 AND count(*) FILTER (WHERE x ->> 'piece' IS NOT NULL) = 5
                            AND bool_or(x ->> 'seau' = 'avatars') AND bool_or(x ->> 'seau' = 'photos_enseignants')
                       FROM jsonb_array_elements(public.effacement_lire(200)) x),
  'd2 : la porte du service donne les 8 fichiers dus');
SELECT pg_temp.vrai(jsonb_array_length(public.effacement_lire(3)) = 3, 'd3 : par lots');
SELECT pg_temp.refus('SELECT public.effacement_marquer(-1, ''{}'', 0, 0)', '22023', 'd4 : un passage inconnu est refusé');
SELECT pg_temp.vrai(public.effacement_marquer((SELECT id FROM passage), ARRAY[pg_temp.d(1)], 0, 0) = 0
  AND (SELECT fichier_efface_le IS NULL FROM public.kyc_documents WHERE id = pg_temp.d(1))
  AND (SELECT echecs >= 1 FROM private.effacements_passages p JOIN passage USING (id)),
  'd5 : fichier encore dans le coffre : la fiche n''est pas notée, l''échec est compté');

-- Ce que fait l'API Storage : les fichiers partent.
DELETE FROM storage.objects o USING private.effacement_objets_dus() d WHERE o.bucket_id = d.seau AND o.name = d.cle;
SELECT pg_temp.vrai(public.effacement_marquer((SELECT id FROM passage), pg_temp.dues(), 3, 0) = 5, 'd6 : les cinq fiches sont notées');
SELECT pg_temp.vrai((SELECT status = 'approved' AND verified_at IS NOT NULL AND deleted_at IS NULL AND doc_type = 'passport'
                            AND fichier_efface_le IS NOT NULL AND object_key = 'efface/' || id
                       FROM public.kyc_documents WHERE id = pg_temp.d(1)),
  'd7 : la décision et sa date restent, la clé du fichier est partie');
SELECT pg_temp.vrai((SELECT (e ->> 'valeur')::boolean FROM public.candidatures c,
                            jsonb_array_elements(private.candidature_controles_dossier(c)) e
                      WHERE c.profile_id = pg_temp.p(1) AND e ->> 'nom' = 'piece_validee'),
  'd8 : la candidature garde « pièce validée »');
SELECT pg_temp.vrai((SELECT bool_and(deleted_at IS NOT NULL) FROM public.kyc_documents WHERE id IN (pg_temp.d(5), pg_temp.d(7), pg_temp.d(9)))
  AND (SELECT rejection_reason = 'Photo floue' AND deleted_at IS NULL FROM public.kyc_documents WHERE id = pg_temp.d(3)),
  'd9 : une pièce jamais décidée sort du dossier ; un refus garde son motif');
SELECT pg_temp.vrai((SELECT count(*) = 6 FROM public.kyc_documents WHERE fichier_efface_le IS NULL AND id <> pg_temp.d(20))
  AND (SELECT count(*) = 6 FROM storage.objects WHERE bucket_id = 'kyc' AND name NOT LIKE '%sans-fiche%'),
  'd10 : les six autres pièces et leurs fichiers n''ont pas bougé');
SELECT pg_temp.vrai((SELECT count(*) = 5 FROM private.kyc_contenus_confirmes WHERE object_key LIKE '%/efface-%')
  AND (SELECT count(*) = 6 FROM private.kyc_contenus_confirmes WHERE object_key NOT LIKE '%/efface-%'),
  'd11 : un fichier parti ne peut plus servir à inscrire une fiche');
SELECT pg_temp.vrai(public.effacement_lire(200) = '[]'::jsonb
  AND public.effacement_marquer((SELECT id FROM passage), ARRAY[pg_temp.d(1)], 0, 0) = 0
  AND (SELECT pieces_effacees = 5 AND autres_effaces = 3 FROM private.effacements_passages p JOIN passage USING (id)),
  'd12 : rejoué, plus rien n''est dû et rien ne change ; la trace dit 5 pièces et 3 autres fichiers');

-- E. Ce qu'on lit ----------------------------------------------------------------------------------------------------
SELECT pg_temp.qui(pg_temp.p(12), 'admin');
SELECT pg_temp.vrai((SELECT (e ->> 'actif')::boolean AND (e ->> 'aEffacer')::int = 0 AND (e ->> 'gelees')::int = 1
                            AND (e ->> 'enAttenteTropLongue')::int = 2 AND e #>> '{dernierPassage,mode}' = 'reel'
                            AND (e #>> '{dernierPassage,effaces}')::int = 8
                       FROM public.effacement_etat() e),
  'e1 : la direction lit l''état : rien à effacer, une gelée, deux en attente depuis trop longtemps');
SELECT pg_temp.vrai((SELECT p ->> 'statut' = 'approved' AND p ->> 'fichierEffaceLe' IS NOT NULL
                       FROM public.piece_dossier_candidat((SELECT id FROM public.candidatures WHERE profile_id = pg_temp.p(1))) p)
  AND (SELECT NOT p ? 'fichierEffaceLe'
         FROM public.piece_dossier_candidat((SELECT id FROM public.candidatures WHERE profile_id = pg_temp.p(4))) p),
  'e2 : la fiche dit la date de l''effacement, et ne dit rien quand il n''a pas eu lieu');
SELECT pg_temp.refus(format('SELECT public.autoriser_lecture_piece_identite(%L)', pg_temp.d(1)), 'P0002',
  'e3 : ouvrir une pièce effacée est un refus nommé');
SELECT pg_temp.refus(format('SELECT public.geler_effacement_piece(%L, true, ''Litige'')', pg_temp.d(2)), '42501',
  'e4 : geler exige la double vérification');
SELECT pg_temp.qui(pg_temp.p(12), 'admin', 'aal2');
SELECT pg_temp.refus(format('SELECT public.geler_effacement_piece(%L, true, '' '')', pg_temp.d(2)), '22023', 'e5 : et un motif');
SELECT public.geler_effacement_piece(pg_temp.d(2), true, 'Litige fictif');
SELECT pg_temp.vrai((SELECT private.kyc_piece_echeance(k) IS NULL FROM public.kyc_documents k WHERE k.id = pg_temp.d(2)), 'e6 : gelée, plus d''échéance');
SELECT public.geler_effacement_piece(pg_temp.d(2), false);
SELECT pg_temp.vrai((SELECT private.kyc_piece_echeance(k) IS NOT NULL AND k.effacement_gele_motif IS NULL
                       FROM public.kyc_documents k WHERE k.id = pg_temp.d(2)), 'e7 : dégelée, l''échéance revient');
SELECT pg_temp.refus(format('SELECT public.geler_effacement_piece(%L, true, ''Litige'')', pg_temp.d(1)), '42501',
  'e8 : une pièce déjà effacée ne se gèle pas');

ROLLBACK;
SELECT 'EFFACEMENT DES PIECES : TOUS LES SCENARIOS SONT PASSES' AS verdict;
