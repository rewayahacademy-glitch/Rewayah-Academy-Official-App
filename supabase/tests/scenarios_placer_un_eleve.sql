-- Placer un élève chez un enseignant (20261226402700 et 20261226402710).
--   1 proposer : rien n'est créé ; accepter : la classe existe, ses trois séances par semaine, l'élève dedans, la demande fermée,
--     un seul avis à la famille, celui du premier paiement ; rejouer ne double rien ;
--   2 l'enseignant dit pourquoi non, puis un autre accepte ;
--   3 l'enseignant est pris, hors droits, non recruté, trois classes : refusé en clair, rien n'est écrit ;
--   4 tout de suite, sans demande, aux heures convenues ; places gardées ; puis annulé : l'élève est libre, la classe fermée ;
--   5 la demande a changé entre la proposition et l'accord ;
--   6 un cours individuel : une place, le prix lu par la famille, même avec trois classes ;
--   7 les droits : une famille, un autre enseignant, un visiteur ;
--   9 sans enseignant pour l'instant : la classe attend, entre dans la file et reçoit le sien par le même geste ;
--  10 l'avis à l'enseignant (20261226402720) : éteint, puis allumé par un seul réglage ;
--   8 les lectures : qui attend, qui convient, la journée, l'autre heure, ce que lisent l'enseignant et la famille.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

CREATE FUNCTION pg_temp.agir(p uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', p::text, true);
  PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', p, 'role', 'authenticated',
    'app_metadata', jsonb_build_object('role', p_role))::text, true);
END $$;
CREATE FUNCTION pg_temp.attente(p_eleve uuid) RETURNS uuid LANGUAGE sql AS
  $$ SELECT id FROM private.propositions_placement WHERE eleve_id = p_eleve AND etat = 'en_attente' $$;
CREATE FUNCTION pg_temp.cr(p_h integer, p_m integer DEFAULT 0, p_d integer DEFAULT 30) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT jsonb_agg(jsonb_build_object('jour', j, 'heure', p_h, 'minute', p_m, 'duree', p_d)) FROM unnest(ARRAY[1,3,5]) j $$;
CREATE FUNCTION pg_temp.fin(p_cas text, p_err text) RETURNS void LANGUAGE sql AS
  $$ INSERT INTO pg_temp.resultats VALUES (p_cas, p_err = 'CAS_OK', CASE WHEN p_err = 'CAS_OK' THEN NULL ELSE p_err END) $$;
-- Une famille complète : foyer, tuteur titulaire, une fille avec photo et sa demande lundi-mercredi-vendredi.
CREATE FUNCTION pg_temp.famille(p_h integer DEFAULT 18, OUT f uuid, OUT g uuid, OUT e uuid, OUT d uuid) LANGUAGE plpgsql AS $$
BEGIN
  f := pg_temp.mk_foyer(); e := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f);
  UPDATE public.households SET primary_guardian_id = g WHERE id = f;
  IF p_h IS NOT NULL THEN
    d := pg_temp.mk_demande(e, ARRAY[1,3,5], ARRAY[p_h,p_h,p_h], 'Europe/Paris', 'enfant', 'francais', 'lecture_lente');
  END IF;
END $$;

-- ===== 1
DO $cas$ DECLARE a uuid; t uuid; x record; r jsonb; k uuid := gen_random_uuid(); v uuid; n integer; BEGIN
  a := pg_temp.admin(); SELECT * INTO x FROM pg_temp.famille(); t := pg_temp.ens_dispo('female');
  PERFORM pg_temp.regler('paiement.premier_avant_cours', 'true');
  r := public.proposer_eleve(x.e, t, NULL, NULL, NULL, k);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, '1 proposer : ' || r::text);
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM groupes WHERE teacher_id = t) AND (SELECT etat = 'envoyee' FROM demandes_horaires_famille WHERE id = x.d),
    '1 rien n''est cree avant l''accord');
  PERFORM pg_temp.verifier((public.proposer_eleve(x.e, t, NULL, NULL, NULL, k) ->> 'rejoue')::boolean, '1 meme cle : rejoue');
  PERFORM pg_temp.verifier(public.proposer_eleve(x.e, t, NULL, NULL, NULL, gen_random_uuid()) ->> 'code' = 'deja_propose', '1 une seule proposition a la fois');
  v := pg_temp.attente(x.e);
  PERFORM pg_temp.agir(t, 'teacher');
  r := public.repondre_proposition_eleve(v, true);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r -> 'donnees' ->> 'premier' LIKE '%T18:00', '1 accepter : ' || r::text);
  v := (r -> 'donnees' ->> 'classe')::uuid;
  PERFORM pg_temp.verifier((SELECT g.teacher_id = t AND g.etat = 'active' AND g.format = 'groupe' AND g.seuil_max = 5 AND g.genre_public = 'femmes'
    AND nullif(g.libelle, '') IS NOT NULL AND g.langue_code = 'francais' FROM groupes g WHERE g.id = v), '1 la classe garde ses places : ' || (SELECT row_to_json(g)::text FROM groupes g WHERE id = v));
  PERFORM pg_temp.verifier((SELECT count(*) = 3 FROM groupe_creneaux WHERE groupe_id = v), '1 trois jours');
  SELECT count(*) INTO n FROM sessions s WHERE s.groupe_id = v AND s.deleted_at IS NULL;
  PERFORM pg_temp.verifier(n = 3 * public.app_config_int('matching_horizon_weeks', 4), '1 seances : ' || n);
  PERFORM pg_temp.verifier((SELECT count(*) = n FROM session_participants p JOIN sessions s ON s.id = p.session_id WHERE s.groupe_id = v AND p.profile_id = x.e AND p.deleted_at IS NULL), '1 l''eleve est dans chaque seance');
  PERFORM pg_temp.verifier((SELECT count(*) = 1 FROM groupe_membres WHERE student_id = x.e AND left_at IS NULL AND groupe_id = v), '1 l''eleve est dans la classe');
  PERFORM pg_temp.verifier((SELECT d.etat = 'enseignant_affecte' AND d.groupe_id = v FROM demandes_horaires_famille d WHERE d.id = x.d), '1 la demande suit');
  SET CONSTRAINTS ALL IMMEDIATE;
  SELECT count(*) INTO n FROM notifications WHERE destinataire = x.g AND evenement = 'tout_est_pret';
  PERFORM pg_temp.verifier(n = 0, '1 l''avis de paiement remplace « tout est pret » (regle du 01/01/2027) : ' || n);
  -- Le paiement se demande comme a toute entree en classe, meme quand c'est l'enseignant qui accepte ; il n'a rien bloque.
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM factures_mensuelles WHERE profile_id = x.e AND statut = 'a_financer' AND total_mineur > 0)
    AND (SELECT count(*) = 1 FROM notifications WHERE destinataire = x.g AND evenement = 'paiement_relance'), '1 le premier paiement est demande');
  PERFORM pg_temp.verifier((SELECT array_agg(evenement ORDER BY evenement) = ARRAY['classe_creee', 'enseignant_affecte'] FROM notifications WHERE destinataire = t AND ecartee_le IS NULL), '1 l''enseignant recoit les avis d''une classe creee, rien de plus : '
    || coalesce((SELECT string_agg(evenement, ',') FROM notifications WHERE destinataire = t), 'rien'));
  r := public.repondre_proposition_eleve(pg_temp.attente(x.e), true);
  PERFORM pg_temp.verifier(r ->> 'code' = 'introuvable', '1 plus rien en attente');
  r := public.repondre_proposition_eleve((SELECT id FROM private.propositions_placement WHERE eleve_id = x.e), true);
  PERFORM pg_temp.verifier((r ->> 'rejoue')::boolean AND (SELECT count(*) = 1 FROM groupes WHERE teacher_id = t), '1 accepter deux fois : une classe');
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM private.ge_journal WHERE geste = 'repondre_proposition_eleve' AND acteur_id = t AND issue = 'fait'), '1 journal');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('1', SQLERRM); END $cas$;

