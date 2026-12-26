-- VT-PAIEMENT (11/12/2026) : le premier mois paye des l'envoi d'une demande de creneau, tenu en reserve pour elle.
-- Migrations 20261211270000 et 20261211270100. Le chemin de paiement est celui de l'application (recapitulatif,
-- commande, webhook signe) ; le remboursement celui de FN-115c (la direction confirme, le prestataire rend).
--   1. paiement d'une demande : « a payer » puis « en reserve », journal ; le second mois est refuse (double paiement) ;
--   2. placement : la garantie sert a la classe ; plus rien a rendre en entier apres une seance suivie ;
--   3. retrait par la famille : « a rembourser », rendu EN ENTIER meme apres 14 jours, puis « remboursee » ;
--   4. delai depasse : « a rembourser » (lecture et tache), puis placee avant tout remboursement : sert a la classe ;
--   5. double paiement (deux paiements ouverts avant le premier webhook) : le second est « a rembourser » ;
--   6. une nouvelle demande apres un retrait reprend la garantie ;
--   7. une autre famille ne voit rien, anon n'entre pas ; le journal est en ajout seul.
-- A rejouer sur une base NEUVE : fixtures inserees puis annulees.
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
    RAISE EXCEPTION 'VT-PAIEMENT ROUGE : %', p_label;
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
    RAISE EXCEPTION 'VT-PAIEMENT ROUGE : % (aucun refus)', p_label USING ERRCODE = 'XX999';
  EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE = 'XX999' THEN RAISE; END IF;
    IF SQLSTATE <> p_code THEN
      RAISE EXCEPTION 'VT-PAIEMENT ROUGE : % (%, % au lieu de %)', p_label, SQLSTATE, SQLERRM, p_code;
    END IF;
  END;
  PERFORM pg_catalog.set_config('test.n',
    (coalesce(nullif(pg_catalog.current_setting('test.n', true), ''), '0')::int + 1)::text, true);
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.id(p text) RETURNS uuid LANGUAGE sql AS
  $$ SELECT ('fc000000-0000-4000-8000-0000000000' || p)::uuid $$;
CREATE FUNCTION pg_temp.profil(p_profil text) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT x FROM jsonb_array_elements(public.recharge_beneficiaires()) x
      WHERE x ->> 'id' = pg_temp.id(p_profil)::text $$;
CREATE FUNCTION pg_temp.nb_offres(p_profil text) RETURNS int LANGUAGE sql AS
  $$ SELECT coalesce(jsonb_array_length(pg_temp.profil(p_profil) -> 'options'), 0) $$;
-- La ligne de la famille pour l'eleve (la premiere, dans l'ordre du serveur).
CREATE FUNCTION pg_temp.ligne(p_eleve text) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT x FROM jsonb_array_elements(public.garanties_demande_foyer()) x
      WHERE x ->> 'eleve_id' = pg_temp.id(p_eleve)::text LIMIT 1 $$;
CREATE FUNCTION pg_temp.choix(p_profil text, p_mineur bigint) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT jsonb_build_array(jsonb_build_object('profilId', pg_temp.id(p_profil), 'mineur', p_mineur,
                                                 'devise', 'USD', 'nbMois', 1)) $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text, uuid), pg_temp.vrai(boolean, text), pg_temp.refus(text, text, text),
  pg_temp.id(text), pg_temp.profil(text), pg_temp.nb_offres(text), pg_temp.ligne(text), pg_temp.choix(text, bigint)
  TO authenticated, anon;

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
    IF p_pi NOT IN ('pi_fc_41b') THEN RAISE; END IF;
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
-- Payer le premier mois propose a l'eleve (le montant lu chez le serveur), de bout en bout. Rend la commande.
CREATE FUNCTION pg_temp.payer(p_titulaire text, p_foyer text, p_eleve text, p_cle text) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v_m bigint; v_c uuid;
BEGIN
  PERFORM pg_temp.qui(pg_temp.id(p_titulaire), 'guardian', pg_temp.id(p_foyer));
  EXECUTE 'SET LOCAL ROLE authenticated';
  v_m := (pg_temp.ligne(p_eleve) -> 'montant' ->> 'mineur')::bigint;
  EXECUTE 'RESET ROLE';
  v_c := pg_temp.commande(p_titulaire, p_foyer, pg_temp.recap(p_titulaire, p_foyer, pg_temp.choix(p_eleve, v_m)), p_cle);
  IF pg_temp.webhook(p_titulaire, v_c, 'pi_fc_' || p_cle) <> 'credite' THEN
    RAISE EXCEPTION 'VT-PAIEMENT ROUGE : paiement % non credite', p_cle;
  END IF;
  RETURN v_c;
