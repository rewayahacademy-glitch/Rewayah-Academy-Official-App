-- GUIDE-PRIME, paie (11/12/2026). Decision du directeur, 11/12/2026 : « le guide et l'application. Le
-- guide est deja en vigueur. Il est deja en vigueur cote enseignant. Donc, il prime. » Le guide de
-- l'enseignant (docs/current/CANDIDATURES/LETTRE-CANDIDATS/LETTRE-fr.md) est en ligne depuis le
-- 21/11/2026 : la paie qu'il promet (45 % enfant, 47 % adulte, eleve absent paye a moitie) vaut pour le
-- mois en cours, decembre 2026, pas encore verse.
--
-- CE QUE FAIT CE FICHIER
--   1. Une table `public.politique_paie_effet` : pour une version de la politique commerciale, la date a
--      partir de laquelle SA PAIE de l'enseignant s'applique, quand elle est plus tot que sa date d'effet
--      commerciale. Une ligne : `v2.3.0` (PAIE-45-47, #853, date d'effet commerciale 01/01/2027, deja
--      installee et immuable) paie l'enseignant a partir du 01/12/2026. La version commerciale des
--      familles ne change pas (decembre garde `v2.2.0` pour les prix, remises et factures : `v2.3.0` en
--      est la copie, seule la paie differe).
--   2. `private.pai_politique_au(jour)` : la politique qui paie l'enseignant ce jour-la. C'est celle de
--      `private.fac_politique_au`, sauf quand une version porte une date de paie anticipee au plus tard ce
--      jour et pas avant la version commerciale en vigueur : alors cette version, sa date d'effet lue
--      comme la date de paie (copie en memoire, la ligne publiee n'est pas modifiee).
--   3. Les lecteurs de la paie passent par `private.pai_politique_au` au lieu de
--      `private.fac_politique_au` (remplacement ancre dans la definition en place, comme REMB-14) :
--      `public.remuneration_due_seance` (le calcul de chaque seance close), `public.mes_revenus_enseignant`
--      (l'ecran de paie), `public.mes_motifs_paie_enseignant` (les motifs), et
--      `private.conditions_remuneration_applicables` (les pourcentages montres a l'enseignant et au
--      candidat). Les factures, les prix et tout ce qui touche les familles restent sur
--      `private.fac_politique_au`.
--   4. La preuve de presence de l'enseignant quand toute la classe est absente
--      (`private.pai_preuve_classe_vide`) : « a l'heure » suit le guide (partie 6, « 8 minutes apres,
--      c'est trop tard pour cette seance ») et lit le reglage du remplacement
--      `remplacement.perte_acces_minutes` (8 en production), au lieu des 5 minutes proposees par #853.
--
-- LES QUATRE HYPOTHESES DE #853, TRANCHEES PAR LE GUIDE
--   * retard toleré pour la preuve de la classe vide : le guide parle (8 minutes, partie 6) -> 8, lu dans
--     `remplacement.perte_acces_minutes` (une seule source avec le remplacement) ;
--   * absence excusee : le guide dit « si un eleve manque une seance, vous recevez la moitie de sa part »,
--     sans exception -> elle compte comme une absence (moitie si le mois est paye), valeur de #853 gardee ;
--   * preuve de 15 minutes de l'enseignant reel : le guide est muet -> 15, valeur de #853 gardee ;
--   * part de 46 % montree aux familles : le guide est muet sur ce que voient les familles -> 46 %,
--     valeur de #853 gardee (l'enseignant, lui, voit 45 % et 47 % : conditions_remuneration_applicables).
--
-- CE QUE CE FICHIER NE FAIT PAS (a dire tel quel)
--   * une seance de decembre DEJA ecrite avant l'installation garde son montant (ecriture unique de
--     `private.pai_due_seance`, ON CONFLICT DO NOTHING) : elle a ete payee au taux de `v2.2.0` (1,99 $
--     enfant, eleve absent 0). Le nombre de ces seances est dit par un NOTICE a l'installation ; les
--     corriger demande une ecriture de correction dans la tresorerie (lot suivant, a ne faire que si ce
--     nombre n'est pas nul) ;
--   * aucune ligne existante n'est modifiee ni retiree ; aucune version publiee n'est modifiee.
--
-- Fichier SANS mot d'effacement (B5), sans BEGIN ni COMMIT de premier niveau, rejouable (IF NOT EXISTS,
-- ON CONFLICT DO NOTHING, remplacements idempotents). N'installe rien tout seul : le pilote l'installe.
-- Scenario : supabase/tests/scenarios_guide_prime_paie.sql.
-- PREREQUIS : 20261211143000_paie_45_47_absence_moitie.sql (PAIE-45-47) installee.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.fac_politique_au(date)',
    'private.fac_politique_immuable()',
    'private.politique_part_version_publiee()',
    'private.pai_preuve_classe_vide(uuid,public.politique_regles_paie,numeric)',
    'public.remuneration_due_seance(uuid)',
    'public.mes_revenus_enseignant(date)',
    'public.mes_motifs_paie_enseignant(date,uuid)',
    'private.conditions_remuneration_applicables()',
    'public.app_config_int(text,integer)'] LOOP
    IF pg_catalog.to_regprocedure(v_f) IS NULL THEN
      RAISE EXCEPTION 'GUIDE-PRIME paie : % absente, installer d''abord PAIE-45-47', v_f;
    END IF;
  END LOOP;
