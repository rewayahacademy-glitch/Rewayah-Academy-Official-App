-- H22 (directeur, 18/12/2026) : un mois a la fois par defaut, plusieurs mois seulement si la direction l'ouvre ;
-- une facture couverte par un acces offert, une bourse ou un prix special accorde apres son emission n'est plus
-- reclamee. Chaine des consequences : docs/current/HARMONISATION-2026-12-17/H22-UN-MOIS.md.
--
-- Decision (video « Payer pour plusieurs profils », 18/12/2026) : « Pour chaque personne, par defaut, il ne peut payer
-- qu'un seul mois. On ne peut pas accumuler. [...] Ca doit etre activable pour plusieurs mois dans les reglages de
-- l'admin. » Ecrite dans docs/current/DECISION-TARIFS-2026-10-18.md (« Un mois a la fois »).
--
-- Ce fichier :
--   1. le reglage de la direction `paiement.mois_max` (« Mois payables en une fois, par profil ») : entier de 1 a 12,
--      1 a l'installation ; valide par le declencheur existant des reglages entiers (private.h13_bornes_reglage, une
--      ligne de plus), lu par le seul serveur (private.rch_mois_max, 1 si absent ou invalide) ;
--   2. private.rch_options : en un paiement, un profil paie au plus N mois (N = le reglage), ce qui est du compris. Ce
--      qui est du se paie toujours en entier (un mois au prorata compte pour un) ; ensuite des mois d'avance tant que
--      le total ne depasse pas N mois. Avant le premier mois : un mois, comme avant. Les limites de la bourse et de
--      l'acces offert ne changent pas. Sous 3 mois payables, aucune ligne « pas de remise de paiement d'avance en
--      dessous de 3 mois » : aucune remise de paiement d'avance n'est possible, rien ne la promet. recharge_verifier_
--      montants et recharge_payer (rch_ligne_valide) relisent cette fonction : un ancien ecran qui envoie 12 mois est
--      refuse (« montant non propose », puis « le montant a change ») ;
--   3. private.rch_limite : « Votre acces est offert jusqu'en ... : rien a payer » n'est dit que si rien n'est du (la
--      page disait a la fois « 65 $ du » et « rien a payer ») ; la fin de bourse se mesure au reglage ;
--   4. private.pub_tarifs_politique (tarifs publics, site et application) : les remises de paiement d'avance ne sont
--      rendues que si le reglage permet de payer 3 mois (trimestre) ou 12 mois (annee) ; elles restent dans la
--      politique commerciale, sans changement ;
--   5. accorder un acces offert, une bourse ou un prix special recalcule les factures « a financer » des mois couverts
--      (declencheur AFTER INSERT sur bourses_eleves, quel que soit le geste : accorder_bourse ou
--      accorder_tarif_particulier) : la facture est annulee avec sa phrase (qui, quoi, depuis quand) puis reemise par
--      la fonction de facturation existante (private.fac_emettre_facture), au prix couvert ; une facture de 0 $ se
--      ferme d'elle-meme (H1-TER). Jamais une facture qui monte : si une seule montait, ou si rien ne baissait, rien
--      n'est garde (une ligne audit_logs le dit) ;
--   6. les factures deja dans ce cas sont corrigees une fois, par la meme fonction (2 en production le 18/12/2026 ;
--      garde : 0 sur une base neuve ou deja corrigee, 2 sinon, toute autre valeur arrete l'installation).
--
-- Ecritures de donnees : 1 ligne app_config (le reglage, valeur 1) ; a l'installation, l'annulation (statut et phrase,
-- jamais un effacement) des 2 factures couvertes encore reclamees et leur reemission par la fonction de facturation ;
-- une ligne audit_logs par profil corrige. Aucun argent ecrit : une facture de 0 $ n'a ni debit ni credit.
-- MOTS D'EFFACEMENT : 0. Sans BEGIN ni COMMIT de premier niveau. Rejouable.
-- Must-pass : supabase/tests/scenarios_h22_un_mois.sql.
--
-- Empreintes md5(prosrc) des definitions remplacees, lues sur une base rejouee (toutes les migrations de main au
-- 18/12/2026) ; le pilote les relit en production avant d'installer :
--   private.rch_options(uuid)                                   0d9bbb1f37ba2c5c7b0b0f9c9e83ed74
--   private.rch_limite(uuid)                                    fa334f0bcbadecca50fc55f2c89103cd
--   private.h13_bornes_reglage(text)                            f49765abb199de0bf55c4be6435d625e
--   private.pub_tarifs_politique(public.politiques_commerciales) 6e8631a94c62ce2f15cfa18e180f36f9

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_f text;
  v_attendu text;
  v_md5 text;
BEGIN
  IF pg_catalog.to_regclass('public.app_config') IS NULL
     OR pg_catalog.to_regclass('public.factures_mensuelles') IS NULL
     OR pg_catalog.to_regclass('public.bourses_eleves') IS NULL
     OR pg_catalog.to_regprocedure('private.h13_reglage(text)') IS NULL
     OR pg_catalog.to_regprocedure('private.h13_valider_reglage()') IS NULL
     OR pg_catalog.to_regprocedure('private.rch_prix_avance(uuid,date,integer)') IS NULL
     OR pg_catalog.to_regprocedure('private.rch_dette(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.rch_etat(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.fac_bourse(uuid,date)') IS NULL
     OR pg_catalog.to_regprocedure('private.fac_emettre_facture(uuid,date,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.fac_financer_profil(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.h1t_clore_facture_nulle(uuid,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.bf1_fuseau_comptable()') IS NULL
     OR pg_catalog.to_regprocedure('private.fac_aujourdhui()') IS NULL
     OR pg_catalog.to_regprocedure('public.log_sensitive_access(text,text,text,jsonb)') IS NULL THEN
    RAISE EXCEPTION 'H22 : installer d''abord H13 (reglages entiers), H1-TER (factures de 0 $) et le paiement famille';
  END IF;
  FOR v_f, v_attendu IN VALUES
    ('private.rch_options(uuid)', '0d9bbb1f37ba2c5c7b0b0f9c9e83ed74'),
    ('private.rch_limite(uuid)', 'fa334f0bcbadecca50fc55f2c89103cd'),
    ('private.h13_bornes_reglage(text)', 'f49765abb199de0bf55c4be6435d625e'),
    ('private.pub_tarifs_politique(public.politiques_commerciales)', '6e8631a94c62ce2f15cfa18e180f36f9')
  LOOP
    IF pg_catalog.to_regprocedure(v_f) IS NULL THEN
      RAISE EXCEPTION 'H22 : % absente', v_f;
    END IF;
    IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_f::pg_catalog.regprocedure), 'H22') = 0 THEN
      SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
       WHERE p.oid = v_f::pg_catalog.regprocedure;
      IF v_md5 IS DISTINCT FROM v_attendu THEN
        RAISE EXCEPTION 'H22 : % a change (md5 % au lieu de %), migration a revoir', v_f, v_md5, v_attendu;
      END IF;
    END IF;
  END LOOP;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. Le reglage de la direction : mois payables en une fois, par profil
