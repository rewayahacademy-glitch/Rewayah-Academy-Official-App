-- H1 PAIEMENT (harmonisation du 17/12/2026), migration 20261217100000 :
--   FAM-1 (montant du serveur au centime), FAM-2 (aucune commande sans etat final), FAM-3 (paiement confirme :
--   facture financee, suspension levee, acces rendu ; webhook en retard ou perdu rattrape), et la regle « l'argent
--   pris n'est jamais laisse sans credit » (commande perimee dont la session est payee).
-- A rejouer sur une base neuve : fixtures inserees puis annulees.
\set ON_ERROR_STOP 1
BEGIN;
SET LOCAL client_min_messages = warning;
-- H22 (18/12/2026) : par defaut, une famille paie un mois a la fois
-- (`paiement.mois_max` = 1). Ce scenario eprouve le paiement de plusieurs mois
-- d'avance : la direction l'ouvre ici a 12, comme elle le ferait dans ses reglages.
UPDATE public.app_config SET value = to_jsonb(12) WHERE key = 'paiement.mois_max';

CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text, p_foyer uuid DEFAULT NULL)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_jwt text;
BEGIN
  v_jwt := CASE WHEN p_role IS NULL THEN pg_catalog.json_build_object('aal', 'aal1')::text
                ELSE pg_catalog.json_build_object('aal', 'aal1', 'app_metadata',
                       pg_catalog.json_build_object('role', p_role, 'household_id', p_foyer))::text END;
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
END $$;
CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'H1 ROUGE : %', p_label;
  END IF;
  PERFORM pg_catalog.set_config('test.n',
    (coalesce(nullif(pg_catalog.current_setting('test.n', true), ''), '0')::int + 1)::text, false);
END $$;
CREATE FUNCTION pg_temp.refus(p_sql text, p_code text, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  BEGIN
    EXECUTE p_sql;
    RAISE EXCEPTION 'H1 ROUGE : % (aucun refus)', p_label USING ERRCODE = 'XX999';
  EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE = 'XX999' THEN RAISE; END IF;
    IF SQLSTATE <> p_code THEN
      RAISE EXCEPTION 'H1 ROUGE : % (%, % au lieu de %)', p_label, SQLSTATE, SQLERRM, p_code;
    END IF;
  END;
  PERFORM pg_temp.vrai(true, p_label);
END $$;
CREATE FUNCTION pg_temp.reglage(p_cle text, p_valeur jsonb) RETURNS void LANGUAGE sql AS
$$ UPDATE public.app_config SET value = p_valeur WHERE key = p_cle $$;
CREATE FUNCTION pg_temp.id(p text) RETURNS uuid LANGUAGE sql AS
$$ SELECT ('a1000000-0000-4000-8000-0000000000' || p)::uuid $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text, uuid), pg_temp.vrai(boolean, text),
  pg_temp.refus(text, text, text), pg_temp.id(text) TO authenticated, anon, service_role;

-- ------------------------------------------------------------------
-- Fixtures : une direction, un tuteur, huit eleves, une classe
-- ------------------------------------------------------------------
INSERT INTO auth.users(id, email)
SELECT pg_temp.id(x), x || '@h1.invalid'
  FROM unnest(ARRAY['a1','d1','b1','e1','e2','e3','e4','e5','e6','e7','e8']) AS x;
