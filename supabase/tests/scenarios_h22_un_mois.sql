-- H22 (directeur, 18/12/2026) : un mois a la fois par defaut, plusieurs mois si la direction l'ouvre ; une facture
-- couverte par un acces offert, une bourse ou un prix special accorde apres son emission n'est plus reclamee.
-- Migration 20261220200000_h22_un_mois.sql.
--   1. le reglage `paiement.mois_max` : 1 a l'installation, entier de 1 a 12, rien d'autre ;
--   2. N = 1, les trois etats de la video : un profil qui doit paie ce qu'il doit et rien de plus ; un profil a jour
--      paie un mois ; avant le premier mois, un mois ; aucune ligne « pas de remise en dessous de 3 mois » ;
--   3. ce qui est du (un mois au prorata compte pour un) se paie toujours en entier, meme au-dela de N ;
--   4. N = 3 : 1 a 3 mois, la remise de 5 % sur 3 mois ; N = 12 : comme avant (1 a 12 mois, 10 % sur 12) ;
--   5. un ancien ecran qui envoie 12 mois avec N = 1 est refuse a la verification et au paiement ;
--   6. les tarifs publics ne disent une remise de paiement d'avance que si elle peut s'appliquer ;
--   7. le paiement de ce qui est du, puis un mois : de bout en bout ;
--   8. les deux factures de la production reproduites (acces offert accorde apres la facture de novembre) et
--      corrigees par la fonction de la migration : plus rien de du, ni relance, ni « reste a payer », ni effet sur la
--      paie de l'enseignant ou le portefeuille ;
--   9. le geste de la direction (accorder un acces offert, un prix special) recalcule la facture couverte ; jamais une
--      facture qui monte.
-- Les mois sont relatifs a l'horloge de la base. A rejouer sur une base NEUVE : fixtures inserees puis annulees.
\o /dev/null
BEGIN;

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
    RAISE EXCEPTION 'H22-UN-MOIS ROUGE : %', p_label;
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
    RAISE EXCEPTION 'H22-UN-MOIS ROUGE : % (aucun refus)', p_label USING ERRCODE = 'XX999';
  EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE = 'XX999' THEN RAISE; END IF;
    IF SQLSTATE <> p_code THEN
      RAISE EXCEPTION 'H22-UN-MOIS ROUGE : % (%, % au lieu de %)', p_label, SQLSTATE, SQLERRM, p_code;
    END IF;
  END;
  PERFORM pg_catalog.set_config('test.n',
    (coalesce(nullif(pg_catalog.current_setting('test.n', true), ''), '0')::int + 1)::text, true);
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.id(p text) RETURNS uuid LANGUAGE sql AS
  $$ SELECT ('c2200000-0000-4000-8000-0000000000' || p)::uuid $$;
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
CREATE FUNCTION pg_temp.nb_mois(p_profil text) RETURNS int[] LANGUAGE sql AS
  $$ SELECT coalesce(array_agg((o ->> 'nbMois')::int ORDER BY (o ->> 'nbMois')::int), '{}')
       FROM jsonb_array_elements(pg_temp.profil(p_profil) -> 'options') o $$;
-- Les remises de paiement d'avance « non appliquees » que les offres d'un profil expliquent.
CREATE FUNCTION pg_temp.promesses(p_profil text) RETURNS int LANGUAGE sql AS
  $$ SELECT count(*)::int FROM jsonb_array_elements(pg_temp.profil(p_profil) -> 'options') o,
            jsonb_array_elements(o -> 'nonAppliquees') n WHERE n ->> 'type' = 'remise_prepaiement' $$;
CREATE FUNCTION pg_temp.choix(p_profil text, p_nb int) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT jsonb_build_object('profilId', pg_temp.id(p_profil), 'mineur', pg_temp.montant(p_profil, p_nb),
                               'devise', 'USD', 'nbMois', p_nb) $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text, uuid), pg_temp.vrai(boolean, text), pg_temp.refus(text, text, text),
  pg_temp.id(text), pg_temp.mois(), pg_temp.profil(text), pg_temp.offre(text, int), pg_temp.montant(text, int),
  pg_temp.avance(text, int), pg_temp.nb_mois(text), pg_temp.promesses(text), pg_temp.choix(text, int)
  TO authenticated, anon;

-- Le reglage de la direction (ecrit comme la page des reglages : une mise a jour de app_config).
CREATE FUNCTION pg_temp.mois_max(p_n int) RETURNS void LANGUAGE sql AS
  $$ UPDATE public.app_config SET value = to_jsonb(p_n) WHERE key = 'paiement.mois_max' $$;

