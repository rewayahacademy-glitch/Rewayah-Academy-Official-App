-- COURS INDIVIDUEL, VALEURS DU 23/12/2026 (directeur : "C'est 3 seances de 45 minutes max pour $79 pour enfants, 85 pour
-- adultes."). Remplace les valeurs de depart du 22/12 (un seul prix, 2 seances de 30 minutes). Aucun cours individuel
-- n'est ouvert en production le 23/12 : ces valeurs ne servent qu'aux cours a venir, un cours cree garde son prix.
--
--   1. un prix pour un adulte (85 $), a cote du prix de depart (79 $, celui d'un enfant desormais) ;
--   2. 3 seances par semaine, 45 minutes, et 45 minutes au plus dans le reglage. Une valeur deja changee par la
--      direction n'est pas touchee ;
--   3. la direction lit les deux prix de depart ;
--   4. l'offre est publique, comme les tarifs des classes : le site et l'inscription lisent ces reglages, sans compte.
--
-- La paie ne change pas (45 % enfant, 47 % adulte, ramene aux heures du cours). Rejouable : une
-- seconde fois, aucun reglage ne change.

DO $avant$
DECLARE
  v record;
BEGIN
  FOR v IN SELECT * FROM (VALUES
      ('private.individuel_reglages_valider()', '5bc817c3ddc1fe9c595b7831e4a0ab24'),
      ('private.ind_prix(uuid,date)', '9773faebe184b431bdd4de3d6a5684cf'),
      ('public.cours_individuel(uuid,bigint)', '896314b98e18d64513fc8551b86e15bf'),
      ('public.tarifs_publics()', 'bae9adcff4a3567946d9b101c7a69df5')) x(f, md5) LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = pg_catalog.to_regprocedure(v.f)
                      AND (pg_catalog.md5(p.prosrc) = v.md5 OR p.prosrc LIKE '%prix_mensuel_adulte_mineur%'
                           OR p.prosrc LIKE '%offre_individuelle%')) THEN
      RAISE EXCEPTION 'cours individuel : % n''est pas dans l''etat attendu', v.f;
    END IF;
  END LOOP;
END
$avant$;

-- 1. Les bornes des reglages.
CREATE OR REPLACE FUNCTION private.individuel_reglages_valider()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v numeric := CASE WHEN pg_catalog.jsonb_typeof(NEW.value) = 'number' THEN (NEW.value #>> '{}')::numeric END;
BEGIN
  IF v IS NULL OR v <> pg_catalog.trunc(v)
     OR (NEW.key IN ('individuel.prix_mensuel_mineur', 'individuel.prix_mensuel_adulte_mineur')
         AND v NOT BETWEEN 1000 AND 100000)
     OR (NEW.key = 'individuel.duree_minutes' AND v NOT BETWEEN 15 AND 45)
     OR (NEW.key = 'individuel.seances_par_semaine' AND v NOT BETWEEN 1 AND 7) THEN
    RAISE EXCEPTION 'reglage % hors bornes', NEW.key USING ERRCODE = '22023';
  END IF;
  RETURN NEW;
END;
$function$;

-- 2. Les valeurs, posees une seule fois : tant que le prix adulte n'existe pas. Rejouee, la migration ne touche plus aucun
-- reglage, meme si la direction a remis 30 minutes ou 2 seances. A la premiere fois, une valeur qu'elle a deja changee
-- reste la sienne.
DO $valeurs$
BEGIN
  IF EXISTS (SELECT 1 FROM public.app_config WHERE key = 'individuel.prix_mensuel_adulte_mineur') THEN
    RETURN;
  END IF;
  INSERT INTO public.app_config (key, value) VALUES ('individuel.prix_mensuel_adulte_mineur', '8500'::jsonb);
  UPDATE public.app_config SET value = '45'::jsonb WHERE key = 'individuel.duree_minutes' AND value = '30'::jsonb;
  UPDATE public.app_config SET value = '3'::jsonb WHERE key = 'individuel.seances_par_semaine' AND value = '2'::jsonb;
END
$valeurs$;

-- 3. L'offre, lue a un seul endroit : la direction, le site et l'inscription disent les memes valeurs.
CREATE OR REPLACE FUNCTION private.offre_individuelle()
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
    'prixEnfantMineur', public.app_config_int('individuel.prix_mensuel_mineur', 7900),
    'prixAdulteMineur', public.app_config_int('individuel.prix_mensuel_adulte_mineur', 8500),
    'dureeMinutes', public.app_config_int('individuel.duree_minutes', 45),
    'seancesParSemaine', public.app_config_int('individuel.seances_par_semaine', 3));
$function$;
REVOKE ALL ON FUNCTION private.offre_individuelle() FROM PUBLIC, anon, authenticated, service_role;

-- Sans prix pose sur le cours, le prix de depart de son public.
CREATE OR REPLACE FUNCTION private.ind_prix(p_groupe uuid, p_jour date)
 RETURNS bigint
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  -- Le prix en vigueur ce jour-la ; avant le premier prix pose, ce premier prix ; sans aucun prix, le reglage.
  SELECT coalesce(
    (SELECT x.prix_mineur FROM private.prix_cours_individuel x
      WHERE x.groupe_id = p_groupe AND x.effet_le <= p_jour ORDER BY x.effet_le DESC LIMIT 1),
    (SELECT x.prix_mineur FROM private.prix_cours_individuel x
      WHERE x.groupe_id = p_groupe ORDER BY x.effet_le LIMIT 1),
    (SELECT public.app_config_int('individuel.prix_mensuel_adulte_mineur', 8500)::bigint FROM public.groupes g
      WHERE g.id = p_groupe AND g.type_public = 'adulte'),
    public.app_config_int('individuel.prix_mensuel_mineur', 7900)::bigint);
$function$;

CREATE OR REPLACE FUNCTION public.cours_individuel(p_classe uuid, p_prix_mineur bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_mois date := pg_catalog.date_trunc('month', pg_catalog.now())::date;
  v_pol public.politiques_commerciales := private.pai_politique_au(pg_catalog.now()::date);
  v_prix bigint;
  v_suivant private.prix_cours_individuel;
  v_minutes integer;
  v_seances integer;
  v_taux bigint;
BEGIN
  IF NOT private.ind_direction() THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  END IF;
  -- Sans classe : les valeurs de depart d'un nouveau cours.
  IF p_classe IS NULL THEN
    RETURN pg_catalog.jsonb_build_object(
      'devise', v_pol.devise,
      'prix_mineur', public.app_config_int('individuel.prix_mensuel_mineur', 7900),
      'prix_adulte_mineur', public.app_config_int('individuel.prix_mensuel_adulte_mineur', 8500),
      'duree_minutes', public.app_config_int('individuel.duree_minutes', 45),
      'seances_par_semaine', public.app_config_int('individuel.seances_par_semaine', 3));
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.groupes g WHERE g.id = p_classe AND g.format = 'individuel') THEN
    RETURN NULL;
  END IF;
  v_prix := coalesce(p_prix_mineur, private.ind_prix(p_classe, v_mois));
  SELECT * INTO v_suivant FROM private.prix_cours_individuel x
   WHERE x.groupe_id = p_classe AND x.effet_le > v_mois ORDER BY x.effet_le LIMIT 1;
  SELECT count(*)::integer, sum(coalesce(c.duree_minutes::integer,
           CASE g.type_public WHEN 'adulte' THEN public.app_config_int('seance.duree_minutes_adulte', 90)
                              ELSE public.app_config_int('seance.duree_minutes_enfant', 60) END))::integer
    INTO v_seances, v_minutes
    FROM public.groupe_creneaux c JOIN public.groupes g ON g.id = c.groupe_id
   WHERE c.groupe_id = p_classe;
  v_taux := private.ind_taux_heure(p_classe, v_pol.version, v_prix);
  RETURN pg_catalog.jsonb_build_object(
    'classe_id', p_classe,
    'devise', v_pol.devise,
    'prix_mineur', v_prix,
    'prix_suivant_mineur', CASE WHEN v_suivant.prix_mineur IS DISTINCT FROM v_prix THEN v_suivant.prix_mineur END,
    'prix_suivant_le', CASE WHEN v_suivant.prix_mineur IS DISTINCT FROM v_prix THEN v_suivant.effet_le END,
    'effet_le', private.ind_effet(p_classe),
    'seances_par_semaine', v_seances,
    'minutes_par_semaine', v_minutes,
    'enseignant_heure_mineur', v_taux);
END;
$function$;

-- 4. Lecture publique : aucune donnee de personne.
CREATE OR REPLACE FUNCTION public.tarifs_publics()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_jour date := private.fac_aujourdhui();
  v_courante public.politiques_commerciales := private.fac_politique_au(v_jour);
  v_suivante public.politiques_commerciales;
BEGIN
  -- Fonction volontairement publique : elle ne lit aucune donnee de personne,
  -- seulement la politique deja publiee.
  IF v_courante.version IS NULL THEN
    RETURN pg_catalog.jsonb_build_object('courante', NULL, 'suivante', NULL);
  END IF;
  SELECT p.* INTO v_suivante FROM public.politiques_commerciales p
   WHERE p.date_effet > v_jour ORDER BY p.date_effet ASC LIMIT 1;
  RETURN pg_catalog.jsonb_build_object(
    'courante', private.pub_tarifs_politique(v_courante),
    'suivante', CASE WHEN v_suivante.version IS NULL THEN NULL
                     ELSE private.pub_tarifs_politique(v_suivante) END,
    -- Le cours individuel (23/12/2026), dans la devise de la politique en vigueur, hors taxes.
    'individuel', private.offre_individuelle());
END;
$function$;

DO $apres$
DECLARE
  v jsonb := public.tarifs_publics() -> 'individuel';
BEGIN
  IF v IS NULL OR (v ->> 'prixAdulteMineur') IS NULL OR (v ->> 'dureeMinutes')::integer > 45
     OR NOT pg_catalog.has_function_privilege('anon', 'public.tarifs_publics()', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'private.offre_individuelle()', 'EXECUTE') THEN
    RAISE EXCEPTION 'cours individuel : etat final inattendu (%)', v;
  END IF;
END
$apres$;
