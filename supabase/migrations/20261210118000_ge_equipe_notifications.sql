-- GE-EQUIPE 3/3 (V1-S-EQUIPE, 29/11/2026) : le routage des notifications aux responsables (DECISIONS C8).
-- Source : docs/current/GESTION-ELEVES/CONTRAT-V1.md 3.5, « Routage des notifications ».
--
-- Ce fichier REMPLACE LE CORPS de `private.ge_notifier_responsables` du socle (seul lot autorise a le faire,
-- contrat 6.1) : meme signature, meme proprietaire, memes droits (CREATE OR REPLACE les garde).
--   * un evenement ABSENT de `private.notif_routage` : tous les administrateurs (comportement du socle) ;
--   * `responsable_puis_capacite` : le responsable du foyer s'il existe ET s'il a la capacite de l'evenement ;
--     sinon toutes les personnes qui ont cette capacite (le super administrateur les a toutes) ;
--   * `tous_capacite` : toutes les personnes qui ont la capacite ;
--   * `super_admin_seul` : les administrateurs ;
--   * `copie_super_admin` : ajoute tous les administrateurs.
-- Les lignes des evenements « existants » (admission_recue, signalement_eleve_recu, paiement_en_retard,
-- remboursement_demande) sont posees pour l'ecran de reglage mais n'ont AUCUN effet en vague 1 : leurs emetteurs
-- passent encore par `private.notifier_direction` (vague 2, plage NOTIFS). Seuls `fuite_signalee` et
-- `depart_enregistre_equipe` suivent le reglage aujourd'hui (liste `v_branches` de lire_routage_notifications).
-- Aucun mot d'effacement. Sans BEGIN ni COMMIT de premier niveau.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.ge_equipe_a_capacite(uuid,text)') IS NULL THEN
    RAISE EXCEPTION 'GE-EQUIPE : installer d''abord 20261210116000_ge_equipe_capacites.sql';
  END IF;
  IF pg_catalog.to_regclass('private.notif_routage') IS NOT NULL THEN
    RAISE EXCEPTION 'GE-EQUIPE : routage deja installe';
  END IF;
END
$preflight$;

CREATE TABLE private.notif_routage (
  evenement text PRIMARY KEY,
  capacite text NOT NULL REFERENCES private.capacites_catalogue (code),
  mode text NOT NULL DEFAULT 'responsable_puis_capacite'
    CHECK (mode IN ('responsable_puis_capacite', 'tous_capacite', 'super_admin_seul')),
  copie_super_admin boolean NOT NULL DEFAULT false,
  modifie_par uuid REFERENCES public.profiles (id),
  modifie_le timestamptz
);
ALTER TABLE private.notif_routage ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.notif_routage FROM PUBLIC, anon, authenticated, service_role, agent_ro;

INSERT INTO private.notif_routage (evenement, capacite, mode, copie_super_admin) VALUES
 ('admission_recue', 'inscriptions.decider', 'responsable_puis_capacite', false),
 ('fuite_signalee', 'messages.signalements_contact', 'tous_capacite', true),
 ('signalement_eleve_recu', 'eleves.signalements', 'responsable_puis_capacite', true),
 ('paiement_en_retard', 'argent.voir', 'super_admin_seul', false),
 ('remboursement_demande', 'argent.voir', 'super_admin_seul', false),
 ('depart_enregistre_equipe', 'eleves.enregistrer_depart', 'responsable_puis_capacite', false)
ON CONFLICT (evenement) DO NOTHING;

CREATE OR REPLACE FUNCTION private.ge_notifier_responsables(
  p_evenement text, p_foyer uuid, p_params jsonb, p_destination text, p_source_id text)
RETURNS integer
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_r private.notif_routage;
  v_dest uuid[] := ARRAY[]::uuid[];
  v_resp uuid;
  v_id uuid;
  v_n integer := 0;
  v_params jsonb := coalesce(p_params, '{}'::pg_catalog.jsonb) || pg_catalog.jsonb_build_object('portee', 'direction');
