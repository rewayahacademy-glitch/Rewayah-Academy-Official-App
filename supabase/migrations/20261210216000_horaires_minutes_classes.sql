-- HORAIRES-MINUTES, suite (zone CL, 04/12/2026) : une classe se cree a une heure avec minutes (18:30), et les demandes a
-- la minute se regroupent entre elles.
-- Demande du directeur (01/12/2026) : "Je veux changer un creneau et choisir 21h 30 mais je ne vois nulle part ou choisir
-- les minutes alors que je l'avais explicitement demande." #820 a pose la minute des creneaux publies et des demandes ;
-- ce fichier la pose sur les classes (docs/current/RESTE-A-FAIRE-2026-12-01.md, "une classe ne porte pas de minute").
--
-- Ce que pose ce fichier (additif, rejouable) :
--   1. public.groupes.minute_local et public.groupe_creneaux.minute_local : smallint NOT NULL DEFAULT 0, CHECK (0, 15, 30,
--      45). Ajout de colonne a valeur par defaut constante : aucune ligne n'est reecrite, toute classe existante reste a
--      l'heure pleine (minute 0, le sens d'avant). Lisibles comme hour_local (droits de table deja en place).
--   2. Trois aides privees, sans droit pour authenticated ni anon :
--        * private.hmc_instant : l'instant d'un creneau a l'heure ET a la minute (meme calcul que
--          public.instant_creneau_reference, la minute en plus ; a la minute 0, le meme instant) ;
--        * private.hmc_minute : la minute d'un creneau de classe (jour, heure), 0 sinon ;
--        * private.hmc_creneaux_classe : ajoute "minute" aux creneaux JSON d'une carte de classe quand elle n'est pas 0.
--   3. Retouches PAR ANCRE (une ancre trouvee une seule fois, sinon arret ; deja posee, elle est sautee : rejouable) :
--        * public.creer_classe_creneaux_admin : chaque creneau accepte "minute" (0, 15, 30 ou 45 ; absente = 0 ; autre
--          valeur : CreneauxInvalides) ; la classe et ses creneaux la portent ;
--        * public.groupe_creneau_ancre : le creneau d'ancrage recoit la minute de la classe ;
--        * public.creer_classe_depuis_demandes : la classe creee depuis des demandes porte leur minute (avec ou sans
--          enseignant) ;
--        * public.materialiser_seances_groupe, public.seance_a_rejoindre, public.horloge_classe : la seance commence a
--          l'heure ET a la minute du creneau (18:30), jamais a l'heure pleine ;
--        * app_private.verifier_horaire_contre_seances_planifiees : le controle contre les seances deja posees de
--          l'enseignant mesure le creneau a la minute ;
--        * private.cl_creneaux_de (liste des classes, lister_classes) et public.classes_attente_enseignant_foyer (accueil
--          de la famille, "Classe confirmee, enseignant a venir") : chaque creneau dit sa minute ;
--        * private.rch_seances_mois : les dates du mois d'une classe a la minute ;
--        * private.moteur_classes : les minutes de reference (jeton) d'une classe comptent sa minute ;
--          private.moteur_classer : la carte d'une classe porte la minute de ses creneaux (lue chez la famille par
--          private.moteur_creneaux_chez, deja pret depuis #820) ;
--        * private.cy_vivantes et private.cy_cle_demande : une demande a la minute a enfin une cle de regroupement. La cle
--          est faite des minutes UTC aux quatre semaines de reference, decalees de la minute (private.cy_decaler, CY-S2) :
--          18:30 se regroupe avec 18:30 du meme jour, du meme public, du meme genre, de la meme langue et de la meme
--          cohorte, jamais avec 18:00. Une famille d'un fuseau a la demi-heure (Inde) qui choisit 18:00 a Paris a la meme
--          cle que les familles de Paris a 18:00 : on compare des instants, pas des minutes affichees.
--   4. Lecteurs de l'horaire d'une classe qui rendent desormais "minute_local" (colonne ou cle JSON ajoutee a la FIN, rien
--      d'autre ne change) : public.classes_admin_page (liste de la direction) et la vue public.mes_groupes_v (classes de
--      l'enseignant), remplacee par CREATE OR REPLACE VIEW avec ses options (security_barrier) et ses droits gardes, sous
--      garde md5 de sa definition (relue en production). public.mes_groupes_famille_v n'est pas touchee (teacher_country
--      doit y rester la derniere colonne, scenarios_drapeaux ; l'application n'y lit pas l'horaire).
--   5. L'empreinte md5_functiondef des commentaires (F86) suit chaque fonction retouchee qui en porte une.
--
-- CE QUI EST FAUX, INCONNU OU NON PROUVE
--   * Rien n'est essaye par le directeur en production.
--   * app_private.verifier_affectation_enseignant_base (le predicat d'affectation, disponibilites et classes de
--     l'enseignant) compte encore a l'heure pleine : une classe a 18:30 de 60 minutes y est vue de 18:00 a 19:00. Un
--     chevauchement reel avec une seance deja posee est refuse plus loin (controle de ce fichier, puis contrainte
--     sessions_no_teacher_overlap) ; une disponibilite declaree a 18 h suffit pour une classe a 18:30 qui deborde sur 19 h.
--   * Le chevauchement de deux creneaux d'une meme classe (app_private.creneaux_recurrents_se_chevauchent_durees) ignore
--     la minute.
--   * Modifier l'horaire d'une classe (modifier_creneaux_classe, modifier_creneau_classe_admin, ajouter_creneau_classe_admin)
--     ne connait pas la minute : un creneau deplace garde la minute qu'il avait ; un creneau ajoute est a l'heure pleine.
--   * public.publier_groupe_depuis_offre (origine "offre" de creer_classe) refuse toujours une offre a la minute
--     (OffreALaMinute) : creer_groupe pose les seances des l'insertion, avant toute minute.
--   * Lecteurs de l'heure d'une classe laisses a l'heure pleine (affichage ou compte, pas l'instant des seances) :
--     groupes_admin (RETURNS TABLE : sa signature ne change pas ici), pilotage_admin_page, fiche_eleve_direction, priere_lecture_classe,
--     private.of_nombres_profil, private.notifier_classe_groupes, private.annoncer_changements_heure, mes_donnees_export,
--     enseignants_conseilles, enseignants_pour_classe, private.cl_par_horaire. A reprendre lecteur par lecteur.
--
-- FICHIER SANS EFFACEMENT (mots d'effacement : 0). Sans BEGIN ni COMMIT de premier niveau. Aucun caractere non ASCII
-- dans le code executable.

-- Les fonctions retouchees : md5 du prosrc avant (relu sur main et en production le 04/12/2026) et apres ce fichier.
-- Une fonction a l'empreinte d'avant est retouchee ; a celle d'apres, elle est laissee (rejeu) ; a une autre, arret.
CREATE TEMP TABLE hmc_empreintes (signature text PRIMARY KEY, avant text NOT NULL, apres text NOT NULL);
INSERT INTO hmc_empreintes (signature, avant, apres) VALUES
  ('public.groupe_creneau_ancre()', '77451bfe09c738438c48092f275c2812', '0ba13b42fb051f1374ed57538af7bae9'),
  ('public.creer_classe_creneaux_admin(uuid,text,text,smallint,text,jsonb,text,smallint)', 'd0b19ed520d5eea00806583fdf8dbcb1', 'ec45b8d3d7ccf9bf41b8dd3937922f5a'),
  ('public.creer_classe_depuis_demandes(uuid[],uuid,text,text,uuid)', '4cb7ea787e6646fb1bbb9cce349fdcac', 'eb5e3cc1c619c7672e17b533f662c72b'),
  ('public.materialiser_seances_groupe(uuid)', 'ff78fe50a25cf609d17afb774a6adc39', 'c3f1e28db756fe980a6ed095e0ef0757'),
  ('public.seance_a_rejoindre(uuid)', '45ba8ff80e34c7a2babf94536fa6a1b6', 'b9d23d34293db756a27559da4b1d8a04'),
  ('public.horloge_classe(uuid)', 'a443b21611c71aefa6645c60bdc0259b', '88e5a1c1a5f9d4e0de7cdef90bb7fab5'),
  ('app_private.verifier_horaire_contre_seances_planifiees(uuid)', '43960cce5eb47f6fe52d338bd3cb41ff', '1dc1e18ffa3b3736e580b245817c1d1a'),
  ('private.cl_creneaux_de(uuid[])', 'ce340e0a734afab089d45d5a09265d0d', '41d6bf3773ab6e2287f5afc2f6e0fc7e'),
  ('public.classes_attente_enseignant_foyer()', 'e83a389b72099ca455172a8d3d210070', '2afe12dfec7043e58d492d6957e40cb3'),
  ('private.rch_seances_mois(uuid,date)', 'bbd664c689846f9378878e65a023d25c', '6a173ea47583d9f475139b55111ab954'),
  ('private.moteur_classes()', '7b2815a761c16f3346127ba6db18aa6d', '911814b5dc7ae3358748ddc42036fced'),
  ('private.moteur_classer(uuid,uuid,text,jsonb)', '7ca407262406d438db45d685d0ec992f', '8bd9b84be82694e00498efb21dd781ce'),
  ('private.cy_vivantes(text,text,text,text)', 'ff4189c283cbfc86e1665f44a283ede1', '8e0865e9effd1660e8f1ed28a014c06e'),
  ('private.cy_cle_demande(uuid)', 'f58fb27547ae61118680255fac11d496', 'd056852f42aa318d24632d81eb9aac32'),
  ('public.demandes_creneaux_direction(text,text,integer)', 'ac5d2fcc438273383ded4a500f4f3fb7', 'b44f203bedd176509ebe4409f79ae04e'),
  ('public.classes_admin_page(integer,integer,text,text,text,integer,integer,text,text,uuid,boolean,text)',
   'db8ccd637697abfdd9b8cfffcefa1eb8', 'aa30947e420b6882a13bb5f9c274c351');

DO $preflight$
DECLARE
  v_ligne record;
  v_vu text;
BEGIN
  FOR v_ligne IN SELECT * FROM hmc_empreintes LOOP
    IF pg_catalog.to_regprocedure(v_ligne.signature) IS NULL THEN
      RAISE EXCEPTION 'HORAIRES-MINUTES classes : % est absente', v_ligne.signature;
    END IF;
    SELECT pg_catalog.md5(p.prosrc) INTO v_vu FROM pg_catalog.pg_proc p
     WHERE p.oid = pg_catalog.to_regprocedure(v_ligne.signature);
    IF v_vu IS DISTINCT FROM v_ligne.avant AND v_vu IS DISTINCT FROM v_ligne.apres THEN
      RAISE EXCEPTION 'HORAIRES-MINUTES classes : % n''est ni celle relue (md5 %) ni celle posee par ce fichier (md5 %), mais %',
        v_ligne.signature, v_ligne.avant, v_ligne.apres, v_vu;
    END IF;
  END LOOP;
  IF pg_catalog.to_regprocedure('private.cy_decaler(integer[],integer[])') IS NULL
     OR pg_catalog.to_regprocedure('private.moteur_minutes_ref(date[],integer,integer,text,integer)') IS NULL
     OR pg_catalog.to_regprocedure('public.instant_creneau_reference(integer,integer,text,integer,timestamp with time zone)') IS NULL THEN
    RAISE EXCEPTION 'HORAIRES-MINUTES classes : installer d''abord CY-S2 (20261210210000) et HORAIRES-MINUTES (20261210209000)';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. La minute d'une classe et de ses creneaux
-- ---------------------------------------------------------------------------
ALTER TABLE public.groupes ADD COLUMN IF NOT EXISTS minute_local smallint NOT NULL DEFAULT 0;
ALTER TABLE public.groupe_creneaux ADD COLUMN IF NOT EXISTS minute_local smallint NOT NULL DEFAULT 0;

DO $contraintes$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint
                  WHERE conrelid = 'public.groupes'::pg_catalog.regclass AND conname = 'groupes_minute_local_check') THEN
    ALTER TABLE public.groupes
      ADD CONSTRAINT groupes_minute_local_check CHECK (minute_local IN (0, 15, 30, 45));
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint
                  WHERE conrelid = 'public.groupe_creneaux'::pg_catalog.regclass AND conname = 'groupe_creneaux_minute_local_check') THEN
    ALTER TABLE public.groupe_creneaux
      ADD CONSTRAINT groupe_creneaux_minute_local_check CHECK (minute_local IN (0, 15, 30, 45));
  END IF;
