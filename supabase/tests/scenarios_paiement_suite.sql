-- PAIEMENT-SUITE (seconde relecture Fable de la PR #728, 29/11/2026). Migration 20261210101000.
--   1. rendre un trop-percu ne debite jamais les enfants (commande mixte) ; un evenement rejoue ne rembourse rien de plus ;
--   2. une dette n'est rouverte qu'a hauteur de la part dette reellement remboursee (105 USD sur 100 + 15) ; un
--      remboursement cible sur un profil ne rouvre rien ;
--   3. contestation gagnee : seules les dettes rouvertes par CE litige sont resoldees ; deja repayee : trop-percu ;
--   4. la direction lit le trop-percu a rendre dans la fiche de paiement (`paiement.trop_percu`) ;
--   5. (relecture Fable n° 2) remboursement cible : le trop-percu reste ; contestation : imputee d'abord sur le trop-percu
--      (perdue : reste rendu ; gagnee : redevient a rendre) ; un ecart d'arrondi ne rouvre jamais une dette ; contestation
--      gagnee sur une dette soldee par virement : entree de journal pour la direction.
-- Les mois sont relatifs a l'horloge de la base. A rejouer sur une base NEUVE : fixtures inserees puis annulees.
\o /dev/null
BEGIN;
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
  PERFORM pg_catalog.set_config('test.uid', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt, true);
END $$;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'PAIEMENT-SUITE ROUGE : %', p_label;
  END IF;
  PERFORM pg_catalog.set_config('test.n',
    (coalesce(nullif(pg_catalog.current_setting('test.n', true), ''), '0')::int + 1)::text, true);
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.refus(p_sql text, p_code text, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  BEGIN
    EXECUTE p_sql;
    RAISE EXCEPTION 'PAIEMENT-SUITE ROUGE : % (aucun refus)', p_label USING ERRCODE = 'XX999';
  EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE = 'XX999' THEN RAISE; END IF;
    IF SQLSTATE <> p_code THEN
      RAISE EXCEPTION 'PAIEMENT-SUITE ROUGE : % (%, % au lieu de %)', p_label, SQLSTATE, SQLERRM, p_code;
    END IF;
  END;
  PERFORM pg_catalog.set_config('test.n',
    (coalesce(nullif(pg_catalog.current_setting('test.n', true), ''), '0')::int + 1)::text, true);
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.id(p text) RETURNS uuid LANGUAGE sql AS
  $$ SELECT ('fc000000-0000-4000-8000-0000000000' || p)::uuid $$;
CREATE FUNCTION pg_temp.mois() RETURNS date LANGUAGE sql SECURITY DEFINER AS $$ SELECT private.fac_mois_courant() $$;
CREATE FUNCTION pg_temp.profil(p_profil text) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT x FROM jsonb_array_elements(public.recharge_beneficiaires()) x
      WHERE x ->> 'id' = pg_temp.id(p_profil)::text $$;
CREATE FUNCTION pg_temp.offre(p_profil text, p_nb int) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT o FROM jsonb_array_elements(pg_temp.profil(p_profil) -> 'options') o WHERE (o ->> 'nbMois')::int = p_nb $$;
CREATE FUNCTION pg_temp.montant(p_profil text, p_nb int) RETURNS bigint LANGUAGE sql AS
  $$ SELECT (pg_temp.offre(p_profil, p_nb) -> 'montant' ->> 'mineur')::bigint $$;
CREATE FUNCTION pg_temp.avance(p_profil text, p_nb int) RETURNS bigint LANGUAGE sql AS
  $$ SELECT (pg_temp.offre(p_profil, p_nb) -> 'avance' ->> 'mineur')::bigint $$;
CREATE FUNCTION pg_temp.nb_offres(p_profil text) RETURNS int LANGUAGE sql AS
  $$ SELECT jsonb_array_length(pg_temp.profil(p_profil) -> 'options') $$;
-- Le choix d'un profil pour N mois (nbMois NULL : la dette seule n'a pas besoin du nombre).
CREATE FUNCTION pg_temp.choix(p_profil text, p_nb int) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT jsonb_build_object('profilId', pg_temp.id(p_profil), 'mineur', pg_temp.montant(p_profil, p_nb),
                               'devise', 'USD', 'nbMois', p_nb) $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text, uuid), pg_temp.vrai(boolean, text), pg_temp.refus(text, text, text),
  pg_temp.id(text), pg_temp.mois(), pg_temp.profil(text), pg_temp.offre(text, int), pg_temp.montant(text, int),
  pg_temp.avance(text, int), pg_temp.nb_offres(text), pg_temp.choix(text, int) TO authenticated, anon;

-- Paiement complet : verification, commande, session notee, webhook signe. Rend la commande.
CREATE FUNCTION pg_temp.payer(p_titulaire text, p_foyer text, p_lignes jsonb, p_cle text, p_pi text)
RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE
  v_r jsonb; v_c uuid; v_total bigint;