END;
$preflight$;

-- Outil de la migration (detruit avec la session) : remplace TOUTES les occurrences de [p_ancre] par
-- [p_neuf] dans la definition actuelle de [p_fonction] ; au moins [p_min] occurrences, sauf si [p_neuf]
-- y est deja (rejeu : rien n'est fait). Rafraichit l'empreinte F86 du commentaire.
CREATE OR REPLACE FUNCTION pg_temp.gp_remplacer(p_fonction regprocedure, p_ancre text, p_neuf text, p_min integer)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_fonction);
  v_n integer;
  v_com text;
BEGIN
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, p_ancre, '')))
         / pg_catalog.length(p_ancre);
  -- Deja applique (rejeu) : le texte neuf est la ; il peut contenir l'ancre, on ne recommence pas.
  IF pg_catalog.strpos(v_def, p_neuf) > 0 THEN
    RETURN;
  END IF;
  IF v_n < p_min THEN
    RAISE EXCEPTION 'GUIDE-PRIME : ancre trouvee % fois dans % (au moins % attendue) : %',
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
-- 1. La date de paie anticipee d'une version
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.politique_paie_effet (
  politique_version text PRIMARY KEY CHECK (politique_version ~ '^v[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$'),
  date_effet_paie date NOT NULL UNIQUE
    CHECK (date_effet_paie = pg_catalog.date_trunc('month', date_effet_paie)::date),
  decision_ref text NOT NULL CHECK (pg_catalog.length(pg_catalog.btrim(decision_ref)) BETWEEN 1 AND 300),
  enregistre_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp()
);
COMMENT ON TABLE public.politique_paie_effet IS
  'GUIDE-PRIME (11/12/2026) : pour une version de la politique commerciale, le premier jour (un premier du mois) a partir duquel sa paie de l''enseignant s''applique, avant sa date d''effet commerciale. Lu par private.pai_politique_au seulement. Ajout seul (une ligne ne se modifie pas). Aucune policy.';
ALTER TABLE public.politique_paie_effet ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.politique_paie_effet FROM PUBLIC, anon, authenticated, service_role;
DO $agent_ro$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    EXECUTE 'REVOKE ALL ON public.politique_paie_effet FROM agent_ro';
  END IF;
END;
$agent_ro$;

