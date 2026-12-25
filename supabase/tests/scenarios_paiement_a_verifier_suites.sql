-- PAIEMENT A VERIFIER (25/12/2026), migrations 20261226390220 a 390235 : ce qui arrive apres coup.
--   1. la famille lit un avis neuf, jamais « paiement recu » ;   2. des frais de famille en verification ne sont pas une dette,
--   nulle part ;   3. contestation bancaire, ouvert ou clos ;   4. une autre devise ;   5. un cas qui se rouvre ;
--   6. somme inconnue ;   7. qui recoit l'alerte ;   8. compte sans la reference, puis rendu.
\set ON_ERROR_STOP 1
\o /dev/null
BEGIN;
SET LOCAL client_min_messages = warning;
\ir _paiement_fixtures.sql
SELECT essai.creer_foyer(n), essai.creer_eleve(n,1,'doit','ordinaire') FROM generate_series(1,13) n;
INSERT INTO auth.users(id,email) VALUES ('ac000000-0000-4000-8000-000000000001','cpt@test.invalid'),
  ('ad000000-0000-4000-8000-000000000001','off@test.invalid');
INSERT INTO public.profiles(id,immutable_id,role,first_name,last_name,account_status,gender)
VALUES ('ac000000-0000-4000-8000-000000000001','ES-CPT-0001','accountant','Compta','ES','active','female'),
       ('ad000000-0000-4000-8000-000000000001','ES-OFF-0001','admin','Officiel','ES','active','male');
CREATE TEMP TABLE c(n int PRIMARY KEY, id uuid, reference text);
GRANT SELECT ON c TO authenticated, service_role;
CREATE FUNCTION pg_temp.ouvrir(n int, p_choix jsonb) RETURNS void LANGUAGE plpgsql AS $$
DECLARE a record;
BEGIN
  SELECT * INTO a FROM essai.ouvrir(n, essai.recap(n, p_choix), 'cs_v_'||n);
  PERFORM essai.vrai(a.dit = 'formulaire ouvert', 'fixture : formulaire ouvert, foyer '||n||' : '||a.dit);
  INSERT INTO c SELECT n, id, reference FROM public.commandes_recharge WHERE id = a.c;
