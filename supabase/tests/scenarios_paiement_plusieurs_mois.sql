-- PAIEMENT-CORRECTIF (directeur, 28/11/2026 ; DECISIONS-ARBITREES A11) : une famille peut payer plusieurs mois ET sa
-- dette dans le meme paiement. Migration 20261210100000.
--   1. sans dette de famille : dette de facture + 1 a 12 mois, prix de 3, 6 et 12 mois ;
--   2. le plafond de remise (25 %) et les remises de rang restent justes (3e inscrit, 6 et 12 mois) ;
--   3. avec une dette de FAMILLE ouverte : payer ce qui est du n'ajoute rien ; payer d'avance ajoute la dette au meme
--      paiement ; la verification, le paiement et le webhook la soldent, sans la crediter a un profil ;
--   4. la dette change entre la verification et le paiement : rien ne part (« le montant a change ») ;
--   5. une dette nee pendant le paiement n'est pas soldee par lui ;
--   6. sans classe : la regle est conservee (rien sans creneau, un mois seulement avant le premier mois) ;
--   7. bourse : les mois payes d'avance s'arretent a la fin de la bourse ; acces offert : aucune offre.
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
    RAISE EXCEPTION 'PAIEMENT-PLUSIEURS-MOIS ROUGE : %', p_label;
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
    RAISE EXCEPTION 'PAIEMENT-PLUSIEURS-MOIS ROUGE : % (aucun refus)', p_label USING ERRCODE = 'XX999';
  EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE = 'XX999' THEN RAISE; END IF;
    IF SQLSTATE <> p_code THEN
      RAISE EXCEPTION 'PAIEMENT-PLUSIEURS-MOIS ROUGE : % (%, % au lieu de %)', p_label, SQLSTATE, SQLERRM, p_code;
    END IF;
  END;
  PERFORM pg_catalog.set_config('test.n',
    (coalesce(nullif(pg_catalog.current_setting('test.n', true), ''), '0')::int + 1)::text, true);
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.id(p text) RETURNS uuid LANGUAGE sql AS
  $$ SELECT ('fb000000-0000-4000-8000-0000000000' || p)::uuid $$;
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
  v_c := (public.recharge_payer((v_r ->> 'id')::uuid, ('fb000000-0000-4000-8000-000000' || p_cle)::uuid) ->> 'commandeId')::uuid;
  EXECUTE 'RESET ROLE';
  SELECT total_mineur INTO v_total FROM public.commandes_recharge WHERE id = v_c;
  EXECUTE 'SET LOCAL ROLE service_role';
  PERFORM public.recharge_attacher_session(v_c, pg_temp.id(p_titulaire), 'cs_' || p_pi,
    'https://checkout.stripe.com/c/cs_' || p_pi, 'test');
  IF public.recharge_evenement_stripe('evt_pay_' || p_pi, 'checkout.session.completed', 'test', v_c,
       'cs_' || p_pi, p_pi, 'paid', v_total, 'usd') <> 'credite' THEN
    RAISE EXCEPTION 'PAIEMENT-PLUSIEURS-MOIS ROUGE : paiement % non credite', p_pi;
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
  v_c := (public.recharge_payer(p_recap, ('fb000000-0000-4000-8000-000000' || p_cle)::uuid) ->> 'commandeId')::uuid;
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
    IF p_pi NOT IN ('pi_fb_71b', 'pi_fb_81') THEN RAISE; END IF;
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
GRANT EXECUTE ON FUNCTION pg_temp.recap(text, text, jsonb), pg_temp.commande(text, text, uuid, text),
  pg_temp.webhook(text, uuid, text), pg_temp.evt(text, text, text, bigint, text, text) TO authenticated, service_role;

-- ------------------------------------------------------------------
-- Fixtures
--   F1 : 11 (rang 1, doit son mois), 12 (rang 2), 13 (rang 3)         classe C1
--   F2 : 21 (a jour), 22 (doit son mois), dette de famille 15 USD     classe C2
--   F3 : 31 (creneau choisi, sans classe), 32 (ni classe ni creneau)
--   F4 : 41 (bourse 30 % sur 2 mois), 42 (acces offert)               classe C4
--   F5 : 51 (a jour), dette de famille 10 USD (change avant paiement) classe C5
--   F6 : 61 (a jour), dette de famille 10 USD (une autre nait pendant le paiement) classe C6
-- ------------------------------------------------------------------
INSERT INTO auth.users(id, email)
SELECT pg_temp.id(x), 'fb-' || x || '@test.invalid'
  FROM unnest(ARRAY['a1','b1','b2','b4','b5','b6','d1','d2','d3','d4','d5','d6',
                    '11','12','13','21','22','31','32','41','42','51','61']) AS x;
