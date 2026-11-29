-- GE V1-S-MOTEURS (5/6) : moteur (c), partie 1 : la ressemblance de deux personnes, le groupage et
-- public.profils_semblables. Specification : MOTEURS.md §5.1 a §5.3, §5.5, §5.7, §7.1.
-- Lecture seule (STABLE). Le public, le genre et la langue ne sont pas dans la ressemblance : ils forment le bloc.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('public.enseignants_conseilles(uuid,uuid,jsonb,text,boolean,jsonb,text,integer)') IS NULL THEN
    RAISE EXCEPTION 'GE-MOTEURS : migration 20261210153000 absente';
  END IF;
  IF pg_catalog.to_regprocedure('public.profils_semblables(uuid,uuid,text,text,jsonb,text,integer)') IS NOT NULL THEN
    RAISE EXCEPTION 'GE-MOTEURS : profils_semblables deja installee';
  END IF;
END
$preflight$;

CREATE FUNCTION private.moteur_sim_cfg()
RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
  SELECT pg_catalog.jsonb_build_object(
    'w', private.moteur_reglage('moteur.semblables.poids'),
    'tol', private.moteur_reglage('moteur.horaire.tolerance_minutes'),
    'tniv', private.moteur_reglage('moteur.niveau.notes_par_ecart'),
    'tetp', private.moteur_reglage('moteur.niveau.notes_par_ecart_etape'),
    'tage', private.moteur_reglage('moteur.age.notes_par_ecart'),
    'neutre', private.moteur_reglage('moteur.note_neutre'));
$f$;

-- Creneaux d'un voeu precis, en deux tableaux (jours, heures).
CREATE FUNCTION private.moteur_creneaux_arr(p_creneaux jsonb)
RETURNS TABLE (jours integer[], heures integer[])
LANGUAGE sql IMMUTABLE SET search_path = ''
AS $f$
  SELECT pg_catalog.array_agg((x ->> 'jour')::integer ORDER BY o), pg_catalog.array_agg((x ->> 'heure')::integer ORDER BY o)
    FROM pg_catalog.jsonb_array_elements(p_creneaux) WITH ORDINALITY e(x, o);
$f$;

-- La ressemblance de deux personnes (§5.2). Rend {score, completude[, raisons]}.
CREATE FUNCTION private.moteur_sim(a private.moteur_sujet_t, b private.moteur_sujet_t, p_cfg jsonb, p_ws numeric[], p_detail boolean)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
DECLARE
  v_neutre numeric := (p_cfg ->> 'neutre')::numeric;
  w_h numeric := (p_cfg -> 'w' ->> 'horaire')::numeric;
  w_n numeric := (p_cfg -> 'w' ->> 'niveau')::numeric;
  w_a numeric := (p_cfg -> 'w' ->> 'age')::numeric;
  v_r numeric[]; v_e integer; v_part numeric; v_p record; v_m record; v_jac numeric; v_dec numeric; v_tz numeric;
  n_h numeric; k_h boolean := false; c_h text; val_h jsonb := '{}'::jsonb;
  n_n numeric; k_n boolean := false; c_n text; val_n jsonb := '{}'::jsonb;
  n_a numeric; k_a boolean := false; c_a text; val_a jsonb := '{}'::jsonb; ap_a boolean;
  v_sw numeric; v_num numeric; v_sc numeric; v_crit jsonb; v_cr record; v_ia text[]; v_ib text[];
