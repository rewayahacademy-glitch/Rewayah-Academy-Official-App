-- CL-SANS-PROF (2/2, 03/12/2026) : A8, aucune facture pour une classe qui attend son premier enseignant.
-- Decision retenue (docs/current/GESTION-ELEVES/DECISIONS-ARBITREES-2026-11-28.md, A1 a A10 du paragraphe 11 de
-- ETUDE-DOMAINE.md) : "A8. Classe sans enseignant. Recommande : aucune facture tant que la classe n'a pas eu sa premiere
-- seance." A5 (retenue aussi) : "Premier paiement avant le premier cours."
--
-- Le defaut, sans ce fichier : un eleve place dans une classe sans enseignant (20261210208000) est facture des le
-- lendemain par l'emission quotidienne du mois courant (private.fac_emission_planifiee, RIEN-DE-GRATUIT 20261204100000),
-- puisque private.fac_emettre_facture ne demande qu'une adhesion ; et sa premiere facture compte, au prorata, les
-- creneaux du mois depuis son entree, alors qu'aucune seance n'existe avant l'affectation de l'enseignant.
--
-- Lecture des deux decisions ensemble (a confirmer par le directeur, voir "non prouve") : une classe "attend son premier
-- enseignant" tant qu'elle n'a pas d'enseignant ET n'a jamais tenu de seance (private.fac_seance_tenue : en cours,
-- terminee, eleve absent). Tant qu'elle attend, aucune facture (A8). Des que l'enseignant est affecte, la regle de
-- toujours s'applique (A5) : l'emission quotidienne emet la facture le jour meme ou le lendemain, avant le premier cours ;
-- et cette premiere facture ne compte aucun creneau d'avant l'affectation (les seances naissent a l'affectation).
--
-- Aucun etat nouveau de la classe : 'en_attente_enseignant' reste le seul. Ce fichier note seulement QUAND une classe
-- sans enseignant en recoit un (une date, pas un etat), pour borner le prorata. Une classe nee avec son enseignant n'a
-- aucune ligne : son calcul ne change pas.
--
-- Ce que pose ce fichier :
--   1. private.cl_affectations_enseignant (groupe_id, affecte_le) : la derniere affectation d'un enseignant a une classe
--      qui n'en avait pas. RLS active, sans policy, aucun droit client (comme les autres tables de private). Aucune cle
--      etrangere : une classe effacee garde sa ligne, sans effet (aucune adhesion ne la lit plus).
--   2. private.cl_noter_affectation_enseignant() et le declencheur cl_noter_affectation_enseignant sur public.groupes :
--      AFTER UPDATE OF teacher_id, seulement quand l'ancien enseignant est vide et le nouveau present (quel que soit le
--      chemin : affecter_enseignant_classe_c11bis par changer_enseignant_classe, ou un autre). Il ecrit la date du moment.
--   3. private.cl_attend_premier_enseignant(classe) : vrai si la classe n'a pas d'enseignant et n'a jamais tenu de seance.
--      Une classe dont l'enseignant part apres des seances tenues n'attend pas son PREMIER enseignant : elle reste
--      facturee comme aujourd'hui.
--   4. private.cl_adhesion_facturable(profil, mois) : vrai si le profil a, ce mois-la, une adhesion (meme fenetre que
--      private.fac_adhesion) dans une classe qui n'attend pas son premier enseignant. Toutes les adhesions du mois
--      comptent : un eleve qui quitte en cours de mois une classe tenue pour une classe sans enseignant reste facture ce
--      mois-la (A3 : transfert en cours de mois, meme prix).
--   5. private.cl_debut_prorata(classe, entree) : le plus tard de l'entree de l'eleve et de l'affectation notee en 1.
--   6. private.fac_emettre_facture (retouche par ancre) : rend false, comme pour "rien a emettre", quand le profil n'a
--      aucune adhesion facturable ce mois-la.
--   7. private.fac_mensualite (retouche par ancre, premier mois sans essai, branche D1) : le prorata compte les creneaux a
--      partir de cl_debut_prorata ; "Debut le" (entree_le) dit ce jour-la.
--   8. private.rch_prorata_info (retouche par ancre) : l'explication du prorata montree a la famille ("Debut le ... :
--      x seances sur y", rch_dette) suit le meme debut, pour dire le meme chiffre que la facture.
--
-- Lecteurs (B1) :
--   * private.fac_emettre_facture : fac_emettre_factures_du_mois (emission quotidienne et geste de la direction),
--     fac_premier_paiement_a_l_entree (si paiement.premier_avant_cours est vrai ; faux dans le depot),
--     fac_crediter_paiement, demander_paiement_maintenant, recharge_evenement_stripe. Tous traitent deja false (rien a
--     emettre) : le credit reste au portefeuille, finance quand la facture sera emise (fac_financer_profil).
--   * private.fac_mensualite : fac_emettre_facture, bf1_finance_profil et rch_dette (apercus) ; ils suivent le meme calcul.
--   * private.rch_prorata_info : rch_dette seul.
--   * Le declencheur ecrit une ligne a chaque affectation d'une classe sans enseignant ; il ne lit rien et ne bloque rien.
--   * Non touches, a savoir : fac_adhesion (lue aussi par fac_traiter_relances, rch_dette, bf1_finance_profil) ;
--     fac_etat_paiement dit toujours "a_payer" pour un profil jamais facture ni paye, classe sans enseignant ou non
--     (comportement d'avant ce lot).
--
-- CE QUI EST FAUX, INCONNU OU NON PROUVE
--   * La lecture A5 + A8 ci-dessus est celle de l'agent : si le directeur veut "aucune facture avant la premiere seance
--     TENUE" meme apres l'affectation, il faut un autre lot (la facture partirait apres le premier cours, contre A5).
--   * Un eleve deja facture auparavant (pas un premier mois) qui n'est que dans une classe sans enseignant : aucune facture
--     tant qu'elle attend ; le mois de l'affectation, sa facture est entiere (le prorata n'existe que pour le premier mois,
--     regle d'avant ce lot).
--   * Une classe sans enseignant affectee AVANT l'installation n'a pas de ligne en 1 : ses premieres factures restent
--     calculees depuis l'entree (comportement d'avant). Un eleve deja facture avant l'installation dans une classe
--     affectee apres verrait, dans l'explication (8), un debut different de sa facture : le pilote peut compter ces cas
--     en production avant d'installer (adhesions ouvertes dans une classe sans enseignant ayant deja une facture).
--   * md5 de production des trois fonctions non relus (aucune lecture de la production dans ce lot) : le preflight arrete
--     l'installation s'ils different de la derniere definition du depot.
--
-- Preflight : md5(prosrc) de la derniere definition du depot (main b388bda267, rejoue sur un Postgres nu le 03/12) :
-- fac_emettre_facture 625bd43b12d1a8d2179a4bdda309c5e4 (celui de 20261210198300), fac_mensualite
-- 6a8f31d2d964b40353cfc4824c821049, rch_prorata_info 029c6dd7de152a8123d26728d0eab804. Apres : md5 attendus au
-- postflight. CREATE OR REPLACE garde proprietaire, droits et l'absence de commentaire ; droits redits et verifies
-- (postgres seul). Aucune donnee de personne touchee a l'installation (la table nait vide).
-- MOTS D'EFFACEMENT : 0. Sans BEGIN ni COMMIT de premier niveau. Aucun caractere non ASCII dans ce fichier.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_ligne record;
BEGIN
  FOR v_ligne IN
    SELECT * FROM (VALUES
      ('private.fac_emettre_facture(uuid,date,uuid)', '625bd43b12d1a8d2179a4bdda309c5e4'),
      ('private.fac_mensualite(uuid,date,public.politiques_commerciales,integer,boolean)', '6a8f31d2d964b40353cfc4824c821049'),
      ('private.rch_prorata_info(uuid,date)', '029c6dd7de152a8123d26728d0eab804')
    ) AS x(f, avant)
  LOOP
    IF pg_catalog.to_regprocedure(v_ligne.f) IS NULL THEN
      RAISE EXCEPTION 'CL-SANS-PROF A8 : % est absente', v_ligne.f;
    END IF;
    IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
         WHERE p.oid = pg_catalog.to_regprocedure(v_ligne.f)) IS DISTINCT FROM v_ligne.avant THEN
      RAISE EXCEPTION 'CL-SANS-PROF A8 : % n''est plus celle relue (md5 du prosrc), relire avant d''installer', v_ligne.f;
    END IF;
  END LOOP;
  IF pg_catalog.to_regprocedure('private.fac_seance_tenue(public.session_status)') IS NULL
     OR pg_catalog.to_regprocedure('private.rch_seances_mois(uuid,date)') IS NULL THEN
    RAISE EXCEPTION 'CL-SANS-PROF A8 : fac_seance_tenue ou rch_seances_mois manque';
  END IF;
  IF pg_catalog.to_regprocedure('public.classes_attente_enseignant_foyer()') IS NULL THEN
    RAISE EXCEPTION 'CL-SANS-PROF A8 : installer d''abord 20261210208000';
  END IF;
  IF pg_catalog.to_regclass('private.cl_affectations_enseignant') IS NOT NULL
     OR pg_catalog.to_regprocedure('private.cl_adhesion_facturable(uuid,date)') IS NOT NULL
     OR EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                 WHERE t.tgrelid = 'public.groupes'::pg_catalog.regclass
                   AND t.tgname = 'cl_noter_affectation_enseignant') THEN
    RAISE EXCEPTION 'CL-SANS-PROF A8 : deja installe';
  END IF;
