-- GE V2-VITRINE VT-S1 (4/4) : la vitrine de la famille. Les deux portes publiques et leurs aides privees.
-- Specification : docs/current/GESTION-ELEVES/VITRINE.md §2 a §4, §6 (VT-S1), arbitrages VT-1 a VT-14.
--
--   * public.vitrine_pour_eleve   : LECTURE (STABLE). Le classement du coeur (private.moteur_classer, migration precedente),
--                                   regroupe en cartes (un creneau = une carte), projete en LISTE BLANCHE de cles.
--   * public.choisir_carte_vitrine: ECRITURE. Une carte choisie devient une demande (jamais un placement : VT-1). Idempotente.
--   * public.regler_placement_direct_famille, public.lire_reglages_vitrine : le reglage de la direction (super administrateur).
--   * private.vitrine_pour / private.vitrine_cartes / private.vitrine_projeter : sans garde, pour que la direction voie
--     « ce que la famille voit » (VT-D) par la MEME projection.
--
-- ECARTS ET PRECISIONS (a relire) :
--   * Le placement direct par la famille n'est PAS branche : public.ajouter_eleve_groupe, seule ecriture de groupe_membres,
--     exige la capacite classes.placer, que la famille n'a pas, et ne doit pas etre contournee. Le reglage est seme (faux) et
--     valide, mais regler_placement_direct_famille refuse « vrai » (code non_branche). Choisir une carte ecrit toujours une demande.
--   * choisir_offre_horaire n'est pas retouchee (fonction de production, ecran actuel) : VT-F cesse de l'appeler, V1-MENAGE la retire.
--   * groupes.offre_id n'est pas pose a la creation d'une classe depuis un regroupement (creer_classe_depuis_regroupement
--     n'est pas retouchee) : publier_groupe_depuis_offre le pose deja ; aucun critere de ce lot ne le demande.
--   * Une classe sans enseignant en place (en attente) et avec une place est montree « Ouvre bientot » et le choix la vise.
--   * Une classe vide dont le genre n'est pas encore fixe n'est jamais montree a la famille (son cote serait inconnu).
--   * La demande de creneau personnalise passe aussi par choisir_carte_vitrine (p_carte = 'personnalise', p_voeu) : jour et
--     heure obligatoires, une seule porte d'ecriture.
-- Codes de refus (ok = false) : eleve_non_officiel, deja_en_classe, compte_non_valide, famille_en_dette, photo_manquante,
-- fuseau_inconnu, langue_inconnue, creneau_manquant, carte_perimee, place_prise, demande_en_cours, cle_deja_utilisee, plus les
-- codes de private.ge_placement_refus quand la classe vient de se fermer a cet eleve.
-- FICHIER SANS EFFACEMENT. Additif. Sans BEGIN/COMMIT de premier niveau.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.moteur_classer(uuid,uuid,text,jsonb)') IS NULL THEN
    RAISE EXCEPTION 'VT-S1 portes : le coeur du classement manque (migration 20261210190200)';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_attribute a
                  WHERE a.attrelid = 'public.demandes_horaires_famille'::regclass AND a.attname = 'groupe_souhaite_id' AND NOT a.attisdropped) THEN
    RAISE EXCEPTION 'VT-S1 portes : la colonne groupe_souhaite_id manque (migration 20261210190000)';
  END IF;
  IF pg_catalog.to_regprocedure('public.vitrine_pour_eleve(uuid,text,jsonb,text,integer)') IS NOT NULL THEN
    RAISE EXCEPTION 'VT-S1 portes : deja installe';
  END IF;
END
$preflight$;

-- 1. Les raisons que la famille peut lire : une liste fermee, sans valeur chiffree. Tout autre code est supprime, pas affiche.
CREATE FUNCTION private.vitrine_raisons_permises()
RETURNS text[]
LANGUAGE sql IMMUTABLE SET search_path = ''
AS $f$
  SELECT ARRAY['HORAIRE_IDENTIQUE', 'HORAIRE_PROCHE', 'HORAIRE_PAR_MOMENTS', 'HORAIRE_PAR_DISPONIBILITES',
               'NIVEAU_IDENTIQUE', 'ETAPE_IDENTIQUE']::text[];
$f$;

-- 2. Le voeu simule : valide et normalise. Rien n'est ecrit.
CREATE FUNCTION private.vitrine_voeu_valide(p_voeu jsonb)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
DECLARE
  v_c jsonb;
  v_fz text;
