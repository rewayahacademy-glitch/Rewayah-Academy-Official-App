-- ADULTE-FICHE (14/12/2026) : la relance « ce qui manque » (`famille_manques`, 20261214600000) recue par l'eleve
-- relance lui-meme. Reprise de docs/current/captures/E2E/FINITIONS2/LIRE.md §6. Chaine des consequences :
-- docs/current/captures/E2E/ADULTE-FICHE/LIRE.md (ecrite avant le code).
--
-- Avant : private.ge_notifier_famille prevenait le titulaire adulte « pour moi » (role guardian, 0052) comme un tuteur,
-- et l'eleve adulte autonome (role student) a defaut de tuteur, tous deux sans `portee` et vers `/tuteur` ; l'ecran
-- leur parlait a la troisieme personne de leur propre prenom.
--
--   1. private.mg_notifier_famille_portee (neuve), d'apres private.ge_notifier_famille (preflight sur son md5) :
--      - l'eleve relance est lui-meme un tuteur actif (titulaire adulte, guardian) : LUI SEUL, `portee` = soi, vers
--        p_destination_soi ; les autres tuteurs ne recoivent rien (decision du pilote du 14/12 : ils ne peuvent pas
--        remplir sa fiche, public.peut_decrire_apprenant ; un message qui promet un geste impossible ne part pas) ;
--      - sinon les tuteurs actifs du foyer, `portee` = foyer, vers p_destination_foyer (enfant mineur, eleve student) ;
--      - a defaut de tuteur, l'eleve adulte autonome lui-meme, `soi`, vers p_destination_soi. Jamais un mineur.
--   2. public.relancer_famille_manques : CREATE OR REPLACE, le meme corps, une seule difference : l'appel a
--      ge_notifier_famille devient mg_notifier_famille_portee(…, '/tuteur', '/eleve', …). `/eleve` est deja admise par
--      le CHECK des destinations (tout_est_pret, premier_cours_demain) ; la redirection y mene a l'accueil de l'eleve
--      adulte (`/eleve/adulte`), ou l'etape « Parcours a personnaliser » a desormais son bouton.
--
-- Non touchees : private.ge_notifier_famille (ses autres appelants ne changent pas) ; public.demander_whatsapp_famille
-- (`whatsapp_demande` : changer sa destination ne suffit pas, la ligne WhatsApp n'existe que sur l'accueil du tuteur ;
-- voir LIRE.md §3).
--
-- Aucune table, aucune donnee de personne ecrite. Aucun effacement de ligne ni d'objet. Sans BEGIN ni COMMIT de premier
-- niveau. Rejouable : non (preflight sur les md5).
-- Must-pass : supabase/tests/scenarios_famille_manques_soi.sql.

