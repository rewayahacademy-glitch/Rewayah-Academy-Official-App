-- Deux points de la relecture de la PR 1126 (24/12/2026).
--   1. Une demande individuelle dit aussi jusqu'a quand vaut le prix accorde que la famille a lu : un accord raccourci au meme
--      prix se relit, comme un prix qui change.
--   2. Un cours individuel ferme ne se dit plus « la classe est fermee » : ses seances annulees portent le code « cours_arrete »
--      (application, salle, cloche, courriel, telephone), et le rappel du premier cours dit qu'il s'agit d'un cours individuel.
-- Aucune donnee n'est ecrite.
DO $m$
DECLARE
  v record;
  v_def text;
  v_vue record;
  v_code constant text := 'CASE WHEN %s.format = ''individuel'' THEN ''cours_arrete'' ELSE ''classe_fermee'' END';
BEGIN
  FOR v IN SELECT * FROM (VALUES
    ('public.demander_cours_individuel(uuid,text,uuid,jsonb,jsonb)', '5210474aa03175efa8a5ac14f9fd9ed4',
     '               private.fac_mois_courant(), (private.fac_politique_au(private.fac_aujourdhui())).devise, v_prix)), ''null''::jsonb)) THEN',
     '               private.fac_mois_courant(), (private.fac_politique_au(private.fac_aujourdhui())).devise, v_prix)), ''null''::jsonb))
     -- Et jusqu''a quand il vaut.
     OR (p_lu ? ''prix_accorde_fin'' AND (public.app_role() = ''guardian'' OR v_sujet ->> ''type_public'' = ''adulte'')
         AND p_lu ->> ''prix_accorde_fin'' IS DISTINCT FROM (SELECT pg_catalog.to_char(b.mois_fin, ''YYYY-MM-DD'')
               FROM private.fac_bourse(p_eleve_id, private.fac_mois_courant()) b)) THEN'),
    ('private.seance_motif_annulation(uuid)', '9b7473e19866e5a5688f707bc292d289',
     'THEN ''classe_fermee''', 'THEN ' || pg_catalog.format(v_code, 'g')),
    ('public.salle_etat_attente(uuid)', 'b5f960a0ce04beedd0e1f18552f3d346',
     'v_code := ''classe_fermee'';', 'v_code := ' || pg_catalog.format(v_code, 'v_seance') || ';'),
    ('private.cy_rappel_premier_cours()', '9a04f3b0263d51a7c2165279bca329c1',
     '''classe'', x.classe, ''fuseau'', x.tz,',
     '''classe'', x.classe, ''fuseau'', x.tz,
           ''format'', (SELECT g.format FROM public.groupes g WHERE g.id = x.groupe_id AND g.format = ''individuel''),')
    ) y(f, empreinte, repere, neuf)
  LOOP
    IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v.f))
       IS DISTINCT FROM v.empreinte THEN
      RAISE EXCEPTION 'mots du cours individuel : % n''est pas la version attendue, rien n''est installe', v.f;
    END IF;
    v_def := pg_catalog.pg_get_functiondef(v.f::pg_catalog.regprocedure);
    IF pg_catalog.array_length(pg_catalog.string_to_array(v_def, v.repere), 1) <> 2 THEN
      RAISE EXCEPTION 'mots du cours individuel : repere introuvable dans %, rien n''est installe', v.f;
    END IF;
    v_def := pg_catalog.replace(v_def, v.repere, v.neuf);
    -- La salle lit la forme du cours avec la seance.
    IF v.f = 'public.salle_etat_attente(uuid)' THEN
      IF pg_catalog.array_length(pg_catalog.string_to_array(v_def, 'SELECT s.status, s.motif_annulation, g.nature_fermeture'), 1) <> 2 THEN
        RAISE EXCEPTION 'mots du cours individuel : lecture de la seance introuvable, rien n''est installe';
      END IF;
      v_def := pg_catalog.replace(v_def, 'SELECT s.status, s.motif_annulation, g.nature_fermeture',
                                  'SELECT s.status, s.motif_annulation, g.nature_fermeture, g.format');
    END IF;
    EXECUTE v_def;
  END LOOP;

  -- Les deux vues : memes colonnes, memes droits, meme barriere ; seul le code du motif change.
  FOR v_vue IN SELECT * FROM (VALUES
    ('public.mes_seances_v', '8ffea29c26d12a1ebcde871639c38c98', 'cl'),
    ('public.mes_seances_enseignant_v', '9a50f74763a7976756f77ac4202ceb69', 'g')) z(n, empreinte, alias)
  LOOP
    v_def := pg_catalog.pg_get_viewdef(v_vue.n::pg_catalog.regclass);
    IF pg_catalog.md5(v_def) <> v_vue.empreinte
       OR pg_catalog.array_length(pg_catalog.string_to_array(v_def, '''classe_fermee''::text'), 1) <> 2
       OR (SELECT c.reloptions FROM pg_catalog.pg_class c WHERE c.oid = v_vue.n::pg_catalog.regclass)
          IS DISTINCT FROM ARRAY['security_barrier=true'] THEN
      RAISE EXCEPTION 'mots du cours individuel : % n''est pas la version attendue, rien n''est installe', v_vue.n;
    END IF;
    EXECUTE 'CREATE OR REPLACE VIEW ' || v_vue.n || ' WITH (security_barrier = true) AS '
      || pg_catalog.replace(v_def, '''classe_fermee''::text', pg_catalog.format(v_code, v_vue.alias));
  END LOOP;
END
$m$;