END $$;
-- Stripe encaisse p_somme au lieu de la somme demandee.
CREATE FUNCTION pg_temp.encaisser(p int, p_somme bigint, p_devise text DEFAULT 'usd') RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  EXECUTE 'SET LOCAL ROLE service_role';
  v := public.recharge_evenement_stripe('evt_v_'||p,'checkout.session.completed','live',(SELECT id FROM c WHERE n=p),'cs_v_'||p,'pi_cs_v_'||p,'paid',p_somme,p_devise);
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.rendre(p int, p_cumul bigint, p_evt text, p_devise text DEFAULT 'usd') RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  EXECUTE 'SET LOCAL ROLE service_role';
  v := public.remboursement_evenement_stripe(p_evt,'charge.refunded','live','pi_cs_v_'||p,p_cumul,p_devise);
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.refuser(p int, p_somme bigint, p_re text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  EXECUTE 'SET LOCAL ROLE service_role';
  v := public.remboursement_echec_stripe('evt_'||p_re,'refund.failed','live',p_re,'pi_cs_v_'||p,p_somme,'usd','failed','lost_or_stolen_card');
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
-- « recu 1.00, rendu 0.00, compte 0.00, ouvert »
CREATE FUNCTION pg_temp.cas(p int) RETURNS text LANGUAGE sql AS $$
  SELECT 'recu '||coalesce(recu_mineur::text,'?')||', rendu '||rendu_mineur||', compte '||compte_mineur||', '||coalesce(clos_comment,'ouvert')
    FROM public.paiements_a_verifier JOIN c ON c.id = commande_id WHERE c.n = p $$;
CREATE FUNCTION pg_temp.cas_est(p int, p_attendu text, p_dit text) RETURNS void LANGUAGE sql AS $$
  SELECT essai.vrai(pg_temp.cas(p) = p_attendu, p_dit||' : '||coalesce(pg_temp.cas(p),'aucune ligne')) $$;
-- La direction (ou une autre personne) saisit un paiement recu ; rend « ok » ou le refus.
CREATE FUNCTION pg_temp.saisir(p int, p_somme bigint, p_ref text, p_devise text DEFAULT 'USD') RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.qui('a0000000-0000-4000-8000-000000000001','admin');
  EXECUTE 'SET LOCAL ROLE authenticated';
  PERFORM public.enregistrer_paiement(essai.eleve(p),p_somme,p_devise,p_ref,gen_random_uuid());
  EXECUTE 'RESET ROLE';
  RETURN 'ok';
EXCEPTION WHEN OTHERS THEN EXECUTE 'RESET ROLE'; RETURN SQLERRM;
END $$;
CREATE FUNCTION pg_temp.clore(p int, p_motif text, p_qui uuid DEFAULT 'a0000000-0000-4000-8000-000000000001', p_role text DEFAULT 'admin')
RETURNS text LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM essai.qui(p_qui, p_role, CASE WHEN p_role IN ('guardian','student') THEN essai.foyer(p) END);
  EXECUTE CASE WHEN p_role = 'anon' THEN 'SET LOCAL ROLE anon' ELSE 'SET LOCAL ROLE authenticated' END;
  v := public.paiement_a_verifier_clore((SELECT id FROM c WHERE n=p), p_motif);
  EXECUTE 'RESET ROLE';
  RETURN CASE WHEN (v->>'nouveau')::boolean THEN 'clos' ELSE 'deja clos' END;
EXCEPTION WHEN OTHERS THEN EXECUTE 'RESET ROLE'; RETURN SQLSTATE;
END $$;
CREATE FUNCTION pg_temp.page(n int, k int) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM essai.qui(essai.titulaire(n),'guardian',essai.foyer(n));
  EXECUTE 'SET LOCAL ROLE authenticated';
  SELECT e INTO v FROM jsonb_array_elements(public.recharge_beneficiaires()) e WHERE e->>'id' = essai.eleve(n,k)::text;
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.avis(p int, p_evt text) RETURNS bigint LANGUAGE sql AS $$
  SELECT count(*) FROM public.notifications WHERE destinataire = essai.titulaire(p) AND evenement = p_evt $$;

CREATE FUNCTION pg_temp.litige(p int, p_type text, p_statut text, p_evt text, p_devise text DEFAULT 'usd') RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  EXECUTE 'SET LOCAL ROLE service_role';
  v := public.remboursement_evenement_stripe(p_evt,'charge.dispute.'||p_type,'live','pi_cs_v_'||p,5000,p_devise,'dp_'||p,p_statut,1500);
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
-- Les avis d'un paiement, pour une personne ; p_sujet pour les alertes
CREATE FUNCTION pg_temp.recus(p int, p_evt text, p_qui uuid DEFAULT 'a0000000-0000-4000-8000-000000000001', p_sujet text DEFAULT NULL)
RETURNS bigint LANGUAGE sql AS $$
  SELECT count(*) FROM public.notifications x JOIN c ON c.id::text = x.params->>'commande_id' AND c.n = p
   WHERE x.evenement = p_evt AND x.destinataire = p_qui AND (p_sujet IS NULL OR x.params->>'sujet' = p_sujet) $$;
CREATE FUNCTION pg_temp.dossier(p int) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM essai.qui('a0000000-0000-4000-8000-000000000001','admin'); EXECUTE 'SET LOCAL ROLE authenticated';
  v := public.fiche_eleve_direction(essai.eleve(p)) #> '{paiement,a_verifier,0}'; EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.argent() RETURNS text LANGUAGE sql AS $$
  SELECT (SELECT count(*)||'/'||coalesce(sum(amount_minor),0) FROM public.wallet_entries)||' '||(SELECT count(*) FROM public.dettes_famille)
      ||' '||(SELECT count(*) FROM public.remboursements_paiement) $$;

-- 1. Un avis neuf : une application d'avant ne dit pas « le solde est a jour »
INSERT INTO public.notifications(destinataire, foyer_id, evenement, params, destination)
VALUES (essai.titulaire(1), essai.foyer(1), 'paiement_relance', '{}', '/tuteur/foyer/recharge');
SELECT pg_temp.ouvrir(1, essai.choix(1)), pg_temp.encaisser(1, 5000);
SELECT essai.vrai(pg_temp.avis(1,'paiement_recu') = 0, '1 : jamais « paiement recu » pendant la verification');
SELECT essai.vrai(pg_temp.avis(1,'paiement_a_verifier') = 1, '1 : l''avis neuf');
SELECT essai.vrai((SELECT count(*) FROM public.courriels_sortants WHERE modele='paiement_a_verifier' AND categorie='facturation'
  AND destinataire_profil=essai.titulaire(1)) = 1, '1 : par courriel, comme les autres avis de paiement');
SELECT essai.vrai((SELECT categorie FROM private.push_evenements WHERE evenement=e) = 'paiements', '1 : push, rayon paiements : '||e)
  FROM unnest(ARRAY['paiement_a_verifier','paiement_verifie']) e;
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM public.notifications WHERE destinataire=essai.titulaire(1) AND evenement='paiement_relance'
  AND geste_requis AND geste_fait_le IS NULL), '1 : « reglez le mois » n''est plus a faire');
