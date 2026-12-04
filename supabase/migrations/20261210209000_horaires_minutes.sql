-- HORAIRES-MINUTES (03/12/2026) : un creneau publie se choisit a la minute (21:30), et le voeu de la famille aussi.
-- Demande du directeur (01/12/2026) : "Je veux changer un creneau et choisir 21h 30 mais je ne vois nulle part ou
-- choisir les minutes alors que je l'avais explicitement demande." (docs/current/RESTE-A-FAIRE-2026-12-01.md, section 1, point 8).
--
-- Ce que pose ce fichier (additif) :
--   1. public.offres_horaires.minute_locale smallint NOT NULL DEFAULT 0, CHECK (0, 15, 30, 45) : la minute de debut du
--      creneau publie, dans son fuseau. Lisible par authenticated et agent_ro (comme heure_locale, 0049).
--   2. Surcharges privees, sans valeur par defaut (aucun appel existant ne change de cible) :
--        * private.moteur_minutes_ref(date[],integer,integer,text,integer) : les minutes UTC aux quatre semaines de
--          reference, a l'heure ET a la minute ;
--        * private.moteur_plat(date[],integer[],integer[],text[],integer[]) : un voeu a plat, minutes comprises ;
--        * private.moteur_chez(integer,integer,text,text,integer) : un creneau lu chez la famille, minute comprise ;
--        * private.vitrine_creneaux_minute(jsonb,uuid) : les creneaux d'une carte "creneau publie" portent sa minute.
--   3. public.creer_offre_horaire(text,text,text,smallint[],smallint,smallint,smallint) : le geste de la direction avec la
--      minute (p_minute_locale, puis p_duree_minutes, tous deux sans defaut : l'appel a six arguments garde sa cible).
--      Il appelle la version a six arguments, puis pose la minute.
--   4. Retouches PAR ANCRE (chaque ancre trouvee une seule fois, sinon arret) :
--        * private.moteur_candidats : les minutes d'un creneau publie comptent sa minute (jeton, regle de nuit, horaire) ;
--        * private.moteur_creneaux_chez : un creneau qui porte une minute est lu chez la famille avec elle ;
--        * private.moteur_classer : le voeu simule accepte une minute ; "heure la plus proche" compare en minutes ;
--        * private.vitrine_voeu_valide : la minute du voeu, facultative, au quart d'heure (0, 15, 30, 45) ;
--        * private.vitrine_cartes : la carte d'un creneau publie porte sa minute (source_creneaux) ;
--        * private.vitrine_cellules : l'ecart d'heure au voeu se mesure en minutes ; les cellules restent aux heures
--          entieres declarees par les enseignants (aucune heure inventee) ;
--        * private.of_nombres_profil : un creneau a 21:30 de 60 minutes touche 21 h ET 22 h : un enseignant doit couvrir les
--          deux heures ; le chevauchement avec une classe se mesure a la minute. Sans cle "minute", rien ne change ;
--        * public.choisir_carte_vitrine : la demande prise sur une carte porte la minute de chaque jour chez la famille
--          (demandes_horaires_famille.minutes_locales, posee par CY-S2, 20261210210000 ; NULL si toutes a 0) ; un voeu
--          personnalise a la minute (p_voeu, que l'application n'envoie pas) est refuse (minute_non_prise) plutot que
--          ramene a l'heure ;
--        * public.publier_groupe_depuis_offre : une offre a la minute ne devient pas une classe a l'heure entiere.
--
-- LECTEURS DE L'HEURE D'UN CRENEAU PUBLIE (B1, releve sur main au 03/12/2026)
--   Vivants, appeles par l'application :
--     * private.moteur_candidats (vitrine, apercu de la direction, classes conseillees) : RETOUCHE ici ;
--     * public.choisir_carte_vitrine (via les cartes) : RETOUCHE ici ;
--     * public.publier_groupe_depuis_offre (via public.creer_classe, origine 'offre') : GARDE ici ;
--     * public.compteurs_gestion_eleves (compte seulement), app_private.duree_seance_minutes (duree seulement) : sans objet ;
--     * vue public.v_parcours_onboarding (lit intentions_horaire.heure_affichee, jamais affichee par l'application).
--   Morts, sans appelant (application, fonctions Edge, SQL) au 03/12/2026, LAISSES tels quels (heure entiere) :
--     public.offres_admin(), public.offres_compatibles + public.choisir_offre_horaire,
--     public.regroupements_demandes_horaires_admin, public.rech_d1_rechercher_classes, public.apercu_offre_horaire.
--
-- CE QUI EST FAUX, INCONNU OU NON PROUVE
--   * Une classe ne porte pas de minute (groupes.hour_local, groupe_creneaux.hour_local : heures entieres, zone CL) :
--     public.creer_classe et public.creer_classe_creneaux_admin (CL-SANS-PROF) n'acceptent pas de minute ;
--     public.creer_classe_depuis_demandes (CY) non plus. Une offre a 21:30 ne peut donc pas encore devenir une classe
--     (refus OffreALaMinute, code regle_refusee de public.creer_classe).
--   * DEPEND DE CY-S2 (20261210210000, installee en production le 03/12/2026) : choisir_carte_vitrine ecrit
--     demandes_horaires_famille.minutes_locales. Dans le rejeu sur une base nue, la colonne arrive juste apres ce fichier
--     (210000), avant tout appel ; plpgsql ne resout la colonne qu'a l'execution.
--   * Une demande a la minute n'a pas de cle de regroupement (regle de prudence de CY-S2, cy_vivantes et cy_cle_demande) :
--     "Creer la classe" depuis les demandes la refuse (creneaux_differents) tant que les classes n'ont pas de minute. Son
--     jeton suit la minute (cy_decaler) : la vitrine la compte sur le creneau de 21:30, plus sur la cellule de 21:00.
--   * La regle de prudence de CY-S2 lit la minute CHEZ LA FAMILLE : une famille d'un fuseau a la demi-heure (Inde,
--     UTC+5:30) qui choisit une place a l'heure pleine de Paris a une demande a la minute (30), donc sans cle. Avant, sa
--     demande portait l'heure tronquee (une cle fausse). A trancher dans cy_cle_demande (zone CY) : comparer la minute a
--     Paris plutot que chez la famille.
--   * public.suivi_demandes_horaires_foyer (la frise de la famille) ignore encore la minute (zone CY, liste de CY-S2).
--   * L'index unique offres_horaires_motif_unique (public, langue, fuseau, heure, jours) ne connait pas la minute : deux
--     offres vivantes identiques sauf la minute (21:00 et 21:30, memes jours) sont refusees. Le remplacer demande d'effacer
--     l'index : hors de ce fichier, sur decision du directeur.
--   * Il n'existe pas de geste "modifier un creneau publie" : on le retire, puis on en publie un autre.
--   * private.moteur_part_moments (voeu par moments de la journee, dossier ancien) lit l'heure entiere du creneau.
--   * public.contre_proposer accepte une minute depuis CY-S2 ; sa feuille (feuille_contre_proposer.dart, ecrans CY)
--     n'envoie encore qu'une heure entiere.
-- FICHIER SANS EFFACEMENT (compte : 0). Sans BEGIN ni COMMIT de premier niveau. Aucun caractere non ASCII dans le code
-- executable.

DO $preflight$
DECLARE
  v_attendu text;
BEGIN
  FOREACH v_attendu IN ARRAY ARRAY[
    'private.moteur_minutes_ref(date[],integer,integer,text)',
    'private.moteur_plat(date[],integer[],integer[],text[])',
    'private.moteur_chez(integer,integer,text,text)',
    'private.moteur_minutes_du_jour(date[],integer,integer,text,text)',
    'private.moteur_lundis()',
    'private.jour_academie()',
    'private.moteur_candidats(boolean)',
    'private.moteur_creneaux_chez(jsonb,text)',
    'private.moteur_classer(uuid,uuid,text,jsonb)',
    'private.vitrine_voeu_valide(jsonb)',
    'private.vitrine_cartes(uuid,text,jsonb)',
    'private.vitrine_cellules(uuid,text,jsonb)',
    'private.of_nombres_profil(text,text,jsonb)',
    'private.cy_demandes_par_jeton(text,text,text,text,uuid)',
    'public.choisir_carte_vitrine(uuid,text,text,uuid,jsonb)',
    'public.publier_groupe_depuis_offre(uuid,uuid,text,uuid[])',
    'public.creer_offre_horaire(text,text,text,smallint[],smallint,smallint)',
    'public.log_sensitive_access(text,text,text,jsonb)'
  ] LOOP
    IF pg_catalog.to_regprocedure(v_attendu) IS NULL THEN
      RAISE EXCEPTION 'HORAIRES-MINUTES : % est absente', v_attendu;
    END IF;
  END LOOP;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_attribute a
              WHERE a.attrelid = 'public.offres_horaires'::pg_catalog.regclass AND a.attname = 'minute_locale'
                AND NOT a.attisdropped)
     OR pg_catalog.to_regprocedure('public.creer_offre_horaire(text,text,text,smallint[],smallint,smallint,smallint)') IS NOT NULL THEN
    RAISE EXCEPTION 'HORAIRES-MINUTES : deja installe';
  END IF;