-- ---------------------------------------------------------------------------
-- La liste des reglages entiers valides par private.h13_valider_reglage (declencheur app_config_paie_reglages_h13) :
-- celle de H13, plus `paiement.mois_max` (1 a 12). Un seul validateur, une ligne de plus.
CREATE OR REPLACE FUNCTION private.h13_bornes_reglage(p_cle text)
RETURNS int4range
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $function$
  SELECT CASE p_cle
    WHEN 'session_paid_minimum_minutes' THEN pg_catalog.int4range(1, 240, '[]')
    WHEN 'paie.duree_due_adulte_minutes' THEN pg_catalog.int4range(1, 240, '[]')
    WHEN 'paie.presence_eleve_minutes' THEN pg_catalog.int4range(1, 120, '[]')
    WHEN 'paie.classe_vide_minutes' THEN pg_catalog.int4range(1, 120, '[]')
    WHEN 'paie.contestation_jours' THEN pg_catalog.int4range(1, 365, '[]')
    -- H22 (18/12/2026) : les mois qu'un profil paie en une fois, ce qui est du compris.
    WHEN 'paiement.mois_max' THEN pg_catalog.int4range(1, 12, '[]')
  END;
$function$;

INSERT INTO public.app_config (key, value)
VALUES ('paiement.mois_max', pg_catalog.to_jsonb(1))
ON CONFLICT (key) DO NOTHING;

