-- H9-BIS (18/12/2026) : la migration 20261218900200_h9bis_lister_enseignants ne change aucune reponse de
-- public.lister_enseignants. L'ancien corps (production, md5 de prosrc ee0aaf217e0b0d76c03b388b5802acb4) est recopie
-- ci-dessous dans le schema temporaire de la seance ; on le compare au nouveau (meme jsonb, octet pour octet) pour une
-- direction super-administrateur, une direction de chaque genre, une direction sans genre, un compte sans droit, et
-- une trentaine de filtres, tris et pages. A rejouer sur une base NEUVE apres toutes les migrations ; tout se passe
-- dans une transaction annulee.
\set ON_ERROR_STOP on
\o /dev/null
BEGIN;

CREATE FUNCTION pg_temp.u(p integer, k text DEFAULT 'c') RETURNS uuid
LANGUAGE sql IMMUTABLE AS $$
  SELECT ('e6000000-0000-4000-8000-' || pg_catalog.substr(pg_catalog.md5(k || p::text), 1, 12))::uuid
$$;
CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claims',
    pg_catalog.json_build_object('sub', p_id, 'role', 'authenticated', 'aal', 'aal2',
      'app_metadata', pg_catalog.json_build_object('role', p_role))::text, true);
END $$;

-- Les lecteurs.
INSERT INTO auth.users (id, email) SELECT pg_temp.u(n, 'a'), 'h9bis-e-a' || n || '@test.invalid' FROM generate_series(1, 6) n;
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender)
VALUES
 (pg_temp.u(1, 'a'), 'H9E-A1', 'admin', 'Dir', 'Super', 'active', 'male'),
 (pg_temp.u(2, 'a'), 'H9E-A2', 'admin', 'Dir', 'Femme', 'active', 'female'),
 (pg_temp.u(3, 'a'), 'H9E-A3', 'admin', 'Dir', 'Homme', 'active', 'male'),
 (pg_temp.u(4, 'a'), 'H9E-A4', 'admin', 'Dir', 'SansGenre', 'active', NULL),
 (pg_temp.u(5, 'a'), 'H9E-T5', 'accountant', 'Compta', 'Ble', 'active', 'female');
INSERT INTO private.super_admin_kyc (profile_id) VALUES (pg_temp.u(1, 'a'));
INSERT INTO public.app_config (key, value) VALUES ('kyc_exception_super_admin', 'true'::jsonb)
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;

-- 130 dossiers d'enseignants des deux genres, a toutes les etapes ; les confirmes ont un compte actif, suspendu,
-- supprime ou expire, un profil enseignant, une classe, des disponibilites ; quelques comptes enseignants sans dossier.
SET LOCAL session_replication_role = replica;
INSERT INTO auth.users (id, email) SELECT pg_temp.u(n), 'h9bis-e-c' || n || '@test.invalid' FROM generate_series(1, 140) n;
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender, deleted_at, access_until)
SELECT pg_temp.u(n), 'H9E-C' || n, 'teacher', 'Ens', 'N' || n,
       CASE WHEN n % 9 = 0 THEN 'disabled' WHEN n % 4 = 0 THEN 'pending_kyc' ELSE 'active' END::public.account_status,
       CASE WHEN n % 2 = 0 THEN 'female' ELSE 'male' END::public.gender,
       CASE WHEN n % 23 = 0 THEN now() END,
       CASE WHEN n % 29 = 0 THEN now() - interval '1 day' END
  FROM generate_series(1, 140) n;
INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, source, etape, issue, etat, en_pause,
                                 pays_residence, recue_le, derniere_activite, reference, nom_latin, nom_latin_confirme_le)
