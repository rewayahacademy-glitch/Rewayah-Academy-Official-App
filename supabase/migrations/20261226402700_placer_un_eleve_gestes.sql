-- PLACER UN ELEVE CHEZ UN ENSEIGNANT (directeur, 02/01/2027 : « le moteur et le style d'assignation des élèves. Il faut en finir »).
-- Un seul geste remplace « Nouvelle classe », « Placer ici », « Ajouter un élève » et « Accepter et placer » :
--   . la direction propose un eleve a un enseignant, qui accepte ou dit pourquoi non ; ou elle le place tout de suite (accord deja
--     donne de vive voix). A l'accord, la classe existe, ses seances sont creees, l'eleve est dedans : tout, ou rien.
--   . la classe de groupe commence avec un eleve et garde ses places (reglages groupe.capacite_*), au prix normal ; un cours
--     individuel reste possible, au prix lu par la famille. Aucun minimum d'eleves : groupe.minimum_lancement vaut pour les regroupements.
--   . sans enseignant pour l'instant : la classe existe, l'eleve dedans, et attend le sien (directeur, 01/12/2026) ; elle le recoit
--     ensuite par le meme geste. Jamais de classe vide.
--   . une proposition est verifiee par un essai complet, annule aussitot : ce qui est propose est possible a cet instant, puis
--     tout est reverifie a l'accord.
-- Paiement : regles inchangees ; l'affectation n'attend pas le paiement (directeur, 01/01/2027).
-- Avis : ceux d'une classe creee, existants ; celui de la proposition, a l'enseignant, est dans 20261226402720.
-- 0 effacement, rejouable.
SET LOCAL lock_timeout = '5s';

-- Les reglages du placement (page des reglages, « Classes et placement ») : aucun nombre n'est ecrit dans un ecran.
INSERT INTO public.app_config (key, value) VALUES
  ('placement.attente_longue_minutes', '30'::jsonb),     -- entre deux cours, au-dela : une attente longue, dite telle quelle
  ('placement.meme_journee_minutes', '360'::jsonb),      -- deux cours plus eloignes ne sont plus voisins
  ('placement.autre_heure_ecart_minutes', '240'::jsonb)  -- jusqu'ou chercher une autre heure, avant ou apres
ON CONFLICT (key) DO NOTHING;
CREATE OR REPLACE FUNCTION app_private.app_config_placement_bornes()
RETURNS trigger LANGUAGE plpgsql SET search_path = ''
AS $$
DECLARE v_min integer; v_max integer;
BEGIN
  SELECT b.mini, b.maxi INTO v_min, v_max FROM (VALUES ('placement.attente_longue_minutes', 5, 180), ('placement.meme_journee_minutes', 60, 720),
    ('placement.autre_heure_ecart_minutes', 15, 720)) b(cle, mini, maxi) WHERE b.cle = NEW.key;
  IF v_min IS NOT NULL AND NOT (pg_catalog.jsonb_typeof(NEW.value) = 'number' AND (NEW.value #>> '{}') ~ '^[0-9]{1,4}$' AND (NEW.value #>> '{}')::integer BETWEEN v_min AND v_max) THEN
    RAISE EXCEPTION 'reglage du placement hors bornes : % (de % a %)', NEW.key, v_min, v_max USING ERRCODE = '22023';
  END IF;
  IF NEW.key = 'placement.avis_proposition' AND pg_catalog.jsonb_typeof(NEW.value) <> 'boolean' THEN
    RAISE EXCEPTION 'reglage du placement : oui ou non attendu' USING ERRCODE = '22023';
  END IF;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION app_private.app_config_placement_bornes() FROM PUBLIC;
CREATE OR REPLACE TRIGGER app_config_placement_bornes BEFORE INSERT OR UPDATE OF key, value ON public.app_config
  FOR EACH ROW WHEN (NEW.key LIKE 'placement.%') EXECUTE FUNCTION app_private.app_config_placement_bornes();

CREATE TABLE IF NOT EXISTS private.propositions_placement (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  eleve_id uuid NOT NULL REFERENCES public.profiles(id),
  enseignant_id uuid NOT NULL REFERENCES public.profiles(id),
  demande_id uuid REFERENCES public.demandes_horaires_famille(id),
  -- Ce qui est propose, fige : format, public, langue, niveau, fuseau, creneaux, prix (individuel seulement).
  voeu jsonb NOT NULL CHECK (pg_catalog.jsonb_typeof(voeu) = 'object'),
  etat text NOT NULL DEFAULT 'en_attente' CHECK (etat IN ('en_attente', 'acceptee', 'refusee', 'annulee', 'expiree')),
  -- Nul : l'application l'a proposee elle-meme (reglage placement.automatique, second temps, eteint).
  proposee_par uuid REFERENCES public.profiles(id),
  proposee_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  close_par uuid REFERENCES public.profiles(id),
  close_le timestamptz,
  raison text CHECK (raison IS NULL OR raison IN ('heure', 'charge', 'niveau', 'autre', 'perimee', 'direction', 'sans_reponse')),
  mot text CHECK (mot IS NULL OR pg_catalog.length(mot) BETWEEN 1 AND 500),
  classe_id uuid REFERENCES public.groupes(id),
  CHECK ((etat = 'en_attente') = (close_le IS NULL)),
  CHECK ((etat = 'acceptee') = (classe_id IS NOT NULL))
);
ALTER TABLE private.propositions_placement ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.propositions_placement FROM PUBLIC, anon, authenticated;
CREATE UNIQUE INDEX IF NOT EXISTS propositions_placement_une_par_eleve ON private.propositions_placement (eleve_id) WHERE etat = 'en_attente';
-- Une classe qui attend son enseignant : une seule proposition pour elle, quel que soit l'eleve par qui on l'ouvre.
CREATE UNIQUE INDEX IF NOT EXISTS propositions_placement_une_par_classe ON private.propositions_placement ((voeu ->> 'classe'))
  WHERE etat = 'en_attente' AND voeu ->> 'classe' IS NOT NULL;
CREATE INDEX IF NOT EXISTS propositions_placement_enseignant ON private.propositions_placement (enseignant_id, etat);
CREATE INDEX IF NOT EXISTS propositions_placement_eleve ON private.propositions_placement (eleve_id, proposee_le DESC);
CREATE INDEX IF NOT EXISTS propositions_placement_demande ON private.propositions_placement (demande_id);
CREATE INDEX IF NOT EXISTS propositions_placement_classe ON private.propositions_placement (classe_id);

INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
  ('proposer_eleve', 'classes.placer', 'classes', 'Proposer un eleve a un enseignant, a des heures precises ; l''enseignant accepte ou dit pourquoi non',
   '[{"nom":"p_eleve","type":"uuid"},{"nom":"p_enseignant","type":"uuid"},{"nom":"p_creneaux","type":"jsonb","sens":"[{jour,heure,minute,duree}], sinon ceux de la demande"},{"nom":"p_fuseau","type":"text"},{"nom":"p_motif","type":"text"},{"nom":"p_cle","type":"uuid"},{"nom":"p_vu","type":"jsonb","sens":"base lue a l''ecran"}]', false, 'jamais', 'PLACER-UN-ELEVE'),
  ('placer_chez_enseignant', 'classes.placer', 'classes', 'Placer un eleve chez un enseignant tout de suite : la classe, ses seances et l''eleve dedans',
   '[{"nom":"p_eleve","type":"uuid"},{"nom":"p_enseignant","type":"uuid"},{"nom":"p_creneaux","type":"jsonb","sens":"[{jour,heure,minute,duree}], sinon ceux de la demande"},{"nom":"p_fuseau","type":"text"},{"nom":"p_motif","type":"text"},{"nom":"p_cle","type":"uuid"}]', false, 'jamais', 'PLACER-UN-ELEVE'),
  ('placer_sans_enseignant', 'classes.placer', 'classes', 'Creer la classe d''un eleve qui n''a pas encore d''enseignant : il est dedans, elle attend le sien',
   '[{"nom":"p_eleve","type":"uuid"},{"nom":"p_creneaux","type":"jsonb","sens":"[{jour,heure,minute,duree}], sinon ceux de la demande"},{"nom":"p_fuseau","type":"text"},{"nom":"p_motif","type":"text"},{"nom":"p_cle","type":"uuid"}]', false, 'jamais', 'PLACER-UN-ELEVE'),
  ('annuler_proposition_eleve', 'classes.placer', 'classes', 'Retirer une proposition d''eleve tant que l''enseignant n''a pas repondu',
   '[{"nom":"p_proposition","type":"uuid"},{"nom":"p_motif","type":"text"},{"nom":"p_cle","type":"uuid"}]', false, 'jamais', 'PLACER-UN-ELEVE'),
  ('annuler_placement_eleve', 'classes.placer', 'classes', 'Annuler un placement : l''eleve sort de la classe, qui ferme si elle est vide',
   '[{"nom":"p_eleve","type":"uuid"},{"nom":"p_classe","type":"uuid"},{"nom":"p_motif","type":"text"},{"nom":"p_cle","type":"uuid"}]', false, 'jamais', 'PLACER-UN-ELEVE')
ON CONFLICT (nom) DO NOTHING;

-- Des creneaux bien formes : 1 a 7, un jour une seule fois, au quart d'heure.
CREATE OR REPLACE FUNCTION private.pla_creneaux_valides(p_creneaux jsonb)
RETURNS boolean LANGUAGE sql IMMUTABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT CASE WHEN pg_catalog.jsonb_typeof(p_creneaux) IS DISTINCT FROM 'array' THEN false
    ELSE pg_catalog.jsonb_array_length(p_creneaux) BETWEEN 1 AND 7
     AND NOT EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(p_creneaux) c
           WHERE pg_catalog.jsonb_typeof(c) <> 'object'
              OR coalesce(c ->> 'jour', '') !~ '^[1-7]$' OR coalesce(c ->> 'heure', '') !~ '^([0-9]|1[0-9]|2[0-3])$'
              OR coalesce(c ->> 'minute', '0') !~ '^(0|15|30|45)$'
              OR coalesce(c ->> 'duree', '60') !~ '^(15|30|45|60|75|90|105|120)$')
     AND (SELECT pg_catalog.count(DISTINCT c ->> 'jour') = pg_catalog.count(*) FROM pg_catalog.jsonb_array_elements(p_creneaux) c) END
$$;

-- D'ou viennent les heures d'un voeu, telles qu'elles sont a cet instant : celles de la classe qui attend, ou celles de la demande.
-- Figee avec chaque proposition : si elle change, ce qui a ete propose n'est plus vrai. NULL : ni classe ni demande ouverte.
CREATE OR REPLACE FUNCTION private.pla_base(p_classe uuid, p_demande uuid)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT CASE WHEN p_classe IS NOT NULL THEN (
      SELECT pg_catalog.jsonb_build_object('fuseau', g.timezone_iana, 'langue', g.langue_code, 'creneaux',
               (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_array(c.jour, c.heure, c.minute, c.duree) ORDER BY c.jour, c.heure, c.minute) FROM app_private.creneaux_de_classe_minutes(g.id) c))
        FROM public.groupes g WHERE g.id = p_classe AND g.ended_at IS NULL AND g.teacher_id IS NULL)
    ELSE (
      SELECT pg_catalog.jsonb_build_object('fuseau', d.fuseau_iana, 'langue', d.langue_code, 'format', d.format, 'duree', d.duree_minutes, 'creneaux',
               (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_array(d.jours[i], d.heures_locales[i], coalesce(d.minutes_locales[i], 0)) ORDER BY d.jours[i], d.heures_locales[i]) FROM pg_catalog.generate_subscripts(d.jours, 1) i))
        FROM public.demandes_horaires_famille d WHERE d.id = p_demande AND d.etat = 'envoyee') END $$;

