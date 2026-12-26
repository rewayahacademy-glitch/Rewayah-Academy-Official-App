-- CAHIER-PAR-ELEVE, étape 1, fichier 3 : lire et envoyer le cahier d'une séance, passages compris.
--
-- Deux fonctions NEUVES, posées sur les deux du point ; celles du point ne changent pas d'une lettre : l'application déjà
-- ouverte, qui envoie sans passage, marche comme avant, et la paie se libère de la même façon.
--   * cahier_lire(séance) : ce que rend point_seance_lire, et pour chaque élève présent ses passages, ses remarques, son
--     dernier arrêt et une proposition ; `passage_classe`, ce que reçoivent les absents.
--   * cahier_envoyer(...) : appelle point_seance_envoyer (gardes, présents, élève tiré, délai, paie, journal), puis écrit
--     passages et remarques dans la même transaction : tout ou rien.
--
-- Un envoi rejoué (réseau revenu, réponse perdue) porte le même p_envoi : il ne s'écrit qu'une fois. Un cahier préparé
-- comme neuf alors qu'un autre appareil l'a déjà envoyé est refusé (point_seance_deja_envoye) : rien n'est recouvert.
--
-- Prérequis : 20261226399810. Rejouable. Scénario : scenarios_cahier_par_eleve.sql.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.passage_propose(uuid,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.point_seance_envoyer(uuid,jsonb,text,integer)') IS NULL
     OR pg_catalog.to_regprocedure('public.point_seance_lire(uuid)') IS NULL THEN
    RAISE EXCEPTION 'CAHIER : 20261226399810 ou le point de séance absent';
  END IF;
END;
$preflight$;

-- ---------------------------------------------------------------------------
-- Lire
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.cahier_lire(p_session_id uuid)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  -- La garde (enseignant de la séance, direction en lecture) est celle du point.
  v_point jsonb := public.point_seance_lire(p_session_id);
  v_debut timestamptz := (v_point ->> 'debut')::timestamptz;
  v_envoye boolean := (v_point ->> 'envoye')::boolean;
BEGIN
  RETURN v_point || pg_catalog.jsonb_build_object(
    'passage_classe', private.passage_classe(p_session_id),
    'eleves', coalesce((
      SELECT pg_catalog.jsonb_agg(e.ligne || pg_catalog.jsonb_build_object(
               'passages', private.passages_eleve(p_session_id, e.id),
               'remarques', coalesce((SELECT pg_catalog.to_jsonb(x.remarques) FROM public.point_seance_eleves x
                                       WHERE x.session_id = p_session_id AND x.student_id = e.id
                                         AND x.reponse = 'a_renforcer'), '[]'::jsonb),
               'dernier', (SELECT private.passage_json(d) FROM private.passage_dernier(e.id, v_debut) d
                            WHERE d.session_id IS NOT NULL),
               'propose', CASE WHEN NOT v_envoye THEN private.passage_propose(p_session_id, e.id) END)
             ORDER BY e.n)
        FROM (SELECT x.ligne, x.n, (x.ligne ->> 'student_id')::uuid AS id
                FROM pg_catalog.jsonb_array_elements(v_point -> 'eleves') WITH ORDINALITY AS x(ligne, n)) e),
      '[]'::jsonb));
END;
$function$;
COMMENT ON FUNCTION public.cahier_lire(uuid) IS
  'CAHIER : la page du cahier d''une séance : le point (point_seance_lire), et pour chaque présent ses passages, ses '
  'remarques, son dernier arrêt et une proposition. Mêmes droits que point_seance_lire.';

-- ---------------------------------------------------------------------------
-- Envoyer, et corriger pendant le délai
-- ---------------------------------------------------------------------------
-- p_passages  : { "<student_id>": [passage, ...] } ; élève absent de l'objet : ses passages ne changent pas ; liste vide :
--               il n'en a plus. p_remarques : { "<student_id>": ["lecture", ...] }, même règle.
-- p_envoi     : l'identifiant de cet envoi, tiré par l'application, le même à chaque nouvel essai.
-- p_correction: l'application corrige un cahier qu'elle sait envoyé.
-- p_page_arret: la page du Coran, retenue seulement si aucun passage ne la dit.
CREATE OR REPLACE FUNCTION public.cahier_envoyer(
  p_session_id uuid,
  p_envoi uuid,
  p_reponses jsonb DEFAULT '{}'::jsonb,
  p_passages jsonb DEFAULT '{}'::jsonb,
  p_remarques jsonb DEFAULT '{}'::jsonb,
  p_note text DEFAULT NULL,
  p_page_arret integer DEFAULT NULL,
  p_correction boolean DEFAULT false
)
RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_passages jsonb := coalesce(p_passages, '{}'::jsonb);
  v_remarques jsonb := coalesce(p_remarques, '{}'::jsonb);
  v_page integer;
  v_avant smallint := (SELECT x.page_arret FROM public.point_seance x WHERE x.session_id = p_session_id);
  r record;
BEGIN
  IF NOT coalesce(v_user IS NOT NULL AND p_session_id IS NOT NULL AND public.app_account_valid()
                  AND public.app_role() = 'teacher'
                  AND private.point_seance_enseignant(p_session_id) = v_user, false) THEN
    RAISE EXCEPTION 'cahier refuse' USING errcode = '42501';
  END IF;
  IF p_envoi IS NULL THEN
    RAISE EXCEPTION 'cahier_envoi_manquant' USING errcode = '22023';
  END IF;
  -- Un seul envoi à la fois : deux essais partis ensemble s'attendent, le second se reconnaît.
  PERFORM 1 FROM public.sessions x WHERE x.id = p_session_id AND x.deleted_at IS NULL FOR UPDATE;
  IF EXISTS (SELECT 1 FROM public.point_seance_journal j WHERE j.envoi_id = p_envoi) THEN
    IF EXISTS (SELECT 1 FROM public.point_seance_journal j
                WHERE j.envoi_id = p_envoi AND j.session_id = p_session_id AND j.par = v_user) THEN
      RETURN public.cahier_lire(p_session_id);
    END IF;
    RAISE EXCEPTION 'cahier_envoi_inconnu' USING errcode = '22023';
  END IF;
  IF NOT coalesce(p_correction, false)
     AND EXISTS (SELECT 1 FROM public.point_seance x WHERE x.session_id = p_session_id) THEN
    RAISE EXCEPTION 'point_seance_deja_envoye' USING errcode = '22023';
  END IF;
  IF pg_catalog.jsonb_typeof(v_passages) IS DISTINCT FROM 'object'
     OR pg_catalog.jsonb_typeof(v_remarques) IS DISTINCT FROM 'object'
     OR EXISTS (SELECT 1 FROM pg_catalog.jsonb_each(v_passages) x
                 WHERE pg_catalog.jsonb_typeof(x.value) <> 'array')
     OR EXISTS (SELECT 1 FROM pg_catalog.jsonb_each(v_remarques) x
                 WHERE pg_catalog.jsonb_typeof(x.value) <> 'array') THEN
    RAISE EXCEPTION 'cahier_passage_invalide' USING errcode = '22023';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.jsonb_each(v_passages) x WHERE pg_catalog.jsonb_array_length(x.value) > 6) THEN
    RAISE EXCEPTION 'cahier_trop_de_passages' USING errcode = '22023';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.jsonb_each(v_remarques) x,
                           pg_catalog.jsonb_array_elements(x.value) m
              WHERE m NOT IN ('"lecture"'::jsonb, '"prononciation"'::jsonb, '"memorisation"'::jsonb)) THEN
    RAISE EXCEPTION 'cahier_remarque_inconnue' USING errcode = '22023';
  END IF;

  -- Chaque passage est vérifié (il existe, et ne finit pas avant de commencer), avant toute écriture.
  PERFORM private.passage_lu(y.value)
     FROM pg_catalog.jsonb_each(v_passages) x, pg_catalog.jsonb_array_elements(x.value) y;
  -- Où la classe s'est arrêtée : une voix par élève, la page où finit sa leçon dans le Coran (jamais une révision),
  -- d'après les passages reçus, ou ceux qu'il garde quand l'envoi ne parle pas de lui : corriger un élève ne déplace pas les
  -- autres. La page la plus fréquente ; à égalité, la plus loin. L'ancienne page ne reste que si aucun passage ne l'avait
  -- donnée.
  SELECT coalesce(l.page, p_page_arret,
                  (SELECT x.page_arret FROM public.point_seance x
                    WHERE x.session_id = p_session_id
                      AND NOT EXISTS (SELECT 1 FROM public.point_seance_passages q
                                       WHERE q.session_id = p_session_id AND q.actif AND NOT q.revision
                                         AND q.famille = 'coran')))
    INTO v_page
    FROM (SELECT 1) un
    LEFT JOIN LATERAL (
      SELECT z.page
        FROM (SELECT private.passages_page(ARRAY(SELECT private.passage_lu(y.value)
                                                   FROM pg_catalog.jsonb_array_elements(x.value) WITH ORDINALITY y(value, n)
                                                  WHERE NOT (private.passage_lu(y.value)).revision
                                                  ORDER BY y.n)) AS page
                FROM pg_catalog.jsonb_each(v_passages) x
              UNION ALL
              SELECT private.passages_page(private.passages_gardes(p_session_id, k.student_id))
                FROM (SELECT DISTINCT q.student_id FROM public.point_seance_passages q
                       WHERE q.session_id = p_session_id AND q.actif
                         AND NOT v_passages ? q.student_id::text) k) z
       WHERE z.page IS NOT NULL
       GROUP BY z.page
       ORDER BY pg_catalog.count(*) DESC, z.page DESC
       LIMIT 1) l ON true;

  PERFORM public.point_seance_envoyer(p_session_id, p_reponses, p_note, v_page);
  -- La page a été retirée : la reprise en salle ne garde pas l'ancienne. Elle revient à l'arrêt d'avant, ou au début ; une
  -- séance plus récente qui l'a fixée ne bouge pas.
  IF v_page IS NULL AND v_avant IS NOT NULL THEN
    UPDATE public.classe_position_reprise c
       SET page = coalesce(private.point_seance_page_depart(p_session_id), 1), presentee_le = pg_catalog.now()
     WHERE c.session_id = p_session_id;
  END IF;

  -- Un passage ou une remarque pour quelqu'un qui n'est pas au point (absent, autre classe) : tout est refusé.
  IF EXISTS (SELECT 1 FROM (SELECT k FROM pg_catalog.jsonb_object_keys(v_passages) k
                            UNION ALL SELECT k FROM pg_catalog.jsonb_object_keys(v_remarques) k) c
              WHERE NOT EXISTS (SELECT 1 FROM public.point_seance_eleves e
                                 WHERE e.session_id = p_session_id AND e.student_id::text = c.k)) THEN
    RAISE EXCEPTION 'point_seance_eleve_absent' USING errcode = '22023';
  END IF;

  FOR r IN SELECT x.key::uuid AS eleve, y.n::smallint AS rang, private.passage_lu(y.value) AS p
             FROM pg_catalog.jsonb_each(v_passages) x,
                  pg_catalog.jsonb_array_elements(x.value) WITH ORDINALITY AS y(value, n)
  LOOP
    INSERT INTO public.point_seance_passages AS q
      (session_id, student_id, rang, support, famille, edition, debut_ou, debut_rang, fin_ou, fin_rang, revision)
    VALUES (p_session_id, r.eleve, r.rang, (r.p).support, (r.p).famille, (r.p).edition,
            (r.p).debut_ou, (r.p).debut_rang, (r.p).fin_ou, (r.p).fin_rang, (r.p).revision)
    ON CONFLICT (session_id, student_id, rang) DO UPDATE
      SET support = EXCLUDED.support, famille = EXCLUDED.famille, edition = EXCLUDED.edition,
          debut_ou = EXCLUDED.debut_ou, debut_rang = EXCLUDED.debut_rang,
          fin_ou = EXCLUDED.fin_ou, fin_rang = EXCLUDED.fin_rang, revision = EXCLUDED.revision,
          actif = true, maj_le = pg_catalog.now();
  END LOOP;
  UPDATE public.point_seance_passages q SET actif = false, maj_le = pg_catalog.now()
    FROM pg_catalog.jsonb_each(v_passages) x
   WHERE q.session_id = p_session_id AND q.student_id::text = x.key AND q.actif
     AND q.rang > pg_catalog.jsonb_array_length(x.value);
  UPDATE public.point_seance_eleves e
     SET remarques = ARRAY(SELECT DISTINCT m FROM pg_catalog.jsonb_array_elements_text(x.value) m ORDER BY m),
         maj_le = pg_catalog.now()
    FROM pg_catalog.jsonb_each(v_remarques) x
   WHERE e.session_id = p_session_id AND e.student_id::text = x.key;

  -- Le journal du point vient d'écrire cet envoi : il reçoit son identifiant et ce que le cahier ajoute.
  UPDATE public.point_seance_journal j
     SET envoi_id = p_envoi, passages = v_passages, remarques = v_remarques
   WHERE j.id = (SELECT x.id FROM public.point_seance_journal x
                  WHERE x.session_id = p_session_id AND x.par = v_user AND x.envoi_id IS NULL
                    AND x.le = pg_catalog.now()
                  LIMIT 1);
  IF NOT FOUND THEN
    RAISE EXCEPTION 'CAHIER : envoi sans ligne de journal';
  END IF;
  RETURN public.cahier_lire(p_session_id);
END;
$function$;
COMMENT ON FUNCTION public.cahier_envoyer(uuid, uuid, jsonb, jsonb, jsonb, text, integer, boolean) IS
  'CAHIER : envoie le cahier d''une séance, ou le corrige pendant le délai : le point (point_seance_envoyer), les passages '
  'et les remarques, d''un seul tenant. Enseignant de la séance seul. Le même p_envoi rejoué ne s''écrit qu''une fois. Un '
  'passage vide ne bloque ni l''envoi ni la paie.';

DO $droits$
DECLARE
  v_f regprocedure;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'public.cahier_lire(uuid)',
    'public.cahier_envoyer(uuid,uuid,jsonb,jsonb,jsonb,text,integer,boolean)']::regprocedure[] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_f);
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM agent_ro', v_f);
    END IF;
  END LOOP;
END;
$droits$;
GRANT EXECUTE ON FUNCTION public.cahier_lire(uuid),
  public.cahier_envoyer(uuid, uuid, jsonb, jsonb, jsonb, text, integer, boolean) TO authenticated;