BEGIN
  -- horaire
  IF a.voeu_mode = 'demande' AND b.voeu_mode = 'demande' THEN
    v_r := private.moteur_s_plat(a.voeu_m, b.voeu_m, (p_cfg ->> 'tol')::integer, p_ws);
    IF v_r IS NOT NULL THEN
      k_h := true; n_h := v_r[1];
      c_h := CASE WHEN pg_catalog.round(n_h, 4) >= 1 THEN 'HORAIRE_IDENTIQUE' WHEN n_h >= 0.5 THEN 'HORAIRE_PROCHE' ELSE 'HORAIRE_ELOIGNE' END;
      IF p_detail THEN
        val_h := private.moteur_communs(a.voeu_m, b.voeu_m) || pg_catalog.jsonb_build_object('s_min', pg_catalog.round(v_r[2], 4), 's_max', pg_catalog.round(v_r[3], 4));
      END IF;
    END IF;
  ELSIF (a.voeu_mode = 'demande' AND b.voeu_mode = 'moments') OR (a.voeu_mode = 'moments' AND b.voeu_mode = 'demande') THEN
    IF a.voeu_mode = 'demande' THEN v_p := a; v_m := b; ELSE v_p := b; v_m := a; END IF;
    v_part := private.moteur_part_moments(v_m.voeu_moments, v_m.fuseau,
                (SELECT x.jours FROM private.moteur_creneaux_arr(v_p.voeu_creneaux) x),
                (SELECT x.heures FROM private.moteur_creneaux_arr(v_p.voeu_creneaux) x), v_p.fuseau);
    IF v_part IS NOT NULL THEN k_h := true; n_h := v_part; c_h := 'HORAIRE_PAR_MOMENTS'; END IF;
  ELSIF a.voeu_mode = 'moments' AND b.voeu_mode = 'moments' THEN
    SELECT pg_catalog.array_agg(x ORDER BY x) INTO v_ia FROM pg_catalog.unnest(a.voeu_moments) x;
    SELECT pg_catalog.array_agg(x ORDER BY x) INTO v_ib FROM pg_catalog.unnest(b.voeu_moments) x;
    v_jac := (SELECT pg_catalog.count(*) FROM pg_catalog.unnest(v_ia) x WHERE x = ANY (v_ib))::numeric
             / nullif((SELECT pg_catalog.count(DISTINCT x) FROM pg_catalog.unnest(v_ia || v_ib) x), 0);
    IF a.fuseau IS NOT NULL AND b.fuseau IS NOT NULL AND v_jac IS NOT NULL THEN
      v_tz := pg_catalog.abs(extract(epoch FROM ((pg_catalog.now() AT TIME ZONE a.fuseau) - (pg_catalog.now() AT TIME ZONE b.fuseau))) / 3600);
      k_h := true; n_h := v_jac * greatest(0::numeric, 1 - v_tz / 6); c_h := 'HORAIRE_PAR_MOMENTS';
    END IF;
  END IF;
  IF NOT k_h THEN c_h := 'HORAIRE_INCONNU'; END IF;

  -- niveau
  IF a.etape_niveau IS NOT NULL AND b.etape_niveau IS NOT NULL AND a.etape_version = b.etape_version THEN
    v_e := pg_catalog.abs(a.etape_rang - b.etape_rang);
    k_n := true; n_n := private.moteur_note_ecart(p_cfg -> 'tetp', v_e);
    c_n := CASE v_e WHEN 0 THEN 'ETAPE_IDENTIQUE' WHEN 1 THEN 'ETAPE_VOISINE' ELSE 'ETAPE_ELOIGNEE' END;
    val_n := pg_catalog.jsonb_build_object('ecart', v_e);
  ELSIF a.niveau_n IS NOT NULL AND b.niveau_n IS NOT NULL THEN
    v_e := pg_catalog.abs(a.niveau_n - b.niveau_n);
    k_n := true; n_n := private.moteur_note_ecart(p_cfg -> 'tniv', v_e);
    c_n := CASE v_e WHEN 0 THEN 'NIVEAU_IDENTIQUE' WHEN 1 THEN 'NIVEAU_VOISIN' ELSE 'NIVEAU_ELOIGNE' END;
    val_n := pg_catalog.jsonb_build_object('ecart', v_e);
  ELSE
    c_n := 'NIVEAU_INCONNU';
  END IF;

  -- age (sans objet entre deux adultes)
  ap_a := NOT (a.type_public = 'adulte' AND b.type_public = 'adulte');
  IF ap_a THEN
    IF a.cohorte_ordre IS NOT NULL AND b.cohorte_ordre IS NOT NULL THEN
      v_e := pg_catalog.abs(a.cohorte_ordre - b.cohorte_ordre);
      k_a := true; n_a := private.moteur_note_ecart(p_cfg -> 'tage', v_e);
      c_a := CASE WHEN v_e = 0 THEN 'AGE_MEME_TRANCHE' ELSE 'AGE_TRANCHE_VOISINE' END;
      val_a := pg_catalog.jsonb_build_object('tranche_sujet', a.cohorte, 'tranche', b.cohorte, 'ecart', v_e);
    ELSE
      c_a := 'AGE_INCONNU';
    END IF;
  END IF;

  IF p_detail THEN
    v_crit := pg_catalog.jsonb_build_array(
      pg_catalog.jsonb_build_object('critere', 'horaire', 'etat', CASE WHEN k_h THEN 'connu' ELSE 'inconnu' END, 'note', n_h, 'poids', w_h, 'code', c_h, 'valeurs', val_h),
      pg_catalog.jsonb_build_object('critere', 'niveau', 'etat', CASE WHEN k_n THEN 'connu' ELSE 'inconnu' END, 'note', n_n, 'poids', w_n, 'code', c_n, 'valeurs', val_n));
    IF ap_a THEN
      v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'age', 'etat', CASE WHEN k_a THEN 'connu' ELSE 'inconnu' END, 'note', n_a, 'poids', w_a, 'code', c_a, 'valeurs', val_a);
    END IF;
    RETURN private.moteur_noter(v_crit, v_neutre);
  END IF;
  v_sw := w_h + w_n + CASE WHEN ap_a THEN w_a ELSE 0 END;
  v_num := w_h * CASE WHEN k_h THEN n_h ELSE v_neutre END + w_n * CASE WHEN k_n THEN n_n ELSE v_neutre END
           + CASE WHEN ap_a THEN w_a * CASE WHEN k_a THEN n_a ELSE v_neutre END ELSE 0 END;
  v_sc := CASE WHEN k_h THEN w_h ELSE 0 END + CASE WHEN k_n THEN w_n ELSE 0 END + CASE WHEN ap_a AND k_a THEN w_a ELSE 0 END;
  IF v_sw = 0 THEN RETURN pg_catalog.jsonb_build_object('score', v_neutre, 'completude', 0); END IF;
  RETURN pg_catalog.jsonb_build_object('score', pg_catalog.round(v_num / v_sw, 4), 'completude', pg_catalog.round(v_sc / v_sw, 4));