BEGIN
  IF p_voeu IS NULL OR p_voeu = 'null'::jsonb THEN
    RETURN NULL;
  END IF;
  IF pg_catalog.jsonb_typeof(p_voeu) <> 'object' OR pg_catalog.jsonb_typeof(p_voeu -> 'creneaux') IS DISTINCT FROM 'array'
     OR pg_catalog.jsonb_array_length(p_voeu -> 'creneaux') NOT BETWEEN 1 AND 14 THEN
    RAISE EXCEPTION 'VitrineParametresInvalides' USING ERRCODE = '22023';
  END IF;
  FOR v_c IN SELECT x FROM pg_catalog.jsonb_array_elements(p_voeu -> 'creneaux') x LOOP
    IF pg_catalog.jsonb_typeof(v_c) <> 'object'
       OR pg_catalog.jsonb_typeof(v_c -> 'jour') IS DISTINCT FROM 'number' OR (v_c ->> 'jour') !~ '^[1-7]$'
       OR pg_catalog.jsonb_typeof(v_c -> 'heure') IS DISTINCT FROM 'number' OR (v_c ->> 'heure') !~ '^([0-9]|1[0-9]|2[0-3])$' THEN
      RAISE EXCEPTION 'VitrineParametresInvalides' USING ERRCODE = '22023';
    END IF;
  END LOOP;
  v_fz := NULL;
  IF p_voeu ? 'fuseau' THEN
    v_fz := private.moteur_fuseau_valide(p_voeu ->> 'fuseau');
    IF v_fz IS NULL THEN
      RAISE EXCEPTION 'VitrineParametresInvalides' USING ERRCODE = '22023';
    END IF;
  END IF;
  RETURN pg_catalog.jsonb_build_object('creneaux',
           (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', (x ->> 'jour')::integer, 'heure', (x ->> 'heure')::integer)
                                        ORDER BY (x ->> 'jour')::integer, (x ->> 'heure')::integer)
              FROM pg_catalog.jsonb_array_elements(p_voeu -> 'creneaux') x))
         || CASE WHEN v_fz IS NOT NULL THEN pg_catalog.jsonb_build_object('fuseau', v_fz) ELSE '{}'::jsonb END;
END;
$f$;

-- 3. Les cartes, VUE INTERNE (identifiants, rang, bande, jeu de criteres) : jamais rendue telle quelle a un client.
--    Une carte = un creneau : les candidats du coeur de meme type, langue et signature d'horaire (VITRINE §3.2).
CREATE FUNCTION private.vitrine_cartes(p_eleve uuid, p_fuseau text, p_voeu jsonb)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' SET jit = off
AS $f$
DECLARE
  v_s private.moteur_sujet_t;
  v_voeu jsonb := private.vitrine_voeu_valide(p_voeu);
  v_fz text;
  v_officiel boolean;
  v_photo_obl boolean := coalesce((SELECT (c.value #>> '{}')::boolean FROM public.app_config c
                                    WHERE c.key = 'placement.photo_enfant_obligatoire'), true);
  v_minimum integer := public.app_config_int('groupe.minimum_lancement', 3);
  v_prereq jsonb;
  v_opts jsonb;
  v_core jsonb;
  v_cartes jsonb := '[]'::jsonb;
  v_bloque boolean;
  v_photo boolean;
BEGIN
  SELECT s.* INTO v_s FROM private.moteur_sujets('ids', ARRAY[p_eleve], '{}'::uuid[]) s;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'VitrineEleveIntrouvable' USING ERRCODE = 'P0002';
  END IF;
  v_officiel := coalesce(private.ge_est_officiel(p_eleve), false);
  -- La photo : celle que lit la porte du placement (profiles.photo_storage_key), pas celle du moteur : la famille ne doit
  -- jamais lire « photo presente » quand private.ge_placement_refus repond photo_manquante.
  v_photo := EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = p_eleve AND pg_catalog.btrim(coalesce(p.photo_storage_key, '')) <> '');
  v_fz := coalesce(private.moteur_fuseau_valide(p_fuseau), v_s.fuseau);

  SELECT coalesce(pg_catalog.jsonb_agg(e.x ORDER BY e.o), '[]'::jsonb) INTO v_prereq
    FROM pg_catalog.jsonb_array_elements(
           private.moteur_prerequis(v_s.sorte, v_s.type_public, v_photo, v_s.genre, v_s.compte_valide,
                                    v_s.foyer, v_s.classe_actuelle, v_s.incoherent, 'placement')) WITH ORDINALITY e(x, o)
   WHERE e.x ->> 'code' <> 'PAS_ENCORE_ACCEPTE'
     AND NOT (e.x ->> 'code' = 'PHOTO_ENFANT_MANQUANTE' AND NOT v_photo_obl);
  IF NOT v_officiel THEN
    v_prereq := v_prereq || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('code', 'ELEVE_NON_OFFICIEL'));
  END IF;
  IF v_fz IS NULL THEN
    v_prereq := v_prereq || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('code', 'FUSEAU_INCONNU'));
  END IF;
  v_bloque := NOT v_officiel OR v_fz IS NULL OR v_s.classe_actuelle IS NOT NULL;

  IF NOT v_bloque THEN
    v_opts := pg_catalog.jsonb_build_object('famille', true, 'fuseau', v_fz)
              || CASE WHEN v_voeu IS NOT NULL THEN pg_catalog.jsonb_build_object('voeu', v_voeu) ELSE '{}'::jsonb END;
    v_core := private.moteur_classer(p_eleve, NULL, 'placement', v_opts);

    WITH l AS (
      SELECT e.x AS x, (e.x ->> 'rang')::integer AS rang, e.x ->> '_sorte' AS sorte,
             (e.x -> 'classe' ->> 'type_public') || '|' || coalesce(e.x -> 'classe' ->> 'langue_code', '') || '|' || (e.x ->> '_sig') AS cle
        FROM pg_catalog.jsonb_array_elements(v_core -> 'ordre') e(x)
       WHERE e.x ->> 'bande' <> 'ne_convient_pas'
    ), dm AS (
      -- Les demandes vivantes par creneau publie, comptees UNE fois (jamais une requete par carte).
      SELECT d.offre_id, pg_catalog.count(*) AS n FROM public.demandes_horaires_famille d
       WHERE d.etat = 'envoyee' AND d.offre_id IS NOT NULL GROUP BY d.offre_id
    ), r AS (
      -- Le representant d'une carte : la meilleure classe du creneau (R2 : le moteur la range deja) ; sinon le creneau publie.
      SELECT DISTINCT ON (l.cle) l.*, coalesce(dm.n, 0) AS demandes
        FROM l LEFT JOIN dm ON l.sorte = 'creneau' AND dm.offre_id = (l.x ->> '_offre')::uuid
       ORDER BY l.cle, (l.sorte = 'classe') DESC, l.rang
    )
    SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'jeton', pg_catalog.md5(r.cle),
             'rang', r.rang,
             'bande', r.x ->> 'bande',
             'sorte', r.sorte,
             'groupe', CASE WHEN r.sorte = 'classe' THEN r.x ->> 'classe_id' END,
             'offre', CASE WHEN r.sorte = 'creneau' THEN r.x ->> '_offre' END,
             'etat', CASE
                       WHEN r.sorte = 'classe' THEN
                         CASE WHEN r.x -> 'classe' ->> 'etat' = 'active'
                                   AND pg_catalog.jsonb_typeof(r.x -> 'classe' -> 'enseignant') = 'object'
                              THEN 'place' ELSE 'ouvre_bientot' END
                       WHEN r.demandes >= v_minimum THEN 'ouvre_bientot'
                       ELSE 'en_formation' END,
             'conseillee', r.x ->> 'bande' = 'conseille',
             'langue', r.x -> 'classe' ->> 'langue_code',
             'type_public', r.x -> 'classe' ->> 'type_public',
             'cote', CASE
                       WHEN r.sorte = 'creneau' THEN NULL
                       WHEN (r.x -> 'classe' ->> 'mixte')::boolean THEN 'mixte'
                       WHEN r.x -> 'classe' ->> 'type_public' = 'enfant' THEN
                         CASE r.x -> 'classe' ->> 'genre_public' WHEN 'femmes' THEN 'filles' WHEN 'hommes' THEN 'garcons' END
                       ELSE r.x -> 'classe' ->> 'genre_public' END,
             'titre_public', r.x -> 'classe' -> 'enseignant' ->> 'titre_public',
             'source_creneaux', r.x -> 'classe' -> 'creneaux',
             'crit', r.x -> '_crit') ORDER BY r.rang), '[]'::jsonb)
      INTO v_cartes FROM r;
  END IF;

  RETURN pg_catalog.jsonb_build_object(
    'sujet', pg_catalog.jsonb_build_object('id', v_s.id, 'foyer', v_s.foyer, 'prenom', v_s.prenom,
      'type_public', v_s.type_public, 'langue', v_s.langue, 'genre', v_s.genre, 'photo', v_photo,
      'fuseau', v_fz,
      'voeu_mode', CASE WHEN v_core IS NOT NULL THEN v_core ->> 'voeu_mode' ELSE v_s.voeu_mode END,
      'voeu_creneaux', CASE WHEN v_core IS NOT NULL THEN v_core -> 'voeu_creneaux' ELSE v_s.voeu_creneaux END),
    'prerequis', v_prereq,
    'cartes', v_cartes,
    'moteur', pg_catalog.jsonb_build_object('version', private.moteur_version(), 'reglages', private.moteur_reglages_empreinte()));