END
$preflight$;

-- Les empreintes md5 du prosrc des fonctions retouchees : avant (etat de main au 03/12/2026) et apres. Si l'avant differe
-- (une autre migration a deja retouche la fonction), les ancres decident seules et l'apres n'est pas exige.
CREATE TEMP TABLE hm_empreintes (
  f pg_catalog.regprocedure PRIMARY KEY,
  avant text NOT NULL,
  apres text NOT NULL,
  vu text
);
INSERT INTO hm_empreintes (f, avant, apres) VALUES
  ('private.moteur_candidats(boolean)', '76da45f0f01ef07e73db00bce6807a38', '856caf6793c150a8e7ccfe51c3564900'),
  ('private.moteur_creneaux_chez(jsonb,text)', '810ed27353b0ac4af54ea24141bcbc12', '8bee76fce0e26ac8a2d29c6cfe7b2912'),
  ('private.moteur_classer(uuid,uuid,text,jsonb)', 'e65b1422465293a47d6d274bac8147c5', '7ca407262406d438db45d685d0ec992f'),
  ('private.vitrine_voeu_valide(jsonb)', '09dbde1abe4e02f217df693482f25a30', '78e4ccee7b190b60b704269ee7407206'),
  ('private.vitrine_cartes(uuid,text,jsonb)', '59e9ac984a7239a09d2298c356cbc13a', 'b1250c1bbdbed75b1d8535f53c2af835'),
  ('private.vitrine_cellules(uuid,text,jsonb)', '5cbb11bb1cd6ce4de068c6c6c17f20f6', '8b878e5ed0a93795b61bfbf175f5a092'),
  ('private.of_nombres_profil(text,text,jsonb)', '6a487fab31f8b03db03402683229a4e5', 'e38dbec17eda871af8f1109cafc3ebe2'),
  ('public.choisir_carte_vitrine(uuid,text,text,uuid,jsonb)', 'e25752bbbf0728380f5962476bc6f522', '9b60e2f82814748f89f9a38e0f77d3c6'),
  ('public.publier_groupe_depuis_offre(uuid,uuid,text,uuid[])', '13d86dc20ca1c9c5982a97fc5c08d2ef', '0205a1f7042402bc4aab515892075af4');
