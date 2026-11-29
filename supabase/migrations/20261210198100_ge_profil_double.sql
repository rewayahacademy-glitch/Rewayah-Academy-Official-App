-- GE V1-FAMILLE-GESTES, geste "Profil en double" (29/11/2026, demande du directeur pour de vraies familles ; decision
-- K11 du pilote).
--
-- Constat en production (lecture seule, 29/11) : une titulaire qui apprend et qui est en classe porte AUSSI un profil
-- "enfant" a son propre nom, dans la meme classe ; la famille est facturee deux fois. Une autre famille a deux profils
-- d'enfant pour le meme garcon. "Supprimer ce compte" (private.suppr_retirer) n'annule aucune facture et anonymise
-- apres 30 jours ; K2 refuse les mineurs et n'annule que les factures des mois a venir.
--
-- K11 (pilote) : un profil en double n'est pas une personne : ses factures non financees sont annulees, celle du mois
-- courant comprise (motif profil_double). S'il porte de l'argent ou un historique pedagogique, le geste est refuse
-- (historique_a_fusionner), et ce cas attend la vraie fusion (K6, vague 2).
-- K11 precise (pilote, 29/11, apres relecture) : une facture non financee du double pour un mois M n'est annulee que si
-- le profil garde a une facture non annulee pour M (double facturation) ou si M est a venir ; sinon, pour un mois passe
-- ou le mois courant, refus facture_sans_equivalent (une vraie dette ne disparait jamais). Seul un compte de role eleve,
-- hors comptes de l'equipe, et jamais la personne qui agit, peut etre retire comme double (un tuteur se corrige par K2).
-- Une part d'une commande de recharge en cours refuse le geste ; les commandes du double et la facturation des mois
-- touches sont verrouillees avant la verification. Le rang de fratrie n'est pas recalcule : la reponse dit les mois ou
-- la remise du garde reste a revoir.
--
-- Ce que le fichier pose :
--   1. public.retirer_profil_double(p_double, p_garde, p_motif, p_cle) et son inverse
--      public.retablir_profil_double(p_double, p_motif, p_cle), capacite comptes.corriger, agent jamais, meme socle que
--      K1 a K5 (ouvrir, verrous foyer puis eleves, idempotence, private.corrections_comptes avant et apres, journal sur
--      les deux profils et la famille, audit, notification compte_corrige au titulaire).
--      Effets du retrait : les factures a_financer annulables du double (voir K11 precise) sont annulees (motif
--      profil_double), puis private.ge_comptes_sortir (classes quittees, places des seances a venir rendues,
--      pauses annulees, depart, ligne de la demande marquee). Les lignes de seance et de presence passees restent sur le
--      double : rien sur la paie. Puis retrait reversible : profil d'eleve date, profil date (deleted_at, compte
--      desactive, acces ferme), connexion bannie (date finie, 20261125500000), l'ancienne valeur gardee dans "avant".
--      AUCUNE ligne dans private.retraits_comptes : pas d'anonymisation, l'historique d'un double est garde. Releve fait
--      avant d'ecrire (production, 29/11) : aucun declencheur ni invariant n'exige une ligne de retraits_comptes pour un
--      profil date (fonctions qui la lisent : suppr_retirer, suppr_anonymiser, suppr_anonymiser_echus,
--      direction_restaurer_comptes, retraits_comptes_lister, invitation_compte_ancien_a_liberer ; cette derniere admet
--      un profil date sans ligne). Un double n'apparait donc pas dans "Comptes supprimes" : il se retablit ici.
--      L'inverse remet ce que "avant" decrit (profil, profil d'eleve, statut, acces, bannissement, depart, ligne de
--      la demande). Les factures annulees restent annulees, les classes quittees et les pauses annulees ne reviennent
--      pas : la reponse le dit, la direction les reemet ou replace.
--   2. public.apercu_correction connait les deux gestes (classes quittees, chaque facture annulee avec son mois et son
--      montant, mois ou la remise de fratrie du garde reste a revoir, seances qui restent sur le profil retire, places
--      dans des seances a venir hors classe, non touchees).
--   3. public.lire_famille rend les doubles retires de la famille (doublesRetires : id, prenom, nom, retireLe, garde).
--
-- Rien n'est supprime ; aucune donnee existante n'est touchee a l'installation. Aucun caractere non ASCII dans le code
-- executable. FICHIER SANS MOT D'EFFACEMENT (compte : 0) ; sans BEGIN ni COMMIT de premier niveau.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('public.ajouter_profil_eleve_adulte(uuid,text,text,text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_famille_eleve_adulte(uuid,date)') IS NULL THEN
    RAISE EXCEPTION 'GE-PROFIL-DOUBLE : installer d''abord 20261210198000 (ge_famille_gestes)';
  END IF;
  IF pg_catalog.to_regprocedure('private.ge_comptes_sortir(uuid,uuid,uuid,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_titulaire_de(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.fac_mois_courant()') IS NULL
     OR pg_catalog.to_regclass('private.notes_eleve') IS NULL
     OR pg_catalog.to_regclass('public.paiements_saisis') IS NULL
     OR pg_catalog.to_regclass('public.paiements_soumis') IS NULL
     OR pg_catalog.to_regclass('public.wallet_entries') IS NULL
     OR pg_catalog.to_regclass('public.bourses_eleves') IS NULL
     OR pg_catalog.to_regclass('public.evaluations') IS NULL
     OR pg_catalog.to_regclass('public.sourates_validees') IS NULL
     OR pg_catalog.to_regclass('public.seance_resumes') IS NULL
     OR pg_catalog.to_regclass('public.cahier_observations') IS NULL
     OR pg_catalog.to_regclass('public.learning_assignment') IS NULL
     OR pg_catalog.to_regclass('public.progression_historique') IS NULL
     OR pg_catalog.to_regclass('public.com_messages') IS NULL THEN
    RAISE EXCEPTION 'GE-PROFIL-DOUBLE : une table ou une aide lue par le geste manque';
  END IF;
  IF pg_catalog.to_regprocedure('public.retirer_profil_double(uuid,uuid,text,uuid)') IS NOT NULL
     OR EXISTS (SELECT 1 FROM private.gestes_catalogue g WHERE g.nom IN ('retirer_profil_double', 'retablir_profil_double')) THEN
    RAISE EXCEPTION 'GE-PROFIL-DOUBLE : le geste est deja installe';
  END IF;
  -- La facture d'un mois a financer s'annule (statut seul) : regle de private.fac_facture_figee.
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                  WHERE p.oid = 'private.fac_facture_figee()'::pg_catalog.regprocedure
                    AND p.prosrc LIKE '%OLD.statut = ''a_financer'' AND NEW.statut IN (''financee'', ''annulee'')%') THEN
    RAISE EXCEPTION 'GE-PROFIL-DOUBLE : la regle d''annulation des factures a change, relire le geste';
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
    RAISE EXCEPTION 'GE-PROFIL-DOUBLE : ancre % trouvee % fois (% attendue)', p_nom, v_n, p_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