INSERT INTO public.households(id, timezone) VALUES (pg_temp.id('f1'), 'Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
 (pg_temp.id('a1'), 'H1-ADM-0001', 'admin', NULL, 'Direction', 'H1', 'active', 'female'),
 (pg_temp.id('b1'), 'H1-ENS-0001', 'teacher', NULL, 'Maryam', 'H1', 'provisional_active', 'female'),
 (pg_temp.id('d1'), 'H1-TUT-0001', 'guardian', pg_temp.id('f1'), 'Amina', 'F1', 'active', 'female');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.id(x), 'H1-ELV-000' || right(x, 1), 'student', pg_temp.id('f1'), 'Eleve' || x, 'F1', 'active', 'female'
  FROM unnest(ARRAY['e1','e2','e3','e4','e5','e6','e7','e8']) AS x;
UPDATE public.households SET primary_guardian_id = pg_temp.id('d1') WHERE id = pg_temp.id('f1');
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode)
SELECT pg_temp.id(x), 'minor', 'standard' FROM unnest(ARRAY['e1','e2','e3','e4','e5','e6','e7','e8']) AS x;
SELECT private.fac_portefeuille(pg_temp.id('f1'), 'USD');
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana)
VALUES ('a1000000-0000-4000-8000-000000000c01', pg_temp.id('b1'), 'enfant', 5, 'An-Nour H1', 1, 9, 'Europe/Paris');

-- Une facture du mois precedent, a 0 et financee, pour chaque eleve : la facture du mois n'est jamais
-- une « premiere » au prorata (meme methode que scenarios_fn115b), et un 0 n'est pas un paiement.
INSERT INTO public.factures_mensuelles(profile_id, household_id, mois, politique_version, devise, rang_familial,
                                       lignes, total_mineur, statut, financee_le)
SELECT pg_temp.id(x), pg_temp.id('f1'), (private.fac_mois_courant() - interval '1 month')::date,
       (private.fac_politique_au(private.fac_mois_courant())).version, 'USD', 1, '[]'::jsonb, 0, 'financee', now()
  FROM unnest(ARRAY['e1','e2','e3','e4','e5','e6','e7','e8']) AS x;