-- Le nombre de mois payables en une fois, lu par le seul serveur. Absent ou invalide : 1 (decision du 18/12/2026).
CREATE OR REPLACE FUNCTION private.rch_mois_max()
RETURNS integer
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  -- H22 : reglage `paiement.mois_max` de la direction, 1 par defaut.
  SELECT coalesce(private.h13_reglage('paiement.mois_max'), 1);
$function$;
ALTER FUNCTION private.rch_mois_max() OWNER TO postgres;
REVOKE ALL ON FUNCTION private.rch_mois_max() FROM PUBLIC, anon, authenticated, service_role;
COMMENT ON FUNCTION private.rch_mois_max() IS
  'H22 : les mois qu''un profil paie en une fois, ce qui est du compris (reglage paiement.mois_max, 1 a 12 ; 1 si absent). Privee.';

-- Sous 3 mois payables, aucune remise de paiement d'avance n'est possible : aucune ligne ne l'explique.
CREATE OR REPLACE FUNCTION private.rch_sans_remise_avance(p_detail jsonb, p_mois_max integer)
RETURNS jsonb
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $function$
  -- H22 : la ligne « pas de remise de paiement d'avance » ne sort que si 3 mois et plus peuvent se payer.
  SELECT CASE
    WHEN p_detail IS NULL OR p_mois_max >= 3 OR NOT (p_detail ? 'nonAppliquees') THEN p_detail
    ELSE p_detail || pg_catalog.jsonb_build_object('nonAppliquees', coalesce((
      SELECT pg_catalog.jsonb_agg(x ORDER BY n)
        FROM pg_catalog.jsonb_array_elements(p_detail -> 'nonAppliquees') WITH ORDINALITY AS t(x, n)
       WHERE x ->> 'type' IS DISTINCT FROM 'remise_prepaiement'), '[]'::jsonb)) END;
$function$;
ALTER FUNCTION private.rch_sans_remise_avance(jsonb, integer) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.rch_sans_remise_avance(jsonb, integer) FROM PUBLIC, anon, authenticated, service_role;
COMMENT ON FUNCTION private.rch_sans_remise_avance(jsonb, integer) IS
  'H22 : retire du detail d''une offre les remises de paiement d''avance non appliquees quand moins de 3 mois peuvent se payer. Privee.';

-- ---------------------------------------------------------------------------
-- 2. Les offres d'un profil : au plus N mois en un paiement, ce qui est du compris
-- ---------------------------------------------------------------------------
-- Recopie de 20261211270100_vt_paiement_regles.sql ; ce qui change porte « H22 ».
CREATE OR REPLACE FUNCTION private.rch_options(p_profil uuid)
RETURNS TABLE(nb_mois integer, formule text, montant bigint, dette bigint, avance bigint, mois_debut date,
              avance_detail jsonb)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_m0 date := private.fac_mois_courant();
  v_etat text := private.rch_etat(p_profil);
  v_dette jsonb := private.rch_dette(p_profil);
  v_d bigint := (v_dette ->> 'totalMineur')::bigint;
  -- H22 (directeur, 18/12/2026) : un profil paie au plus N mois en une fois (reglage paiement.mois_max, 1 par
  -- defaut), ce qui est du compris. Ce qui est du se paie toujours en entier : chaque mois du (un mois au prorata
  -- compris) compte pour un ; les mois d'avance remplissent ce qui reste.
  v_mois_max integer := private.rch_mois_max();
  v_avance_max integer;
  v_debut date;
  v_fin_eng date;
  v_fin_fac date;
  v_a jsonb;
  n integer;
