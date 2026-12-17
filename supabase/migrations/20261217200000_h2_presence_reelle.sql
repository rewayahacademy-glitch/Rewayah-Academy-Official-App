-- H2 PRESENCE (harmonisation du 17/12/2026, directeur : "Il peut rentrer, quelques secondes ressortir, et c'est bon,
-- le systeme n'envoie plus une autre alerte. Et ensuite, il peut revenir quand il veut.").
-- Cahier : docs/current/HARMONISATION-2026-12-17/H2-SEANCES-REMPLACEMENT.md. Regle unique du remplacement :
-- docs/current/DECISION-REMPLACEMENT-2026-11-07.md. Aucun second circuit : la notion de presence est corrigee et le
-- circuit existant devient repetable (cycles).
--
-- LA REGLE : un enseignant est present quand une de ses connexions a la salle est ouverte, ou que la derniere s'est
-- fermee depuis moins de `salle.sorties.delai_secondes` ; des qu'il ne l'est plus pendant son cours, la classe redevient
-- "sans enseignant" et le circuit du remplacement repart (cycle suivant), autant de fois qu'il le faut.
--
-- LE DEFAUT (lu en production le 17/12/2026, lecture seule) :
--   * `private.remplacement_titulaire_entre` = "une ligne joined existe" : 3 s dans la salle ferment la pre-alerte
--     (`remplacement_inutile`), et l'index unique (session_id, evenement) interdit toute nouvelle pre-alerte ;
--   * `private.snt_enseignant_entre` = "un jeton enseignant a ete emis" : 5 s suffisent pour que la seance soit tenue.
--
-- IDENTITE EN DOUBLE (point 1 du cahier), PROUVEE en production le 17/12/2026 sur les 387 evenements joined/left des
-- titulaires : 26 paires joined + left a la MEME seconde (reconnexion : le left de l'ancienne connexion et le joined de
-- la nouvelle, horodatages tronques a la seconde ; l'ordre d'insertion est aleatoire), 3 left une seconde APRES un
-- joined (l'ancien appareil remplace sort apres l'entree du nouveau), 6 joined consecutifs. La regle "derniere ligne
-- joined/left" se trompe dans ces cas : 92 minutes de cours reel y auraient ete lues comme une absence (12 intervalles
-- de plus de 60 s). Correction faite UNE fois, dans la lecture (`private.enseignant_connexion`), avec la regle des
-- connexions de `private.presence_mesure` (celle de la paie) : un left ferme d'abord une connexion ouverte AVANT son
-- horodatage ; sans connexion ouverte, un left et un joined de la meme seconde s'annulent ; un left sans connexion
-- ouverte est ignore. Le webhook (`livekit-webhook`, `public.enregistrer_webhook_livekit`) ecrit les faits tels qu'ils
-- arrivent et n'est pas modifie. Limite mesuree, dite au rapport : 1 seance sur 30 garde une connexion fantome
-- (deux connexions fermees autour d'un "Quitter" de l'application, le left du webhook ecarte par le dedoublonnage de
-- 30 s de `enregistrer_webhook_livekit`) ; l'enseignant y serait lu present apres sa sortie, comme aujourd'hui.
--
-- CE QUI CHANGE (fonctions recopiees de la production le 17/12/2026, md5(prosrc) identiques au depot, garde au
-- preflight) :
--   1. Lecture de la presence : `private.enseignant_connexion`, `private.enseignant_present` (regle du cahier),
--      `private.enseignant_revenu` (present sans interruption depuis au moins le delai : seul un vrai retour ferme un
--      cycle ; un passage de quelques secondes ne ferme plus rien).
--   2. Cycles : `remplacements_preparation.cycle` et `private.remplacements_prets_candidats.cycle` ; cycle courant =
--      max(cycle) (`private.remplacement_cycle`). Echeance d'un cycle (`private.remplacement_echeance`) : T + perte pour
--      un titulaire jamais entre avant la pre-alerte (inchange), sinon pre-alerte + (perte - avertissement).
--   3. `private.remplacement_auto_passer` : a et a-bis (un cycle s'ouvre des que le titulaire n'est pas present et
--      qu'aucun cycle n'est ouvert, tant qu'un remplacant peut encore commencer avant la fin), b (retour reel),
--      c (echeance du cycle), d (alerte de la direction sans doublon de `as_sorties_enseignant`), e (seance non tenue).
--   4. `private.remplacement_auto_a_faire` : la branche b est bornee aux seances ouvertes pas finies (15 pre-alertes
--      ouvertes sur des seances finies relancaient la passe complete chaque minute en production ; le statut la fait
--      passer par l'index sessions_status_ix, jamais par les seances passees) ; a-bis est couvert par la premiere
--      branche (seance commencee depuis le plus petit seuil, pas finie).
--   5. Seance tenue (`private.snt_seance_tenue`, etape e), lue a T + seance_non_tenue (ou a la fin prevue, si elle est
--      plus tot) : un enseignant connecte a cet instant, ou un jeton
--      enseignant emis dans le delai qui precede, ou une presence cumulee d'au moins `presence.seuil_present_pourcentage`
--      des minutes deja ecoulees (mesure de la paie, `private.presence_mesure`). Une entree de 5 s ne tient plus une
--      seance. La garde des statuts laisse passer in_progress -> teacher_absent quand la seance est deja reportee
--      (`public.seances_reportees`, ecrite juste avant dans la meme transaction).
--   6. `remplacement_choisir_pret`, `se_declarer_pret_remplacement`, `remplacement_fenetres_passer`,
--      `offres_remplacement` : cycle courant.
--   7. `as_sorties_enseignant`, `salle_enseignant_present`, `remplacement_titulaire_entre`, `snt_enseignant_entre` :
--      meme lecture de la presence (une seule definition).
--
-- CANAUX : rien de nouveau. H3 (20261217300000, installee avant) fait de `courriel_enfiler` la porte : les modeles
-- de `courriels.modeles_jamais` ne creent aucun courriel, et ceux de la direction (remplacement_personne_en_salle,
-- seance_reportee_direction) deviennent une notification de l'application (cloche et push). Le push de la direction a
-- l'etape e (point 8 du cahier) passe donc par cette porte, sans second appel ici. A l'etape d, la notification est
-- posee d'abord (`push1_ajouter`, qui ne double pas) et comptee ; le courriel suit, la porte decide.
--
-- MOTS D'EFFACEMENT : 2 (DROP 2, DELETE 0, TRUNCATE 0). Aucune donnee lue pour etre effacee, aucune ligne supprimee.
--   * DROP INDEX public.remplacements_preparation_unique : remplace par remplacements_preparation_cycle_unique
--     (session_id, evenement, cycle), cree juste avant (le seul DROP prevu par le cahier) ;
--   * ALTER TABLE private.remplacements_prets_candidats DROP CONSTRAINT remplacements_prets_candidats_pkey : meme
--     nature, la cle (session_id, enseignant_id) est remplacee dans la meme instruction par (session_id, enseignant_id,
--     cycle), index cree juste avant. HORS DU CAHIER (qui n'admettait que l'index) : a valider avant installation.
--     Sans elle, un enseignant pret a un cycle ne peut plus se redire pret au suivant (la table est immuable, un UPDATE
--     est refuse par remplacements_prets_candidats_immuable) ; prouve par scenarios_h2_presence.sql (R1, cycles 2 et 3).
-- Les lignes existantes restent au cycle 1. Sans BEGIN ni COMMIT de premier niveau. ASCII seulement.

-- ---------------------------------------------------------------------------------------------------------------------
-- 0. Preflight : les corps remplaces sont ceux de la production du 17/12/2026 (md5 de prosrc), ou deja ceux de ce lot.
-- ---------------------------------------------------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_attendu record;
  v_md5 text;
BEGIN
  FOR v_attendu IN
    SELECT x.f, x.avant, x.apres
      FROM (VALUES
        ('private.remplacement_auto_passer(timestamp with time zone)', '94b5e8fa5a3c061fdf7d565183936dfd', 'bced947c83a10bc81ba7349d9b9e7507'),
        ('private.remplacement_auto_a_faire(timestamp with time zone,integer,integer,integer)', '188b4f84be7149a39f7d1b04060569de', '4f221e8e26541c564527d13ffc6e0c0c'),
        ('private.remplacement_choisir_pret(uuid)', 'd15dfe7674406c12a9a88e65a04652b9', '0dff5e6462d4852558e64f18357420db'),
        ('public.se_declarer_pret_remplacement(uuid)', 'd390d05477170a381dc9272adbc23f1f', '0a03fb75c4efda59d3117b9055b66e5d'),
        ('private.remplacement_fenetres_passer()', '9ae5d1045bc5d20c7f8e3d3d4188c325', 'c6cc35567fda309b51744d19c6af29de'),
        ('public.offres_remplacement()', '015eb9e21daddd91d502d904a22b7274', 'c03979dec9c079e2c56ab109b4b05797'),
        ('private.remplacement_titulaire_entre(uuid)', 'f8262fc049f006525149d47fe4819b25', 'bdf942ac63f874e83e0616e5d6279838'),
        ('private.snt_enseignant_entre(uuid)', '52a9b6ed2ad845ccb33fbb56faa4bf21', 'c7785ca50d93a5665c6ba0b7211844b4'),
        ('private.salle_enseignant_present(uuid)', 'ba51e7df8b288f44caafd0e2b72a5217', '9bfd5a2811525093f0d47e2c4a41db16'),
        ('private.as_sorties_enseignant(timestamp with time zone)', 'a17da352b0c1f73959da12dc32430794', '12d65a07e4f1b4353321f686cac8324d'),
        ('public.guard_session_state_transition()', '98cdfe3c798eb49c945036afffbefbb2', 'c1e707755ea2a14cada81f2cd9dbe3b1')
      ) AS x(f, avant, apres)
  LOOP
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
     WHERE p.oid = pg_catalog.to_regprocedure(v_attendu.f);
    IF v_md5 IS NULL OR v_md5 NOT IN (v_attendu.avant, v_attendu.apres) THEN
      RAISE EXCEPTION 'H2 preflight : corps inattendu pour % (md5 prosrc %)', v_attendu.f, v_md5;
    END IF;
  END LOOP;
  IF pg_catalog.to_regprocedure('private.presence_mesure(uuid,uuid,timestamp with time zone,timestamp with time zone)') IS NULL
     OR pg_catalog.to_regprocedure('private.c29_enseignant_effectif_session(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.push1_ajouter(uuid,text,jsonb,text,text)') IS NULL
     OR pg_catalog.to_regclass('public.seances_reportees') IS NULL
     OR pg_catalog.to_regclass('public.sorties_enseignant_salle') IS NULL THEN
    RAISE EXCEPTION 'H2 preflight : presence, remplacement ou report non installes';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 1. Cycles du remplacement. Index nouveau d'abord, puis l'ancien retire ; aucune ligne ecrite ni effacee.
-- ---------------------------------------------------------------------------------------------------------------------
ALTER TABLE public.remplacements_preparation
  ADD COLUMN IF NOT EXISTS cycle smallint NOT NULL DEFAULT 1;
DO $cycle_preparation$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint
                  WHERE conname = 'remplacements_preparation_cycle_check'
                    AND conrelid = 'public.remplacements_preparation'::regclass) THEN
    ALTER TABLE public.remplacements_preparation
      ADD CONSTRAINT remplacements_preparation_cycle_check CHECK (cycle >= 1);
  END IF;
END
$cycle_preparation$;
COMMENT ON COLUMN public.remplacements_preparation.cycle IS
  'H2 (17/12/2026) : rang du circuit de remplacement dans la seance (1, puis 2 apres un retour du titulaire suivi d''une nouvelle sortie...). Cycle courant = max(cycle).';
CREATE UNIQUE INDEX IF NOT EXISTS remplacements_preparation_cycle_unique
  ON public.remplacements_preparation (session_id, evenement, cycle);
DROP INDEX IF EXISTS public.remplacements_preparation_unique;

ALTER TABLE private.remplacements_prets_candidats
  ADD COLUMN IF NOT EXISTS cycle smallint NOT NULL DEFAULT 1;
DO $cycle_candidats$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint
                  WHERE conname = 'remplacements_prets_candidats_cycle_check'
                    AND conrelid = 'private.remplacements_prets_candidats'::regclass) THEN
    ALTER TABLE private.remplacements_prets_candidats
      ADD CONSTRAINT remplacements_prets_candidats_cycle_check CHECK (cycle >= 1);
  END IF;
  -- La cle (session_id, enseignant_id) devient (session_id, enseignant_id, cycle) : index cree d'abord, puis la cle
  -- est reposee dessus dans la meme instruction. Rejouable : rien si la cle porte deja le cycle.
  IF (SELECT pg_catalog.array_length(i.indkey::smallint[], 1)
        FROM pg_catalog.pg_index i
       WHERE i.indexrelid = 'private.remplacements_prets_candidats_pkey'::regclass) = 2 THEN
    CREATE UNIQUE INDEX IF NOT EXISTS remplacements_prets_candidats_cycle_pkey
      ON private.remplacements_prets_candidats (session_id, enseignant_id, cycle);
    ALTER TABLE private.remplacements_prets_candidats
      DROP CONSTRAINT remplacements_prets_candidats_pkey,
      ADD CONSTRAINT remplacements_prets_candidats_pkey PRIMARY KEY USING INDEX remplacements_prets_candidats_cycle_pkey;
  END IF;
