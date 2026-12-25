-- Suite de 20261226395000 (directeur, 25/12/2026 : l'application ne fixe jamais une date seule), decision du pilote du
-- meme jour : le resume du jour de la direction compte TOUTES les seances reportees sans nouvelle date des classes
-- ouvertes, avant comme apres l'echeance, et celles d'avant le 18/12 qui n'ont pas d'echeance. Il dit alors le meme nombre
-- que le planning, pour les classes ouvertes. Une variable devenue sans usage part, les notes des colonnes disent la regle.
-- Aucune donnee n'est ecrite, rien ne touche l'argent.
DO $m$
DECLARE
  v record;
  v_def text;
BEGIN
  FOR v IN SELECT * FROM (VALUES
    ('private.remplacement_auto_passer(timestamp with time zone)', 'b7d1da0b4b83014a70dd61409aba7888', 1,
$a$  v_date timestamptz;
$a$, ''),
    ('private.dir3_resume_passer(timestamp with time zone)', 'c91525255e8e3dab05e97ac40a301933', 2,
$a$  -- Les seances reportees, echeance passee, que personne n'a encore datees (25/12/2026).
$a$,
$b$  -- Toutes les seances reportees que personne n'a encore datees, dans les classes ouvertes (25/12/2026).
$b$),
    ('private.dir3_resume_passer(timestamp with time zone)', NULL, 3,
$a$                         WHERE r.seance_nouvelle_id IS NULL AND r.echeance IS NOT NULL AND r.echeance <= p_maintenant);
$a$,
$b$                         WHERE r.seance_nouvelle_id IS NULL);
$b$)) x(f, empreinte, n, repere, neuf)
   ORDER BY x.n
  LOOP
    IF v.empreinte IS NOT NULL
       AND (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v.f))
           IS DISTINCT FROM v.empreinte THEN
      RAISE EXCEPTION 'dates a fixer : % n''est pas la version attendue, rien n''est installe', v.f;
    END IF;
    v_def := pg_catalog.pg_get_functiondef(v.f::pg_catalog.regprocedure);
    IF pg_catalog.array_length(pg_catalog.string_to_array(v_def, v.repere), 1) <> 2 THEN
      RAISE EXCEPTION 'dates a fixer : un repere est introuvable dans %, rien n''est installe', v.f;
    END IF;
    EXECUTE pg_catalog.replace(v_def, v.repere, v.neuf);
  END LOOP;
END
$m$;

COMMENT ON COLUMN public.seances_reportees.echeance IS
  'Passe cette heure sans nouvelle date, l''enseignant de la classe et la direction sont relances (etape f) ; l''application ne fixe jamais la date elle-meme (25/12/2026). Vide pour un report d''avant H18.';
COMMENT ON COLUMN public.seances_reportees.fixee_par_role IS
  'Qui a fixe la nouvelle date : direction ou enseignant. « application » n''existe que sur une date ecrite avant le 25/12/2026. Vide sur un report fixe avant H18 (la direction).';
COMMENT ON COLUMN public.seances_reportees.relance_le IS
  'L''echeance passee sans nouvelle date : l''heure ou l''enseignant de la classe (s''il l''enseigne toujours) et la direction ont ete relances, une seule fois.';
