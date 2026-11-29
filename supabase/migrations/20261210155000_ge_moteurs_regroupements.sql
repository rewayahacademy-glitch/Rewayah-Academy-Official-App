-- GE V1-S-MOTEURS (6/6) : moteur (c), partie 2 : public.regroupements_conseilles, index, catalogue des gestes.
-- Specification : MOTEURS.md §5.4 (l'algorithme en trois temps), §5.5, §5.7, §3.7 et §4.7 (index).
-- Rien n'est fusionne tout seul : ce sont des propositions que la direction lit et accepte ou non.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('public.profils_semblables(uuid,uuid,text,text,jsonb,text,integer)') IS NULL THEN
    RAISE EXCEPTION 'GE-MOTEURS : migration 20261210154000 absente';
  END IF;
  IF pg_catalog.to_regprocedure('public.regroupements_conseilles(jsonb,text,integer)') IS NOT NULL THEN
    RAISE EXCEPTION 'GE-MOTEURS : regroupements_conseilles deja installee';
  END IF;
END
$preflight$;

-- Index (§3.7, §4.7, §5.7). Les autres existent deja (groupes_teacher_actif_idx, weekly_availability_unique, etc.).
CREATE INDEX IF NOT EXISTS groupes_ouvertes_public_genre_idx ON public.groupes (type_public, genre_public) WHERE ended_at IS NULL;
CREATE INDEX IF NOT EXISTS student_profiles_classement_idx ON public.student_profiles (student_type, langue_cours, niveau_declare) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS candidatures_en_cours_idx ON public.candidatures (id) WHERE issue = 'en_cours';
CREATE INDEX IF NOT EXISTS sessions_groupe_enseignant_tenues_idx ON public.sessions (groupe_id, started_at) WHERE deleted_at IS NULL AND status = 'ended';

CREATE FUNCTION public.regroupements_conseilles(
  p_filtres jsonb DEFAULT '{}'::jsonb,
  p_curseur text DEFAULT NULL,
  p_taille integer DEFAULT 20
) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' SET jit = off
AS $f$
DECLARE
  v_cfg jsonb := private.moteur_sim_cfg();
  v_ws numeric[] := private.moteur_poids_saisons();
  v_tol integer := (private.moteur_reglage('moteur.horaire.tolerance_minutes') #>> '{}')::integer;
  v_bloq integer := (private.moteur_reglage('moteur.classes.ecart_tranches_bloquant') #>> '{}')::integer;
  v_seuil_voisin numeric := (private.moteur_reglage('moteur.regroupement.seuil_voisin') #>> '{}')::numeric;
  v_voisins_max integer := (private.moteur_reglage('moteur.regroupement.voisins_max') #>> '{}')::integer;
  v_pg jsonb := private.moteur_reglage('moteur.regroupement.poids_groupes');
  v_tniv jsonb := private.moteur_reglage('moteur.niveau.notes_par_ecart');
  v_cap_e integer := public.app_config_int('groupe.capacite_enfant', 5);
  v_cap_a integer := public.app_config_int('groupe.capacite_adulte', 6);
  v_min integer := public.app_config_int('groupe.minimum_lancement', 3);
  v_masque boolean := coalesce(public.agent_identite_masquee(), false);
  v_all private.moteur_sujet_t[]; v_gk text[]; v_ck text[]; v_ap boolean[]; v_mq text[];
  v_id uuid[]; v_sorte text[]; v_en boolean[]; v_foy uuid[]; v_coh integer[]; v_ph boolean[];
  n integer; i integer; j integer; k integer; vx integer; vy integer;
  -- groupes (paralleles)
  g_key text[] := '{}'; g_cle text[] := '{}'; g_ap boolean[] := '{}'; g_a integer[] := '{}'; g_b integer[] := '{}';
  g_state text[] := '{}'; g_pk jsonb[] := '{}'; g_nb jsonb[] := '{}'; g_cl jsonb[] := '{}'; g_cote text[] := '{}';
  g_oldest timestamptz[] := '{}'; g_mq text[] := '{}';
  ng integer := 0; gi integer; gj integer;
  q integer[]; df integer[]; cur integer[]; pk jsonb[]; v_cap integer; v_fr boolean; v_age boolean; v_full boolean; xs private.moteur_sujet_t;
  v_first private.moteur_sujet_t; v_other private.moteur_sujet_t; v_c private.moteur_sujet_t;
  v_sim numeric; v_s1 numeric[]; v_s2 numeric[]; v_nl jsonb; v_comp jsonb; v_cands jsonb; v_pm jsonb;
  v_ord jsonb; v_page jsonb; v_cur jsonb; v_cur_rang integer := 0; v_compte jsonb; v_out jsonb := '[]'::jsonb;
  v_classes jsonb; v_cf jsonb; v_gl jsonb[] := '{}'; rec record; v_rank integer;
  v_ft_public text; v_ft_cote text; v_ft_langue text; v_ft_etat text;
  v_membres jsonb; v_prereq jsonb; v_pr_all jsonb; p jsonb; v_ecarts jsonb; v_m integer[]; v_best text; v_np integer;
BEGIN
  PERFORM private.moteur_garde('classes.voir');
  PERFORM private.moteur_garde('classes.gerer');
  IF p_taille IS NULL OR p_taille NOT BETWEEN 1 AND 50 OR pg_catalog.jsonb_typeof(coalesce(p_filtres, '{}'::jsonb)) <> 'object' THEN
    RAISE EXCEPTION 'MoteurParametresInvalides' USING ERRCODE = '22023';
  END IF;
  v_cur := private.moteur_curseur_lire(p_curseur);
  v_cur_rang := coalesce((v_cur ->> 'r')::integer, 0);
  v_ft_public := p_filtres ->> 'type_public'; v_ft_cote := p_filtres ->> 'cote';
  v_ft_langue := p_filtres ->> 'langue'; v_ft_etat := p_filtres ->> 'etat';

  -- Temps 1 : groupes exacts, par cle (un seul passage)
  SELECT pg_catalog.array_agg(g.sujet ORDER BY g.groupe_cle, (g.sujet).cohorte_ordre NULLS LAST, (g.sujet).demande_le, (g.sujet).id),
         pg_catalog.array_agg(g.groupe_cle ORDER BY g.groupe_cle, (g.sujet).cohorte_ordre NULLS LAST, (g.sujet).demande_le, (g.sujet).id),
         pg_catalog.array_agg(g.cle ORDER BY g.groupe_cle, (g.sujet).cohorte_ordre NULLS LAST, (g.sujet).demande_le, (g.sujet).id),
         pg_catalog.array_agg(g.a_preciser ORDER BY g.groupe_cle, (g.sujet).cohorte_ordre NULLS LAST, (g.sujet).demande_le, (g.sujet).id),
         pg_catalog.array_agg(g.manques ORDER BY g.groupe_cle, (g.sujet).cohorte_ordre NULLS LAST, (g.sujet).demande_le, (g.sujet).id),
         pg_catalog.array_agg((g.sujet).id ORDER BY g.groupe_cle, (g.sujet).cohorte_ordre NULLS LAST, (g.sujet).demande_le, (g.sujet).id),
         pg_catalog.array_agg((g.sujet).sorte ORDER BY g.groupe_cle, (g.sujet).cohorte_ordre NULLS LAST, (g.sujet).demande_le, (g.sujet).id),
         pg_catalog.array_agg((g.sujet).type_public = 'enfant' ORDER BY g.groupe_cle, (g.sujet).cohorte_ordre NULLS LAST, (g.sujet).demande_le, (g.sujet).id),
         pg_catalog.array_agg((g.sujet).foyer ORDER BY g.groupe_cle, (g.sujet).cohorte_ordre NULLS LAST, (g.sujet).demande_le, (g.sujet).id),
         pg_catalog.array_agg((g.sujet).cohorte_ordre ORDER BY g.groupe_cle, (g.sujet).cohorte_ordre NULLS LAST, (g.sujet).demande_le, (g.sujet).id),
         pg_catalog.array_agg((g.sujet).photo ORDER BY g.groupe_cle, (g.sujet).cohorte_ordre NULLS LAST, (g.sujet).demande_le, (g.sujet).id)
    INTO v_all, v_gk, v_ck, v_ap, v_mq, v_id, v_sorte, v_en, v_foy, v_coh, v_ph
    FROM private.moteur_groupage() g;
  n := coalesce(pg_catalog.cardinality(v_all), 0);

  -- les classes ouvertes avec de la place, par cle (R2 du 10/10)
  SELECT coalesce(pg_catalog.jsonb_object_agg(z.cle, z.l), '{}'::jsonb) INTO v_classes FROM (
    SELECT private.moteur_cle_regroupement(c.type_public, CASE c.genre_public WHEN 'hommes' THEN 'male' WHEN 'femmes' THEN 'female' END,
             c.langue_code, c.m, c.niveau_texte) AS cle,
           pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('classe_id', c.id, 'places', c.seuil_max - c.effectif) ORDER BY c.created_at, c.id) AS l
      FROM private.moteur_classes() c
     WHERE c.effectif < c.seuil_max AND c.genre_public IN ('hommes', 'femmes')
     GROUP BY 1) z WHERE z.cle IS NOT NULL;

  -- les runs de groupe
  i := 1;
  WHILE i <= n LOOP
    j := i;
    WHILE j < n AND v_gk[j + 1] = v_gk[i] LOOP j := j + 1; END LOOP;
    ng := ng + 1;
    g_key := g_key || v_gk[i]; g_cle := g_cle || v_ck[i]; g_ap := g_ap || v_ap[i]; g_a := g_a || i; g_b := g_b || j;
    g_cote := g_cote || coalesce((pg_catalog.string_to_array(v_ck[i], '|'))[2], '?');
    g_mq := g_mq || (SELECT coalesce(pg_catalog.string_agg(DISTINCT m, ',' ORDER BY m), '')
                       FROM pg_catalog.unnest(v_mq[i:j]) mm, LATERAL pg_catalog.unnest(pg_catalog.string_to_array(mm, ',')) m WHERE m <> '');
    g_oldest := g_oldest || (SELECT pg_catalog.min(s.demande_le) FROM pg_catalog.unnest(v_all[i:j]) s);
    i := j + 1;
  END LOOP;

  -- Temps 2 : les paquets d'un groupe exact (R3 du 10/10)
  FOR gi IN 1 .. ng LOOP
    pk := '{}'; g_nb := g_nb || '[]'::jsonb; g_cl := g_cl || '[]'::jsonb;
    IF g_ap[gi] THEN
      g_state := g_state || 'a_preciser'::text; g_pk := g_pk || '[]'::jsonb;
      CONTINUE;
    END IF;
    v_cap := CASE WHEN (v_all[g_a[gi]]).type_public = 'adulte' THEN v_cap_a ELSE v_cap_e END;
    q := ARRAY(SELECT g FROM pg_catalog.generate_series(g_a[gi], g_b[gi]) g);
    df := '{}'; cur := '{}';
    LOOP
      IF coalesce(pg_catalog.cardinality(q), 0) = 0 THEN
        IF coalesce(pg_catalog.cardinality(cur), 0) > 0 THEN
          pk := pk || pg_catalog.jsonb_build_object('membres', to_jsonb(cur)); cur := '{}';
        END IF;
        EXIT WHEN coalesce(pg_catalog.cardinality(df), 0) = 0;
        q := df; df := '{}';
        CONTINUE;
      END IF;
      vx := q[1]; q := q[2:pg_catalog.cardinality(q)];
      IF coalesce(pg_catalog.cardinality(cur), 0) = 0 THEN
        cur := ARRAY[vx];
      ELSE
        v_full := pg_catalog.cardinality(cur) >= v_cap;
        v_fr := v_en[vx] AND v_foy[vx] IS NOT NULL
                AND EXISTS (SELECT 1 FROM pg_catalog.unnest(cur) c WHERE v_en[c] AND v_foy[c] = v_foy[vx]);
        v_age := v_en[vx] AND v_bloq > 0 AND v_coh[vx] IS NOT NULL AND v_coh[cur[1]] IS NOT NULL
                 AND pg_catalog.abs(v_coh[vx] - v_coh[cur[1]]) >= v_bloq;
        IF v_full OR v_age THEN
          pk := pk || pg_catalog.jsonb_build_object('membres', to_jsonb(cur));
          cur := '{}';
          q := df || ARRAY[vx] || q; df := '{}';
        ELSIF v_fr THEN
          df := df || vx;
        ELSE
          cur := cur || vx;
        END IF;
      END IF;
    END LOOP;
    -- etat de chaque paquet
    g_pk := g_pk || (SELECT coalesce(pg_catalog.jsonb_agg(p2 || pg_catalog.jsonb_build_object(
        'taille', pg_catalog.jsonb_array_length(p2 -> 'membres'),
        'etat', CASE WHEN pg_catalog.jsonb_array_length(p2 -> 'membres') >= v_min THEN 'prete' ELSE 'incomplete' END,
        'manque', greatest(v_min - pg_catalog.jsonb_array_length(p2 -> 'membres'), 0), 'complements', '[]'::jsonb) ORDER BY o), '[]'::jsonb)
      FROM pg_catalog.unnest(pk) WITH ORDINALITY u(p2, o));
    g_state := g_state || 'prete'::text;
  END LOOP;

  -- Temps 3 : voisins (groupes exacts du meme bloc) et complements des paquets incomplets
  FOR gi IN 1 .. ng LOOP
    CONTINUE WHEN g_ap[gi];
    v_first := v_all[g_a[gi]];
    v_nl := '[]'::jsonb;
    FOR gj IN 1 .. ng LOOP
      CONTINUE WHEN gj = gi OR g_ap[gj];
      v_other := v_all[g_a[gj]];
      CONTINUE WHEN v_other.type_public IS DISTINCT FROM v_first.type_public OR g_cote[gj] IS DISTINCT FROM g_cote[gi]
                    OR v_other.langue IS DISTINCT FROM v_first.langue;
      v_s1 := private.moteur_s_plat(v_first.voeu_m, v_other.voeu_m, v_tol, v_ws);
      CONTINUE WHEN v_s1 IS NULL;
      v_sim := ((v_pg ->> 'horaire')::numeric * v_s1[1]
                + (v_pg ->> 'niveau')::numeric * private.moteur_note_ecart(v_tniv, pg_catalog.abs(v_first.niveau_n - v_other.niveau_n)))
               / ((v_pg ->> 'horaire')::numeric + (v_pg ->> 'niveau')::numeric);
      IF v_sim >= v_seuil_voisin THEN
        v_nl := v_nl || pg_catalog.jsonb_build_object('gj', gj, 'sim', v_sim, 'cle', g_key[gj],
          'ecarts', (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('code', e.c)), '[]'::jsonb) FROM (VALUES
            (1, 'HORAIRE_DECALE', pg_catalog.round(v_s1[1], 4) < 1), (2, 'HORAIRE_DECALE_SELON_SAISON', pg_catalog.round(v_s1[2], 4) <> pg_catalog.round(v_s1[3], 4)),
            (3, 'NIVEAU_VOISIN', v_first.niveau_n IS DISTINCT FROM v_other.niveau_n)) e(o, c, ok) WHERE e.ok),
          '_o', pg_catalog.lpad(((1 - v_sim) * 100000000)::bigint::text, 12, '0') || g_key[gj]);
      END IF;
    END LOOP;
    SELECT coalesce(pg_catalog.jsonb_agg(z.x - '_o' ORDER BY z.x ->> '_o'), '[]'::jsonb) INTO v_nl
      FROM (SELECT x FROM pg_catalog.jsonb_array_elements(v_nl) e(x) ORDER BY x ->> '_o' LIMIT v_voisins_max) z;
    g_nb[gi] := v_nl;

    -- complements : les membres des voisins et des groupes « a preciser » du meme bloc
    pk := ARRAY(SELECT z.x FROM pg_catalog.jsonb_array_elements(g_pk[gi]) z(x));
    FOR k IN 1 .. coalesce(pg_catalog.cardinality(pk), 0) LOOP
      CONTINUE WHEN pk[k] ->> 'etat' <> 'incomplete';
      v_cap := CASE WHEN v_first.type_public = 'adulte' THEN v_cap_a ELSE v_cap_e END;
      v_membres := pk[k] -> 'membres';
      v_cands := '[]'::jsonb;
      FOR gj IN 1 .. ng LOOP
        CONTINUE WHEN gj = gi;
        CONTINUE WHEN NOT (g_ap[gj] OR EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(v_nl) z(x) WHERE (z.x ->> 'gj')::integer = gj));
        v_other := v_all[g_a[gj]];
        CONTINUE WHEN v_other.type_public IS DISTINCT FROM v_first.type_public OR g_cote[gj] IS DISTINCT FROM g_cote[gi]
                      OR g_cote[gj] = '?' OR v_other.langue IS DISTINCT FROM v_first.langue OR v_other.langue IS NULL;
        FOR vy IN g_a[gj] .. g_b[gj] LOOP
          v_c := v_all[vy];
          v_sim := (SELECT pg_catalog.avg((private.moteur_sim(v_all[(m.x)::integer], v_c, v_cfg, v_ws, false) ->> 'score')::numeric)
                      FROM pg_catalog.jsonb_array_elements_text(v_membres) m(x));
          v_cands := v_cands || pg_catalog.jsonb_build_object('i', vy, 'sim', v_sim,
            '_o', pg_catalog.lpad(((1 - v_sim) * 100000000)::bigint::text, 12, '0') || pg_catalog.to_char(v_c.demande_le AT TIME ZONE 'UTC', 'YYYYMMDDHH24MISSUS') || v_c.id::text);
        END LOOP;
      END LOOP;
      v_comp := '[]'::jsonb;
      FOR rec IN SELECT z.x FROM pg_catalog.jsonb_array_elements(v_cands) z(x) ORDER BY z.x ->> '_o' LOOP
        EXIT WHEN pg_catalog.jsonb_array_length(v_membres) + pg_catalog.jsonb_array_length(v_comp) >= v_cap;
        v_c := v_all[(rec.x ->> 'i')::integer];
        -- fratrie et ecart de tranche avec le paquet et avec les complements deja choisis
        CONTINUE WHEN v_c.type_public = 'enfant' AND v_c.foyer IS NOT NULL AND (
          EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements_text(v_membres) m(x) WHERE v_en[m.x::integer] AND v_foy[m.x::integer] = v_c.foyer)
          OR EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(v_comp) m(x) WHERE v_en[(m.x ->> 'i')::integer] AND v_foy[(m.x ->> 'i')::integer] = v_c.foyer));
        CONTINUE WHEN v_c.type_public = 'enfant' AND v_bloq > 0 AND v_c.cohorte_ordre IS NOT NULL
                      AND v_coh[(v_membres ->> 0)::integer] IS NOT NULL
                      AND pg_catalog.abs(v_c.cohorte_ordre - v_coh[(v_membres ->> 0)::integer]) >= v_bloq;
        v_s1 := CASE WHEN v_c.voeu_mode = 'demande' THEN private.moteur_s_plat(v_first.voeu_m, v_c.voeu_m, v_tol, v_ws) END;
        v_ecarts := (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('code', e.c)), '[]'::jsonb) FROM (VALUES
            (1, 'HORAIRE_DECALE', v_s1 IS NOT NULL AND pg_catalog.round(v_s1[1], 4) < 1),
            (2, 'HORAIRE_DECALE_SELON_SAISON', v_s1 IS NOT NULL AND pg_catalog.round(v_s1[2], 4) <> pg_catalog.round(v_s1[3], 4)),
            (3, 'HORAIRE_PAR_MOMENTS', v_c.voeu_mode = 'moments'),
            (4, 'HORAIRE_A_PRECISER', v_c.voeu_mode NOT IN ('demande', 'moments')),
            (5, 'NIVEAU_VOISIN', v_c.niveau_n IS NOT NULL AND v_c.niveau_n IS DISTINCT FROM v_first.niveau_n),
            (6, 'NIVEAU_A_PRECISER', v_c.niveau_n IS NULL)) e(o, c, ok) WHERE e.ok);
        v_comp := v_comp || pg_catalog.jsonb_build_object('i', (rec.x ->> 'i')::integer, 'sorte', v_c.sorte, 'id', v_c.id,
          'similarite', pg_catalog.round((rec.x ->> 'sim')::numeric, 4), 'ecarts', v_ecarts);
      END LOOP;
      IF pg_catalog.jsonb_array_length(v_comp) > 0 THEN
        pk[k] := pk[k] || pg_catalog.jsonb_build_object('complements', v_comp,
          'etat', CASE WHEN pg_catalog.jsonb_array_length(v_membres) + pg_catalog.jsonb_array_length(v_comp) >= v_min THEN 'prete_avec_ecarts' ELSE 'incomplete' END,
          'manque', greatest(v_min - pg_catalog.jsonb_array_length(v_membres) - pg_catalog.jsonb_array_length(v_comp), 0));
      END IF;
    END LOOP;
    g_pk[gi] := (SELECT coalesce(pg_catalog.jsonb_agg(z ORDER BY o), '[]'::jsonb) FROM pg_catalog.unnest(pk) WITH ORDINALITY u(z, o));
    -- l'etat du groupe : la meilleure de ses propositions
    g_state[gi] := CASE WHEN EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(g_pk[gi]) z(x) WHERE z.x ->> 'etat' = 'prete') THEN 'prete'
                        WHEN EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(g_pk[gi]) z(x) WHERE z.x ->> 'etat' = 'prete_avec_ecarts') THEN 'prete_avec_ecarts'
                        ELSE 'incomplete' END;
  END LOOP;

  -- L'ordre : prete, prete_avec_ecarts, incomplete, a_preciser ; puis taille decroissante, plus ancienne demande, cle
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('gi', z.gi, 'etat', z.etat, 'rang', z.rang) ORDER BY z.rang), '[]'::jsonb)
    INTO v_ord FROM (
      SELECT g.gi, g_state[g.gi] AS etat,
             (pg_catalog.row_number() OVER (ORDER BY CASE g_state[g.gi] WHEN 'prete' THEN 1 WHEN 'prete_avec_ecarts' THEN 2 WHEN 'incomplete' THEN 3 ELSE 4 END,
                (g_b[g.gi] - g_a[g.gi]) DESC, g_oldest[g.gi], g_key[g.gi]))::integer AS rang
        FROM pg_catalog.generate_series(1, ng) g(gi)
       WHERE (v_ft_public IS NULL OR (v_all[g_a[g.gi]]).type_public = v_ft_public)
         AND (v_ft_cote IS NULL OR g_cote[g.gi] = v_ft_cote)
         AND (v_ft_langue IS NULL OR (v_all[g_a[g.gi]]).langue = v_ft_langue)
         AND (v_ft_etat IS NULL OR g_state[g.gi] = v_ft_etat)) z;
  SELECT pg_catalog.jsonb_build_object(
           'prete', pg_catalog.count(*) FILTER (WHERE x ->> 'etat' = 'prete'),
           'prete_avec_ecarts', pg_catalog.count(*) FILTER (WHERE x ->> 'etat' = 'prete_avec_ecarts'),
           'incomplete', pg_catalog.count(*) FILTER (WHERE x ->> 'etat' = 'incomplete'),
           'a_preciser', pg_catalog.count(*) FILTER (WHERE x ->> 'etat' = 'a_preciser'))
    INTO v_compte FROM pg_catalog.jsonb_array_elements(v_ord) x;

  SELECT coalesce(pg_catalog.jsonb_agg(q.x ORDER BY (q.x ->> 'rang')::integer), '[]'::jsonb) INTO v_page FROM (
    SELECT x FROM pg_catalog.jsonb_array_elements(v_ord) e(x) WHERE (x ->> 'rang')::integer > v_cur_rang
     ORDER BY (x ->> 'rang')::integer LIMIT p_taille + 1) q;

  FOR rec IN SELECT q.x FROM pg_catalog.jsonb_array_elements(v_page) WITH ORDINALITY q(x, o) WHERE q.o <= p_taille ORDER BY q.o LOOP
    gi := (rec.x ->> 'gi')::integer;
    v_first := v_all[g_a[gi]];
    v_pr_all := '[]'::jsonb;
    v_out := v_out || pg_catalog.jsonb_build_object(
      'groupe_cle', g_key[gi], 'a_preciser', g_ap[gi], 'etat', g_state[gi], 'rang', (rec.x ->> 'rang')::integer,
      'cle', pg_catalog.jsonb_build_object('type_public', v_first.type_public, 'cote', nullif(g_cote[gi], '?'),
        'langue', v_first.langue, 'niveau', v_first.niveau_declare,
        'creneaux', CASE WHEN g_ap[gi] THEN '[]'::jsonb ELSE (
           SELECT coalesce(pg_catalog.jsonb_agg(c.x || pg_catalog.jsonb_build_object('fuseau_reference', v_first.fuseau)), '[]'::jsonb)
             FROM pg_catalog.jsonb_array_elements(v_first.voeu_creneaux) c(x)) END),
      'manques', CASE WHEN g_ap[gi] THEN (SELECT coalesce(pg_catalog.jsonb_agg(m), '[]'::jsonb) FROM pg_catalog.unnest(pg_catalog.string_to_array(g_mq[gi], ',')) m WHERE m <> '') ELSE '[]'::jsonb END,
      'taille', g_b[gi] - g_a[gi] + 1,
      'capacite', CASE WHEN v_first.type_public = 'adulte' THEN v_cap_a ELSE v_cap_e END, 'minimum', v_min,
      'plus_ancienne_demande', (g_oldest[gi] AT TIME ZONE 'UTC')::date,
      'classes_ouvertes_meme_cle', CASE WHEN g_ap[gi] THEN '[]'::jsonb ELSE coalesce(v_classes -> g_cle[gi], '[]'::jsonb) END,
      'propositions', (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
          'etat', p2 ->> 'etat', 'taille', (p2 ->> 'taille')::integer, 'manque', (p2 ->> 'manque')::integer,
          'membres', (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('sorte', v_sorte[m.x::integer], 'id', v_id[m.x::integer]) ORDER BY m.o)
                        FROM pg_catalog.jsonb_array_elements_text(p2 -> 'membres') WITH ORDINALITY m(x, o)),
          'prets', pz.prets, 'prerequis', pz.prerequis,
          'complements', (SELECT coalesce(pg_catalog.jsonb_agg(c.x - 'i'), '[]'::jsonb) FROM pg_catalog.jsonb_array_elements(p2 -> 'complements') c(x))
        ) ORDER BY o), '[]'::jsonb) FROM pg_catalog.jsonb_array_elements(g_pk[gi]) WITH ORDINALITY u(p2, o)
          CROSS JOIN LATERAL (
            SELECT (pg_catalog.count(DISTINCT q.i) FILTER (WHERE pg_catalog.jsonb_array_length(q.pr) = 0))::integer AS prets,
                   coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('id', v_id[q.i], 'code', e.x ->> 'code')) FILTER (WHERE e.x IS NOT NULL), '[]'::jsonb) AS prerequis
              FROM (SELECT m.x::integer AS i,
                           private.moteur_prerequis(v_sorte[m.x::integer], CASE WHEN v_en[m.x::integer] THEN 'enfant' ELSE 'adulte' END,
                             v_ph[m.x::integer], 'x', true, v_foy[m.x::integer], NULL, false, 'placement') AS pr
                      FROM pg_catalog.jsonb_array_elements_text(p2 -> 'membres') m(x)) q
              LEFT JOIN LATERAL pg_catalog.jsonb_array_elements(q.pr) e(x) ON true) pz),
      'voisins', (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('groupe_cle', g_key[(z.x ->> 'gj')::integer],
                    'similarite', pg_catalog.round((z.x ->> 'sim')::numeric, 4), 'ecarts', z.x -> 'ecarts') ORDER BY z.o), '[]'::jsonb)
                    FROM pg_catalog.jsonb_array_elements(g_nb[gi]) WITH ORDINALITY z(x, o)),
      'membres_apercu', (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('sorte', (v_all[m]).sorte, 'id', (v_all[m]).id,
                    'prenom', CASE WHEN v_masque AND (v_all[m]).sorte = 'eleve' THEN NULL ELSE (v_all[m]).prenom END,
                    'nom', CASE WHEN v_masque THEN NULL ELSE (v_all[m]).nom END, 'tranche', (v_all[m]).cohorte) ORDER BY m), '[]'::jsonb)
                    FROM pg_catalog.generate_series(g_a[gi], least(g_b[gi], g_a[gi] + 7)) m));
  END LOOP;

  RETURN pg_catalog.jsonb_build_object(
    'moteur', pg_catalog.jsonb_build_object('nom', 'regroupements_conseilles', 'version', private.moteur_version(),
      'reglages', private.moteur_reglages_empreinte(),
      'calcule_le', pg_catalog.to_char(pg_catalog.clock_timestamp() AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
      'jour_academie', private.jour_academie()),
    'meta', pg_catalog.jsonb_build_object('personnes', n, 'groupes', pg_catalog.jsonb_array_length(v_ord), 'compte', v_compte),
    'groupes', v_out,
    'page', pg_catalog.jsonb_build_object('taille', p_taille, 'fin', pg_catalog.jsonb_array_length(v_page) <= p_taille,
      'curseur_suivant', CASE WHEN pg_catalog.jsonb_array_length(v_page) > p_taille THEN
        private.moteur_curseur_ecrire(pg_catalog.jsonb_build_object('v', private.moteur_version(),
          'e', private.moteur_reglages_empreinte(), 'r', (v_page -> (p_taille - 1) ->> 'rang')::integer)) ELSE NULL END));
END;
$f$;

DO $postflight$
DECLARE
  v_f regprocedure := 'public.regroupements_conseilles(jsonb,text,integer)'::regprocedure;
  v_role text;
BEGIN
  ALTER FUNCTION public.regroupements_conseilles(jsonb, text, integer) OWNER TO postgres;
  REVOKE ALL ON FUNCTION public.regroupements_conseilles(jsonb, text, integer) FROM PUBLIC, anon, service_role;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    REVOKE ALL ON FUNCTION public.regroupements_conseilles(jsonb, text, integer) FROM agent_ro;
  END IF;
  GRANT EXECUTE ON FUNCTION public.regroupements_conseilles(jsonb, text, integer) TO authenticated;
  FOREACH v_role IN ARRAY ARRAY['anon', 'service_role'] LOOP
    IF pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'GE-MOTEURS : % peut executer regroupements_conseilles', v_role;
    END IF;
  END LOOP;
END
$postflight$;

COMMENT ON FUNCTION public.regroupements_conseilles(jsonb, text, integer) IS
  'V1-S-MOTEURS: guard_type=CAPACITE:classes.gerer; moteur (c) MOTEURS.md §5.4 : toutes les personnes sans classe rangees en groupes et propositions de classe ; lecture seule STABLE ; date=2026-11-29.';

-- Le catalogue des gestes (CONTRAT-V1 §1.9), seulement si le socle est installe (INSERT ... ON CONFLICT DO NOTHING).
DO $catalogue$
BEGIN
  IF pg_catalog.to_regclass('private.gestes_catalogue') IS NOT NULL THEN
    EXECUTE $sql$
      INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
        ('classes_conseillees', 'classes.voir', 'classes', 'Lire les classes conseillees pour un eleve ou un apprenant', '[{"nom":"p_eleve_id","type":"uuid","requis":false,"sens":"un eleve"},{"nom":"p_apprenant_id","type":"uuid","requis":false,"sens":"un apprenant d''une demande"},{"nom":"p_mode","type":"text","requis":false,"sens":"placement ou transfert"}]'::jsonb, true, 'agir', 'V1-S-MOTEURS'),
        ('enseignants_conseilles', 'classes.voir', 'classes', 'Lire les enseignants conseilles pour une classe, un projet ou une seance', '[{"nom":"p_classe_id","type":"uuid","requis":false,"sens":"une classe"},{"nom":"p_session_id","type":"uuid","requis":false,"sens":"une seance a remplacer"},{"nom":"p_projet","type":"jsonb","requis":false,"sens":"un projet de classe"}]'::jsonb, true, 'agir', 'V1-S-MOTEURS'),
        ('profils_semblables', 'classes.voir', 'classes', 'Lire les profils qui ressemblent a une personne, pour agir en groupe', '[{"nom":"p_eleve_id","type":"uuid","requis":false,"sens":"la graine"},{"nom":"p_action","type":"text","requis":false,"sens":"message, placer ou evaluer"}]'::jsonb, true, 'agir', 'V1-S-MOTEURS'),
        ('regroupements_conseilles', 'classes.gerer', 'classes', 'Lire les regroupements de personnes sans classe et les classes a creer', '[{"nom":"p_filtres","type":"jsonb","requis":false,"sens":"type_public, cote, langue, etat"}]'::jsonb, true, 'agir', 'V1-S-MOTEURS')
      ON CONFLICT (nom) DO NOTHING
    $sql$;
  END IF;
END
$catalogue$;