SELECT essai.vrai(pg_temp.saisir(1, 5000, reference) = 'ok', '1 : compte') FROM c WHERE n=1;
SELECT essai.vrai(pg_temp.avis(1,'paiement_verifie') = 1 AND pg_temp.avis(1,'paiement_recu') = 0, '1 : la verification est terminee');

-- 2. Des frais de famille en verification : une dette nulle part
INSERT INTO public.dettes_famille (household_id, montant_mineur, devise, motif) VALUES (essai.foyer(2), 1500, 'USD', 'frais_contestation_perdue');
SELECT pg_temp.ouvrir(2, essai.choix(2));
UPDATE public.commandes_recharge x SET dette_famille_mineur = d.montant_mineur, dettes_famille_ids = ARRAY[d.id]
  FROM c, public.dettes_famille d WHERE c.n = 2 AND x.id = c.id AND d.household_id = essai.foyer(2);
CREATE FUNCTION pg_temp.en_dette() RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text; j jsonb;
BEGIN
  v := (private.dette_famille_ouverte(essai.foyer(2)) > 0)::text
    || ',' || (private.moteur_prerequis('eleve','enfant',true,'male',true,essai.foyer(2),NULL,false,NULL)::text LIKE '%FAMILLE_EN_DETTE%')::text
    || ',' || coalesce((private.ge_comptes_verif_ajout(essai.foyer(2),'Nouveau','Essai','male',2016,'debut_lettres')->>'code') = 'dette_famille',false)::text;
  PERFORM essai.qui('a0000000-0000-4000-8000-000000000001','admin');
  j := public.lister_familles('toutes');
  v := v || ',' || coalesce(jsonb_path_exists(j, '$.** ? (@.id == $f && @.dette == true)', jsonb_build_object('f', essai.foyer(2))),false)::text;
  PERFORM essai.qui(essai.titulaire(2),'guardian',essai.foyer(2));
  j := public.ma_dette_famille();
  RETURN v || ',' || (j->>'ouverte') || ',' || (jsonb_array_length(j->'lignes') > 0)::text;