END
$cycle_candidats$;
COMMENT ON COLUMN private.remplacements_prets_candidats.cycle IS
  'H2 (17/12/2026) : cycle du remplacement auquel l''enseignant s''est dit pret (voir remplacements_preparation.cycle).';

-- ---------------------------------------------------------------------------------------------------------------------
-- 2. La presence, lue une seule fois.
-- ---------------------------------------------------------------------------------------------------------------------

-- Connexions d'une personne a la salle d'une seance, a l'instant p_maintenant : combien sont ouvertes, depuis quand la
-- presence est continue, quand la derniere s'est fermee. Regle des connexions de `private.presence_mesure` (paie), sans
-- son rattrapage des connexions orphelines (il fermerait a tort l'appareil qui vient de remplacer l'ancien) ; lecture
-- par l'index session_events_session_profile_ts_ix.
CREATE OR REPLACE FUNCTION private.enseignant_connexion(p_session uuid, p_personne uuid, p_maintenant timestamptz)
RETURNS TABLE (ouvertes integer, ouverte_depuis timestamptz, fermee_le timestamptz)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  g record;
  v_avant integer;
  v_fermees integer;
BEGIN
  ouvertes := 0;
  IF p_session IS NULL OR p_personne IS NULL OR p_maintenant IS NULL THEN
    RETURN NEXT;
    RETURN;
  END IF;
  FOR g IN
    SELECT e.server_ts AS ts,
           (pg_catalog.count(*) FILTER (WHERE e.event_type = 'joined'))::integer AS nj,
           (pg_catalog.count(*) FILTER (WHERE e.event_type = 'left'))::integer AS nl
      FROM public.session_events e
     WHERE e.session_id = p_session AND e.profile_id = p_personne
       AND e.event_type IN ('joined', 'left')
       AND e.server_ts <= p_maintenant
     GROUP BY e.server_ts
     ORDER BY e.server_ts
  LOOP
    v_avant := ouvertes;
    -- Un left ferme d'abord une connexion ouverte avant cette seconde ; le reste annule un joined de la meme seconde ;
    -- un left sans rien d'ouvert est ignore.
    v_fermees := LEAST(g.nl, v_avant);
    ouvertes := v_avant - v_fermees + GREATEST(g.nj - (g.nl - v_fermees), 0);
    IF ouvertes = 0 THEN
      ouverte_depuis := NULL;
      IF v_avant > 0 THEN
        fermee_le := g.ts;
      END IF;
    ELSIF v_avant = 0 THEN
      ouverte_depuis := g.ts;
    END IF;
  END LOOP;
  RETURN NEXT;
END;
$function$;
COMMENT ON FUNCTION private.enseignant_connexion(uuid, uuid, timestamptz) IS
  'H2 (17/12/2026) : connexions ouvertes d''une personne a une seance a p_maintenant (regle de presence_mesure, identite en double comprise).';

-- La regle du cahier : present = une connexion ouverte, ou la derniere fermee depuis moins du delai.
CREATE OR REPLACE FUNCTION private.enseignant_present(p_session uuid, p_enseignant uuid, p_maintenant timestamptz)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce((
    SELECT c.ouvertes > 0
           OR c.fermee_le > p_maintenant
                            - pg_catalog.make_interval(secs => public.app_config_int('salle.sorties.delai_secondes', 30))
      FROM private.enseignant_connexion(p_session, p_enseignant, p_maintenant) c), false);
$function$;
COMMENT ON FUNCTION private.enseignant_present(uuid, uuid, timestamptz) IS
  'H2 (17/12/2026) : present = connexion ouverte, ou fermee depuis moins de salle.sorties.delai_secondes.';