-- ---------------------------------------------------------------------------
-- 0. Preflight : les corps remplaces ou recopies sont ceux que ce fichier connait
-- ---------------------------------------------------------------------------
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.mg_notifier_famille_portee(uuid,text,jsonb,text,text,text)') IS NOT NULL THEN
    RAISE EXCEPTION 'ADULTE-FICHE : deja installee';
  END IF;
  IF pg_catalog.to_regprocedure('public.relancer_famille_manques(uuid,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_notifier_famille(uuid,text,jsonb,text,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.push1_ajouter(uuid,text,jsonb,text,text)') IS NULL THEN
    RAISE EXCEPTION 'ADULTE-FICHE : MANQUES-GESTES (20261214600000) ou le socle des gestes absent';
  END IF;
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
       WHERE p.oid = 'public.relancer_famille_manques(uuid,uuid)'::pg_catalog.regprocedure)
     IS DISTINCT FROM '65436ed7d771104ac141e57d56725436' THEN
    RAISE EXCEPTION 'ADULTE-FICHE : public.relancer_famille_manques n''a pas le corps attendu (md5)';
  END IF;
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
       WHERE p.oid = 'private.ge_notifier_famille(uuid,text,jsonb,text,text)'::pg_catalog.regprocedure)
     IS DISTINCT FROM '9eec4cefacf2b039686b33ea83ae1f43' THEN
    RAISE EXCEPTION 'ADULTE-FICHE : private.ge_notifier_famille a change (md5) : la copie de ses destinataires serait fausse';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
                    AND c.conname = 'notifications_destination_check'
                    AND pg_catalog.strpos(pg_catalog.pg_get_constraintdef(c.oid), '''/eleve''::text') > 0) THEN
    RAISE EXCEPTION 'ADULTE-FICHE : le CHECK des destinations n''admet pas /eleve';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. Prevenir la famille, la portee fondee sur le destinataire
-- ---------------------------------------------------------------------------
-- Le titulaire adulte relance pour lui-meme : lui seul (`soi`). Sinon les tuteurs actifs du foyer (`foyer`) ; a defaut
-- l'eleve adulte autonome lui-meme (`soi`) ; jamais un mineur (conditions de private.ge_notifier_famille, md5
-- 9eec4cefacf2b039686b33ea83ae1f43).
CREATE FUNCTION private.mg_notifier_famille_portee(
  p_eleve uuid, p_evenement text, p_params jsonb, p_destination_foyer text, p_destination_soi text, p_source_id text)
RETURNS integer
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_foyer uuid;
  v_t record;
  v_n integer := 0;
BEGIN
  SELECT p.household_id INTO v_foyer FROM public.profiles p WHERE p.id = p_eleve;
  IF v_foyer IS NULL THEN
    RETURN 0;
  END IF;
  -- Decision du pilote (14/12/2026) : un message qui promet un geste impossible ne part pas. Quand l'eleve relance est
  -- lui-meme un tuteur actif du foyer (le titulaire adulte), lui seul est prevenu, en `soi` : les autres tuteurs ne
  -- peuvent pas remplir sa fiche (public.peut_decrire_apprenant : un tuteur ne decrit qu'un profil `student`).
  IF EXISTS (
       SELECT 1 FROM public.profiles p
        WHERE p.id = p_eleve
          AND p.role = 'guardian'
          AND p.deleted_at IS NULL
          AND p.account_status IN ('active', 'provisional_active')
          AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())) THEN
    RETURN private.push1_ajouter(p_eleve, p_evenement,
      coalesce(p_params, '{}'::jsonb) || pg_catalog.jsonb_build_object('portee', 'soi'),
      p_destination_soi, p_source_id);
  END IF;
  -- Sinon (enfant mineur, eleve `student`) : les tuteurs actifs du foyer, en `foyer`, comme ge_notifier_famille.
  FOR v_t IN
    SELECT p.id
      FROM public.profiles p
     WHERE p.household_id = v_foyer
       AND p.role = 'guardian'
       AND p.deleted_at IS NULL
       AND p.account_status IN ('active', 'provisional_active')
       AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
     ORDER BY p.id
  LOOP
    v_n := v_n + private.push1_ajouter(v_t.id, p_evenement,
      coalesce(p_params, '{}'::jsonb) || pg_catalog.jsonb_build_object('portee', 'foyer'),
      p_destination_foyer, p_source_id);
  END LOOP;
  IF v_n = 0 AND EXISTS (
       SELECT 1 FROM public.student_profiles s
         JOIN public.profiles p ON p.id = s.profile_id
        WHERE s.profile_id = p_eleve AND s.student_type = 'autonomous' AND s.deleted_at IS NULL
          AND p.deleted_at IS NULL AND p.account_status IN ('active', 'provisional_active')) THEN
    v_n := private.push1_ajouter(p_eleve, p_evenement,
      coalesce(p_params, '{}'::jsonb) || pg_catalog.jsonb_build_object('portee', 'soi'),
      p_destination_soi, p_source_id);
  END IF;
  RETURN v_n;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 2. Le geste : le meme corps que 20261214600000, l'appel de la notification seul change
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.relancer_famille_manques(p_eleve uuid, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_foyer uuid;
  v_prenom text;
  v_manques text[];
  v_notifies integer;
BEGIN
  v_o := private.ge_ouvrir('relancer_famille_manques', p_cle,
    pg_catalog.jsonb_build_object('eleve', p_eleve), NULL, false);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;

  SELECT p.household_id, p.first_name INTO v_foyer, v_prenom
    FROM public.student_profiles s JOIN public.profiles p ON p.id = s.profile_id
   WHERE s.profile_id = p_eleve AND s.deleted_at IS NULL AND p.deleted_at IS NULL;
  IF NOT FOUND THEN
    RETURN private.ge_refuser('relancer_famille_manques', v_o, 'introuvable', '{}'::jsonb, 'eleve', p_eleve);
  END IF;
  -- Ordre des verrous du socle : foyer, puis eleve.
  IF v_foyer IS NOT NULL THEN
    PERFORM private.ge_verrouiller('foyer', v_foyer);
  END IF;
  PERFORM private.ge_verrouiller('eleve', p_eleve);

  v_manques := private.mg_manques(p_eleve);
  IF pg_catalog.cardinality(v_manques) = 0 THEN
    RETURN private.ge_refuser('relancer_famille_manques', v_o, 'rien_ne_manque', '{}'::jsonb, 'eleve', p_eleve);
  END IF;
  IF private.mg_relance_aujourdhui(p_eleve) THEN
    RETURN private.ge_refuser('relancer_famille_manques', v_o, 'deja_relance_aujourdhui',
      private.ge_dernier_decideur('eleve', p_eleve, ARRAY['relancer_famille_manques']), 'eleve', p_eleve);
  END IF;

  -- Une notification informe. ADULTE-FICHE : la portee suit le destinataire : `soi` pour l'eleve relance lui-meme (le
  -- titulaire adulte, meme `guardian`, seul prevenu ; ou l'eleve autonome sans tuteur), qui ouvre son accueil d'eleve
  -- adulte (`/eleve`, ou est « Personnaliser le parcours ») ; `foyer` pour les tuteurs d'un enfant ou d'un eleve
  -- `student`, qui ouvrent l'accueil de la famille (`/tuteur`, inchange).
  v_notifies := coalesce(private.mg_notifier_famille_portee(p_eleve, 'famille_manques',
    pg_catalog.jsonb_build_object('prenom', coalesce(v_prenom, ''), 'manques', pg_catalog.to_jsonb(v_manques)),
    '/tuteur', '/eleve',
    'famille_manques:' || p_eleve::text || ':' || private.ge_jour()::text), 0);
  -- Personne de prevenu : rien n'est ecrit comme fait, l'objet ne dit jamais « famille relancee ».
  IF v_notifies = 0 THEN
    RETURN private.ge_refuser('relancer_famille_manques', v_o, 'famille_injoignable',
      pg_catalog.jsonb_build_object('notifies', 0), 'eleve', p_eleve);
  END IF;

  RETURN private.ge_conclure('relancer_famille_manques', p_cle, v_o, 'fait',
    '{}'::jsonb,
    pg_catalog.jsonb_build_object('eleve', p_eleve, 'notifies', v_notifies, 'manques', pg_catalog.to_jsonb(v_manques)),
    'eleve', p_eleve, v_foyer, NULL,
    pg_catalog.jsonb_build_object('notifies', v_notifies, 'manques', pg_catalog.to_jsonb(v_manques)));
END;
$function$;
-- ---------------------------------------------------------------------------
-- 3. Droits (reposes comme dans 20261214600000)
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
BEGIN
  v_f := 'private.mg_notifier_famille_portee(uuid,text,jsonb,text,text,text)'::pg_catalog.regprocedure;
  EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
  EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
  FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
    END IF;
  END LOOP;

  v_f := 'public.relancer_famille_manques(uuid,uuid)'::pg_catalog.regprocedure;
  EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
  EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
  FOREACH v_role IN ARRAY ARRAY['anon', 'service_role', 'agent_ro'] LOOP
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
    END IF;
  END LOOP;
  EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_f);

  COMMENT ON FUNCTION private.mg_notifier_famille_portee(uuid, text, jsonb, text, text, text) IS
    'ADULTE-FICHE: titulaire adulte relance : lui seul (soi) ; sinon tuteurs actifs (foyer) ; a defaut l''eleve autonome (soi) ; jamais un mineur. Destination selon la portee. Aucun EXECUTE client.';
  COMMENT ON FUNCTION public.relancer_famille_manques(uuid, uuid) IS
    'MANQUES-GESTES: guard_type=CAPACITE:messages.ecrire_familles (catalogue des gestes); owner=postgres; search_path=""; une par eleve et par jour de l''academie, en dur ; refuse famille_injoignable quand personne n''est prevenu. ADULTE-FICHE : portee soi (vers /eleve) ou foyer (vers /tuteur). Must-pass: scenarios_manques_gestes.sql, scenarios_famille_manques_soi.sql.';
END
$droits$;

-- ---------------------------------------------------------------------------
-- 4. Controles apres pose
-- ---------------------------------------------------------------------------
DO $controles$
BEGIN
  IF pg_catalog.strpos((SELECT p.prosrc FROM pg_catalog.pg_proc p
                         WHERE p.oid = 'public.relancer_famille_manques(uuid,uuid)'::pg_catalog.regprocedure),
                       'private.mg_notifier_famille_portee(') = 0 THEN
    RAISE EXCEPTION 'ADULTE-FICHE : relancer_famille_manques n''appelle pas la notification par portee';
  END IF;
  IF NOT (SELECT p.prosecdef AND p.proconfig = ARRAY['search_path=""'] FROM pg_catalog.pg_proc p
           WHERE p.oid = 'private.mg_notifier_famille_portee(uuid,text,jsonb,text,text,text)'::pg_catalog.regprocedure) THEN
    RAISE EXCEPTION 'ADULTE-FICHE : mg_notifier_famille_portee sans SECURITY DEFINER ou search_path vide';
  END IF;
  IF pg_catalog.has_function_privilege('authenticated', 'private.mg_notifier_famille_portee(uuid,text,jsonb,text,text,text)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'private.mg_notifier_famille_portee(uuid,text,jsonb,text,text,text)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.relancer_famille_manques(uuid,uuid)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.relancer_famille_manques(uuid,uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'ADULTE-FICHE : droits inattendus';
  END IF;
END
$controles$;