BEGIN
  PERFORM pg_temp.qui(pg_temp.id(p_titulaire), 'guardian', pg_temp.id(p_foyer));
  EXECUTE 'SET LOCAL ROLE authenticated';
  v_r := public.recharge_verifier_montants(p_lignes);
  v_c := (public.recharge_payer((v_r ->> 'id')::uuid, ('fc000000-0000-4000-8000-000000' || p_cle)::uuid) ->> 'commandeId')::uuid;
  EXECUTE 'RESET ROLE';
  SELECT total_mineur INTO v_total FROM public.commandes_recharge WHERE id = v_c;
  EXECUTE 'SET LOCAL ROLE service_role';
  PERFORM public.recharge_attacher_session(v_c, pg_temp.id(p_titulaire), 'cs_' || p_pi,
    'https://checkout.stripe.com/c/cs_' || p_pi, 'test');
  IF public.recharge_evenement_stripe('evt_pay_' || p_pi, 'checkout.session.completed', 'test', v_c,
       'cs_' || p_pi, p_pi, 'paid', v_total, 'usd') <> 'credite' THEN
    RAISE EXCEPTION 'PAIEMENT-SUITE ROUGE : paiement % non credite', p_pi;
  END IF;
  EXECUTE 'RESET ROLE';
  RETURN v_c;
END $$;

-- Pas a pas (deux commandes ouvertes, reglement direct pendant la session) : le recapitulatif, la commande, le webhook.
CREATE FUNCTION pg_temp.recap(p_titulaire text, p_foyer text, p_lignes jsonb) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v_r jsonb;
BEGIN
  PERFORM pg_temp.qui(pg_temp.id(p_titulaire), 'guardian', pg_temp.id(p_foyer));
  EXECUTE 'SET LOCAL ROLE authenticated';
  v_r := public.recharge_verifier_montants(p_lignes);
  EXECUTE 'RESET ROLE';
  RETURN (v_r ->> 'id')::uuid;
END $$;
CREATE FUNCTION pg_temp.commande(p_titulaire text, p_foyer text, p_recap uuid, p_cle text) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v_c uuid;
BEGIN
  PERFORM pg_temp.qui(pg_temp.id(p_titulaire), 'guardian', pg_temp.id(p_foyer));
  EXECUTE 'SET LOCAL ROLE authenticated';
  v_c := (public.recharge_payer(p_recap, ('fc000000-0000-4000-8000-000000' || p_cle)::uuid) ->> 'commandeId')::uuid;
  EXECUTE 'RESET ROLE';
  RETURN v_c;
END $$;
CREATE FUNCTION pg_temp.webhook(p_titulaire text, p_commande uuid, p_pi text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_total bigint; v_r text;
BEGIN
  SELECT total_mineur INTO v_total FROM public.commandes_recharge WHERE id = p_commande;
  EXECUTE 'SET LOCAL ROLE service_role';
  BEGIN
    PERFORM public.recharge_attacher_session(p_commande, pg_temp.id(p_titulaire), 'cs_' || p_pi,
      'https://checkout.stripe.com/c/cs_' || p_pi, 'test');
  EXCEPTION WHEN SQLSTATE '22023' THEN
    -- S1a (24/12/2026) : l'ouverture relit la commande. Seuls ces paiements, ouverts AVANT que le mois soit regle, notent
    -- leur session directement ; tout autre refus est une vraie erreur.
    IF p_pi NOT IN ('pi_fc_1b') THEN RAISE; END IF;
    EXECUTE 'RESET ROLE';
    UPDATE public.commandes_recharge SET etat = 'stale', motif = 'session_expiree', session_prestataire = 'cs_' || p_pi,
           url_paiement = 'https://checkout.stripe.com/c/cs_' || p_pi, environnement = 'test' WHERE id = p_commande;
    EXECUTE 'SET LOCAL ROLE service_role';
  END;
  v_r := public.recharge_evenement_stripe('evt_pay_' || p_pi, 'checkout.session.completed', 'test', p_commande,
       'cs_' || p_pi, p_pi, 'paid', v_total, 'usd');
  EXECUTE 'RESET ROLE';
  RETURN v_r;
END $$;
-- Un evenement de remboursement ou de contestation sur le paiement `pi_fb_<p_pi>`.
CREATE FUNCTION pg_temp.evt(p_id text, p_type text, p_pi text, p_montant bigint, p_litige text, p_statut text)
RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  EXECUTE 'SET LOCAL ROLE service_role';
  v := public.remboursement_evenement_stripe(p_id, p_type, 'test', p_pi, p_montant, 'usd', p_litige, p_statut, NULL, NULL);
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.evtp(p_id text, p_type text, p_pi text, p_montant bigint, p_profil text)
RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  EXECUTE 'SET LOCAL ROLE service_role';
  v := public.remboursement_evenement_stripe(p_id, p_type, 'test', p_pi, p_montant, 'usd', NULL, NULL, NULL, pg_temp.id(p_profil));
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
GRANT EXECUTE ON FUNCTION pg_temp.evtp(text, text, text, bigint, text) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION pg_temp.recap(text, text, jsonb), pg_temp.commande(text, text, uuid, text),
  pg_temp.webhook(text, uuid, text), pg_temp.evt(text, text, text, bigint, text, text) TO authenticated, service_role;

-- ------------------------------------------------------------------
-- Fixtures : une famille par cas, chacune avec un enfant en classe et une dette de famille.
--   F1 : commande mixte (deux commandes ouvertes, la seconde porte 10 USD de trop-percu)
--   F2 : rembourser 60 sur 55 + 10      F3 : remboursement cible sur un profil
--   F4 : contestation gagnee, dette repayee entre-temps    F5 : contestation gagnee, dette non repayee
-- ------------------------------------------------------------------
INSERT INTO auth.users(id, email)
SELECT pg_temp.id(x), 'fc-' || x || '@test.invalid'
  FROM unnest(ARRAY['a1','b1','b2','b3','b4','b5','d1','d2','d3','d4','d5','11','12','13','14','15',
                                   'b6','b7','b8','b9','ba','d6','d7','d8','d9','da','16','17','18','19','1a','1b','1c','1d']) AS x;
INSERT INTO public.households(id, timezone)
SELECT pg_temp.id(x), 'Europe/Paris' FROM unnest(ARRAY['f1','f2','f3','f4','f5','f6','f7','f8','f9','fa']) AS x;
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender, created_at)
SELECT pg_temp.id(x.id), x.mat, x.role::public.app_role,
       CASE WHEN x.foyer IS NULL THEN NULL ELSE pg_temp.id(x.foyer) END,
       x.prenom, 'FC', (CASE WHEN x.role = 'teacher' THEN 'provisional_active' ELSE 'active' END)::public.account_status,
       x.genre::public.gender, now() - make_interval(days => x.age)
  FROM (VALUES
   ('a1','FC-ADM-0001','admin',NULL,'Direction','female',100),
   ('b1','FC-ENS-0001','teacher',NULL,'Maryam','female',100),
   ('b2','FC-ENS-0002','teacher',NULL,'Hawa','female',100),
   ('b3','FC-ENS-0003','teacher',NULL,'Safia','female',100),
   ('b4','FC-ENS-0004','teacher',NULL,'Nadia','female',100),
   ('b5','FC-ENS-0005','teacher',NULL,'Salma','female',100),
   ('d1','FC-TUT-0001','guardian','f1','Amina','female',90),
   ('d2','FC-TUT-0002','guardian','f2','Awa','female',90),
   ('d3','FC-TUT-0003','guardian','f3','Fatou','female',90),
   ('d4','FC-TUT-0004','guardian','f4','Mariam','female',90),
   ('d5','FC-TUT-0005','guardian','f5','Hindou','female',90),
   ('11','FC-ELV-0011','student','f1','Yasmine','female',50),
   ('12','FC-ELV-0012','student','f2','Bilal','male',50),
   ('13','FC-ELV-0013','student','f3','Nour','female',50),
   ('14','FC-ELV-0014','student','f4','Omar','male',50),
   ('15','FC-ELV-0015','student','f5','Issa','male',50),
   ('b6','FC-ENS-0006','teacher',NULL,'Leila','female',100),
   ('b7','FC-ENS-0007','teacher',NULL,'Zaynab','female',100),
   ('b8','FC-ENS-0008','teacher',NULL,'Asma','female',100),
   ('b9','FC-ENS-0009','teacher',NULL,'Khadija','female',100),
   ('ba','FC-ENS-0010','teacher',NULL,'Ruqayya','female',100),
   ('d6','FC-TUT-0006','guardian','f6','Aicha','female',90),
   ('d7','FC-TUT-0007','guardian','f7','Rokia','female',90),
   ('d8','FC-TUT-0008','guardian','f8','Salimata','female',90),
   ('d9','FC-TUT-0009','guardian','f9','Djénaba','female',90),
   ('da','FC-TUT-0010','guardian','fa','Kadiatou','female',90),
   ('16','FC-ELV-0016','student','f6','Sara','female',50),
   ('17','FC-ELV-0017','student','f7','Ilyes','male',50),
   ('18','FC-ELV-0018','student','f8','Lina','female',50),
   ('19','FC-ELV-0019','student','f9','Adam','male',50),
   ('1a','FC-ELV-0020','student','fa','Yanis','male',50),
   ('1b','FC-ELV-0021','student','fa','Inès','female',50),
   ('1c','FC-ELV-0022','student','fa','Samy','male',50),
   ('1d','FC-ELV-0023','student','fa','Maya','female',50)) AS x(id, mat, role, foyer, prenom, genre, age);