-- Un vrai retour : present sans interruption depuis au moins le delai. Seul ce retour ferme un cycle : entrer quelques
-- secondes ne ferme plus la pre-alerte ni ne repousse l'echeance.
CREATE OR REPLACE FUNCTION private.enseignant_revenu(p_session uuid, p_enseignant uuid, p_maintenant timestamptz)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce((
    SELECT c.ouvertes > 0
           AND c.ouverte_depuis <= p_maintenant
                                   - pg_catalog.make_interval(secs => public.app_config_int('salle.sorties.delai_secondes', 30))
      FROM private.enseignant_connexion(p_session, p_enseignant, p_maintenant) c), false);
$function$;
COMMENT ON FUNCTION private.enseignant_revenu(uuid, uuid, timestamptz) IS
  'H2 (17/12/2026) : connecte sans interruption depuis au moins salle.sorties.delai_secondes (ferme un cycle de remplacement).';

-- ---------------------------------------------------------------------------------------------------------------------
-- 3. Cycle courant et echeance d'un cycle.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.remplacement_cycle(p_session uuid)
RETURNS smallint
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(pg_catalog.max(p.cycle), 0)::smallint
    FROM public.remplacements_preparation p
   WHERE p.session_id = p_session;
$function$;
COMMENT ON FUNCTION private.remplacement_cycle(uuid) IS
  'H2 (17/12/2026) : cycle courant du remplacement d''une seance (0 : aucun).';

-- Echeance de l'absence automatique d'un cycle dont la pre-alerte date de p_pre_alerte. Titulaire jamais entre avant la
-- pre-alerte : T + perte, comme avant. Sinon (il est sorti) : pre-alerte + (perte - avertissement), jamais avant
-- T + perte (cahier, point 4 c).
CREATE OR REPLACE FUNCTION private.remplacement_echeance(p_session uuid, p_pre_alerte timestamptz, p_avert integer, p_perte integer)
RETURNS timestamptz
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE
           WHEN EXISTS (SELECT 1 FROM public.session_events e
                         WHERE e.session_id = s.id AND e.profile_id = s.teacher_id
                           AND e.event_type = 'joined' AND e.server_ts < p_pre_alerte)
           THEN GREATEST(s.started_at + pg_catalog.make_interval(mins => p_perte),
                         p_pre_alerte + pg_catalog.make_interval(mins => p_perte - p_avert))
           ELSE s.started_at + pg_catalog.make_interval(mins => p_perte)
         END
    FROM public.sessions s
   WHERE s.id = p_session;
$function$;
COMMENT ON FUNCTION private.remplacement_echeance(uuid, timestamptz, integer, integer) IS
  'H2 (17/12/2026) : echeance de l''absence automatique d''un cycle (T + perte, ou pre-alerte + perte - avertissement).';

-- ---------------------------------------------------------------------------------------------------------------------
-- 4. Seance tenue (etape e) : jamais par une entree de quelques secondes.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.snt_seance_tenue(p_session uuid, p_maintenant timestamptz)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_s record;
  v_repere timestamptz;
  v_delai integer := public.app_config_int('salle.sorties.delai_secondes', 30);
  v_seuil integer := public.app_config_int('presence.seuil_present_pourcentage', 50);
  v_non_tenue integer := private.remplacement_reglage('remplacement.seance_non_tenue_minutes');
  v_ens uuid;
  v_secondes numeric := 0;
BEGIN
  SELECT s.id, s.teacher_id, s.started_at, s.ended_at, x.enseignant_remplacant_id AS remplacant
    INTO v_s
    FROM public.sessions s
    LEFT JOIN LATERAL (
      SELECT r.enseignant_remplacant_id
        FROM public.remplacements_seance r
       WHERE r.session_id = s.id
         AND r.evenement IN ('remplacement_pris', 'remplacement_designe_admin')
       ORDER BY r.cree_le DESC, r.id DESC
       LIMIT 1) x ON true
   WHERE s.id = p_session;
  IF NOT FOUND OR p_maintenant IS NULL THEN
    RETURN false;
  END IF;
  -- Le repere : T + seance_non_tenue (ou maintenant, ou la fin prevue, s'ils sont plus tot). Tout se lit a ce repere :
  -- la reponse ne change plus d'une minute a l'autre.
  v_repere := LEAST(p_maintenant, v_s.started_at + pg_catalog.make_interval(mins => v_non_tenue), v_s.ended_at);
  FOREACH v_ens IN ARRAY pg_catalog.array_remove(ARRAY[v_s.teacher_id, v_s.remplacant], NULL) LOOP
    -- Dans la salle au repere.
    IF coalesce((SELECT c.ouvertes > 0 FROM private.enseignant_connexion(p_session, v_ens, v_repere) c), false) THEN
      RETURN true;
    END IF;
    -- En train d'entrer : un jeton enseignant emis dans le delai qui precede le repere (le webhook de l'entree peut
    -- arriver une seconde apres ; le jeton est emis sous le verrou de la seance).
    IF EXISTS (SELECT 1 FROM public.video_token_grants t
                WHERE t.session_id = p_session AND t.profile_id = v_ens AND t.role = 'teacher'
                  AND t.emis_le > v_repere - pg_catalog.make_interval(secs => v_delai)
                  AND t.emis_le <= v_repere) THEN
      RETURN true;
    END IF;
    v_secondes := v_secondes + coalesce((
      SELECT m.secondes FROM private.presence_mesure(p_session, v_ens, v_s.started_at, v_repere) m), 0);
  END LOOP;
  -- Present une part suffisante du temps ecoule (meme seuil que la presence des eleves, reglage de la direction).
  RETURN v_repere > v_s.started_at
     AND v_secondes * 100 >= v_seuil * extract(epoch FROM (v_repere - v_s.started_at));
END;
$function$;
COMMENT ON FUNCTION private.snt_seance_tenue(uuid, timestamptz) IS
  'H2 (17/12/2026) : seance tenue a T + seance_non_tenue (enseignant connecte, jeton en cours, ou presence >= seuil).';

