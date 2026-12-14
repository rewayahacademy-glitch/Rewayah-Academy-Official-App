-- MANQUES-GESTES (14/12/2026) : « Relancer la famille ». Inventaire des actions du 13/12, ligne 17 (« liste de ce qui
-- manque, chaque manque avec son geste ») ; CONTRAT-COMPORTEMENT §0 et §1 (la verite s'ecrit sur l'objet ; une
-- notification informe, elle n'agit pas). Chaine des consequences : docs/current/captures/E2E/MANQUES-GESTES/LIRE.md.
--
-- Recherche faite avant d'ecrire (regle 1, « jamais recoder ce qui existe ») :
--   - `relancer_eleves_a_placer` (LOT 3B) relance une famille pour CHOISIR UN HORAIRE (`places_disponibles`), pas
--     pour la photo ni le dossier d'inscription ; il refuse un eleve qui n'est plus a placer. Il n'est pas touche.
--   - `demander_whatsapp_famille` (LOT 5A) ne demande que le numero WhatsApp. Il n'est pas touche ; le geste neuf suit
--     son modele (catalogue des gestes, une fois par jour, `notifies` rendu, journal).
--   - Aucune notification « dossier incomplet » ni « photo manquante » n'existe dans le CHECK des evenements.
--
--   1. L'evenement `famille_manques` (dans l'application seulement, aucun courriel) : reecriture du CHECK depuis sa
--      definition en base, comme 20261214500000.
--   2. `relance_manques_eleve(eleve)` (eleves.voir) : la lecture. Ce qui manque et que la famille peut donner
--      (`photo` : signal photo_manquante ; `dossier` : signal dossier_incomplet, la fiche d'inscription non terminee),
--      la derniere relance faite (« Famille relancee par X, le ... », lue au journal), si elle a deja ete faite
--      aujourd'hui, et si le geste peut aboutir ; sinon pourquoi (`rien_ne_manque`, `famille_injoignable`,
--      `deja_relance_aujourdhui`). L'ecran ne propose jamais un bouton qui ment.
--   3. `relancer_famille_manques(eleve, cle)` (messages.ecrire_familles, celle de demander_whatsapp_famille) : une
--      relance par eleve et par jour de l'academie (private.ge_jour, en dur comme LOT 3B et LOT 5A : aucun reglage
--      de relance n'existe dans app_config). La notification nomme ce qui manque (params `manques`, `prenom`) et ouvre
--      l'accueil de la famille (`/tuteur`, comme `whatsapp_demande`). Le compte des personnes prevenues est rendu (`notifies`) ;
--      quand il vaut 0, le geste est REFUSE (`famille_injoignable`) : l'objet ne dit jamais « famille relancee » si
--      personne ne l'a ete.
--
-- Additive : un evenement ajoute au CHECK (la reecriture du CHECK est le seul effacement, l'exception admise), une ligne
-- du catalogue, des fonctions neuves. Aucune fonction existante remplacee. Aucune donnee de personne ecrite a
-- l'installation. Sans BEGIN ni COMMIT de premier niveau. Rejouable : non (preflight).
-- Must-pass : supabase/tests/scenarios_manques_gestes.sql.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('public.relancer_famille_manques(uuid,uuid)') IS NOT NULL THEN
    RAISE EXCEPTION 'MANQUES-GESTES : deja installee';
  END IF;
  IF pg_catalog.to_regprocedure('private.ge_ouvrir(text,uuid,jsonb,text,boolean)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_conclure(text,uuid,jsonb,text,jsonb,jsonb,text,uuid,uuid,text,jsonb)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_refuser(text,jsonb,text,jsonb,text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_notifier_famille(uuid,text,jsonb,text,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_signal_actif(uuid,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_verrouiller(text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_jour()') IS NULL
     OR pg_catalog.to_regprocedure('public.demander_whatsapp_famille(uuid,uuid)') IS NULL
     OR pg_catalog.to_regclass('private.notification_courriel') IS NULL THEN
    RAISE EXCEPTION 'MANQUES-GESTES : socle des gestes, signaux ou LOT 5A (20261214500000) absents';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. L'evenement de la relance (reecriture du CHECK, sans courriel)
-- ---------------------------------------------------------------------------
DO $notifications$
DECLARE
  v_ev text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                 WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass AND c.conname = 'notifications_evenement_check');