END $$;
CREATE FUNCTION pg_temp.garantie(p_eleve text) RETURNS public.garanties_demande LANGUAGE sql AS
  $$ SELECT g FROM public.garanties_demande g WHERE g.profile_id = pg_temp.id(p_eleve) ORDER BY g.cree_le DESC LIMIT 1 $$;

-- ------------------------------------------------------------------
-- Fixtures : F1 (11), F2 (21), F3 (31), F4 (41), F5 (51) ; chaque eleve a une demande vivante sans classe.
-- ------------------------------------------------------------------
INSERT INTO auth.users(id, email)
SELECT pg_temp.id(x), 'fc-' || x || '@test.invalid'
  FROM unnest(ARRAY['a1','b1','d1','d2','d3','d4','d5','11','21','31','41','51']) AS x;
INSERT INTO public.households(id, timezone)
SELECT pg_temp.id(x), 'Europe/Paris' FROM unnest(ARRAY['f1','f2','f3','f4','f5']) AS x;
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender, created_at)
SELECT pg_temp.id(x.id), x.mat, x.role::public.app_role,
       CASE WHEN x.foyer IS NULL THEN NULL ELSE pg_temp.id(x.foyer) END,
       x.prenom, 'FC', (CASE WHEN x.role = 'teacher' THEN 'provisional_active' ELSE 'active' END)::public.account_status,
       x.genre::public.gender, now() - make_interval(days => x.age)
  FROM (VALUES
   ('a1','FC-ADM-0001','admin',NULL,'Direction','female',100),
   ('b1','FC-ENS-0001','teacher',NULL,'Maryam','female',100),
   ('d1','FC-TUT-0001','guardian','f1','Amina','female',90),
   ('d2','FC-TUT-0002','guardian','f2','Awa','female',90),
   ('d3','FC-TUT-0003','guardian','f3','Fatou','female',90),
   ('d4','FC-TUT-0004','guardian','f4','Mariam','female',90),
   ('d5','FC-TUT-0005','guardian','f5','Hindou','female',90),
   ('11','FC-ELV-0011','student','f1','Yasmine','female',50),
   ('21','FC-ELV-0021','student','f2','Omar','male',50),
   ('31','FC-ELV-0031','student','f3','Aicha','female',50),
   ('41','FC-ELV-0041','student','f4','Hamza','male',50),
   ('51','FC-ELV-0051','student','f5','Sara','female',50)) AS x(id, mat, role, foyer, prenom, genre, age);
UPDATE public.households h SET primary_guardian_id = pg_temp.id('d' || right(h.id::text, 1))
 WHERE h.id IN (SELECT pg_temp.id('f' || n) FROM unnest(ARRAY['1','2','3','4','5']) n);
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode)
SELECT pg_temp.id(x), 'minor'::public.student_type, 'standard'::public.interface_mode
  FROM unnest(ARRAY['11','21','31','41','51']) AS x;
INSERT INTO public.demandes_horaires_famille(id, eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales, source)
SELECT pg_temp.id('e' || left(x, 1)), pg_temp.id(x), 'enfant', 'francais', 'Europe/Paris', ARRAY[1,3,5]::smallint[],
       ARRAY[10,10,10]::smallint[], 'personnalisee'
  FROM unnest(ARRAY['11','21','31','41','51']) AS x;
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
 (pg_temp.id('c1'), pg_temp.id('b1'), 'enfant', 5, 'An-Nour FC', 1, 10, 'Europe/Paris');