END
$contraintes$;

COMMENT ON COLUMN public.groupes.minute_local IS
  'HORAIRES-MINUTES (04/12/2026) : la minute de debut du creneau d''ancrage, dans le fuseau de la classe (0, 15, 30 ou 45).';
COMMENT ON COLUMN public.groupe_creneaux.minute_local IS
  'HORAIRES-MINUTES (04/12/2026) : la minute de debut du creneau, dans le fuseau de la classe (0, 15, 30 ou 45).';

-- ---------------------------------------------------------------------------
-- 2. Les aides
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.hmc_instant(
  p_weekday integer, p_hour integer, p_minute integer, p_tz text, p_semaine_offset integer, p_reference_at timestamptz)
RETURNS timestamptz
LANGUAGE sql
STABLE
SET search_path = ''
AS $f$
  -- Le calcul de public.instant_creneau_reference, la minute en plus (a la minute 0, le meme instant).
  WITH reference AS (
    SELECT pg_catalog.date_trunc('week', p_reference_at AT TIME ZONE p_tz)::date AS lundi_local
  ), candidat AS (
    SELECT (r.lundi_local + (p_weekday - 1)
            + pg_catalog.make_interval(hours => p_hour, mins => coalesce(p_minute, 0)))::timestamp without time zone AS local
      FROM reference r
  ), prochaine AS (
    SELECT CASE WHEN c.local AT TIME ZONE p_tz <= p_reference_at THEN c.local + interval '7 days' ELSE c.local END AS local
      FROM candidat c
  )
  SELECT (p.local + (p_semaine_offset * interval '7 days')) AT TIME ZONE p_tz
    FROM prochaine p;
