-- H13 (18/12/2026) : une paie juste, sans litige. PR 1 : les reglages de la
-- paie branches, la valeur employee ecrite sur le cours, le partage au prorata
-- d'un cours remplace en cours de route (DECISION-TARIFS point 8), et ce qu'il
-- faut a l'enseignant pour lire, cours par cours, pourquoi il est paye ce
-- montant.
-- Ordre du directeur du 18/12 et chaine des consequences :
-- docs/current/HARMONISATION-2026-12-17/H13-PAIE-JUSTE.md.
--
-- ===========================================================================
-- A LIRE AVANT D'INSTALLER (pilote) :
--   Aucune suppression (ni objet, ni ligne, ni vidage) ; aucune mise a jour
--   de ligne existante.
--   INSERT : au plus 3 lignes de reglage dans public.app_config, ON CONFLICT
--   (key) DO NOTHING (une valeur deja posee par la direction n'est jamais
--   ecrasee), valeurs recopiees de la politique qui paie l'enseignant
--   aujourd'hui (private.pai_politique_au) : paie.duree_due_adulte_minutes
--   (70), paie.presence_eleve_minutes (10), paie.classe_vide_minutes (15).
--   La cle existante session_paid_minimum_minutes (45) devient la duree des
--   cours d'enfants : elle n'est pas reecrite.
--   Aucune donnee de personne n'est ecrite. Rien de retroactif : un cours dont
--   la paie est deja ecrite n'est jamais recompte.
-- ===========================================================================
--
-- Constat en production (lecture seule, 18/12) :
--   * La duree qui donne droit au cours entier est lue dans la politique
--     (duree_due_enfant_minutes 45, duree_due_adulte_minutes 70) ; le
--     reglage « Duree minimale payee » (session_paid_minimum_minutes, 45) de
--     la page des reglages n'est lu par aucune fonction de paie.
--   * La presence minimale d'un eleve (10) et la preuve d'une classe vide
--     (15) sont dans politique_regles_paie, immuable : la direction ne peut
--     pas les changer.
--   * La paie d'un cours va entiere a l'enseignant effectif
--     (c29_enseignant_effectif_session) et ne compte que ses minutes : un
--     titulaire qui a fait 20 minutes avant d'etre remplace recoit 0 ; un
--     cours dont le remplacant pris n'est jamais venu part a la direction
--     meme si le titulaire est revenu enseigner.
--
-- Ce fichier (additif ; fonctions existantes retouchees avec preflight md5 du
-- corps de production, identique au rejeu sur Postgres nu le 18/12) :
--   1. Quatre reglages de paie lus par le serveur, sans valeur par defaut
--      (private.h13_reglage), gardes par un declencheur sur app_config.
--   2. paie_seances_motifs : la valeur employee ecrite avec la paie (duree
--      due, fenetre, minutes mesurees, minutes payees, presence minimale,
--      preuve de classe vide, source de la duree).
--   3. public.paie_seance_enseignants : la part de chaque enseignant d'un
--      cours partage (point 8), ecrite une seule fois avec la paie.
--   4. private.pai_due_seance : lit les reglages au moment ou il compte ;
--      reglage absent ou illisible => le cours part a la direction
--      (regle_remuneration_absente) ; cours partage => somme des minutes de
--      chacun, parts au prorata.
--   5. Preuve d'une classe vide mesuree sur l'enseignant attendu a l'heure du
--      debut (point 8).
--   6. Lecteurs (releve de la direction, revenus de l'enseignant, mois,
--      durees, motifs, points manquants, estimation de la file) : une ligne
--      par enseignant compte, sa part et ses minutes.

-- ---------------------------------------------------------------------------
-- 0. Preflight : chaque fonction retouchee est celle relue en production le
--    18/12 (md5 de pg_get_functiondef), ou porte deja la marque H13-PAIE
--    (rejeu de ce fichier).
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v record;
  v_def text;
BEGIN
  FOR v IN SELECT * FROM (VALUES
      ('private.pai_due_seance(uuid,public.politiques_commerciales)', '02bfb8967a1dc84fd141b30e52c39de1'),
      ('private.pai_releve_seances(timestamptz,timestamptz)', '2296a06c9362ddba5188a9a61adf3fbc'),
      ('private.bf1_prestations(uuid,timestamptz,timestamptz)', 'a3671ce459ee5d6a5c18076451647265'),
      ('public.mes_revenus_enseignant(date)', '43eda33a7b21cabafab3081a3fc3fb87'),
      ('public.mes_motifs_paie_enseignant(date,uuid)', '4547deac9b87ca5a0b5e490957df4386'),
      ('public.mes_durees_payees_enseignant(date,uuid)', '77de6ebb6299a8ee7d3747bdef029d70'),
      ('public.mes_revenus_mois_disponibles()', 'a10cb0a49d1a56eeef47a0df07190875'),
      ('private.pai_minutes_payees(uuid,public.politiques_commerciales)', '394fa2658114a4c35d57d9b5677bb1ba'),
      ('private.pai_preuve_classe_vide(uuid,public.politique_regles_paie,numeric)', '1d357526559d101c5cd110629d277f24'),
      ('private.pai_points_manquants(uuid,date)', 'ff4d566a42a89f0658b13bff52a75f58'),
      ('private.h1s_due_estimee(uuid,public.politiques_commerciales,numeric)', 'aa55885463ac5bcf885b3b47aff705a8')) AS t(f, m)
  LOOP
    IF pg_catalog.to_regprocedure(v.f) IS NULL THEN
      RAISE EXCEPTION 'H13 : % absente', v.f;
    END IF;
    v_def := pg_catalog.pg_get_functiondef(pg_catalog.to_regprocedure(v.f));
    IF pg_catalog.md5(v_def) <> v.m AND pg_catalog.strpos(v_def, 'H13-PAIE') = 0 THEN
      RAISE EXCEPTION 'H13 : % a change (md5 %), relire avant de remplacer',
        v.f, pg_catalog.md5(v_def);
    END IF;
  END LOOP;
  FOREACH v_def IN ARRAY ARRAY[
      'private.pai_politique_au(date)', 'private.pai_fenetre(uuid)',
      'private.pai_minutes_enseignant(uuid)', 'private.pai_eleves_presents(uuid)',
      'private.pai_poids_eleves(uuid,public.politique_regles_paie)',
      'private.presence_mesure(uuid,uuid,timestamptz,timestamptz)',
      'private.c29_enseignant_effectif_session(uuid)', 'private.bf1_fuseau_comptable()',
      'private.bf1_montant(bigint,text)', 'private.pai_correction_ecart(uuid)',
      'private.pai_correction_json(uuid,text)', 'private.cahier_semaine_couvert(uuid)',
      'public.x217_mettre_en_file(text,text,text)', 'public.x217_montant_ref(bigint,text,timestamptz)'] LOOP
    IF pg_catalog.to_regprocedure(v_def) IS NULL THEN
      RAISE EXCEPTION 'H13 : % absente', v_def;
    END IF;
  END LOOP;
  IF pg_catalog.to_regclass('public.paie_seances_motifs') IS NULL
     OR pg_catalog.to_regclass('public.paie_seance_eleves') IS NULL
     OR pg_catalog.to_regclass('public.remplacements_seance') IS NULL THEN
    RAISE EXCEPTION 'H13 : tables de la paie (PAIE-45-47) ou du remplacement absentes';
  END IF;
END;
$preflight$;

-- Outil de la migration (detruit avec la session) : remplace l'unique
-- occurrence de [p_ancre] par [p_neuf] dans la definition actuelle de
-- [p_fonction]. Deja applique (rejeu) : rien n'est fait. Ancre absente ou en
-- double : refus.
CREATE OR REPLACE FUNCTION pg_temp.h13_remplacer(p_fonction regprocedure, p_ancre text, p_neuf text)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_fonction);
  v_n integer;
BEGIN
  IF pg_catalog.strpos(v_def, p_neuf) > 0 THEN
    RETURN;
  END IF;
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, p_ancre, '')))
         / pg_catalog.length(p_ancre);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'H13 : ancre trouvee % fois dans % (1 attendue) : %',
      v_n, p_fonction, pg_catalog.left(p_ancre, 120);
  END IF;
  EXECUTE pg_catalog.replace(v_def, p_ancre, p_neuf);
END;
$$;