END;
$f$;

-- Le groupage (§5.4 temps 1) : chaque personne sans classe et son groupe (cle exacte, ou groupe « a preciser »).
CREATE FUNCTION private.moteur_groupage()
RETURNS TABLE (groupe_cle text, a_preciser boolean, cle text, manques text, sujet private.moteur_sujet_t)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' SET jit = off
AS $f$
BEGIN
  RETURN QUERY
  SELECT pg_catalog.md5(k.cle), k.cle LIKE '%?%', k.cle,
         pg_catalog.array_to_string(ARRAY(SELECT m FROM (VALUES
           (1, 'HORAIRE_A_PRECISER', s.voeu_mode IS DISTINCT FROM 'demande' OR coalesce(pg_catalog.cardinality(s.voeu_m), 0) < 4),
           (2, 'NIVEAU_A_PRECISER', s.niveau_declare IS NULL),
           (3, 'GENRE_INCONNU', s.genre IS NULL),
           (4, 'LANGUE_A_PRECISER', s.langue IS NULL)) x(o, m, ok) WHERE ok ORDER BY o), ','),
         s
    FROM private.moteur_sujets('sans_classe') s
    CROSS JOIN LATERAL (
      SELECT coalesce(
        private.moteur_cle_regroupement(s.type_public, s.genre, s.langue,
          CASE WHEN s.voeu_mode = 'demande' THEN s.voeu_m ELSE '{}'::integer[] END, s.niveau_declare),
        s.type_public || '|' || coalesce(CASE s.genre WHEN 'male' THEN 'hommes' WHEN 'female' THEN 'femmes' END, '?') || '|'
          || coalesce(s.langue, '?') || '|?|' || coalesce(s.niveau_declare, '?')) AS cle OFFSET 0) k;
END;
$f$;

-- Les membres d'un groupe (par le md5 de sa cle), pour les actions groupees (§5.6).
CREATE FUNCTION private.moteur_groupe_membres(p_cle text)
RETURNS TABLE (sorte text, id uuid)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
  SELECT (g.sujet).sorte, (g.sujet).id FROM private.moteur_groupage() g
   WHERE g.groupe_cle = p_cle ORDER BY (g.sujet).demande_le, (g.sujet).id;
$f$;

