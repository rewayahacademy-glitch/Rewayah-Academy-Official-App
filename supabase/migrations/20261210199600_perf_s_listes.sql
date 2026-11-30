-- PERF-S (29/11/2026) : les listes de la direction. Deuxieme des trois migrations du lot ; s'installe seule.
--
-- MESURE au volume d'ouverture (base jetable : 11 000 comptes dont 3 000 candidats, 5 000 eleves ;
-- supabase/tests/fixtures/perf_s_volume.sql), avant ce lot, en ms (minimum de 6 a 8 appels) :
--   comptes_admin_par_role 780, dossiers_en_attente 370, indicateurs_admin 210, lister_enseignants 210,
--   lister_eleves filtre "photo manquante" 420.
-- CAUSES (temps par fonction, track_functions, EXPLAIN ANALYZE) :
--   1. app_private.compte_candidat_hors_portee lisait le role du jeton (public.app_role, une fonction SECURITY DEFINER)
--      AVANT de chercher une candidature, pour chacun des 11 000 comptes (son commentaire disait l'inverse) ; et les
--      listes l'appelaient pour chaque compte, alors qu'elle ne peut ecarter qu'un compte qui porte une candidature
--      avant la salle 3.
--   2. comptes_admin_par_role : app_role() et app_account_valid() evalues pour chaque compte ; trois lectures des
--      pieces par compte ; le numero de la Classe joint dans la sous-requete de chaque eleve (600 numeros parcourus
--      par eleve, 330 ms).
--   3. lister_enseignants : la sous-requete des compteurs fondue dans la requete du dessus recalculait
--      private.lp_phase huit fois par candidature (27 000 appels au lieu de 3 000).
--   4. lister_eleves, filtre par signal : les six signaux de chaque eleve (dont le retard de paiement) pour en tester un.
--
-- CE QUI CHANGE (memes lignes, meme ordre, memes cles ; corps de production controle par md5 avant, attributs et droits
-- apres ; aucune regle, aucun droit, aucun argent ne change) :
--   a. compte_candidat_hors_portee : le test des candidatures d'abord, le role ensuite (un ET : meme valeur).
--   b. comptes_admin_par_role, dossiers_en_attente, indicateurs_admin : la portee demandee seulement pour un compte qui
--      porte une candidature avant la salle 3 (garde NOT IN hachee, puis la fonction, seule source de la regle) ;
--      role, validite du compte et exception du super-administrateur lus une fois par appel.
--   c. comptes_admin_par_role : les pieces lues une fois par compte ; le numero de Classe joint une fois.
--   d. lister_enseignants : OFFSET 0 dans la sous-requete des compteurs.
--   e. NOUVELLE aide privee private.ge_signal_actif(eleve, code) : un signal ; private.ge_signaux lit ses six signaux
--      chez elle (une seule source) ; lister_eleves ne calcule que le signal filtre.
-- APRES, meme base, en ms : comptes_admin_par_role 465, dossiers_en_attente 130, lister_eleves "photo manquante" 160,
-- lister_enseignants 140. Restent au-dessus de 100 ms parce qu'elles rendent toute la liste (comptes_admin_par_role :
-- 11 000 lignes, 7 Mo) ou trient toute la population pour une page : voir le rapport de la PR.
--
-- MOTS D'EFFACEMENT : zero. Aucune donnee ecrite. Sans BEGIN ni COMMIT de premier niveau. Rejouable.

-- Avant tout : chaque fonction retouchee porte le corps de production lu le
-- 29/11/2026 (ou deja le nouveau, si la migration est rejouee).
DO $preflight$
DECLARE
  v record;
  v_md5 text;
BEGIN
  FOR v IN SELECT * FROM (VALUES
      ('app_private.compte_candidat_hors_portee(uuid)', 'fb59eca0b6e3753d790a9a87883fd180', '5e3a5e27d00c731eb8f608108c023ea3'),
      ('public.comptes_admin_par_role()', '2a19a354e8efb53c6282939c638429ec', '4b0cca9d1eccfd4af5acc705a733a96f'),
      ('public.dossiers_en_attente()', '709acb93316205f4cb1900982b8d1896', 'c4ae226435b4a2c971289e63b77939aa'),
      ('public.indicateurs_admin()', 'fd9c2ef8efe3e45fe492d86b3532e0b0', '9cc044ebb22fd42a7169ce6b43a80eb7'),
      ('public.lister_enseignants(jsonb,text,integer)', '2e3ea409250919853641aabdbd915290', 'ee0aaf217e0b0d76c03b388b5802acb4'),
      ('private.ge_signaux(uuid)', 'fd62ab2ff803ba9e6d95aa79350528f4', '991f0e68dd8628864737798f5e4903fe'),
      ('public.lister_eleves(text,text,jsonb,text,text,integer)', 'edb7774a2c969e1dbd7bbdc260dd9f72', 'a0d607b896d9dbc83f94a8a90b4651a7')
    ) AS t(sig, ancien, nouveau) LOOP
    IF pg_catalog.to_regprocedure(v.sig) IS NULL THEN
      RAISE EXCEPTION 'PERF-S : fonction absente : %', v.sig;
    END IF;
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
     WHERE p.oid = pg_catalog.to_regprocedure(v.sig);
    IF v_md5 IS DISTINCT FROM v.ancien AND v_md5 IS DISTINCT FROM v.nouveau THEN
      RAISE EXCEPTION 'PERF-S : corps inattendu de % (md5 %) : la fonction a change depuis le depot', v.sig, v_md5;
    END IF;
  END LOOP;