UPDATE hm_empreintes e SET vu = pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = e.f;

DO $avant$
DECLARE
  r record;
BEGIN
  FOR r IN SELECT e.f, e.avant, e.vu FROM hm_empreintes e WHERE e.vu IS DISTINCT FROM e.avant LOOP
    RAISE NOTICE 'HORAIRES-MINUTES : % a deja ete retouchee (md5 prosrc % au lieu de %) ; les ancres decident',
      r.f, r.vu, r.avant;
  END LOOP;
END
$avant$;

-- Retouche par ancre : une ancre trouvee exactement une fois, sinon la migration s'arrete.
CREATE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
                 / pg_catalog.length(p_avant);
BEGIN
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'HORAIRES-MINUTES : ancre % trouvee % fois (une attendue)', p_nom, v_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

CREATE FUNCTION pg_temp.empreinte(p_f pg_catalog.regprocedure)
RETURNS void
LANGUAGE plpgsql
AS $f$
DECLARE
  v_com text := coalesce(pg_catalog.obj_description(p_f, 'pg_proc'), '');
BEGIN
  IF v_com LIKE '%md5_functiondef=%' THEN
    v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p_f)));
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', p_f, v_com);
  END IF;
END;
$f$;

-- ---------------------------------------------------------------------------
-- 1. La minute d'un creneau publie
-- ---------------------------------------------------------------------------
ALTER TABLE public.offres_horaires
  ADD COLUMN minute_locale smallint NOT NULL DEFAULT 0
  CONSTRAINT offres_horaires_minute_locale_check CHECK (minute_locale IN (0, 15, 30, 45));

COMMENT ON COLUMN public.offres_horaires.minute_locale IS
  'HORAIRES-MINUTES (03/12/2026) : la minute de debut du creneau publie dans son fuseau (0, 15, 30 ou 45) ; heure_locale garde l''heure.';

DO $colonne$
DECLARE
  v_role text;
BEGIN
  FOREACH v_role IN ARRAY ARRAY['authenticated', 'agent_ro'] LOOP
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
      EXECUTE pg_catalog.format('GRANT SELECT (minute_locale) ON public.offres_horaires TO %I', v_role);
    END IF;
  END LOOP;
END
$colonne$;

-- ---------------------------------------------------------------------------
-- 2. Surcharges privees a la minute
-- ---------------------------------------------------------------------------
CREATE FUNCTION private.moteur_minutes_ref(p_lundis date[], p_jour integer, p_heure integer, p_fuseau text, p_minute integer)
RETURNS integer[]
LANGUAGE sql
STABLE
SET search_path = ''
AS $function$
  SELECT pg_catalog.array_agg(
           (extract(isodow FROM x.u)::integer - 1) * 1440
           + extract(hour FROM x.u)::integer * 60
           + extract(minute FROM x.u)::integer ORDER BY l.o)
    FROM pg_catalog.unnest(p_lundis) WITH ORDINALITY l(d, o)
    CROSS JOIN LATERAL (
      SELECT (((l.d + (p_jour - 1)) + pg_catalog.make_interval(hours => p_heure, mins => coalesce(p_minute, 0)))
              AT TIME ZONE p_fuseau) AT TIME ZONE 'UTC' AS u
    ) x;
$function$;

CREATE FUNCTION private.moteur_plat(p_lundis date[], p_jours integer[], p_heures integer[], p_fuseaux text[], p_minutes integer[])
RETURNS integer[]
LANGUAGE sql
STABLE
SET search_path = ''
AS $function$
  SELECT coalesce(pg_catalog.array_agg(w.m ORDER BY k.o, w.o), '{}'::integer[])
    FROM ROWS FROM (pg_catalog.unnest(p_jours), pg_catalog.unnest(p_heures), pg_catalog.unnest(p_fuseaux),
                    pg_catalog.unnest(p_minutes)) WITH ORDINALITY k(j, h, f, mi, o)
    CROSS JOIN LATERAL pg_catalog.unnest(private.moteur_minutes_ref(p_lundis, k.j, k.h, k.f, coalesce(k.mi, 0)))
               WITH ORDINALITY w(m, o);
$function$;

