DO $m$ DECLARE t text := $charge$
-- Aucun regroupement avec une demande individuelle.
CREATE OR REPLACE FUNCTION public.regroupements_c11bis_admin()
 RETURNS SETOF jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  IF NOT coalesce(
    public.app_account_valid() AND public.app_role() = 'admin',
    false
  ) THEN
    RAISE EXCEPTION 'regroupements_reserves_administration'
      USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  WITH demandes AS (
    SELECT
      d.*,
      p.gender,
      CASE p.gender
        WHEN 'male' THEN 'hommes'
        WHEN 'female' THEN 'femmes'
        ELSE NULL
      END AS genre_public,
      sp.niveau_declare AS niveau_actuel,
      CASE WHEN d.niveau_declare IN (
        'debut_lettres', 'lettres_avec_aide', 'lecture_lente',
        'lecture_courante', 'memorisation_partielle'
      ) THEN d.niveau_declare ELSE NULL END AS niveau,
      public.cle_horaire_utc(d.jours, d.heures_locales, d.fuseau_iana) AS cle_utc,
      h.timezone,
      (p.deleted_at IS NULL
       AND p.account_status IN ('active', 'provisional_active')
       AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
       AND h.status = 'active' AND h.deleted_at IS NULL
       AND sp.deleted_at IS NULL
       AND c.actif AND l.actif
       AND NOT EXISTS (
         SELECT 1 FROM public.groupe_membres gm
          WHERE gm.student_id = d.eleve_id AND gm.left_at IS NULL
       )) AS eligible
    FROM public.demandes_horaires_famille d
    JOIN public.profiles p ON p.id = d.eleve_id
    LEFT JOIN public.student_profiles sp ON sp.profile_id = d.eleve_id
    LEFT JOIN public.cohortes_age c
      ON c.code = sp.cohorte AND c.type_public = d.type_public
    LEFT JOIN public.langues_cours l
      ON l.code = d.langue_code AND l.code = sp.langue_cours
    LEFT JOIN public.households h ON h.id = p.household_id
    WHERE d.etat = 'envoyee' AND d.format = 'classe'
  ),
  complets AS (
    SELECT d.*,
      public.c11bis_cle_regroupement(
        d.type_public, d.langue_code, d.jours, d.heures_locales,
        d.fuseau_iana, d.genre_public, d.niveau
      ) AS cle_famille
    FROM demandes d
    WHERE d.eligible
      AND d.genre_public IS NOT NULL
      AND d.niveau IS NOT NULL
  ),
  agr AS (
    SELECT
      public.c11bis_id_regroupement(cle_famille) AS regroupement_id,
      cle_famille,
      type_public,
      langue_code,
      genre_public,
      niveau,
      count(*)::integer AS nombre_eleves,
      CASE type_public
        WHEN 'adulte' THEN public.app_config_int('groupe.capacite_adulte', 6)
        ELSE public.app_config_int('groupe.capacite_enfant', 5)
      END AS quota
    FROM complets
    GROUP BY cle_famille, type_public, langue_code, genre_public, niveau
  ),
  inconnus AS (
    SELECT d.*,
      CASE
        WHEN d.genre_public IS NULL THEN 'genre_inconnu'
        ELSE 'niveau_inconnu'
      END AS motif_incomplet
    FROM demandes d
    WHERE d.eligible
      AND (d.genre_public IS NULL OR d.niveau IS NULL)
  )
  SELECT pg_catalog.jsonb_build_object(
    'regroupement_id', a.regroupement_id,
    'type_public', a.type_public,
    'langue_code', a.langue_code,
    'langue_nom', lc.nom_humain,
    'genre_public', a.genre_public,
    'niveau', a.niveau,
    'fuseau_iana', e.fuseau_iana,
    'occurrences', (
      SELECT coalesce(pg_catalog.jsonb_agg(
        pg_catalog.jsonb_build_object(
          'jour_iso', e.jours[i], 'heure', e.heures_locales[i], 'minute', 0
        ) ORDER BY i
      ), '[]'::jsonb)
      FROM pg_catalog.generate_subscripts(e.jours, 1) AS positions(i)
    ),
    'nombre_eleves', a.nombre_eleves,
    'quota', a.quota,
    'autres_fuseaux', coalesce(e.autres_fuseaux, '[]'::jsonb),
    'peut_creer_classe', a.nombre_eleves >= a.quota,
    'classe', e.classe
  )
  FROM agr a
  JOIN public.langues_cours lc ON lc.code = a.langue_code
  LEFT JOIN LATERAL (
    SELECT c.*,
      CASE WHEN existing.groupe_id IS NULL THEN NULL ELSE
        pg_catalog.jsonb_build_object(
          'classe_id', existing.groupe_id,
          'libelle', existing.libelle,
          'genre_classe', existing.genre_public,
          'peut_affecter_enseignant',
            existing.teacher_id IS NULL
            AND existing.etat = 'en_attente_enseignant'
        ) END AS classe,
      (
        SELECT pg_catalog.jsonb_agg(
          pg_catalog.jsonb_build_object(
            'fuseau', z.timezone,
            'jour_iso', h.heure ->> 'jour_iso',
            'heure', (h.heure ->> 'heure')::integer,
            'minute', (h.heure ->> 'minute')::integer,
            'decalage_jour', (h.heure ->> 'decalage_jour')::integer
          ) ORDER BY z.timezone, (h.heure ->> 'jour_iso')::integer
        )
        FROM (
          SELECT DISTINCT d.timezone
            FROM complets d
           WHERE d.cle_famille = a.cle_famille
             AND d.timezone <> c.fuseau_iana
        ) z
        CROSS JOIN LATERAL pg_catalog.jsonb_array_elements(
          public.traduire_occurrences_fuseau(
            c.jours, c.heures_locales, c.fuseau_iana, z.timezone
          )
        ) h(heure)
      ) AS autres_fuseaux
    FROM LATERAL (
      SELECT d.fuseau_iana, d.jours, d.heures_locales
        FROM complets d
       WHERE d.cle_famille = a.cle_famille
       ORDER BY d.created_at, d.id
       LIMIT 1
    ) c
    LEFT JOIN LATERAL (
      SELECT g.id AS groupe_id, g.libelle, g.genre_public,
             g.teacher_id, g.etat
        FROM public.groupes g
       WHERE g.ended_at IS NULL
         AND g.teacher_id IS NULL
         AND g.etat = 'en_attente_enseignant'
         AND g.type_public = a.type_public
         AND g.langue_code = a.langue_code
         AND g.genre_public = a.genre_public
         AND g.niveau = a.niveau
         AND public.cle_horaire_utc(
           ARRAY(SELECT gc.weekday FROM public.groupe_creneaux gc
                  WHERE gc.groupe_id = g.id ORDER BY gc.weekday, gc.hour_local),
           ARRAY(SELECT gc.hour_local FROM public.groupe_creneaux gc
                  WHERE gc.groupe_id = g.id ORDER BY gc.weekday, gc.hour_local),
           g.timezone_iana
         ) = public.cle_horaire_utc(
           c.jours, c.heures_locales, c.fuseau_iana
         )
       ORDER BY g.created_at, g.id
       LIMIT 1
    ) existing ON true
  ) e ON true

  UNION ALL

  SELECT pg_catalog.jsonb_build_object(
    'regroupement_id', i.id,
    'type_public', i.type_public,
    'langue_code', i.langue_code,
    'langue_nom', lc.nom_humain,
    'genre_public', i.genre_public,
    'niveau', i.niveau,
    'etat', 'a_completer',
    'motif_a_completer', i.motif_incomplet,
    'fuseau_iana', i.fuseau_iana,
    'occurrences', (
      SELECT coalesce(pg_catalog.jsonb_agg(
        pg_catalog.jsonb_build_object(
          'jour_iso', i.jours[j], 'heure', i.heures_locales[j], 'minute', 0
        ) ORDER BY j
      ), '[]'::jsonb)
      FROM pg_catalog.generate_subscripts(i.jours, 1) AS positions(j)
    ),
    'nombre_eleves', 1,
    'quota', CASE i.type_public
      WHEN 'adulte' THEN public.app_config_int('groupe.capacite_adulte', 6)
      ELSE public.app_config_int('groupe.capacite_enfant', 5)
    END,
    'autres_fuseaux', '[]'::jsonb,
    'peut_creer_classe', false,
    'classe', NULL
  )
  FROM inconnus i
  JOIN public.langues_cours lc ON lc.code = i.langue_code

  UNION ALL

  SELECT pg_catalog.jsonb_build_object(
    'regroupement_id', 'g:' || g.id::text,
    'type_public', g.type_public,
    'langue_code', g.langue_code,
    'langue_nom', lc.nom_humain,
    'genre_public', g.genre_public,
    'niveau', g.niveau,
    'fuseau_iana', g.timezone_iana,
    'occurrences', coalesce(slots.valeurs, '[]'::jsonb),
    'nombre_eleves', membres.nombre,
    'quota', g.seuil_max,
    'autres_fuseaux', '[]'::jsonb,
    'peut_creer_classe', false,
    'classe', pg_catalog.jsonb_build_object(
      'classe_id', g.id,
      'libelle', g.libelle,
      'genre_classe', g.genre_public,
      'peut_affecter_enseignant', a.peut_affecter_enseignant
    )
  )
  FROM public.classes_a_confirmer_admin() a
  JOIN public.groupes g ON g.id = a.classe_id
  JOIN public.langues_cours lc ON lc.code = g.langue_code
  LEFT JOIN LATERAL (
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
      'jour_iso', gc.weekday, 'heure', gc.hour_local, 'minute', 0
    ) ORDER BY gc.weekday, gc.hour_local) AS valeurs
    FROM public.groupe_creneaux gc WHERE gc.groupe_id = g.id
  ) slots ON true
  LEFT JOIN LATERAL (
    SELECT count(*)::integer AS nombre
    FROM public.groupe_membres gm
    WHERE gm.groupe_id = g.id AND gm.left_at IS NULL
  ) membres ON true
  ORDER BY 1;
