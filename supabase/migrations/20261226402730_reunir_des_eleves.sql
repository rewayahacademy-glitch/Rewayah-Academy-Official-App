-- REUNIR DES ELEVES (second temps de « Placer un eleve », directeur, 02/01/2027 : « comment faire alors pour regrouper certaines
-- personnes dans une même classe ? »). L'ecran « Eleves a placer » dit qui pourrait etre ensemble, et un geste les reunit :
--   . qui convient a qui : le moteur existant (private.moteur_classer, ses notes et ses reglages moteur.classes.*), l'heure mise a part,
--     puisque c'est elle qu'on propose de changer ; puis la porte de tout placement (private.ge_placement_refus) ;
--   . memes heures : tout de suite, par la fusion existante (public.fusionner_classes) ou le deplacement existant
--     (app_private.deplacer_membre_classe) ; l'ancienne classe ferme ;
--   . autres heures : chaque famille doit d'abord dire oui. Tant qu'une seule n'a pas repondu, rien ne bouge ; un non, et tout reste en place ;
--   . un eleve sans classe suit les gestes existants : placer_eleve, ou contre_proposer quand l'heure change.
-- L'avis aux familles est ecrit mais eteint (placement.avis_reunion = false) : il ne part qu'apres l'accord du directeur.
-- Un CHECK est reecrit (seule exception admise) ; rien ne s'efface. Rejouable. Suite de 20261226402720.
SET LOCAL lock_timeout = '5s';

DO $checks$
DECLARE v text := (SELECT pg_catalog.pg_get_constraintdef(k.oid) FROM pg_catalog.pg_constraint k
                    WHERE k.conrelid = 'public.notifications'::pg_catalog.regclass AND k.conname = 'notifications_evenement_check');
BEGIN
  IF v IS NULL OR v !~ '^CHECK \(.*\)$' THEN
    RAISE EXCEPTION 'REUNIR : forme inattendue de la contrainte';
  END IF;
  -- Les deux avis de ce temps d'un coup : reunion_proposee (famille, eteint) et placement_sans_enseignant (direction, 20261226402740).
  IF pg_catalog.strpos(v, '''reunion_proposee''') = 0 THEN
    EXECUTE pg_catalog.format('ALTER TABLE public.notifications DROP CONSTRAINT notifications_evenement_check, '
      'ADD CONSTRAINT notifications_evenement_check CHECK (%s OR (evenement = ANY (ARRAY[%L, %L]))) NOT VALID', pg_catalog.substr(v, 7), 'reunion_proposee', 'placement_sans_enseignant');
    ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_evenement_check;
  END IF;
END
$checks$;
INSERT INTO private.notification_courriel (evenement, portee, courriel) VALUES ('reunion_proposee', '*', false), ('placement_sans_enseignant', '*', false)
  ON CONFLICT (evenement, portee) DO NOTHING;
INSERT INTO private.push_evenements (evenement, categorie) VALUES ('reunion_proposee', 'classes'), ('placement_sans_enseignant', 'classes') ON CONFLICT (evenement) DO NOTHING;