-- ------------------------------------------------------------------
-- 0. Droits et reglage
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(has_function_privilege('service_role', 'public.recharge_commande_service(uuid,uuid)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'public.recharge_commande_service(uuid,uuid)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.recharge_commande_service(uuid,uuid)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.recharge_clore_abandonnees()', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'private.recharge_clore_abandonnees()', 'EXECUTE')
  AND NOT has_function_privilege('authenticated',
        'public.recharge_evenement_stripe(text,text,text,uuid,text,text,text,bigint,text)', 'EXECUTE'),
  '0 : la lecture de service, la cloture et le credit ne sont ouverts ni au compte ni au visiteur');
SELECT pg_temp.vrai((SELECT value FROM public.app_config WHERE key = 'paiement.commande_delai_minutes') = '30'::jsonb,
  '0 : le delai d''une commande est un reglage (30 minutes)');

-- ------------------------------------------------------------------
-- Fixtures du paiement : e3 en classe, une facture du mois impayee, acces suspendu
-- ------------------------------------------------------------------
INSERT INTO public.groupe_membres(groupe_id, student_id, joined_at)
VALUES ('a1000000-0000-4000-8000-000000000c01', pg_temp.id('e3'), now() - interval '40 days');
INSERT INTO public.factures_mensuelles(profile_id, household_id, mois, politique_version, devise, rang_familial,
                                       lignes, total_mineur, emise_le)
VALUES (pg_temp.id('e3'), pg_temp.id('f1'), private.fac_mois_courant(),
        (private.fac_politique_au(private.fac_mois_courant())).version, 'USD', 1, '[]'::jsonb, 5500,
        clock_timestamp() - interval '10 days');
INSERT INTO public.acces_suspensions_paiement(profile_id, facture_id, jour)
SELECT pg_temp.id('e3'), f.id, private.fac_aujourdhui() FROM public.factures_mensuelles f
 WHERE f.profile_id = pg_temp.id('e3') AND f.statut = 'a_financer';
SELECT pg_temp.vrai(private.fac_eleve_suspendu(pg_temp.id('e3')) AND NOT private.acces_paye(pg_temp.id('e3'))
  AND private.fac_etat_paiement(pg_temp.id('e3')) = 'en_retard',
  'fixture : e3 doit une facture, son acces est suspendu');

CREATE FUNCTION pg_temp.commande(p_cle text, p_pi text, p_attacher boolean DEFAULT true) RETURNS uuid
LANGUAGE plpgsql AS $$
DECLARE v_r jsonb; v_c uuid;
BEGIN
  PERFORM pg_temp.qui(pg_temp.id('d1'), 'guardian', pg_temp.id('f1'));
  EXECUTE 'SET LOCAL ROLE authenticated';
  v_r := public.recharge_verifier_montants(jsonb_build_array(
    jsonb_build_object('profilId', pg_temp.id('e3'), 'devise', 'USD', 'mineur',
      (SELECT (o -> 'montant' ->> 'mineur')::bigint
         FROM jsonb_array_elements(public.recharge_beneficiaires()) x, jsonb_array_elements(x -> 'options') o
        WHERE x ->> 'id' = pg_temp.id('e3')::text AND (o ->> 'nbMois')::int = 1))));
  PERFORM set_config('test.recap', v_r::text, true);
  v_c := (public.recharge_payer((v_r ->> 'id')::uuid, ('a1000000-0000-4000-8000-000000' || p_cle)::uuid)
          ->> 'commandeId')::uuid;
  EXECUTE 'RESET ROLE';
  IF p_attacher THEN
    EXECUTE 'SET LOCAL ROLE service_role';
    PERFORM public.recharge_attacher_session(v_c, pg_temp.id('d1'), 'cs_' || p_pi,
      'stripe-integre:cs_' || p_pi, 'test');
    EXECUTE 'RESET ROLE';
  END IF;
  RETURN v_c;
END $$;
CREATE FUNCTION pg_temp.evt(p_c uuid, p_pi text, p_id text, p_montant bigint,
                            p_type text DEFAULT 'checkout.session.completed') RETURNS text
LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  EXECUTE 'SET LOCAL ROLE service_role';
  v := public.recharge_evenement_stripe(p_id, p_type, 'test', p_c, 'cs_' || p_pi, p_pi,
         CASE WHEN p_type = 'checkout.session.completed' THEN 'paid' ELSE 'unpaid' END, p_montant, 'usd');
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.vieillir(p_c uuid, p_minutes integer) RETURNS void LANGUAGE sql AS
$$ UPDATE public.commandes_recharge SET cree_le = clock_timestamp() - make_interval(mins => p_minutes), session_ouverte_le = CASE WHEN session_ouverte_le IS NULL THEN NULL ELSE clock_timestamp() - make_interval(mins => p_minutes) END WHERE id = p_c $$;
CREATE FUNCTION pg_temp.etat(p_c uuid) RETURNS text LANGUAGE sql AS
$$ SELECT etat || coalesce(':' || motif, '') FROM public.commandes_recharge WHERE id = p_c $$;
CREATE FUNCTION pg_temp.credits(p_c uuid) RETURNS bigint LANGUAGE sql AS
$$ SELECT coalesce(sum(amount_minor), 0)::bigint FROM public.wallet_entries
    WHERE reference_type = 'credit' AND reference_id = p_c $$;

-- ------------------------------------------------------------------
-- 1. FAM-2 : aucune commande sans etat final
-- ------------------------------------------------------------------
-- S1a (24/12/2026) : un foyer n'a qu'un paiement ouvert. La section 1 compare trois ages d'un coup : le verrou est leve
-- pour ce montage seulement (tout est annule a la fin).
DROP INDEX public.commandes_recharge_un_paiement_ouvert;
SELECT pg_temp.vrai(private.recharge_clore_abandonnees() = 0, '1 : rien a clore, la tache sort a zero');
SELECT set_config('test.p1', pg_temp.commande('00b001', 'pi_h1_p1', false)::text, true);   -- jamais partie, 10 min
SELECT set_config('test.p2', pg_temp.commande('00b002', 'pi_h1_p2', false)::text, true);   -- jamais partie, 31 min
SELECT set_config('test.a1', pg_temp.commande('00b003', 'pi_h1_a1')::text, true);          -- en attente, 20 min
SELECT set_config('test.a2', pg_temp.commande('00b004', 'pi_h1_a2')::text, true);          -- en attente, 33 min
SELECT set_config('test.a3', pg_temp.commande('00b005', 'pi_h1_a3')::text, true);          -- en attente, 36 min
SELECT pg_temp.vieillir(current_setting('test.p1')::uuid, 10), pg_temp.vieillir(current_setting('test.p2')::uuid, 31),
       pg_temp.vieillir(current_setting('test.a1')::uuid, 20), pg_temp.vieillir(current_setting('test.a2')::uuid, 33),
       pg_temp.vieillir(current_setting('test.a3')::uuid, 36);
SELECT pg_temp.vrai(private.recharge_clore_abandonnees() = 2, '1 : deux commandes closes, pas une de plus');
SELECT pg_temp.vrai(pg_temp.etat(current_setting('test.p1')::uuid) = 'preparing'
  AND pg_temp.etat(current_setting('test.a1')::uuid) = 'awaiting_confirmation',
  '1 : une commande de moins de 30 minutes n''est pas touchee');
SELECT pg_temp.vrai(pg_temp.etat(current_setting('test.p2')::uuid) = 'stale:session_expiree',
  '1 : jamais partie chez Stripe depuis plus de 30 minutes : perimee, motif lisible');
SELECT pg_temp.vrai(pg_temp.etat(current_setting('test.a2')::uuid) = 'awaiting_confirmation',
  '1 : en attente depuis 33 minutes : l''evenement d''expiration de Stripe a encore 5 minutes pour arriver');
SELECT pg_temp.vrai(pg_temp.etat(current_setting('test.a3')::uuid) = 'stale:session_expiree',
  '1 : en attente depuis plus de 35 minutes sans nouvelle : perimee');
SELECT pg_temp.vrai(private.recharge_clore_abandonnees() = 0, '1 : un second passage ne fait rien');
SELECT pg_temp.reglage('paiement.commande_delai_minutes', '"n importe quoi"'::jsonb);
SELECT pg_temp.vrai(private.recharge_clore_abandonnees() = 0
  AND pg_temp.etat(current_setting('test.a1')::uuid) = 'awaiting_confirmation',
  '1 : un reglage illisible vaut 30 minutes, jamais une cloture immediate');
SELECT pg_temp.reglage('paiement.commande_delai_minutes', '5'::jsonb);
SELECT pg_temp.vrai(private.recharge_clore_abandonnees() = 0
  AND pg_temp.etat(current_setting('test.a1')::uuid) = 'awaiting_confirmation',
  '1 : un reglage sous 30 minutes est ramene a 30 (la page de Stripe reste ouverte 30 minutes)');
SELECT pg_temp.reglage('paiement.commande_delai_minutes', '30'::jsonb);
-- La relance apres une commande perimee : une commande neuve, jamais une impasse.
SELECT set_config('test.n1', pg_temp.commande('00b006', 'pi_h1_n1')::text, true);
SELECT pg_temp.vrai(current_setting('test.n1') <> current_setting('test.a3')
  AND pg_temp.etat(current_setting('test.n1')::uuid) = 'awaiting_confirmation',
  '1 : apres une commande perimee, un nouveau paiement s''ouvre aussitot');
-- S1a : la section 1 est finie ; ses commandes se ferment et le verrou revient pour tout le reste.
UPDATE public.commandes_recharge SET etat = 'stale', motif = 'session_expiree'
 WHERE etat = 'awaiting_confirmation' AND id <> current_setting('test.n1')::uuid;
CREATE UNIQUE INDEX commandes_recharge_un_paiement_ouvert
  ON public.commandes_recharge (household_id) WHERE etat = 'awaiting_confirmation';

-- ------------------------------------------------------------------
-- 2. FAM-1 : le montant de la commande est celui du serveur, au centime
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(
  (SELECT c.total_mineur FROM public.commandes_recharge c WHERE c.id = current_setting('test.n1')::uuid)
    = (current_setting('test.recap')::jsonb -> 'total' ->> 'mineur')::bigint
  AND (SELECT sum(a.montant_mineur) FROM public.commandes_recharge_allocations a
        WHERE a.commande_id = current_setting('test.n1')::uuid)
    = (current_setting('test.recap')::jsonb -> 'total' ->> 'mineur')::bigint,
  '2 : total de la commande = total du recapitulatif du serveur = somme des parts');
SELECT set_config('test.t', (SELECT total_mineur::text FROM public.commandes_recharge
                              WHERE id = current_setting('test.n1')::uuid), true);
SELECT pg_temp.vrai(pg_temp.evt(current_setting('test.a1')::uuid, 'pi_h1_a1', 'evt_h1_moins',
  current_setting('test.t')::bigint - 1) = 'montant_incoherent'
  AND pg_temp.credits(current_setting('test.a1')::uuid) = 0,
  '2 : un centime de moins que la commande : refuse, rien n''est credite');

-- ------------------------------------------------------------------
-- 3. Le service lit une commande pour son titulaire seulement
-- ------------------------------------------------------------------
SET LOCAL ROLE service_role;
SELECT pg_temp.vrai(public.recharge_commande_service(current_setting('test.n1')::uuid, pg_temp.id('d1'))
    ->> 'session' = 'cs_pi_h1_n1'
  AND public.recharge_commande_service(current_setting('test.n1')::uuid, pg_temp.id('d1')) ->> 'etat'
    = 'awaiting_confirmation'
  AND public.recharge_commande_service(current_setting('test.n1')::uuid, pg_temp.id('d1')) ->> 'cle'
    = 'a1000000-0000-4000-8000-00000000b006',
  '3 : etat, session et cle de la commande pour son titulaire');
SELECT pg_temp.vrai(public.recharge_commande_service(current_setting('test.n1')::uuid, pg_temp.id('a1')) IS NULL,
  '3 : rien pour un autre compte que le titulaire');
RESET ROLE;
SELECT pg_temp.qui(pg_temp.id('d1'), 'guardian', pg_temp.id('f1'));
SET LOCAL ROLE authenticated;
SELECT pg_temp.refus($$SELECT public.recharge_commande_service('a1000000-0000-4000-8000-000000000001',
  'a1000000-0000-4000-8000-0000000000d1')$$, '42501', '3 : un compte ne peut pas appeler la lecture de service');
RESET ROLE;

-- ------------------------------------------------------------------
-- 4. FAM-3 : le paiement confirme finance la facture et rend l'acces, dans la meme transaction
--    (ici par le rattrapage : la session relue chez Stripe par `recharge-payer`, webhook pas encore arrive)
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.evt(current_setting('test.n1')::uuid, 'pi_h1_n1', 'rattrapage-cs_pi_h1_n1',
  current_setting('test.t')::bigint) = 'credite', '4 : la session payee relue chez Stripe credite la commande');
