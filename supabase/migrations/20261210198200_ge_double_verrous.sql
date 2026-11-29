-- GE V1-DOUBLE-VERROUS (29/11/2026) : deux defauts mineurs du geste "Profil en double" (20261210198100, decision K11),
-- trouves et reproduits par une relecture independante.
--
-- 1. Interblocage. public.retirer_profil_double verrouillait le foyer et les deux profils (private.ge_verrouiller :
--    verrou consultatif puis la ligne FOR UPDATE), puis les commandes de recharge du double, puis la facturation des
--    mois touches. Les autres ecrivains de la famille vont dans l'autre sens (releve fait sur les definitions
--    installees, identiques en production le 29/11) :
--      - le webhook public.recharge_evenement_stripe prend d'abord la commande (FOR UPDATE), ecrit ensuite le
--        portefeuille (cles etrangeres vers le foyer et vers le profil beneficiaire), puis appelle
--        private.fac_emettre_facture ;
--      - private.fac_emettre_facture prend d'abord le verrou de facturation du foyer et du mois, puis ecrit la facture
--        (cles etrangeres vers le foyer et le profil).
--    Une cle etrangere pose un FOR KEY SHARE sur la ligne visee, que le FOR UPDATE du geste refuse : deux sessions en
--    parallele donnaient "deadlock detected" (la victime est annulee en entier, aucune donnee faussee, mais un passage
--    de facturation victime echoue en entier). Le commentaire "une commande qui change d'etat attend la fin du geste"
--    etait faux.
--    Nouvel ordre, le meme que ces ecrivains :
--      0. le verrou consultatif du foyer seul ('ge:foyer:<id>', celui de private.ge_verrouiller). Ecart assume a la
--         consigne du pilote, qui placait tout le foyer apres la facturation : les gestes de la direction
--         (public.ajouter_eleve_groupe et les autres) prennent ce verrou, et l'entree en classe peut emettre la
--         facture du mois sous ce verrou (declencheur groupe_membres_premier_paiement, reglage
--         paiement.premier_avant_cours) ; sans lui en premier, un placement dans la meme famille au meme moment
--         s'interbloquerait avec le geste. Ni le webhook ni la facturation ne prennent ce verrou ;
--      1. les commandes de recharge EN COURS de la famille, du double et du garde (FOR UPDATE, identifiant croissant).
--         Toute la famille, et pas seulement le double : un webhook sur une commande du seul garde touche le profil
--         du garde avant de prendre le verrou de facturation ;
--      2. la facturation de chaque mois facture au double (mois croissants) ;
--      3. le foyer puis les deux profils (private.ge_verrouiller : les lignes FOR UPDATE en dernier).
--    L'etat est relu apres tous les verrous : si le foyer du double, un mois facture au double ou une commande en
--    cours a change entre-temps, refus etat_incompatible avec etat = etat_change (code commun du contrat, que l'ecran
--    sait traduire ; on ne prend jamais un verrou dans le mauvais ordre).
-- 2. rangARevoir incomplet (private.ge_double_effets) : il ne comparait qu'avec le profil garde. Un troisieme enfant de
--    la famille, de rang plus eleve le meme mois, perd lui aussi un rang. On compare desormais avec toutes les
--    factures non annulees de la famille pour ce mois (meme household_id, hors le double), pour les factures du
--    double qui seront annulees. rangARevoir reste la liste des mois (l'ecran la lit telle quelle) ; la nouvelle cle
--    rangARevoirProfils rend, pour chaque mois, les identifiants des profils concernes. Rien n'est recalcule.
--
-- Preflight : md5(prosrc) de production des deux fonctions retouchees (lus le 29/11), et la forme des trois autres
-- ecrivains dont depend l'ordre ; arret si l'un differe. Memes attributs (SECURITY DEFINER, proprietaire postgres,
-- search_path vide, VOLATILE pour le geste, STABLE pour l'aide) et memes droits. Aucune donnee touchee a
-- l'installation. Aucun caractere non ASCII. Mots d'effacement : 0 ; sans BEGIN ni COMMIT de premier niveau.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_src text;
BEGIN
  IF pg_catalog.to_regprocedure('public.retirer_profil_double(uuid,uuid,text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_double_effets(uuid,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_double_facture_annulable(date,uuid)') IS NULL THEN
    RAISE EXCEPTION 'GE-DOUBLE-VERROUS : installer d''abord 20261210198100 (ge_profil_double)';
  END IF;
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
       WHERE p.oid = 'public.retirer_profil_double(uuid,uuid,text,uuid)'::pg_catalog.regprocedure)
     IS DISTINCT FROM 'fd78db0d68f324cf87bef644a23756a3' THEN
    RAISE EXCEPTION 'GE-DOUBLE-VERROUS : public.retirer_profil_double n''est plus celle relue en production, relire';
  END IF;
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
       WHERE p.oid = 'private.ge_double_effets(uuid,uuid)'::pg_catalog.regprocedure)
     IS DISTINCT FROM '4a9fe87a7136f0453c2ae38070b6157f' THEN
    RAISE EXCEPTION 'GE-DOUBLE-VERROUS : private.ge_double_effets n''est plus celle relue en production, relire';
  END IF;
  -- Le verrou du foyer pris en premier est celui de private.ge_verrouiller : meme cle, puis la ligne FOR UPDATE.
  SELECT p.prosrc INTO v_src FROM pg_catalog.pg_proc p
   WHERE p.oid = 'private.ge_verrouiller(text,uuid)'::pg_catalog.regprocedure;
  IF pg_catalog.strpos(v_src, 'hashtextextended(''ge:'' || p_type || '':'' || p_id::text, 0)') = 0
     OR pg_catalog.strpos(v_src, 'FROM public.households h WHERE h.id = p_id FOR UPDATE') = 0 THEN
    RAISE EXCEPTION 'GE-DOUBLE-VERROUS : la cle du verrou de foyer a change (private.ge_verrouiller), relire';
  END IF;
  -- La facturation : le verrou du foyer et du mois, puis l'ecriture de la facture.
  SELECT p.prosrc INTO v_src FROM pg_catalog.pg_proc p
   WHERE p.oid = 'private.fac_emettre_facture(uuid,date,uuid)'::pg_catalog.regprocedure;
  IF pg_catalog.strpos(v_src, '''facturation:'' || v_foyer::text || '':'' || p_mois::text') = 0
     OR pg_catalog.strpos(v_src, '''facturation:'' || v_foyer::text || '':'' || p_mois::text')
        > pg_catalog.strpos(v_src, 'INSERT INTO public.factures_mensuelles') THEN
    RAISE EXCEPTION 'GE-DOUBLE-VERROUS : l''ordre des verrous de private.fac_emettre_facture a change, relire';
  END IF;
  -- Le webhook : la commande d'abord, la facturation ensuite.
  SELECT p.prosrc INTO v_src FROM pg_catalog.pg_proc p
   WHERE p.oid = 'public.recharge_evenement_stripe(text,text,text,uuid,text,text,text,bigint,text)'::pg_catalog.regprocedure;
  IF pg_catalog.strpos(v_src, 'session_prestataire = p_session FOR UPDATE') = 0
     OR pg_catalog.strpos(v_src, 'session_prestataire = p_session FOR UPDATE')
        > pg_catalog.strpos(v_src, 'private.fac_emettre_facture(') THEN
    RAISE EXCEPTION 'GE-DOUBLE-VERROUS : l''ordre des verrous du webhook de recharge a change, relire';
  END IF;
END
$preflight$;

CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_n integer, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer;
BEGIN
  v_n := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
         / pg_catalog.length(p_avant);
  IF v_n <> p_n THEN
    RAISE EXCEPTION 'GE-DOUBLE-VERROUS : ancre % trouvee % fois (% attendue)', p_nom, v_n, p_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

-- ---------------------------------------------------------------------------
-- 1. private.ge_double_effets : le rang de fratrie a revoir, compare a toute la famille
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.ge_double_effets(p_double uuid, p_garde uuid)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
    'classesQuittees', (SELECT pg_catalog.count(*) FROM public.groupe_membres m
                         WHERE m.student_id = p_double AND m.left_at IS NULL),
    'pausesAnnulees', (SELECT pg_catalog.count(*) FROM public.pauses_eleve x
                        WHERE x.student_id = p_double AND x.statut IN ('demandee', 'acceptee')
                          AND x.fin >= private.jour_academie()),
    'facturesAnnulees', (SELECT pg_catalog.count(*) FROM public.factures_mensuelles f
                          WHERE f.profile_id = p_double AND f.statut = 'a_financer'
                            AND private.ge_double_facture_annulable(f.mois, p_garde)),
    'factures', (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                          'id', f.id, 'mois', f.mois, 'totalMineur', f.total_mineur, 'devise', f.devise)
                        ORDER BY f.mois, f.id), '[]'::jsonb)
                   FROM public.factures_mensuelles f
                  WHERE f.profile_id = p_double AND f.statut = 'a_financer'
                    AND private.ge_double_facture_annulable(f.mois, p_garde)),
    -- Un mois dont la facture du double sera annulee, ou un autre profil de la famille (le garde ou non) a une facture
    -- non annulee de rang plus grand : sa remise de fratrie (calculee sur son rang) reste a revoir par la direction.
    -- La liste des mois (lue telle quelle par l'ecran), puis pour chaque mois les profils concernes. Rien n'est
    -- recalcule ici.
    'rangARevoir', (SELECT coalesce(pg_catalog.jsonb_agg(DISTINCT f.mois ORDER BY f.mois), '[]'::jsonb)
                      FROM public.factures_mensuelles f
                      JOIN public.factures_mensuelles g
                        ON g.household_id = f.household_id AND g.mois = f.mois
                       AND g.profile_id <> p_double AND g.statut <> 'annulee'
                     WHERE f.profile_id = p_double AND f.statut = 'a_financer'
                       AND private.ge_double_facture_annulable(f.mois, p_garde)
                       AND f.rang_familial < g.rang_familial),
    'rangARevoirProfils', (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                                    'mois', r.mois, 'profils', r.profils) ORDER BY r.mois), '[]'::jsonb)
                             FROM (SELECT f.mois,
                                          pg_catalog.jsonb_agg(DISTINCT g.profile_id ORDER BY g.profile_id) AS profils
                                     FROM public.factures_mensuelles f
                                     JOIN public.factures_mensuelles g
                                       ON g.household_id = f.household_id AND g.mois = f.mois
                                      AND g.profile_id <> p_double AND g.statut <> 'annulee'
                                    WHERE f.profile_id = p_double AND f.statut = 'a_financer'
                                      AND private.ge_double_facture_annulable(f.mois, p_garde)
                                      AND f.rang_familial < g.rang_familial
                                    GROUP BY f.mois) r),
    'seancesConservees', (SELECT pg_catalog.count(DISTINCT sp.session_id) FROM public.session_participants sp
                            JOIN public.sessions s ON s.id = sp.session_id
                           WHERE sp.profile_id = p_double AND sp.deleted_at IS NULL
                             AND s.started_at <= pg_catalog.now()),
    -- Les places du double dans des seances a venir qui ne sont pas d'une de ses classes : elles ne sont pas touchees.
    'seancesAVenirHorsClasse', (SELECT pg_catalog.count(DISTINCT sp.session_id) FROM public.session_participants sp
                                  JOIN public.sessions s ON s.id = sp.session_id AND s.deleted_at IS NULL
                                 WHERE sp.profile_id = p_double AND sp.deleted_at IS NULL
                                   AND s.started_at > pg_catalog.now()
                                   AND (s.groupe_id IS NULL OR s.groupe_id NOT IN (
                                          SELECT m.groupe_id FROM public.groupe_membres m
                                           WHERE m.student_id = p_double AND m.left_at IS NULL))));