END
$preflight$;

CREATE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
                 / pg_catalog.length(p_avant);
BEGIN
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'CL-SANS-PROF A8 : ancre % trouvee % fois (une attendue)', p_nom, v_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

-- ---------------------------------------------------------------------------
-- 1 et 2. La date d'affectation d'une classe sans enseignant, et son declencheur
-- ---------------------------------------------------------------------------
CREATE TABLE private.cl_affectations_enseignant (
  groupe_id uuid PRIMARY KEY,
  affecte_le timestamptz NOT NULL
);
ALTER TABLE private.cl_affectations_enseignant OWNER TO postgres;
ALTER TABLE private.cl_affectations_enseignant ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.cl_affectations_enseignant FROM PUBLIC;
DO $table_droits$
DECLARE
  v_role text;
BEGIN
  FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON TABLE private.cl_affectations_enseignant FROM %I', v_role);
    END IF;
  END LOOP;
END
$table_droits$;
COMMENT ON TABLE private.cl_affectations_enseignant IS
  'CL-SANS-PROF A8 (20261210208100) : derniere affectation d''un enseignant a une classe qui n''en avait pas. Borne le prorata de la premiere facture (private.cl_debut_prorata). RLS active, sans policy, aucun droit client.';

CREATE FUNCTION private.cl_noter_affectation_enseignant()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  INSERT INTO private.cl_affectations_enseignant (groupe_id, affecte_le)
  VALUES (NEW.id, pg_catalog.now())
  ON CONFLICT (groupe_id) DO UPDATE SET affecte_le = EXCLUDED.affecte_le;
  RETURN NULL;
