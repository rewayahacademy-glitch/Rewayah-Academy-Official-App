-- L'ABSENCE ANNONCEE, LA PART DE LA FAMILLE ET DE L'ELEVE (directeur, 01/01/2027 : « le systeme ne permet pas de noter cela »).
-- 20261226402200 le dit a l'enseignant et a la direction. Ici :
--   1. la famille (ou l'eleve adulte) recoit un avis quand une absence est notee, changee ou annulee. Une absence deja
--      passee n'en envoie aucun ;
--   2. sa carte lit « Absent, prevenu » avant le cours : public.mes_seances_v.absence_annoncee (derniere colonne) ;
--   3. apres « Corriger la seance », les avis faux (« en retard », « reportee ») sont ecartes, et ceux qui les avaient
--      recus lisent la verite : pas de cours, aucune nouvelle date a attendre.
-- Meme evenement que l'enseignant (eleve_absent_annonce), distingue par params.portee : foyer ou soi. Le prenom ne se lit
-- que dans l'application, jamais dans le push. Le motif n'est jamais transmis.
-- Aucun effacement, aucune contrainte reecrite, aucune donnee ecrite par l'installation. Rejouable, sans BEGIN ni COMMIT.
-- Apres 20261226402200. Scenario : supabase/tests/scenarios_absence_famille.sql.
SET LOCAL lock_timeout = '5s';

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.absence_eleve_couvre(uuid,timestamptz)') IS NULL
     OR pg_catalog.to_regprocedure('public.corriger_seance_eleve_absent(uuid,text,uuid)') IS NULL THEN
    RAISE EXCEPTION 'ABSENCE-FAMILLE : installer 20261226402200 d''abord';
  END IF;
END
$preflight$;

-- 1. A qui le dire : les responsables du foyer, et l'eleve quand il gere lui-meme son compte.
CREATE OR REPLACE FUNCTION private.absence_eleve_lecteurs(p_eleve uuid)
RETURNS TABLE(id uuid, portee text, destination text) LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT p.id, 'foyer', '/tuteur'
    FROM public.profiles e JOIN public.profiles p ON p.household_id = e.household_id
   WHERE e.id = p_eleve AND p.role = 'guardian' AND p.id <> e.id AND p.deleted_at IS NULL
     AND p.account_status IN ('active', 'provisional_active')
  UNION ALL
  SELECT e.id, 'soi', CASE WHEN e.role = 'guardian' THEN '/tuteur' ELSE '/eleve' END
    FROM public.profiles e
   WHERE e.id = p_eleve AND e.deleted_at IS NULL AND e.account_status IN ('active', 'provisional_active')
     AND (e.role = 'guardian' OR EXISTS (SELECT 1 FROM public.student_profiles sp
                                          WHERE sp.profile_id = e.id AND sp.student_type = 'autonomous'));
$$;

-- 2. L'avis, des que l'absence est ecrite : tout geste qui la touche passe ici. Un avis manque n'annule pas le geste.
CREATE OR REPLACE FUNCTION private.absence_eleve_dire_famille()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_geste text := CASE WHEN TG_OP = 'INSERT' THEN 'notee' WHEN NEW.annulee_le IS NOT NULL THEN 'annulee' ELSE 'changee' END;
  v_p record;
BEGIN
  IF TG_OP = 'UPDATE' AND NEW.du = OLD.du AND NEW.au = OLD.au AND NEW.annulee_le IS NOT DISTINCT FROM OLD.annulee_le THEN
    RETURN NULL;  -- le motif seul : lu par la direction
  END IF;
  -- Une absence passee ne change plus rien pour la famille ; la correction d'une seance a son propre avis.
  IF NEW.origine = 'correction'
     OR greatest(NEW.fin_le, CASE WHEN TG_OP = 'UPDATE' THEN OLD.fin_le END) <= pg_catalog.now() THEN
    RETURN NULL;
  END IF;
  FOR v_p IN SELECT l.* FROM private.absence_eleve_lecteurs(NEW.eleve_id) l LOOP
    PERFORM private.push1_ajouter(v_p.id, 'eleve_absent_annonce',
      pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
        'portee', v_p.portee, 'geste', v_geste, 'du', NEW.du, 'au', NEW.au,
        'eleve', (SELECT nullif(pg_catalog.btrim(p.first_name), '') FROM public.profiles p WHERE p.id = NEW.eleve_id))),
      v_p.destination,
      'absence_famille:' || v_geste || ':' || NEW.id::text || ':' || extract(epoch FROM pg_catalog.clock_timestamp())::text);
  END LOOP;
  RETURN NULL;
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'ABSENCE-FAMILLE : famille non prevenue pour l''absence % (%)', NEW.id, SQLERRM;
  RETURN NULL;
END;
$$;
CREATE OR REPLACE TRIGGER absences_eleve_dire_famille AFTER INSERT OR UPDATE ON public.absences_eleve
  FOR EACH ROW EXECUTE FUNCTION private.absence_eleve_dire_famille();

-- 3. La seance corrigee : ce qui etait faux disparait ; ceux qui l'avaient lu recoivent la verite.
CREATE OR REPLACE FUNCTION private.absence_eleve_corriger_avis(p_seance uuid, p_eleves uuid[])
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_ont_lu uuid[];
  v_s public.sessions;
  v_f text;
  v_p record;
  v_n integer := 0;