END;
$f$;

-- 4. La projection publique : une LISTE BLANCHE de cles, ecrites une a une. Jamais to_jsonb(ligne) : une colonne
--    ajoutee plus tard au coeur ne peut pas fuir. Aucun identifiant de classe ni d'offre, aucun effectif, aucun score.
CREATE FUNCTION private.vitrine_projeter(p_interne jsonb, p_curseur text, p_taille integer)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' SET jit = off
AS $f$
DECLARE
  v_neutre numeric := (private.moteur_reglage('moteur.note_neutre') #>> '{}')::numeric;
  v_fz text := p_interne -> 'sujet' ->> 'fuseau';
  v_cur jsonb;
  v_debut integer := 0;
  v_total integer := pg_catalog.jsonb_array_length(p_interne -> 'cartes');
  v_page jsonb;
  v_n integer;
BEGIN
  IF p_curseur IS NOT NULL THEN
    BEGIN
      v_cur := private.moteur_curseur_lire(p_curseur);
    EXCEPTION WHEN SQLSTATE 'P0001' THEN
      RAISE EXCEPTION 'VitrineCurseurPerime' USING ERRCODE = 'P0001';
    END;
    IF v_cur ->> 'k' IS DISTINCT FROM 'vitrine' OR v_cur ->> 'i' !~ '^[0-9]{1,6}$' THEN
      RAISE EXCEPTION 'VitrineCurseurPerime' USING ERRCODE = 'P0001';
    END IF;
    v_debut := (v_cur ->> 'i')::integer;
  END IF;

  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'carte', c.x ->> 'jeton',
           'etat', c.x ->> 'etat',
           'conseillee', (c.x ->> 'conseillee')::boolean,
           'creneaux', (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                          'jour', (z.c -> 'chez_le_sujet' ->> 'jour')::integer,
                          'heure', (z.c -> 'chez_le_sujet' ->> 'heure')::integer,
                          'minute', (z.c -> 'chez_le_sujet' ->> 'minute')::integer,
                          'duree', (z.c ->> 'duree')::integer,
                          'varie_selon_saison', (z.c -> 'chez_le_sujet' ->> 'varie_selon_saison')::boolean)
                          ORDER BY (z.c -> 'chez_le_sujet' ->> 'jour')::integer, (z.c -> 'chez_le_sujet' ->> 'heure')::integer), '[]'::jsonb)
                          FROM pg_catalog.jsonb_array_elements(private.moteur_creneaux_chez(c.x -> 'source_creneaux', v_fz)) z(c)),
           'langue', c.x ->> 'langue',
           'cote', c.x ->> 'cote',
           'enseignant', CASE WHEN c.x ->> 'etat' = 'place' AND c.x ->> 'titre_public' IS NOT NULL
                              THEN pg_catalog.jsonb_build_object('titre_public', c.x ->> 'titre_public') END,
           'raisons', (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('code', s.z ->> 'code', 'sens', s.z ->> 'sens') ORDER BY s.o), '[]'::jsonb)
                         FROM (SELECT q.z, q.o FROM pg_catalog.jsonb_array_elements(private.moteur_noter(c.x -> 'crit', v_neutre) -> 'raisons') WITH ORDINALITY q(z, o)
                                WHERE q.z ->> 'code' = ANY (private.vitrine_raisons_permises()) AND q.z ->> 'sens' = 'plus'
                                ORDER BY q.o LIMIT 2) s)) ORDER BY c.o), '[]'::jsonb)
    INTO v_page
    FROM (SELECT e.x, e.o FROM pg_catalog.jsonb_array_elements(p_interne -> 'cartes') WITH ORDINALITY e(x, o)
           WHERE e.o > v_debut ORDER BY e.o LIMIT p_taille) c;
  v_n := pg_catalog.jsonb_array_length(v_page);

  RETURN pg_catalog.jsonb_build_object(
    'version', 1,
    'sujet', pg_catalog.jsonb_build_object(
      'prenom', p_interne -> 'sujet' ->> 'prenom',
      'type_public', p_interne -> 'sujet' ->> 'type_public',
      'fuseau', v_fz,
      'voeu', pg_catalog.jsonb_build_object('mode', p_interne -> 'sujet' ->> 'voeu_mode',
                                            'creneaux', coalesce(p_interne -> 'sujet' -> 'voeu_creneaux', '[]'::jsonb)),
      'prerequis', p_interne -> 'prerequis'),
    'cartes', v_page,
    'suite', pg_catalog.jsonb_build_object('code', CASE WHEN v_total = 0 THEN 'AUCUN_CRENEAU_PUBLIE' ELSE 'VOEU_PERSONNALISE_POSSIBLE' END),
    'page', pg_catalog.jsonb_build_object('taille', p_taille, 'fin', v_debut + v_n >= v_total,
      'curseur_suivant', CASE WHEN v_debut + v_n < v_total THEN
        private.moteur_curseur_ecrire(pg_catalog.jsonb_build_object('k', 'vitrine', 'v', private.moteur_version(),
          'e', private.moteur_reglages_empreinte(), 'i', v_debut + v_n)) END));