CREATE FUNCTION private.moteur_chez(p_jour integer, p_heure integer, p_src text, p_dst text, p_minute integer)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  WITH x AS (
    SELECT ((pg_catalog.date_trunc('week', private.jour_academie()::timestamp)::date + (p_jour - 1))
            + pg_catalog.make_interval(hours => p_heure, mins => coalesce(p_minute, 0))) AT TIME ZONE p_src AT TIME ZONE p_dst AS l
  ), m AS (
    SELECT pg_catalog.array_agg(extract(hour FROM y.l)::integer * 60 + extract(minute FROM y.l)::integer ORDER BY l.o) AS a
      FROM pg_catalog.unnest(private.moteur_lundis()) WITH ORDINALITY l(d, o)
      CROSS JOIN LATERAL (
        SELECT ((((l.d + (p_jour - 1)) + pg_catalog.make_interval(hours => p_heure, mins => coalesce(p_minute, 0)))
                 AT TIME ZONE p_src) AT TIME ZONE p_dst) AS l
      ) y
  )
  SELECT pg_catalog.jsonb_build_object(
           'jour', extract(isodow FROM x.l)::integer, 'heure', extract(hour FROM x.l)::integer,
           'minute', extract(minute FROM x.l)::integer,
           'varie_selon_saison', (SELECT pg_catalog.min(v) <> pg_catalog.max(v) FROM pg_catalog.unnest(m.a) v))
    FROM x CROSS JOIN m WHERE p_dst IS NOT NULL;
$function$;

-- Les creneaux d'une carte "creneau publie" portent la minute de l'offre (aucune cle ajoutee a la minute 0 : une carte
-- d'aujourd'hui reste identique a l'octet pres).
CREATE FUNCTION private.vitrine_creneaux_minute(p_creneaux jsonb, p_offre uuid)
RETURNS jsonb
LANGUAGE sql
STABLE
SET search_path = ''
AS $function$
  SELECT CASE
    WHEN p_offre IS NULL OR pg_catalog.jsonb_typeof(p_creneaux) IS DISTINCT FROM 'array' THEN p_creneaux
    ELSE coalesce((
      SELECT CASE WHEN o.minute_locale = 0 THEN p_creneaux
                  ELSE (SELECT coalesce(pg_catalog.jsonb_agg(c.x || pg_catalog.jsonb_build_object('minute', o.minute_locale::integer)
                                                             ORDER BY c.i), '[]'::jsonb)
                          FROM pg_catalog.jsonb_array_elements(p_creneaux) WITH ORDINALITY c(x, i)) END
        FROM public.offres_horaires o WHERE o.id = p_offre), p_creneaux)
  END;
$function$;

-- ---------------------------------------------------------------------------
-- 3. Le geste de la direction, a la minute
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.creer_offre_horaire(
  p_type_public text,
  p_langue_code text,
  p_fuseau_iana text,
  p_jours smallint[],
  p_heure_locale smallint,
  p_minute_locale smallint,
  p_duree_minutes smallint
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_id uuid;
BEGIN
  IF p_minute_locale IS NULL OR p_minute_locale NOT IN (0, 15, 30, 45) THEN
    RAISE EXCEPTION 'minute invalide : 0, 15, 30 ou 45 attendue' USING ERRCODE = '22023';
  END IF;
  -- La version a six arguments garde toutes les portes (direction, public, fuseau, jours, duree) et le journal.
  v_id := public.creer_offre_horaire(p_type_public, p_langue_code, p_fuseau_iana, p_jours, p_heure_locale, p_duree_minutes);
  IF p_minute_locale <> 0 THEN
    UPDATE public.offres_horaires SET minute_locale = p_minute_locale WHERE id = v_id;
    PERFORM public.log_sensitive_access('offre_horaire_minute', 'offres_horaires', v_id::text,
              pg_catalog.jsonb_build_object('minute', p_minute_locale));
  END IF;
  RETURN v_id;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 4. Retouches par ancre
-- ---------------------------------------------------------------------------
DO $candidats$
DECLARE
  v_f pg_catalog.regprocedure := 'private.moteur_candidats(boolean)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    $a$private.moteur_minutes_ref(v_l, u.j, u.h, o.fuseau_iana)$a$,
    $a$private.moteur_minutes_ref(v_l, u.j, u.h, o.fuseau_iana, o.minute_locale::integer)$a$,
    'candidats:minutes');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$candidats$;

DO $chez$
DECLARE
  v_f pg_catalog.regprocedure := 'private.moteur_creneaux_chez(jsonb,text)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    $a$private.moteur_chez((c.x ->> 'jour')::integer, (c.x ->> 'heure')::integer, c.x ->> 'fuseau', p_dst)$a$,
    $a$CASE WHEN c.x ? 'minute'
                         THEN private.moteur_chez((c.x ->> 'jour')::integer, (c.x ->> 'heure')::integer, c.x ->> 'fuseau', p_dst,
                                CASE WHEN (c.x ->> 'minute') ~ '^[0-5]?[0-9]$' THEN (c.x ->> 'minute')::integer ELSE 0 END)
                         ELSE private.moteur_chez((c.x ->> 'jour')::integer, (c.x ->> 'heure')::integer, c.x ->> 'fuseau', p_dst) END$a$,
    'chez:minute');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$chez$;

DO $classer$
DECLARE
  v_f pg_catalog.regprocedure := 'private.moteur_classer(uuid,uuid,text,jsonb)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