UPDATE public.households h SET primary_guardian_id = pg_temp.id('d' || right(h.id::text, 1))
 WHERE h.id IN (SELECT pg_temp.id(n) FROM unnest(ARRAY['f1','f2','f3','f4','f5','f6','f7','f8','f9','fa']) n);
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode)
SELECT pg_temp.id(x), 'minor'::public.student_type, 'standard'::public.interface_mode
  FROM unnest(ARRAY['11','12','13','14','15','16','17','18','19','1a','1b','1c','1d']) AS x;
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
 (pg_temp.id('c1'), pg_temp.id('b1'), 'enfant', 5, 'An-Nour FC', 1, 9, 'Europe/Paris'),
 (pg_temp.id('c2'), pg_temp.id('b2'), 'enfant', 5, 'Al-Fajr FC', 2, 9, 'Europe/Paris'),
 (pg_temp.id('c3'), pg_temp.id('b3'), 'enfant', 5, 'Al-Huda FC', 3, 9, 'Europe/Paris'),
 (pg_temp.id('c4'), pg_temp.id('b4'), 'enfant', 5, 'Ar-Rahma FC', 4, 9, 'Europe/Paris'),
 (pg_temp.id('c5'), pg_temp.id('b5'), 'enfant', 5, 'Az-Zahra FC', 5, 9, 'Europe/Paris'),
 (pg_temp.id('c6'), pg_temp.id('b6'), 'enfant', 5, 'Al-Amal FC', 1, 10, 'Europe/Paris'),
 (pg_temp.id('c7'), pg_temp.id('b7'), 'enfant', 5, 'Al-Iman FC', 2, 10, 'Europe/Paris'),
 (pg_temp.id('c8'), pg_temp.id('b8'), 'enfant', 5, 'An-Nasr FC', 3, 10, 'Europe/Paris'),
 (pg_temp.id('c9'), pg_temp.id('b9'), 'enfant', 5, 'Al-Wafa FC', 4, 10, 'Europe/Paris'),
 (pg_temp.id('ca'), pg_temp.id('ba'), 'enfant', 5, 'Al-Hikma FC', 5, 10, 'Europe/Paris');
