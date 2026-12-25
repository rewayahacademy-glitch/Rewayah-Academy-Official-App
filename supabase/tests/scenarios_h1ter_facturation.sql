-- H1-TER (18/12/2026, migrations 20261218700000, 20261218710000, 20261218720000) : la facturation des
-- familles sans defaut. Carte des consequences : docs/current/HARMONISATION-2026-12-17/H1-TER.md.
--   1. une facture de 0 $ se ferme d'elle-meme, avec sa phrase et sa ligne d'audit, meme derriere un
--      mois impaye ; le bloc d'installation ferme au plus 2 factures de 0 $ deja ouvertes, sinon s'arrete ;
--   2. jamais de suspension le jour d'une facture sans avis d'abord : une facture a l'heure garde J-7,
--      J-3, J-1 et la suspension le 4 ; une facture emise le 15 (le cas de novembre en production) recoit
--      un avis le 15 et n'est suspendue que le 18 ; l'avis de la direction (« demander le paiement
--      maintenant ») compte comme cet avis, sans doublon ;
--   3. un remboursement refuse par Stripe apres son envoi : la demande passe en echec avec sa cause, la
--      somme revient sur le solde (credit confirme, encaissement en tresorerie), la famille lit l'echec
--      (jamais « envoye »), la ligne du retour n'est pas un paiement, la direction est prevenue avec la
--      cause ; idempotent ; un remboursement fait depuis Stripe revient aux eleves ecrits en dernier.
-- Les dates de la facturation sont passees en argument ; seule la partie 2c lit le jour comptable.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Tout est annule a la fin.
-- Lancer depuis la racine du depot (le bloc d'installation est lu dans le fichier de la migration).
-- Contre-epreuve (sans les migrations H1-TER) : PGOPTIONS='-c h1t.contre=on' et \set ON_ERROR_ROLLBACK on :
-- chaque echec est dit (NOTICE 'ROUGE : ...') sans arreter le fichier.
\o /dev/null
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    IF pg_catalog.current_setting('h1t.contre', true) = 'on' THEN
      RAISE NOTICE 'ROUGE : %', p_label;
      RETURN;
    END IF;
    RAISE EXCEPTION 'ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text, p_foyer uuid DEFAULT NULL) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v_jwt text := pg_catalog.json_build_object('aal', 'aal1', 'app_metadata',
                        pg_catalog.json_build_object('role', p_role, 'household_id', p_foyer))::text;
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('test.uid', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt, true);
END $$;

-- Personne de connecte : le contexte d'une migration ou d'une tache planifiee.
CREATE FUNCTION pg_temp.personne() RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', '', true);
  PERFORM pg_catalog.set_config('test.uid', '', true);
  PERFORM pg_catalog.set_config('request.jwt.claims', '', true);
  PERFORM pg_catalog.set_config('test.jwt', '', true);
END $$;

