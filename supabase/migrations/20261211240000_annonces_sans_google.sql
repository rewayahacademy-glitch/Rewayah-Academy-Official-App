-- ANNONCES-SANS-GOOGLE (directeur, 11/12/2026) : Google Traduction est desactive (cout). Une annonce de
-- l'application s'affiche dans la langue ou elle a ete ecrite, pour tout le monde. Prevaut sur la regle 6 de
-- DECISION-ANNONCES-NOTIFS-2026-11-21.md (traduction automatique).
--
-- LIVRE ICI (CREATE OR REPLACE et UPDATE seulement) :
--   1. le declencheur d'insertion ne met plus les annonces en file de traduction ;
--   2. les traductions encore « a_faire » passent a « originale » : plus rien n'attend, et la tache
--      `courriels-envoi` (qui se reveillait pour elles) ne se reveille plus pour rien ;
--   3. `com_mes_annonces(integer, timestamptz, text, boolean)` rend toujours l'original : titre et texte tels
--      qu'ecrits, `traduite` = faux, `titre_original` / `texte_original` identiques. Les cles du contrat restent
--      (les applications deja installees ne cassent pas).
--
-- LAISSE EN PLACE, INUTILISE (aucune table ni donnee supprimee) : la table `com_annonce_traductions` et ses
-- lignes, les fonctions `com_annonce_traductions_reserver` et `com_annonce_traduction_consigner`, la commande
-- de la tache `courriels-envoi` (20261130977000), le secret `GOOGLE_TRADUCTION_CLE` des fonctions Edge (a retirer
-- par le directeur ou le pilote : plus rien ne le lit).
--
-- MOTS D'EFFACEMENT : ZERO. Sans BEGIN ni COMMIT de premier niveau. Aucune donnee de personne.

CREATE OR REPLACE FUNCTION private.com_annonce_traduction_enfiler()
RETURNS trigger LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $function$
BEGIN
  -- ANNONCES-SANS-GOOGLE : plus de traduction ; l'annonce reste dans sa langue d'ecriture.
  RETURN NULL;
END;
$function$;

UPDATE public.com_annonce_traductions
   SET etat = 'originale', reserve_le = NULL, maj_le = pg_catalog.clock_timestamp()
 WHERE etat = 'a_faire';

CREATE OR REPLACE FUNCTION public.com_mes_annonces(
  p_limite integer, p_avant timestamptz DEFAULT NULL, p_langue text DEFAULT NULL,
  p_fermees boolean DEFAULT false)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $function$
DECLARE
  v_moi uuid;
  v_maintenant timestamptz := pg_catalog.clock_timestamp();
  v_limite integer := LEAST(GREATEST(coalesce(p_limite, 20), 1), 50);
  v_liste jsonb;
  v_nb integer;
  v_suite timestamptz;
BEGIN
  v_moi := private.com_annonce_lecteur();

  WITH page AS (
    SELECT x.id, x.titre, x.texte, x.diffusee_le,
           coalesce(f.fermee, false) AS fermee
      FROM public.com_annonces x
      LEFT JOIN public.com_annonce_fermetures f
        ON f.annonce_id = x.id AND f.profile_id = v_moi
     WHERE x.groupe_id IS NULL
       AND x.diffusee_le <= v_maintenant
       AND x.diffusee_le > v_maintenant - interval '90 days'
       AND (p_avant IS NULL OR x.diffusee_le < p_avant)
       AND (coalesce(p_fermees, false) OR NOT coalesce(f.fermee, false))
       AND private.com_annonce_generale_lisible(x.id, x.audience)
     ORDER BY x.diffusee_le DESC, x.id DESC
     LIMIT v_limite + 1
  ), rendue AS (
    SELECT p.*, pg_catalog.row_number() OVER (ORDER BY p.diffusee_le DESC, p.id DESC) AS rang
      FROM page p
  )
  SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'id', r.id,
           'titre', r.titre,
           'texte', r.texte,
           'titre_original', r.titre,
           'texte_original', r.texte,
           'langue_originale', NULL,
           'traduite', false,
           'publiee_le', r.diffusee_le,
           'vue', EXISTS (SELECT 1 FROM public.com_annonce_lectures l
                           WHERE l.annonce_id = r.id AND l.profile_id = v_moi),
           'fermee', r.fermee)
           ORDER BY r.rang) FILTER (WHERE r.rang <= v_limite),
         pg_catalog.count(*),
         pg_catalog.max(r.diffusee_le) FILTER (WHERE r.rang = v_limite)
    INTO v_liste, v_nb, v_suite
    FROM rendue r;

  RETURN pg_catalog.jsonb_build_object(
    'annonces', coalesce(v_liste, '[]'::jsonb),
    'suite', CASE WHEN v_nb > v_limite THEN pg_catalog.to_jsonb(v_suite) ELSE 'null'::jsonb END);
END;
$function$;