-- ---------------------------------------------------------------------------------------------------------------------
-- 5. Les anciennes lectures passent par la nouvelle (memes signatures, une seule definition de la presence).
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.remplacement_titulaire_entre(p_session_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  -- H2 (17/12/2026) : "present maintenant", plus "entre une fois".
  SELECT coalesce((
    SELECT private.enseignant_present(s.id, s.teacher_id, pg_catalog.clock_timestamp())
      FROM public.sessions s
     WHERE s.id = p_session_id), false);
$function$;

CREATE OR REPLACE FUNCTION private.snt_enseignant_entre(p_session_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  -- H2 (17/12/2026) : la seance est tenue (presence reelle), plus "un jeton a ete emis".
  SELECT private.snt_seance_tenue(p_session_id, pg_catalog.clock_timestamp());
$function$;

CREATE OR REPLACE FUNCTION private.salle_enseignant_present(p_session_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  -- H2 (17/12/2026) : connexions comptees (une reconnexion ou un second appareil ne ferment plus la porte).
  SELECT coalesce((
    SELECT c.ouvertes > 0
      FROM private.enseignant_connexion(p_session_id, private.salle_enseignant_effectif(p_session_id),
                                        pg_catalog.clock_timestamp()) c), false);
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 6. La garde des statuts : une seance deja reportee (decision ecrite sur l'objet, juste avant, meme transaction) peut
--    passer de in_progress a teacher_absent meme si un enseignant y est entre quelques secondes.
--    Le corps est relu en place (pg_get_functiondef) et seule une clause est ajoutee avant "  ) then" : son message
--    d'erreur porte une lettre accentuee, que ce fichier n'ecrit jamais (lecon de 20261123840000_accent_garde).
--    Tout le reste est garde a l'identique : SECURITY DEFINER, search_path vide, proprietaire, droits.
-- ---------------------------------------------------------------------------------------------------------------------
DO $garde_statuts$
DECLARE
  v_sig constant regprocedure := 'public.guard_session_state_transition()'::regprocedure;
  v_ancre constant text := E'new.teacher_id))))\n  ) then';
  v_ajout constant text := E'new.teacher_id)))) or\n'
    || E'    -- H2 (17/12/2026) : la seance est reportee faute de presence reelle (private.snt_seance_tenue) ; le report\n'
    || E'    -- est ecrit avant le statut, dans la meme transaction.\n'
    || E'    (old.status = ''in_progress'' and new.status = ''teacher_absent''\n'
    || E'     and exists (select 1 from public.seances_reportees r where r.session_id = new.id))\n'
    || E'  ) then';
  v_def text;
  v_n integer;
BEGIN
  v_def := pg_catalog.pg_get_functiondef(v_sig);
  IF pg_catalog.strpos(v_def, 'public.seances_reportees') > 0 THEN
    RETURN; -- deja en place
  END IF;
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, v_ancre, '')))
         / pg_catalog.length(v_ancre);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'H2 : ancre de guard_session_state_transition trouvee % fois (1 attendue)', v_n;
  END IF;
  EXECUTE pg_catalog.replace(v_def, v_ancre, v_ajout);
  IF NOT (SELECT p.prosecdef AND p.proconfig = ARRAY['search_path=""']
            FROM pg_catalog.pg_proc p WHERE p.oid = v_sig) THEN
    RAISE EXCEPTION 'H2 : guard_session_state_transition doit rester DEFINER avec search_path vide';
  END IF;
END
$garde_statuts$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 7. La sortie rapide de la tache minute.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.remplacement_auto_a_faire(p_maintenant timestamp with time zone, p_avert integer, p_alerte integer, p_non_tenue integer)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT EXISTS (
    -- a, a-bis, c, d : seance commencee depuis le plus petit seuil, pas finie (a-bis, H2 : un nouveau cycle ne
    -- s'ouvre que dans cette fenetre).
    -- e : seance commencee depuis seance_non_tenue (finie ou non), pas reportee.
    SELECT 1
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
     WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
       AND s.teacher_id IS NOT NULL
       AND ((s.started_at + pg_catalog.make_interval(mins => LEAST(p_avert, p_alerte)) <= p_maintenant
             AND s.ended_at > p_maintenant)
            OR (s.started_at + pg_catalog.make_interval(mins => p_non_tenue) <= p_maintenant
                AND NOT EXISTS (SELECT 1 FROM public.seances_reportees x WHERE x.session_id = s.id)))
  ) OR EXISTS (
    -- b : une pre-alerte du cycle courant encore ouverte, sur une seance ouverte pas finie (H2 : bornee comme la boucle
    -- b ; le statut fait passer par l'index sessions_status_ix, jamais par toutes les seances passees).
    SELECT 1
      FROM public.sessions s
      JOIN public.remplacements_preparation pa ON pa.session_id = s.id AND pa.evenement = 'pre_alerte'
     WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
       AND s.ended_at > p_maintenant
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                        WHERE x.session_id = s.id AND x.evenement = 'remplacement_inutile' AND x.cycle = pa.cycle)
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation y
                        WHERE y.session_id = s.id AND y.cycle > pa.cycle)
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = s.id)
  );
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 8. La passe de chaque minute.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.remplacement_auto_passer(p_maintenant timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_avert integer := private.remplacement_reglage('remplacement.avertissement_minutes');
  v_perte integer := private.remplacement_reglage('remplacement.perte_acces_minutes');
  v_objectif integer := private.remplacement_reglage('remplacement.debut_remplacant_minutes');
  v_s record;
  v_pret uuid;
  v_pre_alertes integer := 0;
  v_inutiles integer := 0;
  v_absences integer := 0;
  v_prises integer := 0;
  v_erreurs integer := 0;
  -- A3-bis (02/11/2026).
  v_alerte integer := private.remplacement_reglage('remplacement.alerte_direction_minutes');
  v_tardive integer := private.remplacement_reglage('remplacement.seance_tardive_minutes');
  v_alertes integer := 0;
  v_dir record;
  -- SNT (03/11/2026).
  v_non_tenue integer := private.remplacement_reglage('remplacement.seance_non_tenue_minutes');
  v_reportees integer := 0;
  v_report uuid;
  v_remplacant uuid;
  -- H2 (17/12/2026).
  v_cycle smallint;
  v_echeance timestamptz;
  v_n integer;
BEGIN
  IF p_maintenant IS NULL THEN
    RAISE EXCEPTION 'instant de reference obligatoire' USING ERRCODE = '22023';
  END IF;
  IF NOT (v_avert < v_perte AND v_perte < v_objectif) THEN
    RAISE EXCEPTION 'reglages remplacement.* incoherents' USING ERRCODE = '22023';
  END IF;
  -- HARMONISATION-A : rien dans aucune fenetre, sortie aussitot.
  IF NOT private.remplacement_auto_a_faire(p_maintenant, v_avert, v_alerte, v_non_tenue) THEN
    RETURN pg_catalog.jsonb_build_object(
      'reportees', 0, 'alertes_direction', 0,
      'pre_alertes', 0, 'inutiles', 0,
      'absences', 0, 'prises', 0, 'erreurs', 0);
  END IF;

  -- a et a-bis (H2). A partir de T + avertissement et jusqu'a la fin prevue, aucun remplacant pris, aucun cycle
  -- ouvert, titulaire non present : un cycle s'ouvre (le premier, ou le suivant apres un retour puis une nouvelle
  -- sortie). Le titulaire est prevenu de l'echeance ; pre-alerte aux enseignants candidats. Un cycle ne s'ouvre que si
  -- son echeance tombe avant la fin prevue (sinon aucun remplacant ne pourrait commencer).
  FOR v_s IN
    SELECT s.id, s.teacher_id, s.groupe_id, s.ended_at
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
     WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
       AND NOT private.session_en_fermeture(s.started_at, s.groupe_id)
       AND s.teacher_id IS NOT NULL
       AND s.started_at + pg_catalog.make_interval(mins => v_avert) <= p_maintenant
       AND s.ended_at > p_maintenant
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = s.id)
       AND NOT EXISTS (
         SELECT 1 FROM public.remplacements_preparation pa
          WHERE pa.session_id = s.id AND pa.evenement = 'pre_alerte'
            AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                             WHERE x.session_id = s.id AND x.evenement = 'remplacement_inutile'
                               AND x.cycle = pa.cycle))
     ORDER BY s.started_at, s.id
       FOR UPDATE OF s SKIP LOCKED
  LOOP
    BEGIN
      IF EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = v_s.id)
         OR EXISTS (SELECT 1 FROM public.remplacements_preparation pa
                     WHERE pa.session_id = v_s.id AND pa.evenement = 'pre_alerte'
                       AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                                        WHERE x.session_id = v_s.id AND x.evenement = 'remplacement_inutile'
                                          AND x.cycle = pa.cycle))
         OR private.enseignant_present(v_s.id, v_s.teacher_id, p_maintenant) THEN
        CONTINUE;
      END IF;
      v_echeance := private.remplacement_echeance(v_s.id, p_maintenant, v_avert, v_perte);
      IF v_echeance >= v_s.ended_at THEN
        CONTINUE;
      END IF;
      v_cycle := private.remplacement_cycle(v_s.id) + 1;
      INSERT INTO public.remplacements_preparation (session_id, evenement, cycle, cree_le)
      VALUES (v_s.id, 'pre_alerte', v_cycle, p_maintenant);
      IF v_echeance > p_maintenant THEN
        INSERT INTO public.notifications (destinataire, evenement, params, destination)
        VALUES (v_s.teacher_id, 'remplacement_avertissement',
                pg_catalog.jsonb_build_object('session_id', v_s.id, 'groupe_id', v_s.groupe_id,
                  'minutes', (pg_catalog.ceil(extract(epoch FROM (v_echeance - p_maintenant)) / 60))::integer::text,
                  'cycle', v_cycle),
                '/enseignant/journee');
      END IF;
      INSERT INTO public.notifications (destinataire, evenement, params, destination)
      SELECT p.id, 'remplacement_pre_alerte',
             pg_catalog.jsonb_build_object('session_id', v_s.id, 'cycle', v_cycle),
             '/enseignant/journee/remplacements'
        FROM public.profiles p
       WHERE p.role = 'teacher' AND p.id <> v_s.teacher_id
         AND p.account_status = 'active' AND p.deleted_at IS NULL
         AND private.remplacement_candidat(v_s.id, p.id);
      PERFORM public.log_sensitive_access('replacement_pre_alert', 'remplacements_preparation',
        v_s.id::text, pg_catalog.jsonb_build_object('session_id', v_s.id, 'automatique', true,
          'avertissement_minutes', v_avert, 'perte_acces_minutes', v_perte, 'cycle', v_cycle,
          'echeance', v_echeance));
      v_pre_alertes := v_pre_alertes + 1;
    EXCEPTION WHEN OTHERS THEN
      v_erreurs := v_erreurs + 1;
      RAISE WARNING 'pre-alerte de la seance % impossible : %', v_s.id, SQLERRM;
    END;
  END LOOP;

  -- b. Le titulaire est revenu (present sans interruption depuis le delai) pendant la pre-alerte du cycle courant :
  --    remplacement inutile pour ce cycle, l'enseignant pret de ce cycle est prevenu. Un passage de quelques secondes ne
  --    ferme rien.
  FOR v_s IN
    SELECT s.id, pa.cycle
      FROM public.sessions s
      JOIN public.remplacements_preparation pa ON pa.session_id = s.id AND pa.evenement = 'pre_alerte'
     WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
       AND s.ended_at > p_maintenant
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                        WHERE x.session_id = s.id AND x.evenement = 'remplacement_inutile' AND x.cycle = pa.cycle)
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation y
                        WHERE y.session_id = s.id AND y.cycle > pa.cycle)
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = s.id)
       AND private.enseignant_revenu(s.id, s.teacher_id, p_maintenant)
     ORDER BY s.started_at, s.id
       FOR UPDATE OF s SKIP LOCKED
  LOOP
    BEGIN
      INSERT INTO public.remplacements_preparation (session_id, evenement, cycle)
      VALUES (v_s.id, 'remplacement_inutile', v_s.cycle)
      ON CONFLICT (session_id, evenement, cycle) DO NOTHING;
      IF FOUND THEN
        INSERT INTO public.notifications (destinataire, evenement, params, destination)
        SELECT p.enseignant_id, 'remplacement_inutile',
               pg_catalog.jsonb_build_object('session_id', v_s.id, 'cycle', v_s.cycle),
               '/enseignant/journee/remplacements'
          FROM public.remplacements_preparation p
         WHERE p.session_id = v_s.id AND p.evenement = 'pret' AND p.cycle = v_s.cycle;
        v_inutiles := v_inutiles + 1;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      v_erreurs := v_erreurs + 1;
      RAISE WARNING 'fin de pre-alerte de la seance % impossible : %', v_s.id, SQLERRM;
    END;
  END LOOP;

  -- c. Echeance du cycle courant (T + perte au cycle 1 d'un titulaire jamais entre ; pre-alerte + (perte -
  --    avertissement) apres une sortie) : titulaire toujours absent. Absence automatique ; l'enseignant pret du cycle,
  --    s'il est toujours candidat, devient remplacant ; sinon l'offre reste ouverte. Les familles, les eleves et la
  --    direction sont prevenus par le declencheur des familles.
  FOR v_s IN
    SELECT s.id, s.teacher_id, pa.cycle, pa.cree_le AS pre_alerte_le
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
      JOIN public.remplacements_preparation pa ON pa.session_id = s.id AND pa.evenement = 'pre_alerte'
     WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
       AND NOT private.session_en_fermeture(s.started_at, s.groupe_id)
       AND s.teacher_id IS NOT NULL
       -- L'echeance n'est jamais avant T + perte : premier filtre, avant le calcul exact ci-dessous.
       AND s.started_at + pg_catalog.make_interval(mins => v_perte) <= p_maintenant
       -- A3-bis : seance creee moins de v_tardive minutes avant son debut.
       AND s.created_at < s.started_at - pg_catalog.make_interval(mins => v_tardive)
       AND s.ended_at > p_maintenant
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = s.id)
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                        WHERE x.session_id = s.id AND x.evenement = 'remplacement_inutile' AND x.cycle = pa.cycle)
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation y
                        WHERE y.session_id = s.id AND y.cycle > pa.cycle)
     ORDER BY s.started_at, s.id
       FOR UPDATE OF s SKIP LOCKED
  LOOP
    BEGIN
      IF private.remplacement_echeance(v_s.id, v_s.pre_alerte_le, v_avert, v_perte) > p_maintenant
         OR private.enseignant_present(v_s.id, v_s.teacher_id, p_maintenant)
         OR EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = v_s.id)
         OR EXISTS (SELECT 1 FROM public.remplacements_preparation x
                     WHERE x.session_id = v_s.id AND x.evenement = 'remplacement_inutile'
                       AND x.cycle = v_s.cycle) THEN
        CONTINUE;
      END IF;
      -- A3-bis (02/11/2026) : jamais ecarter le titulaire sans remplacant
      -- pret. Sans enseignant pret et candidat, rien n'est pose : le
      -- titulaire peut encore entrer, la preparation reste ouverte.
      SELECT p.enseignant_id INTO v_pret FROM public.remplacements_preparation p
       WHERE p.session_id = v_s.id AND p.evenement = 'pret' AND p.cycle = v_s.cycle;
      IF v_pret IS NULL OR NOT private.remplacement_candidat(v_s.id, v_pret) THEN
        CONTINUE;
      END IF;
      INSERT INTO public.remplacements_seance
        (session_id, evenement, enseignant_titulaire_id, acteur_id, cle_idempotence, origine)
      VALUES (v_s.id, 'absence_declaree', v_s.teacher_id, v_s.teacher_id,
              pg_catalog.md5('remplacement-auto-absence:' || v_s.id::text)::uuid, 'auto');
      PERFORM public.log_sensitive_access('replacement_absence_auto', 'remplacements_seance',
        v_s.id::text, pg_catalog.jsonb_build_object('session_id', v_s.id, 'automatique', true,
          'perte_acces_minutes', v_perte, 'cycle', v_s.cycle));
      v_absences := v_absences + 1;
      INSERT INTO public.remplacements_seance
        (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id,
         acteur_id, cle_idempotence, origine)
      VALUES (v_s.id, 'remplacement_pris', v_s.teacher_id, v_pret, v_pret,
              pg_catalog.md5('remplacement-auto-pris:' || v_s.id::text)::uuid, 'auto');
      PERFORM public.log_sensitive_access('replacement_claimed', 'remplacements_seance',
        v_s.id::text, pg_catalog.jsonb_build_object('session_id', v_s.id, 'automatique', true,
          'enseignant_pret', true, 'cycle', v_s.cycle));
      v_prises := v_prises + 1;
    EXCEPTION WHEN OTHERS THEN
      v_erreurs := v_erreurs + 1;
      RAISE WARNING 'absence automatique de la seance % impossible : %', v_s.id, SQLERRM;
    END;
  END LOOP;

  -- d. A3-bis (02/11/2026) : T + alerte_direction, ni le titulaire ni le remplacant ne sont presents (H2 : presents,
  --    plus "entres une fois"), et l'enseignant de la seance n'est pas sorti depuis le debut (cette sortie-la est deja
  --    signalee par private.as_sorties_enseignant : pas deux alertes pour un fait). Une notification a chaque compte de
  --    la direction, une seule fois par seance ; le courriel suit, la porte des courriels (H3) decide. Aucun verrou :
  --    rien n'est ecrit dans la seance.
  FOR v_s IN
    SELECT s.id, s.teacher_id, s.started_at, g.libelle, g.timezone_iana,
           pg_catalog.btrim(coalesce(t.first_name, '') || ' ' || coalesce(t.last_name, '')) AS enseignant
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
      LEFT JOIN public.profiles t ON t.id = s.teacher_id
     WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
       AND NOT private.session_en_fermeture(s.started_at, s.groupe_id)
       AND s.teacher_id IS NOT NULL
       AND s.started_at + pg_catalog.make_interval(mins => v_alerte) <= p_maintenant
       AND s.ended_at > p_maintenant
       AND NOT private.enseignant_present(s.id, s.teacher_id, p_maintenant)
       AND NOT coalesce(private.enseignant_present(s.id, (
             SELECT r.enseignant_remplacant_id FROM public.remplacements_seance r
              WHERE r.session_id = s.id
                AND r.evenement IN ('remplacement_pris', 'remplacement_designe_admin')
              ORDER BY r.cree_le DESC, r.id DESC
              LIMIT 1), p_maintenant), false)
       AND NOT EXISTS (
         SELECT 1 FROM private.enseignant_connexion(
                  s.id, private.c29_enseignant_effectif_session(s.id), p_maintenant) c
          WHERE c.fermee_le >= s.started_at)
     ORDER BY s.started_at, s.id
  LOOP
    BEGIN
      FOR v_dir IN
        SELECT p.id, h.timezone
          FROM public.profiles p
          LEFT JOIN public.households h ON h.id = p.household_id
         WHERE p.role = 'admin' AND p.deleted_at IS NULL AND p.account_status = 'active'
           AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
      LOOP
        -- PUSH-1 (07/11/2026) : l'alerte dans l'application (et en push), une fois par seance et par personne. Posee
        -- d'abord et comptee (H2) : depuis H3, la porte des courriels la pose aussi et ne cree plus de courriel.
        BEGIN
          v_n := private.push1_ajouter(v_dir.id, 'remplacement_personne_en_salle',
            pg_catalog.jsonb_build_object('session_id', v_s.id, 'portee', 'direction'),
            '/admin/operations/planning', v_s.id::text);
          v_alertes := v_alertes + coalesce(v_n, 0);
        EXCEPTION WHEN OTHERS THEN
          PERFORM private.push1_journaliser('remplacement_personne_en_salle', v_s.id::text, SQLSTATE);
        END;
        PERFORM public.courriel_enfiler(
          'classes', 'remplacement_personne_en_salle',
          public.courriel_adresse_profil(v_dir.id), v_dir.id,
          pg_catalog.jsonb_build_object(
            'session_id', v_s.id,
            'classe', v_s.libelle,
            'enseignant', nullif(v_s.enseignant, ''),
            'debut_local', pg_catalog.to_char(
              v_s.started_at AT TIME ZONE coalesce(v_dir.timezone, v_s.timezone_iana, 'UTC'),
              'YYYY-MM-DD"T"HH24:MI:SS')),
          'a3bis-alerte:' || v_s.id::text || ':' || v_dir.id::text);
      END LOOP;
    EXCEPTION WHEN OTHERS THEN
      v_erreurs := v_erreurs + 1;
      RAISE WARNING 'alerte a la direction pour la seance % impossible : %', v_s.id, SQLERRM;
    END;
  END LOOP;

  -- e. SNT (03/11/2026) : T + seance_non_tenue, la seance n'est pas tenue (H2 : presence reelle,
  --    private.snt_seance_tenue ; une entree de quelques secondes ne la tient plus). Le report est ecrit (une ligne, une
  --    seule fois), puis la seance passe en teacher_absent ; la classe et la direction sont prevenues. Le verrou de la
  --    seance est celui sous lequel le jeton enseignant est emis ; la tenue est revue apres.
  FOR v_s IN
    SELECT s.id, s.teacher_id, s.groupe_id, s.started_at, g.libelle, g.timezone_iana,
           pg_catalog.btrim(coalesce(t.first_name, '') || ' ' || coalesce(t.last_name, '')) AS enseignant
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
      LEFT JOIN public.profiles t ON t.id = s.teacher_id
     WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
       AND NOT private.session_en_fermeture(s.started_at, s.groupe_id)
       AND s.teacher_id IS NOT NULL
       AND s.started_at + pg_catalog.make_interval(mins => v_non_tenue) <= p_maintenant
       AND NOT EXISTS (SELECT 1 FROM public.seances_reportees x WHERE x.session_id = s.id)
     ORDER BY s.started_at, s.id
       FOR UPDATE OF s SKIP LOCKED
  LOOP
    BEGIN
      IF private.snt_seance_tenue(v_s.id, p_maintenant) THEN
        CONTINUE;
      END IF;
      -- H2 : le report d'abord (la garde des statuts le lit), puis le statut ; un echec annule les deux.
      v_report := NULL;
      INSERT INTO public.seances_reportees (session_id, groupe_id, enseignant_titulaire_id)
      VALUES (v_s.id, v_s.groupe_id, v_s.teacher_id)
      ON CONFLICT (session_id) DO NOTHING
      RETURNING id INTO v_report;
      IF v_report IS NULL THEN
        CONTINUE;
      END IF;
      UPDATE public.sessions SET status = 'teacher_absent'
       WHERE id = v_s.id AND status IN ('planned', 'preflight', 'in_progress');
      IF NOT FOUND THEN
        RAISE EXCEPTION 'statut de la seance % deja change', v_s.id;
      END IF;
      v_remplacant := NULL;
      SELECT r.enseignant_remplacant_id INTO v_remplacant
        FROM public.remplacements_seance r
       WHERE r.session_id = v_s.id
         AND r.evenement IN ('remplacement_pris', 'remplacement_designe_admin')
       ORDER BY r.cree_le DESC, r.id DESC
       LIMIT 1;
      PERFORM private.notifier_classe(
        v_s.groupe_id, 'seance_reportee',
        p_session := v_s.id, p_instant := v_s.started_at,
        p_enseignants := CASE WHEN v_remplacant IS NULL THEN NULL ELSE ARRAY[v_remplacant] END);
      -- La direction : la porte des courriels (H3) en fait une notification "seance_reportee" de portee direction
      -- (cloche et push), sans courriel ; aucun second appel ici.
      FOR v_dir IN
        SELECT p.id, h.timezone
          FROM public.profiles p
          LEFT JOIN public.households h ON h.id = p.household_id
         WHERE p.role = 'admin' AND p.deleted_at IS NULL AND p.account_status = 'active'
           AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
      LOOP
        PERFORM public.courriel_enfiler(
          'classes', 'seance_reportee_direction',
          public.courriel_adresse_profil(v_dir.id), v_dir.id,
          pg_catalog.jsonb_build_object(
            'session_id', v_s.id,
            'classe', v_s.libelle,
            'enseignant', nullif(v_s.enseignant, ''),
            'minutes', v_non_tenue::text,
            'debut_local', pg_catalog.to_char(
              v_s.started_at AT TIME ZONE coalesce(v_dir.timezone, v_s.timezone_iana, 'UTC'),
              'YYYY-MM-DD"T"HH24:MI:SS')),
          'snt-report:' || v_s.id::text || ':' || v_dir.id::text);
      END LOOP;
      PERFORM public.log_sensitive_access('seance_reportee_auto', 'seances_reportees',
        v_report::text, pg_catalog.jsonb_build_object('session_id', v_s.id, 'automatique', true,
          'seance_non_tenue_minutes', v_non_tenue, 'remplacant_pris', v_remplacant IS NOT NULL));
      v_reportees := v_reportees + 1;
    EXCEPTION WHEN OTHERS THEN
      v_erreurs := v_erreurs + 1;
      RAISE WARNING 'report de la seance non tenue % impossible : %', v_s.id, SQLERRM;
    END;
  END LOOP;

  RETURN pg_catalog.jsonb_build_object(
    'reportees', v_reportees,
    'alertes_direction', v_alertes,
    'pre_alertes', v_pre_alertes, 'inutiles', v_inutiles,
    'absences', v_absences, 'prises', v_prises, 'erreurs', v_erreurs);
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 9. L'enseignant pret, au cycle courant.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.remplacement_choisir_pret(p_session_id uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_deja uuid;
  v_o record;
  v_cycle smallint;