-- ---------------------------------------------------------------------------
-- 1. Les reglages de la paie (page des reglages, « Paie des enseignants »)
-- ---------------------------------------------------------------------------
-- Les bornes de chaque reglage de paie gere ici ; null pour toute autre cle.
--   session_paid_minimum_minutes : la duree qui donne droit au cours entier,
--     cours d'enfants (la cle existait, « Duree minimale payee », et n'etait
--     lue par aucune paie : regle 1 du depot, on la branche plutot que d'en
--     creer une a cote).
--   paie.duree_due_adulte_minutes : la meme, cours d'adultes.
--   paie.presence_eleve_minutes : les minutes de connexion qui font compter un
--     eleve present pour la paie.
--   paie.classe_vide_minutes : les minutes de presence de l'enseignant qui
--     prouvent qu'il a attendu une classe entierement absente.
--   paie.contestation_jours : le delai pour contester un cours (PR 2).
CREATE OR REPLACE FUNCTION private.h13_bornes_reglage(p_cle text)
RETURNS int4range
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $function$
  SELECT CASE p_cle
    WHEN 'session_paid_minimum_minutes' THEN pg_catalog.int4range(1, 240, '[]')
    WHEN 'paie.duree_due_adulte_minutes' THEN pg_catalog.int4range(1, 240, '[]')
    WHEN 'paie.presence_eleve_minutes' THEN pg_catalog.int4range(1, 120, '[]')
    WHEN 'paie.classe_vide_minutes' THEN pg_catalog.int4range(1, 120, '[]')
    WHEN 'paie.contestation_jours' THEN pg_catalog.int4range(1, 365, '[]')
  END;
$function$;
ALTER FUNCTION private.h13_bornes_reglage(text) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.h13_bornes_reglage(text) FROM PUBLIC, anon, authenticated, service_role;

-- Le declencheur : une valeur hors bornes ou qui n'est pas un entier est
-- refusee, quel que soit l'ecran qui ecrit ; la valeur est normalisee en
-- nombre entier.
-- SECURITY DEFINER : la direction ecrit ses reglages en authenticated (RLS
-- de app_config) et n'a pas l'usage du schema prive, ou vivent les bornes.
CREATE OR REPLACE FUNCTION private.h13_valider_reglage()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_bornes int4range := private.h13_bornes_reglage(NEW.key);
  v numeric;
BEGIN
  IF v_bornes IS NULL THEN
    RETURN NEW;
  END IF;
  IF pg_catalog.jsonb_typeof(NEW.value) IS DISTINCT FROM 'number' THEN
    RAISE EXCEPTION 'reglage_paie_hors_bornes : % attend un nombre entier de % a %',
      NEW.key, pg_catalog.lower(v_bornes), pg_catalog.upper(v_bornes) - 1 USING ERRCODE = '22023';
  END IF;
  v := (NEW.value #>> '{}')::numeric;
  IF v <> pg_catalog.trunc(v) OR v < pg_catalog.lower(v_bornes) OR v > pg_catalog.upper(v_bornes) - 1 THEN
    RAISE EXCEPTION 'reglage_paie_hors_bornes : % attend un nombre entier de % a %',
      NEW.key, pg_catalog.lower(v_bornes), pg_catalog.upper(v_bornes) - 1 USING ERRCODE = '22023';
  END IF;
  NEW.value := pg_catalog.to_jsonb(v::integer);
  RETURN NEW;
END;
$function$;
ALTER FUNCTION private.h13_valider_reglage() OWNER TO postgres;
REVOKE ALL ON FUNCTION private.h13_valider_reglage() FROM PUBLIC, anon, authenticated, service_role;

DO $declencheur$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgrelid = 'public.app_config'::pg_catalog.regclass
                    AND t.tgname = 'app_config_paie_reglages_h13') THEN
    CREATE TRIGGER app_config_paie_reglages_h13
      BEFORE INSERT OR UPDATE ON public.app_config
      FOR EACH ROW EXECUTE FUNCTION private.h13_valider_reglage();
  END IF;
END;
$declencheur$;