-- Le code et le message d'un appel, ou 'ok'.
CREATE FUNCTION pg_temp.erreur(p_sql text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE p_sql;
  RETURN 'ok';
EXCEPTION WHEN OTHERS THEN
  RETURN SQLSTATE || ' ' || SQLERRM;
END $$;

CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS
  $$ SELECT ('a1e70000-0000-4000-8000-0000000000' || p)::uuid $$;
CREATE FUNCTION pg_temp.facture(p_eleve text, p_mois date) RETURNS public.factures_mensuelles LANGUAGE sql AS
  $$ SELECT f.* FROM public.factures_mensuelles f
      WHERE f.profile_id = pg_temp.u(p_eleve) AND f.mois = p_mois AND f.statut <> 'annulee' $$;
CREATE FUNCTION pg_temp.suspendu(p_eleve text) RETURNS boolean LANGUAGE sql AS
  $$ SELECT EXISTS (SELECT 1 FROM public.acces_suspensions_paiement
                     WHERE profile_id = pg_temp.u(p_eleve) AND retabli_le IS NULL) $$;
CREATE FUNCTION pg_temp.avis(p_eleve text, p_mois date) RETURNS integer[] LANGUAGE sql AS
  $$ SELECT coalesce(array_agg(r.jours_avant ORDER BY r.jours_avant DESC), '{}')
       FROM public.relances_paiement r JOIN public.factures_mensuelles f ON f.id = r.facture_id
      WHERE f.profile_id = pg_temp.u(p_eleve) AND f.mois = p_mois AND r.action = 'relance' $$;
CREATE FUNCTION pg_temp.notifs(p_dest text, p_evenement text) RETURNS integer LANGUAGE sql AS
  $$ SELECT count(*)::integer FROM public.notifications
      WHERE destinataire = pg_temp.u(p_dest) AND evenement = p_evenement $$;
-- Une facture emise hors des emetteurs (comme une ligne de production), sous la politique v2.0.0
-- (jours_relance {7,3,1}, jour_suspension 4), emise il y a p_jours jours.
CREATE FUNCTION pg_temp.emettre(p_eleve text, p_mois date, p_total bigint, p_jours integer DEFAULT 30)
RETURNS uuid LANGUAGE sql AS
  $$ INSERT INTO public.factures_mensuelles(profile_id, household_id, mois, politique_version, devise, rang_familial,
                                            lignes, total_mineur, emise_le)
     SELECT p.id, p.household_id, p_mois, 'v2.0.0', 'USD', 1, '[]'::jsonb, p_total,
            clock_timestamp() - make_interval(days => p_jours)
       FROM public.profiles p WHERE p.id = pg_temp.u(p_eleve)
     RETURNING id $$;

-- ------------------------------------------------------------------
-- Fixtures
--   f1 : tuteur d1 ; e1 (facture a l'heure), e2 (facture emise le 15), e3 (« demander maintenant »),
--        e4 (factures de 0 $)
--   f3 : tuteur d3 ; e5 et e6 (une commande payee, deux allocations : remboursements)
-- ------------------------------------------------------------------
INSERT INTO auth.users(id, email)
SELECT pg_temp.u(x), 'h1t-' || x || '@test.invalid'
  FROM unnest(ARRAY['a1','b1','d1','d3','e1','e2','e3','e4','e5','e6']) AS x;
INSERT INTO public.households(id, timezone)
SELECT pg_temp.u(x), 'Europe/Paris' FROM unnest(ARRAY['f1','f3']) AS x;
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x.id), x.mat, x.role::public.app_role,
       CASE WHEN x.foyer IS NULL THEN NULL ELSE pg_temp.u(x.foyer) END,
       x.prenom, 'HT', x.statut::public.account_status, x.genre::public.gender
  FROM (VALUES
   ('a1','HT-ADM-0001','admin',NULL,'Direction','active','female'),
   ('b1','HT-ENS-0001','teacher',NULL,'Maryam','provisional_active','female'),
   ('d1','HT-TUT-0001','guardian','f1','Amina','active','female'),
   ('d3','HT-TUT-0003','guardian','f3','Karim','active','male'),
   ('e1','HT-ELV-0001','student','f1','Yasmine','active','female'),
   ('e2','HT-ELV-0002','student','f1','Bilal','active','male'),
   ('e3','HT-ELV-0003','student','f1','Salma','active','female'),
   ('e4','HT-ELV-0004','student','f1','Omar','active','male'),
   ('e5','HT-ELV-0005','student','f3','Nadia','active','female'),
   ('e6','HT-ELV-0006','student','f3','Zaid','active','male')) AS x(id, mat, role, foyer, prenom, statut, genre);
UPDATE public.households SET primary_guardian_id = pg_temp.u('d1') WHERE id = pg_temp.u('f1');
UPDATE public.households SET primary_guardian_id = pg_temp.u('d3') WHERE id = pg_temp.u('f3');
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode)
SELECT pg_temp.u(x), 'minor'::public.student_type, 'standard'::public.interface_mode
  FROM unnest(ARRAY['e1','e2','e3','e4','e5','e6']) AS x;
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana)
VALUES ('a1e70000-0000-4000-8000-000000000c01', pg_temp.u('b1'), 'enfant', 6, 'An-Nour HT', 1, 9, 'Europe/Paris');
INSERT INTO public.groupe_membres(groupe_id, student_id, joined_at)
SELECT 'a1e70000-0000-4000-8000-000000000c01'::uuid, pg_temp.u(x), TIMESTAMPTZ '2026-09-01 10:00+00'
  FROM unnest(ARRAY['e1','e2','e3','e4','e5','e6']) AS x;
SELECT private.fac_portefeuille(pg_temp.u(x), 'USD') FROM unnest(ARRAY['f1','f3']) AS x;
SELECT pg_temp.personne();