-- Paiement complet : verification, commande, session notee, webhook signe. Rend la commande.
CREATE FUNCTION pg_temp.payer(p_titulaire text, p_foyer text, p_lignes jsonb, p_cle text, p_pi text)
RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE
  v_r jsonb; v_c uuid; v_total bigint;
BEGIN
  PERFORM pg_temp.qui(pg_temp.id(p_titulaire), 'guardian', pg_temp.id(p_foyer));
  EXECUTE 'SET LOCAL ROLE authenticated';
  v_r := public.recharge_verifier_montants(p_lignes);
  v_c := (public.recharge_payer((v_r ->> 'id')::uuid, ('c2200000-0000-4000-8000-000000' || p_cle)::uuid) ->> 'commandeId')::uuid;
  EXECUTE 'RESET ROLE';
  SELECT total_mineur INTO v_total FROM public.commandes_recharge WHERE id = v_c;
  EXECUTE 'SET LOCAL ROLE service_role';
  PERFORM public.recharge_attacher_session(v_c, pg_temp.id(p_titulaire), 'cs_' || p_pi,
    'https://checkout.stripe.com/c/cs_' || p_pi, 'test');
  IF public.recharge_evenement_stripe('evt_pay_' || p_pi, 'checkout.session.completed', 'test', v_c,
       'cs_' || p_pi, p_pi, 'paid', v_total, 'usd') <> 'credite' THEN
    RAISE EXCEPTION 'H22-UN-MOIS ROUGE : paiement % non credite', p_pi;
  END IF;
  EXECUTE 'RESET ROLE';
  RETURN v_c;
END $$;
GRANT EXECUTE ON FUNCTION pg_temp.payer(text, text, jsonb, text, text) TO authenticated, service_role;

-- ------------------------------------------------------------------
-- Fixtures
--   F1 (la video) : 11 doit son mois (rang 1), 12 a jour (rang 2), 13 creneau choisi sans classe   classe C1
--   F2 : 21 a jour (rang 1), 22 doit deux mois (le precedent au prorata et le courant)            classe C2
--   F4 : le tuteur est lui-meme eleve adulte (65 USD) ; F5 : un eleve adulte (65 USD)              classe C4
--        acces offert accorde APRES la facture du mois, comme en production le 18/12
--   F6 : 61 (rang 1), 62 (rang 2), 63 (rang 3), factures du mois emises puis remises accordees    classe C6
-- ------------------------------------------------------------------
INSERT INTO auth.users(id, email)
SELECT pg_temp.id(x), 'h22-' || x || '@test.invalid'
  FROM unnest(ARRAY['a1','b1','b2','b4','b6','d1','d2','d4','d5','d6',
                    '11','12','13','21','22','51','61','62','63']) AS x;
INSERT INTO public.households(id, timezone)
SELECT pg_temp.id(x), 'Europe/Paris' FROM unnest(ARRAY['f1','f2','f4','f5','f6']) AS x;
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender, created_at)
SELECT pg_temp.id(x.id), x.mat, x.role::public.app_role,
       CASE WHEN x.foyer IS NULL THEN NULL ELSE pg_temp.id(x.foyer) END,
       x.prenom, 'H22', (CASE WHEN x.role = 'teacher' THEN 'provisional_active' ELSE 'active' END)::public.account_status,
       x.genre::public.gender, now() - make_interval(days => x.age)
  FROM (VALUES
   ('a1','H22-ADM-0001','admin',NULL,'Direction','female',100),
   ('b1','H22-ENS-0001','teacher',NULL,'Maryam','female',100),
   ('b2','H22-ENS-0002','teacher',NULL,'Hawa','female',100),
   ('b4','H22-ENS-0004','teacher',NULL,'Nadia','female',100),
   ('b6','H22-ENS-0006','teacher',NULL,'Salma','female',100),
   ('d1','H22-TUT-0001','guardian','f1','Amina','female',90),
   ('d2','H22-TUT-0002','guardian','f2','Awa','female',90),
   ('d4','H22-TUT-0004','guardian','f4','Mariam','female',90),
   ('d5','H22-TUT-0005','guardian','f5','Hindou','female',90),
   ('d6','H22-TUT-0006','guardian','f6','Rokia','female',90),
   ('11','H22-ELV-0011','student','f1','Yasmine','female',50),
   ('12','H22-ELV-0012','student','f1','Bilal','male',40),
   ('13','H22-ELV-0013','student','f1','Nour','female',30),
   ('21','H22-ELV-0021','student','f2','Omar','male',50),
   ('22','H22-ELV-0022','student','f2','Issa','male',40),
   ('51','H22-ELV-0051','student','f5','Ibrahim','male',50),
   ('61','H22-ELV-0061','student','f6','Sara','female',50),
   ('62','H22-ELV-0062','student','f6','Lina','female',40),
   ('63','H22-ELV-0063','student','f6','Adam','male',30)) AS x(id, mat, role, foyer, prenom, genre, age);
