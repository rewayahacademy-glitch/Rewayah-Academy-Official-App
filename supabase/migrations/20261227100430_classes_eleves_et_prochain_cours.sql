-- CLASSES « EN CE MOMENT », 4 sur 4 : chaque ligne de classe porte ses eleves et son prochain cours.
-- Plan : docs/current/CLASSES-EN-CE-MOMENT-2027-01-02.md, partie 1.
--
-- private.cl_lignes_json est lue par public.lister_classes et par public.dossier_classe, fermees a qui n'a pas la capacite
-- « classes.voir ». Rien n'est retire de ces lignes. Un prenom d'eleve ne sort que pour
-- qui a aussi « eleves.voir », et jamais pour un agent a qui les noms sont masques (la regle de dossier_classe).
--   eleves : six au plus, le premier arrive d'abord ; effectif dit combien ils sont en tout.
--   prochainCours : celui qui se tient, sinon le suivant ; jamais un cours reporte ni un jour de fermeture.

DO $avant$
BEGIN
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
       WHERE p.oid = pg_catalog.to_regprocedure('private.cl_lignes_json(uuid[],date,boolean)'))
     IS DISTINCT FROM '175cc6a71caea6bfd9f827b3b2eeabf5' THEN
    RAISE EXCEPTION 'cl_lignes_json a change depuis l''ecriture de cette migration : rien n''est remplace';
  END IF;
END $avant$;

SELECT private.lot1_inserer('private.cl_lignes_json(uuid[],date,boolean)'::regprocedure,
  '''creeLe'', e.created_at,',
  '''eleves'', coalesce((
             SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                      ''id'', q.id, ''prenom'', 
                        CASE WHEN p_masque OR NOT (SELECT coalesce(private.a_capacite(''eleves.voir''), false)) THEN NULL ELSE q.prenom END) ORDER BY q.joined_at, q.id)
               FROM (SELECT p.id, nullif(pg_catalog.btrim(p.first_name), '''') AS prenom, m.joined_at
                       FROM public.groupe_membres m
                       JOIN public.profiles p ON p.id = m.student_id AND p.deleted_at IS NULL
                      WHERE m.groupe_id = e.id AND m.left_at IS NULL
                      ORDER BY m.joined_at, p.id LIMIT 6) q), ''[]''::jsonb),
           ''prochainCours'', (
             SELECT pg_catalog.jsonb_build_object(''id'', s.id, ''debut'', s.started_at, ''fin'', s.ended_at)
               FROM public.sessions s
              WHERE s.groupe_id = e.id AND s.deleted_at IS NULL AND s.status IN (''planned'', ''preflight'', ''in_progress'')
                AND s.ended_at > pg_catalog.now()
                AND NOT private.session_en_fermeture(s.started_at, s.groupe_id)
                AND NOT EXISTS (SELECT 1 FROM public.seances_reportees r WHERE r.session_id = s.id)
              ORDER BY s.started_at, s.id LIMIT 1),
           ''creeLe'', e.created_at,');