-- ------------------------------------------------------------------
-- 1. Une facture de 0 $ se ferme d'elle-meme
-- ------------------------------------------------------------------
SELECT set_config('test.z1', pg_temp.emettre('e4', DATE '2026-10-01', 0)::text, true);
SELECT pg_temp.vrai((SELECT f.statut = 'financee' AND f.financee_le IS NOT NULL AND f.debit_entry_id IS NULL
                       FROM public.factures_mensuelles f WHERE f.id = current_setting('test.z1')::uuid),
  '1 : une facture de 0 $ est fermee des son emission (financee, sans debit)');
SELECT pg_temp.vrai((SELECT to_jsonb(f) ->> 'motif_cloture' ~ '^Rien à payer pour ce mois \(facture de 0\)\. Close par le système le [0-9]{2}/[0-9]{2}/[0-9]{4}, sans paiement\.$'
                       FROM public.factures_mensuelles f WHERE f.id = current_setting('test.z1')::uuid),
  '1 : la phrase de la fermeture est sur la facture (qui, quoi, depuis quand)');
SELECT pg_temp.vrai((SELECT count(*) = 1 FROM public.audit_logs a
                      WHERE a.action = 'facture_nulle_close' AND a.row_id = current_setting('test.z1')
                        AND a.payload ->> 'origine' = 'emission'),
  '1 : une ligne d''audit pour cette fermeture');
SELECT pg_temp.vrai(pg_catalog.strpos(private.rch_dette(pg_temp.u('e4'))::text, '2026-10-01') = 0,
  '1 : le mois a 0 $ ne figure pas dans les sommes dues de la famille');

-- Le defaut de production : un mois impaye avant un mois a 0 $ (le financement s'arretait au premier).
SELECT pg_temp.emettre('e4', DATE '2026-11-01', 5500);
SELECT set_config('test.z2', pg_temp.emettre('e4', DATE '2026-12-01', 0)::text, true);
SELECT private.fac_financer_profil(pg_temp.u('e4'));
SELECT pg_temp.vrai((pg_temp.facture('e4', DATE '2026-12-01')).statut = 'financee'
                    AND (pg_temp.facture('e4', DATE '2026-11-01')).statut = 'a_financer',
  '1 : derriere un mois impaye, le mois a 0 $ est ferme ; le mois impaye reste du');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.factures_mensuelles
                                 WHERE profile_id = pg_temp.u('e4') AND statut = 'a_financer' AND total_mineur = 0),
  '1 : aucune facture de 0 $ ne reste « a financer »');
SELECT pg_temp.vrai(pg_temp.erreur($q$UPDATE public.factures_mensuelles
                                        SET statut = 'financee', financee_le = now(), motif_cloture = 'x'
                                      WHERE profile_id = 'a1e70000-0000-4000-8000-0000000000e4'
                                        AND mois = DATE '2026-11-01'$q$) LIKE '23514%',
  '1 : seule une facture de 0 $ se ferme avec la phrase « rien a payer »');

SELECT pg_temp.vrai((private.ge_double_historique(pg_temp.u('e4')) ->> 'facturesFinancees')::int = 0,
  '1 : un mois a 0 $ ferme n''est pas de l''argent (il ne bloque pas le retrait d''un profil en double)');

-- Le bloc d'installation (lu dans la migration) : les factures de 0 $ deja ouvertes, 2 au plus.
\set bloc_cloture `sed -n '/^DO \$cloture\$/,/^\$cloture\$;/p' supabase/migrations/20261218700000_h1ter_factures_nulles.sql | sed '$ s/;$//'`
SELECT pg_temp.vrai(length(:'bloc_cloture') > 200, '1 : le bloc d''installation est lu dans la migration');
SELECT pg_temp.erreur('ALTER TABLE public.factures_mensuelles DISABLE TRIGGER factures_mensuelles_nulle_close');
SELECT pg_temp.emettre('e4', DATE '2027-01-01', 0);
SELECT pg_temp.emettre('e4', DATE '2027-02-01', 0);
SELECT pg_temp.erreur('ALTER TABLE public.factures_mensuelles ENABLE TRIGGER factures_mensuelles_nulle_close');
SELECT pg_temp.vrai((SELECT count(*) = 2 FROM public.factures_mensuelles
                      WHERE statut = 'a_financer' AND total_mineur = 0),
  '1 : deux factures de 0 $ ouvertes, comme en production le 18/12');