-- Une proposition dit-elle encore vrai ? Memes heures, meme duree, meme fuseau, meme langue, et personne n'a place l'eleve entre-temps.
CREATE OR REPLACE FUNCTION private.pla_vraie(x private.propositions_placement)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT private.pla_base((x.voeu ->> 'classe')::uuid, x.demande_id) IS NOT DISTINCT FROM nullif(x.voeu -> 'base', 'null'::jsonb)
     AND (x.voeu ->> 'classe' IS NOT NULL OR NOT EXISTS (SELECT 1 FROM public.groupe_membres m WHERE m.student_id = x.eleve_id AND m.left_at IS NULL))
     AND NOT EXISTS (SELECT 1 FROM public.demandes_horaires_famille d WHERE d.id = x.demande_id AND d.contre_proposition IS NOT NULL AND d.contre_proposition_reponse IS NULL)
     -- Proposee sans demande : la famille en a fait une depuis, et c'est elle qui compte.
     AND (x.demande_id IS NOT NULL OR x.voeu ->> 'classe' IS NOT NULL OR NOT EXISTS (SELECT 1 FROM public.demandes_horaires_famille d WHERE d.eleve_id = x.eleve_id AND d.etat = 'envoyee')) $$;

-- Ce que l'eleve demande, ou ce que la direction a convenu avec sa famille (p_creneaux). Rend toujours un objet ; « code » s'il
-- manque quelque chose.
CREATE OR REPLACE FUNCTION private.pla_voeu(p_eleve uuid, p_creneaux jsonb DEFAULT NULL, p_fuseau text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_d public.demandes_horaires_famille%ROWTYPE;
  v_sp public.student_profiles%ROWTYPE;
  v_g public.groupes%ROWTYPE;
  v_fz text; v_type text; v_format text; v_duree integer; v_prix bigint; v_c jsonb; v_code text; v_l jsonb;
BEGIN
  -- Deja dans une classe qui attend son enseignant : ce sont les heures de la classe, pour elle et pour tous ses eleves.
  SELECT g.* INTO v_g FROM public.groupes g JOIN public.groupe_membres m ON m.groupe_id = g.id AND m.left_at IS NULL
   WHERE m.student_id = p_eleve AND g.ended_at IS NULL AND g.teacher_id IS NULL ORDER BY m.joined_at DESC LIMIT 1;
  IF FOUND THEN
    v_l := private.pla_langues_classe(v_g.id);
    RETURN v_l || pg_catalog.jsonb_build_object('code', NULL, 'demande', NULL, 'classe', v_g.id, 'format', v_g.format, 'type_public', v_g.type_public,
      'langue', v_g.langue_code, 'niveau', v_g.niveau, 'fuseau', v_g.timezone_iana, 'capacite', v_g.seuil_max, 'base', private.pla_base(v_g.id, NULL),
      'creneaux', (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', c.jour, 'heure', c.heure, 'minute', c.minute, 'duree', c.duree) ORDER BY c.jour, c.heure)
                     FROM app_private.creneaux_de_classe_minutes(v_g.id) c));
  END IF;
  SELECT s.* INTO v_sp FROM public.student_profiles s WHERE s.profile_id = p_eleve AND s.deleted_at IS NULL;
  IF NOT FOUND THEN RETURN '{"code":"introuvable"}'::jsonb; END IF;
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d WHERE d.eleve_id = p_eleve AND d.etat = 'envoyee'
   ORDER BY d.created_at DESC LIMIT 1;
  SELECT h.timezone INTO v_fz FROM public.profiles p JOIN public.households h ON h.id = p.household_id WHERE p.id = p_eleve;
  v_fz := coalesce(v_d.fuseau_iana, v_fz, 'Europe/Paris');
  v_type := CASE v_sp.student_type WHEN 'autonomous' THEN 'adulte' ELSE 'enfant' END;
  v_format := CASE WHEN coalesce(v_d.format, v_sp.format_souhaite) = 'individuel' THEN 'individuel' ELSE 'groupe' END;
  v_duree := CASE WHEN v_format = 'individuel' THEN coalesce(v_d.duree_minutes, public.app_config_int('individuel.duree_minutes', 45))
                  ELSE app_private.duree_seance_minutes(v_d.offre_id, v_type) END;
  IF v_format = 'individuel' THEN
    v_prix := coalesce(v_d.prix_mineur, CASE WHEN v_type = 'adulte' THEN public.app_config_int('individuel.prix_mensuel_adulte_mineur', NULL) END,
                       public.app_config_int('individuel.prix_mensuel_mineur', NULL));
  END IF;
  IF p_creneaux IS NOT NULL THEN
    IF NOT private.pla_creneaux_valides(p_creneaux) OR (p_fuseau IS NOT NULL AND NOT app_private.fuseau_connu(p_fuseau)) THEN
      v_code := 'creneaux_invalides';
    ELSE
      v_fz := coalesce(p_fuseau, v_fz);
      SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', (c ->> 'jour')::integer, 'heure', (c ->> 'heure')::integer,
               'minute', coalesce((c ->> 'minute')::integer, 0), 'duree', coalesce((c ->> 'duree')::integer, v_duree)) ORDER BY (c ->> 'jour')::integer)
        INTO v_c FROM pg_catalog.jsonb_array_elements(p_creneaux) c;
    END IF;
  ELSIF v_d.id IS NOT NULL THEN
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', v_d.jours[i]::integer, 'heure', v_d.heures_locales[i]::integer,
             'minute', coalesce(v_d.minutes_locales[i], 0)::integer, 'duree', v_duree) ORDER BY v_d.jours[i])
      INTO v_c FROM pg_catalog.generate_subscripts(v_d.jours, 1) i;
  ELSE
    v_code := 'creneau_manquant';
  END IF;
  IF v_code IS NULL AND v_d.contre_proposition IS NOT NULL AND v_d.contre_proposition_reponse IS NULL THEN
    v_code := 'famille_reflechit';
  END IF;
  -- Ses deux langues (20261226402705) : la classe prendra celle qui le relie vraiment a son enseignant.
  v_l := private.pla_langues(p_eleve);
  IF v_code IS NULL AND pg_catalog.jsonb_array_length(v_l -> 'langues') = 0 THEN v_code := 'langue_inconnue'; END IF;
  RETURN v_l || pg_catalog.jsonb_build_object('code', v_code, 'demande', v_d.id, 'format', v_format, 'type_public', v_type,
    'langue', v_l -> 'langues' -> 0, 'niveau', coalesce(v_d.niveau_declare, v_sp.niveau_declare),
    'fuseau', v_fz, 'creneaux', v_c, 'prix_mineur', v_prix, 'base', private.pla_base(NULL, v_d.id),
    'capacite', CASE WHEN v_format = 'individuel' THEN 1 ELSE private.cy_taille(v_type, coalesce(v_d.niveau_declare, v_sp.niveau_declare)) END);