INSERT INTO public.groupe_membres(groupe_id, student_id, joined_at)
SELECT pg_temp.id(x.g), pg_temp.id(x.e), pg_temp.mois() - interval '20 days'
  FROM (VALUES ('c1','11'),('c2','12'),('c3','13'),('c4','14'),('c5','15'),('c6','16'),('c7','17'),('c8','18'),('c9','19'),
             ('ca','1a'),('ca','1b'),('ca','1c'),('ca','1d')) AS x(g, e);
INSERT INTO public.factures_mensuelles(profile_id, household_id, mois, politique_version, devise, rang_familial,
                                       lignes, total_mineur, statut, financee_le)
SELECT pg_temp.id(x.e), pg_temp.id(x.f), pg_temp.mois(), (private.fac_politique_au(pg_temp.mois())).version, 'USD', 1,
       '[]'::jsonb, 0, 'financee', now()
  FROM (VALUES ('11','f1'),('12','f2'),('13','f3'),('14','f4'),('15','f5'),('16','f6'),('17','f7'),('18','f8'),('19','f9'),
               ('1a','fa'),('1b','fa'),('1c','fa'),('1d','fa')) AS x(e, f);
INSERT INTO public.dettes_famille(household_id, montant_mineur, devise, motif)
SELECT pg_temp.id(f), 1000, 'USD', 'frais_contestation_perdue' FROM unnest(ARRAY['f1','f2','f3','f4','f5','f9','fa']) f;

CREATE FUNCTION pg_temp.un_mois(p_profil text) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT jsonb_build_array(jsonb_build_object('profilId', pg_temp.id(p_profil), 'mineur', 5500, 'devise', 'USD', 'nbMois', 1)) $$;
CREATE FUNCTION pg_temp.trois_mois(p_profil text) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT jsonb_build_array(jsonb_build_object('profilId', pg_temp.id(p_profil), 'mineur', 15700, 'devise', 'USD', 'nbMois', 3)) $$;
CREATE FUNCTION pg_temp.credits(p_commande text) RETURNS bigint LANGUAGE sql AS
  $$ SELECT coalesce(sum(w.amount_minor), 0) FROM public.wallet_entries w
      WHERE w.reference_id = p_commande::uuid AND w.reference_type = 'credit' $$;
CREATE FUNCTION pg_temp.rendus(p_commande text) RETURNS bigint LANGUAGE sql AS
  $$ SELECT coalesce(sum(w.amount_minor), 0) FROM public.wallet_entries w
      WHERE w.reference_id = p_commande::uuid AND w.reference_type = 'refund' $$;
CREATE FUNCTION pg_temp.ouvert(p_foyer text) RETURNS bigint LANGUAGE sql AS
  $$ SELECT private.dette_famille_ouverte(pg_temp.id(p_foyer)) $$;
GRANT EXECUTE ON FUNCTION pg_temp.un_mois(text), pg_temp.trois_mois(text), pg_temp.credits(text), pg_temp.rendus(text),
  pg_temp.ouvert(text) TO authenticated, service_role;

-- ------------------------------------------------------------------
-- 1. Rendre un trop-percu : jamais sur les enfants
-- ------------------------------------------------------------------
SELECT set_config('test.r1a', pg_temp.recap('d1', 'f1', pg_temp.trois_mois('11'))::text, true);
SELECT set_config('test.r1b', pg_temp.recap('d1', 'f1', pg_temp.trois_mois('11'))::text, true);
SELECT set_config('test.c1a', pg_temp.commande('d1', 'f1', current_setting('test.r1a')::uuid, '00c101')::text, true);
SELECT set_config('test.c1b', pg_temp.commande('d1', 'f1', current_setting('test.r1b')::uuid, '00c102')::text, true);
SELECT pg_temp.vrai(pg_temp.webhook('d1', current_setting('test.c1a')::uuid, 'pi_fc_1a') = 'credite'
  AND pg_temp.webhook('d1', current_setting('test.c1b')::uuid, 'pi_fc_1b') = 'credite',
  '1 : deux commandes de 167 USD (157 + 10 de dette) sont creditees');
SELECT pg_temp.vrai((SELECT dette_famille_trop_percu_mineur FROM public.commandes_recharge WHERE id = current_setting('test.c1b')::uuid) = 1000
  AND pg_temp.ouvert('f1') = 0,
  '1 : la seconde commande porte 10 USD de trop-percu, la dette est soldee une fois');
-- La direction lit le trop-percu dans la fiche de paiement.
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('a1'), 'admin', NULL);
SELECT set_config('test.fiche1', public.fiche_eleve_direction(pg_temp.id('11'))::text, true);
RESET ROLE;
SELECT pg_temp.vrai((current_setting('test.fiche1')::jsonb #>> '{paiement,trop_percu,mineur}')::bigint = 1000
  AND current_setting('test.fiche1')::jsonb #>> '{paiement,trop_percu,devise}' = 'USD',
  '4 : la fiche de paiement de la direction rend « trop-percu a rendre : 10 USD » (lu du serveur)');
SELECT set_config('test.solde1', private.fac_solde_profil(pg_temp.id('11'))::text, true);
-- Un remboursement de 10 USD (cumul Stripe) sur la seconde commande : il s'impute sur le trop-percu.
SELECT set_config('test.e1', pg_temp.evt('evt_fc_1', 'charge.refunded', 'pi_fc_1b', 1000, NULL, NULL), true);
SELECT pg_temp.vrai(current_setting('test.e1') = 'rembourse'
  AND (SELECT dette_famille_trop_percu_rendu_mineur FROM public.commandes_recharge WHERE id = current_setting('test.c1b')::uuid) = 1000
  AND pg_temp.rendus(current_setting('test.c1b')) = 0
  AND private.fac_solde_profil(pg_temp.id('11')) = current_setting('test.solde1')::bigint
  AND pg_temp.ouvert('f1') = 0,
  '1 : 10 USD rembourses sur une commande mixte : imputes sur le trop-percu, aucun enfant debite, dette inchangee');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('a1'), 'admin', NULL);