-- ------------------------------------------------------------------
-- 1. Paiement d'une demande
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d1'), 'guardian', pg_temp.id('f1'));
SELECT pg_temp.vrai(pg_temp.ligne('11') ->> 'etat' = 'a_payer'
  AND (pg_temp.ligne('11') -> 'montant' ->> 'mineur')::bigint > 0
  AND pg_temp.ligne('11') -> 'montant' ->> 'devise' = 'USD'
  AND (pg_temp.ligne('11') ->> 'peut_payer')::boolean
  AND (pg_temp.ligne('11') ->> 'delai_jours')::int > 0,
  '1 : demande vivante sans classe : « a payer », montant et delai rendus par le serveur, le titulaire peut payer');
SELECT set_config('test.m11', pg_temp.ligne('11') -> 'montant' ->> 'mineur', true);
RESET ROLE;
SELECT set_config('test.c11', pg_temp.payer('d1', 'f1', '11', '0000c1')::text, true);
SELECT pg_temp.vrai((pg_temp.garantie('11')).etat = 'en_reserve'
  AND (pg_temp.garantie('11')).demande_id = pg_temp.id('e1')
  AND (pg_temp.garantie('11')).montant_mineur = current_setting('test.m11')::bigint
  AND (pg_temp.garantie('11')).echeance > now() + interval '13 days'
  AND (SELECT count(*) = 1 FROM public.garanties_demande_journal j
        WHERE j.garantie_id = (pg_temp.garantie('11')).id AND j.mouvement = 'reserve'),
  '1 : le webhook signe met le mois en reserve pour la demande, echeance au delai de la politique, au journal');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d1'), 'guardian', pg_temp.id('f1'));
SELECT pg_temp.vrai(pg_temp.ligne('11') ->> 'etat' = 'en_reserve' AND pg_temp.ligne('11') ->> 'echeance' IS NOT NULL
  AND jsonb_array_length(public.garanties_demande_foyer()) = 1,
  '1 : la famille lit « en reserve » et la date limite ; plus de ligne « a payer »');
SELECT pg_temp.vrai(pg_temp.nb_offres('11') = 0,
  '1 : double paiement refuse : la recharge ne propose plus de mois pour cette demande');
SELECT pg_temp.refus(format($q$SELECT public.recharge_verifier_montants(pg_temp.choix('11', %s))$q$,
  current_setting('test.m11')), '22023', '1 : double paiement refuse : le recapitulatif d''un second mois est refuse');
SELECT pg_temp.vrai((SELECT count(*) FROM public.garanties_demande) = 1,
  '1 : la famille ne lit que sa garantie (RLS)');
RESET ROLE;

-- ------------------------------------------------------------------
-- 2. Placement
-- ------------------------------------------------------------------
UPDATE public.demandes_horaires_famille SET etat = 'classe_validee', groupe_id = pg_temp.id('c1') WHERE id = pg_temp.id('e1');
SELECT pg_temp.vrai((pg_temp.garantie('11')).etat = 'affectee' AND (pg_temp.garantie('11')).groupe_id = pg_temp.id('c1')
  AND (SELECT count(*) = 1 FROM public.garanties_demande_journal j
        WHERE j.garantie_id = (pg_temp.garantie('11')).id AND j.mouvement = 'affectee' AND j.groupe_id = pg_temp.id('c1')),
  '2 : placee : la garantie sert a la classe, au journal');
SELECT pg_temp.vrai((private.fn115c_montant_propose(current_setting('test.c11')::uuid, pg_temp.id('11')) ->> 'regle') = 'garantie'
  AND (private.fn115c_montant_propose(current_setting('test.c11')::uuid, pg_temp.id('11')) ->> 'montant_mineur')::bigint
      = current_setting('test.m11')::bigint,
  '2 : placee, aucune seance suivie : encore rendue en entier si la famille annule avant le premier cours');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d1'), 'guardian', pg_temp.id('f1'));