END;
$function$;

-- Aucun regroupement avec une demande individuelle.
CREATE OR REPLACE FUNCTION public.regroupements_demandes_horaires_admin()
 RETURNS TABLE(regroupement_id text, type_public text, langue_code text, fuseau_iana text, jours smallint[], heures_locales smallint[], nombre_eleves integer, quota integer, pret boolean)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not coalesce(public.app_role() = 'admin' and public.app_account_valid(), false) then
    raise exception 'acces reserve a l''administration';
  end if;

  return query
  with preparation as (
    select
      d.*,
      o.fuseau_iana as fuseau_offre,
      o.jours as jours_offre,
      o.heure_locale as heure_offre,
      u.jours_utc,
      u.heures_utc,
      p.deleted_at as profil_supprime,
      p.account_status,
      p.access_until,
      h.status as foyer_status,
      h.deleted_at as foyer_supprime,
      sp.deleted_at as apprentissage_supprime,
      c.actif as cohorte_active,
      l.actif as langue_active,
      not exists (
        select 1 from public.groupe_membres gm
        where gm.student_id = d.eleve_id and gm.left_at is null
      ) as sans_classe_active
    from public.demandes_horaires_famille d
    join public.profiles p on p.id = d.eleve_id
    left join public.households h on h.id = p.household_id
    left join public.student_profiles sp on sp.profile_id = d.eleve_id
    left join public.cohortes_age c on c.code = sp.cohorte
      and c.type_public = d.type_public
    left join public.langues_cours l on l.code = sp.langue_cours
      and l.code = d.langue_code
    left join public.offres_horaires o on o.id = d.offre_id
    left join lateral (
      select
        pg_catalog.array_agg(n.jour_iso order by n.jour_iso, n.heure_locale) as jours_utc,
        pg_catalog.array_agg(n.heure_locale order by n.jour_iso, n.heure_locale) as heures_utc
      from public.creneaux_normalises_utc(d.jours, d.heures_locales, d.fuseau_iana) n
    ) u on d.source = 'personnalisee'
    where d.etat = 'envoyee' and d.format = 'classe'
  ),
  horaires as (
    select
      p.*,
      case when p.source = 'offre' then 'o:' || p.offre_id::text
           else 'p:' || pg_catalog.md5(
             p.type_public || '|' || p.langue_code || '|' ||
             public.cle_horaire_utc(p.jours, p.heures_locales, p.fuseau_iana)
           )
      end as cle,
      case when p.source = 'offre' then p.fuseau_offre else p.fuseau_iana end as fuseau_groupe,
      case when p.source = 'offre' then p.jours_offre else p.jours_utc end as jours_groupe,
      case when p.source = 'offre'
           then pg_catalog.array_fill(p.heure_offre, array[cardinality(p.jours_offre)])
           else p.heures_utc
      end as heures_groupe,
      (p.profil_supprime is null
       and p.account_status in ('active', 'provisional_active')
       and (p.access_until is null or p.access_until > pg_catalog.now())
       and p.foyer_status = 'active' and p.foyer_supprime is null
       and p.apprentissage_supprime is null
       and p.cohorte_active and p.langue_active
       and p.sans_classe_active) as eligible
    from preparation p
  ),
  quotas as (
    select
      h.cle,
      h.type_public,
      h.langue_code,
      pg_catalog.mode() WITHIN GROUP (ORDER BY h.fuseau_groupe) as fuseau_groupe,
      h.jours_groupe,
      h.heures_groupe,
      count(*) filter (where h.eligible)::integer as nombre,
      case h.type_public
        when 'adulte' then public.app_config_int('groupe.capacite_adulte', 6)
        else public.app_config_int('groupe.capacite_enfant', 5)
      end as capacite
    from horaires h
    group by h.cle, h.type_public, h.langue_code,
             h.jours_groupe, h.heures_groupe
  )
  select
    q.cle, q.type_public, q.langue_code, q.fuseau_groupe,
    q.jours_groupe, q.heures_groupe, q.nombre, q.capacite,
    q.nombre >= q.capacite
  from quotas q
  order by q.type_public, q.langue_code, q.cle;
end;
$function$;
$charge$; BEGIN IF pg_catalog.md5(t) <> '5d0733fb475388100ae65f6c05110f5c' THEN RAISE EXCEPTION 'morceau 4 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.moteur_sujets(text,uuid[],uuid[])')) IS DISTINCT FROM '8831d6f3a8634bd4784f5ad388d48d4f' THEN
  RAISE EXCEPTION 'morceau 4 : le morceau 3 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('public.regroupements_demandes_horaires_admin()')) = 'a7ffb21e6795afeb532cc1a0c7d1ed26' THEN
  RAISE EXCEPTION 'morceau 4 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