$a$    SELECT private.moteur_plat(private.moteur_lundis(),
             pg_catalog.array_agg((x ->> 'jour')::integer ORDER BY (x ->> 'jour')::integer, (x ->> 'heure')::integer),
             pg_catalog.array_agg((x ->> 'heure')::integer ORDER BY (x ->> 'jour')::integer, (x ->> 'heure')::integer),
             pg_catalog.array_agg(coalesce(p_options -> 'voeu' ->> 'fuseau', v_s.fuseau, 'UTC') ORDER BY (x ->> 'jour')::integer, (x ->> 'heure')::integer)),
           pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', (x ->> 'jour')::integer, 'heure', (x ->> 'heure')::integer)
                                ORDER BY (x ->> 'jour')::integer, (x ->> 'heure')::integer)
      INTO v_voeu_m, v_voeu_cren
      FROM pg_catalog.jsonb_array_elements(p_options -> 'voeu' -> 'creneaux') x;
$a$,
$a$    -- HORAIRES-MINUTES (03/12/2026) : la minute du voeu (facultative) compte ; "heure la plus proche" compare en minutes.
    SELECT private.moteur_plat(private.moteur_lundis(),
             pg_catalog.array_agg((x ->> 'jour')::integer ORDER BY (x ->> 'jour')::integer, (x ->> 'heure')::integer, y.mi),
             pg_catalog.array_agg((x ->> 'heure')::integer ORDER BY (x ->> 'jour')::integer, (x ->> 'heure')::integer, y.mi),
             pg_catalog.array_agg(coalesce(p_options -> 'voeu' ->> 'fuseau', v_s.fuseau, 'UTC') ORDER BY (x ->> 'jour')::integer, (x ->> 'heure')::integer, y.mi),
             pg_catalog.array_agg(y.mi ORDER BY (x ->> 'jour')::integer, (x ->> 'heure')::integer, y.mi)),
           pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', (x ->> 'jour')::integer, 'heure', (x ->> 'heure')::integer)
                                || CASE WHEN y.mi <> 0 THEN pg_catalog.jsonb_build_object('minute', y.mi) ELSE '{}'::jsonb END
                                ORDER BY (x ->> 'jour')::integer, (x ->> 'heure')::integer, y.mi)
      INTO v_voeu_m, v_voeu_cren
      FROM pg_catalog.jsonb_array_elements(p_options -> 'voeu' -> 'creneaux') x
      CROSS JOIN LATERAL (SELECT CASE WHEN (x ->> 'minute') ~ '^[0-5]?[0-9]$' THEN (x ->> 'minute')::integer ELSE 0 END AS mi) y;
$a$,
    'classer:voeu');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$classer$;

DO $voeu$
DECLARE
  v_f pg_catalog.regprocedure := 'private.vitrine_voeu_valide(jsonb)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    $a$OR pg_catalog.jsonb_typeof(v_c -> 'heure') IS DISTINCT FROM 'number' OR (v_c ->> 'heure') !~ '^([0-9]|1[0-9]|2[0-3])$' THEN$a$,
    $a$OR pg_catalog.jsonb_typeof(v_c -> 'heure') IS DISTINCT FROM 'number' OR (v_c ->> 'heure') !~ '^([0-9]|1[0-9]|2[0-3])$'
       -- HORAIRES-MINUTES (03/12/2026) : la minute, facultative, au quart d'heure.
       OR (v_c ? 'minute' AND (pg_catalog.jsonb_typeof(v_c -> 'minute') IS DISTINCT FROM 'number'
                               OR (v_c ->> 'minute') !~ '^(0|15|30|45)$')) THEN$a$,
    'voeu:controle');
  v_def := pg_temp.remplacer(v_def,
$a$           (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', (x ->> 'jour')::integer, 'heure', (x ->> 'heure')::integer)
                                        ORDER BY (x ->> 'jour')::integer, (x ->> 'heure')::integer)
              FROM pg_catalog.jsonb_array_elements(p_voeu -> 'creneaux') x))$a$,
$a$           (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', (x ->> 'jour')::integer, 'heure', (x ->> 'heure')::integer)
                                        || CASE WHEN coalesce((x ->> 'minute')::integer, 0) <> 0
                                                THEN pg_catalog.jsonb_build_object('minute', (x ->> 'minute')::integer)
                                                ELSE '{}'::jsonb END
                                        ORDER BY (x ->> 'jour')::integer, (x ->> 'heure')::integer, coalesce((x ->> 'minute')::integer, 0))
              FROM pg_catalog.jsonb_array_elements(p_voeu -> 'creneaux') x))$a$,
    'voeu:sortie');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$voeu$;

DO $cartes$
DECLARE
  v_f pg_catalog.regprocedure := 'private.vitrine_cartes(uuid,text,jsonb)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    $a$'source_creneaux', r.x -> 'classe' -> 'creneaux',$a$,
    $a$'source_creneaux', private.vitrine_creneaux_minute(r.x -> 'classe' -> 'creneaux',
                                                                 CASE WHEN r.sorte = 'creneau' THEN (r.x ->> '_offre')::uuid END),$a$,
    'cartes:minute');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$cartes$;