BEGIN
  v_avance_max := greatest(v_mois_max - CASE WHEN v_d > 0
                                             THEN pg_catalog.jsonb_array_length(v_dette -> 'mois') ELSE 0 END, 0);
  -- Ce qui est du seul : toujours propose (H22 : meme au-dela de N mois, la dette se paie en entier).
  IF v_d > 0 THEN
    RETURN QUERY SELECT 0, 'libre'::text, v_d, v_d, 0::bigint, NULL::date, NULL::jsonb;
  END IF;
  IF v_avance_max = 0 THEN
    RETURN;
  END IF;
  IF v_etat = 'en_classe' THEN
    -- Le premier mois d'avance : apres le mois courant, apres le dernier mois deja prepaye, et apres le dernier mois
    -- deja facture (PAIEMENT-AVANCE-APRES-FACTURES : un mois deja facture n'est jamais paye une seconde fois).
    SELECT max((e.mois_debut + pg_catalog.make_interval(months => e.nb_mois))::date) INTO v_fin_eng
      FROM public.engagements_prepaiement e WHERE e.profile_id = p_profil;
    SELECT max((x.mois + interval '1 month')::date) INTO v_fin_fac
      FROM public.factures_mensuelles x WHERE x.profile_id = p_profil AND x.statut <> 'annulee';
    v_debut := greatest((v_m0 + interval '1 month')::date, coalesce(v_fin_eng, v_m0), coalesce(v_fin_fac, v_m0));
    FOR n IN 1..v_avance_max LOOP  -- H22 : au plus N mois, ce qui est du compris
      v_a := private.rch_prix_avance(p_profil, v_debut, n);
      EXIT WHEN v_a IS NULL;
      RETURN QUERY SELECT n, v_a ->> 'formule', v_d + (v_a ->> 'totalMineur')::bigint, v_d,
                          (v_a ->> 'totalMineur')::bigint, v_debut, private.rch_sans_remise_avance(v_a, v_mois_max);
    END LOOP;
  ELSIF v_etat = 'avant_premier_mois' THEN
    -- VT-PAIEMENT (11/12/2026) : une demande vivante qui a deja sa garantie (en reserve, ou affectee a une classe pas
    -- encore commencee) a deja paye son premier mois : aucun second mois n'est propose.
    IF EXISTS (SELECT 1 FROM public.garanties_demande g
                 JOIN public.demandes_horaires_famille d ON d.id = g.demande_id
                WHERE g.profile_id = p_profil AND g.etat IN ('en_reserve', 'affectee')
                  AND d.etat IN ('envoyee', 'classe_validee', 'enseignant_affecte')) THEN
      RETURN;
    END IF;
    -- Avant le premier mois reel : un seul mois, le mois courant, au prix qu'aura sa facture.
    v_a := private.rch_prix_avance(p_profil, v_m0, 1);
    IF v_a IS NOT NULL THEN
      RETURN QUERY SELECT 1, 'mois'::text, v_d + (v_a ->> 'totalMineur')::bigint, v_d, (v_a ->> 'totalMineur')::bigint,
                          NULL::date, private.rch_sans_remise_avance(v_a - 'debut' - 'fin', v_mois_max);
    END IF;
  END IF;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 3. La limite expliquee a la famille
-- ---------------------------------------------------------------------------
-- Recopie de 20261210100000_paiement_dette_famille_avec_mois.sql ; ce qui change porte « H22 ».
CREATE OR REPLACE FUNCTION private.rch_limite(p_profil uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_m0 date := private.fac_mois_courant();
  v_debut date;
  v_fin_eng date;
  v_fin_fac date;
  b public.bourses_eleves;
  v_max integer;
  v_dette jsonb;
  v_plafond integer;
BEGIN
  IF private.rch_etat(p_profil) <> 'en_classe' THEN
    RETURN NULL;
  END IF;
  -- Le premier mois d'avance : le meme calcul que `rch_options`.
  SELECT max((e.mois_debut + pg_catalog.make_interval(months => e.nb_mois))::date) INTO v_fin_eng
    FROM public.engagements_prepaiement e WHERE e.profile_id = p_profil;
  SELECT max((x.mois + interval '1 month')::date) INTO v_fin_fac
    FROM public.factures_mensuelles x WHERE x.profile_id = p_profil AND x.statut <> 'annulee';
  v_debut := greatest((v_m0 + interval '1 month')::date, coalesce(v_fin_eng, v_m0), coalesce(v_fin_fac, v_m0));
  b := private.fac_bourse(p_profil, v_debut);
  IF b.id IS NULL THEN
    RETURN NULL;
  END IF;
  -- H22 : les mois d'avance que le reglage laisse apres ce qui est du (le meme calcul que `rch_options`).
  v_dette := private.rch_dette(p_profil);
  v_plafond := greatest(private.rch_mois_max()
                        - CASE WHEN (v_dette ->> 'totalMineur')::bigint > 0
                               THEN pg_catalog.jsonb_array_length(v_dette -> 'mois') ELSE 0 END, 0);
  SELECT coalesce(max(o.nb_mois), 0) INTO v_max FROM private.rch_options(p_profil) o;
  IF v_max = 0 THEN
    -- H22 : « rien a payer » n'est vrai que si rien n'est du.
    IF (v_dette ->> 'totalMineur')::bigint = 0 AND private.rch_prix_avance(p_profil, v_debut, 1) IS NULL THEN
      RETURN pg_catalog.jsonb_build_object('code', 'acces_offert',
        'jusquA', pg_catalog.to_char(b.mois_fin, 'YYYY-MM-DD'), 'maxMois', 0);
    END IF;
    RETURN NULL;
  END IF;
  IF v_max < v_plafond AND b.mois_fin < (v_debut + pg_catalog.make_interval(months => v_plafond - 1))::date THEN
    RETURN pg_catalog.jsonb_build_object('code', 'bourse_fin',
      'jusquA', pg_catalog.to_char(b.mois_fin, 'YYYY-MM-DD'), 'maxMois', v_max);
  END IF;
  RETURN NULL;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 4. Les tarifs publics : une remise de paiement d'avance n'est dite que si elle peut s'appliquer
-- ---------------------------------------------------------------------------
-- Recopie de 20261018140000_pub_tarifs_publics.sql (et de ses retouches) ; ce qui change porte « H22 ».
CREATE OR REPLACE FUNCTION private.pub_tarifs_politique(p public.politiques_commerciales)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
    'version', p.version,
    'dateEffet', pg_catalog.to_char(p.date_effet, 'YYYY-MM-DD'),
    'devise', p.devise,
    -- Les prix publics s'entendent hors taxes (DECISION-TARIFS-2026-10-18).
    'horsTaxes', true,
    'ageAdulte', p.age_formule_adulte,
    'tarifEnfantMineur', p.tarif_enfant_mineur,
    'tarifAdulteMineur', p.tarif_adulte_mineur,
    'essaiActif', p.essai_actif,
    'essaisMax', p.essais_max,
    -- REMB-14 : le delai de retractation, en jours a compter du paiement.
    'remboursementDelaiJours', p.remboursement_delai_jours,
    'remisesFoyer', coalesce((
      SELECT pg_catalog.jsonb_agg(
               pg_catalog.jsonb_build_object('aPartirDuRang', (r ->> 'a_partir_du_rang')::integer)
               || CASE WHEN r ? 'pour_mille'
                    THEN pg_catalog.jsonb_build_object('pourMille', (r ->> 'pour_mille')::integer)
                    ELSE pg_catalog.jsonb_build_object('montantMineur', (r ->> 'remise_mineur')::bigint) END
               ORDER BY (r ->> 'a_partir_du_rang')::integer)
        FROM pg_catalog.jsonb_array_elements(p.remises_par_rang) AS r), '[]'::jsonb),
    -- H22 (18/12/2026) : la remise du trimestre n'est rendue que si 3 mois peuvent se payer en une fois, celle de
    -- l'annee que si 12 le peuvent (reglage paiement.mois_max, 1 par defaut).
    'prepaiement', (
      SELECT CASE
        WHEN t.trimestre IS NULL AND t.annee IS NULL THEN NULL
        ELSE pg_catalog.jsonb_build_object('trimestrielPourMille', t.trimestre, 'annuelPourMille', t.annee) END
        FROM (SELECT CASE WHEN m.n >= 3 THEN p.prepaiement_trimestriel_pour_mille END AS trimestre,
                     CASE WHEN m.n >= 12 THEN p.prepaiement_annuel_pour_mille END AS annee
                FROM (SELECT private.rch_mois_max() AS n) m) t),
    'parrainageCreditMineur', p.parrainage_credit_mineur,
    'bourse', CASE
      WHEN p.bourse_pour_mille IS NULL THEN NULL
      ELSE pg_catalog.jsonb_build_object(
             'pourMille', p.bourse_pour_mille,
             'dureeMois', p.bourse_duree_mois) END,
    'cumulMaxPourMille', p.cumul_max_pour_mille,
    'classes', pg_catalog.jsonb_build_object(
      'tailleEnfant', p.capacite_enfant,
      'tailleAdulte', p.capacite_adulte,
      'ouvertureMinimum', p.minimum_ouverture));
$function$;

-- ---------------------------------------------------------------------------
-- 5. Accorder un acces offert, une bourse ou un prix special recalcule les factures « a financer » couvertes
-- ---------------------------------------------------------------------------
-- Rend le nombre de factures remplacees. Une facture « a financer » de plus de 0 $ d'un mois couvert est annulee
-- (statut, date, auteur du geste, phrase), puis reemise par private.fac_emettre_facture, la fonction de facturation de
-- tous les emetteurs, au prix que la remise donne ; une facture de 0 $ se ferme d'elle-meme (H1-TER). Toutes les
-- factures couvertes d'un profil sont traitees ensemble, par mois croissant (le premier mois garde son prorata). Rien
-- n'est garde si une facture reemise monterait, si rien ne baisse, ou si une facture ne peut pas etre reemise : une
-- ligne audit_logs le dit. Puis le solde du profil finance ce qui reste du, et l'acces suspendu pour une facture
-- annulee est retabli (private.fac_financer_profil).
CREATE OR REPLACE FUNCTION private.h22_recalculer_factures_couvertes(p_bourse uuid, p_origine text)
RETURNS integer
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  b public.bourses_eleves;
  f public.factures_mensuelles;
  v_nouvelle public.factures_mensuelles;
  v_anciennes public.factures_mensuelles[] := ARRAY[]::public.factures_mensuelles[];
  v_motif text;
  v_baisse boolean := false;
  v_detail jsonb := '[]'::jsonb;
  v_n integer := 0;
BEGIN
  SELECT * INTO b FROM public.bourses_eleves WHERE id = p_bourse;
  IF b.id IS NULL OR b.retiree_le IS NOT NULL THEN
    RETURN 0;
  END IF;
  -- Le meme verrou que le financement du profil : aucun paiement ne finance ces factures pendant le recalcul.
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('financement:' || b.profile_id::text, 0));
  -- La phrase de l'annulation : qui (la direction), quoi (la remise et ses mois), depuis quand (le jour du geste).
  v_motif := pg_catalog.format('Remplacée le %s : %s par la direction le %s, de %s à %s ; facture réémise au prix couvert.',
    pg_catalog.to_char(private.fac_aujourdhui(), 'DD/MM/YYYY'),
    CASE b.nature WHEN 'acces_offert' THEN 'accès offert accordé'
                  WHEN 'prix_special' THEN 'prix spécial accordé'
                  ELSE 'bourse accordée' END,
    pg_catalog.to_char((b.accordee_le AT TIME ZONE private.bf1_fuseau_comptable())::date, 'DD/MM/YYYY'),
    pg_catalog.to_char(b.mois_debut, 'MM/YYYY'), pg_catalog.to_char(b.mois_fin, 'MM/YYYY'));
  BEGIN
    FOR f IN SELECT * FROM public.factures_mensuelles x
              WHERE x.profile_id = b.profile_id AND x.statut = 'a_financer' AND x.total_mineur > 0
                AND x.mois BETWEEN b.mois_debut AND b.mois_fin
              ORDER BY x.mois, x.emise_le
              FOR UPDATE LOOP
      v_anciennes := v_anciennes || f;
      UPDATE public.factures_mensuelles
         SET statut = 'annulee', annulee_le = pg_catalog.clock_timestamp(), annulee_par = b.accordee_par,
             motif_annulation = v_motif
       WHERE id = f.id;
    END LOOP;
    IF pg_catalog.cardinality(v_anciennes) = 0 THEN
      RETURN 0;
    END IF;
    FOREACH f IN ARRAY v_anciennes LOOP
      IF NOT private.fac_emettre_facture(f.profile_id, f.mois, b.accordee_par) THEN
        RAISE EXCEPTION 'la facture de % ne peut pas etre reemise', pg_catalog.to_char(f.mois, 'MM/YYYY')
          USING ERRCODE = 'H2201';
      END IF;
      SELECT * INTO v_nouvelle FROM public.factures_mensuelles x
       WHERE x.profile_id = f.profile_id AND x.mois = f.mois AND x.statut <> 'annulee';
      IF v_nouvelle.total_mineur > f.total_mineur THEN
        RAISE EXCEPTION 'la facture de % monterait (% vers %)', pg_catalog.to_char(f.mois, 'MM/YYYY'),
          f.total_mineur, v_nouvelle.total_mineur USING ERRCODE = 'H2201';
      END IF;
      v_baisse := v_baisse OR v_nouvelle.total_mineur < f.total_mineur;
      v_detail := v_detail || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
        'mois', pg_catalog.to_char(f.mois, 'YYYY-MM-DD'), 'ancienne', f.id, 'nouvelle', v_nouvelle.id,
        'avantMineur', f.total_mineur, 'apresMineur', v_nouvelle.total_mineur, 'statut', v_nouvelle.statut));
    END LOOP;
    IF NOT v_baisse THEN
      RAISE EXCEPTION 'aucune facture ne baisse' USING ERRCODE = 'H2201';
    END IF;
  EXCEPTION WHEN SQLSTATE 'H2201' THEN
    PERFORM public.log_sensitive_access('factures_couvertes_non_recalculees', 'bourses_eleves', b.id::text,
      pg_catalog.jsonb_build_object('profile_id', b.profile_id, 'nature', b.nature, 'origine', p_origine,
        'raison', SQLERRM));
    RETURN 0;
  END;
  v_n := pg_catalog.cardinality(v_anciennes);
  PERFORM public.log_sensitive_access('factures_couvertes_recalculees', 'bourses_eleves', b.id::text,
    pg_catalog.jsonb_build_object('profile_id', b.profile_id, 'nature', b.nature, 'origine', p_origine,
      'motif', v_motif, 'factures', v_detail));
  PERFORM private.fac_financer_profil(b.profile_id);
  RETURN v_n;