SELECT set_config('test.fiche1b', public.fiche_eleve_direction(pg_temp.id('11'))::text, true);
RESET ROLE;
SELECT pg_temp.vrai(current_setting('test.fiche1b')::jsonb -> 'paiement' -> 'trop_percu' IS NULL
  OR current_setting('test.fiche1b')::jsonb #>> '{paiement,trop_percu}' IS NULL,
  '4 : une fois rendu, la ligne « trop-percu » disparait de la fiche');
SELECT set_config('test.e1b', pg_temp.evt('evt_fc_1', 'charge.refunded', 'pi_fc_1b', 1000, NULL, NULL), true);
SELECT pg_temp.vrai(current_setting('test.e1b') = 'doublon',
  '1 : le meme evenement rejoue ne rembourse rien de plus');
SELECT set_config('test.e1d', pg_temp.evt('evt_fc_1bis', 'charge.refunded', 'pi_fc_1b', 1000, NULL, NULL), true);
SELECT pg_temp.vrai(current_setting('test.e1d') = 'deja_rembourse'
  AND (SELECT dette_famille_trop_percu_rendu_mineur FROM public.commandes_recharge WHERE id = current_setting('test.c1b')::uuid) = 1000,
  '1 : un autre evenement au meme cumul (10 USD) ne rend rien de plus : le trop-percu rendu est retranche du cumul de Stripe');
-- Le cumul passe a 60 USD : 10 deja imputes au trop-percu, 50 sur les allocations.
SELECT set_config('test.e1c', pg_temp.evt('evt_fc_2', 'charge.refunded', 'pi_fc_1b', 6000, NULL, NULL), true);
SELECT pg_temp.vrai(current_setting('test.e1c') = 'rembourse'
  AND pg_temp.rendus(current_setting('test.c1b')) = 5000
  AND (SELECT dette_famille_trop_percu_rendu_mineur FROM public.commandes_recharge WHERE id = current_setting('test.c1b')::uuid) = 1000,
  '1 : cumul de 60 USD : 10 deja imputes au trop-percu, les 50 autres sur les allocations seulement');

-- ------------------------------------------------------------------
-- 2. Rouvrir une dette a hauteur de la part dette remboursee
-- ------------------------------------------------------------------
SELECT set_config('test.c2', pg_temp.payer('d2', 'f2', pg_temp.un_mois('12'), '00c201', 'pi_fc_2')::text, true);
SELECT pg_temp.vrai((SELECT total_mineur = 6500 AND dette_famille_mineur = 1000 FROM public.commandes_recharge
                      WHERE id = current_setting('test.c2')::uuid) AND pg_temp.ouvert('f2') = 0,
  '2 : la commande de 65 USD = 55 de mois + 10 de dette de famille, la dette est soldee');
SELECT set_config('test.e2a', pg_temp.evt('evt_fc_3', 'charge.refunded', 'pi_fc_2', 6000, NULL, NULL), true);
SELECT pg_temp.vrai(current_setting('test.e2a') = 'rembourse'
  AND pg_temp.rendus(current_setting('test.c2')) = 5500
  AND pg_temp.ouvert('f2') = 500
  AND (SELECT count(*) = 1 FROM public.dettes_famille WHERE household_id = pg_temp.id('f2') AND reglee_le IS NULL
         AND motif = 'paiement_rembourse' AND rouvre_motif = 'remboursement' AND rouvre_commande = current_setting('test.c2')::uuid),
  '2 : 60 USD rembourses sur 55 + 10 : les 55 vont aux allocations, seuls 5 USD (ce qui depasse) rouvrent la dette');
SELECT set_config('test.e2b', pg_temp.evt('evt_fc_4', 'charge.refunded', 'pi_fc_2', 6500, NULL, NULL), true);
SELECT pg_temp.vrai(current_setting('test.e2b') = 'rembourse' AND pg_temp.ouvert('f2') = 1000,
  '2 : le remboursement complet (65 USD) rouvre exactement 10 USD au total, jamais plus que ce qui a ete solde');
SELECT set_config('test.e2c', pg_temp.evt('evt_fc_5', 'charge.refunded', 'pi_fc_2', 9000, NULL, NULL), true);
SELECT pg_temp.vrai(pg_temp.ouvert('f2') = 1000,
  '2 : un cumul superieur a ce qui a ete paye ne rouvre pas davantage');

-- Remboursement cible sur un profil : ne rouvre rien.
SELECT set_config('test.c3', pg_temp.payer('d3', 'f3', pg_temp.un_mois('13'), '00c301', 'pi_fc_3')::text, true);
SELECT set_config('test.e3', pg_temp.evtp('evt_fc_6', 'charge.refunded', 'pi_fc_3', 6500, '13'), true);
SELECT pg_temp.vrai(pg_temp.rendus(current_setting('test.c3')) = 5500 AND pg_temp.ouvert('f3') = 0
  AND (SELECT count(*) = 0 FROM public.dettes_famille WHERE household_id = pg_temp.id('f3') AND rouvre_commande IS NOT NULL),
  '2 : un remboursement cible sur un profil ne rouvre aucune dette (65 USD demandes, 55 rendus au profil)');