CREATE OR REPLACE FUNCTION pg_temp.empreinte(p_f regprocedure)
RETURNS void
LANGUAGE plpgsql
AS $f$
DECLARE
  v_com text := coalesce(pg_catalog.obj_description(p_f, 'pg_proc'), '');
BEGIN
  IF v_com LIKE '%md5_functiondef=%' THEN
    v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p_f)));
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', p_f, v_com);
  END IF;
END;
$f$;

-- ---------------------------------------------------------------------------
-- 1. Le catalogue des gestes
-- ---------------------------------------------------------------------------
INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
  ('retirer_profil_double', 'comptes.corriger', 'comptes',
   'Retirer un profil d''eleve en double d''une famille (la meme personne inscrite deux fois) : ses factures non financees sont annulees, son historique est garde',
   '[{"nom":"p_double","type":"uuid","requis":true,"sens":"le profil en double, a retirer"},{"nom":"p_garde","type":"uuid","requis":true,"sens":"le profil de la meme personne, a garder (meme famille)"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi, de 3 a 500 signes"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'jamais', 'V1-FAMILLE-GESTES'),
  ('retablir_profil_double', 'comptes.corriger', 'comptes',
   'Retablir un profil retire comme profil en double par erreur (les factures annulees restent annulees)',
   '[{"nom":"p_double","type":"uuid","requis":true,"sens":"le profil retire comme double"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi, de 3 a 500 signes"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'jamais', 'V1-FAMILLE-GESTES');

-- ---------------------------------------------------------------------------
-- 2. Aides privees (aucun droit pour les roles de l'API)
-- ---------------------------------------------------------------------------

-- Ce que porte un profil : argent et historique pedagogique. Tout nombre non nul (et plus d'une ligne de progression)
-- interdit le retrait : c'est une fusion (K6, vague 2). Une part d'une commande de recharge en cours (Stripe) compte :
-- sinon, le profil retire, le webhook de la commande echouerait (bf1_valider_beneficiaire) et rien ne serait credite.
CREATE FUNCTION private.ge_double_historique(p_double uuid)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
    'facturesFinancees', (SELECT pg_catalog.count(*) FROM public.factures_mensuelles f
                           WHERE f.profile_id = p_double AND f.statut = 'financee'),
    'paiements', (SELECT pg_catalog.count(*) FROM public.paiements_saisis x WHERE x.profile_id = p_double)
                 + (SELECT pg_catalog.count(*) FROM public.paiements_soumis x WHERE x.profile_id = p_double),
    'paiementsEnCours', (SELECT pg_catalog.count(*) FROM public.commandes_recharge_allocations a
                           JOIN public.commandes_recharge c ON c.id = a.commande_id
                          WHERE a.profile_id = p_double
                            AND c.etat IN ('preparing', 'awaiting_confirmation', 'confirmed', 'allocation_in_progress')),
    'portefeuille', (SELECT pg_catalog.count(*) FROM public.wallet_entries x WHERE x.beneficiaire_id = p_double),
    'bourses', (SELECT pg_catalog.count(*) FROM public.bourses_eleves x WHERE x.profile_id = p_double),
    'evaluations', (SELECT pg_catalog.count(*) FROM public.evaluations x WHERE x.student_id = p_double),
    'souratesValidees', (SELECT pg_catalog.count(*) FROM public.sourates_validees x WHERE x.student_id = p_double),
    'resumes', (SELECT pg_catalog.count(*) FROM public.seance_resumes x WHERE x.student_id = p_double),
    'observations', (SELECT pg_catalog.count(*) FROM public.cahier_observations x WHERE x.student_id = p_double),
    'devoirs', (SELECT pg_catalog.count(*) FROM public.learning_assignment x WHERE x.student_id = p_double),
    'notes', (SELECT pg_catalog.count(*) FROM private.notes_eleve x WHERE x.eleve_id = p_double),
    'progression', (SELECT pg_catalog.count(*) FROM public.progression_historique x WHERE x.student_id = p_double),
    'messages', (SELECT pg_catalog.count(*) FROM public.com_messages x WHERE x.auteur_id = p_double));
$function$;

-- Les factures non financees du double qui seront annulees (K11 precise par le pilote, 29/11) : un mois a venir, ou un
-- mois ou le profil garde a lui aussi une facture non annulee (c'est une double facturation). Une facture d'un mois
-- passe ou du mois courant sans equivalent chez le garde est une vraie dette : elle n'est jamais annulee ici.
CREATE FUNCTION private.ge_double_facture_annulable(p_mois date, p_garde uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT p_mois > private.fac_mois_courant()
      OR EXISTS (SELECT 1 FROM public.factures_mensuelles g
                  WHERE g.profile_id = p_garde AND g.mois = p_mois AND g.statut <> 'annulee');
$function$;

-- Ce que le retrait ferait : un seul calcul, pour l'apercu et pour la reponse du geste.
CREATE FUNCTION private.ge_double_effets(p_double uuid, p_garde uuid)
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
    -- Un mois touche ou le double avait un rang de fratrie plus petit que le garde : la remise du garde (calculee sur
    -- son rang) reste a revoir par la direction. Rien n'est recalcule ici.
    'rangARevoir', (SELECT coalesce(pg_catalog.jsonb_agg(DISTINCT f.mois ORDER BY f.mois), '[]'::jsonb)
                      FROM public.factures_mensuelles f
                      JOIN public.factures_mensuelles g
                        ON g.profile_id = p_garde AND g.mois = f.mois AND g.statut <> 'annulee'
                     WHERE f.profile_id = p_double AND f.statut = 'a_financer'
                       AND f.rang_familial < g.rang_familial),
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

-- La derniere correction de comptes d'un profil (pour savoir s'il a ete retire comme double, et ce qu'il faut rouvrir).
CREATE FUNCTION private.ge_double_derniere(p_profil uuid)
RETURNS private.corrections_comptes
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT c.* FROM private.corrections_comptes c
   WHERE c.profile_id = p_profil
   ORDER BY c.cree_le DESC, c.id DESC LIMIT 1;
$function$;

-- Le retrait : rend NULL si le geste est possible, sinon {code, params}.
CREATE FUNCTION private.ge_double_verif(p_double uuid, p_garde uuid, p_acteur uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_d public.profiles;
  v_g public.profiles;
  v_h jsonb;
  v_n bigint;
  v_mois jsonb;
BEGIN
  SELECT p.* INTO v_d FROM public.profiles p WHERE p.id = p_double;
  IF NOT FOUND THEN
    RETURN pg_catalog.jsonb_build_object('code', 'introuvable', 'params', pg_catalog.jsonb_build_object('cible', 'profil'));
  END IF;
  IF v_d.deleted_at IS NOT NULL THEN
    IF (private.ge_double_derniere(p_double)).geste = 'retirer_profil_double' THEN
      RETURN pg_catalog.jsonb_build_object('code', 'deja_fait', 'params', '{}'::jsonb);
    END IF;
    RETURN pg_catalog.jsonb_build_object('code', 'introuvable', 'params', pg_catalog.jsonb_build_object('cible', 'profil'));
  END IF;
  IF p_double IS NOT DISTINCT FROM p_acteur THEN
    RETURN pg_catalog.jsonb_build_object('code', 'etat_incompatible', 'params', pg_catalog.jsonb_build_object('etat', 'soi_meme'));
  END IF;
  IF p_garde IS NULL OR p_garde = p_double THEN
    RETURN pg_catalog.jsonb_build_object('code', 'parametre_invalide', 'params', pg_catalog.jsonb_build_object('champ', 'garde'));
  END IF;
  SELECT p.* INTO v_g FROM public.profiles p WHERE p.id = p_garde;
  IF NOT FOUND OR v_g.deleted_at IS NOT NULL THEN
    RETURN pg_catalog.jsonb_build_object('code', 'introuvable', 'params', pg_catalog.jsonb_build_object('cible', 'garde'));
  END IF;
  IF v_d.household_id IS NULL OR v_g.household_id IS DISTINCT FROM v_d.household_id THEN
    RETURN pg_catalog.jsonb_build_object('code', 'etat_incompatible', 'params', pg_catalog.jsonb_build_object('etat', 'autre_famille'));
  END IF;
  IF private.ge_titulaire_de(v_d.household_id) IS NOT DISTINCT FROM p_double THEN
    RETURN pg_catalog.jsonb_build_object('code', 'double_titulaire', 'params', '{}'::jsonb);
  END IF;
  -- Seul un compte d'eleve est un double : un tuteur qui apprend se corrige par K2 (son compte reste), un compte de
  -- l'equipe jamais par ce geste.
  IF v_d.role IS DISTINCT FROM 'student'
     OR EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = p_double) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'etat_incompatible', 'params', pg_catalog.jsonb_build_object('etat', 'role'));
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.student_profiles s WHERE s.profile_id = p_double AND s.deleted_at IS NULL) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'pas_eleve', 'params', pg_catalog.jsonb_build_object('cible', 'profil'));
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.student_profiles s WHERE s.profile_id = p_garde AND s.deleted_at IS NULL) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'garde_pas_eleve', 'params', '{}'::jsonb);
  END IF;
  IF EXISTS (SELECT 1 FROM public.session_participants sp
               JOIN public.sessions s ON s.id = sp.session_id
              WHERE sp.profile_id IN (p_double, p_garde) AND sp.deleted_at IS NULL AND s.deleted_at IS NULL
                AND s.status IN ('preflight', 'in_progress')) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'seance_en_cours', 'params', '{}'::jsonb);
  END IF;
  v_h := private.ge_double_historique(p_double);
  SELECT pg_catalog.count(*) INTO v_n
    FROM pg_catalog.jsonb_each(v_h) e
   WHERE (e.key = 'progression' AND (e.value #>> '{}')::bigint > 1)
      OR (e.key <> 'progression' AND (e.value #>> '{}')::bigint > 0);
  IF v_n > 0 THEN
    RETURN pg_catalog.jsonb_build_object('code', 'historique_a_fusionner', 'params', v_h);
  END IF;
  -- Une vraie dette ne disparait jamais : une facture non financee d'un mois passe ou du mois courant, sans facture du
  -- garde pour le meme mois, refuse le geste (les mois en parametres).
  SELECT pg_catalog.jsonb_agg(DISTINCT f.mois ORDER BY f.mois) INTO v_mois
    FROM public.factures_mensuelles f
   WHERE f.profile_id = p_double AND f.statut = 'a_financer'
     AND NOT private.ge_double_facture_annulable(f.mois, p_garde);
  IF v_mois IS NOT NULL THEN
    RETURN pg_catalog.jsonb_build_object('code', 'facture_sans_equivalent', 'params', pg_catalog.jsonb_build_object('mois', v_mois));
  END IF;
  RETURN NULL;
END;
$function$;

-- L'inverse : seul un profil retire comme double se retablit ici.
CREATE FUNCTION private.ge_double_verif_retablir(p_double uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_d public.profiles;
  v_c private.corrections_comptes;
BEGIN
  SELECT p.* INTO v_d FROM public.profiles p WHERE p.id = p_double;
  IF NOT FOUND THEN
    RETURN pg_catalog.jsonb_build_object('code', 'introuvable', 'params', pg_catalog.jsonb_build_object('cible', 'profil'));
  END IF;
  v_c := private.ge_double_derniere(p_double);
  IF v_d.deleted_at IS NULL THEN
    IF v_c.geste = 'retablir_profil_double' THEN
      RETURN pg_catalog.jsonb_build_object('code', 'deja_fait', 'params', '{}'::jsonb);
    END IF;
    RETURN pg_catalog.jsonb_build_object('code', 'etat_incompatible', 'params', pg_catalog.jsonb_build_object('etat', 'pas_un_double'));
  END IF;
  IF v_c.geste IS DISTINCT FROM 'retirer_profil_double' THEN
    RETURN pg_catalog.jsonb_build_object('code', 'etat_incompatible', 'params', pg_catalog.jsonb_build_object('etat', 'pas_un_double'));
  END IF;
  -- Un compte supprime par "Supprimer ce compte" se restaure par sa propre page, jamais ici.
  IF EXISTS (SELECT 1 FROM private.retraits_comptes r WHERE r.profile_id = p_double AND r.restaure_le IS NULL) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'etat_incompatible', 'params', pg_catalog.jsonb_build_object('etat', 'compte_supprime'));
  END IF;
  IF v_d.household_id IS NULL
     OR NOT EXISTS (SELECT 1 FROM public.households h WHERE h.id = v_d.household_id AND h.deleted_at IS NULL) THEN
    RETURN pg_catalog.jsonb_build_object('code', 'etat_incompatible', 'params', pg_catalog.jsonb_build_object('etat', 'sans_foyer'));
  END IF;
  RETURN NULL;
END;
$function$;

-- Ce que l'inverse ne remet pas : les factures annulees, les classes quittees et les pauses annulees (gestes ordinaires
-- de la direction).
CREATE FUNCTION private.ge_double_effets_retablir(p_double uuid)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
    'facturesRestentAnnulees',
      coalesce(pg_catalog.jsonb_array_length((private.ge_double_derniere(p_double)).avant #> '{annule,factures}'), 0),
    'classesNonRetablies',
      coalesce(pg_catalog.jsonb_array_length((private.ge_double_derniere(p_double)).avant #> '{annule,appartenances}'), 0),
    'pausesNonRetablies',
      coalesce(pg_catalog.jsonb_array_length((private.ge_double_derniere(p_double)).avant #> '{annule,pauses}'), 0));
$function$;

-- ---------------------------------------------------------------------------
-- 3. Le retrait du profil en double
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.retirer_profil_double(p_double uuid, p_garde uuid, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_acteur uuid;
  v_motif text := pg_catalog.btrim(coalesce(p_motif, ''));
  v_foyer uuid;
  v_v jsonb;
  v_avant jsonb;
  v_effets jsonb;
  v_p public.profiles;
  v_factures jsonb;
  v_sortie jsonb;
  v_banni timestamptz;
  v_avec_ban boolean;
  v_maintenant timestamptz := pg_catalog.clock_timestamp();
  v_id uuid := pg_catalog.gen_random_uuid();
  v_donnees jsonb;
  v_titulaire uuid;
  v_mois date;
BEGIN
  v_o := private.ge_ouvrir('retirer_profil_double', p_cle,
    pg_catalog.jsonb_build_object('double', p_double, 'garde', p_garde), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;

  -- Verrous : foyer, puis les deux profils dans un ordre fixe (le plus petit identifiant d'abord). Etat relu apres.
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

  v_v := private.ge_double_verif(p_double, p_garde, v_acteur);
  IF v_v IS NOT NULL THEN
    IF v_v ->> 'code' = 'deja_fait' THEN
      RETURN private.ge_comptes_deja('retirer_profil_double', v_o, 'eleve', p_double,
        ARRAY['retirer_profil_double'], pg_catalog.jsonb_build_object('double', p_double, 'garde', p_garde));
    END IF;
    RETURN private.ge_refuser('retirer_profil_double', v_o, v_v ->> 'code', v_v -> 'params', 'eleve', p_double);
  END IF;

  SELECT p.* INTO v_p FROM public.profiles p WHERE p.id = p_double;
  v_effets := private.ge_double_effets(p_double, p_garde);
  v_avant := private.ge_comptes_etat(p_double);

  -- 1. Ses factures non financees d'un mois a venir, ou d'un mois ou le garde est aussi facture (K11 precise) :
  --    annulees, jamais supprimees. La verification a deja refuse une facture passee sans equivalent (vraie dette) et
  --    une facture financee (historique_a_fusionner).
  WITH u AS (
    UPDATE public.factures_mensuelles f
       SET statut = 'annulee', annulee_le = v_maintenant, annulee_par = v_acteur, motif_annulation = 'profil_double'
     WHERE f.profile_id = p_double AND f.statut = 'a_financer'
       AND private.ge_double_facture_annulable(f.mois, p_garde)
    RETURNING f.id, f.mois, f.total_mineur, f.devise)
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'id', u.id, 'mois', u.mois, 'totalMineur', u.total_mineur, 'devise', u.devise) ORDER BY u.mois, u.id), '[]'::jsonb)
    INTO v_factures FROM u;

  -- 2. Classes, places des seances a venir, pauses, depart, ligne de la demande : l'aide des corrections de comptes.
  --    Les seances passees et leurs presences restent sur le profil retire (rien sur la paie).
  v_sortie := private.ge_comptes_sortir(p_double, v_foyer, v_acteur, v_motif);

  -- 3. Le retrait reversible du profil : profil d'eleve date, profil date, compte desactive, acces ferme.
  UPDATE public.student_profiles s SET deleted_at = v_maintenant
   WHERE s.profile_id = p_double AND s.deleted_at IS NULL;
  UPDATE public.profiles p
     SET deleted_at = v_maintenant, account_status = 'disabled', access_until = v_maintenant,
         updated_at = pg_catalog.now()
   WHERE p.id = p_double;

  -- 4. Plus de connexion : banni jusqu'a une date finie (20261125500000) ; l'ancienne valeur est gardee pour l'inverse.
  --    La colonne est lue au catalogue (schema auth de Supabase ; absente d'un Postgres nu).
  v_avec_ban := EXISTS (SELECT 1 FROM information_schema.columns c
                         WHERE c.table_schema = 'auth' AND c.table_name = 'users' AND c.column_name = 'banned_until');
  IF v_avec_ban THEN
    EXECUTE pg_catalog.format('SELECT u.banned_until FROM auth.users u WHERE u.id = %L', p_double) INTO v_banni;
    EXECUTE pg_catalog.format(
      'UPDATE auth.users SET banned_until = ''2999-12-31 00:00:00+00''::timestamptz WHERE id = %L', p_double);
  END IF;

  -- Ce que l'inverse rouvre : statut du compte (dans ge_comptes_etat), acces et bannissement d'avant.
  v_avant := v_avant || pg_catalog.jsonb_build_object(
    'acces_avant', v_p.access_until, 'banni_avant', v_banni, 'avec_ban', v_avec_ban, 'garde', p_garde);

  v_donnees := pg_catalog.jsonb_build_object(
    'double', p_double, 'garde', p_garde, 'foyer', v_foyer,
    'classesQuittees', v_sortie -> 'classesQuittees',
    'pausesAnnulees', v_sortie -> 'pausesAnnulees',
    'facturesAnnulees', pg_catalog.jsonb_array_length(v_factures),
    'factures', v_factures,
    'rangARevoir', v_effets -> 'rangARevoir',
    'seancesConservees', v_effets -> 'seancesConservees',
    'seancesAVenirHorsClasse', v_effets -> 'seancesAVenirHorsClasse');

  INSERT INTO private.corrections_comptes (id, geste, profile_id, foyer_id, acteur_id, cle, avant, apres)
  VALUES (v_id, 'retirer_profil_double', p_double, v_foyer, v_acteur, p_cle,
          v_avant || pg_catalog.jsonb_build_object('annule',
            (v_sortie -> 'defaire') || pg_catalog.jsonb_build_object('factures', v_factures)),
          private.ge_comptes_etat(p_double) || pg_catalog.jsonb_build_object('garde', p_garde));

  -- Le journal du profil garde (celui du double et de la famille est ecrit par la conclusion).
  INSERT INTO private.ge_journal
    (geste, acteur_id, par_agent, agent_cle_id, cible_type, cible_id, foyer_id, issue, code, motif, details)
  VALUES
    ('retirer_profil_double', v_acteur, coalesce((v_o ->> 'par_agent')::boolean, false),
     nullif(v_o ->> 'agent_cle', '')::uuid, 'eleve', p_garde, v_foyer, 'fait', 'fait', nullif(v_motif, ''),
     pg_catalog.jsonb_build_object('correction', v_id, 'double', p_double, 'role', 'garde'));

  v_titulaire := private.ge_titulaire_de(v_foyer);
  IF v_titulaire IS NOT NULL THEN
    PERFORM private.ge_notifier_personne(v_titulaire, 'compte_corrige',
      pg_catalog.jsonb_build_object('nature', 'profil_double_retire'), '/tuteur', 'compte_corrige:' || v_id::text);
  END IF;

  RETURN private.ge_comptes_conclure('retirer_profil_double', p_cle, v_o, v_id, p_double, v_foyer, v_motif, v_donnees);
END;
$function$;

-- ---------------------------------------------------------------------------
-- 4. L'inverse : retablir un profil retire comme double
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.retablir_profil_double(p_double uuid, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_acteur uuid;
  v_motif text := pg_catalog.btrim(coalesce(p_motif, ''));
  v_foyer uuid;
  v_v jsonb;
  v_c private.corrections_comptes;
  v_annule jsonb;
  v_avant jsonb;
  v_effets jsonb;
  v_id uuid := pg_catalog.gen_random_uuid();
  v_titulaire uuid;
BEGIN
  v_o := private.ge_ouvrir('retablir_profil_double', p_cle, pg_catalog.jsonb_build_object('double', p_double), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  v_acteur := (v_o ->> 'acteur')::uuid;

  v_foyer := private.ge_foyer_de(p_double);
  IF v_foyer IS NOT NULL THEN PERFORM private.ge_verrouiller('foyer', v_foyer); END IF;
  IF p_double IS NOT NULL THEN PERFORM private.ge_verrouiller('eleve', p_double); END IF;

  v_v := private.ge_double_verif_retablir(p_double);
  IF v_v IS NOT NULL THEN
    IF v_v ->> 'code' = 'deja_fait' THEN
      RETURN private.ge_comptes_deja('retablir_profil_double', v_o, 'eleve', p_double,
        ARRAY['retablir_profil_double'], pg_catalog.jsonb_build_object('double', p_double));
    END IF;
    RETURN private.ge_refuser('retablir_profil_double', v_o, v_v ->> 'code', v_v -> 'params', 'eleve', p_double);
  END IF;

  v_c := private.ge_double_derniere(p_double);
  v_annule := coalesce(v_c.avant -> 'annule', '{}'::jsonb);
  v_effets := private.ge_double_effets_retablir(p_double);
  v_avant := private.ge_comptes_etat(p_double);

  -- Le profil et son compte, comme avant le retrait.
  UPDATE public.profiles p
     SET deleted_at = NULL,
         account_status = coalesce(nullif(v_c.avant ->> 'statut_compte', '')::public.account_status, p.account_status),
         access_until = nullif(v_c.avant ->> 'acces_avant', '')::timestamptz,
         updated_at = pg_catalog.now()
   WHERE p.id = p_double;
  UPDATE public.student_profiles s SET deleted_at = NULL WHERE s.profile_id = p_double AND s.deleted_at IS NOT NULL;
  IF coalesce((v_c.avant ->> 'avec_ban')::boolean, false)
     AND EXISTS (SELECT 1 FROM information_schema.columns c
                  WHERE c.table_schema = 'auth' AND c.table_name = 'users' AND c.column_name = 'banned_until') THEN
    EXECUTE pg_catalog.format('UPDATE auth.users SET banned_until = %L::timestamptz WHERE id = %L',
                              nullif(v_c.avant ->> 'banni_avant', ''), p_double);
  END IF;

  -- Le depart de correction et la ligne de la demande que le retrait avait ecrits, et seulement ceux-la.
  UPDATE public.eleve_departs d
     SET annule_le = pg_catalog.clock_timestamp(), annule_par = v_acteur, annule_motif = v_motif
   WHERE d.eleve_id = p_double AND d.nature = 'correction_compte' AND d.annule_le IS NULL AND d.reinscrit_le IS NULL
     AND (v_annule ->> 'depart') IS NOT NULL AND d.id = (v_annule ->> 'depart')::uuid;
  UPDATE public.candidature_apprenants a SET retire_le = NULL
   WHERE a.profil_eleve_id = p_double AND a.retire_le IS NOT NULL
     AND a.id IN (SELECT pg_catalog.jsonb_array_elements_text(coalesce(v_annule -> 'apprenants', '[]'::jsonb))::uuid);

  INSERT INTO private.corrections_comptes (id, geste, profile_id, foyer_id, acteur_id, cle, avant, apres)
  VALUES (v_id, 'retablir_profil_double', p_double, v_foyer, v_acteur, p_cle, v_avant, private.ge_comptes_etat(p_double));

  v_titulaire := private.ge_titulaire_de(v_foyer);
  IF v_titulaire IS NOT NULL THEN
    PERFORM private.ge_notifier_personne(v_titulaire, 'compte_corrige',
      pg_catalog.jsonb_build_object('nature', 'profil_double_retabli'), '/tuteur', 'compte_corrige:' || v_id::text);
  END IF;

  RETURN private.ge_comptes_conclure('retablir_profil_double', p_cle, v_o, v_id, p_double, v_foyer, v_motif,
    pg_catalog.jsonb_build_object('double', p_double, 'foyer', v_foyer) || v_effets);
END;
$function$;

-- ---------------------------------------------------------------------------
-- 5. apercu_correction connait les deux gestes
-- ---------------------------------------------------------------------------
DO $apercu$
DECLARE
  v_f constant regprocedure := 'public.apercu_correction(text,uuid,jsonb)'::regprocedure;
BEGIN
  EXECUTE pg_temp.remplacer(pg_catalog.pg_get_functiondef(v_f),
$a$    WHEN 'changer_type_eleve' THEN$a$,
$b$    WHEN 'retirer_profil_double' THEN
      v_v := private.ge_double_verif(p_profil, nullif(v_par ->> 'garde', '')::uuid,
                                     private.exiger_capacite('comptes.corriger'));
      v_effets := private.ge_double_effets(p_profil, nullif(v_par ->> 'garde', '')::uuid);
    WHEN 'retablir_profil_double' THEN
      v_v := private.ge_double_verif_retablir(p_profil);
      v_effets := private.ge_double_effets_retablir(p_profil);
    WHEN 'changer_type_eleve' THEN$b$,
    1, 'apercu_correction');
  PERFORM pg_temp.empreinte(v_f);
END
$apercu$;

-- ---------------------------------------------------------------------------
-- 6. lire_famille rend les doubles retires de la famille
-- ---------------------------------------------------------------------------
DO $lire_famille$
DECLARE
  v_f constant regprocedure := 'public.lire_famille(uuid)'::regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
$a$  v_second_eleve jsonb := NULL;
BEGIN$a$,
$b$  v_second_eleve jsonb := NULL;
  v_doubles jsonb;
BEGIN$b$,
    1, 'lire_famille declaration');

  v_def := pg_temp.remplacer(v_def,
$a$  RETURN pg_catalog.jsonb_build_object(
    'id', p_foyer,$a$,
$b$  -- Les profils retires comme doubles (V1-FAMILLE-GESTES) : la derniere correction de chacun est ce retrait.
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'id', c.profile_id,
           'prenom', CASE WHEN v_masque THEN NULL ELSE d.first_name END,
           'nom', CASE WHEN v_masque THEN NULL ELSE d.last_name END,
           'retireLe', c.cree_le,
           'garde', g.id,
           'gardePrenom', CASE WHEN v_masque THEN NULL ELSE g.first_name END,
           'gardeNom', CASE WHEN v_masque THEN NULL ELSE g.last_name END) ORDER BY c.cree_le DESC, c.id), '[]'::jsonb)
    INTO v_doubles
    FROM private.corrections_comptes c
    JOIN public.profiles d ON d.id = c.profile_id AND d.deleted_at IS NOT NULL
    LEFT JOIN public.profiles g ON g.id = nullif(c.apres ->> 'garde', '')::uuid
   WHERE c.foyer_id = p_foyer AND c.geste = 'retirer_profil_double'
     AND NOT EXISTS (SELECT 1 FROM private.corrections_comptes c2
                      WHERE c2.profile_id = c.profile_id AND (c2.cree_le, c2.id) > (c.cree_le, c.id));

  RETURN pg_catalog.jsonb_build_object(
    'id', p_foyer,$b$,
    1, 'lire_famille retour');

  v_def := pg_temp.remplacer(v_def,
$a$    'journal', v_journal);$a$,
$b$    'journal', v_journal,
    'doublesRetires', v_doubles);$b$,
    1, 'lire_famille doubles');

  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$lire_famille$;

COMMENT ON FUNCTION public.lire_famille(uuid) IS
  'V1-S-PERSONNES, retouchee par V1-FAMILLE-GESTES (20261210198000, 20261210198100): guard_type=CAPACITE:eleves.voir; courriel et whatsapp : CAPACITE:eleves.voir_contact (lecture tracee); owner=postgres; search_path=""; VOLATILE (elle ecrit le journal des acces : 20261210196000); date=2026-11-29. L''arbre d''une famille (DECISIONS F5) ; pour chaque adulte : role, apprend, eleve, profilRetire ; les profils retires comme doubles (doublesRetires).';

-- ---------------------------------------------------------------------------
-- 7. Proprietaire, droits, commentaires
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.ge_double_historique(uuid)'::pg_catalog.regprocedure,
    'private.ge_double_facture_annulable(date,uuid)'::pg_catalog.regprocedure,
    'private.ge_double_effets(uuid,uuid)'::pg_catalog.regprocedure,
    'private.ge_double_derniere(uuid)'::pg_catalog.regprocedure,
    'private.ge_double_verif(uuid,uuid,uuid)'::pg_catalog.regprocedure,
    'private.ge_double_verif_retablir(uuid)'::pg_catalog.regprocedure,
    'private.ge_double_effets_retablir(uuid)'::pg_catalog.regprocedure
  ] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
    FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
      END IF;
    END LOOP;
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f,
      'V1-FAMILLE-GESTES (profil en double): guard_type=PRIVATE_HELPER; owner=postgres; search_path=""; aucun droit pour les roles de l''API; date=2026-11-29.');
  END LOOP;

  FOREACH v_f IN ARRAY ARRAY[
    'public.retirer_profil_double(uuid,uuid,text,uuid)'::pg_catalog.regprocedure,
    'public.retablir_profil_double(uuid,text,uuid)'::pg_catalog.regprocedure
  ] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
    FOREACH v_role IN ARRAY ARRAY['anon', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
      END IF;
    END LOOP;
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_f);
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f, pg_catalog.format(
      'V1-FAMILLE-GESTES (K11, profil en double): signature=%s; guard_type=CAPACITE:comptes.corriger; owner=postgres; search_path=""; VOLATILE; date=2026-11-29. Transaction unique, motif, cle d''idempotence, reponse uniforme CONTRAT-V1 1.2, rien n''est supprime, aucune anonymisation. Must-pass: supabase/tests/scenarios_ge_famille_gestes.sql.',
      v_f::text));
  END LOOP;
END
$droits$;

-- ---------------------------------------------------------------------------
-- 8. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.ge_double_historique(uuid)'::pg_catalog.regprocedure,
    'private.ge_double_facture_annulable(date,uuid)'::pg_catalog.regprocedure,
    'private.ge_double_effets(uuid,uuid)'::pg_catalog.regprocedure,
    'private.ge_double_derniere(uuid)'::pg_catalog.regprocedure,
    'private.ge_double_verif(uuid,uuid,uuid)'::pg_catalog.regprocedure,
    'private.ge_double_verif_retablir(uuid)'::pg_catalog.regprocedure,
    'private.ge_double_effets_retablir(uuid)'::pg_catalog.regprocedure,
    'public.retirer_profil_double(uuid,uuid,text,uuid)'::pg_catalog.regprocedure,
    'public.retablir_profil_double(uuid,text,uuid)'::pg_catalog.regprocedure,
    'public.apercu_correction(text,uuid,jsonb)'::pg_catalog.regprocedure,
    'public.lire_famille(uuid)'::pg_catalog.regprocedure
  ] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = v_f AND p.prosecdef
                      AND p.proowner = 'postgres'::pg_catalog.regrole
                      AND p.proconfig @> ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'GE-PROFIL-DOUBLE : % n''est pas SECURITY DEFINER, a postgres, search_path vide', v_f;
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = v_f AND p.prosrc ~ '[^[:ascii:]]') THEN
      RAISE EXCEPTION 'GE-PROFIL-DOUBLE : % porte un caractere non ASCII dans son code', v_f;
    END IF;
    IF v_f::text LIKE 'private.%' THEN
      FOREACH v_role IN ARRAY ARRAY['public', 'anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
        IF (v_role = 'public' OR EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role))
           AND pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
          RAISE EXCEPTION 'GE-PROFIL-DOUBLE : % peut executer l''aide privee %', v_role, v_f;
        END IF;
      END LOOP;
    ELSE
      FOREACH v_role IN ARRAY ARRAY['public', 'anon', 'service_role', 'agent_ro'] LOOP
        IF (v_role = 'public' OR EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role))
           AND pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
          RAISE EXCEPTION 'GE-PROFIL-DOUBLE : % peut executer %', v_role, v_f;
        END IF;
      END LOOP;
      IF NOT pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
        RAISE EXCEPTION 'GE-PROFIL-DOUBLE : authenticated ne peut pas executer %', v_f;
      END IF;
    END IF;
  END LOOP;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
              WHERE p.oid IN ('public.retirer_profil_double(uuid,uuid,text,uuid)'::pg_catalog.regprocedure,
                              'public.retablir_profil_double(uuid,text,uuid)'::pg_catalog.regprocedure,
                              'public.lire_famille(uuid)'::pg_catalog.regprocedure)
                AND p.provolatile <> 'v') THEN
    RAISE EXCEPTION 'GE-PROFIL-DOUBLE : les gestes et lire_famille doivent etre VOLATILE';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
              WHERE p.oid = 'public.apercu_correction(text,uuid,jsonb)'::pg_catalog.regprocedure
                AND (p.provolatile <> 's' OR p.prosrc ~* 'log_sensitive_access'
                     OR p.prosrc ~* '\m(insert\s+into|update\s+[a-z_.]+\s+set)\M')) THEN
    RAISE EXCEPTION 'GE-PROFIL-DOUBLE : apercu_correction doit rester une lecture STABLE qui n''ecrit rien';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.lire_famille(uuid)'::pg_catalog.regprocedure),
                       '''doublesRetires'', v_doubles') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.apercu_correction(text,uuid,jsonb)'::pg_catalog.regprocedure),
                          'ge_double_verif_retablir') = 0 THEN
    RAISE EXCEPTION 'GE-PROFIL-DOUBLE : une retouche par ancre n''a pas pris';
  END IF;
  -- Aucune ligne de retraits_comptes n'est ecrite par ces gestes : pas d'anonymisation d'un double.
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
              WHERE p.oid IN ('public.retirer_profil_double(uuid,uuid,text,uuid)'::pg_catalog.regprocedure,
                              'public.retablir_profil_double(uuid,text,uuid)'::pg_catalog.regprocedure)
                AND p.prosrc ~* 'insert\s+into\s+private\.retraits_comptes') THEN
    RAISE EXCEPTION 'GE-PROFIL-DOUBLE : un geste du double ecrit retraits_comptes';
  END IF;
  IF (SELECT pg_catalog.count(*) FROM private.gestes_catalogue g
       WHERE g.nom IN ('retirer_profil_double', 'retablir_profil_double') AND g.capacite = 'comptes.corriger'
         AND g.rubrique = 'comptes' AND g.agent = 'jamais' AND g.lot = 'V1-FAMILLE-GESTES') <> 2 THEN
    RAISE EXCEPTION 'GE-PROFIL-DOUBLE : les lignes du catalogue des gestes manquent';
  END IF;
END
$postflight$;