$f$;
COMMENT ON FUNCTION private.hmc_instant(integer, integer, integer, text, integer, timestamptz) IS
  'HORAIRES-MINUTES (04/12/2026) : l''instant d''un creneau hebdomadaire a l''heure et a la minute.';

CREATE OR REPLACE FUNCTION private.hmc_minute(p_groupe uuid, p_jour integer, p_heure integer)
RETURNS integer
LANGUAGE sql
STABLE
SET search_path = ''
AS $f$
  SELECT coalesce(
    (SELECT c.minute_local::integer FROM public.groupe_creneaux c
      WHERE c.groupe_id = p_groupe AND c.weekday = p_jour AND c.hour_local = p_heure),
    (SELECT g.minute_local::integer FROM public.groupes g
      WHERE g.id = p_groupe AND g.weekday = p_jour AND g.hour_local = p_heure),
    0);
$f$;
COMMENT ON FUNCTION private.hmc_minute(uuid, integer, integer) IS
  'HORAIRES-MINUTES (04/12/2026) : la minute du creneau (jour, heure) d''une classe, 0 sinon.';

CREATE OR REPLACE FUNCTION private.hmc_creneaux_classe(p_creneaux jsonb, p_classe uuid)
RETURNS jsonb
LANGUAGE sql
STABLE
SET search_path = ''
AS $f$
  SELECT CASE
    WHEN p_classe IS NULL OR pg_catalog.jsonb_typeof(p_creneaux) IS DISTINCT FROM 'array' THEN p_creneaux
    ELSE (SELECT coalesce(pg_catalog.jsonb_agg(
                   CASE WHEN m.mi <> 0 THEN c.x || pg_catalog.jsonb_build_object('minute', m.mi) ELSE c.x END
                   ORDER BY c.i), '[]'::jsonb)
            FROM pg_catalog.jsonb_array_elements(p_creneaux) WITH ORDINALITY c(x, i)
            CROSS JOIN LATERAL (SELECT private.hmc_minute(p_classe, (c.x ->> 'jour')::integer, (c.x ->> 'heure')::integer) AS mi) m)
  END;
