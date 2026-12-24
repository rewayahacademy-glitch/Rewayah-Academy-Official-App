-- NOS PRIX, PART DE L'ENSEIGNANT PAR PUBLIC (directeur, 23 et 24/12/2026).
--
-- LE DEFAUT. « Nos prix, en toute transparence » dit aux familles que l'enseignant recoit 47 % pour tous. La regle en
-- vigueur est 45 % pour un enfant, 47 % pour un adulte, depuis le 01/12/2026 (public.politique_paie_effet : la paie de
-- la v2.3.0 vaut avant sa date commerciale, le 01/01/2027). private.rp_repartition_json lit la version commerciale
-- (v2.2.0 en decembre), jamais la version de la paie ; et elle ne rend qu'une part, sans dire le public.
--
-- CE QUE FAIT CE FICHIER : une seule fonction, private.rp_repartition_json(date).
--   1. la repartition rendue est celle de la version qui paie l'enseignant ce jour-la (private.pai_politique_au), quand
--      elle en a une ; sinon le choix d'avant, a l'identique ;
--   2. deux cles de plus, lues dans public.politique_part_enseignant pour la meme version : partEnseignantEnfant et
--      partEnseignantAdulte, en pour mille (nulles si la version n'en porte pas).
--
-- CE QUE CE FICHIER NE FAIT PAS : aucune ligne ecrite, aucun pourcentage modifie, aucun prix, aucune facture, aucune paie.
-- La repartition de la v2.3.0 (enseignant 46 %, la moyenne pour 50 enfants et 50 adultes) est deja en base.
--
-- L'application lit les deux cles si elles sont la : ce fichier peut s'installer avant ou apres elle. Rejouable.
-- Scenario : supabase/tests/scenarios_politique_famille.sql.
-- PREREQUIS : 20261031100000, 20261211143000, 20261211210000.

DO $avant$
BEGIN
  IF pg_catalog.to_regprocedure('private.pai_politique_au(date)') IS NULL
     OR pg_catalog.to_regclass('public.politique_part_enseignant') IS NULL THEN
    RAISE EXCEPTION 'NOS PRIX : la politique de la paie est absente, installer d''abord 20261211210000';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                  WHERE p.oid = pg_catalog.to_regprocedure('private.rp_repartition_json(date)')
                    AND (pg_catalog.md5(p.prosrc) = 'ebc94e08659863ad2708d3bf19809989'
                         OR p.prosrc LIKE '%partEnseignantEnfant%')) THEN
    RAISE EXCEPTION 'NOS PRIX : private.rp_repartition_json(date) n''est pas dans l''etat attendu';
  END IF;
END
$avant$;

CREATE OR REPLACE FUNCTION private.rp_repartition_json(p_jour date)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
           'politiqueVersion', r.politique_version,
           -- La date a partir de laquelle cette repartition vaut : celle de la paie quand elle est anticipee.
           'dateEffet', pg_catalog.to_char(coalesce(paie.date_effet, p.date_effet), 'YYYY-MM-DD'),
           'baseElevesEnfants', r.base_eleves_enfants,
           'baseElevesAdultes', r.base_eleves_adultes,
           'partEnseignantEnfant', x.part_enfant_pour_mille,
           'partEnseignantAdulte', x.part_adulte_pour_mille,
           'postes', (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                               'poste', e ->> 'poste',
                               'pourMille', (e ->> 'pour_mille')::integer) ORDER BY o)
                        FROM pg_catalog.jsonb_array_elements(r.postes) WITH ORDINALITY AS y(e, o)))
    FROM public.repartitions_paiement r
    JOIN public.politiques_commerciales p ON p.version = r.politique_version
    LEFT JOIN private.pai_politique_au(p_jour) paie ON paie.version = r.politique_version
    LEFT JOIN public.politique_part_enseignant x ON x.politique_version = r.politique_version
   ORDER BY (paie.version IS NOT NULL) DESC,
            (p.date_effet <= p_jour) DESC,
            CASE WHEN p.date_effet <= p_jour THEN p.date_effet END DESC,
            p.date_effet ASC
   LIMIT 1;
$function$;

ALTER FUNCTION private.rp_repartition_json(date) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.rp_repartition_json(date) FROM PUBLIC, anon, authenticated, service_role, agent_ro;
COMMENT ON FUNCTION private.rp_repartition_json(date) IS
  'NOS PRIX (24/12/2026) : la repartition montree aux familles, celle de la version qui paie l''enseignant ce jour-la (private.pai_politique_au), a defaut celle de la version commerciale ; avec la part de l''enseignant par public. Privee, lue par public.politique_commerciale_famille.';

DO $apres$
DECLARE
  j jsonb := private.rp_repartition_json(DATE '2026-12-24');
BEGIN
  IF EXISTS (SELECT 1 FROM public.politique_paie_effet e WHERE e.politique_version = 'v2.3.0')
     AND ((j ->> 'partEnseignantEnfant')::integer IS DISTINCT FROM 450
          OR (j ->> 'partEnseignantAdulte')::integer IS DISTINCT FROM 470
          OR j ->> 'politiqueVersion' IS DISTINCT FROM 'v2.3.0') THEN
    RAISE EXCEPTION 'NOS PRIX : la page ne lit pas 45 %% pour un enfant et 47 %% pour un adulte (%)', j;
  END IF;
  IF pg_catalog.has_function_privilege('authenticated', 'private.rp_repartition_json(date)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'private.rp_repartition_json(date)', 'EXECUTE') THEN
    RAISE EXCEPTION 'NOS PRIX : aide privee executable par un client';
  END IF;
END
$apres$;