-- ===== 2
DO $cas$ DECLARE a uuid; t uuid; t2 uuid; x record; r jsonb; v uuid; BEGIN
  a := pg_temp.admin(); SELECT * INTO x FROM pg_temp.famille(); t := pg_temp.ens_dispo('female'); t2 := pg_temp.ens_dispo('female');
  PERFORM public.proposer_eleve(x.e, t, NULL, NULL, NULL, gen_random_uuid()); v := pg_temp.attente(x.e);
  PERFORM pg_temp.agir(t2, 'teacher');
  PERFORM pg_temp.verifier(public.repondre_proposition_eleve(v, true) ->> 'code' = 'introuvable', '2 un autre enseignant ne repond pas');
  PERFORM pg_temp.agir(t, 'teacher');
  PERFORM pg_temp.verifier(public.repondre_proposition_eleve(v, false) ->> 'code' = 'raison_requise', '2 une raison est demandee');
  PERFORM pg_temp.verifier(public.repondre_proposition_eleve(v, false, 'autre') ->> 'code' = 'raison_requise', '2 autre : un mot est demande');
  r := public.repondre_proposition_eleve(v, false, 'heure', 'Je finis a 18 h');
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (public.repondre_proposition_eleve(v, false, 'heure') ->> 'rejoue')::boolean, '2 refus, rejoue');
  PERFORM pg_temp.verifier(public.repondre_proposition_eleve(v, true) ->> 'code' = 'proposition_fermee', '2 un refus ne se change pas en accord');
  PERFORM pg_temp.agir(a, 'admin');
  r := public.proposer_eleve(x.e, t2, NULL, NULL, NULL, gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, '2 un autre enseignant : ' || r::text);
  r := public.annuler_proposition_eleve(pg_temp.attente(x.e), NULL, gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND pg_temp.attente(x.e) IS NULL, '2 retirer la proposition : ' || r::text);
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM groupes WHERE teacher_id IN (t, t2)), '2 aucune classe');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('2', SQLERRM); END $cas$;

-- ===== 3
DO $cas$ DECLARE a uuid; t uuid; h uuid; x record; y record; r jsonb; n integer; BEGIN
  a := pg_temp.admin(); SELECT * INTO x FROM pg_temp.famille(); SELECT * INTO y FROM pg_temp.famille(); t := pg_temp.ens_dispo('female');
  PERFORM pg_temp.verifier((public.placer_chez_enseignant(x.e, t, NULL, NULL, NULL, gen_random_uuid()) ->> 'ok')::boolean, '3 premiere');
  SELECT count(*) INTO n FROM groupes;
  r := public.proposer_eleve(y.e, t, NULL, NULL, NULL, gen_random_uuid());
  PERFORM pg_temp.verifier(r ->> 'code' = 'enseignant_occupe' AND r -> 'params' ->> 'classe' IS NOT NULL AND (r -> 'params' ->> 'heure')::integer = 18,
    '3 pris, et par quoi : ' || r::text);
  -- La classe de 18 h dure l'heure entiere : 18 h 45 chevauche, 19 h non.
  r := public.proposer_eleve(y.e, t, pg_temp.cr(18, 45), 'Europe/Paris', NULL, gen_random_uuid());
  PERFORM pg_temp.verifier(r ->> 'code' = 'enseignant_occupe', '3 a la minute pres : ' || r::text);
  h := pg_temp.ens_dispo('male');
  r := public.placer_chez_enseignant(y.e, h, NULL, NULL, NULL, gen_random_uuid());
  PERFORM pg_temp.verifier(r ->> 'code' = 'enseignant_incompatible', '3 genre : ' || r::text);
  h := pg_temp.ens_dispo('female', ARRAY['anglais']);
  PERFORM pg_temp.verifier(public.placer_chez_enseignant(y.e, h, NULL, NULL, NULL, gen_random_uuid()) ->> 'code' = 'langue_non_enseignee', '3 langue');
  h := pg_temp.ens_dispo('female'); PERFORM pg_temp.charger(h, public.app_config_int('enseignant.classes_max', 3));
  r := public.placer_chez_enseignant(y.e, h, NULL, NULL, NULL, gen_random_uuid());
  PERFORM pg_temp.verifier(r ->> 'code' = 'enseignant_classes_pleines' AND (r -> 'params' ->> 'maximum')::integer = public.app_config_int('enseignant.classes_max', 3), '3 plafond : ' || r::text);
  r := public.proposer_eleve(x.e, pg_temp.ens_dispo('female'), pg_temp.cr(20), 'Europe/Paris', NULL, gen_random_uuid());
  PERFORM pg_temp.verifier(r ->> 'code' = 'deja_en_classe', '3 deja en classe : ' || r::text);
  PERFORM pg_temp.verifier(public.proposer_eleve(y.e, t, '[{"jour":1,"heure":18},{"jour":1,"heure":20}]', NULL, NULL, gen_random_uuid()) ->> 'code' = 'creneaux_invalides', '3 deux fois le meme jour');
  PERFORM pg_temp.verifier((SELECT count(*) = n FROM groupes WHERE id NOT IN (SELECT id FROM groupes WHERE teacher_id = h)) AND pg_temp.attente(y.e) IS NULL, '3 rien n''est reste');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('3', SQLERRM); END $cas$;

