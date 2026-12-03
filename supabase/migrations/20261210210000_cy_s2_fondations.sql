-- CY-S2 (1/3, 03/12/2026) : les fondations du second lot serveur du cycle d'une demande de creneau.
-- Source : docs/current/RESTE-A-FAIRE-2026-12-01.md, paragraphe 1, points 2, 3, 5 et 6 ;
-- docs/current/GESTION-CLASSES/CYCLE-DEMANDE-CRENEAU.md.
--
-- Ce que pose ce fichier (aucune fonction existante n'est retouchee ici) :
--   1. public.demandes_horaires_famille.minutes_locales (smallint[], NULL = heures entieres) : la minute de chaque heure
--      locale, parallele a heures_locales, 0, 15, 30 ou 45 (pas de 15 minutes). Seule ecriture prevue par ce lot :
--      repondre_contre_proposition, quand la famille accepte un creneau propose a la minute (21:30). Contrainte
--      cy_minutes_locales : NULL, ou autant de valeurs que de jours, chacune dans {0, 15, 30, 45}.
--      LECTEURS QUI IGNORENT ENCORE LA MINUTE (B1, a reprendre par le lot "horaires souples") : la vitrine
--      (private.vitrine_*), public.suivi_demandes_horaires_foyer et suivi_demandes_horaires_foyer_utc (la frise),
--      private.ge_placement_refus, public.creer_classe_depuis_demandes (lecture seule pour ce lot) et les classes
--      (public.groupe_creneaux n'a pas de minute). Pour ne jamais creer une classe a la mauvaise heure, une demande a la
--      minute n'a pas de cle de regroupement (20261210210100) : creer_classe_depuis_demandes la refuse
--      (creneaux_differents) tant que les classes n'ont pas de minute.
--   2. private.cy_attentes_signalees : les demandes deja comptees dans l'alerte "attend depuis plus de N heures".
--      Rien n'y est ecrit a l'installation (les alertes deja posees par CY-S1, source cy_attente:<id>, sont relues comme
--      deja signalees par la tache horaire).
--   3. Aides privees : private.cy_minutes_nulles(integer[]), private.cy_uuid_precedent(uuid) (l'identifiant juste
--      avant, pour lire UNE ligne de la file par son curseur), private.cy_decaler(integer[], integer[]) (decale les
--      minutes de semaine d'un creneau du moteur de la minute de chaque jour), une seconde forme de
--      private.cy_creneau_paris avec les minutes, et private.cy_notifier_groupe : UNE notification regroupee par membre
--      de la direction et par evenement, mise a jour tant qu'elle n'est ni lue, ni ecartee, ni traitee (comme
--      creneaux_nouvelles_demandes de CY-S1). Une mise a jour ne renvoie pas de notification poussee : le push part a
--      l'insertion seulement (private.push_depuis_notification, AFTER INSERT).
--
-- MOTS D'EFFACEMENT : 0. Aucune donnee de personne n'est touchee. Sans BEGIN ni COMMIT de premier niveau. Aucun caractere
-- non ASCII dans le code executable.

DO $preflight$
DECLARE
  v_attendu text;
BEGIN
  FOREACH v_attendu IN ARRAY ARRAY[
    'private.cy_tache_horaire()',
    'private.cy_direction()',
    'private.cy_iso(timestamptz)',
    'private.cy_creneau_paris(integer[],integer[],text)',
    'private.cy_rappel_premier_cours()',
    'private.push1_ajouter(uuid,text,jsonb,text,text)',
    'private.moteur_fuseau_valide(text)',
    'public.contre_proposer(uuid,jsonb,text,uuid,integer)',
    'public.repondre_contre_proposition(uuid,boolean,uuid)'
  ] LOOP
    IF pg_catalog.to_regprocedure(v_attendu) IS NULL THEN
      RAISE EXCEPTION 'CY-S2 : % est absente (installer d''abord CY-S1, 20261210207000 a 20261210207300)', v_attendu;
    END IF;
  END LOOP;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_attribute a
              WHERE a.attrelid = 'public.demandes_horaires_famille'::pg_catalog.regclass
                AND a.attname = 'minutes_locales' AND NOT a.attisdropped) THEN
    RAISE EXCEPTION 'CY-S2 : la colonne minutes_locales existe deja (un autre lot l''a posee ?) : relire avant d''installer';
  END IF;
  IF pg_catalog.to_regclass('private.cy_attentes_signalees') IS NOT NULL
     OR pg_catalog.to_regprocedure('private.cy_notifier_groupe(text,uuid,jsonb,jsonb)') IS NOT NULL
     OR pg_catalog.to_regprocedure('private.cy_uuid_precedent(uuid)') IS NOT NULL THEN
    RAISE EXCEPTION 'CY-S2 : deja installe';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. La minute des heures d'une demande
-- ---------------------------------------------------------------------------
ALTER TABLE public.demandes_horaires_famille ADD COLUMN minutes_locales smallint[];
ALTER TABLE public.demandes_horaires_famille ADD CONSTRAINT cy_minutes_locales CHECK (
  minutes_locales IS NULL
  OR (pg_catalog.cardinality(minutes_locales) = pg_catalog.cardinality(jours)
      AND minutes_locales <@ ARRAY[0, 15, 30, 45]::smallint[]));
COMMENT ON COLUMN public.demandes_horaires_famille.minutes_locales IS
  'CY-S2 (03/12/2026) : la minute de chaque heure locale (0, 15, 30 ou 45), parallele a heures_locales ; NULL = heures entieres. Ecrite par repondre_contre_proposition quand la famille accepte un creneau propose a la minute. Une demande a la minute n''a pas de cle de regroupement tant que les classes n''ont pas de minute.';

-- ---------------------------------------------------------------------------
-- 2. Les demandes deja comptees dans l'alerte d'attente
-- ---------------------------------------------------------------------------
CREATE TABLE private.cy_attentes_signalees (
  demande_id uuid PRIMARY KEY,
  origine text NOT NULL CHECK (origine IN ('demande', 'avant_vitrine')),
  signale_le timestamptz NOT NULL DEFAULT pg_catalog.now()
);
ALTER TABLE private.cy_attentes_signalees ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.cy_attentes_signalees FROM PUBLIC;
DO $droits_table$
DECLARE
  v_role text;
BEGIN
  FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON TABLE private.cy_attentes_signalees FROM %I', v_role);
    END IF;
  END LOOP;
END
$droits_table$;
COMMENT ON TABLE private.cy_attentes_signalees IS
  'CY-S2 (03/12/2026) : une demande (de creneau ou d''avant la vitrine) deja comptee dans l''alerte regroupee "N demandes attendent depuis plus de X heures" ; elle n''y est comptee comme nouvelle qu''une fois. Aucune lecture client.';

-- ---------------------------------------------------------------------------
-- 3. Les aides
-- ---------------------------------------------------------------------------

-- Vrai quand aucune minute n'est differente de 0 (NULL compris).
CREATE FUNCTION private.cy_minutes_nulles(p_minutes integer[])
RETURNS boolean
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $f$
  SELECT p_minutes IS NULL OR NOT EXISTS (SELECT 1 FROM pg_catalog.unnest(p_minutes) x WHERE x IS DISTINCT FROM 0);
$f$;

-- L'identifiant juste avant p_id dans l'ordre des uuid (octet par octet) ; NULL pour le plus petit. Sert de curseur pour
-- lire exactement UNE ligne de public.demandes_creneaux_direction ((cree_le, id) > (cree_le, precedent)).
CREATE FUNCTION private.cy_uuid_precedent(p_id uuid)
RETURNS uuid
LANGUAGE plpgsql
IMMUTABLE STRICT
SET search_path = ''
AS $f$
DECLARE
  h text := pg_catalog.replace(p_id::text, '-', '');
  i integer := 32;
  c integer;
BEGIN
  IF h = pg_catalog.repeat('0', 32) THEN
    RETURN NULL;
  END IF;
  LOOP
    c := pg_catalog.strpos('0123456789abcdef', pg_catalog.substr(h, i, 1)) - 1;
    IF c > 0 THEN
      RETURN pg_catalog.overlay(h, pg_catalog.substr('0123456789abcdef', c, 1), i, 1)::uuid;
    END IF;
    h := pg_catalog.overlay(h, 'f', i, 1);
    i := i - 1;
  END LOOP;
END;
$f$;

-- Les minutes de semaine du moteur (private.moteur_plat : quatre references par jour, dans l'ordre des jours) decalees de
-- la minute de chaque jour, modulo une semaine. Sans minute, le tableau rendu est le meme (memes jetons qu'avant).
CREATE FUNCTION private.cy_decaler(p_m integer[], p_minutes integer[])
RETURNS integer[]
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $f$
  SELECT CASE WHEN p_m IS NULL OR private.cy_minutes_nulles(p_minutes) THEN p_m
    ELSE ARRAY(SELECT (((p_m[i] + coalesce(p_minutes[(i - 1) / 4 + 1], 0)) % 10080) + 10080) % 10080
                 FROM pg_catalog.generate_subscripts(p_m, 1) i ORDER BY i) END;
$f$;

-- Le creneau a l'heure de Paris, avec la minute de chaque jour (la forme a trois arguments reste celle de CY-S1).
CREATE FUNCTION private.cy_creneau_paris(p_jours integer[], p_heures integer[], p_minutes integer[], p_fuseau text)
RETURNS jsonb
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $f$
  SELECT CASE WHEN private.moteur_fuseau_valide(p_fuseau) IS NULL THEN NULL ELSE coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'jour', extract(isodow FROM z.t)::integer, 'heure', extract(hour FROM z.t)::integer,
             'minute', extract(minute FROM z.t)::integer)
           ORDER BY extract(isodow FROM z.t), extract(hour FROM z.t), extract(minute FROM z.t))
      FROM (SELECT ((((pg_catalog.date_trunc('week', pg_catalog.now() AT TIME ZONE p_fuseau))::date + (p_jours[i] - 1))
                      + pg_catalog.make_interval(hours => p_heures[i], mins => coalesce(p_minutes[i], 0)))
                     AT TIME ZONE p_fuseau) AT TIME ZONE 'Europe/Paris' AS t
              FROM pg_catalog.generate_subscripts(p_jours, 1) i) z), '[]'::jsonb) END;