DO $cellules$
DECLARE
  v_f pg_catalog.regprocedure := 'private.vitrine_cellules(uuid,text,jsonb)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  -- Le voeu chez la famille : v_vh porte des minutes du jour (heure * 60 + minute), plus des heures.
  v_def := pg_temp.remplacer(v_def,
    $a$pg_catalog.array_agg(DISTINCT extract(hour FROM z.l)::integer)$a$,
    $a$pg_catalog.array_agg(DISTINCT extract(hour FROM z.l)::integer * 60 + extract(minute FROM z.l)::integer)$a$,
    'cellules:vh');
  v_def := pg_temp.remplacer(v_def,
    $a$pg_catalog.make_interval(hours => (c.x ->> 'heure')::integer))$a$,
    $a$pg_catalog.make_interval(hours => (c.x ->> 'heure')::integer,
                                                   mins => CASE WHEN (c.x ->> 'minute') ~ '^[0-5]?[0-9]$' THEN (c.x ->> 'minute')::integer ELSE 0 END))$a$,
    'cellules:voeu_local');
  v_def := pg_temp.remplacer(v_def,
    $a$pg_catalog.array_agg(v_vfz ORDER BY c.o))$a$,
    $a$pg_catalog.array_agg(v_vfz ORDER BY c.o),
                               pg_catalog.array_agg(CASE WHEN (c.x ->> 'minute') ~ '^[0-5]?[0-9]$' THEN (c.x ->> 'minute')::integer ELSE 0 END
                                                    ORDER BY c.o))$a$,
    'cellules:voeu_plat');
  v_def := pg_temp.remplacer(v_def,
    $a$coalesce((SELECT pg_catalog.min(pg_catalog.abs(c.h - x)) FROM pg_catalog.unnest(v_vh) x), 0) AS ecart$a$,
    $a$coalesce((SELECT pg_catalog.min(pg_catalog.abs(c.h * 60 - x)) FROM pg_catalog.unnest(v_vh) x), 0) AS ecart$a$,
    'cellules:ecart');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$cellules$;

DO $nombres$
DECLARE
  v_f pg_catalog.regprocedure := 'private.of_nombres_profil(text,text,jsonb)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  -- La minute de debut (cle "minute" d'un creneau publie ; absente ailleurs : 0, rien ne change).
  v_def := pg_temp.remplacer(v_def,
$a$           coalesce((z.x ->> 'duree')::integer, 60) AS duree
      FROM cartes c
$a$,
$a$           coalesce((z.x ->> 'duree')::integer, 60) AS duree,
           CASE WHEN (z.x ->> 'minute') ~ '^[0-5]?[0-9]$' THEN (z.x ->> 'minute')::integer ELSE 0 END AS mi
      FROM cartes c
$a$,
    'nombres:mi');
  -- Une seance de 60 minutes a 21:30 touche 21 h et 22 h.
  v_def := pg_temp.remplacer(v_def,
    $a$pg_catalog.generate_series(0, (greatest(coalesce((z.x ->> 'duree')::integer, 60), 1) - 1) / 60) k(k)$a$,
    $a$pg_catalog.generate_series(0, (greatest(coalesce((z.x ->> 'duree')::integer, 60), 1) - 1
                                                 + CASE WHEN (z.x ->> 'minute') ~ '^[0-5]?[0-9]$' THEN (z.x ->> 'minute')::integer ELSE 0 END)
                                                / 60) k(k)$a$,
    'nombres:heures');
  -- Un recrute couvre les heures des 60 premieres minutes (21 h ET 22 h pour 21:30).
  v_def := pg_temp.remplacer(v_def,
    $a$pg_catalog.count(*) FILTER (WHERE s.k = 0)::integer AS n_debut$a$,
    $a$pg_catalog.count(*) FILTER (WHERE s.k = 0 OR (s.k = 1 AND s.mi > 0))::integer AS n_debut$a$,
    'nombres:n_debut');
  v_def := pg_temp.remplacer(v_def,
    $a$     WHERE p.kind = 'cand' OR s.k = 0
$a$,
    $a$     WHERE p.kind = 'cand' OR s.k = 0 OR (s.k = 1 AND s.mi > 0)
$a$,
    'nombres:recrutes');
  -- Le chevauchement avec une classe se mesure depuis la vraie minute de debut.
  v_def := pg_temp.remplacer(v_def,
$a$                    WHERE ((s.mins[r] - o.mins[r]) % 10080 + 10080) % 10080 < o.d
                       OR ((o.mins[r] - s.mins[r]) % 10080 + 10080) % 10080 < s.duree)$a$,
$a$                    WHERE (((s.mins[r] + s.mi) - o.mins[r]) % 10080 + 10080) % 10080 < o.d
                       OR ((o.mins[r] - (s.mins[r] + s.mi)) % 10080 + 10080) % 10080 < s.duree)$a$,
    'nombres:occupe');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$nombres$;

DO $choisir$
DECLARE
  v_f pg_catalog.regprocedure := 'public.choisir_carte_vitrine(uuid,text,text,uuid,jsonb)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
$a$      RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, 'creneau_manquant', p_carte);
    END IF;
$a$,
$a$      RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, 'creneau_manquant', p_carte);
    END IF;
    -- HORAIRES-MINUTES (03/12/2026) : une demande ne porte que des heures ; un voeu a la minute n'est jamais ramene a
    -- l'heure entiere en silence.
    IF EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(v_voeu -> 'creneaux') x
                WHERE coalesce((x ->> 'minute')::integer, 0) <> 0) THEN
      RETURN private.vitrine_refuser(v_acteur, p_eleve_id, v_foyer, 'minute_non_prise', p_carte);
    END IF;
