-- H1-TER (18/12/2026), point 1 : une facture de 0 $ se ferme d'elle-meme.
-- Chaine des consequences : docs/current/HARMONISATION-2026-12-17/H1-TER.md §1.
--
-- Constat en production (lecture du 18/12) : deux factures de decembre a 0 $ (comptes d'essai du
-- directeur, remise « acces offert » egale au prix) restent « a financer ». Cause prouvee :
-- private.fac_financer_profil parcourt les factures par mois et s'arrete (EXIT) sur la premiere facture
-- payante que le solde ne couvre pas ; la facture de 0 $ du mois suivant n'est jamais atteinte. Une
-- facture « a financer » de 0 $ se lit comme due dans la liste des sommes dues de la famille
-- (private.rch_dette) et dans l'etat « a regulariser » du profil (private.bf1_finance_profil).
--
-- Ce fichier :
--   1. ajoute sur la facture la phrase de sa fermeture (`motif_cloture` : qui, quoi, depuis quand), que
--      seule une facture de 0 $ peut porter ;
--   2. laisse avancer cette colonne avec le statut (private.fac_facture_figee, remplacement ANCRE : la
--      colonne rejoint les deux listes des colonnes qui peuvent changer, rien d'autre) ;
--   3. ferme toute facture de 0 $ des son emission (declencheur AFTER INSERT, quel que soit l'emetteur :
--      emission quotidienne, emission du mois par la direction, entree en classe, « demander le
--      paiement maintenant ») : statut `financee`, `financee_le`, la phrase, une ligne audit_logs ;
--   4. ferme une fois, a l'installation, les factures de 0 $ deja « a financer » (2 en production le
--      18/12/2026 ; garde : au plus 2, sinon arret), avec la meme phrase et une ligne audit_logs chacune ;
--   5. une facture de 0 $ fermee ne compte pas comme de l'argent dans l'historique d'un profil en double
--      (private.ge_double_historique, remplacement ANCRE : `facturesFinancees` ne compte que les factures
--      financees de plus de 0 $). Sinon, le profil en double qui porte un mois a 0 $ ne pourrait plus etre
--      retire (« Retirer un profil en double », refus « historique ») alors qu'il n'a rien paye.
--
-- UPDATE : au plus 2 lignes de factures_mensuelles a l'installation (gardees par un compte, comme
-- 20261218120000) ; INSERT : une ligne audit_logs par facture fermee. Aucun effacement (ni objet, ni ligne).
-- Aucun argent ecrit : une facture de 0 $ n'a ni debit ni credit.
--
-- Empreintes relues en production le 18/12/2026 (lecture seule), identiques sur une base rejouee :
--   md5(prosrc) private.fac_facture_figee    = dc849c350283fef92c1f39c949824fea
--   md5(prosrc) private.ge_double_historique = 15aeba541b4a841a115e2e8cbecf4a34
--
-- Sans BEGIN ni COMMIT de premier niveau. Rejouable. Must-pass : supabase/tests/scenarios_h1ter_facturation.sql.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_md5 text;
BEGIN
  IF pg_catalog.to_regclass('public.factures_mensuelles') IS NULL
     OR pg_catalog.to_regprocedure('private.fac_facture_figee()') IS NULL
     OR pg_catalog.to_regprocedure('private.fac_aujourdhui()') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_double_historique(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.log_sensitive_access(text,text,text,jsonb)') IS NULL THEN
    RAISE EXCEPTION 'H1-TER : facturation absente (factures_mensuelles, fac_facture_figee, fac_aujourdhui, ge_double_historique, log_sensitive_access)';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.ge_double_historique(uuid)'::pg_catalog.regprocedure),
                       'H1-TER') = 0 THEN
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
     WHERE p.oid = 'private.ge_double_historique(uuid)'::pg_catalog.regprocedure;
    IF v_md5 IS DISTINCT FROM '15aeba541b4a841a115e2e8cbecf4a34' THEN
      RAISE EXCEPTION 'H1-TER : private.ge_double_historique a change (md5 %), migration a revoir', v_md5;
    END IF;
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.fac_facture_figee()'::pg_catalog.regprocedure),
                       'motif_cloture') = 0 THEN
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
     WHERE p.oid = 'private.fac_facture_figee()'::pg_catalog.regprocedure;
    IF v_md5 IS DISTINCT FROM 'dc849c350283fef92c1f39c949824fea' THEN
      RAISE EXCEPTION 'H1-TER : private.fac_facture_figee a change (md5 %), migration a revoir', v_md5;
    END IF;
  END IF;