END $$;

-- Laisse finir qui change cette classe, sans rien garder (le verrou part avec le sous-bloc). Un changement d'heure ecrit a la famille
-- en fin de transaction : tenir deja son eleve a ce moment-la ferait s'attendre les deux gestes l'un l'autre.
CREATE OR REPLACE FUNCTION private.pla_attendre_classe(p_classe uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF p_classe IS NULL THEN RETURN; END IF;
  BEGIN
    PERFORM 1 FROM public.groupes g WHERE g.id = p_classe FOR UPDATE;
    RAISE EXCEPTION 'pla_libre';
  EXCEPTION WHEN raise_exception THEN NULL; END;
END $$;

-- Une classe recoit son enseignant : memes controles et memes seances que partout.
CREATE OR REPLACE FUNCTION private.pla_donner_enseignant(v_id uuid, p_enseignant uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  PERFORM app_private.verifier_affectation_enseignant(v_id, p_enseignant, false);
  BEGIN
    UPDATE public.groupes SET teacher_id = p_enseignant, etat = 'active' WHERE id = v_id;
  EXCEPTION WHEN exclusion_violation THEN
    -- Le refus nomme le cours et l'heure du conflit, comme a la creation d'une classe.
    UPDATE public.groupes SET teacher_id = p_enseignant WHERE id = v_id;
    PERFORM app_private.verifier_horaire_contre_seances_planifiees(v_id);
    RAISE;
  END;
  PERFORM public.materialiser_seances_groupe(v_id);
END $$;

-- Le coeur, sans porte : la classe, son enseignant, ses seances, son eleve. Ses appelants ont deja dit qui a le droit.
-- Les memes controles que la creation d'une classe et que tout placement ; une exception annule tout.
-- Sans enseignant (NULL), la classe attend le sien, sans seance. Avec p_v.classe, c'est cette classe, deja la, qui le recoit.
CREATE OR REPLACE FUNCTION private.pla_creer(p_eleve uuid, p_enseignant uuid, p_v jsonb, p_acteur uuid, p_motif text)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_id uuid;
  v_c1 jsonb := p_v -> 'creneaux' -> 0;
  v_genre text;
  v_r text[];
BEGIN
  -- Sous verrou, les heures promises sont-elles toujours celles de la classe, ou de la demande ? Sinon personne ne s'engage.
  IF p_v ->> 'classe' IS NOT NULL THEN
    PERFORM private.ge_verrouiller('classe', (p_v ->> 'classe')::uuid);
    PERFORM 1 FROM public.groupes g WHERE g.id = (p_v ->> 'classe')::uuid FOR UPDATE;
    PERFORM 1 FROM public.groupe_creneaux c WHERE c.groupe_id = (p_v ->> 'classe')::uuid ORDER BY c.weekday, c.hour_local FOR UPDATE;
    IF p_enseignant IS NULL OR NOT EXISTS (SELECT 1 FROM public.groupes g WHERE g.id = (p_v ->> 'classe')::uuid AND g.ended_at IS NULL AND g.teacher_id IS NULL) THEN
      RAISE EXCEPTION 'pla:classe_plus_en_attente';
    END IF;
  ELSIF p_v ->> 'demande' IS NOT NULL THEN
    PERFORM 1 FROM public.demandes_horaires_famille d WHERE d.id = (p_v ->> 'demande')::uuid FOR UPDATE;
  END IF;
  IF private.pla_base((p_v ->> 'classe')::uuid, (p_v ->> 'demande')::uuid) IS DISTINCT FROM nullif(p_v -> 'base', 'null'::jsonb)
     OR (coalesce(p_v ->> 'classe', p_v ->> 'demande') IS NULL AND EXISTS (SELECT 1 FROM public.demandes_horaires_famille d WHERE d.eleve_id = p_eleve AND d.etat = 'envoyee')) THEN
    RAISE EXCEPTION 'pla:heures_changees';
  END IF;
  -- La langue promise a l'enseignant est toujours une langue de l'eleve (de tous, pour une classe).
  IF p_enseignant IS NOT NULL AND p_v ->> 'langue' IS NOT NULL AND NOT (CASE WHEN p_v ->> 'classe' IS NOT NULL THEN private.pla_langues_classe((p_v ->> 'classe')::uuid)
       ELSE private.pla_langues(p_eleve) END -> 'langues') ? (p_v ->> 'langue') THEN
    RAISE EXCEPTION 'pla:langue_changee';
  END IF;
  IF p_v ->> 'classe' IS NOT NULL THEN
    v_id := (p_v ->> 'classe')::uuid;
    UPDATE public.groupes g SET langue_code = p_v ->> 'langue' WHERE g.id = v_id AND p_v ->> 'langue' IS NOT NULL AND g.langue_code IS DISTINCT FROM p_v ->> 'langue';
    PERFORM private.pla_donner_enseignant(v_id, p_enseignant);
    PERFORM public.log_sensitive_access('enseignant_affecte_classe', 'groupes', v_id::text, pg_catalog.jsonb_build_object('teacher_id', p_enseignant, 'langue', p_v ->> 'langue', 'par', 'placer_un_eleve'));
    RETURN v_id;
  END IF;
  SELECT CASE p.gender::text WHEN 'male' THEN 'hommes' WHEN 'female' THEN 'femmes' END INTO v_genre
    FROM public.profiles p WHERE p.id = p_eleve;
  IF v_genre IS NULL THEN
    RAISE EXCEPTION 'pla:genre_eleve_inconnu';
  END IF;
  -- Une classe existante de l'eleve se dit avant tout le reste : c'est la raison la plus utile a lire.
  IF EXISTS (SELECT 1 FROM public.groupe_membres m WHERE m.student_id = p_eleve AND m.left_at IS NULL) THEN
    RAISE EXCEPTION 'pla:deja_en_classe';
  END IF;
  INSERT INTO public.groupes (teacher_id, etat, type_public, seuil_max, format, weekday, hour_local, minute_local, timezone_iana,
                              genre_public, mixte, langue_code, niveau)
  VALUES (NULL, 'en_attente_enseignant', p_v ->> 'type_public', (p_v ->> 'capacite')::smallint, p_v ->> 'format',
          (v_c1 ->> 'jour')::smallint, (v_c1 ->> 'heure')::smallint, (v_c1 ->> 'minute')::smallint, p_v ->> 'fuseau',
          v_genre, false, p_v ->> 'langue', p_v ->> 'niveau')
  RETURNING id INTO v_id;
  -- Le premier creneau est ecrit par le declencheur de la classe ; il recoit sa duree.
  UPDATE public.groupe_creneaux gc SET duree_minutes = (v_c1 ->> 'duree')::smallint WHERE gc.groupe_id = v_id;
  INSERT INTO public.groupe_creneaux (groupe_id, weekday, hour_local, minute_local, duree_minutes)
  SELECT v_id, (x.c ->> 'jour')::smallint, (x.c ->> 'heure')::smallint, (x.c ->> 'minute')::smallint, (x.c ->> 'duree')::smallint
    FROM pg_catalog.jsonb_array_elements(p_v -> 'creneaux') WITH ORDINALITY x(c, rang) WHERE x.rang > 1;
  PERFORM app_private.verifier_horaire_contre_seances_planifiees(v_id);
  IF p_v ->> 'format' = 'individuel' THEN
    INSERT INTO private.prix_cours_individuel (groupe_id, effet_le, prix_mineur, pose_par)
    VALUES (v_id, pg_catalog.date_trunc('month', pg_catalog.now())::date, (p_v ->> 'prix_mineur')::bigint, p_acteur);
  END IF;
  IF p_enseignant IS NOT NULL THEN
    PERFORM private.pla_donner_enseignant(v_id, p_enseignant);
  END IF;
  v_r := private.ge_placement_refus(p_eleve, v_id);
  IF pg_catalog.cardinality(v_r) > 0 THEN
    RAISE EXCEPTION 'pla:%', v_r[1];
  END IF;
  INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES (v_id, p_eleve);
  PERFORM public.log_sensitive_access('groupe_cree', 'groupes', v_id::text, pg_catalog.jsonb_build_object('teacher_id', p_enseignant,
    'type_public', p_v ->> 'type_public', 'format', p_v ->> 'format', 'creneaux', pg_catalog.jsonb_array_length(p_v -> 'creneaux'), 'par', 'placer_un_eleve'));
  PERFORM public.log_sensitive_access('eleve_ajoute_groupe', 'groupe_membres', v_id::text,
    pg_catalog.jsonb_build_object('student_id', p_eleve, 'motif', p_motif));
  RETURN v_id;
END $$;

-- Le refus de la base, en un code que l'ecran sait dire ; NULL : a relancer (droits, verrous, annulation).
CREATE OR REPLACE FUNCTION private.pla_code_refus(p_etat text, p_msg text, p_detail text)
RETURNS jsonb LANGUAGE plpgsql IMMUTABLE SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_c jsonb;
BEGIN
  IF p_etat IN ('42501', '40001', '40P01', '55P03', '57014') THEN RETURN NULL; END IF;
  IF p_msg LIKE 'pla:%' THEN
    RETURN pg_catalog.jsonb_build_object('code', pg_catalog.substr(p_msg, 5), 'params', '{}'::jsonb);
  END IF;
  IF p_msg LIKE 'chevauchement%' OR p_etat = '23P01' THEN
    BEGIN
      v_c := pg_catalog.substring(p_detail, '\{.*\}')::jsonb;
    EXCEPTION WHEN OTHERS THEN
      v_c := NULL;
    END;
    IF coalesce((v_c ->> 'creneaux_propres')::boolean, false) THEN
      RETURN '{"code":"creneaux_invalides","params":{}}'::jsonb;
    END IF;
    RETURN pg_catalog.jsonb_build_object('code', 'enseignant_occupe', 'params', pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
      'classe', v_c ->> 'classe', 'jour', v_c -> 'jour', 'heure', v_c -> 'heure', 'minute', v_c -> 'minute', 'fuseau', v_c ->> 'fuseau')));
  END IF;
  RETURN CASE
    WHEN p_msg LIKE 'plafond_classes_atteint%' THEN pg_catalog.jsonb_build_object('code', 'enseignant_classes_pleines', 'params',
           pg_catalog.jsonb_build_object('maximum', (pg_catalog.regexp_match(coalesce(p_detail, ''), 'maximum : (\d+)'))[1]::integer))
    WHEN p_msg LIKE 'plafond horaire%' THEN '{"code":"enseignant_heures_pleines","params":{}}'::jsonb
    WHEN p_msg LIKE 'enseignant pas encore recrute%' THEN '{"code":"enseignant_non_recrute","params":{}}'::jsonb
    WHEN p_msg LIKE 'enseignant indisponible%' OR p_msg LIKE 'enseignant incompatible%' THEN '{"code":"enseignant_incompatible","params":{}}'::jsonb
    ELSE pg_catalog.jsonb_build_object('code', 'placement_impossible', 'params',
           pg_catalog.jsonb_build_object('detail', pg_catalog.left(p_msg, 300), 'sqlstate', p_etat)) END;
