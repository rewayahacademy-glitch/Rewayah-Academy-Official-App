-- PAIE-SUITE, volet 1 (11/12/2026) : la correction des seances de decembre 2026 deja payees sous
-- l'ancienne regle. Suite de GUIDE-PRIME (#876, 20261211210000) : le guide de l'enseignant prime (directeur,
-- 11/12/2026), sa paie (45 % enfant, 47 % adulte, eleve absent paye a moitie : politique `v2.3.0`) vaut des
-- le 01/12/2026 (`private.pai_politique_au`). Les seances de decembre ecrites AVANT l'installation de
-- GUIDE-PRIME ont ete payees sous `v2.2.0` (1,99 $ enfant, absent 0) ; GUIDE-PRIME les a comptees sans les
-- toucher. Ce fichier les corrige, en ajout seul.
--
-- CE QUE FAIT CE FICHIER
--   1. Une table `public.paie_corrections_seance` : une ligne par seance corrigee (cle : la seance, donc une
--      correction au plus par seance), l'enseignant effectif, l'ancienne et la nouvelle version, l'ancien et
--      le nouveau montant, l'ecart, le motif « correction : guide en vigueur au 01/12/2026 ». Ajout seul :
--      un declencheur refuse toute modification, aucun droit client.
--   2. `private.pai_corriger_politique_paie(depuis)` : pour chaque seance close d'une Classe, depuis ce jour
--      (jour comptable de son debut, comme `public.remuneration_due_seance`), dont la version qui l'a payee
--      n'est pas celle que `private.pai_politique_au` donne pour ce jour :
--        * la seance a deja son montant (`remuneration_due`) : le nouveau montant est celui de
--          `private.pai_due_seance` sous la bonne version, calcule dans un sous-bloc annule (aucune ecriture
--          de ce calcul ne reste) ; si l'ecart n'est pas nul, une ecriture d'ecart dans la tresorerie
--          (`source_type` 'correction', regle 'remuneration_correction', la seance en `source_id`, les memes
--          coffres que la paie : `paie_a_decaisser` et `fonds_clients_engages`, sens selon le signe, date de
--          la paie d'origine pour rester dans le mois), la ligne de correction, et les motifs de la nouvelle
--          regle (`paie_seances_motifs`, `paie_seance_eleves`, absents jusque-la : `v2.2.0` n'en ecrivait
--          pas) dont les parts somment au nouveau montant ;
--        * la seance n'a aucun montant ecrit (l'ancienne regle donnait 0 : classe sans present), aucun motif
--          et aucune reprise ouverte : la paie de la seance est ecrite maintenant par le chemin ordinaire
--          (`public.remuneration_due_seance`, qui lit la politique de la paie) ; si elle n'est pas nulle (un
--          absent dont le mois est paye compte pour moitie), une ligne de correction la signale (ancien 0).
--      Rejouable sans doublon : la cle de la table, la cle unique de `tresorerie_mouvements`
--      (source_type, source_id, regle, coffre, sens), et une seance deja corrigee n'est plus relue. Jamais
--      une ecriture existante modifiee ni retiree. Les seances d'avant `depuis` ne sont jamais lues.
--   3. Les lectures de la paie ajoutent l'ecart au montant ecrit (`private.pai_correction_ecart`) :
--      `private.pai_releve_seances` (releve de la direction, donc `releve_paie_mensuel`,
--      `releve_paie_seances`, et les motifs), `private.bf1_prestations` (totaux de l'enseignant),
--      `public.mes_revenus_enseignant` (montant par seance), `private.pai_minutes_payees` (garde de
--      coherence). Le motif de la correction s'ajoute (champ `correction`, regle B6 : un ancien client
--      l'ignore) a chaque seance de `public.mes_revenus_enseignant`, `public.mes_motifs_paie_enseignant`
--      (enseignant) et `public.releve_paie_seances` (direction).
--   4. Correctif de GUIDE-PRIME : `public.mes_durees_payees_enseignant` lisait encore la politique
--      commerciale (`v2.2.0` en decembre) : la duree payee de toute seance de decembre ecrite sous `v2.3.0`
--      sortait nulle (garde de coherence). Elle lit la politique de la paie.
--   5. La correction est lancee une fois, depuis le 01/12/2026 ; un NOTICE dit le nombre de corrections.
--
-- CE QUE CE FICHIER NE FAIT PAS (a dire tel quel)
--   * aucune ligne existante n'est modifiee ni retiree, aucune version publiee n'est touchee ;
--   * un montant decide par la direction (reprise tranchee) ne change pas (ecart nul, rien n'est ecrit) ;
--   * une seance dont le nouveau calcul n'aboutit pas (duree, regle, taux de change) n'est pas corrigee :
--     un NOTICE les compte, la direction les reprend a la main.
--
-- Fichier SANS mot d'effacement (B5), sans BEGIN ni COMMIT de premier niveau, rejouable. N'installe rien
-- tout seul : le pilote l'installe. Scenario : supabase/tests/scenarios_paie_suite.sql.
-- PREREQUIS : 20261211143000 (PAIE-45-47) et 20261211210000 (GUIDE-PRIME) installees.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.pai_politique_au(date)',
    'private.fac_politique_au(date)',
    'private.pai_due_seance(uuid,public.politiques_commerciales)',
    'private.pai_poids_eleves(uuid,public.politique_regles_paie)',
    'private.pai_preuve_classe_vide(uuid,public.politique_regles_paie,numeric)',
    'private.pai_releve_seances(timestamptz,timestamptz)',
    'private.bf1_prestations(uuid,timestamptz,timestamptz)',
    'private.pai_minutes_payees(uuid,public.politiques_commerciales)',
    'private.c29_enseignant_effectif_session(uuid)',
    'private.bf1_fuseau_comptable()',
    'private.bf1_montant(bigint,text)',
    'public.remuneration_due_seance(uuid)',
    'public.mes_revenus_enseignant(date)',
    'public.mes_motifs_paie_enseignant(date,uuid)',
    'public.mes_durees_payees_enseignant(date,uuid)',
    'public.releve_paie_seances(date,uuid)',
    'public.x217_montant_ref(bigint,text,timestamptz)'] LOOP
    IF pg_catalog.to_regprocedure(v_f) IS NULL THEN
      RAISE EXCEPTION 'PAIE-SUITE : % absente, installer d''abord PAIE-45-47 et GUIDE-PRIME', v_f;
    END IF;
  END LOOP;
  IF pg_catalog.to_regclass('public.politique_paie_effet') IS NULL
     OR pg_catalog.to_regclass('public.paie_seances_motifs') IS NULL THEN
    RAISE EXCEPTION 'PAIE-SUITE : tables de GUIDE-PRIME ou de PAIE-45-47 absentes';
  END IF;
END;
$preflight$;

-- Outil de la migration (detruit avec la session) : comme GUIDE-PRIME, remplace toutes les occurrences de
-- [p_ancre] par [p_neuf] dans la definition actuelle ; au moins [p_min] occurrences, sauf si [p_neuf] y est
-- deja (rejeu). Rafraichit l'empreinte F86 du commentaire.
CREATE OR REPLACE FUNCTION pg_temp.ps_remplacer(p_fonction regprocedure, p_ancre text, p_neuf text, p_min integer)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_fonction);
  v_n integer;
  v_com text;