DO $declencheurs$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgname = 'politique_paie_effet_version_publiee'
                    AND t.tgrelid = 'public.politique_paie_effet'::pg_catalog.regclass) THEN
    CREATE TRIGGER politique_paie_effet_version_publiee
      BEFORE INSERT ON public.politique_paie_effet
      FOR EACH ROW EXECUTE FUNCTION private.politique_part_version_publiee();
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgname = 'politique_paie_effet_immuable'
                    AND t.tgrelid = 'public.politique_paie_effet'::pg_catalog.regclass) THEN
    CREATE TRIGGER politique_paie_effet_immuable
      BEFORE UPDATE ON public.politique_paie_effet
      FOR EACH ROW EXECUTE FUNCTION private.fac_politique_immuable();
  END IF;
END;
$declencheurs$;

INSERT INTO public.politique_paie_effet (politique_version, date_effet_paie, decision_ref)
SELECT 'v2.3.0', DATE '2026-12-01',
       'Directeur, 11/12/2026 : le guide de l''enseignant prime (en ligne depuis le 21/11/2026) ; GUIDE-PRIME'
 WHERE EXISTS (SELECT 1 FROM public.politiques_commerciales p
                WHERE p.version = 'v2.3.0' AND p.date_effet > DATE '2026-12-01')
ON CONFLICT DO NOTHING;

-- ---------------------------------------------------------------------------
-- 2. La politique qui paie l'enseignant un jour donne
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.pai_politique_au(p_jour date)
RETURNS public.politiques_commerciales
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v public.politiques_commerciales := private.fac_politique_au(p_jour);
  v_version text;
  v_effet date;
BEGIN
  IF p_jour IS NULL THEN
    RETURN v;
  END IF;
  SELECT e.politique_version, e.date_effet_paie INTO v_version, v_effet
    FROM public.politique_paie_effet e
    JOIN public.politiques_commerciales p ON p.version = e.politique_version
   WHERE e.date_effet_paie <= p_jour
     AND p.date_effet > p_jour
   ORDER BY e.date_effet_paie DESC
   LIMIT 1;
  -- Une paie anticipee ne passe jamais devant une version commerciale publiee apres elle.
  IF v_version IS NOT NULL AND (v.version IS NULL OR v.date_effet <= v_effet) THEN
    SELECT p.* INTO v FROM public.politiques_commerciales p WHERE p.version = v_version;
    v.date_effet := v_effet;
  END IF;
  RETURN v;
END;
$function$;
ALTER FUNCTION private.pai_politique_au(date) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.pai_politique_au(date) FROM PUBLIC, anon, authenticated, service_role;
DO $agent_ro_f$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    EXECUTE 'REVOKE ALL ON FUNCTION private.pai_politique_au(date) FROM agent_ro';
  END IF;
END;
$agent_ro_f$;
COMMENT ON FUNCTION private.pai_politique_au(date) IS
  'GUIDE-PRIME (11/12/2026) : la politique qui paie l''enseignant ce jour-la : private.fac_politique_au, sauf une version dont la paie est anticipee (public.politique_paie_effet) au plus tard ce jour et pas avant la version commerciale en vigueur ; sa date d''effet est alors lue comme la date de paie (copie en memoire). Privee.';

-- ---------------------------------------------------------------------------
-- 3. Les lecteurs de la paie lisent la politique de la paie
-- ---------------------------------------------------------------------------
SELECT pg_temp.gp_remplacer('public.remuneration_due_seance(uuid)'::regprocedure,
  'private.fac_politique_au(', 'private.pai_politique_au(', 1);
SELECT pg_temp.gp_remplacer('public.mes_revenus_enseignant(date)'::regprocedure,
  'private.fac_politique_au(', 'private.pai_politique_au(', 1);
SELECT pg_temp.gp_remplacer('public.mes_motifs_paie_enseignant(date,uuid)'::regprocedure,
  'private.fac_politique_au(', 'private.pai_politique_au(', 1);
SELECT pg_temp.gp_remplacer('private.conditions_remuneration_applicables()'::regprocedure,
  'private.fac_politique_au(', 'private.pai_politique_au(', 1);