$a$,
    'choisir:personnalise');
  v_def := pg_temp.remplacer(v_def,
    $a$FROM (SELECT public.instant_creneau((c ->> 'jour')::integer, (c ->> 'heure')::integer, c ->> 'fuseau') AT TIME ZONE v_fz AS l$a$,
    $a$FROM (SELECT (public.instant_creneau((c ->> 'jour')::integer, (c ->> 'heure')::integer, c ->> 'fuseau')
                              + pg_catalog.make_interval(mins => CASE WHEN (c ->> 'minute') ~ '^[0-5]?[0-9]$'
                                                                      THEN (c ->> 'minute')::integer ELSE 0 END))
                             AT TIME ZONE v_fz AS l$a$,
    'choisir:minute');
  -- CY-S2 (#803, installee) a pose demandes_horaires_famille.minutes_locales : la demande prise sur une carte porte la
  -- minute de chaque jour chez la famille (NULL si toutes a 0). Une demande a la minute n'a pas de cle de regroupement
  -- (CY-S2) : elle ne devient jamais une classe a l'heure entiere ; son jeton (cy_vivantes, cy_decaler) est celui de la
  -- carte, la vitrine la compte donc sur le bon creneau.
  v_def := pg_temp.remplacer(v_def,
    E'  v_jours smallint[]; v_heures smallint[];\n',
    E'  v_jours smallint[]; v_heures smallint[]; v_minutes smallint[];\n',
    'choisir:declarer');
  v_def := pg_temp.remplacer(v_def,
$a$    SELECT pg_catalog.array_agg(q.jour::smallint ORDER BY q.jour), pg_catalog.array_agg(q.heure::smallint ORDER BY q.jour)
      INTO v_jours, v_heures
      FROM (SELECT DISTINCT ON (z.jour) z.jour, z.heure FROM (
              SELECT extract(isodow FROM z0.l)::integer AS jour, extract(hour FROM z0.l)::integer AS heure
$a$,
$a$    SELECT pg_catalog.array_agg(q.jour::smallint ORDER BY q.jour), pg_catalog.array_agg(q.heure::smallint ORDER BY q.jour),
           pg_catalog.array_agg(q.minute::smallint ORDER BY q.jour)
      INTO v_jours, v_heures, v_minutes
      FROM (SELECT DISTINCT ON (z.jour) z.jour, z.heure, z.minute FROM (
              SELECT extract(isodow FROM z0.l)::integer AS jour, extract(hour FROM z0.l)::integer AS heure,
                     extract(minute FROM z0.l)::integer AS minute
$a$,
    'choisir:minutes-carte');
  v_def := pg_temp.remplacer(v_def,
$a$             ORDER BY z.jour, z.heure) q;
$a$,
$a$             ORDER BY z.jour, z.heure, z.minute) q;
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.unnest(v_minutes) x WHERE x <> 0) THEN
      v_minutes := NULL;
    END IF;
$a$,
    'choisir:minutes-nulles');
  v_def := pg_temp.remplacer(v_def,
    $a$AND v_d.jours = v_jours AND v_d.heures_locales = v_heures$a$,
    $a$AND v_d.jours = v_jours AND v_d.heures_locales = v_heures
           AND v_d.minutes_locales IS NOT DISTINCT FROM v_minutes$a$,
    'choisir:deja-fait');
  v_def := pg_temp.remplacer(v_def,
$a$    (eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales, source, offre_id, groupe_souhaite_id)
  VALUES
    (p_eleve_id, v_type, v_langue, v_fz, v_jours, v_heures, v_source, v_offre, v_groupe)
$a$,
$a$    (eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales, minutes_locales, source, offre_id,
     groupe_souhaite_id)
  VALUES
    (p_eleve_id, v_type, v_langue, v_fz, v_jours, v_heures, v_minutes, v_source, v_offre, v_groupe)
$a$,
    'choisir:inserer');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$choisir$;

DO $groupe$
DECLARE
  v_f pg_catalog.regprocedure := 'public.publier_groupe_depuis_offre(uuid,uuid,text,uuid[])'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
$a$    raise exception 'offre introuvable ou non publiee';
  end if;
$a$,
$a$    raise exception 'offre introuvable ou non publiee';
  end if;
  -- HORAIRES-MINUTES (03/12/2026) : une classe ne porte pas encore de minute (groupes.hour_local) ; une offre a 21:30 ne
  -- devient jamais une classe a 21:00.
  if v_offre.minute_locale <> 0 then
    raise exception 'OffreALaMinute : une classe ne porte pas encore de minute';
  end if;
$a$,
    'groupe:minute');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$groupe$;

-- ---------------------------------------------------------------------------
-- 5. Droits, proprietaire et commentaires des fonctions nouvelles
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.moteur_minutes_ref(date[],integer,integer,text,integer)'::pg_catalog.regprocedure,
    'private.moteur_plat(date[],integer[],integer[],text[],integer[])'::pg_catalog.regprocedure,
    'private.moteur_chez(integer,integer,text,text,integer)'::pg_catalog.regprocedure,
    'private.vitrine_creneaux_minute(jsonb,uuid)'::pg_catalog.regprocedure
  ] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
    FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
      END IF;
    END LOOP;
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f,
      'HORAIRES-MINUTES: guard_type=PRIVATE_HELPER; owner=postgres; search_path=""; aucun droit pour les roles de l''API; date=2026-12-03.');
  END LOOP;

  v_f := 'public.creer_offre_horaire(text,text,text,smallint[],smallint,smallint,smallint)'::pg_catalog.regprocedure;
  EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
  EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
  FOREACH v_role IN ARRAY ARRAY['anon', 'agent_ro'] LOOP
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
    END IF;
  END LOOP;
  FOREACH v_role IN ARRAY ARRAY['authenticated', 'service_role'] LOOP
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
      EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO %I', v_f, v_role);
    END IF;
  END LOOP;
END
$droits$;

COMMENT ON FUNCTION public.creer_offre_horaire(text,text,text,smallint[],smallint,smallint,smallint) IS
  'HORAIRES-MINUTES: guard_type=ROLE:admin (porte de la version a six arguments, appelee); owner=postgres; search_path=""; date=2026-12-03. Cree un creneau a la minute (0, 15, 30, 45) ; p_minute_locale et p_duree_minutes sans defaut.';

DO $postflight$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
  r record;
  v_l date[] := ARRAY['2026-01-05', '2026-04-06', '2026-07-06', '2026-10-05']::date[];
BEGIN
  -- La colonne, sa regle, son droit de lecture.
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.offres_horaires'::pg_catalog.regclass
                    AND c.conname = 'offres_horaires_minute_locale_check') THEN
    RAISE EXCEPTION 'HORAIRES-MINUTES : la regle de la minute est absente';
  END IF;
  IF NOT pg_catalog.has_column_privilege('authenticated', 'public.offres_horaires', 'minute_locale', 'SELECT')
     OR (EXISTS (SELECT 1 FROM pg_catalog.pg_roles x WHERE x.rolname = 'anon')
         AND pg_catalog.has_column_privilege('anon', 'public.offres_horaires', 'minute_locale', 'SELECT')) THEN
    RAISE EXCEPTION 'HORAIRES-MINUTES : droit de lecture de minute_locale faux';
  END IF;
  -- Les aides privees : aucun role de l'API.
  FOREACH v_f IN ARRAY ARRAY[
    'private.moteur_minutes_ref(date[],integer,integer,text,integer)'::pg_catalog.regprocedure,
    'private.moteur_plat(date[],integer[],integer[],text[],integer[])'::pg_catalog.regprocedure,
    'private.moteur_chez(integer,integer,text,text,integer)'::pg_catalog.regprocedure,
    'private.vitrine_creneaux_minute(jsonb,uuid)'::pg_catalog.regprocedure
  ] LOOP
    FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles x WHERE x.rolname = v_role)
         AND pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
        RAISE EXCEPTION 'HORAIRES-MINUTES : % peut executer %', v_role, v_f;
      END IF;
    END LOOP;
  END LOOP;
  v_f := 'public.creer_offre_horaire(text,text,text,smallint[],smallint,smallint,smallint)'::pg_catalog.regprocedure;
  IF (EXISTS (SELECT 1 FROM pg_catalog.pg_roles x WHERE x.rolname = 'anon')
      AND pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE'))
     OR NOT pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE')
     OR NOT coalesce((SELECT p.proconfig @> ARRAY['search_path=""'] FROM pg_catalog.pg_proc p WHERE p.oid = v_f), false) THEN
    RAISE EXCEPTION 'HORAIRES-MINUTES : droits de % faux', v_f;
  END IF;
  -- La surcharge a la minute 0 rend exactement la version a l'heure ; a la minute 30, trente minutes de plus.
  IF private.moteur_minutes_ref(v_l, 3, 21, 'Europe/Paris', 0) IS DISTINCT FROM private.moteur_minutes_ref(v_l, 3, 21, 'Europe/Paris')
     OR private.moteur_minutes_ref(v_l, 3, 21, 'Europe/Paris', 30)
        IS DISTINCT FROM ARRAY(SELECT x + 30 FROM pg_catalog.unnest(private.moteur_minutes_ref(v_l, 3, 21, 'Europe/Paris')) x) THEN
    RAISE EXCEPTION 'HORAIRES-MINUTES : private.moteur_minutes_ref a la minute est fausse';
  END IF;
  -- Les ancres ont pris.
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.moteur_candidats(boolean)'::pg_catalog.regprocedure),
                       'o.minute_locale::integer') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.vitrine_cartes(uuid,text,jsonb)'::pg_catalog.regprocedure),
                          'vitrine_creneaux_minute') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.of_nombres_profil(text,text,jsonb)'::pg_catalog.regprocedure),
                          's.mins[r] + s.mi') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.publier_groupe_depuis_offre(uuid,uuid,text,uuid[])'::pg_catalog.regprocedure),
                          'OffreALaMinute') = 0 THEN
    RAISE EXCEPTION 'HORAIRES-MINUTES : une retouche par ancre n''a pas pris';
  END IF;
  -- Les empreintes apres : exigees quand l'avant etait celui de main.
  FOR r IN SELECT e.f, e.avant, e.apres, e.vu, pg_catalog.md5(p.prosrc) AS maintenant
             FROM hm_empreintes e JOIN pg_catalog.pg_proc p ON p.oid = e.f LOOP
    IF r.vu = r.avant AND r.maintenant <> r.apres THEN
      RAISE EXCEPTION 'HORAIRES-MINUTES : % md5 prosrc % au lieu de %', r.f, r.maintenant, r.apres;
    END IF;
    RAISE NOTICE 'HORAIRES-MINUTES : % md5 prosrc apres = %', r.f, r.maintenant;
  END LOOP;
END
$postflight$;
