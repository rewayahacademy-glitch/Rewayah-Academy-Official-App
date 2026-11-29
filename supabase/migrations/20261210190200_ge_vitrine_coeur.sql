-- GE V2-VITRINE VT-S1 (3/4) : le coeur du classement, appele par la direction ET par la famille (VITRINE.md §3.1).
--   * private.moteur_ordonner       : retouche (une cle de ligne facultative `_hors`) ; sans cette cle, resultat identique a l'ancien corps ;
--   * private.moteur_creneaux_json  : les creneaux d'une ligne en jsonb (remplace un sous-SELECT qui coutait ~0,5 ms par candidat) ;
--   * private.moteur_candidats      : classes ouvertes + (famille seulement) creneaux publies, meme forme ;
--   * private.moteur_classer        : le classement, extrait du corps de classes_conseillees, avec :
--       - `sorte` (classe ou creneau) : les regles propres aux classes sont sans objet pour un creneau ;
--       - l'option `famille` : langue non suivie et genre a fixer deviennent des blocages durs, une ligne bloquee est
--         ecartee sans etre calculee (elle n'existe pas pour la famille), les creneaux publies s'ajoutent ;
--       - l'option `fuseau` : fuseau d'affichage confirme par la famille ;
--   * public.classes_conseillees    : reprise sur le coeur ; son resultat ne change pas (preuve : scenarios_vitrine_non_regression.sql,
--                                     180 appels compares a une copie figee de l'ancien corps, 0 difference).
-- Les corps installes de classes_conseillees (20261210152000) et de moteur_ordonner (20261210151000) sont verifies par leur empreinte
-- md5 avant tout : s'ils different, la migration s'arrete et ne touche a rien. Modele : pg_temp.empreinte de 20261210140100.
-- FICHIER SANS EFFACEMENT. Sans BEGIN/COMMIT de premier niveau.

DO $preflight$
DECLARE
  v_md5 text;
BEGIN
  IF pg_catalog.to_regprocedure('private.moteur_classes()') IS NULL
     OR pg_catalog.to_regprocedure('private.moteur_sujets(text,uuid[],uuid[])') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_placement_refus(uuid,uuid)') IS NULL THEN
    RAISE EXCEPTION 'VT-S1 coeur : les moteurs ou la porte de placement manquent';
  END IF;
  IF pg_catalog.to_regprocedure('private.moteur_classer(uuid,uuid,text,jsonb)') IS NOT NULL THEN
    RAISE EXCEPTION 'VT-S1 coeur : deja installe';
  END IF;
  SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
   WHERE p.oid = 'public.classes_conseillees(uuid,uuid,text,jsonb,text,integer)'::regprocedure;
  IF v_md5 IS DISTINCT FROM '8a382b15b9850169567f52f19f733c45' THEN
    RAISE EXCEPTION 'VT-S1 coeur : le corps installe de classes_conseillees a change (md5 %), arret sans rien toucher', v_md5;
  END IF;
  SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p WHERE p.oid = 'private.moteur_ordonner(jsonb,numeric)'::regprocedure;
  IF v_md5 IS DISTINCT FROM '3a0f7516d15274c797a3d1bd9f77bc55' THEN
    RAISE EXCEPTION 'VT-S1 coeur : le corps installe de moteur_ordonner a change (md5 %), arret sans rien toucher', v_md5;
  END IF;
END
$preflight$;

-- moteur_ordonner : ajoute la cle de ligne facultative `_hors` (vrai pour un creneau publie). Une ligne `_hors` ne compte pas dans
-- le meilleur score qui fixe la bande des classes : le classement relatif des classes ne depend donc jamais des creneaux
-- (VITRINE.md §6, critere 6). Sans `_hors` (les quatre moteurs actuels), le resultat est identique a l'ancien corps.
CREATE OR REPLACE FUNCTION private.moteur_ordonner(p_lignes jsonb, p_marge numeric)
RETURNS jsonb
LANGUAGE sql STABLE SET search_path = ''
AS $f$
  WITH l AS (
    SELECT x, (x ->> 'score')::numeric AS score, (x ->> '_eligible')::boolean AS elig,
           (x ->> '_nb')::integer AS nb, coalesce((x ->> '_r')::numeric, 0) AS rp,
           coalesce((x ->> '_hors')::boolean, false) AS hors
      FROM pg_catalog.jsonb_array_elements(p_lignes) e(x)
  ), s1 AS (SELECT pg_catalog.max(score) FILTER (WHERE NOT hors) AS mc, pg_catalog.max(score) AS ma FROM l WHERE elig), b AS (
    SELECT l.*, CASE WHEN l.nb > 0 THEN 3
                     WHEN l.elig AND l.score >= (SELECT CASE WHEN l.hors THEN s1.ma ELSE s1.mc END FROM s1) - p_marge THEN 1 ELSE 2 END AS bo
      FROM l
  ), o AS (
    SELECT b.*, (pg_catalog.row_number() OVER (
             ORDER BY b.bo, CASE WHEN b.bo = 3 THEN b.nb ELSE 0 END, b.rp, b.score DESC,
                      (b.x ->> '_t') COLLATE "C", (b.x ->> '_id') COLLATE "C"))::integer AS rang
      FROM b
  )
  SELECT coalesce(pg_catalog.jsonb_agg(o.x || pg_catalog.jsonb_build_object(
           'bande', CASE o.bo WHEN 1 THEN 'conseille' WHEN 2 THEN 'possible' ELSE 'ne_convient_pas' END,
           'rang', o.rang) ORDER BY o.rang), '[]'::jsonb)
    FROM o;
$f$;

-- Les creneaux d'une ligne, en jsonb : [{jour, heure, duree, fuseau}], dans l'ordre. Un sous-SELECT dans l'expression de la ligne
-- coutait environ 0,5 ms par candidat (plan et executeur relances a chaque tour) : c'etait les deux tiers du temps du classement.
CREATE FUNCTION private.moteur_creneaux_json(p_jours integer[], p_heures integer[], p_durees integer[], p_tz text)
RETURNS jsonb
LANGUAGE plpgsql IMMUTABLE SET search_path = ''
AS $f$
DECLARE
  v_r jsonb := '[]'::jsonb;
  i integer;
BEGIN
  FOR i IN 1 .. coalesce(pg_catalog.cardinality(p_jours), 0) LOOP
    v_r := v_r || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('jour', p_jours[i], 'heure', p_heures[i],
                                                                           'duree', p_durees[i], 'fuseau', p_tz));
  END LOOP;
  RETURN v_r;
END;
$f$;

-- Les candidats du classement : les classes ouvertes (private.moteur_classes, inchangee) et, pour la famille seulement,
-- les creneaux publies par la direction (offres_horaires.etat = 'publiee'), une ligne par offre, dans la meme forme.
CREATE FUNCTION private.moteur_candidats(p_creneaux boolean)
RETURNS TABLE (
  sorte text, id uuid, libelle text, numero integer, type_public text, genre_public text, mixte boolean, langue_code text,
  niveau_texte text, niveau_n integer, source_niveau text, programme_niveau_id uuid, etape_version uuid, etape_rang integer,
  etat text, teacher_id uuid, seuil_max integer, timezone_iana text, created_at timestamptz, offre_id uuid,
  effectif integer, cohortes_membres integer[], niveaux_membres integer[], foyers_enfants uuid[],
  jours integer[], heures integer[], durees integer[], m integer[],
  ens_prenom text, ens_nom text, ens_titre text)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' SET jit = off
AS $f$
DECLARE
  v_l date[] := private.moteur_lundis();
BEGIN
  RETURN QUERY SELECT 'classe'::text, c.* FROM private.moteur_classes() c;
  IF coalesce(p_creneaux, false) THEN
    RETURN QUERY
    SELECT 'creneau'::text, o.id, 'creneau'::text, NULL::integer, o.type_public, NULL::text, false, o.langue_code,
           NULL::text, NULL::integer, NULL::text, o.programme_niveau_id, et.version_id, et.rang,
           'offre'::text, NULL::uuid, 1, o.fuseau_iana, coalesce(o.publiee_at, o.created_at), o.id,
           0, '{}'::integer[], '{}'::integer[], '{}'::uuid[],
           sl.j, sl.h, sl.d,
           (SELECT coalesce(pg_catalog.array_agg(w.v ORDER BY u.o, w.o), '{}'::integer[])
              FROM ROWS FROM (pg_catalog.unnest(sl.j), pg_catalog.unnest(sl.h)) WITH ORDINALITY u(j, h, o)
              CROSS JOIN LATERAL pg_catalog.unnest(private.moteur_minutes_ref(v_l, u.j, u.h, o.fuseau_iana)) WITH ORDINALITY w(v, o)),
           NULL::text, NULL::text, NULL::text
      FROM public.offres_horaires o
      LEFT JOIN private.moteur_etapes() et ON et.niveau_id = o.programme_niveau_id
      CROSS JOIN LATERAL (
        SELECT pg_catalog.array_agg(x::integer ORDER BY x) AS j,
               pg_catalog.array_agg(o.heure_locale::integer ORDER BY x) AS h,
               pg_catalog.array_agg(o.duree_minutes::integer ORDER BY x) AS d
          FROM pg_catalog.unnest(o.jours) x) sl
     WHERE o.etat = 'publiee'
     ORDER BY o.created_at, o.id;
  END IF;
END;
$f$;

CREATE FUNCTION private.moteur_classer(p_eleve_id uuid, p_apprenant_id uuid, p_mode text, p_options jsonb)
RETURNS jsonb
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
  v_famille boolean := coalesce((p_options ->> 'famille')::boolean, false);
  v_s private.moteur_sujet_t; v_c record;
  v_mode_voeu text; v_voeu_m integer[]; v_voeu_cren jsonb;
  v_fr_teachers uuid[]; v_fr_n integer;
  v_crit jsonb; v_bloc jsonb; v_resv jsonb; v_res jsonb; v_arr jsonb[] := '{}'; v_na integer := 0;
  v_r numeric[]; v_part numeric; v_comm jsonb; v_nuit jsonb;
  v_e integer; v_note numeric; v_code text; v_etat text; v_w numeric; v_places integer;
  v_off integer[]; v_ord jsonb; v_fz text;
BEGIN
  v_nuit_e := ARRAY(SELECT x::integer FROM pg_catalog.jsonb_array_elements_text(private.moteur_reglage('moteur.classes.nuit_enfant')) x);
  v_nuit_a := ARRAY(SELECT x::integer FROM pg_catalog.jsonb_array_elements_text(private.moteur_reglage('moteur.classes.nuit_adulte')) x);

  SELECT * INTO v_s FROM private.moteur_sujets('ids', ARRAY[p_eleve_id], ARRAY[p_apprenant_id]);
  IF NOT FOUND THEN
    RAISE EXCEPTION 'MoteurSujetIntrouvable' USING ERRCODE = 'P0002';
  END IF;


  -- Le fuseau d'affichage confirme par la famille remplace celui du dossier (porte de la famille seulement).
  IF p_options ? 'fuseau' THEN
    v_fz := private.moteur_fuseau_valide(p_options ->> 'fuseau');
    IF v_fz IS NOT NULL THEN
      v_s.fuseau := v_fz;
    END IF;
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

  FOR v_c IN SELECT * FROM private.moteur_candidats(v_famille) c WHERE c.id IS DISTINCT FROM v_s.classe_actuelle LOOP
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
    IF v_c.sorte = 'classe' AND (v_c.genre_public IS NULL OR (v_c.genre_public = 'indetermine' AND NOT v_c.mixte)) THEN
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
    IF v_c.sorte = 'classe' AND v_c.effectif >= v_c.seuil_max THEN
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


    -- Porte de la famille (VITRINE.md §3) : la famille ne voit que sa langue de cours (VT-5) ; un genre inconnu ou une classe
    -- dont le genre n'est pas encore fixe ne se montrent pas ; une ligne bloquee n'est pas calculee, elle n'existe pas pour elle.
    IF v_famille THEN
      IF v_s.langue IS NOT NULL AND v_c.langue_code IS NOT NULL AND v_s.langue <> v_c.langue_code THEN
        v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'LANGUE_NON_SUIVIE', 'valeurs', '{}'::jsonb);
      END IF;
      IF v_c.sorte = 'classe' AND (v_c.genre_public IS NULL OR (v_c.genre_public = 'indetermine' AND NOT v_c.mixte)) THEN
        v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'GENRE_A_FIXER', 'valeurs', '{}'::jsonb);
      END IF;
      IF pg_catalog.jsonb_array_length(v_bloc) > 0 THEN
        CONTINUE;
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
    IF v_c.sorte = 'creneau' AND v_c.programme_niveau_id IS NULL THEN
      NULL;  -- un creneau sans etape : le niveau est sans objet
    ELSIF v_s.etape_niveau IS NOT NULL AND v_c.programme_niveau_id IS NOT NULL AND v_s.etape_version = v_c.etape_version THEN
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
    IF v_s.type_public = 'enfant' AND v_c.sorte = 'classe' THEN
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
    IF v_c.sorte = 'classe' THEN
    v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'remplissage', 'etat', 'connu',
      'note', least(1::numeric, (v_c.effectif + 1)::numeric / v_c.seuil_max), 'poids', (v_poids ->> 'remplissage')::numeric,
      'code', CASE WHEN v_places = 1 THEN 'PLACE_DERNIERE' WHEN v_c.effectif = 0 THEN 'CLASSE_VIDE'
                   WHEN v_c.effectif + 1 < v_minimum THEN 'SOUS_LE_MINIMUM' ELSE 'PLACES_LIBRES' END,
      'valeurs', pg_catalog.jsonb_build_object('effectif', v_c.effectif, 'capacite', v_c.seuil_max, 'minimum', v_minimum));
    END IF;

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
    IF v_c.sorte = 'classe' THEN
    v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'enseignant', 'etat', 'connu',
      'note', CASE WHEN v_c.teacher_id IS NOT NULL AND v_c.etat = 'active' THEN 1 ELSE v_sans_ens END,
      'poids', (v_poids ->> 'enseignant')::numeric,
      'code', CASE WHEN v_c.teacher_id IS NOT NULL AND v_c.etat = 'active' THEN 'ENSEIGNANT_EN_PLACE' ELSE 'EN_ATTENTE_ENSEIGNANT' END);
    END IF;

    -- Critere fratrie_enseignant (sans objet : adulte, ou aucun autre enfant du foyer en classe)
    IF v_s.type_public = 'enfant' AND v_fr_n > 0 AND v_c.sorte = 'classe' THEN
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
        'creneaux', private.moteur_creneaux_json(v_c.jours, v_c.heures, v_c.durees, v_c.timezone_iana)),
      'blocages', v_bloc, 'reserves', v_resv, '_crit', v_crit,
      '_eligible', pg_catalog.jsonb_array_length(v_bloc) = 0 AND (v_res ->> 'score')::numeric >= v_seuil
                   AND (v_res ->> 'completude')::numeric >= v_cmin AND pg_catalog.jsonb_array_length(v_resv) = 0,
      '_nb', pg_catalog.jsonb_array_length(v_bloc), '_r', 0,
      '_t', CASE WHEN v_c.sorte = 'creneau' THEN '9' || pg_catalog.to_char(v_c.created_at AT TIME ZONE 'UTC', 'YYYYMMDDHH24MISSUS')
            ELSE (CASE WHEN v_c.teacher_id IS NOT NULL AND v_c.etat = 'active' THEN '0' ELSE '1' END)
            || (CASE WHEN v_c.mixte THEN '1' ELSE '0' END) || pg_catalog.lpad((99 - v_c.effectif)::text, 2, '0')
            || pg_catalog.to_char(v_c.created_at AT TIME ZONE 'UTC', 'YYYYMMDDHH24MISSUS') END,
      '_id', v_c.id::text,
      '_sorte', v_c.sorte,
      '_hors', (v_c.sorte = 'creneau'),
      '_offre', v_c.offre_id,
      '_sig', CASE WHEN v_famille THEN private.moteur_signature(v_c.m) END);
  END LOOP;

  v_ord := private.moteur_ordonner(pg_catalog.to_jsonb(v_arr), v_marge);

  RETURN pg_catalog.jsonb_build_object(
    'sujet', pg_catalog.to_jsonb(v_s), 'voeu_mode', v_mode_voeu, 'voeu_m', pg_catalog.to_jsonb(v_voeu_m),
    'voeu_creneaux', v_voeu_cren, 'ordre', v_ord, 'minimum', v_minimum);
