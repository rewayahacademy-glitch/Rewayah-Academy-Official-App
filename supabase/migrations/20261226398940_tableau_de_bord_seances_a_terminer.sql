-- La case du tableau de bord compte les mêmes séances que Qualité et « À terminer » (LISTES-SANS-FIN, point 7, 25/12/2026).
--
-- Elle cherchait seulement l'ancien cahier : une séance dont le point est envoyé y passait pour manquante. Elle lit maintenant
-- private.seances_a_terminer (20261226398930). Ce que la direction a marqué traité n'y compte plus : la case dit le nombre qu'on
-- trouve en l'ouvrant, dans « Ouvertes ».
--
-- Dans indicateurs_admin et indicateurs_direction, une seule ligne change ; le reste est le texte de la production, mot pour mot.
-- Aucune donnée écrite. Rejouable. Scénario : supabase/tests/scenarios_seances_a_terminer.sql.

DO $preflight$
DECLARE
  v record;
  v_def text;
BEGIN
  IF pg_catalog.to_regprocedure('private.seances_a_terminer(uuid)') IS NULL THEN
    RAISE EXCEPTION 'installer d''abord 20261226398930, rien n''est changé';
  END IF;
  FOR v IN SELECT * FROM (VALUES
      ('public.indicateurs_admin()', 'f22d718060f71ba46433dcc2cdb7e219', 'private.nombre_seances_a_terminer('),
      ('public.indicateurs_direction()', '5c0fcfe4575706432e1a9faba38f560e', 'private.nombre_seances_a_terminer(')
    ) AS x(fonction, avant, neuve)
  LOOP
    v_def := pg_catalog.pg_get_functiondef(v.fonction::pg_catalog.regprocedure);
    IF pg_catalog.md5(v_def) <> v.avant AND pg_catalog.strpos(v_def, v.neuve) = 0 THEN
      RAISE EXCEPTION '% a changé (md5 %), rien n''est changé', v.fonction, pg_catalog.md5(v_def);
    END IF;
  END LOOP;
END
$preflight$;

CREATE OR REPLACE FUNCTION private.nombre_seances_a_terminer()
RETURNS integer
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.count(*)::integer
    FROM private.seances_a_terminer() a
   WHERE NOT EXISTS (SELECT 1 FROM public.controles_qualite c
                      WHERE c.type_anomalie = 'rapport_manquant' AND c.ref_id = a.seance AND c.statut = 'traite');
$function$;
COMMENT ON FUNCTION private.nombre_seances_a_terminer() IS
  'Le nombre de seances a terminer que la direction n''a pas marquees traitees : celui de la vue « Ouvertes » de Qualite et du tableau de bord.';
REVOKE ALL ON FUNCTION private.nombre_seances_a_terminer() FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.indicateurs_direction()
 RETURNS TABLE(dossiers_a_valider integer, rapports_manquants integer, incidents_24h integer, comptes_echus integer)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_super boolean;
  v_genre public.gender;
BEGIN
  -- H10-BIS : la garde de public.indicateurs_admin(), au mot pres.
  IF NOT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'centre de commande reserve a l''administration';
  END IF;

  v_super := public.kyc_super_admin_exception_active();
  v_genre := (SELECT r.gender FROM public.profiles r WHERE r.id = auth.uid() AND r.deleted_at IS NULL);

  RETURN QUERY
  SELECT
    -- Les personnes de la file public.dossiers_a_valider() (la page en montre une ligne par personne).
    (SELECT pg_catalog.count(DISTINCT h.profile_id)::integer
       FROM private.h10bis_pieces_hors_parcours(v_super, v_genre) h),
    -- Les trois compteurs suivants : public.indicateurs_admin() (H9-BIS), mot pour mot.
    private.nombre_seances_a_terminer(),
    (SELECT pg_catalog.count(*)::integer FROM public.sessions s
      WHERE s.deleted_at IS NULL
        AND s.status IN ('tech_failure', 'teacher_absent', 'student_absent')
        AND s.updated_at > pg_catalog.now() - interval '24 hours'),
    (SELECT pg_catalog.count(*)::integer
       FROM public.households hh
       JOIN private.ge_familles_etats(private.ge_jour()) e ON e.foyer_id = hh.id
       JOIN public.profiles t ON t.id = e.titulaire_id AND t.deleted_at IS NULL
      WHERE hh.deleted_at IS NULL
        AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = t.id)
        AND private.ge_acces_echu(t.id));
END;
$function$;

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
    private.nombre_seances_a_terminer(),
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

-- L'empreinte écrite dans le commentaire des deux fonctions (liste F86) suit leur nouveau texte.
DO $empreinte$
DECLARE
  v_fonction pg_catalog.regprocedure;
BEGIN
  FOREACH v_fonction IN ARRAY ARRAY['public.indicateurs_admin()', 'public.indicateurs_direction()']::pg_catalog.regprocedure[] LOOP
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_fonction,
      pg_catalog.regexp_replace(pg_catalog.obj_description(v_fonction, 'pg_proc'), 'md5_functiondef=[0-9a-f]{32}',
                                'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(v_fonction))));
  END LOOP;
END
$empreinte$;