BEGIN
  IF pg_catalog.strpos(v_def, p_neuf) > 0 THEN
    RETURN;
  END IF;
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, p_ancre, '')))
         / pg_catalog.length(p_ancre);
  IF v_n < p_min THEN
    RAISE EXCEPTION 'PAIE-SUITE : ancre trouvee % fois dans % (au moins % attendue) : %',
      v_n, p_fonction, p_min, pg_catalog.left(p_ancre, 120);
  END IF;
  EXECUTE pg_catalog.replace(v_def, p_ancre, p_neuf);
  v_com := pg_catalog.obj_description(p_fonction, 'pg_proc');
  IF v_com LIKE '%md5_functiondef=%' THEN
    v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p_fonction)));
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', p_fonction, v_com);
  END IF;
END;
$$;

-- ---------------------------------------------------------------------------
-- 1. La table des corrections
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.paie_corrections_seance (
  session_id uuid PRIMARY KEY,
  enseignant_id uuid NOT NULL,
  nature text NOT NULL CHECK (nature IN ('ecart', 'premiere_ecriture')),
  politique_ancienne text NOT NULL,
  politique_nouvelle text NOT NULL,
  montant_ancien_minor bigint NOT NULL CHECK (montant_ancien_minor >= 0),
  montant_nouveau_minor bigint NOT NULL CHECK (montant_nouveau_minor >= 0),
  ecart_minor bigint NOT NULL CHECK (ecart_minor <> 0),
  devise text NOT NULL CHECK (devise ~ '^[A-Z]{3}$'),
  motif text NOT NULL CHECK (pg_catalog.length(pg_catalog.btrim(motif)) BETWEEN 1 AND 200),
  transfert_id uuid,
  ecrit_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  CHECK (ecart_minor = montant_nouveau_minor - montant_ancien_minor),
  CHECK (politique_ancienne <> politique_nouvelle),
  CHECK ((nature = 'ecart') = (transfert_id IS NOT NULL)),
  CHECK (nature <> 'premiere_ecriture' OR montant_ancien_minor = 0)
);
COMMENT ON TABLE public.paie_corrections_seance IS
  'PAIE-SUITE (11/12/2026) : une seance payee sous une autre version que celle de private.pai_politique_au pour son jour, corrigee : ancien et nouveau montant, ecart, motif. nature ''ecart'' : une ecriture d''ecart dans tresorerie_mouvements (source_type correction, regle remuneration_correction, transfert_id) ; ''premiere_ecriture'' : la paie, nulle sous l''ancienne regle, ecrite par le chemin ordinaire. Ajout seul, une ligne par seance. Aucune policy : lue par les fonctions du serveur.';