END
$preflight$;

CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_f pg_catalog.regprocedure, p_avant text, p_apres text, p_n integer)
RETURNS void
LANGUAGE plpgsql
AS $function$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_f);
  v_n integer;
BEGIN
  IF pg_catalog.strpos(v_def, p_apres) > 0 THEN
    RETURN;  -- deja remplace (rejeu)
  END IF;
  v_n := (pg_catalog.length(v_def)
          - pg_catalog.length(pg_catalog.replace(v_def, p_avant, '')))
         / pg_catalog.length(p_avant);
  IF v_n <> p_n THEN
    RAISE EXCEPTION '% : passage trouve % fois au lieu de %, migration a revoir : %',
      p_f, v_n, p_n, pg_catalog.left(p_avant, 120);
  END IF;
  EXECUTE pg_catalog.replace(v_def, p_avant, p_apres);
END;
$function$;

-- ---------------------------------------------------------------------------
-- 1. La phrase de la fermeture, sur la facture
-- ---------------------------------------------------------------------------
ALTER TABLE public.factures_mensuelles ADD COLUMN IF NOT EXISTS motif_cloture text;
DO $contrainte$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.factures_mensuelles'::pg_catalog.regclass
                    AND c.conname = 'factures_mensuelles_motif_cloture_nulle') THEN
    ALTER TABLE public.factures_mensuelles
      ADD CONSTRAINT factures_mensuelles_motif_cloture_nulle
      CHECK (motif_cloture IS NULL OR (total_mineur = 0 AND pg_catalog.length(motif_cloture) BETWEEN 1 AND 300));
  END IF;
END
$contrainte$;
COMMENT ON COLUMN public.factures_mensuelles.motif_cloture IS
  'H1-TER : la phrase de la fermeture d''une facture de 0 $ (qui, quoi, depuis quand), posee par le systeme a l''emission ou a l''installation de H1-TER. Nulle pour toute autre facture.';

-- ---------------------------------------------------------------------------
-- 2. La colonne avance avec le statut (remplacement ancre, 2 passages)
-- ---------------------------------------------------------------------------
SELECT pg_temp.remplacer('private.fac_facture_figee()'::pg_catalog.regprocedure,
$a$ARRAY['statut','financee_le','debit_entry_id','annulee_le','annulee_par','motif_annulation']$a$,
$b$ARRAY['statut','financee_le','debit_entry_id','annulee_le','annulee_par','motif_annulation','motif_cloture']$b$,
2);

-- Une facture de 0 $ fermee n'est pas de l'argent : elle ne bloque pas le retrait d'un profil en double
-- (remplacement ancre, 1 passage).
SELECT pg_temp.remplacer('private.ge_double_historique(uuid)'::pg_catalog.regprocedure,
$a$                           WHERE f.profile_id = p_double AND f.statut = 'financee'),$a$,
$b$                           WHERE f.profile_id = p_double AND f.statut = 'financee'
                             AND f.total_mineur > 0),  -- H1-TER : un mois a 0 $ ferme n'est pas de l'argent$b$,
1);

-- ---------------------------------------------------------------------------
-- 3. Fermer une facture de 0 $ (une seule fonction, deux appelants)
-- ---------------------------------------------------------------------------
-- Rend vrai si la facture etait une facture de 0 $ « a financer » et qu'elle est fermee. La phrase dit
-- qui (le systeme), quoi (rien a payer, fermee sans paiement) et depuis quand (le jour comptable).
CREATE OR REPLACE FUNCTION private.h1t_clore_facture_nulle(p_facture uuid, p_origine text)
RETURNS boolean
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  f public.factures_mensuelles;
BEGIN
  UPDATE public.factures_mensuelles
     SET statut = 'financee',
         financee_le = pg_catalog.clock_timestamp(),
         motif_cloture = pg_catalog.format(
           'Rien à payer pour ce mois (facture de 0). Close par le système le %s, sans paiement.',
           pg_catalog.to_char(private.fac_aujourdhui(), 'DD/MM/YYYY'))
   WHERE id = p_facture AND statut = 'a_financer' AND total_mineur = 0
  RETURNING * INTO f;
  IF f.id IS NULL THEN
    RETURN false;
  END IF;
  PERFORM public.log_sensitive_access('facture_nulle_close', 'factures_mensuelles', f.id::text,
    pg_catalog.jsonb_build_object('profile_id', f.profile_id,
      'mois', pg_catalog.to_char(f.mois, 'YYYY-MM-DD'), 'origine', p_origine,
      'motif', f.motif_cloture));
  RETURN true;
