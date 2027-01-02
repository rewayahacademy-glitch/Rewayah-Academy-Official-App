-- PLACER SANS LA DIRECTION (second temps de « Placer un eleve », directeur, 02/01/2027 : « comment l'assignation des classes se
-- ferra même à mon absence »). ETEINT par defaut : placement.automatique = false.
-- Allume, l'application fait ce que ferait la direction, avec les memes verifications :
--   . un eleve, ou une classe sans enseignant, attend depuis plus de placement.automatique_delai_heures ;
--   . d'abord une classe qui existe, aux heures exactes que sa famille a donnees (ou celle qu'elle a choisie) : il y entre ;
--   . sinon le meilleur enseignant recoit la proposition ; sans reponse apres placement.reponse_enseignant_heures, ou s'il dit
--     non, c'est au suivant ; un eleve n'est jamais chez quelqu'un qui n'a pas accepte ;
--   . personne : la direction est prevenue une fois, pour ces heures-la.
-- Chaque decision est ecrite (private.ge_journal, et le journal de l'eleve) et lue : « Place automatiquement le ... ». La
-- direction garde tous ses gestes ; une proposition qu'elle retire remet le compteur du delai a zero.
-- 0 effacement, rejouable. Suite de 20261226402730.
SET LOCAL lock_timeout = '5s';
INSERT INTO public.app_config (key, value) VALUES
  ('placement.automatique', 'false'::jsonb),
  ('placement.automatique_delai_heures', '24'::jsonb),
  ('placement.reponse_enseignant_heures', '24'::jsonb)
ON CONFLICT (key) DO NOTHING;

-- Quand le passage a regarde chaque eleve : ceux sans solution ne prennent pas la place des autres.
CREATE TABLE IF NOT EXISTS private.placement_automatique_vus (eleve_id uuid PRIMARY KEY REFERENCES public.profiles(id), vu_le timestamptz NOT NULL);
ALTER TABLE private.placement_automatique_vus ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.placement_automatique_vus FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION private.auto_noter(p_eleve uuid, p_code text, p_details jsonb)
RETURNS void LANGUAGE sql SECURITY DEFINER SET search_path = ''
AS $$ INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, foyer_id, issue, code, details)
      VALUES (CASE p_code WHEN 'place' THEN 'placement_automatique' WHEN 'propose' THEN 'proposition_automatique'
                WHEN 'sans_reponse' THEN 'proposition_sans_reponse' ELSE 'placement_sans_personne' END, NULL, 'eleve', p_eleve, private.ge_foyer_de(p_eleve), 'fait', p_code, p_details) $$;

-- L'enseignant a accepte un eleve que l'application lui avait propose : la ligne « Place automatiquement ».
CREATE OR REPLACE FUNCTION private.auto_acceptee()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  -- Une ligne par eleve de la classe : chacun a son dossier.
  PERFORM private.auto_noter(m.student_id, 'place', pg_catalog.jsonb_build_object('proposition', NEW.id, 'classe', NEW.classe_id, 'enseignant', NEW.enseignant_id))
     FROM public.groupe_membres m WHERE m.groupe_id = NEW.classe_id AND m.left_at IS NULL;
  RETURN NULL;
END $$;
-- pla_suites accepte aussi une proposition quand la direction place elle-meme : close_par dit qui.
CREATE OR REPLACE TRIGGER propositions_placement_auto AFTER UPDATE OF etat ON private.propositions_placement
  FOR EACH ROW WHEN (OLD.etat = 'en_attente' AND NEW.etat = 'acceptee' AND NEW.proposee_par IS NULL AND NEW.close_par = NEW.enseignant_id) EXECUTE FUNCTION private.auto_acceptee();