$f$;
COMMENT ON FUNCTION private.hmc_creneaux_classe(jsonb, uuid) IS
  'HORAIRES-MINUTES (04/12/2026) : les creneaux JSON d''une carte de classe, avec "minute" quand elle n''est pas 0.';

REVOKE ALL ON FUNCTION private.hmc_instant(integer, integer, integer, text, integer, timestamptz) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.hmc_minute(uuid, integer, integer) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.hmc_creneaux_classe(jsonb, uuid) FROM PUBLIC, anon, authenticated;

-- Retouche par ancre : trouvee une seule fois, sinon arret.
CREATE OR REPLACE FUNCTION pg_temp.hmc_remplacer(p_def text, p_avant text, p_apres text, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
                 / pg_catalog.length(p_avant);
BEGIN
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'HORAIRES-MINUTES classes : ancre % trouvee % fois (une attendue)', p_nom, v_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

-- Vrai quand la fonction a encore l'empreinte d'avant (a retoucher) ; faux a l'empreinte d'apres (rejeu).
CREATE OR REPLACE FUNCTION pg_temp.hmc_a_faire(p_signature text)
RETURNS boolean
LANGUAGE sql
AS $f$
  SELECT pg_catalog.md5(p.prosrc) = e.avant
    FROM hmc_empreintes e JOIN pg_catalog.pg_proc p ON p.oid = pg_catalog.to_regprocedure(e.signature)
   WHERE e.signature = p_signature;
$f$;

-- ---------------------------------------------------------------------------
-- 3. Le creneau d'ancrage recoit la minute de la classe
-- ---------------------------------------------------------------------------
DO $ancre$
DECLARE
  v_avant text := pg_catalog.pg_get_functiondef('public.groupe_creneau_ancre()'::pg_catalog.regprocedure);
  v_def text := v_avant;
BEGIN
  IF NOT pg_temp.hmc_a_faire('public.groupe_creneau_ancre()') THEN
    RETURN;
  END IF;
  v_def := pg_temp.hmc_remplacer(v_def,
    $a$  insert into public.groupe_creneaux (groupe_id, weekday, hour_local, duree_minutes)
  values (new.id, new.weekday, new.hour_local, v_duree)$a$,
    $a$  -- HORAIRES-MINUTES (04/12/2026) : le creneau d'ancrage porte la minute de la classe.
  insert into public.groupe_creneaux (groupe_id, weekday, hour_local, duree_minutes, minute_local)
  values (new.id, new.weekday, new.hour_local, v_duree, new.minute_local)$a$, 'ancre-insert');
  IF v_def <> v_avant THEN EXECUTE v_def; END IF;
END
$ancre$;

-- ---------------------------------------------------------------------------
-- 4. Creer une classe a la main : la minute de chaque creneau
-- ---------------------------------------------------------------------------
DO $creer$
DECLARE
  v_avant text := pg_catalog.pg_get_functiondef(
    'public.creer_classe_creneaux_admin(uuid,text,text,smallint,text,jsonb,text,smallint)'::pg_catalog.regprocedure);
  v_def text := v_avant;
BEGIN
  IF NOT pg_temp.hmc_a_faire('public.creer_classe_creneaux_admin(uuid,text,text,smallint,text,jsonb,text,smallint)') THEN
    RETURN;
  END IF;
  v_def := pg_temp.hmc_remplacer(v_def,
    $a$    v_duree := (v_c ->> 'duree')::integer;
$a$,
    $a$    v_duree := (v_c ->> 'duree')::integer;
    -- HORAIRES-MINUTES (04/12/2026) : la minute, au quart d'heure (absente = 0).
    IF (v_c ->> 'minute') IS NOT NULL AND (v_c ->> 'minute') !~ '^(0|15|30|45)$' THEN
      RAISE EXCEPTION 'CreneauxInvalides' USING ERRCODE = '22023';
    END IF;
$a$, 'creer-valider');
  v_def := pg_temp.hmc_remplacer(v_def,
    $a$     timezone_iana, couleur_jeton, genre_public, mixte)$a$,
    $a$     timezone_iana, couleur_jeton, genre_public, mixte, minute_local)$a$, 'creer-colonnes');
  v_def := pg_temp.hmc_remplacer(v_def,
    $a$     p_genre = 'mixte')
  RETURNING id INTO v_id;$a$,
    $a$     p_genre = 'mixte',
     coalesce((v_premier ->> 'minute')::smallint, 0::smallint))
  RETURNING id INTO v_id;$a$, 'creer-valeurs');
  v_def := pg_temp.hmc_remplacer(v_def,
    $a$  INSERT INTO public.groupe_creneaux (groupe_id, weekday, hour_local, duree_minutes)
  SELECT v_id, (x.e ->> 'jour')::smallint, (x.e ->> 'heure')::smallint,
         (x.e ->> 'duree')::smallint$a$,
    $a$  INSERT INTO public.groupe_creneaux (groupe_id, weekday, hour_local, duree_minutes, minute_local)
  SELECT v_id, (x.e ->> 'jour')::smallint, (x.e ->> 'heure')::smallint,
         (x.e ->> 'duree')::smallint, coalesce((x.e ->> 'minute')::smallint, 0::smallint)$a$, 'creer-autres');
  IF v_def <> v_avant THEN EXECUTE v_def; END IF;