BEGIN
  SELECT s.* INTO v_s FROM public.sessions s WHERE s.id = p_seance;
  WITH faux AS (
    UPDATE public.notifications n SET ecartee_le = pg_catalog.now()
     WHERE n.params ->> 'session_id' = p_seance::text AND n.ecartee_le IS NULL
       AND n.evenement IN ('titulaire_en_retard', 'seance_reportee', 'seance_reportee_sans_date', 'seance_reportee_direction',
                           'remplacement_avertissement', 'remplacement_personne_en_salle')
    RETURNING n.destinataire
  ) SELECT coalesce(pg_catalog.array_agg(DISTINCT f.destinataire), '{}'::uuid[]) INTO v_ont_lu FROM faux f;
  FOR v_p IN
    SELECT DISTINCT ON (l.id) l.id, l.portee, l.destination, e.eleve,
           pg_catalog.count(*) OVER (PARTITION BY l.id) AS eleves
      FROM pg_catalog.unnest(p_eleves) AS e(eleve) CROSS JOIN LATERAL private.absence_eleve_lecteurs(e.eleve) l
     WHERE l.id = ANY (v_ont_lu)
     ORDER BY l.id, e.eleve
  LOOP
    v_f := private.absence_eleve_fuseau(v_p.eleve);
    v_n := v_n + coalesce(private.push1_ajouter(v_p.id, 'eleve_absent_annonce',
      pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
        'portee', v_p.portee, 'geste', 'corrigee', 'session_id', p_seance, 'groupe_id', v_s.groupe_id,
        'eleve', CASE WHEN v_p.eleves = 1 THEN
          (SELECT nullif(pg_catalog.btrim(p.first_name), '') FROM public.profiles p WHERE p.id = v_p.eleve) END,
        'debut_local', pg_catalog.to_char(v_s.started_at AT TIME ZONE v_f, 'YYYY-MM-DD"T"HH24:MI:SS'), 'fuseau', v_f)),
      v_p.destination, 'absence_famille:corrigee:' || p_seance::text), 0);
  END LOOP;
  RETURN v_n;
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'ABSENCE-FAMILLE : avis non corriges pour la seance % (%)', p_seance, SQLERRM;
  RETURN 0;
END;
$$;
SELECT private.lot1_inserer('public.corriger_seance_eleve_absent(uuid,text,uuid)'::regprocedure,
  '  PERFORM private.absence_eleve_avis(p_seance, CASE', '  PERFORM private.absence_eleve_corriger_avis(p_seance, v_eleves);
  PERFORM private.absence_eleve_avis(p_seance, CASE');

-- 4. La carte : l'absence de l'eleve se lit sur la seance (et tombe s'il est venu quand meme).
CREATE OR REPLACE FUNCTION private.absence_eleve_sur_seance(p_eleve uuid, p_seance uuid, p_debut timestamptz)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT private.absence_eleve_couvre(p_eleve, p_debut)
     AND NOT EXISTS (SELECT 1 FROM public.session_events e
                      WHERE e.session_id = p_seance AND e.profile_id = p_eleve AND e.event_type = 'joined');
$$;

DO $droits$
DECLARE
  f text;
BEGIN
  FOREACH f IN ARRAY ARRAY['private.absence_eleve_lecteurs(uuid)', 'private.absence_eleve_dire_famille()',
    'private.absence_eleve_corriger_avis(uuid,uuid[])', 'private.absence_eleve_sur_seance(uuid,uuid,timestamptz)'] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', f);
  END LOOP;
  -- La vue l'appelle au nom de celui qui lit ; le schema « private » lui reste ferme.
  GRANT EXECUTE ON FUNCTION private.absence_eleve_sur_seance(uuid, uuid, timestamptz) TO authenticated, service_role;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = 'agent_ro') THEN
    GRANT EXECUTE ON FUNCTION private.absence_eleve_sur_seance(uuid, uuid, timestamptz) TO agent_ro;
  END IF;
END
$droits$;

DO $vue$
DECLARE
  v_def text := pg_catalog.pg_get_viewdef('public.mes_seances_v'::pg_catalog.regclass);
  v_ancre text := 'END\) AS remplacant_titre\s+FROM ';
BEGIN
  IF pg_catalog.strpos(v_def, 'AS absence_annoncee') > 0 THEN
    RETURN;
  END IF;
  IF (SELECT pg_catalog.count(*) FROM pg_catalog.regexp_matches(v_def, v_ancre, 'g')) <> 1
     OR (SELECT c.reloptions FROM pg_catalog.pg_class c WHERE c.oid = 'public.mes_seances_v'::pg_catalog.regclass)
        IS DISTINCT FROM ARRAY['security_barrier=true'] THEN
    RAISE EXCEPTION 'ABSENCE-FAMILLE : public.mes_seances_v n''est pas la vue attendue, rien n''est installe';
  END IF;
  PERFORM pg_catalog.set_config('search_path', 'public', true);
  EXECUTE 'CREATE OR REPLACE VIEW public.mes_seances_v WITH (security_barrier = true) AS '
    || pg_catalog.regexp_replace(v_def, v_ancre, 'END) AS remplacant_titre,
    private.absence_eleve_sur_seance(eleve.id, s.id, s.started_at) AS absence_annoncee
   FROM ');
END
$vue$;