END $$;
SELECT essai.vrai(pg_temp.en_dette() = 'true,true,true,true,true,true', '2 : avant, une dette partout : '||pg_temp.en_dette());
CREATE TEMP TABLE etat2 AS SELECT private.ge_etat_famille(essai.foyer(2), private.ge_jour()) AS un, (SELECT to_jsonb(x)::text FROM private.ge_familles_etats(private.ge_jour()) x WHERE to_jsonb(x)::text LIKE '%'||essai.foyer(2)||'%') AS tous;
SELECT pg_temp.encaisser(2, 100);
SELECT essai.vrai(pg_temp.en_dette() = 'false,false,false,false,false,false', '2 : en verification, une dette nulle part : '||pg_temp.en_dette());
SELECT essai.vrai(un = 'active_signal' AND tous LIKE '%active_signal%' AND private.ge_etat_famille(essai.foyer(2), private.ge_jour()) <> 'active_signal'
  AND (SELECT to_jsonb(x)::text FROM private.ge_familles_etats(private.ge_jour()) x WHERE to_jsonb(x)::text LIKE '%'||essai.foyer(2)||'%') NOT LIKE '%active_signal%',
  '2 : ni dans l''etat de la famille : '||un) FROM etat2;
SELECT essai.qui(essai.titulaire(2),'guardian',essai.foyer(2));
SELECT essai.vrai((public.ma_dette_famille()->>'a_verifier')::boolean, '2 : la famille lit qu''ils sont a verifier');
-- Dans une autre devise, ils ne bloquent pas non plus une page de paiement
INSERT INTO public.dettes_famille (household_id, montant_mineur, devise, motif) VALUES (essai.foyer(2), 900, 'EUR', 'frais_contestation_perdue');
UPDATE public.commandes_recharge x SET dettes_famille_ids = x.dettes_famille_ids || d.id
  FROM c, public.dettes_famille d WHERE c.n = 2 AND x.id = c.id AND d.household_id = essai.foyer(2) AND d.devise = 'EUR';
SELECT essai.creer_eleve(2,2,'a_jour','ordinaire');
SELECT essai.vrai(essai.recap(2, essai.choix(2,2)) IS NOT NULL, '2 : le frere paie d''avance');
INSERT INTO public.dettes_famille (household_id, montant_mineur, devise, motif) VALUES (essai.foyer(2), 700, 'USD', 'frais_contestation_perdue');
SELECT essai.vrai(essai.recap(2, '[{"detteFamille":"true","devise":"USD"}]'::jsonb) IS NOT NULL, '2 : des frais neufs se reglent seuls');
SELECT essai.vrai(pg_temp.clore(2, 'somme rendue') = 'clos' AND pg_temp.en_dette() = 'true,true,true,true,true,true', '2 : clos, ils sont de nouveau dus');

-- 3. La banque conteste : la direction le sait, aucun argent ne bouge
SELECT pg_temp.ouvrir(3, essai.choix(3)), pg_temp.encaisser(3, 5000);
SELECT pg_temp.saisir(3, 5000, reference) FROM c WHERE n=3;
CREATE TEMP TABLE argent AS SELECT pg_temp.argent() AS a, pg_temp.cas(3) AS cas;
SELECT essai.vrai(pg_temp.litige(3,'created','needs_response','evt_d3a') = 'litige_ouvert', '3 : clos, puis conteste');
SELECT essai.vrai(pg_temp.recus(3,'litige_ouvert') = 1 AND pg_temp.recus(3,'litige_ouvert','ac000000-0000-4000-8000-000000000001') = 1,
  '3 : la direction et la comptabilite, une fois');
SELECT essai.vrai((SELECT x.destination = '/admin/eleves/'||essai.eleve(3) AND x.geste_requis AND NOT x.params ? 'montant_mineur'
  FROM public.notifications x WHERE x.evenement='litige_ouvert' AND x.destinataire='a0000000-0000-4000-8000-000000000001'), '3 : vers le dossier, a traiter, sans montant');
