-- ALERTES-SERVEUR (11/12/2026) : trois alertes a la direction, posees par le serveur seul, dans le circuit de
-- notifications existant (public.notifications, private.push1_ajouter, cercle private.gp_direction_alertes). Le guide
-- de l'enseignant prime (directeur, 11/12/2026 ; docs/current/CANDIDATURES/LETTRE-CANDIDATS/LETTRE-fr.md).
--
-- CE QUE FAIT CE FICHIER
--   1. A6, application tuee (guide, partie 10 : « si vous quittez la salle plus de 30 secondes pendant votre cours,
--      l'application vous en sort et previent la direction »). GUIDE-PRIME (20261211212000) ne voyait que la sortie
--      que l'application signale (`signaler_sortie_enseignant`) ; une application tuee n'appelle rien.
--      `private.as_sorties_enseignant(maintenant)` lit le journal de presence de la salle (`public.session_events`,
--      evenements `joined` / `left` ecrits par le webhook LiveKit, l'application ou le serveur) : pendant un cours
--      (standard ou enfant, jamais un entretien) en cours (preflight ou in_progress, entre le debut et la fin
--      prevus), si le dernier evenement de l'enseignant effectif (`private.c29_enseignant_effectif_session`) est une
--      sortie posterieure au debut, vieille de plus de `salle.sorties.delai_secondes` (30), et qu'aucune sortie n'a
--      ete signalee autour de ce depart (ligne de `sorties_enseignant_salle` notee depuis le depart moins le delai
--      moins 30 s), le serveur ecrit la ligne (`detectee_par = 'serveur'`, `depart_evenement_id` = l'evenement de
--      sortie, unique : une seule fois par sortie) et previent chaque administrateur exactement comme
--      `signaler_sortie_enseignant` (evenement `enseignant_sorti_salle`, memes parametres, destination
--      /admin/operations/planning). Passe chaque minute dans la tache existante `tache-minute`
--      (`private.tache_minute`, retouchee : un bloc de plus, son propre echec n'arrete pas les autres).
--   2. P9 (guide, partie 5 : versement « au plus tard le 5 »). `private.as_paie_versements_manquants(maintenant)` :
--      a partir du 3 du mois (fuseau comptable), pour le mois precedent, chaque enseignant dont le releve
--      (`public.releve_paie_mensuel`, lu au nom d'un administrateur actif, comme l'ecran de la direction) est
--      positif et qui n'a aucun versement note non annule (`public.versements_paie`, mois precedent) : chaque
--      administrateur recoit UNE notification pour le mois (`paie_versement_manquant`, nombre d'enseignants, nom
--      s'il n'y en a qu'un ; destination /admin/finance/paiements, ou se trouve « Noter un versement fait »).
--      Tache pg_cron `alertes-paie-versements`, les 3, 4 et 5 a 07:41 UTC (le 4 et le 5 rattrapent un passage
--      manque ; le registre empeche tout doublon).
--   3. Remboursement du (VT-PAIEMENT, PR #881). `private.as_remboursements_dus()` : chaque passage d'une garantie a
--      « a rembourser » (ligne `etat_apres = 'a_rembourser'` du journal `public.garanties_demande_journal`)
--      previent chaque administrateur une fois (`remboursement_du`, motif seulement, ni nom ni montant ;
--      destination /admin/finance/paiements, ou la direction confirme le remboursement). La PR #881 n'est PAS dans
--      main le 11/12/2026 : la fonction lit le journal par SQL dynamique et ne fait rien tant que la table n'existe
--      pas ; elle passe chaque minute dans `tache-minute` et s'active seule le jour ou #881 est installee. Seuls
--      les passages posterieurs a l'installation de ce fichier comptent (aucune alerte retroactive).
--
--   Registre `public.alertes_direction_envoyees` (cle unique) : une alerte P9 par mois, une alerte par passage a
--   rembourser, jamais en double meme apres qu'une notification a ete lue ou ecartee.
--
-- CE QUE CE FICHIER NE FAIT PAS (a dire tel quel)
--   * aucun courriel : application (et push) seulement, comme GUIDE-PRIME (`private.notification_courriel`,
--     courriel = false). Les modeles de courriel des deux evenements nouveaux sont ecrits dans les cinq langues
--     (`_shared/courriel/modeles_*.ts`) pour le jour ou la direction les ouvre ;
--   * il ne note aucun versement et ne rembourse rien : il previent ;
--   * la sortie detectee par le serveur arrive au plus tot une minute apres le delai (passage de la tache) ;
--     LiveKit n'annonce le depart d'une application tuee qu'apres sa propre attente de reconnexion.
--
-- Notifications : deux evenements ajoutes au CHECK `notifications_evenement_check` (reecriture du CHECK, seule
-- exception admise a la regle B5, meme methode que GUIDE-PRIME) ; aucun autre mot d'effacement.
-- Sans BEGIN ni COMMIT de premier niveau, rejouable. Le pilote l'installe.
-- PREREQUIS : 20261211212000_guide_prime_assiduite.sql, 20261211261000_paie_suite_minimum_remplacant.sql.
-- Scenario : supabase/tests/scenarios_alertes_serveur.sql.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'public.signaler_sortie_enseignant(uuid,integer)',
    'private.gp_direction_alertes()',
    'private.push1_ajouter(uuid,text,jsonb,text,text)',
    'private.c29_enseignant_effectif_session(uuid)',
    'private.tache_minute()',
    'public.releve_paie_mensuel(date)',
    'private.bf1_fuseau_comptable()',
    'public.app_config_int(text,integer)'] LOOP
    IF pg_catalog.to_regprocedure(v_f) IS NULL THEN
      RAISE EXCEPTION 'ALERTES-SERVEUR : % absente (installer d''abord GUIDE-PRIME et PAIE-SUITE)', v_f;
    END IF;
  END LOOP;
  IF pg_catalog.to_regclass('public.sorties_enseignant_salle') IS NULL
     OR pg_catalog.to_regclass('public.session_events') IS NULL
     OR pg_catalog.to_regclass('public.versements_paie') IS NULL
     OR pg_catalog.to_regclass('private.notification_courriel') IS NULL
     OR pg_catalog.to_regclass('private.push_evenements') IS NULL THEN
    RAISE EXCEPTION 'ALERTES-SERVEUR : une table attendue est absente';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.tache_minute()'::pg_catalog.regprocedure),
                       'as_sorties_enseignant') = 0
     AND (SELECT (pg_catalog.length(d) - pg_catalog.length(pg_catalog.replace(d, '  IF v_echecs <> '''' THEN', '')))
                 / pg_catalog.length('  IF v_echecs <> '''' THEN')
            FROM pg_catalog.pg_get_functiondef('private.tache_minute()'::pg_catalog.regprocedure) d) <> 1 THEN
    RAISE EXCEPTION 'ALERTES-SERVEUR : private.tache_minute n''a pas la forme attendue';
  END IF;
END;
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. Le registre des alertes envoyees
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.alertes_direction_envoyees (
  cle text PRIMARY KEY CHECK (pg_catalog.length(cle) BETWEEN 3 AND 200),
  evenement text NOT NULL,
  cree_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp()
);
COMMENT ON TABLE public.alertes_direction_envoyees IS
  'ALERTES-SERVEUR : une ligne par alerte deja envoyee a la direction par le serveur (P9 : un mois ; remboursement du : un passage du journal des garanties). Empeche tout doublon. Ecrite par les fonctions private.as_* seulement. Aucune policy.';
ALTER TABLE public.alertes_direction_envoyees ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.alertes_direction_envoyees FROM PUBLIC, anon, authenticated, service_role;

-- Le point de depart du remboursement du : seuls les passages posterieurs a l'installation comptent.
INSERT INTO public.app_config (key, value)
VALUES ('alertes.remboursement_du.depuis', pg_catalog.to_jsonb(pg_catalog.clock_timestamp()))
ON CONFLICT (key) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 2. Les notifications nouvelles
-- ---------------------------------------------------------------------------
DO $notifications$
DECLARE
  v_ev text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                 WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass AND c.conname = 'notifications_evenement_check');
BEGIN
  IF v_ev !~ '^CHECK \(.*\)$' THEN
    RAISE EXCEPTION 'ALERTES-SERVEUR : forme inattendue du CHECK des evenements';
  END IF;
  IF pg_catalog.strpos(v_ev, 'paie_versement_manquant') > 0 THEN
    RETURN;
  END IF;
  EXECUTE pg_catalog.format(
    'ALTER TABLE public.notifications DROP CONSTRAINT notifications_evenement_check, '
    'ADD CONSTRAINT notifications_evenement_check CHECK (%s OR (evenement = ANY (ARRAY[%L, %L]))) NOT VALID',
    pg_catalog.substr(v_ev, 7), 'paie_versement_manquant', 'remboursement_du');
END
$notifications$;
ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_evenement_check;

INSERT INTO private.notification_courriel (evenement, portee, courriel) VALUES
  ('paie_versement_manquant', '*', false),
  ('remboursement_du', '*', false)
ON CONFLICT (evenement, portee) DO NOTHING;

INSERT INTO private.push_evenements (evenement, categorie, tag) VALUES
  ('paie_versement_manquant', 'paiements', NULL),
  ('remboursement_du', 'paiements', NULL)
ON CONFLICT (evenement) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 3. A6 : la sortie d'un enseignant dont l'application est tuee
-- ---------------------------------------------------------------------------
ALTER TABLE public.sorties_enseignant_salle
  ADD COLUMN IF NOT EXISTS detectee_par text NOT NULL DEFAULT 'application',
  ADD COLUMN IF NOT EXISTS depart_evenement_id bigint;
DO $colonnes$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.sorties_enseignant_salle'::pg_catalog.regclass
                    AND c.conname = 'sorties_enseignant_salle_detectee_par') THEN
    ALTER TABLE public.sorties_enseignant_salle
      ADD CONSTRAINT sorties_enseignant_salle_detectee_par
      CHECK (detectee_par IN ('application', 'serveur')
             AND ((detectee_par = 'serveur') = (depart_evenement_id IS NOT NULL)));
  END IF;
END
$colonnes$;
CREATE UNIQUE INDEX IF NOT EXISTS sorties_enseignant_salle_un_depart
  ON public.sorties_enseignant_salle (depart_evenement_id) WHERE depart_evenement_id IS NOT NULL;
COMMENT ON COLUMN public.sorties_enseignant_salle.detectee_par IS
  'ALERTES-SERVEUR : application (signaler_sortie_enseignant) ou serveur (private.as_sorties_enseignant, journal de presence).';
COMMENT ON COLUMN public.sorties_enseignant_salle.depart_evenement_id IS
  'ALERTES-SERVEUR : l''evenement `left` de public.session_events lu par le serveur ; unique : une seule fois par sortie.';

CREATE OR REPLACE FUNCTION private.as_sorties_enseignant(p_maintenant timestamptz DEFAULT NULL)
RETURNS integer
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_maintenant timestamptz := coalesce(p_maintenant, pg_catalog.clock_timestamp());
  v_delai integer := public.app_config_int('salle.sorties.delai_secondes', 30);
  v_s record;
  v_ens uuid;
  v_e record;
  v_secondes integer;
  v_id uuid;
  v_classe text;
  v_enseignant text;
  v_n integer := 0;
BEGIN
  FOR v_s IN
    SELECT s.id, s.groupe_id, s.started_at
      FROM public.sessions s
     WHERE s.deleted_at IS NULL
       AND s.session_type IN ('standard', 'child')
       AND s.status IN ('preflight', 'in_progress')
       AND v_maintenant >= s.started_at AND v_maintenant <= s.ended_at
  LOOP
    v_ens := private.c29_enseignant_effectif_session(v_s.id);
    CONTINUE WHEN v_ens IS NULL;
    SELECT e.id, e.event_type, e.server_ts INTO v_e
      FROM public.session_events e
     WHERE e.session_id = v_s.id AND e.profile_id = v_ens AND e.event_type IN ('joined', 'left')
       AND e.server_ts <= v_maintenant
     ORDER BY e.server_ts DESC, e.id DESC
     LIMIT 1;
    -- Jamais entre (le circuit du remplacement s'en charge), ou present : rien.
    CONTINUE WHEN NOT FOUND OR v_e.event_type <> 'left' OR v_e.server_ts < v_s.started_at;
    v_secondes := pg_catalog.floor(extract(epoch FROM v_maintenant - v_e.server_ts))::integer;
    CONTINUE WHEN v_secondes < v_delai;
    PERFORM pg_catalog.pg_advisory_xact_lock(
      pg_catalog.hashtextextended('sortie_enseignant:' || v_s.id::text, 0));
    -- Deja signalee par l'application (elle signale puis sort l'enseignant), ou deja vue.
    CONTINUE WHEN EXISTS (
      SELECT 1 FROM public.sorties_enseignant_salle x
       WHERE x.session_id = v_s.id
         AND (x.depart_evenement_id = v_e.id
              OR x.note_le >= v_e.server_ts - pg_catalog.make_interval(secs => v_delai + 30)));
    v_id := NULL;
    INSERT INTO public.sorties_enseignant_salle
      (session_id, enseignant_id, secondes, note_le, detectee_par, depart_evenement_id)
    VALUES (v_s.id, v_ens, greatest(v_secondes, 1), v_maintenant, 'serveur', v_e.id)
    ON CONFLICT (depart_evenement_id) WHERE depart_evenement_id IS NOT NULL DO NOTHING
    RETURNING id INTO v_id;
    CONTINUE WHEN v_id IS NULL;
    SELECT nullif(pg_catalog.btrim(g.libelle), '') INTO v_classe FROM public.groupes g WHERE g.id = v_s.groupe_id;
    SELECT nullif(pg_catalog.btrim(coalesce(t.first_name, '') || ' ' || coalesce(t.last_name, '')), '')
      INTO v_enseignant FROM public.profiles t WHERE t.id = v_ens;
    PERFORM private.push1_ajouter(d, 'enseignant_sorti_salle',
      pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
        'portee', 'direction', 'classe', v_classe, 'enseignant', v_enseignant,
        'session_id', v_s.id, 'secondes', v_secondes, 'detectee_par', 'serveur')),
      '/admin/operations/planning', 'sortie_enseignant:' || v_id::text)
      FROM private.gp_direction_alertes() d;
    v_n := v_n + 1;
  END LOOP;
  RETURN v_n;
END;
$function$;
ALTER FUNCTION private.as_sorties_enseignant(timestamptz) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.as_sorties_enseignant(timestamptz) FROM PUBLIC, anon, authenticated, service_role;
COMMENT ON FUNCTION private.as_sorties_enseignant(timestamptz) IS
  'ALERTES-SERVEUR (A6) : sortie de l''enseignant effectif d''un cours en cours, lue dans le journal de presence, au-dela de salle.sorties.delai_secondes et non signalee par l''application : ligne ecrite (detectee_par serveur) et direction prevenue (enseignant_sorti_salle), une seule fois par sortie. Rend le nombre de sorties notees. Passe dans tache-minute. Privee.';

-- ---------------------------------------------------------------------------
-- 4. P9 : un versement de paie manquant le 3 du mois
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.as_paie_versements_manquants(p_maintenant timestamptz DEFAULT NULL)
RETURNS integer
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_maintenant timestamptz := coalesce(p_maintenant, pg_catalog.clock_timestamp());
  v_jour date := (v_maintenant AT TIME ZONE private.bf1_fuseau_comptable())::date;
  v_mois date := (pg_catalog.date_trunc('month', v_jour) - interval '1 month')::date;
  v_cle text := 'paie_versement_manquant:' || pg_catalog.to_char(v_mois, 'YYYY-MM');
  v_admin uuid;
  v_sub text := pg_catalog.current_setting('request.jwt.claim.sub', true);
  v_claims text := pg_catalog.current_setting('request.jwt.claims', true);
  v_claim text := pg_catalog.current_setting('request.jwt.claim', true);
  v_releve jsonb;
  v_manquants uuid[];
  v_nom text;
  v_n integer := 0;
BEGIN
  IF extract(day FROM v_jour) < 3 THEN
    RETURN 0;
  END IF;
  IF EXISTS (SELECT 1 FROM public.alertes_direction_envoyees a WHERE a.cle = v_cle) THEN
    RETURN 0;
  END IF;
  SELECT d INTO v_admin FROM private.gp_direction_alertes() d LIMIT 1;
  IF v_admin IS NULL THEN
    RETURN 0;
  END IF;
  -- Le releve est lu tel que la direction le voit : au nom d'un administrateur actif (lecture seule).
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', v_admin::text, true);
  v_nom := pg_catalog.jsonb_build_object('sub', v_admin::text, 'role', 'authenticated',
    'app_metadata', pg_catalog.jsonb_build_object('role', 'admin'))::text;
  PERFORM pg_catalog.set_config('request.jwt.claims', v_nom, true);
  PERFORM pg_catalog.set_config('request.jwt.claim', v_nom, true);
  BEGIN
    v_releve := public.releve_paie_mensuel(v_mois);
  EXCEPTION WHEN OTHERS THEN
    PERFORM pg_catalog.set_config('request.jwt.claim.sub', coalesce(v_sub, ''), true);
    PERFORM pg_catalog.set_config('request.jwt.claims', coalesce(v_claims, ''), true);
    PERFORM pg_catalog.set_config('request.jwt.claim', coalesce(v_claim, ''), true);
    RAISE WARNING 'ALERTES-SERVEUR P9 : releve de % illisible (%)', v_mois, SQLERRM;
    RETURN 0;
  END;
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', coalesce(v_sub, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claims', coalesce(v_claims, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claim', coalesce(v_claim, ''), true);

  SELECT pg_catalog.array_agg((e ->> 'enseignantId')::uuid ORDER BY e ->> 'nom', e ->> 'prenom')
    INTO v_manquants
    FROM pg_catalog.jsonb_array_elements(coalesce(v_releve -> 'enseignants', '[]'::jsonb)) e
   WHERE coalesce((e -> 'montant' ->> 'mineur')::bigint, 0) > 0
     AND NOT EXISTS (SELECT 1 FROM public.versements_paie v
                      WHERE v.enseignant_id = (e ->> 'enseignantId')::uuid
                        AND v.mois = v_mois AND v.annule_le IS NULL);
  IF coalesce(pg_catalog.cardinality(v_manquants), 0) = 0 THEN
    RETURN 0;
  END IF;
  INSERT INTO public.alertes_direction_envoyees (cle, evenement)
  VALUES (v_cle, 'paie_versement_manquant')
  ON CONFLICT (cle) DO NOTHING;
  IF NOT FOUND THEN
    RETURN 0;
  END IF;
  IF pg_catalog.cardinality(v_manquants) = 1 THEN
    SELECT nullif(pg_catalog.btrim(coalesce(t.first_name, '') || ' ' || coalesce(t.last_name, '')), '')
      INTO v_nom FROM public.profiles t WHERE t.id = v_manquants[1];
  ELSE
    v_nom := NULL;
  END IF;
  SELECT coalesce(sum(private.push1_ajouter(d, 'paie_versement_manquant',
           pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
             'portee', 'direction', 'mois', pg_catalog.to_char(v_mois, 'YYYY-MM'),
             'nombre', pg_catalog.cardinality(v_manquants), 'enseignant', v_nom)),
           '/admin/finance/paiements', v_cle)), 0)::integer
    INTO v_n
    FROM private.gp_direction_alertes() d;
  RETURN v_n;