ALTER TABLE public.paie_corrections_seance ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.paie_corrections_seance FROM PUBLIC, anon, authenticated, service_role;
DO $agent_ro$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    EXECUTE 'REVOKE ALL ON public.paie_corrections_seance FROM agent_ro';
  END IF;
END;
$agent_ro$;

CREATE OR REPLACE FUNCTION private.pai_correction_immuable()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $function$
BEGIN
  RAISE EXCEPTION 'une correction de paie ne se modifie pas' USING ERRCODE = 'insufficient_privilege';
END;
$function$;
ALTER FUNCTION private.pai_correction_immuable() OWNER TO postgres;
REVOKE ALL ON FUNCTION private.pai_correction_immuable() FROM PUBLIC, anon, authenticated, service_role;

DO $declencheur$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgname = 'paie_corrections_seance_immuable'
                    AND t.tgrelid = 'public.paie_corrections_seance'::pg_catalog.regclass) THEN
    CREATE TRIGGER paie_corrections_seance_immuable
      BEFORE UPDATE ON public.paie_corrections_seance
      FOR EACH ROW EXECUTE FUNCTION private.pai_correction_immuable();
  END IF;
END;
$declencheur$;

-- ---------------------------------------------------------------------------
-- 2. Lire une correction
-- ---------------------------------------------------------------------------
-- L'ecart signe d'une seance, lu dans la tresorerie (la source de l'argent) : 0 sans correction.
CREATE OR REPLACE FUNCTION private.pai_correction_ecart(p_seance uuid)
RETURNS bigint
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(sum(CASE m.sens WHEN 'entree' THEN m.montant_minor ELSE -m.montant_minor END), 0)::bigint
    FROM public.tresorerie_mouvements m
   WHERE m.source_type = 'correction' AND m.source_id = p_seance::text
     AND m.regle = 'remuneration_correction' AND m.coffre = 'paie_a_decaisser';
$function$;

-- Le motif d'une correction, pour l'ecran : null sans correction.
CREATE OR REPLACE FUNCTION private.pai_correction_json(p_seance uuid, p_devise text)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
           'motif', k.motif,
           'nature', k.nature,
           'politiqueAncienne', k.politique_ancienne,
           'politiqueNouvelle', k.politique_nouvelle,
           'ancien', private.bf1_montant(k.montant_ancien_minor, coalesce(p_devise, k.devise)),
           'nouveau', private.bf1_montant(k.montant_nouveau_minor, coalesce(p_devise, k.devise)),
           'ecart', private.bf1_montant(k.ecart_minor, coalesce(p_devise, k.devise)),
           'ecritLe', k.ecrit_le)
    FROM public.paie_corrections_seance k
   WHERE k.session_id = p_seance;
