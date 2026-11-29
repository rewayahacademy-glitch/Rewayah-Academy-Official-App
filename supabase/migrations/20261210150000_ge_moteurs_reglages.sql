-- GE V1-S-MOTEURS (1/6) : reglages des moteurs de conseil, leur validation, version, empreinte, temps.
-- Specification : docs/current/GESTION-ELEVES/MOTEURS.md §1, §2, §6.
-- Additif : aucun mot d'effacement, aucune fonction existante retouchee.
-- Les moteurs ne lisent ni le paiement, ni les absences, ni les signalements (§1.5).

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.jour_academie()') IS NULL
     OR pg_catalog.to_regprocedure('app_private.creneaux_de_classe(uuid)') IS NULL THEN
    RAISE EXCEPTION 'GE-MOTEURS : dependance absente';
  END IF;
  IF pg_catalog.to_regprocedure('private.moteur_version()') IS NOT NULL THEN
    RAISE EXCEPTION 'GE-MOTEURS : deja installe';
  END IF;
END
$preflight$;

-- Les valeurs par defaut du §6 : une seule fois, lues par le semis et par moteur_reglage.
CREATE FUNCTION private.moteur_defauts()
RETURNS jsonb
LANGUAGE sql IMMUTABLE SET search_path = ''
AS $f$
  SELECT $j${
    "moteur.note_neutre": 0.5,
    "moteur.marge_equivalence": 0.03,
    "moteur.completude_min_conseil": 0.5,
    "moteur.semaines_reference": ["2026-01-12","2026-03-16","2026-07-13","2026-10-26"],
    "moteur.poids_saisons": [0.35,0.05,0.55,0.05],
    "moteur.horaire.tolerance_minutes": 120,
    "moteur.horaire.moments": {"matin":[6,12],"apres_midi":[12,18],"soir":[18,23]},
    "moteur.niveau.notes_par_ecart": [1,0.5,0.15,0],
    "moteur.niveau.notes_par_ecart_etape": [1,0.8,0.5,0.2,0],
    "moteur.age.notes_par_ecart": [1,0.5,0.1,0],
    "moteur.classes.poids": {"horaire":34,"niveau":22,"age":14,"remplissage":10,"langue":10,"enseignant":6,"fratrie_enseignant":4},
    "moteur.classes.seuil_conseille": 0.70,
    "moteur.classes.horaire_reserve_sous": 0.25,
    "moteur.classes.note_sans_enseignant": 0.3,
    "moteur.classes.ecart_tranches_bloquant": 2,
    "moteur.classes.nuit_enfant": [22,6],
    "moteur.classes.nuit_adulte": [0,4],
    "moteur.enseignants.poids": {"disponibilite":30,"charge":20,"continuite":20,"confort_horaire":12,"public_souhaite":10,"fratrie":8},
    "moteur.enseignants.poids_remplacement": {"charge":100,"continuite":0},
    "moteur.enseignants.seuil_conseille": 0.65,
    "moteur.enseignants.continuite_jours": 90,
    "moteur.enseignants.continuite_seances": 4,
    "moteur.enseignants.plage_confort": [7,22],
    "moteur.semblables.poids": {"horaire":50,"niveau":30,"age":20},
    "moteur.semblables.seuil_semblable": 0.80,
    "moteur.semblables.taille_evaluation": 6,
    "moteur.regroupement.poids_groupes": {"horaire":60,"niveau":40},
    "moteur.regroupement.seuil_voisin": 0.60,
    "moteur.regroupement.voisins_max": 3,
    "moteur.selection_max": 200
  }$j$::jsonb;
$f$;

CREATE FUNCTION private.moteur_version()
RETURNS text
LANGUAGE sql IMMUTABLE SET search_path = ''
AS $f$ SELECT '1.0.0'::text; $f$;

CREATE FUNCTION private.moteur_reglage(p_cle text, p_defaut jsonb DEFAULT NULL)
RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
  SELECT coalesce((SELECT c.value FROM public.app_config c WHERE c.key = p_cle),
                  p_defaut,
                  private.moteur_defauts() -> p_cle);
$f$;