END;
$function$;

CREATE TRIGGER cl_noter_affectation_enseignant
  AFTER UPDATE OF teacher_id ON public.groupes
  FOR EACH ROW
  WHEN (OLD.teacher_id IS NULL AND NEW.teacher_id IS NOT NULL)
  EXECUTE FUNCTION private.cl_noter_affectation_enseignant();

-- ---------------------------------------------------------------------------
-- 3 a 5. Les trois aides
-- ---------------------------------------------------------------------------
CREATE FUNCTION private.cl_attend_premier_enseignant(p_classe uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce((
    SELECT g.teacher_id IS NULL
           AND NOT EXISTS (SELECT 1 FROM public.sessions s
                            WHERE s.groupe_id = g.id AND s.deleted_at IS NULL
                              AND private.fac_seance_tenue(s.status))
      FROM public.groupes g WHERE g.id = p_classe), false);
$function$;

CREATE FUNCTION private.cl_adhesion_facturable(p_profil uuid, p_mois date)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.groupe_membres m
      JOIN public.groupes g ON g.id = m.groupe_id
     WHERE m.student_id = p_profil
       AND m.joined_at < (p_mois + interval '1 month')
       AND (m.left_at IS NULL OR m.left_at >= p_mois)
       AND (g.ended_at IS NULL OR g.ended_at >= p_mois)
       AND NOT private.cl_attend_premier_enseignant(g.id));
$function$;

CREATE FUNCTION private.cl_debut_prorata(p_classe uuid, p_entree timestamptz)
RETURNS timestamptz
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT greatest(coalesce(p_entree, '-infinity'::timestamptz),
                  coalesce((SELECT a.affecte_le FROM private.cl_affectations_enseignant a
                             WHERE a.groupe_id = p_classe), '-infinity'::timestamptz));
$function$;

-- ---------------------------------------------------------------------------
-- 6. private.fac_emettre_facture : rien a emettre tant que toutes les classes du mois attendent leur premier enseignant
-- ---------------------------------------------------------------------------
DO $emettre$
DECLARE
  v_f constant pg_catalog.regprocedure := 'private.fac_emettre_facture(uuid,date,uuid)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
