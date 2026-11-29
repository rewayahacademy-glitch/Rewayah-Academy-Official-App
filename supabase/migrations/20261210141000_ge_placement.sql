-- GESTION-ELEVES V1-S-PLACEMENT (29/11/2026), contrat CONTRAT-V1 §3.3 « Gestes ».
-- Accepter et placer, placer, placer plusieurs (succes partiel ligne par ligne), retirer d'une classe, depart date,
-- annulation du depart, reglage de la mixite des enfants, lecture du reglage.
-- Toutes les fonctions suivent le squelette du socle (private.ge_ouvrir ... private.ge_conclure) : capacite, motif,
-- cle d'idempotence, verrous dans l'ordre foyer, eleve, classe, reponse uniforme, journal. Aucune ecriture de
-- `groupe_membres` autre que celle de `public.ajouter_eleve_groupe` (appelee, jamais dupliquee).
--
-- Choix de ce fichier (ECARTS ET PRECISIONS, a relire) :
--   * `accepter_et_placer` exige `inscriptions.decider` (catalogue) ET, seulement s'il y a des placements,
--     `classes.placer` et un motif ; sans placement, c'est une acceptation simple, sans motif.
--   * Les lignes d'un placement groupe sont traitees dans l'ordre des verrous (classes croissantes, puis rang) ; la
--     reponse les rend dans cet ordre, avec leur rang d'origine (`rang`).
--   * `enregistrer_depart` : les factures ne sont pas touchees (aucune regle d'argent nouvelle). Une date future est
--     executee par `private.ge_departs_echus()` (planifiee chaque jour si pg_cron existe).
--   * Codes de refus ajoutes aux codes communs, a traduire par l'ecran : `pas_dans_cette_classe`, `deja_parti`,
--     `aucun_place`, `fait_partiel`, `fiche_non_creee`, `placement_impossible`, plus les neuf codes de
--     `private.ge_placement_refus` et `classe_introuvable`.
--
-- FICHIER SANS EFFACEMENT. Additif. Sans BEGIN/COMMIT de premier niveau.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.ge_ouvrir(text,uuid,jsonb,text,boolean)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_placement_refus(uuid,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_sortir_de_classe(uuid,text,uuid)') IS NULL
     OR pg_catalog.to_regclass('public.eleve_departs') IS NULL THEN
    RAISE EXCEPTION 'PL gestes preflight : le socle ou les gardes de ce lot manquent';
  END IF;
  IF pg_catalog.to_regprocedure('public.placer_eleve(uuid,uuid,text,uuid)') IS NOT NULL THEN
    RAISE EXCEPTION 'PL gestes preflight : deja installe';
  END IF;
END
$preflight$;

-- 1. Le catalogue des gestes (lu par l'ecran Equipe et par l'IA).
INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
  ('placer_eleve', 'classes.placer', 'classes', 'Placer un eleve accepte dans une classe',
   '[{"nom":"p_eleve","type":"uuid","requis":true,"sens":"l eleve"},{"nom":"p_classe","type":"uuid","requis":true,"sens":"la classe"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d idempotence"}]'::jsonb,
   false, 'jamais', 'V1-S-PLACEMENT'),
  ('accepter_et_placer', 'inscriptions.decider', 'inscriptions', 'Accepter une demande et placer ses eleves dans des classes',
   '[{"nom":"p_demande","type":"uuid","requis":true,"sens":"la demande"},{"nom":"p_version_attendue","type":"integer","requis":true,"sens":"version lue"},{"nom":"p_placements","type":"jsonb","requis":true,"sens":"[{apprenant, classe}], vide permis"},{"nom":"p_motif","type":"text","requis":false,"sens":"pourquoi, requis s il y a des placements"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d idempotence"}]'::jsonb,
   false, 'jamais', 'V1-S-PLACEMENT'),
  ('placer_plusieurs', 'classes.placer', 'classes', 'Placer plusieurs eleves dans des classes en une fois',
   '[{"nom":"p_placements","type":"jsonb","requis":true,"sens":"[{eleve, classe}], 1 a 50 lignes"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d idempotence"}]'::jsonb,
   false, 'jamais', 'V1-S-PLACEMENT'),
  ('retirer_de_classe', 'classes.placer', 'classes', 'Retirer un eleve d une classe sans enregistrer son depart',
   '[{"nom":"p_eleve","type":"uuid","requis":true,"sens":"l eleve"},{"nom":"p_classe","type":"uuid","requis":true,"sens":"la classe"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d idempotence"}]'::jsonb,
   false, 'jamais', 'V1-S-PLACEMENT'),
  ('enregistrer_depart', 'eleves.enregistrer_depart', 'eleves', 'Enregistrer le depart date d un eleve decide par sa famille',
   '[{"nom":"p_eleve","type":"uuid","requis":true,"sens":"l eleve"},{"nom":"p_date_effet","type":"date","requis":true,"sens":"d aujourd hui a 92 jours"},{"nom":"p_nature","type":"text","requis":true,"sens":"depart_famille, fin_parcours ou autre"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d idempotence"}]'::jsonb,
   false, 'jamais', 'V1-S-PLACEMENT'),
  ('annuler_depart', 'eleves.enregistrer_depart', 'eleves', 'Annuler un depart enregistre (ne remet pas l eleve en classe)',
   '[{"nom":"p_eleve","type":"uuid","requis":true,"sens":"l eleve"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d idempotence"}]'::jsonb,
   false, 'jamais', 'V1-S-PLACEMENT'),
  ('regler_mixite_enfants', 'reglages.mixite_enfants', 'reglages', 'Activer ou eteindre les classes mixtes pour les enfants',
   '[{"nom":"p_active","type":"boolean","requis":true,"sens":"vrai pour permettre la mixite"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d idempotence"}]'::jsonb,
   false, 'jamais', 'V1-S-PLACEMENT'),
  ('regler_photo_enfant_obligatoire', 'reglages.mixite_enfants', 'reglages', 'Exiger ou non la photo de l enfant pour le placer',
   '[{"nom":"p_valeur","type":"boolean","requis":true,"sens":"vrai pour exiger la photo"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d idempotence"}]'::jsonb,
   false, 'jamais', 'V1-S-PLACEMENT'),
  ('lire_reglages_placement', 'classes.voir', 'classes', 'Lire les reglages du placement (mixite des enfants, photo de l enfant)',
   '[]'::jsonb, true, 'agir', 'V1-S-PLACEMENT')
ON CONFLICT (nom) DO NOTHING;

-- 2. Aides privees.
-- La classe pour une reponse : identifiant, libelle, numero.
CREATE FUNCTION private.ge_pl_classe_json(p_classe uuid)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object('id', g.id, 'libelle', g.libelle,
    'numero', (SELECT n.numero FROM app_private.classes_numerotees() n WHERE n.groupe_id = g.id))
    FROM public.groupes g WHERE g.id = p_classe;
$function$;

-- Un placement : les regles dures, puis l'unique ecriture, celle de ajouter_eleve_groupe.
-- Rend {"ok": bool, "code": ..., "raisons": [...]}. Une exception inattendue de la porte est journalisee
-- (private.ge_journal, geste `placement_exception`) puis devient `placement_impossible` (la capacite manquante, 42501,
-- est relancee).
CREATE FUNCTION private.ge_pl_placer(p_eleve uuid, p_classe uuid, p_motif text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_r text[];
BEGIN
  v_r := private.ge_placement_refus(p_eleve, p_classe);
  IF pg_catalog.cardinality(v_r) > 0 THEN
    RETURN pg_catalog.jsonb_build_object('ok', false, 'code', v_r[1], 'raisons', pg_catalog.to_jsonb(v_r));
  END IF;
  BEGIN
    PERFORM public.ajouter_eleve_groupe(p_classe, p_eleve, p_motif);
  EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE = '42501' THEN
      RAISE;
    END IF;
    -- L'exception ne se perd pas : une ligne au journal (refus, avec l'etat SQL et le message), puis la reponse.
    INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, issue, code, details)
    VALUES ('placement_exception', (SELECT a.profile_id FROM private.ge_acteur() a LIMIT 1), 'eleve', p_eleve,
            'refuse', 'placement_impossible',
            pg_catalog.jsonb_build_object('classe', p_classe, 'sqlstate', SQLSTATE,
                                          'message', pg_catalog.left(SQLERRM, 300)));
    RETURN pg_catalog.jsonb_build_object('ok', false, 'code', 'placement_impossible',
                                         'raisons', pg_catalog.jsonb_build_array('placement_impossible'));
  END;
  RETURN pg_catalog.jsonb_build_object('ok', true, 'code', 'fait');
END;
$function$;
REVOKE ALL ON FUNCTION private.ge_pl_classe_json(uuid) FROM PUBLIC, anon, authenticated, service_role, agent_ro;
REVOKE ALL ON FUNCTION private.ge_pl_placer(uuid, uuid, text) FROM PUBLIC, anon, authenticated, service_role, agent_ro;
COMMENT ON FUNCTION private.ge_pl_classe_json(uuid) IS 'V1-S-PLACEMENT: guard_type=PRIVATE_HELPER; date=2026-11-29.';
COMMENT ON FUNCTION private.ge_pl_placer(uuid, uuid, text) IS
  'V1-S-PLACEMENT: guard_type=PRIVATE_HELPER; une seule ecriture de groupe_membres, par ajouter_eleve_groupe ; date=2026-11-29.';

-- 3. placer_eleve
CREATE FUNCTION public.placer_eleve(p_eleve uuid, p_classe uuid, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_foyer uuid;
  v_res jsonb;
BEGIN
  v_o := private.ge_ouvrir('placer_eleve', p_cle,
           pg_catalog.jsonb_build_object('eleve', p_eleve, 'classe', p_classe), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  IF p_eleve IS NULL OR p_classe IS NULL THEN
    RETURN private.ge_refuser('placer_eleve', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', CASE WHEN p_eleve IS NULL THEN 'p_eleve' ELSE 'p_classe' END),
             'eleve', p_eleve);
  END IF;
  v_foyer := private.ge_foyer_de(p_eleve);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, p_eleve));
  PERFORM private.ge_verrouiller('eleve', p_eleve);
  PERFORM private.ge_verrouiller('classe', p_classe);

  IF EXISTS (SELECT 1 FROM public.groupe_membres m
              WHERE m.groupe_id = p_classe AND m.student_id = p_eleve AND m.left_at IS NULL) THEN
    RETURN private.ge_reponse(true, 'deja_fait', '{}'::jsonb,
             pg_catalog.jsonb_build_object('eleve', p_eleve, 'classe', private.ge_pl_classe_json(p_classe),
                                           'phase', 'en_classe'));
  END IF;

  v_res := private.ge_pl_placer(p_eleve, p_classe, p_motif);
  IF NOT (v_res ->> 'ok')::boolean THEN
    RETURN private.ge_refuser('placer_eleve', v_o, v_res ->> 'code',
             pg_catalog.jsonb_build_object('raisons', v_res -> 'raisons'), 'eleve', p_eleve);
  END IF;
  RETURN private.ge_conclure('placer_eleve', p_cle, v_o, 'fait', '{}'::jsonb,
           pg_catalog.jsonb_build_object('eleve', p_eleve, 'classe', private.ge_pl_classe_json(p_classe),
                                         'phase', 'en_classe'),
           'eleve', p_eleve, v_foyer, p_motif, pg_catalog.jsonb_build_object('classe', p_classe));
END;
$function$;

-- 4. placer_plusieurs : [{"eleve", "classe"}], 1 a 50 lignes, succes partiel ligne par ligne.
CREATE FUNCTION public.placer_plusieurs(p_placements jsonb, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_lignes jsonb := '[]'::jsonb;
  v_l record;
  v_res jsonb;
  v_places integer := 0;
  v_refuses integer := 0;
  v_rep jsonb;
BEGIN
  v_o := private.ge_ouvrir('placer_plusieurs', p_cle, pg_catalog.jsonb_build_object('placements', p_placements), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  IF p_placements IS NULL OR pg_catalog.jsonb_typeof(p_placements) <> 'array'
     OR pg_catalog.jsonb_array_length(p_placements) NOT BETWEEN 1 AND 50
     OR EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(p_placements) e
                 WHERE pg_catalog.jsonb_typeof(e) <> 'object'
                    OR (e ->> 'eleve') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
                    OR (e ->> 'classe') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$') THEN
    RETURN private.ge_refuser('placer_plusieurs', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', 'p_placements'), 'eleve', NULL);
  END IF;

  -- Verrous dans l'ordre : tous les foyers, puis tous les eleves, puis toutes les classes, identifiants croissants.
  PERFORM private.ge_verrouiller('foyer', f.id)
    FROM (SELECT DISTINCT coalesce(private.ge_foyer_de((e ->> 'eleve')::uuid), (e ->> 'eleve')::uuid) AS id
            FROM pg_catalog.jsonb_array_elements(p_placements) e) f ORDER BY f.id;
  PERFORM private.ge_verrouiller('eleve', f.id)
    FROM (SELECT DISTINCT (e ->> 'eleve')::uuid AS id FROM pg_catalog.jsonb_array_elements(p_placements) e) f ORDER BY f.id;
  PERFORM private.ge_verrouiller('classe', f.id)
    FROM (SELECT DISTINCT (e ->> 'classe')::uuid AS id FROM pg_catalog.jsonb_array_elements(p_placements) e) f ORDER BY f.id;

  FOR v_l IN
    SELECT (e.v ->> 'eleve')::uuid AS eleve, (e.v ->> 'classe')::uuid AS classe, e.n AS rang
      FROM pg_catalog.jsonb_array_elements(p_placements) WITH ORDINALITY AS e(v, n)
     ORDER BY (e.v ->> 'classe')::uuid, e.n
  LOOP
    v_res := private.ge_pl_placer(v_l.eleve, v_l.classe, p_motif);
    IF (v_res ->> 'ok')::boolean THEN
      v_places := v_places + 1;
    ELSE
      v_refuses := v_refuses + 1;
    END IF;
    v_lignes := v_lignes || pg_catalog.jsonb_build_array(
      pg_catalog.jsonb_build_object('rang', v_l.rang, 'eleve', v_l.eleve, 'classe', v_l.classe,
        'ok', (v_res ->> 'ok')::boolean, 'code', v_res ->> 'code')
      || CASE WHEN (v_res ->> 'ok')::boolean THEN '{}'::jsonb
              ELSE pg_catalog.jsonb_build_object('raisons', v_res -> 'raisons') END);
  END LOOP;

  IF v_places = 0 THEN
    v_rep := private.ge_refuser('placer_plusieurs', v_o, 'aucun_place',
               pg_catalog.jsonb_build_object('places', 0, 'refuses', v_refuses), 'eleve', NULL);
    RETURN v_rep || pg_catalog.jsonb_build_object('donnees', pg_catalog.jsonb_build_object('lignes', v_lignes));
  END IF;
  RETURN private.ge_conclure('placer_plusieurs', p_cle, v_o,
           CASE WHEN v_refuses = 0 THEN 'fait' ELSE 'fait_partiel' END,
           pg_catalog.jsonb_build_object('places', v_places, 'refuses', v_refuses),
           pg_catalog.jsonb_build_object('lignes', v_lignes),
           'eleve', NULL, NULL, p_motif, pg_catalog.jsonb_build_object('lignes', v_lignes));
END;
$function$;

-- 5. accepter_et_placer : accepter_admission telle quelle, puis un bloc par placement.
CREATE FUNCTION public.accepter_et_placer(p_demande uuid, p_version_attendue integer, p_placements jsonb,
                                          p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_plac jsonb := coalesce(p_placements, '[]'::jsonb);
  v_c public.candidatures;
  v_r jsonb;
  v_l record;
  v_lignes jsonb := '[]'::jsonb;
  v_res jsonb;
  v_eleve uuid;
  v_apprenant public.candidature_apprenants;
  v_places integer := 0;
  v_refuses integer := 0;
  v_foyer uuid;
  v_dernier jsonb;
  v_ev jsonb;
  v_id uuid;
BEGIN
  v_o := private.ge_ouvrir('accepter_et_placer', p_cle,
           pg_catalog.jsonb_build_object('demande', p_demande, 'version', p_version_attendue, 'placements', v_plac),
           p_motif, pg_catalog.jsonb_typeof(v_plac) = 'array' AND pg_catalog.jsonb_array_length(v_plac) > 0);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  IF p_demande IS NULL OR p_version_attendue IS NULL THEN
    RETURN private.ge_refuser('accepter_et_placer', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', CASE WHEN p_demande IS NULL THEN 'p_demande' ELSE 'p_version_attendue' END),
             'demande', p_demande);
  END IF;
  IF pg_catalog.jsonb_typeof(v_plac) <> 'array' OR pg_catalog.jsonb_array_length(v_plac) > 50
     OR EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(v_plac) e
                 WHERE pg_catalog.jsonb_typeof(e) <> 'object'
                    OR (e ->> 'apprenant') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
                    OR (e ->> 'classe') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$') THEN
    RETURN private.ge_refuser('accepter_et_placer', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', 'p_placements'), 'demande', p_demande);
  END IF;
  IF pg_catalog.jsonb_array_length(v_plac) > 0 THEN
    PERFORM private.exiger_capacite('classes.placer');
  END IF;

  SELECT c.* INTO v_c FROM public.candidatures c
   WHERE c.id = p_demande AND c.type_code IN ('famille', 'eleve_adulte');
  IF NOT FOUND THEN
    RETURN private.ge_refuser('accepter_et_placer', v_o, 'introuvable',
             pg_catalog.jsonb_build_object('cible', 'demande'), 'demande', p_demande);
  END IF;
  v_foyer := private.ge_foyer_de(v_c.profile_id);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, v_c.profile_id));

  -- (1) L'acceptation, telle quelle : les fiches des eleves naissent la.
  v_r := public.accepter_admission(p_demande, p_version_attendue, p_cle::text);
  IF v_r ? 'erreur' THEN
    IF v_r ->> 'erreur' = 'conflit_candidature' THEN
      v_dernier := private.ge_dernier_decideur('demande', p_demande,
        ARRAY['accepter_et_placer', 'accepter_admission', 'refuser_admission', 'annuler_admission',
              'annuler_refus_admission']);
      -- Decision prise hors de ce geste (l'ancienne porte ne journalise pas dans ge_journal) : l'auteur de la
      -- derniere transition de la demande, s'il est connu.
      IF v_dernier ->> 'par' IS NULL THEN
        SELECT pg_catalog.jsonb_build_object(
                 'par', pg_catalog.btrim(coalesce(pr.first_name, '') || ' '
                          || coalesce(pg_catalog.left(pg_catalog.btrim(pr.last_name), 1) || '.', '')),
                 'le', pg_catalog.to_char(ev.cree_le AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'))
          INTO v_ev
          FROM public.candidature_evenements ev
          JOIN public.profiles pr ON pr.id = ev.auteur_id
         WHERE ev.candidature_id = p_demande AND ev.type = 'transition' AND ev.auteur_id IS NOT NULL
         ORDER BY ev.id DESC
         LIMIT 1;
        IF v_ev IS NOT NULL THEN
          v_dernier := v_ev;
        END IF;
      END IF;
      RETURN private.ge_refuser('accepter_et_placer', v_o, 'deja_decide',
               coalesce(v_dernier, '{}'::jsonb) || pg_catalog.jsonb_build_object('versionCourante', v_r -> 'versionCourante'),
               'demande', p_demande);
    ELSIF v_r ->> 'erreur' = 'absente' THEN
      RETURN private.ge_refuser('accepter_et_placer', v_o, 'introuvable',
               pg_catalog.jsonb_build_object('cible', 'demande'), 'demande', p_demande);
    ELSE
      RETURN private.ge_refuser('accepter_et_placer', v_o, 'etat_incompatible',
               pg_catalog.jsonb_build_object('etat', coalesce(v_r ->> 'etape', v_r ->> 'erreur')), 'demande', p_demande);
    END IF;
  END IF;

  -- (2) Verrous : tous les eleves (identifiants croissants), puis toutes les classes (identifiants croissants),
  --     comme placer_plusieurs ; le foyer est deja verrouille. Les fiches des eleves viennent de naitre en (1).
  FOR v_id IN
    SELECT DISTINCT a.profil_eleve_id
      FROM pg_catalog.jsonb_array_elements(v_plac) e
      JOIN public.candidature_apprenants a ON a.id = (e ->> 'apprenant')::uuid
                                          AND a.candidature_id = p_demande AND a.retire_le IS NULL
     WHERE a.profil_eleve_id IS NOT NULL
     ORDER BY a.profil_eleve_id
  LOOP
    PERFORM private.ge_verrouiller('eleve', v_id);
  END LOOP;
  FOR v_id IN
    SELECT DISTINCT (e ->> 'classe')::uuid AS id FROM pg_catalog.jsonb_array_elements(v_plac) e ORDER BY 1
  LOOP
    PERFORM private.ge_verrouiller('classe', v_id);
  END LOOP;

  -- (3) Les placements, chacun dans son bloc : un refus n'annule ni l'acceptation ni les autres.
  FOR v_l IN
    SELECT (e.v ->> 'apprenant')::uuid AS apprenant, (e.v ->> 'classe')::uuid AS classe, e.n AS rang
      FROM pg_catalog.jsonb_array_elements(v_plac) WITH ORDINALITY AS e(v, n)
     ORDER BY (e.v ->> 'classe')::uuid, e.n
  LOOP
    v_eleve := NULL;
    SELECT a.* INTO v_apprenant FROM public.candidature_apprenants a
     WHERE a.id = v_l.apprenant AND a.candidature_id = p_demande AND a.retire_le IS NULL;
    IF NOT FOUND THEN
      v_res := pg_catalog.jsonb_build_object('ok', false, 'code', 'introuvable', 'raisons', '["introuvable"]'::jsonb);
    ELSIF v_apprenant.profil_eleve_id IS NULL THEN
      v_res := pg_catalog.jsonb_build_object('ok', false, 'code', 'fiche_non_creee', 'raisons', '["fiche_non_creee"]'::jsonb);
    ELSE
      v_eleve := v_apprenant.profil_eleve_id;
      v_res := private.ge_pl_placer(v_eleve, v_l.classe, p_motif);
    END IF;
    IF (v_res ->> 'ok')::boolean THEN
      v_places := v_places + 1;
    ELSE
      v_refuses := v_refuses + 1;
    END IF;
    v_lignes := v_lignes || pg_catalog.jsonb_build_array(
      pg_catalog.jsonb_build_object('rang', v_l.rang, 'apprenant', v_l.apprenant, 'eleve', v_eleve, 'classe', v_l.classe,
        'ok', (v_res ->> 'ok')::boolean, 'code', v_res ->> 'code')
      || CASE WHEN (v_res ->> 'ok')::boolean THEN '{}'::jsonb
              ELSE pg_catalog.jsonb_build_object('raisons', v_res -> 'raisons') END);
  END LOOP;

  SELECT c.* INTO v_c FROM public.candidatures c WHERE c.id = p_demande;
  RETURN private.ge_conclure('accepter_et_placer', p_cle, v_o,
           CASE WHEN v_refuses = 0 THEN 'fait' ELSE 'fait_partiel' END,
           CASE WHEN pg_catalog.jsonb_array_length(v_plac) = 0 THEN '{}'::jsonb
                ELSE pg_catalog.jsonb_build_object('places', v_places, 'refuses', v_refuses) END,
           pg_catalog.jsonb_build_object(
             'demande', pg_catalog.jsonb_build_object('id', v_c.id, 'version', v_c.version, 'etape', v_c.etape),
             'lignes', v_lignes),
           'demande', p_demande, v_foyer, p_motif,
           pg_catalog.jsonb_build_object('places', v_places, 'refuses', v_refuses, 'lignes', v_lignes));
END;
$function$;

-- 6. retirer_de_classe : sans depart ; l'eleve redevient « accepte sans classe ».
CREATE FUNCTION public.retirer_de_classe(p_eleve uuid, p_classe uuid, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_foyer uuid;
BEGIN
  v_o := private.ge_ouvrir('retirer_de_classe', p_cle,
           pg_catalog.jsonb_build_object('eleve', p_eleve, 'classe', p_classe), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  IF p_eleve IS NULL OR p_classe IS NULL THEN
    RETURN private.ge_refuser('retirer_de_classe', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', CASE WHEN p_eleve IS NULL THEN 'p_eleve' ELSE 'p_classe' END),
             'eleve', p_eleve);
  END IF;
  v_foyer := private.ge_foyer_de(p_eleve);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, p_eleve));
  PERFORM private.ge_verrouiller('eleve', p_eleve);
  PERFORM private.ge_verrouiller('classe', p_classe);
  IF NOT EXISTS (SELECT 1 FROM public.groupe_membres m
                  WHERE m.groupe_id = p_classe AND m.student_id = p_eleve AND m.left_at IS NULL) THEN
    RETURN private.ge_refuser('retirer_de_classe', v_o, 'pas_dans_cette_classe', '{}'::jsonb, 'eleve', p_eleve);
  END IF;
  PERFORM public.retirer_eleve_groupe(p_classe, p_eleve, p_motif);
  RETURN private.ge_conclure('retirer_de_classe', p_cle, v_o, 'fait', '{}'::jsonb,
           pg_catalog.jsonb_build_object('eleve', p_eleve, 'phase', 'accepte_sans_classe'),
           'eleve', p_eleve, v_foyer, p_motif, pg_catalog.jsonb_build_object('classe', p_classe));
END;
$function$;

-- 7. Le depart date.
CREATE FUNCTION public.enregistrer_depart(p_eleve uuid, p_date_effet date, p_nature text, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_acteur uuid;
  v_jour date;
  v_foyer uuid;
  v_prenom text;
  v_sortie boolean;
  v_factures integer;
BEGIN
  v_o := private.ge_ouvrir('enregistrer_depart', p_cle,
           pg_catalog.jsonb_build_object('eleve', p_eleve, 'date', p_date_effet, 'nature', p_nature), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;
  v_jour := (pg_catalog.now() AT TIME ZONE coalesce(
              (SELECT c.value #>> '{}' FROM public.app_config c WHERE c.key = 'fuseau_academie'), 'UTC'))::date;
  IF p_eleve IS NULL THEN
    RETURN private.ge_refuser('enregistrer_depart', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', 'p_eleve'), 'eleve', NULL);
  ELSIF p_nature IS NULL OR p_nature NOT IN ('depart_famille', 'fin_parcours', 'autre') THEN
    RETURN private.ge_refuser('enregistrer_depart', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', 'p_nature'), 'eleve', p_eleve);
  ELSIF p_date_effet IS NULL OR p_date_effet < v_jour OR p_date_effet > v_jour + 92 THEN
    RETURN private.ge_refuser('enregistrer_depart', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', 'p_date_effet'), 'eleve', p_eleve);
  END IF;

  SELECT p.household_id, p.first_name INTO v_foyer, v_prenom FROM public.profiles p WHERE p.id = p_eleve;
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, p_eleve));
  PERFORM private.ge_verrouiller('eleve', p_eleve);
  IF NOT private.ge_est_officiel(p_eleve) THEN
    RETURN private.ge_refuser('enregistrer_depart', v_o, 'eleve_non_officiel', '{}'::jsonb, 'eleve', p_eleve);
  END IF;
  IF EXISTS (SELECT 1 FROM public.eleve_departs d
              WHERE d.eleve_id = p_eleve AND d.annule_le IS NULL AND d.reinscrit_le IS NULL) THEN
    RETURN private.ge_refuser('enregistrer_depart', v_o, 'deja_parti', '{}'::jsonb, 'eleve', p_eleve);
  END IF;

  INSERT INTO public.eleve_departs (eleve_id, foyer_id, nature, date_effet, motif, enregistre_par)
  VALUES (p_eleve, v_foyer, p_nature, p_date_effet, pg_catalog.btrim(p_motif), v_acteur);
  v_sortie := p_date_effet = v_jour;
  IF v_sortie THEN
    PERFORM private.ge_sortir_de_classe(p_eleve, pg_catalog.btrim(p_motif), v_acteur);
  END IF;
  SELECT pg_catalog.count(*)::integer INTO v_factures FROM public.factures_mensuelles f
   WHERE f.profile_id = p_eleve AND f.statut = 'a_financer';
  PERFORM private.ge_notifier_famille(p_eleve, 'eleve_depart_enregistre',
            pg_catalog.jsonb_build_object('prenom', v_prenom, 'le', p_date_effet), '/tuteur',
            'depart:' || p_eleve::text || ':' || p_date_effet::text);
  RETURN private.ge_conclure('enregistrer_depart', p_cle, v_o, 'fait', '{}'::jsonb,
           pg_catalog.jsonb_build_object('eleve', p_eleve, 'dateEffet', p_date_effet, 'nature', p_nature,
                                         'sortieImmediate', v_sortie, 'facturesOuvertes', v_factures),
           'eleve', p_eleve, v_foyer, p_motif,
           pg_catalog.jsonb_build_object('dateEffet', p_date_effet, 'nature', p_nature));
END;
$function$;

CREATE FUNCTION public.annuler_depart(p_eleve uuid, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_foyer uuid;
  v_id uuid;
BEGIN
  v_o := private.ge_ouvrir('annuler_depart', p_cle, pg_catalog.jsonb_build_object('eleve', p_eleve), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  IF p_eleve IS NULL THEN
    RETURN private.ge_refuser('annuler_depart', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', 'p_eleve'), 'eleve', NULL);
  END IF;
  v_foyer := private.ge_foyer_de(p_eleve);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, p_eleve));
  PERFORM private.ge_verrouiller('eleve', p_eleve);
  SELECT d.id INTO v_id FROM public.eleve_departs d
   WHERE d.eleve_id = p_eleve AND d.annule_le IS NULL AND d.reinscrit_le IS NULL FOR UPDATE;
  IF v_id IS NULL THEN
    RETURN private.ge_refuser('annuler_depart', v_o, 'introuvable', pg_catalog.jsonb_build_object('cible', 'depart'),
             'eleve', p_eleve);
  END IF;
  UPDATE public.eleve_departs SET annule_le = pg_catalog.clock_timestamp(), annule_par = (v_o ->> 'acteur')::uuid,
         annule_motif = pg_catalog.btrim(p_motif)
   WHERE id = v_id;
  RETURN private.ge_conclure('annuler_depart', p_cle, v_o, 'fait', '{}'::jsonb,
           pg_catalog.jsonb_build_object('eleve', p_eleve), 'eleve', p_eleve, v_foyer, p_motif);
END;
$function$;

-- La tache du jour : sort de leur classe les eleves dont le depart est arrive a date. Idempotente.
CREATE FUNCTION private.ge_departs_echus()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_jour date := (pg_catalog.now() AT TIME ZONE coalesce(
                   (SELECT c.value #>> '{}' FROM public.app_config c WHERE c.key = 'fuseau_academie'), 'UTC'))::date;
  v_d record;
  v_n integer := 0;
  v_foyer uuid;
BEGIN
  FOR v_d IN
    SELECT d.eleve_id, d.motif, d.enregistre_par FROM public.eleve_departs d
     WHERE d.annule_le IS NULL AND d.reinscrit_le IS NULL AND d.date_effet <= v_jour
       AND EXISTS (SELECT 1 FROM public.groupe_membres m WHERE m.student_id = d.eleve_id AND m.left_at IS NULL)
     ORDER BY d.eleve_id
  LOOP
    -- Un bloc par ligne : un echec n'arrete pas la tournee ; il laisse une ligne `refuse` au journal.
    BEGIN
      v_foyer := private.ge_foyer_de(v_d.eleve_id);
      PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, v_d.eleve_id));
      PERFORM private.ge_verrouiller('eleve', v_d.eleve_id);
      PERFORM private.ge_sortir_de_classe(v_d.eleve_id, v_d.motif, v_d.enregistre_par);
      INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, foyer_id, issue, code, motif, details)
      VALUES ('depart_echu', v_d.enregistre_par, 'eleve', v_d.eleve_id, v_foyer, 'fait', 'sortie_de_classe',
              v_d.motif, pg_catalog.jsonb_build_object('par', 'tache'));
      v_n := v_n + 1;
    EXCEPTION WHEN OTHERS THEN
      INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, issue, code, motif, details)
      VALUES ('depart_echu', v_d.enregistre_par, 'eleve', v_d.eleve_id, 'refuse', 'sortie_impossible', v_d.motif,
              pg_catalog.jsonb_build_object('par', 'tache', 'sqlstate', SQLSTATE,
                                            'message', pg_catalog.left(SQLERRM, 300)));
    END;
  END LOOP;
  RETURN v_n;
END;
$function$;
REVOKE ALL ON FUNCTION private.ge_departs_echus() FROM PUBLIC, anon, authenticated, service_role, agent_ro;
COMMENT ON FUNCTION private.ge_departs_echus() IS
  'V1-S-PLACEMENT: guard_type=SCHEDULED_ONLY; aucun droit client ; sort de classe les eleves dont le depart est echu ; idempotente ; date=2026-11-29.';

DO $planification$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_extension WHERE extname = 'pg_cron') THEN
    EXECUTE $cron$SELECT cron.schedule('ge-departs-echus', '17 2 * * *', 'SELECT private.ge_departs_echus()')$cron$;
  ELSE
    RAISE NOTICE 'GE PLACEMENT : pg_cron absente, rien n''est planifie (private.ge_departs_echus reste appelable par postgres)';
  END IF;
END
$planification$;

-- 8. Le reglage de la mixite des enfants.
CREATE FUNCTION public.regler_mixite_enfants(p_active boolean, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_avant boolean;
BEGIN
  v_o := private.ge_ouvrir('regler_mixite_enfants', p_cle, pg_catalog.jsonb_build_object('active', p_active), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  IF p_active IS NULL THEN
    RETURN private.ge_refuser('regler_mixite_enfants', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', 'p_active'), 'reglage', NULL);
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('ge:reglage:classes.mixite_enfants', 0));
  v_avant := coalesce((SELECT (c.value #>> '{}')::boolean FROM public.app_config c
                        WHERE c.key = 'classes.mixite_enfants'), false);
  IF v_avant = p_active THEN
    RETURN private.ge_reponse(true, 'deja_fait', '{}'::jsonb, pg_catalog.jsonb_build_object('mixiteEnfants', p_active));
  END IF;
  INSERT INTO public.app_config (key, value, updated_by, updated_at)
  VALUES ('classes.mixite_enfants', pg_catalog.to_jsonb(p_active), (v_o ->> 'acteur')::uuid, pg_catalog.now())
  ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_by = EXCLUDED.updated_by, updated_at = EXCLUDED.updated_at;
  RETURN private.ge_conclure('regler_mixite_enfants', p_cle, v_o, 'fait', '{}'::jsonb,
           pg_catalog.jsonb_build_object('mixiteEnfants', p_active), 'reglage', NULL, NULL, p_motif,
           pg_catalog.jsonb_build_object('avant', v_avant, 'apres', p_active));
END;
$function$;

CREATE FUNCTION public.regler_photo_enfant_obligatoire(p_valeur boolean, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_avant boolean;
BEGIN
  v_o := private.ge_ouvrir('regler_photo_enfant_obligatoire', p_cle, pg_catalog.jsonb_build_object('valeur', p_valeur), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  IF p_valeur IS NULL THEN
    RETURN private.ge_refuser('regler_photo_enfant_obligatoire', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', 'p_valeur'), 'reglage', NULL);
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('ge:reglage:placement.photo_enfant_obligatoire', 0));
  v_avant := coalesce((SELECT (c.value #>> '{}')::boolean FROM public.app_config c
                        WHERE c.key = 'placement.photo_enfant_obligatoire'), true);
  IF v_avant = p_valeur THEN
    RETURN private.ge_reponse(true, 'deja_fait', '{}'::jsonb, pg_catalog.jsonb_build_object('photoEnfantObligatoire', p_valeur));
  END IF;
  INSERT INTO public.app_config (key, value, updated_by, updated_at)
  VALUES ('placement.photo_enfant_obligatoire', pg_catalog.to_jsonb(p_valeur), (v_o ->> 'acteur')::uuid, pg_catalog.now())
  ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_by = EXCLUDED.updated_by, updated_at = EXCLUDED.updated_at;
  RETURN private.ge_conclure('regler_photo_enfant_obligatoire', p_cle, v_o, 'fait', '{}'::jsonb,
           pg_catalog.jsonb_build_object('photoEnfantObligatoire', p_valeur), 'reglage', NULL, NULL, p_motif,
           pg_catalog.jsonb_build_object('avant', v_avant, 'apres', p_valeur));
END;
$function$;

CREATE FUNCTION public.lire_reglages_placement()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  PERFORM private.exiger_capacite('classes.voir');
  RETURN pg_catalog.jsonb_build_object('mixiteEnfants',
    coalesce((SELECT (c.value #>> '{}')::boolean FROM public.app_config c WHERE c.key = 'classes.mixite_enfants'), false),
    'photoEnfantObligatoire',
    coalesce((SELECT (c.value #>> '{}')::boolean FROM public.app_config c WHERE c.key = 'placement.photo_enfant_obligatoire'), true));
END;
$function$;

-- 9. Droits et commentaires (CI : guard_type).
DO $droits$
DECLARE
  v_f regprocedure;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'public.placer_eleve(uuid,uuid,text,uuid)'::regprocedure,
    'public.placer_plusieurs(jsonb,text,uuid)'::regprocedure,
    'public.accepter_et_placer(uuid,integer,jsonb,text,uuid)'::regprocedure,
    'public.retirer_de_classe(uuid,uuid,text,uuid)'::regprocedure,
    'public.enregistrer_depart(uuid,date,text,text,uuid)'::regprocedure,
    'public.annuler_depart(uuid,text,uuid)'::regprocedure,
    'public.regler_mixite_enfants(boolean,text,uuid)'::regprocedure,
    'public.regler_photo_enfant_obligatoire(boolean,text,uuid)'::regprocedure,
    'public.lire_reglages_placement()'::regprocedure] LOOP
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, service_role, agent_ro', v_f);
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_f);
  END LOOP;
END
$droits$;
COMMENT ON FUNCTION public.placer_eleve(uuid, uuid, text, uuid) IS 'V1-S-PLACEMENT: guard_type=CAPACITE:classes.placer; date=2026-11-29.';
COMMENT ON FUNCTION public.placer_plusieurs(jsonb, text, uuid) IS 'V1-S-PLACEMENT: guard_type=CAPACITE:classes.placer; date=2026-11-29.';
COMMENT ON FUNCTION public.accepter_et_placer(uuid, integer, jsonb, text, uuid) IS
  'V1-S-PLACEMENT: guard_type=CAPACITE:inscriptions.decider+classes.placer; date=2026-11-29.';
COMMENT ON FUNCTION public.retirer_de_classe(uuid, uuid, text, uuid) IS 'V1-S-PLACEMENT: guard_type=CAPACITE:classes.placer; date=2026-11-29.';
COMMENT ON FUNCTION public.enregistrer_depart(uuid, date, text, text, uuid) IS
  'V1-S-PLACEMENT: guard_type=CAPACITE:eleves.enregistrer_depart; date=2026-11-29.';
COMMENT ON FUNCTION public.annuler_depart(uuid, text, uuid) IS
  'V1-S-PLACEMENT: guard_type=CAPACITE:eleves.enregistrer_depart; date=2026-11-29.';
COMMENT ON FUNCTION public.regler_mixite_enfants(boolean, text, uuid) IS
  'V1-S-PLACEMENT: guard_type=CAPACITE:reglages.mixite_enfants; date=2026-11-29.';
COMMENT ON FUNCTION public.regler_photo_enfant_obligatoire(boolean, text, uuid) IS
  'V1-S-PLACEMENT: guard_type=CAPACITE:reglages.mixite_enfants; date=2026-11-29.';
COMMENT ON FUNCTION public.lire_reglages_placement() IS 'V1-S-PLACEMENT: guard_type=CAPACITE:classes.voir; date=2026-11-29.';

DO $postflight$
DECLARE
  v_f regprocedure;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'public.placer_eleve(uuid,uuid,text,uuid)'::regprocedure,
    'public.placer_plusieurs(jsonb,text,uuid)'::regprocedure,
    'public.accepter_et_placer(uuid,integer,jsonb,text,uuid)'::regprocedure,
    'public.retirer_de_classe(uuid,uuid,text,uuid)'::regprocedure,
    'public.enregistrer_depart(uuid,date,text,text,uuid)'::regprocedure,
    'public.annuler_depart(uuid,text,uuid)'::regprocedure,
    'public.regler_mixite_enfants(boolean,text,uuid)'::regprocedure,
    'public.regler_photo_enfant_obligatoire(boolean,text,uuid)'::regprocedure,
    'public.lire_reglages_placement()'::regprocedure] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = v_f AND p.prosecdef AND pg_catalog.pg_get_userbyid(p.proowner) = 'postgres'
                      AND p.proconfig IS NOT NULL AND 'search_path=""' = ANY (p.proconfig)) THEN
      RAISE EXCEPTION 'PL gestes postflight : % : definer, proprietaire ou search_path', v_f;
    END IF;
    IF NOT pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('service_role', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('agent_ro', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'PL gestes postflight : % : droits attendus (authenticated seul)', v_f;
    END IF;
  END LOOP;
  IF pg_catalog.has_function_privilege('authenticated', 'private.ge_departs_echus()'::regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.ge_pl_placer(uuid,uuid,text)'::regprocedure, 'EXECUTE') THEN
    RAISE EXCEPTION 'PL gestes postflight : une aide privee est executable par authenticated';
  END IF;
END
$postflight$;