SELECT pg_temp.vrai(pg_temp.etat(current_setting('test.n1')::uuid) = 'completed'
  AND pg_temp.credits(current_setting('test.n1')::uuid) = current_setting('test.t')::bigint,
  '4 : commande terminee, credit egal au total');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.factures_mensuelles f
                                 WHERE f.profile_id = pg_temp.id('e3') AND f.statut = 'a_financer'
                                   AND f.total_mineur > 0)
  AND NOT private.fac_eleve_suspendu(pg_temp.id('e3')) AND private.acces_paye(pg_temp.id('e3'))
  AND private.fac_etat_paiement(pg_temp.id('e3')) IN ('paye', 'exonere'),
  '4 : facture financee, suspension levee, acces rendu aussitot');
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.notifications n
                             WHERE n.destinataire = pg_temp.id('d1') AND n.evenement = 'paiement_recu'),
  '4 : la famille est prevenue (« paiement recu »)');
SELECT pg_temp.vrai(pg_temp.evt(current_setting('test.n1')::uuid, 'pi_h1_n1', 'evt_h1_webhook_tardif',
  current_setting('test.t')::bigint) = 'deja_credite'
  AND pg_temp.credits(current_setting('test.n1')::uuid) = current_setting('test.t')::bigint,
  '4 : le webhook qui arrive apres le rattrapage ne credite pas une seconde fois');