-- Un eleve (ou la classe ouverte par son premier eleve). Rend ce qui a ete fait : 'classe', 'propose', 'personne', ou rien.
CREATE OR REPLACE FUNCTION private.auto_un(p_eleve uuid)
RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' SET jit = 'off'
AS $$
DECLARE v jsonb; v_l jsonb; v_c uuid; v_t uuid; r jsonb; v_id uuid; v_cle text; v_h text[]; v_p uuid;
BEGIN
  PERFORM private.ge_verrouiller('foyer', coalesce(private.ge_foyer_de(p_eleve), p_eleve));
  PERFORM private.ge_verrouiller('eleve', p_eleve);
  v := private.pla_voeu(p_eleve);
  IF v ->> 'code' IS NOT NULL THEN RETURN NULL; END IF;
  IF v ->> 'classe' IS NOT NULL THEN
    PERFORM private.ge_verrouiller('classe', (v ->> 'classe')::uuid);
    IF EXISTS (SELECT 1 FROM private.reunions_classes x WHERE x.etat = 'en_attente' AND x.source_id = (v ->> 'classe')::uuid) THEN RETURN NULL; END IF;
  ELSE
    PERFORM 1 FROM public.demandes_horaires_famille d WHERE d.id = (v ->> 'demande')::uuid AND d.etat = 'envoyee' FOR UPDATE;
    -- Ce qui manque au dossier (photo, genre) se lit deja sur l'ecran : la famille ou la direction le complete.
    IF NOT FOUND OR private.pla_empechement(p_eleve) IS NOT NULL OR NOT private.ge_est_officiel(p_eleve) THEN RETURN NULL; END IF;
  END IF;
  IF EXISTS (SELECT 1 FROM private.propositions_placement x WHERE x.etat = 'en_attente' AND (x.eleve_id = p_eleve OR x.voeu ->> 'classe' = v ->> 'classe')) THEN RETURN NULL; END IF;

  -- 1. Une classe qui existe. Ses heures sont celles de la famille, sinon c'est a elle de dire oui, et cela passe par la direction.
  v_h := private.reu_heures(v -> 'creneaux', v ->> 'fuseau');
  FOR v_c IN SELECT (c.x ->> 'id')::uuid FROM pg_catalog.jsonb_array_elements(private.pla_classes(p_eleve, v)) WITH ORDINALITY c(x, n)
              WHERE (c.x ->> 'choisie')::boolean OR (c.x ->> 'conseillee')::boolean ORDER BY c.n LOOP
    CONTINUE WHEN private.reu_heures_classe(v_c) <> v_h;
    PERFORM private.ge_verrouiller('classe', v_c);
    PERFORM 1 FROM public.groupes g WHERE g.id = v_c FOR UPDATE;
    CONTINUE WHEN private.reu_places(v_c) < 1 OR pg_catalog.cardinality(private.ge_placement_refus(p_eleve, v_c)) > 0;
    PERFORM private.ge_fixer_genre_classe(p_eleve, v_c);
    INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES (v_c, p_eleve);
    PERFORM public.log_sensitive_access('eleve_ajoute_groupe', 'groupe_membres', v_c::text, pg_catalog.jsonb_build_object('student_id', p_eleve, 'motif', 'placement automatique'));
    PERFORM private.pla_suites(p_eleve, v_c, v, NULL);
    PERFORM private.auto_noter(p_eleve, 'place', pg_catalog.jsonb_build_object('classe', v_c));
    RETURN 'classe';
  END LOOP;

  -- 2. Le meilleur enseignant qui n'a pas deja dit non, ou laisse passer, a ces memes heures.
  FOR v_t IN SELECT c.enseignant FROM private.pla_candidats(p_eleve, v) c WHERE c.etat IN ('libre', 'non_declare')
                AND NOT EXISTS (SELECT 1 FROM private.propositions_placement x WHERE x.enseignant_id = c.enseignant AND x.etat IN ('refusee', 'expiree')
                      AND (x.eleve_id = p_eleve OR x.voeu ->> 'classe' = v ->> 'classe') AND x.voeu -> 'creneaux' = v -> 'creneaux')
              ORDER BY c.rang LOOP
    -- Dans la langue qui les relie : sa premiere, sinon sa deuxieme (20261226402705).
    v_l := private.pla_avec_langue(p_eleve, v, v_t);
    CONTINUE WHEN v_l ->> 'code' IS NOT NULL;
    r := private.pla_tenter(p_eleve, v_t, v_l, NULL, 'essai', true);
    CONTINUE WHEN r ? 'code';
    -- Chez lui c'est la nuit (moteur.enseignants.plage_confort) : on attend son matin, son telephone ne sonne pas.
    IF NOT (SELECT pg_catalog.date_part('hour', pg_catalog.now() AT TIME ZONE coalesce((SELECT tp.timezone_iana FROM public.teacher_profiles tp WHERE tp.profile_id = v_t), private.fuseau_academie()))
                   BETWEEN (c.j ->> 0)::integer AND (c.j ->> 1)::integer - 1 FROM (SELECT private.moteur_reglage('moteur.enseignants.plage_confort') AS j) c) THEN RETURN NULL; END IF;
    INSERT INTO private.propositions_placement (eleve_id, enseignant_id, demande_id, voeu, proposee_par) VALUES (p_eleve, v_t, (v ->> 'demande')::uuid, v_l, NULL) RETURNING id INTO v_id;
    PERFORM private.pla_avis_proposition(v_id);
    PERFORM private.auto_noter(p_eleve, 'propose', pg_catalog.jsonb_build_object('proposition', v_id, 'enseignant', v_t));
    RETURN 'propose';
  END LOOP;

  -- 3. Personne : la direction, une fois pour cet eleve a ces heures.
  v_cle := 'placement_sans_enseignant:' || coalesce(v ->> 'classe', p_eleve::text) || ':' || pg_catalog.md5(v_h::text);
  INSERT INTO public.alertes_direction_envoyees (cle, evenement) VALUES (v_cle, 'placement_sans_enseignant') ON CONFLICT DO NOTHING;
  IF NOT FOUND THEN RETURN NULL; END IF;
  FOR v_p IN SELECT d FROM private.cy_direction() d LOOP
    PERFORM private.push1_ajouter(v_p, 'placement_sans_enseignant', pg_catalog.jsonb_build_object('portee', 'direction', 'eleve_id', p_eleve,
              'eleve_prenom', (SELECT p.first_name FROM public.profiles p WHERE p.id = p_eleve)), '/admin/operations/demandes-creneaux/' || p_eleve::text, v_cle);
  END LOOP;
  PERFORM private.auto_noter(p_eleve, 'personne', '{}'::jsonb);
  RETURN 'personne';