-- ------------------------------------------------------------------
-- 3. Contestation gagnee : seules les dettes de CE litige
-- ------------------------------------------------------------------
-- F5 : contestation ouverte, la famille n'a pas repaye, contestation gagnee : la dette redevient soldee.
SELECT set_config('test.c5', pg_temp.payer('d5', 'f5', pg_temp.un_mois('15'), '00c501', 'pi_fc_5')::text, true);
SELECT set_config('test.e5a', pg_temp.evt('evt_fc_7', 'charge.dispute.created', 'pi_fc_5', 6500, 'du_fc_5', 'needs_response'), true);
SELECT pg_temp.vrai(current_setting('test.e5a') = 'litige_ouvert' AND pg_temp.ouvert('f5') = 1000
  AND (SELECT rouvre_litige = 'du_fc_5' AND rouvre_motif = 'litige' FROM public.dettes_famille
        WHERE household_id = pg_temp.id('f5') AND reglee_le IS NULL),
  '3 : la contestation (65 USD) rouvre 10 USD, avec le litige et le motif en memoire');
SELECT set_config('test.e5b', pg_temp.evt('evt_fc_8', 'charge.dispute.closed', 'pi_fc_5', 6500, 'du_fc_5', 'won'), true);
SELECT pg_temp.vrai(current_setting('test.e5b') = 'litige_gagne' AND pg_temp.ouvert('f5') = 0
  AND (SELECT dette_famille_trop_percu_mineur = 0 FROM public.commandes_recharge WHERE id = current_setting('test.c5')::uuid),
  '3 : contestation gagnee, rien repaye entre-temps : la dette redevient soldee, aucun trop-percu');

-- F4 : la famille repaie pendant la contestation, puis la contestation est gagnee : le doublon est un trop-percu.
SELECT set_config('test.c4', pg_temp.payer('d4', 'f4', pg_temp.un_mois('14'), '00c401', 'pi_fc_4')::text, true);
SELECT set_config('test.e4a', pg_temp.evt('evt_fc_9', 'charge.dispute.created', 'pi_fc_4', 6500, 'du_fc_4', 'needs_response'), true);
SELECT pg_temp.vrai(pg_temp.ouvert('f4') = 1000, '3 : F4, contestation ouverte : 10 USD de dette rouverts');
SELECT set_config('test.c4b', pg_temp.payer('d4', 'f4', pg_temp.un_mois('14'), '00c402', 'pi_fc_4b')::text, true);
SELECT pg_temp.vrai(pg_temp.ouvert('f4') = 0
  AND (SELECT count(*) = 1 FROM public.dettes_famille WHERE household_id = pg_temp.id('f4') AND reglee_par_commande = current_setting('test.c4b')::uuid
         AND rouvre_commande = current_setting('test.c4')::uuid),
  '3 : la famille repaie : la dette rouverte est soldee par la seconde commande');
SELECT set_config('test.e4b', pg_temp.evt('evt_fc_10', 'charge.dispute.closed', 'pi_fc_4', 6500, 'du_fc_4', 'won'), true);
SELECT pg_temp.vrai(current_setting('test.e4b') = 'litige_gagne'
  AND (SELECT dette_famille_trop_percu_mineur FROM public.commandes_recharge WHERE id = current_setting('test.c4b')::uuid) = 1000
  AND pg_temp.ouvert('f4') = 0
  AND (SELECT count(*) = 1 FROM public.audit_logs a WHERE a.action = 'dette_famille_trop_percu' AND a.row_id = current_setting('test.c4b')),
  '3 : contestation gagnee apres un nouveau paiement : 10 USD de trop-percu sur la seconde commande, au journal, dette soldee une fois');

-- ------------------------------------------------------------------
-- 5. Relecture Fable n° 2
-- ------------------------------------------------------------------
CREATE FUNCTION pg_temp.tp(p_commande text) RETURNS bigint LANGUAGE sql AS
  $$ SELECT dette_famille_trop_percu_mineur - dette_famille_trop_percu_rendu_mineur FROM public.commandes_recharge
      WHERE id = p_commande::uuid $$;
CREATE FUNCTION pg_temp.debit(p_profil text) RETURNS bigint LANGUAGE sql AS
  $$ SELECT coalesce(sum(w.amount_minor), 0) FROM public.wallet_entries w
      WHERE w.beneficiaire_id = pg_temp.id(p_profil) AND w.reference_type = 'refund' $$;
GRANT EXECUTE ON FUNCTION pg_temp.tp(text), pg_temp.debit(text) TO authenticated, service_role;

-- 5.1 Remboursement cible de 55 USD sur un enfant, commande qui porte 15 USD de trop-percu : le trop-percu reste.
SELECT set_config('test.c6', pg_temp.payer('d6', 'f6', pg_temp.un_mois('16'), '00c601', 'pi_fc_6')::text, true);
UPDATE public.commandes_recharge SET dette_famille_trop_percu_mineur = 1500 WHERE id = current_setting('test.c6')::uuid;
SELECT set_config('test.e6', pg_temp.evtp('evt_fc_11', 'charge.refunded', 'pi_fc_6', 5500, '16'), true);
SELECT pg_temp.vrai(current_setting('test.e6') = 'rembourse'
  AND pg_temp.debit('16') = 5500
  AND pg_temp.tp(current_setting('test.c6')) = 1500
  AND (SELECT dette_famille_trop_percu_rendu_mineur = 0 FROM public.commandes_recharge WHERE id = current_setting('test.c6')::uuid),
  '5 : remboursement cible de 55 USD sur un enfant : l''enfant est debite de 55, le trop-percu reste 15 USD a rendre');

