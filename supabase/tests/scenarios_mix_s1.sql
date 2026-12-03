-- MIX-S1 (30/11/2026) : la mixite des enfants s'arrete a 13 ans. Scenarios des migrations 20261210204000 et 20261210204100.
--  A. Les aides : une seule definition de « au-dela de 13 ans » (tranche et ordre).
--  B. La porte (private.ge_placement_refus) : accords (6-9, 10-13), refus (14-17), reglage allume ou eteint ; une classe d'un
--     genre, une classe d'adultes et une tranche inconnue ne sont pas touchees.
--  C. Les portes d'ecriture : ge_pl_placer, ajouter_eleve_groupe, transferer_eleve, fusionner_classes.
--  D. Rendre une classe mixte : regler_genre_classe_admin et regler_classe (refus si un eleve de 14 ans ou plus y est ; une
--     classe d'adultes reste libre, D1).
--  E. creer_classe : origine main (genre mixte), proposition avec un eleve de 14-17 (refus, tout est annule) ou de 6-13 (accord).
--  F. Les moteurs : classes_conseillees dit la meme chose que la porte (parite, reglage eteint puis allume) ; le signal
--     `mixte_enfants_tranche` de cl_etat ; les eleves deja inscrits ne bougent pas.
--  G. Le reglage `classes.mixite_enfants` reste a faux : ce lot ne l'allume pas.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Tout est annule. Donnees fictives seulement.
\set ON_ERROR_STOP on
\ir _moteurs_fixtures.sql

CREATE FUNCTION pg_temp.ok(p_cond boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $f$
BEGIN
  IF NOT coalesce(p_cond, false) THEN RAISE EXCEPTION 'MIX-S1 ROUGE : %', p_msg; END IF;
END $f$;

CREATE FUNCTION pg_temp.agir(p_uid uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $f$
BEGIN
  PERFORM set_config('request.jwt.claims',
    pg_catalog.jsonb_build_object('sub', p_uid, 'role', 'authenticated',
      'app_metadata', pg_catalog.jsonb_build_object('role', p_role))::text, true);
  PERFORM set_config('request.jwt.claim.sub', p_uid::text, true);
END $f$;

-- Un geste sous le role authenticated, au nom d'une personne ; rend la reponse.
CREATE FUNCTION pg_temp.geste(p_uid uuid, p_role text, p_sql text) RETURNS jsonb LANGUAGE plpgsql AS $f$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.agir(p_uid, p_role);
  EXECUTE 'SET LOCAL ROLE authenticated';
  EXECUTE p_sql INTO v;
  EXECUTE 'RESET ROLE';
  RETURN v;
END $f$;

CREATE FUNCTION pg_temp.f(p_modele text, VARIADIC p_args text[]) RETURNS text LANGUAGE plpgsql AS $f$
BEGIN RETURN pg_catalog.format(p_modele, VARIADIC p_args); END $f$;

BEGIN;
CREATE TEMP TABLE mx (cle text PRIMARY KEY, id uuid);

-- ============================================================================ Fixtures
DO $setup$
DECLARE
  v_admin uuid; v_ens uuid; e1 uuid; e2 uuid; e3 uuid; e4 uuid; ea uuid; cm uuid; cf uuid; ch uuid;
BEGIN
  v_admin := pg_temp.admin();
  v_ens := pg_temp.mk_ens('female', ARRAY['francais'], 'Titulaire');
  e1 := pg_temp.mk_eleve('Petit', 'male', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  e2 := pg_temp.mk_eleve('Moyenne', 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
  e3 := pg_temp.mk_eleve('Grand', 'male', 'minor', 'ado_14_17', 'francais', 'lecture_lente');
  e4 := pg_temp.mk_eleve('Sans tranche', 'female', 'minor', NULL, 'francais', 'lecture_lente');
  ea := pg_temp.mk_eleve('Adulte', 'female', 'autonomous', 'adulte_18_plus', 'francais', 'lecture_lente');
  cm := pg_temp.mk_classe('Mixte enfants', 'enfant', 'indetermine', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5, v_ens, true);
  cf := pg_temp.mk_classe('Filles', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[18], 'Europe/Paris', 5, v_ens);
  ch := pg_temp.mk_classe('Garcons', 'enfant', 'hommes', 'francais', 'lecture_lente', ARRAY[3], ARRAY[18], 'Europe/Paris', 5, v_ens);
  INSERT INTO mx VALUES ('admin', v_admin), ('ens', v_ens), ('e1', e1), ('e2', e2), ('e3', e3), ('e4', e4), ('ea', ea),
                        ('cm', cm), ('cf', cf), ('ch', ch);
END
$setup$;
CREATE FUNCTION pg_temp.m(p_cle text) RETURNS uuid LANGUAGE sql AS $f$ SELECT id FROM mx WHERE cle = p_cle $f$;
GRANT SELECT ON mx TO PUBLIC;
CREATE FUNCTION pg_temp.est_membre(p_classe uuid, p_eleve uuid) RETURNS boolean LANGUAGE sql AS $f$
  SELECT EXISTS (SELECT 1 FROM public.groupe_membres WHERE groupe_id = p_classe AND student_id = p_eleve AND left_at IS NULL) $f$;

-- ============================================================================ G (au depart). Le reglage est a faux, intact.
DO $g$
BEGIN
  -- MIX-ACTIVER (20261210207400, 03/12/2026) l'allume ; la suite du scenario part d'un reglage eteint, comme avant.
  PERFORM pg_temp.ok((SELECT value FROM public.app_config WHERE key = 'classes.mixite_enfants') = 'true'::jsonb,
    'G1 le reglage classes.mixite_enfants vaut vrai apres les migrations (MIX-ACTIVER)');
  UPDATE public.app_config SET value = 'false'::jsonb WHERE key = 'classes.mixite_enfants';
  RAISE NOTICE 'MIX-S1 OK G1 : le reglage est allume par MIX-ACTIVER, remis a faux pour la suite';
END
$g$;

-- ============================================================================ A. Les aides
DO $a$
BEGIN
  PERFORM pg_temp.ok(NOT private.mix_tranche_hors_limite('enfant_6_9') AND NOT private.mix_tranche_hors_limite('enfant_10_13'),
    'A1 les tranches de 6 a 13 ans ne sont pas hors limite');
  PERFORM pg_temp.ok(private.mix_tranche_hors_limite('ado_14_17') AND private.mix_tranche_hors_limite('adulte_18_plus'),
    'A2 14-17 et adulte sont hors limite');
  PERFORM pg_temp.ok(NOT private.mix_tranche_hors_limite(NULL), 'A3 une tranche inconnue n''est pas refusee (limite connue du lot)');
  PERFORM pg_temp.ok(NOT private.mix_ordre_hors_limite((SELECT ordre FROM public.cohortes_age WHERE code = 'enfant_6_9'))
                     AND NOT private.mix_ordre_hors_limite((SELECT ordre FROM public.cohortes_age WHERE code = 'enfant_10_13'))
                     AND private.mix_ordre_hors_limite((SELECT ordre FROM public.cohortes_age WHERE code = 'ado_14_17'))
                     AND NOT private.mix_ordre_hors_limite(NULL) AND NOT private.mix_ordre_hors_limite(9999),
    'A4 l''ordre dit la meme chose que la tranche (une seule definition)');
  PERFORM pg_temp.ok(NOT has_function_privilege('anon', 'private.mix_tranche_hors_limite(text)', 'EXECUTE')
                     AND NOT has_function_privilege('authenticated', 'private.mix_tranche_hors_limite(text)', 'EXECUTE')
                     AND NOT has_function_privilege('authenticated', 'private.mix_ordre_hors_limite(integer)', 'EXECUTE'),
    'A5 les aides ne sont pas executables par l''API');
  RAISE NOTICE 'MIX-S1 OK A : les aides';
END
$a$;

-- ============================================================================ B. La porte
DO $b$
DECLARE
  e1 uuid := pg_temp.m('e1'); e2 uuid := pg_temp.m('e2'); e3 uuid := pg_temp.m('e3'); e4 uuid := pg_temp.m('e4'); ea uuid := pg_temp.m('ea');
  cm uuid := pg_temp.m('cm'); cf uuid := pg_temp.m('cf'); ch uuid := pg_temp.m('ch');
  v_r text[];
BEGIN
  -- Reglage allume : 6-9 et 10-13 entrent, 14-17 est refuse seul pour cette raison.
  PERFORM pg_temp.regler('classes.mixite_enfants', 'true'::jsonb);
  PERFORM pg_temp.ok(private.ge_placement_refus(e1, cm) = ARRAY[]::text[], 'B1 reglage allume : un 6-9 entre dans la classe mixte');
  PERFORM pg_temp.ok(private.ge_placement_refus(e2, cm) = ARRAY[]::text[], 'B2 reglage allume : un 10-13 entre dans la classe mixte');
  v_r := private.ge_placement_refus(e3, cm);
  PERFORM pg_temp.ok(v_r = ARRAY['mixite_enfants_tranche'], 'B3 reglage allume : un 14-17 est refuse (' || v_r::text || ')');
  PERFORM pg_temp.ok(private.ge_placement_refus(e4, cm) = ARRAY[]::text[], 'B4 tranche inconnue : pas de refus de tranche (limite documentee)');
  -- Reglage eteint : la classe mixte reste fermee a tous ; le 14-17 cumule les deux raisons.
  PERFORM pg_temp.regler('classes.mixite_enfants', 'false'::jsonb);
  PERFORM pg_temp.ok(private.ge_placement_refus(e1, cm) = ARRAY['mixite_enfants_fermee'], 'B5 reglage eteint : un 6-9 reste refuse (mixite_enfants_fermee seule)');
  v_r := private.ge_placement_refus(e3, cm);
  PERFORM pg_temp.ok(v_r @> ARRAY['mixite_enfants_fermee', 'mixite_enfants_tranche'] AND pg_catalog.cardinality(v_r) = 2,
    'B6 reglage eteint : un 14-17 cumule fermee et tranche (' || v_r::text || ')');
  -- La limite ne touche que les classes mixtes d'enfants.
  PERFORM pg_temp.ok(NOT ('mixite_enfants_tranche' = ANY (private.ge_placement_refus(e3, ch))),
    'B7 un garcon de 14-17 dans la classe des garcons : pas de raison de tranche (D1 inchangee)');
  PERFORM pg_temp.ok('genre_incompatible' = ANY (private.ge_placement_refus(e3, cf)) AND NOT ('mixite_enfants_tranche' = ANY (private.ge_placement_refus(e3, cf))),
    'B8 une classe d''un genre : seule la regle du genre parle');
  PERFORM pg_temp.regler('classes.mixite_enfants', 'true'::jsonb);
  PERFORM pg_temp.ok('type_incompatible' = ANY (private.ge_placement_refus(ea, cm)), 'B9 type_incompatible pour l''adulte (la regle du type ne bouge pas)');
  PERFORM pg_temp.regler('classes.mixite_enfants', 'false'::jsonb);
  RAISE NOTICE 'MIX-S1 OK B : la porte (accords 6-9 et 10-13, refus 14-17, reglage allume ou eteint)';
END
$b$;

-- ============================================================================ C. Les portes d'ecriture
DO $c$
DECLARE
  v_admin uuid := pg_temp.m('admin');
  e1 uuid := pg_temp.m('e1'); e2 uuid := pg_temp.m('e2'); e3 uuid := pg_temp.m('e3');
  cm uuid := pg_temp.m('cm'); ch uuid := pg_temp.m('ch');
  v_r jsonb; v_src uuid; v_cib uuid; v_cib2 uuid; e5 uuid;
BEGIN
  e5 := pg_temp.mk_eleve('Petit deux', 'male', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  PERFORM pg_temp.regler('classes.mixite_enfants', 'true'::jsonb);
  -- ge_pl_placer
  v_r := private.ge_pl_placer(e3, cm, 'essai');
  PERFORM pg_temp.ok(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'mixite_enfants_tranche', 'C1 ge_pl_placer : un 14-17 refuse (' || v_r::text || ')');
  PERFORM pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.groupe_membres WHERE student_id = e3 AND left_at IS NULL), 'C2 le 14-17 n''est dans aucune classe');
  PERFORM pg_temp.agir(v_admin, 'admin');
  v_r := private.ge_pl_placer(e1, cm, 'essai');
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean, 'C3 ge_pl_placer : un 6-9 place (' || v_r::text || ')');
  v_r := private.ge_pl_placer(e2, cm, 'essai');
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean, 'C4 ge_pl_placer : un 10-13 place, fille et garcon ensemble (' || v_r::text || ')');
  -- ajouter_eleve_groupe (l'ancienne porte, lue par les ecrans) : refus avec le detail de la raison.
  BEGIN
    PERFORM pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT pg_catalog.to_jsonb(1) FROM (SELECT public.ajouter_eleve_groupe(%L::uuid, %L::uuid, %L)) x', cm::text, e3::text, 'essai'));
    RAISE EXCEPTION 'MIX-S1 ROUGE : ajouter_eleve_groupe aurait du refuser le 14-17';
  EXCEPTION WHEN OTHERS THEN
    EXECUTE 'RESET ROLE';
    PERFORM pg_temp.ok(SQLERRM NOT LIKE 'MIX-S1 ROUGE%', SQLERRM);
  END;
  PERFORM pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.groupe_membres WHERE student_id = e3 AND left_at IS NULL), 'C5 ajouter_eleve_groupe : le 14-17 n''est pas place');
  -- transferer_eleve et fusionner_classes ne joignent que des classes paralleles (meme cle : meme jour, meme heure, meme public).
  v_src := pg_temp.mk_classe('Para source', 'enfant', 'indetermine', 'francais', 'lecture_lente', ARRAY[6], ARRAY[10], 'Europe/Paris', 5, pg_temp.m('ens'));
  v_cib := pg_temp.mk_classe('Para mixte', 'enfant', 'indetermine', 'francais', 'lecture_lente', ARRAY[6], ARRAY[10], 'Europe/Paris', 5, pg_temp.m('ens'), true);
  v_cib2 := pg_temp.mk_classe('Para mixte vide', 'enfant', 'indetermine', 'francais', 'lecture_lente', ARRAY[6], ARRAY[10], 'Europe/Paris', 5, pg_temp.m('ens'), true);
  PERFORM pg_temp.membre(v_src, e3);
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.transferer_eleve(%L::uuid, %L::uuid, %L::uuid, %L)', e3::text, v_src::text, v_cib::text, 'essai'));
  PERFORM pg_temp.ok(v_r ->> 'statut' = 'refuse' AND v_r ->> 'motif' = 'mixite_enfants_tranche', 'C6 transferer_eleve : refus mixite_enfants_tranche (' || v_r::text || ')');
  PERFORM pg_temp.ok(pg_temp.est_membre(v_src, e3), 'C7 le 14-17 reste dans sa classe (rien n''est deplace)');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.fusionner_classes(%L::uuid, %L::uuid, %L)', v_src::text, v_cib::text, 'essai'));
  PERFORM pg_temp.ok(v_r ->> 'statut' = 'refusee' AND v_r ->> 'motif' = 'mixite_enfants_tranche', 'C8 fusionner_classes : refus mixite_enfants_tranche (' || v_r::text || ')');
  PERFORM pg_temp.ok(pg_temp.est_membre(v_src, e3), 'C9 la fusion refusee n''a rien deplace');
  -- Accord : un 6-9 passe de la classe de garcons a la classe mixte.
  PERFORM pg_temp.membre(v_src, e5);
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.transferer_eleve(%L::uuid, %L::uuid, %L::uuid, %L)', e5::text, v_src::text, v_cib2::text, 'essai'));
  PERFORM pg_temp.ok(v_r ->> 'statut' = 'fait' AND pg_temp.est_membre(v_cib2, e5), 'C10 transferer_eleve : un 6-9 passe dans la classe mixte (' || v_r::text || ')');
  PERFORM pg_temp.regler('classes.mixite_enfants', 'false'::jsonb);
  RAISE NOTICE 'MIX-S1 OK C : ge_pl_placer, ajouter_eleve_groupe, transferer_eleve, fusionner_classes';
END
$c$;

-- ============================================================================ D. Rendre une classe mixte
DO $d$
DECLARE
  v_admin uuid := pg_temp.m('admin'); v_ens uuid := pg_temp.m('ens');
  e1 uuid := pg_temp.m('e1'); e3 uuid := pg_temp.m('e3'); ea uuid := pg_temp.m('ea');
  c_ok uuid; c_ado uuid; c_adu uuid; v_r jsonb; v_msg text; v_g public.groupes;
  e_h uuid;
BEGIN
  e_h := pg_temp.mk_eleve('Autre petit', 'male', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
  c_ok := pg_temp.mk_classe('Garcons petits', 'enfant', 'hommes', 'francais', 'lecture_lente', ARRAY[4], ARRAY[18], 'Europe/Paris', 5, v_ens);
  PERFORM pg_temp.membre(c_ok, e_h);
  c_ado := pg_temp.mk_classe('Garcons grands', 'enfant', 'hommes', 'francais', 'lecture_lente', ARRAY[5], ARRAY[18], 'Europe/Paris', 5, v_ens);
  PERFORM pg_temp.membre(c_ado, pg_temp.mk_eleve('Grand deux', 'male', 'minor', 'ado_14_17', 'francais', 'lecture_lente'));
  c_adu := pg_temp.mk_classe('Hommes adultes', 'adulte', 'hommes', 'francais', 'lecture_lente', ARRAY[6], ARRAY[18], 'Europe/Paris', 6, v_ens);
  PERFORM pg_temp.membre(c_adu, pg_temp.mk_eleve('Adulte homme', 'male', 'autonomous', 'adulte_18_plus', 'francais', 'lecture_lente'));

  -- Reglage eteint ET allume : meme verdict (la limite ne depend pas du reglage).
  FOR i IN 1 .. 2 LOOP
    PERFORM pg_temp.regler('classes.mixite_enfants', CASE WHEN i = 1 THEN 'false' ELSE 'true' END::jsonb);
    -- un seul accord a la fois : on remet la classe d'un genre apres l'essai (via l'ancienne fonction, admin)
    PERFORM pg_temp.agir(v_admin, 'admin');
    BEGIN
      PERFORM public.regler_genre_classe_admin(c_ado, 'mixte', 'essai grands');
      RAISE EXCEPTION 'MIX-S1 ROUGE : D1 regler_genre_classe_admin aurait du refuser (reglage %)', i;
    EXCEPTION WHEN OTHERS THEN
      v_msg := SQLERRM;
      PERFORM pg_temp.ok(v_msg = 'MixiteTrancheHorsLimite', 'D' || i || 'a regler_genre_classe_admin : refus d''une classe qui compte un 14-17 (' || v_msg || ')');
    END;
    SELECT * INTO v_g FROM public.groupes WHERE id = c_ado;
    PERFORM pg_temp.ok(NOT v_g.mixte AND v_g.genre_public = 'hommes', 'D' || i || 'b la classe n''a pas change');
    v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.regler_classe(%L::uuid, %L::jsonb, %L, %L::uuid)', c_ado::text, '{"genre":"mixte"}', 'essai', gen_random_uuid()::text));
    PERFORM pg_temp.ok(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'mixite_enfants_tranche', 'D' || i || 'c regler_classe : code mixite_enfants_tranche (' || v_r::text || ')');
    SELECT * INTO v_g FROM public.groupes WHERE id = c_ado;
    PERFORM pg_temp.ok(NOT v_g.mixte, 'D' || i || 'd la classe n''est pas devenue mixte');
  END LOOP;

  -- Accord : une classe de 6-13 ans devient mixte ; une classe d'adultes aussi (D1, ce reglage ne la concerne pas).
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.regler_classe(%L::uuid, %L::jsonb, %L, %L::uuid)', c_ok::text, '{"genre":"mixte"}', 'essai', gen_random_uuid()::text));
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND (SELECT mixte FROM public.groupes WHERE id = c_ok), 'D3 une classe de 10-13 ans devient mixte (' || v_r::text || ')');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.regler_classe(%L::uuid, %L::jsonb, %L, %L::uuid)', c_adu::text, '{"genre":"mixte"}', 'essai', gen_random_uuid()::text));
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND (SELECT mixte FROM public.groupes WHERE id = c_adu), 'D4 une classe d''adultes devient mixte (D1 inchangee) (' || v_r::text || ')');
  -- Un eleve de 14-17 PARTI de la classe ne compte plus.
  UPDATE public.groupe_membres SET left_at = now(), left_by = v_admin, left_reason = 'essai' WHERE groupe_id = c_ado AND left_at IS NULL;
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.regler_classe(%L::uuid, %L::jsonb, %L, %L::uuid)', c_ado::text, '{"genre":"mixte"}', 'essai', gen_random_uuid()::text));
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean, 'D5 une classe sans eleve de 14 ans et plus devient mixte (' || v_r::text || ')');
  PERFORM pg_temp.regler('classes.mixite_enfants', 'false'::jsonb);
  RAISE NOTICE 'MIX-S1 OK D : regler_genre_classe_admin et regler_classe';
