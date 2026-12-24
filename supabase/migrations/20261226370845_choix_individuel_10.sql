DO $m$ DECLARE t text := $charge$
-- Choisir une place de classe apres une demande individuelle la remplace, meme aux memes heures.
CREATE OR REPLACE FUNCTION public.choisir_carte_vitrine(p_eleve_id uuid, p_carte text, p_fuseau text, p_cle uuid, p_voeu jsonb DEFAULT NULL::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
 SET jit TO 'off'
 SET work_mem TO '32MB'
AS $function$
DECLARE
  v_acteur uuid := auth.uid();
  v_emp text;
  v_i private.ge_idempotence;
  v_foyer uuid;
  v_int jsonb;
  v_sujet jsonb;
  v_carte jsonb;
  v_voeu jsonb;
  v_fz text;
  v_codes text[];
  v_refus text[];
  v_code text;
  v_perso boolean := (p_carte = 'personnalise');
  v_d public.demandes_horaires_famille%ROWTYPE;
  v_remplace uuid;
  v_nouveau uuid;
  v_type text; v_langue text;
  v_jours smallint[]; v_heures smallint[]; v_minutes smallint[];
  v_source text; v_offre uuid; v_groupe uuid;
  v_rep jsonb;
  v_nconseillees integer;
  v_reponse jsonb;
  v_donnees jsonb;
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() IN ('guardian', 'student'), false)
     OR p_eleve_id IS NULL
     OR NOT coalesce(public.peut_decrire_apprenant(p_eleve_id), false) THEN
    RAISE EXCEPTION 'VitrineNonAutorisee' USING ERRCODE = '42501';
  END IF;
  IF p_cle IS NULL OR p_carte IS NULL OR pg_catalog.btrim(p_carte) = '' OR pg_catalog.length(p_carte) > 64
     OR (p_fuseau IS NOT NULL AND private.moteur_fuseau_valide(p_fuseau) IS NULL) THEN
    RAISE EXCEPTION 'VitrineParametresInvalides' USING ERRCODE = '22023';
  END IF;
  v_voeu := private.vitrine_voeu_valide(p_voeu);

  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('ge:cle:' || v_acteur::text || ':' || p_cle::text, 0));
  v_emp := pg_catalog.md5(pg_catalog.jsonb_build_object('e', p_eleve_id, 'c', p_carte, 'f', p_fuseau, 'v', v_voeu)::text);
  SELECT i.* INTO v_i FROM private.ge_idempotence i WHERE i.acteur_id = v_acteur AND i.cle = p_cle;
  IF FOUND THEN
    IF v_i.geste = 'choisir_carte_vitrine' AND v_i.empreinte = v_emp THEN
      RETURN v_i.reponse || pg_catalog.jsonb_build_object('rejoue', true);
    END IF;
    RETURN private.ge_reponse(false, 'cle_deja_utilisee', '{}'::jsonb, '{}'::jsonb);
  END IF;

  -- Verrous : foyer, eleve (puis cle de regroupement, puis classe, plus bas).
  v_foyer := private.ge_foyer_de(p_eleve_id);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, p_eleve_id));
  PERFORM private.ge_verrouiller('eleve', p_eleve_id);
  -- CY-S1 (01/12/2026) : un verrou par carte (jeton = type | langue | horaire) avant de recalculer les places : deux
  -- familles a la meme seconde passent l'une apres l'autre, la seconde voit la demande de la premiere.
  IF NOT v_perso THEN
    PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('vitrine:carte:' || p_carte, 0));
  END IF;

  -- Le recalcul : les cartes d'aujourd'hui pour cet eleve (le voeu simule ne sert qu'a ranger, pas au jeton).
  v_int := private.vitrine_cartes(p_eleve_id, p_fuseau, CASE WHEN v_perso THEN NULL ELSE v_voeu END);
  -- VT-STOCK (01/12/2026) : les cellules sont recalculees au clic comme les autres cartes (reglage eteint : rien ne change).
  IF NOT v_perso THEN
    v_int := private.vitrine_completer(v_int, p_eleve_id, p_fuseau, v_voeu);
  END IF;
  v_sujet := v_int -> 'sujet';
  v_fz := v_sujet ->> 'fuseau';
  SELECT coalesce(pg_catalog.array_agg(e.x ->> 'code'), '{}'::text[]) INTO v_codes
    FROM pg_catalog.jsonb_array_elements(v_int -> 'prerequis') e(x);

  -- Ce que la famille doit regler d'abord, dans l'ordre (VITRINE §2.4).
  v_code := CASE
    WHEN 'ELEVE_NON_OFFICIEL' = ANY (v_codes) THEN 'eleve_non_officiel'
    WHEN 'DEJA_EN_CLASSE' = ANY (v_codes) THEN 'deja_en_classe'
    WHEN 'COMPTE_NON_VALIDE' = ANY (v_codes) THEN 'compte_non_valide'
    WHEN coalesce(private.dette_famille_ouverte(v_foyer), 0) > 0 THEN 'famille_en_dette'
    WHEN 'PHOTO_ENFANT_MANQUANTE' = ANY (v_codes) THEN 'photo_manquante'
    WHEN v_fz IS NULL THEN 'fuseau_inconnu'
    WHEN v_sujet ->> 'langue' IS NULL THEN 'langue_inconnue'
    END;
  IF v_code IS NOT NULL THEN
    RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, v_code, p_carte);
  END IF;

  v_type := v_sujet ->> 'type_public';
  v_langue := v_sujet ->> 'langue';

  IF v_perso THEN
    -- Creneau personnalise : jour ET heure obligatoires.
    IF v_voeu IS NULL OR pg_catalog.jsonb_array_length(v_voeu -> 'creneaux') = 0 THEN
      RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, 'creneau_manquant', p_carte);
    END IF;
    -- HORAIRES-MINUTES (03/12/2026) : une demande ne porte que des heures ; un voeu a la minute n'est jamais ramene a
    -- l'heure entiere en silence.
    IF EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(v_voeu -> 'creneaux') x
                WHERE coalesce((x ->> 'minute')::integer, 0) <> 0) THEN
      RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, 'minute_non_prise', p_carte);
    END IF;
    SELECT pg_catalog.array_agg(q.jour::smallint ORDER BY q.jour), pg_catalog.array_agg(q.heure::smallint ORDER BY q.jour)
      INTO v_jours, v_heures
      FROM (SELECT DISTINCT ON ((x ->> 'jour')::integer) (x ->> 'jour')::integer AS jour, (x ->> 'heure')::integer AS heure
              FROM pg_catalog.jsonb_array_elements(v_voeu -> 'creneaux') x
             ORDER BY (x ->> 'jour')::integer, (x ->> 'heure')::integer) q;
    v_source := 'personnalisee';
    v_fz := coalesce(private.moteur_fuseau_valide(v_voeu ->> 'fuseau'), v_fz);
  ELSE
    SELECT e.x INTO v_carte FROM pg_catalog.jsonb_array_elements(v_int -> 'cartes') e(x) WHERE e.x ->> 'jeton' = p_carte;
    IF v_carte IS NULL THEN
      RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, 'carte_perimee', p_carte);
    END IF;
    PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('ge:regroupement:' || p_carte, 0));
    IF v_carte ->> 'sorte' = 'classe' THEN
      v_groupe := (v_carte ->> 'groupe')::uuid;
      PERFORM private.ge_verrouiller('classe', v_groupe);
      v_refus := private.ge_placement_refus(p_eleve_id, v_groupe);
      IF pg_catalog.cardinality(v_refus) > 0 THEN
        RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer,
                 CASE WHEN 'classe_pleine' = ANY (v_refus) THEN 'place_prise' ELSE v_refus[1] END, p_carte);
      END IF;
      v_source := 'classe';
    ELSIF v_carte ->> 'sorte' = 'cellule' THEN
      -- VT-STOCK : une cellule (au moins vitrine.cellules_min_enseignants enseignants a cet instant) devient une demande
      -- personnalisee, jours et heures de la cellule chez la famille ; la direction place (placement direct eteint).
      v_source := 'personnalisee';
    ELSE
      v_offre := (v_carte ->> 'offre')::uuid;
      v_source := 'offre';
    END IF;
    -- Les jours et heures de la carte, chez la famille (meme calcul que offres_compatibles : instant_creneau).
    SELECT pg_catalog.array_agg(q.jour::smallint ORDER BY q.jour), pg_catalog.array_agg(q.heure::smallint ORDER BY q.jour),
           pg_catalog.array_agg(q.minute::smallint ORDER BY q.jour)
      INTO v_jours, v_heures, v_minutes
      FROM (SELECT DISTINCT ON (z.jour) z.jour, z.heure, z.minute FROM (
              SELECT extract(isodow FROM z0.l)::integer AS jour, extract(hour FROM z0.l)::integer AS heure,
                     extract(minute FROM z0.l)::integer AS minute
                FROM (SELECT (public.instant_creneau((c ->> 'jour')::integer, (c ->> 'heure')::integer, c ->> 'fuseau')
                              + pg_catalog.make_interval(mins => CASE WHEN (c ->> 'minute') ~ '^[0-5]?[0-9]$'
                                                                      THEN (c ->> 'minute')::integer ELSE 0 END))
                             AT TIME ZONE v_fz AS l
                        FROM pg_catalog.jsonb_array_elements(v_carte -> 'source_creneaux') c) z0) z
             ORDER BY z.jour, z.heure, z.minute) q;
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.unnest(v_minutes) x WHERE x <> 0) THEN
      v_minutes := NULL;
    END IF;
    IF v_carte ->> 'langue' IS NOT NULL THEN
      v_langue := v_carte ->> 'langue';
    END IF;
  END IF;

  -- Une seule demande vivante par eleve : la meme carte ne change rien ; une demande en attente est remplacee ; une demande
  -- deja validee par la direction ne se remplace pas ici.
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d
   WHERE d.eleve_id = p_eleve_id AND d.etat IN ('envoyee', 'classe_validee', 'enseignant_affecte') FOR UPDATE;
  IF FOUND THEN
    IF v_d.etat <> 'envoyee' THEN
      RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, 'demande_en_cours', p_carte);
    END IF;
    IF v_d.format = 'classe' AND ((v_source = 'classe' AND v_d.source = 'classe' AND v_d.groupe_souhaite_id = v_groupe)
       OR (v_source = 'offre' AND v_d.source = 'offre' AND v_d.offre_id = v_offre)
       OR (v_source = 'personnalisee' AND v_d.source = 'personnalisee' AND v_d.jours = v_jours AND v_d.heures_locales = v_heures
           AND v_d.minutes_locales IS NOT DISTINCT FROM v_minutes
           AND v_d.fuseau_iana = v_fz)) THEN
      v_reponse := private.ge_reponse(true, 'deja_fait', '{}'::jsonb,
                     pg_catalog.jsonb_build_object('demande', v_d.id, 'etat', v_carte ->> 'etat'));
      INSERT INTO private.ge_idempotence (acteur_id, cle, geste, empreinte, reponse)
      VALUES (v_acteur, p_cle, 'choisir_carte_vitrine', v_emp, v_reponse);
      RETURN v_reponse;
    END IF;
    PERFORM public.retirer_demande_horaire(p_eleve_id, 'remplacee_par_un_nouveau_choix');
    v_remplace := v_d.id;
  END IF;

  INSERT INTO public.demandes_horaires_famille
    (eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales, minutes_locales, source, offre_id,
     groupe_souhaite_id)
  VALUES
    (p_eleve_id, v_type, v_langue, v_fz, v_jours, v_heures, v_minutes, v_source, v_offre, v_groupe)
  RETURNING id INTO v_nouveau;

  IF v_source = 'offre' THEN
    INSERT INTO public.intentions_horaire (eleve_id, offre_id, fuseau_affiche, heure_affichee, jours_affiches, created_by)
    VALUES (p_eleve_id, v_offre, v_fz, v_heures[1], v_jours, v_acteur);
  END IF;
  UPDATE public.student_profiles SET format_souhaite = 'classe'
   WHERE profile_id = p_eleve_id AND format_souhaite IS DISTINCT FROM 'classe';
  UPDATE public.student_profiles SET diagnostic_statut = 'a_planifier'
   WHERE profile_id = p_eleve_id AND diagnostic_statut = 'non_requis';

  -- VT-12 : de quoi mesurer « tres pertinent » (rang et bande de la carte choisie, nombre de cartes conseillees, version, reglages).
  SELECT pg_catalog.count(*)::integer INTO v_nconseillees
    FROM pg_catalog.jsonb_array_elements(v_int -> 'cartes') e(x) WHERE e.x ->> 'bande' = 'conseille';
  INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, foyer_id, issue, code, details)
  VALUES ('choisir_carte_vitrine', v_acteur, 'eleve', p_eleve_id, v_foyer, 'fait', 'demande_envoyee',
          pg_catalog.jsonb_build_object(
            'source', v_source, 'demande', v_nouveau, 'remplace', v_remplace,
            'carte', CASE WHEN v_perso THEN NULL ELSE p_carte END,
            'rang_carte', (v_carte ->> 'rang')::integer, 'bande_carte', v_carte ->> 'bande',
            'etat_carte', v_carte ->> 'etat', 'sorte_carte', v_carte ->> 'sorte', 'cartes_conseillees', v_nconseillees,
            'cartes_total', pg_catalog.jsonb_array_length(v_int -> 'cartes'),
            'moteur_version', v_int -> 'moteur' ->> 'version', 'reglages', v_int -> 'moteur' ->> 'reglages',
            'placement_direct_demande', coalesce((SELECT (c.value #>> '{}')::boolean FROM public.app_config c
                                                   WHERE c.key = 'vitrine.placement_direct_famille'), false)));
  PERFORM public.log_sensitive_access('choix_carte_vitrine', 'demandes_horaires_famille', v_nouveau::text,
            pg_catalog.jsonb_build_object('eleve_id', p_eleve_id, 'source', v_source));

  v_donnees := pg_catalog.jsonb_build_object('demande', v_nouveau, 'etat', v_carte ->> 'etat');
  v_reponse := private.ge_reponse(true, 'demande_envoyee', '{}'::jsonb, v_donnees);
  INSERT INTO private.ge_idempotence (acteur_id, cle, geste, empreinte, reponse)
  VALUES (v_acteur, p_cle, 'choisir_carte_vitrine', v_emp, v_reponse);
  RETURN v_reponse;
END;
$function$;

-- Rien a payer tant qu'aucun enseignant n'est trouve.
CREATE OR REPLACE FUNCTION private.rch_options(p_profil uuid)
 RETURNS TABLE(nb_mois integer, formule text, montant bigint, dette bigint, avance bigint, mois_debut date, avance_detail jsonb)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_m0 date := private.fac_mois_courant();
  v_etat text := private.rch_etat(p_profil);
  v_dette jsonb := private.rch_dette(p_profil);
  v_d bigint := (v_dette ->> 'totalMineur')::bigint;
  -- H22 (directeur, 18/12/2026) : un profil paie au plus N mois en une fois (reglage paiement.mois_max, 1 par
  -- defaut), ce qui est du compris. Ce qui est du se paie toujours en entier : chaque mois du (un mois au prorata
  -- compris) compte pour un ; les mois d'avance remplissent ce qui reste.
  v_mois_max integer := private.rch_mois_max();
  v_avance_max integer;
  v_debut date;
  v_fin_eng date;
  v_fin_fac date;
  v_a jsonb;
  n integer;
BEGIN
  v_avance_max := greatest(v_mois_max - CASE WHEN v_d > 0
                                             THEN pg_catalog.jsonb_array_length(v_dette -> 'mois') ELSE 0 END, 0);
  -- Ce qui est du seul : toujours propose (H22 : meme au-dela de N mois, la dette se paie en entier).
  IF v_d > 0 THEN
    RETURN QUERY SELECT 0, 'libre'::text, v_d, v_d, 0::bigint, NULL::date, NULL::jsonb;
  END IF;
  IF v_avance_max = 0 THEN
    RETURN;
  END IF;
  IF v_etat = 'en_classe' THEN
    -- Le premier mois d'avance : apres le mois courant, apres le dernier mois deja prepaye, et apres le dernier mois
    -- deja facture (PAIEMENT-AVANCE-APRES-FACTURES : un mois deja facture n'est jamais paye une seconde fois).
    SELECT max((e.mois_debut + pg_catalog.make_interval(months => e.nb_mois))::date) INTO v_fin_eng
      FROM public.engagements_prepaiement e WHERE e.profile_id = p_profil;
    SELECT max((x.mois + interval '1 month')::date) INTO v_fin_fac
      FROM public.factures_mensuelles x WHERE x.profile_id = p_profil AND x.statut <> 'annulee';
    v_debut := greatest((v_m0 + interval '1 month')::date, coalesce(v_fin_eng, v_m0), coalesce(v_fin_fac, v_m0));
    FOR n IN 1..v_avance_max LOOP  -- H22 : au plus N mois, ce qui est du compris
      v_a := private.rch_prix_avance(p_profil, v_debut, n);
      EXIT WHEN v_a IS NULL;
      RETURN QUERY SELECT n, v_a ->> 'formule', v_d + (v_a ->> 'totalMineur')::bigint, v_d,
                          (v_a ->> 'totalMineur')::bigint, v_debut, private.rch_sans_remise_avance(v_a, v_mois_max);
    END LOOP;
  ELSIF v_etat = 'avant_premier_mois' THEN
    -- VT-PAIEMENT (11/12/2026) : une demande vivante qui a deja sa garantie (en reserve, ou affectee a une classe pas
    -- encore commencee) a deja paye son premier mois : aucun second mois n'est propose.
    IF EXISTS (SELECT 1 FROM public.garanties_demande g
                 JOIN public.demandes_horaires_famille d ON d.id = g.demande_id
                WHERE g.profile_id = p_profil AND g.etat IN ('en_reserve', 'affectee')
                  AND d.etat IN ('envoyee', 'classe_validee', 'enseignant_affecte')) THEN
      RETURN;
    END IF;
    -- Un cours individuel se paie quand l'enseignant est trouve, jamais avec la demande.
    IF EXISTS (SELECT 1 FROM public.demandes_horaires_famille d
                WHERE d.eleve_id = p_profil AND d.etat = 'envoyee' AND d.format = 'individuel') THEN
      RETURN;
    END IF;
    -- Avant le premier mois reel : un seul mois, le mois courant, au prix qu'aura sa facture.
    v_a := private.rch_prix_avance(p_profil, v_m0, 1);
    IF v_a IS NOT NULL THEN
      RETURN QUERY SELECT 1, 'mois'::text, v_d + (v_a ->> 'totalMineur')::bigint, v_d, (v_a ->> 'totalMineur')::bigint,
                          NULL::date, private.rch_sans_remise_avance(v_a - 'debut' - 'fin', v_mois_max);
    END IF;
  END IF;
END;
$function$;

-- Un cours individuel ne compte pas comme une classe : ses heures comptent deja dans les heures de la semaine.
CREATE OR REPLACE FUNCTION app_private.classes_actives_enseignant(p_teacher_id uuid, p_sauf_groupe_id uuid DEFAULT NULL::uuid)
 RETURNS integer
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  SELECT pg_catalog.count(*)::integer
    FROM public.groupes g
   WHERE g.teacher_id = p_teacher_id
     AND g.ended_at IS NULL
     AND g.etat = 'active'
     AND g.format IS DISTINCT FROM 'individuel'
     AND g.id IS DISTINCT FROM p_sauf_groupe_id;
$function$;
$charge$; BEGIN IF pg_catalog.md5(t) <> '56a80e8e519141a15ee719a3371078f5' THEN RAISE EXCEPTION 'morceau 10 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('public.repondre_contre_proposition(uuid,boolean,uuid)')) IS DISTINCT FROM '44dad6b34ab6a3224b300c53db60bd10' THEN
  RAISE EXCEPTION 'morceau 10 : le morceau 9 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('app_private.classes_actives_enseignant(uuid,uuid)')) = '8a496e33ad137a8df46df951937e3d1c' THEN
  RAISE EXCEPTION 'morceau 10 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