END
$creer$;

-- ---------------------------------------------------------------------------
-- 5. Creer la classe depuis des demandes : leur minute
-- ---------------------------------------------------------------------------
DO $demandes$
DECLARE
  v_avant text := pg_catalog.pg_get_functiondef(
    'public.creer_classe_depuis_demandes(uuid[],uuid,text,text,uuid)'::pg_catalog.regprocedure);
  v_def text := v_avant;
BEGIN
  IF NOT pg_temp.hmc_a_faire('public.creer_classe_depuis_demandes(uuid[],uuid,text,text,uuid)') THEN
    RETURN;
  END IF;
  v_def := pg_temp.hmc_remplacer(v_def,
    $a$  v_attente boolean := p_enseignant IS NULL;$a$,
    $a$  v_attente boolean := p_enseignant IS NULL;
  v_minutes integer[];$a$, 'demandes-declare');
  v_def := pg_temp.hmc_remplacer(v_def,
    $a$  v_cle := v_v.cle;$a$,
    $a$  v_cle := v_v.cle;
  -- HORAIRES-MINUTES (04/12/2026) : la minute de chaque jour de la demande la plus ancienne (meme cle : memes instants).
  v_minutes := (SELECT d.minutes_locales::integer[] FROM public.demandes_horaires_famille d WHERE d.id = v_v.id);$a$,
    'demandes-minutes');
  v_def := pg_temp.hmc_remplacer(v_def,
    $a$'heure', v_v.heures[i],$a$,
    $a$'heure', v_v.heures[i], 'minute', coalesce(v_minutes[i], 0),$a$, 'demandes-json');
  v_def := pg_temp.hmc_remplacer(v_def,
    $a$         genre_public, niveau)$a$,
    $a$         genre_public, niveau, minute_local)$a$, 'demandes-colonnes');
  v_def := pg_temp.hmc_remplacer(v_def,
    $a$ELSE 'femmes' END, v_niveau)
      RETURNING id INTO v_classe;$a$,
    $a$ELSE 'femmes' END, v_niveau,
         coalesce(v_minutes[1], 0)::smallint)
      RETURNING id INTO v_classe;$a$, 'demandes-valeurs');
  v_def := pg_temp.hmc_remplacer(v_def,
    $a$        INSERT INTO public.groupe_creneaux (groupe_id, weekday, hour_local, duree_minutes)
        VALUES (v_classe, v_v.jours[v_i], v_v.heures[v_i], v_dur)$a$,
    $a$        INSERT INTO public.groupe_creneaux (groupe_id, weekday, hour_local, duree_minutes, minute_local)
        VALUES (v_classe, v_v.jours[v_i], v_v.heures[v_i], v_dur, coalesce(v_minutes[v_i], 0)::smallint)$a$,
    'demandes-creneaux');
  IF v_def <> v_avant THEN EXECUTE v_def; END IF;
END
$demandes$;

-- ---------------------------------------------------------------------------
-- 6. Les seances commencent a la minute du creneau
-- ---------------------------------------------------------------------------
DO $seances$
DECLARE
  v_avant text;
  v_def text;
