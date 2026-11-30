-- GESTION-CLASSES CL-S2 LECTURES (4/4) : le moteur inverse `eleves_conseilles_classe` (ETUDE-DOMAINE §6, AR11) :
-- « quels eleves sans classe pour CETTE classe ? ». Ce n'est PAS un quatrieme moteur : il appelle, pour chaque eleve sans
-- classe, le coeur existant `private.moteur_classer` (le meme que `classes_conseillees`, la porte de la famille et le test
-- de parite), et ne garde que la ligne de la classe visee. Aucune regle nouvelle : la bande, le score, les blocages, les
-- reserves et les prerequis d'un eleve pour cette classe sont, au caractere pres, ceux que `classes_conseillees(eleve)`
-- rend pour cette classe (prouve par les scenarios).
--
-- CE QUI EST FAUX, INCONNU OU NON PROUVE
--  1. Cout : un appel du coeur par eleve balaye, et chaque appel relit toutes les classes. Le balayage est borne
--     (`balayage` : 25 par defaut, 200 au plus) et la reponse dit `tronque` quand des eleves n'ont pas ete balayes. Les
--     eleves dont le public (enfant ou adulte) differe de celui de la classe sont ecartes AVANT l'appel : le coeur les
--     refuserait de toute facon (PUBLIC_DIFFERENT) ; leur nombre est rendu (`ecartesParPublic`). Temps mesures dans
--     `supabase/tests/scenarios_cl_s2.sql` et dans la PR.
--  2. L'ordre entre eleves (bande, puis score decroissant, puis anciennete de la demande) est le seul choix de ce lot : le
--     coeur ordonne des classes pour un eleve, jamais des eleves pour une classe. Il ne change aucune bande ni aucun score.
--  3. Les eleves balayes sont ceux de la phase `accepte_sans_classe` de l'effectif officiel (`private.ge_eleves_phases`).
--     Les apprenants d'une candidature pas encore acceptee ne sont jamais proposes.
--  4. Les noms ne sont rendus qu'a qui a `eleves.voir` (sinon `null`).
-- Lecture seule (STABLE), `classes.voir`. Sans BEGIN ni COMMIT de premier niveau.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.moteur_classer(uuid,uuid,text,jsonb)') IS NULL
     OR pg_catalog.to_regprocedure('private.moteur_prerequis(text,text,boolean,text,boolean,uuid,uuid,boolean,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.moteur_noter(jsonb,numeric)') IS NULL
     OR pg_catalog.to_regprocedure('private.moteur_nettoyer(jsonb)') IS NULL
     OR pg_catalog.to_regprocedure('private.moteur_curseur_lire(text)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_eleves_phases(date)') IS NULL
     OR pg_catalog.to_regprocedure('private.cl_etat(date,uuid[])') IS NULL THEN
    RAISE EXCEPTION 'CL-S2 : une dependance manque (moteurs, socle ou 20261210200000)';
  END IF;
  IF pg_catalog.to_regprocedure('public.eleves_conseilles_classe(uuid,jsonb,text,integer)') IS NOT NULL THEN
    RAISE EXCEPTION 'CL-S2 : moteur inverse deja installe';
  END IF;
END
$preflight$;