SELECT pg_temp.u(n, 'cand'), 'enseignant', CASE WHEN n > 70 AND n % 11 = 0 AND n % 3 = 2 THEN NULL ELSE pg_temp.u(n) END,
       CASE WHEN n % 3 = 0 THEN 'female' ELSE 'male' END::public.gender,
       'Ens Ba' || n, 'lien_public',
       CASE WHEN n <= 70 THEN 'confirmee' WHEN n % 3 = 0 THEN 'verifications' WHEN n % 3 = 1 THEN 'prequalification' ELSE 'recue' END,
       CASE WHEN n % 17 = 0 THEN 'retiree' WHEN n % 19 = 0 THEN 'refusee' ELSE 'en_cours' END,
       CASE WHEN n <= 70 THEN NULL WHEN n % 3 = 0 THEN 'en_examen' WHEN n % 3 = 1 THEN 'a_completer' END,
       n % 13 = 0,
       (ARRAY['MA', 'DZ', 'FR'])[1 + n % 3],
       now() - pg_catalog.make_interval(days => n % 40, mins => n),
       now() - pg_catalog.make_interval(days => n % 20, mins => n * 3),
       'CAND-' || (60000 + n),
       CASE WHEN n % 5 = 0 THEN 'Latin Ens ' || n END,
       CASE WHEN n % 5 = 0 THEN now() END
  FROM generate_series(1, 130) n;
INSERT INTO public.teacher_profiles (profile_id, country, languages, weekly_hours_cap, kyc_status, timezone_iana, photo_storage_key)
SELECT pg_temp.u(n), 'France', CASE WHEN n % 5 = 0 THEN '{}'::text[] ELSE ARRAY['francais'] END, 10,
       CASE WHEN n % 6 = 0 THEN 'pending' ELSE 'approved' END::public.kyc_doc_status, 'Europe/Paris',
       CASE WHEN n % 7 = 0 THEN NULL ELSE 'photos/h9bis/' || n END
  FROM generate_series(1, 120) n;
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, genre_public, etat)
SELECT pg_temp.u(n, 'g'), pg_temp.u(n), 'enfant', 6, 'H9E classe ' || n, 1 + n % 7, 10 + n % 8, 'Europe/Paris', 'femmes', 'active'
  FROM generate_series(1, 120) n WHERE n % 4 = 1;
INSERT INTO public.weekly_availability (profile_id, weekday, hour_local, timezone_iana)
SELECT pg_temp.u(n), 1 + n % 7, 9, 'Europe/Paris' FROM generate_series(1, 120) n WHERE n % 3 <> 0;
INSERT INTO public.candidature_contacts (candidature_id, courriel)
SELECT pg_temp.u(n, 'cand'), 'ens' || n || '@exemple.test' FROM generate_series(1, 20) n;
RESET session_replication_role;

CREATE TEMP TABLE appelants(qui text, id uuid, role text);
INSERT INTO appelants VALUES
 ('a1 super homme', pg_temp.u(1, 'a'), 'admin'),
 ('a2 direction femme', pg_temp.u(2, 'a'), 'admin'),
 ('a3 direction homme', pg_temp.u(3, 'a'), 'admin'),
 ('a4 direction sans genre', pg_temp.u(4, 'a'), 'admin'),
 ('c5 comptable', pg_temp.u(5, 'a'), 'accountant');
CREATE TEMP TABLE appels(libelle text, filtre text, tri text, page integer);
INSERT INTO appels VALUES
 ('defaut', '{}', 'activite', 1), ('page 2', '{}', 'activite', 2), ('page 3', '{}', 'activite', 3),
 ('recente', '{}', 'recente', 1), ('nom', '{}', 'nom', 1), ('nom p2', '{}', 'nom', 2),
 ('phase candidat', '{"phase":"candidat"}', 'activite', 1), ('phase accueil', '{"phase":"accueil"}', 'activite', 1),
 ('phase disponible', '{"phase":"disponible"}', 'activite', 1), ('phase en_poste', '{"phase":"en_poste"}', 'activite', 1),
 ('phase absent', '{"phase":"absent"}', 'activite', 1), ('phase pause', '{"phase":"pause"}', 'activite', 1),
 ('phase suspendu', '{"phase":"suspendu"}', 'activite', 1), ('phase parti', '{"phase":"parti"}', 'activite', 1),
 ('partis', '{"partis":true}', 'activite', 1), ('etat', '{"etat":"a_completer"}', 'activite', 1),
 ('issue', '{"issue":"retiree"}', 'activite', 1), ('pays', '{"paysResidence":"MA"}', 'activite', 1),
 ('genre', '{"genre":"female"}', 'activite', 1), ('en pause', '{"enPause":true}', 'activite', 1),
 ('avec classe', '{"avecClasse":true}', 'activite', 1), ('sans classe', '{"avecClasse":false}', 'nom', 1),
 ('nouveau', '{"nouveau":true}', 'activite', 1), ('piece', '{"pieceEnAttente":true}', 'activite', 1),
 ('recherche nom', '{"recherche":"ba1"}', 'activite', 1), ('recherche ref', '{"recherche":"cand-60007"}', 'activite', 1),
 ('recherche courriel', '{"recherche":"ens3@exemple.test"}', 'activite', 1),
 ('combine', '{"phase":"en_poste","genre":"male","paysResidence":"FR"}', 'nom', 1),
 ('filtre inconnu', '{"zzz":1}', 'activite', 1), ('filtre mal type', '{"enPause":"oui"}', 'activite', 1),
 ('phase invalide', '{"phase":"xx"}', 'activite', 1), ('tri invalide', '{}', 'xx', 1), ('page 0', '{}', 'activite', 0);