-- ---------------------------------------------------------------------------
-- 4. « A l'heure », pour la preuve de la classe vide : le seuil du guide (8 minutes)
-- ---------------------------------------------------------------------------
SELECT pg_temp.gp_remplacer(
  'private.pai_preuve_classe_vide(uuid,public.politique_regles_paie,numeric)'::regprocedure,
  'pg_catalog.make_interval(mins => r.classe_vide_retard_max_minutes)',
  'pg_catalog.make_interval(mins => public.app_config_int(''remplacement.perte_acces_minutes'', 8))', 1);
COMMENT ON FUNCTION private.pai_preuve_classe_vide(uuid, public.politique_regles_paie, numeric) IS
  'PAIE-45-47, GUIDE-PRIME : preuve, par le journal de presence de la salle, que l''enseignant effectif etait la a l''heure (avant remplacement.perte_acces_minutes, 8 minutes du guide) et y est reste la duree voulue ; une duree tranchee par la direction tient lieu de mesure. Privee.';

-- ---------------------------------------------------------------------------
-- 5. Ce qui reste a dire : les seances de decembre deja ecrites
-- ---------------------------------------------------------------------------
DO $decembre$
DECLARE
  v_zone text := private.bf1_fuseau_comptable();
  v_n integer;
BEGIN
  SELECT count(*)::integer INTO v_n
    FROM public.tresorerie_mouvements m
    JOIN public.sessions s ON s.id::text = m.source_id
   WHERE m.source_type = 'prestation' AND m.regle = 'remuneration_due'
     AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree'
     AND (coalesce(s.finance_started_at, s.started_at) AT TIME ZONE v_zone)::date >= DATE '2026-12-01'
     AND NOT EXISTS (SELECT 1 FROM public.paie_seances_motifs x WHERE x.session_id = s.id);
  RAISE NOTICE 'GUIDE-PRIME : % seance(s) de decembre deja payee(s) sous l''ancienne regle (montant garde)', v_n;
END;
$decembre$;

-- ---------------------------------------------------------------------------
-- 6. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
  v public.politiques_commerciales;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'public.remuneration_due_seance(uuid)',
    'public.mes_revenus_enseignant(date)',
    'public.mes_motifs_paie_enseignant(date,uuid)',
    'private.conditions_remuneration_applicables()'] LOOP
    IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_f::pg_catalog.regprocedure), 'private.fac_politique_au(') > 0
       OR pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_f::pg_catalog.regprocedure), 'private.pai_politique_au(') = 0 THEN
      RAISE EXCEPTION 'GUIDE-PRIME postflight : % ne lit pas la politique de la paie', v_f;
    END IF;
  END LOOP;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(
       'private.pai_preuve_classe_vide(uuid,public.politique_regles_paie,numeric)'::pg_catalog.regprocedure),
       'remplacement.perte_acces_minutes') = 0 THEN
    RAISE EXCEPTION 'GUIDE-PRIME postflight : la preuve de la classe vide ne lit pas le seuil du guide';
  END IF;
  IF EXISTS (SELECT 1 FROM public.politiques_commerciales WHERE version = 'v2.3.0') THEN
    v := private.pai_politique_au(DATE '2026-12-15');
    IF v.version IS DISTINCT FROM 'v2.3.0' OR v.date_effet IS DISTINCT FROM DATE '2026-12-01' THEN
      RAISE EXCEPTION 'GUIDE-PRIME postflight : la paie de decembre 2026 n''est pas v2.3.0 (%)', v.version;
    END IF;
  END IF;
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c WHERE c.oid = 'public.politique_paie_effet'::pg_catalog.regclass) THEN
    RAISE EXCEPTION 'GUIDE-PRIME postflight : politique_paie_effet sans RLS';
  END IF;
  IF pg_catalog.has_function_privilege('authenticated', 'private.pai_politique_au(date)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'private.pai_politique_au(date)', 'EXECUTE')
     OR pg_catalog.has_table_privilege('authenticated', 'public.politique_paie_effet', 'SELECT') THEN
    RAISE EXCEPTION 'GUIDE-PRIME postflight : droits trop larges';
  END IF;
END;
$postflight$;