INSERT INTO public.households(id, timezone)
SELECT pg_temp.id(x), 'Europe/Paris' FROM unnest(ARRAY['f1','f2','f3','f4','f5','f6']) AS x;
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender, created_at)
SELECT pg_temp.id(x.id), x.mat, x.role::public.app_role,
       CASE WHEN x.foyer IS NULL THEN NULL ELSE pg_temp.id(x.foyer) END,
       x.prenom, 'FB', (CASE WHEN x.role = 'teacher' THEN 'provisional_active' ELSE 'active' END)::public.account_status,
       x.genre::public.gender, now() - make_interval(days => x.age)
  FROM (VALUES
   ('a1','FB-ADM-0001','admin',NULL,'Direction','female',100),
   ('b1','FB-ENS-0001','teacher',NULL,'Maryam','female',100),
   ('b2','FB-ENS-0002','teacher',NULL,'Hawa','female',100),
   ('b4','FB-ENS-0004','teacher',NULL,'Nadia','female',100),
   ('b5','FB-ENS-0005','teacher',NULL,'Safia','female',100),
   ('b6','FB-ENS-0006','teacher',NULL,'Salma','female',100),
   ('d1','FB-TUT-0001','guardian','f1','Amina','female',90),
   ('d2','FB-TUT-0002','guardian','f2','Awa','female',90),
   ('d3','FB-TUT-0003','guardian','f3','Fatou','female',90),
   ('d4','FB-TUT-0004','guardian','f4','Mariam','female',90),
   ('d5','FB-TUT-0005','guardian','f5','Hindou','female',90),
   ('d6','FB-TUT-0006','guardian','f6','Rokia','female',90),
   ('11','FB-ELV-0011','student','f1','Yasmine','female',50),
   ('12','FB-ELV-0012','student','f1','Bilal','male',40),
   ('13','FB-ELV-0013','student','f1','Nour','female',30),
   ('21','FB-ELV-0021','student','f2','Omar','male',50),
   ('22','FB-ELV-0022','student','f2','Issa','male',40),
   ('31','FB-ELV-0031','student','f3','Aicha','female',50),
   ('32','FB-ELV-0032','student','f3','Khadija','female',40),
   ('41','FB-ELV-0041','student','f4','Hamza','male',50),
   ('42','FB-ELV-0042','student','f4','Adam','male',40),
   ('51','FB-ELV-0051','student','f5','Ibrahim','male',50),
   ('61','FB-ELV-0061','student','f6','Sara','female',50)) AS x(id, mat, role, foyer, prenom, genre, age);
UPDATE public.households h SET primary_guardian_id = pg_temp.id('d' || right(h.id::text, 1))
 WHERE h.id IN (SELECT pg_temp.id('f' || n) FROM unnest(ARRAY['1','2','3','4','5','6']) n);
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode)
SELECT pg_temp.id(x), 'minor'::public.student_type, 'standard'::public.interface_mode
  FROM unnest(ARRAY['11','12','13','21','22','31','32','41','42','51','61']) AS x;

INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
 (pg_temp.id('c1'), pg_temp.id('b1'), 'enfant', 5, 'An-Nour FB', 1, 9, 'Europe/Paris'),
 (pg_temp.id('c2'), pg_temp.id('b2'), 'enfant', 5, 'Al-Fajr FB', 2, 9, 'Europe/Paris'),
 (pg_temp.id('c4'), pg_temp.id('b4'), 'enfant', 5, 'Al-Huda FB', 3, 9, 'Europe/Paris'),
 (pg_temp.id('c5'), pg_temp.id('b5'), 'enfant', 5, 'Ar-Rahma FB', 4, 9, 'Europe/Paris'),
 (pg_temp.id('c6'), pg_temp.id('b6'), 'enfant', 5, 'Az-Zahra FB', 5, 9, 'Europe/Paris');
INSERT INTO public.groupe_membres(groupe_id, student_id, joined_at)
SELECT pg_temp.id(x.g), pg_temp.id(x.e), pg_temp.mois() - interval '20 days'
  FROM (VALUES ('c1','11'),('c1','12'),('c1','13'),('c2','21'),('c2','22'),('c4','41'),('c4','42'),
               ('c5','51'),('c6','61')) AS x(g, e);
-- 31 a choisi son creneau, sans classe ; 32 n'a rien choisi.
INSERT INTO public.demandes_horaires_famille(eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales, source)
VALUES (pg_temp.id('31'), 'enfant', 'francais', 'Europe/Paris', ARRAY[1]::smallint[], ARRAY[10]::smallint[], 'personnalisee');
-- Bourse de 30 % sur le mois courant et les deux suivants ; acces offert pour 42.
INSERT INTO public.bourses_eleves(profile_id, pour_mille, mois_debut, mois_fin, motif, accordee_par, nature) VALUES
 (pg_temp.id('41'), 300, pg_temp.mois(), (pg_temp.mois() + interval '2 months')::date, 'Bourse FB', pg_temp.id('a1'), 'bourse'),
 (pg_temp.id('42'), 1000, pg_temp.mois(), (pg_temp.mois() + interval '5 months')::date, 'Acces offert FB',
  pg_temp.id('a1'), 'acces_offert');
-- Le mois courant : regle (facture a zero, financee) pour tous sauf 11 et 22, qui le doivent (55 USD a financer).
INSERT INTO public.factures_mensuelles(profile_id, household_id, mois, politique_version, devise, rang_familial,
                                       lignes, total_mineur, statut, financee_le)
SELECT pg_temp.id(x.e), pg_temp.id(x.f), pg_temp.mois(), (private.fac_politique_au(pg_temp.mois())).version, 'USD', 1,
       '[]'::jsonb, 0, 'financee', now()
  FROM (VALUES ('12','f1'),('13','f1'),('21','f2'),('41','f4'),('51','f5'),('61','f6')) AS x(e, f);
INSERT INTO public.factures_mensuelles(profile_id, household_id, mois, politique_version, devise, rang_familial,
                                       lignes, total_mineur)
SELECT pg_temp.id(x.e), pg_temp.id(x.f), pg_temp.mois(), (private.fac_politique_au(pg_temp.mois())).version, 'USD', 1,
       '[{"nature":"tarif","montant":{"mineur":5500,"devise":"USD"},"rang":null}]'::jsonb, 5500
  FROM (VALUES ('11','f1'),('22','f2')) AS x(e, f);
-- Les dettes de famille (frais de contestation perdue) : 15 USD pour F2, 10 USD pour F5 et F6.
INSERT INTO public.dettes_famille(household_id, montant_mineur, devise, motif) VALUES
 (pg_temp.id('f2'), 1500, 'USD', 'frais_contestation_perdue'),
 (pg_temp.id('f5'), 1000, 'USD', 'frais_contestation_perdue'),
 (pg_temp.id('f6'), 1000, 'USD', 'frais_contestation_perdue');