END;
$function$;
ALTER FUNCTION private.as_paie_versements_manquants(timestamptz) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.as_paie_versements_manquants(timestamptz) FROM PUBLIC, anon, authenticated, service_role;
COMMENT ON FUNCTION private.as_paie_versements_manquants(timestamptz) IS
  'ALERTES-SERVEUR (P9, guide partie 5 : versement au plus tard le 5) : a partir du 3 du mois (fuseau comptable), les enseignants au releve positif du mois precedent sans versement note non annule ; une notification par administrateur et par mois (registre alertes_direction_envoyees). Rend le nombre de notifications ecrites. Planifiee les 3, 4 et 5. Privee.';

-- ---------------------------------------------------------------------------
-- 5. Remboursement du (VT-PAIEMENT, PR #881)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.as_remboursements_dus()
RETURNS integer
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_depuis timestamptz;
  v_l record;
  v_cle text;
  v_n integer := 0;
BEGIN
  -- #881 pas encore installee : rien a lire.
  IF pg_catalog.to_regclass('public.garanties_demande_journal') IS NULL
     OR pg_catalog.to_regclass('public.garanties_demande') IS NULL THEN
    RETURN 0;
  END IF;
  SELECT (c.value #>> '{}')::timestamptz INTO v_depuis FROM public.app_config c
   WHERE c.key = 'alertes.remboursement_du.depuis';
  v_depuis := coalesce(v_depuis, pg_catalog.clock_timestamp());
  FOR v_l IN EXECUTE
    'SELECT j.id, j.garantie_id, g.motif
       FROM public.garanties_demande_journal j
       JOIN public.garanties_demande g ON g.id = j.garantie_id
      WHERE j.etat_apres = ''a_rembourser'' AND j.le >= $1
        AND g.etat = ''a_rembourser''
        AND NOT EXISTS (SELECT 1 FROM public.alertes_direction_envoyees a
                         WHERE a.cle = ''remboursement_du:'' || j.id::text)
      ORDER BY j.id
      LIMIT 200'
    USING v_depuis
  LOOP
    v_cle := 'remboursement_du:' || v_l.id::text;
    INSERT INTO public.alertes_direction_envoyees (cle, evenement)
    VALUES (v_cle, 'remboursement_du')
    ON CONFLICT (cle) DO NOTHING;
    CONTINUE WHEN NOT FOUND;
    PERFORM private.push1_ajouter(d, 'remboursement_du',
      pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
        'portee', 'direction', 'motif', v_l.motif)),
      '/admin/finance/paiements', v_cle)
      FROM private.gp_direction_alertes() d;
    v_n := v_n + 1;
  END LOOP;
  RETURN v_n;