BEGIN
  IF pg_temp.hmc_a_faire('public.materialiser_seances_groupe(uuid)') THEN
  v_avant := pg_catalog.pg_get_functiondef('public.materialiser_seances_groupe(uuid)'::pg_catalog.regprocedure);
  v_def := pg_temp.hmc_remplacer(v_avant,
    $a$      v_debut := public.instant_creneau(
        v_creneau.weekday, v_creneau.hour_local, v_g.timezone_iana, i
      );$a$,
    $a$      -- HORAIRES-MINUTES (04/12/2026) : a l'heure ET a la minute du creneau (18:30).
      v_debut := private.hmc_instant(
        v_creneau.weekday, v_creneau.hour_local, v_creneau.minute_local, v_g.timezone_iana, i, pg_catalog.now()
      );$a$, 'materialiser');
  IF v_def <> v_avant THEN EXECUTE v_def; END IF;
  END IF;

  IF pg_temp.hmc_a_faire('public.seance_a_rejoindre(uuid)') THEN
  v_avant := pg_catalog.pg_get_functiondef('public.seance_a_rejoindre(uuid)'::pg_catalog.regprocedure);
  v_def := pg_temp.hmc_remplacer(v_avant,
    $a$    v_debut := public.instant_creneau_reference(
      v_creneau.weekday, v_creneau.hour_local, v_g.timezone_iana, 0,$a$,
    $a$    -- HORAIRES-MINUTES (04/12/2026) : a l'heure ET a la minute du creneau.
    v_debut := private.hmc_instant(
      v_creneau.weekday, v_creneau.hour_local, v_creneau.minute_local, v_g.timezone_iana, 0,$a$, 'rejoindre');
  IF v_def <> v_avant THEN EXECUTE v_def; END IF;
  END IF;

  IF pg_temp.hmc_a_faire('public.horloge_classe(uuid)') THEN
  v_avant := pg_catalog.pg_get_functiondef('public.horloge_classe(uuid)'::pg_catalog.regprocedure);
  v_def := pg_temp.hmc_remplacer(v_avant,
    $a$      v_occ := public.instant_creneau_reference(
        v_creneau.weekday, v_creneau.hour_local, v_g.timezone_iana, 0,$a$,
    $a$      -- HORAIRES-MINUTES (04/12/2026) : a l'heure ET a la minute du creneau.
      v_occ := private.hmc_instant(
        v_creneau.weekday, v_creneau.hour_local, v_creneau.minute_local, v_g.timezone_iana, 0,$a$, 'horloge');
  IF v_def <> v_avant THEN EXECUTE v_def; END IF;
  END IF;

  IF pg_temp.hmc_a_faire('app_private.verifier_horaire_contre_seances_planifiees(uuid)') THEN
  v_avant := pg_catalog.pg_get_functiondef(
    'app_private.verifier_horaire_contre_seances_planifiees(uuid)'::pg_catalog.regprocedure);
  v_def := pg_temp.hmc_remplacer(v_avant,
    $a$    SELECT public.instant_creneau(c.jour, c.heure, v_g.timezone_iana, w.n) AS debut$a$,
    $a$    -- HORAIRES-MINUTES (04/12/2026) : le creneau mesure a la minute.
    SELECT private.hmc_instant(c.jour, c.heure, private.hmc_minute(p_groupe_id, c.jour, c.heure),
                               v_g.timezone_iana, w.n, pg_catalog.now()) AS debut$a$, 'verifier');
  IF v_def <> v_avant THEN EXECUTE v_def; END IF;
  END IF;
END
$seances$;

-- ---------------------------------------------------------------------------
-- 7. Les lectures : la minute de chaque creneau
-- ---------------------------------------------------------------------------
DO $lectures$
DECLARE
  v_avant text;
  v_def text;
BEGIN
  IF pg_temp.hmc_a_faire('private.cl_creneaux_de(uuid[])') THEN
  v_avant := pg_catalog.pg_get_functiondef('private.cl_creneaux_de(uuid[])'::pg_catalog.regprocedure);
  v_def := pg_temp.hmc_remplacer(v_avant,
    $a$           'jour', a.jour, 'heure', a.heure,
$a$,
    $a$           'jour', a.jour, 'heure', a.heure, 'minute', coalesce(gc.minute_local::integer, 0),
$a$, 'cl-creneaux');
  IF v_def <> v_avant THEN EXECUTE v_def; END IF;
  END IF;

  IF pg_temp.hmc_a_faire('public.classes_attente_enseignant_foyer()') THEN
  v_avant := pg_catalog.pg_get_functiondef('public.classes_attente_enseignant_foyer()'::pg_catalog.regprocedure);
  v_def := pg_temp.hmc_remplacer(v_avant,
    $a$'jour', c.weekday, 'heure', c.hour_local, 'duree', c.duree_minutes,$a$,
    $a$'jour', c.weekday, 'heure', c.hour_local, 'minute', c.minute_local, 'duree', c.duree_minutes,$a$, 'attente-json');
  v_def := pg_temp.hmc_remplacer(v_def,
    $a$pg_catalog.make_interval(hours => c.hour_local::integer))$a$,
    $a$pg_catalog.make_interval(hours => c.hour_local::integer, mins => c.minute_local::integer))$a$, 'attente-prochaine');
  IF v_def <> v_avant THEN EXECUTE v_def; END IF;
  END IF;

  IF pg_temp.hmc_a_faire('private.rch_seances_mois(uuid,date)') THEN
  v_avant := pg_catalog.pg_get_functiondef('private.rch_seances_mois(uuid,date)'::pg_catalog.regprocedure);
  v_def := pg_temp.hmc_remplacer(v_avant,
    $a$pg_catalog.make_interval(hours => c.hour_local::integer))$a$,
    $a$pg_catalog.make_interval(hours => c.hour_local::integer, mins => c.minute_local::integer))$a$, 'rch');
  IF v_def <> v_avant THEN EXECUTE v_def; END IF;
  END IF;
END
$lectures$;

-- ---------------------------------------------------------------------------
-- 8. Le moteur et la vitrine : une classe a la minute est vue a sa minute
-- ---------------------------------------------------------------------------
DO $moteur$
DECLARE
  v_avant text;
  v_def text;