$function$;

-- ---------------------------------------------------------------------------
-- 2. public.retirer_profil_double : l'ordre des verrous, l'etat relu, la nouvelle cle de la reponse
-- ---------------------------------------------------------------------------
DO $geste$
DECLARE
  v_f constant regprocedure := 'public.retirer_profil_double(uuid,uuid,text,uuid)'::regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
$a$  v_titulaire uuid;
  v_mois date;
BEGIN$a$,
$b$  v_titulaire uuid;
  v_mois date;
  v_commandes uuid[];
  v_mois_verrous date[];
BEGIN$b$,
    1, 'declarations');

  v_def := pg_temp.remplacer(v_def,
$a$  -- Verrous : foyer, puis les deux profils dans un ordre fixe (le plus petit identifiant d'abord). Etat relu apres.
  v_foyer := private.ge_foyer_de(p_double);
  IF v_foyer IS NOT NULL THEN PERFORM private.ge_verrouiller('foyer', v_foyer); END IF;
  IF p_double IS NOT NULL AND p_garde IS NOT NULL AND p_garde < p_double THEN
    PERFORM private.ge_verrouiller('eleve', p_garde);
    PERFORM private.ge_verrouiller('eleve', p_double);
  ELSE
    IF p_double IS NOT NULL THEN PERFORM private.ge_verrouiller('eleve', p_double); END IF;
    IF p_garde IS NOT NULL AND p_garde IS DISTINCT FROM p_double THEN PERFORM private.ge_verrouiller('eleve', p_garde); END IF;
  END IF;
  IF private.ge_foyer_de(p_double) IS DISTINCT FROM v_foyer THEN
    v_foyer := private.ge_foyer_de(p_double);
    IF v_foyer IS NOT NULL THEN PERFORM private.ge_verrouiller('foyer', v_foyer); END IF;
  END IF;
  -- Les commandes de recharge qui portent une part pour le double : le webhook de paiement prend le meme verrou
  -- (recharge_evenement_stripe, FOR UPDATE) ; une commande qui change d'etat attend la fin du geste, et inversement.
  PERFORM 1 FROM public.commandes_recharge c
   WHERE c.id IN (SELECT a.commande_id FROM public.commandes_recharge_allocations a WHERE a.profile_id = p_double)
   ORDER BY c.id
     FOR UPDATE;
  -- La facturation de chaque mois touche : le meme verrou que private.fac_emettre_facture.
  IF v_foyer IS NOT NULL THEN
    FOR v_mois IN
      SELECT DISTINCT f.mois FROM public.factures_mensuelles f
       WHERE f.profile_id = p_double AND f.statut = 'a_financer' ORDER BY f.mois
    LOOP
      PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(
        'facturation:' || v_foyer::text || ':' || v_mois::text, 0));
    END LOOP;
  END IF;
$a$,
$b$  -- Verrous (V1-DOUBLE-VERROUS, 20261210198200) : le meme ordre que les autres ecrivains de la famille, jamais
  -- l'inverse. Le webhook recharge_evenement_stripe prend la commande, puis touche le portefeuille, le foyer et le
  -- profil, puis la facturation ; private.fac_emettre_facture prend la facturation, puis ecrit la facture (cles
  -- etrangeres vers le foyer et le profil) ; les gestes de la direction prennent le verrou consultatif du foyer en
  -- premier, et l'entree en classe peut emettre la facture du mois sous ce verrou. Donc :
  --   0. le verrou consultatif du foyer seul (la cle de private.ge_verrouiller) : les gestes de la famille passent
  --      l'un apres l'autre ; ni le webhook ni la facturation ne le prennent ;
  --   1. les commandes de recharge en cours de la famille, du double et du garde, identifiant croissant : un webhook
  --      sur l'une d'elles attend la fin du geste avant d'ecrire quoi que ce soit, et le geste attend la fin d'un
  --      webhook deja commence ;
  --   2. la facturation de chaque mois facture au double, mois croissants ;
  --   3. le foyer, puis les deux profils, le plus petit identifiant d'abord : les lignes FOR UPDATE, qui heurtent les
  --      cles etrangeres des ecritures ci-dessus, en dernier.
  v_foyer := private.ge_foyer_de(p_double);
  IF v_foyer IS NOT NULL THEN
    PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('ge:foyer:' || v_foyer::text, 0));
  END IF;
  SELECT pg_catalog.array_agg(x.id ORDER BY x.id) INTO v_commandes
    FROM (SELECT c.id FROM public.commandes_recharge c
           WHERE c.etat IN ('preparing', 'awaiting_confirmation', 'confirmed', 'allocation_in_progress')
             AND (c.household_id = v_foyer
                  OR c.id IN (SELECT a.commande_id FROM public.commandes_recharge_allocations a
                               WHERE a.profile_id IN (p_double, p_garde)))
           ORDER BY c.id
             FOR UPDATE OF c) x;
  IF v_foyer IS NOT NULL THEN
    SELECT pg_catalog.array_agg(x.mois ORDER BY x.mois) INTO v_mois_verrous
      FROM (SELECT DISTINCT f.mois FROM public.factures_mensuelles f
             WHERE f.profile_id = p_double AND f.statut = 'a_financer') x;
    FOREACH v_mois IN ARRAY coalesce(v_mois_verrous, ARRAY[]::date[]) LOOP
      PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(
        'facturation:' || v_foyer::text || ':' || v_mois::text, 0));
    END LOOP;
    PERFORM private.ge_verrouiller('foyer', v_foyer);
  END IF;
  IF p_double IS NOT NULL AND p_garde IS NOT NULL AND p_garde < p_double THEN
    PERFORM private.ge_verrouiller('eleve', p_garde);
    PERFORM private.ge_verrouiller('eleve', p_double);
  ELSE
    IF p_double IS NOT NULL THEN PERFORM private.ge_verrouiller('eleve', p_double); END IF;
    IF p_garde IS NOT NULL AND p_garde IS DISTINCT FROM p_double THEN PERFORM private.ge_verrouiller('eleve', p_garde); END IF;
  END IF;
  -- L'etat relu apres tous les verrous : un foyer, un mois facture au double ou une commande en cours apparu
  -- entre-temps n'est jamais verrouille apres coup (ce serait le mauvais ordre) ; le geste est refuse.
  IF private.ge_foyer_de(p_double) IS DISTINCT FROM v_foyer
     OR (v_foyer IS NOT NULL
         AND EXISTS (SELECT 1 FROM public.factures_mensuelles f
                      WHERE f.profile_id = p_double AND f.statut = 'a_financer'
                        AND NOT (f.mois = ANY (coalesce(v_mois_verrous, ARRAY[]::date[])))))
     OR EXISTS (SELECT 1 FROM public.commandes_recharge c
                 WHERE c.etat IN ('preparing', 'awaiting_confirmation', 'confirmed', 'allocation_in_progress')
                   AND (c.household_id = v_foyer
                        OR c.id IN (SELECT a.commande_id FROM public.commandes_recharge_allocations a
                                     WHERE a.profile_id IN (p_double, p_garde)))
                   AND NOT (c.id = ANY (coalesce(v_commandes, ARRAY[]::uuid[])))) THEN
    RETURN private.ge_refuser('retirer_profil_double', v_o, 'etat_incompatible',
      pg_catalog.jsonb_build_object('etat', 'etat_change'), 'eleve', p_double);
  END IF;