END;
$function$;
ALTER FUNCTION private.h22_recalculer_factures_couvertes(uuid, text) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.h22_recalculer_factures_couvertes(uuid, text)
  FROM PUBLIC, anon, authenticated, service_role;
COMMENT ON FUNCTION private.h22_recalculer_factures_couvertes(uuid, text) IS
  'H22 : annule puis reemet (private.fac_emettre_facture) les factures « a financer » des mois couverts par une remise accordee apres leur emission ; jamais une facture qui monte ; audit_logs. Privee.';

-- Le declencheur : tout accord (accorder_bourse, accorder_tarif_particulier, ou toute autre insertion). Un echec du
-- recalcul ne bloque jamais l'accord : il est ecrit dans audit_logs, les factures restent comme avant.
CREATE OR REPLACE FUNCTION private.h22_bourse_recalcule_factures()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NEW.retiree_le IS NULL THEN
    BEGIN
      PERFORM private.h22_recalculer_factures_couvertes(NEW.id, 'accord');
    EXCEPTION WHEN OTHERS THEN
      PERFORM public.log_sensitive_access('factures_couvertes_non_recalculees', 'bourses_eleves', NEW.id::text,
        pg_catalog.jsonb_build_object('profile_id', NEW.profile_id, 'nature', NEW.nature, 'origine', 'accord',
          'raison', SQLERRM, 'code', SQLSTATE));
    END;
  END IF;
  RETURN NULL;