SELECT essai.vrai(pg_temp.avis(3,'litige_ouvert') = 0, '3 : la famille n''est pas prevenue par ce lot');
SELECT essai.vrai(pg_temp.dossier(3)#>>'{contestation,statut}' = 'ouvert' AND pg_temp.dossier(3)#>>'{contestation,montant_mineur}' = '5000', '3 : le dossier le dit');
SELECT essai.vrai(pg_temp.litige(3,'created','needs_response','evt_d3b') = 'litige_deja_ouvert' AND pg_temp.recus(3,'litige_ouvert') = 1, '3 : une seule fois');
SELECT essai.vrai(pg_temp.litige(3,'closed','lost','evt_d3c') = 'litige_perdu', '3 : perdue');
SELECT essai.vrai(pg_temp.recus(3,'litige_clos') = 1 AND pg_temp.dossier(3)#>>'{contestation,statut}' = 'perdu', '3 : la direction lit l''issue');
SELECT essai.vrai(pg_temp.litige(3,'closed','lost','evt_d3d') = 'litige_deja_clos' AND pg_temp.recus(3,'litige_clos') = 1, '3 : l''issue une seule fois');
SELECT essai.vrai(pg_temp.argent() = a AND pg_temp.cas(3) = cas, '3 : aucun argent, aucun frais, le cas ne bouge pas') FROM argent;
-- Ouvert, gagnee, et l'issue arrive avant l'ouverture
SELECT pg_temp.ouvrir(4, essai.choix(4)), pg_temp.encaisser(4, 5000);
SELECT essai.vrai(pg_temp.litige(4,'closed','won','evt_d4a') = 'litige_gagne' AND pg_temp.litige(4,'created','needs_response','evt_d4b') = 'litige_deja_clos'
  AND pg_temp.recus(4,'litige_clos') = 1 AND pg_temp.recus(4,'litige_ouvert') = 0, '3 : dans le desordre');
-- Une demande de renseignement : notee, sans alerte
SELECT pg_temp.ouvrir(5, essai.choix(5)), pg_temp.encaisser(5, 5000);
SELECT essai.vrai(pg_temp.litige(5,'created','warning_needs_response','evt_d5a') = 'enquete' AND pg_temp.recus(5,'litige_ouvert') = 0
  AND pg_temp.litige(5,'closed','warning_closed','evt_d5b') = 'enquete_close' AND pg_temp.recus(5,'litige_clos') = 0, '3 : demande de renseignement');
-- Un paiement refuse, sans argent recu : comme avant
SELECT pg_temp.ouvrir(6, essai.choix(6));
SELECT essai.evenement(id, 'checkout.session.async_payment_failed', 'cs_v_6') FROM c WHERE n=6;
UPDATE public.commandes_recharge SET paiement_prestataire = 'pi_cs_v_6' FROM c WHERE c.id = commandes_recharge.id AND n = 6;
SELECT essai.vrai(pg_temp.litige(6,'created','needs_response','evt_d6') = 'etat_failed' AND pg_temp.recus(6,'litige_ouvert') = 0, '3 : sans argent recu, rien');

-- 4. Une autre devise : l'avis la dit, le refus de la banque se voit
SELECT pg_temp.ouvrir(7, essai.choix(7)), pg_temp.encaisser(7, 5500, 'eur'), pg_temp.rendre(7, 5500, 'evt_r7', 'eur');
SELECT essai.vrai(count(*) >= 2 AND bool_and(x.params->>'devise' = 'EUR' AND x.params->>'montant_mineur' = '5500'), '4 : des euros, pas des dollars')
  FROM public.notifications x JOIN c ON c.id::text = x.params->>'commande_id' AND c.n=7 WHERE x.evenement='remboursement_effectue';
SELECT pg_temp.clore(7, 'rendu en euros');
CREATE FUNCTION pg_temp.refuser_eur(p int, p_devise text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  EXECUTE 'SET LOCAL ROLE service_role';
  v := public.remboursement_echec_stripe('evt_ref_'||p||p_devise,'refund.failed','live','re_'||p||p_devise,'pi_cs_v_'||p,5500,p_devise,'failed','declined');
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
SELECT essai.vrai(pg_temp.refuser_eur(7,'cad') = 'devise_differente', '4 : une troisieme devise n''est pas la notre');
SELECT essai.vrai(pg_temp.refuser_eur(7,'eur') = 'echec_note', '4 : la banque refuse');
SELECT pg_temp.cas_est(7, 'recu 5500, rendu 0, compte 0, ouvert', '4 : le cas se rouvre');
SELECT essai.vrai(pg_temp.recus(7,'remboursement_echec') = 1 AND (SELECT phrase LIKE '%55.00 EUR%' FROM public.remboursements_echecs WHERE remboursement_stripe='re_7eur'), '4 : la direction lit la vraie devise');
SELECT pg_temp.ouvrir(8, essai.choix(8)), pg_temp.encaisser(8, 5000), pg_temp.rendre(8, 5000, 'evt_r8');
SELECT essai.vrai(bool_and(x.params->>'devise' = 'USD'), '4 : la devise ordinaire reste dite')
  FROM public.notifications x JOIN c ON c.id::text = x.params->>'commande_id' AND c.n=8 WHERE x.evenement='remboursement_effectue';

-- 5. Un cas qui se rouvre : la famille et la direction, tout de suite, meme le meme jour
CREATE TEMP TABLE vu8 AS SELECT pg_temp.avis(8,'paiement_a_verifier') AS f, pg_temp.recus(8,'application_souci') AS d;
SELECT pg_temp.refuser(8, 5000, 're_8');
SELECT essai.vrai(pg_temp.avis(8,'paiement_a_verifier') = f + 1, '5 : la famille est prevenue de nouveau') FROM vu8;
SELECT essai.vrai(pg_temp.recus(8,'application_souci') = d + 1, '5 : la direction aussi') FROM vu8;
SELECT private.pav_alerter(now() + interval '1 hour');
SELECT essai.vrai(pg_temp.recus(8,'application_souci') = d + 1, '5 : une seule fois ce jour-la') FROM vu8;
-- Clos avec un motif, puis le remboursement est refuse
SELECT pg_temp.ouvrir(9, essai.choix(9)), pg_temp.encaisser(9, 5000), pg_temp.rendre(9, 1000, 'evt_r9'), pg_temp.clore(9, 'le reste rendu autrement');
CREATE TEMP TABLE vu9 AS SELECT pg_temp.recus(9,'application_souci') AS d;
INSERT INTO public.acces_suspensions_paiement(profile_id, facture_id, jour)
SELECT profile_id, id, private.fac_aujourdhui() FROM public.factures_mensuelles WHERE profile_id = essai.eleve(9) AND mois = essai.mois();
SELECT pg_temp.refuser(9, 1000, 're_9');
SELECT pg_temp.cas_est(9, 'recu 5000, rendu 0, compte 0, ouvert', '5 : clos avec un motif, il se rouvre');
SELECT essai.vrai(pg_temp.recus(9,'application_souci') = d + 1, '5 : et la direction est prevenue') FROM vu9;
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM public.acces_suspensions_paiement WHERE profile_id = essai.eleve(9) AND retabli_le IS NULL), '5 : l''acces coupe entre-temps est rendu');
SELECT essai.vrai(pg_temp.dossier(9)->>'rouvert_le' IS NOT NULL, '5 : le dossier dit depuis quand');
-- Compte et rendu, repris sur le solde, puis le remboursement est refuse : la famille n'a plus rien, le cas revient
SELECT pg_temp.ouvrir(10, essai.choix(10)), pg_temp.encaisser(10, 5000);
SELECT pg_temp.saisir(10, 5000, reference) FROM c WHERE n=10;
SELECT pg_temp.rendre(10, 5000, 'evt_r10'), pg_temp.clore(10, 'repris sur le solde');
CREATE TEMP TABLE vu10 AS SELECT pg_temp.recus(10,'application_souci',p_sujet=>'paiement_a_verifier') AS d;
SELECT pg_temp.refuser(10, 5000, 're_10');
SELECT pg_temp.cas_est(10, 'recu 5000, rendu 0, compte 5000, ouvert', '5 : repris puis refuse');
SELECT essai.vrai(pg_temp.recus(10,'application_souci',p_sujet=>'paiement_a_verifier') = d + 1 AND pg_temp.dossier(10)->>'reste_mineur' = '5000', '5 : la direction lit ce qui reste') FROM vu10;
SELECT essai.vrai(pg_temp.rendre(10, 10000, 'evt_r10b') = 'rembourse', '5 : rendu de nouveau');
SELECT pg_temp.cas_est(10, 'recu 5000, rendu 5000, compte 5000, rendu', '5 : cette fois il se ferme');
SELECT essai.vrai(private.pav_exces(v) = 0, '5 : rien en double') FROM public.paiements_a_verifier v JOIN c ON c.id=commande_id WHERE n=10;

-- 6. Somme inconnue : le dossier ne dit pas « il reste 0 »
UPDATE public.paiements_a_verifier SET recu_mineur = NULL, recu_devise = NULL FROM c WHERE c.id = commande_id AND n = 5;
SELECT essai.vrai(pg_temp.dossier(5) ? 'reste_mineur' AND pg_temp.dossier(5)->'reste_mineur' = 'null', '6 : ce qui reste est inconnu');

-- 7. L'alerte de chaque jour : a qui peut ouvrir le dossier
INSERT INTO private.comptes_officiels(profile_id, code) SELECT 'ad000000-0000-4000-8000-000000000001', 'staff';
SELECT pg_temp.ouvrir(11, essai.choix(11)), pg_temp.encaisser(11, 5000);
CREATE TEMP TABLE vu11 AS SELECT pg_temp.recus(11,'application_souci','ac000000-0000-4000-8000-000000000001') AS cpt, pg_temp.recus(11,'application_souci') AS d;
SELECT essai.vrai(cpt = 1 AND d = 1, '7 : le premier jour, la comptabilite aussi') FROM vu11;
SELECT private.pav_alerter(now() + interval '2 days');
SELECT essai.vrai(pg_temp.recus(11,'application_souci') = 2 AND pg_temp.recus(11,'application_souci','ac000000-0000-4000-8000-000000000001') = 1,
  '7 : ensuite, seulement qui peut ouvrir le dossier');
SELECT essai.vrai(pg_temp.recus(11,'application_souci','ad000000-0000-4000-8000-000000000001') = 0, '7 : jamais un compte officiel');

-- 8. Compte sans la reference, puis rendu : peut-etre le meme argent
SELECT pg_temp.ouvrir(12, essai.choix(12)), pg_temp.encaisser(12, 5000), pg_temp.saisir(12, 5000, 'carte'), pg_temp.rendre(12, 5000, 'evt_r12');
SELECT pg_temp.cas_est(12, 'recu 5000, rendu 5000, compte 0, rendu', '8 : rendu');
SELECT essai.vrai(pg_temp.recus(12,'application_souci',p_sujet=>'paiement_rendu_peut_etre_compte') = 1 AND pg_temp.dossier(12)->>'double_possible_mineur' = '5000', '8 : la direction est prevenue');
SELECT essai.vrai(pg_temp.clore(12, 'un autre paiement, verifie') = 'clos' AND pg_temp.clore(12, 'encore une fois') = 'deja clos', '8 : elle le clot');
SELECT private.pav_alerter(now() + interval '9 days');
SELECT essai.vrai(pg_temp.recus(12,'application_souci',p_sujet=>'paiement_rendu_peut_etre_compte') = 1, '8 : plus d''alerte');
-- Une autre somme, ou une saisie avec une autre reference de paiement : ce n'est pas le meme argent
SELECT pg_temp.ouvrir(13, essai.choix(13)), pg_temp.encaisser(13, 5000), pg_temp.saisir(13, 3000, 'especes'), pg_temp.saisir(13, 5000, 'RWY-00000000'), pg_temp.rendre(13, 5000, 'evt_r13');
SELECT essai.vrai(pg_temp.recus(13,'application_souci',p_sujet=>'paiement_rendu_peut_etre_compte') = 0, '8 : une autre saisie n''alerte pas');
SELECT essai.vrai((SELECT count(*) FROM private.notifications_echecs) = 0, 'aucun avis perdu');
\o
SELECT 'PAIEMENT A VERIFIER, SUITES : scenarios verts' AS resultat;
ROLLBACK;