END;
$f$;

CREATE OR REPLACE FUNCTION public.classes_conseillees(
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
  v_cmin numeric := (private.moteur_reglage('moteur.completude_min_conseil') #>> '{}')::numeric;
  v_seuil numeric := (private.moteur_reglage('moteur.classes.seuil_conseille') #>> '{}')::numeric;
  v_minimum integer;
  v_s private.moteur_sujet_t;
  v_noyau jsonb;
  v_mode_voeu text; v_voeu_m integer[]; v_voeu_cren jsonb;
  v_ord jsonb; v_page jsonb; v_cur jsonb; v_cur_rang integer := 0; v_bandes text[];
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

  -- Le classement est dans le coeur prive (une fois), que la famille appelle aussi (VITRINE.md §3).
  v_noyau := private.moteur_classer(p_eleve_id, p_apprenant_id, p_mode, p_options);
  v_s := pg_catalog.jsonb_populate_record(NULL::private.moteur_sujet_t, v_noyau -> 'sujet');
  v_mode_voeu := v_noyau ->> 'voeu_mode';
  v_voeu_m := ARRAY(SELECT (e.x)::integer FROM pg_catalog.jsonb_array_elements_text(v_noyau -> 'voeu_m') WITH ORDINALITY e(x, o) ORDER BY e.o);
  v_voeu_cren := v_noyau -> 'voeu_creneaux';
  v_ord := v_noyau -> 'ordre';
  v_minimum := (v_noyau ->> 'minimum')::integer;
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
  v_p pg_catalog.pg_proc%ROWTYPE;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['private.moteur_creneaux_json(integer[],integer[],integer[],text)', 'private.moteur_candidats(boolean)', 'private.moteur_classer(uuid,uuid,text,jsonb)']::regprocedure[] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_f);
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM agent_ro', v_f);
    END IF;
    SELECT p.* INTO v_p FROM pg_catalog.pg_proc p WHERE p.oid = v_f;
    IF (NOT v_p.prosecdef AND v_f <> 'private.moteur_creneaux_json(integer[],integer[],integer[],text)'::regprocedure) OR v_p.proconfig IS NULL OR NOT ('search_path=""' = ANY (v_p.proconfig)) THEN
      RAISE EXCEPTION 'VT-S1 coeur : % mal formee', v_f;
    END IF;
    FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role'] LOOP
      IF pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
        RAISE EXCEPTION 'VT-S1 coeur : % peut executer %', v_role, v_f;
      END IF;
    END LOOP;
  END LOOP;
  v_f := 'public.classes_conseillees(uuid,uuid,text,jsonb,text,integer)'::regprocedure;
  IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE') OR pg_catalog.has_function_privilege('service_role', v_f, 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
    RAISE EXCEPTION 'VT-S1 coeur : les droits de classes_conseillees ont change';
  END IF;
END
$postflight$;

COMMENT ON FUNCTION private.moteur_creneaux_json(integer[], integer[], integer[], text) IS
  'VT-S1: guard_type=PRIVATE_HELPER; les creneaux d''une ligne du classement en jsonb ; date=2026-11-30.';
COMMENT ON FUNCTION private.moteur_candidats(boolean) IS
  'VT-S1: guard_type=PRIVATE_HELPER; classes ouvertes + creneaux publies (famille) ; lecture seule ; date=2026-11-30.';
COMMENT ON FUNCTION private.moteur_classer(uuid, uuid, text, jsonb) IS
  'VT-S1: guard_type=PRIVATE_HELPER; le classement des classes, un seul coeur pour la direction et la famille (VITRINE.md §3.1) ; lecture seule ; date=2026-11-30.';
COMMENT ON FUNCTION public.classes_conseillees(uuid, uuid, text, jsonb, text, integer) IS
  'V1-S-MOTEURS: guard_type=CAPACITE:classes.voir; moteur (a) MOTEURS.md §3 : classes rangees en conseille, possible, ne_convient_pas pour un eleve ou un apprenant ; lecture seule STABLE ; repris sur private.moteur_classer par VT-S1 (resultat inchange) ; date=2026-11-30.';