-- Familles de la revue (28/11/2026) : F7 deux commandes ouvertes, F8 reglement direct pendant la session,
-- F9 contestation, F10 dette nee apres le recapitulatif, F11 dette en euros, F12 dette sans classe ni mois d'avance.
INSERT INTO auth.users(id, email)
SELECT pg_temp.id(x), 'fb-' || x || '@test.invalid'
  FROM unnest(ARRAY['b7','b8','b9','ba','bb','d7','d8','d9','da','db','dc','71','81','91','a3','b3','c3']) AS x;
INSERT INTO public.households(id, timezone)
SELECT pg_temp.id(x), 'Europe/Paris' FROM unnest(ARRAY['f7','f8','f9','fa','fb','fc']) AS x;
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender, created_at)
SELECT pg_temp.id(x.id), x.mat, x.role::public.app_role,
       CASE WHEN x.foyer IS NULL THEN NULL ELSE pg_temp.id(x.foyer) END,
       x.prenom, 'FB', (CASE WHEN x.role = 'teacher' THEN 'provisional_active' ELSE 'active' END)::public.account_status,
       x.genre::public.gender, now() - make_interval(days => x.age)
  FROM (VALUES
   ('b7','FB-ENS-0007','teacher',NULL,'Zahra','female',100),
   ('b8','FB-ENS-0008','teacher',NULL,'Lina','female',100),
   ('b9','FB-ENS-0009','teacher',NULL,'Asma','female',100),
   ('ba','FB-ENS-0010','teacher',NULL,'Ines','female',100),
   ('bb','FB-ENS-0011','teacher',NULL,'Samia','female',100),
   ('d7','FB-TUT-0007','guardian','f7','Leila','female',90),
   ('d8','FB-TUT-0008','guardian','f8','Hadja','female',90),
   ('d9','FB-TUT-0009','guardian','f9','Binta','female',90),
   ('da','FB-TUT-0010','guardian','fa','Kadi','female',90),
   ('db','FB-TUT-0011','guardian','fb','Nana','female',90),
   ('dc','FB-TUT-0012','guardian','fc','Oumou','female',90),
   ('71','FB-ELV-0071','student','f7','Moussa','male',50),
   ('81','FB-ELV-0081','student','f8','Seydou','male',50),
   ('91','FB-ELV-0091','student','f9','Fanta','female',50),
   ('a3','FB-ELV-0103','student','fa','Aliou','male',50),
   ('b3','FB-ELV-0113','student','fb','Rama','female',50),
   ('c3','FB-ELV-0123','student','fc','Souleymane','male',50)) AS x(id, mat, role, foyer, prenom, genre, age);
UPDATE public.households h SET primary_guardian_id = pg_temp.id('d' || right(h.id::text, 1))
 WHERE h.id IN (SELECT pg_temp.id(n) FROM unnest(ARRAY['f7','f8','f9','fa','fb','fc']) n);
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode)
SELECT pg_temp.id(x), 'minor'::public.student_type, 'standard'::public.interface_mode
  FROM unnest(ARRAY['71','81','91','a3','b3','c3']) AS x;
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
 (pg_temp.id('c7'), pg_temp.id('b7'), 'enfant', 5, 'Al-Amal FB', 1, 11, 'Europe/Paris'),
 (pg_temp.id('c8'), pg_temp.id('b8'), 'enfant', 5, 'An-Najm FB', 2, 11, 'Europe/Paris'),
 (pg_temp.id('c9'), pg_temp.id('b9'), 'enfant', 5, 'As-Salam FB', 3, 11, 'Europe/Paris'),
 (pg_temp.id('ca'), pg_temp.id('ba'), 'enfant', 5, 'Al-Bayan FB', 4, 11, 'Europe/Paris'),
 (pg_temp.id('cb'), pg_temp.id('bb'), 'enfant', 5, 'Al-Fath FB', 5, 11, 'Europe/Paris');
INSERT INTO public.groupe_membres(groupe_id, student_id, joined_at)
SELECT pg_temp.id(x.g), pg_temp.id(x.e), pg_temp.mois() - interval '20 days'
  FROM (VALUES ('c7','71'),('c8','81'),('c9','91'),('ca','a3'),('cb','b3')) AS x(g, e);
INSERT INTO public.factures_mensuelles(profile_id, household_id, mois, politique_version, devise, rang_familial,
                                       lignes, total_mineur, statut, financee_le)
SELECT pg_temp.id(x.e), pg_temp.id(x.f), pg_temp.mois(), (private.fac_politique_au(pg_temp.mois())).version, 'USD', 1,
       '[]'::jsonb, 0, 'financee', now()
  FROM (VALUES ('71','f7'),('81','f8'),('91','f9'),('a3','fa'),('b3','fb')) AS x(e, f);
INSERT INTO public.dettes_famille(household_id, montant_mineur, devise, motif) VALUES
 (pg_temp.id('f7'), 1000, 'USD', 'frais_contestation_perdue'),
 (pg_temp.id('f8'), 1000, 'USD', 'frais_contestation_perdue'),
 (pg_temp.id('f9'), 1000, 'USD', 'frais_contestation_perdue'),
 (pg_temp.id('fb'), 1000, 'EUR', 'frais_contestation_perdue'),
 (pg_temp.id('fc'), 2000, 'USD', 'frais_contestation_perdue');