END;
$f$;

-- La vitrine d'un eleve, sans garde (la porte publique et, plus tard, l'apercu de la direction l'appellent).
CREATE FUNCTION private.vitrine_pour(p_eleve uuid, p_fuseau text, p_voeu jsonb, p_curseur text, p_taille integer)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' SET jit = off
AS $f$
DECLARE
  v_max integer := coalesce(public.app_config_int('vitrine.cartes_max', 24), 24);
BEGIN
  RETURN private.vitrine_projeter(private.vitrine_cartes(p_eleve, p_fuseau, p_voeu), p_curseur, least(p_taille, v_max));
END;
$f$;

-- 5. La porte de lecture de la famille.
CREATE FUNCTION public.vitrine_pour_eleve(
  p_eleve_id uuid,
  p_fuseau text DEFAULT NULL,
  p_voeu jsonb DEFAULT NULL,
  p_curseur text DEFAULT NULL,
  p_taille integer DEFAULT 12
) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' SET jit = off
AS $f$
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() IN ('guardian', 'student'), false)
     OR p_eleve_id IS NULL
     OR NOT coalesce(public.peut_decrire_apprenant(p_eleve_id), false) THEN
    RAISE EXCEPTION 'VitrineNonAutorisee' USING ERRCODE = '42501';
  END IF;
  IF p_taille IS NULL OR p_taille NOT BETWEEN 1 AND 24
     OR (p_fuseau IS NOT NULL AND private.moteur_fuseau_valide(p_fuseau) IS NULL) THEN
    RAISE EXCEPTION 'VitrineParametresInvalides' USING ERRCODE = '22023';
  END IF;
  RETURN private.vitrine_pour(p_eleve_id, p_fuseau, p_voeu, p_curseur, p_taille);
END;
$f$;