$function$;

-- ---------------------------------------------------------------------------
-- 3. Corriger
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.pai_corriger_politique_paie(p_depuis date)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  c_motif constant text := 'correction : guide en vigueur au 01/12/2026';
  v_zone text := private.bf1_fuseau_comptable();
  r record;
  v_nouvelle public.politiques_commerciales;
  v_ancienne text;
  v_regle public.politique_regles_paie;
  v_m public.tresorerie_mouvements;
  v_nouveau bigint;
  v_ecart bigint;
  v_ref bigint;
  v_transfert uuid;
  v_ens uuid;
  v_n integer := 0;
  v_echecs integer := 0;
  -- motifs (meme classement que private.pai_due_seance)
  v_debut timestamptz;
  v_fin timestamptz;
  v_decide boolean;
  v_tenues numeric;
  v_nb_presents integer;
  v_poids_brut integer;
  v_poids integer;
  v_motif text;
  v_preuve boolean;
  v_min_preuve integer;
BEGIN
  IF p_depuis IS NULL THEN
    RAISE EXCEPTION 'PAIE-SUITE : date de depart requise' USING ERRCODE = '22023';
  END IF;
  FOR r IN
    SELECT s.id, (coalesce(s.finance_started_at, s.started_at) AT TIME ZONE v_zone)::date AS jour
      FROM public.sessions s
     WHERE s.groupe_id IS NOT NULL AND s.deleted_at IS NULL
       AND s.status IN ('ended', 'tech_failure')
       AND (coalesce(s.finance_started_at, s.started_at) AT TIME ZONE v_zone)::date >= p_depuis
       AND NOT EXISTS (SELECT 1 FROM public.paie_corrections_seance k WHERE k.session_id = s.id)
     ORDER BY coalesce(s.finance_started_at, s.started_at), s.id
  LOOP
    v_nouvelle := private.pai_politique_au(r.jour);
    IF v_nouvelle.version IS NULL
       OR (v_nouvelle.taux_eleve_heure_enfant_mineur IS NULL AND v_nouvelle.taux_eleve_heure_adulte_mineur IS NULL) THEN
      CONTINUE;
    END IF;
    -- La version qui a paye : celle des motifs quand ils existent (seules les versions a reglages en
    -- ecrivent) ; sinon la politique commerciale du jour, celle que lisait la paie avant GUIDE-PRIME.
    SELECT x.politique_version INTO v_ancienne FROM public.paie_seances_motifs x WHERE x.session_id = r.id;
    IF NOT FOUND THEN
      v_ancienne := (private.fac_politique_au(r.jour)).version;
    END IF;
    IF v_ancienne IS NULL OR v_ancienne = v_nouvelle.version THEN
      CONTINUE;
    END IF;
    v_ens := coalesce(private.c29_enseignant_effectif_session(r.id),
                      (SELECT s.teacher_id FROM public.sessions s WHERE s.id = r.id));

    SELECT m.* INTO v_m FROM public.tresorerie_mouvements m
     WHERE m.source_type = 'prestation' AND m.source_id = r.id::text
       AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree';

    IF v_m.id IS NULL THEN
      -- Rien d'ecrit : seulement une seance sans motif ni reprise ouverte (l'ancienne regle donnait 0).
      IF EXISTS (SELECT 1 FROM public.paie_seances_motifs x WHERE x.session_id = r.id)
         OR EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre a
                     WHERE a.source_type = 'prestation' AND a.source_id = r.id::text AND a.traite_le IS NULL) THEN
        CONTINUE;
      END IF;
      v_nouveau := NULL;
      BEGIN
        v_nouveau := public.remuneration_due_seance(r.id);
        IF v_nouveau IS NULL THEN
          -- Le calcul n'aboutit pas : rien ne reste (ni file de reprise, ni motif).
          RAISE EXCEPTION USING ERRCODE = 'RWPS1';
        END IF;
      EXCEPTION
        WHEN SQLSTATE 'RWPS1' THEN
          v_echecs := v_echecs + 1;
          CONTINUE;
        WHEN OTHERS THEN
          v_echecs := v_echecs + 1;
          RAISE NOTICE 'PAIE-SUITE : seance % non corrigee (%)', r.id, SQLERRM;
          CONTINUE;
      END;
      IF v_nouveau > 0 THEN
        INSERT INTO public.paie_corrections_seance
          (session_id, enseignant_id, nature, politique_ancienne, politique_nouvelle,
           montant_ancien_minor, montant_nouveau_minor, ecart_minor, devise, motif)
        VALUES (r.id, v_ens, 'premiere_ecriture', v_ancienne, v_nouvelle.version,
                0, v_nouveau, v_nouveau, v_nouvelle.devise, c_motif)
        ON CONFLICT (session_id) DO NOTHING;
        IF FOUND THEN
          v_n := v_n + 1;
        END IF;
      END IF;
      CONTINUE;
    END IF;

    -- Deja ecrit : le nouveau montant, calcule puis annule (pai_due_seance ne reecrit rien d'une seance
    -- payee, mais une file de reprise ne doit pas naitre d'une simple relecture).
    v_nouveau := NULL;
    BEGIN
      v_nouveau := private.pai_due_seance(r.id, v_nouvelle);
      RAISE EXCEPTION USING ERRCODE = 'RWPS2';
    EXCEPTION
      WHEN SQLSTATE 'RWPS2' THEN
        NULL;
      WHEN OTHERS THEN
        v_nouveau := NULL;
        RAISE NOTICE 'PAIE-SUITE : seance % non corrigee (%)', r.id, SQLERRM;
    END;
    IF v_nouveau IS NULL OR v_m.devise IS DISTINCT FROM v_nouvelle.devise THEN
      v_echecs := v_echecs + 1;
      CONTINUE;
    END IF;
    v_ecart := v_nouveau - v_m.montant_minor;
    IF v_ecart = 0 THEN
      CONTINUE;
    END IF;
    v_ref := public.x217_montant_ref(abs(v_ecart), v_m.devise, v_m.survenu_le);
    IF v_ref IS NULL OR v_ref <= 0 THEN
      v_echecs := v_echecs + 1;
      CONTINUE;
    END IF;
    v_transfert := pg_catalog.gen_random_uuid();

    INSERT INTO public.paie_corrections_seance
      (session_id, enseignant_id, nature, politique_ancienne, politique_nouvelle,
       montant_ancien_minor, montant_nouveau_minor, ecart_minor, devise, motif, transfert_id)
    VALUES (r.id, v_ens, 'ecart', v_ancienne, v_nouvelle.version,
            v_m.montant_minor, v_nouveau, v_ecart, v_m.devise, c_motif, v_transfert)
    ON CONFLICT (session_id) DO NOTHING;
    IF NOT FOUND THEN
      CONTINUE;
    END IF;
    INSERT INTO public.tresorerie_mouvements (coffre, sens, montant_minor, devise, montant_ref_minor, devise_ref,
        survenu_le, transfert_id, source_type, regle, source_id, motif, note)
    VALUES (CASE WHEN v_ecart > 0 THEN 'fonds_clients_engages' ELSE 'paie_a_decaisser' END, 'sortie',
            abs(v_ecart), v_m.devise, v_ref, 'USD', v_m.survenu_le, v_transfert,
            'correction', 'remuneration_correction', r.id::text, c_motif,
            pg_catalog.format('%s -> %s ; %s -> %s', v_ancienne, v_nouvelle.version, v_m.montant_minor, v_nouveau)),
           (CASE WHEN v_ecart > 0 THEN 'paie_a_decaisser' ELSE 'fonds_clients_engages' END, 'entree',
            abs(v_ecart), v_m.devise, v_ref, 'USD', v_m.survenu_le, v_transfert,
            'correction', 'remuneration_correction', r.id::text, c_motif,
            pg_catalog.format('%s -> %s ; %s -> %s', v_ancienne, v_nouvelle.version, v_m.montant_minor, v_nouveau))
    ON CONFLICT (source_type, source_id, regle, coffre, sens) DO NOTHING;
    v_n := v_n + 1;

    -- Les motifs de la nouvelle regle, quand elle en porte et que la seance n'en a pas.
    SELECT g.* INTO v_regle FROM public.politique_regles_paie g WHERE g.politique_version = v_nouvelle.version;
    IF v_regle.politique_version IS NULL
       OR EXISTS (SELECT 1 FROM public.paie_seances_motifs x WHERE x.session_id = r.id) THEN
      CONTINUE;
    END IF;
    v_debut := NULL;
    v_fin := NULL;
    v_motif := NULL;
    v_min_preuve := NULL;
    SELECT q.decision_debut, q.decision_fin INTO v_debut, v_fin
      FROM public.tresorerie_a_reprendre q
     WHERE q.source_type = 'prestation' AND q.source_id = r.id::text
       AND q.raison = 'duree_indeterminee' AND q.traite_le IS NULL
       AND (q.decision_debut IS NOT NULL OR q.decision_montant_minor IS NOT NULL)
     ORDER BY q.id DESC LIMIT 1;
    v_decide := v_debut IS NOT NULL;
    v_tenues := CASE WHEN v_decide AND v_fin > v_debut THEN extract(epoch FROM (v_fin - v_debut)) / 60 END;
    SELECT count(*) FILTER (WHERE w.poids_pour_mille = 1000)::integer,
           coalesce(sum(w.poids_pour_mille), 0)::integer
      INTO v_nb_presents, v_poids_brut
      FROM private.pai_poids_eleves(r.id, v_regle) w;
    v_poids := v_poids_brut;
    IF v_nb_presents > 0 THEN
      v_motif := 'normale';
    ELSIF v_poids_brut = 0 THEN
      v_motif := 'classe_absente_aucun_eleve_a_jour';
    ELSE
      SELECT x.preuve, x.enseignant_minutes INTO v_preuve, v_min_preuve
        FROM private.pai_preuve_classe_vide(r.id, v_regle, v_tenues) x;
      IF coalesce(v_preuve, false) THEN
        v_motif := 'classe_absente_comptee';
      ELSE
        v_motif := 'classe_absente_sans_preuve';
        v_poids := 0;
      END IF;
    END IF;
    INSERT INTO public.paie_seances_motifs (session_id, politique_version, motif, enseignant_minutes)
    VALUES (r.id, v_nouvelle.version, v_motif, v_min_preuve)
    ON CONFLICT (session_id) DO NOTHING;
    INSERT INTO public.paie_seance_eleves
      (session_id, profile_id, motif, minutes, mois_paye, poids_pour_mille, part_mineur)
    SELECT r.id, y.profile_id, y.motif, y.minutes, y.mois_paye, y.poids,
           y.base + CASE WHEN y.rang <= (v_nouveau - pg_catalog.sum(y.base) OVER ()) THEN 1 ELSE 0 END
      FROM (
        SELECT z.profile_id, z.motif, z.minutes, z.mois_paye, z.poids,
               CASE WHEN v_poids = 0 THEN 0::bigint
                    ELSE pg_catalog.floor(v_nouveau::numeric * z.poids / v_poids)::bigint END AS base,
               pg_catalog.row_number() OVER (ORDER BY z.poids DESC, z.profile_id) AS rang
          FROM (
            SELECT w.profile_id, w.motif, w.minutes, w.mois_paye,
                   CASE WHEN v_poids = 0 THEN 0 ELSE w.poids_pour_mille END AS poids
              FROM private.pai_poids_eleves(r.id, v_regle) w) z) y
    ON CONFLICT (session_id, profile_id) DO NOTHING;
  END LOOP;
  IF v_echecs > 0 THEN
    RAISE NOTICE 'PAIE-SUITE : % seance(s) depuis le % sans nouveau montant calculable (laissees a la direction)',
      v_echecs, p_depuis;
  END IF;
  RETURN v_n;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 4. Droits des fonctions nouvelles
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_oid pg_catalog.regprocedure;
BEGIN
  FOREACH v_oid IN ARRAY ARRAY[
    'private.pai_correction_ecart(uuid)'::pg_catalog.regprocedure,
    'private.pai_correction_json(uuid,text)'::pg_catalog.regprocedure,
    'private.pai_corriger_politique_paie(date)'::pg_catalog.regprocedure] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_oid);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_oid);
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM agent_ro', v_oid);
    END IF;
  END LOOP;