END;
$function$;
ALTER FUNCTION private.h22_bourse_recalcule_factures() OWNER TO postgres;
REVOKE ALL ON FUNCTION private.h22_bourse_recalcule_factures() FROM PUBLIC, anon, authenticated, service_role;
COMMENT ON FUNCTION private.h22_bourse_recalcule_factures() IS
  'H22 : apres un accord de bourse, d''acces offert ou de prix special, recalcule les factures couvertes deja emises. Privee.';

CREATE OR REPLACE TRIGGER bourses_eleves_recalcule_factures
  AFTER INSERT ON public.bourses_eleves
  FOR EACH ROW
  EXECUTE FUNCTION private.h22_bourse_recalcule_factures();

DO $droits$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['private.rch_options(uuid)', 'private.rch_limite(uuid)',
                             'private.h13_bornes_reglage(text)',
                             'private.pub_tarifs_politique(public.politiques_commerciales)'] LOOP
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_f);
  END LOOP;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    EXECUTE 'REVOKE ALL ON FUNCTION private.rch_mois_max(), private.rch_sans_remise_avance(jsonb, integer), '
         || 'private.h22_recalculer_factures_couvertes(uuid, text), private.h22_bourse_recalcule_factures(), '
         || 'private.rch_options(uuid), private.rch_limite(uuid), private.h13_bornes_reglage(text), '
         || 'private.pub_tarifs_politique(public.politiques_commerciales) FROM agent_ro';
  END IF;
