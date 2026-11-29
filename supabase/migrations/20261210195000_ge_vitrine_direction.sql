-- GE V2-VITRINE VT-D (serveur) : ce que la direction lit et fait sur la vitrine.
-- Cahier : docs/current/GESTION-ELEVES/VITRINE.md §4 et §6 (VT-D). Trois portes, additives, aucune donnee modifiee a l'installation :
--   1. public.apercu_vitrine_eleve   : « ce que la famille voit », la MEME projection (private.vitrine_pour), derriere classes.voir.
--   2. public.choix_classe_vitrine   : la file des choix de classe (demandes source 'classe' encore ouvertes), lecture seule.
--   3. public.placer_choix_classe    : placer d'un clic l'eleve dans la classe que sa famille a choisie ; la porte du placement
--      (private.ge_pl_placer, donc private.ge_placement_refus) decide ; si elle accepte, la demande passe a classe_validee.
-- Sans BEGIN/COMMIT de premier niveau ; aucun effacement.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.vitrine_pour(uuid,text,jsonb,text,integer)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_pl_placer(uuid,uuid,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_pl_classe_json(uuid)') IS NULL THEN
    RAISE EXCEPTION 'VT-D : VT-S1 ou le placement ne sont pas installes';
  END IF;
  IF pg_catalog.to_regprocedure('public.apercu_vitrine_eleve(uuid,text,jsonb,text,integer)') IS NOT NULL THEN
    RAISE EXCEPTION 'VT-D : deja installe';
  END IF;
END
$preflight$;

-- 1. L'apercu de la direction : la meme projection que la porte de la famille, sans le cloisonnement du foyer.
CREATE FUNCTION public.apercu_vitrine_eleve(
  p_eleve_id uuid,
  p_fuseau text DEFAULT NULL,
  p_voeu jsonb DEFAULT NULL,
  p_curseur text DEFAULT NULL,
  p_taille integer DEFAULT 12
) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' SET jit = off
AS $f$
BEGIN
  PERFORM private.moteur_garde('classes.voir');
  IF p_eleve_id IS NULL OR p_taille IS NULL OR p_taille NOT BETWEEN 1 AND 24
     OR (p_fuseau IS NOT NULL AND private.moteur_fuseau_valide(p_fuseau) IS NULL)
     OR NOT EXISTS (SELECT 1 FROM public.student_profiles sp WHERE sp.profile_id = p_eleve_id AND sp.deleted_at IS NULL) THEN
    RAISE EXCEPTION 'VitrineParametresInvalides' USING ERRCODE = '22023';
  END IF;
  RETURN private.vitrine_pour(p_eleve_id, p_fuseau, p_voeu, p_curseur, p_taille);
END;
$f$;

-- 2. La file des choix de classe.
CREATE FUNCTION public.choix_classe_vitrine(p_decalage integer DEFAULT 0, p_taille integer DEFAULT 50)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' SET jit = off
AS $f$
DECLARE
  v_masque boolean := coalesce(public.agent_identite_masquee(), false);
  v_peut boolean;
  v_total integer;
  v_lignes jsonb;
BEGIN
  PERFORM private.moteur_garde('classes.voir');
  IF p_taille IS NULL OR p_taille NOT BETWEEN 1 AND 100 OR p_decalage IS NULL OR p_decalage < 0 THEN
    RAISE EXCEPTION 'VitrineParametresInvalides' USING ERRCODE = '22023';
  END IF;
  v_peut := coalesce(private.a_capacite('classes.placer'), false);
  SELECT pg_catalog.count(*)::integer INTO v_total
    FROM public.demandes_horaires_famille d
   WHERE d.source = 'classe' AND d.etat = 'envoyee';
  SELECT coalesce(pg_catalog.jsonb_agg(l.x ORDER BY l.o), '[]'::jsonb) INTO v_lignes FROM (
    SELECT pg_catalog.row_number() OVER (ORDER BY d.created_at, d.id) AS o,
           pg_catalog.jsonb_build_object(
             'demande_id', d.id, 'cree_le', d.created_at,
             'eleve', pg_catalog.jsonb_build_object('id', d.eleve_id,
                'prenom', CASE WHEN v_masque THEN NULL ELSE p.first_name END,
                'nom', CASE WHEN v_masque THEN NULL ELSE p.last_name END,
                'type_public', d.type_public),
             'classe', private.ge_pl_classe_json(d.groupe_souhaite_id) || pg_catalog.jsonb_build_object(
                'effectif', (SELECT pg_catalog.count(*) FROM public.groupe_membres m WHERE m.groupe_id = d.groupe_souhaite_id AND m.left_at IS NULL),
                'seuil_max', g.seuil_max),
             'jours', d.jours, 'heures_locales', d.heures_locales, 'fuseau', d.fuseau_iana,
             'deja_en_classe', EXISTS (SELECT 1 FROM public.groupe_membres m WHERE m.student_id = d.eleve_id AND m.left_at IS NULL),
             'peut_placer', v_peut) AS x
      FROM public.demandes_horaires_famille d
      JOIN public.profiles p ON p.id = d.eleve_id
      JOIN public.groupes g ON g.id = d.groupe_souhaite_id
     WHERE d.source = 'classe' AND d.etat = 'envoyee'
     ORDER BY d.created_at, d.id
     OFFSET p_decalage LIMIT p_taille) l;
  RETURN pg_catalog.jsonb_build_object('total', v_total, 'lignes', v_lignes,
    'page', pg_catalog.jsonb_build_object('decalage', p_decalage, 'taille', p_taille, 'fin', p_decalage + p_taille >= v_total));
END;
$f$;

-- 3. Le placement en un clic. La porte du placement decide ; un refus laisse la demande ouverte.
CREATE FUNCTION public.placer_choix_classe(p_demande uuid, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = ''
AS $f$
DECLARE
  v_o jsonb;
  v_d public.demandes_horaires_famille%ROWTYPE;
  v_foyer uuid;
  v_res jsonb;
  v_deja boolean;
BEGIN
  v_o := private.ge_ouvrir('placer_choix_classe', p_cle, pg_catalog.jsonb_build_object('demande', p_demande), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  IF p_demande IS NULL THEN
    RETURN private.ge_refuser('placer_choix_classe', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', 'p_demande'), 'demande', NULL);
  END IF;
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande;
  IF NOT FOUND OR v_d.source <> 'classe' OR v_d.groupe_souhaite_id IS NULL THEN
    RETURN private.ge_refuser('placer_choix_classe', v_o, 'introuvable',
             pg_catalog.jsonb_build_object('cible', 'demande'), 'demande', p_demande);
  END IF;
  v_foyer := private.ge_foyer_de(v_d.eleve_id);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, v_d.eleve_id));
  PERFORM private.ge_verrouiller('eleve', v_d.eleve_id);
  PERFORM private.ge_verrouiller('classe', v_d.groupe_souhaite_id);
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.id = p_demande FOR UPDATE;
  IF v_d.etat <> 'envoyee' THEN
    RETURN private.ge_refuser('placer_choix_classe', v_o, 'demande_deja_traitee',
             pg_catalog.jsonb_build_object('etat', v_d.etat), 'demande', p_demande);
  END IF;
  v_deja := EXISTS (SELECT 1 FROM public.groupe_membres m
                     WHERE m.groupe_id = v_d.groupe_souhaite_id AND m.student_id = v_d.eleve_id AND m.left_at IS NULL);
  IF NOT v_deja THEN
    v_res := private.ge_pl_placer(v_d.eleve_id, v_d.groupe_souhaite_id, p_motif);
    IF NOT (v_res ->> 'ok')::boolean THEN
      RETURN private.ge_refuser('placer_choix_classe', v_o, v_res ->> 'code',
               pg_catalog.jsonb_build_object('raisons', v_res -> 'raisons'), 'demande', p_demande);
    END IF;
  END IF;
  UPDATE public.demandes_horaires_famille
     SET etat = 'classe_validee', groupe_id = v_d.groupe_souhaite_id, updated_at = pg_catalog.now()
   WHERE id = p_demande;
  RETURN private.ge_conclure('placer_choix_classe', p_cle, v_o, CASE WHEN v_deja THEN 'deja_fait' ELSE 'fait' END, '{}'::jsonb,
           pg_catalog.jsonb_build_object('demande', p_demande, 'eleve', v_d.eleve_id,
             'classe', private.ge_pl_classe_json(v_d.groupe_souhaite_id), 'phase', 'en_classe'),
           'demande', p_demande, v_foyer, p_motif,
           pg_catalog.jsonb_build_object('classe', v_d.groupe_souhaite_id, 'eleve', v_d.eleve_id));
END;
$f$;

INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
  ('apercu_vitrine_eleve', 'classes.voir', 'classes',
   'Voir la vitrine d''un eleve comme sa famille la voit (memes cartes, meme projection)',
   '[{"nom":"p_eleve_id","type":"uuid","requis":true,"sens":"l eleve"},{"nom":"p_fuseau","type":"text","requis":false,"sens":"fuseau d affichage"},{"nom":"p_voeu","type":"jsonb","requis":false,"sens":"voeu simule"},{"nom":"p_curseur","type":"text","requis":false,"sens":"page suivante"},{"nom":"p_taille","type":"integer","requis":false,"sens":"1 a 24"}]'::jsonb,
   true, 'agir', 'VT-D'),
  ('choix_classe_vitrine', 'classes.voir', 'classes',
   'Lire la file des classes choisies par les familles dans la vitrine, en attente de placement',
   '[{"nom":"p_decalage","type":"integer","requis":false,"sens":"lignes a sauter"},{"nom":"p_taille","type":"integer","requis":false,"sens":"1 a 100"}]'::jsonb,
   true, 'agir', 'VT-D'),
  ('placer_choix_classe', 'classes.placer', 'classes',
   'Placer un eleve dans la classe que sa famille a choisie dans la vitrine (la demande passe a classe validee)',
   '[{"nom":"p_demande","type":"uuid","requis":true,"sens":"la demande de classe"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d idempotence"}]'::jsonb,
   false, 'jamais', 'VT-D')
ON CONFLICT (nom) DO NOTHING;

DO $postflight$
DECLARE
  v_f regprocedure;
  v_role text;
  v_p pg_catalog.pg_proc%ROWTYPE;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'public.apercu_vitrine_eleve(uuid,text,jsonb,text,integer)', 'public.choix_classe_vitrine(integer,integer)',
    'public.placer_choix_classe(uuid,text,uuid)']::regprocedure[] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, service_role', v_f);
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM agent_ro', v_f);
    END IF;
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_f);
    SELECT p.* INTO v_p FROM pg_catalog.pg_proc p WHERE p.oid = v_f;
    IF NOT v_p.prosecdef OR v_p.proconfig IS NULL OR NOT ('search_path=""' = ANY (v_p.proconfig)) THEN
      RAISE EXCEPTION 'VT-D : % mal formee', v_f;
    END IF;
    FOREACH v_role IN ARRAY ARRAY['anon', 'service_role'] LOOP
      IF pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
        RAISE EXCEPTION 'VT-D : % peut executer %', v_role, v_f;
      END IF;
    END LOOP;
  END LOOP;
END
$postflight$;

COMMENT ON FUNCTION public.apercu_vitrine_eleve(uuid, text, jsonb, text, integer) IS
  'VT-D: guard_type=CAPACITE:classes.voir; meme projection que vitrine_pour_eleve (private.vitrine_pour) ; lecture seule STABLE ; date=2026-11-30.';
COMMENT ON FUNCTION public.choix_classe_vitrine(integer, integer) IS
  'VT-D: guard_type=CAPACITE:classes.voir; file des demandes source classe ouvertes ; lecture seule STABLE ; date=2026-11-30.';
COMMENT ON FUNCTION public.placer_choix_classe(uuid, text, uuid) IS
  'VT-D: guard_type=CAPACITE:classes.placer; place par private.ge_pl_placer (porte du placement) puis valide la demande ; idempotente par p_cle ; date=2026-11-30.';