END;
$function$;
ALTER FUNCTION private.h1t_clore_facture_nulle(uuid, text) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.h1t_clore_facture_nulle(uuid, text) FROM PUBLIC, anon, authenticated, service_role;
COMMENT ON FUNCTION private.h1t_clore_facture_nulle(uuid, text) IS
  'H1-TER : ferme une facture de 0 $ « a financer » (statut financee, phrase motif_cloture, ligne audit_logs facture_nulle_close). Privee.';

-- Le declencheur : toute facture de 0 $ se ferme a son emission, quel que soit l'emetteur.
CREATE OR REPLACE FUNCTION private.h1t_facture_nulle_a_l_emission()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  PERFORM private.h1t_clore_facture_nulle(NEW.id, 'emission');
  RETURN NULL;
END;
$function$;
ALTER FUNCTION private.h1t_facture_nulle_a_l_emission() OWNER TO postgres;
REVOKE ALL ON FUNCTION private.h1t_facture_nulle_a_l_emission() FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE TRIGGER factures_mensuelles_nulle_close
  AFTER INSERT ON public.factures_mensuelles
  FOR EACH ROW
  WHEN (NEW.total_mineur = 0 AND NEW.statut = 'a_financer')
  EXECUTE FUNCTION private.h1t_facture_nulle_a_l_emission();

DO $agent_ro$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    EXECUTE 'REVOKE ALL ON FUNCTION private.h1t_clore_facture_nulle(uuid, text), private.h1t_facture_nulle_a_l_emission() FROM agent_ro';
  END IF;
END
$agent_ro$;

-- ---------------------------------------------------------------------------
-- 4. Les factures de 0 $ deja « a financer » : fermees une fois, gardees par un compte
-- ---------------------------------------------------------------------------
DO $cloture$
DECLARE
  v_n integer;
  v_id uuid;
  v_fermees integer := 0;
BEGIN
  SELECT pg_catalog.count(*) INTO v_n FROM public.factures_mensuelles
   WHERE statut = 'a_financer' AND total_mineur = 0;
  RAISE NOTICE 'H1-TER : % facture(s) de 0 $ encore « a financer » avant fermeture', v_n;
  IF v_n > 2 THEN
    RAISE EXCEPTION 'H1-TER : % factures de 0 $ a fermer au lieu de 2 au plus (lecture du 18/12), relire avant d''installer', v_n;
  END IF;
  FOR v_id IN SELECT id FROM public.factures_mensuelles
               WHERE statut = 'a_financer' AND total_mineur = 0
               ORDER BY mois, emise_le, id LOOP
    IF private.h1t_clore_facture_nulle(v_id, 'installation_h1ter') THEN
      v_fermees := v_fermees + 1;
    END IF;
  END LOOP;
  RAISE NOTICE 'H1-TER : % facture(s) de 0 $ fermee(s)', v_fermees;
  IF v_fermees <> v_n THEN
    RAISE EXCEPTION 'H1-TER : % fermee(s) sur %, rien n''est garde', v_fermees, v_n;
  END IF;
END
$cloture$;

-- ---------------------------------------------------------------------------
-- Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
BEGIN
  IF EXISTS (SELECT 1 FROM public.factures_mensuelles WHERE statut = 'a_financer' AND total_mineur = 0) THEN
    RAISE EXCEPTION 'H1-TER : une facture de 0 $ reste « a financer »';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.fac_facture_figee()'::pg_catalog.regprocedure),
                       '''motif_annulation'',''motif_cloture''') = 0 THEN
    RAISE EXCEPTION 'H1-TER : fac_facture_figee non retouchee';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.ge_double_historique(uuid)'::pg_catalog.regprocedure),
                       'AND f.total_mineur > 0),  -- H1-TER') = 0 THEN
    RAISE EXCEPTION 'H1-TER : ge_double_historique non retouchee';
  END IF;
  FOREACH v_f IN ARRAY ARRAY['private.h1t_clore_facture_nulle(uuid,text)',
                             'private.h1t_facture_nulle_a_l_emission()'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('service_role', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'H1-TER : % executable par un client', v_f;
    END IF;
  END LOOP;
END
$postflight$;