SELECT pg_temp.vrai(pg_temp.erreur(:'bloc_cloture') = 'ok', '1 : le bloc d''installation passe');
SELECT pg_temp.vrai((SELECT count(*) = 0 FROM public.factures_mensuelles WHERE statut = 'a_financer' AND total_mineur = 0)
                    AND (SELECT count(*) = 2 FROM public.audit_logs a
                          WHERE a.action = 'facture_nulle_close' AND a.payload ->> 'origine' = 'installation_h1ter'),
  '1 : il les ferme, une ligne d''audit chacune');
SELECT pg_temp.erreur('ALTER TABLE public.factures_mensuelles DISABLE TRIGGER factures_mensuelles_nulle_close');
SELECT pg_temp.emettre('e4', DATE '2027-03-01', 0);
SELECT pg_temp.emettre('e4', DATE '2027-04-01', 0);
SELECT pg_temp.emettre('e4', DATE '2027-05-01', 0);
SELECT pg_temp.erreur('ALTER TABLE public.factures_mensuelles ENABLE TRIGGER factures_mensuelles_nulle_close');
SELECT pg_temp.vrai(pg_temp.erreur(:'bloc_cloture') LIKE 'P0001 H1-TER : 3 factures de 0 $ a fermer au lieu de 2 au plus%'
                    AND (SELECT count(*) = 3 FROM public.factures_mensuelles WHERE statut = 'a_financer' AND total_mineur = 0),
  '1 : au-dela de 2, le bloc s''arrete sans rien fermer');
-- Les trois restent ouvertes dans ce test ; elles se ferment au prochain financement du profil.
SELECT private.fac_financer_profil(pg_temp.u('e4'));

-- ------------------------------------------------------------------
-- 2. Un avis avant toute suspension
-- ------------------------------------------------------------------
-- 2a. Une facture a l'heure (emise avant ses relances) : rien ne change.
SELECT pg_temp.emettre('e1', DATE '2026-11-01', 5500);
SELECT private.fac_traiter_relances(d) FROM unnest(ARRAY[DATE '2026-10-25', DATE '2026-10-29', DATE '2026-10-31']) AS d;
SELECT pg_temp.vrai(pg_temp.avis('e1', DATE '2026-11-01') = ARRAY[7, 3, 1],
  '2a : facture a l''heure : avis J-7, J-3, J-1, aucun autre');
SELECT private.fac_traiter_relances(DATE '2026-11-03');
SELECT pg_temp.vrai(NOT pg_temp.suspendu('e1'), '2a : pas de suspension pendant la grace (le 3)');
SELECT private.fac_traiter_relances(DATE '2026-11-04');
SELECT pg_temp.vrai(pg_temp.suspendu('e1') AND pg_temp.avis('e1', DATE '2026-11-01') = ARRAY[7, 3, 1],
  '2a : suspension le 4, comme avant');

-- 2b. Le cas de production : la facture de novembre emise le 15 novembre (la famille a deja paye une
-- fois : le delai de premiere facture ne la protege pas).
INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, beneficiaire_id, confirme_par_prestataire_le)
SELECT w.id, 5500, 'USD', 'credit', pg_temp.u('e2'), clock_timestamp() - interval '60 days'
  FROM public.wallets w WHERE w.household_id = pg_temp.u('f1');
SELECT pg_temp.emettre('e2', DATE '2026-10-01', 5500, 60);
SELECT private.fac_financer_profil(pg_temp.u('e2'));
SELECT pg_temp.vrai((pg_temp.facture('e2', DATE '2026-10-01')).statut = 'financee' AND private.fac_deja_paye(pg_temp.u('e2')),
  '2b : fixture : octobre paye, la famille a deja paye');
SELECT pg_temp.emettre('e2', DATE '2026-11-01', 5500, 34);
SELECT set_config('test.avis_d1', pg_temp.notifs('d1', 'paiement_relance')::text, true);
SELECT private.fac_traiter_relances(DATE '2026-11-15');
SELECT pg_temp.vrai(NOT pg_temp.suspendu('e2'),
  '2b : emise le 15, pas de suspension le 15 (avant : suspendue a la tache du matin)');
SELECT pg_temp.vrai(pg_temp.avis('e2', DATE '2026-11-01') = ARRAY[0]
                    AND (SELECT r.jour = DATE '2026-11-15' AND r.destinataires >= 1
                           FROM public.relances_paiement r
                          WHERE r.facture_id = (pg_temp.facture('e2', DATE '2026-11-01')).id AND r.action = 'relance'),
  '2b : un avis d''echeance le 15, journalise (jours_avant 0), a la famille');