END;
$droits$;
COMMENT ON FUNCTION private.pai_correction_ecart(uuid) IS
  'PAIE-SUITE : ecart signe des corrections de paie d''une seance (tresorerie_mouvements, source_type correction, regle remuneration_correction, coffre paie_a_decaisser) ; 0 sans correction. Privee.';
COMMENT ON FUNCTION private.pai_correction_json(uuid, text) IS
  'PAIE-SUITE : le motif d''une correction de paie (motif, versions, ancien, nouveau, ecart), pour les lectures de l''enseignant et de la direction ; null sans correction. Privee.';
COMMENT ON FUNCTION private.pai_corriger_politique_paie(date) IS
  'PAIE-SUITE : corrige, en ajout seul, les seances depuis [p_depuis] payees sous une autre version que private.pai_politique_au : ecriture d''ecart (deja payees) ou premiere ecriture par le chemin ordinaire (rien d''ecrit, aucun motif ni reprise) ; une ligne de paie_corrections_seance par seance ; rejouable. Rend le nombre de corrections creees. Privee.';

-- ---------------------------------------------------------------------------
-- 5. Les lectures ajoutent l'ecart et disent le motif
-- ---------------------------------------------------------------------------
SELECT pg_temp.ps_remplacer('private.pai_releve_seances(timestamptz,timestamptz)'::regprocedure,
  'ELSE m.montant_minor END',
  'ELSE m.montant_minor + private.pai_correction_ecart(s.id) END', 1);