BEGIN
  SELECT r.* INTO v_r FROM private.notif_routage r WHERE r.evenement = p_evenement;
  IF NOT FOUND THEN
    RETURN private.notifier_direction(p_evenement, coalesce(p_params, '{}'::pg_catalog.jsonb), p_destination,
                                      NULL::text, p_source_id);
  END IF;

  IF v_r.mode = 'responsable_puis_capacite' AND p_foyer IS NOT NULL THEN
    SELECT f.responsable_id INTO v_resp
      FROM private.foyer_responsables f WHERE f.foyer_id = p_foyer AND f.clos_le IS NULL;
    IF v_resp IS NOT NULL AND private.ge_equipe_a_capacite(v_resp, v_r.capacite) THEN
      v_dest := ARRAY[v_resp];
    END IF;
  END IF;
  IF pg_catalog.cardinality(v_dest) = 0 THEN
    IF v_r.mode = 'super_admin_seul' THEN
      SELECT coalesce(pg_catalog.array_agg(p.id), ARRAY[]::uuid[]) INTO v_dest
        FROM public.profiles p WHERE p.role = 'admin' AND private.ge_equipe_a_capacite(p.id, v_r.capacite);
    ELSE
      SELECT coalesce(pg_catalog.array_agg(p.id), ARRAY[]::uuid[]) INTO v_dest
        FROM public.profiles p
       WHERE p.role IN ('admin', 'associe', 'teacher', 'accountant')
         AND p.deleted_at IS NULL
         AND (p.role IN ('admin', 'associe')
              OR EXISTS (SELECT 1 FROM private.capacites_accordees g
                          WHERE g.profile_id = p.id AND g.capacite = v_r.capacite
                            AND g.effet = 'accordee' AND g.close_le IS NULL))
         AND private.ge_equipe_a_capacite(p.id, v_r.capacite);
    END IF;
  END IF;
  IF v_r.copie_super_admin THEN
    SELECT coalesce(pg_catalog.array_agg(DISTINCT x), ARRAY[]::uuid[]) INTO v_dest
      FROM pg_catalog.unnest(v_dest || ARRAY(
             SELECT p.id FROM public.profiles p
              WHERE p.role = 'admin' AND private.ge_equipe_a_capacite(p.id, v_r.capacite))) AS x;
  END IF;
  FOREACH v_id IN ARRAY v_dest LOOP
    v_n := v_n + private.push1_ajouter(v_id, p_evenement, v_params, p_destination, p_source_id);
  END LOOP;
  RETURN v_n;
END;
$function$;
COMMENT ON FUNCTION private.ge_notifier_responsables(text, uuid, jsonb, text, text) IS
  'V1-S-EQUIPE: guard_type=SERVER_INTERNAL; interne; corps remplace par le routage de private.notif_routage (DECISIONS C8) ; owner=postgres; search_path=""; date=2026-11-29.';

-- Lire le routage (une ligne par evenement).
CREATE FUNCTION public.lire_routage_notifications()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  -- Evenements dont l'emetteur passe deja par ge_notifier_responsables (vague 1). Les autres sont reglables mais
  -- sans effet avant la vague 2 (plage NOTIFS) : l'ecran doit le dire.
  v_branches constant text[] := ARRAY['fuite_signalee', 'depart_enregistre_equipe'];
BEGIN
  PERFORM private.exiger_capacite('equipe.notifications');
  RETURN pg_catalog.jsonb_build_object('routes', coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'evenement', r.evenement, 'capacite', r.capacite, 'mode', r.mode,
             'copieSuperAdmin', r.copie_super_admin, 'actif', r.evenement = ANY (v_branches),
             'modifiePar', private.ge_equipe_prenom(r.modifie_par), 'modifieLe', r.modifie_le)
           ORDER BY r.evenement)
      FROM private.notif_routage r), '[]'::pg_catalog.jsonb));
END;
$function$;