SELECT pg_temp.vrai(pg_temp.notifs('d1', 'paiement_relance') = current_setting('test.avis_d1')::int + 1
                    AND EXISTS (SELECT 1 FROM public.notifications n
                                 WHERE n.destinataire = pg_temp.u('d1') AND n.evenement = 'paiement_relance'
                                   AND n.params ->> 'jours_avant' = '0'),
  '2b : la famille recoit l''avis « arrive a echeance aujourd''hui » (jours_avant 0)');
SELECT private.fac_traiter_relances(DATE '2026-11-15');
SELECT private.fac_traiter_relances(DATE '2026-11-16');
SELECT private.fac_traiter_relances(DATE '2026-11-17');
SELECT pg_temp.vrai(NOT pg_temp.suspendu('e2') AND pg_temp.avis('e2', DATE '2026-11-01') = ARRAY[0]
                    AND pg_temp.notifs('d1', 'paiement_relance') = current_setting('test.avis_d1')::int + 1,
  '2b : ni second avis ni suspension pendant la grace (16, 17)');
SELECT private.fac_traiter_relances(DATE '2026-11-18');
SELECT pg_temp.vrai(pg_temp.suspendu('e2'),
  '2b : suspension a la fin de la grace (le 18 : avis + jour_suspension - 1)');

-- 2c. L'avis de la direction (« demander le paiement maintenant ») est cet avis : pas de doublon.
SELECT pg_temp.emettre('e3', private.fac_mois_courant(), 5500, 10);
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SET LOCAL ROLE authenticated;
SELECT set_config('test.dem', public.demander_paiement_maintenant(pg_temp.u('e3'))::text, true);
RESET ROLE;
SELECT pg_temp.personne();
SELECT pg_temp.vrai((current_setting('test.dem')::jsonb ->> 'avertis')::int >= 1,
  '2c : la direction demande le paiement : la famille est avertie');
SELECT pg_temp.vrai(pg_temp.avis('e3', private.fac_mois_courant()) = ARRAY[0]
                    AND (SELECT r.jour = private.fac_aujourdhui() FROM public.relances_paiement r
                          WHERE r.facture_id = (pg_temp.facture('e3', private.fac_mois_courant())).id),
  '2c : cet avis est journalise comme l''avis d''echeance (jours_avant 0, aujourd''hui)');
SELECT set_config('test.avis_d1', pg_temp.notifs('d1', 'paiement_relance')::text, true);
SELECT private.fac_traiter_relances(private.fac_aujourdhui());
SELECT private.fac_traiter_relances(private.fac_aujourdhui() + 2);
SELECT pg_temp.vrai(NOT pg_temp.suspendu('e3')
                    AND pg_temp.notifs('d1', 'paiement_relance') = current_setting('test.avis_d1')::int,
  '2c : la tache du matin n''envoie pas un second avis et ne suspend pas pendant la grace');
SELECT private.fac_traiter_relances(private.fac_aujourdhui() + 3);
SELECT pg_temp.vrai(pg_temp.suspendu('e3'), '2c : suspension a la fin de la grace comptee depuis l''avis');

-- ------------------------------------------------------------------
-- 3. Un remboursement refuse par Stripe apres son envoi
-- ------------------------------------------------------------------
CREATE FUNCTION pg_temp.entree(p_eleve text) RETURNS bigint LANGUAGE sql AS
  $$ SELECT e.id FROM public.wallet_entries e
      WHERE e.reference_type = 'credit' AND e.reference_id = pg_temp.u('c1') AND e.beneficiaire_id = pg_temp.u(p_eleve)
      ORDER BY e.id LIMIT 1 $$;
