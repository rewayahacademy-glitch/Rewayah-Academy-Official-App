-- INSCRIPTION-MESURE (P2-F de l'audit A1, relevé R50 du 11/12/2026 : 73 comptes sans profil,
-- et personne ne sait à quelle étape ces personnes s'arrêtent).
--
-- Constat : tout ce qui précède le compte est invisible (audit AUTH-EMAILS 07 §2.1) ; les
-- journaux d'authentification s'effacent en quelques jours. Cette migration donne au serveur
-- un journal d'entonnoir, SANS donnée personnelle :
--
--   - une ligne par passage d'étape : le nom de l'étape (liste blanche), l'heure du SERVEUR,
--     un identifiant de visite tiré au hasard sur l'appareil (jamais une empreinte, jamais un
--     cookie tiers), le compte quand la personne est connectée, « navigateur intégré »
--     oui/non, la langue de l'écran ;
--   - jamais un nom, une adresse électronique, un numéro de téléphone, une adresse IP, un
--     texte saisi : la fonction n'a aucun paramètre qui puisse en porter (nom d'étape connu,
--     identifiant, booléen, langue à trois valeurs) ;
--   - écriture par `inscription_etape_noter`, ouverte à `anon` (avant le compte) et à
--     `authenticated`, avec un plafond de débit ; refus net d'une étape inconnue ;
--   - lecture réservée à la direction (politique RLS et `inscription_entonnoir`) ;
--   - aucun effacement ni modification possible depuis le client (aucun droit, aucune
--     politique d'écriture) ; la purge à 90 jours (audit 07 §2.2) n'est PAS dans ce lot.
--
-- Plafond de débit (réemploie `public.rate_limits`, seau à fuite comme
-- `message_images_octets_debit`, 20261210212000) :
--   - global : 6 000 points par heure, 1 point par événement (seau `entonnoir:global`, UNE
--     ligne, jamais effacée) : une inondation ne grossit pas la base au-delà de ce plafond ;
--   - par visite : 80 événements par heure, compté dans le journal lui-même (index
--     visite + date), sans créer une ligne de seau par visiteur inconnu.
-- Un événement refusé par le plafond rend `false` sans erreur : la mesure ne gêne jamais
-- l'écran de la personne.
--
-- Additive : une table, deux fonctions publiques, une privée. Aucun effacement, aucune donnée
-- existante touchée. Pas de BEGIN/COMMIT de premier niveau.

CREATE TABLE IF NOT EXISTS public.inscription_evenements (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  cree_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  etape text NOT NULL CHECK (pg_catalog.length(etape) BETWEEN 1 AND 40 AND etape ~ '^[a-z_]+$'),
  visite uuid NOT NULL,
  -- Pas de clé étrangère vers auth.users (elle imposerait un effacement en cascade que ce
  -- lot s'interdit), comme `inscription_brouillons`.
  compte uuid,
  integre boolean NOT NULL DEFAULT false,
  langue text CHECK (langue IS NULL OR langue IN ('fr', 'en', 'ar'))
);

CREATE INDEX IF NOT EXISTS inscription_evenements_visite_idx
  ON public.inscription_evenements (visite, cree_le);
CREATE INDEX IF NOT EXISTS inscription_evenements_date_idx
  ON public.inscription_evenements (cree_le);

ALTER TABLE public.inscription_evenements ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.inscription_evenements FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.inscription_evenements TO authenticated;

CREATE POLICY inscription_evenements_direction_lit ON public.inscription_evenements
  FOR SELECT TO authenticated
  USING (coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false));

COMMENT ON TABLE public.inscription_evenements IS
  'INSCRIPTION-MESURE : un passage d''etape du parcours d''inscription, sans donnee personnelle (etape de la liste blanche, visite au hasard, compte eventuel, navigateur integre, langue). Ecrite par inscription_etape_noter seulement ; lue par la direction.';

-- La liste blanche des étapes, dans l'ordre d'affichage. Source unique : l'écriture la
-- vérifie, la lecture la déroule. Groupes : entree (page d'accueil, mode, code, connexion),
-- questionnaire (avant le compte), inscription (après le compte), suite (profil, créneau).
CREATE OR REPLACE FUNCTION private.inscription_etapes()
RETURNS TABLE (etape text, rang integer, groupe text)
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $function$
  SELECT v.etape, v.rang, v.groupe
    FROM (VALUES
      ('accueil_vue', 10, 'entree'),
      ('mode_courriel', 20, 'entree'),
      ('mode_google', 30, 'entree'),
      ('courriel_envoye', 40, 'entree'),
      ('code_saisi', 50, 'entree'),
      ('code_refuse', 55, 'entree'),
      ('connexion_reussie', 60, 'entree'),
      ('q_accueil', 100, 'questionnaire'),
      ('q_garde', 105, 'questionnaire'),
      ('q_enseigner', 110, 'questionnaire'),
      ('q_pour_qui', 115, 'questionnaire'),
      ('q_prenom', 120, 'questionnaire'),
      ('q_age', 125, 'questionnaire'),
      ('q_genre', 130, 'questionnaire'),
      ('q_famille', 135, 'questionnaire'),
      ('q_niveau', 140, 'questionnaire'),
      ('q_lecture', 145, 'questionnaire'),
      ('q_memorise', 150, 'questionnaire'),
      ('q_detail', 155, 'questionnaire'),
      ('q_objectif', 160, 'questionnaire'),
      ('q_depart', 165, 'questionnaire'),
      ('q_langue', 170, 'questionnaire'),
      ('q_langue_secours', 175, 'questionnaire'),
      ('q_chemin', 180, 'questionnaire'),
      ('q_recap', 185, 'questionnaire'),
      ('i_usage', 200, 'inscription'),
      ('i_identite', 210, 'inscription'),
      ('i_genre', 220, 'inscription'),
      ('i_telephone', 230, 'inscription'),
      ('i_recapitulatif', 240, 'inscription'),
      ('profil_cree', 300, 'suite'),
      ('creneau_choisi', 310, 'suite')
    ) AS v(etape, rang, groupe);
$function$;

REVOKE ALL ON FUNCTION private.inscription_etapes() FROM PUBLIC, anon, authenticated;

-- Note un passage d'étape. Ouverte à `anon` : la personne n'a pas encore de compte.
-- Rend vrai si la ligne est écrite, faux si un plafond de débit l'écarte (jamais d'erreur
-- pour un plafond : la mesure ne gêne pas l'écran) ; lève 22023 pour une étape inconnue ou
-- une visite absente.
CREATE OR REPLACE FUNCTION public.inscription_etape_noter(
  p_etape text,
  p_visite uuid,
  p_integre boolean DEFAULT false,
  p_langue text DEFAULT NULL
)
RETURNS boolean
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_seau constant text := 'entonnoir:global';
  v_plafond constant real := 6000;
  v_fuite_par_seconde constant real := 6000.0 / 3600.0;
  v_par_visite constant integer := 80;
  v_maintenant timestamptz;
  v_niveau real;
  v_quand timestamptz;
  v_deja integer;
BEGIN
  IF p_etape IS NULL
     OR NOT EXISTS (SELECT 1 FROM private.inscription_etapes() l WHERE l.etape = p_etape) THEN
    RAISE EXCEPTION 'etape inconnue' USING ERRCODE = '22023';
  END IF;
  IF p_visite IS NULL THEN
    RAISE EXCEPTION 'visite requise' USING ERRCODE = '22023';
  END IF;

  -- Plafond par visite : 80 événements dans l'heure, comptés dans le journal.
  SELECT pg_catalog.count(*) INTO v_deja
    FROM public.inscription_evenements e
   WHERE e.visite = p_visite
     AND e.cree_le > pg_catalog.clock_timestamp() - interval '1 hour';
  IF v_deja >= v_par_visite THEN
    RETURN false;
  END IF;

  -- Plafond global : seau à fuite, 6 000 points par heure, une ligne de rate_limits.
  INSERT INTO public.rate_limits (bucket, tokens, updated_at)
  VALUES (v_seau, 0, pg_catalog.clock_timestamp())
  ON CONFLICT (bucket) DO NOTHING;

  SELECT r.tokens, r.updated_at INTO v_niveau, v_quand
    FROM public.rate_limits r
   WHERE r.bucket = v_seau
     FOR UPDATE;

  -- L'heure est lue APRES le verrou : updated_at ne recule jamais.
  v_maintenant := GREATEST(pg_catalog.clock_timestamp(), v_quand);
  v_niveau := GREATEST(
    0,
    v_niveau - GREATEST(0, EXTRACT(EPOCH FROM (v_maintenant - v_quand)))::real
      * v_fuite_par_seconde
  );
  IF v_niveau + 1 > v_plafond THEN
    UPDATE public.rate_limits
       SET tokens = v_niveau, updated_at = v_maintenant
     WHERE bucket = v_seau;
    RETURN false;
  END IF;
  UPDATE public.rate_limits
     SET tokens = v_niveau + 1, updated_at = v_maintenant
   WHERE bucket = v_seau;

  INSERT INTO public.inscription_evenements (etape, visite, compte, integre, langue)
  VALUES (
    p_etape,
    p_visite,
    v_uid,
    coalesce(p_integre, false),
    CASE WHEN p_langue IN ('fr', 'en', 'ar') THEN p_langue ELSE NULL END
  );
  RETURN true;
END;
$function$;

-- L'entonnoir, pour la direction : par étape, les personnes distinctes (une visite, ou le
-- compte quand la visite en a un) vues sur 7 et 30 jours, dont en navigateur intégré, dont
-- connectées. Une ligne par étape de la liste blanche, même à zéro.
CREATE OR REPLACE FUNCTION public.inscription_entonnoir()
RETURNS TABLE (
  etape text,
  rang integer,
  groupe text,
  visites_7j integer,
  visites_30j integer,
  integre_30j integer,
  comptes_30j integer
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  END IF;
  RETURN QUERY
  WITH ev AS (
    SELECT e.etape AS et, e.visite AS vi, e.compte AS co, e.integre AS ig, e.cree_le AS quand
      FROM public.inscription_evenements e
     WHERE e.cree_le > pg_catalog.now() - interval '30 days'
  ), par_visite AS (
    SELECT x.vi,
           (pg_catalog.array_agg(x.co ORDER BY x.quand) FILTER (WHERE x.co IS NOT NULL))[1] AS co
      FROM ev x
     GROUP BY x.vi
  ), personnes AS (
    SELECT x.et,
           coalesce(pv.co::text, pv.vi::text) AS qui,
           x.quand,
           x.ig,
           (pv.co IS NOT NULL) AS avec_compte
      FROM ev x
      JOIN par_visite pv ON pv.vi = x.vi
  )
  SELECT l.etape,
         l.rang,
         l.groupe,
         (pg_catalog.count(DISTINCT p.qui)
            FILTER (WHERE p.quand > pg_catalog.now() - interval '7 days'))::integer,
         (pg_catalog.count(DISTINCT p.qui))::integer,
         (pg_catalog.count(DISTINCT p.qui) FILTER (WHERE p.ig))::integer,
         (pg_catalog.count(DISTINCT p.qui) FILTER (WHERE p.avec_compte))::integer
    FROM private.inscription_etapes() l
    LEFT JOIN personnes p ON p.et = l.etape
   GROUP BY l.etape, l.rang, l.groupe
   ORDER BY l.rang;
END;
$function$;

REVOKE ALL ON FUNCTION public.inscription_etape_noter(text, uuid, boolean, text) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.inscription_entonnoir() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.inscription_etape_noter(text, uuid, boolean, text) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.inscription_entonnoir() TO authenticated;

DO $agent_ro$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    EXECUTE 'REVOKE ALL ON FUNCTION public.inscription_etape_noter(text, uuid, boolean, text) FROM agent_ro';
    EXECUTE 'REVOKE ALL ON FUNCTION public.inscription_entonnoir() FROM agent_ro';
    EXECUTE 'REVOKE ALL ON public.inscription_evenements FROM agent_ro';
  END IF;
END;
$agent_ro$;

COMMENT ON FUNCTION public.inscription_etape_noter(text, uuid, boolean, text) IS
  'INSCRIPTION-MESURE : note un passage d''etape (liste blanche private.inscription_etapes). Ouverte a anon : la personne n''a pas encore de compte. Aucun texte libre. Plafond : 80 par visite et par heure, 6 000 par heure au total (seau a fuite entonnoir:global dans rate_limits). Faux au-dela, 22023 pour une etape inconnue.';
COMMENT ON FUNCTION public.inscription_entonnoir() IS
  'INSCRIPTION-MESURE : l''entonnoir pour la direction, par etape, sur 7 et 30 jours (personnes distinctes). 42501 hors direction.';