SELECT pg_temp.vrai(pg_temp.ligne('11') ->> 'etat' = 'affectee' AND pg_temp.nb_offres('11') = 0,
  '2 : la famille lit « affectee » ; aucun second mois avant le debut de la classe');
RESET ROLE;

-- ------------------------------------------------------------------
-- 3. Retrait par la famille, rendu en entier apres 14 jours, rembourse
-- ------------------------------------------------------------------
SELECT set_config('test.c21', pg_temp.payer('d2', 'f2', '21', '0000c2')::text, true);
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d2'), 'guardian', pg_temp.id('f2'));
SELECT public.retirer_demande_horaire(pg_temp.id('21'), 'Nous changeons d''avis');
SELECT pg_temp.vrai(pg_temp.ligne('21') ->> 'etat' = 'a_rembourser' AND pg_temp.ligne('21') ->> 'motif' = 'retrait_famille',
  '3 : retrait : la famille lit « a rembourser », motif retrait');
RESET ROLE;
-- Le paiement date de 30 jours : hors du delai legal, la garantie se rend quand meme en entier.
UPDATE public.commandes_recharge SET confirme_le = now() - interval '30 days' WHERE id = current_setting('test.c21')::uuid;
SELECT pg_temp.vrai((private.fn115c_montant_propose(current_setting('test.c21')::uuid, pg_temp.id('21')) ->> 'regle') = 'garantie'
  AND (private.fn115c_montant_propose(current_setting('test.c21')::uuid, pg_temp.id('21')) ->> 'montant_mineur')::bigint
      = (pg_temp.garantie('21')).montant_mineur,
  '3 : 30 jours apres le paiement : le montant propose est le mois entier (regle « garantie »)');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('a1'), 'admin', NULL);
SELECT pg_temp.vrai(pg_temp.id('21') IN (SELECT public.remboursement_eleves_remboursables()),
  '3 : la direction voit « Rembourser » sur l''eleve (chemin FN-115c existant)');
SELECT set_config('test.r21', public.remboursement_confirmer(current_setting('test.c21')::uuid, pg_temp.id('21'),
  (pg_temp.garantie('21')).montant_mineur, pg_temp.id('9f'))::text, true);
RESET ROLE;
SELECT pg_temp.vrai((pg_temp.garantie('21')).etat = 'a_rembourser', '3 : remboursement decide, pas encore fait : toujours a rembourser');
SET LOCAL ROLE service_role;
SELECT public.remboursement_resultat_stripe(current_setting('test.r21')::uuid, 're_fc_21', NULL);
-- S2c (25/12/2026) : une demande n'est « remboursee » qu'une fois l'avis de Stripe ecrit.
SELECT pg_temp.vrai(NOT public.remboursement_solder_stripe('re_fc_21'), '3 : sans l''avis de Stripe, rien n''est solde');
RESET ROLE;
SELECT public.remboursement_evenement_stripe('evt_fc_21', 'charge.refunded', c.environnement, c.paiement_prestataire,
  d.montant_mineur, 'usd', NULL, NULL, NULL, d.profile_id)
  FROM public.remboursements_demandes d JOIN public.commandes_recharge c ON c.id = d.commande_id WHERE d.stripe_remboursement = 're_fc_21';
SELECT pg_temp.vrai(public.remboursement_solder_stripe('re_fc_21'), '3 : l''avis ecrit, la demande est soldee');
RESET ROLE;
SELECT pg_temp.vrai((pg_temp.garantie('21')).etat = 'remboursee'
  AND (SELECT count(*) = 1 FROM public.garanties_demande_journal j
        WHERE j.garantie_id = (pg_temp.garantie('21')).id AND j.mouvement = 'remboursee'),
  '3 : rembourse par le prestataire : « remboursee », au journal');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d2'), 'guardian', pg_temp.id('f2'));
SELECT pg_temp.vrai(pg_temp.ligne('21') ->> 'etat' = 'remboursee', '3 : la famille lit « remboursee »');
RESET ROLE;