BEGIN
  -- CALENDRIER-ET-PAUSES (13/11/2026) : une seance mise de cote par une fermeture ne se remplace pas.
  IF EXISTS (SELECT 1 FROM public.sessions s
              WHERE s.id = p_session_id
                AND (s.deleted_at IS NOT NULL OR private.session_en_fermeture(s.started_at, s.groupe_id))) THEN
    RETURN NULL;
  END IF;
  -- H2 (17/12/2026) : tout se lit au cycle courant.
  v_cycle := private.remplacement_cycle(p_session_id);
  SELECT p.enseignant_id INTO v_deja FROM public.remplacements_preparation p
   WHERE p.session_id = p_session_id AND p.evenement = 'pret' AND p.cycle = v_cycle;
  IF v_deja IS NOT NULL THEN
    RETURN v_deja;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.remplacements_preparation p
                  WHERE p.session_id = p_session_id AND p.evenement = 'pre_alerte' AND p.cycle = v_cycle)
     OR EXISTS (SELECT 1 FROM public.remplacements_preparation p
                 WHERE p.session_id = p_session_id AND p.evenement = 'remplacement_inutile' AND p.cycle = v_cycle)
     OR EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = p_session_id) THEN
    RETURN NULL;
  END IF;
  SELECT o.* INTO v_o
    FROM (SELECT pg_catalog.array_agg(c.enseignant_id) AS e, pg_catalog.array_agg(c.rang) AS r,
                 pg_catalog.array_agg(c.recu_le) AS t
            FROM private.remplacements_prets_candidats c
           WHERE c.session_id = p_session_id AND c.cycle = v_cycle) c
    CROSS JOIN LATERAL private.remplacement_ordre(c.e, c.r, c.t) o;
  IF NOT coalesce(v_o.tranche, false) THEN
    RETURN NULL;
  END IF;
  INSERT INTO public.remplacements_preparation (session_id, evenement, enseignant_id, cycle)
  VALUES (p_session_id, 'pret', v_o.meilleur, v_cycle);
  PERFORM public.log_sensitive_access('replacement_ready', 'remplacements_preparation',
    p_session_id::text,
    pg_catalog.jsonb_build_object('session_id', p_session_id, 'rang', v_o.meilleur_rang, 'cycle', v_cycle));
  RETURN v_o.meilleur;