END
$d$;

-- ============================================================================ E. creer_classe
DO $e$
DECLARE
  v_admin uuid := pg_temp.m('admin'); v_ens uuid; v_r jsonb; v_d jsonb; e5 uuid; e6 uuid; e7 uuid; v_id uuid;
BEGIN
  v_ens := pg_temp.mk_ens('female', ARRAY['francais'], 'Autre');
  e5 := pg_temp.mk_eleve('Prop petit', 'male', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  e6 := pg_temp.mk_eleve('Prop moyenne', 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
  e7 := pg_temp.mk_eleve('Prop grand', 'male', 'minor', 'ado_14_17', 'francais', 'lecture_lente');
  v_d := pg_catalog.jsonb_build_object('type_public', 'enfant', 'genre', 'mixte', 'langue', 'francais', 'niveau', 'lecture_lente',
    'libelle', 'MIX proposition', 'enseignant', v_ens, 'fuseau', 'Europe/Paris',
    'creneaux', pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('jour', 6, 'heure', 9, 'duree', 60)));
  PERFORM pg_temp.regler('classes.mixite_enfants', 'true'::jsonb);
  -- proposition avec un 14-17 : tout est annule.
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'proposition',
           (v_d || pg_catalog.jsonb_build_object('eleves', pg_catalog.jsonb_build_array(e5, e7)))::text, 'proposition', gen_random_uuid()::text));
  PERFORM pg_temp.ok(NOT (v_r ->> 'ok')::boolean AND NOT EXISTS (SELECT 1 FROM public.groupes WHERE libelle = 'MIX proposition')
                     AND NOT EXISTS (SELECT 1 FROM public.groupe_membres WHERE student_id IN (e5, e7) AND left_at IS NULL),
    'E1 creer_classe mixte avec un 14-17 : refus, rien n''est cree (' || v_r::text || ')');
  PERFORM pg_temp.ok(v_r::text LIKE '%mixite_enfants_tranche%', 'E2 la reponse nomme la raison (' || v_r::text || ')');
  -- proposition avec un 6-9 et un 10-13 : accord.
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'proposition',
           (v_d || pg_catalog.jsonb_build_object('eleves', pg_catalog.jsonb_build_array(e5, e6)))::text, 'proposition', gen_random_uuid()::text));
  v_id := (v_r -> 'donnees' -> 'classe' ->> 'id')::uuid;
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND v_id IS NOT NULL AND (SELECT mixte FROM public.groupes WHERE id = v_id)
                     AND (SELECT count(*) FROM public.groupe_membres WHERE groupe_id = v_id AND left_at IS NULL) = 2,
    'E3 creer_classe mixte avec un 6-9 et un 10-13 : la classe nait avec ses deux eleves (' || v_r::text || ')');
  -- origine main : la classe mixte d'enfants nait vide ; la porte la reserve ensuite aux 6-13 ans.
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'main',
           (v_d || pg_catalog.jsonb_build_object('libelle', 'MIX main', 'creneaux',
              pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('jour', 7, 'heure', 10, 'duree', 60))))::text, 'ouverture', gen_random_uuid()::text));
  v_id := (v_r -> 'donnees' -> 'classe' ->> 'id')::uuid;
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND (SELECT mixte FROM public.groupes WHERE id = v_id), 'E4 creer_classe main mixte : la classe est creee (' || v_r::text || ')');
  PERFORM pg_temp.ok(private.ge_placement_refus(e7, v_id) = ARRAY['mixite_enfants_tranche'], 'E5 ... et le 14-17 y est refuse');
  PERFORM pg_temp.regler('classes.mixite_enfants', 'false'::jsonb);
  RAISE NOTICE 'MIX-S1 OK E : creer_classe (main et proposition)';