-- ------------------------------------------------------------------
-- 1. Sans dette de famille : la dette d'un mois, puis 1 a 12 mois d'avance, dans le meme paiement
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d1'), 'guardian', pg_temp.id('f1'));
-- H22 : 12 mois au plus en un paiement, ce qui est du compris : un mois du, puis 1 a 11 mois d'avance.
SELECT pg_temp.vrai(pg_temp.profil('11') ->> 'etat' = 'en_classe' AND pg_temp.nb_offres('11') = 12
  AND (SELECT bool_and((o ->> 'nbMois')::int = n - 1)
         FROM jsonb_array_elements(pg_temp.profil('11') -> 'options') WITH ORDINALITY t(o, n)),
  '1 : 11 doit son mois : douze offres, la dette seule (0) puis dette + 1 a 11 mois (H22 : 12 mois au plus)');
SELECT pg_temp.vrai((SELECT bool_and((o -> 'dette' ->> 'mineur')::bigint = 5500
                                      AND (o -> 'montant' ->> 'mineur')::bigint
                                          = 5500 + (o -> 'avance' ->> 'mineur')::bigint)
                       FROM jsonb_array_elements(pg_temp.profil('11') -> 'options') o),
  '1 : chaque offre = la dette (55 USD) + les mois d''avance : la dette est dans chaque montant');
SELECT pg_temp.vrai(pg_temp.avance('11', 1) = 5500 AND pg_temp.avance('11', 2) = 11000,
  '1 : 1 et 2 mois : prix plein, sans remise de prepaiement');
SELECT pg_temp.vrai(pg_temp.avance('11', 3) = 15700 AND pg_temp.avance('11', 6) = 31400
  AND pg_temp.avance('11', 11) = 57500 AND pg_temp.offre('11', 12) IS NULL,
  '1 : prepaiement 3 mois 157 USD (-5 %), 6 mois 314 USD (-5 %), 11 mois 575 USD (-5 %) ; pas de 12e mois avec une dette');