END;
$function$;

CREATE OR REPLACE FUNCTION public.se_declarer_pret_remplacement(p_session_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_session public.sessions%ROWTYPE;
  v_moi uuid := auth.uid();
  v_retenu uuid;
  v_o record;
  v_cycle smallint;
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() = 'teacher', false) THEN
    RAISE EXCEPTION 'RemplacementNonAutorise' USING ERRCODE = '42501';
  END IF;
  IF p_session_id IS NULL THEN
    RAISE EXCEPTION 'RemplacementParametresInvalides' USING ERRCODE = '22023';
  END IF;
  -- Verrou par seance : deux "pret" simultanes se suivent ici.
  SELECT * INTO v_session FROM public.sessions WHERE id = p_session_id FOR UPDATE;
  -- H2 (17/12/2026) : le cycle courant, lu sous le verrou.
  v_cycle := private.remplacement_cycle(p_session_id);
  -- Deja tranche : retenu ou deja retenu, comme avant.
  SELECT p.enseignant_id INTO v_retenu FROM public.remplacements_preparation p
   WHERE p.session_id = p_session_id AND p.evenement = 'pret' AND p.cycle = v_cycle;
  IF v_retenu IS NOT NULL THEN
    RETURN pg_catalog.jsonb_build_object('etat',
      CASE WHEN v_retenu = v_moi THEN 'retenu' ELSE 'dejaRetenu' END);
  END IF;
  IF v_session.id IS NULL
     OR v_session.deleted_at IS NOT NULL
     OR v_session.status NOT IN ('planned', 'preflight', 'in_progress')
     OR v_session.ended_at <= pg_catalog.now()
     OR NOT EXISTS (SELECT 1 FROM public.remplacements_preparation p
                     WHERE p.session_id = p_session_id AND p.evenement = 'pre_alerte' AND p.cycle = v_cycle)
     OR EXISTS (SELECT 1 FROM public.remplacements_preparation p
                 WHERE p.session_id = p_session_id AND p.evenement = 'remplacement_inutile' AND p.cycle = v_cycle)
     OR EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = p_session_id)
     OR NOT private.remplacement_candidat(p_session_id, v_moi) THEN
    RETURN pg_catalog.jsonb_build_object('etat', 'fermee');
  END IF;
  -- HARMONISATION-A : le candidat est inscrit avec son rang (un second appel,
  -- a la fin du compte a rebours, n'ecrit rien de plus), puis on tranche.
  INSERT INTO private.remplacements_prets_candidats (session_id, enseignant_id, rang, cycle)
  VALUES (p_session_id, v_moi, private.remplacement_rang(p_session_id, v_moi), v_cycle)
  ON CONFLICT (session_id, enseignant_id, cycle) DO NOTHING;
  v_retenu := private.remplacement_choisir_pret(p_session_id);
  IF v_retenu IS NOT NULL THEN
    RETURN pg_catalog.jsonb_build_object('etat',
      CASE WHEN v_retenu = v_moi THEN 'retenu' ELSE 'dejaRetenu' END);
  END IF;
  SELECT o.* INTO v_o
    FROM (SELECT pg_catalog.array_agg(c.enseignant_id) AS e, pg_catalog.array_agg(c.rang) AS r,
                 pg_catalog.array_agg(c.recu_le) AS t
            FROM private.remplacements_prets_candidats c
           WHERE c.session_id = p_session_id AND c.cycle = v_cycle) c
    CROSS JOIN LATERAL private.remplacement_ordre(c.e, c.r, c.t) o;
  RETURN pg_catalog.jsonb_build_object('etat', 'enAttente', 'sessionId', p_session_id,
    'finFenetre', v_o.fin_fenetre, 'enTete', v_o.meilleur = v_moi);
END;
$function$;

CREATE OR REPLACE FUNCTION private.remplacement_fenetres_passer()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_a record;
  v_n integer := 0;
  v_fenetre interval := private.remplacement_fenetre();
BEGIN
  FOR v_a IN
    SELECT a.absence_id, a.session_id
      FROM private.remplacements_acceptations a
     WHERE a.absence_id = (
             SELECT r.id FROM public.remplacements_seance r
              WHERE r.session_id = a.session_id
              ORDER BY r.cree_le DESC, r.id DESC LIMIT 1)
     GROUP BY a.absence_id, a.session_id
    HAVING min(a.recu_le) + v_fenetre <= pg_catalog.clock_timestamp()
       AND min(a.recu_le) > pg_catalog.clock_timestamp() - interval '1 day'
  LOOP
    BEGIN
      PERFORM 1 FROM public.sessions s WHERE s.id = v_a.session_id FOR UPDATE;
      IF private.remplacement_choisir(v_a.absence_id) IS NOT NULL THEN
        v_n := v_n + 1;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE WARNING 'REMPLACEMENT-TEMPS-REEL : filet, seance % non tranchee (SQLSTATE %)',
        v_a.session_id, SQLSTATE;
    END;
  END LOOP;
  -- HARMONISATION-A : les pre-alertes encore ouvertes, sans "pret" retenu,
  -- dont la fenetre est finie. Chaque seance est isolee. H2 (17/12/2026) : les
  -- candidats du cycle courant seulement.
  FOR v_a IN
    SELECT c.session_id
      FROM private.remplacements_prets_candidats c
     WHERE c.cycle = (SELECT pg_catalog.max(m.cycle) FROM public.remplacements_preparation m
                       WHERE m.session_id = c.session_id)
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation p
                        WHERE p.session_id = c.session_id AND p.cycle = c.cycle
                          AND p.evenement IN ('pret', 'remplacement_inutile'))
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = c.session_id)
     GROUP BY c.session_id
    HAVING min(c.recu_le) + v_fenetre <= pg_catalog.clock_timestamp()
       AND min(c.recu_le) > pg_catalog.clock_timestamp() - interval '1 day'
  LOOP
    BEGIN
      PERFORM 1 FROM public.sessions s WHERE s.id = v_a.session_id FOR UPDATE;
      IF private.remplacement_choisir_pret(v_a.session_id) IS NOT NULL THEN
        v_n := v_n + 1;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE WARNING 'HARMONISATION-A : filet, pre-alerte % non tranchee (SQLSTATE %)',
        v_a.session_id, SQLSTATE;
    END;
  END LOOP;
  RETURN v_n;