-- ===== 4
DO $cas$ DECLARE a uuid; t uuid; x record; r jsonb; v uuid; k uuid := gen_random_uuid(); e2 uuid; BEGIN
  a := pg_temp.admin(); SELECT * INTO x FROM pg_temp.famille(NULL); t := pg_temp.ens_dispo('female');
  PERFORM pg_temp.verifier(public.placer_chez_enseignant(x.e, t, NULL, NULL, NULL, gen_random_uuid()) ->> 'code' = 'creneau_manquant', '4 sans demande, les heures sont demandees');
  r := public.placer_chez_enseignant(x.e, t, pg_temp.cr(18, 30), 'Europe/Paris', 'convenu de vive voix', k);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, '4 placer : ' || r::text);
  v := (r -> 'donnees' -> 'classe' ->> 'id')::uuid;
  PERFORM pg_temp.verifier((SELECT bool_and(minute_local = 30 AND duree_minutes = 30 AND hour_local = 18) FROM groupe_creneaux WHERE groupe_id = v), '4 heures et duree');
  PERFORM pg_temp.verifier((SELECT bool_and(ended_at - started_at = interval '30 minutes') FROM sessions WHERE groupe_id = v), '4 seances de 30 minutes');
  SET CONSTRAINTS ALL IMMEDIATE;
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM notifications WHERE destinataire = x.g), '4 sans demande, la famille est prevenue aussi');
  SET CONSTRAINTS ALL DEFERRED;
  PERFORM pg_temp.verifier((public.placer_chez_enseignant(x.e, t, pg_temp.cr(18, 30), 'Europe/Paris', 'convenu de vive voix', k) ->> 'rejoue')::boolean, '4 rejoue');
  e2 := pg_temp.fillette();
  PERFORM pg_temp.verifier((public.placer_eleve(e2, v, 'rejoint la classe', gen_random_uuid()) ->> 'ok')::boolean, '4 un second eleve rejoint la classe');
  PERFORM pg_temp.verifier((public.annuler_placement_eleve(e2, v, 'erreur de saisie', gen_random_uuid()) -> 'donnees' ->> 'classe_fermee') = 'false', '4 la classe reste ouverte tant qu''il y a quelqu''un');
  r := public.annuler_placement_eleve(x.e, v, 'erreur de saisie', gen_random_uuid());
  PERFORM pg_temp.verifier((r -> 'donnees' ->> 'classe_fermee')::boolean AND (SELECT ended_at IS NOT NULL FROM groupes WHERE id = v)
    AND NOT EXISTS (SELECT 1 FROM groupe_membres WHERE student_id = x.e AND left_at IS NULL)
    AND NOT EXISTS (SELECT 1 FROM sessions WHERE groupe_id = v AND status = 'planned' AND deleted_at IS NULL), '4 annule : ' || r::text);
  r := public.placer_chez_enseignant(x.e, t, pg_temp.cr(18, 30), 'Europe/Paris', NULL, gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, '4 et il peut etre replace : ' || r::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('4', SQLERRM); END $cas$;

-- ===== 5
DO $cas$ DECLARE a uuid; t uuid; t2 uuid; x record; r jsonb; v uuid; BEGIN
  a := pg_temp.admin(); SELECT * INTO x FROM pg_temp.famille(); t := pg_temp.ens_dispo('female'); t2 := pg_temp.ens_dispo('female');
  PERFORM public.proposer_eleve(x.e, t, NULL, NULL, NULL, gen_random_uuid()); v := pg_temp.attente(x.e);
  r := public.placer_chez_enseignant(x.e, t2, NULL, NULL, NULL, gen_random_uuid());
  PERFORM pg_temp.verifier(r ->> 'code' = 'deja_propose', '5 pas dans le dos d''un enseignant : ' || r::text);
  UPDATE demandes_horaires_famille SET etat = 'retiree' WHERE id = x.d;
  PERFORM pg_temp.agir(t, 'teacher');
  r := public.repondre_proposition_eleve(v, true);
  PERFORM pg_temp.verifier(r ->> 'code' = 'heures_changees' AND NOT EXISTS (SELECT 1 FROM groupes WHERE teacher_id = t), '5 la demande a change : ' || r::text);
  PERFORM pg_temp.mk_demande(x.e, ARRAY[1,3,5], ARRAY[18,18,18], 'Europe/Paris', 'enfant', 'francais', 'lecture_lente');
  PERFORM pg_temp.agir(a, 'admin');
  r := public.proposer_eleve(x.e, t2, NULL, NULL, NULL, gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (SELECT etat = 'annulee' AND raison = 'perimee' FROM private.propositions_placement WHERE id = v), '5 l''ancienne se ferme seule : ' || r::text);
  -- La direction place chez le meme enseignant pendant qu'il reflechit : sa proposition est acceptee.
  r := public.placer_chez_enseignant(x.e, t2, NULL, NULL, 'il a dit oui au telephone', gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND pg_temp.attente(x.e) IS NULL, '5 a sa place : ' || r::text);
  SET CONSTRAINTS ALL IMMEDIATE;
  PERFORM pg_temp.verifier((SELECT count(*) = 1 FROM notifications WHERE destinataire = x.g AND evenement = 'tout_est_pret'), '5 sans paiement demande, un seul « tout est pret »');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('5', SQLERRM); END $cas$;

-- ===== 6
DO $cas$ DECLARE a uuid; t uuid; x record; r jsonb; v uuid; p bigint; lu jsonb; BEGIN
  a := pg_temp.admin(); SELECT * INTO x FROM pg_temp.famille(NULL); t := pg_temp.ens_dispo('female');
  PERFORM pg_temp.charger(t, public.app_config_int('enseignant.classes_max', 3));
  PERFORM pg_temp.etre_tuteur(x.g, x.f);
  SELECT jsonb_build_object('duree_minutes', o -> 'dureeMinutes', 'seances_semaine', o -> 'seancesParSemaine', 'prix_mineur', o -> 'prixEnfantMineur')
    INTO lu FROM (SELECT public.tarifs_publics() -> 'individuel' AS o) q;
  r := public.demander_cours_individuel(x.e, 'Europe/Paris', gen_random_uuid(), '{"creneaux":[{"jour":1,"heure":18},{"jour":3,"heure":18},{"jour":5,"heure":18}]}', lu);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, '6 demande : ' || r::text);
  SELECT prix_mineur INTO p FROM demandes_horaires_famille WHERE eleve_id = x.e AND etat = 'envoyee';
  PERFORM pg_temp.agir(a, 'admin');
  r := public.proposer_eleve(x.e, t, NULL, NULL, NULL, gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, '6 proposer : ' || r::text);
  PERFORM pg_temp.agir(t, 'teacher');
  r := public.repondre_proposition_eleve(pg_temp.attente(x.e), true); v := (r -> 'donnees' ->> 'classe')::uuid;
  PERFORM pg_temp.verifier((SELECT format = 'individuel' AND seuil_max = 1 FROM groupes WHERE id = v)
    AND (SELECT prix_mineur = p FROM private.prix_cours_individuel WHERE groupe_id = v), '6 une place, le prix lu : ' || r::text);
  PERFORM pg_temp.verifier((SELECT etat = 'enseignant_affecte' FROM demandes_horaires_famille WHERE eleve_id = x.e), '6 la demande suit');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('6', SQLERRM); END $cas$;

