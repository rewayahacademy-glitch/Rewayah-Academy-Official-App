-- CAHIER-PAR-ELEVE, étape 2 (maquette validée par le directeur le 25/12/2026) : la leçon chez l'élève et sa famille.
--   1. « J'ai révisé » : l'élève le dit d'un toucher, sa famille lit « a révisé aujourd'hui ». Pour un cours manqué, « J'ai
--      rattrapé ce cours », dit par l'élève ou par sa famille. Une ligne par élève, par séance et par jour. Le geste
--      s'annule (contrat du 13/12/2026) : la ligne reste, son état change.
--   2. lecon_du_jour rend aussi `revisee_le`, tant que la leçon est celle qu'il a vue : corrigée depuis, elle est à revoir.
--   3. l'avis « la leçon est prête » : au premier envoi du point, à l'élève et à la famille d'un mineur, sur l'avis de fin de
--      séance qui existe déjà (un seul par personne et par séance). COUPÉ tant que app_config `cahier.avis_famille` n'est
--      pas `true` : rien ne part vers les familles sans le directeur. Une panne de l'avis ne retient jamais le point.
--   4. seance_eleves_a_savoir : le nom de la sourate de la page de reprise suit la page affichée (399805).
--   5. l'avis de fin de séance de l'enseignant dit `sans_point` quand aucun élève n'était présent assez longtemps : le
--      serveur refuserait le point, l'avis ne le réclame pas.
-- Prérequis : 20261226399840. Rejouable. Aucune ligne existante ne change. Scénario : scenarios_cahier_par_eleve.sql (14 à 16).

CREATE TABLE IF NOT EXISTS public.lecon_revisions (
  session_id uuid NOT NULL REFERENCES public.sessions(id),
  student_id uuid NOT NULL REFERENCES public.profiles(id),
  jour       date NOT NULL,
  par        uuid NOT NULL REFERENCES public.profiles(id),
  le         timestamptz NOT NULL DEFAULT pg_catalog.now(),
  lecon      jsonb NOT NULL,
  annulee_le timestamptz,
  PRIMARY KEY (session_id, student_id, jour)
);
CREATE INDEX IF NOT EXISTS lecon_revisions_eleve ON public.lecon_revisions (student_id);
CREATE INDEX IF NOT EXISTS lecon_revisions_par ON public.lecon_revisions (par);
COMMENT ON TABLE public.lecon_revisions IS
  'CAHIER : les jours où un élève a dit avoir révisé (ou rattrapé) la leçon d''une séance. lecon : ce qu''il avait sous les '
  'yeux. annulee_le : il est revenu sur son geste. Aucun accès direct.';
ALTER TABLE public.lecon_revisions ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.lecon_revisions FROM PUBLIC, anon, authenticated, service_role;

-- Quand il l'a dit, pour la leçon telle qu'elle est maintenant. Une leçon corrigée, ou la carte d'un absent ajoutée après
-- coup : la date d'avant parlait d'autre chose.
CREATE OR REPLACE FUNCTION private.lecon_revisee_le(p_session uuid, p_eleve uuid, p_a_rattraper boolean, p_passages jsonb)
RETURNS timestamptz
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT v.le FROM public.lecon_revisions v
   WHERE v.session_id = p_session AND v.student_id = p_eleve AND v.annulee_le IS NULL
     AND v.lecon = pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object('a_rattraper', p_a_rattraper, 'passages', p_passages))
   ORDER BY v.le DESC LIMIT 1;
$function$;
COMMENT ON FUNCTION private.lecon_revisee_le(uuid, uuid, boolean, jsonb) IS
  'CAHIER : la dernière fois que l''élève a dit avoir révisé cette leçon, telle qu''elle est maintenant.';
ALTER FUNCTION private.lecon_revisee_le(uuid, uuid, boolean, jsonb) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.lecon_revisee_le(uuid, uuid, boolean, jsonb) FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.lecon_revisee(p_session_id uuid, p_eleve_id uuid, p_revisee boolean DEFAULT true)
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  -- La même règle que la lecture ; l'académie lit, elle ne le dit pas à la place de l'élève.
  v_lecteur text := private.historique_lecteur(p_eleve_id);
  v_lecon jsonb;
  v_vue jsonb;