END $$;

-- Le passage. Eteint : il ne fait rien. Un seul eleve a la fois : il ne tient que les verrous d'une famille et ne croise
-- jamais les gestes de la direction. Un eleve qui echoue laisse une trace, et le passage suivant prend un autre.
CREATE OR REPLACE FUNCTION private.auto_passer()
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' SET jit = 'off'
AS $$
DECLARE v_eleve uuid; v_p uuid; v_fait text; v_delai interval; v_rep interval;
BEGIN
  IF NOT coalesce((SELECT c.value = 'true'::jsonb FROM public.app_config c WHERE c.key = 'placement.automatique'), false) THEN RETURN '{"eteint":true}'::jsonb; END IF;
  IF NOT pg_catalog.pg_try_advisory_xact_lock(pg_catalog.hashtextextended('placement-automatique', 0)) THEN RETURN '{"occupe":true}'::jsonb; END IF;
  v_delai := pg_catalog.make_interval(hours => public.app_config_int('placement.automatique_delai_heures', 24));
  v_rep := pg_catalog.make_interval(hours => public.app_config_int('placement.reponse_enseignant_heures', 24));

  -- Une proposition restee sans reponse se ferme, et c'est au suivant tout de suite.
  SELECT x.id, x.eleve_id INTO v_p, v_eleve FROM private.propositions_placement x WHERE x.etat = 'en_attente' AND x.proposee_le < pg_catalog.now() - v_rep ORDER BY x.proposee_le LIMIT 1;
  IF FOUND THEN
    PERFORM private.ge_verrouiller('foyer', coalesce(private.ge_foyer_de(v_eleve), v_eleve));
    PERFORM private.ge_verrouiller('eleve', v_eleve);
    UPDATE private.propositions_placement SET etat = 'expiree', raison = 'sans_reponse', close_le = pg_catalog.clock_timestamp() WHERE id = v_p AND etat = 'en_attente';
    IF FOUND THEN PERFORM private.auto_noter(v_eleve, 'sans_reponse', pg_catalog.jsonb_build_object('proposition', v_p)); END IF;
  ELSE
    SELECT q.eleve INTO v_eleve FROM (
      SELECT f.eleve_id AS eleve, NULL::uuid AS classe, greatest(d.created_at, coalesce(d.contre_proposition_repondue_le, d.created_at)) AS le
        FROM private.ge_eleves_phases((pg_catalog.now() AT TIME ZONE private.fuseau_academie())::date) f
        JOIN public.demandes_horaires_famille d ON d.eleve_id = f.eleve_id AND d.etat = 'envoyee' AND NOT (d.contre_proposition IS NOT NULL AND d.contre_proposition_reponse IS NULL)
       WHERE f.phase = 'accepte_sans_classe'
      UNION ALL
      SELECT m.student_id, g.id, g.created_at FROM public.groupes g
        CROSS JOIN LATERAL (SELECT x.student_id FROM public.groupe_membres x WHERE x.groupe_id = g.id AND x.left_at IS NULL ORDER BY x.joined_at, x.student_id LIMIT 1) m
       WHERE g.ended_at IS NULL AND g.teacher_id IS NULL) q
     WHERE NOT EXISTS (SELECT 1 FROM private.propositions_placement x WHERE x.etat = 'en_attente' AND (x.eleve_id = q.eleve OR x.voeu ->> 'classe' = q.classe::text))
       -- La direction a retire une proposition : elle s'en occupe ; le delai repart de la.
       AND greatest(q.le, (SELECT pg_catalog.max(x.close_le) FROM private.propositions_placement x WHERE x.eleve_id = q.eleve AND x.etat = 'annulee' AND x.raison = 'direction')) < pg_catalog.now() - v_delai
     ORDER BY (SELECT u.vu_le FROM private.placement_automatique_vus u WHERE u.eleve_id = q.eleve) NULLS FIRST, q.le LIMIT 1;
    IF NOT FOUND THEN RETURN '{}'::jsonb; END IF;
  END IF;

  BEGIN
    v_fait := private.auto_un(v_eleve);
  EXCEPTION WHEN OTHERS THEN
    v_fait := 'echec';
    INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, issue, code, details)
    VALUES ('placement_automatique_echec', NULL, 'reglage', v_eleve, 'refuse', 'echec', pg_catalog.jsonb_build_object('sqlstate', SQLSTATE, 'message', pg_catalog.left(SQLERRM, 300)));
  END;
  INSERT INTO private.placement_automatique_vus (eleve_id, vu_le) VALUES (v_eleve, pg_catalog.clock_timestamp()) ON CONFLICT (eleve_id) DO UPDATE SET vu_le = EXCLUDED.vu_le;
  RETURN pg_catalog.jsonb_build_object(coalesce(v_fait, 'rien'), 1);