-- ===== 7
DO $cas$ DECLARE a uuid; t uuid; x record; f text; BEGIN
  a := pg_temp.admin(); SELECT * INTO x FROM pg_temp.famille(); t := pg_temp.ens_dispo('female');
  PERFORM pg_temp.etre_tuteur(x.g, x.f);
  PERFORM pg_temp.verifier(pg_temp.erreur_de(format('SELECT public.proposer_eleve(%L, %L, NULL, NULL, NULL, gen_random_uuid())', x.e, t)) = '42501', '7 une famille ne propose pas');
  PERFORM pg_temp.verifier(pg_temp.erreur_de(format('SELECT public.repondre_proposition_eleve(%L, true)', x.e)) = '42501', '7 une famille ne repond pas a sa place');
  PERFORM pg_temp.agir(t, 'teacher');
  PERFORM pg_temp.verifier(pg_temp.erreur_de(format('SELECT public.placer_chez_enseignant(%L, %L, NULL, NULL, NULL, gen_random_uuid())', x.e, t)) = '42501', '7 un enseignant ne se sert pas');
  PERFORM pg_temp.verifier(pg_temp.erreur_de(format('SELECT public.annuler_placement_eleve(%L, %L, ''essai'', gen_random_uuid())', x.e, t)) = '42501', '7 ni n''annule');
  FOR f IN SELECT p.oid::regprocedure::text FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
            WHERE (n.nspname = 'public' AND p.proname IN ('proposer_eleve','placer_chez_enseignant','repondre_proposition_eleve','annuler_proposition_eleve',
              'annuler_placement_eleve','placer_sans_enseignant','eleves_a_placer','enseignants_pour_eleve','journee_enseignant_avec_eleve','mes_eleves_proposes','enseignant_de_mon_eleve'))
               OR (n.nspname = 'private' AND p.proname LIKE 'pla\_%') LOOP
    PERFORM pg_temp.verifier(NOT has_function_privilege('anon', f, 'EXECUTE'), '7 sans compte : ' || f);
    PERFORM pg_temp.verifier(f NOT LIKE 'private.%' OR NOT has_function_privilege('authenticated', f, 'EXECUTE'), '7 interne : ' || f);
  END LOOP;
  PERFORM pg_temp.verifier(NOT has_table_privilege('authenticated', 'private.propositions_placement', 'SELECT')
    AND (SELECT relrowsecurity FROM pg_class WHERE oid = 'private.propositions_placement'::regclass), '7 la table est fermee');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('7', SQLERRM); END $cas$;