END;
$function$;
ALTER FUNCTION private.as_remboursements_dus() OWNER TO postgres;
REVOKE ALL ON FUNCTION private.as_remboursements_dus() FROM PUBLIC, anon, authenticated, service_role;
COMMENT ON FUNCTION private.as_remboursements_dus() IS
  'ALERTES-SERVEUR (VT-PAIEMENT) : chaque passage d''une garantie a « a rembourser » (journal garanties_demande_journal, depuis l''installation) previent chaque administrateur une fois (remboursement_du). Sans effet tant que la PR #881 n''est pas installee. Passe dans tache-minute. Privee.';

-- ---------------------------------------------------------------------------
-- 6. Les passages : tache-minute (A6, remboursement du) et une tache des 3, 4 et 5 (P9)
-- ---------------------------------------------------------------------------
DO $tache$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('private.tache_minute()'::pg_catalog.regprocedure);
BEGIN
  IF pg_catalog.strpos(v_def, 'as_sorties_enseignant') > 0 THEN
    RETURN;  -- deja fait
  END IF;
  EXECUTE pg_catalog.replace(v_def, '  IF v_echecs <> '''' THEN',
'  -- ALERTES-SERVEUR (11/12/2026) : la sortie d''un enseignant dont l''application est tuee (A6) et le
  -- remboursement du (VT-PAIEMENT). Chacun dans son bloc : un echec n''arrete pas les autres.
  BEGIN
    PERFORM private.as_sorties_enseignant(NULL);
  EXCEPTION WHEN OTHERS THEN
    v_echecs := v_echecs || ''sorties_enseignant : '' || SQLERRM || E''\n'';
  END;
  BEGIN
    PERFORM private.as_remboursements_dus();
  EXCEPTION WHEN OTHERS THEN
    v_echecs := v_echecs || ''remboursements_dus : '' || SQLERRM || E''\n'';
  END;
  IF v_echecs <> '''' THEN');
