-- « À terminer » de l'enseignant se lit vingt séances à la fois (LISTES-SANS-FIN, point 5, 25/12/2026).
--
-- L'application demandait trois lectures (les points à écrire, les cahiers en attente, leurs échéances), chacune tout d'un coup, pour
-- en montrer trois sur l'accueil. Une seule fonction les remplace : public.enseignant_a_terminer_page.
--   * Les mêmes séances (private.seances_a_terminer, la règle de la paie et de Qualité), dans le même ordre : les points d'abord,
--     puis les cahiers, la plus ancienne en tête. Le point tient lieu de cahier : une séance n'a qu'une ligne.
--   * Avec la page : le nombre de toutes, les classes qui attendent (Mes classes), et ce qui date de moins de deux jours (la grande
--     carte de l'accueil), que la première page ne porte pas forcément puisque la plus ancienne vient en tête.
-- Les trois anciennes fonctions restent pour les applications déjà ouvertes.
--
-- Aucune donnée écrite. Rejouable. Scénario : supabase/tests/scenarios_seances_a_terminer.sql.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.seances_a_terminer(uuid)') IS NULL THEN
    RAISE EXCEPTION 'installer d''abord 20261226398930, rien n''est changé';
  END IF;
END
$preflight$;

CREATE OR REPLACE FUNCTION public.enseignant_a_terminer_page(p_curseur text DEFAULT NULL, p_taille integer DEFAULT 20)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_moi uuid := auth.uid();
  v_taille integer := least(greatest(coalesce(p_taille, 20), 1), 100);
  v_rang integer;
  v_debut timestamptz;
  v_id uuid;
BEGIN
  IF NOT coalesce(v_moi IS NOT NULL AND public.app_account_valid() AND public.app_role() = 'teacher', false) THEN
    RAISE EXCEPTION 'a terminer : l''enseignant seulement' USING ERRCODE = '42501';
  END IF;
  IF p_curseur IS NOT NULL THEN
    BEGIN
      SELECT pg_catalog.split_part(c.cle, '|', 1)::integer, pg_catalog.split_part(c.cle, '|', 2)::timestamptz, c.id
        INTO v_rang, v_debut, v_id
        FROM private.ge_curseur_lire(p_curseur) c;
    EXCEPTION WHEN OTHERS THEN
      RAISE EXCEPTION 'curseur illisible' USING ERRCODE = '22023';
    END;
  END IF;

  RETURN (
    -- La règle ne rend une séance sans cahier dû que si son point est attendu : il n'est redemandé que pour les autres.
    WITH dues AS MATERIALIZED (
      SELECT a.seance, a.classe, a.debut,
             CASE WHEN NOT a.cahier OR private.point_seance_attendu(a.seance) THEN 1 ELSE 2 END AS rang
        FROM private.seances_a_terminer(v_moi) a
       WHERE a.enseignant = v_moi
    ), page AS MATERIALIZED (
      SELECT d.*, pg_catalog.row_number() OVER (ORDER BY d.rang, d.debut, d.seance) AS n
        FROM dues d
       WHERE p_curseur IS NULL OR (d.rang, d.debut, d.seance) > (v_rang, v_debut, v_id)
       ORDER BY d.rang, d.debut, d.seance
       LIMIT v_taille + 1
    )
    SELECT pg_catalog.jsonb_build_object(
      'lignes', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                                   'session_id', p.seance, 'geste', CASE p.rang WHEN 1 THEN 'point' ELSE 'cahier' END,
                                   'debut', p.debut, 'groupe_id', p.classe, 'classe', g.libelle) ORDER BY p.n)
                            FROM page p JOIN public.groupes g ON g.id = p.classe
                           WHERE p.n <= v_taille), '[]'::jsonb),
      'total', (SELECT pg_catalog.count(*) FROM dues),
      'suivant', (SELECT private.ge_curseur_coder(
                           p.rang || '|' || pg_catalog.to_char(p.debut AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'), p.seance)
                    FROM page p
                   WHERE p.n = v_taille AND EXISTS (SELECT 1 FROM page q WHERE q.n > v_taille)),
      'taille', v_taille,
      'classes', coalesce((SELECT pg_catalog.jsonb_object_agg(c.classe, pg_catalog.jsonb_build_object('point', c.point, 'cahier', c.cahier))
                             FROM (SELECT d.classe, pg_catalog.bool_or(d.rang = 1) AS point, pg_catalog.bool_or(d.rang = 2) AS cahier
                                     FROM dues d GROUP BY d.classe) c), '{}'::jsonb),
      -- La règle de chacune : son cahier libère-t-il sa paie, ou celle de la semaine (avant la coupure) ?
      'recentes', coalesce((SELECT pg_catalog.jsonb_object_agg(d.seance, d.debut >= private.cahier_c3_coupure())
                              FROM dues d WHERE d.debut >= pg_catalog.now() - interval '2 days'), '{}'::jsonb)));
END;
$function$;
COMMENT ON FUNCTION public.enseignant_a_terminer_page(text, integer) IS
  '« A terminer » de l''enseignant connecte : les seances qui attendent leur point (en tete) ou leur cahier, la plus ancienne d''abord, vingt a la fois. Rend lignes, total, curseur de la suite, les classes concernees, et les seances de moins de deux jours avec leur regle (vrai : une seance, un cahier).';
REVOKE ALL ON FUNCTION public.enseignant_a_terminer_page(text, integer) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.enseignant_a_terminer_page(text, integer) TO authenticated;