CREATE FUNCTION private.moteur_reglages_empreinte()
RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
  SELECT pg_catalog.substr(pg_catalog.md5(coalesce(pg_catalog.string_agg(k.cle || '=' || k.valeur::text, ';' ORDER BY k.cle), '')), 1, 12)
  FROM (
    SELECT d.key AS cle, coalesce(c.value, d.value) AS valeur
      FROM pg_catalog.jsonb_each(private.moteur_defauts()) d
      LEFT JOIN public.app_config c ON c.key = d.key
    UNION ALL
    SELECT c.key, c.value FROM public.app_config c
     WHERE (c.key LIKE 'groupe.%' OR c.key IN ('enseignant.classes_max', 'classes.mixite_enfants', 'remplacement.preferences'))
  ) k;
$f$;

-- Validation des reglages moteur.% (modele : private.plafond_classes_valider). Le nom du declencheur
-- precede app_config_history (ordre alphabetique) pour que le journal garde la valeur ecrite.
CREATE FUNCTION private.moteur_reglages_valider()
RETURNS trigger
LANGUAGE plpgsql SET search_path = ''
AS $f$
DECLARE
  v_def jsonb;
  v_n numeric;
  e jsonb;
  v_prev numeric;
  v_somme numeric;
  v_crit text;
BEGIN
  IF TG_OP = 'DELETE' THEN
    IF OLD.key LIKE 'moteur.%' THEN
      RAISE EXCEPTION 'le reglage % ne s''efface pas : il se change', OLD.key USING ERRCODE = '42501';
    END IF;
    RETURN OLD;
  END IF;
  IF TG_OP = 'UPDATE' AND OLD.key LIKE 'moteur.%' AND NEW.key IS DISTINCT FROM OLD.key THEN
    RAISE EXCEPTION 'le reglage % ne se renomme pas', OLD.key USING ERRCODE = '42501';
  END IF;
  IF NEW.key NOT LIKE 'moteur.%' THEN
    RETURN NEW;
  END IF;
  v_def := private.moteur_defauts() -> NEW.key;
  IF v_def IS NULL THEN
    RAISE EXCEPTION 'reglage moteur inconnu : %', NEW.key USING ERRCODE = '22023';
  END IF;
  IF pg_catalog.jsonb_typeof(NEW.value) IS DISTINCT FROM pg_catalog.jsonb_typeof(v_def) THEN
    RAISE EXCEPTION 'reglage % : type attendu %', NEW.key, pg_catalog.jsonb_typeof(v_def) USING ERRCODE = '22023';
  END IF;
  -- tables de poids : chaque poids dans [0,100], noms de critere connus, pas tous nuls
  IF NEW.key LIKE '%.poids' OR NEW.key = 'moteur.enseignants.poids_remplacement'
     OR NEW.key = 'moteur.regroupement.poids_groupes' THEN
    v_somme := 0;
    FOR v_crit, e IN SELECT * FROM pg_catalog.jsonb_each(NEW.value) LOOP
      IF NOT (v_def ? v_crit) THEN
        RAISE EXCEPTION 'reglage % : critere inconnu %', NEW.key, v_crit USING ERRCODE = '22023';
      END IF;
      IF pg_catalog.jsonb_typeof(e) <> 'number' OR (e #>> '{}')::numeric NOT BETWEEN 0 AND 100 THEN
        RAISE EXCEPTION 'reglage % : poids de % hors de 0 a 100', NEW.key, v_crit USING ERRCODE = '22023';
      END IF;
      v_somme := v_somme + (e #>> '{}')::numeric;
    END LOOP;
    IF v_somme = 0 THEN
      RAISE EXCEPTION 'reglage % : tous les poids valent 0', NEW.key USING ERRCODE = '22023';
    END IF;
  END IF;
  -- seuils et notes dans [0,1]
  IF NEW.key IN ('moteur.note_neutre', 'moteur.marge_equivalence', 'moteur.completude_min_conseil',
                 'moteur.classes.seuil_conseille', 'moteur.classes.horaire_reserve_sous',
                 'moteur.classes.note_sans_enseignant', 'moteur.enseignants.seuil_conseille',
                 'moteur.semblables.seuil_semblable', 'moteur.regroupement.seuil_voisin') THEN
    IF (NEW.value #>> '{}')::numeric NOT BETWEEN 0 AND 1 THEN
      RAISE EXCEPTION 'reglage % : valeur hors de 0 a 1', NEW.key USING ERRCODE = '22023';
    END IF;
  END IF;
  -- tables de notes : decroissantes, dans [0,1]
  IF NEW.key LIKE 'moteur.%.notes_par_ecart%' THEN
    v_prev := 1;
    FOR e IN SELECT * FROM pg_catalog.jsonb_array_elements(NEW.value) LOOP
      IF pg_catalog.jsonb_typeof(e) <> 'number' OR (e #>> '{}')::numeric NOT BETWEEN 0 AND 1
         OR (e #>> '{}')::numeric > v_prev THEN
        RAISE EXCEPTION 'reglage % : table de notes non decroissante ou hors de 0 a 1', NEW.key USING ERRCODE = '22023';
      END IF;
      v_prev := (e #>> '{}')::numeric;
    END LOOP;
  END IF;
  -- plages d'heures
  IF NEW.key IN ('moteur.classes.nuit_enfant', 'moteur.classes.nuit_adulte', 'moteur.enseignants.plage_confort') THEN
    IF pg_catalog.jsonb_array_length(NEW.value) <> 2
       OR EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(NEW.value) x
                   WHERE pg_catalog.jsonb_typeof(x) <> 'number' OR (x #>> '{}')::numeric NOT BETWEEN 0 AND 24) THEN
      RAISE EXCEPTION 'reglage % : deux heures de 0 a 24 attendues', NEW.key USING ERRCODE = '22023';
    END IF;
  END IF;
  IF NEW.key = 'moteur.horaire.moments' THEN
    FOR v_crit, e IN SELECT * FROM pg_catalog.jsonb_each(NEW.value) LOOP
      IF v_crit NOT IN ('matin', 'apres_midi', 'soir') OR pg_catalog.jsonb_typeof(e) <> 'array'
         OR pg_catalog.jsonb_array_length(e) <> 2
         OR EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(e) x
                     WHERE pg_catalog.jsonb_typeof(x) <> 'number' OR (x #>> '{}')::numeric NOT BETWEEN 0 AND 24) THEN
        RAISE EXCEPTION 'reglage % : moment invalide %', NEW.key, v_crit USING ERRCODE = '22023';
      END IF;
    END LOOP;
  END IF;
  IF NEW.key = 'moteur.semaines_reference' THEN
    IF pg_catalog.jsonb_array_length(NEW.value) <> 4
       OR EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements_text(NEW.value) x
                   WHERE x !~ '^\d{4}-\d{2}-\d{2}$') THEN
      RAISE EXCEPTION 'reglage % : quatre dates attendues', NEW.key USING ERRCODE = '22023';
    END IF;
  END IF;
  IF NEW.key = 'moteur.poids_saisons' THEN
    IF pg_catalog.jsonb_array_length(NEW.value) <> 4
       OR (SELECT pg_catalog.sum((x #>> '{}')::numeric) FROM pg_catalog.jsonb_array_elements(NEW.value) x) <> 1 THEN
      RAISE EXCEPTION 'reglage % : quatre parts de somme 1 attendues', NEW.key USING ERRCODE = '22023';
    END IF;
  END IF;
  IF NEW.key IN ('moteur.horaire.tolerance_minutes', 'moteur.classes.ecart_tranches_bloquant',
                 'moteur.enseignants.continuite_jours', 'moteur.enseignants.continuite_seances',
                 'moteur.semblables.taille_evaluation', 'moteur.regroupement.voisins_max', 'moteur.selection_max') THEN
    v_n := (NEW.value #>> '{}')::numeric;
    IF v_n <> pg_catalog.trunc(v_n) OR v_n < 0 OR v_n > 100000
       OR (NEW.key IN ('moteur.horaire.tolerance_minutes', 'moteur.enseignants.continuite_seances',
                       'moteur.semblables.taille_evaluation', 'moteur.selection_max') AND v_n < 1) THEN
      RAISE EXCEPTION 'reglage % : entier hors bornes', NEW.key USING ERRCODE = '22023';
    END IF;
  END IF;
  RETURN NEW;
END;
$f$;

CREATE TRIGGER app_config_moteur
  BEFORE INSERT OR UPDATE OR DELETE ON public.app_config
  FOR EACH ROW EXECUTE FUNCTION private.moteur_reglages_valider();

-- Semis : jamais ecrase (un choix de la direction reste).
INSERT INTO public.app_config (key, value)
SELECT d.key, d.value FROM pg_catalog.jsonb_each(private.moteur_defauts()) d
ON CONFLICT (key) DO NOTHING;

-- Temps : minutes de semaine UTC d'un creneau, aux quatre semaines de reference (§1.1).
CREATE FUNCTION private.moteur_lundis()
RETURNS date[]
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
  SELECT pg_catalog.array_agg(x::date ORDER BY o)
    FROM pg_catalog.jsonb_array_elements_text(private.moteur_reglage('moteur.semaines_reference')) WITH ORDINALITY e(x, o);
$f$;

CREATE FUNCTION private.moteur_poids_saisons()
RETURNS numeric[]
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
  SELECT pg_catalog.array_agg(x::numeric ORDER BY o)
    FROM pg_catalog.jsonb_array_elements_text(private.moteur_reglage('moteur.poids_saisons')) WITH ORDINALITY e(x, o);
$f$;

CREATE FUNCTION private.moteur_minutes_ref(p_lundis date[], p_jour integer, p_heure integer, p_fuseau text)
RETURNS integer[]
LANGUAGE sql STABLE SET search_path = ''
AS $f$
  SELECT pg_catalog.array_agg(
           (extract(isodow FROM x.u)::integer - 1) * 1440
           + extract(hour FROM x.u)::integer * 60
           + extract(minute FROM x.u)::integer ORDER BY l.o)
    FROM pg_catalog.unnest(p_lundis) WITH ORDINALITY l(d, o)
    CROSS JOIN LATERAL (
      SELECT (((l.d + (p_jour - 1)) + pg_catalog.make_interval(hours => p_heure)) AT TIME ZONE p_fuseau) AT TIME ZONE 'UTC' AS u
    ) x;
$f$;

CREATE FUNCTION private.moteur_minutes(p_jour integer, p_heure integer, p_fuseau text)
RETURNS integer[]
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $f$ SELECT private.moteur_minutes_ref(private.moteur_lundis(), p_jour, p_heure, p_fuseau); $f$;

-- Heure locale (minutes depuis minuit) d'un creneau (jour, heure, fuseau source) dans un fuseau de destination,
-- aux quatre semaines de reference.
CREATE FUNCTION private.moteur_minutes_du_jour(p_lundis date[], p_jour integer, p_heure integer, p_src text, p_dst text)
RETURNS integer[]
LANGUAGE sql STABLE SET search_path = ''
AS $f$
  SELECT pg_catalog.array_agg(
           extract(hour FROM x.l)::integer * 60 + extract(minute FROM x.l)::integer ORDER BY l.o)
    FROM pg_catalog.unnest(p_lundis) WITH ORDINALITY l(d, o)
    CROSS JOIN LATERAL (
      SELECT ((((l.d + (p_jour - 1)) + pg_catalog.make_interval(hours => p_heure)) AT TIME ZONE p_src) AT TIME ZONE p_dst) AS l
    ) x;
$f$;

CREATE FUNCTION private.moteur_fuseau_valide(p_fuseau text)
RETURNS text
LANGUAGE plpgsql STABLE SET search_path = ''
AS $f$
BEGIN
  IF p_fuseau IS NULL OR pg_catalog.btrim(p_fuseau) = '' THEN RETURN NULL; END IF;
  PERFORM pg_catalog.now() AT TIME ZONE p_fuseau;
  RETURN p_fuseau;
EXCEPTION WHEN OTHERS THEN
  RETURN NULL;
END;
$f$;

-- Ressemblance de deux ensembles de creneaux (Dice souple), formes « a plat » : quatre entiers par creneau.
-- Rend {s, s_min, s_max}, ou NULL si un ensemble est vide. Arithmetique en numeric (P3).
CREATE FUNCTION private.moteur_s_plat(p_a integer[], p_b integer[], p_tol integer, p_poids numeric[])
RETURNS numeric[]
LANGUAGE plpgsql IMMUTABLE SET search_path = ''
AS $f$
DECLARE
  na integer := coalesce(pg_catalog.cardinality(p_a), 0) / 4;
  nb integer := coalesce(pg_catalog.cardinality(p_b), 0) / 4;
  r integer; i integer; j integer;
  d integer; p numeric; sa numeric; sb numeric;
  bestb numeric[];
  besta numeric;
  s numeric := 0; smin numeric := 1; smax numeric := 0; sr numeric;
BEGIN
  IF na = 0 OR nb = 0 THEN RETURN NULL; END IF;
  FOR r IN 1 .. 4 LOOP
    sa := 0;
    bestb := pg_catalog.array_fill(0::numeric, ARRAY[nb]);
    FOR i IN 0 .. na - 1 LOOP
      besta := 0;
      FOR j IN 0 .. nb - 1 LOOP
        d := pg_catalog.abs(p_a[i * 4 + r] - p_b[j * 4 + r]);
        d := least(d, 10080 - d);
        p := greatest(0::numeric, 1 - d::numeric / p_tol);
        IF p > besta THEN besta := p; END IF;
        IF p > bestb[j + 1] THEN bestb[j + 1] := p; END IF;
      END LOOP;
      sa := sa + besta;
    END LOOP;
    sb := 0;
    FOR j IN 1 .. nb LOOP sb := sb + bestb[j]; END LOOP;
    sr := (sa + sb) / (na + nb);
    s := s + p_poids[r] * sr;
    IF sr < smin THEN smin := sr; END IF;
    IF sr > smax THEN smax := sr; END IF;
  END LOOP;
  RETURN ARRAY[s, smin, smax];
END;
$f$;

-- Pour la direction et les scenarios : ressemblance de deux ensembles decrits en jsonb (§2).
-- {"creneaux":[{"m":[..4]}]}  ou  {"creneaux":[{"jour":1,"heure":18,"fuseau":"Europe/Paris"}]}
CREATE FUNCTION private.moteur_ressemblance_horaire(p_a jsonb, p_b jsonb)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
DECLARE
  v_l date[] := private.moteur_lundis();
  v_a integer[]; v_b integer[]; v_r numeric[];
BEGIN
  SELECT coalesce(pg_catalog.array_agg(m ORDER BY o1, o2), '{}') INTO v_a FROM (
    SELECT e.o AS o1, mm.o AS o2, mm.m FROM pg_catalog.jsonb_array_elements(p_a -> 'creneaux') WITH ORDINALITY e(c, o)
    CROSS JOIN LATERAL pg_catalog.unnest(coalesce(
      (SELECT pg_catalog.array_agg(x::integer) FROM pg_catalog.jsonb_array_elements_text(e.c -> 'm') x),
      private.moteur_minutes_ref(v_l, (e.c ->> 'jour')::integer, (e.c ->> 'heure')::integer, e.c ->> 'fuseau'))) WITH ORDINALITY mm(m, o)) z;
  SELECT coalesce(pg_catalog.array_agg(m ORDER BY o1, o2), '{}') INTO v_b FROM (
    SELECT e.o AS o1, mm.o AS o2, mm.m FROM pg_catalog.jsonb_array_elements(p_b -> 'creneaux') WITH ORDINALITY e(c, o)
    CROSS JOIN LATERAL pg_catalog.unnest(coalesce(
      (SELECT pg_catalog.array_agg(x::integer) FROM pg_catalog.jsonb_array_elements_text(e.c -> 'm') x),
      private.moteur_minutes_ref(v_l, (e.c ->> 'jour')::integer, (e.c ->> 'heure')::integer, e.c ->> 'fuseau'))) WITH ORDINALITY mm(m, o)) z;
  v_r := private.moteur_s_plat(v_a, v_b, (private.moteur_reglage('moteur.horaire.tolerance_minutes') #>> '{}')::integer,
                               private.moteur_poids_saisons());
  IF v_r IS NULL THEN RETURN NULL; END IF;
  RETURN pg_catalog.jsonb_build_object('s', pg_catalog.round(v_r[1], 4), 's_min', pg_catalog.round(v_r[2], 4),
                                       's_max', pg_catalog.round(v_r[3], 4), 'mode', 'precis');
END;
$f$;

-- Note d'une table selon l'ecart : p_table[least(ecart, longueur - 1)].
CREATE FUNCTION private.moteur_note_ecart(p_table jsonb, p_ecart integer)
RETURNS numeric
LANGUAGE sql IMMUTABLE SET search_path = ''
AS $f$
  SELECT ((p_table -> least(greatest(p_ecart, 0), pg_catalog.jsonb_array_length(p_table) - 1)) #>> '{}')::numeric;
$f$;

-- Curseur opaque : base64 d'un jsonb.
CREATE FUNCTION private.moteur_curseur_ecrire(p_valeur jsonb)
RETURNS text
LANGUAGE sql IMMUTABLE SET search_path = ''
AS $f$ SELECT pg_catalog.encode(pg_catalog.convert_to(p_valeur::text, 'UTF8'), 'base64'); $f$;

CREATE FUNCTION private.moteur_curseur_lire(p_curseur text)
RETURNS jsonb
LANGUAGE plpgsql STABLE SET search_path = ''
AS $f$
DECLARE v jsonb;
BEGIN
  IF p_curseur IS NULL THEN RETURN NULL; END IF;
  BEGIN
    v := pg_catalog.convert_from(pg_catalog.decode(p_curseur, 'base64'), 'UTF8')::jsonb;
  EXCEPTION WHEN OTHERS THEN
    RAISE EXCEPTION 'MoteurCurseurPerime' USING ERRCODE = 'P0001';
  END;
  IF v ->> 'v' IS DISTINCT FROM private.moteur_version() OR v ->> 'e' IS DISTINCT FROM private.moteur_reglages_empreinte() THEN
    RAISE EXCEPTION 'MoteurCurseurPerime' USING ERRCODE = 'P0001';
  END IF;
  RETURN v;
END;
$f$;

-- La garde des moteurs : la fonction de capacite du socle quand elle existe, sinon la direction active
-- (MOTEURS.md §7.2). Ne rend rien : leve MoteurNonAutorise (42501).
CREATE FUNCTION private.moteur_garde(p_capacite text)
RETURNS void
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
DECLARE v_ok boolean;
BEGIN
  IF pg_catalog.to_regprocedure('private.a_capacite(text)') IS NOT NULL THEN
    EXECUTE 'SELECT private.a_capacite($1)' INTO v_ok USING p_capacite;
  ELSE
    v_ok := coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false);
  END IF;
  IF NOT coalesce(v_ok, false) THEN
    RAISE EXCEPTION 'MoteurNonAutorise' USING ERRCODE = '42501';
  END IF;
END;
$f$;

DO $postflight$
DECLARE
  v_f regprocedure;
  v_role text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.moteur_defauts()', 'private.moteur_version()', 'private.moteur_reglage(text,jsonb)',
    'private.moteur_reglages_empreinte()', 'private.moteur_reglages_valider()', 'private.moteur_lundis()',
    'private.moteur_poids_saisons()', 'private.moteur_minutes_ref(date[],integer,integer,text)',
    'private.moteur_minutes(integer,integer,text)', 'private.moteur_minutes_du_jour(date[],integer,integer,text,text)',
    'private.moteur_fuseau_valide(text)', 'private.moteur_s_plat(integer[],integer[],integer,numeric[])',
    'private.moteur_ressemblance_horaire(jsonb,jsonb)', 'private.moteur_note_ecart(jsonb,integer)',
    'private.moteur_curseur_ecrire(jsonb)', 'private.moteur_curseur_lire(text)', 'private.moteur_garde(text)']::regprocedure[] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_f);
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM agent_ro', v_f);
    END IF;
    FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role'] LOOP
      IF pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
        RAISE EXCEPTION 'GE-MOTEURS : % peut executer %', v_role, v_f;
      END IF;
    END LOOP;
  END LOOP;
  IF (SELECT pg_catalog.count(*) FROM public.app_config WHERE key LIKE 'moteur.%') <> 30 THEN
    RAISE EXCEPTION 'GE-MOTEURS : reglages moteur non semes (attendu 30)';
  END IF;
END
$postflight$;
