-- GE V1-S-MOTEURS (3/6) : moteur (a), public.classes_conseillees.
-- Specification : docs/current/GESTION-ELEVES/MOTEURS.md §3 et §7.1. Lecture seule (STABLE), capacite classes.voir.
-- Tout est range, rien de valide n'est ecarte ; une contrainte dure se montre avec sa raison (P1, P2).

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.moteur_sujets(text,uuid[],uuid[])') IS NULL THEN
    RAISE EXCEPTION 'GE-MOTEURS : noyau 20261210151000 absent';
  END IF;
  IF pg_catalog.to_regprocedure('public.classes_conseillees(uuid,uuid,text,jsonb,text,integer)') IS NOT NULL THEN
    RAISE EXCEPTION 'GE-MOTEURS : classes_conseillees deja installee';
  END IF;
END
$preflight$;

-- Combien de creneaux de a ont un creneau identique de b aux quatre saisons, et l'ecart de minutes le plus grand.
CREATE FUNCTION private.moteur_communs(p_a integer[], p_b integer[])
RETURNS jsonb
LANGUAGE plpgsql IMMUTABLE SET search_path = ''
AS $f$
DECLARE
  na integer := coalesce(pg_catalog.cardinality(p_a), 0) / 4;
  nb integer := coalesce(pg_catalog.cardinality(p_b), 0) / 4;
  i integer; j integer; r integer; d integer; dmax integer; dmin integer;
  communs integer := 0; ecart integer := 0;
BEGIN
  FOR i IN 0 .. na - 1 LOOP
    dmin := NULL;
    FOR j IN 0 .. nb - 1 LOOP
      dmax := 0;
      FOR r IN 1 .. 4 LOOP
        d := pg_catalog.abs(p_a[i * 4 + r] - p_b[j * 4 + r]);
        d := least(d, 10080 - d);
        IF d > dmax THEN dmax := d; END IF;
      END LOOP;
      IF dmin IS NULL OR dmax < dmin THEN dmin := dmax; END IF;
    END LOOP;
    IF dmin = 0 THEN communs := communs + 1; END IF;
    IF dmin IS NOT NULL AND dmin > ecart THEN ecart := dmin; END IF;
  END LOOP;
  RETURN pg_catalog.jsonb_build_object('creneaux_communs', communs, 'ecart_minutes_max', ecart);
END;
$f$;

-- Ajoute chez_le_sujet a chaque creneau {jour, heure, duree, fuseau}.
CREATE FUNCTION private.moteur_creneaux_chez(p_creneaux jsonb, p_dst text)
RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
  SELECT coalesce(pg_catalog.jsonb_agg(
           CASE WHEN p_dst IS NULL THEN c.x
                ELSE c.x || pg_catalog.jsonb_build_object('chez_le_sujet',
                       private.moteur_chez((c.x ->> 'jour')::integer, (c.x ->> 'heure')::integer, c.x ->> 'fuseau', p_dst)) END
           ORDER BY c.o), '[]'::jsonb)
    FROM pg_catalog.jsonb_array_elements(p_creneaux) WITH ORDINALITY c(x, o);
$f$;

-- Le score et la completude seuls (sans les raisons) : la meme arithmetique que moteur_noter, pour classer tout l'univers ;
-- les raisons ne se construisent que pour les lignes rendues.
CREATE FUNCTION private.moteur_score(p_crit jsonb, p_neutre numeric)
RETURNS jsonb
LANGUAGE plpgsql IMMUTABLE SET search_path = ''
AS $f$
DECLARE
  e jsonb; w numeric; n numeric; sw numeric := 0; num numeric := 0; sc numeric := 0;
BEGIN
  FOR e IN SELECT x FROM pg_catalog.jsonb_array_elements(p_crit) x LOOP
    w := (e ->> 'poids')::numeric;
    sw := sw + w;
    IF e ->> 'etat' = 'connu' THEN n := (e ->> 'note')::numeric; sc := sc + w; ELSE n := p_neutre; END IF;
    num := num + w * n;
  END LOOP;
  IF sw = 0 THEN RETURN pg_catalog.jsonb_build_object('score', p_neutre, 'completude', 0); END IF;
  RETURN pg_catalog.jsonb_build_object('score', pg_catalog.round(num / sw, 4), 'completude', pg_catalog.round(sc / sw, 4));
END;
$f$;