-- Le reglage lu, ou null quand il est absent ou illisible : jamais une valeur
-- par defaut en dur (le cours part alors a la direction).
CREATE OR REPLACE FUNCTION private.h13_reglage(p_cle text)
RETURNS integer
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE WHEN pg_catalog.jsonb_typeof(c.value) = 'number'
                   AND (c.value #>> '{}')::numeric = pg_catalog.trunc((c.value #>> '{}')::numeric)
                   AND (c.value #>> '{}')::numeric
                       BETWEEN pg_catalog.lower(b.r) AND pg_catalog.upper(b.r) - 1
              THEN (c.value #>> '{}')::numeric::integer END
    FROM public.app_config c
    CROSS JOIN (SELECT private.h13_bornes_reglage(p_cle) AS r) b
   WHERE c.key = p_cle AND b.r IS NOT NULL;
$function$;
ALTER FUNCTION private.h13_reglage(text) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.h13_reglage(text) FROM PUBLIC, anon, authenticated, service_role;

-- Les valeurs de depart : celles de la politique qui paie l'enseignant
-- aujourd'hui (jamais une constante). Une valeur deja posee n'est jamais
-- ecrasee.
INSERT INTO public.app_config (key, value)
SELECT 'paie.duree_due_adulte_minutes', pg_catalog.to_jsonb(p.duree_due_adulte_minutes)
  FROM private.pai_politique_au((pg_catalog.now() AT TIME ZONE private.bf1_fuseau_comptable())::date) p
 WHERE p.duree_due_adulte_minutes IS NOT NULL
ON CONFLICT (key) DO NOTHING;
INSERT INTO public.app_config (key, value)
SELECT 'paie.presence_eleve_minutes', pg_catalog.to_jsonb(g.presence_minutes_min)
  FROM private.pai_politique_au((pg_catalog.now() AT TIME ZONE private.bf1_fuseau_comptable())::date) p
  JOIN public.politique_regles_paie g ON g.politique_version = p.version
ON CONFLICT (key) DO NOTHING;
INSERT INTO public.app_config (key, value)
SELECT 'paie.classe_vide_minutes', pg_catalog.to_jsonb(g.classe_vide_preuve_minutes)
  FROM private.pai_politique_au((pg_catalog.now() AT TIME ZONE private.bf1_fuseau_comptable())::date) p
  JOIN public.politique_regles_paie g ON g.politique_version = p.version
ON CONFLICT (key) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 2. La valeur employee, ecrite sur le cours avec la paie
-- ---------------------------------------------------------------------------
ALTER TABLE public.paie_seances_motifs
  ADD COLUMN IF NOT EXISTS duree_source text
    CHECK (duree_source IS NULL OR duree_source IN ('mesuree', 'partagee', 'decidee')),
  ADD COLUMN IF NOT EXISTS fenetre_minutes integer CHECK (fenetre_minutes IS NULL OR fenetre_minutes >= 0),
  ADD COLUMN IF NOT EXISTS duree_due_minutes integer CHECK (duree_due_minutes IS NULL OR duree_due_minutes > 0),
  ADD COLUMN IF NOT EXISTS minutes_mesurees integer CHECK (minutes_mesurees IS NULL OR minutes_mesurees >= 0),
  ADD COLUMN IF NOT EXISTS minutes_payees integer CHECK (minutes_payees IS NULL OR minutes_payees >= 0),
  ADD COLUMN IF NOT EXISTS presence_eleve_minutes integer CHECK (presence_eleve_minutes IS NULL OR presence_eleve_minutes > 0),
  ADD COLUMN IF NOT EXISTS classe_vide_minutes integer CHECK (classe_vide_minutes IS NULL OR classe_vide_minutes > 0);
COMMENT ON COLUMN public.paie_seances_motifs.duree_source IS
  'H13 : d''ou viennent les minutes tenues : mesuree (connexion de l''enseignant), partagee (somme des minutes de chaque enseignant d''un cours remplace, paie_seance_enseignants), decidee (duree tranchee par la direction). Null avant H13 ou pour un montant fixe par la direction.';
COMMENT ON COLUMN public.paie_seances_motifs.duree_due_minutes IS
  'H13 : la duree qui donnait droit au cours entier au moment ou le cours a ete compte (reglage de la direction lu alors). Rien de retroactif.';
COMMENT ON COLUMN public.paie_seances_motifs.minutes_mesurees IS
  'H13 : les minutes tenues employees (somme des enseignants d''un cours partage).';
COMMENT ON COLUMN public.paie_seances_motifs.minutes_payees IS
  'H13 : les minutes payees du cours (la fenetre si la duree due est atteinte, sinon les minutes tenues).';

-- ---------------------------------------------------------------------------
-- 3. La part de chaque enseignant d'un cours partage (DECISION-TARIFS point 8)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.paie_seance_enseignants (
  session_id uuid NOT NULL REFERENCES public.sessions(id),
  enseignant_id uuid NOT NULL REFERENCES public.profiles(id),
  role text NOT NULL CHECK (role IN ('titulaire', 'remplacant')),
  minutes_mesurees integer NOT NULL CHECK (minutes_mesurees >= 0),
  minutes_payees integer NOT NULL CHECK (minutes_payees >= 0),
  part_mineur bigint NOT NULL CHECK (part_mineur >= 0),
  ecrit_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  PRIMARY KEY (session_id, enseignant_id)
);
COMMENT ON TABLE public.paie_seance_enseignants IS
  'H13 (DECISION-TARIFS point 8) : pour un cours remplace en cours de route, chaque enseignant compte (titulaire, remplacants), ses minutes mesurees dans la fenetre, ses minutes payees et sa part du montant du cours, au prorata de ses minutes. Ecrite une seule fois, avec la paie (private.pai_due_seance). La somme des parts est le montant du mouvement remuneration_due du cours. Aucune policy : lue par les fonctions du serveur.';
ALTER TABLE public.paie_seance_enseignants ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.paie_seance_enseignants FROM PUBLIC, anon, authenticated, service_role, agent_ro;
CREATE INDEX IF NOT EXISTS paie_seance_enseignants_enseignant_idx
  ON public.paie_seance_enseignants (enseignant_id, session_id);

-- Les minutes d'une personne donnee dans la fenetre payable d'un cours (la
-- meme mesure que private.pai_minutes_enseignant, pour quiconque).
CREATE OR REPLACE FUNCTION private.h13_minutes_de(p_seance uuid, p_profil uuid)
RETURNS integer
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.floor(t.secondes / 60)::integer
    FROM public.sessions s
    CROSS JOIN LATERAL private.pai_fenetre(s.id) f
    CROSS JOIN LATERAL private.presence_mesure(
      s.id, p_profil, f.debut, least(f.fin, coalesce(s.finance_ended_at, pg_catalog.now()))) t
   WHERE s.id = p_seance AND f.fin IS NOT NULL AND p_profil IS NOT NULL;
$function$;

-- Chaque enseignant compte d'un cours : le titulaire et chaque remplacant
-- pris, avec ses minutes mesurees.
CREATE OR REPLACE FUNCTION private.h13_mesures(p_seance uuid)
RETURNS TABLE(enseignant uuid, role text, minutes integer)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT y.ens,
         CASE WHEN y.ens = s.teacher_id THEN 'titulaire' ELSE 'remplacant' END,
         coalesce(private.h13_minutes_de(s.id, y.ens), 0)
    FROM public.sessions s
    CROSS JOIN LATERAL (
      SELECT s.teacher_id AS ens
      UNION
      SELECT x.enseignant_titulaire_id FROM public.remplacements_seance x
       WHERE x.session_id = s.id AND x.evenement IN ('remplacement_pris', 'remplacement_designe_admin')
      UNION
      SELECT x.enseignant_remplacant_id FROM public.remplacements_seance x
       WHERE x.session_id = s.id AND x.evenement IN ('remplacement_pris', 'remplacement_designe_admin')
    ) y
   WHERE s.id = p_seance AND y.ens IS NOT NULL;
$function$;

-- L'enseignant attendu a l'heure du debut (point 8, preuve d'une classe
-- vide) : le dernier remplacant pris avant le debut, sinon le titulaire.
CREATE OR REPLACE FUNCTION private.h13_enseignant_attendu(p_seance uuid)
RETURNS uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce((
    SELECT x.enseignant_remplacant_id FROM public.remplacements_seance x
     WHERE x.session_id = s.id AND x.evenement IN ('remplacement_pris', 'remplacement_designe_admin')
       AND x.cree_le <= s.started_at
     ORDER BY x.cree_le DESC, x.id DESC LIMIT 1), s.teacher_id)
    FROM public.sessions s
   WHERE s.id = p_seance;
$function$;

-- Les enseignants d'un cours pour les releves : chaque enseignant compte
-- d'un cours partage (ecrit), sinon l'enseignant effectif ; et ses minutes.
CREATE OR REPLACE FUNCTION private.h13_enseignants_seance(p_seance uuid)
RETURNS TABLE(enseignant uuid, minutes bigint)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT e.enseignant_id, e.minutes_mesurees::bigint
    FROM public.paie_seance_enseignants e
    JOIN public.paie_seances_motifs mo
      ON mo.session_id = e.session_id AND mo.duree_source = 'partagee'
   WHERE e.session_id = p_seance AND (e.minutes_mesurees > 0 OR e.part_mineur > 0)
  UNION ALL
  SELECT coalesce(private.c29_enseignant_effectif_session(s.id), s.teacher_id),
         CASE WHEN q.decision_debut IS NOT NULL
              THEN greatest(0, coalesce(pg_catalog.floor(extract(epoch FROM
                     (q.decision_fin - q.decision_debut)) / 60)::bigint, 0))
              ELSE coalesce(private.pai_minutes_enseignant(s.id), 0)::bigint END
    FROM public.sessions s
    LEFT JOIN LATERAL (
      SELECT a.decision_debut, a.decision_fin FROM public.tresorerie_a_reprendre a
       WHERE a.source_type = 'prestation' AND a.source_id = s.id::text
         AND a.raison = 'duree_indeterminee' AND a.decision_debut IS NOT NULL
       ORDER BY a.id DESC LIMIT 1) q ON true
   WHERE s.id = p_seance
     AND NOT EXISTS (SELECT 1 FROM public.paie_seances_motifs mo
                      WHERE mo.session_id = s.id AND mo.duree_source = 'partagee');
$function$;

-- Le montant d'un enseignant pour un cours : sa part d'un cours partage,
-- sinon tout le montant ecrit ; null tant que rien n'est ecrit. Les ecarts
-- de correction de decembre (PAIE-SUITE) restent a l'enseignant effectif.
CREATE OR REPLACE FUNCTION private.h13_montant_enseignant(p_seance uuid, p_enseignant uuid)
RETURNS bigint
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE
    WHEN m.id IS NULL THEN NULL
    WHEN mo.duree_source = 'partagee' THEN
      coalesce((SELECT e.part_mineur FROM public.paie_seance_enseignants e
                 WHERE e.session_id = s.id AND e.enseignant_id = p_enseignant), 0)
      + CASE WHEN p_enseignant = coalesce(private.c29_enseignant_effectif_session(s.id), s.teacher_id)
             THEN private.pai_correction_ecart(s.id) ELSE 0 END
    ELSE m.montant_minor + private.pai_correction_ecart(s.id) END
    FROM public.sessions s
    LEFT JOIN public.tresorerie_mouvements m
      ON m.source_type = 'prestation' AND m.source_id = s.id::text
     AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree'
    LEFT JOIN public.paie_seances_motifs mo ON mo.session_id = s.id
   WHERE s.id = p_seance;
$function$;

-- Les minutes mesurees d'un enseignant pour un cours : sa ligne d'un cours
-- partage, la valeur ecrite d'un cours mesure, sinon la mesure du moment.
CREATE OR REPLACE FUNCTION private.h13_minutes_mesurees_de(p_seance uuid, p_enseignant uuid)
RETURNS integer
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE
    WHEN mo.duree_source = 'partagee' THEN
      (SELECT e.minutes_mesurees FROM public.paie_seance_enseignants e
        WHERE e.session_id = p_seance AND e.enseignant_id = p_enseignant)
    WHEN mo.duree_source = 'mesuree' THEN mo.minutes_mesurees
    ELSE private.pai_minutes_enseignant(p_seance) END
    FROM (SELECT 1) d
    LEFT JOIN public.paie_seances_motifs mo ON mo.session_id = p_seance;
$function$;

-- La part de chaque eleve dans le montant d'un enseignant : la part ecrite
-- d'un cours non partage ; pour un cours partage, au prorata de la part de
-- l'enseignant (plus fort reste : la somme fait sa part, au centime pres).
CREATE OR REPLACE FUNCTION private.h13_parts_eleves(p_seance uuid, p_enseignant uuid)
RETURNS TABLE(profile_id uuid, part_mineur bigint)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  WITH t AS (
    SELECT (SELECT e.part_mineur FROM public.paie_seance_enseignants e
              JOIN public.paie_seances_motifs mo
                ON mo.session_id = e.session_id AND mo.duree_source = 'partagee'
             WHERE e.session_id = p_seance AND e.enseignant_id = p_enseignant) AS propre,
           (SELECT coalesce(sum(x.part_mineur), 0) FROM public.paie_seance_eleves x
             WHERE x.session_id = p_seance)::bigint AS total
  ), b AS (
    SELECT x.profile_id, t.propre, t.total,
           CASE WHEN t.propre IS NULL THEN x.part_mineur
                WHEN t.total = 0 THEN 0::bigint
                ELSE (x.part_mineur * t.propre) / t.total END AS base,
           CASE WHEN t.propre IS NULL OR t.total = 0 THEN 0::bigint
                ELSE (x.part_mineur * t.propre) % t.total END AS reste
      FROM public.paie_seance_eleves x CROSS JOIN t
     WHERE x.session_id = p_seance
  )
  SELECT b.profile_id,
         b.base + CASE WHEN b.propre IS NOT NULL AND b.total > 0
                        AND pg_catalog.row_number() OVER (ORDER BY b.reste DESC, b.profile_id)
                            <= b.propre - pg_catalog.sum(b.base) OVER ()
                       THEN 1 ELSE 0 END
    FROM b;
$function$;

-- La phrase d'un cours, en valeurs ecrites par le serveur (l'ecran ne calcule
-- rien) : cas entier | partiel | partage | decidee ; null avant H13.
CREATE OR REPLACE FUNCTION private.h13_duree_json(p_seance uuid, p_enseignant uuid, p_payees integer)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  mo public.paie_seances_motifs;
  e public.paie_seance_enseignants;
  v_autres integer;
  v_mesurees integer;
BEGIN
  SELECT x.* INTO mo FROM public.paie_seances_motifs x WHERE x.session_id = p_seance;
  IF NOT FOUND OR mo.duree_source IS NULL OR p_payees IS NULL THEN
    RETURN NULL;
  END IF;
  IF mo.duree_source = 'decidee' THEN
    RETURN pg_catalog.jsonb_build_object('cas', 'decidee', 'payees', p_payees,
                                         'fenetre', mo.fenetre_minutes);
  END IF;
  v_mesurees := mo.minutes_mesurees;
  IF mo.duree_source = 'partagee' THEN
    SELECT x.* INTO e FROM public.paie_seance_enseignants x
     WHERE x.session_id = p_seance AND x.enseignant_id = p_enseignant;
    IF NOT FOUND THEN
      RETURN NULL;
    END IF;
    SELECT coalesce(sum(x.minutes_mesurees), 0)::integer INTO v_autres
      FROM public.paie_seance_enseignants x
     WHERE x.session_id = p_seance AND x.enseignant_id <> p_enseignant;
    v_mesurees := e.minutes_mesurees;
    IF v_autres > 0 THEN
      RETURN pg_catalog.jsonb_build_object(
        'cas', 'partage', 'role', e.role, 'mesurees', e.minutes_mesurees,
        'autres', v_autres, 'payees', e.minutes_payees,
        'fenetre', mo.fenetre_minutes, 'due', mo.duree_due_minutes);
    END IF;
  END IF;
  RETURN pg_catalog.jsonb_build_object(
    'cas', CASE WHEN mo.duree_due_minutes IS NULL OR v_mesurees >= mo.duree_due_minutes
                THEN 'entier' ELSE 'partiel' END,
    'mesurees', v_mesurees, 'fenetre', mo.fenetre_minutes,
    'due', mo.duree_due_minutes, 'payees', p_payees);
END;
$function$;

-- ---------------------------------------------------------------------------
-- 4. private.pai_due_seance : les reglages lus au moment du compte, la valeur
--    employee ecrite, le cours partage
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.pai_due_seance(p_seance uuid, p public.politiques_commerciales)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_s public.sessions;
  v_public text;
  v_taux bigint;
  v_duree_due integer;
  v_fenetre numeric;
  v_tenues numeric;
  v_payees numeric;
  v_presents integer;
  v_due bigint;
  v_ref bigint;
  v_debut timestamptz;
  v_fin timestamptz;
  v_montant bigint;
  v_devise text;
  v_decide boolean;
  v_transfert uuid := pg_catalog.gen_random_uuid();
  v_minutes_ens integer;
  -- PAIE-45-47
  v_regle public.politique_regles_paie;
  v_nb_presents integer;
  v_poids_brut integer;
  v_poids integer;
  v_motif text;
  v_preuve boolean;
  v_min_preuve integer;
  v_deja_ecrit boolean;
  -- H13-PAIE
  v_partage boolean := false;
  v_presence integer;
  v_classe_vide integer;
  v_total_minutes integer;
BEGIN
  SELECT s.* INTO v_s FROM public.sessions s WHERE s.id = p_seance FOR UPDATE;
  IF NOT FOUND OR v_s.status NOT IN ('ended', 'tech_failure') THEN
    RETURN NULL;
  END IF;
  SELECT q.decision_debut, q.decision_fin, q.decision_montant_minor, q.decision_devise
    INTO v_debut, v_fin, v_montant, v_devise
    FROM public.tresorerie_a_reprendre q
   WHERE q.source_type = 'prestation' AND q.source_id = p_seance::text
     AND q.raison IN ('duree_indeterminee', 'regle_remuneration_absente') AND q.traite_le IS NULL -- H1-SUITE
     AND (q.decision_debut IS NOT NULL OR q.decision_montant_minor IS NOT NULL)
   ORDER BY q.id DESC LIMIT 1;
  v_decide := v_debut IS NOT NULL;
  IF NOT v_decide THEN
    v_debut := v_s.finance_started_at;
    v_fin := v_s.finance_ended_at;
  END IF;

  SELECT * INTO v_regle FROM public.politique_regles_paie g WHERE g.politique_version = p.version;
  v_deja_ecrit := EXISTS (
    SELECT 1 FROM public.tresorerie_mouvements m
     WHERE m.source_type = 'prestation' AND m.source_id = p_seance::text
       AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree');

  IF v_montant IS NOT NULL THEN
    IF v_devise IS DISTINCT FROM p.devise OR v_montant < 0 THEN
      PERFORM public.x217_mettre_en_file('prestation', p_seance::text, 'montant_invalide');
      RETURN NULL;
    END IF;
    v_due := v_montant;
    -- H13-PAIE : aucune duree n'est employee ; les valeurs d'un compte
    -- precedent sont effacees de la ligne (jamais d'une autre table).
    -- PAIE-45-47 : un montant decide par la direction n'a pas de detail par eleve.
    -- H1-SUITE : le motif est ecrit quelle que soit la version (octobre compris).
    IF NOT v_deja_ecrit THEN
      INSERT INTO public.paie_seances_motifs (session_id, politique_version, motif)
      VALUES (p_seance, p.version, 'decidee_direction')
      ON CONFLICT (session_id) DO UPDATE
        SET politique_version = EXCLUDED.politique_version, motif = EXCLUDED.motif,
            enseignant_minutes = NULL, duree_source = NULL, fenetre_minutes = NULL,
            duree_due_minutes = NULL, minutes_mesurees = NULL, minutes_payees = NULL,
            presence_eleve_minutes = NULL, classe_vide_minutes = NULL,
            ecrit_le = pg_catalog.clock_timestamp();
    END IF;
  ELSE
    -- PAIE-FENETRE : la fenetre payable (private.pai_fenetre). Reglage de la
    -- duree absent ou invalide : la seance part a la direction.
    SELECT f.minutes INTO v_fenetre FROM private.pai_fenetre(p_seance) f;
    IF NOT coalesce(v_fenetre > 0, false) THEN
      PERFORM public.x217_mettre_en_file('prestation', p_seance::text, 'regle_remuneration_absente');
      RETURN NULL;
    END IF;
    -- H13-PAIE (DECISION-TARIFS point 8) : un cours ou un remplacement a ete
    -- pris se partage ; ses minutes tenues sont la somme des minutes mesurees
    -- de chaque enseignant compte (titulaire et remplacants). Seulement sous
    -- une politique qui porte les reglages de paie (rien de retroactif), et
    -- sans duree tranchee par la direction.
    v_partage := v_regle.politique_version IS NOT NULL AND NOT v_decide
      AND EXISTS (SELECT 1 FROM public.remplacements_seance x
                   WHERE x.session_id = p_seance
                     AND x.evenement IN ('remplacement_pris', 'remplacement_designe_admin'));
    -- PRESENCE-MINUTES : la duree tenue est celle ou l'enseignant effectif
    -- etait reellement connecte, jamais finance_started_at ; sans connexion
    -- mesuree (et sans decision de la direction), la seance part a la
    -- direction comme avant. PAIE-FENETRE : connexion DANS la fenetre payable.
    v_minutes_ens := CASE WHEN v_decide THEN NULL
                          WHEN v_partage THEN (SELECT coalesce(sum(y.minutes), 0)::integer
                                                 FROM private.h13_mesures(p_seance) y)
                          ELSE private.pai_minutes_enseignant(p_seance) END;
    IF (v_s.status = 'tech_failure' AND NOT v_decide)
       OR (v_decide AND (v_fin IS NULL OR v_fin <= v_debut))
       OR (NOT v_decide AND coalesce(v_minutes_ens, 0) <= 0) THEN
      PERFORM public.x217_mettre_en_file('prestation', p_seance::text, 'duree_indeterminee');
      RETURN NULL;
    END IF;
    SELECT g.type_public INTO v_public FROM public.groupes g WHERE g.id = v_s.groupe_id;
    v_taux := CASE v_public WHEN 'adulte' THEN p.taux_eleve_heure_adulte_mineur
                            ELSE p.taux_eleve_heure_enfant_mineur END;
    v_duree_due := CASE v_public WHEN 'adulte' THEN p.duree_due_adulte_minutes
                                 ELSE p.duree_due_enfant_minutes END;
    IF v_taux IS NULL THEN
      PERFORM public.x217_mettre_en_file('prestation', p_seance::text, 'regle_remuneration_absente');
      RETURN NULL;
    END IF;
    -- H13-PAIE : la duree qui donne droit au cours entier est le reglage de
    -- la direction, lu maintenant (session_paid_minimum_minutes pour les
    -- enfants, paie.duree_due_adulte_minutes pour les adultes), pour toute
    -- politique qui porte une duree due. Absent ou illisible : la seance
    -- part a la direction, jamais une valeur par defaut.
    IF v_duree_due IS NOT NULL THEN
      v_duree_due := private.h13_reglage(CASE v_public WHEN 'adulte' THEN 'paie.duree_due_adulte_minutes'
                                                       ELSE 'session_paid_minimum_minutes' END);
      IF v_duree_due IS NULL THEN
        PERFORM public.x217_mettre_en_file('prestation', p_seance::text, 'regle_remuneration_absente');
        RETURN NULL;
      END IF;
    END IF;
    v_tenues := CASE WHEN v_decide THEN extract(epoch FROM (v_fin - v_debut)) / 60
                     ELSE v_minutes_ens END;
    -- Duree due atteinte : toute la fenetre est payee. Sinon : les minutes
    -- tenues, jamais plus que la fenetre (une duree decidee par la direction
    -- est plafonnee de la meme facon).
    v_payees := CASE WHEN v_duree_due IS NULL OR v_tenues >= v_duree_due THEN v_fenetre
                     ELSE least(v_tenues, v_fenetre) END;

    IF v_regle.politique_version IS NULL THEN
      -- Versions sans reglages (v1 a v2.2.0) : l'ancien calcul, a l'identique.
      v_presents := private.pai_eleves_presents(p_seance);
      v_due := pg_catalog.round(v_taux * v_presents * v_payees / 60)::bigint;
    ELSE
      -- H13-PAIE : la presence minimale d'un eleve et la preuve d'une classe
      -- vide sont les reglages de la direction, lus maintenant. Absents ou
      -- illisibles : la seance part a la direction.
      v_presence := private.h13_reglage('paie.presence_eleve_minutes');
      v_classe_vide := private.h13_reglage('paie.classe_vide_minutes');
      IF v_presence IS NULL OR v_classe_vide IS NULL THEN
        PERFORM public.x217_mettre_en_file('prestation', p_seance::text, 'regle_remuneration_absente');
        RETURN NULL;
      END IF;
      v_regle.presence_minutes_min := v_presence;
      v_regle.classe_vide_preuve_minutes := v_classe_vide;
      -- PAIE-45-47 : somme des poids des eleves (present 1000, absent mois paye
      -- 500, absent mois non paye 0).
      SELECT count(*) FILTER (WHERE w.poids_pour_mille = 1000)::integer,
             coalesce(sum(w.poids_pour_mille), 0)::integer
        INTO v_nb_presents, v_poids_brut
        FROM private.pai_poids_eleves(p_seance, v_regle) w;
      v_poids := v_poids_brut;
      v_min_preuve := NULL;
      IF v_nb_presents > 0 THEN
        v_motif := 'normale';
      ELSIF v_poids_brut = 0 THEN
        v_motif := 'classe_absente_aucun_eleve_a_jour';
      ELSE
        -- Classe entiere absente avec au moins un eleve a jour : la preuve de
        -- presence de l'enseignant attendu a l'heure du debut (journal de la
        -- salle, H13-PAIE point 8).
        SELECT x.preuve, x.enseignant_minutes INTO v_preuve, v_min_preuve
          FROM private.pai_preuve_classe_vide(p_seance, v_regle,
                 CASE WHEN v_decide THEN v_tenues END) x;
        IF coalesce(v_preuve, false) THEN
          v_motif := 'classe_absente_comptee';
        ELSE
          v_motif := 'classe_absente_sans_preuve';
          v_poids := 0;
        END IF;
      END IF;
      v_due := pg_catalog.round(v_taux * v_poids * v_payees / 60000)::bigint;

      -- Les motifs, ecrits une seule fois avec l'argent (aucune relecture ne
      -- les change une fois le montant ecrit). H13-PAIE : avec la valeur
      -- employee de chaque reglage.
      IF NOT v_deja_ecrit THEN
        v_total_minutes := pg_catalog.round(v_payees)::integer;
        INSERT INTO public.paie_seances_motifs (session_id, politique_version, motif, enseignant_minutes,
            duree_source, fenetre_minutes, duree_due_minutes, minutes_mesurees, minutes_payees,
            presence_eleve_minutes, classe_vide_minutes)
        VALUES (p_seance, p.version, v_motif, v_min_preuve,
                CASE WHEN v_decide THEN 'decidee' WHEN v_partage THEN 'partagee' ELSE 'mesuree' END,
                pg_catalog.round(v_fenetre)::integer, v_duree_due,
                pg_catalog.floor(v_tenues)::integer, v_total_minutes, v_presence, v_classe_vide)
        ON CONFLICT (session_id) DO UPDATE
          SET politique_version = EXCLUDED.politique_version, motif = EXCLUDED.motif,
              enseignant_minutes = EXCLUDED.enseignant_minutes,
              duree_source = EXCLUDED.duree_source, fenetre_minutes = EXCLUDED.fenetre_minutes,
              duree_due_minutes = EXCLUDED.duree_due_minutes,
              minutes_mesurees = EXCLUDED.minutes_mesurees, minutes_payees = EXCLUDED.minutes_payees,
              presence_eleve_minutes = EXCLUDED.presence_eleve_minutes,
              classe_vide_minutes = EXCLUDED.classe_vide_minutes,
              ecrit_le = pg_catalog.clock_timestamp();
        INSERT INTO public.paie_seance_eleves
          (session_id, profile_id, motif, minutes, mois_paye, poids_pour_mille, part_mineur)
        SELECT p_seance, y.profile_id, y.motif, y.minutes, y.mois_paye, y.poids,
               y.base + CASE WHEN y.rang <= (v_due - pg_catalog.sum(y.base) OVER ()) THEN 1 ELSE 0 END
          FROM (
            SELECT z.profile_id, z.motif, z.minutes, z.mois_paye, z.poids,
                   CASE WHEN v_poids = 0 THEN 0::bigint
                        ELSE pg_catalog.floor(v_due::numeric * z.poids / v_poids)::bigint END AS base,
                   pg_catalog.row_number() OVER (ORDER BY z.poids DESC, z.profile_id) AS rang
              FROM (
                SELECT w.profile_id, w.motif, w.minutes, w.mois_paye,
                       CASE WHEN v_poids = 0 THEN 0 ELSE w.poids_pour_mille END AS poids
                  FROM private.pai_poids_eleves(p_seance, v_regle) w) z) y
        ON CONFLICT (session_id, profile_id) DO UPDATE
          SET motif = EXCLUDED.motif, minutes = EXCLUDED.minutes, mois_paye = EXCLUDED.mois_paye,
              poids_pour_mille = EXCLUDED.poids_pour_mille, part_mineur = EXCLUDED.part_mineur,
              ecrit_le = pg_catalog.clock_timestamp();
        -- H13-PAIE (point 8) : la part de chaque enseignant, au prorata de
        -- ses minutes mesurees ; minutes payees et montant repartis par le
        -- plus fort reste (les parts font exactement le montant du cours).
        IF v_partage THEN
          INSERT INTO public.paie_seance_enseignants
            (session_id, enseignant_id, role, minutes_mesurees, minutes_payees, part_mineur)
          SELECT p_seance, z.enseignant, z.role, z.minutes,
                 z.base_min + CASE WHEN z.rang_min <= v_total_minutes - pg_catalog.sum(z.base_min) OVER ()
                                   THEN 1 ELSE 0 END,
                 z.base_part + CASE WHEN z.rang_part <= v_due - pg_catalog.sum(z.base_part) OVER ()
                                    THEN 1 ELSE 0 END
            FROM (
              SELECT y.enseignant, y.role, y.minutes,
                     (v_total_minutes::bigint * y.minutes) / v_minutes_ens AS base_min,
                     (v_due * y.minutes) / v_minutes_ens AS base_part,
                     pg_catalog.row_number() OVER (
                       ORDER BY (v_total_minutes::bigint * y.minutes) % v_minutes_ens DESC,
                                y.minutes DESC, y.enseignant) AS rang_min,
                     pg_catalog.row_number() OVER (
                       ORDER BY (v_due * y.minutes) % v_minutes_ens DESC,
                                y.minutes DESC, y.enseignant) AS rang_part
                FROM private.h13_mesures(p_seance) y) z
          ON CONFLICT (session_id, enseignant_id) DO UPDATE
            SET role = EXCLUDED.role, minutes_mesurees = EXCLUDED.minutes_mesurees,
                minutes_payees = EXCLUDED.minutes_payees, part_mineur = EXCLUDED.part_mineur,
                ecrit_le = pg_catalog.clock_timestamp();
        END IF;
      END IF;
    END IF;
  END IF;

  IF v_due = 0 THEN
    RETURN 0;
  END IF;
  v_fin := coalesce(v_fin, v_s.finance_ended_at, v_s.ended_at);
  v_ref := public.x217_montant_ref(v_due, p.devise, v_fin);
  IF v_ref IS NULL OR v_ref <= 0 THEN
    PERFORM public.x217_mettre_en_file('prestation', p_seance::text, 'taux_change_absent');
    RETURN NULL;
  END IF;
  INSERT INTO public.tresorerie_mouvements (coffre, sens, montant_minor, devise, montant_ref_minor, devise_ref,
      survenu_le, transfert_id, source_type, regle, source_id)
  VALUES ('fonds_clients_engages', 'sortie', v_due, p.devise, v_ref, 'USD', v_fin,
          v_transfert, 'prestation', 'session_debit', p_seance::text),
         ('paie_a_decaisser', 'entree', v_due, p.devise, v_ref, 'USD', v_fin,
          v_transfert, 'prestation', 'remuneration_due', p_seance::text)
  ON CONFLICT (source_type, source_id, regle, coffre, sens) DO NOTHING;
  RETURN v_due;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 5. La preuve d'une classe vide : l'enseignant attendu a l'heure du debut
-- ---------------------------------------------------------------------------
SELECT pg_temp.h13_remplacer(
  'private.pai_preuve_classe_vide(uuid,public.politique_regles_paie,numeric)'::regprocedure,
  'p_seance, coalesce(private.c29_enseignant_effectif_session(p_seance), v_s.teacher_id),',
  'p_seance, private.h13_enseignant_attendu(p_seance) /* H13-PAIE : point 8 */,');

-- ---------------------------------------------------------------------------
-- 6. Les lecteurs : une ligne par enseignant compte, sa part et ses minutes
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.pai_releve_seances(p_debut timestamp with time zone, p_fin timestamp with time zone)
 RETURNS TABLE(seance uuid, enseignant uuid, groupe uuid, debut timestamp with time zone, minutes bigint, presents integer, inscrits integer, montant bigint, devise text, en_attente boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  -- H13-PAIE : une ligne par enseignant compte (cours partage, point 8),
  -- sinon l'enseignant effectif ; ses minutes et sa part.
  SELECT s.id, x.enseignant,
         s.groupe_id, s.started_at,
         x.minutes,
         private.pai_eleves_presents(s.id),
         (SELECT count(DISTINCT sp.profile_id)::integer FROM public.session_participants sp
           WHERE sp.session_id = s.id AND sp.role = 'student' AND sp.deleted_at IS NULL),
         CASE WHEN m.id IS NOT NULL AND NOT c.couvert THEN NULL
              ELSE private.h13_montant_enseignant(s.id, x.enseignant) END,
         m.devise,
         (m.id IS NULL AND EXISTS (
            SELECT 1 FROM public.tresorerie_a_reprendre a
             WHERE a.source_type = 'prestation' AND a.source_id = s.id::text AND a.traite_le IS NULL))
         OR (m.id IS NOT NULL AND NOT c.couvert)
    FROM public.sessions s
    LEFT JOIN public.tresorerie_mouvements m
      ON m.source_type = 'prestation' AND m.source_id = s.id::text
     AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree'
    CROSS JOIN LATERAL (SELECT private.cahier_semaine_couvert(s.id) AS couvert) c
    CROSS JOIN LATERAL private.h13_enseignants_seance(s.id) x
   WHERE s.groupe_id IS NOT NULL AND s.deleted_at IS NULL
     AND s.status IN ('ended', 'tech_failure')
     AND CASE WHEN m.id IS NOT NULL THEN m.survenu_le >= p_debut AND m.survenu_le < p_fin
              ELSE coalesce(s.finance_ended_at, s.ended_at) >= p_debut
               AND coalesce(s.finance_ended_at, s.ended_at) < p_fin END;
$function$;

CREATE OR REPLACE FUNCTION private.bf1_prestations(p_uid uuid, p_debut timestamp with time zone, p_fin timestamp with time zone)
 RETURNS TABLE(seance uuid, groupe uuid, minutes bigint, montant bigint, devise text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  -- H13-PAIE : la part et les minutes de cet enseignant (cours partage,
  -- point 8), sinon le cours entier pour l'enseignant effectif.
  SELECT s.id, s.groupe_id, x.minutes,
         private.h13_montant_enseignant(s.id, p_uid), m.devise
    FROM public.sessions s
    JOIN public.tresorerie_mouvements m
      ON m.source_type = 'prestation' AND m.source_id = s.id::text
     AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree'
    CROSS JOIN LATERAL private.h13_enseignants_seance(s.id) x
   WHERE s.groupe_id IS NOT NULL
     AND m.survenu_le >= p_debut AND m.survenu_le < p_fin
     AND x.enseignant = p_uid;
$function$;

-- Les minutes payees d'un enseignant pour un cours : sa ligne d'un cours
-- partage, sinon celles du cours (private.pai_minutes_payees).
CREATE OR REPLACE FUNCTION private.h13_minutes_payees_de(p_seance uuid, p_enseignant uuid, p public.politiques_commerciales)
RETURNS integer
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE
    WHEN t.total IS NULL THEN NULL
    WHEN mo.duree_source = 'partagee' THEN
      (SELECT e.minutes_payees FROM public.paie_seance_enseignants e
        WHERE e.session_id = p_seance AND e.enseignant_id = p_enseignant)
    ELSE t.total END
    FROM (SELECT private.pai_minutes_payees(p_seance, p) AS total) t
    LEFT JOIN public.paie_seances_motifs mo ON mo.session_id = p_seance;
$function$;

-- pai_minutes_payees : les minutes payees ecrites avec la paie, quand elles
-- le sont (H13) ; sinon le recalcul d'avant, garde de coherence comprise.
SELECT pg_temp.h13_remplacer(
  'private.pai_minutes_payees(uuid,public.politiques_commerciales)'::regprocedure,
  E'  v_fin timestamptz;\nBEGIN',
  E'  v_fin timestamptz;\n  v_ecrites integer; -- H13-PAIE\nBEGIN');
SELECT pg_temp.h13_remplacer(
  'private.pai_minutes_payees(uuid,public.politiques_commerciales)'::regprocedure,
  E'  SELECT f.minutes INTO v_fenetre FROM private.pai_fenetre(p_seance) f;\n  IF NOT coalesce(v_fenetre > 0, false) THEN\n    RETURN NULL;',
  E'  -- H13-PAIE : les minutes payees ecrites avec la paie (la valeur employee).\n  SELECT mo.minutes_payees INTO v_ecrites FROM public.paie_seances_motifs mo\n   WHERE mo.session_id = p_seance AND mo.minutes_payees IS NOT NULL;\n  IF v_ecrites IS NOT NULL THEN\n    RETURN v_ecrites;\n  END IF;\n  SELECT f.minutes INTO v_fenetre FROM private.pai_fenetre(p_seance) f;\n  IF NOT coalesce(v_fenetre > 0, false) THEN\n    RETURN NULL;');

-- mes_revenus_enseignant : la part et les minutes payees de l'enseignant.
SELECT pg_temp.h13_remplacer('public.mes_revenus_enseignant(date)'::regprocedure,
  'sum(coalesce(private.pai_minutes_payees(p.seance, v_pol), p.minutes))::bigint AS minutes',
  'sum(coalesce(private.h13_minutes_payees_de(p.seance, v_uid, v_pol), p.minutes))::bigint AS minutes /* H13-PAIE */');
SELECT pg_temp.h13_remplacer('public.mes_revenus_enseignant(date)'::regprocedure,
  'SELECT r.seance, r.groupe, r.debut, r.minutes, m.montant_minor + private.pai_correction_ecart(r.seance) AS montant,',
  'SELECT r.seance, r.groupe, r.debut, r.minutes, private.h13_montant_enseignant(r.seance, v_uid) AS montant, -- H13-PAIE');
SELECT pg_temp.h13_remplacer('public.mes_revenus_enseignant(date)'::regprocedure,
  'SELECT count(*) FILTER (WHERE private.pai_minutes_payees(p.seance, v_pol) IS NULL)::integer',
  'SELECT count(*) FILTER (WHERE private.h13_minutes_payees_de(p.seance, v_uid, v_pol) IS NULL)::integer -- H13-PAIE');

-- mes_revenus_mois_disponibles : un mois ou l'enseignant a une part.
SELECT pg_temp.h13_remplacer('public.mes_revenus_mois_disponibles()'::regprocedure,
  'AND coalesce(private.c29_enseignant_effectif_session(s.id), s.teacher_id) = v_uid',
  'AND EXISTS (SELECT 1 FROM private.h13_enseignants_seance(s.id) x WHERE x.enseignant = v_uid) -- H13-PAIE');

-- pai_points_manquants : le point de fin de seance reste a l'enseignant
-- effectif (point 8) ; un titulaire remplace n'est jamais en retard de point.
SELECT pg_temp.h13_remplacer('private.pai_points_manquants(uuid,date)'::regprocedure,
  E'     AND r.enseignant = p_enseignant\n',
  E'     AND r.enseignant = p_enseignant\n     AND r.enseignant = coalesce(private.c29_enseignant_effectif_session(r.seance), r.enseignant) -- H13-PAIE\n');

-- h1s_due_estimee (la proposition de la file) : les memes reglages.
SELECT pg_temp.h13_remplacer(
  'private.h1s_due_estimee(uuid,public.politiques_commerciales,numeric)'::regprocedure,
  E'  SELECT f.minutes INTO v_fenetre FROM private.pai_fenetre(p_seance) f;\n  IF taux IS NULL',
  E'  -- H13-PAIE : la duree due du reglage de la direction (absent : aucune estimation).\n  IF v_duree_due IS NOT NULL THEN\n    v_duree_due := private.h13_reglage(CASE v_public WHEN ''adulte'' THEN ''paie.duree_due_adulte_minutes''\n                                                     ELSE ''session_paid_minimum_minutes'' END);\n    IF v_duree_due IS NULL THEN\n      RETURN;\n    END IF;\n  END IF;\n  SELECT f.minutes INTO v_fenetre FROM private.pai_fenetre(p_seance) f;\n  IF taux IS NULL');
SELECT pg_temp.h13_remplacer(
  'private.h1s_due_estimee(uuid,public.politiques_commerciales,numeric)'::regprocedure,
  E'  IF v_regle.politique_version IS NULL THEN\n    presents := private.pai_eleves_presents(p_seance);',
  E'  IF v_regle.politique_version IS NOT NULL THEN -- H13-PAIE : les reglages de la direction\n    v_regle.presence_minutes_min := private.h13_reglage(''paie.presence_eleve_minutes'');\n    v_regle.classe_vide_preuve_minutes := private.h13_reglage(''paie.classe_vide_minutes'');\n    IF v_regle.presence_minutes_min IS NULL OR v_regle.classe_vide_preuve_minutes IS NULL THEN\n      RETURN;\n    END IF;\n  END IF;\n  IF v_regle.politique_version IS NULL THEN\n    presents := private.pai_eleves_presents(p_seance);');

-- mes_durees_payees_enseignant : les minutes de l'enseignant et la phrase du
-- cours (valeurs ecrites par le serveur).
CREATE OR REPLACE FUNCTION public.mes_durees_payees_enseignant(p_mois date DEFAULT NULL::date, p_enseignant uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_role text;
  v_cible uuid;
  v_zone text;
  v_mois date;
  v_debut timestamptz;
  v_fin timestamptz;
  v_pol public.politiques_commerciales;
  v_res jsonb;
BEGIN
  IF NOT coalesce(v_uid IS NOT NULL AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'durees payees reservees aux comptes valides' USING ERRCODE = '42501';
  END IF;
  v_role := public.app_role();
  IF v_role = 'teacher' THEN
    IF p_enseignant IS NOT NULL AND p_enseignant <> v_uid THEN
      RAISE EXCEPTION 'durees payees : seulement les siennes' USING ERRCODE = '42501';
    END IF;
    v_cible := v_uid;
  ELSIF v_role = 'admin' THEN
    IF p_enseignant IS NULL THEN
      RAISE EXCEPTION 'durees payees : enseignant a preciser' USING ERRCODE = '22023';
    END IF;
    v_cible := p_enseignant;
  ELSE
    RAISE EXCEPTION 'durees payees reservees a l''enseignant et a la direction'
      USING ERRCODE = '42501';
  END IF;

  IF pg_catalog.to_regprocedure('private.pai_fenetre(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.pai_minutes_enseignant(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.pai_minutes_payees(uuid,public.politiques_commerciales)') IS NULL THEN
    RAISE EXCEPTION 'durees payees : la fenetre payable (PAIE-FENETRE) ou 20261125310000 n''est pas installee'
      USING ERRCODE = '55000';
  END IF;

  v_zone := private.bf1_fuseau_comptable();
  v_mois := pg_catalog.date_trunc('month',
    coalesce(p_mois, (pg_catalog.now() AT TIME ZONE v_zone)::date))::date;
  v_debut := v_mois::timestamp AT TIME ZONE v_zone;
  v_fin := (v_mois + interval '1 month')::timestamp AT TIME ZONE v_zone;
  v_pol := private.pai_politique_au(v_mois);

  -- H13-PAIE : les minutes de cet enseignant (sa ligne d'un cours partage) et
  -- la phrase du cours, en valeurs ecrites avec la paie.
  WITH base AS (
    SELECT r.seance, r.debut,
           f.minutes AS fenetre,
           private.h13_minutes_mesurees_de(r.seance, v_cible) AS connectees,
           private.h13_minutes_payees_de(r.seance, v_cible, v_pol) AS payees
      FROM private.pai_releve_seances(v_debut, v_fin) r
      CROSS JOIN LATERAL private.pai_fenetre(r.seance) f
     WHERE r.enseignant = v_cible
  )
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'seanceId', b.seance,
           -- La regle est unique : private.pai_minutes_payees (20261125310000),
           -- garde de coherence comprise. null quand elle n'est pas affirmable.
           'minutesPayees', b.payees,
           'minutesConnectees', b.connectees,
           'fenetreMinutes', pg_catalog.round(b.fenetre)::integer,
           'duree', private.h13_duree_json(b.seance, v_cible, b.payees))
         ORDER BY b.debut DESC, b.seance), '[]'::jsonb)
    INTO v_res
    FROM base b;

  RETURN v_res;
END;
$function$;

-- mes_motifs_paie_enseignant : la valeur de chaque reglage employee pour le
-- cours, et la part des eleves dans le montant de cet enseignant.
CREATE OR REPLACE FUNCTION public.mes_motifs_paie_enseignant(p_mois date DEFAULT NULL::date, p_enseignant uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_role text;
  v_cible uuid;
  v_zone text;
  v_mois date;
  v_debut timestamptz;
  v_fin timestamptz;
  v_pol public.politiques_commerciales;
  v_regle public.politique_regles_paie;
  v_seances jsonb;
BEGIN
  IF NOT coalesce(v_uid IS NOT NULL AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'motifs de paie reserves aux comptes valides' USING ERRCODE = '42501';
  END IF;
  v_role := public.app_role();
  IF v_role = 'teacher' THEN
    IF p_enseignant IS NOT NULL AND p_enseignant <> v_uid THEN
      RAISE EXCEPTION 'motifs de paie : seulement les siens' USING ERRCODE = '42501';
    END IF;
    v_cible := v_uid;
  ELSIF v_role = 'admin' THEN
    IF p_enseignant IS NULL THEN
      RAISE EXCEPTION 'motifs de paie : enseignant a preciser' USING ERRCODE = '22023';
    END IF;
    v_cible := p_enseignant;
  ELSE
    RAISE EXCEPTION 'motifs de paie reserves a l''enseignant et a la direction' USING ERRCODE = '42501';
  END IF;

  v_zone := private.bf1_fuseau_comptable();
  v_mois := pg_catalog.date_trunc('month',
    coalesce(p_mois, (pg_catalog.now() AT TIME ZONE v_zone)::date))::date;
  v_debut := v_mois::timestamp AT TIME ZONE v_zone;
  v_fin := (v_mois + interval '1 month')::timestamp AT TIME ZONE v_zone;
  v_pol := private.pai_politique_au(v_mois);
  SELECT * INTO v_regle FROM public.politique_regles_paie g WHERE g.politique_version = v_pol.version;

  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'seanceId', r.seance,
           'motif', m.motif,
           'enseignantMinutes', m.enseignant_minutes,
           -- H13-PAIE : les reglages employes pour ce cours (null avant H13).
           'presenceMinutes', m.presence_eleve_minutes,
           'classeVideMinutes', m.classe_vide_minutes,
           'correction', private.pai_correction_json(r.seance, v_pol.devise),
           'eleves', coalesce((
             SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                      'eleveId', e.profile_id,
                      'motif', e.motif,
                      'minutes', e.minutes,
                      'poidsPourMille', e.poids_pour_mille,
                      'part', private.bf1_montant(pe.part_mineur, v_pol.devise))
                    ORDER BY e.poids_pour_mille DESC, e.profile_id)
               FROM public.paie_seance_eleves e
               JOIN private.h13_parts_eleves(r.seance, v_cible) pe ON pe.profile_id = e.profile_id
              WHERE e.session_id = r.seance), '[]'::jsonb))
           ORDER BY r.debut DESC, r.seance), '[]'::jsonb)
    INTO v_seances
    FROM private.pai_releve_seances(v_debut, v_fin) r
    JOIN public.paie_seances_motifs m ON m.session_id = r.seance
   WHERE r.enseignant = v_cible;

  RETURN pg_catalog.jsonb_build_object(
    -- H13-PAIE : la regle du mois dit les reglages en vigueur de la direction
    -- (chaque cours porte, lui, la valeur employee pour lui).
    'regle', CASE WHEN v_regle.politique_version IS NULL THEN NULL
                  ELSE pg_catalog.jsonb_build_object(
                    'presenceMinutes', coalesce(private.h13_reglage('paie.presence_eleve_minutes'),
                                                v_regle.presence_minutes_min),
                    'absentMoisPayePourMille', v_regle.absent_mois_paye_pour_mille,
                    'absentMoisNonPayePourMille', v_regle.absent_mois_non_paye_pour_mille,
                    'classeVideMinutes', coalesce(private.h13_reglage('paie.classe_vide_minutes'),
                                                  v_regle.classe_vide_preuve_minutes)) END,
    'seances', v_seances);
END;
$function$;

-- ---------------------------------------------------------------------------
-- 7. Droits : toute fonction H13 du schema private est fermee aux comptes
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
      'private.h13_minutes_de(uuid,uuid)', 'private.h13_mesures(uuid)',
      'private.h13_enseignant_attendu(uuid)', 'private.h13_enseignants_seance(uuid)',
      'private.h13_montant_enseignant(uuid,uuid)', 'private.h13_minutes_mesurees_de(uuid,uuid)',
      'private.h13_parts_eleves(uuid,uuid)', 'private.h13_duree_json(uuid,uuid,integer)',
      'private.h13_minutes_payees_de(uuid,uuid,public.politiques_commerciales)'] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_f);
  END LOOP;