END;
$function$;

CREATE OR REPLACE FUNCTION public.offres_remplacement()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_moi uuid := auth.uid();
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() = 'teacher', false) THEN
    RAISE EXCEPTION 'RemplacementNonAutorise' USING ERRCODE = '42501';
  END IF;
  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'seance_id', o.session_id, 'groupe_id', o.groupe_id, 'classe', o.libelle,
             'numero_dans_famille', o.numero, 'debut', o.started_at, 'fin', o.ended_at,
             'nb_eleves', o.nb_eleves, 'etat', o.etat)
           ORDER BY o.started_at, o.session_id)
    FROM (
      -- Les offres : le dernier evenement de remplacements_seance.
      SELECT s.id AS session_id, g.id AS groupe_id, g.libelle, n.numero, s.started_at, s.ended_at,
             (SELECT count(*)::integer FROM public.session_participants sp
               WHERE sp.session_id = s.id AND sp.role = 'student' AND sp.deleted_at IS NULL) AS nb_eleves,
             CASE WHEN dernier.evenement = 'absence_declaree' THEN 'ouverte'
                  WHEN dernier.enseignant_remplacant_id = v_moi THEN 'prise_par_moi'
                  ELSE 'prise_par_un_collegue' END AS etat
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
      LEFT JOIN app_private.classes_numerotees() n ON n.groupe_id = g.id
      CROSS JOIN LATERAL (
        SELECT r.evenement, r.enseignant_titulaire_id, r.enseignant_remplacant_id
        FROM public.remplacements_seance r
        WHERE r.session_id = s.id
        ORDER BY r.cree_le DESC, r.id DESC LIMIT 1
      ) dernier
      WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
        AND s.ended_at > pg_catalog.now()
        AND dernier.enseignant_titulaire_id <> v_moi
        AND (dernier.enseignant_remplacant_id = v_moi
             OR (private.remplacant_eligible_sans_genre(s.id, v_moi) AND private.remplacant_libre_a_l_heure(s.id, v_moi)))
      UNION ALL
      -- La preparation : pre-alerte du cycle courant ouverte (H2, 17/12/2026), aucun evenement de remplacement.
      SELECT s.id, g.id, g.libelle, n.numero, s.started_at, s.ended_at,
             (SELECT count(*)::integer FROM public.session_participants sp
               WHERE sp.session_id = s.id AND sp.role = 'student' AND sp.deleted_at IS NULL),
             CASE WHEN pret.enseignant_id IS NULL THEN 'preparation'
                  WHEN pret.enseignant_id = v_moi THEN 'pret_moi'
                  ELSE 'pret_collegue' END
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
      JOIN public.remplacements_preparation pa ON pa.session_id = s.id AND pa.evenement = 'pre_alerte'
           AND pa.cycle = (SELECT pg_catalog.max(m.cycle) FROM public.remplacements_preparation m
                            WHERE m.session_id = s.id)
      LEFT JOIN public.remplacements_preparation pret
             ON pret.session_id = s.id AND pret.evenement = 'pret' AND pret.cycle = pa.cycle
      LEFT JOIN app_private.classes_numerotees() n ON n.groupe_id = g.id
      WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
        AND s.ended_at > pg_catalog.now()
        AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                         WHERE x.session_id = s.id AND x.evenement = 'remplacement_inutile'
                           AND x.cycle = pa.cycle)
        AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = s.id)
        AND s.teacher_id <> v_moi
        AND (pret.enseignant_id = v_moi OR private.remplacement_candidat(s.id, v_moi))
    ) o), '[]'::jsonb);
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 10. La sortie signalee a la direction : meme lecture de la presence (une reconnexion n'est plus une sortie).
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.as_sorties_enseignant(p_maintenant timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_maintenant timestamptz := coalesce(p_maintenant, pg_catalog.clock_timestamp());
  v_delai integer := public.app_config_int('salle.sorties.delai_secondes', 30);
  v_s record;
  v_ens uuid;
  v_c record;
  v_depart bigint;
  v_secondes integer;
  v_id uuid;
  v_classe text;
  v_enseignant text;
  v_n integer := 0;
BEGIN
  FOR v_s IN
    SELECT s.id, s.groupe_id, s.started_at
      FROM public.sessions s
     WHERE s.deleted_at IS NULL
       AND s.session_type IN ('standard', 'child')
       AND s.status IN ('preflight', 'in_progress')
       AND v_maintenant >= s.started_at AND v_maintenant <= s.ended_at
  LOOP
    v_ens := private.c29_enseignant_effectif_session(v_s.id);
    CONTINUE WHEN v_ens IS NULL;
    -- H2 (17/12/2026) : les connexions comptees (private.enseignant_connexion) ; plus la seule derniere ligne.
    SELECT c.ouvertes, c.fermee_le INTO v_c
      FROM private.enseignant_connexion(v_s.id, v_ens, v_maintenant) c;
    -- Jamais entre (le circuit du remplacement s'en charge), ou present : rien.
    CONTINUE WHEN v_c.ouvertes > 0 OR v_c.fermee_le IS NULL OR v_c.fermee_le < v_s.started_at;
    v_secondes := pg_catalog.floor(extract(epoch FROM v_maintenant - v_c.fermee_le))::integer;
    CONTINUE WHEN v_secondes < v_delai;
    SELECT e.id INTO v_depart
      FROM public.session_events e
     WHERE e.session_id = v_s.id AND e.profile_id = v_ens AND e.event_type = 'left'
       AND e.server_ts = v_c.fermee_le
     ORDER BY e.id DESC
     LIMIT 1;
    PERFORM pg_catalog.pg_advisory_xact_lock(
      pg_catalog.hashtextextended('sortie_enseignant:' || v_s.id::text, 0));
    -- Deja signalee par l'application (elle signale puis sort l'enseignant), ou deja vue.
    CONTINUE WHEN EXISTS (
      SELECT 1 FROM public.sorties_enseignant_salle x
       WHERE x.session_id = v_s.id
         AND (x.depart_evenement_id = v_depart
              OR x.note_le >= v_c.fermee_le - pg_catalog.make_interval(secs => v_delai + 30)));
    v_id := NULL;
    INSERT INTO public.sorties_enseignant_salle
      (session_id, enseignant_id, secondes, note_le, detectee_par, depart_evenement_id)
    VALUES (v_s.id, v_ens, greatest(v_secondes, 1), v_maintenant, 'serveur', v_depart)
    ON CONFLICT (depart_evenement_id) WHERE depart_evenement_id IS NOT NULL DO NOTHING
    RETURNING id INTO v_id;
    CONTINUE WHEN v_id IS NULL;
    SELECT nullif(pg_catalog.btrim(g.libelle), '') INTO v_classe FROM public.groupes g WHERE g.id = v_s.groupe_id;
    SELECT nullif(pg_catalog.btrim(coalesce(t.first_name, '') || ' ' || coalesce(t.last_name, '')), '')
      INTO v_enseignant FROM public.profiles t WHERE t.id = v_ens;
    PERFORM private.push1_ajouter(d, 'enseignant_sorti_salle',
      pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
        'portee', 'direction', 'classe', v_classe, 'enseignant', v_enseignant,
        'session_id', v_s.id, 'secondes', v_secondes, 'detectee_par', 'serveur')),
      '/admin/operations/planning', 'sortie_enseignant:' || v_id::text)
      FROM private.gp_direction_alertes() d;
    v_n := v_n + 1;
  END LOOP;
  RETURN v_n;
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 11. Droits : les fonctions nouvelles ne s'appellent que depuis le serveur.
-- ---------------------------------------------------------------------------------------------------------------------
REVOKE ALL ON FUNCTION private.enseignant_connexion(uuid, uuid, timestamptz) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.enseignant_present(uuid, uuid, timestamptz) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.enseignant_revenu(uuid, uuid, timestamptz) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.remplacement_cycle(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.remplacement_echeance(uuid, timestamptz, integer, integer) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.snt_seance_tenue(uuid, timestamptz) FROM PUBLIC, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- 12. Empreintes : un commentaire de fonction qui porte md5_functiondef (F86) suit le corps installe.
-- ---------------------------------------------------------------------------------------------------------------------
DO $empreinte$
DECLARE
  v_f pg_catalog.regprocedure;
  v_com text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.remplacement_auto_passer(timestamp with time zone)'::pg_catalog.regprocedure,
    'private.remplacement_auto_a_faire(timestamp with time zone,integer,integer,integer)'::pg_catalog.regprocedure,
    'private.remplacement_choisir_pret(uuid)'::pg_catalog.regprocedure,
    'public.se_declarer_pret_remplacement(uuid)'::pg_catalog.regprocedure,
    'private.remplacement_fenetres_passer()'::pg_catalog.regprocedure,
    'public.offres_remplacement()'::pg_catalog.regprocedure,
    'private.remplacement_titulaire_entre(uuid)'::pg_catalog.regprocedure,
    'private.snt_enseignant_entre(uuid)'::pg_catalog.regprocedure,
    'private.salle_enseignant_present(uuid)'::pg_catalog.regprocedure,
    'private.as_sorties_enseignant(timestamp with time zone)'::pg_catalog.regprocedure,
    'public.guard_session_state_transition()'::pg_catalog.regprocedure
  ] LOOP
    v_com := pg_catalog.obj_description(v_f, 'pg_proc');
    IF v_com ~ 'md5_functiondef=[0-9a-f]{32}' THEN
      EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f,
        pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9a-f]{32}',
          'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(v_f))));
    END IF;
  END LOOP;