CREATE FUNCTION pg_temp.de(p_lecture jsonb, p_entree bigint) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT x FROM pg_catalog.jsonb_array_elements(p_lecture) x WHERE x ->> 'id' = p_entree::text $$;
-- Ce que lit le titulaire du foyer f3 : Compte > Paiements, et les mouvements d'un eleve.
CREATE FUNCTION pg_temp.paiements() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui(pg_temp.u('d3'), 'guardian', pg_temp.u('f3'));
  EXECUTE 'SET LOCAL ROLE authenticated';
  v := public.paiements_foyer();
  EXECUTE 'RESET ROLE';
  PERFORM pg_temp.personne();
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.mouvements(p_eleve text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui(pg_temp.u('d3'), 'guardian', pg_temp.u('f3'));
  EXECUTE 'SET LOCAL ROLE authenticated';
  v := public.mouvements_profil_foyer(pg_temp.u(p_eleve));
  EXECUTE 'RESET ROLE';
  PERFORM pg_temp.personne();
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.remb(p_eleve text) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT pg_temp.de(pg_temp.paiements(), pg_temp.entree(p_eleve)) -> 'remboursement' $$;
CREATE FUNCTION pg_temp.stripe(p_evt text, p_type text, p_montant bigint, p_profil text DEFAULT NULL) RETURNS text
LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  EXECUTE 'SET LOCAL ROLE service_role';
  v := public.remboursement_evenement_stripe(p_evt, p_type, 'test', 'pi_h1t_1', p_montant, 'usd',
         NULL, NULL, NULL, CASE WHEN p_profil IS NULL THEN NULL ELSE pg_temp.u(p_profil) END);
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.echec(p_evt text, p_type text, p_re text, p_montant bigint, p_statut text, p_cause text)
RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  EXECUTE 'SET LOCAL ROLE service_role';
  v := public.remboursement_echec_stripe(p_evt, p_type, 'test', p_re, 'pi_h1t_1', p_montant, 'usd', p_statut, p_cause);
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;

-- Une commande payee par f3 : 55 $ pour e5, 55 $ pour e6.
INSERT INTO public.recharges_recapitulatifs(id, titulaire, household_id, devise, total_mineur, expire_le)
VALUES (pg_temp.u('71'), pg_temp.u('d3'), pg_temp.u('f3'), 'USD', 11000, now() + interval '1 hour');
INSERT INTO public.commandes_recharge(id, reference, recapitulatif_id, titulaire, household_id, cle, devise,
                                      total_mineur, etat, paiement_prestataire, environnement, confirme_le, termine_le)
VALUES (pg_temp.u('c1'), 'H1T-CMD-1', pg_temp.u('71'), pg_temp.u('d3'), pg_temp.u('f3'), pg_temp.u('91'), 'USD',
        11000, 'completed', 'pi_h1t_1', 'test', now() - interval '2 days', now() - interval '2 days');
INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, reference_id, beneficiaire_id,
                                  confirme_par_prestataire_le)
SELECT w.id, 5500, 'USD', 'credit', pg_temp.u('c1'), pg_temp.u(x), now() - interval '2 days'
  FROM public.wallets w, unnest(ARRAY['e5','e6']) AS x WHERE w.household_id = pg_temp.u('f3');
INSERT INTO public.commandes_recharge_allocations(commande_id, rang, profile_id, montant_mineur, entry_id)
VALUES (pg_temp.u('c1'), 1, pg_temp.u('e5'), 5500, pg_temp.entree('e5')),
       (pg_temp.u('c1'), 2, pg_temp.u('e6'), 5500, pg_temp.entree('e6'));

-- 3a. Decide dans l'application (e5, 30 $) : envoye, ecrit par charge.refunded, puis refuse par Stripe.
INSERT INTO public.remboursements_demandes(id, commande_id, profile_id, montant_propose_mineur, montant_mineur, devise,
                                           detail, cle, etat, stripe_remboursement, demande_par, demande_le, maj_le)
VALUES (pg_temp.u('51'), pg_temp.u('c1'), pg_temp.u('e5'), 5500, 3000, 'USD', '{}'::jsonb, pg_temp.u('81'),
        'envoyee', 're_h1t_1', pg_temp.u('a1'), now() - interval '1 day', now() - interval '1 day');
SELECT pg_temp.vrai(pg_temp.stripe('evt_h1t_r1', 'charge.refunded', 3000, 'e5') = 'rembourse',
  '3a : fixture : charge.refunded ecrit le remboursement de 30 $ sur e5');
SET LOCAL ROLE service_role;
SELECT public.remboursement_solder_stripe('re_h1t_1');
RESET ROLE;
SELECT pg_temp.vrai(private.fac_solde_profil(pg_temp.u('e5')) = 2500
                    AND pg_temp.remb('e5') ->> 'etat' = 'envoye',
  '3a : fixture : solde 25 $, la famille lit « envoye »');
SELECT set_config('test.notif_a1', pg_temp.notifs('a1', 'remboursement_echec')::text, true);

SELECT pg_temp.vrai(pg_temp.echec('evt_h1t_f1', 'refund.failed', 're_h1t_1', 3000, 'failed', 'expired_or_canceled_card')
                    = 'echec_repris',
  '3a : refund.failed est traite (la somme revient)');