END $$;

-- Cree pour de vrai (p_essai faux), ou essaie et annule tout (p_essai vrai). Rend {classe} ou {code, params}.
CREATE OR REPLACE FUNCTION private.pla_tenter(p_eleve uuid, p_enseignant uuid, p_v jsonb, p_acteur uuid, p_motif text, p_essai boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_id uuid; v_msg text; v_det text; v_r jsonb;
BEGIN
  BEGIN
    v_id := private.pla_creer(p_eleve, p_enseignant, p_v, p_acteur, p_motif);
    IF p_essai THEN RAISE EXCEPTION 'pla_essai_reussi'; END IF;
    RETURN pg_catalog.jsonb_build_object('classe', v_id);
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT, v_det = PG_EXCEPTION_DETAIL;
    IF v_msg = 'pla_essai_reussi' THEN RETURN '{}'::jsonb; END IF;
    v_r := private.pla_code_refus(SQLSTATE, v_msg, v_det);
    IF v_r IS NULL THEN RAISE; END IF;
    RETURN v_r;
  END;
END $$;

-- Apres la creation : la demande avance, la famille recoit l'avis existant « tout est pret », les propositions en attente se ferment.
CREATE OR REPLACE FUNCTION private.pla_suites(p_eleve uuid, p_classe uuid, p_v jsonb, p_acteur uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_d uuid := (p_v ->> 'demande')::uuid; v_foyer uuid := private.ge_foyer_de(p_eleve);
BEGIN
  UPDATE private.propositions_placement SET etat = 'acceptee', close_par = p_acteur, close_le = pg_catalog.clock_timestamp(), classe_id = p_classe
   WHERE etat = 'en_attente' AND (eleve_id = p_eleve OR voeu ->> 'classe' = p_classe::text);
  IF v_d IS NULL THEN
    -- Une classe qui attendait : les demandes de ses eleves avancent par le declencheur de la classe, leurs familles recoivent « tout est pret ».
    IF p_v ->> 'classe' IS NOT NULL THEN PERFORM private.suivi_attente_notifier_pret(p_classe); END IF;
    RETURN;
  END IF;
  UPDATE public.demandes_horaires_famille SET etat = 'classe_validee', groupe_id = p_classe, updated_at = pg_catalog.now()
   WHERE id = v_d AND etat = 'envoyee';
  IF NOT EXISTS (SELECT 1 FROM public.groupes g WHERE g.id = p_classe AND g.teacher_id IS NOT NULL) THEN RETURN; END IF;
  UPDATE public.demandes_horaires_famille SET etat = 'enseignant_affecte', updated_at = pg_catalog.now()
   WHERE id = v_d AND etat = 'classe_validee' AND groupe_id = p_classe;
  IF private.suivi_attente_notifier_pret(p_classe) = 0 AND p_v ->> 'format' = 'individuel' THEN
    -- Le meme repli que creer_cours_individuel_depuis_demande.
    PERFORM private.ge_notifier_personne(h.primary_guardian_id, 'classe_validee',
              pg_catalog.jsonb_build_object('groupe_id', p_classe, 'demande_id', v_d, 'format', 'individuel'),
              CASE WHEN (SELECT r.role::text FROM public.profiles r WHERE r.id = h.primary_guardian_id) = 'student'
                THEN '/eleve' ELSE '/tuteur/classes/' || p_classe::text END, 'cy_classe:' || v_d::text)
       FROM public.households h WHERE h.id = v_foyer AND h.primary_guardian_id IS NOT NULL;
  END IF;
END $$;

-- La porte commune de « proposer » et « placer » : droit, verrous, voeu. Rend {refus|rejoue} ou {o, v, foyer}.
CREATE OR REPLACE FUNCTION private.pla_entrer(p_geste text, p_eleve uuid, p_enseignant uuid, p_creneaux jsonb, p_fuseau text, p_motif text, p_cle uuid, p_vu jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_o jsonb; v_v jsonb; v_foyer uuid;
BEGIN
  v_o := private.ge_ouvrir(p_geste, p_cle, pg_catalog.jsonb_build_object('eleve', p_eleve, 'enseignant', p_enseignant,
           'creneaux', p_creneaux, 'fuseau', p_fuseau), p_motif, false);
  IF v_o ? 'rejoue' OR v_o ? 'refus' THEN
    RETURN pg_catalog.jsonb_build_object('fin', coalesce(v_o -> 'rejoue', v_o -> 'refus'));
  END IF;
  -- Une classe se cree ici.
  PERFORM private.exiger_capacite('classes.gerer');
  IF p_eleve IS NULL OR (p_enseignant IS NULL AND p_geste <> 'placer_sans_enseignant') THEN
    RETURN pg_catalog.jsonb_build_object('fin', private.ge_refuser(p_geste, v_o, 'parametre_invalide', pg_catalog.jsonb_build_object('champ',
      CASE WHEN p_eleve IS NULL THEN 'p_eleve' ELSE 'p_enseignant' END), 'eleve', p_eleve));
  END IF;
  v_foyer := private.ge_foyer_de(p_eleve);
  PERFORM private.pla_attendre_classe((SELECT m.groupe_id FROM public.groupe_membres m WHERE m.student_id = p_eleve AND m.left_at IS NULL ORDER BY m.joined_at DESC LIMIT 1));
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, p_eleve));
  PERFORM private.ge_verrouiller('eleve', p_eleve);
  v_v := private.pla_voeu(p_eleve, p_creneaux, p_fuseau);
  IF v_v ->> 'classe' IS NOT NULL THEN PERFORM private.ge_verrouiller('classe', (v_v ->> 'classe')::uuid); END IF;
  PERFORM 1 FROM public.demandes_horaires_famille d WHERE d.id = (v_v ->> 'demande')::uuid FOR UPDATE;
  v_v := private.pla_voeu(p_eleve, p_creneaux, p_fuseau);
  -- Ce que la direction avait sous les yeux n'est plus vrai : elle relit avant de decider.
  IF p_vu IS NOT NULL AND p_vu <> 'null'::jsonb AND p_vu IS DISTINCT FROM v_v -> 'base' THEN
    RETURN pg_catalog.jsonb_build_object('fin', private.ge_refuser(p_geste, v_o, 'heures_changees', '{}'::jsonb, 'eleve', p_eleve));
  END IF;
  IF v_v ->> 'code' IS NOT NULL THEN
    RETURN pg_catalog.jsonb_build_object('fin', private.ge_refuser(p_geste, v_o, v_v ->> 'code', '{}'::jsonb, 'eleve', p_eleve));
  END IF;
  IF p_enseignant IS NOT NULL THEN
    v_v := private.pla_avec_langue(p_eleve, v_v, p_enseignant);
    IF v_v ->> 'code' IS NOT NULL THEN
      RETURN pg_catalog.jsonb_build_object('fin', private.ge_refuser(p_geste, v_o, v_v ->> 'code', '{}'::jsonb, 'eleve', p_eleve));
    END IF;
  END IF;
  -- Un prix se pose : la direction seule, comme creer_cours_individuel_depuis_demande.
  IF v_v ->> 'format' = 'individuel' AND NOT private.ind_direction() THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  END IF;
  RETURN pg_catalog.jsonb_build_object('o', v_o, 'v', v_v, 'foyer', v_foyer);
END $$;

-- L'avis a l'enseignant : muet ici. Il s'ecrit dans 20261226402720, eteint, et s'allume par le reglage placement.avis_proposition.
DO $d$ BEGIN
  IF pg_catalog.to_regprocedure('private.pla_avis_proposition(uuid)') IS NULL THEN
    EXECUTE 'CREATE FUNCTION private.pla_avis_proposition(p_proposition uuid) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '''' AS ''BEGIN RETURN; END''';
  END IF;
END $d$;

CREATE OR REPLACE FUNCTION public.proposer_eleve(p_eleve uuid, p_enseignant uuid, p_creneaux jsonb, p_fuseau text, p_motif text, p_cle uuid, p_vu jsonb DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' SET jit = 'off'
AS $$
DECLARE v_g constant text := 'proposer_eleve'; e jsonb; r jsonb; v_p private.propositions_placement%ROWTYPE; v_id uuid;
BEGIN
  e := private.pla_entrer(v_g, p_eleve, p_enseignant, p_creneaux, p_fuseau, p_motif, p_cle, p_vu);
  IF e ? 'fin' THEN RETURN e -> 'fin'; END IF;
  SELECT x.* INTO v_p FROM private.propositions_placement x
   WHERE x.etat = 'en_attente' AND (x.eleve_id = p_eleve OR x.voeu ->> 'classe' = e -> 'v' ->> 'classe') LIMIT 1 FOR UPDATE;
  IF FOUND THEN
    IF v_p.demande_id IS NOT DISTINCT FROM (e -> 'v' ->> 'demande')::uuid AND v_p.voeu ->> 'classe' IS NOT DISTINCT FROM e -> 'v' ->> 'classe' AND private.pla_vraie(v_p) THEN
      RETURN private.ge_refuser(v_g, e -> 'o', 'deja_propose', pg_catalog.jsonb_build_object('proposition', v_p.id, 'enseignant', v_p.enseignant_id), 'eleve', p_eleve);
    END IF;
    -- La famille a change sa demande depuis : l'ancienne proposition ne vaut plus.
    UPDATE private.propositions_placement SET etat = 'annulee', raison = 'perimee', close_le = pg_catalog.clock_timestamp() WHERE id = v_p.id;
  END IF;
  r := private.pla_tenter(p_eleve, p_enseignant, e -> 'v', (e -> 'o' ->> 'acteur')::uuid, 'essai', true);
  IF r ? 'code' THEN
    RETURN private.ge_refuser(v_g, e -> 'o', r ->> 'code', r -> 'params', 'eleve', p_eleve);
  END IF;
  INSERT INTO private.propositions_placement (eleve_id, enseignant_id, demande_id, voeu, proposee_par)
  VALUES (p_eleve, p_enseignant, (e -> 'v' ->> 'demande')::uuid, e -> 'v', (e -> 'o' ->> 'acteur')::uuid) RETURNING id INTO v_id;
  PERFORM private.pla_avis_proposition(v_id);
  RETURN private.ge_conclure(v_g, p_cle, e -> 'o', 'fait', '{}'::jsonb,
    pg_catalog.jsonb_build_object('proposition', v_id, 'eleve', p_eleve, 'enseignant', p_enseignant, 'etat', 'en_attente'),
    'eleve', p_eleve, (e ->> 'foyer')::uuid, e -> 'o' ->> 'motif', pg_catalog.jsonb_build_object('proposition', v_id, 'enseignant', p_enseignant));
END $$;

CREATE OR REPLACE FUNCTION public.placer_chez_enseignant(p_eleve uuid, p_enseignant uuid, p_creneaux jsonb, p_fuseau text, p_motif text, p_cle uuid, p_vu jsonb DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' SET jit = 'off'
AS $$
DECLARE v_g constant text := 'placer_chez_enseignant'; e jsonb; r jsonb; v_acteur uuid; v_autre uuid;
BEGIN
  e := private.pla_entrer(v_g, p_eleve, p_enseignant, p_creneaux, p_fuseau, p_motif, p_cle, p_vu);
  IF e ? 'fin' THEN RETURN e -> 'fin'; END IF;
  v_acteur := (e -> 'o' ->> 'acteur')::uuid;
  -- Un autre enseignant a cet eleve sous les yeux : on retire d'abord sa proposition, sinon il accepterait dans le vide.
  SELECT x.enseignant_id INTO v_autre FROM private.propositions_placement x
   WHERE (x.eleve_id = p_eleve OR x.voeu ->> 'classe' = e -> 'v' ->> 'classe') AND x.etat = 'en_attente' AND x.enseignant_id <> p_enseignant
     AND x.demande_id IS NOT DISTINCT FROM (e -> 'v' ->> 'demande')::uuid AND private.pla_vraie(x);
  IF v_autre IS NOT NULL THEN
    RETURN private.ge_refuser(v_g, e -> 'o', 'deja_propose', pg_catalog.jsonb_build_object('enseignant', v_autre), 'eleve', p_eleve);
  END IF;
  UPDATE private.propositions_placement SET etat = 'annulee', raison = 'perimee', close_le = pg_catalog.clock_timestamp()
   WHERE (eleve_id = p_eleve OR voeu ->> 'classe' = e -> 'v' ->> 'classe') AND etat = 'en_attente' AND enseignant_id <> p_enseignant;
  r := private.pla_tenter(p_eleve, p_enseignant, e -> 'v', v_acteur, coalesce(e -> 'o' ->> 'motif', 'placement par la direction'), false);
  IF r ? 'code' THEN
    RETURN private.ge_refuser(v_g, e -> 'o', r ->> 'code', r -> 'params', 'eleve', p_eleve);
  END IF;
  PERFORM private.pla_suites(p_eleve, (r ->> 'classe')::uuid, e -> 'v', v_acteur);
  RETURN private.ge_conclure(v_g, p_cle, e -> 'o', 'fait', '{}'::jsonb,
    pg_catalog.jsonb_build_object('classe', private.ge_pl_classe_json((r ->> 'classe')::uuid), 'eleve', p_eleve, 'enseignant', p_enseignant),
    'eleve', p_eleve, (e ->> 'foyer')::uuid, e -> 'o' ->> 'motif', pg_catalog.jsonb_build_object('classe', r ->> 'classe', 'enseignant', p_enseignant));
END $$;

-- Sans enseignant pour l'instant. La famille lit qu'une classe l'attend ; le paiement suit sa regle, inchangee.
CREATE OR REPLACE FUNCTION public.placer_sans_enseignant(p_eleve uuid, p_creneaux jsonb, p_fuseau text, p_motif text, p_cle uuid, p_vu jsonb DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' SET jit = 'off'
AS $$
DECLARE v_g constant text := 'placer_sans_enseignant'; e jsonb; r jsonb; v_acteur uuid;
BEGIN
  e := private.pla_entrer(v_g, p_eleve, NULL, p_creneaux, p_fuseau, p_motif, p_cle, p_vu);
  IF e ? 'fin' THEN RETURN e -> 'fin'; END IF;
  v_acteur := (e -> 'o' ->> 'acteur')::uuid;
  IF e -> 'v' ->> 'classe' IS NOT NULL THEN
    RETURN private.ge_refuser(v_g, e -> 'o', 'deja_en_classe', '{}'::jsonb, 'eleve', p_eleve);
  END IF;
  IF EXISTS (SELECT 1 FROM private.propositions_placement x WHERE x.eleve_id = p_eleve AND x.etat = 'en_attente' AND x.demande_id IS NOT DISTINCT FROM (e -> 'v' ->> 'demande')::uuid AND private.pla_vraie(x)) THEN
    RETURN private.ge_refuser(v_g, e -> 'o', 'deja_propose', '{}'::jsonb, 'eleve', p_eleve);
  END IF;
  UPDATE private.propositions_placement SET etat = 'annulee', raison = 'perimee', close_le = pg_catalog.clock_timestamp() WHERE eleve_id = p_eleve AND etat = 'en_attente';
  r := private.pla_tenter(p_eleve, NULL, e -> 'v', v_acteur, coalesce(e -> 'o' ->> 'motif', 'placement sans enseignant'), false);
  IF r ? 'code' THEN
    RETURN private.ge_refuser(v_g, e -> 'o', r ->> 'code', r -> 'params', 'eleve', p_eleve);
  END IF;
  PERFORM private.pla_suites(p_eleve, (r ->> 'classe')::uuid, e -> 'v', v_acteur);
  RETURN private.ge_conclure(v_g, p_cle, e -> 'o', 'fait', '{}'::jsonb,
    pg_catalog.jsonb_build_object('classe', private.ge_pl_classe_json((r ->> 'classe')::uuid), 'eleve', p_eleve),
    'eleve', p_eleve, (e ->> 'foyer')::uuid, e -> 'o' ->> 'motif', pg_catalog.jsonb_build_object('classe', r ->> 'classe'));
END $$;

-- L'enseignant repond. Deux fois la meme reponse : la meme chose, une seule classe.
CREATE OR REPLACE FUNCTION public.repondre_proposition_eleve(p_proposition uuid, p_accepte boolean, p_raison text DEFAULT NULL, p_mot text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' SET jit = 'off'
AS $$
DECLARE v_moi uuid := auth.uid(); v_p private.propositions_placement%ROWTYPE; v_foyer uuid; r jsonb; v_code text; v_mot text := nullif(pg_catalog.btrim(p_mot), '');
BEGIN
  IF v_moi IS NULL OR NOT coalesce(public.app_role()::text = 'teacher' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'reserve a l''enseignant' USING ERRCODE = '42501';
  END IF;
  SELECT x.* INTO v_p FROM private.propositions_placement x WHERE x.id = p_proposition AND x.enseignant_id = v_moi;
  IF NOT FOUND OR p_accepte IS NULL THEN
    RETURN private.ge_reponse(false, 'introuvable', '{}'::jsonb, '{}'::jsonb);
  END IF;
  IF NOT p_accepte AND (coalesce(p_raison, '') NOT IN ('heure', 'charge', 'niveau', 'autre') OR (p_raison = 'autre' AND v_mot IS NULL)
                        OR pg_catalog.length(v_mot) > 500) THEN
    RETURN private.ge_reponse(false, 'raison_requise', '{}'::jsonb, '{}'::jsonb);
  END IF;
  v_foyer := private.ge_foyer_de(v_p.eleve_id);
  PERFORM private.pla_attendre_classe((v_p.voeu ->> 'classe')::uuid);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, v_p.eleve_id));
  PERFORM private.ge_verrouiller('eleve', v_p.eleve_id);
  SELECT x.* INTO v_p FROM private.propositions_placement x WHERE x.id = p_proposition FOR UPDATE;
  IF v_p.etat <> 'en_attente' THEN
    IF (p_accepte AND v_p.etat = 'acceptee') OR (NOT p_accepte AND v_p.etat = 'refusee') THEN
      RETURN private.ge_reponse(true, 'fait', '{}'::jsonb, pg_catalog.jsonb_build_object('proposition', v_p.id, 'classe', v_p.classe_id))
             || '{"rejoue":true}'::jsonb;
    END IF;
    -- Fermee parce que les heures ont change, et l'eleve attend toujours : c'est cela que l'enseignant doit lire.
    IF v_p.raison = 'perimee' AND EXISTS (SELECT 1 FROM public.groupes g WHERE g.id = (v_p.voeu ->> 'classe')::uuid AND g.ended_at IS NULL AND g.teacher_id IS NULL
         UNION ALL SELECT 1 WHERE v_p.voeu ->> 'classe' IS NULL AND NOT EXISTS (SELECT 1 FROM public.groupe_membres m WHERE m.student_id = v_p.eleve_id AND m.left_at IS NULL)) THEN
      RETURN private.ge_reponse(false, 'heures_changees', '{}'::jsonb, '{}'::jsonb);
    END IF;
    RETURN private.ge_reponse(false, 'proposition_fermee', pg_catalog.jsonb_build_object('etat', v_p.etat), '{}'::jsonb);
  END IF;
  IF NOT p_accepte THEN
    UPDATE private.propositions_placement SET etat = 'refusee', raison = p_raison, mot = v_mot, close_par = v_moi, close_le = pg_catalog.clock_timestamp()
     WHERE id = v_p.id;
    INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, foyer_id, issue, code, motif, details)
    VALUES ('repondre_proposition_eleve', v_moi, 'eleve', v_p.eleve_id, v_foyer, 'fait', 'refusee', v_mot,
            pg_catalog.jsonb_build_object('proposition', v_p.id, 'raison', p_raison));
    RETURN private.ge_reponse(true, 'fait', '{}'::jsonb, pg_catalog.jsonb_build_object('proposition', v_p.id));
  END IF;
  -- La demande d'alors est-elle toujours ouverte ? Sinon ces heures ne sont plus celles de la famille.
  IF v_p.demande_id IS NOT NULL THEN
    PERFORM 1 FROM public.demandes_horaires_famille d WHERE d.id = v_p.demande_id AND d.etat = 'envoyee'
       AND NOT (d.contre_proposition IS NOT NULL AND d.contre_proposition_reponse IS NULL) FOR UPDATE;
    IF NOT FOUND THEN v_code := 'heures_changees'; END IF;
  END IF;
  IF v_code IS NULL THEN
    r := private.pla_tenter(v_p.eleve_id, v_moi, v_p.voeu, coalesce(v_p.proposee_par, v_moi), 'accepte par l''enseignant', false);
    v_code := r ->> 'code';
  END IF;
  -- Elle ne dit plus vrai : elle se ferme, et l'eleve revient devant la direction.
  IF v_code IN ('heures_changees', 'classe_plus_en_attente', 'deja_en_classe') THEN
    UPDATE private.propositions_placement SET etat = 'annulee', raison = 'perimee', close_le = pg_catalog.clock_timestamp() WHERE id = v_p.id;
  END IF;
  INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, foyer_id, issue, code, details)
  VALUES ('repondre_proposition_eleve', v_moi, 'eleve', v_p.eleve_id, v_foyer, CASE WHEN v_code IS NULL THEN 'fait' ELSE 'refuse' END,
          coalesce(v_code, 'acceptee'), pg_catalog.jsonb_build_object('proposition', v_p.id, 'classe', r ->> 'classe', 'params', r -> 'params'));
  IF v_code IS NOT NULL THEN
    RETURN private.ge_reponse(false, v_code, coalesce(r -> 'params', '{}'::jsonb) - 'detail' - 'sqlstate', '{}'::jsonb);
  END IF;
  PERFORM private.pla_suites(v_p.eleve_id, (r ->> 'classe')::uuid, v_p.voeu, v_moi);
  RETURN private.ge_reponse(true, 'fait', '{}'::jsonb, pg_catalog.jsonb_build_object('proposition', v_p.id, 'classe', r ->> 'classe',
    -- A l'heure de l'enseignant qui lit.
    'premier', (SELECT pg_catalog.to_char(pg_catalog.min(s.started_at) AT TIME ZONE coalesce((SELECT t.timezone_iana FROM public.teacher_profiles t WHERE t.profile_id = v_moi), private.fuseau_academie()), 'YYYY-MM-DD"T"HH24:MI') FROM public.sessions s WHERE s.groupe_id = (r ->> 'classe')::uuid AND s.deleted_at IS NULL AND s.started_at > pg_catalog.now())));
END $$;

CREATE OR REPLACE FUNCTION public.annuler_proposition_eleve(p_proposition uuid, p_motif text, p_cle uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_g constant text := 'annuler_proposition_eleve'; v_o jsonb; v_p private.propositions_placement%ROWTYPE;
BEGIN
  v_o := private.ge_ouvrir(v_g, p_cle, pg_catalog.jsonb_build_object('proposition', p_proposition), p_motif, false);
  IF v_o ? 'rejoue' OR v_o ? 'refus' THEN RETURN coalesce(v_o -> 'rejoue', v_o -> 'refus'); END IF;
  SELECT x.* INTO v_p FROM private.propositions_placement x WHERE x.id = p_proposition;
  IF NOT FOUND THEN
    RETURN private.ge_refuser(v_g, v_o, 'introuvable', '{}'::jsonb, 'eleve', NULL);
  END IF;
  PERFORM private.ge_verrouiller('foyer', coalesce(private.ge_foyer_de(v_p.eleve_id), v_p.eleve_id));
  PERFORM private.ge_verrouiller('eleve', v_p.eleve_id);
  UPDATE private.propositions_placement SET etat = 'annulee', raison = 'direction', close_par = (v_o ->> 'acteur')::uuid, close_le = pg_catalog.clock_timestamp()
   WHERE id = p_proposition AND etat = 'en_attente';
  IF NOT FOUND THEN
    SELECT x.* INTO v_p FROM private.propositions_placement x WHERE x.id = p_proposition;
    RETURN private.ge_refuser(v_g, v_o, 'proposition_fermee', pg_catalog.jsonb_build_object('etat', v_p.etat), 'eleve', v_p.eleve_id);
  END IF;
  RETURN private.ge_conclure(v_g, p_cle, v_o, 'fait', '{}'::jsonb, pg_catalog.jsonb_build_object('proposition', p_proposition, 'eleve', v_p.eleve_id),
    'eleve', v_p.eleve_id, private.ge_foyer_de(v_p.eleve_id), v_o ->> 'motif', pg_catalog.jsonb_build_object('proposition', p_proposition));
END $$;

-- Defaire un placement : l'eleve sort (retirer_de_classe), la classe ferme si elle est vide (fermer_classe). Tout, ou rien.
CREATE OR REPLACE FUNCTION public.annuler_placement_eleve(p_eleve uuid, p_classe uuid, p_motif text, p_cle uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_g constant text := 'annuler_placement_eleve'; v_o jsonb; r jsonb; v_fermee boolean := false; v_code text; v_params jsonb;
BEGIN
  v_o := private.ge_ouvrir(v_g, p_cle, pg_catalog.jsonb_build_object('eleve', p_eleve, 'classe', p_classe), p_motif);
  IF v_o ? 'rejoue' OR v_o ? 'refus' THEN RETURN coalesce(v_o -> 'rejoue', v_o -> 'refus'); END IF;
  PERFORM private.exiger_capacite('classes.gerer');
  BEGIN
    r := public.retirer_de_classe(p_eleve, p_classe, p_motif, pg_catalog.gen_random_uuid());
    IF NOT (r ->> 'ok')::boolean THEN
      v_code := r ->> 'code'; v_params := r -> 'params';
      RAISE EXCEPTION 'pla_annuler';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.groupe_membres m WHERE m.groupe_id = p_classe AND m.left_at IS NULL) THEN
      r := public.fermer_classe(p_classe, 'erreur', p_motif, pg_catalog.gen_random_uuid());
      IF NOT (r ->> 'ok')::boolean THEN
        v_code := r ->> 'code'; v_params := r -> 'params';
        RAISE EXCEPTION 'pla_annuler';
      END IF;
      v_fermee := true;
    END IF;
  EXCEPTION WHEN raise_exception THEN
    IF v_code IS NULL THEN RAISE; END IF;
    RETURN private.ge_refuser(v_g, v_o, v_code, v_params, 'eleve', p_eleve);
  END;
  RETURN private.ge_conclure(v_g, p_cle, v_o, 'fait', '{}'::jsonb, pg_catalog.jsonb_build_object('eleve', p_eleve, 'classe', p_classe, 'classe_fermee', v_fermee),
    'eleve', p_eleve, private.ge_foyer_de(p_eleve), v_o ->> 'motif', pg_catalog.jsonb_build_object('classe', p_classe, 'classe_fermee', v_fermee));
END $$;

-- Une proposition qui ne dit plus vrai se ferme d'elle-meme, a la fin du geste qui l'a rendue fausse : autre heure proposee a la famille
-- ou acceptee par elle, autre demande, heure de la classe deplacee, eleve place autrement, enseignant donne autrement. L'avis de
-- l'enseignant se referme avec elle (20261226402720). Differe : une acceptation en cours a deja pose son etat.
-- Une proposition que son enseignant est en train d'accepter est passee : lui relit sous verrou (private.pla_creer). Un jour retire
-- d'une classe ne passe pas par ici : la proposition disparait quand meme des listes (private.pla_vraie) et se refuse a l'accord.
CREATE OR REPLACE FUNCTION private.pla_relire()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_n jsonb := pg_catalog.to_jsonb(NEW); v_p uuid;
BEGIN
  FOR v_p IN SELECT x.id FROM private.propositions_placement x WHERE x.etat = 'en_attente' AND CASE TG_TABLE_NAME
        WHEN 'demandes_horaires_famille' THEN x.demande_id = (v_n ->> 'id')::uuid OR x.eleve_id = (v_n ->> 'eleve_id')::uuid
        WHEN 'groupe_membres' THEN x.eleve_id = (v_n ->> 'student_id')::uuid
        WHEN 'groupe_creneaux' THEN x.voeu ->> 'classe' = v_n ->> 'groupe_id'
        ELSE x.voeu ->> 'classe' = v_n ->> 'id' END
      AND NOT private.pla_vraie(x) ORDER BY x.id FOR UPDATE SKIP LOCKED LOOP
    UPDATE private.propositions_placement SET etat = 'annulee', raison = 'perimee', close_le = pg_catalog.clock_timestamp() WHERE id = v_p AND etat = 'en_attente';
  END LOOP;
  RETURN NULL;
END $$;
DO $d$
DECLARE r record;
BEGIN
  FOR r IN SELECT * FROM (VALUES
      ('public.demandes_horaires_famille', 'INSERT OR UPDATE OF etat, jours, heures_locales, minutes_locales, fuseau_iana, langue_code, format, duree_minutes, contre_proposition, contre_proposition_reponse'),
      ('public.groupe_membres', 'INSERT'), ('public.groupe_creneaux', 'INSERT OR UPDATE'),
      ('public.groupes', 'UPDATE OF teacher_id, ended_at, weekday, hour_local, minute_local, timezone_iana, langue_code, offre_id, type_public')) v(t, quand) LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger g WHERE g.tgrelid = r.t::pg_catalog.regclass AND g.tgname = 'propositions_placement_relire') THEN
      EXECUTE pg_catalog.format('CREATE CONSTRAINT TRIGGER propositions_placement_relire AFTER %s ON %s DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION private.pla_relire()', r.quand, r.t);
    END IF;
  END LOOP;
END $d$;

REVOKE ALL ON FUNCTION private.pla_base(uuid, uuid), private.pla_vraie(private.propositions_placement), private.pla_relire(), private.pla_attendre_classe(uuid), private.pla_creneaux_valides(jsonb), private.pla_voeu(uuid, jsonb, text), private.pla_creer(uuid, uuid, jsonb, uuid, text),
  private.pla_code_refus(text, text, text), private.pla_tenter(uuid, uuid, jsonb, uuid, text, boolean), private.pla_suites(uuid, uuid, jsonb, uuid),
  private.pla_entrer(text, uuid, uuid, jsonb, text, text, uuid, jsonb), private.pla_donner_enseignant(uuid, uuid), private.pla_avis_proposition(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.proposer_eleve(uuid, uuid, jsonb, text, text, uuid, jsonb), public.placer_chez_enseignant(uuid, uuid, jsonb, text, text, uuid, jsonb), public.placer_sans_enseignant(uuid, jsonb, text, text, uuid, jsonb),
  public.repondre_proposition_eleve(uuid, boolean, text, text), public.annuler_proposition_eleve(uuid, text, uuid),
  public.annuler_placement_eleve(uuid, uuid, text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.proposer_eleve(uuid, uuid, jsonb, text, text, uuid, jsonb), public.placer_chez_enseignant(uuid, uuid, jsonb, text, text, uuid, jsonb), public.placer_sans_enseignant(uuid, jsonb, text, text, uuid, jsonb),
  public.repondre_proposition_eleve(uuid, boolean, text, text), public.annuler_proposition_eleve(uuid, text, uuid),
  public.annuler_placement_eleve(uuid, uuid, text, uuid) TO authenticated;