$b$,
    1, 'verrous');

  v_def := pg_temp.remplacer(v_def,
$a$    'rangARevoir', v_effets -> 'rangARevoir',$a$,
$b$    'rangARevoir', v_effets -> 'rangARevoir',
    'rangARevoirProfils', v_effets -> 'rangARevoirProfils',$b$,
    1, 'reponse');

  EXECUTE v_def;
END
$geste$;

-- ---------------------------------------------------------------------------
-- 3. Proprietaire, droits, commentaires (les memes que 20261210198100)
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_role text;
  v_aide constant regprocedure := 'private.ge_double_effets(uuid,uuid)'::regprocedure;
  v_geste constant regprocedure := 'public.retirer_profil_double(uuid,uuid,text,uuid)'::regprocedure;
BEGIN
  EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_aide);
  EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_aide);
  FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_aide, v_role);
    END IF;
  END LOOP;
  EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_aide,
    'V1-FAMILLE-GESTES (profil en double), retouchee par V1-DOUBLE-VERROUS (20261210198200 : rang a revoir compare a toute la famille, rangARevoirProfils): guard_type=PRIVATE_HELPER; owner=postgres; search_path=""; STABLE; aucun droit pour les roles de l''API; date=2026-11-29.');

  EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_geste);
  EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_geste);
  FOREACH v_role IN ARRAY ARRAY['anon', 'service_role', 'agent_ro'] LOOP
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_geste, v_role);
    END IF;
  END LOOP;
  EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_geste);
  EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_geste,
    'V1-FAMILLE-GESTES (K11, profil en double), retouchee par V1-DOUBLE-VERROUS (20261210198200 : verrous foyer consultatif, commandes en cours de la famille, facturation, puis foyer et profils ; etat relu, refus etat_incompatible/etat_change): signature=public.retirer_profil_double(uuid,uuid,text,uuid); guard_type=CAPACITE:comptes.corriger; owner=postgres; search_path=""; VOLATILE; date=2026-11-29. Transaction unique, motif, cle d''idempotence, reponse uniforme CONTRAT-V1 1.2, rien n''est supprime, aucune anonymisation. Must-pass: supabase/tests/scenarios_ge_famille_gestes.sql, supabase/tests/concurrence_ge_double_verrous.sh.');
