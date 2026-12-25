-- PRIX MINIMUM (25/12/2026) : un prix special que la carte refuserait n'est plus accorde.
-- Un mois sous private.rch_minimum_carte() ne peut pas se payer par carte : la direction lit le refus BO004, qui propose
-- l'acces offert. Une reduction en pourcentage n'est refusee que si le prix du mois est connu : pour un eleve sans classe qui
-- veut un cours individuel, il ne l'est pas encore. Un prix deja accorde n'est pas touche.
-- Aucune donnee de personne ecrite. Mots d'effacement : aucun. Rejouable : oui. A installer apres 20261226390100, dans n'importe
-- quel ordre avec 20261226390220 a 390250. Must-pass : supabase/tests/scenarios_s1b_prix_minimum.sql.

-- Une ressource occupee plus de 5 secondes : tout s'arrete, rien n'est installe, on relance.
SET LOCAL lock_timeout = '5s';
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.rch_minimum_carte()') IS NULL THEN
    RAISE EXCEPTION 'S1b : installer d''abord 20261226390100 (la bonne somme)';
  END IF;
END
$preflight$;

-- Outil de la migration (ne vit que le temps de la session), le meme que 20261203000000.
CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_fonction regprocedure, p_ancre text, p_neuf text)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_fonction);
  v_n integer;
  v_com text;
BEGIN
  IF pg_catalog.strpos(v_def, p_neuf) > 0 AND (pg_catalog.strpos(p_neuf, p_ancre) > 0 OR pg_catalog.strpos(v_def, p_ancre) = 0) THEN
    RETURN;  -- deja remplace : rejeu sans effet
  END IF;
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, p_ancre, '')))
         / pg_catalog.length(p_ancre);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'PAIEMENT S1 : ancre trouvee % fois dans % : %', v_n, p_fonction, pg_catalog.left(p_ancre, 120);
  END IF;
  EXECUTE pg_catalog.replace(v_def, p_ancre, p_neuf);
  v_com := pg_catalog.obj_description(p_fonction, 'pg_proc');
  IF v_com LIKE '%md5_functiondef=%' THEN
    v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p_fonction)));
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', p_fonction, v_com);
  END IF;
END;
$$;

-- Le prix du mois de cet eleve, vide s'il n'est pas connu : sans classe, il veut un cours individuel, dont le prix se fixe a
-- l'ouverture du cours.
CREATE OR REPLACE FUNCTION private.fac_tarif_connu(p_profil uuid, p_mois date) RETURNS bigint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT private.fac_tarif_profil(p_profil, p) FROM private.fac_politique_au(p_mois) p
   WHERE p.version IS NOT NULL
     AND (private.vt_en_classe(p_profil) IS NOT NULL
          OR NOT (EXISTS (SELECT 1 FROM public.student_profiles s WHERE s.profile_id = p_profil AND s.format_souhaite = 'individuel')
                  OR EXISTS (SELECT 1 FROM public.demandes_horaires_famille d
                              WHERE d.eleve_id = p_profil AND d.etat = 'envoyee' AND d.format = 'individuel')));
$f$;
REVOKE ALL ON FUNCTION private.fac_tarif_connu(uuid, date) FROM public, anon, authenticated, service_role;

SELECT pg_temp.remplacer('public.accorder_tarif_particulier(uuid,text,integer,bigint,date,text)',
$a$  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('bourses', 0));$a$,
$b$  IF p_nature = 'prix_special' THEN
    v_tarif := coalesce(v_tarif, private.fac_tarif_connu(p_profil, v_mois));
    IF coalesce(v_montant, CASE WHEN v_tarif > 0 THEN v_tarif - ((v_tarif * v_pour_mille + 500) / 1000) END)
         < private.rch_minimum_carte() THEN
      RAISE EXCEPTION 'prix trop bas : une carte le refuse ; pour ne rien faire payer, accorder un acces offert'
        USING ERRCODE = 'BO004';
    END IF;
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('bourses', 0));$b$);