BEGIN
  IF v_lecteur IS NULL OR v_lecteur = 'academie' THEN
    RAISE EXCEPTION 'lecon refusee' USING errcode = '42501';
  END IF;
  v_lecon := public.lecon_du_jour(p_eleve_id);
  -- Une leçon plus récente est arrivée entre-temps : la personne la relit, rien ne s'écrit.
  IF v_lecon ->> 'session_id' IS DISTINCT FROM p_session_id::text THEN
    RETURN v_lecon;
  END IF;
  -- La famille ne dit que le cours rattrapé ; la révision, c'est l'élève.
  IF p_eleve_id IS DISTINCT FROM v_user AND NOT (v_lecon ->> 'a_rattraper')::boolean THEN
    RAISE EXCEPTION 'lecon refusee' USING errcode = '42501';
  END IF;
  v_vue := pg_catalog.jsonb_build_object('a_rattraper', v_lecon -> 'a_rattraper', 'passages', v_lecon -> 'passages');
  IF coalesce(p_revisee, true) THEN
    INSERT INTO public.lecon_revisions AS r (session_id, student_id, jour, par, lecon)
    SELECT p_session_id, p_eleve_id, (pg_catalog.now() AT TIME ZONE coalesce(h.timezone, 'UTC'))::date, v_user, v_vue
      FROM public.profiles p LEFT JOIN public.households h ON h.id = p.household_id
     WHERE p.id = p_eleve_id
    ON CONFLICT (session_id, student_id, jour) DO UPDATE
      SET par = EXCLUDED.par, le = EXCLUDED.le, lecon = EXCLUDED.lecon, annulee_le = NULL;
  ELSE
    -- Le dernier jour dit, et lui seul : une révision d'un autre jour reste vraie.
    UPDATE public.lecon_revisions r SET annulee_le = pg_catalog.now()
     WHERE r.session_id = p_session_id AND r.student_id = p_eleve_id AND r.annulee_le IS NULL AND r.lecon = v_vue
       AND r.le = (v_lecon ->> 'revisee_le')::timestamptz;
  END IF;
  RETURN public.lecon_du_jour(p_eleve_id);
END;
$function$;
COMMENT ON FUNCTION public.lecon_revisee(uuid, uuid, boolean) IS
  'CAHIER : l''élève dit qu''il a révisé sa dernière leçon ; lui ou sa famille, qu''un cours manqué est rattrapé. '
  'p_revisee faux : il revient sur ce qu''il a dit. Rend la leçon relue.';
ALTER FUNCTION public.lecon_revisee(uuid, uuid, boolean) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.lecon_revisee(uuid, uuid, boolean) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.lecon_revisee(uuid, uuid, boolean) TO authenticated;

CREATE OR REPLACE FUNCTION private.avis_lecon_prete(p_session uuid)
RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_n integer;
BEGIN
  IF (SELECT c.value FROM public.app_config c WHERE c.key = 'cahier.avis_famille') IS DISTINCT FROM 'true'::jsonb THEN
    RETURN 0;
  END IF;
  WITH eleves AS (
    -- Sa leçon à lui, sinon celle de la classe : la même règle que lecon_du_jour.
    SELECT sp.profile_id AS eleve, private.passages_eleve(p_session, sp.profile_id) = '[]'::jsonb AS sans,
           e.student_id IS NOT NULL AND e.ajoute IS NULL AS present
      FROM public.session_participants sp
      LEFT JOIN public.point_seance_eleves e ON e.session_id = p_session AND e.student_id = sp.profile_id
     WHERE sp.session_id = p_session AND sp.role = 'student' AND sp.deleted_at IS NULL
  ),
  lecons AS (
    SELECT DISTINCT x.eleve, CASE WHEN x.sans THEN 'a_rattraper' ELSE 'prete' END AS lecon
      FROM eleves x
     WHERE NOT x.sans OR (NOT x.present AND private.passage_classe(p_session) IS NOT NULL)
  ),
  personnes AS (
    SELECT p.id AS destinataire, p.household_id AS foyer, 'soi'::text AS portee, h.timezone AS fuseau, l.eleve, l.lecon,
           1 AS rang
      FROM lecons l
      JOIN public.profiles p ON p.id = l.eleve AND p.deleted_at IS NULL
      LEFT JOIN public.households h ON h.id = p.household_id
    UNION ALL
    SELECT tu.id, p.household_id, 'foyer', h.timezone, l.eleve, l.lecon, 2
      FROM lecons l
      JOIN public.profiles p ON p.id = l.eleve AND p.deleted_at IS NULL
      JOIN public.households h ON h.id = p.household_id AND h.deleted_at IS NULL
      JOIN public.profiles tu ON tu.deleted_at IS NULL AND tu.role = 'guardian'
                             AND (tu.id = h.primary_guardian_id OR tu.household_id = h.id)
     WHERE tu.id <> l.eleve AND private.com_est_mineur(l.eleve)
  )
  INSERT INTO public.notifications (destinataire, foyer_id, evenement, params, destination)
  SELECT DISTINCT ON (d.destinataire) d.destinataire, d.foyer, 'seance_terminee',
         pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
           'groupe_id', g.id, 'session_id', p_session, 'portee', d.portee, 'classe', g.libelle, 'lecon', d.lecon,
           'debut_local', pg_catalog.to_char(s.started_at AT TIME ZONE coalesce(d.fuseau, g.timezone_iana, 'UTC'),
                                             'YYYY-MM-DD"T"HH24:MI:SS'))),
         CASE d.portee WHEN 'soi' THEN '/eleve' ELSE '/tuteur' END
    FROM personnes d
    JOIN public.sessions s ON s.id = p_session
    JOIN public.groupes g ON g.id = s.groupe_id
   ORDER BY d.destinataire, d.rang, d.lecon DESC, d.eleve
  ON CONFLICT (destinataire, (params ->> 'session_id')) WHERE evenement = 'seance_terminee' DO NOTHING;
  GET DIAGNOSTICS v_n = ROW_COUNT;
  RETURN v_n;
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'CAHIER : avis de la leçon non envoyé (%)', SQLERRM;
  RETURN 0;