-- 6. La porte d'ecriture : choisir une carte, ou demander un creneau personnalise (p_carte = 'personnalise').
--    Elle RECALCULE au moment du clic (le jeton n'est qu'un pointeur), prend les verrous dans l'ordre de
--    DECISION-CLASSES-SIMULTANEES R8 (foyer, eleve, cle de regroupement, classe) et ecrit UNE demande. Idempotente par p_cle.
CREATE FUNCTION public.choisir_carte_vitrine(
  p_eleve_id uuid,
  p_carte text,
  p_fuseau text,
  p_cle uuid,
  p_voeu jsonb DEFAULT NULL
) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' SET jit = off
AS $f$
DECLARE
  v_acteur uuid := auth.uid();
  v_emp text;
  v_i private.ge_idempotence;
  v_foyer uuid;
  v_int jsonb;
  v_sujet jsonb;
  v_carte jsonb;
  v_voeu jsonb;
  v_fz text;
  v_codes text[];
  v_refus text[];
  v_code text;
  v_perso boolean := (p_carte = 'personnalise');
  v_d public.demandes_horaires_famille%ROWTYPE;
  v_remplace uuid;
  v_nouveau uuid;
  v_type text; v_langue text;
  v_jours smallint[]; v_heures smallint[];
  v_source text; v_offre uuid; v_groupe uuid;
  v_rep jsonb;
  v_nconseillees integer;
  v_reponse jsonb;
  v_donnees jsonb;
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() IN ('guardian', 'student'), false)
     OR p_eleve_id IS NULL
     OR NOT coalesce(public.peut_decrire_apprenant(p_eleve_id), false) THEN
    RAISE EXCEPTION 'VitrineNonAutorisee' USING ERRCODE = '42501';
  END IF;
  IF p_cle IS NULL OR p_carte IS NULL OR pg_catalog.btrim(p_carte) = '' OR pg_catalog.length(p_carte) > 64
     OR (p_fuseau IS NOT NULL AND private.moteur_fuseau_valide(p_fuseau) IS NULL) THEN
    RAISE EXCEPTION 'VitrineParametresInvalides' USING ERRCODE = '22023';
  END IF;
  v_voeu := private.vitrine_voeu_valide(p_voeu);

  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('ge:cle:' || v_acteur::text || ':' || p_cle::text, 0));
  v_emp := pg_catalog.md5(pg_catalog.jsonb_build_object('e', p_eleve_id, 'c', p_carte, 'f', p_fuseau, 'v', v_voeu)::text);
  SELECT i.* INTO v_i FROM private.ge_idempotence i WHERE i.acteur_id = v_acteur AND i.cle = p_cle;
  IF FOUND THEN
    IF v_i.geste = 'choisir_carte_vitrine' AND v_i.empreinte = v_emp THEN
      RETURN v_i.reponse || pg_catalog.jsonb_build_object('rejoue', true);
    END IF;
    RETURN private.ge_reponse(false, 'cle_deja_utilisee', '{}'::jsonb, '{}'::jsonb);
  END IF;

  -- Verrous : foyer, eleve (puis cle de regroupement, puis classe, plus bas).
  v_foyer := private.ge_foyer_de(p_eleve_id);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, p_eleve_id));
  PERFORM private.ge_verrouiller('eleve', p_eleve_id);

  -- Le recalcul : les cartes d'aujourd'hui pour cet eleve (le voeu simule ne sert qu'a ranger, pas au jeton).
  v_int := private.vitrine_cartes(p_eleve_id, p_fuseau, CASE WHEN v_perso THEN NULL ELSE v_voeu END);
  v_sujet := v_int -> 'sujet';
  v_fz := v_sujet ->> 'fuseau';
  SELECT coalesce(pg_catalog.array_agg(e.x ->> 'code'), '{}'::text[]) INTO v_codes
    FROM pg_catalog.jsonb_array_elements(v_int -> 'prerequis') e(x);

  -- Ce que la famille doit regler d'abord, dans l'ordre (VITRINE §2.4).
  v_code := CASE
    WHEN 'ELEVE_NON_OFFICIEL' = ANY (v_codes) THEN 'eleve_non_officiel'
    WHEN 'DEJA_EN_CLASSE' = ANY (v_codes) THEN 'deja_en_classe'
    WHEN 'COMPTE_NON_VALIDE' = ANY (v_codes) THEN 'compte_non_valide'
    WHEN coalesce(private.dette_famille_ouverte(v_foyer), 0) > 0 THEN 'famille_en_dette'
    WHEN 'PHOTO_ENFANT_MANQUANTE' = ANY (v_codes) THEN 'photo_manquante'
    WHEN v_fz IS NULL THEN 'fuseau_inconnu'
    WHEN v_sujet ->> 'langue' IS NULL THEN 'langue_inconnue'
    END;
  IF v_code IS NOT NULL THEN
    RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, v_code, p_carte);
  END IF;

  v_type := v_sujet ->> 'type_public';
  v_langue := v_sujet ->> 'langue';

  IF v_perso THEN
    -- Creneau personnalise : jour ET heure obligatoires.
    IF v_voeu IS NULL OR pg_catalog.jsonb_array_length(v_voeu -> 'creneaux') = 0 THEN
      RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, 'creneau_manquant', p_carte);
    END IF;
    SELECT pg_catalog.array_agg(q.jour::smallint ORDER BY q.jour), pg_catalog.array_agg(q.heure::smallint ORDER BY q.jour)
      INTO v_jours, v_heures
      FROM (SELECT DISTINCT ON ((x ->> 'jour')::integer) (x ->> 'jour')::integer AS jour, (x ->> 'heure')::integer AS heure
              FROM pg_catalog.jsonb_array_elements(v_voeu -> 'creneaux') x
             ORDER BY (x ->> 'jour')::integer, (x ->> 'heure')::integer) q;
    v_source := 'personnalisee';
    v_fz := coalesce(private.moteur_fuseau_valide(v_voeu ->> 'fuseau'), v_fz);
  ELSE
    SELECT e.x INTO v_carte FROM pg_catalog.jsonb_array_elements(v_int -> 'cartes') e(x) WHERE e.x ->> 'jeton' = p_carte;
    IF v_carte IS NULL THEN
      RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, 'carte_perimee', p_carte);
    END IF;
    PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('ge:regroupement:' || p_carte, 0));
    IF v_carte ->> 'sorte' = 'classe' THEN
      v_groupe := (v_carte ->> 'groupe')::uuid;
      PERFORM private.ge_verrouiller('classe', v_groupe);
      v_refus := private.ge_placement_refus(p_eleve_id, v_groupe);
      IF pg_catalog.cardinality(v_refus) > 0 THEN
        RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer,
                 CASE WHEN 'classe_pleine' = ANY (v_refus) THEN 'place_prise' ELSE v_refus[1] END, p_carte);
      END IF;
      v_source := 'classe';
    ELSE
      v_offre := (v_carte ->> 'offre')::uuid;
      v_source := 'offre';
    END IF;
    -- Les jours et heures de la carte, chez la famille (meme calcul que offres_compatibles : instant_creneau).
    SELECT pg_catalog.array_agg(q.jour::smallint ORDER BY q.jour), pg_catalog.array_agg(q.heure::smallint ORDER BY q.jour)
      INTO v_jours, v_heures
      FROM (SELECT DISTINCT ON (z.jour) z.jour, z.heure FROM (
              SELECT extract(isodow FROM z0.l)::integer AS jour, extract(hour FROM z0.l)::integer AS heure
                FROM (SELECT public.instant_creneau((c ->> 'jour')::integer, (c ->> 'heure')::integer, c ->> 'fuseau') AT TIME ZONE v_fz AS l
                        FROM pg_catalog.jsonb_array_elements(v_carte -> 'source_creneaux') c) z0) z
             ORDER BY z.jour, z.heure) q;
    IF v_carte ->> 'langue' IS NOT NULL THEN
      v_langue := v_carte ->> 'langue';
    END IF;
  END IF;

  -- Une seule demande vivante par eleve : la meme carte ne change rien ; une demande en attente est remplacee ; une demande
  -- deja validee par la direction ne se remplace pas ici.
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d
   WHERE d.eleve_id = p_eleve_id AND d.etat IN ('envoyee', 'classe_validee', 'enseignant_affecte') FOR UPDATE;
  IF FOUND THEN
    IF v_d.etat <> 'envoyee' THEN
      RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, 'demande_en_cours', p_carte);
    END IF;
    IF (v_source = 'classe' AND v_d.source = 'classe' AND v_d.groupe_souhaite_id = v_groupe)
       OR (v_source = 'offre' AND v_d.source = 'offre' AND v_d.offre_id = v_offre)
       OR (v_source = 'personnalisee' AND v_d.source = 'personnalisee' AND v_d.jours = v_jours AND v_d.heures_locales = v_heures
           AND v_d.fuseau_iana = v_fz) THEN
      v_reponse := private.ge_reponse(true, 'deja_fait', '{}'::jsonb,
                     pg_catalog.jsonb_build_object('demande', v_d.id, 'etat', v_carte ->> 'etat'));
      INSERT INTO private.ge_idempotence (acteur_id, cle, geste, empreinte, reponse)
      VALUES (v_acteur, p_cle, 'choisir_carte_vitrine', v_emp, v_reponse);
      RETURN v_reponse;
    END IF;
    PERFORM public.retirer_demande_horaire(p_eleve_id, 'remplacee_par_un_nouveau_choix');
    v_remplace := v_d.id;
  END IF;

  INSERT INTO public.demandes_horaires_famille
    (eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales, source, offre_id, groupe_souhaite_id)
  VALUES
    (p_eleve_id, v_type, v_langue, v_fz, v_jours, v_heures, v_source, v_offre, v_groupe)
  RETURNING id INTO v_nouveau;

  IF v_source = 'offre' THEN
    INSERT INTO public.intentions_horaire (eleve_id, offre_id, fuseau_affiche, heure_affichee, jours_affiches, created_by)
    VALUES (p_eleve_id, v_offre, v_fz, v_heures[1], v_jours, v_acteur);
  END IF;
  UPDATE public.student_profiles SET diagnostic_statut = 'a_planifier'
   WHERE profile_id = p_eleve_id AND diagnostic_statut = 'non_requis';

  -- VT-12 : de quoi mesurer « tres pertinent » (rang et bande de la carte choisie, nombre de cartes conseillees, version, reglages).
  SELECT pg_catalog.count(*)::integer INTO v_nconseillees
    FROM pg_catalog.jsonb_array_elements(v_int -> 'cartes') e(x) WHERE e.x ->> 'bande' = 'conseille';
  INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, foyer_id, issue, code, details)
  VALUES ('choisir_carte_vitrine', v_acteur, 'eleve', p_eleve_id, v_foyer, 'fait', 'demande_envoyee',
          pg_catalog.jsonb_build_object(
            'source', v_source, 'demande', v_nouveau, 'remplace', v_remplace,
            'carte', CASE WHEN v_perso THEN NULL ELSE p_carte END,
            'rang_carte', (v_carte ->> 'rang')::integer, 'bande_carte', v_carte ->> 'bande',
            'etat_carte', v_carte ->> 'etat', 'cartes_conseillees', v_nconseillees,
            'cartes_total', pg_catalog.jsonb_array_length(v_int -> 'cartes'),
            'moteur_version', v_int -> 'moteur' ->> 'version', 'reglages', v_int -> 'moteur' ->> 'reglages',
            'placement_direct_demande', coalesce((SELECT (c.value #>> '{}')::boolean FROM public.app_config c
                                                   WHERE c.key = 'vitrine.placement_direct_famille'), false)));
  PERFORM public.log_sensitive_access('choix_carte_vitrine', 'demandes_horaires_famille', v_nouveau::text,
            pg_catalog.jsonb_build_object('eleve_id', p_eleve_id, 'source', v_source));

  v_donnees := pg_catalog.jsonb_build_object('demande', v_nouveau, 'etat', v_carte ->> 'etat');
  v_reponse := private.ge_reponse(true, 'demande_envoyee', '{}'::jsonb, v_donnees);
  INSERT INTO private.ge_idempotence (acteur_id, cle, geste, empreinte, reponse)
  VALUES (v_acteur, p_cle, 'choisir_carte_vitrine', v_emp, v_reponse);
  RETURN v_reponse;
END;
$f$;

-- Un refus : une ligne au journal, une reponse uniforme (aucune cle d'idempotence consommee).
CREATE FUNCTION private.vitrine_refuser(p_acteur uuid, p_eleve uuid, p_foyer uuid, p_code text, p_carte text)
RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = ''
AS $f$
BEGIN
  INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, foyer_id, issue, code, details)
  VALUES ('choisir_carte_vitrine', p_acteur, 'eleve', p_eleve, p_foyer, 'refuse', p_code,
          pg_catalog.jsonb_build_object('carte', CASE WHEN p_carte = 'personnalise' THEN NULL ELSE p_carte END));
  RETURN private.ge_reponse(false, p_code, '{}'::jsonb, '{}'::jsonb);
END;
$f$;

-- 7. Le reglage de la direction (super administrateur : capacite non delegable, comme la mixite des enfants).
CREATE FUNCTION public.regler_placement_direct_famille(p_active boolean, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = ''
AS $f$
DECLARE
  v_o jsonb;
  v_avant boolean;
BEGIN
  v_o := private.ge_ouvrir('regler_placement_direct_famille', p_cle, pg_catalog.jsonb_build_object('active', p_active), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  IF p_active IS NULL THEN
    RETURN private.ge_refuser('regler_placement_direct_famille', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', 'p_active'), 'reglage', NULL);
  END IF;
  -- Le placement direct n'est pas branche (ecart note en tete de fichier) : on ne l'allume pas, on le dit.
  IF p_active THEN
    RETURN private.ge_refuser('regler_placement_direct_famille', v_o, 'non_branche', '{}'::jsonb, 'reglage', NULL);
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('ge:reglage:vitrine.placement_direct_famille', 0));
  v_avant := coalesce((SELECT (c.value #>> '{}')::boolean FROM public.app_config c WHERE c.key = 'vitrine.placement_direct_famille'), false);
  IF v_avant = p_active THEN
    RETURN private.ge_reponse(true, 'deja_fait', '{}'::jsonb, pg_catalog.jsonb_build_object('placementDirectFamille', p_active));
  END IF;
  INSERT INTO public.app_config (key, value, updated_by, updated_at)
  VALUES ('vitrine.placement_direct_famille', pg_catalog.to_jsonb(p_active), (v_o ->> 'acteur')::uuid, pg_catalog.now())
  ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_by = EXCLUDED.updated_by, updated_at = EXCLUDED.updated_at;
  RETURN private.ge_conclure('regler_placement_direct_famille', p_cle, v_o, 'fait', '{}'::jsonb,
           pg_catalog.jsonb_build_object('placementDirectFamille', p_active), 'reglage', NULL, NULL, p_motif,
           pg_catalog.jsonb_build_object('avant', v_avant, 'apres', p_active));
END;
$f$;

CREATE FUNCTION public.lire_reglages_vitrine()
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
BEGIN
  PERFORM private.exiger_capacite('classes.voir');
  RETURN pg_catalog.jsonb_build_object(
    'placementDirectFamille', coalesce((SELECT (c.value #>> '{}')::boolean FROM public.app_config c WHERE c.key = 'vitrine.placement_direct_famille'), false),
    'placementDirectBranche', false,
    'cartesMax', coalesce(public.app_config_int('vitrine.cartes_max', 24), 24));
END;
$f$;

-- 8. Le catalogue des gestes (lu par l'ecran Equipe et par l'IA). Les deux portes de la famille n'y figurent pas :
--    le catalogue est celui des gestes de l'equipe, indexe par capacite, et la famille n'en a aucune.
INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
  ('regler_placement_direct_famille', 'reglages.mixite_enfants', 'reglages',
   'Permettre ou non a la famille d''etre placee d''un clic sur une carte (eteint ; ne peut pas etre allume tant que le placement direct n''est pas branche)',
   '[{"nom":"p_active","type":"boolean","requis":true,"sens":"vrai pour permettre le placement direct"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d idempotence"}]'::jsonb,
   false, 'jamais', 'VT-S1'),
  ('lire_reglages_vitrine', 'classes.voir', 'classes', 'Lire les reglages de la vitrine (placement direct, nombre de cartes par page)',
   '[]'::jsonb, true, 'agir', 'VT-S1')
ON CONFLICT (nom) DO NOTHING;

-- 9. Droits et commentaires.
DO $postflight$
DECLARE
  v_f regprocedure;
  v_role text;
  v_p pg_catalog.pg_proc%ROWTYPE;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.vitrine_raisons_permises()', 'private.vitrine_voeu_valide(jsonb)', 'private.vitrine_cartes(uuid,text,jsonb)',
    'private.vitrine_projeter(jsonb,text,integer)', 'private.vitrine_pour(uuid,text,jsonb,text,integer)',
    'private.vitrine_refuser(uuid,uuid,uuid,text,text)']::regprocedure[] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_f);
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM agent_ro', v_f);
    END IF;
    FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role'] LOOP
      IF pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
        RAISE EXCEPTION 'VT-S1 portes : % peut executer %', v_role, v_f;
      END IF;
    END LOOP;
  END LOOP;

  FOREACH v_f IN ARRAY ARRAY[
    'public.vitrine_pour_eleve(uuid,text,jsonb,text,integer)', 'public.choisir_carte_vitrine(uuid,text,text,uuid,jsonb)',
    'public.regler_placement_direct_famille(boolean,text,uuid)', 'public.lire_reglages_vitrine()']::regprocedure[] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, service_role', v_f);
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM agent_ro', v_f);
    END IF;
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_f);
    SELECT p.* INTO v_p FROM pg_catalog.pg_proc p WHERE p.oid = v_f;
    IF NOT v_p.prosecdef OR v_p.proconfig IS NULL OR NOT ('search_path=""' = ANY (v_p.proconfig)) THEN
      RAISE EXCEPTION 'VT-S1 portes : % mal formee', v_f;
    END IF;
    FOREACH v_role IN ARRAY ARRAY['anon', 'service_role'] LOOP
      IF pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
        RAISE EXCEPTION 'VT-S1 portes : % peut executer %', v_role, v_f;
      END IF;
    END LOOP;
    IF NOT pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'VT-S1 portes : authenticated ne peut pas executer %', v_f;
    END IF;
  END LOOP;
END
$postflight$;

COMMENT ON FUNCTION private.vitrine_raisons_permises() IS 'VT-S1: guard_type=PRIVATE_HELPER; liste fermee des raisons lisibles par la famille ; date=2026-11-30.';
COMMENT ON FUNCTION private.vitrine_voeu_valide(jsonb) IS 'VT-S1: guard_type=PRIVATE_HELPER; valide le voeu simule, rien n''est ecrit ; date=2026-11-30.';
COMMENT ON FUNCTION private.vitrine_cartes(uuid, text, jsonb) IS 'VT-S1: guard_type=PRIVATE_HELPER; cartes internes (ids, rang, bande), jamais rendues a un client ; lecture seule ; date=2026-11-30.';
COMMENT ON FUNCTION private.vitrine_projeter(jsonb, text, integer) IS 'VT-S1: guard_type=PRIVATE_HELPER; projection publique en liste blanche de cles ; date=2026-11-30.';
COMMENT ON FUNCTION private.vitrine_pour(uuid, text, jsonb, text, integer) IS 'VT-S1: guard_type=PRIVATE_HELPER; la vitrine d''un eleve sans garde (porte famille et apercu direction) ; date=2026-11-30.';
COMMENT ON FUNCTION private.vitrine_refuser(uuid, uuid, uuid, text, text) IS 'VT-S1: guard_type=PRIVATE_HELPER; refus nomme et journal ; date=2026-11-30.';
COMMENT ON FUNCTION public.vitrine_pour_eleve(uuid, text, jsonb, text, integer) IS
  'VT-S1: guard_type=ROLE_POSITIVE_TEMPLATE; tuteur du foyer ou eleve adulte (app_account_valid, peut_decrire_apprenant) ; lecture seule STABLE ; reponse en liste blanche de cles ; date=2026-11-30.';
COMMENT ON FUNCTION public.choisir_carte_vitrine(uuid, text, text, uuid, jsonb) IS
  'VT-S1: guard_type=ROLE_POSITIVE_TEMPLATE; tuteur du foyer ou eleve adulte ; ecrit une demande horaire, jamais un placement ; idempotente par p_cle ; date=2026-11-30.';
COMMENT ON FUNCTION public.regler_placement_direct_famille(boolean, text, uuid) IS 'VT-S1: guard_type=CAPACITE:reglages.mixite_enfants; date=2026-11-30.';
COMMENT ON FUNCTION public.lire_reglages_vitrine() IS 'VT-S1: guard_type=CAPACITE:classes.voir; date=2026-11-30.';