BEGIN
  IF pg_temp.hmc_a_faire('private.moteur_classes()') THEN
  v_avant := pg_catalog.pg_get_functiondef('private.moteur_classes()'::pg_catalog.regprocedure);
  v_def := pg_temp.hmc_remplacer(v_avant,
    $a$SELECT t.j, t.h, t.f, private.moteur_minutes_ref(v_l, t.j, t.h, t.f) AS mn FROM ($a$,
    $a$SELECT t.j, t.h, t.mi, t.f, private.moteur_minutes_ref(v_l, t.j, t.h, t.f, t.mi) AS mn FROM ($a$, 'moteur-mm');
  v_def := pg_temp.hmc_remplacer(v_def,
    $a$SELECT DISTINCT s.jour AS j, s.heure AS h, g2.timezone_iana AS f$a$,
    $a$SELECT DISTINCT s.jour AS j, s.heure AS h, s.mi, g2.timezone_iana AS f$a$, 'moteur-distinct');
  v_def := pg_temp.hmc_remplacer(v_def,
    $a$CROSS JOIN LATERAL (SELECT g2.weekday::integer AS jour, g2.hour_local::integer AS heure
                            UNION SELECT c.weekday::integer, c.hour_local::integer FROM public.groupe_creneaux c WHERE c.groupe_id = g2.id) s$a$,
    $a$CROSS JOIN LATERAL (SELECT g2.weekday::integer AS jour, g2.hour_local::integer AS heure, g2.minute_local::integer AS mi
                            UNION SELECT c.weekday::integer, c.hour_local::integer, c.minute_local::integer FROM public.groupe_creneaux c WHERE c.groupe_id = g2.id) s$a$,
    'moteur-union');
  v_def := pg_temp.hmc_remplacer(v_def,
    $a$JOIN mm ON mm.j = u.j AND mm.h = u.h AND mm.f = g.timezone_iana$a$,
    $a$JOIN mm ON mm.j = u.j AND mm.h = u.h AND mm.mi = private.hmc_minute(g.id, u.j, u.h) AND mm.f = g.timezone_iana$a$,
    'moteur-jointure');
  IF v_def <> v_avant THEN EXECUTE v_def; END IF;
  END IF;

  IF pg_temp.hmc_a_faire('private.moteur_classer(uuid,uuid,text,jsonb)') THEN
  v_avant := pg_catalog.pg_get_functiondef('private.moteur_classer(uuid,uuid,text,jsonb)'::pg_catalog.regprocedure);
  v_def := pg_temp.hmc_remplacer(v_avant,
    $a$'creneaux', private.moteur_creneaux_json(v_c.jours, v_c.heures, v_c.durees, v_c.timezone_iana)),$a$,
    $a$'creneaux', private.hmc_creneaux_classe(private.moteur_creneaux_json(v_c.jours, v_c.heures, v_c.durees, v_c.timezone_iana),
                                                  CASE WHEN v_c.sorte = 'classe' THEN v_c.id END)),$a$, 'classer');
  IF v_def <> v_avant THEN EXECUTE v_def; END IF;
  END IF;
END
$moteur$;

-- ---------------------------------------------------------------------------
-- 9. Le regroupement : une demande a la minute a une cle (18:30 avec 18:30, jamais avec 18:00)
-- ---------------------------------------------------------------------------
DO $regroupement$
DECLARE
  v_avant text;
  v_def text;