SELECT set_config('test.r1', public.recharge_verifier_montants(jsonb_build_array(pg_temp.choix('11', 11)))::text, true);
SELECT pg_temp.vrai((current_setting('test.r1')::jsonb #>> '{total,mineur}')::bigint = 5500 + 57500
  AND current_setting('test.r1')::jsonb -> 'detteFamille' = 'null'::jsonb
  AND (current_setting('test.r1')::jsonb #>> '{lignes,0,nbMois}')::int = 11,
  '1 : la verification accepte la dette + 11 mois (630,00 USD), sans dette de famille');
SELECT pg_temp.refus(format($q$SELECT public.recharge_verifier_montants(jsonb_build_array(jsonb_build_object(
  'profilId', %L, 'mineur', 5500 + 59400, 'devise', 'USD', 'nbMois', 12)))$q$, pg_temp.id('11')), '22023',
  '1 : la dette + 12 mois (13 mois en un paiement) est refusee (H22)');
RESET ROLE;

-- ------------------------------------------------------------------
-- 2. Remises de rang et plafond : inchanges
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d1'), 'guardian', pg_temp.id('f1'));
SELECT pg_temp.vrai(pg_temp.avance('13', 6) = 26400 AND pg_temp.avance('13', 12) = 49500,
  '2 : 3e inscrit : 6 mois 264 USD (15 % + 5 %), 12 mois 495 USD (15 % + 10 % = le plafond de 25 %)');
SELECT pg_temp.vrai(pg_temp.avance('12', 1) = 5060 AND pg_temp.avance('12', 3) = 14400,
  '2 : 2e inscrit : 1 mois 50,60 USD (8 %), 3 mois 144 USD (8 % + 5 %, arrondi au dollar)');
RESET ROLE;

-- ------------------------------------------------------------------
-- 3. Une dette de FAMILLE ouverte (F2, 15 USD) : on peut payer plusieurs mois, la dette comprise
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d2'), 'guardian', pg_temp.id('f2'));
SELECT pg_temp.vrai(pg_temp.nb_offres('21') = 12 AND pg_temp.nb_offres('22') = 12
  AND pg_temp.avance('21', 12) = 59400,
  '3 : les offres de F2 ne changent pas avec la dette de famille (12 pour 21, 12 pour 22 qui doit un mois) ; 12 mois 594 USD (-10 %)');
-- Payer ce qui est du : la dette de famille n'est pas ajoutee.
SELECT set_config('test.r3a', public.recharge_verifier_montants(jsonb_build_array(pg_temp.choix('22', 0)))::text, true);
SELECT pg_temp.vrai((current_setting('test.r3a')::jsonb #>> '{total,mineur}')::bigint = 5500
  AND current_setting('test.r3a')::jsonb -> 'detteFamille' = 'null'::jsonb,
  '3 : payer seulement le mois du : 55 USD, la dette de famille n''est pas ajoutee (rien n''est change)');
-- Payer 3 mois d'avance : la dette de famille s'ajoute au meme paiement.
SELECT set_config('test.r3b', public.recharge_verifier_montants(jsonb_build_array(pg_temp.choix('21', 3)))::text, true);
SELECT pg_temp.vrai((current_setting('test.r3b')::jsonb #>> '{total,mineur}')::bigint = 15700 + 1500
  AND (current_setting('test.r3b')::jsonb #>> '{detteFamille,mineur}')::bigint = 1500,
  '3 : 3 mois d''avance + la dette de famille : 172 USD (157 + 15), la dette est une ligne a part');
-- Les deux ensemble : le mois du de 22 et 6 mois de 21.
SELECT set_config('test.r3c', public.recharge_verifier_montants(jsonb_build_array(
  pg_temp.choix('21', 6), pg_temp.choix('22', 0)))::text, true);
SELECT pg_temp.vrai((current_setting('test.r3c')::jsonb #>> '{total,mineur}')::bigint = 31400 + 5500 + 1500
  AND (current_setting('test.r3c')::jsonb #>> '{detteFamille,mineur}')::bigint = 1500,
  '3 : la dette de famille n''est comptee qu''une fois, meme avec deux profils');
RESET ROLE;
SELECT pg_temp.vrai((SELECT dette_famille_mineur = 0 FROM public.recharges_recapitulatifs
                      WHERE id = (current_setting('test.r3a')::jsonb ->> 'id')::uuid)
  AND (SELECT dette_famille_mineur = 1500 AND total_mineur = 17200 FROM public.recharges_recapitulatifs
        WHERE id = (current_setting('test.r3b')::jsonb ->> 'id')::uuid),
  '3 : le recapitulatif enregistre la dette de famille (0 pour le mois du, 15 USD pour l''avance)');
-- Hors du circuit du serveur, le blocage reste : un prepaiement forge sans la dette est refuse.
INSERT INTO public.recharges_recapitulatifs(id, titulaire, household_id, devise, total_mineur, expire_le)
VALUES (pg_temp.id('81'), pg_temp.id('d2'), pg_temp.id('f2'), 'USD', 3001, now() + interval '1 hour');
SELECT pg_temp.refus($q$INSERT INTO public.recharges_recap_lignes(recapitulatif_id, rang, profile_id, montant_mineur)
  VALUES (pg_temp.id('81'), 1, pg_temp.id('21'), 3001)$q$, 'P0001',
  '3 : un recapitulatif qui ne solde pas la dette de famille reste bloque au-dela du du');
-- Le paiement complet : 21 paie 3 mois, la dette de famille est soldee, aucun profil ne la recoit.
SELECT set_config('test.c3', pg_temp.payer('d2', 'f2', jsonb_build_array(pg_temp.choix('21', 3)), '00b021', 'pi_fb_21')::text, true);
SELECT pg_temp.vrai((SELECT total_mineur = 17200 AND dette_famille_mineur = 1500 AND etat = 'completed'
                       FROM public.commandes_recharge WHERE id = current_setting('test.c3')::uuid),
  '3 : la commande de 172 USD porte la dette de famille de 15 USD et est creditee');
SELECT pg_temp.vrai(private.dette_famille_ouverte(pg_temp.id('f2')) = 0
  AND (SELECT reglee_par = pg_temp.id('d2') AND regle_motif LIKE 'payee_en_ligne RWY-%' AND reglee_le IS NOT NULL
         FROM public.dettes_famille WHERE household_id = pg_temp.id('f2')),
  '3 : la dette de famille est soldee par le paiement, avec l''auteur et la commande en motif');
SELECT pg_temp.vrai((SELECT sum(w.amount_minor) FROM public.wallet_entries w
                      WHERE w.reference_id = current_setting('test.c3')::uuid AND w.reference_type = 'credit') = 15700
  AND (SELECT e.total_mineur = 15700 AND e.nb_mois = 3 FROM public.engagements_prepaiement e
        WHERE e.commande_id = current_setting('test.c3')::uuid),
  '3 : les credits des profils valent 157 USD seulement (la dette n''est creditee a personne) ; l''engagement de 3 mois ne porte que l''avance');
SELECT pg_temp.vrai((SELECT count(*) = 1 FROM public.audit_logs a
                      WHERE a.action = 'dette_famille_reglee' AND a.row_id = current_setting('test.c3')),
  '3 : le reglement de la dette est trace');
-- La dette etant soldee, la famille n'est plus bloquee : un prepaiement ordinaire passe, sans dette ajoutee.
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d2'), 'guardian', pg_temp.id('f2'));
SELECT set_config('test.r3d', public.recharge_verifier_montants(jsonb_build_array(pg_temp.choix('21', 1)))::text, true);
SELECT pg_temp.vrai((current_setting('test.r3d')::jsonb #>> '{total,mineur}')::bigint = pg_temp.avance('21', 1)
  AND current_setting('test.r3d')::jsonb -> 'detteFamille' = 'null'::jsonb,
  '3 : dette soldee : plus rien n''est ajoute, plus rien n''est bloque');
RESET ROLE;

-- ------------------------------------------------------------------
-- 4. La dette de famille change entre la verification et le paiement : rien ne part
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d5'), 'guardian', pg_temp.id('f5'));
SELECT set_config('test.r4', public.recharge_verifier_montants(jsonb_build_array(pg_temp.choix('51', 2)))::text, true);
SELECT pg_temp.vrai((current_setting('test.r4')::jsonb #>> '{detteFamille,mineur}')::bigint = 1000,
  '4 : 2 mois d''avance pour 51 : la dette de famille de 10 USD est dans le recapitulatif');
RESET ROLE;
INSERT INTO public.dettes_famille(household_id, montant_mineur, devise, motif)
VALUES (pg_temp.id('f5'), 700, 'USD', 'frais_contestation_perdue');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d5'), 'guardian', pg_temp.id('f5'));
SELECT pg_temp.refus(format($q$SELECT public.recharge_payer(%L::uuid, gen_random_uuid())$q$,
  current_setting('test.r4')::jsonb ->> 'id'), '22023',
  '4 : une dette de famille de plus entre-temps : « le montant a change », aucune commande');
RESET ROLE;
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.commandes_recharge WHERE household_id = pg_temp.id('f5')),
  '4 : aucune commande n''a ete creee');

-- ------------------------------------------------------------------
-- 5. Une dette nee pendant le paiement n'est pas soldee par lui
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d6'), 'guardian', pg_temp.id('f6'));
SELECT set_config('test.r5', public.recharge_verifier_montants(jsonb_build_array(pg_temp.choix('61', 3)))::text, true);
SELECT set_config('test.c5', (public.recharge_payer((current_setting('test.r5')::jsonb ->> 'id')::uuid,
  'fb000000-0000-4000-8000-000000000b61'::uuid) ->> 'commandeId'), true);
RESET ROLE;
SELECT pg_temp.vrai((SELECT total_mineur = 15700 + 1000 AND dette_famille_mineur = 1000
                       FROM public.commandes_recharge WHERE id = current_setting('test.c5')::uuid),
  '5 : la commande de 61 : 3 mois (157 USD) + dette de famille (10 USD)');
INSERT INTO public.dettes_famille(household_id, montant_mineur, devise, motif, cree_le)
VALUES (pg_temp.id('f6'), 600, 'USD', 'frais_contestation_perdue', clock_timestamp() + interval '1 second');
SET LOCAL ROLE service_role;
SELECT public.recharge_attacher_session(current_setting('test.c5')::uuid, pg_temp.id('d6'), 'cs_pi_fb_61',
  'https://checkout.stripe.com/c/cs_pi_fb_61', 'test');
SELECT pg_temp.vrai(public.recharge_evenement_stripe('evt_pay_fb_61', 'checkout.session.completed', 'test',
  current_setting('test.c5')::uuid, 'cs_pi_fb_61', 'pi_fb_61', 'paid', 16700, 'usd') = 'credite',
  '5 : paiement de 167 USD credite');
RESET ROLE;
SELECT pg_temp.vrai((SELECT count(*) FILTER (WHERE reglee_le IS NOT NULL AND montant_mineur = 1000) = 1
                         AND count(*) FILTER (WHERE reglee_le IS NULL AND montant_mineur = 600) = 1
                       FROM public.dettes_famille WHERE household_id = pg_temp.id('f6')),
  '5 : la dette de 10 USD est soldee, celle de 6 USD nee pendant le paiement reste ouverte');

-- ------------------------------------------------------------------
-- 6. Sans classe : la regle est conservee, et dite
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d3'), 'guardian', pg_temp.id('f3'));
SELECT pg_temp.vrai(pg_temp.profil('32') ->> 'etat' = 'aucun_creneau' AND pg_temp.nb_offres('32') = 0,
  '6 : ni classe ni creneau (32) : etat « aucun_creneau », aucune offre (l''ecran dit : choisissez un creneau)');
SELECT pg_temp.vrai(pg_temp.profil('31') ->> 'etat' = 'avant_premier_mois' AND pg_temp.nb_offres('31') = 1
  AND (pg_temp.offre('31', 1) ->> 'formule') = 'mois',
  '6 : creneau choisi, sans classe (31) : etat « avant_premier_mois », un mois seulement (l''ecran dit : un mois avant le debut des cours)');
SELECT pg_temp.refus($q$SELECT public.recharge_verifier_montants(jsonb_build_array(jsonb_build_object(
  'profilId', pg_temp.id('31'), 'mineur', 11000, 'devise', 'USD', 'nbMois', 2)))$q$, '22023',
  '6 : deux mois sans classe : « montant non propose »');
SELECT pg_temp.refus($q$SELECT public.recharge_verifier_montants(jsonb_build_array(jsonb_build_object(
  'profilId', pg_temp.id('32'), 'mineur', 5500, 'devise', 'USD', 'nbMois', 1)))$q$, '22023',
  '6 : rien sans creneau : « montant non propose »');
RESET ROLE;

-- ------------------------------------------------------------------
-- 7. Bourse : les mois d'avance s'arretent a la fin de la bourse ; acces offert : aucune offre
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d4'), 'guardian', pg_temp.id('f4'));
SELECT pg_temp.vrai(pg_temp.nb_offres('41') = 2 AND pg_temp.avance('41', 1) = 3850 AND pg_temp.avance('41', 2) = 7700
  AND pg_temp.offre('41', 3) IS NULL,
  '7 : bourse de 30 % sur 2 mois a venir : 1 mois 38,50 USD, 2 mois 77 USD, jamais plus que la bourse (non cumulable avec le prepaiement)');
SELECT pg_temp.vrai(pg_temp.nb_offres('42') = 0,
  '7 : acces offert : aucun montant a payer, aucune offre');
-- Le serveur dit pourquoi (champ `limite`), sans changer aucun montant.
SELECT pg_temp.vrai(pg_temp.profil('41') -> 'limite' ->> 'code' = 'bourse_fin'
  AND (pg_temp.profil('41') -> 'limite' ->> 'maxMois')::int = 2
  AND (pg_temp.profil('41') -> 'limite' ->> 'jusquA')::date = (pg_temp.mois() + interval '2 months')::date,
  '7 : bourse : la limite dit « bourse_fin », 2 mois au plus, jusqu''au dernier mois de la bourse');
SELECT pg_temp.vrai(pg_temp.profil('42') -> 'limite' ->> 'code' = 'acces_offert'
  AND (pg_temp.profil('42') -> 'limite' ->> 'jusquA')::date = (pg_temp.mois() + interval '5 months')::date
  AND (pg_temp.profil('42') -> 'limite' ->> 'maxMois')::int = 0,
  '7 : acces offert : la limite dit « acces_offert » avec le dernier mois offert');
RESET ROLE;
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d1'), 'guardian', pg_temp.id('f1'));
SELECT pg_temp.vrai(pg_temp.profil('11') -> 'limite' = 'null'::jsonb
  AND pg_temp.profil('12') -> 'limite' = 'null'::jsonb,
  '7 : sans bourse, aucune limite : douze mois proposes, rien a dire');
RESET ROLE;

-- ------------------------------------------------------------------
-- 8. Revue Fable (28/11/2026) : la dette n'est jamais encaissee deux fois, jamais perdue, jamais soldee sans etre payee
-- ------------------------------------------------------------------
-- 8.1 Deux commandes ouvertes portent la meme dette : la seconde paie un TROP-PERCU, enregistre, jamais credite.
SELECT set_config('test.r71a', pg_temp.recap('d7', 'f7', jsonb_build_array(
  jsonb_build_object('profilId', pg_temp.id('71'), 'mineur', 15700, 'devise', 'USD', 'nbMois', 3)))::text, true);
SELECT set_config('test.r71b', pg_temp.recap('d7', 'f7', jsonb_build_array(
  jsonb_build_object('profilId', pg_temp.id('71'), 'mineur', 15700, 'devise', 'USD', 'nbMois', 3)))::text, true);
SELECT set_config('test.c71a', pg_temp.commande('d7', 'f7', current_setting('test.r71a')::uuid, '00c071')::text, true);
SELECT set_config('test.c71b', pg_temp.commande('d7', 'f7', current_setting('test.r71b')::uuid, '00c072')::text, true);
SELECT pg_temp.vrai((SELECT bool_and(dette_famille_mineur = 1000 AND total_mineur = 16700 AND cardinality(dettes_famille_ids) = 1)
                       FROM public.commandes_recharge WHERE household_id = pg_temp.id('f7')),
  '8.1 : deux commandes ouvertes portent chacune la dette de 10 USD, figee par identifiant');
SELECT pg_temp.vrai(pg_temp.webhook('d7', current_setting('test.c71a')::uuid, 'pi_fb_71a') = 'credite'
  AND pg_temp.webhook('d7', current_setting('test.c71b')::uuid, 'pi_fb_71b') = 'credite',
  '8.1 : les deux paiements sont credites');
SELECT pg_temp.vrai((SELECT dette_famille_trop_percu_mineur FROM public.commandes_recharge WHERE id = current_setting('test.c71a')::uuid) = 0
  AND (SELECT dette_famille_trop_percu_mineur FROM public.commandes_recharge WHERE id = current_setting('test.c71b')::uuid) = 1000
  AND private.dette_famille_ouverte(pg_temp.id('f7')) = 0
  AND (SELECT count(*) FROM public.audit_logs a WHERE a.action = 'dette_famille_trop_percu'
         AND a.row_id = current_setting('test.c71b')) = 1,
  '8.1 : la dette n''est soldee qu''une fois ; la seconde commande porte 10 USD de trop-percu a rendre, au journal');
SELECT pg_temp.vrai((SELECT sum(w.amount_minor) FROM public.wallet_entries w
                      WHERE w.reference_id = current_setting('test.c71b')::uuid AND w.reference_type = 'credit') = 15700,
  '8.1 : le trop-percu n''est credite a aucun profil : les credits valent 157 USD');

-- 8.2 La direction regle la dette pendant la session Stripe : le paiement est un trop-percu, pas une dette soldee deux fois.
SELECT set_config('test.r81', pg_temp.recap('d8', 'f8', jsonb_build_array(
  jsonb_build_object('profilId', pg_temp.id('81'), 'mineur', 5500, 'devise', 'USD', 'nbMois', 1)))::text, true);
SELECT set_config('test.c81', pg_temp.commande('d8', 'f8', current_setting('test.r81')::uuid, '00c081')::text, true);
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('a1'), 'admin', NULL);
SELECT public.regler_dette_famille((SELECT id FROM public.dettes_famille WHERE household_id = pg_temp.id('f8')),
  'Virement recu pendant la session');
RESET ROLE;
SELECT set_config('test.w81', pg_temp.webhook('d8', current_setting('test.c81')::uuid, 'pi_fb_81'), true);
SELECT pg_temp.vrai(current_setting('test.w81') = 'credite'
  AND (SELECT dette_famille_trop_percu_mineur FROM public.commandes_recharge WHERE id = current_setting('test.c81')::uuid) = 1000
  AND (SELECT regle_motif = 'Virement recu pendant la session' FROM public.dettes_famille WHERE household_id = pg_temp.id('f8')),
  '8.2 : reglee par la direction pendant la session : 10 USD de trop-percu enregistres, le motif de la direction reste');

-- 8.3 Remboursement ou contestation d'un paiement qui contenait une dette : la dette est rouverte (et re-soldee si la
-- contestation est gagnee).
SELECT pg_temp.vrai(private.dette_famille_ouverte(pg_temp.id('f2')) = 0
  AND (SELECT count(*) FROM public.dettes_famille WHERE household_id = pg_temp.id('f2') AND reglee_par_commande = current_setting('test.c3')::uuid) = 1,
  '8.3 : la dette de F2 est soldee par la commande c3 (liee a elle)');
SELECT set_config('test.e1', pg_temp.evt('evt_fb_rf1', 'charge.refunded', 'pi_fb_21', 5000, NULL, NULL), true);
SELECT pg_temp.vrai(current_setting('test.e1') IN ('rembourse', 'rembourse_plafonne')
  AND private.dette_famille_ouverte(pg_temp.id('f2')) = 0,
  '8.3 : un remboursement partiel qui reste dans les allocations (50 USD) ne rouvre pas la dette');
SELECT set_config('test.e2', pg_temp.evt('evt_fb_rf2', 'charge.refunded', 'pi_fb_21', 17200, NULL, NULL), true);
SELECT pg_temp.vrai(current_setting('test.e2') IN ('rembourse', 'rembourse_plafonne')
  AND private.dette_famille_ouverte(pg_temp.id('f2')) = 1500
  AND (SELECT count(*) FROM public.audit_logs a WHERE a.action = 'dette_famille_rouverte'
         AND a.row_id = current_setting('test.c3')) = 1,
  '8.3 : le remboursement complet (172 USD, plus que les allocations) rouvre la dette de 15 USD, au journal');
SELECT set_config('test.c91', pg_temp.payer('d9', 'f9', jsonb_build_array(
  jsonb_build_object('profilId', pg_temp.id('91'), 'mineur', 5500, 'devise', 'USD', 'nbMois', 1)), '00c091', 'pi_fb_91')::text, true);
SELECT pg_temp.vrai(private.dette_famille_ouverte(pg_temp.id('f9')) = 0, '8.3 : F9 a payé sa dette avec la commande');
SELECT set_config('test.e3', pg_temp.evt('evt_fb_dp1', 'charge.dispute.created', 'pi_fb_91', 6500, 'du_fb_91', 'needs_response'), true);
SELECT pg_temp.vrai(current_setting('test.e3') = 'litige_ouvert'
  AND private.dette_famille_ouverte(pg_temp.id('f9')) = 1000,
  '8.3 : une contestation de 65 USD (plus que les allocations) rouvre la dette de 10 USD');
SELECT set_config('test.e4', pg_temp.evt('evt_fb_dp2', 'charge.dispute.closed', 'pi_fb_91', 6500, 'du_fb_91', 'won'), true);
SELECT pg_temp.vrai(current_setting('test.e4') = 'litige_gagne'
  AND private.dette_famille_ouverte(pg_temp.id('f9')) = 0,
  '8.3 : la contestation gagnee solde de nouveau la dette');

-- 8.4 Une dette nee apres le recapitulatif : meme sans dette au recapitulatif, un prepaiement est refuse.
SELECT set_config('test.r10', pg_temp.recap('da', 'fa', jsonb_build_array(
  jsonb_build_object('profilId', pg_temp.id('a3'), 'mineur', 5500, 'devise', 'USD', 'nbMois', 1)))::text, true);
SELECT pg_temp.vrai((SELECT dette_famille_mineur = 0 AND cardinality(dettes_famille_ids) = 0 FROM public.recharges_recapitulatifs
                      WHERE id = current_setting('test.r10')::uuid),
  '8.4 : le recapitulatif de F10 est sans dette de famille (il n''en existe pas encore)');
INSERT INTO public.dettes_famille(household_id, montant_mineur, devise, motif)
VALUES (pg_temp.id('fa'), 900, 'USD', 'frais_contestation_perdue');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('da'), 'guardian', pg_temp.id('fa'));
SELECT pg_temp.refus(format($q$SELECT public.recharge_payer(%L::uuid, gen_random_uuid())$q$, current_setting('test.r10')), '22023',
  '8.4 : une dette nee apres le recapitulatif bloque le paiement d''avance (le montant a change)');
RESET ROLE;
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.commandes_recharge WHERE household_id = pg_temp.id('fa')),
  '8.4 : aucune commande n''a ete creee');

-- 8.6 Devises : une dette en euros ne se melange pas a un paiement en dollars.
SELECT pg_temp.qui(pg_temp.id('db'), 'guardian', pg_temp.id('fb'));
SET LOCAL ROLE authenticated;
SELECT pg_temp.refus(format($q$SELECT public.recharge_verifier_montants(jsonb_build_array(jsonb_build_object(
  'profilId', %L, 'mineur', 5500, 'devise', 'USD', 'nbMois', 1)))$q$, pg_temp.id('b3')), 'P0001',
  '8.6 : une dette de famille en euros avec un prepaiement en dollars : refus (le blocage de la dette), rien n''est additionne');
RESET ROLE;

-- 8.9 Regler les frais dus sans mois d'avance (famille sans classe ni creneau).
SELECT set_config('test.r12', pg_temp.recap('dc', 'fc', jsonb_build_array(
  jsonb_build_object('detteFamille', true, 'devise', 'USD')))::text, true);
SELECT pg_temp.vrai((SELECT total_mineur = 2000 AND dette_famille_mineur = 2000 FROM public.recharges_recapitulatifs
                      WHERE id = current_setting('test.r12')::uuid)
  AND NOT EXISTS (SELECT 1 FROM public.recharges_recap_lignes WHERE recapitulatif_id = current_setting('test.r12')::uuid),
  '8.9 : « regler les frais dus » : un recapitulatif de 20 USD, sans aucune ligne de mois');
SELECT set_config('test.c12', pg_temp.commande('dc', 'fc', current_setting('test.r12')::uuid, '00c0c3')::text, true);
SELECT set_config('test.w12', pg_temp.webhook('dc', current_setting('test.c12')::uuid, 'pi_fb_c3'), true);
SELECT pg_temp.vrai(current_setting('test.w12') = 'credite'
  AND private.dette_famille_ouverte(pg_temp.id('fc')) = 0
  AND NOT EXISTS (SELECT 1 FROM public.commandes_recharge_allocations WHERE commande_id = current_setting('test.c12')::uuid)
  AND (SELECT dette_famille_trop_percu_mineur = 0 AND total_mineur = 2000 FROM public.commandes_recharge
        WHERE id = current_setting('test.c12')::uuid),
  '8.9 : payee en ligne : la dette est soldee, aucun profil credite, aucun trop-percu');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d3'), 'guardian', pg_temp.id('f3'));
SELECT pg_temp.refus($q$SELECT public.recharge_verifier_montants(jsonb_build_array(jsonb_build_object('detteFamille', true, 'devise', 'USD')))$q$,
  '22023', '8.9 : sans dette de famille, « regler les frais dus » est refuse');
SELECT pg_temp.qui(pg_temp.id('d9'), 'guardian', pg_temp.id('f9'));
SELECT pg_temp.refus(format($q$SELECT public.recharge_verifier_montants(jsonb_build_array(jsonb_build_object('detteFamille', true, 'devise', 'USD'),
  jsonb_build_object('profilId', %L, 'mineur', 5500, 'devise', 'USD', 'nbMois', 1)))$q$, pg_temp.id('91')),
  '22023', '8.9 : « regler les frais dus » ne se melange pas a d''autres lignes');
RESET ROLE;

SELECT pg_temp.vrai(coalesce(nullif(current_setting('test.n', true), ''), '0')::int >= 52,
  'au moins 52 controles ont passe (53 avec celui-ci)');
\o
SELECT 'PAIEMENT-PLUSIEURS-MOIS : scenarios verts' AS resultat;
ROLLBACK;