-- ===== 8
DO $cas$ DECLARE a uuid; t uuid; t2 uuid; h uuid; x record; y record; z record; w record; r jsonb; q jsonb; i integer; BEGIN
  a := pg_temp.admin();
  SELECT * INTO x FROM pg_temp.famille(19); SELECT * INTO z FROM pg_temp.famille(NULL); SELECT * INTO w FROM pg_temp.famille(NULL);
  -- t : un cours de 18 h 15 a 18 h 45 les memes jours, libre de 18 h a 21 h. t2 : rien ces jours-la, libre. h : rien de declare.
  t := pg_temp.mk_ens('female', ARRAY['francais'], 'Salma'); t2 := pg_temp.mk_ens('female', ARRAY['francais'], 'Noura'); h := pg_temp.mk_ens('female', ARRAY['francais'], 'Hiba');
  FOR i IN 18..20 LOOP PERFORM pg_temp.mk_dispo(t, ARRAY[1,3,5], ARRAY[i,i,i]); PERFORM pg_temp.mk_dispo(t2, ARRAY[1,3,5], ARRAY[i,i,i]); END LOOP;
  PERFORM pg_temp.verifier((public.placer_chez_enseignant(z.e, t, pg_temp.cr(18, 15), 'Europe/Paris', NULL, gen_random_uuid()) ->> 'ok')::boolean, '8 preparation');
  r := public.eleves_a_placer();
  SELECT l INTO q FROM jsonb_array_elements(r -> 'eleves') l WHERE l -> 'eleve' ->> 'id' = x.e::text;
  PERFORM pg_temp.verifier(q -> 'enseignant' ->> 'prenom' = 'Salma' AND q -> 'enseignant' ->> 'etat' = 'libre' AND (q -> 'enseignant' ->> 'avant')::integer = 15
    AND q -> 'voeu' ->> 'fuseau_academie' = 'Asia/Riyadh', '8 le cours qui suit de pres passe d''abord : ' || q::text);
  -- 18 h 45 a Paris : 20 h 45 ou 19 h 45 a La Mecque selon la saison ; on compare avec la base elle-meme.
  PERFORM pg_temp.verifier((q -> 'enseignant' ->> 'finit_a')::integer = date_part('hour', private.hmc_instant(1, 18, 45, 'Europe/Paris', 0, now()) AT TIME ZONE 'Asia/Riyadh') * 60 + 45, '8 a l''heure de l''academie');
  SELECT l INTO q FROM jsonb_array_elements(r -> 'eleves') l WHERE l -> 'eleve' ->> 'id' = w.e::text;
  PERFORM pg_temp.verifier(q -> 'voeu' ->> 'code' = 'creneau_manquant' AND q -> 'enseignant' = 'null'::jsonb AND q -> 'voeu' -> 'academie' = 'null'::jsonb, '8 sans heure dite : ' || coalesce(q::text, 'absent'));
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(r -> 'eleves') l WHERE l -> 'eleve' ->> 'id' = z.e::text), '8 un eleve place n''attend plus');
  r := public.eleves_a_placer(0, 1);
  PERFORM pg_temp.verifier(jsonb_array_length(r -> 'eleves') = 1 AND (r ->> 'suite')::integer = 1 AND (r ->> 'total')::integer >= 2, '8 par pages : ' || (r - 'eleves')::text);
  -- L'adresse d'une demande ouvre son eleve ; une photo manquante se dit avant le bouton, comme le geste la refuse.
  PERFORM pg_temp.verifier(public.enseignants_pour_eleve(x.d) -> 'eleve' ->> 'id' = x.e::text AND public.enseignants_pour_eleve(x.e) -> 'empechement' = 'null'::jsonb, '8 par la demande');
  UPDATE student_profiles SET avatar_storage_key = NULL WHERE profile_id = w.e; UPDATE profiles SET photo_storage_key = NULL WHERE id = w.e;
  PERFORM pg_temp.verifier(public.enseignants_pour_eleve(w.e) ->> 'empechement' = 'photo_manquante'
    AND public.proposer_eleve(w.e, t2, pg_temp.cr(19), 'Europe/Paris', NULL, gen_random_uuid()) ->> 'code' = 'photo_manquante', '8 la photo manque');
  -- Tous ceux qui pourraient convenir, chacun avec sa verite.
  r := public.enseignants_pour_eleve(x.e);
  PERFORM pg_temp.verifier((SELECT string_agg((l ->> 'prenom') || '=' || (l ->> 'etat'), ' ' ORDER BY o) FROM jsonb_array_elements(r -> 'enseignants') WITH ORDINALITY e(l, o) WHERE l ->> 'id' IN (t::text, t2::text, h::text))
    = 'Salma=libre Noura=libre Hiba=non_declare', '8 le rang : ' || r::text);
  -- Un enseignant plein reste dans la liste, et dit pourquoi, avant le bouton.
  PERFORM pg_temp.charger(h, (r ->> 'plafond')::integer);
  PERFORM pg_temp.verifier((SELECT l ->> 'etat' = 'classes_pleines' AND (l ->> 'classes')::integer = (r ->> 'plafond')::integer
    FROM jsonb_array_elements(public.enseignants_pour_eleve(x.e, NULL, NULL, 40) -> 'enseignants') l WHERE l ->> 'id' = h::text), '8 la limite se dit avant : ' || coalesce((SELECT l::text FROM jsonb_array_elements(public.enseignants_pour_eleve(x.e, NULL, NULL, 40) -> 'enseignants') l WHERE l ->> 'id' = h::text), 'absent') || (r ->> 'plafond'));
  -- La classe de l'autre eleve a encore des places ; un eleve sans heure dite peut la rejoindre aussi.
  PERFORM pg_temp.verifier(jsonb_array_length(r -> 'classes') >= 1 AND (r -> 'classes' -> 0 ->> 'places')::integer = 4 AND r -> 'classes' -> 0 -> 'academie' -> 0 ->> 'minute' = '15'
    AND r -> 'classes' -> 0 -> 'enseignant' ->> 'prenom' = 'Salma', '8 une classe qui existe : ' || (r -> 'classes')::text);
  PERFORM pg_temp.photo(w.e); PERFORM pg_temp.verifier(jsonb_array_length(public.enseignants_pour_eleve(w.e) -> 'classes') >= 1, '8 sans heure dite aussi');
  -- La classe que sa famille a choisie vient en premier, et le dit.
  PERFORM pg_temp.verifier(NOT (r -> 'classes' -> 0 ->> 'choisie')::boolean, '8 rien de choisi');
  UPDATE demandes_horaires_famille SET source = 'classe', groupe_souhaite_id = (r -> 'classes' -> 0 ->> 'id')::uuid WHERE id = x.d;
  PERFORM pg_temp.verifier((public.enseignants_pour_eleve(x.e) -> 'classes' -> 0 ->> 'choisie')::boolean, '8 la classe choisie');
  PERFORM pg_temp.verifier((SELECT l -> 'classe_proposee' ->> 'id' = r -> 'classes' -> 0 ->> 'id' AND jsonb_array_length(l -> 'classe_proposee' -> 'eleves') = 1
    FROM jsonb_array_elements(public.eleves_a_placer(0, 30) -> 'eleves') l WHERE l -> 'eleve' ->> 'id' = x.e::text), '8 la liste dit d''abord la classe');
  UPDATE demandes_horaires_famille SET source = 'personnalisee', groupe_souhaite_id = NULL WHERE id = x.d;
  -- 20 h 15 laisse une heure et demie ; 18 h 45 (ou 19 h) l'evite.
  r := public.enseignants_pour_eleve(x.e, pg_temp.cr(20, 15), 'Europe/Paris');
  SELECT l INTO q FROM jsonb_array_elements(r -> 'enseignants') l WHERE l ->> 'id' = t::text;
  PERFORM pg_temp.verifier((q ->> 'attente')::integer = 90 AND q -> 'autre_heure' -> 'creneaux' -> 0 ->> 'heure' IN ('18', '19'), '8 l''attente et l''heure qui l''evite : ' || q::text);
  PERFORM pg_temp.verifier(r -> 'enseignants' -> 0 ->> 'id' <> t::text, '8 une longue attente passe apres');
  -- Pris : 18 h 15 a 18 h 45 ; une autre heure existe.
  r := public.enseignants_pour_eleve(x.e, pg_temp.cr(18, 30), 'Europe/Paris');
  SELECT l INTO q FROM jsonb_array_elements(r -> 'enseignants') l WHERE l ->> 'id' = t::text;
  PERFORM pg_temp.verifier(q ->> 'etat' = 'pris' AND q -> 'autre_heure' -> 'creneaux' -> 0 ->> 'heure' = '18' AND q -> 'autre_heure' -> 'creneaux' -> 0 ->> 'minute' = '45', '8 pris, et la plus proche : ' || q::text);
  -- Ce que dit la lecture, le geste le fait.
  PERFORM pg_temp.verifier(public.proposer_eleve(x.e, t, pg_temp.cr(18, 30), 'Europe/Paris', NULL, gen_random_uuid()) ->> 'code' = 'enseignant_occupe', '8 lecture et geste d''accord');
  r := public.journee_enseignant_avec_eleve(t, x.e, pg_temp.cr(19), 'Europe/Paris');
  PERFORM pg_temp.verifier(jsonb_array_length(r -> 'jours') = 3 AND (SELECT bool_and(jsonb_array_length(j -> 'cours') = 2 AND (j -> 'cours' -> 1 ->> 'nouveau')::boolean
      AND (j -> 'cours' -> 1 ->> 'debut')::integer - (j -> 'cours' -> 0 ->> 'fin')::integer = 15 AND (j ->> 'libre_jusqua')::integer = (j -> 'cours' -> 1 ->> 'debut')::integer + 120)
      FROM jsonb_array_elements(r -> 'jours') j), '8 la journee : ' || r::text);
  -- L'enseignante lit l'eleve, a son heure et a la sienne, sans nom de famille ni photo.
  r := public.proposer_eleve(x.e, t, NULL, NULL, NULL, gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, '8 proposer : ' || r::text);
  r := public.enseignants_pour_eleve(x.e);
  PERFORM pg_temp.verifier(r -> 'proposition' -> 'enseignant' ->> 'prenom' = 'Salma' AND NOT (r -> 'proposition' ->> 'perimee')::boolean, '8 la direction voit qu''elle attend sa reponse');
  PERFORM pg_temp.agir(t, 'teacher');
  q := public.mes_eleves_proposes();
  PERFORM pg_temp.verifier(jsonb_array_length(q) = 1 AND q -> 0 -> 'eleve' -> 'nom' = 'null'::jsonb AND q -> 0 -> 'eleve' -> 'photo' = 'null'::jsonb
    AND q -> 0 -> 'chez_lui' -> 0 ->> 'heure' = '19' AND jsonb_array_length(q -> 0 -> 'jours') = 3, '8 ce que lit l''enseignante : ' || q::text);
  PERFORM pg_temp.verifier(pg_temp.erreur_de('SELECT public.eleves_a_placer()') = '42501' AND pg_temp.erreur_de(format('SELECT public.enseignants_pour_eleve(%L)', x.e)) = '42501'
    AND pg_temp.erreur_de(format('SELECT public.enseignant_de_mon_eleve(%L)', x.e)) = '42501', '8 elle ne lit pas la file');
  PERFORM public.repondre_proposition_eleve((q -> 0 ->> 'id')::uuid, false, 'charge');
  PERFORM pg_temp.verifier(public.mes_eleves_proposes() = '[]'::jsonb, '8 repondu, il n''y est plus');
  PERFORM pg_temp.agir(a, 'admin');
  r := public.eleves_a_placer(); SELECT l INTO q FROM jsonb_array_elements(r -> 'eleves') l WHERE l -> 'eleve' ->> 'id' = x.e::text;
  PERFORM pg_temp.verifier(q -> 'enseignant' ->> 'prenom' = 'Noura', '8 apres un refus, la suivante : ' || q::text);
  r := public.enseignants_pour_eleve(x.e);
  PERFORM pg_temp.verifier((SELECT l -> 'refus' ->> 'raison' = 'charge' FROM jsonb_array_elements(r -> 'enseignants') l WHERE l ->> 'id' = t::text), '8 et sa raison reste lisible');
  -- La famille : rien avant, puis son enseignante, aux deux heures.
  PERFORM pg_temp.etre_tuteur(x.g, x.f);
  PERFORM pg_temp.verifier(public.enseignant_de_mon_eleve(x.e) IS NULL, '8 la famille attend');
  PERFORM pg_temp.agir(a, 'admin'); PERFORM public.placer_chez_enseignant(x.e, t2, NULL, NULL, NULL, gen_random_uuid());
  PERFORM pg_temp.etre_tuteur(x.g, x.f);
  r := public.enseignant_de_mon_eleve(x.e);
  PERFORM pg_temp.verifier(r -> 'enseignant' ->> 'prenom' = 'Noura' AND NOT r -> 'enseignant' ? 'nom' AND r -> 'chez_vous' -> 0 ->> 'heure' = '19'
    AND r ->> 'premier' LIKE '%T19:00' AND NOT (r ->> 'deja_commence')::boolean AND r::text NOT LIKE '%prix%', '8 ce que lit la famille : ' || r::text);
  PERFORM pg_temp.etre_tuteur(z.g, z.f);
  PERFORM pg_temp.verifier(pg_temp.erreur_de(format('SELECT public.enseignant_de_mon_eleve(%L)', x.e)) = '42501', '8 une autre famille : 42501');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('8', SQLERRM); END $cas$;