CREATE FUNCTION public.regler_routage_notification(
  p_evenement text, p_mode text, p_copie_super_admin boolean, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_acteur uuid;
  v_r private.notif_routage;
BEGIN
  v_o := private.ge_ouvrir('regler_routage_notification', p_cle,
           pg_catalog.jsonb_build_object('evenement', p_evenement, 'mode', p_mode, 'copie', p_copie_super_admin),
           p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;

  IF p_mode IS NULL OR p_mode NOT IN ('responsable_puis_capacite', 'tous_capacite', 'super_admin_seul')
     OR p_copie_super_admin IS NULL THEN
    RETURN private.ge_refuser('regler_routage_notification', v_o, 'parametre_invalide',
      pg_catalog.jsonb_build_object('champ', CASE WHEN p_copie_super_admin IS NULL THEN 'copie' ELSE 'mode' END),
      'reglage', NULL);
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('ge:routage:' || coalesce(p_evenement, ''), 0));
  SELECT r.* INTO v_r FROM private.notif_routage r WHERE r.evenement = p_evenement FOR UPDATE;
  IF NOT FOUND THEN
    RETURN private.ge_refuser('regler_routage_notification', v_o, 'introuvable',
      pg_catalog.jsonb_build_object('cible', 'evenement'), 'reglage', NULL);
  END IF;
  IF v_r.mode = p_mode AND v_r.copie_super_admin = p_copie_super_admin THEN
    RETURN private.ge_reponse(true, 'deja_fait', '{}'::pg_catalog.jsonb, '{}'::pg_catalog.jsonb);
  END IF;
  UPDATE private.notif_routage r
     SET mode = p_mode, copie_super_admin = p_copie_super_admin,
         modifie_par = v_acteur, modifie_le = pg_catalog.clock_timestamp()
   WHERE r.evenement = p_evenement;
  RETURN private.ge_conclure('regler_routage_notification', p_cle, v_o, 'fait', '{}'::pg_catalog.jsonb,
    pg_catalog.jsonb_build_object('evenement', p_evenement, 'mode', p_mode, 'copieSuperAdmin', p_copie_super_admin),
    'reglage', NULL, NULL, p_motif,
    pg_catalog.jsonb_build_object('evenement', p_evenement, 'mode', p_mode, 'copie', p_copie_super_admin,
                                  'avant', pg_catalog.jsonb_build_object('mode', v_r.mode,
                                                                         'copie', v_r.copie_super_admin)));
END;
$function$;

INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
 ('lire_routage_notifications', 'equipe.notifications', 'equipe',
  'Lire qui reçoit quelle alerte',
  '[]'::pg_catalog.jsonb, true, 'agir', 'V1-S-EQUIPE'),
 ('regler_routage_notification', 'equipe.notifications', 'equipe',
  'Régler qui reçoit une alerte : le responsable du dossier, tous ceux qui ont la capacité, ou le super administrateur seul',
  '[{"nom":"p_evenement","type":"text","requis":true,"sens":"l''alerte"},{"nom":"p_mode","type":"text","requis":true,"sens":"responsable_puis_capacite, tous_capacite ou super_admin_seul"},{"nom":"p_copie_super_admin","type":"boolean","requis":true,"sens":"mettre le super administrateur en copie"},{"nom":"p_motif","type":"text","requis":true,"sens":"la raison"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"clé d''idempotence"}]'::pg_catalog.jsonb,
  false, 'jamais', 'V1-S-EQUIPE')
ON CONFLICT (nom) DO NOTHING;

DO $droits$
DECLARE
  v_oid pg_catalog.regprocedure;
BEGIN
  FOREACH v_oid IN ARRAY ARRAY['public.lire_routage_notifications()'::pg_catalog.regprocedure,
                               'public.regler_routage_notification(text,text,boolean,text,uuid)'::pg_catalog.regprocedure] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_oid);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, service_role, agent_ro', v_oid);
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_oid);
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_oid,
      'V1-S-EQUIPE: guard_type=CAPACITE:equipe.notifications; DEFINER (tables privees) ; reponse uniforme du contrat 1.2 ; owner=postgres; search_path=""; date=2026-11-29. Must-pass: supabase/tests/scenarios_ge_equipe.sql.');
  END LOOP;
END
$droits$;

DO $postflight$
DECLARE
  v_oid pg_catalog.regprocedure;
BEGIN
  FOREACH v_oid IN ARRAY ARRAY['public.lire_routage_notifications()'::pg_catalog.regprocedure,
                               'public.regler_routage_notification(text,text,boolean,text,uuid)'::pg_catalog.regprocedure,
                               'private.ge_notifier_responsables(text,uuid,jsonb,text,text)'::pg_catalog.regprocedure] LOOP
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
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c WHERE c.oid = 'private.notif_routage'::pg_catalog.regclass)
     OR pg_catalog.has_table_privilege('authenticated', 'private.notif_routage', 'SELECT') THEN
    RAISE EXCEPTION 'GE-EQUIPE : notif_routage ouverte ou sans RLS';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.ge_notifier_responsables(text,uuid,jsonb,text,text)'::pg_catalog.regprocedure),
                       'notif_routage') = 0 THEN
    RAISE EXCEPTION 'GE-EQUIPE : le corps de ge_notifier_responsables n''est pas remplace';
  END IF;
END
$postflight$;