END;
$function$;
COMMENT ON FUNCTION private.avis_lecon_prete(uuid) IS
  'CAHIER : « la leçon est prête », à l''élève et à la famille d''un mineur, une fois par séance. Coupé sans app_config '
  'cahier.avis_famille = true.';
ALTER FUNCTION private.avis_lecon_prete(uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.avis_lecon_prete(uuid) FROM PUBLIC, anon, authenticated, service_role;

INSERT INTO public.app_config (key, value) VALUES ('cahier.avis_famille', 'false'::jsonb) ON CONFLICT (key) DO NOTHING;

DO $retouches$
DECLARE
  r record;
  v_def text;
  v_com text;
BEGIN
  FOR r IN SELECT x.nom::regprocedure AS f, x.fait, x.ancre, x.neuf FROM (VALUES
    ('public.lecon_du_jour(uuid)', 'lecon_revisee_le',
     $a$             'debut', s.started_at,
$a$,
     $n$             'debut', s.started_at,
             'revisee_le', private.lecon_revisee_le(s.id, p_eleve_id, NOT c.a_lui,
                             CASE WHEN c.a_lui THEN private.passages_eleve(s.id, p_eleve_id)
                                  ELSE pg_catalog.jsonb_build_array(private.passage_classe(s.id)) END),
$n$),
    ('public.cahier_envoyer(uuid,uuid,jsonb,jsonb,jsonb,text,integer,boolean)', 'avis_lecon_prete',
     $a$    RAISE EXCEPTION 'CAHIER : envoi sans ligne de journal';
  END IF;
$a$,
     $n$    RAISE EXCEPTION 'CAHIER : envoi sans ligne de journal';
  END IF;
  PERFORM private.avis_lecon_prete(p_session_id);
$n$),
    ('public.seance_eleves_a_savoir(uuid)', 'coran_premier_verset',
     $a$          SELECT v.sourate_numero FROM public.verset v JOIN public.mushaf m ON m.id = v.mushaf_id
           WHERE m.code = 'madina-hafs-604' AND v.page_numero = c.page
           ORDER BY v.sourate_numero, v.id LIMIT 1) d ON true
$a$,
     $n$          SELECT (private.coran_premier_verset(c.page) ->> 'ou')::integer AS sourate_numero) d ON true
$n$),
    ('private.avis_seance_terminee_enseignant(uuid)', 'sans_point',
     $a$           'presents', private.pai_eleves_presents(p_session),
$a$,
     $n$           'presents', private.pai_eleves_presents(p_session),
           'sans_point', CASE WHEN NOT EXISTS (SELECT 1 FROM private.point_seance_presents(p_session)) THEN true END,
$n$)) AS x(nom, fait, ancre, neuf)
  LOOP
    v_def := pg_catalog.pg_get_functiondef(r.f);
    CONTINUE WHEN pg_catalog.strpos(v_def, r.fait) > 0;
    IF pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, r.ancre, '')) <> pg_catalog.length(r.ancre) THEN
      RAISE EXCEPTION 'CAHIER : ancre absente ou répétée dans %', r.f;
    END IF;
    EXECUTE pg_catalog.replace(v_def, r.ancre, r.neuf);
    v_com := pg_catalog.obj_description(r.f, 'pg_proc');
    IF v_com LIKE '%md5_functiondef=%' THEN
      EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', r.f, pg_catalog.regexp_replace(v_com,
        'md5_functiondef=[0-9A-Za-z_]+',
        'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(r.f))));
    END IF;
  END LOOP;
END;
$retouches$;