BEGIN
  IF pg_temp.hmc_a_faire('private.cy_vivantes(text,text,text,text)') THEN
  v_avant := pg_catalog.pg_get_functiondef('private.cy_vivantes(text,text,text,text)'::pg_catalog.regprocedure);
  v_def := pg_temp.hmc_remplacer(v_avant,
    $a$         CASE WHEN private.cy_minutes_nulles(dm.minutes)
              THEN private.cy_cle(dm.type_public, dm.genre, dm.langue_code, dm.cohorte, dm.m) END$a$,
    $a$         -- HORAIRES-MINUTES (04/12/2026) : dm.m est deja decale de la minute (cy_decaler) : la cle compare les instants.
         private.cy_cle(dm.type_public, dm.genre, dm.langue_code, dm.cohorte, dm.m)$a$, 'vivantes-cle');
  IF v_def <> v_avant THEN EXECUTE v_def; END IF;
  END IF;

  IF pg_temp.hmc_a_faire('private.cy_cle_demande(uuid)') THEN
  v_avant := pg_catalog.pg_get_functiondef('private.cy_cle_demande(uuid)'::pg_catalog.regprocedure);
  v_def := pg_temp.hmc_remplacer(v_avant,
    $a$  SELECT CASE WHEN private.moteur_fuseau_valide(d.fuseau_iana) IS NULL
                   OR NOT private.cy_minutes_nulles(d.minutes_locales::integer[]) THEN NULL ELSE$a$,
    $a$  -- HORAIRES-MINUTES (04/12/2026) : une demande a la minute a sa cle, faite des instants decales de la minute.
  SELECT CASE WHEN private.moteur_fuseau_valide(d.fuseau_iana) IS NULL THEN NULL ELSE$a$, 'cle-condition');
  v_def := pg_temp.hmc_remplacer(v_def,
    $a$      private.moteur_plat(private.moteur_lundis(), d.jours::integer[], d.heures_locales::integer[],
                          pg_catalog.array_fill(d.fuseau_iana, ARRAY[pg_catalog.cardinality(d.jours)]))) END$a$,
    $a$      private.cy_decaler(private.moteur_plat(private.moteur_lundis(), d.jours::integer[], d.heures_locales::integer[],
                          pg_catalog.array_fill(d.fuseau_iana, ARRAY[pg_catalog.cardinality(d.jours)])),
                         d.minutes_locales::integer[])) END$a$, 'cle-decaler');
  IF v_def <> v_avant THEN EXECUTE v_def; END IF;
  END IF;

  IF pg_temp.hmc_a_faire('public.demandes_creneaux_direction(text,text,integer)') THEN
  v_avant := pg_catalog.pg_get_functiondef('public.demandes_creneaux_direction(text,text,integer)'::pg_catalog.regprocedure);
  v_def := pg_temp.hmc_remplacer(v_avant,
    $a$        CROSS JOIN LATERAL (SELECT CASE WHEN d.etat = 'envoyee' AND private.moteur_fuseau_valide(d.fuseau_iana) IS NOT NULL
                                             AND private.cy_minutes_nulles(d.minutes_locales::integer[])
                                        THEN private.cy_cle(d.type_public, p.gender::text, d.langue_code, sp.cohorte,
                                               private.moteur_plat(private.moteur_lundis(), d.jours::integer[],
                                                 d.heures_locales::integer[],
                                                 pg_catalog.array_fill(d.fuseau_iana, ARRAY[pg_catalog.cardinality(d.jours)])))$a$,
    $a$        -- HORAIRES-MINUTES (04/12/2026) : la cle de private.cy_vivantes, minute comprise (instants decales).
        CROSS JOIN LATERAL (SELECT CASE WHEN d.etat = 'envoyee' AND private.moteur_fuseau_valide(d.fuseau_iana) IS NOT NULL
                                        THEN private.cy_cle(d.type_public, p.gender::text, d.langue_code, sp.cohorte,
                                               private.cy_decaler(private.moteur_plat(private.moteur_lundis(), d.jours::integer[],
                                                 d.heures_locales::integer[],
                                                 pg_catalog.array_fill(d.fuseau_iana, ARRAY[pg_catalog.cardinality(d.jours)])),
                                                 d.minutes_locales::integer[]))$a$, 'file-cle');
  IF v_def <> v_avant THEN EXECUTE v_def; END IF;
  END IF;
END
$regroupement$;

-- ---------------------------------------------------------------------------
-- 4. Les lecteurs de l'horaire : la minute rendue a la fin
-- ---------------------------------------------------------------------------
DO $lecteurs$
DECLARE
  v_avant text;
  v_def text;
  v_vue record;
BEGIN
  IF pg_temp.hmc_a_faire('public.classes_admin_page(integer,integer,text,text,text,integer,integer,text,text,uuid,boolean,text)') THEN
  v_avant := pg_catalog.pg_get_functiondef(
    'public.classes_admin_page(integer,integer,text,text,text,integer,integer,text,text,uuid,boolean,text)'::pg_catalog.regprocedure);
  v_def := pg_temp.hmc_remplacer(v_avant,
    $a$g.weekday, g.hour_local, g.timezone_iana,$a$,
    $a$g.weekday, g.hour_local, g.timezone_iana, g.minute_local,$a$, 'cap-toutes');
  v_def := pg_temp.hmc_remplacer(v_def,
    $a$'weekday', l.weekday, 'hour_local', l.hour_local,$a$,
    $a$'weekday', l.weekday, 'hour_local', l.hour_local, 'minute_local', l.minute_local,$a$, 'cap-ligne');
  IF v_def <> v_avant THEN EXECUTE v_def; END IF;
  END IF;

  FOR v_vue IN
    SELECT * FROM (VALUES
      ('mes_groupes_v', '49c0dbdd0f951cbd6ec6f3ebe54f0a22', 'c020cec3bfe072ff4971345e5f56ed91',
       $a$    (count(m.id) FILTER (WHERE (m.left_at IS NULL)))::integer AS nb_membres
   FROM$a$,
       $a$    (count(m.id) FILTER (WHERE (m.left_at IS NULL)))::integer AS nb_membres,
    g.minute_local
   FROM$a$,
       $a$g.timezone_iana, g.created_at;$a$,
       $a$g.timezone_iana, g.created_at, g.minute_local;$a$)
    ) AS x(nom, avant, apres, sel_ancre, sel_neuf, grp_ancre, grp_neuf)
  LOOP
    SELECT v.definition INTO v_avant FROM pg_catalog.pg_views v
     WHERE v.schemaname = 'public' AND v.viewname = v_vue.nom;
    IF v_avant IS NULL THEN
      RAISE EXCEPTION 'HORAIRES-MINUTES classes : vue public.% absente', v_vue.nom;
    END IF;
    IF pg_catalog.md5(v_avant) = v_vue.apres THEN
      CONTINUE;
    END IF;
    IF pg_catalog.md5(v_avant) <> v_vue.avant THEN
      RAISE EXCEPTION 'HORAIRES-MINUTES classes : vue public.% inattendue (md5 %)', v_vue.nom, pg_catalog.md5(v_avant);
    END IF;
    v_def := pg_temp.hmc_remplacer(v_avant, v_vue.sel_ancre, v_vue.sel_neuf, v_vue.nom || '-select');
    v_def := pg_temp.hmc_remplacer(v_def, v_vue.grp_ancre, v_vue.grp_neuf, v_vue.nom || '-group');
    v_def := pg_catalog.rtrim(v_def, ';' || pg_catalog.chr(10) || ' ');
    -- La definition lue nomme les objets sans schema (groupes, auth.uid(), est_du_foyer) : lue avec public, comme a
    -- sa creation, le temps de cette transaction seulement.
    PERFORM pg_catalog.set_config('search_path', 'public, pg_catalog', true);
    EXECUTE pg_catalog.format('CREATE OR REPLACE VIEW public.%I WITH (security_barrier = true) AS %s', v_vue.nom, v_def);
  END LOOP;
END
$lecteurs$;

-- ---------------------------------------------------------------------------
-- 5. L'empreinte F86 du commentaire (md5_functiondef=...) suit la nouvelle definition, pour chaque fonction retouchee qui
--    en porte une (creer_classe_creneaux_admin, materialiser_seances_groupe, classes_admin_page au 04/12/2026).
-- ---------------------------------------------------------------------------
DO $empreintes$
DECLARE
  f pg_catalog.regprocedure;
  v_com text;
BEGIN
  FOR f IN SELECT pg_catalog.to_regprocedure(e.signature) FROM hmc_empreintes e LOOP
    v_com := pg_catalog.obj_description(f, 'pg_proc');
    IF v_com LIKE '%md5_functiondef=%' THEN
      v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
        'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(f)));
      EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', f, v_com);
    END IF;
  END LOOP;
END
$empreintes$;
