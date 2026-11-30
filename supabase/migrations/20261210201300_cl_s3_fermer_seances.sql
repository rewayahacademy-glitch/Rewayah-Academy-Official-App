-- GESTION-CLASSES CL-S3 GESTES (4/4) : `fermer_classe`, `fixer_date_seance`, `designer_remplacant` (30/11/2026).
-- Enveloppes des fonctions de production relues le 30/11/2026 :
--   fermer_classe        -> cloturer_groupe (sort les eleves, ferme la classe, annule les seances a venir) ; le geste ajoute
--                           la NATURE de la fermeture (`groupes.nature_fermeture`, AR6) et pose le MOTIF sur chaque seance
--                           annulee (82 seances annulees sans motif en production, constat de l'etude) ;
--   fixer_date_seance    -> fixer_nouvelle_date_seance (capacite `seances.gerer`, AR12) ;
--   designer_remplacant  -> designer_remplacant_admin a 4 parametres (capacite `seances.gerer`).
-- LA PARTIE ARGENT DE `fermer_classe` EST BLOQUEE (decisions D3 et D4 du directeur non prises) : ce geste n'ecrit aucune ligne
-- de facture ni de paie et ne les defait pas ; la fermeture d'une classe en cours de mois laisse la facturation exactement
-- comme `cloturer_groupe` la laissait. Rien n'est rembourse ni facture par ce lot.
-- NON FAIT : les seances reportees en attente d'une classe fermee ne sont pas traitees (V7 de l'etude) ; AR5 et la pause d'une
-- classe sont du lot CL-S4.
-- FICHIER SANS EFFACEMENT. Sans BEGIN ni COMMIT de premier niveau.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('public.fermer_classe(uuid,text,text,uuid)') IS NOT NULL THEN
    RAISE EXCEPTION 'CL-S3 : deja installe';
  END IF;
  IF pg_catalog.to_regprocedure('public.regler_classe(uuid,jsonb,text,uuid)') IS NULL THEN
    RAISE EXCEPTION 'CL-S3 : 20261210201200 d''abord';
  END IF;
END
$preflight$;

INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
  ('fermer_classe', 'classes.gerer', 'classes',
   'Fermer une classe (ses eleves en sortent, ses seances a venir sont annulees avec un motif)',
   '[{"nom":"p_classe","type":"uuid","requis":true,"sens":"la classe"},{"nom":"p_nature","type":"text","requis":true,"sens":"fusionnee, faute_eleves, scindee, fin ou erreur"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi, repris sur chaque seance annulee"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d idempotence"}]'::jsonb,
   false, 'jamais', 'CL-S3'),
  ('fixer_date_seance', 'seances.gerer', 'classes',
   'Fixer la nouvelle date d une seance non tenue par l academie',
   '[{"nom":"p_report","type":"uuid","requis":true,"sens":"la seance reportee"},{"nom":"p_debut","type":"timestamptz","requis":true,"sens":"le nouveau debut"},{"nom":"p_motif","type":"text","requis":false,"sens":"pourquoi, facultatif"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d idempotence"}]'::jsonb,
   false, 'jamais', 'CL-S3'),
  ('designer_remplacant', 'seances.gerer', 'classes',
   'Designer le remplacant d une seance a venir',
   '[{"nom":"p_seance","type":"uuid","requis":true,"sens":"la seance"},{"nom":"p_remplacant","type":"uuid","requis":true,"sens":"l enseignant remplacant"},{"nom":"p_hors_genre","type":"boolean","requis":true,"sens":"vrai pour choisir hors du genre de la classe"},{"nom":"p_motif","type":"text","requis":false,"sens":"pourquoi, facultatif"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d idempotence"}]'::jsonb,
   false, 'jamais', 'CL-S3')
ON CONFLICT (nom) DO NOTHING;