-- ------------------------------------------------------------------
-- 4. Delai depasse
-- ------------------------------------------------------------------
SELECT set_config('test.c31', pg_temp.payer('d3', 'f3', '31', '0000c3')::text, true);
UPDATE public.garanties_demande SET echeance = now() - interval '1 hour' WHERE profile_id = pg_temp.id('31');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d3'), 'guardian', pg_temp.id('f3'));
SELECT pg_temp.vrai(pg_temp.ligne('31') ->> 'etat' = 'a_rembourser' AND pg_temp.ligne('31') ->> 'motif' = 'delai_depasse',
  '4 : echeance passee : la famille lit « a rembourser » avant meme la tache horaire');
RESET ROLE;
SELECT pg_temp.vrai(private.vt_garanties_echues() = 1 AND (pg_temp.garantie('31')).etat = 'a_rembourser'
  AND (pg_temp.garantie('31')).motif = 'delai_depasse' AND private.vt_garanties_echues() = 0,
  '4 : la tache horaire passe la garantie a « a rembourser » une seule fois');
SELECT pg_temp.vrai((private.fn115c_montant_propose(current_setting('test.c31')::uuid, pg_temp.id('31')) ->> 'montant_mineur')::bigint
  = (pg_temp.garantie('31')).montant_mineur, '4 : delai depasse : rendue en entier');
UPDATE public.demandes_horaires_famille SET etat = 'classe_validee', groupe_id = pg_temp.id('c1') WHERE id = pg_temp.id('e3');
SELECT pg_temp.vrai((pg_temp.garantie('31')).etat = 'affectee' AND (pg_temp.garantie('31')).motif IS NULL,
  '4 : placee avant tout remboursement : la garantie sert a la classe, rien n''est rendu deux fois');

-- ------------------------------------------------------------------
-- 5. Double paiement : deux paiements ouverts avant le premier webhook
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d4'), 'guardian', pg_temp.id('f4'));
SELECT set_config('test.m41', pg_temp.ligne('41') -> 'montant' ->> 'mineur', true);
RESET ROLE;
SELECT set_config('test.c41a', pg_temp.commande('d4', 'f4',
  pg_temp.recap('d4', 'f4', pg_temp.choix('41', current_setting('test.m41')::bigint)), '0000c4')::text, true);
SELECT set_config('test.c41b', pg_temp.commande('d4', 'f4',
  pg_temp.recap('d4', 'f4', pg_temp.choix('41', current_setting('test.m41')::bigint)), '0000c5')::text, true);
SELECT pg_temp.vrai(pg_temp.webhook('d4', current_setting('test.c41a')::uuid, 'pi_fc_41a') = 'credite'
  AND pg_temp.webhook('d4', current_setting('test.c41b')::uuid, 'pi_fc_41b') = 'credite',
  '5 : les deux paiements arrivent (le webhook ne tombe jamais)');
SELECT pg_temp.vrai((SELECT count(*) FILTER (WHERE etat = 'en_reserve') = 1
                         AND count(*) FILTER (WHERE etat = 'a_rembourser' AND motif = 'double_paiement'
                                              AND commande_id = current_setting('test.c41b')::uuid) = 1
                       FROM public.garanties_demande WHERE profile_id = pg_temp.id('41')),
  '5 : le second paiement est un double paiement, a rembourser en entier');
SELECT pg_temp.vrai((private.fn115c_montant_propose(current_setting('test.c41b')::uuid, pg_temp.id('41')) ->> 'montant_mineur')::bigint
  = current_setting('test.m41')::bigint, '5 : le double paiement se rend en entier');
UPDATE public.demandes_horaires_famille SET etat = 'classe_validee', groupe_id = pg_temp.id('c1') WHERE id = pg_temp.id('e4');
SELECT pg_temp.vrai((SELECT count(*) FILTER (WHERE etat = 'affectee') = 1
                         AND count(*) FILTER (WHERE etat = 'a_rembourser' AND motif = 'double_paiement') = 1
                       FROM public.garanties_demande WHERE profile_id = pg_temp.id('41')),
  '5 : au placement, le double paiement reste a rembourser');