UPDATE public.households h SET primary_guardian_id = pg_temp.id('d' || right(h.id::text, 1))
 WHERE h.id IN (SELECT pg_temp.id(n) FROM unnest(ARRAY['f1','f2','f4','f5','f6']) n);
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode)
SELECT pg_temp.id(x.p), x.t::public.student_type, 'standard'::public.interface_mode
  FROM (VALUES ('11','minor'),('12','minor'),('13','minor'),('21','minor'),('22','minor'),
               ('d4','autonomous'),('51','autonomous'),('61','minor'),('62','minor'),('63','minor')) AS x(p, t);

INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
 (pg_temp.id('c1'), pg_temp.id('b1'), 'enfant', 5, 'An-Nour H22', 1, 9, 'Europe/Paris'),
 (pg_temp.id('c2'), pg_temp.id('b2'), 'enfant', 5, 'Al-Fajr H22', 2, 9, 'Europe/Paris'),
 (pg_temp.id('c4'), pg_temp.id('b4'), 'adulte', 5, 'Al-Huda H22', 3, 9, 'Europe/Paris'),
 (pg_temp.id('c6'), pg_temp.id('b6'), 'enfant', 5, 'Az-Zahra H22', 5, 9, 'Europe/Paris');
INSERT INTO public.groupe_membres(groupe_id, student_id, joined_at)
SELECT pg_temp.id(x.g), pg_temp.id(x.e), pg_temp.mois() - make_interval(days => x.j)
  FROM (VALUES ('c1','11',20),('c1','12',19),('c2','21',20),('c2','22',19),('c4','d4',20),('c4','51',20),
               ('c6','61',20),('c6','62',19),('c6','63',18)) AS x(g, e, j);
-- 13 a choisi son creneau, sans classe.
INSERT INTO public.demandes_horaires_famille(eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales, source)
VALUES (pg_temp.id('13'), 'enfant', 'francais', 'Europe/Paris', ARRAY[1]::smallint[], ARRAY[10]::smallint[], 'personnalisee');
-- Le mois courant : 11 le doit (55 USD), 12 et 21 l'ont regle.
INSERT INTO public.factures_mensuelles(profile_id, household_id, mois, politique_version, devise, rang_familial,
                                       lignes, total_mineur, statut, financee_le)
SELECT pg_temp.id(x.e), pg_temp.id(x.f), pg_temp.mois(), (private.fac_politique_au(pg_temp.mois())).version, 'USD', 1,
       '[]'::jsonb, 0, 'financee', now()
  FROM (VALUES ('12','f1'),('21','f2')) AS x(e, f);
INSERT INTO public.factures_mensuelles(profile_id, household_id, mois, politique_version, devise, rang_familial,
                                       lignes, total_mineur)
VALUES (pg_temp.id('11'), pg_temp.id('f1'), pg_temp.mois(), (private.fac_politique_au(pg_temp.mois())).version, 'USD', 1,
        '[{"nature":"tarif","montant":{"mineur":5500,"devise":"USD"},"rang":null}]'::jsonb, 5500);
-- 22 doit le mois precedent (au prorata, 25,30 USD) et le mois courant (50,60 USD), comme le deuxieme profil de la
-- video (75,90 USD dus).
INSERT INTO public.factures_mensuelles(profile_id, household_id, mois, politique_version, devise, rang_familial,
                                       lignes, total_mineur)
VALUES
 (pg_temp.id('22'), pg_temp.id('f2'), (pg_temp.mois() - interval '1 month')::date,
  (private.fac_politique_au((pg_temp.mois() - interval '1 month')::date)).version, 'USD', 2,
  '[{"nature":"tarif","montant":{"mineur":5500,"devise":"USD"},"rang":null},
    {"nature":"remise_rang","montant":{"mineur":-440,"devise":"USD"},"rang":2},
    {"nature":"prorata","montant":{"mineur":-2530,"devise":"USD"},"rang":null}]'::jsonb, 2530),
 (pg_temp.id('22'), pg_temp.id('f2'), pg_temp.mois(), (private.fac_politique_au(pg_temp.mois())).version, 'USD', 2,
  '[{"nature":"tarif","montant":{"mineur":5500,"devise":"USD"},"rang":null},
    {"nature":"remise_rang","montant":{"mineur":-440,"devise":"USD"},"rang":2}]'::jsonb, 5060);