-- Les reglages du second temps, avec leurs bornes (page des reglages, « Classes et placement »).
CREATE OR REPLACE FUNCTION app_private.app_config_placement_bornes()
RETURNS trigger LANGUAGE plpgsql SET search_path = ''
AS $$
DECLARE v_min integer; v_max integer;
BEGIN
  SELECT b.mini, b.maxi INTO v_min, v_max FROM (VALUES ('placement.attente_longue_minutes', 5, 180), ('placement.meme_journee_minutes', 60, 720),
    ('placement.autre_heure_ecart_minutes', 15, 720), ('placement.automatique_delai_heures', 1, 336), ('placement.reponse_enseignant_heures', 1, 168)) b(cle, mini, maxi) WHERE b.cle = NEW.key;
  IF v_min IS NOT NULL AND NOT (pg_catalog.jsonb_typeof(NEW.value) = 'number' AND (NEW.value #>> '{}') ~ '^[0-9]{1,4}$' AND (NEW.value #>> '{}')::integer BETWEEN v_min AND v_max) THEN
    RAISE EXCEPTION 'reglage du placement hors bornes : % (de % a %)', NEW.key, v_min, v_max USING ERRCODE = '22023';
  END IF;
  IF NEW.key IN ('placement.avis_proposition', 'placement.avis_reunion', 'placement.automatique') AND pg_catalog.jsonb_typeof(NEW.value) <> 'boolean' THEN
    RAISE EXCEPTION 'reglage du placement : oui ou non attendu' USING ERRCODE = '22023';
  END IF;
  RETURN NEW;
END $$;
INSERT INTO public.app_config (key, value) VALUES ('placement.avis_reunion', 'false'::jsonb) ON CONFLICT (key) DO NOTHING;

-- Une petite classe a qui l'on propose de rejoindre une autre, a d'autres heures ; et la reponse de chaque famille.
CREATE TABLE IF NOT EXISTS private.reunions_classes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  source_id uuid NOT NULL REFERENCES public.groupes(id),
  cible_id uuid NOT NULL REFERENCES public.groupes(id),
  etat text NOT NULL DEFAULT 'en_attente' CHECK (etat IN ('en_attente', 'faite', 'refusee', 'annulee')),
  -- Les heures promises, figees, a l'heure de l'academie : si la classe en change avant la derniere reponse, le oui ne vaut plus.
  heures text[] NOT NULL,
  proposee_par uuid NOT NULL REFERENCES public.profiles(id),
  proposee_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  close_par uuid REFERENCES public.profiles(id),
  close_le timestamptz,
  raison text,
  CHECK (source_id <> cible_id),
  CHECK ((etat = 'en_attente') = (close_le IS NULL))
);
CREATE TABLE IF NOT EXISTS private.reunions_accords (
  reunion_id uuid NOT NULL REFERENCES private.reunions_classes(id),
  eleve_id uuid NOT NULL REFERENCES public.profiles(id),
  accepte boolean,
  repondu_par uuid REFERENCES public.profiles(id),
  repondu_le timestamptz,
  PRIMARY KEY (reunion_id, eleve_id)
);
ALTER TABLE private.reunions_classes ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.reunions_accords ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.reunions_classes, private.reunions_accords FROM PUBLIC, anon, authenticated;
CREATE UNIQUE INDEX IF NOT EXISTS reunions_classes_une_par_source ON private.reunions_classes (source_id) WHERE etat = 'en_attente';
CREATE INDEX IF NOT EXISTS reunions_classes_source ON private.reunions_classes (source_id, cible_id);
CREATE INDEX IF NOT EXISTS reunions_classes_cible ON private.reunions_classes (cible_id, etat);
CREATE INDEX IF NOT EXISTS reunions_accords_eleve ON private.reunions_accords (eleve_id);

INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
  ('reunir_eleves', 'classes.placer', 'classes', 'Reunir de petites classes et des eleves dans une classe ; si l''heure change, chaque famille dit d''abord oui',
   '[{"nom":"p_cible","type":"uuid"},{"nom":"p_classes","type":"uuid[]"},{"nom":"p_eleves","type":"uuid[]"},{"nom":"p_motif","type":"text"},{"nom":"p_cle","type":"uuid"}]', false, 'jamais', 'PLACER-UN-ELEVE'),
  ('annuler_reunion', 'classes.placer', 'classes', 'Retirer une demande de reunion tant que toutes les familles n''ont pas repondu',
   '[{"nom":"p_reunion","type":"uuid"},{"nom":"p_motif","type":"text"},{"nom":"p_cle","type":"uuid"}]', false, 'jamais', 'PLACER-UN-ELEVE')
ON CONFLICT (nom) DO NOTHING;

-- Les heures d'une classe, ou d'un voeu, a l'heure de l'academie : deux listes egales, memes heures.
CREATE OR REPLACE FUNCTION private.reu_heures(p_creneaux jsonb, p_fuseau text)
RETURNS text[] LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$ SELECT coalesce(pg_catalog.array_agg((c ->> 'jour') || ':' || (c ->> 'heure') || ':' || (c ->> 'minute') ORDER BY (c ->> 'jour')::integer, (c ->> 'heure')::integer, (c ->> 'minute')::integer), '{}')
        FROM pg_catalog.jsonb_array_elements(private.pla_ailleurs(p_creneaux, p_fuseau, private.fuseau_academie())) c $$;
CREATE OR REPLACE FUNCTION private.reu_creneaux(p_classe uuid)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$ SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', c.jour, 'heure', c.heure, 'minute', c.minute, 'duree', c.duree) ORDER BY c.jour, c.heure)
        FROM app_private.creneaux_de_classe_minutes(p_classe) c $$;
CREATE OR REPLACE FUNCTION private.reu_heures_classe(p_classe uuid)
RETURNS text[] LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$ SELECT private.reu_heures(private.reu_creneaux(p_classe), g.timezone_iana) FROM public.groupes g WHERE g.id = p_classe $$;

-- Les places encore libres, moins celles promises a des familles qui n'ont pas repondu.
CREATE OR REPLACE FUNCTION private.reu_places(p_classe uuid, p_sauf uuid DEFAULT NULL)
RETURNS integer LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$ SELECT g.seuil_max - (SELECT pg_catalog.count(*)::integer FROM public.groupe_membres m WHERE m.groupe_id = g.id AND m.left_at IS NULL)
        - (SELECT pg_catalog.count(*)::integer FROM private.reunions_classes r JOIN private.reunions_accords a ON a.reunion_id = r.id
            WHERE r.cible_id = g.id AND r.etat = 'en_attente' AND r.id IS DISTINCT FROM p_sauf)
        FROM public.groupes g WHERE g.id = p_classe $$;

-- La langue ou tous se retrouvent (20261226402705) : celle de la classe si chacun l'a, sinon, tant qu'elle n'a pas d'enseignant, une
-- langue que tous ont parmi leurs deux. NULL : aucune. p_arrivants : ceux qui rejoignent.
CREATE OR REPLACE FUNCTION private.reu_langue(p_cible uuid, p_arrivants uuid[])
RETURNS text LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  WITH g AS (SELECT x.langue_code, x.teacher_id FROM public.groupes x WHERE x.id = p_cible),
  arrive AS MATERIALIZED (SELECT private.pla_langues(a) -> 'langues' AS l FROM pg_catalog.unnest(p_arrivants) a),
  la AS MATERIALIZED (SELECT private.pla_langues(m.student_id) -> 'langues' AS l FROM public.groupe_membres m WHERE m.groupe_id = p_cible AND m.left_at IS NULL)
  SELECT q.code FROM (
    -- La langue de la classe vaut pour ceux qui y sont deja.
    SELECT g.langue_code AS code, 0 AS rang FROM g WHERE g.langue_code IS NOT NULL AND NOT EXISTS (SELECT 1 FROM arrive a WHERE NOT a.l ? g.langue_code)
    UNION ALL
    SELECT c.code, 1 + c.ordre FROM public.langues_cours c, g WHERE c.actif AND g.teacher_id IS NULL AND EXISTS (SELECT 1 FROM la)
       AND NOT EXISTS (SELECT 1 FROM arrive a WHERE NOT a.l ? c.code) AND NOT EXISTS (SELECT 1 FROM la a WHERE NOT a.l ? c.code)) q
   ORDER BY q.rang LIMIT 1 $$;
CREATE OR REPLACE FUNCTION private.reu_eleves(p_classe uuid)
RETURNS uuid[] LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$ SELECT coalesce(pg_catalog.array_agg(m.student_id ORDER BY m.joined_at, m.student_id), '{}') FROM public.groupe_membres m WHERE m.groupe_id = p_classe AND m.left_at IS NULL $$;

-- Ce qui empeche une classe d'en rejoindre une autre : la porte de tout placement, pour chacun de ses eleves.
CREATE OR REPLACE FUNCTION private.reu_refus(p_source uuid, p_cible uuid, p_sauf uuid DEFAULT NULL)
RETURNS text LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_s public.groupes%ROWTYPE; v_c public.groupes%ROWTYPE; v_m uuid; v_r text; v_n integer := 0;
BEGIN
  SELECT g.* INTO v_s FROM public.groupes g WHERE g.id = p_source;
  SELECT g.* INTO v_c FROM public.groupes g WHERE g.id = p_cible;
  IF v_s.id IS NULL OR v_c.id IS NULL THEN RETURN 'introuvable'; END IF;
  IF v_s.ended_at IS NOT NULL OR v_c.ended_at IS NOT NULL THEN RETURN 'classe_fermee'; END IF;
  IF v_s.format <> 'groupe' OR v_c.format <> 'groupe' THEN RETURN 'cours_individuel'; END IF;
  -- Seule une classe qui attend encore son enseignant en rejoint une autre ici : aucun enseignant ne perd ses eleves.
  IF v_s.teacher_id IS NOT NULL THEN RETURN 'classe_a_un_enseignant'; END IF;
  IF EXISTS (SELECT 1 FROM private.propositions_placement x WHERE x.etat = 'en_attente' AND x.voeu ->> 'classe' = p_source::text) THEN RETURN 'deja_propose'; END IF;
  IF EXISTS (SELECT 1 FROM private.reunions_classes x WHERE x.etat = 'en_attente' AND x.id IS DISTINCT FROM p_sauf AND (x.source_id IN (p_source, p_cible) OR x.cible_id = p_source)) THEN
    RETURN 'reunion_en_cours';
  END IF;
  FOR v_m IN SELECT m.student_id FROM public.groupe_membres m WHERE m.groupe_id = p_source AND m.left_at IS NULL LOOP
    v_n := v_n + 1;
    SELECT u.r INTO v_r FROM pg_catalog.unnest(private.ge_placement_refus(v_m, p_cible)) WITH ORDINALITY u(r, n) WHERE u.r <> 'deja_en_classe' ORDER BY u.n LIMIT 1;
    IF v_r IS NOT NULL THEN RETURN v_r; END IF;
  END LOOP;
  IF v_n = 0 THEN RETURN 'introuvable'; END IF;
  IF private.reu_langue(p_cible, private.reu_eleves(p_source)) IS NULL THEN RETURN 'sans_langue_commune'; END IF;
  IF v_n > private.reu_places(p_cible, p_sauf) THEN RETURN 'classe_pleine'; END IF;
  RETURN NULL;
END $$;

-- Toujours dans le meme ordre que les autres gestes : foyers, eleves, classes.
CREATE OR REPLACE FUNCTION private.reu_verrouiller(p_classes uuid[], p_eleves uuid[] DEFAULT '{}')
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_e uuid[]; v uuid;
BEGIN
  SELECT coalesce(pg_catalog.array_agg(DISTINCT q.e), '{}') INTO v_e FROM (SELECT m.student_id AS e FROM public.groupe_membres m WHERE m.groupe_id = ANY (p_classes) AND m.left_at IS NULL
    UNION SELECT pg_catalog.unnest(p_eleves)) q;
  FOR v IN SELECT DISTINCT coalesce(private.ge_foyer_de(x), x) AS f FROM pg_catalog.unnest(v_e) x ORDER BY 1 LOOP PERFORM private.ge_verrouiller('foyer', v); END LOOP;
  FOR v IN SELECT x FROM pg_catalog.unnest(v_e) x ORDER BY 1 LOOP PERFORM private.ge_verrouiller('eleve', v); END LOOP;
  FOR v IN SELECT DISTINCT x FROM pg_catalog.unnest(p_classes) x ORDER BY 1 LOOP PERFORM private.ge_verrouiller('classe', v); END LOOP;
  PERFORM 1 FROM public.groupes g WHERE g.id = ANY (p_classes) ORDER BY g.id FOR UPDATE;
END $$;

-- La classe prend la langue ou tous se retrouvent.
CREATE OR REPLACE FUNCTION private.reu_poser_langue(p_cible uuid, p_arrivants uuid[])
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_l text := private.reu_langue(p_cible, p_arrivants);
BEGIN
  IF v_l IS NULL THEN RAISE EXCEPTION 'pla:sans_langue_commune'; END IF;
  UPDATE public.groupes g SET langue_code = v_l WHERE g.id = p_cible AND g.langue_code IS DISTINCT FROM v_l;
  IF FOUND THEN PERFORM public.log_sensitive_access('langue_classe_changee', 'groupes', p_cible::text, pg_catalog.jsonb_build_object('langue', v_l, 'par', 'reunir')); END IF;
END $$;

-- La reunion elle-meme, tout ou rien. Un refus leve 'pla:<code>'.
CREATE OR REPLACE FUNCTION private.reu_executer(p_source uuid, p_cible uuid, p_acteur uuid, p_sauf uuid DEFAULT NULL)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_r text := private.reu_refus(p_source, p_cible, p_sauf); v_m uuid; v_n integer := 0; f jsonb;
BEGIN
  IF v_r IS NOT NULL THEN RAISE EXCEPTION 'pla:%', v_r; END IF;
  PERFORM private.reu_poser_langue(p_cible, private.reu_eleves(p_source));
  IF p_acteur = auth.uid() AND coalesce(private.a_capacite('classes.gerer'), false)
     AND (SELECT n.cle FROM app_private.classes_numerotees() n WHERE n.groupe_id = p_source) = (SELECT n.cle FROM app_private.classes_numerotees() n WHERE n.groupe_id = p_cible) THEN
    f := public.fusionner_classes(p_source, p_cible, 'reunir:' || p_source::text);
    IF f ->> 'statut' <> 'faite' THEN RAISE EXCEPTION 'pla:%', CASE f ->> 'motif' WHEN 'cible_pleine' THEN 'classe_pleine' ELSE coalesce(f ->> 'motif', 'placement_impossible') END; END IF;
    RETURN;
  END IF;
  FOR v_m IN SELECT m.student_id FROM public.groupe_membres m WHERE m.groupe_id = p_source AND m.left_at IS NULL ORDER BY m.joined_at, m.student_id LOOP
    PERFORM private.ge_fixer_genre_classe(v_m, p_cible);
    PERFORM app_private.deplacer_membre_classe(v_m, p_source, p_cible, 'fusion vers ' || p_cible::text);
    v_n := v_n + 1;
  END LOOP;
  UPDATE public.groupes SET ended_at = pg_catalog.now(), ended_by = p_acteur, end_reason = 'fusion' WHERE id = p_source;
  UPDATE public.sessions s SET status = 'canceled', updated_at = pg_catalog.now()
   WHERE s.groupe_id = p_source AND s.deleted_at IS NULL AND s.status = 'planned' AND s.started_at > pg_catalog.now();
  INSERT INTO public.classe_mouvements (nature, source_id, cible_id, nombre, acteur_id, cle_envoi, resultat)
  VALUES ('fusion', p_source, p_cible, v_n, p_acteur, 'reunir:' || p_source::text, pg_catalog.jsonb_build_object('statut', 'faite', 'eleves_deplaces', v_n));
  PERFORM public.log_sensitive_access('classes_fusionnees', 'groupes', p_source::text, pg_catalog.jsonb_build_object('cible_id', p_cible, 'eleves', v_n, 'par', 'reunir'));
END $$;

-- L'avis aux familles : ecrit, eteint. Il ne part que si placement.avis_reunion vaut vrai.
CREATE OR REPLACE FUNCTION private.reu_avis_familles(p_reunion uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NOT coalesce((SELECT c.value = 'true'::jsonb FROM public.app_config c WHERE c.key = 'placement.avis_reunion'), false) THEN RETURN; END IF;
  BEGIN
    PERFORM private.ge_notifier_famille(a.eleve_id, 'reunion_proposee', pg_catalog.jsonb_build_object('eleve_prenom', p.first_name, 'eleve_id', a.eleve_id),
              '/tuteur/demandes', a.reunion_id::text || ':' || a.eleve_id::text)
       FROM private.reunions_accords a JOIN public.profiles p ON p.id = a.eleve_id WHERE a.reunion_id = p_reunion;
  EXCEPTION WHEN OTHERS THEN
    RAISE WARNING 'avis de la reunion % non pose : %', p_reunion, SQLERRM;
  END;
END $$;
CREATE OR REPLACE FUNCTION private.reu_avis_clos()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  UPDATE public.notifications n SET ecartee_le = pg_catalog.now()
   WHERE n.evenement = 'reunion_proposee' AND n.params ->> 'source_id' LIKE NEW.id::text || ':%' AND n.ecartee_le IS NULL;
  RETURN NULL;
END $$;
CREATE OR REPLACE TRIGGER reunions_classes_avis_clos AFTER UPDATE OF etat ON private.reunions_classes
  FOR EACH ROW WHEN (OLD.etat = 'en_attente' AND NEW.etat <> 'en_attente') EXECUTE FUNCTION private.reu_avis_clos();

-- Le geste de la direction. Tout, ou rien : au premier refus, personne n'a bouge et aucune famille n'est sollicitee.
CREATE OR REPLACE FUNCTION public.reunir_eleves(p_cible uuid, p_classes uuid[], p_eleves uuid[], p_motif text, p_cle uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' SET jit = 'off'
AS $$
DECLARE
  v_g constant text := 'reunir_eleves'; v_o jsonb; v_acteur uuid; v_x uuid; v_id uuid; v_v jsonb; r jsonb; v_h text[]; v_qui uuid;
  v_classes uuid[] := ARRAY(SELECT DISTINCT x FROM pg_catalog.unnest(coalesce(p_classes, '{}')) x WHERE x IS NOT NULL ORDER BY x);
  v_eleves uuid[] := ARRAY(SELECT DISTINCT x FROM pg_catalog.unnest(coalesce(p_eleves, '{}')) x WHERE x IS NOT NULL ORDER BY x);
  v_faits integer := 0; v_attente integer := 0; v_code text; v_msg text; v_det text; v_motif text;
BEGIN
  v_o := private.ge_ouvrir(v_g, p_cle, pg_catalog.jsonb_build_object('cible', p_cible, 'classes', v_classes, 'eleves', v_eleves), p_motif, false);
  IF v_o ? 'rejoue' OR v_o ? 'refus' THEN RETURN coalesce(v_o -> 'rejoue', v_o -> 'refus'); END IF;
  PERFORM private.exiger_capacite('classes.gerer');
  v_acteur := (v_o ->> 'acteur')::uuid; v_motif := coalesce(v_o ->> 'motif', 'reunis par la direction');
  IF p_cible IS NULL OR pg_catalog.cardinality(v_classes) + pg_catalog.cardinality(v_eleves) = 0 OR p_cible = ANY (v_classes) THEN
    RETURN private.ge_refuser(v_g, v_o, 'parametre_invalide', pg_catalog.jsonb_build_object('champ', 'p_classes'), 'classe', p_cible);
  END IF;
  PERFORM private.reu_verrouiller(v_classes || p_cible, v_eleves);
  v_h := private.reu_heures_classe(p_cible);
  BEGIN
    FOREACH v_x IN ARRAY v_classes LOOP
      v_qui := (SELECT m.student_id FROM public.groupe_membres m WHERE m.groupe_id = v_x AND m.left_at IS NULL ORDER BY m.joined_at LIMIT 1);
      IF private.reu_heures_classe(v_x) = v_h THEN
        PERFORM private.reu_executer(v_x, p_cible, v_acteur);
        v_faits := v_faits + 1;
      ELSE
        v_code := private.reu_refus(v_x, p_cible);
        IF v_code IS NOT NULL THEN RAISE EXCEPTION 'pla:%', v_code; END IF;
        INSERT INTO private.reunions_classes (source_id, cible_id, heures, proposee_par) VALUES (v_x, p_cible, v_h, v_acteur) RETURNING id INTO v_id;
        INSERT INTO private.reunions_accords (reunion_id, eleve_id) SELECT v_id, m.student_id FROM public.groupe_membres m WHERE m.groupe_id = v_x AND m.left_at IS NULL;
        PERFORM private.reu_avis_familles(v_id);
        v_attente := v_attente + 1;
      END IF;
    END LOOP;
    FOREACH v_x IN ARRAY v_eleves LOOP
      v_qui := v_x; v_v := private.pla_voeu(v_x);
      IF v_v ->> 'code' IS NOT NULL OR v_v ->> 'classe' IS NOT NULL OR v_v ->> 'demande' IS NULL THEN
        RAISE EXCEPTION 'pla:%', coalesce(v_v ->> 'code', CASE WHEN v_v ->> 'classe' IS NOT NULL THEN 'deja_en_classe' ELSE 'creneau_manquant' END);
      END IF;
      IF EXISTS (SELECT 1 FROM private.propositions_placement x WHERE x.etat = 'en_attente' AND x.eleve_id = v_x) THEN RAISE EXCEPTION 'pla:deja_propose'; END IF;
      IF private.reu_places(p_cible) < 1 THEN RAISE EXCEPTION 'pla:classe_pleine'; END IF;
      PERFORM private.reu_poser_langue(p_cible, ARRAY[v_x]);
      IF private.reu_heures(v_v -> 'creneaux', v_v ->> 'fuseau') = v_h THEN
        r := public.placer_eleve(v_x, p_cible, v_motif, pg_catalog.gen_random_uuid());
        v_faits := v_faits + 1;
      ELSE
        r := public.contre_proposer((v_v ->> 'demande')::uuid, pg_catalog.jsonb_build_object('classe', p_cible), v_motif, pg_catalog.gen_random_uuid());
        v_attente := v_attente + 1;
      END IF;
      IF NOT (r ->> 'ok')::boolean THEN RAISE EXCEPTION 'pla:%', coalesce(r #>> '{params,raisons,0}', r ->> 'code'); END IF;
    END LOOP;
  EXCEPTION WHEN raise_exception OR unique_violation THEN
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT, v_det = PG_EXCEPTION_DETAIL;
    IF SQLSTATE = '23505' THEN v_msg := 'pla:reunion_en_cours'; END IF;
    IF v_msg NOT LIKE 'pla:%' THEN RAISE; END IF;
    RETURN private.ge_refuser(v_g, v_o, pg_catalog.substr(v_msg, 5), pg_catalog.jsonb_build_object('eleve', (SELECT p.first_name FROM public.profiles p WHERE p.id = v_qui)), 'classe', p_cible);
  END;
  RETURN private.ge_conclure(v_g, p_cle, v_o, 'fait', '{}'::jsonb, pg_catalog.jsonb_build_object('classe', p_cible, 'faits', v_faits, 'en_attente', v_attente),
    'classe', p_cible, NULL, v_o ->> 'motif', pg_catalog.jsonb_build_object('classes', v_classes, 'eleves', v_eleves, 'faits', v_faits, 'en_attente', v_attente));
END $$;

CREATE OR REPLACE FUNCTION public.annuler_reunion(p_reunion uuid, p_motif text, p_cle uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_g constant text := 'annuler_reunion'; v_o jsonb; v_r private.reunions_classes%ROWTYPE;
BEGIN
  v_o := private.ge_ouvrir(v_g, p_cle, pg_catalog.jsonb_build_object('reunion', p_reunion), p_motif, false);
  IF v_o ? 'rejoue' OR v_o ? 'refus' THEN RETURN coalesce(v_o -> 'rejoue', v_o -> 'refus'); END IF;
  SELECT x.* INTO v_r FROM private.reunions_classes x WHERE x.id = p_reunion;
  IF NOT FOUND THEN RETURN private.ge_refuser(v_g, v_o, 'introuvable', '{}'::jsonb, 'classe', NULL); END IF;
  PERFORM private.reu_verrouiller(ARRAY[v_r.source_id, v_r.cible_id]);
  UPDATE private.reunions_classes SET etat = 'annulee', raison = 'direction', close_par = (v_o ->> 'acteur')::uuid, close_le = pg_catalog.clock_timestamp() WHERE id = p_reunion AND etat = 'en_attente';
  IF NOT FOUND THEN RETURN private.ge_refuser(v_g, v_o, 'reunion_fermee', '{}'::jsonb, 'classe', v_r.source_id); END IF;
  RETURN private.ge_conclure(v_g, p_cle, v_o, 'fait', '{}'::jsonb, pg_catalog.jsonb_build_object('reunion', p_reunion), 'classe', v_r.source_id, NULL, v_o ->> 'motif', '{}'::jsonb);
END $$;

-- La famille repond. Deux fois la meme reponse : la meme chose. Le dernier oui reunit ; un non laisse chacun ou il est.
CREATE OR REPLACE FUNCTION public.repondre_reunion(p_reunion uuid, p_eleve uuid, p_accepte boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' SET jit = 'off'
AS $$
DECLARE v_moi uuid := auth.uid(); v_r private.reunions_classes%ROWTYPE; v_a private.reunions_accords%ROWTYPE; v_msg text; v_code text; v_faite boolean := false;
BEGIN
  IF v_moi IS NULL OR p_accepte IS NULL OR NOT coalesce(public.app_account_valid() AND public.peut_decrire_apprenant(p_eleve), false) THEN
    RAISE EXCEPTION 'pas votre eleve' USING ERRCODE = '42501';
  END IF;
  SELECT x.* INTO v_r FROM private.reunions_classes x JOIN private.reunions_accords a ON a.reunion_id = x.id AND a.eleve_id = p_eleve WHERE x.id = p_reunion;
  IF NOT FOUND THEN RETURN private.ge_reponse(false, 'introuvable', '{}'::jsonb, '{}'::jsonb); END IF;
  PERFORM private.reu_verrouiller(ARRAY[v_r.source_id, v_r.cible_id]);
  SELECT x.* INTO v_r FROM private.reunions_classes x WHERE x.id = p_reunion FOR UPDATE;
  SELECT a.* INTO v_a FROM private.reunions_accords a WHERE a.reunion_id = p_reunion AND a.eleve_id = p_eleve;
  IF v_a.accepte IS NOT NULL AND (v_a.accepte = p_accepte OR v_r.etat <> 'en_attente') THEN
    RETURN private.ge_reponse(v_a.accepte = p_accepte, CASE WHEN v_a.accepte = p_accepte THEN 'deja_fait' ELSE 'deja_repondu' END, '{}'::jsonb, pg_catalog.jsonb_build_object('reunie', v_r.etat = 'faite'));
  ELSIF v_r.etat <> 'en_attente' THEN
    RETURN private.ge_reponse(false, 'reunion_fermee', '{}'::jsonb, '{}'::jsonb);
  END IF;
  UPDATE private.reunions_accords SET accepte = p_accepte, repondu_par = v_moi, repondu_le = pg_catalog.clock_timestamp() WHERE reunion_id = p_reunion AND eleve_id = p_eleve;
  IF NOT p_accepte THEN
    UPDATE private.reunions_classes SET etat = 'refusee', raison = 'famille', close_par = v_moi, close_le = pg_catalog.clock_timestamp() WHERE id = p_reunion;
  ELSIF NOT EXISTS (SELECT 1 FROM private.reunions_accords a JOIN public.groupe_membres m ON m.groupe_id = v_r.source_id AND m.student_id = a.eleve_id AND m.left_at IS NULL
                     WHERE a.reunion_id = p_reunion AND a.accepte IS NOT TRUE) THEN
    BEGIN
      IF private.reu_heures_classe(v_r.cible_id) IS DISTINCT FROM v_r.heures THEN RAISE EXCEPTION 'pla:heures_changees'; END IF;
      -- Un eleve entre depuis n'a rien accepte.
      IF EXISTS (SELECT 1 FROM public.groupe_membres m WHERE m.groupe_id = v_r.source_id AND m.left_at IS NULL
                   AND NOT EXISTS (SELECT 1 FROM private.reunions_accords a WHERE a.reunion_id = p_reunion AND a.eleve_id = m.student_id)) THEN RAISE EXCEPTION 'pla:reunion_perimee'; END IF;
      PERFORM private.reu_executer(v_r.source_id, v_r.cible_id, v_r.proposee_par, p_reunion);
      v_faite := true;
    EXCEPTION WHEN raise_exception THEN
      GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT;
      IF v_msg NOT LIKE 'pla:%' THEN RAISE; END IF;
      v_code := pg_catalog.substr(v_msg, 5);
    END;
    UPDATE private.reunions_classes SET etat = CASE WHEN v_faite THEN 'faite' ELSE 'annulee' END, raison = v_code, close_par = v_moi, close_le = pg_catalog.clock_timestamp() WHERE id = p_reunion;
  END IF;
  INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, foyer_id, issue, code, details)
  VALUES ('repondre_reunion', v_moi, 'eleve', p_eleve, private.ge_foyer_de(p_eleve), CASE WHEN v_code IS NULL THEN 'fait' ELSE 'refuse' END,
          coalesce(v_code, CASE WHEN p_accepte THEN 'acceptee' ELSE 'refusee' END), pg_catalog.jsonb_build_object('reunion', p_reunion, 'source', v_r.source_id, 'cible', v_r.cible_id, 'reunie', v_faite));
  -- La raison exacte est au journal ; la famille lit que rien n'a change pour elle.
  IF v_code IS NOT NULL THEN RETURN private.ge_reponse(false, 'reunion_perimee', '{}'::jsonb, '{}'::jsonb); END IF;
  RETURN private.ge_reponse(true, 'fait', '{}'::jsonb, pg_catalog.jsonb_build_object('reunie', v_faite));
END $$;

-- La famille : ce qu'on lui demande, chez elle, avant et apres. Ni nom ni visage des autres eleves : leur nombre.
CREATE OR REPLACE FUNCTION public.mes_reunions_proposees()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT coalesce(public.app_account_valid(), false) THEN RAISE EXCEPTION 'reserve a la famille' USING ERRCODE = '42501'; END IF;
  RETURN coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('id', r.id, 'eleve', p.id, 'prenom', p.first_name, 'moi', p.id = auth.uid(), 'fuseau', z.f, 'repondu', a.accepte,
       'avant', private.pla_ailleurs(private.reu_creneaux(r.source_id), s.timezone_iana, z.f), 'apres', private.pla_ailleurs(private.reu_creneaux(r.cible_id), c.timezone_iana, z.f),
       'enseignant', CASE WHEN c.teacher_id IS NOT NULL THEN private.pla_enseignant_json(c.teacher_id) - 'nom' - 'photo' END,
       'langue', lg.l, 'seconde', lg.l IS NOT NULL AND private.pla_est_seconde(p.id, NULL, lg.l),
       'autres', (SELECT pg_catalog.count(*) FROM public.groupe_membres m WHERE m.groupe_id = c.id AND m.left_at IS NULL)) ORDER BY r.proposee_le, p.first_name)
    FROM private.reunions_accords a JOIN private.reunions_classes r ON r.id = a.reunion_id AND r.etat = 'en_attente'
    JOIN public.groupes s ON s.id = r.source_id AND s.ended_at IS NULL JOIN public.groupes c ON c.id = r.cible_id AND c.ended_at IS NULL
    JOIN public.profiles p ON p.id = a.eleve_id LEFT JOIN public.households h ON h.id = p.household_id
    CROSS JOIN LATERAL (SELECT coalesce(h.timezone, 'Europe/Paris') AS f) z
    CROSS JOIN LATERAL (SELECT private.reu_langue(r.cible_id, private.reu_eleves(r.source_id)) AS l) lg
   WHERE (p.id = auth.uid() OR (p.household_id IS NOT NULL AND p.household_id = public.app_household_id())) AND public.peut_decrire_apprenant(p.id)), '[]'::jsonb);
END $$;

-- Une classe, ou un eleve sans classe, telle que la direction la lit ici.
CREATE OR REPLACE FUNCTION private.reu_classe_json(p_classe uuid)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$ SELECT private.pla_classe_json(pg_catalog.jsonb_build_object('classe', g.id)) || pg_catalog.jsonb_build_object(
        'places', private.reu_places(g.id), 'enseignant', CASE WHEN g.teacher_id IS NOT NULL THEN private.pla_enseignant_json(g.teacher_id) END,
        'academie', private.pla_ailleurs(private.reu_creneaux(g.id), g.timezone_iana, private.fuseau_academie())) FROM public.groupes g WHERE g.id = p_classe $$;

-- Qui pourrait etre ensemble. Une classe qui attend son enseignant, ou un eleve sans classe qui a dit ses heures, et les classes ou
-- le moteur le verrait bien si l'heure n'etait pas en cause. La classe qui reunit le plus de monde d'abord ; personne deux fois.
CREATE OR REPLACE FUNCTION private.reu_cibles(p_eleve uuid, p_source uuid)
RETURNS uuid[] LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' SET jit = 'off'
AS $$
  WITH regle AS MATERIALIZED (SELECT (private.moteur_reglage('moteur.note_neutre') #>> '{}')::numeric AS neutre, (private.moteur_reglage('moteur.classes.seuil_conseille') #>> '{}')::numeric AS seuil,
      (private.moteur_reglage('moteur.completude_min_conseil') #>> '{}')::numeric AS complet)
  SELECT coalesce(pg_catalog.array_agg(q.id ORDER BY q.n), '{}') FROM (
    SELECT (o.l ->> 'classe_id')::uuid AS id, o.n
      FROM pg_catalog.jsonb_array_elements(private.moteur_classer(p_eleve, NULL, 'placement', '{}'::jsonb) -> 'ordre') WITH ORDINALITY o(l, n)
      CROSS JOIN regle
      CROSS JOIN LATERAL (SELECT private.moteur_score((SELECT coalesce(pg_catalog.jsonb_agg(k.c), '[]'::jsonb) FROM pg_catalog.jsonb_array_elements(o.l -> '_crit') k(c) WHERE k.c ->> 'critere' NOT IN ('horaire', 'langue')), regle.neutre) AS s) x
      JOIN public.groupes g ON g.id = (o.l ->> 'classe_id')::uuid AND g.format = 'groupe' AND g.ended_at IS NULL
     WHERE o.l ->> '_sorte' = 'classe' AND pg_catalog.jsonb_array_length(o.l -> 'blocages') = 0 AND g.id IS DISTINCT FROM p_source
       AND (x.s ->> 'score')::numeric >= regle.seuil AND (x.s ->> 'completude')::numeric >= regle.complet
       -- Une reserve de niveau ou d'heure de nuit ne se propose pas ; l'heure eloignee est justement la question posee, et la langue se
       -- juge sur les deux langues de chacun (private.reu_langue).
       AND NOT EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(o.l -> 'reserves') v(r) WHERE v.r ->> 'code' NOT IN ('HORAIRE_ELOIGNE', 'HORAIRE_SANS_RAPPORT', 'HORAIRE_DECALE_SELON_SAISON', 'HORAIRE_INCONNU', 'LANGUE_DE_SECOURS', 'LANGUE_DIFFERENTE'))) q $$;

CREATE OR REPLACE FUNCTION public.reunions_possibles(p_taille integer DEFAULT 12)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' SET jit = 'off'
AS $$
DECLARE
  v_l jsonb := '[]'::jsonb; v_out jsonb := '[]'::jsonb; v_s record; v_c uuid; v_ok uuid[]; v_v jsonb; v_pris uuid[] := '{}'; v_places integer; v_de jsonb; v_x jsonb; v_foyers uuid[]; v_f uuid[]; v_h text[]; v_tous uuid[];
BEGIN
  PERFORM private.exiger_capacite('classes.placer');
  FOR v_s IN
    SELECT * FROM (
      SELECT g.id AS classe, m.student_id AS eleve, g.created_at AS le
        FROM public.groupes g CROSS JOIN LATERAL (SELECT x.student_id FROM public.groupe_membres x WHERE x.groupe_id = g.id AND x.left_at IS NULL ORDER BY x.joined_at, x.student_id LIMIT 1) m
       WHERE g.ended_at IS NULL AND g.teacher_id IS NULL AND g.format = 'groupe'
         AND NOT EXISTS (SELECT 1 FROM private.propositions_placement x WHERE x.etat = 'en_attente' AND x.voeu ->> 'classe' = g.id::text)
         AND NOT EXISTS (SELECT 1 FROM private.reunions_classes x WHERE x.etat = 'en_attente' AND g.id IN (x.source_id, x.cible_id))
      UNION ALL
      SELECT NULL, f.eleve_id, d.created_at
        FROM private.ge_eleves_phases((pg_catalog.now() AT TIME ZONE private.fuseau_academie())::date) f
        JOIN public.demandes_horaires_famille d ON d.eleve_id = f.eleve_id AND d.etat = 'envoyee' AND coalesce(d.format, 'classe') <> 'individuel' AND d.contre_proposition IS NULL
       WHERE f.phase = 'accepte_sans_classe' AND private.pla_empechement(f.eleve_id) IS NULL
         AND NOT EXISTS (SELECT 1 FROM private.propositions_placement x WHERE x.etat = 'en_attente' AND x.eleve_id = f.eleve_id)) q
     ORDER BY q.le, q.eleve LIMIT least(greatest(coalesce(p_taille, 12), 1), 30)
  LOOP
    v_ok := '{}'; v_v := NULL;
    IF v_s.classe IS NULL THEN
      v_v := private.pla_voeu(v_s.eleve);
      CONTINUE WHEN v_v ->> 'code' IS NOT NULL OR v_v ->> 'format' = 'individuel';
    END IF;
    FOREACH v_c IN ARRAY private.reu_cibles(v_s.eleve, v_s.classe) LOOP
      -- Une famille qui a deja dit non n'est pas redemandee.
      CONTINUE WHEN v_s.classe IS NOT NULL AND EXISTS (SELECT 1 FROM private.reunions_classes x WHERE x.source_id = v_s.classe AND x.cible_id = v_c AND x.etat = 'refusee');
      IF v_s.classe IS NOT NULL THEN
        CONTINUE WHEN private.reu_refus(v_s.classe, v_c) IS NOT NULL;
      ELSE
        CONTINUE WHEN private.reu_places(v_c) < 1 OR private.reu_langue(v_c, ARRAY[v_s.eleve]) IS NULL OR pg_catalog.cardinality(private.ge_placement_refus(v_s.eleve, v_c)) > 0;
      END IF;
      v_ok := v_ok || v_c;
      EXIT WHEN pg_catalog.cardinality(v_ok) >= 6;
    END LOOP;
    CONTINUE WHEN pg_catalog.cardinality(v_ok) = 0;
    v_l := v_l || pg_catalog.jsonb_build_object('classe', v_s.classe, 'eleve', v_s.eleve, 'cibles', pg_catalog.to_jsonb(v_ok),
      'heures', pg_catalog.to_jsonb(CASE WHEN v_s.classe IS NOT NULL THEN private.reu_heures_classe(v_s.classe) ELSE private.reu_heures(v_v -> 'creneaux', v_v ->> 'fuseau') END),
      'academie', CASE WHEN v_s.classe IS NULL THEN private.pla_ailleurs(v_v -> 'creneaux', v_v ->> 'fuseau', private.fuseau_academie()) END);
  END LOOP;
  LOOP
    -- La classe qui reunit le plus de monde ; a egalite, celle qui a un enseignant, puis la plus remplie, puis la plus ancienne.
    SELECT q.c INTO v_c FROM (SELECT (k.x #>> '{}')::uuid AS c, pg_catalog.count(*) AS n FROM pg_catalog.jsonb_array_elements(v_l) s(x) CROSS JOIN LATERAL pg_catalog.jsonb_array_elements(s.x -> 'cibles') k(x)
        WHERE NOT (coalesce(s.x ->> 'classe', s.x ->> 'eleve')::uuid = ANY (v_pris)) AND NOT ((k.x #>> '{}')::uuid = ANY (v_pris)) GROUP BY 1) q JOIN public.groupes g ON g.id = q.c
     ORDER BY q.n DESC, g.teacher_id IS NULL, private.reu_places(g.id), g.created_at, g.id LIMIT 1;
    EXIT WHEN v_c IS NULL;
    v_places := private.reu_places(v_c); v_de := '[]'::jsonb; v_tous := '{}'; v_h := private.reu_heures_classe(v_c);
    v_foyers := ARRAY(SELECT p.household_id FROM public.groupe_membres m JOIN public.profiles p ON p.id = m.student_id WHERE m.groupe_id = v_c AND m.left_at IS NULL AND p.household_id IS NOT NULL);
    FOR v_x IN SELECT s.x FROM pg_catalog.jsonb_array_elements(v_l) WITH ORDINALITY s(x, n) WHERE s.x -> 'cibles' ? v_c::text AND NOT (coalesce(s.x ->> 'classe', s.x ->> 'eleve')::uuid = ANY (v_pris))
                ORDER BY (s.x -> 'heures') = pg_catalog.to_jsonb(v_h) DESC, s.n LOOP
      v_ok := CASE WHEN v_x ->> 'classe' IS NULL THEN ARRAY[(v_x ->> 'eleve')::uuid] ELSE ARRAY(SELECT m.student_id FROM public.groupe_membres m WHERE m.groupe_id = (v_x ->> 'classe')::uuid AND m.left_at IS NULL) END;
      v_f := ARRAY(SELECT p.household_id FROM public.profiles p WHERE p.id = ANY (v_ok) AND p.household_id IS NOT NULL);
      -- Une langue commune a tout le monde, pas deux a deux.
      CONTINUE WHEN pg_catalog.cardinality(v_ok) > v_places OR v_f && v_foyers OR private.reu_langue(v_c, v_tous || v_ok) IS NULL;
      v_tous := v_tous || v_ok;
      v_places := v_places - pg_catalog.cardinality(v_ok); v_foyers := v_foyers || v_f; v_pris := v_pris || coalesce(v_x ->> 'classe', v_x ->> 'eleve')::uuid;
      v_de := v_de || pg_catalog.jsonb_build_object('classe', CASE WHEN v_x ->> 'classe' IS NOT NULL THEN private.reu_classe_json((v_x ->> 'classe')::uuid) END,
        'eleve', CASE WHEN v_x ->> 'classe' IS NULL THEN private.pla_eleve_json((v_x ->> 'eleve')::uuid, true) END, 'academie', v_x -> 'academie', 'memes_heures', (v_x -> 'heures') = pg_catalog.to_jsonb(v_h));
    END LOOP;
    v_pris := v_pris || v_c;
    IF pg_catalog.jsonb_array_length(v_de) > 0 THEN
      v_out := v_out || pg_catalog.jsonb_build_object('cible', private.reu_classe_json(v_c), 'ensemble', v_de, 'langue', private.reu_langue(v_c, v_tous),
        'seconde', EXISTS (SELECT 1 FROM pg_catalog.unnest(v_tous || private.reu_eleves(v_c)) z(e) WHERE private.pla_est_seconde(z.e, NULL, private.reu_langue(v_c, v_tous))));
    END IF;
  END LOOP;
  RETURN pg_catalog.jsonb_build_object('fuseau', private.fuseau_academie(), 'possibles', v_out,
    'en_cours', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('id', r.id, 'le', r.proposee_le, 'classe', private.reu_classe_json(r.source_id), 'cible', private.reu_classe_json(r.cible_id),
        'accords', (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('eleve', private.pla_eleve_json(a.eleve_id, true), 'accepte', a.accepte) ORDER BY a.accepte IS NULL, a.eleve_id) FROM private.reunions_accords a WHERE a.reunion_id = r.id)) ORDER BY r.proposee_le)
      FROM private.reunions_classes r WHERE r.etat = 'en_attente'), '[]'::jsonb),
    -- Un non se lit tant que la classe attend encore.
    'refusees', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('id', r.id, 'le', r.close_le, 'classe', private.reu_classe_json(r.source_id), 'cible', private.reu_classe_json(r.cible_id)) ORDER BY r.close_le DESC)
      FROM private.reunions_classes r JOIN public.groupes s ON s.id = r.source_id AND s.ended_at IS NULL AND s.teacher_id IS NULL JOIN public.groupes c ON c.id = r.cible_id AND c.ended_at IS NULL
     WHERE r.etat = 'refusee'), '[]'::jsonb));
END $$;

REVOKE ALL ON FUNCTION private.reu_heures(jsonb, text), private.reu_creneaux(uuid), private.reu_heures_classe(uuid), private.reu_places(uuid, uuid), private.reu_refus(uuid, uuid, uuid),
  private.reu_verrouiller(uuid[], uuid[]), private.reu_executer(uuid, uuid, uuid, uuid), private.reu_avis_familles(uuid), private.reu_avis_clos(), private.reu_classe_json(uuid),
  private.reu_cibles(uuid, uuid), private.reu_langue(uuid, uuid[]), private.reu_eleves(uuid), private.reu_poser_langue(uuid, uuid[]) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.reunir_eleves(uuid, uuid[], uuid[], text, uuid), public.annuler_reunion(uuid, text, uuid), public.repondre_reunion(uuid, uuid, boolean),
  public.mes_reunions_proposees(), public.reunions_possibles(integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.reunir_eleves(uuid, uuid[], uuid[], text, uuid), public.annuler_reunion(uuid, text, uuid), public.repondre_reunion(uuid, uuid, boolean),
  public.mes_reunions_proposees(), public.reunions_possibles(integer) TO authenticated;