-- ===== 9
DO $cas$ DECLARE a uuid; t uuid; x record; y record; r jsonb; q jsonb; v uuid; k uuid := gen_random_uuid(); BEGIN
  a := pg_temp.admin(); SELECT * INTO x FROM pg_temp.famille(19); SELECT * INTO y FROM pg_temp.famille(NULL); t := pg_temp.ens_dispo('female');
  r := public.placer_sans_enseignant(x.e, NULL, NULL, NULL, k);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, '9 sans enseignant : ' || r::text);
  v := (r -> 'donnees' -> 'classe' ->> 'id')::uuid;
  PERFORM pg_temp.verifier((SELECT teacher_id IS NULL AND etat = 'en_attente_enseignant' AND seuil_max = 5 FROM groupes WHERE id = v)
    AND (SELECT count(*) = 1 FROM groupe_membres WHERE groupe_id = v AND student_id = x.e AND left_at IS NULL) AND NOT EXISTS (SELECT 1 FROM sessions WHERE groupe_id = v)
    AND (SELECT etat = 'classe_validee' AND groupe_id = v FROM demandes_horaires_famille WHERE id = x.d), '9 la classe attend, l''eleve dedans, aucune seance');
  PERFORM pg_temp.verifier((public.placer_sans_enseignant(x.e, NULL, NULL, NULL, k) ->> 'rejoue')::boolean
    AND public.placer_sans_enseignant(x.e, NULL, NULL, NULL, gen_random_uuid()) ->> 'code' = 'deja_en_classe', '9 pas deux classes');
  PERFORM pg_temp.verifier(public.placer_sans_enseignant(y.e, NULL, NULL, NULL, gen_random_uuid()) ->> 'code' = 'creneau_manquant', '9 les heures sont demandees');
  -- Un second eleve la rejoint ; elle reste une seule ligne de la file, avec ses deux eleves.
  PERFORM pg_temp.verifier((public.placer_eleve(y.e, v, 'rejoint la classe', gen_random_uuid()) ->> 'ok')::boolean, '9 un second eleve');
  r := public.eleves_a_placer(0, 30, false);
  SELECT jsonb_agg(l) INTO q FROM jsonb_array_elements(r -> 'eleves') l WHERE l -> 'classe' ->> 'id' = v::text;
  PERFORM pg_temp.verifier(jsonb_array_length(q) = 1 AND jsonb_array_length(q -> 0 -> 'classe' -> 'eleves') = 2 AND q -> 0 -> 'voeu' -> 'creneaux' -> 0 ->> 'heure' = '19'
    AND q -> 0 -> 'enseignant' = 'null'::jsonb AND NOT (r ->> 'cherche')::boolean, '9 dans la file, sans chercher encore : ' || coalesce(q::text, 'absente'));
  -- Par l'un ou l'autre eleve : la meme classe, ses enseignants, une seule proposition.
  r := public.enseignants_pour_eleve(y.e);
  PERFORM pg_temp.verifier(r ->> 'code' IS NULL AND r -> 'classe' ->> 'id' = v::text AND (r ->> 'plafond')::integer > 0
    AND EXISTS (SELECT 1 FROM jsonb_array_elements(r -> 'enseignants') l WHERE l ->> 'id' = t::text AND l -> 'autre_heure' = 'null'::jsonb), '9 ses enseignants : ' || left(r::text, 400));
  PERFORM pg_temp.verifier((public.proposer_eleve(x.e, t, NULL, NULL, NULL, gen_random_uuid()) ->> 'ok')::boolean
    AND public.proposer_eleve(y.e, t, NULL, NULL, NULL, gen_random_uuid()) ->> 'code' = 'deja_propose', '9 une proposition pour la classe');
  PERFORM pg_temp.agir(t, 'teacher');
  q := public.mes_eleves_proposes();
  PERFORM pg_temp.verifier(jsonb_array_length(q) = 1 AND jsonb_array_length(q -> 0 -> 'eleves') = 2, '9 l''enseignante lit ses deux eleves : ' || q::text);
  r := public.repondre_proposition_eleve((q -> 0 ->> 'id')::uuid, true);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r -> 'donnees' ->> 'classe' = v::text AND (SELECT teacher_id = t AND etat = 'active' FROM groupes WHERE id = v)
    AND (SELECT count(*) = 2 * 3 * public.app_config_int('matching_horizon_weeks', 4) FROM session_participants p JOIN sessions s ON s.id = p.session_id WHERE s.groupe_id = v AND p.role = 'student')
    AND (SELECT etat = 'enseignant_affecte' FROM demandes_horaires_famille WHERE id = x.d), '9 la meme classe recoit son enseignante, ses seances, ses deux eleves : ' || r::text);
  SET CONSTRAINTS ALL IMMEDIATE;
  PERFORM pg_temp.verifier((SELECT count(*) = 1 FROM notifications WHERE destinataire = x.g AND evenement = 'tout_est_pret'), '9 un seul « tout est pret »');
  PERFORM pg_temp.agir(a, 'admin');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(public.eleves_a_placer(0, 30, false) -> 'eleves') l WHERE l -> 'classe' ->> 'id' = v::text)
    AND public.enseignants_pour_eleve(x.e) ->> 'code' = 'deja_en_classe', '9 elle n''attend plus');
  -- Annuler un placement sans enseignant.
  SELECT * INTO y FROM pg_temp.famille(20);
  v := (public.placer_sans_enseignant(y.e, NULL, NULL, NULL, gen_random_uuid()) -> 'donnees' -> 'classe' ->> 'id')::uuid;
  r := public.annuler_placement_eleve(y.e, v, 'erreur de saisie', gen_random_uuid());
  PERFORM pg_temp.verifier((r -> 'donnees' ->> 'classe_fermee')::boolean, '9 annule : ' || r::text);
  -- Et tout de suite, par la direction, pour une classe qui attend.
  SELECT * INTO y FROM pg_temp.famille(17); t := pg_temp.ens_dispo('female');
  v := (public.placer_sans_enseignant(y.e, NULL, NULL, NULL, gen_random_uuid()) -> 'donnees' -> 'classe' ->> 'id')::uuid;
  r := public.placer_chez_enseignant(y.e, t, NULL, NULL, NULL, gen_random_uuid());
  PERFORM pg_temp.verifier(r -> 'donnees' -> 'classe' ->> 'id' = v::text, '9 la direction donne l''enseignante a la classe : ' || r::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('9', SQLERRM); END $cas$;

-- ===== 10
DO $cas$ DECLARE a uuid; t uuid; x record; n integer; BEGIN
  a := pg_temp.admin(); SELECT * INTO x FROM pg_temp.famille(); t := pg_temp.ens_dispo('female');
  PERFORM pg_temp.verifier((SELECT value = 'true'::jsonb FROM app_config WHERE key = 'placement.avis_proposition'), '10 allume a l''installation');
  PERFORM public.proposer_eleve(x.e, t, NULL, NULL, NULL, gen_random_uuid());
  SELECT count(*) INTO n FROM notifications WHERE destinataire = t AND evenement = 'eleve_propose' AND destination = '/enseignant/journee' AND ecartee_le IS NULL;
  PERFORM pg_temp.verifier(n = 1, '10 allume : un avis, ' || n);
  PERFORM public.annuler_proposition_eleve(pg_temp.attente(x.e), NULL, gen_random_uuid());
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM notifications WHERE destinataire = t AND ecartee_le IS NULL), '10 retiree : l''avis est ecarte');
  PERFORM pg_temp.regler('placement.avis_proposition', 'false');
  PERFORM public.proposer_eleve(x.e, t, NULL, NULL, NULL, gen_random_uuid());
  PERFORM pg_temp.verifier((SELECT count(*) = 1 FROM notifications WHERE destinataire = t), '10 eteint : rien ne part');
  -- Les bornes des reglages : une valeur absurde est refusee, avec sa raison.
  BEGIN PERFORM pg_temp.regler('placement.attente_longue_minutes', '9999'); RAISE EXCEPTION 'PASSE';
  EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.verifier(SQLERRM LIKE 'reglage du placement hors bornes%', '10 les bornes : ' || SQLERRM); END;
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('10', SQLERRM); END $cas$;