-- ------------------------------------------------------------------
-- 1. Le reglage : 1 a l'installation, de 1 a 12, rien d'autre
-- ------------------------------------------------------------------
SELECT pg_temp.vrai((SELECT value = '1'::jsonb FROM public.app_config WHERE key = 'paiement.mois_max')
  AND private.rch_mois_max() = 1,
  '1 : le reglage « mois payables en une fois » vaut 1 a l''installation');
SELECT pg_temp.refus($q$SELECT pg_temp.mois_max(0)$q$, '22023', '1 : 0 mois est refuse');
SELECT pg_temp.refus($q$SELECT pg_temp.mois_max(13)$q$, '22023', '1 : 13 mois est refuse');
SELECT pg_temp.refus($q$UPDATE public.app_config SET value = '"3"'::jsonb WHERE key = 'paiement.mois_max'$q$, '22023',
  '1 : un texte est refuse');
SELECT pg_temp.refus($q$UPDATE public.app_config SET value = '2.5'::jsonb WHERE key = 'paiement.mois_max'$q$, '22023',
  '1 : un nombre non entier est refuse');
SELECT pg_temp.mois_max(3);
SELECT pg_temp.vrai(private.rch_mois_max() = 3, '1 : 3 est accepte et lu par le serveur');
SELECT pg_temp.mois_max(1);
SELECT pg_temp.vrai(NOT has_function_privilege('authenticated', 'private.rch_mois_max()', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'private.h22_recalculer_factures_couvertes(uuid,text)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.h22_recalculer_factures_couvertes(uuid,text)', 'EXECUTE'),
  '1 : les fonctions nouvelles restent privees');

-- ------------------------------------------------------------------
-- 2. N = 1 : les trois etats de la video
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d1'), 'guardian', pg_temp.id('f1'));
SELECT pg_temp.vrai(pg_temp.nb_mois('11') = ARRAY[0] AND pg_temp.montant('11', 0) = 5500,
  '2 : 11 doit son mois : une seule offre, ce qui est du (55 USD), rien de plus');