CREATE FUNCTION public.classes_conseillees(
  p_eleve_id uuid DEFAULT NULL,
  p_apprenant_id uuid DEFAULT NULL,
  p_mode text DEFAULT 'placement',
  p_options jsonb DEFAULT '{}'::jsonb,
  p_curseur text DEFAULT NULL,
  p_taille integer DEFAULT 20
) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' SET jit = off
AS $f$
DECLARE
  v_neutre numeric := (private.moteur_reglage('moteur.note_neutre') #>> '{}')::numeric;
  v_marge numeric := (private.moteur_reglage('moteur.marge_equivalence') #>> '{}')::numeric;
  v_cmin numeric := (private.moteur_reglage('moteur.completude_min_conseil') #>> '{}')::numeric;
  v_seuil numeric := (private.moteur_reglage('moteur.classes.seuil_conseille') #>> '{}')::numeric;
  v_hres numeric := (private.moteur_reglage('moteur.classes.horaire_reserve_sous') #>> '{}')::numeric;
  v_sans_ens numeric := (private.moteur_reglage('moteur.classes.note_sans_enseignant') #>> '{}')::numeric;
  v_ecart_bloq integer := (private.moteur_reglage('moteur.classes.ecart_tranches_bloquant') #>> '{}')::integer;
  v_tol integer := (private.moteur_reglage('moteur.horaire.tolerance_minutes') #>> '{}')::integer;
  v_poids jsonb := private.moteur_reglage('moteur.classes.poids');
  v_wsais numeric[] := private.moteur_poids_saisons();
  v_t_niv jsonb := private.moteur_reglage('moteur.niveau.notes_par_ecart');
  v_t_etp jsonb := private.moteur_reglage('moteur.niveau.notes_par_ecart_etape');
  v_t_age jsonb := private.moteur_reglage('moteur.age.notes_par_ecart');
  v_nuit_e integer[]; v_nuit_a integer[];
  v_mixite boolean := coalesce((private.moteur_reglage('classes.mixite_enfants', 'false'::jsonb) #>> '{}')::boolean, false);
  v_minimum integer := public.app_config_int('groupe.minimum_lancement', 3);
  v_masque boolean := coalesce(public.agent_identite_masquee(), false);
  v_s record; v_c record;
  v_mode_voeu text; v_voeu_m integer[]; v_voeu_cren jsonb;
  v_fr_teachers uuid[]; v_fr_n integer;
  v_crit jsonb; v_bloc jsonb; v_resv jsonb; v_res jsonb; v_arr jsonb[] := '{}'; v_na integer := 0;
  v_r numeric[]; v_part numeric; v_comm jsonb; v_nuit jsonb;
  v_e integer; v_note numeric; v_code text; v_etat text; v_w numeric; v_places integer;
  v_off integer[]; v_ord jsonb; v_page jsonb; v_cur jsonb; v_cur_rang integer := 0; v_bandes text[];
  v_compte jsonb; v_nconseille integer; v_total integer; v_cause text; v_suite jsonb;
  v_prereq jsonb; v_cle text; v_n integer; v_best jsonb;
  v_lignes jsonb;
BEGIN
  PERFORM private.moteur_garde('classes.voir');
  IF (p_eleve_id IS NULL) = (p_apprenant_id IS NULL)
     OR p_taille IS NULL OR p_taille NOT BETWEEN 1 AND 50
     OR p_mode IS NULL OR p_mode NOT IN ('placement', 'transfert') THEN
    RAISE EXCEPTION 'MoteurParametresInvalides' USING ERRCODE = '22023';
  END IF;
  v_cur := private.moteur_curseur_lire(p_curseur);
  v_cur_rang := coalesce((v_cur ->> 'r')::integer, 0);
  IF p_options ? 'bandes' THEN
    SELECT pg_catalog.array_agg(b) INTO v_bandes FROM pg_catalog.jsonb_array_elements_text(p_options -> 'bandes') b;
  END IF;
  v_nuit_e := ARRAY(SELECT x::integer FROM pg_catalog.jsonb_array_elements_text(private.moteur_reglage('moteur.classes.nuit_enfant')) x);
  v_nuit_a := ARRAY(SELECT x::integer FROM pg_catalog.jsonb_array_elements_text(private.moteur_reglage('moteur.classes.nuit_adulte')) x);

  SELECT * INTO v_s FROM private.moteur_sujets('ids', ARRAY[p_eleve_id], ARRAY[p_apprenant_id]);
  IF NOT FOUND THEN
    RAISE EXCEPTION 'MoteurSujetIntrouvable' USING ERRCODE = 'P0002';
  END IF;

  v_off := CASE WHEN v_s.fuseau IS NOT NULL THEN private.moteur_offsets(private.moteur_lundis(), v_s.fuseau) END;

  -- Le voeu : celui du dossier, ou « et si la famille voulait... » (simule).
  v_mode_voeu := v_s.voeu_mode; v_voeu_m := v_s.voeu_m; v_voeu_cren := v_s.voeu_creneaux;
  IF p_options ? 'voeu' AND pg_catalog.jsonb_typeof(p_options -> 'voeu' -> 'creneaux') = 'array'
     AND pg_catalog.jsonb_array_length(p_options -> 'voeu' -> 'creneaux') > 0 THEN
    SELECT private.moteur_plat(private.moteur_lundis(),
             pg_catalog.array_agg((x ->> 'jour')::integer ORDER BY (x ->> 'jour')::integer, (x ->> 'heure')::integer),
             pg_catalog.array_agg((x ->> 'heure')::integer ORDER BY (x ->> 'jour')::integer, (x ->> 'heure')::integer),
             pg_catalog.array_agg(coalesce(p_options -> 'voeu' ->> 'fuseau', v_s.fuseau, 'UTC') ORDER BY (x ->> 'jour')::integer, (x ->> 'heure')::integer)),
           pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', (x ->> 'jour')::integer, 'heure', (x ->> 'heure')::integer)
                                ORDER BY (x ->> 'jour')::integer, (x ->> 'heure')::integer)
      INTO v_voeu_m, v_voeu_cren
      FROM pg_catalog.jsonb_array_elements(p_options -> 'voeu' -> 'creneaux') x;
    v_mode_voeu := 'simule';
  END IF;

  -- Les enseignants des autres enfants du foyer (critere fratrie_enseignant).
  SELECT coalesce(pg_catalog.array_agg(DISTINCT g.teacher_id) FILTER (WHERE g.teacher_id IS NOT NULL), '{}'::uuid[]),
         pg_catalog.count(*)::integer
    INTO v_fr_teachers, v_fr_n
    FROM public.profiles pr
    JOIN public.student_profiles sp ON sp.profile_id = pr.id AND sp.deleted_at IS NULL AND sp.student_type = 'minor'
    JOIN public.groupe_membres gm ON gm.student_id = pr.id AND gm.left_at IS NULL
    JOIN public.groupes g ON g.id = gm.groupe_id AND g.ended_at IS NULL
   WHERE v_s.type_public = 'enfant' AND v_s.foyer IS NOT NULL AND pr.household_id = v_s.foyer
     AND pr.id IS DISTINCT FROM v_s.id AND pr.deleted_at IS NULL;

  FOR v_c IN SELECT * FROM private.moteur_classes() c WHERE c.id IS DISTINCT FROM v_s.classe_actuelle LOOP
    v_crit := '[]'::jsonb; v_bloc := '[]'::jsonb; v_resv := '[]'::jsonb;
    v_places := v_c.seuil_max - v_c.effectif;

    -- Contraintes dures D1 a D8 (toutes evaluees, sans arret a la premiere).
    IF v_c.type_public <> v_s.type_public THEN
      v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'PUBLIC_DIFFERENT',
        'valeurs', pg_catalog.jsonb_build_object('sujet', v_s.type_public, 'classe', v_c.type_public));
    END IF;
    IF (v_c.genre_public = 'hommes' AND v_s.genre IS DISTINCT FROM 'male')
       OR (v_c.genre_public = 'femmes' AND v_s.genre IS DISTINCT FROM 'female') THEN
      v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'GENRE_INCOMPATIBLE',
        'valeurs', pg_catalog.jsonb_build_object('genre_classe', v_c.genre_public));
    END IF;
    -- M4 bis (arbitrage du 29/11) : une classe VIDE dont le genre n'est pas regle n'est plus bloquee : le premier eleve place
    -- fixe son genre ; elle est « possible » (reserve), jamais « conseillee ». Une classe NON vide non reglee reste fermee (D3).
    IF v_c.genre_public IS NULL OR (v_c.genre_public = 'indetermine' AND NOT v_c.mixte) THEN
      IF v_c.effectif = 0 THEN
        v_resv := v_resv || pg_catalog.jsonb_build_object('code', 'GENRE_FIXE_PAR_LE_PREMIER_ELEVE');
        v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'genre', 'etat', 'connu', 'note', 0.5, 'poids', 0,
          'code', 'GENRE_FIXE_PAR_LE_PREMIER_ELEVE', 'sens', 'neutre', 'valeurs', '{}'::jsonb);
      ELSE
        v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'GENRE_CLASSE_A_REGLER', 'valeurs', '{}'::jsonb);
      END IF;
    END IF;
    IF v_c.mixte AND v_c.type_public = 'enfant' AND NOT v_mixite THEN
      v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'MIXITE_ENFANTS_FERMEE', 'valeurs', '{}'::jsonb);
    END IF;
    IF v_c.effectif >= v_c.seuil_max THEN
      v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'CLASSE_PLEINE',
        'valeurs', pg_catalog.jsonb_build_object('effectif', v_c.effectif, 'capacite', v_c.seuil_max));
    END IF;
    IF v_s.type_public = 'enfant' AND v_s.foyer IS NOT NULL AND v_s.foyer = ANY (v_c.foyers_enfants) THEN
      v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'FRATRIE_MEME_CLASSE', 'valeurs', '{}'::jsonb);
    END IF;
    v_e := NULL;
    IF pg_catalog.cardinality(v_c.cohortes_membres) > 0 AND v_s.cohorte_ordre IS NOT NULL AND v_s.type_public = 'enfant' THEN
      SELECT pg_catalog.max(pg_catalog.abs(v_s.cohorte_ordre - x)) INTO v_e FROM pg_catalog.unnest(v_c.cohortes_membres) x;
      IF v_ecart_bloq > 0 AND v_e >= v_ecart_bloq THEN
        v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'TRANCHE_AGE_TROP_ELOIGNEE',
          'valeurs', pg_catalog.jsonb_build_object('tranche_sujet', v_s.cohorte, 'ecart', v_e,
                       'tranches_classe', (SELECT pg_catalog.jsonb_agg(DISTINCT x ORDER BY x) FROM pg_catalog.unnest(v_c.cohortes_membres) x)));
      END IF;
    END IF;
    v_nuit := NULL;
    IF v_s.fuseau IS NOT NULL THEN
      v_nuit := private.moteur_nuit(v_c.jours, v_c.heures, v_c.m, v_off,
                                    CASE v_s.type_public WHEN 'enfant' THEN v_nuit_e ELSE v_nuit_a END);
      IF v_nuit IS NOT NULL THEN
        v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'HORAIRE_DE_NUIT', 'valeurs', v_nuit);
      END IF;
    END IF;

    -- Critere horaire
    v_w := (v_poids ->> 'horaire')::numeric;
    IF v_mode_voeu IN ('demande', 'simule') AND pg_catalog.cardinality(v_voeu_m) > 0 THEN
      v_r := private.moteur_s_plat(v_voeu_m, v_c.m, v_tol, v_wsais);
      v_comm := private.moteur_communs(v_voeu_m, v_c.m);
      v_note := v_r[1];
      v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'horaire', 'etat', 'connu', 'note', v_note, 'poids', v_w,
        'code', CASE WHEN pg_catalog.round(v_note, 4) >= 1 THEN 'HORAIRE_IDENTIQUE' WHEN v_note >= 0.5 THEN 'HORAIRE_PROCHE' ELSE 'HORAIRE_ELOIGNE' END,
        'valeurs', v_comm || pg_catalog.jsonb_build_object('creneaux_demandes', pg_catalog.cardinality(v_voeu_m) / 4,
                     'creneaux_classe', pg_catalog.cardinality(v_c.m) / 4,
                     's_min', pg_catalog.round(v_r[2], 4), 's_max', pg_catalog.round(v_r[3], 4)));
      IF pg_catalog.round(v_r[2], 4) <> pg_catalog.round(v_r[3], 4) THEN
        v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'horaire', 'etat', 'connu', 'note', v_note, 'poids', 0,
          'code', 'HORAIRE_DECALE_SELON_SAISON', 'sens', 'neutre',
          'valeurs', pg_catalog.jsonb_build_object('s_min', pg_catalog.round(v_r[2], 4), 's_max', pg_catalog.round(v_r[3], 4)));
      END IF;
      IF v_note < v_hres THEN
        v_resv := v_resv || pg_catalog.jsonb_build_object('code', 'HORAIRE_SANS_RAPPORT');
      END IF;
    ELSIF v_mode_voeu = 'moments' THEN
      v_part := private.moteur_part_moments(v_s.voeu_moments, v_s.fuseau, v_c.jours, v_c.heures, v_c.timezone_iana);
      IF v_part IS NULL THEN
        v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'horaire', 'etat', 'inconnu', 'poids', v_w, 'code', 'HORAIRE_INCONNU');
      ELSE
        v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'horaire', 'etat', 'connu', 'note', v_part, 'poids', v_w,
          'code', 'HORAIRE_PAR_MOMENTS', 'valeurs', pg_catalog.jsonb_build_object('moments', to_jsonb(v_s.voeu_moments)));
      END IF;
    ELSIF v_mode_voeu = 'disponibilites' THEN
      v_part := private.moteur_part_dispos(v_s.voeu_m, v_c.m, v_c.durees);
      IF v_part IS NULL THEN
        v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'horaire', 'etat', 'inconnu', 'poids', v_w, 'code', 'HORAIRE_INCONNU');
      ELSE
        v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'horaire', 'etat', 'connu', 'note', v_part, 'poids', v_w,
          'code', 'HORAIRE_PAR_DISPONIBILITES', 'valeurs', '{}'::jsonb);
      END IF;
    ELSE
      v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'horaire', 'etat', 'inconnu', 'poids', v_w, 'code', 'HORAIRE_INCONNU');
    END IF;
    IF v_s.fuseau IS NULL THEN
      v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'horaire', 'etat', 'inconnu', 'poids', 0, 'code', 'FUSEAU_INCONNU');
    END IF;

    -- Critere niveau (deux echelles, jamais melangees : P16)
    v_w := (v_poids ->> 'niveau')::numeric;
    IF v_s.etape_niveau IS NOT NULL AND v_c.programme_niveau_id IS NOT NULL AND v_s.etape_version = v_c.etape_version THEN
      v_e := pg_catalog.abs(v_s.etape_rang - v_c.etape_rang);
      v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'niveau', 'etat', 'connu',
        'note', private.moteur_note_ecart(v_t_etp, v_e), 'poids', v_w,
        'code', CASE v_e WHEN 0 THEN 'ETAPE_IDENTIQUE' WHEN 1 THEN 'ETAPE_VOISINE' ELSE 'ETAPE_ELOIGNEE' END,
        'valeurs', pg_catalog.jsonb_build_object('ecart', v_e, 'source_classe', 'classe'));
    ELSIF v_s.niveau_n IS NOT NULL AND v_c.niveau_n IS NOT NULL THEN
      v_e := pg_catalog.abs(v_s.niveau_n - v_c.niveau_n);
      v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'niveau', 'etat', 'connu',
        'note', private.moteur_note_ecart(v_t_niv, v_e), 'poids', v_w,
        'code', CASE v_e WHEN 0 THEN 'NIVEAU_IDENTIQUE' WHEN 1 THEN 'NIVEAU_VOISIN' ELSE 'NIVEAU_ELOIGNE' END,
        'valeurs', pg_catalog.jsonb_build_object('niveau_sujet', v_s.niveau_declare, 'niveau_classe', v_c.niveau_texte,
                     'niveau_classe_n', v_c.niveau_n, 'ecart', v_e, 'source_classe', v_c.source_niveau));
      IF v_e >= 3 THEN
        v_resv := v_resv || pg_catalog.jsonb_build_object('code', 'NIVEAU_ELOIGNE');
      END IF;
    ELSE
      v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'niveau', 'etat', 'inconnu', 'poids', v_w, 'code', 'NIVEAU_INCONNU');
    END IF;

    -- Critere age (sans objet pour un adulte)
    IF v_s.type_public = 'enfant' THEN
      v_w := (v_poids ->> 'age')::numeric;
      IF pg_catalog.cardinality(v_c.cohortes_membres) = 0 THEN
        v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'age', 'etat', 'inconnu', 'poids', v_w, 'code', 'AGE_CLASSE_VIDE');
      ELSIF v_s.cohorte_ordre IS NULL THEN
        v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'age', 'etat', 'inconnu', 'poids', v_w, 'code', 'AGE_INCONNU');
      ELSE
        SELECT pg_catalog.max(pg_catalog.abs(v_s.cohorte_ordre - x)) INTO v_e FROM pg_catalog.unnest(v_c.cohortes_membres) x;
        v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'age', 'etat', 'connu',
          'note', private.moteur_note_ecart(v_t_age, v_e), 'poids', v_w,
          'code', CASE WHEN v_e = 0 THEN 'AGE_MEME_TRANCHE' ELSE 'AGE_TRANCHE_VOISINE' END,
          'valeurs', pg_catalog.jsonb_build_object('tranche_sujet', v_s.cohorte, 'ecart', v_e));
      END IF;
    END IF;

    -- Critere remplissage (R2 du 10/10 : d'abord la classe la plus proche de son plafond)
    v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'remplissage', 'etat', 'connu',
      'note', least(1::numeric, (v_c.effectif + 1)::numeric / v_c.seuil_max), 'poids', (v_poids ->> 'remplissage')::numeric,
      'code', CASE WHEN v_places = 1 THEN 'PLACE_DERNIERE' WHEN v_c.effectif = 0 THEN 'CLASSE_VIDE'
                   WHEN v_c.effectif + 1 < v_minimum THEN 'SOUS_LE_MINIMUM' ELSE 'PLACES_LIBRES' END,
      'valeurs', pg_catalog.jsonb_build_object('effectif', v_c.effectif, 'capacite', v_c.seuil_max, 'minimum', v_minimum));

    -- Critere langue (une reserve, jamais un blocage : M3)
    v_w := (v_poids ->> 'langue')::numeric;
    IF v_s.langue IS NULL OR v_c.langue_code IS NULL THEN
      v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'langue', 'etat', 'inconnu', 'poids', v_w, 'code', 'LANGUE_INCONNUE');
    ELSE
      v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'langue', 'etat', 'connu',
        'note', CASE WHEN v_s.langue = v_c.langue_code THEN 1 ELSE 0 END, 'poids', v_w,
        'code', CASE WHEN v_s.langue = v_c.langue_code THEN 'LANGUE_IDENTIQUE' ELSE 'LANGUE_DIFFERENTE' END,
        'valeurs', pg_catalog.jsonb_build_object('langue_sujet', v_s.langue, 'langue_classe', v_c.langue_code));
      IF v_s.langue <> v_c.langue_code THEN
        v_resv := v_resv || pg_catalog.jsonb_build_object('code', 'LANGUE_DIFFERENTE');
      END IF;
    END IF;

    -- Critere enseignant (une classe en attente reste valide : R7)
    v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'enseignant', 'etat', 'connu',
      'note', CASE WHEN v_c.teacher_id IS NOT NULL AND v_c.etat = 'active' THEN 1 ELSE v_sans_ens END,
      'poids', (v_poids ->> 'enseignant')::numeric,
      'code', CASE WHEN v_c.teacher_id IS NOT NULL AND v_c.etat = 'active' THEN 'ENSEIGNANT_EN_PLACE' ELSE 'EN_ATTENTE_ENSEIGNANT' END);

    -- Critere fratrie_enseignant (sans objet : adulte, ou aucun autre enfant du foyer en classe)
    IF v_s.type_public = 'enfant' AND v_fr_n > 0 THEN
      v_w := (v_poids ->> 'fratrie_enseignant')::numeric;
      IF v_c.teacher_id IS NULL THEN
        v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'fratrie_enseignant', 'etat', 'inconnu', 'poids', v_w,
          'code', 'FRATRIE_ENSEIGNANT_INCONNU');
      ELSE
        v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'fratrie_enseignant', 'etat', 'connu', 'poids', v_w,
          'note', CASE WHEN v_c.teacher_id = ANY (v_fr_teachers) THEN 0 ELSE 1 END,
          'code', CASE WHEN v_c.teacher_id = ANY (v_fr_teachers) THEN 'MEME_ENSEIGNANT_QUE_LA_FRATRIE' ELSE 'ENSEIGNANT_DIFFERENT_DE_LA_FRATRIE' END);
      END IF;
    END IF;

    v_res := private.moteur_score(v_crit, v_neutre);
    v_na := v_na + 1;
    v_arr[v_na] := pg_catalog.jsonb_build_object(
      'classe_id', v_c.id, 'libelle', v_c.libelle, 'numero', v_c.numero,
      'score', v_res -> 'score', 'completude', v_res -> 'completude',
      'classe', pg_catalog.jsonb_build_object(
        'type_public', v_c.type_public, 'genre_public', v_c.genre_public, 'mixte', v_c.mixte,
        'langue_code', v_c.langue_code, 'niveau', v_c.niveau_texte, 'etat', v_c.etat,
        'effectif', v_c.effectif, 'capacite', v_c.seuil_max, 'places', greatest(v_places, 0),
        'enseignant', CASE WHEN v_c.teacher_id IS NULL THEN NULL ELSE pg_catalog.jsonb_build_object(
            'id', v_c.teacher_id, 'titre_public', v_c.ens_titre,
            'prenom', CASE WHEN v_masque THEN NULL ELSE v_c.ens_prenom END,
            'nom', CASE WHEN v_masque THEN NULL ELSE v_c.ens_nom END) END,
        'creneaux', (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', v_c.jours[i], 'heure', v_c.heures[i],
                       'duree', v_c.durees[i], 'fuseau', v_c.timezone_iana) ORDER BY i), '[]'::jsonb)
                       FROM pg_catalog.generate_series(1, coalesce(pg_catalog.cardinality(v_c.jours), 0)) i)),
      'blocages', v_bloc, 'reserves', v_resv, '_crit', v_crit,
      '_eligible', pg_catalog.jsonb_array_length(v_bloc) = 0 AND (v_res ->> 'score')::numeric >= v_seuil
                   AND (v_res ->> 'completude')::numeric >= v_cmin AND pg_catalog.jsonb_array_length(v_resv) = 0,
      '_nb', pg_catalog.jsonb_array_length(v_bloc), '_r', 0,
      '_t', (CASE WHEN v_c.teacher_id IS NOT NULL AND v_c.etat = 'active' THEN '0' ELSE '1' END)
            || (CASE WHEN v_c.mixte THEN '1' ELSE '0' END) || pg_catalog.lpad((99 - v_c.effectif)::text, 2, '0')
            || pg_catalog.to_char(v_c.created_at AT TIME ZONE 'UTC', 'YYYYMMDDHH24MISSUS'),
      '_id', v_c.id::text);
  END LOOP;

  v_ord := private.moteur_ordonner(pg_catalog.to_jsonb(v_arr), v_marge);
  v_total := pg_catalog.jsonb_array_length(v_ord);
  SELECT pg_catalog.jsonb_build_object(
           'conseille', pg_catalog.count(*) FILTER (WHERE x ->> 'bande' = 'conseille'),
           'possible', pg_catalog.count(*) FILTER (WHERE x ->> 'bande' = 'possible'),
           'ne_convient_pas', pg_catalog.count(*) FILTER (WHERE x ->> 'bande' = 'ne_convient_pas'),
           'total', pg_catalog.count(*))
    INTO v_compte FROM pg_catalog.jsonb_array_elements(v_ord) x;
  v_nconseille := (v_compte ->> 'conseille')::integer;

  v_cause := NULL;
  IF v_nconseille = 0 THEN
    IF (v_compte ->> 'possible')::integer = 0 THEN v_cause := 'AUCUNE_COMPATIBLE';
    ELSIF EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(v_ord) x
                   WHERE x ->> 'bande' = 'possible' AND (x ->> 'completude')::numeric < v_cmin
                     AND (x ->> 'score')::numeric >= v_seuil) THEN v_cause := 'DONNEES_INSUFFISANTES';
    ELSE v_cause := 'SCORES_TROP_BAS'; END IF;
  END IF;

  -- Que faire quand rien n'est conseille (R2, R3 du 10/10)
  v_suite := pg_catalog.jsonb_build_object('code', 'RIEN', 'semblables_sans_classe', 0, 'minimum', v_minimum, 'regroupement_cle', NULL);
  IF v_nconseille = 0 THEN
    v_best := CASE WHEN v_total > 0 THEN v_ord -> 0 ELSE NULL END;
    IF v_best IS NOT NULL AND v_best ->> 'bande' = 'ne_convient_pas'
       AND pg_catalog.jsonb_array_length(v_best -> 'blocages') = 1
       AND v_best -> 'blocages' -> 0 ->> 'code' = 'CLASSE_PLEINE' THEN
      v_suite := v_suite || pg_catalog.jsonb_build_object('code', 'LIBERER_UNE_PLACE');
    ELSE
      v_cle := private.moteur_cle_regroupement(v_s.type_public, v_s.genre, v_s.langue,
                 CASE WHEN v_mode_voeu IN ('demande', 'simule') THEN v_voeu_m ELSE '{}'::integer[] END, v_s.niveau_declare);
      IF v_cle IS NOT NULL THEN
        SELECT pg_catalog.count(*)::integer INTO v_n
          FROM private.moteur_sujets('sans_classe') z
         WHERE z.voeu_mode = 'demande'
           AND private.moteur_cle_regroupement(z.type_public, z.genre, z.langue, z.voeu_m, z.niveau_declare) = v_cle;
        v_n := v_n + CASE WHEN v_s.classe_actuelle IS NOT NULL THEN 1 ELSE 0 END;
        v_suite := pg_catalog.jsonb_build_object('code',
          CASE WHEN v_n >= v_minimum THEN 'CREER_UNE_CLASSE' ELSE 'ATTENDRE_DES_SEMBLABLES' END,
          'semblables_sans_classe', v_n, 'minimum', v_minimum, 'regroupement_cle', pg_catalog.md5(v_cle));
      END IF;
    END IF;
  END IF;

  -- La page (curseur sur le rang, empreinte des reglages)
  SELECT coalesce(pg_catalog.jsonb_agg(q.x ORDER BY (q.x ->> 'rang')::integer), '[]'::jsonb) INTO v_page FROM (
    SELECT x FROM pg_catalog.jsonb_array_elements(v_ord) e(x)
     WHERE (x ->> 'rang')::integer > v_cur_rang AND (v_bandes IS NULL OR x ->> 'bande' = ANY (v_bandes))
     ORDER BY (x ->> 'rang')::integer LIMIT p_taille + 1) q;
  v_lignes := '[]'::jsonb;
  SELECT coalesce(pg_catalog.jsonb_agg(
           private.moteur_nettoyer(q.x) || pg_catalog.jsonb_build_object(
             'raisons', private.moteur_noter(q.x -> '_crit', v_neutre) -> 'raisons', 'classe',
             (q.x -> 'classe') || pg_catalog.jsonb_build_object('creneaux',
               private.moteur_creneaux_chez(q.x -> 'classe' -> 'creneaux', v_s.fuseau))) ORDER BY q.o), '[]'::jsonb)
    INTO v_lignes FROM pg_catalog.jsonb_array_elements(v_page) WITH ORDINALITY q(x, o) WHERE q.o <= p_taille;

  v_prereq := private.moteur_prerequis(v_s.sorte, v_s.type_public, v_s.photo, v_s.genre, v_s.compte_valide,
                                       v_s.foyer, v_s.classe_actuelle, v_s.incoherent, p_mode);
  RETURN pg_catalog.jsonb_build_object(
    'moteur', pg_catalog.jsonb_build_object('nom', 'classes_conseillees', 'version', private.moteur_version(),
      'reglages', private.moteur_reglages_empreinte(), 'calcule_le', pg_catalog.to_char(pg_catalog.clock_timestamp() AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
      'jour_academie', private.jour_academie(), 'mode', p_mode),
    'sujet', pg_catalog.jsonb_build_object('sorte', v_s.sorte, 'id', v_s.id, 'type_public', v_s.type_public,
      'genre', v_s.genre, 'tranche', v_s.cohorte, 'langue', v_s.langue, 'niveau_declare', v_s.niveau_declare,
      'fuseau', v_s.fuseau, 'voeu', pg_catalog.jsonb_build_object('mode', v_mode_voeu, 'creneaux', v_voeu_cren,
        'moments', pg_catalog.to_jsonb(v_s.voeu_moments)),
      'classe_actuelle', v_s.classe_actuelle, 'prerequis', v_prereq,
      'placement_possible', pg_catalog.jsonb_array_length(v_prereq) = 0),
    'meta', pg_catalog.jsonb_build_object('conseilles', v_nconseille, 'aucun_conseil', v_cause, 'compte', v_compte),
    'lignes', v_lignes,
    'suite', v_suite,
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
  FOREACH v_f IN ARRAY ARRAY['private.moteur_communs(integer[],integer[])', 'private.moteur_creneaux_chez(jsonb,text)', 'private.moteur_score(jsonb,numeric)']::regprocedure[] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_f);
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM agent_ro', v_f);
    END IF;
  END LOOP;
  v_f := 'public.classes_conseillees(uuid,uuid,text,jsonb,text,integer)'::regprocedure;
  ALTER FUNCTION public.classes_conseillees(uuid, uuid, text, jsonb, text, integer) OWNER TO postgres;
  REVOKE ALL ON FUNCTION public.classes_conseillees(uuid, uuid, text, jsonb, text, integer) FROM PUBLIC, anon, service_role;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    REVOKE ALL ON FUNCTION public.classes_conseillees(uuid, uuid, text, jsonb, text, integer) FROM agent_ro;
  END IF;
  GRANT EXECUTE ON FUNCTION public.classes_conseillees(uuid, uuid, text, jsonb, text, integer) TO authenticated;
  FOREACH v_role IN ARRAY ARRAY['anon', 'service_role'] LOOP
    IF pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'GE-MOTEURS : % peut executer classes_conseillees', v_role;
    END IF;
  END LOOP;
  IF NOT pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
    RAISE EXCEPTION 'GE-MOTEURS : authenticated ne peut pas executer classes_conseillees';
  END IF;
END
$postflight$;

COMMENT ON FUNCTION public.classes_conseillees(uuid, uuid, text, jsonb, text, integer) IS
  'V1-S-MOTEURS: guard_type=CAPACITE:classes.voir; moteur (a) MOTEURS.md §3 : classes rangees en conseille, possible, ne_convient_pas pour un eleve ou un apprenant ; lecture seule STABLE; date=2026-11-29.';