$a$  IF v_foyer IS NULL OR (private.fac_adhesion(p_profil, p_mois)).id IS NULL
     OR private.fac_en_essai(p_profil, v_p) THEN
    RETURN false;
  END IF;
$a$,
$b$  -- CL-SANS-PROF (A8, 20261210208100) : aucune facture tant que les classes du profil ce mois-la attendent toutes leur
  -- premier enseignant (aucun enseignant, aucune seance tenue). L'enseignant affecte, l'emission quotidienne facture.
  IF v_foyer IS NULL OR (private.fac_adhesion(p_profil, p_mois)).id IS NULL
     OR private.fac_en_essai(p_profil, v_p)
     OR NOT private.cl_adhesion_facturable(p_profil, p_mois) THEN
    RETURN false;
  END IF;
$b$,
    'emettre:adhesion facturable');
  EXECUTE v_def;
END
$emettre$;

-- ---------------------------------------------------------------------------
-- 7. private.fac_mensualite : le premier mois ne compte aucun creneau d'avant l'affectation de l'enseignant
-- ---------------------------------------------------------------------------
DO $mensualite$
DECLARE
  v_f constant pg_catalog.regprocedure :=
    'private.fac_mensualite(uuid,date,public.politiques_commerciales,integer,boolean)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
$a$  v_info jsonb := '{}'::jsonb;
$a$,
$b$  v_info jsonb := '{}'::jsonb;
  v_debut timestamptz;