SELECT pg_temp.vrai(pg_temp.evt(current_setting('test.n1')::uuid, 'pi_h1_n1', 'rattrapage-cs_pi_h1_n1',
  current_setting('test.t')::bigint) = 'doublon', '4 : deux verifications de la meme session : un seul credit');

-- ------------------------------------------------------------------
-- 5. L'argent pris n'est jamais laisse sans credit : commande perimee, session payee
-- ------------------------------------------------------------------
-- a3 a ete close par la tache (aucune nouvelle de Stripe) ; son paiement est confirme ensuite.
SELECT pg_temp.vrai(pg_temp.evt(current_setting('test.a3')::uuid, 'pi_h1_a3', 'evt_h1_a3',
  (SELECT total_mineur FROM public.commandes_recharge WHERE id = current_setting('test.a3')::uuid)) = 'credite'
  AND pg_temp.etat(current_setting('test.a3')::uuid) = 'completed'
  AND pg_temp.credits(current_setting('test.a3')::uuid)
      = (SELECT total_mineur FROM public.commandes_recharge WHERE id = current_setting('test.a3')::uuid),
  '5 : commande perimee puis paiement confirme : creditee, motif efface');
-- (S1a : a2, fermee plus haut pour rendre le verrou, est rouverte ici, seule en attente dans son foyer.)
UPDATE public.commandes_recharge SET etat = 'awaiting_confirmation', motif = NULL WHERE id = current_setting('test.a2')::uuid;
-- a2 : Stripe dit « expiree », puis (ordre inverse des evenements) « payee ».
SELECT pg_temp.vrai(pg_temp.evt(current_setting('test.a2')::uuid, 'pi_h1_a2', 'evt_h1_a2_exp', 0,
  'checkout.session.expired') = 'perime'
  AND pg_temp.etat(current_setting('test.a2')::uuid) = 'stale:session_expiree',
  '5 : l''expiration de Stripe perime la commande');