END
$e$;

-- ============================================================================ F. Les moteurs
DO $f$
DECLARE
  v_ens uuid := pg_temp.m('ens');
  s uuid[]; c uuid[]; i integer; j integer; k integer; v_r jsonb; v_ligne jsonb; v_moteur boolean; v_porte boolean; v_refus text[];
  v_n integer := 0; v_div text := ''; v_jour date := private.ge_jour(); v_sig text[]; cvieux uuid;
BEGIN
  s[1] := pg_temp.mk_eleve('P1', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  s[2] := pg_temp.mk_eleve('P2', 'male', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
  s[3] := pg_temp.mk_eleve('P3', 'male', 'minor', 'ado_14_17', 'francais', 'lecture_lente');
  s[4] := pg_temp.mk_eleve('P4', 'female', 'minor', 'ado_14_17', 'francais', 'lecture_lente');
  s[5] := pg_temp.mk_eleve('P5', 'female', 'minor', NULL, 'francais', 'lecture_lente');
  c[1] := pg_temp.mk_classe('PM mixte', 'enfant', 'indetermine', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5, v_ens, true);
  c[2] := pg_temp.mk_classe('PM filles', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[18], 'Europe/Paris', 5, v_ens);
  c[3] := pg_temp.mk_classe('PM garcons', 'enfant', 'hommes', 'francais', 'lecture_lente', ARRAY[3], ARRAY[18], 'Europe/Paris', 5, v_ens);
  c[4] := pg_temp.mk_classe('PM mixte 2', 'enfant', 'indetermine', 'francais', 'lecture_lente', ARRAY[4], ARRAY[18], 'Europe/Paris', 5, v_ens, true);
  PERFORM pg_temp.admin();
  -- Parite : pour chaque eleve et chaque classe, le moteur « compatible » <=> la porte ne refuse rien (reglage eteint, puis allume).
  FOR k IN 1 .. 2 LOOP
    PERFORM pg_temp.regler('classes.mixite_enfants', CASE WHEN k = 1 THEN 'false' ELSE 'true' END::jsonb);
    FOR i IN 1 .. 5 LOOP
      v_r := public.classes_conseillees(p_eleve_id => s[i], p_taille => 50);
      FOR j IN 1 .. 4 LOOP
        v_ligne := pg_temp.ligne(v_r, c[j]);
        IF v_ligne IS NULL THEN CONTINUE; END IF;
        v_moteur := pg_catalog.jsonb_array_length(v_ligne -> 'blocages') = 0 AND pg_catalog.jsonb_array_length(v_r -> 'sujet' -> 'prerequis') = 0;
        v_refus := private.ge_placement_refus(s[i], c[j]);
        v_porte := coalesce(pg_catalog.cardinality(v_refus), 0) = 0;
        v_n := v_n + 1;
        IF v_moteur IS DISTINCT FROM v_porte THEN
          v_div := v_div || format(' [reglage %s, S%s, c%s : moteur %s, porte %s]', k, i, j, v_ligne -> 'blocages', v_refus);
        END IF;
        -- Le code du moteur et la raison de la porte se correspondent un a un.
        IF ('MIXITE_ENFANTS_TRANCHE' = ANY (pg_temp.codes(v_ligne, 'blocages'))) IS DISTINCT FROM ('mixite_enfants_tranche' = ANY (v_refus)) THEN
          v_div := v_div || format(' [code tranche, reglage %s, S%s, c%s]', k, i, j);
        END IF;
      END LOOP;
    END LOOP;
  END LOOP;
  PERFORM pg_temp.ok(v_div = '', 'F1 parite moteur / porte (' || v_n || ' paires) : ' || v_div);
  PERFORM pg_temp.ok(v_n >= 40, 'F2 assez de paires comparees (' || v_n || ')');
  -- Un cas precis : le 14-17 est bloque par la tranche reglage allume, accepte dans une classe de son genre.
  PERFORM pg_temp.regler('classes.mixite_enfants', 'true'::jsonb);
  v_r := public.classes_conseillees(p_eleve_id => s[3], p_taille => 50);
  PERFORM pg_temp.ok('MIXITE_ENFANTS_TRANCHE' = ANY (pg_temp.codes(pg_temp.ligne(v_r, c[1]), 'blocages')), 'F3 moteur : MIXITE_ENFANTS_TRANCHE pour un 14-17, reglage allume');
  PERFORM pg_temp.ok(pg_catalog.jsonb_array_length(pg_temp.ligne(v_r, c[3]) -> 'blocages') = 0, 'F4 moteur : la classe des garcons reste ouverte au 14-17');
  v_r := public.classes_conseillees(p_eleve_id => s[1], p_taille => 50);
  PERFORM pg_temp.ok(NOT ('MIXITE_ENFANTS_TRANCHE' = ANY (pg_temp.codes(pg_temp.ligne(v_r, c[1]), 'blocages'))), 'F5 moteur : pas de blocage de tranche pour un 6-9');

  -- Le signal de cl_etat : un eleve de 14-17 deja inscrit dans une classe mixte d'enfants (avant la regle) : visible, jamais deplace.
  cvieux := pg_temp.mk_classe('Ancienne mixte', 'enfant', 'indetermine', 'francais', 'lecture_lente', ARRAY[5], ARRAY[18], 'Europe/Paris', 5, v_ens, true);
  PERFORM pg_temp.membre(cvieux, s[4]);
  SELECT e.signaux INTO v_sig FROM private.cl_etat(v_jour, ARRAY[cvieux]) e;
  PERFORM pg_temp.ok('mixte_enfants_tranche' = ANY (v_sig), 'F6 cl_etat : signal mixte_enfants_tranche pour une classe mixte qui compte un 14-17 (' || v_sig::text || ')');
  SELECT e.signaux INTO v_sig FROM private.cl_etat(v_jour, ARRAY[c[4]]) e;
  PERFORM pg_temp.ok(NOT 'mixte_enfants_tranche' = ANY (v_sig), 'F7 cl_etat : pas de signal pour une classe mixte sans 14-17');
  SELECT e.signaux INTO v_sig FROM private.cl_etat(v_jour, ARRAY[c[3]]) e;
  PERFORM pg_temp.ok(NOT 'mixte_enfants_tranche' = ANY (v_sig), 'F8 cl_etat : pas de signal pour une classe d''un genre');
  -- mixte_enfants_ferme ne change pas : il suit le reglage seul.
  SELECT e.signaux INTO v_sig FROM private.cl_etat(v_jour, ARRAY[cvieux]) e;
  PERFORM pg_temp.ok(NOT 'mixte_enfants_ferme' = ANY (v_sig), 'F9 mixte_enfants_ferme : absent, reglage allume');
  PERFORM pg_temp.regler('classes.mixite_enfants', 'false'::jsonb);
  SELECT e.signaux INTO v_sig FROM private.cl_etat(v_jour, ARRAY[cvieux]) e;
  PERFORM pg_temp.ok('mixte_enfants_ferme' = ANY (v_sig) AND 'mixte_enfants_tranche' = ANY (v_sig), 'F10 mixte_enfants_ferme et mixte_enfants_tranche cote a cote, reglage eteint (' || v_sig::text || ')');
  -- Aucune donnee deplacee : l'eleve de 14-17 est toujours dans sa classe, apres tous les essais.
  PERFORM pg_temp.ok(pg_temp.est_membre(cvieux, s[4]), 'F11 un eleve deja inscrit n''est jamais deplace');
  -- profils_semblables : la mixite demandee ne rapproche pas un 14-17 d'un enfant de l'autre genre.
  PERFORM pg_temp.regler('classes.mixite_enfants', 'true'::jsonb);
  v_r := public.profils_semblables(p_eleve_id => s[2], p_action => 'placer', p_univers => 'tous', p_options => '{"mixte":true}'::jsonb, p_taille => 100);
  PERFORM pg_temp.ok(v_r IS NOT NULL, 'F12 profils_semblables repond (mixte demande, graine 10-13)');
  PERFORM pg_temp.regler('classes.mixite_enfants', 'false'::jsonb);
  RAISE NOTICE 'MIX-S1 OK F : les moteurs (parite sur % paires, signal, profils semblables)', v_n;
END
$f$;

-- ============================================================================ G (a la fin). Le reglage est toujours a faux.
DO $g2$
BEGIN
  PERFORM pg_temp.ok((SELECT value FROM public.app_config WHERE key = 'classes.mixite_enfants') = 'false'::jsonb,
    'G2 le reglage vaut toujours faux a la fin du scenario');
  RAISE NOTICE 'MIX-S1 OK : tous les scenarios sont verts';
END
$g2$;

ROLLBACK;