END
$empreinte$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 13. Postflight : corps installes, index et cle en place, aucun droit d'execution ouvert aux roles de l'API.
-- ---------------------------------------------------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
BEGIN
  IF pg_catalog.to_regclass('public.remplacements_preparation_cycle_unique') IS NULL
     OR pg_catalog.to_regclass('public.remplacements_preparation_unique') IS NOT NULL THEN
    RAISE EXCEPTION 'H2 postflight : index des cycles absent ou ancien index encore la';
  END IF;
  IF (SELECT pg_catalog.array_length(i.indkey::smallint[], 1) FROM pg_catalog.pg_index i
       WHERE i.indexrelid = 'private.remplacements_prets_candidats_pkey'::regclass) IS DISTINCT FROM 3 THEN
    RAISE EXCEPTION 'H2 postflight : la cle des candidats ne porte pas le cycle';
  END IF;
  FOREACH v_f IN ARRAY ARRAY[
    'private.enseignant_connexion(uuid,uuid,timestamp with time zone)',
    'private.enseignant_present(uuid,uuid,timestamp with time zone)',
    'private.enseignant_revenu(uuid,uuid,timestamp with time zone)',
    'private.remplacement_cycle(uuid)',
    'private.remplacement_echeance(uuid,timestamp with time zone,integer,integer)',
    'private.snt_seance_tenue(uuid,timestamp with time zone)',
    'private.remplacement_auto_passer(timestamp with time zone)',
    'private.remplacement_auto_a_faire(timestamp with time zone,integer,integer,integer)',
    'private.remplacement_choisir_pret(uuid)',
    'private.remplacement_fenetres_passer()',
    'private.as_sorties_enseignant(timestamp with time zone)'] LOOP
    IF pg_catalog.has_function_privilege('anon', pg_catalog.to_regprocedure(v_f), 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', pg_catalog.to_regprocedure(v_f), 'EXECUTE') THEN
      RAISE EXCEPTION 'H2 postflight : % est executable par un role de l''API', v_f;
    END IF;
  END LOOP;
  IF pg_catalog.has_function_privilege('anon', 'public.se_declarer_pret_remplacement(uuid)'::regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.offres_remplacement()'::regprocedure, 'EXECUTE') THEN
    RAISE EXCEPTION 'H2 postflight : une RPC des enseignants est ouverte a anon';
  END IF;
END
$postflight$;