END
$preflight$;

CREATE OR REPLACE FUNCTION app_private.compte_candidat_hors_portee(p_profile_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  RETURN (
  SELECT coalesce(
    p_profile_id IS NOT NULL
    -- La plupart des comptes ne portent aucune candidature : ce test d'abord.
    -- PERF-S (29/11/2026) : il l'est vraiment ; le role du jeton
    -- (public.app_role, une fonction a chaque ligne lue par la direction)
    -- n'est plus lu qu'apres lui. Un ET ne depend pas de l'ordre de ses
    -- termes : meme reponse.
    AND EXISTS (
      SELECT 1
      FROM public.candidatures c
      WHERE c.profile_id = p_profile_id
        AND c.etape <> 'confirmee'
        AND c.genre IS DISTINCT FROM (
          SELECT p.gender FROM public.profiles p
          WHERE p.id = auth.uid() AND p.deleted_at IS NULL))
    AND public.app_role() = 'admin'
    AND NOT public.kyc_super_admin_exception_active(),
    false)
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.comptes_admin_par_role()
 RETURNS TABLE(profile_id uuid, immutable_id text, prenom text, nom text, role app_role, etat_compte account_status, inscrit_le timestamp with time zone, acces_jusqu_au timestamp with time zone, foyer_id uuid, etat_piece text, contrats integer, a_enseignant boolean, enfants_du_foyer integer, teacher_country text, tranche_age text, classe_id uuid, classe_libelle text, classe_numero integer, classes_actives integer, tuteur_id uuid, tuteur_prenom text, tuteur_nom text, admission_a_traiter boolean, est_apprenant boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  with numeros as materialized (
    select n.groupe_id, n.numero from app_private.classes_numerotees() n
  )
  select
    p.id,
    p.immutable_id,
    case when (select public.agent_identite_masquee()) then null else p.first_name end,
    case when (select public.agent_identite_masquee()) then null else p.last_name end,
    p.role,
    p.account_status,
    p.created_at,
    p.access_until,
    p.household_id,
    -- PERF-S (29/11/2026) : les pieces du compte lues une fois au lieu de trois
    -- (meme ordre : en attente, puis validee, puis refusee ; sinon aucune).
    coalesce((
      select case
               when pg_catalog.bool_or(k.status = 'pending') then 'a_verifier'
               when pg_catalog.bool_or(k.status = 'approved') then 'validee'
               when pg_catalog.bool_or(k.status = 'rejected') then 'refusee'
             end
        from public.kyc_documents k
       where k.profile_id = p.id and k.deleted_at is null), 'aucune')::text,
    (select count(*)::int from public.contract_acceptances c where c.profile_id = p.id),
    exists (
      select 1 from public.teacher_student_assignments a
      where a.student_id = p.id and a.ended_at is null
    ),
    (select count(*)::int from public.profiles e
      where e.household_id = p.household_id
        and e.role = 'student' and e.deleted_at is null),
    case when p.role = 'teacher' then tp.country end,
    case when (p.role = 'student' or (p.role = 'guardian' and sp.student_type = 'autonomous')) then
      case sp.student_type when 'minor' then 'enfant' when 'autonomous' then 'adulte' end
    end,
    cl.groupe_id,
    cl.libelle,
    nc.numero,
    case when (p.role = 'student' or (p.role = 'guardian' and sp.student_type = 'autonomous')) then
      (select count(*)::int from public.groupe_membres m
         join public.groupes g on g.id = m.groupe_id
        where m.student_id = p.id and m.left_at is null and g.ended_at is null)
    end,
    tu.id,
    case when (select public.agent_identite_masquee()) then null else tu.first_name end,
    case when (select public.agent_identite_masquee()) then null else tu.last_name end,
    exists (
      select 1 from public.candidatures ca
      where ca.profile_id = p.id
        and ca.type_code in ('famille', 'eleve_adulte')
        and ca.issue = 'en_cours'
        and ca.etape = 'recue'
    ),
    coalesce((p.role = 'student' or (p.role = 'guardian' and sp.student_type = 'autonomous')), false)
  from public.profiles p
  left join public.teacher_profiles tp on tp.profile_id = p.id and tp.deleted_at is null
  left join public.student_profiles sp on sp.profile_id = p.id and sp.deleted_at is null
  left join lateral (
    select g.id as groupe_id, g.libelle
      from public.groupe_membres m
      join public.groupes g on g.id = m.groupe_id
     where (p.role = 'student' or (p.role = 'guardian' and sp.student_type = 'autonomous'))
       and m.student_id = p.id and m.left_at is null and g.ended_at is null
     order by m.joined_at, g.id
     limit 1
  ) cl on true
  -- PERF-S (29/11/2026) : le numero de la Classe retenue, joint ici une fois
  -- (une ligne par Classe dans classes_numerotees) au lieu de parcourir les
  -- 600 numeros pour chaque eleve dans la sous-requete. Meme Classe (le tri
  -- ne lisait pas le numero), meme numero.
  left join numeros nc on nc.groupe_id = cl.groupe_id
  left join lateral (
    select t.id, t.first_name, t.last_name
      from public.profiles t
      left join public.households h on h.id = p.household_id
     where p.role = 'student'
       and t.household_id = p.household_id
       and t.role = 'guardian'
       and t.deleted_at is null
     order by (t.id = h.primary_guardian_id) desc, t.created_at, t.id
     limit 1
  ) tu on true
  where p.deleted_at is null
    -- PERF-S (29/11/2026) : le role et la validite du compte de l'appelant,
    -- lus une fois par appel au lieu d'une fois par compte de l'ecole ; la
    -- portee (compte_candidat_hors_portee) n'est demandee que pour un compte
    -- qui porte une candidature avant la salle 3, la seule qu'elle puisse
    -- ecarter (son premier test). Memes lignes.
    and (select public.app_role()) = 'admin'
    and (select public.app_account_valid())
    and (p.id NOT IN (SELECT c0.profile_id FROM public.candidatures c0
                           WHERE c0.etape <> 'confirmee' AND c0.profile_id IS NOT NULL)
               OR NOT app_private.compte_candidat_hors_portee(p.id))
    and not exists (select 1 from private.comptes_officiels co where co.profile_id = p.id)
  order by
    case p.account_status
      when 'pending_kyc' then 0
      when 'provisional_active' then 1
      else 2
    end,
    p.created_at asc;
$function$;

CREATE OR REPLACE FUNCTION public.dossiers_en_attente()
 RETURNS TABLE(profile_id uuid, immutable_id text, first_name text, last_name text, role app_role, account_status account_status, inscrit_le timestamp with time zone, document_id uuid, doc_type text, document_gender gender, object_key text, depose_le timestamp with time zone, etat_piece text)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_en_attente integer;
BEGIN
  IF NOT coalesce(
    public.app_role() = 'admin' AND public.app_account_valid(),
    false
  ) THEN
    RAISE EXCEPTION 'validation des dossiers reservee a l''administration';
  END IF;

  SELECT count(*) INTO v_en_attente
  FROM public.kyc_documents k
  WHERE k.status = 'pending' AND k.deleted_at IS NULL;

  IF v_en_attente = 0 THEN
    RETURN QUERY
      SELECT
        p.id, p.immutable_id, p.first_name, p.last_name, p.role,
        p.account_status, p.created_at,
        NULL::uuid, NULL::text, NULL::public.gender, NULL::text,
        NULL::timestamptz,
        'aucune'::text
      FROM public.profiles p
      WHERE p.deleted_at IS NULL
        AND p.account_status = 'pending_kyc'
        -- PERF-S (29/11/2026) : la portee n'est demandee que pour un compte
        -- qui porte une candidature avant la salle 3 (la seule qu'elle puisse
        -- ecarter). Memes lignes.
        AND (p.id NOT IN (SELECT c0.profile_id FROM public.candidatures c0
                               WHERE c0.etape <> 'confirmee' AND c0.profile_id IS NOT NULL)
                   OR NOT app_private.compte_candidat_hors_portee(p.id))
        AND private.candidature_permet_depot_piece(p.id)
      ORDER BY p.created_at ASC;
    RETURN;
  END IF;

  RETURN QUERY
    WITH visibles AS (
      SELECT k.*
      FROM public.read_kyc_documents() k
      WHERE k.status = 'pending'
    )
    SELECT
      p.id, p.immutable_id, p.first_name, p.last_name, p.role,
      p.account_status, p.created_at,
      v.id, v.doc_type, v.gender, v.object_key, v.created_at,
      CASE
        WHEN v.id IS NOT NULL THEN 'a_verifier'
        WHEN EXISTS (
          SELECT 1 FROM public.kyc_documents k2
          WHERE k2.profile_id = p.id
            AND k2.status = 'pending'
            AND k2.deleted_at IS NULL
        ) THEN 'non_visible'
        ELSE 'aucune'
      END::text
    FROM public.profiles p
    LEFT JOIN visibles v ON v.profile_id = p.id
    WHERE p.deleted_at IS NULL
      AND (p.account_status = 'pending_kyc' OR v.id IS NOT NULL)
      -- PERF-S (29/11/2026) : meme garde que ci-dessus. Memes lignes.
      AND (p.id NOT IN (SELECT c0.profile_id FROM public.candidatures c0
                             WHERE c0.etape <> 'confirmee' AND c0.profile_id IS NOT NULL)
                 OR NOT app_private.compte_candidat_hors_portee(p.id))
      -- INCIDENT-CANDIDATS : une piece deposee et visible fait entrer le
      -- candidat de salle 1 dans la file.
      AND (v.id IS NOT NULL OR private.candidature_permet_depot_piece(p.id))
    ORDER BY coalesce(v.created_at, p.created_at) ASC;
END;
$function$;

CREATE OR REPLACE FUNCTION public.indicateurs_admin()
 RETURNS TABLE(dossiers_en_attente integer, foyers_sans_enseignant integer, rapports_manquants integer, incidents_24h integer, comptes_echus integer, demandes_en_attente integer)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if NOT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false) then
    raise exception 'centre de commande reserve a l''administration';
  end if;

  return query
  select
    -- Des **personnes** en attente de validation, plus des documents deposes.
    -- L'ancien compte lisait `kyc_documents where status='pending'` et
    -- affichait donc zero pendant que trois enseignants attendaient.
    -- CAND-L1B : un compte candidat de l'autre cote, ou en salle d'examen,
    -- n'est pas compte.
    -- INCIDENT-CANDIDATS : sauf s'il a depose une piece visible du lecteur
    -- (la meme regle que la file `dossiers_en_attente`).
    (select count(*)::int from public.profiles p
      where p.deleted_at is null
        and p.account_status = 'pending_kyc'
        -- PERF-S (29/11/2026) : la portee seulement pour un compte qui porte
        -- une candidature avant la salle 3 ; l'exception du super-administrateur
        -- lue une fois par appel. Memes nombres.
        and (p.id NOT IN (SELECT c0.profile_id FROM public.candidatures c0
                               WHERE c0.etape <> 'confirmee' AND c0.profile_id IS NOT NULL)
                   OR NOT app_private.compte_candidat_hors_portee(p.id))
        and (private.candidature_permet_depot_piece(p.id)
             or exists (
               select 1 from public.kyc_documents k
                where k.profile_id = p.id
                  and k.status = 'pending'
                  and k.deleted_at is null
                  and ((select public.kyc_super_admin_exception_active())
                       or k.gender = (select r.gender from public.profiles r
                                       where r.id = auth.uid() and r.deleted_at is null))))),
    (select count(distinct p.household_id)::int
       from public.profiles p
      where p.role = 'student' and p.deleted_at is null
        and p.account_status in ('active', 'provisional_active')
        and not exists (
          select 1 from public.teacher_student_assignments a
          where a.student_id = p.id and a.ended_at is null)),
    (select count(*)::int from public.sessions s
      where s.status = 'ended' and s.deleted_at is null
        and not exists (
          select 1 from public.lesson_reports r
          where r.session_id = s.id and r.deleted_at is null)),
    (select count(*)::int from public.sessions s
      where s.deleted_at is null
        and s.status in ('tech_failure', 'teacher_absent', 'student_absent')
        and s.updated_at > now() - interval '24 hours'),
    (select count(*)::int
       from public.households hh
       join private.ge_familles_etats(private.ge_jour()) e on e.foyer_id = hh.id
       join public.profiles t on t.id = e.titulaire_id and t.deleted_at is null
      where hh.deleted_at is null
        and not exists (select 1 from private.comptes_officiels o where o.profile_id = t.id)
        and private.ge_acces_echu(t.id)),
    (select count(*)::int from public.matching_requests m
      where m.status = 'pending');
end;
$function$;

CREATE OR REPLACE FUNCTION public.lister_enseignants(p_filtre jsonb DEFAULT '{}'::jsonb, p_tri text DEFAULT 'activite'::text, p_page integer DEFAULT 1)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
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

CREATE OR REPLACE FUNCTION private.ge_signal_actif(p_eleve uuid, p_code text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  -- PERF-S (29/11/2026) : un seul signal d'un eleve, au lieu des six de
  -- private.ge_signaux quand une liste n'en filtre qu'un. Les conditions sont
  -- celles de ge_signaux, qui les lit desormais ici : une seule source. Un code
  -- inconnu, ou une condition nulle, vaut faux (ge_signaux ne le rendait pas).
  -- Une requete par code : son plan est garde d'un appel a l'autre.
  IF p_code = 'paiement_retard' THEN
    RETURN coalesce(private.ge_en_retard(p_eleve), false);
  ELSIF p_code = 'photo_manquante' THEN
    RETURN EXISTS (SELECT 1 FROM public.student_profiles sp
                     JOIN public.profiles p ON p.id = sp.profile_id
                    WHERE sp.profile_id = p_eleve AND sp.student_type = 'minor'
                      AND private.photo_eleve_cle(sp.avatar_storage_key, p.photo_storage_key) IS NULL);
  ELSIF p_code = 'dossier_incomplet' THEN
    RETURN EXISTS (SELECT 1 FROM public.student_profiles sp
                    WHERE sp.profile_id = p_eleve AND sp.onboarding_fait_le IS NULL);
  ELSIF p_code = 'signalement_ouvert' THEN
    RETURN EXISTS (SELECT 1 FROM public.student_concern sc
                    WHERE sc.student_id = p_eleve AND sc.statut <> 'clos');
  ELSIF p_code = 'demande_famille' THEN
    RETURN EXISTS (SELECT 1 FROM public.pauses_eleve pa
                    WHERE pa.student_id = p_eleve AND pa.statut = 'demandee')
           OR EXISTS (SELECT 1 FROM public.demandes_horaires_famille d
                       WHERE d.eleve_id = p_eleve AND d.etat = 'envoyee');
  ELSIF p_code = 'depart_prevu' THEN
    RETURN EXISTS (SELECT 1 FROM public.eleve_departs d
                    WHERE d.eleve_id = p_eleve AND d.annule_le IS NULL AND d.reinscrit_le IS NULL
                      AND d.date_effet > private.ge_jour());
  END IF;
  RETURN false;
END;
$function$;

CREATE OR REPLACE FUNCTION private.ge_signaux(p_eleve uuid)
 RETURNS text[]
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  -- PERF-S (29/11/2026) : chaque condition est lue dans private.ge_signal_actif
  -- (meme texte qu'ici avant). Une condition nulle y vaut faux ; ici elle
  -- n'entrait deja pas dans la liste (FILTER) : meme liste, meme ordre.
  SELECT coalesce(pg_catalog.array_agg(s.code ORDER BY s.ordre) FILTER (WHERE s.actif), '{}'::text[])
    FROM (VALUES
      (1, 'paiement_retard', private.ge_signal_actif(p_eleve, 'paiement_retard')),
      (2, 'photo_manquante', private.ge_signal_actif(p_eleve, 'photo_manquante')),
      (3, 'dossier_incomplet', private.ge_signal_actif(p_eleve, 'dossier_incomplet')),
      (4, 'signalement_ouvert', private.ge_signal_actif(p_eleve, 'signalement_ouvert')),
      (5, 'demande_famille', private.ge_signal_actif(p_eleve, 'demande_famille')),
      (6, 'depart_prevu', private.ge_signal_actif(p_eleve, 'depart_prevu'))
    ) AS s(ordre, code, actif);
$function$;

CREATE OR REPLACE FUNCTION public.lister_eleves(p_vue text, p_recherche text DEFAULT NULL::text, p_filtre jsonb DEFAULT '{}'::jsonb, p_tri text DEFAULT 'nom'::text, p_curseur text DEFAULT NULL::text, p_taille integer DEFAULT 50)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_acteur uuid := private.exiger_capacite('eleves.voir');
  v_contact boolean := coalesce(private.a_capacite('eleves.voir_contact'), false);
  v_masque boolean := public.agent_identite_masquee();
  v_vue text := coalesce(p_vue, 'tous');
  v_tri text := coalesce(p_tri, 'nom');
  v_taille integer := least(greatest(coalesce(p_taille, 50), 1), 100);
  v_rech text := nullif(private.cand_normaliser(p_recherche), '');
  v_filtre jsonb := coalesce(p_filtre, '{}'::jsonb);
  v_type text;
  v_genre text;
  v_signal text;
  v_classe uuid;
  v_foyer uuid;
  v_mes boolean := false;
  v_jour date := private.ge_jour();
  v_cle text;
  v_cid uuid;
  v_res jsonb;
BEGIN
  IF v_vue NOT IN ('tous', 'sans_classe', 'en_classe', 'en_pause', 'suspendus', 'partis') THEN
    RAISE EXCEPTION 'vue inconnue : %', v_vue USING ERRCODE = '22023';
  END IF;
  IF v_tri NOT IN ('nom', 'entree', 'famille') THEN
    RAISE EXCEPTION 'tri inconnu : %', v_tri USING ERRCODE = '22023';
  END IF;
  IF pg_catalog.jsonb_typeof(v_filtre) <> 'object' THEN
    RAISE EXCEPTION 'filtre : un objet est attendu' USING ERRCODE = '22023';
  END IF;
  v_type := v_filtre ->> 'type';
  v_genre := v_filtre ->> 'genre';
  v_signal := v_filtre ->> 'signal';
  IF v_type IS NOT NULL AND v_type NOT IN ('minor', 'autonomous') THEN
    RAISE EXCEPTION 'filtre type inconnu : %', v_type USING ERRCODE = '22023';
  END IF;
  IF v_genre IS NOT NULL AND v_genre NOT IN ('female', 'male') THEN
    RAISE EXCEPTION 'filtre genre inconnu : %', v_genre USING ERRCODE = '22023';
  END IF;
  IF v_signal IS NOT NULL AND v_signal NOT IN ('paiement_retard', 'photo_manquante', 'dossier_incomplet',
       'signalement_ouvert', 'demande_famille', 'depart_prevu', 'absences_repetees', 'evaluation_a_faire',
       'etape_a_confirmer', 'seance_a_rattraper', 'transfert_conseille', 'acces_echu') THEN
    RAISE EXCEPTION 'filtre signal inconnu : %', v_signal USING ERRCODE = '22023';
  END IF;
  BEGIN
    v_classe := (v_filtre ->> 'classe')::uuid;
    v_foyer := (v_filtre ->> 'foyer')::uuid;
    v_mes := coalesce((v_filtre ->> 'mesDossiers')::boolean, false);
  EXCEPTION WHEN OTHERS THEN
    RAISE EXCEPTION 'filtre : valeur illisible (classe, foyer ou mesDossiers)' USING ERRCODE = '22023';
  END;
  IF pg_catalog.length(coalesce(v_rech, '')) < 2 THEN
    v_rech := NULL;
  END IF;
  SELECT c.cle, c.id INTO v_cle, v_cid FROM private.ge_curseur_lire(p_curseur) c;

  WITH b AS (
    SELECT b.eleve_id AS id, b.foyer_id, b.titulaire_id, b.type,
           p.first_name, p.last_name, p.gender, p.immutable_id, private.photo_eleve_cle(sp.avatar_storage_key, p.photo_storage_key) AS photo_storage_key, sp.annee_naissance,
           sp.created_at AS entre, t.first_name AS t_prenom, t.last_name AS t_nom,
           b.phase
      FROM private.ge_eleves_phases(v_jour) b
      JOIN public.profiles p ON p.id = b.eleve_id
      JOIN public.student_profiles sp ON sp.profile_id = b.eleve_id
      LEFT JOIN public.profiles t ON t.id = b.titulaire_id
     WHERE b.officiel
  ), f AS (
    SELECT b.*,
           CASE v_tri
             WHEN 'nom' THEN private.cand_normaliser(coalesce(b.last_name, '') || ' ' || coalesce(b.first_name, ''))
             WHEN 'entree' THEN pg_catalog.lpad(((4102444800000000::bigint)
                                  - (extract(epoch FROM b.entre) * 1000000)::bigint)::text, 20, '0')
             ELSE private.cand_normaliser(coalesce(b.t_nom, '') || ' ' || coalesce(b.t_prenom, '')) || '~'
                  || private.cand_normaliser(coalesce(b.first_name, ''))
           END AS k,
           pg_catalog.count(*) OVER () AS tot
      FROM b
     WHERE (v_vue = 'tous' AND b.phase <> 'parti'
            OR v_vue = 'sans_classe' AND b.phase = 'accepte_sans_classe'
            OR v_vue = 'en_classe' AND b.phase = 'en_classe'
            OR v_vue = 'en_pause' AND b.phase = 'en_pause'
            OR v_vue = 'suspendus' AND b.phase = 'suspendu'
            OR v_vue = 'partis' AND b.phase = 'parti')
       AND (v_type IS NULL OR b.type::text = v_type)
       AND (v_genre IS NULL OR b.gender::text = v_genre)
       AND (v_foyer IS NULL OR b.foyer_id = v_foyer)
       AND (v_classe IS NULL OR EXISTS (SELECT 1 FROM public.groupe_membres m
                                          WHERE m.student_id = b.id AND m.groupe_id = v_classe
                                            AND m.left_at IS NULL))
       -- PERF-S (29/11/2026) : le seul signal filtre, au lieu des six (le
       -- retard de paiement coutait le plus). Meme condition : v_signal est
       -- dans ge_signaux exactement quand ge_signal_actif le dit vrai.
       AND (v_signal IS NULL OR private.ge_signal_actif(b.id, v_signal)
            OR (v_signal = 'acces_echu' AND private.ge_acces_echu(b.titulaire_id)))
       AND (NOT v_mes OR EXISTS (SELECT 1 FROM private.foyer_responsables r
                                  WHERE r.foyer_id = b.foyer_id AND r.clos_le IS NULL
                                    AND r.responsable_id = v_acteur))
       AND (v_rech IS NULL
            OR pg_catalog.strpos(private.cand_normaliser(coalesce(b.first_name, '') || ' ' || coalesce(b.last_name, '')),
                                 v_rech) > 0
            OR pg_catalog.strpos(private.cand_normaliser(coalesce(b.t_prenom, '') || ' ' || coalesce(b.t_nom, '')),
                                 v_rech) > 0
            OR pg_catalog.strpos(pg_catalog.lower(coalesce(b.immutable_id, '')), v_rech) > 0
            OR EXISTS (SELECT 1 FROM public.candidatures c
                        WHERE c.type_code IN ('famille', 'eleve_adulte') AND c.profile_id = b.titulaire_id
                          AND pg_catalog.strpos(pg_catalog.lower(c.reference), v_rech) > 0)
            OR CASE WHEN v_contact THEN
                 pg_catalog.strpos(coalesce(private.cand_normaliser(
                                     public.courriel_adresse_profil(b.titulaire_id)), ''), v_rech) > 0
                 OR pg_catalog.strpos(coalesce(private.cand_normaliser(
                                     public.courriel_adresse_profil(b.id)), ''), v_rech) > 0
               ELSE false END)
  ), pg AS (
    SELECT f.*, pg_catalog.row_number() OVER (ORDER BY f.k, f.id) AS rn
      FROM f
     WHERE v_cle IS NULL OR (f.k, f.id) > (v_cle, v_cid)
     ORDER BY f.k, f.id
     LIMIT v_taille + 1
  ), cn AS MATERIALIZED (
    SELECT n.groupe_id, n.numero FROM app_private.classes_numerotees() n
  )
  SELECT pg_catalog.jsonb_build_object(
           'lignes', coalesce(pg_catalog.jsonb_agg(
             pg_catalog.jsonb_build_object(
               'id', x.id,
               'matricule', x.immutable_id,
               'prenom', CASE WHEN v_masque THEN NULL ELSE x.first_name END,
               'nom', CASE WHEN v_masque THEN NULL ELSE x.last_name END,
               'genre', x.gender::text,
               'type', x.type::text,
               'anneeNaissance', x.annee_naissance,
               'photo', x.photo_storage_key IS NOT NULL,
               'phase', x.phase,
               'sousPhase', NULL,
               'signaux', pg_catalog.to_jsonb(private.ge_signaux(x.id)
                                  || CASE WHEN private.ge_acces_echu(x.titulaire_id)
                                          THEN ARRAY['acces_echu'] ELSE '{}'::text[] END),
               'classe', (SELECT private.ge_classe_json(m.groupe_id, cn.numero, v_masque)
                            FROM public.groupe_membres m
                            JOIN public.groupes g ON g.id = m.groupe_id AND g.ended_at IS NULL
                            LEFT JOIN cn ON cn.groupe_id = g.id
                           WHERE m.student_id = x.id AND m.left_at IS NULL
                           LIMIT 1),
               'famille', CASE WHEN x.foyer_id IS NULL THEN NULL
                               ELSE private.ge_marque_famille(x.foyer_id, v_masque) END,
               'entreLe', x.entre,
               'depart', private.ge_depart_json(x.id))
             ORDER BY x.rn) FILTER (WHERE x.rn <= v_taille), '[]'::jsonb),
           'total', (SELECT pg_catalog.count(*)::integer FROM f),
           'suivant', CASE WHEN pg_catalog.bool_or(x.rn > v_taille)
                           THEN (pg_catalog.array_agg(private.ge_curseur_coder(x.k, x.id) ORDER BY x.rn)
                                   FILTER (WHERE x.rn = v_taille))[1] END,
           'taille', v_taille)
    INTO v_res
    FROM pg x;
  RETURN v_res;
END;
$function$;

REVOKE ALL ON FUNCTION private.ge_signal_actif(uuid, text) FROM PUBLIC;
REVOKE ALL ON FUNCTION private.ge_signal_actif(uuid, text) FROM anon, authenticated, service_role, agent_ro;

-- Apres : le nouveau corps est en place ; proprietaire, SECURITY DEFINER,
-- volatilite, search_path et droits sont ceux de la production du 29/11/2026
-- (CREATE OR REPLACE les conserve ; ceci le prouve).
DO $postflight$
DECLARE
  v record;
  p pg_catalog.pg_proc%ROWTYPE;
  v_com text;
  v_md5_def text;
BEGIN
  FOR v IN SELECT * FROM (VALUES
      ('app_private.compte_candidat_hors_portee(uuid)', '5e3a5e27d00c731eb8f608108c023ea3', true, 's', ARRAY['search_path=""']::text[], '{postgres=X/postgres,authenticated=X/postgres,agent_ro=X/postgres}'),
      ('public.comptes_admin_par_role()', '4b0cca9d1eccfd4af5acc705a733a96f', true, 's', ARRAY['search_path=""']::text[], '{postgres=X/postgres,authenticated=X/postgres}'),
      ('public.dossiers_en_attente()', 'c4ae226435b4a2c971289e63b77939aa', true, 'v', ARRAY['search_path=""']::text[], '{postgres=X/postgres,authenticated=X/postgres}'),
      ('public.indicateurs_admin()', '9cc044ebb22fd42a7169ce6b43a80eb7', true, 'v', ARRAY['search_path=""']::text[], '{postgres=X/postgres,authenticated=X/postgres}'),
      ('public.lister_enseignants(jsonb,text,integer)', 'ee0aaf217e0b0d76c03b388b5802acb4', true, 'v', ARRAY['search_path=""']::text[], '{postgres=X/postgres,authenticated=X/postgres}'),
      ('private.ge_signaux(uuid)', '991f0e68dd8628864737798f5e4903fe', true, 's', ARRAY['search_path=""']::text[], '{postgres=X/postgres}'),
      ('public.lister_eleves(text,text,jsonb,text,text,integer)', 'a0d607b896d9dbc83f94a8a90b4651a7', true, 's', ARRAY['search_path=""']::text[], '{postgres=X/postgres,authenticated=X/postgres}')
    ) AS t(sig, nouveau, secdef, volatile, config, acl) LOOP
    SELECT * INTO p FROM pg_catalog.pg_proc x WHERE x.oid = pg_catalog.to_regprocedure(v.sig);
    IF pg_catalog.md5(p.prosrc) IS DISTINCT FROM v.nouveau THEN
      RAISE EXCEPTION 'PERF-S : nouveau corps absent : %', v.sig;
    END IF;
    IF p.proowner IS DISTINCT FROM 'postgres'::regrole
       OR p.prosecdef IS DISTINCT FROM v.secdef
       OR p.provolatile::text IS DISTINCT FROM v.volatile
       OR p.proconfig IS DISTINCT FROM v.config
       OR p.proacl::text IS DISTINCT FROM v.acl THEN
      RAISE EXCEPTION 'PERF-S : attributs ou droits modifies : % (%, %, %, %)', v.sig, p.prosecdef, p.provolatile, p.proconfig, p.proacl;
    END IF;
  END LOOP;
  -- L'empreinte F86 (md5_functiondef du commentaire) suit le nouveau corps.
  FOR v IN SELECT * FROM (VALUES
      ('public.dossiers_en_attente()', 'dc14a9cfbcc4c3f024af0587df4e07fd'),
      ('public.indicateurs_admin()', 'ac135c669c674b9b215e8a8fdb38bd78'),
      ('public.lister_enseignants(jsonb,text,integer)', '4d9c08eb713fdc8d8adac170c9841222')
    ) AS t(sig, ancien) LOOP
    v_com := pg_catalog.obj_description(pg_catalog.to_regprocedure(v.sig), 'pg_proc');
    v_md5_def := pg_catalog.md5(pg_catalog.pg_get_functiondef(pg_catalog.to_regprocedure(v.sig)));
    IF pg_catalog.strpos(v_com, 'md5_functiondef=' || v_md5_def) > 0 THEN
      CONTINUE;
    END IF;
    IF v_com IS NULL OR pg_catalog.strpos(v_com, 'md5_functiondef=' || v.ancien) = 0 THEN
      RAISE EXCEPTION 'PERF-S : empreinte F86 absente ou perimee : %', v.sig;
    END IF;
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v.sig,
      pg_catalog.replace(v_com, 'md5_functiondef=' || v.ancien, 'md5_functiondef=' || v_md5_def));
  END LOOP;
  -- L'aide nouvelle : privee, aucun droit hors proprietaire (comme ge_signaux).
  SELECT * INTO p FROM pg_catalog.pg_proc x WHERE x.oid = 'private.ge_signal_actif(uuid,text)'::regprocedure;
  IF NOT p.prosecdef OR p.provolatile <> 's' OR p.proconfig IS DISTINCT FROM ARRAY['search_path=""']::text[]
     OR p.proacl::text IS DISTINCT FROM '{postgres=X/postgres}' THEN
    RAISE EXCEPTION 'PERF-S : attributs ou droits de ge_signal_actif inattendus (%)', p.proacl;
  END IF;
END
$postflight$;
