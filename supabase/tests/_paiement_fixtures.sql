-- Montage commun des scenarios de paiement S1a, S1b, S1c (24/12/2026) : foyers et eleves fictifs, puis les gestes de
-- la famille (choisir, payer) et de Stripe (confirmer, rembourser). Inclus par \ir dans une transaction annulee.
CREATE SCHEMA essai;
CREATE FUNCTION essai.qui(p_id uuid, p_role text, p_foyer uuid DEFAULT NULL) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_jwt text;
BEGIN
  v_jwt := CASE WHEN p_role IS NULL THEN json_build_object('aal','aal1')::text
                ELSE json_build_object('aal','aal1','app_metadata', json_build_object('role',p_role,'household_id',p_foyer))::text END;
  PERFORM set_config('request.jwt.claim.sub', coalesce(p_id::text,''), true);
  PERFORM set_config('test.uid', coalesce(p_id::text,''), true);
  PERFORM set_config('request.jwt.claims', v_jwt, true);
  PERFORM set_config('test.jwt', v_jwt, true);
END $$;
CREATE FUNCTION essai.foyer(n int) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT ('f0000000-0000-4000-8000-' || lpad(n::text,12,'0'))::uuid $$;
CREATE FUNCTION essai.titulaire(n int) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT ('d0000000-0000-4000-8000-' || lpad(n::text,12,'0'))::uuid $$;
CREATE FUNCTION essai.second(n int) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT ('d2000000-0000-4000-8000-' || lpad(n::text,12,'0'))::uuid $$;
CREATE FUNCTION essai.eleve(n int, k int DEFAULT 1) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT ('e' || lpad(k::text,7,'0') || '-0000-4000-8000-' || lpad(n::text,12,'0'))::uuid $$;
CREATE FUNCTION essai.classe(n int, k int DEFAULT 1) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT ('c' || lpad(k::text,7,'0') || '-0000-4000-8000-' || lpad(n::text,12,'0'))::uuid $$;
CREATE FUNCTION essai.prof(n int, k int DEFAULT 1) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT ('b' || lpad(k::text,7,'0') || '-0000-4000-8000-' || lpad(n::text,12,'0'))::uuid $$;
CREATE FUNCTION essai.mois() RETURNS date LANGUAGE sql AS $$ SELECT private.fac_mois_courant() $$;

INSERT INTO auth.users(id,email) VALUES ('a0000000-0000-4000-8000-000000000001','essai-dir@test.invalid');
INSERT INTO public.profiles(id,immutable_id,role,household_id,first_name,last_name,account_status,gender,created_at)
VALUES ('a0000000-0000-4000-8000-000000000001','ES-ADM-0001','admin',NULL,'Direction','ES','active','female',now()-interval '100 days');

-- Un foyer, son titulaire, un second adulte.
CREATE FUNCTION essai.creer_foyer(n int) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO auth.users(id,email) VALUES (essai.titulaire(n),'t'||n||'@test.invalid'),(essai.second(n),'s'||n||'@test.invalid');
  INSERT INTO public.households(id,timezone) VALUES (essai.foyer(n),'Europe/Paris');
  INSERT INTO public.profiles(id,immutable_id,role,household_id,first_name,last_name,account_status,gender,created_at)
  VALUES (essai.titulaire(n),'ES-TUT-'||lpad(n::text,4,'0'),'guardian',essai.foyer(n),'Titulaire'||n,'ES','active','female',now()-interval '90 days'),
         (essai.second(n),'ES-TU2-'||lpad(n::text,4,'0'),'guardian',essai.foyer(n),'Second'||n,'ES','active','male',now()-interval '89 days');
  UPDATE public.households SET primary_guardian_id = essai.titulaire(n) WHERE id = essai.foyer(n);
