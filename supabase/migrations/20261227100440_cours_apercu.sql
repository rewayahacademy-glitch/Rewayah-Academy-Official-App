-- CLASSES « EN CE MOMENT », 5 : ce que l'apercu d'un cours montre (maquettes 2 et 4).
-- Plan : docs/current/CLASSES-EN-CE-MOMENT-2027-01-02.md. Apres 20261227100410 et 100420.
--
--   * chaque eleve : sa famille (pour « Ecrire a la famille »), son age et le fuseau de sa famille ;
--   * faits : ce qui s'est passe pendant ce cours, vingt au plus, le plus recent d'abord. Rendu seulement quand UN cours est
--     demande : la lecture de tous les cours ne change pas de poids.
-- Meme porte : la direction seule.

SELECT private.lot1_inserer('private.cours_en_direct_json(uuid,timestamp with time zone)'::regprocedure,
  '''motif'', q.motif, ''prevenu'', q.prevenu) ORDER BY q.rang, q.nom), ''[]''::jsonb),',
  '''motif'', q.motif, ''prevenu'', q.prevenu, ''age'', q.age, ''fuseau'', q.fuseau, ''foyer'', q.foyer)
           ORDER BY q.rang, q.nom), ''[]''::jsonb),');
SELECT private.lot1_inserer('private.cours_en_direct_json(uuid,timestamp with time zone)'::regprocedure,
  'SELECT p.id, private.cours_nom(p.id) AS nom, nullif(pg_catalog.btrim(p.first_name), '''') AS prenom, p.gender AS genre,',
  'SELECT p.id, private.cours_nom(p.id) AS nom, nullif(pg_catalog.btrim(p.first_name), '''') AS prenom, p.gender AS genre,
             (SELECT CASE WHEN sp.annee_naissance IS NOT NULL
                          THEN pg_catalog.date_part(''year'', p_maintenant)::integer - sp.annee_naissance END
                FROM public.student_profiles sp WHERE sp.profile_id = p.id) AS age,
             (SELECT h.timezone FROM public.households h WHERE h.id = p.household_id) AS fuseau,
             CASE WHEN p.household_id IS NOT NULL THEN pg_catalog.jsonb_build_object(''id'', p.household_id, ''nom'', coalesce((
               SELECT private.cours_nom(h.primary_guardian_id) FROM public.households h WHERE h.id = p.household_id),
               private.cours_nom(p.id))) END AS foyer,');

CREATE FUNCTION private.cours_faits(p_session uuid) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO '' SET jit TO off AS $f$
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('quand', x.quand, 'nature', x.nature, 'nom', x.nom)
           ORDER BY x.quand DESC, x.nature, x.nom), '[]'::jsonb)
    FROM (
      SELECT y.quand, y.nature, y.nom FROM (
        SELECT DISTINCT e.server_ts AS quand, CASE e.event_type WHEN 'joined' THEN 'entree' ELSE 'sortie' END AS nature,
               coalesce(nullif(pg_catalog.btrim(p.first_name), ''), private.cours_nom(p.id), '') AS nom
          FROM public.session_events e JOIN public.profiles p ON p.id = e.profile_id AND p.role IN ('teacher', 'student')
         WHERE e.session_id = p_session AND e.event_type IN ('joined', 'left')
        UNION ALL
        SELECT r.cree_le, CASE r.evenement WHEN 'absence_declaree' THEN 'recherche' ELSE 'nomme' END,
               coalesce(nullif(pg_catalog.btrim(p.first_name), ''), private.cours_nom(p.id), '')
          FROM public.remplacements_seance r LEFT JOIN public.profiles p ON p.id = r.enseignant_remplacant_id
         WHERE r.session_id = p_session
        UNION ALL
        SELECT pa.cree_le, 'recherche', '' FROM public.remplacements_preparation pa
         WHERE pa.session_id = p_session AND pa.evenement = 'pre_alerte') y
       ORDER BY y.quand DESC LIMIT 20) x;
$f$;
REVOKE ALL ON FUNCTION private.cours_faits(uuid) FROM PUBLIC, anon, authenticated, service_role;

SELECT private.lot1_inserer('public.cours_en_ce_moment(uuid,uuid)'::regprocedure,
  'THEN pg_catalog.jsonb_build_object(''salles'', c.salles, ''depuis'', c.depuis) END)',
  'THEN pg_catalog.jsonb_build_object(''salles'', c.salles, ''depuis'', c.depuis) END)
               || CASE WHEN p_session IS NULL THEN ''{}''::jsonb
                       ELSE pg_catalog.jsonb_build_object(''faits'', private.cours_faits(x.id)) END');

-- La liste des enseignants nomme une personne par son dossier : chaque cours le porte, pour qu'une seule lecture dise qui
-- est en classe devant tous les noms.
SELECT private.lot1_inserer('private.cours_en_direct_json(uuid,timestamp with time zone)'::regprocedure,
  '''moi'', v_tient = auth.uid()),
    ''titulaire'', pg_catalog.jsonb_build_object(''id'', v_s.teacher_id,',
  '''moi'', v_tient = auth.uid(),
      ''dossier'', (SELECT k.id FROM public.candidatures k WHERE k.profile_id = v_tient AND k.type_code = ''enseignant'')),
    ''titulaire'', pg_catalog.jsonb_build_object(''id'', v_s.teacher_id,
      ''dossier'', (SELECT k.id FROM public.candidatures k WHERE k.profile_id = v_s.teacher_id AND k.type_code = ''enseignant''),');
