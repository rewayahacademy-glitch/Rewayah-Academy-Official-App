-- FINITIONS2 (14/12/2026) : la notification `famille_manques` recue par l'eleve adulte autonome lui parle de lui-meme.
-- Reste de la PR #963 (docs/current/captures/E2E/FINITIONS-MANQUES/LIRE.md §3) : `private.ge_notifier_famille` envoie
-- les memes `params` au tuteur et a l'eleve adulte (prevenu seulement quand le foyer n'a aucun tuteur actif), sans
-- `portee` ; le client lui ecrivait donc « La direction attend la photo de <son prenom> », et la notification ouvrait
-- `/tuteur`, l'accueil d'une famille, qui n'est pas le sien.
--
-- Recherche faite avant d'ecrire (regle 1) : les autres notifications de la famille posent une `portee` dans `params`
-- (`soi` pour l'eleve lui-meme, `foyer` pour le tuteur : 20261027120000, 20261107200000 `message_academie_eleve`) et
-- l'eleve adulte y est envoye sur son accueil `/eleve` (`/eleve/suivi` pour le suivi) ; le client choisit son texte par
-- `params.portee` (`contenuNotificationPour`, `selonPortee`).
--
-- Ce qui change : UNE fonction, `public.relancer_famille_manques`, remplacee par CREATE OR REPLACE. Seul le bloc de la
-- notification change : la `portee` (« foyer » quand un tuteur actif est prevenu, « soi » sinon) et, pour l'eleve
-- lui-meme, la destination `/eleve`. `private.ge_notifier_famille` n'est PAS remplacee (ses autres appels gardent leurs
-- params) : la condition « aucun tuteur actif » est recopiee mot pour mot de son corps, que le preflight fige par son
-- empreinte. Courriel : `famille_manques` reste sans courriel quelle que soit la portee (ligne `*` du catalogue, sur
-- laquelle `private.notification_avec_courriel` retombe).
--
-- Aucune suppression. Aucune donnee de personne ecrite a l'installation (les notifications deja envoyees gardent leurs
-- params). Sans transaction de premier niveau. Rejouable : non (preflight par empreinte).
-- Must-pass : supabase/tests/scenarios_famille_manques_portee.sql, puis scenarios_manques_gestes.sql.

-- ---------------------------------------------------------------------------
-- 0. Preflight : les corps attendus, mot pour mot
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_md5 text;
BEGIN
  IF pg_catalog.to_regprocedure('public.relancer_famille_manques(uuid,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_notifier_famille(uuid,text,jsonb,text,text)') IS NULL THEN
    RAISE EXCEPTION 'FINITIONS2 : MANQUES-GESTES (20261214600000) ou le socle des gestes absent';
  END IF;
  -- La fonction remplacee : le corps installe par 20261214600000.
  SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
   WHERE p.oid = 'public.relancer_famille_manques(uuid,uuid)'::pg_catalog.regprocedure;
  IF v_md5 IS DISTINCT FROM '65436ed7d771104ac141e57d56725436' THEN
    RAISE EXCEPTION 'FINITIONS2 : relancer_famille_manques n''a pas le corps attendu (md5 %)', v_md5;
  END IF;
  -- La fonction dont la condition est recopiee : le corps installe par 20261210115000.
  SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
   WHERE p.oid = 'private.ge_notifier_famille(uuid,text,jsonb,text,text)'::pg_catalog.regprocedure;
  IF v_md5 IS DISTINCT FROM '9eec4cefacf2b039686b33ea83ae1f43' THEN
    RAISE EXCEPTION 'FINITIONS2 : ge_notifier_famille n''a pas le corps attendu (md5 %)', v_md5;
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. Le geste : la notification porte sa portee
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
  v_soi boolean;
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
  -- FINITIONS2 : private.ge_notifier_famille previent les tuteurs actifs du foyer, et l'eleve adulte autonome
  -- lui-meme seulement quand il n'y en a aucun. Memes conditions qu'elle (foyer verrouille plus haut) : sans tuteur
  -- actif, la notification est celle de l'eleve lui-meme, portee « soi » (le client lui parle a la deuxieme
  -- personne) et son accueil `/eleve`, comme les autres notifications de l'eleve adulte ; sinon portee « foyer ».
  v_soi := v_foyer IS NULL OR NOT EXISTS (
    SELECT 1
      FROM public.profiles p
     WHERE p.household_id = v_foyer
       AND p.role = 'guardian'
       AND p.deleted_at IS NULL
       AND p.account_status IN ('active', 'provisional_active')
       AND (p.access_until IS NULL OR p.access_until > pg_catalog.now()));
  v_notifies := coalesce(private.ge_notifier_famille(p_eleve, 'famille_manques',
    pg_catalog.jsonb_build_object('prenom', coalesce(v_prenom, ''), 'manques', pg_catalog.to_jsonb(v_manques),
      'portee', CASE WHEN v_soi THEN 'soi' ELSE 'foyer' END),
    CASE WHEN v_soi THEN '/eleve' ELSE '/tuteur' END,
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
-- 2. Droits, reposes comme dans 20261214600000
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f pg_catalog.regprocedure := 'public.relancer_famille_manques(uuid,uuid)'::pg_catalog.regprocedure;
  v_role text;
BEGIN
  EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
  EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
  FOREACH v_role IN ARRAY ARRAY['anon', 'service_role', 'agent_ro'] LOOP
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
    END IF;
  END LOOP;
  EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_f);

  COMMENT ON FUNCTION public.relancer_famille_manques(uuid, uuid) IS
    'MANQUES-GESTES puis FINITIONS2: guard_type=CAPACITE:messages.ecrire_familles (catalogue des gestes); owner=postgres; search_path=""; une par eleve et par jour de l''academie, en dur ; refuse famille_injoignable quand personne n''est prevenu ; portee foyer (tuteurs, /tuteur) ou soi (eleve adulte sans tuteur actif, /eleve). Must-pass: scenarios_manques_gestes.sql, scenarios_famille_manques_portee.sql.';
END
$droits$;

-- ---------------------------------------------------------------------------
-- 3. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('public.relancer_famille_manques(uuid,uuid)'::pg_catalog.regprocedure);
BEGIN
  IF pg_catalog.strpos(v_def, '''portee''') = 0 OR pg_catalog.strpos(v_def, '''/eleve''') = 0 THEN
    RAISE EXCEPTION 'FINITIONS2 : relancer_famille_manques sans portee';
  END IF;
  IF pg_catalog.has_function_privilege('anon', 'public.relancer_famille_manques(uuid,uuid)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.relancer_famille_manques(uuid,uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'FINITIONS2 : droits de relancer_famille_manques inattendus';
  END IF;
END
$postflight$;