CREATE FUNCTION public.fermer_classe(p_classe uuid, p_nature text, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_g public.groupes;
  v_ids uuid[];
  v_membres integer;
  v_annulees integer;
  v_msg text;
  v_dt text;
  v_dec jsonb;
BEGIN
  v_o := private.ge_ouvrir('fermer_classe', p_cle,
           pg_catalog.jsonb_build_object('classe', p_classe, 'nature', p_nature), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  IF p_classe IS NULL OR coalesce(p_nature, '') NOT IN ('fusionnee', 'faute_eleves', 'scindee', 'fin', 'erreur') THEN
    RETURN private.ge_refuser('fermer_classe', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', CASE WHEN p_classe IS NULL THEN 'p_classe' ELSE 'p_nature' END),
             'classe', p_classe);
  END IF;
  PERFORM private.ge_verrouiller('classe', p_classe);
  SELECT g.* INTO v_g FROM public.groupes g WHERE g.id = p_classe;
  IF NOT FOUND THEN
    RETURN private.ge_refuser('fermer_classe', v_o, 'introuvable', pg_catalog.jsonb_build_object('cible', 'classe'), 'classe', p_classe);
  END IF;
  IF v_g.ended_at IS NOT NULL THEN
    v_dec := private.ge_dernier_decideur('classe', p_classe, ARRAY['fermer_classe']);
    IF (v_dec ->> 'par') IS NOT NULL THEN
      RETURN private.ge_refuser('fermer_classe', v_o, 'deja_decide', v_dec, 'classe', p_classe);
    END IF;
    RETURN private.ge_refuser('fermer_classe', v_o, 'etat_incompatible', pg_catalog.jsonb_build_object('etat', 'fermee'), 'classe', p_classe);
  END IF;

  -- Les seances que cloturer_groupe annulera (meme predicat que la fonction installee), pour leur poser le motif ensuite.
  SELECT coalesce(pg_catalog.array_agg(s.id), ARRAY[]::uuid[]) INTO v_ids
    FROM public.sessions s
   WHERE s.groupe_id = p_classe AND s.deleted_at IS NULL
     AND s.status IN ('planned', 'preflight') AND s.ended_at > pg_catalog.now();
  SELECT pg_catalog.count(*) INTO v_membres
    FROM public.groupe_membres m WHERE m.groupe_id = p_classe AND m.left_at IS NULL;

  BEGIN
    PERFORM public.cloturer_groupe(p_classe, p_motif);
    UPDATE public.groupes SET nature_fermeture = p_nature WHERE id = p_classe;
    UPDATE public.sessions s
       SET motif_annulation = pg_catalog.left('fermeture de la classe (' || p_nature || ') : ' || pg_catalog.btrim(p_motif), 300)
     WHERE s.id = ANY (v_ids) AND s.status = 'canceled' AND s.motif_annulation IS NULL;
    GET DIAGNOSTICS v_annulees = ROW_COUNT;
  EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE IN ('42501', '40001', '40P01', '55P03', '57014') THEN
      RAISE;
    END IF;
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT, v_dt = PG_EXCEPTION_DETAIL;
    RETURN private.ge_refuser('fermer_classe', v_o, private.cl_code_refus(v_msg),
             pg_catalog.jsonb_build_object('detail', pg_catalog.left(v_msg || coalesce(' : ' || v_dt, ''), 300), 'sqlstate', SQLSTATE), 'classe', p_classe);
  END;

  RETURN private.ge_conclure('fermer_classe', p_cle, v_o, 'fait', '{}'::pg_catalog.jsonb,
           pg_catalog.jsonb_build_object('classe', private.ge_pl_classe_json(p_classe), 'phase', 'fermee',
                                         'nature', p_nature, 'seancesAnnulees', v_annulees, 'elevesSortis', v_membres),
           'classe', p_classe, NULL, p_motif,
           pg_catalog.jsonb_build_object('nature', p_nature, 'seances_annulees', v_annulees, 'eleves_sortis', v_membres,
                                         'enseignant', v_g.teacher_id));
END;
$function$;

CREATE FUNCTION public.fixer_date_seance(p_report uuid, p_debut timestamptz, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_r public.seances_reportees;
  v_nouvelle uuid;
  v_msg text;
  v_dt text;
  v_par text;
BEGIN
  v_o := private.ge_ouvrir('fixer_date_seance', p_cle,
           pg_catalog.jsonb_build_object('report', p_report, 'debut', p_debut), p_motif, false);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  IF p_report IS NULL OR p_debut IS NULL THEN
    RETURN private.ge_refuser('fixer_date_seance', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', CASE WHEN p_report IS NULL THEN 'p_report' ELSE 'p_debut' END), 'classe', NULL);
  END IF;
  SELECT r.* INTO v_r FROM public.seances_reportees r WHERE r.id = p_report;
  IF NOT FOUND THEN
    RETURN private.ge_refuser('fixer_date_seance', v_o, 'introuvable', pg_catalog.jsonb_build_object('cible', 'report'), 'classe', NULL);
  END IF;
  PERFORM private.ge_verrouiller('classe', v_r.groupe_id);
  SELECT r.* INTO v_r FROM public.seances_reportees r WHERE r.id = p_report FOR UPDATE;
  IF v_r.seance_nouvelle_id IS NOT NULL THEN
    SELECT pg_catalog.btrim(coalesce(p.first_name, '') || ' ' || coalesce(pg_catalog.left(pg_catalog.btrim(p.last_name), 1) || '.', ''))
      INTO v_par FROM public.profiles p WHERE p.id = v_r.fixee_par;
    RETURN private.ge_refuser('fixer_date_seance', v_o, 'deja_decide',
             pg_catalog.jsonb_build_object('par', v_par,
               'le', pg_catalog.to_char(v_r.fixee_le AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')),
             'classe', v_r.groupe_id);
  END IF;

  BEGIN
    v_nouvelle := public.fixer_nouvelle_date_seance(p_report, p_debut);
  EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE IN ('42501', '40001', '40P01', '55P03', '57014') THEN
      RAISE;
    END IF;
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT, v_dt = PG_EXCEPTION_DETAIL;
    RETURN private.ge_refuser('fixer_date_seance', v_o, private.cl_code_refus(v_msg),
             pg_catalog.jsonb_build_object('detail', pg_catalog.left(v_msg || coalesce(' : ' || v_dt, ''), 300), 'sqlstate', SQLSTATE), 'classe', v_r.groupe_id);
  END;

  RETURN private.ge_conclure('fixer_date_seance', p_cle, v_o, 'fait', '{}'::pg_catalog.jsonb,
           pg_catalog.jsonb_build_object('classe', private.ge_pl_classe_json(v_r.groupe_id), 'report', p_report,
                                         'seance', v_nouvelle, 'debut', p_debut),
           'classe', v_r.groupe_id, NULL, p_motif,
           pg_catalog.jsonb_build_object('report', p_report, 'seance_reportee', v_r.session_id, 'seance_nouvelle', v_nouvelle,
                                         'debut', p_debut));
END;
$function$;

CREATE FUNCTION public.designer_remplacant(p_seance uuid, p_remplacant uuid, p_hors_genre boolean, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_groupe uuid;
  v_titulaire uuid;
  v_msg text;
  v_dt text;
BEGIN
  v_o := private.ge_ouvrir('designer_remplacant', p_cle,
           pg_catalog.jsonb_build_object('seance', p_seance, 'remplacant', p_remplacant, 'hors_genre', p_hors_genre), p_motif, false);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  IF p_seance IS NULL OR p_remplacant IS NULL OR p_hors_genre IS NULL THEN
    RETURN private.ge_refuser('designer_remplacant', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', CASE WHEN p_seance IS NULL THEN 'p_seance'
                                                         WHEN p_remplacant IS NULL THEN 'p_remplacant' ELSE 'p_hors_genre' END),
             'classe', NULL);
  END IF;
  SELECT s.groupe_id, s.teacher_id INTO v_groupe, v_titulaire FROM public.sessions s WHERE s.id = p_seance AND s.deleted_at IS NULL;
  IF NOT FOUND OR v_groupe IS NULL THEN
    RETURN private.ge_refuser('designer_remplacant', v_o, 'introuvable', pg_catalog.jsonb_build_object('cible', 'seance'), 'classe', NULL);
  END IF;
  PERFORM private.ge_verrouiller('classe', v_groupe);

  BEGIN
    PERFORM public.designer_remplacant_admin(p_seance, p_remplacant, p_cle, p_hors_genre);
  EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE IN ('42501', '40001', '40P01', '55P03', '57014') THEN
      RAISE;
    END IF;
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT, v_dt = PG_EXCEPTION_DETAIL;
    RETURN private.ge_refuser('designer_remplacant', v_o, private.cl_code_refus(v_msg),
             pg_catalog.jsonb_build_object('detail', pg_catalog.left(v_msg || coalesce(' : ' || v_dt, ''), 300), 'sqlstate', SQLSTATE), 'classe', v_groupe);
  END;

  RETURN private.ge_conclure('designer_remplacant', p_cle, v_o, 'fait', '{}'::pg_catalog.jsonb,
           pg_catalog.jsonb_build_object('classe', private.ge_pl_classe_json(v_groupe), 'seance', p_seance,
                                         'remplacant', p_remplacant),
           'classe', v_groupe, NULL, p_motif,
           pg_catalog.jsonb_build_object('seance', p_seance, 'titulaire', v_titulaire, 'remplacant', p_remplacant,
                                         'hors_genre', p_hors_genre));
END;
$function$;

DO $droits$
DECLARE
  v_f pg_catalog.regprocedure;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'public.fermer_classe(uuid,text,text,uuid)'::pg_catalog.regprocedure,
    'public.fixer_date_seance(uuid,timestamptz,text,uuid)'::pg_catalog.regprocedure,
    'public.designer_remplacant(uuid,uuid,boolean,text,uuid)'::pg_catalog.regprocedure] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, service_role, agent_ro', v_f);
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_f);
  END LOOP;
END
$droits$;
COMMENT ON FUNCTION public.fermer_classe(uuid, text, text, uuid) IS
  'CL-S3: guard_type=CAPACITE:classes.gerer; enveloppe cloturer_groupe; aucune ecriture d''argent (D3, D4 bloquees); date=2026-11-30.';
COMMENT ON FUNCTION public.fixer_date_seance(uuid, timestamptz, text, uuid) IS
  'CL-S3: guard_type=CAPACITE:seances.gerer; enveloppe fixer_nouvelle_date_seance; date=2026-11-30.';
COMMENT ON FUNCTION public.designer_remplacant(uuid, uuid, boolean, text, uuid) IS
  'CL-S3: guard_type=CAPACITE:seances.gerer; enveloppe designer_remplacant_admin; date=2026-11-30.';

DO $postflight$
DECLARE
  v_f pg_catalog.regprocedure;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'public.fermer_classe(uuid,text,text,uuid)'::pg_catalog.regprocedure,
    'public.fixer_date_seance(uuid,timestamptz,text,uuid)'::pg_catalog.regprocedure,
    'public.designer_remplacant(uuid,uuid,boolean,text,uuid)'::pg_catalog.regprocedure] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = v_f AND p.prosecdef AND p.provolatile = 'v'
                      AND pg_catalog.pg_get_userbyid(p.proowner) = 'postgres' AND p.proconfig @> ARRAY['search_path=""'])
       OR NOT pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('service_role', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('agent_ro', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'CL-S3 (4/4) postflight : % : attributs ou droits', v_f;
    END IF;
  END LOOP;
  IF (SELECT pg_catalog.count(*) FROM private.gestes_catalogue WHERE lot = 'CL-S3') <> 7 THEN
    RAISE EXCEPTION 'CL-S3 postflight : 7 gestes attendus au catalogue';
  END IF;
END
$postflight$;
