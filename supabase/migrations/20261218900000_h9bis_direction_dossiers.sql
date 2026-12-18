-- H9-BIS (harmonisation du 17/12/2026, directeur : « la base de donnees […] tres efficace, tres performante, rapide
-- et surtout econome » ; « Les pages se chargent tres difficilement »). Premiere migration du lot : les deux lectures
-- du tableau de bord de la direction qui comptent les comptes en attente de validation.
--
-- MESURE (production, lecture seule, extensions.pg_stat_statements, 18/12/2026) :
--   public.indicateurs_admin()      397 appels, 342 ms en moyenne, 9 114 blocs lus en memoire par appel ;
--   public.dossiers_en_attente()    914 appels, 247 ms en moyenne, 6 898 blocs par appel.
-- Le corps installe en production est celui du depot (md5 de prosrc identiques le 18/12/2026).
-- Cause : pour chacun des quelque 750 comptes « pending_kyc » (candidats enseignants), la requete appelle trois fois
-- une fonction par ligne : app_private.compte_candidat_hors_portee (qui relit le role du jeton, l'exception du
-- super-administrateur et le profil du lecteur), private.candidature_permet_depot_piece (une requete sur les
-- candidatures) et, dans la file, un EXISTS sur kyc_documents. Ces trois lectures ne dependent de la ligne que par
-- l'identifiant du compte ; tout le reste (role, exception, genre du lecteur) est le meme pour toute la liste.
--
-- CE QUI CHANGE (memes colonnes, meme ordre, memes lignes, memes nombres, pour tout lecteur ; preuve :
-- supabase/tests/scenarios_h9bis_direction.sql, qui compare l'ancien corps, recopie dans le scenario, au nouveau, pour
-- une direction super-administrateur, une direction non super-administrateur de chaque genre, et dans les deux etats
-- de la file « aucun document en attente » / « documents en attente ») :
--   a. le role du jeton, l'exception du super-administrateur et le genre du lecteur sont lus UNE fois par appel (apres
--      la garde, jamais avant) ;
--   b. la portee de app_private.compte_candidat_hors_portee est ecrite en ligne : le compte est ecarte si le lecteur
--      est administrateur sans l'exception ET que le compte porte une candidature avant la salle 3 d'un autre genre
--      que le sien. (L'ancien « NOT IN (candidatures avant la salle 3) OR NOT hors_portee » se ramene a
--      « NOT hors_portee » : hors_portee implique une telle candidature.)
--   c. la regle de private.candidature_permet_depot_piece est ecrite en ligne et lue par une seule agregation des
--      candidatures par compte, jointe aux comptes (au lieu d'une requete par compte) ;
--   d. les comptes qui portent un document en attente lisible (ou en attente tout court, pour la file) sont lus en
--      une seule fois.
-- Inchange : la garde, la volatilite (VOLATILE : dossiers_en_attente ecrit le journal d'acces de read_kyc_documents),
-- le journal, les colonnes, l'ordre. Les fonctions app_private.compte_candidat_hors_portee et
-- private.candidature_permet_depot_piece restent en place, inchangees (lues par d'autres fonctions).
--
-- MOTS D'EFFACEMENT : DROP 0, DELETE 0, TRUNCATE 0. Aucune donnee ecrite (hors le commentaire F86 des deux fonctions,
-- dont l'empreinte suit le nouveau corps, comme le fait H9). Sans BEGIN ni COMMIT de premier niveau. Rejouable.

DO $preflight$
DECLARE
  v record;
  v_md5 text;
BEGIN
  FOR v IN SELECT * FROM (VALUES
      ('public.indicateurs_admin()', '9cc044ebb22fd42a7169ce6b43a80eb7'),
      ('public.dossiers_en_attente()', 'c4ae226435b4a2c971289e63b77939aa')
    ) AS t(sig, ancien) LOOP
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
     WHERE p.oid = pg_catalog.to_regprocedure(v.sig);
    IF v_md5 IS NULL THEN
      RAISE EXCEPTION 'H9-BIS : fonction absente : %', v.sig;
    END IF;
    IF v_md5 IS DISTINCT FROM v.ancien AND pg_catalog.strpos(
         (SELECT p.prosrc FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v.sig)),
         'H9-BIS') = 0 THEN
      RAISE EXCEPTION 'H9-BIS : corps inattendu de % (md5 %) : la fonction a change depuis le depot', v.sig, v_md5;
    END IF;
  END LOOP;
END
$preflight$;

CREATE OR REPLACE FUNCTION public.indicateurs_admin()
 RETURNS TABLE(dossiers_en_attente integer, foyers_sans_enseignant integer, rapports_manquants integer, incidents_24h integer, comptes_echus integer, demandes_en_attente integer)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  -- H9-BIS : lus une fois par appel (la requete les relisait pour chaque compte en attente).
  v_super boolean;
  v_hors_portee_active boolean;
  v_genre_lecteur public.gender;
begin
  if NOT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false) then
    raise exception 'centre de commande reserve a l''administration';
  end if;

  v_super := public.kyc_super_admin_exception_active();
  -- app_private.compte_candidat_hors_portee : role admin ET pas d'exception de super-administrateur.
  v_hors_portee_active := coalesce(public.app_role() = 'admin', false) AND NOT v_super;
  v_genre_lecteur := (select r.gender from public.profiles r where r.id = auth.uid() and r.deleted_at is null);

  return query
  select
    -- Des **personnes** en attente de validation, plus des documents deposes.
    -- L'ancien compte lisait `kyc_documents where status='pending'` et
    -- affichait donc zero pendant que trois enseignants attendaient.
    -- CAND-L1B : un compte candidat de l'autre cote, ou en salle d'examen,
    -- n'est pas compte.
    -- INCIDENT-CANDIDATS : sauf s'il a depose une piece visible du lecteur
    -- (la meme regle que la file `dossiers_en_attente`).
    -- H9-BIS : memes comptes, sans fonction par compte (voir l'en-tete de la migration).
    (select count(*)::int from public.profiles p
      left join (select c.profile_id,
                        coalesce(pg_catalog.bool_or(c.etape <> 'confirmee'
                                                    AND c.genre IS DISTINCT FROM v_genre_lecteur), false) AS hors_portee,
                        coalesce(pg_catalog.bool_or(NOT (c.etape = 'confirmee'
                                                         OR (c.etape = 'verifications' AND c.issue = 'en_cours'))), false)
                          AS bloque_depot
                   from public.candidatures c
                  where c.profile_id IS NOT NULL
                  group by c.profile_id) ca on ca.profile_id = p.id
      where p.deleted_at is null
        and p.account_status = 'pending_kyc'
        and (NOT v_hors_portee_active OR NOT coalesce(ca.hors_portee, false))
        and (NOT coalesce(ca.bloque_depot, false)
             or p.id in (select k.profile_id from public.kyc_documents k
                          where k.status = 'pending' and k.deleted_at is null
                            and (v_super or k.gender = v_genre_lecteur)))),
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

CREATE OR REPLACE FUNCTION public.dossiers_en_attente()
 RETURNS TABLE(profile_id uuid, immutable_id text, first_name text, last_name text, role app_role, account_status account_status, inscrit_le timestamp with time zone, document_id uuid, doc_type text, document_gender gender, object_key text, depose_le timestamp with time zone, etat_piece text)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_en_attente integer;
  -- H9-BIS : lus une fois par appel (la requete les relisait pour chaque compte en attente).
  v_hors_portee_active boolean;
  v_genre_lecteur public.gender;
BEGIN
  IF NOT coalesce(
    public.app_role() = 'admin' AND public.app_account_valid(),
    false
  ) THEN
    RAISE EXCEPTION 'validation des dossiers reservee a l''administration';
  END IF;

  -- app_private.compte_candidat_hors_portee : role admin ET pas d'exception de super-administrateur.
  v_hors_portee_active := coalesce(public.app_role() = 'admin', false)
                          AND NOT public.kyc_super_admin_exception_active();
  v_genre_lecteur := (select r.gender from public.profiles r where r.id = auth.uid() and r.deleted_at is null);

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
      LEFT JOIN (SELECT c.profile_id,
                        coalesce(pg_catalog.bool_or(c.etape <> 'confirmee'
                                                    AND c.genre IS DISTINCT FROM v_genre_lecteur), false) AS hors_portee,
                        coalesce(pg_catalog.bool_or(NOT (c.etape = 'confirmee'
                                                         OR (c.etape = 'verifications' AND c.issue = 'en_cours'))), false)
                          AS bloque_depot
                   FROM public.candidatures c
                  WHERE c.profile_id IS NOT NULL
                  GROUP BY c.profile_id) ca ON ca.profile_id = p.id
      WHERE p.deleted_at IS NULL
        AND p.account_status = 'pending_kyc'
        -- PERF-S (29/11/2026) : la portee n'est demandee que pour un compte
        -- qui porte une candidature avant la salle 3 (la seule qu'elle puisse
        -- ecarter). Memes lignes. H9-BIS : ecrite en ligne.
        AND (NOT v_hors_portee_active OR NOT coalesce(ca.hors_portee, false))
        AND NOT coalesce(ca.bloque_depot, false)
      ORDER BY p.created_at ASC;
    RETURN;
  END IF;

  RETURN QUERY
    WITH visibles AS (
      SELECT k.*
      FROM public.read_kyc_documents() k
      WHERE k.status = 'pending'
    ), en_attente AS (
      SELECT DISTINCT k2.profile_id
      FROM public.kyc_documents k2
      WHERE k2.status = 'pending'
        AND k2.deleted_at IS NULL
    )
    SELECT
      p.id, p.immutable_id, p.first_name, p.last_name, p.role,
      p.account_status, p.created_at,
      v.id, v.doc_type, v.gender, v.object_key, v.created_at,
      CASE
        WHEN v.id IS NOT NULL THEN 'a_verifier'
        WHEN ea.profile_id IS NOT NULL THEN 'non_visible'
        ELSE 'aucune'
      END::text
    FROM public.profiles p
    LEFT JOIN visibles v ON v.profile_id = p.id
    LEFT JOIN en_attente ea ON ea.profile_id = p.id
    LEFT JOIN (SELECT c.profile_id,
                      coalesce(pg_catalog.bool_or(c.etape <> 'confirmee'
                                                  AND c.genre IS DISTINCT FROM v_genre_lecteur), false) AS hors_portee,
                      coalesce(pg_catalog.bool_or(NOT (c.etape = 'confirmee'
                                                       OR (c.etape = 'verifications' AND c.issue = 'en_cours'))), false)
                        AS bloque_depot
                 FROM public.candidatures c
                WHERE c.profile_id IS NOT NULL
                GROUP BY c.profile_id) ca ON ca.profile_id = p.id
    WHERE p.deleted_at IS NULL
      AND (p.account_status = 'pending_kyc' OR v.id IS NOT NULL)
      -- PERF-S (29/11/2026) : meme garde que ci-dessus. Memes lignes. H9-BIS : ecrite en ligne.
      AND (NOT v_hors_portee_active OR NOT coalesce(ca.hors_portee, false))
      -- INCIDENT-CANDIDATS : une piece deposee et visible fait entrer le
      -- candidat de salle 1 dans la file.
      AND (v.id IS NOT NULL OR NOT coalesce(ca.bloque_depot, false))
    ORDER BY coalesce(v.created_at, p.created_at) ASC;
END;
$function$;

-- Apres : proprietaire, SECURITY DEFINER, volatilite, search_path et droits sont ceux de la production du 18/12/2026
-- (CREATE OR REPLACE les conserve ; ceci le prouve) ; l'empreinte F86 du commentaire suit le nouveau corps.
DO $postflight$
DECLARE
  v record;
  p pg_catalog.pg_proc%ROWTYPE;
  v_com text;
  v_md5_def text;
BEGIN
  FOR v IN SELECT * FROM (VALUES
      ('public.indicateurs_admin()'),
      ('public.dossiers_en_attente()')
    ) AS t(sig) LOOP
    SELECT * INTO p FROM pg_catalog.pg_proc x WHERE x.oid = pg_catalog.to_regprocedure(v.sig);
    IF p.oid IS NULL OR pg_catalog.strpos(p.prosrc, 'H9-BIS') = 0 THEN
      RAISE EXCEPTION 'H9-BIS : nouveau corps absent : %', v.sig;
    END IF;
    IF p.proowner IS DISTINCT FROM 'postgres'::regrole
       OR p.prosecdef IS DISTINCT FROM true
       OR p.provolatile IS DISTINCT FROM 'v'
       OR p.proconfig IS DISTINCT FROM ARRAY['search_path=""']::text[]
       OR p.proacl::text IS DISTINCT FROM '{postgres=X/postgres,authenticated=X/postgres}'
       OR pg_catalog.has_function_privilege('anon', p.oid, 'EXECUTE') THEN
      RAISE EXCEPTION 'H9-BIS : attributs ou droits modifies : % (%, %, %, %)', v.sig, p.prosecdef, p.provolatile,
        p.proconfig, p.proacl;
    END IF;
    v_com := pg_catalog.obj_description(p.oid, 'pg_proc');
    v_md5_def := pg_catalog.md5(pg_catalog.pg_get_functiondef(p.oid));
    IF v_com IS NOT NULL AND pg_catalog.strpos(v_com, 'md5_functiondef=') > 0
       AND pg_catalog.strpos(v_com, 'md5_functiondef=' || v_md5_def) = 0 THEN
      EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v.sig,
        pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9a-f]{32}', 'md5_functiondef=' || v_md5_def));
    END IF;
  END LOOP;
END
$postflight$;