END
$tache$;

DO $planification$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_extension WHERE extname = 'pg_cron') THEN
    RAISE NOTICE 'ALERTES-SERVEUR : pg_cron absente, P9 n''est pas planifie (private.as_paie_versements_manquants reste appelable par postgres)';
    RETURN;
  END IF;
  EXECUTE $c$SELECT cron.schedule('alertes-paie-versements', '41 7 3-5 * *',
    'SELECT private.as_paie_versements_manquants(NULL)')$c$;
END
$planification$;

-- ---------------------------------------------------------------------------
-- 7. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_ev text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                 WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass AND c.conname = 'notifications_evenement_check');
BEGIN
  IF pg_catalog.strpos(v_ev, '''paie_versement_manquant''') = 0 OR pg_catalog.strpos(v_ev, '''remboursement_du''') = 0
     OR pg_catalog.strpos(v_ev, '''enseignant_sorti_salle''') = 0 THEN
    RAISE EXCEPTION 'ALERTES-SERVEUR postflight : un evenement manque au CHECK';
  END IF;
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c WHERE c.oid = 'public.alertes_direction_envoyees'::pg_catalog.regclass)
     OR pg_catalog.has_table_privilege('authenticated', 'public.alertes_direction_envoyees', 'SELECT')
     OR pg_catalog.has_table_privilege('anon', 'public.alertes_direction_envoyees', 'SELECT') THEN
    RAISE EXCEPTION 'ALERTES-SERVEUR postflight : registre ouvert ou sans RLS';
  END IF;
  IF EXISTS (
       SELECT 1 FROM pg_catalog.pg_proc p
        WHERE p.oid IN ('private.as_sorties_enseignant(timestamptz)'::pg_catalog.regprocedure,
                        'private.as_paie_versements_manquants(timestamptz)'::pg_catalog.regprocedure,
                        'private.as_remboursements_dus()'::pg_catalog.regprocedure)
          AND (NOT (p.prosecdef AND p.proconfig @> ARRAY['search_path=""']
                    AND pg_catalog.pg_get_userbyid(p.proowner) = 'postgres')
               OR pg_catalog.has_function_privilege('authenticated', p.oid, 'EXECUTE')
               OR pg_catalog.has_function_privilege('anon', p.oid, 'EXECUTE'))) THEN
    RAISE EXCEPTION 'ALERTES-SERVEUR postflight : DEFINER, search_path, proprietaire ou droits incorrects';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.tache_minute()'::pg_catalog.regprocedure),
                       'private.as_sorties_enseignant(NULL)') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.tache_minute()'::pg_catalog.regprocedure),
                          'private.as_remboursements_dus()') = 0 THEN
    RAISE EXCEPTION 'ALERTES-SERVEUR postflight : la tache de chaque minute ne passe pas les alertes';
  END IF;
END;
$postflight$;