-- L'ancien corps de public.lister_enseignants (production, 18/12/2026).
CREATE FUNCTION pg_temp.ens_avant(p_filtre jsonb DEFAULT '{}'::jsonb, p_tri text DEFAULT 'activite'::text, p_page integer DEFAULT 1)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
DECLARE
  v_filtre jsonb := coalesce(p_filtre, '{}'::jsonb);
  v_lecteur uuid;
  v_genre public.gender;
  v_super boolean;
  v_fautives text;
  v_phase text;
  v_etat text;
  v_issue text;
  v_pays text;
  v_recherche text;
  v_recherche_nom text;
  v_en_pause boolean;
  v_avec_classe boolean;
  v_partis boolean;
  v_sous_filtre jsonb;
  v_offset bigint;
  v_total integer;
  v_lignes jsonb;
  v_phases jsonb;
BEGIN
  IF NOT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'enseignants reserves a la direction active' USING ERRCODE = '42501';
  END IF;
  SELECT l.profile_id, l.genre, l.super_admin INTO v_lecteur, v_genre, v_super
  FROM private.cand_lecteur() l;
  IF v_lecteur IS NULL OR NOT (v_super OR v_genre IS NOT NULL) THEN
    RAISE EXCEPTION 'genre du lecteur inconnu : aucun enseignant lisible tant qu''il n''est pas renseigne'
      USING ERRCODE = '42501';
  END IF;

  IF pg_catalog.jsonb_typeof(v_filtre) IS DISTINCT FROM 'object' THEN
    RAISE EXCEPTION 'filtre d''enseignants invalide : objet attendu' USING ERRCODE = '22023';
  END IF;
  SELECT pg_catalog.string_agg(k.cle, ', ' ORDER BY k.cle) INTO v_fautives
  FROM pg_catalog.jsonb_object_keys(v_filtre) AS k(cle)
  WHERE k.cle <> ALL (ARRAY['phase', 'etat', 'issue', 'paysResidence', 'recherche', 'genre', 'enPause',
                            'avecClasse', 'partis', 'responsable', 'nouveau', 'pieceEnAttente']);
  IF v_fautives IS NOT NULL THEN
    RAISE EXCEPTION 'filtre d''enseignants inconnu : %', v_fautives USING ERRCODE = '22023';
  END IF;
  SELECT pg_catalog.string_agg(e.key, ', ' ORDER BY e.key) INTO v_fautives
  FROM pg_catalog.jsonb_each(v_filtre) e
  WHERE pg_catalog.jsonb_typeof(e.value) <> 'null'
    AND pg_catalog.jsonb_typeof(e.value)
        <> CASE WHEN e.key IN ('enPause', 'avecClasse', 'partis', 'nouveau', 'pieceEnAttente')
                THEN 'boolean' ELSE 'string' END;
  IF v_fautives IS NOT NULL THEN
    RAISE EXCEPTION 'filtre d''enseignants mal type : %', v_fautives USING ERRCODE = '22023';
  END IF;
  PERFORM private.be_filtre_valider(v_filtre);
  v_phase := v_filtre ->> 'phase';
  v_etat := v_filtre ->> 'etat';
  v_issue := v_filtre ->> 'issue';
  v_pays := v_filtre ->> 'paysResidence';
  v_en_pause := (v_filtre ->> 'enPause')::boolean;
  v_avec_classe := (v_filtre ->> 'avecClasse')::boolean;
  v_partis := coalesce((v_filtre ->> 'partis')::boolean, false);
  v_recherche := nullif(pg_catalog.btrim(v_filtre ->> 'recherche'), '');
  IF (v_phase IS NOT NULL AND v_phase NOT IN
        ('candidat', 'accueil', 'disponible', 'en_poste', 'absent', 'pause', 'suspendu', 'parti'))
     OR (v_etat IS NOT NULL AND v_etat NOT IN ('a_completer', 'en_examen', 'paiement_non_disponible',
        'entretien_a_planifier', 'entretien_planifie', 'decision_en_attente'))
     OR (v_issue IS NOT NULL AND v_issue NOT IN ('en_cours', 'refusee', 'retiree'))
     OR (v_pays IS NOT NULL AND v_pays !~ '^[A-Z]{2}$')
     OR (v_filtre ->> 'genre' IS NOT NULL AND v_filtre ->> 'genre' NOT IN ('male', 'female'))
     OR pg_catalog.length(v_recherche) > 200 THEN
    RAISE EXCEPTION 'valeur de filtre d''enseignants invalide' USING ERRCODE = '22023';
  END IF;
  IF p_tri IS NULL OR p_tri NOT IN ('activite', 'recente', 'nom') THEN
    RAISE EXCEPTION 'tri d''enseignants invalide : activite, recente ou nom' USING ERRCODE = '22023';
  END IF;
  IF p_page IS NULL OR p_page < 1 THEN
    RAISE EXCEPTION 'page d''enseignants invalide : 1 ou plus' USING ERRCODE = '22023';
  END IF;
  v_offset := (p_page::bigint - 1) * 50;
  v_recherche_nom := nullif(private.cand_normaliser(v_recherche), '');
  -- Les filtres que be_predicat sait deja lire.
  SELECT coalesce(pg_catalog.jsonb_object_agg(e.key, e.value), '{}'::jsonb) INTO v_sous_filtre
    FROM pg_catalog.jsonb_each(v_filtre) e
   WHERE e.key IN ('responsable', 'nouveau', 'pieceEnAttente') AND pg_catalog.jsonb_typeof(e.value) <> 'null';

  WITH base AS MATERIALIZED (
    SELECT c AS ligne, private.lp_phase(c) ->> 'phase' AS phase,
           EXISTS (SELECT 1 FROM public.groupes g
                    WHERE g.teacher_id = c.profile_id AND g.ended_at IS NULL) AS a_classe
      FROM public.candidatures c
     WHERE c.type_code = 'enseignant'
       AND (v_super OR c.genre = v_genre)
  ), filtrees AS MATERIALIZED (
    SELECT b.ligne,
           pg_catalog.row_number() OVER (ORDER BY
             CASE WHEN p_tri = 'activite' THEN (b.ligne).derniere_activite END DESC,
             CASE WHEN p_tri = 'recente' THEN (b.ligne).recue_le END DESC,
             CASE WHEN p_tri = 'nom' THEN coalesce((b.ligne).nom_latin, (b.ligne).nom_complet) END ASC,
             (b.ligne).id ASC) AS rang
      FROM base b
     WHERE (v_phase IS NULL AND (v_partis OR b.phase <> 'parti') OR b.phase = v_phase)
       AND (v_etat IS NULL OR (b.ligne).etat = v_etat)
       AND (v_issue IS NULL OR (b.ligne).issue = v_issue)
       AND (v_pays IS NULL OR (b.ligne).pays_residence = v_pays)
       AND (v_filtre ->> 'genre' IS NULL OR (b.ligne).genre::text = v_filtre ->> 'genre')
       AND (v_en_pause IS NULL OR (b.ligne).en_pause = v_en_pause)
       AND (v_avec_classe IS NULL OR b.a_classe = v_avec_classe)
       AND (v_sous_filtre = '{}'::jsonb OR private.be_predicat(b.ligne, v_sous_filtre, v_lecteur))
       AND (v_recherche IS NULL
            OR (b.ligne).reference = pg_catalog.upper(v_recherche)
            OR EXISTS (SELECT 1 FROM public.candidature_contacts k
                        WHERE k.candidature_id = (b.ligne).id
                          AND k.courriel = pg_catalog.lower(v_recherche))
            OR (v_recherche_nom IS NOT NULL
                AND (pg_catalog.strpos(private.cand_normaliser((b.ligne).nom_complet), v_recherche_nom) > 0
                     OR pg_catalog.strpos(private.cand_normaliser((b.ligne).nom_latin), v_recherche_nom) > 0)))
  )
  SELECT pg_catalog.count(*)::integer,
         coalesce(pg_catalog.jsonb_agg(
                    private.lp_ligne_json(f.ligne, coalesce((f.ligne).genre = v_genre, false)) ORDER BY f.rang)
                    FILTER (WHERE f.rang > v_offset AND f.rang <= v_offset + 50),
                  '[]'::jsonb)
    INTO v_total, v_lignes
  FROM filtrees f;

  -- Les compteurs : toute la portee, sans les autres filtres.
  SELECT pg_catalog.jsonb_build_object(
           'candidat', pg_catalog.count(*) FILTER (WHERE x.phase = 'candidat'),
           'accueil', pg_catalog.count(*) FILTER (WHERE x.phase = 'accueil'),
           'disponible', pg_catalog.count(*) FILTER (WHERE x.phase = 'disponible'),
           'en_poste', pg_catalog.count(*) FILTER (WHERE x.phase = 'en_poste'),
           'absent', pg_catalog.count(*) FILTER (WHERE x.phase = 'absent'),
           'pause', pg_catalog.count(*) FILTER (WHERE x.phase = 'pause'),
           'suspendu', pg_catalog.count(*) FILTER (WHERE x.phase = 'suspendu'),
           'parti', pg_catalog.count(*) FILTER (WHERE x.phase = 'parti'),
           'nouveaux', pg_catalog.count(*) FILTER (WHERE x.nouveau),
           'sansDossier', (SELECT pg_catalog.count(*)::integer FROM public.profiles p
                            WHERE p.role = 'teacher'::public.app_role AND p.deleted_at IS NULL
                              AND NOT EXISTS (SELECT 1 FROM public.candidatures c WHERE c.profile_id = p.id)
                              AND (v_super OR p.gender = v_genre)))
    INTO v_phases
  FROM (SELECT private.lp_phase(c) ->> 'phase' AS phase,
               (c.issue = 'en_cours' AND private.be_nouvelle(c)) AS nouveau
          FROM public.candidatures c
         WHERE c.type_code = 'enseignant' AND (v_super OR c.genre = v_genre)
        -- PERF-S (29/11/2026) : sans OFFSET 0, Postgres fondait cette
        -- sous-requete dans la requete du dessus et recalculait
        -- private.lp_phase pour chacun des huit compteurs (huit appels par
        -- candidature au lieu d'un). Memes nombres.
        OFFSET 0) x;

  PERFORM public.log_sensitive_access('enseignants_liste', 'candidatures', NULL,
    pg_catalog.jsonb_build_object(
      'reader_gender', v_genre,
      'exception_active', v_super,
      'total', v_total,
      'page', p_page,
      'recherche', v_recherche IS NOT NULL));

  RETURN pg_catalog.jsonb_build_object(
    'lignes', v_lignes,
    'total', v_total,
    'page', p_page,
    'taillePage', 50,
    'compteursPhases', v_phases);
END;
$function$;

CREATE TEMP TABLE resultats(qui text, appel text, avant text, apres text, erreur_avant text, erreur_apres text);
CREATE FUNCTION pg_temp.essai(p_qui text, p_appel text, p_filtre text, p_tri text, p_page integer) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v_avant text; v_apres text; e_avant text; e_apres text;
BEGIN
  BEGIN v_avant := pg_temp.ens_avant(p_filtre::jsonb, p_tri, p_page)::text;
  EXCEPTION WHEN OTHERS THEN e_avant := SQLSTATE || ' ' || SQLERRM; END;
  BEGIN v_apres := public.lister_enseignants(p_filtre::jsonb, p_tri, p_page)::text;
  EXCEPTION WHEN OTHERS THEN e_apres := SQLSTATE || ' ' || SQLERRM; END;
  INSERT INTO resultats VALUES (p_qui, p_appel, v_avant, v_apres, e_avant, e_apres);
END $$;
DO $cmp$
DECLARE c record; a record;
BEGIN
  FOR c IN SELECT * FROM appelants ORDER BY qui LOOP
    PERFORM pg_temp.qui(c.id, c.role);
    FOR a IN SELECT * FROM appels ORDER BY libelle LOOP
      PERFORM pg_temp.essai(c.qui, a.libelle, a.filtre, a.tri, a.page);
    END LOOP;
  END LOOP;
END $cmp$;
\o
DO $verdict$
DECLARE v record; n_phases integer;
BEGIN
  FOR v IN SELECT * FROM resultats LOOP
    IF v.avant IS DISTINCT FROM v.apres OR v.erreur_avant IS DISTINCT FROM v.erreur_apres THEN
      RAISE EXCEPTION 'H9-BIS ROUGE : % / % : avant % (%), apres % (%)', v.qui, v.appel,
        pg_catalog.left(v.avant, 200), v.erreur_avant, pg_catalog.left(v.apres, 200), v.erreur_apres;
    END IF;
  END LOOP;
  -- Le jeu n'est pas vide : la liste et les compteurs portent des nombres non nuls dans plusieurs phases.
  SELECT pg_catalog.count(*) INTO n_phases
    FROM resultats r, pg_catalog.jsonb_each_text((r.apres::jsonb) -> 'compteursPhases') e
   WHERE r.qui = 'a1 super homme' AND r.appel = 'defaut' AND e.key <> 'sansDossier' AND e.value::integer > 0;
  IF n_phases < 6 THEN
    RAISE EXCEPTION 'H9-BIS ROUGE : jeu trop maigre (% compteurs de phase non nuls)', n_phases;
  END IF;
  IF (SELECT (r.apres::jsonb -> 'compteursPhases' ->> 'sansDossier')::integer FROM resultats r
       WHERE r.qui = 'a1 super homme' AND r.appel = 'defaut') < 1 THEN
    RAISE EXCEPTION 'H9-BIS ROUGE : aucun compte enseignant sans dossier';
  END IF;
  IF (SELECT pg_catalog.jsonb_array_length((r.apres::jsonb) -> 'lignes') FROM resultats r
       WHERE r.qui = 'a1 super homme' AND r.appel = 'page 2') < 1 THEN
    RAISE EXCEPTION 'H9-BIS ROUGE : la page 2 est vide';
  END IF;
  IF (SELECT pg_catalog.count(DISTINCT r.apres) FROM resultats r WHERE r.appel = 'defaut'
       AND r.qui IN ('a1 super homme', 'a2 direction femme', 'a3 direction homme')) < 3 THEN
    RAISE EXCEPTION 'H9-BIS ROUGE : la portee par genre ne change rien (jeu trop pauvre)';
  END IF;
  IF (SELECT pg_catalog.count(*) FROM resultats WHERE erreur_apres LIKE '42501%') < 2 THEN
    RAISE EXCEPTION 'H9-BIS ROUGE : les refus de portee n''ont pas ete essayes';
  END IF;
  IF (SELECT pg_catalog.count(*) FROM resultats WHERE erreur_apres LIKE '22023%') < 12 THEN
    RAISE EXCEPTION 'H9-BIS ROUGE : les filtres invalides n''ont pas ete refuses';
  END IF;
  RAISE NOTICE 'H9-BIS OK : % appels identiques avant et apres', (SELECT pg_catalog.count(*) FROM resultats);
END $verdict$;
DO $droits$
DECLARE f regprocedure := 'public.lister_enseignants(jsonb,text,integer)'::regprocedure;
BEGIN
  IF NOT pg_catalog.has_function_privilege('authenticated', f, 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', f, 'EXECUTE')
     OR pg_catalog.has_function_privilege('public', f, 'EXECUTE')
     OR pg_catalog.has_function_privilege('agent_ro', f, 'EXECUTE') THEN
    RAISE EXCEPTION 'H9-BIS ROUGE : droits EXECUTE de lister_enseignants';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = f AND p.prosecdef AND p.provolatile = 'v'
                   AND p.proconfig = ARRAY['search_path=""']) THEN
    RAISE EXCEPTION 'H9-BIS ROUGE : lister_enseignants : SECURITY DEFINER, VOLATILE ou search_path modifies';
  END IF;
  IF pg_catalog.strpos((SELECT p.prosrc FROM pg_catalog.pg_proc p WHERE p.oid = f), 'H9-BIS') = 0 THEN
    RAISE EXCEPTION 'H9-BIS ROUGE : lister_enseignants porte encore l''ancien corps';
  END IF;
  RAISE NOTICE 'H9-BIS OK : droits de lister_enseignants';
END $droits$;
ROLLBACK;