SELECT pg_temp.vrai(pg_temp.nb_mois('12') = ARRAY[1] AND pg_temp.montant('12', 1) = 5060
  AND (pg_temp.offre('12', 1) #>> '{moisCouverts,debut}')::date = (pg_temp.mois() + interval '1 month')::date,
  '2 : 12 est a jour : une seule offre, un mois (le suivant), 50,60 USD (rang 2)');
SELECT pg_temp.vrai(pg_temp.profil('13') ->> 'etat' = 'avant_premier_mois' AND pg_temp.nb_mois('13') = ARRAY[1],
  '2 : 13 avant son premier mois : un mois, comme avant');
SELECT pg_temp.vrai(pg_temp.promesses('11') + pg_temp.promesses('12') + pg_temp.promesses('13') = 0,
  '2 : aucune offre ne dit « pas de remise de paiement d''avance en dessous de 3 mois »');
SELECT pg_temp.vrai(pg_temp.profil('11') -> 'limite' = 'null'::jsonb AND pg_temp.profil('12') -> 'limite' = 'null'::jsonb,
  '2 : aucune limite de bourse a expliquer');
RESET ROLE;

-- ------------------------------------------------------------------
-- 3. Ce qui est du se paie toujours en entier ; un mois au prorata compte pour un
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d2'), 'guardian', pg_temp.id('f2'));
SELECT pg_temp.vrai(pg_temp.nb_mois('22') = ARRAY[0] AND pg_temp.montant('22', 0) = 7590
  AND jsonb_array_length(pg_temp.profil('22') #> '{dette,mois}') = 2,
  '3 : N = 1 : 22 doit deux mois (prorata 25,30 + 50,60) : il paie 75,90 USD, ce qui est du, rien de plus');
RESET ROLE;
SELECT pg_temp.mois_max(2);
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d2'), 'guardian', pg_temp.id('f2'));
SELECT pg_temp.vrai(pg_temp.nb_mois('22') = ARRAY[0] AND pg_temp.nb_mois('21') = ARRAY[1, 2],
  '3 : N = 2 : 22 (deux mois dus) toujours ce qui est du seul ; 21 (a jour) un ou deux mois');
RESET ROLE;
SELECT pg_temp.mois_max(3);
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d2'), 'guardian', pg_temp.id('f2'));
SELECT pg_temp.vrai(pg_temp.nb_mois('22') = ARRAY[0, 1] AND pg_temp.montant('22', 1) = 7590 + 5060,
  '3 : N = 3 : 22 doit deux mois : ce qui est du, ou ce qui est du et un mois d''avance (3 mois en tout)');
RESET ROLE;

-- ------------------------------------------------------------------
-- 4. N = 3 puis N = 12 : les mois d'avance et leurs remises reviennent
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d2'), 'guardian', pg_temp.id('f2'));
SELECT pg_temp.vrai(pg_temp.nb_mois('21') = ARRAY[1, 2, 3]
  AND pg_temp.avance('21', 1) = 5500 AND pg_temp.avance('21', 3) = 15700
  AND (SELECT count(*) = 1 FROM jsonb_array_elements(pg_temp.offre('21', 3) -> 'lignes') l
        WHERE l ->> 'code' = 'remise_prepaiement'),
  '4 : N = 3 : 21 paie 1, 2 ou 3 mois ; 3 mois 157 USD (remise de 5 %)');
SELECT pg_temp.vrai(pg_temp.promesses('21') = 2,
  '4 : N = 3 : « pas de remise en dessous de 3 mois » revient sur 1 et 2 mois (elle est alors vraie)');
RESET ROLE;
SELECT pg_temp.mois_max(12);
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d2'), 'guardian', pg_temp.id('f2'));
SELECT pg_temp.vrai(cardinality(pg_temp.nb_mois('21')) = 12 AND pg_temp.avance('21', 12) = 59400
  AND pg_temp.nb_mois('22') = ARRAY[0,1,2,3,4,5,6,7,8,9,10],
  '4 : N = 12 : 1 a 12 mois (12 mois 594 USD, -10 %) ; 22 (deux mois dus) jusqu''a 10 mois d''avance');
-- Un recapitulatif de 12 mois, fait quand la direction les permettait.
SELECT set_config('test.r12', public.recharge_verifier_montants(jsonb_build_array(pg_temp.choix('21', 12)))::text, true);
SELECT pg_temp.vrai((current_setting('test.r12')::jsonb #>> '{total,mineur}')::bigint = 59400,
  '4 : N = 12 : la verification accepte 12 mois (594 USD)');
RESET ROLE;

-- ------------------------------------------------------------------
-- 5. N = 1 : un ancien ecran qui envoie 12 mois est refuse
-- ------------------------------------------------------------------
SELECT pg_temp.mois_max(1);
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d2'), 'guardian', pg_temp.id('f2'));
SELECT pg_temp.refus(format($q$SELECT public.recharge_verifier_montants(jsonb_build_array(jsonb_build_object(
  'profilId', %L, 'mineur', 59400, 'devise', 'USD', 'nbMois', 12)))$q$, pg_temp.id('21')), '22023',
  '5 : N = 1 : 12 mois envoyes par un ancien ecran : « montant non propose »');
SELECT pg_temp.refus(format($q$SELECT public.recharge_verifier_montants(jsonb_build_array(jsonb_build_object(
  'profilId', %L, 'mineur', 11000, 'devise', 'USD', 'nbMois', 2)))$q$, pg_temp.id('21')), '22023',
  '5 : N = 1 : 2 mois sont refuses aussi');
SELECT pg_temp.refus(format($q$SELECT public.recharge_payer(%L::uuid, gen_random_uuid())$q$,
  current_setting('test.r12')::jsonb ->> 'id'), '22023',
  '5 : N = 1 : le recapitulatif de 12 mois fait avant ne se paie plus (« le montant a change »)');
SELECT pg_temp.vrai(pg_temp.nb_mois('21') = ARRAY[1], '5 : N = 1 : 21 se voit proposer un mois');
RESET ROLE;
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.commandes_recharge WHERE household_id = pg_temp.id('f2')),
  '5 : aucune commande n''a ete creee');

-- ------------------------------------------------------------------
-- 6. Les tarifs publics : une remise de paiement d'avance n'est dite que si elle peut s'appliquer
-- ------------------------------------------------------------------
SET LOCAL ROLE anon;
SELECT pg_temp.qui(NULL, NULL);
SELECT pg_temp.vrai(public.tarifs_publics() #> '{courante,prepaiement}' = 'null'::jsonb
  AND (public.tarifs_publics() #>> '{courante,tarifEnfantMineur}')::bigint = 5500,
  '6 : N = 1 : les tarifs publics ne disent aucune remise de trimestre ni d''annee ; les prix restent');
RESET ROLE;
SELECT pg_temp.mois_max(3);
SET LOCAL ROLE anon;
SELECT pg_temp.vrai(public.tarifs_publics() #> '{courante,prepaiement}'
  = '{"trimestrielPourMille":50,"annuelPourMille":null}'::jsonb,
  '6 : N = 3 : la remise du trimestre (5 %) seulement');
RESET ROLE;
SELECT pg_temp.mois_max(12);
SET LOCAL ROLE anon;
SELECT pg_temp.vrai(public.tarifs_publics() #> '{courante,prepaiement}'
  = '{"trimestrielPourMille":50,"annuelPourMille":100}'::jsonb,
  '6 : N = 12 : trimestre (5 %) et annee (10 %), comme avant');
RESET ROLE;
SELECT pg_temp.mois_max(1);
SELECT pg_temp.vrai((SELECT prepaiement_trimestriel_pour_mille = 50 AND prepaiement_annuel_pour_mille = 100
                       FROM public.politiques_commerciales WHERE version = (private.fac_politique_au(pg_temp.mois())).version),
  '6 : la politique commerciale garde ses remises de paiement d''avance, sans changement');

-- ------------------------------------------------------------------
-- 7. N = 1, de bout en bout : 11 paie ce qu'il doit, puis on lui propose un mois
-- ------------------------------------------------------------------
SELECT set_config('test.c7', pg_temp.payer('d1', 'f1', jsonb_build_array(
  jsonb_build_object('profilId', pg_temp.id('11'), 'mineur', 5500, 'devise', 'USD')), '000b11', 'pi_h22_11')::text, true);
SELECT pg_temp.vrai((SELECT statut = 'financee' FROM public.factures_mensuelles
                      WHERE profile_id = pg_temp.id('11') AND mois = pg_temp.mois())
  AND private.fac_reste_a_payer(pg_temp.id('11')) = 0,
  '7 : apres le paiement de ce qui est du, la facture du mois est reglee');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d1'), 'guardian', pg_temp.id('f1'));
SELECT pg_temp.vrai(pg_temp.nb_mois('11') = ARRAY[1] AND pg_temp.montant('11', 1) = 5500
  AND (pg_temp.offre('11', 1) #>> '{moisCouverts,debut}')::date = (pg_temp.mois() + interval '1 month')::date,
  '7 : ensuite, un seul mois : le suivant');
RESET ROLE;

-- ------------------------------------------------------------------
-- 8. Les deux factures de la production : acces offert accorde apres la facture du mois
-- ------------------------------------------------------------------
-- Les factures du mois, emises par la fonction de facturation (65 USD chacune, eleves adultes).
SELECT pg_temp.vrai(private.fac_emettre_facture(pg_temp.id('d4'), pg_temp.mois(), NULL)
  AND private.fac_emettre_facture(pg_temp.id('51'), pg_temp.mois(), NULL), '8 : deux factures du mois emises');
SELECT pg_temp.vrai((SELECT sum(total_mineur) = 13000 FROM public.factures_mensuelles
                      WHERE profile_id IN (pg_temp.id('d4'), pg_temp.id('51')) AND statut = 'a_financer'),
  '8 : 65 USD chacune, a financer');
-- L'acces offert accorde ensuite, comme avant H22 (le recalcul a l'accord n'existait pas).
ALTER TABLE public.bourses_eleves DISABLE TRIGGER bourses_eleves_recalcule_factures;
INSERT INTO public.bourses_eleves(profile_id, pour_mille, mois_debut, mois_fin, motif, accordee_par, nature)
SELECT pg_temp.id(x), 1000, pg_temp.mois(), (pg_temp.mois() + interval '2 months')::date, 'Accès offert H22',
       pg_temp.id('a1'), 'acces_offert'
  FROM unnest(ARRAY['d4','51']) AS x;
ALTER TABLE public.bourses_eleves ENABLE TRIGGER bourses_eleves_recalcule_factures;
SELECT set_config('test.wallet8', (SELECT count(*) FROM public.wallet_entries w
                                     WHERE w.beneficiaire_id IN (pg_temp.id('d4'), pg_temp.id('51')))::text, true);
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d4'), 'guardian', pg_temp.id('f4'));
SELECT pg_temp.vrai((pg_temp.profil('d4') #>> '{dette,mois,0,montant,mineur}')::bigint = 6500
  AND pg_temp.nb_mois('d4') = ARRAY[0]
  AND pg_temp.profil('d4') -> 'limite' = 'null'::jsonb,
  '8 : avant correction : 65 USD dus, et « rien a payer » n''est plus dit en meme temps');
RESET ROLE;
-- La requete de controle du pilote, sur ces deux familles : 2 lignes.
SELECT pg_temp.vrai((SELECT count(*) = 2
                       FROM public.factures_mensuelles f
                       JOIN public.bourses_eleves b ON b.profile_id = f.profile_id AND b.retiree_le IS NULL
                                                   AND f.mois BETWEEN b.mois_debut AND b.mois_fin
                      WHERE f.statut = 'a_financer' AND f.total_mineur > 0
                        AND f.profile_id IN (pg_temp.id('d4'), pg_temp.id('51'))),
  '8 : la requete de controle trouve les 2 factures');
-- La correction de l'installation : la meme fonction, bourse par bourse.
SELECT set_config('test.corr8', (SELECT sum(private.h22_recalculer_factures_couvertes(b.id, 'installation_h22'))
                                   FROM public.bourses_eleves b
                                  WHERE b.profile_id IN (pg_temp.id('d4'), pg_temp.id('51')))::text, true);
SELECT pg_temp.vrai(current_setting('test.corr8')::int = 2, '8 : 2 factures corrigees');
SELECT pg_temp.vrai((SELECT count(*) = 0
                       FROM public.factures_mensuelles f
                       JOIN public.bourses_eleves b ON b.profile_id = f.profile_id AND b.retiree_le IS NULL
                                                   AND f.mois BETWEEN b.mois_debut AND b.mois_fin
                      WHERE f.statut = 'a_financer' AND f.total_mineur > 0
                        AND f.profile_id IN (pg_temp.id('d4'), pg_temp.id('51'))),
  '8 : la requete de controle ne trouve plus rien');
SELECT pg_temp.vrai((SELECT count(*) = 2 FROM public.factures_mensuelles f
                      WHERE f.profile_id IN (pg_temp.id('d4'), pg_temp.id('51')) AND f.mois = pg_temp.mois()
                        AND f.statut = 'annulee' AND f.total_mineur = 6500 AND f.annulee_par = pg_temp.id('a1')
                        AND f.motif_annulation LIKE 'Remplacée le %accès offert accordé par la direction le %'),
  '8 : chaque facture de 65 USD est annulee, avec sa phrase (qui, quoi, depuis quand), jamais effacee');
SELECT pg_temp.vrai((SELECT count(*) = 2 FROM public.factures_mensuelles f
                      WHERE f.profile_id IN (pg_temp.id('d4'), pg_temp.id('51')) AND f.mois = pg_temp.mois()
                        AND f.statut = 'financee' AND f.total_mineur = 0 AND f.debit_entry_id IS NULL
                        AND f.motif_cloture LIKE 'Rien à payer pour ce mois%'
                        AND f.lignes @> '[{"nature":"bourse","remise":"acces_offert"}]'::jsonb),
  '8 : la facture reemise par la fonction de facturation vaut 0 USD (acces offert) et se ferme d''elle-meme');
SELECT pg_temp.vrai(private.fac_reste_a_payer(pg_temp.id('d4')) = 0 AND private.fac_reste_a_payer(pg_temp.id('51')) = 0
  AND NOT EXISTS (SELECT 1 FROM public.factures_mensuelles
                   WHERE profile_id IN (pg_temp.id('d4'), pg_temp.id('51')) AND statut = 'a_financer'),
  '8 : plus rien a payer : le « reste a payer » de la direction baisse de 130 USD, aucune facture a relancer');
SELECT pg_temp.vrai((SELECT count(*) = 2 FROM public.audit_logs a
                      WHERE a.action = 'factures_couvertes_recalculees'
                        AND a.payload ->> 'profile_id' IN (pg_temp.id('d4')::text, pg_temp.id('51')::text)
                        AND a.payload ->> 'origine' = 'installation_h22'),
  '8 : une ligne audit_logs par profil corrige');
SELECT pg_temp.vrai((SELECT count(*) FROM public.wallet_entries w
                      WHERE w.beneficiaire_id IN (pg_temp.id('d4'), pg_temp.id('51')))::text = current_setting('test.wallet8')
  AND NOT EXISTS (SELECT 1 FROM public.factures_mensuelles f
                   WHERE f.profile_id IN (pg_temp.id('d4'), pg_temp.id('51')) AND f.mois = pg_temp.mois()
                     AND f.statut = 'financee' AND f.total_mineur > 0),
  '8 : aucun argent ecrit ; la paie de l''enseignant ne change pas (un eleve n''y compte « paye » que pour une facture financee de plus de 0, ni avant ni apres)');
SELECT pg_temp.vrai(private.acces_paye(pg_temp.id('d4')) AND private.acces_paye(pg_temp.id('51')),
  '8 : l''acces aux cours reste ouvert');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d4'), 'guardian', pg_temp.id('f4'));
SELECT pg_temp.vrai(jsonb_array_length(pg_temp.profil('d4') #> '{dette,mois}') = 0
  AND pg_temp.nb_mois('d4') = '{}'::int[]
  AND pg_temp.profil('d4') #>> '{limite,code}' = 'acces_offert',
  '8 : la page de paiement : rien de du, « votre acces est offert : rien a payer », une seule verite');
SELECT pg_temp.qui(pg_temp.id('a1'), 'admin', NULL);
SELECT pg_temp.vrai((SELECT bool_and((x #>> '{resteAPayer,mineur}')::bigint = 0)
                       FROM jsonb_array_elements(public.eleves_pour_paiement()) x
                      WHERE x ->> 'profilId' IN (pg_temp.id('d4')::text, pg_temp.id('51')::text)),
  '8 : la direction (paiements des familles) voit 0 a payer pour ces deux eleves');
RESET ROLE;

-- ------------------------------------------------------------------
-- 9. Le geste de la direction recalcule la facture couverte ; jamais une facture qui monte
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(private.fac_emettre_facture(pg_temp.id('61'), pg_temp.mois(), NULL)
  AND private.fac_emettre_facture(pg_temp.id('62'), pg_temp.mois(), NULL)
  AND private.fac_emettre_facture(pg_temp.id('63'), pg_temp.mois(), NULL), '9 : trois factures du mois emises');
SELECT pg_temp.vrai((SELECT array_agg(total_mineur ORDER BY profile_id) = ARRAY[5500, 5060, 4675]::bigint[]
         FROM public.factures_mensuelles
        WHERE profile_id IN (pg_temp.id('61'), pg_temp.id('62'), pg_temp.id('63')) AND statut = 'a_financer'),
  '9 : 55, 50,60 et 46,75 USD (rangs 1, 2, 3)');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('a1'), 'admin', NULL);
SELECT public.accorder_tarif_particulier(pg_temp.id('61'), 'acces_offert', NULL, NULL,
  (pg_temp.mois() + interval '2 months')::date, 'Famille aidée H22');
SELECT public.accorder_tarif_particulier(pg_temp.id('62'), 'prix_special', 300, NULL,
  (pg_temp.mois() + interval '2 months')::date, 'Prix spécial H22');
SELECT public.accorder_tarif_particulier(pg_temp.id('63'), 'prix_special', NULL, 5000,
  (pg_temp.mois() + interval '2 months')::date, 'Prix spécial au-dessus du rang H22');
RESET ROLE;
SELECT pg_temp.vrai((SELECT statut = 'financee' AND total_mineur = 0 FROM public.factures_mensuelles
                      WHERE profile_id = pg_temp.id('61') AND mois = pg_temp.mois() AND statut <> 'annulee')
  AND (SELECT motif_annulation LIKE 'Remplacée le %accès offert accordé%' FROM public.factures_mensuelles
        WHERE profile_id = pg_temp.id('61') AND mois = pg_temp.mois() AND statut = 'annulee')
  AND private.fac_reste_a_payer(pg_temp.id('61')) = 0,
  '9 : acces offert accorde : la facture de 55 USD est remplacee par une facture de 0, plus rien de du');
SELECT pg_temp.vrai((SELECT statut = 'a_financer' AND total_mineur = 3850 FROM public.factures_mensuelles
                      WHERE profile_id = pg_temp.id('62') AND mois = pg_temp.mois() AND statut <> 'annulee')
  AND (SELECT motif_annulation LIKE 'Remplacée le %prix spécial accordé%' FROM public.factures_mensuelles
        WHERE profile_id = pg_temp.id('62') AND mois = pg_temp.mois() AND statut = 'annulee')
  AND private.fac_reste_a_payer(pg_temp.id('62')) = 3850,
  '9 : prix special de 30 % accorde : la facture de 50,60 USD devient 38,50 USD');
SELECT pg_temp.vrai((SELECT count(*) = 1 AND bool_and(statut = 'a_financer' AND total_mineur = 4675)
                       FROM public.factures_mensuelles WHERE profile_id = pg_temp.id('63') AND mois = pg_temp.mois())
  AND EXISTS (SELECT 1 FROM public.audit_logs a WHERE a.action = 'factures_couvertes_non_recalculees'
                 AND a.payload ->> 'profile_id' = pg_temp.id('63')::text AND a.payload ->> 'raison' LIKE '%monterait%'),
  '9 : un prix special de 50 USD au-dessus de la facture du rang (46,75 USD) : la facture ne monte jamais, la raison est tracee');
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.bourses_eleves WHERE profile_id = pg_temp.id('63') AND retiree_le IS NULL),
  '9 : l''accord lui-meme n''est jamais bloque par le recalcul');

SELECT pg_temp.vrai(coalesce(nullif(current_setting('test.n', true), ''), '0')::int >= 46,
  'au moins 46 controles ont passe (47 avec celui-ci)');
\o
SELECT 'H22-UN-MOIS : scenarios verts' AS resultat;
ROLLBACK;