-- 5.2 Contestation sur une commande avec trop-percu : imputee d'abord sur le trop-percu ; perdue : reste rendu.
SELECT set_config('test.c7', pg_temp.payer('d7', 'f7', pg_temp.un_mois('17'), '00c701', 'pi_fc_7')::text, true);
UPDATE public.commandes_recharge SET dette_famille_trop_percu_mineur = 1500 WHERE id = current_setting('test.c7')::uuid;
SELECT set_config('test.e7a', pg_temp.evt('evt_fc_12', 'charge.dispute.created', 'pi_fc_7', 5500, 'du_fc_7', 'needs_response'), true);
SELECT pg_temp.vrai(current_setting('test.e7a') = 'litige_ouvert'
  AND pg_temp.tp(current_setting('test.c7')) = 0
  AND (SELECT trop_percu_mineur = 1500 FROM public.litiges_paiement WHERE id = 'du_fc_7')
  AND pg_temp.debit('17') = 4000 AND pg_temp.ouvert('f7') = 0,
  '5 : contestation de 55 USD, 15 USD de trop-percu : 15 imputes sur le trop-percu (memorises sur le litige), 40 sur l''enfant');
SELECT set_config('test.e7b', pg_temp.evt('evt_fc_13', 'charge.dispute.closed', 'pi_fc_7', 5500, 'du_fc_7', 'lost'), true);
SELECT pg_temp.vrai(current_setting('test.e7b') = 'litige_perdu' AND pg_temp.tp(current_setting('test.c7')) = 0
  AND pg_temp.ouvert('f7') = 0,
  '5 : contestation perdue : la part de trop-percu reste rendue, aucune dette rouverte');

-- 5.3 Autre commande avec trop-percu, contestation gagnee : le trop-percu redevient a rendre.
SELECT set_config('test.c8', pg_temp.payer('d8', 'f8', pg_temp.un_mois('18'), '00c801', 'pi_fc_8')::text, true);
UPDATE public.commandes_recharge SET dette_famille_trop_percu_mineur = 1500 WHERE id = current_setting('test.c8')::uuid;
SELECT set_config('test.e8a', pg_temp.evt('evt_fc_14', 'charge.dispute.created', 'pi_fc_8', 5500, 'du_fc_8', 'needs_response'), true);
SELECT pg_temp.vrai(pg_temp.tp(current_setting('test.c8')) = 0 AND pg_temp.debit('18') = 4000,
  '5 : F8, contestation ouverte : 15 sur le trop-percu, 40 sur l''enfant');
SELECT set_config('test.e8b', pg_temp.evt('evt_fc_15', 'charge.dispute.closed', 'pi_fc_8', 5500, 'du_fc_8', 'won'), true);
SELECT pg_temp.vrai(current_setting('test.e8b') = 'litige_gagne' AND pg_temp.tp(current_setting('test.c8')) = 1500
  AND pg_temp.credits(current_setting('test.c8')) = 5500 + 4000 AND pg_temp.ouvert('f8') = 0,
  '5 : contestation gagnee : le trop-percu (15 USD) redevient a rendre, les 40 USD rendus a l''enfant lui reviennent');

-- 5.4 Quatre allocations dont les arrondis laissent des cents : jamais de dette rouverte pour un ecart d'arrondi.
SELECT pg_temp.qui(pg_temp.id('da'), 'guardian', pg_temp.id('fa'));
SELECT set_config('test.lignes_fa', jsonb_build_array(pg_temp.choix('1a', 1), pg_temp.choix('1b', 1), pg_temp.choix('1c', 1), pg_temp.choix('1d', 1))::text, true);
SELECT set_config('test.cfa', pg_temp.payer('da', 'fa', current_setting('test.lignes_fa')::jsonb, '00ca01', 'pi_fc_a')::text, true);
SELECT set_config('test.alloc_fa', (SELECT sum(montant_mineur) FROM public.commandes_recharge_allocations
                                     WHERE commande_id = current_setting('test.cfa')::uuid)::text, true);
SELECT pg_temp.vrai((SELECT dette_famille_mineur = 1000 FROM public.commandes_recharge WHERE id = current_setting('test.cfa')::uuid)
  AND pg_temp.ouvert('fa') = 0 AND current_setting('test.alloc_fa')::bigint > 0,
  '5 : quatre allocations et 10 USD de dette soldee par la meme commande');
-- Un remboursement cible a deja vide le dernier enfant (le dernier cap de l'arrondi) ; on cherche (par essais annules un
-- a un) le reste du dernier enfant et l'ecart au total pour lesquels l'arrondi perd des cents.
CREATE FUNCTION pg_temp.cherche_arrondi(p_commande uuid) RETURNS text LANGUAGE plpgsql AS $$
DECLARE
  v_total bigint; v_dernier bigint; v_reste bigint; k int; v text; v_rendu bigint;
