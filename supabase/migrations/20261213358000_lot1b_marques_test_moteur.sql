-- LOT 1-B (13/12/2026), ligne 3 de l'inventaire, branchee sur la marque du lot 1-A (20261213300000_lot1a_marques_test,
-- PR #946) : les comptes et les classes de test sortent des moteurs.
--   * private.moteur_comptes_test (point d'appel de 20261213350000) rend la liste des comptes de test, et
--     private.moteur_classes_test celle des classes de test, chacune lue UNE fois par appel du moteur. Elles disent la
--     meme chose que private.est_compte_test et private.est_classe_test (lot 1-A), en une requete d'ensemble : appeler
--     ces deux fonctions ligne a ligne coutait 0,45 ms par ligne (scenarios_cl_s2 : 25 s -> 50 s), soit plus de 2 s
--     pour 5 000 eleves. Le scenario T1 verifie l'egalite des deux lectures ; si le lot 1-A change sa regle, ces deux
--     listes changent avec elle ;
--   * les classes de test sortent des propositions : private.moteur_classer (classes_conseillees, vitrine) les ecarte,
--     sauf pour un sujet qui est lui-meme un compte de test (scenarios_lot1a_seuil T3 : une famille d'essai voit encore
--     la classe d'essai) ; public.regroupements_conseilles ne les propose plus comme classe a completer.
--     private.moteur_classes reste la liste de toutes les classes ouvertes : le moteur des enseignants y lit la charge
--     et les heures reelles d'un enseignant, classes d'essai comprises ;
--   * private.moteur_sujets ecarte les comptes de test des listes (univers « tous » et « sans_classe », eleves et
--     apprenants de demandes) ; un sujet nomme (univers « ids ») est toujours lu, pour qu'une fiche reste lisible ;
--   * repli 3 -> 4 de groupe.minimum_lancement dans private.moteur_classer et public.regroupements_conseilles (le
--     reglage vaut 4 en production ; le repli ne joue que s'il manque).
-- Retouches PAR ANCRAGE (chaque ancre doit etre trouvee le nombre de fois attendu, sinon la migration s'arrete).
-- Additive, sans effacement, sans BEGIN ni COMMIT.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.est_compte_test(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.est_classe_test(uuid)') IS NULL THEN
    RAISE EXCEPTION 'LOT1B : installer d''abord 20261213300000 (lot 1-A, marques de test)';
  END IF;
  IF pg_catalog.to_regprocedure('private.moteur_comptes_test()') IS NULL THEN
    RAISE EXCEPTION 'LOT1B : installer d''abord 20261213350000';
  END IF;
END
$preflight$;

-- Miroir d'ensemble de private.est_compte_test : le compte marque, ou un membre d'un foyer dont le titulaire est marque.
CREATE OR REPLACE FUNCTION private.moteur_comptes_test()
RETURNS uuid[]
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(pg_catalog.array_agg(DISTINCT x.id), '{}'::uuid[]) FROM (
    SELECT m.objet_id AS id FROM private.marques_test m WHERE m.sorte = 'compte' AND m.retiree_le IS NULL
    UNION
    SELECT p.id FROM public.profiles p
      JOIN public.households h ON h.id = p.household_id
      JOIN private.marques_test m ON m.sorte = 'compte' AND m.objet_id = h.primary_guardian_id AND m.retiree_le IS NULL) x;
$function$;
REVOKE ALL ON FUNCTION private.moteur_comptes_test() FROM PUBLIC, anon, authenticated;

-- Miroir d'ensemble de private.est_classe_test : la classe marquee, ou une classe dont l'enseignant est un compte de test.
CREATE OR REPLACE FUNCTION private.moteur_classes_test()
RETURNS uuid[]
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(pg_catalog.array_agg(DISTINCT x.id), '{}'::uuid[]) FROM (
    SELECT m.objet_id AS id FROM private.marques_test m WHERE m.sorte = 'classe' AND m.retiree_le IS NULL
    UNION
    SELECT g.id FROM public.groupes g
     WHERE g.teacher_id IS NOT NULL AND g.teacher_id = ANY ((SELECT private.moteur_comptes_test())::uuid[])) x;
$function$;
REVOKE ALL ON FUNCTION private.moteur_classes_test() FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_n integer, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer;
BEGIN
  v_n := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
         / pg_catalog.length(p_avant);
  IF v_n <> p_n THEN
    RAISE EXCEPTION 'LOT1B : ancre % trouvee % fois (% attendue)', p_nom, v_n, p_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

DO $patch$
DECLARE
  v_def text;
BEGIN

  -- Les comptes de test sortent des listes de sujets.
  v_def := pg_catalog.pg_get_functiondef('private.moteur_sujets(text,uuid[],uuid[])'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    E'     WHERE p.deleted_at IS NULL AND p.account_status <> ''disabled''\n       AND NOT (p.id = ANY (v_partis))',
    E'     WHERE p.deleted_at IS NULL AND p.account_status <> ''disabled''\n       AND NOT (p.id = ANY (v_partis))\n       AND (p_univers = ''ids'' OR NOT (p.id = ANY ((SELECT private.moteur_comptes_test())::uuid[])))',
    1, 'moteur_sujets eleves');
  v_def := pg_temp.remplacer(v_def,
    E'            OR p_univers IN (''sans_classe'', ''tous''))',
    E'            OR (p_univers IN (''sans_classe'', ''tous'') AND NOT (c.profile_id IS NOT NULL AND c.profile_id = ANY ((SELECT private.moteur_comptes_test())::uuid[]))))',
    1, 'moteur_sujets apprenants');
  EXECUTE v_def;

  -- Repli du minimum d'ouverture : 4 ; classes de test ecartees, sauf pour un sujet de test.
  v_def := pg_catalog.pg_get_functiondef('private.moteur_classer(uuid,uuid,text,jsonb)'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    'public.app_config_int(''groupe.minimum_lancement'', 3)',
    'public.app_config_int(''groupe.minimum_lancement'', 4)', 1, 'moteur_classer minimum');
  v_def := pg_temp.remplacer(v_def,
    E'  v_form record;\n',
    E'  v_form record;\n  v_classes_test uuid[] := private.moteur_classes_test();\n  v_comptes_test uuid[] := private.moteur_comptes_test();\n',
    1, 'moteur_classer declarations');
  v_def := pg_temp.remplacer(v_def,
    'FOR v_c IN SELECT * FROM private.moteur_candidats(v_famille OR v_creneaux) c WHERE c.id IS DISTINCT FROM v_s.classe_actuelle LOOP',
    'FOR v_c IN SELECT * FROM private.moteur_candidats(v_famille OR v_creneaux) c WHERE c.id IS DISTINCT FROM v_s.classe_actuelle
      AND (c.sorte <> ''classe'' OR NOT (c.id = ANY (v_classes_test)) OR v_s.id = ANY (v_comptes_test)) LOOP',
    1, 'moteur_classer boucle');
  EXECUTE v_def;
  v_def := pg_catalog.pg_get_functiondef('public.regroupements_conseilles(jsonb,text,integer)'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    'public.app_config_int(''groupe.minimum_lancement'', 3)',
    'public.app_config_int(''groupe.minimum_lancement'', 4)', 1, 'regroupements minimum');
  v_def := pg_temp.remplacer(v_def,
    E'     WHERE c.effectif < c.seuil_max AND c.genre_public IN (''hommes'', ''femmes'')\n',
    E'     WHERE c.effectif < c.seuil_max AND c.genre_public IN (''hommes'', ''femmes'')\n       AND NOT (c.id = ANY ((SELECT private.moteur_classes_test())::uuid[]))\n',
    1, 'regroupements classes de test');
  EXECUTE v_def;
END
$patch$;
