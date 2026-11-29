-- GE-EQUIPE 2/3 (V1-S-EQUIPE, 29/11/2026) : attribuer le dossier d'une famille, et « mes dossiers ».
-- Source : docs/current/GESTION-ELEVES/CONTRAT-V1.md 3.5 ; DECISIONS C5, C6.
--
-- Le dossier est celui d'une FAMILLE (un foyer) : la demande d'admission, les eleves et la famille ont le meme
-- responsable (table `private.foyer_responsables` du socle, un seul responsable actif par foyer).
-- `candidatures.responsable_id` (candidatures des enseignants, geste `definir_responsable`) n'est pas touche.
--
-- Capacite du geste dans le catalogue : `equipe.prendre_dossier` (celle que tout collaborateur a par defaut). Le
-- geste exige EN PLUS `equipe.attribuer_dossiers` sauf pour se declarer responsable d'un dossier LIBRE. Limite
-- connue : un enseignant ou comptable a qui on aurait donne `equipe.attribuer_dossiers` sans `equipe.prendre_dossier`
-- serait refuse par la garde d'ouverture ; le super administrateur et les associes ne sont pas concernes.
-- Aucun mot d'effacement. Sans BEGIN ni COMMIT de premier niveau.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.ge_equipe_a_capacite(uuid,text)') IS NULL THEN
    RAISE EXCEPTION 'GE-EQUIPE : installer d''abord 20261210116000_ge_equipe_capacites.sql';
  END IF;
  IF pg_catalog.to_regprocedure('public.attribuer_dossier(uuid,uuid,text,uuid)') IS NOT NULL THEN
    RAISE EXCEPTION 'GE-EQUIPE : dossiers deja installes';
  END IF;
END
$preflight$;

-- Le nom d'une famille : le nom du titulaire (profil du titulaire du foyer).
CREATE FUNCTION private.ge_equipe_nom_famille(p_foyer uuid)
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(pg_catalog.btrim(t.last_name), '')
    FROM public.households h
    LEFT JOIN public.profiles t ON t.id = h.primary_guardian_id
   WHERE h.id = p_foyer;
$function$;

