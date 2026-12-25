-- Directeur, 25/12/2026 : « Je vois actuellement que l'email envoie automatiquement un créneau de rechange sans qu'aucun n'ait
-- intervenu, c'est grave ça. » L'application ne fixe plus jamais seule la nouvelle date d'une seance reportee (H18, etape f) :
-- la date proposee reste une proposition, lue par l'enseignant de la classe et par la direction ; l'un des deux la fixe.
--   1. A l'echeance : un rappel a l'enseignant de la classe et a la direction (cloche et telephone), une seule fois. Rien a la famille.
--   2. private.seance_reportee_fixer refuse le role « application » et tout geste sans auteur : aucun autre chemin ne peut dater seul.
--   3. Le resume du jour de la direction dit combien de nouvelles dates manquent, chaque jour tant qu'il en reste.
-- Les regles de la table et les lignes deja ecrites ne changent pas ; aucune donnee n'est ecrite, rien ne touche l'argent.
DO $m$
DECLARE
  v record;
  v_def text;
BEGIN
  FOR v IN SELECT * FROM (VALUES
    ('private.remplacement_auto_passer(timestamp with time zone)', '02a2e0699aac0178a3c2bec4f7472ce6', 1),
    ('private.seance_reportee_fixer(uuid,timestamp with time zone,uuid,text)', 'a8c47ed9275f043566433cf0a515a2fd', 2),
    ('private.dir3_resume_sortes()', '13ce0743d793be42fbb83603e48c264f', 3),
    ('private.dir3_resume_passer(timestamp with time zone)', 'd28a48581b6be0c24ba78716c667efaa', 4)) x(f, empreinte, n)
   ORDER BY x.n
  LOOP
    IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v.f))
       IS DISTINCT FROM v.empreinte THEN
      RAISE EXCEPTION 'nouvelle date jamais seule : % n''est pas la version attendue, rien n''est installe', v.f;
    END IF;
  END LOOP;

  FOR v IN SELECT * FROM (VALUES
    -- 1. L'etape f ne fixe plus rien.
    ('private.remplacement_auto_passer(timestamp with time zone)', 1,
$a$  -- f. H18 (18/12/2026) : une seance reportee n'attend jamais sa nouvelle date au-dela de son echeance. Passe ce delai
  --    sans geste de l'enseignant ni de la direction, l'application fixe la date proposee (ou, si elle n'est plus libre
  --    ou plus assez loin, la premiere date libre apres le preavis), avec le titulaire qui enseigne toujours la classe.
  --    Sinon (classe sans ce titulaire, aucune date libre, refus) : la direction est relancee une seule fois, et la
  --    seance reste dans sa liste jusqu'a ce qu'elle la fixe.
$a$,
$b$  -- f. Directeur, 25/12/2026 : l'application ne fixe jamais une date seule. L'echeance passee sans geste, l'enseignant de
  --    la classe et la direction recoivent un rappel, une seule fois ; la seance reste dans leurs listes, et dans le
  --    resume du jour de la direction, jusqu'a ce que l'un d'eux fixe la date. La famille n'est prevenue qu'alors.
$b$),
    ('private.remplacement_auto_passer(timestamp with time zone)', 2,
$a$      v_date := NULL;
      IF v_r.etat = 'active' AND v_r.enseignant_classe = v_r.enseignant_titulaire_id
         AND EXISTS (SELECT 1 FROM public.profiles p
                      WHERE p.id = v_r.enseignant_titulaire_id AND p.deleted_at IS NULL
                        AND p.account_status = 'active') THEN
        v_date := private.seance_reportee_proposition(v_r.id, p_maintenant);
      END IF;
      IF v_date IS NOT NULL THEN
        BEGIN
          PERFORM private.seance_reportee_fixer(v_r.id, v_date, NULL, 'application');
          CONTINUE;
        EXCEPTION WHEN OTHERS THEN
          RAISE WARNING 'nouvelle date automatique de la seance reportee % impossible : %', v_r.id, SQLERRM;
        END;
      END IF;
      UPDATE public.seances_reportees SET relance_le = pg_catalog.clock_timestamp() WHERE id = v_r.id;
$a$,
$b$      UPDATE public.seances_reportees SET relance_le = pg_catalog.clock_timestamp() WHERE id = v_r.id;
      -- L'enseignant, tant que la classe est a lui : c'est a lui d'abord de confirmer ou de choisir.
      IF v_r.etat = 'active' AND v_r.enseignant_classe = v_r.enseignant_titulaire_id THEN
        FOR v_dir IN
          SELECT p.id, tp.timezone_iana AS timezone
            FROM public.profiles p
            LEFT JOIN public.teacher_profiles tp ON tp.profile_id = p.id AND tp.deleted_at IS NULL
           WHERE p.id = v_r.enseignant_titulaire_id AND p.deleted_at IS NULL AND p.account_status = 'active'
        LOOP
          PERFORM private.push1_ajouter(v_dir.id, 'seance_reportee_sans_date',
            pg_catalog.jsonb_build_object(
              'session_id', v_r.session_id, 'groupe_id', v_r.groupe_id, 'portee', 'classe',
              'classe', nullif(pg_catalog.btrim(v_r.libelle), ''),
              'debut_local', pg_catalog.to_char(
                v_r.started_at AT TIME ZONE coalesce(v_dir.timezone, v_r.timezone_iana, 'UTC'),
                'YYYY-MM-DD"T"HH24:MI:SS'),
              'fuseau', coalesce(v_dir.timezone, v_r.timezone_iana, 'UTC')),
            '/enseignant/journee', 'h18-sans-date:' || v_r.id::text);
        END LOOP;
      END IF;
$b$),
    -- 2. Une date a toujours un auteur : la direction ou l'enseignant.
    ('private.seance_reportee_fixer(uuid,timestamp with time zone,uuid,text)', 3,
$a$  IF p_role IS NULL OR p_role NOT IN ('direction', 'enseignant', 'application')
     OR (p_role = 'application') <> (p_par IS NULL) THEN
$a$,
$b$  -- Directeur, 25/12/2026 : une nouvelle date est toujours le geste d'une personne, jamais celui de l'application.
  IF p_role IS NULL OR p_role NOT IN ('direction', 'enseignant') OR p_par IS NULL THEN
$b$),
    -- 3. Le rappel ne se compte plus comme un fait du jour : le resume dit les dates qui manquent, chaque jour.
    ('private.dir3_resume_sortes()', 4,
$a$      ('seance_reportee_sans_date',        'seances_reportees',  10, '/admin/operations/planning', true),
$a$,
$b$      ('seance_reportee_sans_date',        NULL, NULL, NULL, false),
$b$),
    ('private.dir3_resume_passer(timestamp with time zone)', 5,
$a$  v_total integer;
$a$,
$b$  v_total integer;
  -- Les seances reportees, echeance passee, que personne n'a encore datees (25/12/2026).
  v_a_dater integer := (SELECT pg_catalog.count(*)::integer
                          FROM public.seances_reportees r
                          JOIN public.groupes g ON g.id = r.groupe_id AND g.ended_at IS NULL
                         WHERE r.seance_nouvelle_id IS NULL AND r.echeance IS NOT NULL AND r.echeance <= p_maintenant);
$b$),
    ('private.dir3_resume_passer(timestamp with time zone)', 6,
$a$        IF v_total > 0 THEN
$a$,
$b$        IF v_total > 0 OR v_a_dater > 0 THEN
$b$),
    ('private.dir3_resume_passer(timestamp with time zone)', 7,
$a$              'groupes', v_groupes,
$a$,
$b$              'groupes', coalesce(v_groupes, '[]'::jsonb),
$b$),
    ('private.dir3_resume_passer(timestamp with time zone)', 8,
$a$              'destination', '/admin/notifications'),
$a$,
$b$              'destination', '/admin/notifications')
              || CASE WHEN v_a_dater > 0 THEN pg_catalog.jsonb_build_object('dates_a_fixer', v_a_dater) ELSE '{}'::jsonb END,
$b$)) y(f, n, repere, neuf)
   ORDER BY y.n
  LOOP
    v_def := pg_catalog.pg_get_functiondef(v.f::pg_catalog.regprocedure);
    IF pg_catalog.array_length(pg_catalog.string_to_array(v_def, v.repere), 1) <> 2 THEN
      RAISE EXCEPTION 'nouvelle date jamais seule : repere % introuvable dans %, rien n''est installe', v.n, v.f;
    END IF;
    EXECUTE pg_catalog.replace(v_def, v.repere, v.neuf);
  END LOOP;

  -- La preuve, avant de rendre la main : plus aucune fonction ne date seule.
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
              WHERE p.prosrc ~ 'seance_reportee_fixer\([^;]*''application''') THEN
    RAISE EXCEPTION 'nouvelle date jamais seule : un appel automatique subsiste, rien n''est installe';
  END IF;
END
$m$;