END $$;

-- Ce que l'application a place seule, tant que l'eleve y est : la direction le lit et peut tout changer.
CREATE OR REPLACE FUNCTION public.placements_automatiques(p_taille integer DEFAULT 10)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  PERFORM private.exiger_capacite('classes.placer');
  RETURN pg_catalog.jsonb_build_object('allume', coalesce((SELECT c.value = 'true'::jsonb FROM public.app_config c WHERE c.key = 'placement.automatique'), false),
    'delai_heures', public.app_config_int('placement.automatique_delai_heures', 24), 'reponse_heures', public.app_config_int('placement.reponse_enseignant_heures', 24),
    'faits', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('le', q.cree_le, 'eleve', private.pla_eleve_json(q.cible_id, true), 'classe', q.classe,
        'enseignant', CASE WHEN g.teacher_id IS NOT NULL THEN private.pla_enseignant_json(g.teacher_id) END) ORDER BY q.cree_le DESC)
      FROM (SELECT j.cree_le, j.cible_id, (j.details ->> 'classe')::uuid AS classe FROM private.ge_journal j
             WHERE j.geste = 'placement_automatique' AND j.code = 'place'
               AND EXISTS (SELECT 1 FROM public.groupe_membres m WHERE m.student_id = j.cible_id AND m.groupe_id = (j.details ->> 'classe')::uuid AND m.left_at IS NULL)
             ORDER BY j.cree_le DESC LIMIT least(greatest(coalesce(p_taille, 10), 1), 50)) q JOIN public.groupes g ON g.id = q.classe AND g.ended_at IS NULL), '[]'::jsonb));
END $$;

DO $planifier$
BEGIN
  IF pg_catalog.to_regclass('cron.job') IS NOT NULL THEN
    EXECUTE $q$SELECT cron.schedule('placement-automatique', '*/2 * * * *', 'SELECT private.auto_passer()')$q$;
  END IF;
END
$planifier$;
REVOKE ALL ON FUNCTION private.auto_noter(uuid, text, jsonb), private.auto_acceptee(), private.auto_un(uuid), private.auto_passer() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.placements_automatiques(integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.placements_automatiques(integer) TO authenticated;