CREATE FUNCTION public.attribuer_dossier(p_foyer uuid, p_responsable uuid, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_moi uuid;
  v_o jsonb;
  v_acteur uuid;
  v_peut boolean;
  v_actuel private.foyer_responsables;
  v_qui jsonb;
BEGIN
  -- Le motif n'est pas demande pour se declarer responsable de son propre dossier.
  SELECT a.profile_id INTO v_moi FROM private.ge_acteur() a;
  v_o := private.ge_ouvrir('attribuer_dossier', p_cle,
           pg_catalog.jsonb_build_object('foyer', p_foyer, 'responsable', p_responsable), p_motif,
           NOT (p_responsable IS NOT NULL AND p_responsable IS NOT DISTINCT FROM v_moi));
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;

  IF p_foyer IS NULL THEN
    RETURN private.ge_refuser('attribuer_dossier', v_o, 'parametre_invalide',
      pg_catalog.jsonb_build_object('champ', 'foyer'), 'foyer', NULL);
  END IF;
  PERFORM private.ge_verrouiller('foyer', p_foyer);
  IF NOT EXISTS (SELECT 1 FROM public.households h WHERE h.id = p_foyer AND h.deleted_at IS NULL) THEN
    RETURN private.ge_refuser('attribuer_dossier', v_o, 'introuvable',
      pg_catalog.jsonb_build_object('cible', 'foyer'), 'foyer', p_foyer);
  END IF;

  SELECT r.* INTO v_actuel FROM private.foyer_responsables r WHERE r.foyer_id = p_foyer AND r.clos_le IS NULL;
  v_peut := private.a_capacite('equipe.attribuer_dossiers');
  IF NOT v_peut THEN
    -- Sans `equipe.attribuer_dossiers`, seul le geste « je prends ce dossier libre » est permis.
    IF p_responsable IS DISTINCT FROM v_acteur THEN
      PERFORM private.exiger_capacite('equipe.attribuer_dossiers');
    END IF;
    IF v_actuel.id IS NOT NULL THEN
      IF v_actuel.responsable_id = v_acteur THEN
        RETURN private.ge_reponse(true, 'deja_fait', '{}'::pg_catalog.jsonb, '{}'::pg_catalog.jsonb);
      END IF;
      v_qui := private.ge_dernier_decideur('foyer', p_foyer, ARRAY['attribuer_dossier']);
      RETURN private.ge_refuser('attribuer_dossier', v_o, 'deja_decide',
        pg_catalog.jsonb_build_object('par', v_qui -> 'par', 'le', v_qui -> 'le'), 'foyer', p_foyer);
    END IF;
  END IF;

  IF p_responsable IS NOT NULL
     AND NOT private.ge_equipe_a_capacite(p_responsable, 'eleves.voir') THEN
    RETURN private.ge_refuser('attribuer_dossier', v_o, 'responsable_invalide', '{}'::pg_catalog.jsonb,
                              'foyer', p_foyer);
  END IF;
  IF v_actuel.id IS NULL AND p_responsable IS NULL THEN
    RETURN private.ge_reponse(true, 'deja_fait', '{}'::pg_catalog.jsonb, '{}'::pg_catalog.jsonb);
  END IF;
  IF v_actuel.id IS NOT NULL AND v_actuel.responsable_id IS NOT DISTINCT FROM p_responsable THEN
    RETURN private.ge_reponse(true, 'deja_fait', '{}'::pg_catalog.jsonb, '{}'::pg_catalog.jsonb);
  END IF;

  IF v_actuel.id IS NOT NULL THEN
    UPDATE private.foyer_responsables r
       SET clos_le = pg_catalog.clock_timestamp(), clos_par = v_acteur
     WHERE r.id = v_actuel.id;
  END IF;
  IF p_responsable IS NOT NULL THEN
    INSERT INTO private.foyer_responsables (foyer_id, responsable_id, attribue_par, motif, cle)
    VALUES (p_foyer, p_responsable, v_acteur, nullif(pg_catalog.btrim(coalesce(p_motif, '')), ''), p_cle);
    IF p_responsable <> v_acteur THEN
      PERFORM private.ge_notifier_personne(p_responsable, 'dossier_attribue',
        pg_catalog.jsonb_build_object('foyer_id', p_foyer), '/admin/familles/' || p_foyer::text, p_cle::text);
    END IF;
  END IF;
  RETURN private.ge_conclure('attribuer_dossier', p_cle, v_o, 'fait', '{}'::pg_catalog.jsonb,
    pg_catalog.jsonb_build_object('foyer', p_foyer, 'responsable', p_responsable),
    'foyer', p_foyer, p_foyer, p_motif,
    pg_catalog.jsonb_build_object('responsable', p_responsable, 'precedent', v_actuel.responsable_id));
END;
$function$;

-- Mes dossiers : les familles dont l'appelant est responsable, les plus recentes d'abord. Pagination a curseur
-- (`<instant ISO>|<foyer>`). Repli du contrat 3.5 : la fonction de ligne de `lister_familles` n'existe pas encore
-- ici, la ligne est donc {id, nom, eleves, attribueLe}.
CREATE FUNCTION public.mes_dossiers(p_curseur text DEFAULT NULL, p_taille integer DEFAULT 50)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_moi uuid;
  v_taille integer := least(greatest(coalesce(p_taille, 50), 1), 100);
  v_t timestamptz;
  v_f uuid;
  v_lignes jsonb;
  v_n integer;
  v_dernier record;
BEGIN
  v_moi := private.exiger_capacite('eleves.voir');
  IF p_curseur IS NOT NULL THEN
    BEGIN
      v_t := pg_catalog.split_part(p_curseur, '|', 1)::timestamptz;
      v_f := pg_catalog.split_part(p_curseur, '|', 2)::uuid;
    EXCEPTION WHEN OTHERS THEN
      RETURN private.ge_reponse(false, 'parametre_invalide', pg_catalog.jsonb_build_object('champ', 'curseur'),
                                '{}'::pg_catalog.jsonb);
    END;
  END IF;
  SELECT pg_catalog.count(*) INTO v_n FROM private.foyer_responsables r
   WHERE r.responsable_id = v_moi AND r.clos_le IS NULL;
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'id', l.foyer_id, 'nom', private.ge_equipe_nom_famille(l.foyer_id),
           'eleves', (SELECT pg_catalog.count(*) FROM public.profiles s
                       WHERE s.household_id = l.foyer_id AND s.role = 'student' AND s.deleted_at IS NULL),
           'attribueLe', l.attribue_le) ORDER BY l.attribue_le DESC, l.foyer_id DESC), '[]'::pg_catalog.jsonb)
    INTO v_lignes
    FROM (SELECT r.foyer_id, r.attribue_le FROM private.foyer_responsables r
           WHERE r.responsable_id = v_moi AND r.clos_le IS NULL
             AND (v_t IS NULL OR (r.attribue_le, r.foyer_id) < (v_t, v_f))
           ORDER BY r.attribue_le DESC, r.foyer_id DESC LIMIT v_taille) l;
  SELECT r.foyer_id, r.attribue_le INTO v_dernier
    FROM private.foyer_responsables r
   WHERE r.responsable_id = v_moi AND r.clos_le IS NULL
     AND (v_t IS NULL OR (r.attribue_le, r.foyer_id) < (v_t, v_f))
   ORDER BY r.attribue_le DESC, r.foyer_id DESC OFFSET v_taille - 1 LIMIT 1;
  RETURN pg_catalog.jsonb_build_object(
    'familles', v_lignes, 'total', v_n,
    'suivant', CASE WHEN v_dernier.foyer_id IS NOT NULL AND pg_catalog.jsonb_array_length(v_lignes) = v_taille
                    AND EXISTS (SELECT 1 FROM private.foyer_responsables r
                                 WHERE r.responsable_id = v_moi AND r.clos_le IS NULL
                                   AND (r.attribue_le, r.foyer_id) < (v_dernier.attribue_le, v_dernier.foyer_id))
               THEN pg_catalog.to_char(v_dernier.attribue_le AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"')
                    || '|' || v_dernier.foyer_id::text END);
END;
$function$;

INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
 ('attribuer_dossier', 'equipe.prendre_dossier', 'equipe',
  'Attribuer le dossier d''une famille à un collaborateur, le libérer, ou prendre un dossier libre',
  '[{"nom":"p_foyer","type":"uuid","requis":true,"sens":"la famille"},{"nom":"p_responsable","type":"uuid","requis":false,"sens":"le collaborateur responsable ; vide pour libérer"},{"nom":"p_motif","type":"text","requis":false,"sens":"la raison (inutile pour prendre un dossier libre)"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"clé d''idempotence"}]'::pg_catalog.jsonb,
  false, 'jamais', 'V1-S-EQUIPE'),
 ('mes_dossiers', 'eleves.voir', 'eleves',
  'Lister les familles dont on est responsable',
  '[{"nom":"p_curseur","type":"text","requis":false,"sens":"curseur de la page suivante"},{"nom":"p_taille","type":"integer","requis":false,"sens":"nombre de lignes (50 par défaut, 100 au plus)"}]'::pg_catalog.jsonb,
  true, 'agir', 'V1-S-EQUIPE')
ON CONFLICT (nom) DO NOTHING;

DO $droits$
DECLARE
  v_sig text;
  v_cap text;
  v_oid pg_catalog.regprocedure;
BEGIN
  v_oid := 'private.ge_equipe_nom_famille(uuid)'::pg_catalog.regprocedure;
  ALTER FUNCTION private.ge_equipe_nom_famille(uuid) OWNER TO postgres;
  REVOKE ALL ON FUNCTION private.ge_equipe_nom_famille(uuid) FROM PUBLIC, anon, authenticated, service_role, agent_ro;
  COMMENT ON FUNCTION private.ge_equipe_nom_famille(uuid) IS
    'V1-S-EQUIPE: guard_type=SERVER_INTERNAL; interne; owner=postgres; search_path=""; date=2026-11-29.';
  FOR v_sig, v_cap IN SELECT * FROM (VALUES
    ('public.attribuer_dossier(uuid,uuid,text,uuid)', 'equipe.prendre_dossier ; equipe.attribuer_dossiers sauf prise d''un dossier libre'),
    ('public.mes_dossiers(text,integer)', 'eleves.voir')) AS t(s, c) LOOP
    v_oid := v_sig::pg_catalog.regprocedure;
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_oid);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, service_role, agent_ro', v_oid);
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_oid);
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_oid, pg_catalog.format(
      'V1-S-EQUIPE: guard_type=CAPACITE:%s; DEFINER (tables privees) ; reponse uniforme du contrat 1.2 ; owner=postgres; search_path=""; date=2026-11-29. Must-pass: supabase/tests/scenarios_ge_equipe.sql.', v_cap));
  END LOOP;
END
$droits$;

DO $postflight$
DECLARE
  v_oid pg_catalog.regprocedure;
BEGIN
  FOREACH v_oid IN ARRAY ARRAY['public.attribuer_dossier(uuid,uuid,text,uuid)'::pg_catalog.regprocedure,
                               'public.mes_dossiers(text,integer)'::pg_catalog.regprocedure,
                               'private.ge_equipe_nom_famille(uuid)'::pg_catalog.regprocedure] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = v_oid AND p.prosecdef
                     AND p.proowner = 'postgres'::pg_catalog.regrole
                     AND p.proconfig @> ARRAY['search_path=""'])
       OR pg_catalog.has_function_privilege('anon', v_oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('service_role', v_oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('agent_ro', v_oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', v_oid, 'EXECUTE') <> (SELECT x.pronamespace = 'public'::pg_catalog.regnamespace FROM pg_catalog.pg_proc x WHERE x.oid = v_oid) THEN
      RAISE EXCEPTION 'GE-EQUIPE : DEFINER ou ACL invalide pour %', v_oid;
    END IF;
  END LOOP;
END
$postflight$;