END;
$droits$;

COMMENT ON FUNCTION private.pai_due_seance(uuid, public.politiques_commerciales) IS
  'PAIE-FENETRE, PAIE-45-47, H13 : montant du a l''enseignant pour une seance close, ecrit dans tresorerie_mouvements ; la duree due, la presence minimale d''un eleve et la preuve d''une classe vide sont les reglages de la direction lus au moment du compte (private.h13_reglage ; absents : la seance part a la direction), et la valeur employee est ecrite sur paie_seances_motifs ; un cours remplace en cours de route se partage au prorata des minutes de chaque enseignant (paie_seance_enseignants, DECISION-TARIFS point 8). Privee.';
COMMENT ON FUNCTION private.h13_reglage(text) IS
  'H13 : un reglage de paie de app_config (session_paid_minimum_minutes, paie.duree_due_adulte_minutes, paie.presence_eleve_minutes, paie.classe_vide_minutes, paie.contestation_jours), entier dans ses bornes (private.h13_bornes_reglage) ; null quand il est absent ou illisible, jamais une valeur par defaut. Privee.';

-- ---------------------------------------------------------------------------
-- 8. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
      'private.pai_due_seance(uuid,public.politiques_commerciales)',
      'private.pai_releve_seances(timestamptz,timestamptz)',
      'private.bf1_prestations(uuid,timestamptz,timestamptz)',
      'public.mes_revenus_enseignant(date)', 'public.mes_motifs_paie_enseignant(date,uuid)',
      'public.mes_durees_payees_enseignant(date,uuid)', 'public.mes_revenus_mois_disponibles()',
      'private.pai_minutes_payees(uuid,public.politiques_commerciales)',
      'private.pai_preuve_classe_vide(uuid,public.politique_regles_paie,numeric)',
      'private.pai_points_manquants(uuid,date)',
      'private.h1s_due_estimee(uuid,public.politiques_commerciales,numeric)'] LOOP
    IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(pg_catalog.to_regprocedure(v_f)), 'H13-PAIE') = 0 THEN
      RAISE EXCEPTION 'H13 postflight : % sans la marque H13-PAIE', v_f;
    END IF;
  END LOOP;
  -- Les quatre reglages se lisent.
  IF private.h13_reglage('session_paid_minimum_minutes') IS NULL
     OR private.h13_reglage('paie.duree_due_adulte_minutes') IS NULL
     OR private.h13_reglage('paie.presence_eleve_minutes') IS NULL
     OR private.h13_reglage('paie.classe_vide_minutes') IS NULL THEN
    RAISE EXCEPTION 'H13 postflight : un reglage de paie est absent ou illisible';
  END IF;
  -- Le declencheur est pose.
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgrelid = 'public.app_config'::pg_catalog.regclass
                    AND t.tgname = 'app_config_paie_reglages_h13') THEN
    RAISE EXCEPTION 'H13 postflight : declencheur app_config_paie_reglages_h13 absent';
  END IF;
  -- La table nouvelle est fermee.
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c
           WHERE c.oid = 'public.paie_seance_enseignants'::pg_catalog.regclass)
     OR pg_catalog.has_table_privilege('authenticated', 'public.paie_seance_enseignants', 'SELECT')
     OR pg_catalog.has_table_privilege('anon', 'public.paie_seance_enseignants', 'SELECT') THEN
    RAISE EXCEPTION 'H13 postflight : paie_seance_enseignants ouverte aux comptes';
  END IF;
  -- Aucune fonction privee H13 executable par un compte ; les lectures de
  -- l'enseignant le restent, jamais pour anon.
  IF pg_catalog.has_function_privilege('authenticated', 'private.h13_reglage(text)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.h13_mesures(uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.h13_montant_enseignant(uuid,uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.h13_duree_json(uuid,uuid,integer)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.h13_valider_reglage()', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.pai_due_seance(uuid,public.politiques_commerciales)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.mes_durees_payees_enseignant(date,uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.mes_motifs_paie_enseignant(date,uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.mes_revenus_enseignant(date)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.mes_durees_payees_enseignant(date,uuid)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.mes_motifs_paie_enseignant(date,uuid)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.mes_revenus_enseignant(date)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.mes_revenus_mois_disponibles()', 'EXECUTE') THEN
    RAISE EXCEPTION 'H13 postflight : droits des fonctions inattendus';
  END IF;
END;
$postflight$;