END
$droits$;

-- ---------------------------------------------------------------------------
-- 6. Les factures deja couvertes et encore reclamees : corrigees une fois, gardees par un compte
-- ---------------------------------------------------------------------------
DO $correction$
DECLARE
  v_n integer;
  v_corrigees integer := 0;
  v_bourse uuid;
BEGIN
  -- La requete de controle du pilote (lecture du 18/12/2026 : 2 lignes, deux acces offerts accordes apres
  -- l'emission de la facture de novembre).
  SELECT pg_catalog.count(*) INTO v_n
    FROM public.factures_mensuelles f
    JOIN public.bourses_eleves b ON b.profile_id = f.profile_id AND b.retiree_le IS NULL
                                AND f.mois BETWEEN b.mois_debut AND b.mois_fin
   WHERE f.statut = 'a_financer' AND f.total_mineur > 0;
  RAISE NOTICE 'H22 : % facture(s) couverte(s) encore « a financer » avant correction', v_n;
  IF v_n NOT IN (0, 2) THEN
    RAISE EXCEPTION 'H22 : % factures couvertes a corriger au lieu de 2 (lecture du 18/12), relire avant d''installer', v_n;
  END IF;
  FOR v_bourse IN SELECT DISTINCT b.id
                    FROM public.factures_mensuelles f
                    JOIN public.bourses_eleves b ON b.profile_id = f.profile_id AND b.retiree_le IS NULL
                                                AND f.mois BETWEEN b.mois_debut AND b.mois_fin
                   WHERE f.statut = 'a_financer' AND f.total_mineur > 0
                   ORDER BY b.id LOOP
    v_corrigees := v_corrigees + private.h22_recalculer_factures_couvertes(v_bourse, 'installation_h22');
  END LOOP;
  RAISE NOTICE 'H22 : % facture(s) corrigee(s)', v_corrigees;
  IF v_corrigees <> v_n THEN
    RAISE EXCEPTION 'H22 : % facture(s) corrigee(s) sur %, rien n''est garde', v_corrigees, v_n;
  END IF;
END
$correction$;

-- ---------------------------------------------------------------------------
-- Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
BEGIN
  IF EXISTS (SELECT 1 FROM public.factures_mensuelles f
               JOIN public.bourses_eleves b ON b.profile_id = f.profile_id AND b.retiree_le IS NULL
                                           AND f.mois BETWEEN b.mois_debut AND b.mois_fin
              WHERE f.statut = 'a_financer' AND f.total_mineur > 0 AND b.pour_mille = 1000) THEN
    RAISE EXCEPTION 'H22 : une facture d''un mois a acces offert reste reclamee';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.app_config WHERE key = 'paiement.mois_max')
     OR private.rch_mois_max() NOT BETWEEN 1 AND 12 THEN
    RAISE EXCEPTION 'H22 : reglage paiement.mois_max absent ou invalide';
  END IF;
  IF private.h13_bornes_reglage('paiement.mois_max') IS DISTINCT FROM pg_catalog.int4range(1, 12, '[]') THEN
    RAISE EXCEPTION 'H22 : bornes du reglage paiement.mois_max';
  END IF;
  FOREACH v_f IN ARRAY ARRAY['private.rch_options(uuid)', 'private.rch_limite(uuid)',
                             'private.pub_tarifs_politique(public.politiques_commerciales)'] LOOP
    IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_f::pg_catalog.regprocedure), 'H22') = 0 THEN
      RAISE EXCEPTION 'H22 : % non retouchee', v_f;
    END IF;
  END LOOP;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgrelid = 'public.bourses_eleves'::pg_catalog.regclass
                    AND t.tgname = 'bourses_eleves_recalcule_factures' AND NOT t.tgisinternal) THEN
    RAISE EXCEPTION 'H22 : declencheur bourses_eleves_recalcule_factures absent';
  END IF;
  FOREACH v_f IN ARRAY ARRAY['private.rch_mois_max()', 'private.rch_sans_remise_avance(jsonb,integer)',
                             'private.h22_recalculer_factures_couvertes(uuid,text)',
                             'private.h22_bourse_recalcule_factures()', 'private.rch_options(uuid)',
                             'private.rch_limite(uuid)', 'private.h13_bornes_reglage(text)',
                             'private.pub_tarifs_politique(public.politiques_commerciales)'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('service_role', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'H22 : % executable par un client', v_f;
    END IF;
  END LOOP;
  -- Les tarifs publics restent lisibles par tous (liste blanche F86, fonction inchangee).
  IF NOT pg_catalog.has_function_privilege('anon', 'public.tarifs_publics()', 'EXECUTE') THEN
    RAISE EXCEPTION 'H22 : tarifs_publics n''est plus lisible par anon';
  END IF;
END
$postflight$;
