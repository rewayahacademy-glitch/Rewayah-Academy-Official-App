DO $m$ DECLARE t text := $charge$
-- Proposer un autre creneau a une demande individuelle : ses seances, sa duree.
CREATE OR REPLACE FUNCTION public.contre_proposer(p_demande uuid, p_creneau jsonb, p_motif text, p_cle uuid, p_delai_heures integer DEFAULT 72)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
 SET jit TO 'off'
AS $function$
DECLARE
  v_o jsonb;
  v_acteur uuid;
  v_d public.demandes_horaires_famille%ROWTYPE;
  v_foyer uuid;
  v_k integer := public.app_config_int('groupe.seances_par_semaine', 3);
  v_jours integer[];
  v_heures integer[];
  v_heure integer;
  v_minute integer := 0;
  v_fz text;
  v_classe uuid;
  v_g public.groupes%ROWTYPE;
  v_raisons text[];
  v_prop jsonb;
  v_nb jsonb;
  v_ens integer;
  v_genre text;
  v_cohorte text;
  v_niveau text;
  v_dem integer;
  v_places integer;
  v_echeance timestamptz;
BEGIN
  v_o := private.ge_ouvrir('contre_proposer', p_cle,
           pg_catalog.jsonb_build_object('demande', p_demande, 'creneau', p_creneau, 'delai', p_delai_heures), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;
  IF p_delai_heures IS NULL OR p_delai_heures NOT BETWEEN 1 AND 336 THEN
    RETURN private.ge_refuser('contre_proposer', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', 'p_delai_heures'), 'demande', p_demande);
  END IF;
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande;
  IF NOT FOUND THEN
    RETURN private.ge_refuser('contre_proposer', v_o, 'introuvable',
             pg_catalog.jsonb_build_object('cible', 'demande'), 'demande', p_demande);
  END IF;
  v_foyer := private.ge_foyer_de(v_d.eleve_id);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, v_d.eleve_id));
  PERFORM private.ge_verrouiller('eleve', v_d.eleve_id);
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande FOR UPDATE;
  IF v_d.etat <> 'envoyee' THEN
    RETURN private.ge_refuser('contre_proposer', v_o, 'demande_deja_traitee',
             pg_catalog.jsonb_build_object('etat', v_d.etat), 'demande', p_demande);
  END IF;
  IF v_d.contre_proposition IS NOT NULL AND v_d.contre_proposition_reponse IS NULL THEN
    RETURN private.ge_refuser('contre_proposer', v_o, 'etat_incompatible',
             pg_catalog.jsonb_build_object('etat', 'contre_proposee'), 'demande', p_demande);
  END IF;
  IF v_d.format = 'individuel' THEN
    v_k := v_d.seances_semaine;
  END IF;
  SELECT p.gender::text, sp.cohorte, coalesce(v_d.niveau_declare, sp.niveau_declare) INTO v_genre, v_cohorte, v_niveau
    FROM public.profiles p LEFT JOIN public.student_profiles sp ON sp.profile_id = p.id AND sp.deleted_at IS NULL
   WHERE p.id = v_d.eleve_id;

  IF pg_catalog.jsonb_typeof(p_creneau) IS DISTINCT FROM 'object' THEN
    RETURN private.ge_refuser('contre_proposer', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', 'p_creneau'), 'demande', p_demande);
  END IF;

  IF p_creneau ? 'classe' THEN
    -- Une classe existante : ouverte, du meme public et de la meme langue, avec de la place, qui accepte l'eleve.
    IF coalesce(p_creneau ->> 'classe', '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'parametre_invalide',
               pg_catalog.jsonb_build_object('champ', 'classe'), 'demande', p_demande);
    END IF;
    v_classe := (p_creneau ->> 'classe')::uuid;
    SELECT g.* INTO v_g FROM public.groupes g WHERE g.id = v_classe;
    IF NOT FOUND OR v_g.ended_at IS NOT NULL THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'introuvable',
               pg_catalog.jsonb_build_object('cible', 'classe'), 'demande', p_demande);
    END IF;
    IF v_g.type_public <> v_d.type_public OR coalesce(v_g.langue_code, v_d.langue_code) <> v_d.langue_code THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'classe_incompatible',
               pg_catalog.jsonb_build_object('classe', v_classe), 'demande', p_demande);
    END IF;
    IF (SELECT pg_catalog.count(*) FROM public.groupe_membres m WHERE m.groupe_id = v_classe AND m.left_at IS NULL) >= v_g.seuil_max THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'classe_complete',
               pg_catalog.jsonb_build_object('classe', v_classe), 'demande', p_demande);
    END IF;
    v_raisons := private.ge_placement_refus(v_d.eleve_id, v_classe);
    IF pg_catalog.cardinality(v_raisons) > 0 THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'placement_impossible',
               pg_catalog.jsonb_build_object('raisons', pg_catalog.to_jsonb(v_raisons)), 'demande', p_demande);
    END IF;
    SELECT pg_catalog.array_agg(c.weekday::integer ORDER BY c.weekday, c.hour_local),
           pg_catalog.array_agg(c.hour_local::integer ORDER BY c.weekday, c.hour_local)
      INTO v_jours, v_heures
      FROM (SELECT gc.weekday, gc.hour_local FROM public.groupe_creneaux gc WHERE gc.groupe_id = v_classe
            UNION SELECT v_g.weekday, v_g.hour_local
             WHERE NOT EXISTS (SELECT 1 FROM public.groupe_creneaux gc WHERE gc.groupe_id = v_classe)) c;
    v_prop := pg_catalog.jsonb_build_object('sorte', 'classe', 'classe', v_classe,
                'jours', pg_catalog.to_jsonb(v_jours), 'heures_locales', pg_catalog.to_jsonb(v_heures), 'fuseau', v_g.timezone_iana);
  ELSE
    -- Une cellule : v_k jours distincts, une heure, un fuseau ; un enseignant au moins et une place au moins.
    IF pg_catalog.jsonb_typeof(p_creneau -> 'jours') IS DISTINCT FROM 'array'
       OR EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements_text(p_creneau -> 'jours') j WHERE j !~ '^[1-7]$')
       OR coalesce(p_creneau ->> 'heure', '') !~ '^[0-9]{1,2}$' OR (p_creneau ->> 'heure')::integer > 23
       OR ((p_creneau ->> 'minute') IS NOT NULL AND (p_creneau ->> 'minute') !~ '^(0|15|30|45)$') THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'creneaux_invalides',
               pg_catalog.jsonb_build_object('champ', 'p_creneau'), 'demande', p_demande);
    END IF;
    SELECT pg_catalog.array_agg(DISTINCT j::integer ORDER BY j::integer) INTO v_jours
      FROM pg_catalog.jsonb_array_elements_text(p_creneau -> 'jours') j;
    v_heure := (p_creneau ->> 'heure')::integer;
    -- CY-S2 : la minute (pas de 15), 0 par defaut.
    v_minute := coalesce((p_creneau ->> 'minute')::integer, 0);
    v_fz := coalesce(private.moteur_fuseau_valide(p_creneau ->> 'fuseau'), v_d.fuseau_iana);
    IF pg_catalog.cardinality(v_jours) <> v_k
       OR pg_catalog.cardinality(v_jours) <> pg_catalog.jsonb_array_length(p_creneau -> 'jours')
       OR (p_creneau ? 'fuseau' AND private.moteur_fuseau_valide(p_creneau ->> 'fuseau') IS NULL) THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'creneaux_invalides',
               pg_catalog.jsonb_build_object('champ', 'p_creneau', 'jours_attendus', v_k), 'demande', p_demande);
    END IF;
    IF v_fz = v_d.fuseau_iana AND v_jours = v_d.jours::integer[]
       AND pg_catalog.array_fill(v_heure, ARRAY[v_k]) = v_d.heures_locales::integer[]
       AND pg_catalog.array_fill(v_minute, ARRAY[v_k])
           = coalesce(v_d.minutes_locales::integer[], pg_catalog.array_fill(0, ARRAY[v_k])) THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'creneau_identique', '{}'::jsonb, 'demande', p_demande);
    END IF;
    v_nb := private.of_nombres_cartes(v_d.eleve_id, pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
              'jeton', 'cy', 'langue', v_d.langue_code, 'groupe', NULL,
              'creneaux', (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', j, 'heure', v_heure,
                             'duree', coalesce(v_d.duree_minutes::integer, app_private.duree_seance_minutes(NULL, v_d.type_public)) + v_minute, 'fuseau', v_fz))
                             FROM pg_catalog.unnest(v_jours) j))));
    v_ens := coalesce((v_nb -> 'cy' ->> 'nb_enseignants')::integer, 0);
    IF v_ens < 1 THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'aucun_enseignant', '{}'::jsonb, 'demande', p_demande);
    END IF;
    SELECT coalesce(pg_catalog.sum(x.n), 0)::integer INTO v_dem
      FROM private.cy_demandes_par_jeton(v_d.type_public, v_d.langue_code, v_genre, v_cohorte, v_d.eleve_id) x
     WHERE x.jeton = pg_catalog.md5(v_d.type_public || '|' || v_d.langue_code || '|' || private.moteur_signature(private.cy_decaler(
             private.moteur_plat(private.moteur_lundis(), v_jours, pg_catalog.array_fill(v_heure, ARRAY[v_k]),
                                 pg_catalog.array_fill(v_fz, ARRAY[v_k])), pg_catalog.array_fill(v_minute, ARRAY[v_k]))));
    -- Un cours individuel ne prend aucune place de classe : un enseignant libre suffit.
    v_places := CASE WHEN v_d.format = 'individuel' THEN v_ens
                     ELSE v_ens * private.cy_taille(v_d.type_public, v_niveau) - v_dem END;
    IF v_places < 1 THEN
      RETURN private.ge_refuser('contre_proposer', v_o, 'creneau_complet',
               pg_catalog.jsonb_build_object('enseignants', v_ens, 'demandes', v_dem), 'demande', p_demande);
    END IF;
    v_prop := pg_catalog.jsonb_build_object('sorte', 'cellule', 'jours', pg_catalog.to_jsonb(v_jours),
                'heures_locales', pg_catalog.to_jsonb(pg_catalog.array_fill(v_heure, ARRAY[v_k])),
                'minute', v_minute, 'minutes_locales', pg_catalog.to_jsonb(pg_catalog.array_fill(v_minute, ARRAY[v_k])),
                'fuseau', v_fz,
                'enseignants', v_ens, 'places_restantes', v_places);
  END IF;

  v_echeance := pg_catalog.now() + pg_catalog.make_interval(hours => p_delai_heures);
  UPDATE public.demandes_horaires_famille
     SET contre_proposition = v_prop,
         contre_proposee_le = pg_catalog.now(),
         contre_proposition_echeance = v_echeance,
         contre_proposition_reponse = NULL,
         contre_proposition_repondue_le = NULL,
         prise_en_charge_par = coalesce(prise_en_charge_par, v_acteur),
         prise_en_charge_le = coalesce(prise_en_charge_le, pg_catalog.now()),
         updated_at = pg_catalog.now()
   WHERE id = p_demande;
  PERFORM private.push1_clore(ARRAY['demande_horaire_recue'], p_demande::text);
  PERFORM private.ge_notifier_famille(v_d.eleve_id, 'creneau_contre_propose',
    pg_catalog.jsonb_build_object('demande_id', p_demande, 'eleve_id', v_d.eleve_id,
      'echeance', private.cy_iso(v_echeance), 'creneau', v_prop - 'enseignants' - 'places_restantes'),
    '/tuteur/demandes', 'cy_cp:' || p_demande::text || ':' || pg_catalog.gen_random_uuid()::text);
  RETURN private.ge_conclure('contre_proposer', p_cle, v_o, 'fait', '{}'::jsonb,
           pg_catalog.jsonb_build_object('demande', p_demande, 'etat', 'contre_proposee', 'contre_proposition', v_prop,
             'echeance', private.cy_iso(v_echeance)),
           'demande', p_demande, v_foyer, v_o ->> 'motif', pg_catalog.jsonb_build_object('contre_proposition', v_prop));
END;
$function$;
$charge$; BEGIN IF pg_catalog.md5(t) <> '065b320ab45a33a5e1219181290d6b18' THEN RAISE EXCEPTION 'morceau 8 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('public.demande_creneau_direction(uuid)')) IS DISTINCT FROM 'e0ae2053a7fe99a58a26cfad76b1df34' THEN
  RAISE EXCEPTION 'morceau 8 : le morceau 7 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('public.contre_proposer(uuid,jsonb,text,uuid,integer)')) = 'ed1dc24f20a2b4593ed48266df494be8' THEN
  RAISE EXCEPTION 'morceau 8 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