SELECT pg_temp.vrai((SELECT etat = 'echec' AND erreur = 'stripe:expired_or_canceled_card'
                       FROM public.remboursements_demandes WHERE id = pg_temp.u('51')),
  '3a : la demande passe en echec, avec la cause');
SELECT pg_temp.vrai((SELECT x.montant_repris_mineur = 3000 AND x.entry_id IS NOT NULL AND x.demande_id = pg_temp.u('51')
                            AND x.phrase LIKE 'Remboursement de 30.00 USD refusé par Stripe le %(cause : expired_or_canceled_card). La somme est revenue sur le solde de l''élève%'
                       FROM public.remboursements_echecs x WHERE x.remboursement_stripe = 're_h1t_1'),
  '3a : le fait est ecrit sur l''objet, avec sa phrase');
SELECT pg_temp.vrai(private.fac_solde_profil(pg_temp.u('e5')) = 5500
                    AND (SELECT e.reference_type = 'credit' AND e.amount_minor = 3000 AND e.confirme_par_prestataire_le IS NOT NULL
                           FROM public.wallet_entries e
                          WHERE e.id = (SELECT x.entry_id FROM public.remboursements_echecs x WHERE x.remboursement_stripe = 're_h1t_1')),
  '3a : la somme revient sur le solde de l''eleve (credit confirme, regle de la contestation gagnee)');
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.tresorerie_mouvements m
                             WHERE m.source_type = 'encaissement' AND m.sens = 'entree' AND m.montant_minor = 3000
                               AND m.source_id = (SELECT x.entry_id::text FROM public.remboursements_echecs x
                                                   WHERE x.remboursement_stripe = 're_h1t_1')),
  '3a : la tresorerie ecrit le retour (encaissement), par la regle existante');
SELECT pg_temp.vrai((SELECT r ->> 'etat' = 'echec' AND (r -> 'montant' ->> 'mineur')::bigint = 3000
                            AND r ->> 'echecLe' IS NOT NULL AND r -> 'envoyeLe' = 'null'::jsonb
                            AND NOT r ? 'erreur' AND NOT r ? 'cause'
                       FROM (SELECT pg_temp.remb('e5') AS r) s),
  '3a : la famille lit l''echec sur la ligne de son paiement (jamais « envoye »), sans texte technique');
SELECT pg_temp.vrai(pg_temp.de(pg_temp.paiements(),
                      (SELECT x.entry_id FROM public.remboursements_echecs x WHERE x.remboursement_stripe = 're_h1t_1')) IS NULL,
  '3a : le retour de la somme n''est pas un paiement (Compte > Paiements)');
SELECT pg_temp.vrai((SELECT l ->> 'nature' = 'avoir' AND NOT l ? 'remboursement'
                       FROM (SELECT pg_temp.de(pg_temp.mouvements('e5'),
                               (SELECT x.entry_id FROM public.remboursements_echecs x
                                 WHERE x.remboursement_stripe = 're_h1t_1')) AS l) s),
  '3a : dans les mouvements, le retour se lit « Avoir », sans suivi de remboursement');
SELECT pg_temp.vrai(pg_temp.notifs('a1', 'remboursement_echec') = current_setting('test.notif_a1')::int + 1
                    AND EXISTS (SELECT 1 FROM public.notifications n
                                 WHERE n.destinataire = pg_temp.u('a1') AND n.evenement = 'remboursement_echec'
                                   AND n.params ->> 'cause' = 'expired_or_canceled_card'
                                   AND (n.params ->> 'montant_mineur')::bigint = 3000),
  '3a : la direction est prevenue (« A faire »), avec la cause et la somme');
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.audit_logs a
                             WHERE a.action = 'remboursement_echoue' AND a.row_id = pg_temp.u('c1')::text
                               AND a.payload ->> 'remboursement' = 're_h1t_1'),
  '3a : une ligne d''audit');

-- Idempotence : le meme evenement, puis un autre evenement du meme refus.
SELECT pg_temp.vrai(pg_temp.echec('evt_h1t_f1', 'refund.failed', 're_h1t_1', 3000, 'failed', 'expired_or_canceled_card') = 'doublon'
                    AND pg_temp.echec('evt_h1t_f1b', 'charge.refund.updated', 're_h1t_1', 3000, 'failed', 'expired_or_canceled_card') = 'echec_deja_traite'
                    AND private.fac_solde_profil(pg_temp.u('e5')) = 5500
                    AND (SELECT count(*) = 1 FROM public.remboursements_echecs WHERE remboursement_stripe = 're_h1t_1'),
  '3a : rejoue ou annonce deux fois, rien ne s''ecrit deux fois');