BEGIN
  SELECT sum(montant_mineur) INTO v_total FROM public.commandes_recharge_allocations WHERE commande_id = p_commande;
  SELECT montant_mineur INTO v_dernier FROM public.commandes_recharge_allocations
   WHERE commande_id = p_commande ORDER BY rang DESC LIMIT 1;
  FOR v_reste IN 100..3000 BY 50 LOOP
    FOR k IN 1..6 LOOP
      BEGIN
        v := pg_temp.evtp('evt_fc_essai_a', 'charge.refunded', 'pi_fc_a', v_dernier - v_reste, '1d');
        v := pg_temp.evt('evt_fc_essai_b', 'charge.refunded', 'pi_fc_a', v_total - k, NULL, NULL);
        SELECT coalesce(sum(w.amount_minor), 0) INTO v_rendu FROM public.wallet_entries w
         WHERE w.reference_id = p_commande AND w.reference_type = 'refund';
        IF v_rendu < v_total - k THEN
          RAISE EXCEPTION 'trouve' USING ERRCODE = 'XX777';
        END IF;
        RAISE EXCEPTION 'suivant' USING ERRCODE = 'XX778';
      EXCEPTION WHEN SQLSTATE 'XX777' THEN
        RETURN (v_dernier - v_reste) || ',' || (v_total - k);
      WHEN SQLSTATE 'XX778' THEN
        NULL;
      END;
    END LOOP;
  END LOOP;
  RETURN NULL;
END $$;
GRANT EXECUTE ON FUNCTION pg_temp.cherche_arrondi(uuid) TO authenticated, service_role;
SELECT set_config('test.essai_fa', coalesce(pg_temp.cherche_arrondi(current_setting('test.cfa')::uuid), ''), true);
SELECT pg_temp.vrai(current_setting('test.essai_fa') <> '', '5 : un couple (remboursement cible, cumul) existe dont les arrondis perdent des cents');
SELECT set_config('test.cumul_fa', split_part(current_setting('test.essai_fa'), ',', 2), true);
SELECT set_config('test.efa0', pg_temp.evtp('evt_fc_15b', 'charge.refunded', 'pi_fc_a', split_part(current_setting('test.essai_fa'), ',', 1)::bigint, '1d'), true);
SELECT pg_temp.vrai(current_setting('test.efa0') = 'rembourse' AND pg_temp.debit('1d') > 0,
  '5 : un remboursement cible a deja vide en grande partie le dernier enfant');
SELECT set_config('test.efa', pg_temp.evt('evt_fc_16', 'charge.refunded', 'pi_fc_a', current_setting('test.cumul_fa')::bigint, NULL, NULL), true);
SELECT pg_temp.vrai(pg_temp.rendus(current_setting('test.cfa')) > 0
  AND pg_temp.rendus(current_setting('test.cfa')) < current_setting('test.cumul_fa')::bigint
  AND private.fac_reste_remboursable(current_setting('test.cfa')::uuid) > 0
  AND pg_temp.ouvert('fa') = 0
  AND (SELECT count(*) = 0 FROM public.dettes_famille WHERE household_id = pg_temp.id('fa') AND rouvre_commande IS NOT NULL),
  '5 : remboursement dont les arrondis perdent des cents : il reste des cents remboursables, aucune dette rouverte');

-- 5.5 Contestation gagnee alors que la dette rouverte a ete soldee par la direction (virement) : journal dedie.
SELECT set_config('test.c9', pg_temp.payer('d9', 'f9', pg_temp.un_mois('19'), '00c901', 'pi_fc_9')::text, true);
SELECT set_config('test.e9a', pg_temp.evt('evt_fc_17', 'charge.dispute.created', 'pi_fc_9', 6500, 'du_fc_9', 'needs_response'), true);
SELECT pg_temp.vrai(pg_temp.ouvert('f9') = 1000, '5 : F9, contestation de 65 USD : 10 USD de dette rouverts');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('a1'), 'admin', NULL);
SELECT public.regler_dette_famille((SELECT id FROM public.dettes_famille WHERE household_id = pg_temp.id('f9') AND reglee_le IS NULL),
                                   'virement recu de la famille');
RESET ROLE;
SELECT pg_temp.vrai(pg_temp.ouvert('f9') = 0, '5 : la direction solde la dette rouverte (virement)');
SELECT set_config('test.e9b', pg_temp.evt('evt_fc_18', 'charge.dispute.closed', 'pi_fc_9', 6500, 'du_fc_9', 'won'), true);
SELECT pg_temp.vrai(current_setting('test.e9b') = 'litige_gagne' AND pg_temp.ouvert('f9') = 0
  AND (SELECT count(*) = 1 FROM public.audit_logs a WHERE a.action = 'dette_famille_virement_a_rembourser'
         AND a.row_id = current_setting('test.c9')
         AND (a.payload ->> 'a_rembourser_mineur')::bigint = 1000),
  '5 : contestation gagnee sur une dette soldee par virement : entree de journal « dette_famille_virement_a_rembourser » (10 USD)');

-- ------------------------------------------------------------------
-- 4. Les droits
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(NOT has_function_privilege('authenticated', 'private.dette_famille_rouvrir_part(uuid, bigint, text, text)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'private.dette_famille_resolder_litige(uuid, text)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.fiche_eleve_direction(uuid)', 'EXECUTE'),
  '4 : les aides de dette restent privees ; la fiche reste a la direction');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d1'), 'guardian', pg_temp.id('f1'));
SELECT pg_temp.refus($q$SELECT public.fiche_eleve_direction(pg_temp.id('11'))$q$, '42501', '4 : un tuteur ne lit pas la fiche de la direction');
RESET ROLE;

SELECT pg_temp.vrai(coalesce(nullif(current_setting('test.n', true), ''), '0')::int >= 30,
  'au moins 30 controles ont passe');
\o
SELECT 'PAIEMENT-SUITE : scenarios verts' AS resultat;
ROLLBACK;