BEGIN
  IF v_ev !~ '^CHECK \(.*\)$' THEN
    RAISE EXCEPTION 'MANQUES-GESTES : forme inattendue du CHECK des evenements';
  END IF;
  IF pg_catalog.strpos(v_ev, '''famille_manques''') > 0 THEN
    RETURN;
  END IF;
  EXECUTE pg_catalog.format(
    'ALTER TABLE public.notifications DROP CONSTRAINT notifications_evenement_check, '
    'ADD CONSTRAINT notifications_evenement_check CHECK (%s OR (evenement = %L)) NOT VALID',
    pg_catalog.substr(v_ev, 7), 'famille_manques');
END
$notifications$;
ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_evenement_check;

INSERT INTO private.notification_courriel (evenement, portee, courriel) VALUES
  ('famille_manques', '*', false)
ON CONFLICT DO NOTHING;

-- ---------------------------------------------------------------------------
-- 2. Le catalogue des gestes
-- ---------------------------------------------------------------------------
INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
  ('relancer_famille_manques', 'messages.ecrire_familles', 'messages',
   'Relancer la famille d''un eleve pour ce qui manque a son dossier (photo, fiche d''inscription) : notification dans l''application, une par eleve et par jour',
   '[{"nom":"p_eleve","type":"uuid","requis":true,"sens":"l''eleve"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'jamais', 'MANQUES-GESTES')
ON CONFLICT (nom) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 3. Aides privees
-- ---------------------------------------------------------------------------
-- Ce qui manque et que la famille peut donner, dans un ordre fixe. Les conditions sont celles des signaux de la liste
-- (private.ge_signal_actif, une seule source) : jamais un manque que la liste ne montre pas.
CREATE FUNCTION private.mg_manques(p_eleve uuid)
RETURNS text[]
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(pg_catalog.array_agg(m.code ORDER BY m.ordre) FILTER (WHERE m.actif), '{}'::text[])
    FROM (VALUES
      (1, 'photo', private.ge_signal_actif(p_eleve, 'photo_manquante')),
      (2, 'dossier', private.ge_signal_actif(p_eleve, 'dossier_incomplet'))
    ) AS m(ordre, code, actif);
$function$;

-- Vrai si private.ge_notifier_famille trouverait quelqu'un : un tuteur actif du foyer, ou l'eleve adulte lui-meme
-- (memes conditions que ge_notifier_famille ; jamais un mineur).
CREATE FUNCTION private.mg_famille_joignable(p_eleve uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT EXISTS (
           SELECT 1 FROM public.profiles e JOIN public.profiles p ON p.household_id = e.household_id
            WHERE e.id = p_eleve AND e.household_id IS NOT NULL
              AND p.role = 'guardian' AND p.deleted_at IS NULL
              AND p.account_status IN ('active', 'provisional_active')
              AND (p.access_until IS NULL OR p.access_until > pg_catalog.now()))
      OR EXISTS (
           SELECT 1 FROM public.student_profiles s JOIN public.profiles p ON p.id = s.profile_id
            WHERE s.profile_id = p_eleve AND s.student_type = 'autonomous' AND s.deleted_at IS NULL
              AND p.deleted_at IS NULL AND p.household_id IS NOT NULL
              AND p.account_status IN ('active', 'provisional_active'));
$function$;

-- La derniere relance faite pour cet eleve : « Prenom N. », l'instant (UTC) et ce qu'elle nommait ; nul sinon.
CREATE FUNCTION private.mg_derniere_relance(p_eleve uuid)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
           'par', pg_catalog.btrim(coalesce(p.first_name, '') || ' '
                   || coalesce(pg_catalog.left(pg_catalog.btrim(p.last_name), 1) || '.', '')),
           'le', pg_catalog.to_char(j.cree_le AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
           'manques', coalesce(j.details -> 'manques', '[]'::jsonb),
           'notifies', coalesce(j.details -> 'notifies', '0'::jsonb))
    FROM private.ge_journal j
    LEFT JOIN public.profiles p ON p.id = j.acteur_id
   WHERE j.geste = 'relancer_famille_manques' AND j.cible_type = 'eleve' AND j.cible_id = p_eleve
     AND j.issue = 'fait' AND j.code = 'fait'
   ORDER BY j.id DESC
   LIMIT 1;
$function$;

-- Vrai si la relance a deja ete faite aujourd'hui (jour de l'academie) pour cet eleve.
CREATE FUNCTION private.mg_relance_aujourdhui(p_eleve uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM private.ge_journal j
     WHERE j.geste = 'relancer_famille_manques' AND j.cible_type = 'eleve' AND j.cible_id = p_eleve
       AND j.issue = 'fait' AND j.code = 'fait'
       AND (j.cree_le AT TIME ZONE coalesce(
             (SELECT c.value #>> '{}' FROM public.app_config c WHERE c.key = 'fuseau_academie'), 'UTC'))::date
           = private.ge_jour());
$function$;

-- ---------------------------------------------------------------------------
-- 4. La lecture : ce qui manque, la derniere relance, ce que le geste peut faire
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.relance_manques_eleve(p_eleve uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_manques text[];
  v_aujourdhui boolean;
  v_raison text;
BEGIN
  PERFORM private.exiger_capacite('eleves.voir');
  IF NOT EXISTS (SELECT 1 FROM public.student_profiles s WHERE s.profile_id = p_eleve AND s.deleted_at IS NULL) THEN
    RAISE EXCEPTION 'eleve introuvable' USING ERRCODE = 'P0002';
  END IF;
  v_manques := private.mg_manques(p_eleve);
  v_aujourdhui := private.mg_relance_aujourdhui(p_eleve);
  v_raison := CASE
    WHEN pg_catalog.cardinality(v_manques) = 0 THEN 'rien_ne_manque'
    WHEN NOT private.mg_famille_joignable(p_eleve) THEN 'famille_injoignable'
    WHEN v_aujourdhui THEN 'deja_relance_aujourdhui'
  END;
  RETURN pg_catalog.jsonb_build_object(
    'manques', pg_catalog.to_jsonb(v_manques),
    'derniere', private.mg_derniere_relance(p_eleve),
    'aujourdhui', v_aujourdhui,
    'raison', v_raison,
    'peutRelancer', v_raison IS NULL AND coalesce(private.a_capacite('messages.ecrire_familles'), false));
END;
$function$;

-- ---------------------------------------------------------------------------
-- 5. Le geste : relancer la famille
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.relancer_famille_manques(p_eleve uuid, p_cle uuid)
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

  -- Une notification informe : elle ouvre l'accueil de la famille (`/tuteur`, comme `whatsapp_demande` : le CHECK des
  -- destinations n'admet pas la fiche d'un enfant), d'ou la famille ouvre la fiche et fait le geste elle-meme.
  v_notifies := coalesce(private.ge_notifier_famille(p_eleve, 'famille_manques',
    pg_catalog.jsonb_build_object('prenom', coalesce(v_prenom, ''), 'manques', pg_catalog.to_jsonb(v_manques)),
    '/tuteur',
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
-- 6. Droits
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.mg_manques(uuid)'::pg_catalog.regprocedure,
    'private.mg_famille_joignable(uuid)'::pg_catalog.regprocedure,
    'private.mg_derniere_relance(uuid)'::pg_catalog.regprocedure,
    'private.mg_relance_aujourdhui(uuid)'::pg_catalog.regprocedure
  ] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
    FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
      END IF;
    END LOOP;
  END LOOP;

  FOREACH v_f IN ARRAY ARRAY[
    'public.relance_manques_eleve(uuid)'::pg_catalog.regprocedure,
    'public.relancer_famille_manques(uuid,uuid)'::pg_catalog.regprocedure
  ] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
    FOREACH v_role IN ARRAY ARRAY['anon', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
      END IF;
    END LOOP;
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_f);
  END LOOP;

  COMMENT ON FUNCTION public.relance_manques_eleve(uuid) IS
    'MANQUES-GESTES: guard_type=CAPACITE:eleves.voir; owner=postgres; search_path=""; ce qui manque (photo, dossier), la derniere relance (journal), ce que le geste peut faire.';
  COMMENT ON FUNCTION public.relancer_famille_manques(uuid, uuid) IS
    'MANQUES-GESTES: guard_type=CAPACITE:messages.ecrire_familles (catalogue des gestes); owner=postgres; search_path=""; une par eleve et par jour de l''academie, en dur ; refuse famille_injoignable quand personne n''est prevenu. Must-pass: scenarios_manques_gestes.sql.';
END
$droits$;