-- ------------------------------------------------------------------
-- 6. Une nouvelle demande apres un retrait reprend la garantie
-- ------------------------------------------------------------------
SELECT set_config('test.c51', pg_temp.payer('d5', 'f5', '51', '0000c6')::text, true);
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d5'), 'guardian', pg_temp.id('f5'));
SELECT public.retirer_demande_horaire(pg_temp.id('51'), 'Autre horaire');
RESET ROLE;
INSERT INTO public.demandes_horaires_famille(id, eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales, source)
VALUES (pg_temp.id('e6'), pg_temp.id('51'), 'enfant', 'francais', 'Europe/Paris', ARRAY[2,4,6]::smallint[],
        ARRAY[18,18,18]::smallint[], 'personnalisee');
SELECT pg_temp.vrai((pg_temp.garantie('51')).etat = 'en_reserve' AND (pg_temp.garantie('51')).demande_id = pg_temp.id('e6')
  AND (SELECT count(*) = 1 FROM public.garanties_demande_journal j
        WHERE j.garantie_id = (pg_temp.garantie('51')).id AND j.mouvement = 'reprise'),
  '6 : autre creneau choisi : la garantie suit la nouvelle demande, au journal');

-- ------------------------------------------------------------------
-- 7. Etancheite et journal
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.id('d2'), 'guardian', pg_temp.id('f2'));
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(public.garanties_demande_foyer()) x
                                 WHERE x ->> 'eleve_id' <> pg_temp.id('21')::text)
  AND (SELECT count(*) FROM public.garanties_demande) = 1
  AND (SELECT count(*) FROM public.garanties_demande_journal j
        JOIN public.garanties_demande g ON g.id = j.garantie_id WHERE g.household_id <> pg_temp.id('f2')) = 0,
  '7 : une autre famille ne voit ni les garanties, ni le journal, ni la lecture des autres');
SELECT pg_temp.qui(pg_temp.id('b1'), 'teacher', NULL);
SELECT pg_temp.refus('SELECT public.garanties_demande_foyer()', '42501', '7 : un enseignant n''a pas la lecture des familles');
SELECT pg_temp.vrai((SELECT count(*) FROM public.garanties_demande) = 0, '7 : un enseignant ne lit aucune garantie');
SELECT pg_temp.qui(pg_temp.id('a1'), 'admin', NULL);
SELECT pg_temp.vrai((SELECT count(*) FROM public.garanties_demande) = 6, '7 : la direction lit toutes les garanties');
SELECT pg_temp.refus($q$INSERT INTO public.garanties_demande_journal(garantie_id, mouvement, etat_apres, demande_id, montant_mineur)
  SELECT id, 'reserve', 'en_reserve', demande_id, 1 FROM public.garanties_demande LIMIT 1$q$, '42501',
  '7 : personne n''ecrit au journal depuis l''application');
RESET ROLE;
SET LOCAL ROLE anon;
SELECT pg_temp.qui(NULL, NULL, NULL);
SELECT pg_temp.refus('SELECT public.garanties_demande_foyer()', '42501', '7 : anon n''entre pas');
RESET ROLE;
SELECT pg_temp.refus($q$UPDATE public.garanties_demande_journal SET montant_mineur = 0$q$, '42501',
  '7 : le journal est en ajout seul, meme pour le proprietaire');
SELECT pg_temp.vrai(NOT has_function_privilege('authenticated', 'private.vt_garanties_echues()', 'execute')
  AND NOT has_function_privilege('anon', 'public.garanties_demande_foyer()', 'execute')
  AND has_function_privilege('authenticated', 'public.garanties_demande_foyer()', 'execute'),
  '7 : droits : la tache reste au proprietaire ; la lecture aux comptes connectes seulement');

SELECT pg_temp.vrai(coalesce(nullif(current_setting('test.n', true), ''), '0')::int >= 30,
  'au moins 30 controles ont passe');
\o
SELECT 'VT-PAIEMENT : scenarios verts (' || current_setting('test.n') || ' controles)' AS resultat;
ROLLBACK;
