-- PERF-S : empreintes des reponses des fonctions retouchees, a comparer avant et apres les migrations
-- 20261210199500 (messagerie), 20261210199600 (listes), 20261210199700 (moteurs), sur les donnees FICTIVES de
-- supabase/tests/fixtures/perf_s_volume.sql. Une ligne par appel : libelle | md5 | longueur (ou l'erreur).
-- Rejoue par supabase/tests/perf/perf_s_avant_apres.sh ; ne laisse rien (ROLLBACK).
\set QUIET on
\pset tuples_only on
\pset format unaligned
BEGIN;
CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  v := json_build_object('sub', p_id, 'role', 'authenticated', 'aal', 'aal2',
                         'app_metadata', json_build_object('role', p_role))::text;
  PERFORM set_config('request.jwt.claims', v, true);
  PERFORM set_config('request.jwt.claim.sub', p_id::text, true);
  PERFORM set_config('test.uid', p_id::text, true);
  PERFORM set_config('test.jwt', v, true);
END $$;
CREATE FUNCTION pg_temp.essai(p_label text, p_sql text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE r text;
BEGIN
  BEGIN
    EXECUTE 'SELECT (' || p_sql || ')::text' INTO r;
    -- L'heure du calcul (moteurs) change d'un appel a l'autre : neutralisee.
    r := regexp_replace(r, '"calcule_le": "[^"]*"', '"calcule_le": "-"', 'g');
  EXCEPTION WHEN OTHERS THEN
    r := 'ERREUR ' || SQLSTATE || ' ' || SQLERRM;
  END;
  RETURN p_label || '|' || md5(coalesce(r, '<null>')) || '|' || length(coalesce(r, '<null>'))
         || CASE WHEN r LIKE 'ERREUR%' THEN '|' || r ELSE '' END;
END $$;
-- Une fonction qui rend des lignes : toutes les lignes, dans l'ordre rendu.
CREATE FUNCTION pg_temp.ens(p_label text, p_sql text) RETURNS text LANGUAGE sql AS $$
  SELECT pg_temp.essai(p_label, '(SELECT coalesce(jsonb_agg(to_jsonb(x)), ''[]'') FROM (' || p_sql || ') x)');
$$;
CREATE FUNCTION pg_temp.u(prefixe text, n integer) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT quote_literal(prefixe || '-0000-4000-8000-' || lpad(n::text, 12, '0'));
$$;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA pg_temp TO authenticated;
CREATE TEMP TABLE qui_essai(id uuid, role text, label text);
INSERT INTO qui_essai VALUES
 ('af000000-0000-4000-8000-0000000000d1', 'admin', 'd1'),
 ('af000000-0000-4000-8000-0000000000d2', 'admin', 'd2'),
 ('a1000000-0000-4000-8000-000000000005', 'teacher', 'ens5'),
 ('a1000000-0000-4000-8000-000000000650', 'teacher', 'ens650'),
 ('a1000000-0000-4000-8000-000000001502', 'teacher', 'cand1502'),
 ('a1000000-0000-4000-8000-000000002201', 'teacher', 'cand2201'),
 ('a4000000-0000-4000-8000-000000000007', 'guardian', 'tut7'),
 ('a4000000-0000-4000-8000-000000000008', 'guardian', 'tut8'),
 ('a4000000-0000-4000-8000-000000002900', 'guardian', 'tut2900');
GRANT SELECT ON qui_essai TO authenticated;

-- Messagerie, pour chaque personne.
CREATE FUNCTION pg_temp.messagerie() RETURNS SETOF text LANGUAGE plpgsql AS $f$
DECLARE q record; l text;
BEGIN
  FOR q IN SELECT * FROM qui_essai ORDER BY label LOOP
    PERFORM pg_temp.qui(q.id, q.role);
    FOR l IN SELECT e FROM (VALUES
     (1, pg_temp.essai(q.label || ' com_lister_fils', 'public.com_lister_fils()')),
     (2, pg_temp.essai(q.label || ' com_non_lus_par_objet', 'public.com_non_lus_par_objet()')),
     (3, pg_temp.essai(q.label || ' lire_fil cand1502', 'public.com_lire_fil(' || pg_temp.u('a8000000', 1502) || ')')),
     (4, pg_temp.essai(q.label || ' lire_fil cand5', 'public.com_lire_fil(' || pg_temp.u('a8000000', 5) || ')')),
     (5, pg_temp.essai(q.label || ' lire_fil dossier7', 'public.com_lire_fil(' || pg_temp.u('a8000000', 3007) || ')')),
     (6, pg_temp.essai(q.label || ' lire_fil classe5', 'public.com_lire_fil(' || pg_temp.u('a8000000', 4505) || ')')),
     (7, pg_temp.essai(q.label || ' lire_fil classe7', 'public.com_lire_fil(' || pg_temp.u('a8000000', 4507) || ')')),
     (8, pg_temp.essai(q.label || ' lire_fil_page cand1502', 'public.com_lire_fil_page(' || pg_temp.u('a8000000', 1502) || ', NULL, 3)')),
     (9, pg_temp.essai(q.label || ' conv cand1502', 'public.com_conversations_pour_objet(''candidature'', ' || pg_temp.u('a2000000', 1502) || ')')),
     (10, pg_temp.essai(q.label || ' conv cand5', 'public.com_conversations_pour_objet(''candidature'', ' || pg_temp.u('a2000000', 5) || ')')),
     (11, pg_temp.essai(q.label || ' conv dossier7', 'public.com_conversations_pour_objet(''dossier'', ' || pg_temp.u('a4000000', 7) || ')')),
     (12, pg_temp.essai(q.label || ' conv dossier ens5', 'public.com_conversations_pour_objet(''dossier'', ' || pg_temp.u('a1000000', 5) || ')')),
     (13, pg_temp.essai(q.label || ' conv classe5', 'public.com_conversations_pour_objet(''classe'', ' || pg_temp.u('a7000000', 5) || ')')),
     (14, pg_temp.essai(q.label || ' conv classe7', 'public.com_conversations_pour_objet(''classe'', ' || pg_temp.u('a7000000', 7) || ')')),
     (15, pg_temp.essai(q.label || ' conv eleve7', 'public.com_conversations_pour_objet(''eleve'', ' || pg_temp.u('a5000000', 7) || ')')),
     (16, pg_temp.ens(q.label || ' fil_pour_objet cand1502', 'SELECT * FROM public.com_fil_pour_objet(''candidature'', ' || pg_temp.u('a2000000', 1502) || ')')),
     (17, pg_temp.ens(q.label || ' capacites classe7', 'SELECT * FROM public.com_mes_capacites(''classe'', ' || pg_temp.u('a7000000', 7) || ')')),
     (18, pg_temp.ens(q.label || ' capacites dossier7', 'SELECT * FROM public.com_mes_capacites(''dossier'', ' || pg_temp.u('a4000000', 7) || ')'))
    ) v(o, e) ORDER BY o LOOP
      RETURN NEXT l;
    END LOOP;
  END LOOP;
END $f$;
GRANT EXECUTE ON FUNCTION pg_temp.messagerie() TO authenticated;

-- Listes et moteurs, pour la direction (d1 super-administrateur, d2 administratrice).
CREATE FUNCTION pg_temp.listes() RETURNS SETOF text LANGUAGE plpgsql AS $f$
DECLARE q record; l text;
BEGIN
  FOR q IN SELECT * FROM qui_essai WHERE role = 'admin' ORDER BY label LOOP
    PERFORM pg_temp.qui(q.id, q.role);
    FOR l IN SELECT e FROM (VALUES
     (1, pg_temp.ens(q.label || ' comptes_admin_par_role', 'SELECT * FROM public.comptes_admin_par_role()')),
     (2, pg_temp.ens(q.label || ' dossiers_en_attente', 'SELECT * FROM public.dossiers_en_attente()')),
     (3, pg_temp.ens(q.label || ' dossiers_en_attente_references', 'SELECT * FROM public.dossiers_en_attente_references()')),
     (4, pg_temp.ens(q.label || ' indicateurs_admin', 'SELECT * FROM public.indicateurs_admin()')),
     (5, pg_temp.essai(q.label || ' enseignants p1', 'public.lister_enseignants(''{}'', ''activite'', 1)')),
     (6, pg_temp.essai(q.label || ' enseignants p3 nom', 'public.lister_enseignants(''{}'', ''nom'', 3)')),
     (7, pg_temp.essai(q.label || ' enseignants partis', 'public.lister_enseignants(''{"partis": true}'', ''recente'', 1)')),
     (8, pg_temp.essai(q.label || ' enseignants en_poste', 'public.lister_enseignants(''{"phase": "en_poste"}'', ''activite'', 2)')),
     (9, pg_temp.essai(q.label || ' enseignants recherche', 'public.lister_enseignants(''{"recherche": "ba"}'', ''activite'', 1)')),
     (10, pg_temp.essai(q.label || ' eleves tous', 'public.lister_eleves(''tous'')')),
     (11, pg_temp.essai(q.label || ' eleves tous p famille', 'public.lister_eleves(''tous'', NULL, ''{}'', ''famille'')')),
     (12, pg_temp.essai(q.label || ' eleves en_classe', 'public.lister_eleves(''en_classe'')')),
     (13, pg_temp.essai(q.label || ' eleves photo_manquante', 'public.lister_eleves(''tous'', NULL, ''{"signal":"photo_manquante"}'')')),
     (14, pg_temp.essai(q.label || ' eleves dossier_incomplet', 'public.lister_eleves(''tous'', NULL, ''{"signal":"dossier_incomplet"}'')')),
     (15, pg_temp.essai(q.label || ' eleves demande_famille', 'public.lister_eleves(''tous'', NULL, ''{"signal":"demande_famille"}'')')),
     (16, pg_temp.essai(q.label || ' eleves paiement_retard', 'public.lister_eleves(''tous'', NULL, ''{"signal":"paiement_retard"}'')')),
     (17, pg_temp.essai(q.label || ' eleves signalement_ouvert', 'public.lister_eleves(''tous'', NULL, ''{"signal":"signalement_ouvert"}'')')),
     (18, pg_temp.essai(q.label || ' eleves depart_prevu', 'public.lister_eleves(''tous'', NULL, ''{"signal":"depart_prevu"}'')')),
     (19, pg_temp.essai(q.label || ' eleves absences_repetees', 'public.lister_eleves(''tous'', NULL, ''{"signal":"absences_repetees"}'')')),
     (20, pg_temp.essai(q.label || ' eleves acces_echu', 'public.lister_eleves(''tous'', NULL, ''{"signal":"acces_echu"}'')')),
     (21, pg_temp.essai(q.label || ' dossier_eleve 7', 'public.dossier_eleve(' || pg_temp.u('a5000000', 7) || ')')),
     (22, pg_temp.essai(q.label || ' lire_famille 7', 'public.lire_famille(' || pg_temp.u('a3000000', 7) || ')')),
     (23, pg_temp.essai(q.label || ' profils lisibles (RLS)', '(SELECT md5(string_agg(p.id::text, '','' ORDER BY p.id)) FROM public.profiles p)')),
     (24, pg_temp.essai(q.label || ' moteur classe7', 'public.enseignants_conseilles(p_classe_id => ' || pg_temp.u('a7000000', 7) || ')')),
     (25, pg_temp.essai(q.label || ' moteur classe8 p2', 'public.enseignants_conseilles(p_classe_id => ' || pg_temp.u('a7000000', 8) || ', p_taille => 50)')),
     (26, pg_temp.essai(q.label || ' moteur classe300 creation', 'public.enseignants_conseilles(p_classe_id => ' || pg_temp.u('a7000000', 300) || ', p_mode => ''creation'')')),
     (27, pg_temp.essai(q.label || ' moteur projet', 'public.enseignants_conseilles(p_projet => ''{"type_public":"adulte","genre_public":"hommes","fuseau":"America/Toronto","creneaux":[{"jour":2,"heure":19},{"jour":4,"heure":7}]}'')'))
    ) v(o, e) ORDER BY o LOOP
      RETURN NEXT l;
    END LOOP;
  END LOOP;
END $f$;
GRANT EXECUTE ON FUNCTION pg_temp.listes() TO authenticated;
SET ROLE authenticated;
SELECT * FROM pg_temp.messagerie();
SELECT * FROM pg_temp.listes();
RESET ROLE;

-- Les aides retouchees, sur toutes les lignes (en superutilisateur, jeton de d1 puis d2).
SELECT pg_temp.qui('af000000-0000-4000-8000-0000000000d1', 'admin');
SELECT 'd1 com_paires tous les fils|' || md5(string_agg(x, ';' ORDER BY f.id))
  FROM public.com_fils f
  CROSS JOIN LATERAL (SELECT coalesce(string_agg(q::text, ',' ORDER BY q::text), '') AS x
                        FROM private.com_paires(f.type_objet, f.objet_id) q) z;
SELECT 'd1 com_paires eleves|' || md5(string_agg(x, ';' ORDER BY s))
  FROM generate_series(1, 5000, 7) s
  CROSS JOIN LATERAL (SELECT coalesce(string_agg(q::text, ',' ORDER BY q::text), '') AS x
                        FROM private.com_paires('eleve', ('a5000000-0000-4000-8000-' || lpad(s::text, 12, '0'))::uuid) q) z;
SELECT 'd1 com_fil_non_lus tous les fils|' || md5(string_agg(coalesce(private.com_fil_non_lus(f.id, 'af000000-0000-4000-8000-0000000000d1', 'admin', NULL)::text, '-'), ',' ORDER BY f.id))
  FROM public.com_fils f;
SELECT 'd1 hors_portee tous les comptes|' || md5(string_agg(app_private.compte_candidat_hors_portee(p.id)::text, ',' ORDER BY p.id))
  FROM public.profiles p;
SELECT 'd1 ge_signaux tous les eleves|' || md5(string_agg(private.ge_signaux(p.id)::text, ';' ORDER BY p.id))
  FROM public.profiles p WHERE p.role = 'student';
SELECT pg_temp.qui('af000000-0000-4000-8000-0000000000d2', 'admin');
SELECT 'd2 com_paires tous les fils|' || md5(string_agg(x, ';' ORDER BY f.id))
  FROM public.com_fils f
  CROSS JOIN LATERAL (SELECT coalesce(string_agg(q::text, ',' ORDER BY q::text), '') AS x
                        FROM private.com_paires(f.type_objet, f.objet_id) q) z;
SELECT 'd2 hors_portee tous les comptes|' || md5(string_agg(app_private.compte_candidat_hors_portee(p.id)::text, ',' ORDER BY p.id))
  FROM public.profiles p;
SELECT pg_temp.qui('a1000000-0000-4000-8000-000000001502', 'teacher');
SELECT 'cand1502 com_paires tous les fils|' || md5(string_agg(x, ';' ORDER BY f.id))
  FROM public.com_fils f
  CROSS JOIN LATERAL (SELECT coalesce(string_agg(q::text, ',' ORDER BY q::text), '') AS x
                        FROM private.com_paires(f.type_objet, f.objet_id) q) z;
SELECT 'cand1502 hors_portee (role enseignant)|' || md5(string_agg(app_private.compte_candidat_hors_portee(p.id)::text, ',' ORDER BY p.id))
  FROM public.profiles p;
ROLLBACK;