END
$droits$;

-- ---------------------------------------------------------------------------
-- 4. Postflight : attributs, droits, ASCII, ancres, ordre des verrous
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
  v_src text;
  v_adv integer;
  v_cmd integer;
  v_fac integer;
  v_gev integer;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.ge_double_effets(uuid,uuid)'::pg_catalog.regprocedure,
    'public.retirer_profil_double(uuid,uuid,text,uuid)'::pg_catalog.regprocedure
  ] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = v_f AND p.prosecdef
                      AND p.proowner = 'postgres'::pg_catalog.regrole
                      AND p.proconfig @> ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'GE-DOUBLE-VERROUS : % n''est pas SECURITY DEFINER, a postgres, search_path vide', v_f;
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = v_f AND p.prosrc ~ '[^[:ascii:]]') THEN
      RAISE EXCEPTION 'GE-DOUBLE-VERROUS : % porte un caractere non ASCII dans son code', v_f;
    END IF;
    FOREACH v_role IN ARRAY ARRAY['public', 'anon', 'service_role', 'agent_ro'] LOOP
      IF (v_role = 'public' OR EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role))
         AND pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
        RAISE EXCEPTION 'GE-DOUBLE-VERROUS : % peut executer %', v_role, v_f;
      END IF;
    END LOOP;
  END LOOP;
  IF (SELECT p.provolatile FROM pg_catalog.pg_proc p
       WHERE p.oid = 'private.ge_double_effets(uuid,uuid)'::pg_catalog.regprocedure) <> 's'
     OR (SELECT p.provolatile FROM pg_catalog.pg_proc p
          WHERE p.oid = 'public.retirer_profil_double(uuid,uuid,text,uuid)'::pg_catalog.regprocedure) <> 'v' THEN
    RAISE EXCEPTION 'GE-DOUBLE-VERROUS : l''aide doit rester STABLE et le geste VOLATILE';
  END IF;
  IF pg_catalog.has_function_privilege('authenticated', 'private.ge_double_effets(uuid,uuid)'::pg_catalog.regprocedure, 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.retirer_profil_double(uuid,uuid,text,uuid)'::pg_catalog.regprocedure, 'EXECUTE') THEN
    RAISE EXCEPTION 'GE-DOUBLE-VERROUS : authenticated doit executer le geste, et lui seul';
  END IF;
  -- L'aide ecrit encore rien (STABLE et appelee par apercu_correction, lecture STABLE).
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
              WHERE p.oid = 'private.ge_double_effets(uuid,uuid)'::pg_catalog.regprocedure
                AND p.prosrc ~* '\m(insert\s+into|update\s+[a-z_.]+\s+set|log_sensitive_access|ge_journal)\M') THEN
    RAISE EXCEPTION 'GE-DOUBLE-VERROUS : private.ge_double_effets ne doit rien ecrire';
  END IF;
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
       WHERE p.oid = 'private.ge_double_effets(uuid,uuid)'::pg_catalog.regprocedure) = '4a9fe87a7136f0453c2ae38070b6157f'
     OR (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
          WHERE p.oid = 'public.retirer_profil_double(uuid,uuid,text,uuid)'::pg_catalog.regprocedure) = 'fd78db0d68f324cf87bef644a23756a3' THEN
    RAISE EXCEPTION 'GE-DOUBLE-VERROUS : une fonction n''a pas ete retouchee';
  END IF;
  -- L'ordre des verrous dans le geste : consultatif du foyer, commandes, facturation, puis private.ge_verrouiller.
  SELECT p.prosrc INTO v_src FROM pg_catalog.pg_proc p
   WHERE p.oid = 'public.retirer_profil_double(uuid,uuid,text,uuid)'::pg_catalog.regprocedure;
  v_adv := pg_catalog.strpos(v_src, 'hashtextextended(''ge:foyer:'' || v_foyer::text, 0)');
  v_cmd := pg_catalog.strpos(v_src, 'FROM public.commandes_recharge c');
  v_fac := pg_catalog.strpos(v_src, '''facturation:'' || v_foyer::text');
  v_gev := pg_catalog.strpos(v_src, 'private.ge_verrouiller(');
  IF NOT (0 < v_adv AND v_adv < v_cmd AND v_cmd < v_fac AND v_fac < v_gev) THEN
    RAISE EXCEPTION 'GE-DOUBLE-VERROUS : ordre des verrous inattendu (% % % %)', v_adv, v_cmd, v_fac, v_gev;
  END IF;
  IF pg_catalog.strpos(v_src, 'FOR UPDATE OF c') = 0
     OR pg_catalog.strpos(v_src, '''etat'', ''etat_change''') = 0
     OR pg_catalog.strpos(v_src, '''rangARevoirProfils'', v_effets -> ''rangARevoirProfils''') = 0
     OR pg_catalog.strpos(v_src, 'une commande qui change d''etat attend la fin du geste, et inversement') > 0 THEN
    RAISE EXCEPTION 'GE-DOUBLE-VERROUS : une retouche par ancre n''a pas pris';
  END IF;
  -- apercu_correction reste une lecture STABLE qui appelle l'aide.
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
              WHERE p.oid = 'public.apercu_correction(text,uuid,jsonb)'::pg_catalog.regprocedure
                AND (p.provolatile <> 's' OR pg_catalog.strpos(p.prosrc, 'private.ge_double_effets(') = 0)) THEN
    RAISE EXCEPTION 'GE-DOUBLE-VERROUS : apercu_correction doit rester STABLE et lire private.ge_double_effets';
  END IF;
END
$postflight$;