-- L'univers d'une lecture de profils (§5.1) : sans_classe, tous, classe:<uuid> ou groupe:<md5>.
CREATE FUNCTION private.moteur_univers(p_univers text)
RETURNS SETOF private.moteur_sujet_t
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' SET jit = off
AS $f$
BEGIN
  IF p_univers = 'sans_classe' THEN
    RETURN QUERY SELECT * FROM private.moteur_sujets('sans_classe');
  ELSIF p_univers = 'tous' THEN
    RETURN QUERY SELECT * FROM private.moteur_sujets('tous');
  ELSIF p_univers LIKE 'classe:%' THEN
    RETURN QUERY SELECT * FROM private.moteur_sujets('ids',
      ARRAY(SELECT gm.student_id FROM public.groupe_membres gm WHERE gm.left_at IS NULL
               AND gm.groupe_id = pg_catalog.substr(p_univers, 8)::uuid), NULL);
  ELSIF p_univers LIKE 'groupe:%' THEN
    RETURN QUERY SELECT * FROM private.moteur_sujets('ids',
      ARRAY(SELECT m.id FROM private.moteur_groupe_membres(pg_catalog.substr(p_univers, 8)) m WHERE m.sorte = 'eleve'),
      ARRAY(SELECT m.id FROM private.moteur_groupe_membres(pg_catalog.substr(p_univers, 8)) m WHERE m.sorte = 'apprenant'));
  END IF;
END;
$f$;