$b$,
    'mensualite:declaration');
  v_def := pg_temp.remplacer(v_def,
$a$      SELECT count(*), (count(*) FILTER (WHERE s.debut >= coalesce(v_adh.joined_at, '-infinity'::timestamptz)))
        INTO v_o, v_e
        FROM private.rch_seances_mois(v_adh.groupe_id, p_mois) s;
      v_info := pg_catalog.jsonb_build_object(
        'entree_le', pg_catalog.to_char((v_adh.joined_at AT TIME ZONE private.bf1_fuseau_comptable())::date, 'YYYY-MM-DD'),
$a$,
$b$      -- CL-SANS-PROF (A8, 20261210208100) : aucun creneau facture avant l'affectation de l'enseignant d'une classe nee
      -- sans lui (ses seances naissent a l'affectation). Classe nee avec son enseignant : le debut reste l'entree.
      v_debut := private.cl_debut_prorata(v_adh.groupe_id, v_adh.joined_at);
      SELECT count(*), (count(*) FILTER (WHERE s.debut >= v_debut))
        INTO v_o, v_e
        FROM private.rch_seances_mois(v_adh.groupe_id, p_mois) s;
      v_info := pg_catalog.jsonb_build_object(
        'entree_le', pg_catalog.to_char((v_debut AT TIME ZONE private.bf1_fuseau_comptable())::date, 'YYYY-MM-DD'),
$b$,
    'mensualite:debut du prorata');
  EXECUTE v_def;
END
$mensualite$;

-- ---------------------------------------------------------------------------
-- 8. private.rch_prorata_info : l'explication montree a la famille suit le meme debut que la facture
-- ---------------------------------------------------------------------------
DO $prorata_info$
DECLARE
  v_f constant pg_catalog.regprocedure := 'private.rch_prorata_info(uuid,date)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
$a$  v_e integer;
BEGIN
$a$,
$b$  v_e integer;
  v_debut timestamptz;
BEGIN
$b$,
    'prorata_info:declaration');
  v_def := pg_temp.remplacer(v_def,
$a$  SELECT count(*)::integer, (count(*) FILTER (WHERE s.debut >= v_adh.joined_at))::integer
    INTO v_o, v_e
    FROM private.rch_seances_mois(v_adh.groupe_id, p_mois) s;
  RETURN pg_catalog.jsonb_build_object(
    'entreeLe', pg_catalog.to_char((v_adh.joined_at AT TIME ZONE private.bf1_fuseau_comptable())::date, 'YYYY-MM-DD'),
$a$,
$b$  -- CL-SANS-PROF (A8, 20261210208100) : meme debut que private.fac_mensualite (l'entree, ou l'affectation de
  -- l'enseignant d'une classe nee sans lui si elle est plus tard).
  v_debut := private.cl_debut_prorata(v_adh.groupe_id, v_adh.joined_at);
  SELECT count(*)::integer, (count(*) FILTER (WHERE s.debut >= v_debut))::integer
    INTO v_o, v_e
    FROM private.rch_seances_mois(v_adh.groupe_id, p_mois) s;
  RETURN pg_catalog.jsonb_build_object(
    'entreeLe', pg_catalog.to_char((v_debut AT TIME ZONE private.bf1_fuseau_comptable())::date, 'YYYY-MM-DD'),
$b$,
    'prorata_info:debut');
  EXECUTE v_def;
END
$prorata_info$;

-- ---------------------------------------------------------------------------
-- 9. Proprietaire et droits : postgres seul, aucun role de l'API
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.cl_noter_affectation_enseignant()'::pg_catalog.regprocedure,
    'private.cl_attend_premier_enseignant(uuid)'::pg_catalog.regprocedure,
    'private.cl_adhesion_facturable(uuid,date)'::pg_catalog.regprocedure,
    'private.cl_debut_prorata(uuid,timestamptz)'::pg_catalog.regprocedure,
    'private.fac_emettre_facture(uuid,date,uuid)'::pg_catalog.regprocedure,
    'private.fac_mensualite(uuid,date,public.politiques_commerciales,integer,boolean)'::pg_catalog.regprocedure,
    'private.rch_prorata_info(uuid,date)'::pg_catalog.regprocedure
  ] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
    FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
      END IF;
    END LOOP;
  END LOOP;
END
$droits$;

COMMENT ON FUNCTION private.cl_noter_affectation_enseignant() IS
  'CL-SANS-PROF A8: guard_type=TRIGGER; owner=postgres; search_path=""; date=2026-12-03. Note dans private.cl_affectations_enseignant la date ou une classe sans enseignant en recoit un.';
COMMENT ON FUNCTION private.cl_attend_premier_enseignant(uuid) IS
  'CL-SANS-PROF A8: guard_type=PRIVATE_HELPER; owner=postgres; search_path=""; date=2026-12-03. Vrai si la classe n''a pas d''enseignant et n''a jamais tenu de seance.';
COMMENT ON FUNCTION private.cl_adhesion_facturable(uuid,date) IS
  'CL-SANS-PROF A8: guard_type=PRIVATE_HELPER; owner=postgres; search_path=""; date=2026-12-03. Vrai si le profil a ce mois-la une adhesion dans une classe qui n''attend pas son premier enseignant.';
COMMENT ON FUNCTION private.cl_debut_prorata(uuid,timestamptz) IS
  'CL-SANS-PROF A8: guard_type=PRIVATE_HELPER; owner=postgres; search_path=""; date=2026-12-03. Debut du prorata de la premiere facture : le plus tard de l''entree et de l''affectation notee de l''enseignant.';

-- ---------------------------------------------------------------------------
-- 10. Postflight : table, declencheur, attributs, droits, chaque retouche et elle seule (md5 du prosrc)
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_ligne record;
  v_src text;
  v_role text;
  v_def text;
BEGIN
  -- La table : RLS active sans FORCE, aucune policy, aucun droit pour un autre role que son proprietaire.
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_class c
                  WHERE c.oid = 'private.cl_affectations_enseignant'::pg_catalog.regclass
                    AND c.relrowsecurity AND NOT c.relforcerowsecurity
                    AND c.relowner = 'postgres'::pg_catalog.regrole)
     OR EXISTS (SELECT 1 FROM pg_catalog.pg_policies p
                 WHERE p.schemaname = 'private' AND p.tablename = 'cl_affectations_enseignant')
     OR EXISTS (SELECT 1 FROM pg_catalog.pg_class c,
                       pg_catalog.aclexplode(coalesce(c.relacl, pg_catalog.acldefault('r', c.relowner))) a
                 WHERE c.oid = 'private.cl_affectations_enseignant'::pg_catalog.regclass
                   AND a.grantee <> c.relowner) THEN
    RAISE EXCEPTION 'CL-SANS-PROF A8 : private.cl_affectations_enseignant n''a pas sa RLS ou porte un droit client';
  END IF;
  -- Le declencheur : apres la mise a jour de teacher_id, de vide a present seulement.
  SELECT pg_catalog.pg_get_triggerdef(t.oid) INTO v_def FROM pg_catalog.pg_trigger t
   WHERE t.tgrelid = 'public.groupes'::pg_catalog.regclass AND t.tgname = 'cl_noter_affectation_enseignant'
     AND t.tgenabled = 'O';
  IF v_def IS NULL
     OR pg_catalog.strpos(v_def, 'AFTER UPDATE OF teacher_id ON public.groupes FOR EACH ROW') = 0
     OR pg_catalog.strpos(v_def, 'WHEN (((old.teacher_id IS NULL) AND (new.teacher_id IS NOT NULL)))') = 0
     OR pg_catalog.strpos(v_def, 'EXECUTE FUNCTION private.cl_noter_affectation_enseignant()') = 0 THEN
    RAISE EXCEPTION 'CL-SANS-PROF A8 : declencheur cl_noter_affectation_enseignant inattendu : %', v_def;
  END IF;
  FOR v_ligne IN
    SELECT * FROM (VALUES
      ('private.fac_emettre_facture(uuid,date,uuid)', 'plpgsql', 'v', '3d2f2e5a8c2dff887fc8fd3e8ad28add',
       'OR NOT private.cl_adhesion_facturable(p_profil, p_mois) THEN'),
      ('private.fac_mensualite(uuid,date,public.politiques_commerciales,integer,boolean)', 'plpgsql', 's', 'f11f449ac7d32c8f6be99c954057c9ee',
       'v_debut := private.cl_debut_prorata(v_adh.groupe_id, v_adh.joined_at);'),
      ('private.rch_prorata_info(uuid,date)', 'plpgsql', 's', '5236f2070e2a76c00ea2d52c1f6f66d1',
       'v_debut := private.cl_debut_prorata(v_adh.groupe_id, v_adh.joined_at);'),
      ('private.cl_noter_affectation_enseignant()', 'plpgsql', 'v', NULL, 'ON CONFLICT (groupe_id) DO UPDATE'),
      ('private.cl_attend_premier_enseignant(uuid)', 'sql', 's', NULL, 'private.fac_seance_tenue(s.status)'),
      ('private.cl_adhesion_facturable(uuid,date)', 'sql', 's', NULL, 'private.cl_attend_premier_enseignant(g.id)'),
      ('private.cl_debut_prorata(uuid,timestamptz)', 'sql', 's', NULL, 'private.cl_affectations_enseignant a')
    ) AS x(f, langue, volatilite, apres, marque)
  LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = pg_catalog.to_regprocedure(v_ligne.f) AND p.prosecdef
                      AND p.provolatile = v_ligne.volatilite
                      AND p.prolang = (SELECT l.oid FROM pg_catalog.pg_language l WHERE l.lanname = v_ligne.langue)
                      AND p.proowner = 'postgres'::pg_catalog.regrole
                      AND p.proconfig = ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'CL-SANS-PROF A8 : % n''a pas ses attributs (langue, volatilite, DEFINER, postgres, search_path vide)', v_ligne.f;
    END IF;
    IF (SELECT p.proacl::text FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v_ligne.f))
       IS DISTINCT FROM '{postgres=X/postgres}' THEN
      RAISE EXCEPTION 'CL-SANS-PROF A8 : droits inattendus sur %', v_ligne.f;
    END IF;
    FOREACH v_role IN ARRAY ARRAY['public', 'anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      IF (v_role = 'public' OR EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role))
         AND pg_catalog.has_function_privilege(v_role, pg_catalog.to_regprocedure(v_ligne.f), 'EXECUTE') THEN
        RAISE EXCEPTION 'CL-SANS-PROF A8 : % peut executer %', v_role, v_ligne.f;
      END IF;
    END LOOP;
    SELECT p.prosrc INTO v_src FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v_ligne.f);
    -- ASCII : les fonctions nouvelles seulement (fac_mensualite porte deja des guillemets francais dans un commentaire,
    -- Lot A) ; le md5 fixe le corps des fonctions retouchees au caractere pres.
    IF v_ligne.apres IS NULL AND v_src ~ '[^[:ascii:]]' THEN
      RAISE EXCEPTION 'CL-SANS-PROF A8 : % porte un caractere non ASCII dans son code', v_ligne.f;
    END IF;
    IF pg_catalog.strpos(v_src, v_ligne.marque) = 0 THEN
      RAISE EXCEPTION 'CL-SANS-PROF A8 : la retouche de % n''a pas pris', v_ligne.f;
    END IF;
    IF v_ligne.apres IS NOT NULL AND pg_catalog.md5(v_src) IS DISTINCT FROM v_ligne.apres THEN
      RAISE EXCEPTION 'CL-SANS-PROF A8 : corps de % inattendu apres la retouche (md5 %)', v_ligne.f, pg_catalog.md5(v_src);
    END IF;
  END LOOP;
END
$postflight$;
