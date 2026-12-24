-- Le choix du cours (en classe, ou individuel) se lit : au dossier de l'eleve, dans la liste des eleves et dans Arrivees ; la
-- famille qui n'a pas encore choisi est vue comme telle, au lieu d'etre comptee « en classe ».
-- Question du directeur du 24/12/2026 : une personne inscrite sans ce choix ne se distinguait de personne, et la direction ne
-- le lisait nulle part. Quatre lectures gagnent une cle, rien d'autre ne change ; aucune donnee n'est ecrite.
DO $garde$
DECLARE
  v record;
BEGIN
  IF pg_catalog.to_regprocedure('private.choix_cours(uuid)') IS NOT NULL THEN
    RAISE EXCEPTION 'choix du cours lu : deja installe, rien n''est refait';
  END IF;
  FOR v IN SELECT * FROM (VALUES
    ('public.formats_cours_foyer()', '9000ab6024312334788240b8749bf71f'),
    ('public.dossier_eleve(uuid)', 'f1a7dd074eba7e23ec21067619d6deb8'),
    ('public.lister_eleves(text,text,jsonb,text,text,integer)', '4ec3da7c8bdd12c7916d0e126d37ac68'),
    ('public.lister_arrivees(text,text,jsonb,text,integer)', 'e37850528046d3d1595bf5ffd05a529e')) x(f, m)
  LOOP
    IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v.f))
       IS DISTINCT FROM v.m THEN
      RAISE EXCEPTION 'choix du cours lu : % n''est pas la version attendue, rien n''est installe', v.f;
    END IF;
  END LOOP;
END
$garde$;

CREATE FUNCTION private.choix_cours(p_eleve uuid)
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(
    (SELECT sp.format_souhaite FROM public.student_profiles sp WHERE sp.profile_id = p_eleve AND sp.deleted_at IS NULL),
    (SELECT a.format_souhaite FROM public.candidature_apprenants a WHERE a.profil_eleve_id = p_eleve),
    (SELECT a.format_souhaite FROM public.candidatures c
       JOIN public.candidature_apprenants a ON a.candidature_id = c.id AND a.est_titulaire
      WHERE c.profile_id = p_eleve AND a.format_souhaite IS NOT NULL
      ORDER BY a.cree_le DESC, a.id LIMIT 1),
    -- Une demande vivante dit deja le choix.
    (SELECT d.format FROM public.demandes_horaires_famille d
      WHERE d.eleve_id = p_eleve AND d.etat IN ('envoyee', 'classe_validee', 'enseignant_affecte')),
    -- Deja dans une classe : il n'y a plus de choix a attendre.
    CASE WHEN EXISTS (SELECT 1 FROM public.groupe_membres m
                        JOIN public.groupes g ON g.id = m.groupe_id AND g.ended_at IS NULL
                       WHERE m.student_id = p_eleve AND m.left_at IS NULL) THEN 'place' END,
    'aucun');
$function$;
REVOKE ALL ON FUNCTION private.choix_cours(uuid) FROM PUBLIC, anon, authenticated;
COMMENT ON FUNCTION private.choix_cours(uuid) IS
  'Le choix du cours d''un eleve : classe, individuel, place (deja dans une classe, sans choix ecrit) ou aucun (pas encore choisi).';

DO $patch$
DECLARE
  v record;
  v_def text;
BEGIN
  FOR v IN SELECT * FROM (VALUES
    ('public.formats_cours_foyer()',
     '             ''demande'', CASE WHEN d.id IS NULL THEN NULL ELSE',
     '             ''a_choisi'', private.choix_cours(p.id) <> ''aucun'','),
    ('public.dossier_eleve(uuid)',
     '    ''sousPhase'', NULL,',
     '    ''choixCours'', private.choix_cours(p_eleve),'),
    ('public.lister_eleves(text,text,jsonb,text,text,integer)',
     '               ''sousPhase'', NULL,',
     '               ''choixCours'', private.choix_cours(x.id),'),
    ('public.lister_arrivees(text,text,jsonb,text,integer)',
     '                          ''langueSecours'', ap.langue_secours,',
     '                          ''choixCours'', coalesce(CASE WHEN ap.profil_eleve_id IS NOT NULL THEN private.choix_cours(ap.profil_eleve_id)
                                                        WHEN ap.est_titulaire THEN private.choix_cours(x.tit_id) END,
                                                   ap.format_souhaite, ''aucun''),')) y(f, repere, ajout)
  LOOP
    v_def := pg_catalog.pg_get_functiondef(v.f::pg_catalog.regprocedure);
    IF pg_catalog.array_length(pg_catalog.string_to_array(v_def, v.repere), 1) <> 2 THEN
      RAISE EXCEPTION 'choix du cours lu : repere introuvable dans %, rien n''est installe', v.f;
    END IF;
    EXECUTE pg_catalog.replace(v_def, v.repere, v.ajout || pg_catalog.chr(10) || v.repere);
  END LOOP;
END
$patch$;