CREATE FUNCTION public.profils_semblables(
  p_eleve_id uuid DEFAULT NULL,
  p_apprenant_id uuid DEFAULT NULL,
  p_action text DEFAULT NULL,
  p_univers text DEFAULT 'sans_classe',
  p_options jsonb DEFAULT '{}'::jsonb,
  p_curseur text DEFAULT NULL,
  p_taille integer DEFAULT 50
) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' SET jit = off
AS $f$
DECLARE
  v_cfg jsonb := private.moteur_sim_cfg();
  v_ws numeric[] := private.moteur_poids_saisons();
  v_seuil numeric := (private.moteur_reglage('moteur.semblables.seuil_semblable') #>> '{}')::numeric;
  v_cmin numeric := (private.moteur_reglage('moteur.completude_min_conseil') #>> '{}')::numeric;
  v_ecart_bloq integer := (private.moteur_reglage('moteur.classes.ecart_tranches_bloquant') #>> '{}')::integer;
  v_taille_eval integer := (private.moteur_reglage('moteur.semblables.taille_evaluation') #>> '{}')::integer;
  v_mixite boolean := coalesce((private.moteur_reglage('classes.mixite_enfants', 'false'::jsonb) #>> '{}')::boolean, false);
  v_mixte_opt boolean := coalesce((p_options ->> 'mixte')::boolean, false);
  v_masque boolean := coalesce(public.agent_identite_masquee(), false);
  v_seed private.moteur_sujet_t; v_b private.moteur_sujet_t; v_has_seed boolean;
  v_bl jsonb; v_rv jsonb; v_s jsonb; v_arr jsonb[] := '{}'; v_na integer := 0;
  v_ids_e uuid[]; v_ids_a uuid[]; v_univ text; v_cle text;
  v_ord jsonb; v_page jsonb; v_cur jsonb; v_cur_rang integer := 0; v_bandes text[];
  v_compte jsonb; v_nconseille integer; v_cause text; v_lignes jsonb;
  v_sel jsonb := '[]'::jsonb; v_limite integer; v_cap integer; v_sel_ids text[]; v_prets integer := 0; v_dest integer;
  v_prereq jsonb; v_nb integer; v_sim jsonb; v_ecart integer; v_ids_page uuid[];
  r record;
BEGIN
  PERFORM private.moteur_garde('classes.voir');
  PERFORM private.moteur_garde('eleves.voir');
  -- la capacite de l'action demandee (CONTRAT-V1 §2.2) : ecrire aux familles, placer, organiser une evaluation
  IF p_action IS NOT NULL THEN
    PERFORM private.moteur_garde(CASE p_action WHEN 'message' THEN 'messages.ecrire_familles'
                                                WHEN 'placer' THEN 'classes.placer'
                                                WHEN 'evaluer' THEN 'evaluation.organiser' END);
  END IF;
  v_univ := coalesce(p_univers, 'sans_classe');
  IF p_taille IS NULL OR p_taille NOT BETWEEN 1 AND 100
     OR (p_action IS NOT NULL AND p_action NOT IN ('message', 'placer', 'evaluer'))
     OR NOT (v_univ IN ('sans_classe', 'tous') OR v_univ ~ '^classe:[0-9a-fA-F-]{36}$' OR v_univ ~ '^groupe:[0-9a-f]{32}$')
     OR ((p_eleve_id IS NOT NULL) AND (p_apprenant_id IS NOT NULL))
     OR (p_eleve_id IS NULL AND p_apprenant_id IS NULL AND v_univ NOT LIKE 'groupe:%') THEN
    RAISE EXCEPTION 'MoteurParametresInvalides' USING ERRCODE = '22023';
  END IF;
  v_cur := private.moteur_curseur_lire(p_curseur);
  v_cur_rang := coalesce((v_cur ->> 'r')::integer, 0);
  IF p_options ? 'bandes' THEN
    SELECT pg_catalog.array_agg(b) INTO v_bandes FROM pg_catalog.jsonb_array_elements_text(p_options -> 'bandes') b;
  END IF;

  v_has_seed := p_eleve_id IS NOT NULL OR p_apprenant_id IS NOT NULL;
  IF v_has_seed THEN
    SELECT * INTO v_seed FROM private.moteur_sujets('ids', ARRAY[p_eleve_id], ARRAY[p_apprenant_id]);
    IF v_seed.id IS NULL THEN RAISE EXCEPTION 'MoteurSujetIntrouvable' USING ERRCODE = 'P0002'; END IF;
  END IF;

  v_cap := CASE WHEN coalesce(v_seed.type_public, 'enfant') = 'adulte' THEN public.app_config_int('groupe.capacite_adulte', 6)
                ELSE public.app_config_int('groupe.capacite_enfant', 5) END;

  FOR v_b IN SELECT * FROM private.moteur_univers(v_univ)
  LOOP
    IF v_has_seed AND v_b.sorte = v_seed.sorte AND v_b.id = v_seed.id THEN CONTINUE; END IF;
    v_bl := '[]'::jsonb; v_rv := '[]'::jsonb;
    IF v_has_seed THEN
      v_sim := private.moteur_sim(v_seed, v_b, v_cfg, v_ws, false);
    ELSE
      v_sim := pg_catalog.jsonb_build_object('score', 1, 'completude', 1);
    END IF;
    IF v_has_seed AND p_action IN ('placer', 'evaluer') THEN
      IF v_b.type_public <> v_seed.type_public THEN v_bl := v_bl || to_jsonb('AUTRE_PUBLIC'::text); END IF;
      IF v_b.genre IS NULL OR v_seed.genre IS NULL OR v_b.genre <> v_seed.genre THEN
        IF NOT (v_mixte_opt AND v_b.type_public = v_seed.type_public
                AND (v_seed.type_public = 'adulte' OR v_mixite)) THEN
          v_bl := v_bl || to_jsonb('AUTRE_GENRE'::text);
        END IF;
      END IF;
      IF p_action = 'placer' THEN
        IF v_seed.type_public = 'enfant' AND v_b.type_public = 'enfant' AND v_seed.foyer IS NOT NULL AND v_b.foyer = v_seed.foyer THEN
          v_bl := v_bl || to_jsonb('FRATRIE_AVEC_LA_GRAINE'::text);
        END IF;
        IF v_seed.type_public = 'enfant' AND v_b.type_public = 'enfant' AND v_ecart_bloq > 0
           AND v_seed.cohorte_ordre IS NOT NULL AND v_b.cohorte_ordre IS NOT NULL
           AND pg_catalog.abs(v_seed.cohorte_ordre - v_b.cohorte_ordre) >= v_ecart_bloq THEN
          v_bl := v_bl || to_jsonb('TRANCHE_AGE_TROP_ELOIGNEE'::text);
        END IF;
        IF v_univ = 'tous' AND v_b.classe_actuelle IS NOT NULL THEN v_bl := v_bl || to_jsonb('DEJA_EN_CLASSE'::text); END IF;
      END IF;
      IF v_seed.langue IS NOT NULL AND v_b.langue IS NOT NULL AND v_seed.langue <> v_b.langue THEN
        v_rv := v_rv || to_jsonb('LANGUE_DIFFERENTE'::text);
      END IF;
    END IF;
    v_na := v_na + 1;
    v_arr[v_na] := pg_catalog.jsonb_build_object(
      'sorte', v_b.sorte, 'id', v_b.id, 'score', v_sim -> 'score', 'completude', v_sim -> 'completude',
      '_bl', v_bl, '_rv', v_rv,
      '_eligible', pg_catalog.jsonb_array_length(v_bl) = 0 AND pg_catalog.jsonb_array_length(v_rv) = 0
                   AND (v_sim ->> 'score')::numeric >= v_seuil AND (v_sim ->> 'completude')::numeric >= v_cmin,
      '_nb', pg_catalog.jsonb_array_length(v_bl), '_r', 0,
      '_t', pg_catalog.to_char(v_b.demande_le AT TIME ZONE 'UTC', 'YYYYMMDDHH24MISSUS'),
      '_id', v_b.id::text);
  END LOOP;

  -- marge 1 : « semblable » est un seuil absolu, pas un ecart au meilleur
  v_ord := private.moteur_ordonner(pg_catalog.to_jsonb(v_arr), 1);
  SELECT pg_catalog.jsonb_build_object(
           'conseille', pg_catalog.count(*) FILTER (WHERE x ->> 'bande' = 'conseille'),
           'possible', pg_catalog.count(*) FILTER (WHERE x ->> 'bande' = 'possible'),
           'ne_convient_pas', pg_catalog.count(*) FILTER (WHERE x ->> 'bande' = 'ne_convient_pas'),
           'total', pg_catalog.count(*))
    INTO v_compte FROM pg_catalog.jsonb_array_elements(v_ord) x;
  v_nconseille := (v_compte ->> 'conseille')::integer;
  v_cause := CASE WHEN v_nconseille > 0 THEN NULL WHEN (v_compte ->> 'total')::integer = 0 THEN 'AUCUNE_COMPATIBLE'
                  WHEN (v_compte ->> 'possible')::integer = 0 THEN 'AUCUNE_COMPATIBLE' ELSE 'SCORES_TROP_BAS' END;

  -- La selection proposee (§5.3) : les « conseille », dans l'ordre, dans la limite de l'action
  IF p_action IS NOT NULL AND v_has_seed THEN
    v_limite := CASE p_action WHEN 'placer' THEN greatest(v_cap - 1, 0) WHEN 'evaluer' THEN v_taille_eval ELSE NULL END;
    SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('sorte', q.x ->> 'sorte', 'id', q.x ->> 'id') ORDER BY (q.x ->> 'rang')::integer), '[]'::jsonb)
      INTO v_sel FROM (SELECT x FROM pg_catalog.jsonb_array_elements(v_ord) e(x) WHERE x ->> 'bande' = 'conseille'
                        ORDER BY (x ->> 'rang')::integer LIMIT coalesce(v_limite, 1000000)) q;
    SELECT coalesce(pg_catalog.array_agg(x ->> 'id'), '{}'::text[]) INTO v_sel_ids FROM pg_catalog.jsonb_array_elements(v_sel) x;
  ELSE
    v_sel_ids := '{}'::text[];
  END IF;

  SELECT coalesce(pg_catalog.jsonb_agg(q.x ORDER BY (q.x ->> 'rang')::integer), '[]'::jsonb) INTO v_page FROM (
    SELECT x FROM pg_catalog.jsonb_array_elements(v_ord) e(x)
     WHERE (x ->> 'rang')::integer > v_cur_rang AND (v_bandes IS NULL OR x ->> 'bande' = ANY (v_bandes))
     ORDER BY (x ->> 'rang')::integer LIMIT p_taille + 1) q;

  -- Le detail des lignes de la page : noms, raisons, prerequis
  v_lignes := '[]'::jsonb;
  FOR r IN SELECT q.x, q.o FROM pg_catalog.jsonb_array_elements(v_page) WITH ORDINALITY q(x, o) WHERE q.o <= p_taille ORDER BY q.o LOOP
    SELECT * INTO v_b FROM private.moteur_sujets('ids',
      CASE WHEN r.x ->> 'sorte' = 'eleve' THEN ARRAY[(r.x ->> 'id')::uuid] END,
      CASE WHEN r.x ->> 'sorte' = 'apprenant' THEN ARRAY[(r.x ->> 'id')::uuid] END);
    IF v_has_seed THEN v_sim := private.moteur_sim(v_seed, v_b, v_cfg, v_ws, true); END IF;
    v_prereq := CASE p_action
      WHEN 'message' THEN CASE WHEN v_b.type_public = 'enfant' THEN '[{"code":"MINEUR_MESSAGE_AU_FOYER"}]'::jsonb ELSE '[]'::jsonb END
      WHEN 'placer' THEN private.moteur_prerequis(v_b.sorte, v_b.type_public, v_b.photo, 'x', true, v_b.foyer, NULL, false, 'placement')
      WHEN 'evaluer' THEN CASE WHEN v_b.sorte = 'apprenant' THEN '[{"code":"PAS_ENCORE_ACCEPTE"}]'::jsonb ELSE '[]'::jsonb END
      ELSE '[]'::jsonb END;
    v_lignes := v_lignes || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
      'rang', (r.x ->> 'rang')::integer, 'sorte', v_b.sorte, 'id', v_b.id, 'matricule', v_b.matricule,
      'prenom', CASE WHEN v_masque AND v_b.sorte = 'eleve' THEN NULL ELSE v_b.prenom END,
      'nom', CASE WHEN v_masque THEN NULL ELSE v_b.nom END,
      'foyer_id', v_b.foyer,
      'phase', CASE WHEN v_b.sorte = 'apprenant' THEN 'dans_une_demande' WHEN v_b.classe_actuelle IS NOT NULL THEN 'en_classe' ELSE 'sans_classe' END,
      'bande', r.x ->> 'bande',
      'similarite', CASE WHEN v_has_seed THEN v_sim -> 'score' ELSE to_jsonb(1) END,
      'completude', CASE WHEN v_has_seed THEN v_sim -> 'completude' ELSE to_jsonb(1) END,
      'blocages', (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('code', z)), '[]'::jsonb) FROM pg_catalog.jsonb_array_elements_text(r.x -> '_bl') z),
      'reserves', (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('code', z)), '[]'::jsonb) FROM pg_catalog.jsonb_array_elements_text(r.x -> '_rv') z),
      'prerequis', v_prereq,
      'raisons', CASE WHEN v_has_seed THEN v_sim -> 'raisons' ELSE '[]'::jsonb END,
      'dans_la_selection_proposee', (r.x ->> 'id') = ANY (v_sel_ids)));
  END LOOP;

  -- prets : les lignes de la selection sans prerequis (placer, evaluer) ; destinataires : un par foyer (message)
  IF p_action IN ('placer', 'evaluer') AND v_has_seed THEN
    SELECT pg_catalog.count(*)::integer INTO v_prets FROM pg_catalog.jsonb_array_elements(v_sel) x,
      LATERAL private.moteur_sujets('ids',
        CASE WHEN x ->> 'sorte' = 'eleve' THEN ARRAY[(x ->> 'id')::uuid] END,
        CASE WHEN x ->> 'sorte' = 'apprenant' THEN ARRAY[(x ->> 'id')::uuid] END) s
     WHERE pg_catalog.jsonb_array_length(CASE p_action
       WHEN 'placer' THEN private.moteur_prerequis(s.sorte, s.type_public, s.photo, 'x', true, s.foyer, NULL, false, 'placement')
       ELSE CASE WHEN s.sorte = 'apprenant' THEN '[{}]'::jsonb ELSE '[]'::jsonb END END) = 0;
  ELSIF p_action = 'message' AND v_has_seed THEN
    SELECT pg_catalog.count(DISTINCT coalesce(s.foyer::text, s.id::text))::integer INTO v_dest FROM pg_catalog.jsonb_array_elements(
        (SELECT coalesce(pg_catalog.jsonb_agg(x), '[]'::jsonb) FROM pg_catalog.jsonb_array_elements(v_ord) x WHERE x ->> 'bande' = 'conseille')) x,
      LATERAL private.moteur_sujets('ids',
        CASE WHEN x ->> 'sorte' = 'eleve' THEN ARRAY[(x ->> 'id')::uuid] END,
        CASE WHEN x ->> 'sorte' = 'apprenant' THEN ARRAY[(x ->> 'id')::uuid] END) s;
  END IF;

  RETURN pg_catalog.jsonb_build_object(
    'moteur', pg_catalog.jsonb_build_object('nom', 'profils_semblables', 'version', private.moteur_version(),
      'reglages', private.moteur_reglages_empreinte(),
      'calcule_le', pg_catalog.to_char(pg_catalog.clock_timestamp() AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
      'jour_academie', private.jour_academie(), 'action', p_action, 'univers', v_univ),
    'sujet', CASE WHEN v_has_seed THEN pg_catalog.jsonb_build_object('sorte', v_seed.sorte, 'id', v_seed.id,
      'type_public', v_seed.type_public, 'genre', v_seed.genre, 'tranche', v_seed.cohorte, 'langue', v_seed.langue,
      'niveau_declare', v_seed.niveau_declare, 'fuseau', v_seed.fuseau,
      'voeu', pg_catalog.jsonb_build_object('mode', v_seed.voeu_mode, 'creneaux', v_seed.voeu_creneaux)) ELSE NULL END,
    'meta', pg_catalog.jsonb_build_object('conseilles', v_nconseille, 'aucun_conseil', v_cause, 'compte', v_compte),
    'selection_proposee', CASE WHEN p_action IS NULL OR NOT v_has_seed THEN NULL ELSE pg_catalog.jsonb_build_object(
      'ids', v_sel, 'taille', pg_catalog.jsonb_array_length(v_sel), 'limite', v_limite,
      'prets', CASE p_action WHEN 'message' THEN pg_catalog.jsonb_array_length(v_sel) ELSE v_prets END,
      'destinataires', v_dest) END,
    'lignes', v_lignes,
    'page', pg_catalog.jsonb_build_object('taille', p_taille, 'fin', pg_catalog.jsonb_array_length(v_page) <= p_taille,
      'curseur_suivant', CASE WHEN pg_catalog.jsonb_array_length(v_page) > p_taille THEN
        private.moteur_curseur_ecrire(pg_catalog.jsonb_build_object('v', private.moteur_version(),
          'e', private.moteur_reglages_empreinte(), 'r', (v_page -> (p_taille - 1) ->> 'rang')::integer)) ELSE NULL END));
END;
$f$;

DO $postflight$
DECLARE
  v_f regprocedure;
  v_role text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['private.moteur_sim_cfg()', 'private.moteur_creneaux_arr(jsonb)',
      'private.moteur_sim(private.moteur_sujet_t,private.moteur_sujet_t,jsonb,numeric[],boolean)',
      'private.moteur_groupage()', 'private.moteur_groupe_membres(text)', 'private.moteur_univers(text)']::regprocedure[] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_f);
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM agent_ro', v_f);
    END IF;
  END LOOP;
  v_f := 'public.profils_semblables(uuid,uuid,text,text,jsonb,text,integer)'::regprocedure;
  ALTER FUNCTION public.profils_semblables(uuid, uuid, text, text, jsonb, text, integer) OWNER TO postgres;
  REVOKE ALL ON FUNCTION public.profils_semblables(uuid, uuid, text, text, jsonb, text, integer) FROM PUBLIC, anon, service_role;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    REVOKE ALL ON FUNCTION public.profils_semblables(uuid, uuid, text, text, jsonb, text, integer) FROM agent_ro;
  END IF;
  GRANT EXECUTE ON FUNCTION public.profils_semblables(uuid, uuid, text, text, jsonb, text, integer) TO authenticated;
  FOREACH v_role IN ARRAY ARRAY['anon', 'service_role'] LOOP
    IF pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'GE-MOTEURS : % peut executer profils_semblables', v_role;
    END IF;
  END LOOP;
END
$postflight$;

COMMENT ON FUNCTION public.profils_semblables(uuid, uuid, text, text, jsonb, text, integer) IS
  'V1-S-MOTEURS: guard_type=CAPACITE:classes.voir+eleves.voir (+ messages.ecrire_familles, classes.placer ou evaluation.organiser selon l''action); moteur (c) MOTEURS.md §5.2-5.3 : les personnes qui ressemblent a une graine, pour agir en groupe ; lecture seule STABLE ; date=2026-11-29.';