-- ===== Les heures promises sont-elles encore vraies ? (relecture du 02/01/2027)
DO $cas$ DECLARE a uuid; t uuid; x record; y record; r jsonb; v uuid; c uuid; b jsonb; l jsonb; BEGIN
  SET CONSTRAINTS ALL IMMEDIATE;
  -- A : la direction deplace une heure de la classe qui attend pendant que l'enseignant reflechit.
  a := pg_temp.admin(); SELECT * INTO x FROM pg_temp.famille(); t := pg_temp.ens_dispo('female');
  r := public.placer_sans_enseignant(x.e, NULL, NULL, NULL, gen_random_uuid()); c := (r #>> '{donnees,classe,id}')::uuid;
  IF c IS NULL THEN SELECT groupe_id INTO c FROM groupe_membres WHERE student_id = x.e AND left_at IS NULL; END IF;
  b := public.enseignants_pour_eleve(x.e) #> '{voeu,base}';
  PERFORM public.proposer_eleve(x.e, t, NULL, NULL, NULL, gen_random_uuid(), b); SELECT id INTO v FROM private.propositions_placement WHERE eleve_id = x.e AND etat = 'en_attente';
  PERFORM pg_temp.verifier(v IS NOT NULL, 'A une proposition pour la classe');
  PERFORM public.modifier_creneau_classe_admin(c, 1, 18, 2, 9, NULL, 'demande de la famille');
  PERFORM pg_temp.verifier((SELECT etat = 'annulee' AND raison = 'perimee' FROM private.propositions_placement WHERE id = v), 'A la proposition se ferme seule');
  PERFORM pg_temp.verifier((SELECT count(*) = 0 FROM notifications n WHERE n.destinataire = t AND n.evenement = 'eleve_propose' AND n.ecartee_le IS NULL), 'A son avis aussi');
  l := (SELECT q FROM jsonb_array_elements(public.eleves_a_placer(0, 30) -> 'eleves') q WHERE q #>> '{eleve,id}' = x.e::text);
  PERFORM pg_temp.verifier(l -> 'proposition' = 'null'::jsonb, 'A l''eleve revient devant la direction : ' || coalesce(l ->> 'proposition', 'absent'));
  r := public.placer_chez_enseignant(x.e, t, NULL, NULL, NULL, gen_random_uuid(), b);
  PERFORM pg_temp.verifier(r ->> 'code' = 'heures_changees', 'A la direction non plus ne place pas sur un ecran perime : ' || r::text);
  PERFORM pg_temp.agir(t, 'teacher');
  PERFORM pg_temp.verifier(public.mes_eleves_proposes() = '[]'::jsonb, 'A elle ne le lit plus');
  r := public.repondre_proposition_eleve(v, true);
  PERFORM pg_temp.verifier(r ->> 'code' = 'heures_changees' AND (SELECT teacher_id IS NULL FROM groupes WHERE id = c), 'A elle n''herite pas de mardi 9 h : ' || r::text);
  PERFORM pg_temp.agir(a, 'admin');
  r := public.placer_chez_enseignant(x.e, pg_temp.ens_dispo('female'), NULL, NULL, NULL, gen_random_uuid(), public.enseignants_pour_eleve(x.e) #> '{voeu,base}');
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, 'A relue, la direction place : ' || r::text);
  -- B : la famille accepte une autre heure pendant ce temps.
  SELECT * INTO y FROM pg_temp.famille(); t := pg_temp.ens_dispo('female'); PERFORM pg_temp.mk_dispo(t, ARRAY[1,3,5], ARRAY[17,17,17]);
  b := public.enseignants_pour_eleve(y.e) #> '{voeu,base}'; PERFORM public.proposer_eleve(y.e, t, NULL, NULL, NULL, gen_random_uuid(), b); SELECT id INTO v FROM private.propositions_placement WHERE eleve_id = y.e AND etat = 'en_attente';
  r := public.contre_proposer(y.d, '{"jours":[1,3,5],"heure":17}', 'une heure plus tot', gen_random_uuid()); PERFORM pg_temp.verifier((r ->> 'ok')::boolean, 'B contre-proposition : ' || r::text);
  PERFORM pg_temp.verifier((SELECT etat = 'annulee' FROM private.propositions_placement WHERE id = v), 'B une contre-proposition ferme la proposition');
  PERFORM pg_temp.etre_tuteur(y.g, y.f); r := public.repondre_contre_proposition(y.d, true, gen_random_uuid()); PERFORM pg_temp.verifier((r ->> 'ok')::boolean, 'B la famille accepte : ' || r::text);
  PERFORM pg_temp.agir(t, 'teacher'); r := public.repondre_proposition_eleve(v, true);
  PERFORM pg_temp.verifier(r ->> 'code' = 'heures_changees' AND NOT EXISTS (SELECT 1 FROM groupe_membres WHERE student_id = y.e AND left_at IS NULL), 'B aucune classe a l''ancienne heure : ' || r::text);
  PERFORM pg_temp.agir(a, 'admin'); r := public.placer_chez_enseignant(y.e, t, NULL, NULL, NULL, gen_random_uuid(), b);
  PERFORM pg_temp.verifier(r ->> 'code' = 'heures_changees', 'B la direction relit : ' || r::text);
  r := public.proposer_eleve(y.e, t, NULL, NULL, NULL, gen_random_uuid(), public.enseignants_pour_eleve(y.e) #> '{voeu,base}'); PERFORM pg_temp.verifier((r ->> 'ok')::boolean, 'B proposee a nouveau : ' || r::text);
  PERFORM pg_temp.agir(t, 'teacher'); l := public.mes_eleves_proposes();
  PERFORM pg_temp.verifier(jsonb_array_length(l) = 1 AND l #>> '{0,chez_lui,0,heure}' = '17' AND NOT (l #> '{0,eleve}') ? 'id', 'B la nouvelle heure, sans identifiant d''eleve : ' || l::text);
  SELECT id INTO v FROM private.propositions_placement WHERE eleve_id = y.e AND etat = 'en_attente'; r := public.repondre_proposition_eleve(v, true);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (SELECT count(*) = 3 FROM groupes g CROSS JOIN LATERAL app_private.creneaux_de_classe_minutes(g.id) k WHERE g.teacher_id = t AND k.heure = 17), 'B a 17 h : ' || r::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('A et B', SQLERRM); END $cas$;

-- ===== Place autrement : l'avis de l'enseignant se referme, et il ne peut plus accepter.
DO $cas$ DECLARE a uuid; t uuid; u uuid; x record; r jsonb; v uuid; c uuid; BEGIN
  SET CONSTRAINTS ALL IMMEDIATE;
  a := pg_temp.admin(); SELECT * INTO x FROM pg_temp.famille(); t := pg_temp.ens_dispo('female');
  PERFORM public.proposer_eleve(x.e, t, NULL, NULL, NULL, gen_random_uuid()); SELECT id INTO v FROM private.propositions_placement WHERE eleve_id = x.e AND etat = 'en_attente';
  PERFORM pg_temp.verifier((SELECT count(*) = 1 FROM notifications n WHERE n.destinataire = t AND n.evenement = 'eleve_propose' AND n.ecartee_le IS NULL), 'autrement : un avis pose');
  c := pg_temp.mk_classe('Classe', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[10], 'Europe/Paris', 6, NULL);
  r := public.placer_eleve(x.e, c, 'par l''ancien geste', gen_random_uuid()); PERFORM pg_temp.verifier((r ->> 'ok')::boolean, 'autrement : ' || r::text);
  PERFORM pg_temp.verifier((SELECT etat = 'annulee' FROM private.propositions_placement WHERE id = v) AND (SELECT count(*) = 0 FROM notifications n WHERE n.destinataire = t AND n.evenement = 'eleve_propose' AND n.ecartee_le IS NULL), 'autrement : la proposition et son avis se ferment');
  PERFORM pg_temp.agir(t, 'teacher'); r := public.repondre_proposition_eleve(v, true);
  PERFORM pg_temp.verifier(r ->> 'code' = 'proposition_fermee', 'autrement : rien ne se promet a nouveau : ' || r::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('place autrement', SQLERRM); END $cas$;

DO $$ DECLARE v text; BEGIN
  SELECT string_agg(cas || ' : ' || coalesce(detail, ''), E'\n') INTO v FROM pg_temp.resultats WHERE NOT ok;
  IF v IS NOT NULL THEN RAISE EXCEPTION 'PLACER UN ELEVE ROUGE : %', v; END IF;
END $$;
SELECT count(*) AS cas_verts FROM pg_temp.resultats WHERE ok;