SELECT pg_temp.ps_remplacer('private.bf1_prestations(uuid,timestamptz,timestamptz)'::regprocedure,
  'm.montant_minor, m.devise',
  'm.montant_minor + private.pai_correction_ecart(s.id), m.devise', 1);
SELECT pg_temp.ps_remplacer('public.mes_revenus_enseignant(date)'::regprocedure,
  'm.montant_minor AS montant,',
  'm.montant_minor + private.pai_correction_ecart(r.seance) AS montant,', 1);
SELECT pg_temp.ps_remplacer('public.mes_revenus_enseignant(date)'::regprocedure,
  $a$'attente', s.attente,$a$,
  $b$'attente', s.attente,
           'correction', private.pai_correction_json(s.seance, v_devise),$b$, 1);
SELECT pg_temp.ps_remplacer('private.pai_minutes_payees(uuid,public.politiques_commerciales)'::regprocedure,
  'IS DISTINCT FROM coalesce(v_ecrit, 0) THEN',
  'IS DISTINCT FROM coalesce(v_ecrit, 0) + private.pai_correction_ecart(p_seance) THEN', 1);
SELECT pg_temp.ps_remplacer('public.mes_motifs_paie_enseignant(date,uuid)'::regprocedure,
  $a$'enseignantMinutes', m.enseignant_minutes,$a$,
  $b$'enseignantMinutes', m.enseignant_minutes,
           'correction', private.pai_correction_json(r.seance, v_pol.devise),$b$, 1);