END $$;
-- Un eleve : etat a_jour | doit | attente_classe | demande ; prix ordinaire | special_980 | special_500 | bourse_300 | offert
CREATE FUNCTION essai.creer_eleve(n int, k int, p_etat text, p_prix text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_e uuid := essai.eleve(n,k);
BEGIN
  INSERT INTO auth.users(id,email) VALUES (v_e,'e'||n||'-'||k||'@test.invalid');
  INSERT INTO public.profiles(id,immutable_id,role,household_id,first_name,last_name,account_status,gender,created_at)
  VALUES (v_e,'ES-ELV-'||lpad(n::text,3,'0')||k,'student',essai.foyer(n),'Eleve'||n||'_'||k,'ES','active','female',now()-make_interval(days=>60-k));
  INSERT INTO public.student_profiles(profile_id,student_type,interface_mode) VALUES (v_e,'minor','standard');
  IF p_prix <> 'ordinaire' THEN
    INSERT INTO public.bourses_eleves(profile_id,pour_mille,montant_mineur,devise,mois_debut,mois_fin,motif,accordee_par,nature)
    VALUES (v_e,
      CASE p_prix WHEN 'special_980' THEN 980 WHEN 'bourse_300' THEN 300 WHEN 'offert' THEN 1000 END,
      CASE p_prix WHEN 'special_500' THEN 500 END, CASE p_prix WHEN 'special_500' THEN 'USD' END,
      essai.mois(), (essai.mois()+interval '11 months')::date,'essai','a0000000-0000-4000-8000-000000000001',
      CASE p_prix WHEN 'bourse_300' THEN 'bourse' WHEN 'offert' THEN 'acces_offert' ELSE 'prix_special' END);
  END IF;
  IF p_etat IN ('a_jour','doit','attente_classe') THEN
    IF p_etat <> 'attente_classe' THEN
      INSERT INTO auth.users(id,email) VALUES (essai.prof(n,k),'p'||n||'-'||k||'@test.invalid');
      INSERT INTO public.profiles(id,immutable_id,role,household_id,first_name,last_name,account_status,gender,created_at)
      VALUES (essai.prof(n,k),'ES-ENS-'||lpad(n::text,3,'0')||k,'teacher',NULL,'Prof'||n,'ES','provisional_active','female',now()-interval '100 days');
    END IF;
    INSERT INTO public.groupes(id,teacher_id,type_public,seuil_max,libelle,weekday,hour_local,timezone_iana,etat)
    VALUES (essai.classe(n,k), CASE WHEN p_etat <> 'attente_classe' THEN essai.prof(n,k) END,'enfant',5,'Classe essai '||n||'-'||k,
            1+(n%5),8+(k%8),'Europe/Paris', CASE WHEN p_etat='attente_classe' THEN 'en_attente_enseignant' ELSE 'active' END);
    IF p_etat = 'a_jour' THEN
      -- Le mois courant est deja regle (0 : facture close), comme les autres scenarios du depot.
      INSERT INTO public.factures_mensuelles(profile_id,household_id,mois,politique_version,devise,rang_familial,lignes,total_mineur,statut,financee_le)
      VALUES (v_e,essai.foyer(n),essai.mois(),(private.fac_politique_au(essai.mois())).version,'USD',1,'[]'::jsonb,0,'financee',now());
    END IF;
    INSERT INTO public.groupe_membres(groupe_id,student_id,joined_at)
    VALUES (essai.classe(n,k),v_e,essai.mois()-interval '20 days');
    IF p_etat = 'doit' AND NOT EXISTS (SELECT 1 FROM public.factures_mensuelles WHERE profile_id=v_e AND mois=essai.mois() AND statut<>'annulee') THEN
      PERFORM private.fac_emettre_facture(v_e,essai.mois(),NULL);
    END IF;
  ELSIF p_etat = 'demande' THEN
    INSERT INTO public.demandes_horaires_famille(eleve_id,type_public,langue_code,fuseau_iana,jours,heures_locales,source)
    VALUES (v_e,'enfant','francais','Europe/Paris',ARRAY[1]::smallint[],ARRAY[10]::smallint[],'personnalisee');
  END IF;
END $$;

-- Ce que la famille lit comme offre : « 1 mois (2027-01) = 1,10 [libre] ».
CREATE FUNCTION essai.offre(n int, k int DEFAULT 1) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  SELECT coalesce(string_agg(CASE WHEN o.nb_mois=0 THEN 'le du' ELSE o.nb_mois||' mois'||coalesce(' ('||to_char(o.mois_debut,'YYYY-MM')||')',' (mois non fige)') END
         ||' = '||to_char(o.montant/100.0,'FM990.00')||' ['||o.formule||']', ' ; ' ORDER BY o.nb_mois),'rien a payer') INTO v
    FROM private.rch_options(essai.eleve(n,k)) o;
  RETURN v;
END $$;
-- Le recapitulatif d'un seul choix, comme la page de paiement (nb NULL : la premiere offre).
CREATE FUNCTION essai.recap(n int, p_choix jsonb, p_qui uuid DEFAULT NULL) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM essai.qui(coalesce(p_qui,essai.titulaire(n)),'guardian',essai.foyer(n));
  EXECUTE 'SET LOCAL ROLE authenticated';
  v := public.recharge_verifier_montants(p_choix);
  EXECUTE 'RESET ROLE';
  RETURN (v->>'id')::uuid;
END $$;
CREATE FUNCTION essai.choix(n int, k int DEFAULT 1, p_nb int DEFAULT NULL) RETURNS jsonb LANGUAGE sql AS $$
  SELECT jsonb_build_array(jsonb_build_object('profilId',essai.eleve(n,k),'mineur',o.montant,'devise','USD','nbMois',o.nb_mois))
    FROM private.rch_options(essai.eleve(n,k)) o WHERE p_nb IS NULL OR o.nb_mois=p_nb ORDER BY o.nb_mois LIMIT 1 $$;
CREATE FUNCTION essai.commande(n int, p_recap uuid, p_cle uuid DEFAULT gen_random_uuid(), p_qui uuid DEFAULT NULL) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid;
BEGIN
  PERFORM essai.qui(coalesce(p_qui,essai.titulaire(n)),'guardian',essai.foyer(n));
  EXECUTE 'SET LOCAL ROLE authenticated';
  v := (public.recharge_payer(p_recap,p_cle)->>'commandeId')::uuid;
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
CREATE FUNCTION essai.attacher(n int, p_c uuid, p_cs text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE 'SET LOCAL ROLE service_role';
  PERFORM public.recharge_attacher_session(p_c,essai.titulaire(n),p_cs,'https://checkout.stripe.com/c/'||p_cs,'live');
  EXECUTE 'RESET ROLE';
END $$;
CREATE FUNCTION essai.evenement(p_c uuid, p_type text, p_cs text, p_evt text DEFAULT NULL, p_montant bigint DEFAULT NULL) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text; t bigint;
BEGIN
  SELECT total_mineur INTO t FROM public.commandes_recharge WHERE id=p_c;
  EXECUTE 'SET LOCAL ROLE service_role';
  v := public.recharge_evenement_stripe(coalesce(p_evt,'evt_'||p_type||'_'||p_cs),p_type,'live',p_c,p_cs,'pi_'||p_cs,'paid',coalesce(p_montant,t),'usd');
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
-- L'etat de l'argent d'un eleve, en une ligne.
CREATE FUNCTION essai.argent(n int, k int DEFAULT 1) RETURNS text LANGUAGE sql AS $$
  SELECT 'paye '||to_char(coalesce((SELECT sum(amount_minor) FROM public.wallet_entries WHERE beneficiaire_id=essai.eleve(n,k) AND reference_type='credit'),0)/100.0,'FM990.00')
      ||', solde '||to_char(private.fac_solde_profil(essai.eleve(n,k))/100.0,'FM990.00')
      ||', engagements '||coalesce((SELECT string_agg(to_char(mois_debut,'YYYY-MM')||' x'||nb_mois||' '||to_char(total_mineur/100.0,'FM990.00'),', ' ORDER BY mois_debut,cree_le) FROM public.engagements_prepaiement WHERE profile_id=essai.eleve(n,k)),'aucun')
      ||', factures '||coalesce((SELECT string_agg(to_char(mois,'YYYY-MM')||' '||to_char(total_mineur/100.0,'FM990.00')||' '||statut,', ' ORDER BY mois) FROM public.factures_mensuelles WHERE profile_id=essai.eleve(n,k) AND statut<>'annulee'),'aucune') $$;
GRANT USAGE ON SCHEMA essai TO authenticated, service_role, anon;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA essai TO authenticated, service_role, anon;
-- Aides communes aux essais avant et apres verrou.
-- commande puis porte, comme la fonction Edge d'aujourd'hui ; rend « ouverte » ou le refus.
CREATE FUNCTION essai.ouvrir(n int, p_recap uuid, p_cs text, OUT c uuid, OUT dit text) LANGUAGE plpgsql AS $$
BEGIN
  BEGIN
    c := essai.commande(n, p_recap);
  EXCEPTION WHEN OTHERS THEN
    EXECUTE 'RESET ROLE'; dit := 'REFUS a la commande ('||SQLSTATE||')'; RETURN;
  END;
  BEGIN
    PERFORM essai.attacher(n, c, p_cs); dit := 'formulaire ouvert';
  EXCEPTION WHEN OTHERS THEN
    EXECUTE 'RESET ROLE'; dit := 'REFUS a la porte ('||SQLSTATE||')';
  END;
END $$;
CREATE FUNCTION essai.payer(c uuid, p_cs text) RETURNS text LANGUAGE sql AS $$
  SELECT CASE WHEN c IS NULL THEN 'rien a payer' ELSE essai.evenement(c,'checkout.session.completed',p_cs) END $$;
CREATE FUNCTION essai.rendu(c uuid, n int, k int DEFAULT 1) RETURNS text LANGUAGE sql AS $$
  SELECT to_char((r->>'montant_mineur')::numeric/100,'FM990.00')||' ('||(r->>'regle')||')' FROM private.fn115c_montant_propose(c,essai.eleve(n,k)) r $$;
CREATE FUNCTION essai.debits(n int, k int DEFAULT 1) RETURNS text LANGUAGE sql AS $$
  SELECT count(*)||' debit(s), '||to_char(coalesce(sum(amount_minor),0)/100.0,'FM990.00')||' $' FROM public.wallet_entries
   WHERE beneficiaire_id=essai.eleve(n,k) AND reference_type='credit' $$;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA essai TO authenticated, service_role, anon;
-- Un remboursement confirme par Stripe.
CREATE FUNCTION essai.rembourser(p_c uuid, p_montant bigint, p_id text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text; x public.commandes_recharge;
BEGIN
  SELECT * INTO x FROM public.commandes_recharge WHERE id = p_c;
  EXECUTE 'SET LOCAL ROLE service_role';
  v := public.remboursement_evenement_stripe('evt_r_'||p_id,'charge.refunded',x.environnement,x.paiement_prestataire,p_montant,'usd');
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
-- Payer la premiere offre, du choix au credit ; rend la commande.
CREATE FUNCTION essai.regler(n int, p_cs text, k int DEFAULT 1) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE a record;
BEGIN
  SELECT * INTO a FROM essai.ouvrir(n, essai.recap(n, essai.choix(n,k)), p_cs);
  IF a.dit <> 'formulaire ouvert' THEN RAISE EXCEPTION 'ouverture : %', a.dit; END IF;
  PERFORM essai.payer(a.c, p_cs);
  RETURN a.c;
END $$;
CREATE FUNCTION essai.vrai(p_condition boolean, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', p_label; END IF;
END $$;
CREATE FUNCTION essai.solde(n int, k int DEFAULT 1) RETURNS bigint LANGUAGE sql AS $$ SELECT private.fac_solde_profil(essai.eleve(n,k)) $$;
CREATE FUNCTION essai.suivant() RETURNS date LANGUAGE sql AS $$ SELECT (essai.mois() + interval '1 month')::date $$;
-- Ce que couterait un mois a venir pour cet eleve, comme la facture le calcule.
CREATE FUNCTION essai.facture_a_venir(n int, k int DEFAULT 1) RETURNS bigint LANGUAGE sql AS $$
  SELECT (private.fac_mensualite(essai.eleve(n,k),essai.suivant(),private.fac_politique_au(essai.suivant()),0,false)->>'total')::bigint $$;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA essai TO authenticated, service_role, anon;