$f$;

-- Une notification regroupee par membre de la direction et par evenement. Tant qu'elle n'est ni lue, ni ecartee, ni
-- traitee, elle est mise a jour (nombre, compteurs, derniere demande, remontee en tete) ; sinon une nouvelle est posee.
--   p_ajouts : compteurs a augmenter (ex. {"acceptees": 1}) ; nb augmente de 1, sauf si p_fixes donne nb ;
--   p_fixes  : valeurs posees telles quelles (ex. {"nb": 5, "heures": 48}).
-- demande_id n'est rempli que pour une notification d'une seule demande (nb = 1) : une notification regroupee ouvre la
-- page des demandes, jamais une demande au hasard.
CREATE FUNCTION private.cy_notifier_groupe(p_evenement text, p_demande uuid, p_ajouts jsonb, p_fixes jsonb)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $f$
DECLARE
  v_p uuid;
  v_id uuid;
  v_avant jsonb;
  v_params jsonb;
  v_cle text;
  v_val jsonb;
  v_nb integer;
  v_n integer := 0;
BEGIN
  IF p_evenement IS NULL OR p_evenement NOT LIKE 'creneaux\_%' THEN
    RAISE EXCEPTION 'CY-S2 : evenement regroupe inconnu %', p_evenement USING ERRCODE = '22023';
  END IF;
  FOR v_p IN SELECT d FROM private.cy_direction() d LOOP
    PERFORM pg_catalog.pg_advisory_xact_lock(
      pg_catalog.hashtextextended('cy_groupe:' || p_evenement || ':' || v_p::text, 0));
    v_id := NULL;
    v_avant := NULL;
    SELECT n.id, n.params INTO v_id, v_avant
      FROM public.notifications n
     WHERE n.destinataire = v_p AND n.evenement = p_evenement AND n.params ? 'groupe'
       AND n.lu_le IS NULL AND n.ecartee_le IS NULL AND n.geste_fait_le IS NULL
     ORDER BY n.cree_le DESC, n.id DESC LIMIT 1;
    v_params := coalesce(v_avant, '{}'::jsonb);
    FOR v_cle, v_val IN SELECT e.key, e.value FROM pg_catalog.jsonb_each(coalesce(p_ajouts, '{}'::jsonb)) e LOOP
      v_params := v_params || pg_catalog.jsonb_build_object(v_cle,
                    coalesce((v_params ->> v_cle)::integer, 0) + coalesce((v_val #>> '{}')::integer, 0));
    END LOOP;
    IF coalesce(p_fixes, '{}'::jsonb) ? 'nb' THEN
      v_nb := (p_fixes ->> 'nb')::integer;
    ELSE
      v_nb := coalesce((v_avant ->> 'nb')::integer, 0) + 1;
    END IF;
    v_params := v_params || coalesce(p_fixes, '{}'::jsonb) || pg_catalog.jsonb_build_object(
                  'groupe', true, 'nb', v_nb,
                  'demande_id', CASE WHEN v_nb = 1 THEN p_demande END,
                  'derniere_id', p_demande, 'derniere_le', private.cy_iso(pg_catalog.now()),
                  'depuis', coalesce(v_avant ->> 'depuis', private.cy_iso(pg_catalog.now())),
                  'portee', 'direction');
    IF v_id IS NOT NULL THEN
      UPDATE public.notifications n SET params = v_params, cree_le = pg_catalog.now() WHERE n.id = v_id;
      v_n := v_n + 1;
    ELSE
      v_n := v_n + private.push1_ajouter(v_p, p_evenement, v_params, '/admin/operations/demandes-creneaux',
               'cy_groupe:' || p_evenement || ':' || pg_catalog.gen_random_uuid()::text);
    END IF;
  END LOOP;
  RETURN v_n;
END;
$f$;

-- ---------------------------------------------------------------------------
-- 4. Droits et postflight
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.cy_minutes_nulles(integer[])'::pg_catalog.regprocedure,
    'private.cy_uuid_precedent(uuid)'::pg_catalog.regprocedure,
    'private.cy_decaler(integer[],integer[])'::pg_catalog.regprocedure,
    'private.cy_creneau_paris(integer[],integer[],integer[],text)'::pg_catalog.regprocedure,
    'private.cy_notifier_groupe(text,uuid,jsonb,jsonb)'::pg_catalog.regprocedure
  ] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
    FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
      END IF;
    END LOOP;
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f,
      'CY-S2: guard_type=PRIVATE_HELPER; owner=postgres; search_path=""; aucun droit pour les roles de l''API; date=2026-12-03.');
  END LOOP;
END
$droits$;

DO $postflight$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.demandes_horaires_famille'::pg_catalog.regclass AND c.conname = 'cy_minutes_locales'
                    AND c.convalidated) THEN
    RAISE EXCEPTION 'CY-S2 : la contrainte cy_minutes_locales manque';
  END IF;
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c WHERE c.oid = 'private.cy_attentes_signalees'::pg_catalog.regclass) THEN
    RAISE EXCEPTION 'CY-S2 : RLS inactive sur private.cy_attentes_signalees';
  END IF;
  FOREACH v_f IN ARRAY ARRAY[
    'private.cy_minutes_nulles(integer[])'::pg_catalog.regprocedure,
    'private.cy_uuid_precedent(uuid)'::pg_catalog.regprocedure,
    'private.cy_decaler(integer[],integer[])'::pg_catalog.regprocedure,
    'private.cy_creneau_paris(integer[],integer[],integer[],text)'::pg_catalog.regprocedure,
    'private.cy_notifier_groupe(text,uuid,jsonb,jsonb)'::pg_catalog.regprocedure
  ] LOOP
    IF NOT coalesce((SELECT p.proconfig @> ARRAY['search_path=""'] AND p.proowner = 'postgres'::pg_catalog.regrole
                       FROM pg_catalog.pg_proc p WHERE p.oid = v_f), false) THEN
      RAISE EXCEPTION 'CY-S2 : % doit appartenir a postgres avec search_path vide', v_f;
    END IF;
    FOREACH v_role IN ARRAY ARRAY['public', 'anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      IF (v_role = 'public' OR EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role))
         AND pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
        RAISE EXCEPTION 'CY-S2 : % peut executer %', v_role, v_f;
      END IF;
    END LOOP;
  END LOOP;
  -- Sans minute, le decalage rend le meme tableau : aucun jeton de la vitrine ne change.
  IF private.cy_decaler(ARRAY[10, 20, 30, 40], NULL) <> ARRAY[10, 20, 30, 40]
     OR private.cy_decaler(ARRAY[10, 20, 30, 40], ARRAY[0]) <> ARRAY[10, 20, 30, 40]
     OR private.cy_decaler(ARRAY[10080 - 10, 20, 30, 40, 1, 2, 3, 4], ARRAY[30, 15]) <> ARRAY[20, 50, 60, 70, 16, 17, 18, 19] THEN
    RAISE EXCEPTION 'CY-S2 : private.cy_decaler ne rend pas les minutes attendues';
  END IF;
  IF private.cy_uuid_precedent('00000000-0000-0000-0000-000000000000') IS NOT NULL
     OR private.cy_uuid_precedent('a0000000-0000-0000-0000-000000000000') <> '9fffffff-ffff-ffff-ffff-ffffffffffff'
     OR private.cy_uuid_precedent('12345678-9abc-def0-1234-56789abcdef1') <> '12345678-9abc-def0-1234-56789abcdef0'
     OR private.cy_uuid_precedent('00000000-0000-0000-0000-000000000100') <> '00000000-0000-0000-0000-0000000000ff' THEN
    RAISE EXCEPTION 'CY-S2 : private.cy_uuid_precedent ne rend pas l''identifiant attendu';
  END IF;
END
$postflight$;