CREATE FUNCTION public.eleves_conseilles_classe(
  p_classe uuid,
  p_options jsonb DEFAULT '{}'::jsonb,
  p_curseur text DEFAULT NULL,
  p_taille integer DEFAULT 20)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_acteur uuid := private.exiger_capacite('classes.voir');
  v_noms boolean := coalesce(private.a_capacite('eleves.voir'), false) AND NOT coalesce(public.agent_identite_masquee(), false);
  v_neutre numeric := (private.moteur_reglage('moteur.note_neutre') #>> '{}')::numeric;
  v_options jsonb := coalesce(p_options, '{}'::jsonb);
  v_jour date := private.ge_jour();
  v_balayage integer := 25;
  v_bandes text[];
  v_g public.groupes%ROWTYPE;
  v_public text;
  v_cur jsonb;
  v_cur_rang integer := 0;
  v_e record;
  v_noyau jsonb;
  v_l jsonb;
  v_s private.moteur_sujet_t;
  v_prereq jsonb;
  v_lignes jsonb[] := '{}';
  v_n integer := 0;
  v_total integer := 0;
  v_ecartes integer := 0;
  v_classe jsonb;
  v_page jsonb;
  v_ord jsonb;
  v_compte jsonb;
  v_cle text;
BEGIN
  IF p_classe IS NULL OR p_taille IS NULL OR p_taille NOT BETWEEN 1 AND 50
     OR pg_catalog.jsonb_typeof(v_options) <> 'object' THEN
    RAISE EXCEPTION 'MoteurParametresInvalides' USING ERRCODE = '22023';
  END IF;
  FOR v_cle IN SELECT pg_catalog.jsonb_object_keys(v_options) LOOP
    IF v_cle NOT IN ('balayage', 'bandes') THEN
      RAISE EXCEPTION 'MoteurParametresInvalides' USING ERRCODE = '22023';
    END IF;
  END LOOP;
  IF v_options ? 'balayage' THEN
    BEGIN
      v_balayage := (v_options ->> 'balayage')::integer;
    EXCEPTION WHEN OTHERS THEN
      RAISE EXCEPTION 'MoteurParametresInvalides' USING ERRCODE = '22023';
    END;
    IF v_balayage NOT BETWEEN 1 AND 200 THEN
      RAISE EXCEPTION 'MoteurParametresInvalides' USING ERRCODE = '22023';
    END IF;
  END IF;
  IF v_options ? 'bandes' THEN
    IF pg_catalog.jsonb_typeof(v_options -> 'bandes') <> 'array' THEN
      RAISE EXCEPTION 'MoteurParametresInvalides' USING ERRCODE = '22023';
    END IF;
    SELECT pg_catalog.array_agg(b) INTO v_bandes FROM pg_catalog.jsonb_array_elements_text(v_options -> 'bandes') b;
    IF EXISTS (SELECT 1 FROM pg_catalog.unnest(v_bandes) b WHERE b NOT IN ('conseille', 'possible', 'ne_convient_pas')) THEN
      RAISE EXCEPTION 'MoteurParametresInvalides' USING ERRCODE = '22023';
    END IF;
  END IF;
  v_cur := private.moteur_curseur_lire(p_curseur);
  v_cur_rang := coalesce((v_cur ->> 'r')::integer, 0);

  SELECT * INTO v_g FROM public.groupes x WHERE x.id = p_classe AND x.ended_at IS NULL;
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  v_public := v_g.type_public;

  -- Les eleves a balayer : l'effectif officiel sans classe, du plus ancien au plus recent, de meme public que la classe.
  SELECT pg_catalog.count(*) FILTER (WHERE (e.type::text = 'minor') = (v_public = 'enfant')),
         pg_catalog.count(*) FILTER (WHERE (e.type::text = 'minor') <> (v_public = 'enfant'))
    INTO v_total, v_ecartes
    FROM private.ge_eleves_phases(v_jour) e
   WHERE e.officiel AND e.phase = 'accepte_sans_classe';

  FOR v_e IN
    SELECT e.eleve_id
      FROM private.ge_eleves_phases(v_jour) e
      JOIN public.profiles p ON p.id = e.eleve_id
     WHERE e.officiel AND e.phase = 'accepte_sans_classe'
       AND (e.type::text = 'minor') = (v_public = 'enfant')
     ORDER BY p.created_at, e.eleve_id
     LIMIT v_balayage
  LOOP
    v_noyau := private.moteur_classer(v_e.eleve_id, NULL, 'placement', '{}'::jsonb);
    SELECT x INTO v_l FROM pg_catalog.jsonb_array_elements(v_noyau -> 'ordre') x
     WHERE x ->> 'classe_id' = p_classe::text;
    IF v_l IS NULL THEN
      CONTINUE;
    END IF;
    v_s := pg_catalog.jsonb_populate_record(NULL::private.moteur_sujet_t, v_noyau -> 'sujet');
    v_prereq := private.moteur_prerequis(v_s.sorte, v_s.type_public, v_s.photo, v_s.genre, v_s.compte_valide,
                                         v_s.foyer, v_s.classe_actuelle, v_s.incoherent, 'placement');
    v_n := v_n + 1;
    v_lignes[v_n] := pg_catalog.jsonb_build_object(
      'eleve', pg_catalog.jsonb_build_object(
        'id', v_s.id, 'prenom', CASE WHEN v_noms THEN v_s.prenom END, 'nom', CASE WHEN v_noms THEN v_s.nom END,
        'matricule', v_s.matricule, 'photo', v_s.photo, 'genre', v_s.genre, 'type', v_s.type_public,
        'tranche', v_s.cohorte, 'langue', v_s.langue, 'niveau', v_s.niveau_declare, 'demandeLe', v_s.demande_le),
      'bande', v_l ->> 'bande', 'score', v_l -> 'score', 'completude', v_l -> 'completude',
      'blocages', v_l -> 'blocages', 'reserves', v_l -> 'reserves',
      'raisons', private.moteur_noter(v_l -> '_crit', v_neutre) -> 'raisons',
      'prerequis', v_prereq, 'placementPossible', pg_catalog.jsonb_array_length(v_prereq) = 0,
      '_rb', CASE v_l ->> 'bande' WHEN 'conseille' THEN 1 WHEN 'possible' THEN 2 ELSE 3 END,
      '_nb', pg_catalog.jsonb_array_length(v_l -> 'blocages'),
      '_s', (v_l ->> 'score')::numeric,
      '_d', v_s.demande_le,
      '_id', v_s.id::text);
  END LOOP;

  SELECT pg_catalog.jsonb_build_object(
           'conseille', pg_catalog.count(*) FILTER (WHERE x ->> 'bande' = 'conseille'),
           'possible', pg_catalog.count(*) FILTER (WHERE x ->> 'bande' = 'possible'),
           'ne_convient_pas', pg_catalog.count(*) FILTER (WHERE x ->> 'bande' = 'ne_convient_pas'),
           'total', pg_catalog.count(*))
    INTO v_compte FROM pg_catalog.unnest(v_lignes) x;

  -- L'ordre entre eleves : bande, blocages (pour la derniere bande), score decroissant, anciennete de la demande.
  SELECT coalesce(pg_catalog.jsonb_agg(o.x || pg_catalog.jsonb_build_object('rang', o.rang) ORDER BY o.rang), '[]'::jsonb)
    INTO v_ord
    FROM (SELECT q.x, (pg_catalog.row_number() OVER (
                 ORDER BY (q.x ->> '_rb')::integer,
                          CASE WHEN (q.x ->> '_rb')::integer = 3 THEN (q.x ->> '_nb')::integer ELSE 0 END,
                          (q.x ->> '_s')::numeric DESC, (q.x ->> '_d') COLLATE "C", (q.x ->> '_id') COLLATE "C"))::integer AS rang
            FROM pg_catalog.unnest(v_lignes) q(x)) o;

  SELECT coalesce(pg_catalog.jsonb_agg(q.x ORDER BY (q.x ->> 'rang')::integer), '[]'::jsonb) INTO v_page FROM (
    SELECT x FROM pg_catalog.jsonb_array_elements(v_ord) e(x)
     WHERE (x ->> 'rang')::integer > v_cur_rang AND (v_bandes IS NULL OR x ->> 'bande' = ANY (v_bandes))
     ORDER BY (x ->> 'rang')::integer LIMIT p_taille + 1) q;

  SELECT l.ligne INTO v_classe FROM private.cl_lignes_json(ARRAY[p_classe], v_jour, NOT v_noms) l;

  RETURN pg_catalog.jsonb_build_object(
    'moteur', pg_catalog.jsonb_build_object('nom', 'eleves_conseilles_classe', 'version', private.moteur_version(),
      'reglages', private.moteur_reglages_empreinte(),
      'calcule_le', pg_catalog.to_char(pg_catalog.clock_timestamp() AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
      'jour_academie', private.jour_academie(), 'mode', 'placement'),
    'classe', pg_catalog.jsonb_build_object('id', v_g.id, 'libelle', v_g.libelle, 'type', v_g.type_public,
      'genre', v_g.genre_public, 'mixte', v_g.mixte, 'effectif', (v_classe ->> 'effectif')::integer,
      'capacite', v_g.seuil_max, 'places', (v_classe ->> 'places')::integer, 'phase', v_classe ->> 'phase'),
    'meta', pg_catalog.jsonb_build_object(
      'balayes', v_n, 'sansClasse', v_total + v_ecartes, 'ecartesParPublic', v_ecartes,
      'tronque', v_total > v_balayage, 'compte', v_compte,
      'conseilles', (v_compte ->> 'conseille')::integer),
    'lignes', coalesce((SELECT pg_catalog.jsonb_agg(private.moteur_nettoyer(z.x) ORDER BY (z.x ->> 'rang')::integer)
                          FROM pg_catalog.jsonb_array_elements(v_page) WITH ORDINALITY z(x, o) WHERE z.o <= p_taille), '[]'::jsonb),
    'page', pg_catalog.jsonb_build_object('taille', p_taille, 'fin', pg_catalog.jsonb_array_length(v_page) <= p_taille,
      'curseur_suivant', CASE WHEN pg_catalog.jsonb_array_length(v_page) > p_taille THEN
        private.moteur_curseur_ecrire(pg_catalog.jsonb_build_object('v', private.moteur_version(),
          'e', private.moteur_reglages_empreinte(), 'r', (v_page -> (p_taille - 1) ->> 'rang')::integer)) ELSE NULL END));
END;
$function$;

REVOKE ALL ON FUNCTION public.eleves_conseilles_classe(uuid, jsonb, text, integer) FROM PUBLIC, anon, service_role, agent_ro;
GRANT EXECUTE ON FUNCTION public.eleves_conseilles_classe(uuid, jsonb, text, integer) TO authenticated;

DO $postflight$
DECLARE
  v_oid pg_catalog.regprocedure := 'public.eleves_conseilles_classe(uuid,jsonb,text,integer)'::pg_catalog.regprocedure;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = v_oid AND p.prosecdef AND p.provolatile = 's'
                   AND p.proowner = 'postgres'::pg_catalog.regrole AND p.proconfig @> ARRAY['search_path=""'])
     OR pg_catalog.has_function_privilege('anon', v_oid, 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', v_oid, 'EXECUTE') THEN
    RAISE EXCEPTION 'CL-S2 : droits ou attributs de eleves_conseilles_classe alteres';
  END IF;
END
$postflight$;