SELECT pg_temp.ps_remplacer('public.releve_paie_seances(date,uuid)'::regprocedure,
  $a$'enAttente', r.en_attente)$a$,
  $b$'enAttente', r.en_attente,
           'correction', private.pai_correction_json(r.seance, v_devise))$b$, 1);
-- Correctif de GUIDE-PRIME : la duree payee lit la politique de la paie.
SELECT pg_temp.ps_remplacer('public.mes_durees_payees_enseignant(date,uuid)'::regprocedure,
  'private.fac_politique_au(', 'private.pai_politique_au(', 1);

-- ---------------------------------------------------------------------------
-- 6. La correction, une fois, depuis le 01/12/2026
-- ---------------------------------------------------------------------------
DO $correction$
DECLARE
  v_n integer;
BEGIN
  v_n := private.pai_corriger_politique_paie(DATE '2026-12-01');
  RAISE NOTICE 'PAIE-SUITE : % correction(s) de paie creee(s) (seances depuis le 01/12/2026 payees sous l''ancienne regle) ; % au total', v_n,
    (SELECT count(*) FROM public.paie_corrections_seance);
END;
$correction$;

-- ---------------------------------------------------------------------------
-- 7. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.pai_releve_seances(timestamptz,timestamptz)',
    'private.bf1_prestations(uuid,timestamptz,timestamptz)',
    'public.mes_revenus_enseignant(date)',
    'private.pai_minutes_payees(uuid,public.politiques_commerciales)'] LOOP
    IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_f::pg_catalog.regprocedure), 'private.pai_correction_ecart(') = 0 THEN
      RAISE EXCEPTION 'PAIE-SUITE postflight : % n''ajoute pas l''ecart', v_f;
    END IF;
  END LOOP;
  FOREACH v_f IN ARRAY ARRAY[
    'public.mes_revenus_enseignant(date)',
    'public.mes_motifs_paie_enseignant(date,uuid)',
    'public.releve_paie_seances(date,uuid)'] LOOP
    IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_f::pg_catalog.regprocedure), 'private.pai_correction_json(') = 0 THEN
      RAISE EXCEPTION 'PAIE-SUITE postflight : % ne dit pas la correction', v_f;
    END IF;
  END LOOP;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.mes_durees_payees_enseignant(date,uuid)'::pg_catalog.regprocedure),
                       'private.fac_politique_au(') > 0 THEN
    RAISE EXCEPTION 'PAIE-SUITE postflight : la duree payee lit encore la politique commerciale';
  END IF;
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c
           WHERE c.oid = 'public.paie_corrections_seance'::pg_catalog.regclass) THEN
    RAISE EXCEPTION 'PAIE-SUITE postflight : paie_corrections_seance sans RLS';
  END IF;
  IF pg_catalog.has_table_privilege('authenticated', 'public.paie_corrections_seance', 'SELECT')
     OR pg_catalog.has_table_privilege('anon', 'public.paie_corrections_seance', 'SELECT')
     OR pg_catalog.has_function_privilege('authenticated', 'private.pai_corriger_politique_paie(date)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'private.pai_corriger_politique_paie(date)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.pai_correction_ecart(uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.pai_correction_json(uuid,text)', 'EXECUTE') THEN
    RAISE EXCEPTION 'PAIE-SUITE postflight : droits trop larges';
  END IF;
  IF EXISTS (
       SELECT 1 FROM pg_catalog.pg_proc p
        WHERE p.oid IN ('private.pai_correction_ecart(uuid)'::pg_catalog.regprocedure,
                        'private.pai_correction_json(uuid,text)'::pg_catalog.regprocedure,
                        'private.pai_corriger_politique_paie(date)'::pg_catalog.regprocedure)
          AND NOT (p.prosecdef AND p.proconfig @> ARRAY['search_path=""']::text[]
                   AND pg_catalog.pg_get_userbyid(p.proowner) = 'postgres')) THEN
    RAISE EXCEPTION 'PAIE-SUITE postflight : SECURITY DEFINER, search_path ou proprietaire incorrect';
  END IF;
END;
$postflight$;