SELECT pg_temp.vrai(pg_temp.evt(current_setting('test.a2')::uuid, 'pi_h1_a2', 'evt_h1_a2_ok',
  (SELECT total_mineur FROM public.commandes_recharge WHERE id = current_setting('test.a2')::uuid)) = 'credite',
  '5 : evenements dans le desordre (expiree puis payee) : creditee quand meme');
-- Une commande echouee (montant incoherent) reste refusee ; une session etrangere aussi.
SELECT pg_temp.vrai(pg_temp.etat(current_setting('test.a1')::uuid) = 'failed:montant_incoherent'
  AND pg_temp.evt(current_setting('test.a1')::uuid, 'pi_h1_a1', 'evt_h1_a1_bis',
        current_setting('test.t')::bigint) = 'etat_failed'
  AND pg_temp.credits(current_setting('test.a1')::uuid) = 0,
  '5 : une commande echouee n''est jamais creditee');
SELECT pg_temp.vrai(pg_temp.evt(current_setting('test.p2')::uuid, 'pi_autre', 'evt_h1_etrangere',
  current_setting('test.t')::bigint) = 'commande_inconnue'
  AND pg_temp.credits(current_setting('test.p2')::uuid) = 0,
  '5 : une session qui n''est pas celle notee sur la commande ne credite rien');
SELECT pg_temp.vrai(private.recharge_clore_abandonnees() = 0
  AND pg_temp.etat(current_setting('test.n1')::uuid) = 'completed'
  AND pg_temp.etat(current_setting('test.a1')::uuid) = 'failed:montant_incoherent',
  '5 : la tache ne touche jamais une commande terminee ou echouee');

SELECT pg_temp.vrai(coalesce(nullif(current_setting('test.n', true), ''), '0')::int >= 27,
  'au moins 27 controles ont passe');
SELECT 'H1 PAIEMENT : scenarios verts' AS resultat;
ROLLBACK;