SELECT pg_temp.vrai(pg_temp.echec('evt_h1t_u1', 'refund.updated', 're_h1t_9', 1000, 'succeeded', NULL) = 'ignore',
  '3a : un remboursement qui aboutit (refund.updated succeeded) est ignore');

-- 3b. Fait depuis le tableau de bord Stripe (sans demande), 40 $ au prorata, puis refuse.
-- S2a (24/12/2026) : le cumul lu ne compte plus un remboursement refuse (la fonction Edge s'en assure).
SELECT pg_temp.vrai(pg_temp.stripe('evt_h1t_r2', 'charge.refunded', 4000) = 'rembourse',
  '3b : fixture : charge.refunded (cumul 40 $, les 30 $ refuses n''y sont plus) ecrit 40 $ au prorata');
SELECT set_config('test.notif_a1', pg_temp.notifs('a1', 'remboursement_echec')::text, true);
SELECT pg_temp.vrai(pg_temp.echec('evt_h1t_f2', 'refund.failed', 're_h1t_2', 4000, 'failed', 'lost_or_stolen_card')
                    = 'echec_repris',
  '3b : refund.failed est traite');
SELECT pg_temp.vrai((SELECT sum(x.montant_repris_mineur) = 4000 AND count(*) = 2 AND bool_and(x.demande_id IS NULL)
                       FROM public.remboursements_echecs x WHERE x.remboursement_stripe = 're_h1t_2')
                    AND private.fac_solde_profil(pg_temp.u('e5')) = 5500
                    AND private.fac_solde_profil(pg_temp.u('e6')) = 5500,
  '3b : les 40 $ reviennent aux eleves ecrits, chacun sa part');
SELECT pg_temp.vrai(pg_temp.remb('e5') ->> 'etat' = 'echec' AND pg_temp.remb('e6') ->> 'etat' = 'echec'
                    AND (pg_temp.remb('e6') -> 'montant' ->> 'mineur')::bigint
                        = (SELECT x.montant_mineur FROM public.remboursements_echecs x
                            WHERE x.remboursement_stripe = 're_h1t_2' AND x.profile_id = pg_temp.u('e6')),
  '3b : chaque ligne de paiement dit l''echec, jamais « envoye »');
SELECT pg_temp.vrai(pg_temp.notifs('a1', 'remboursement_echec') = current_setting('test.notif_a1')::int + 1
                    AND EXISTS (SELECT 1 FROM public.notifications n
                                 WHERE n.destinataire = pg_temp.u('a1') AND n.evenement = 'remboursement_echec'
                                   AND n.params ->> 'cause' = 'lost_or_stolen_card'),
  '3b : sans demande, la direction est prevenue quand meme, avec la cause');

-- 3c. Droits : seul le service (la fonction Edge) ecrit ; la famille ne lit pas la table.
SELECT pg_temp.vrai(NOT has_function_privilege('anon', 'public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)', 'EXECUTE')
                    AND NOT has_function_privilege('authenticated', 'public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)', 'EXECUTE')
                    AND has_function_privilege('service_role', 'public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)', 'EXECUTE')
                    AND NOT has_function_privilege('authenticated', 'private.h1t_clore_facture_nulle(uuid,text)', 'EXECUTE')
                    AND NOT has_table_privilege('anon', 'public.remboursements_echecs', 'SELECT'),
  '3c : droits des fonctions et de la table');
SELECT pg_temp.qui(pg_temp.u('d3'), 'guardian', pg_temp.u('f3'));
SET LOCAL ROLE authenticated;
SELECT set_config('test.lus', (SELECT count(*) FROM public.remboursements_echecs)::text, true);
RESET ROLE;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SET LOCAL ROLE authenticated;
SELECT set_config('test.lus_dir', (SELECT count(*) FROM public.remboursements_echecs)::text, true);
RESET ROLE;
SELECT pg_temp.personne();
SELECT pg_temp.vrai(current_setting('test.lus') = '0' AND current_setting('test.lus_dir') = '3',
  '3c : la famille ne lit pas la table ; la direction la lit');

\o
SELECT 'H1-TER : scenario termine' AS fin;
ROLLBACK;
