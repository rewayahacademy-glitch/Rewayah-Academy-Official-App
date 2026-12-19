-- H16-TER (19/12/2026, migration 20261221200000) : la somme qui manque a un remboursement
-- devient une ligne de la file de la direction ("Seances a decider"), avec un seul geste :
-- "J'ai remis la somme". Carte : docs/current/HARMONISATION-2026-12-17/H16TER-MANQUE-REMBOURSEMENT.md.
--
--  1. la caisse suffit : aucune ligne
--  2. la tresorerie libre complete : aucune ligne
--  3. la tresorerie libre ne suffit pas : le remboursement part, une ligne au montant exact
--     (manque, remboursement, famille, moment) ; une seule ligne par remboursement ; chaque
--     personne de la direction recoit un avis (cloche, et push si son telephone est abonne),
--     jamais un courriel, un seul par ligne meme si le plancher est rejoue
--  4. une seconde famille (sans responsable) : sa ligne porte le nom de la personne qui avait paye
--  5. la liste : la direction et la comptabilite la lisent (seule la direction decide) ;
--     refusee a l'enseignant, a la famille, a anon ; regarder n'ecrit rien
--  6. le geste refuse : sans la double verification, a la comptabilite, a l'enseignant, a anon,
--     sans cle, sur une ligne qui n'est pas une somme a remettre ; rien n'est ecrit
--  7. une seance dont la paie attend faute d'argent (tresorerie libre sous zero) ; "J'ai remis
--     la somme" : l'apport du montant exact de la ligne est ecrit dans la tresorerie libre, la
--     ligne se ferme (qui, quand, la phrase, la cle, l'apport), une ligne d'audit, et la paie qui
--     attendait s'ecrit sans autre geste ; rejoue (meme cle, ou une autre personne de la
--     direction) : pas d'erreur, "deja remise" avec qui et quand, rien de plus d'ecrit
--  8. la ligne fermee ne revient plus ; les autres circuits ne ferment pas une ligne ouverte
--     (abandon par numero, ecriture directe, reprise groupee) ; la contrainte de la file (une
--     ligne fermee porte son apport) ; la seconde somme : la tresorerie libre monte de son montant
--  9. les droits
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Tout est annule a
-- la fin. Un echec leve 'H16TER ROUGE : ...' ; chaque etape verifiee ecrit 'H16TER OK ...'.
\o /dev/null
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;
-- Le resultat d'un geste, lu par l'instruction suivante.
CREATE TEMP TABLE gestes (etape text PRIMARY KEY, j jsonb, n bigint, le timestamptz);
GRANT ALL ON gestes TO authenticated, anon;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'H16TER ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'H16TER OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS
  $$ SELECT ('b16c0000-0000-4000-8000-0000000000' || p)::uuid $$;
CREATE FUNCTION pg_temp.solde(p_coffre text) RETURNS bigint LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT coalesce(sum(CASE WHEN m.sens = 'entree' THEN m.montant_ref_minor ELSE -m.montant_ref_minor END), 0)::bigint
       FROM public.tresorerie_mouvements m WHERE m.coffre = p_coffre $$;
CREATE FUNCTION pg_temp.mouvements() RETURNS bigint LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT count(*) FROM public.tresorerie_mouvements $$;
CREATE FUNCTION pg_temp.audits(p_action text) RETURNS bigint LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT count(*) FROM public.audit_logs a WHERE a.action = p_action $$;
CREATE FUNCTION pg_temp.manques() RETURNS bigint LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT count(*) FROM public.tresorerie_a_reprendre q WHERE q.raison = 'remboursement_manque' $$;
CREATE FUNCTION pg_temp.ligne(p_remboursement bigint) RETURNS public.tresorerie_a_reprendre LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT q FROM public.tresorerie_a_reprendre q
      WHERE q.source_type = 'remboursement' AND q.source_id = p_remboursement::text
        AND q.raison = 'remboursement_manque' $$;
CREATE FUNCTION pg_temp.n(p_etape text) RETURNS bigint LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT g.n FROM gestes g WHERE g.etape = p_etape $$;
CREATE FUNCTION pg_temp.j(p_etape text) RETURNS jsonb LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT g.j FROM gestes g WHERE g.etape = p_etape $$;
-- L'element de la liste 'manques' qui porte ce numero de ligne.
CREATE FUNCTION pg_temp.dans(p_liste jsonb, p_ligne bigint) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT x FROM jsonb_array_elements(p_liste -> 'manques') x WHERE (x ->> 'id')::bigint = p_ligne $$;
-- Une ligne de fixture : de l'argent qui entre (ou qui sort, pour vider la caisse).
CREATE FUNCTION pg_temp.argent(p_coffre text, p_sens text, p_montant bigint, p_etiquette text) RETURNS void
LANGUAGE sql AS $$
  INSERT INTO public.tresorerie_mouvements (coffre, sens, montant_minor, devise, montant_ref_minor, devise_ref,
                                           survenu_le, source_type, regle, source_id)
  VALUES (p_coffre, p_sens, p_montant, 'USD', p_montant, 'USD', now(),
          CASE p_sens WHEN 'entree' THEN 'encaissement' ELSE 'remboursement' END, 'fixture_h16ter',
          'h16ter-' || p_etiquette) $$;
-- Un vrai paiement confirme par le prestataire : il passe par le declencheur des encaissements.
CREATE FUNCTION pg_temp.paiement(p_wallet text, p_montant bigint, p_beneficiaire text) RETURNS bigint
LANGUAGE sql AS $$
  INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, beneficiaire_id,
                                    confirme_par_prestataire_le)
  VALUES (pg_temp.u(p_wallet), p_montant, 'USD', 'credit', pg_temp.u(p_beneficiaire), now())
  RETURNING id $$;
-- Un remboursement confirme par le prestataire.
CREATE FUNCTION pg_temp.rembourser(p_credit bigint, p_montant bigint) RETURNS bigint
LANGUAGE sql AS $$
  INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, refund_of_entry_id,
                                    confirme_par_prestataire_le)
  SELECT o.wallet_id, p_montant, o.currency, 'refund', o.id, now()
    FROM public.wallet_entries o WHERE o.id = p_credit
  RETURNING id $$;
CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text, p_aal text DEFAULT 'aal2') RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_jwt text := pg_catalog.json_build_object('aal', p_aal, 'app_metadata',
                        pg_catalog.json_build_object('role', p_role))::text;
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', p_id::text, true);
  PERFORM pg_catalog.set_config('test.uid', p_id::text, true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt, true);
END $$;
CREATE FUNCTION pg_temp.refuse(p_sql text, p_code text, p_mot text DEFAULT NULL) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE p_sql;
  RETURN false;
EXCEPTION WHEN OTHERS THEN
  RETURN SQLSTATE = p_code AND (p_mot IS NULL OR strpos(SQLERRM, p_mot) > 0);
END $$;
-- Une ecriture directe : le nombre de lignes touchees, ou -1 si elle est refusee.
CREATE FUNCTION pg_temp.ecrire(p_sql text) RETURNS bigint LANGUAGE plpgsql AS $$
DECLARE v_n bigint;
BEGIN
  EXECUTE p_sql;
  GET DIAGNOSTICS v_n = ROW_COUNT;
  RETURN v_n;
EXCEPTION WHEN insufficient_privilege THEN
  RETURN -1;
END $$;
-- Les avis 'somme_a_remettre' d'une personne : la cloche, le push en file, les courriels.
CREATE FUNCTION pg_temp.avis(p_qui text) RETURNS bigint LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT count(*) FROM public.notifications n
      WHERE n.evenement = 'somme_a_remettre' AND n.destinataire = pg_temp.u(p_qui) $$;
CREATE FUNCTION pg_temp.pushs(p_qui text) RETURNS bigint LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT count(*) FROM public.push_sortants s
      WHERE s.evenement = 'somme_a_remettre' AND s.destinataire = pg_temp.u(p_qui) $$;
CREATE FUNCTION pg_temp.courriels_direction() RETURNS bigint LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT count(*) FROM public.courriels_sortants c
      WHERE c.modele = 'somme_a_remettre' OR c.destinataire_profil IN (pg_temp.u('a1'), pg_temp.u('a3')) $$;
-- L'apport de la direction ecrit pour une ligne, et leur nombre.
CREATE FUNCTION pg_temp.apport(p_ligne bigint) RETURNS public.tresorerie_mouvements LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT m FROM public.tresorerie_mouvements m
      WHERE m.source_type = 'correction' AND m.regle = 'h16ter_apport_direction' AND m.source_id = p_ligne::text $$;
CREATE FUNCTION pg_temp.apports(p_ligne bigint) RETURNS bigint LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT count(*) FROM public.tresorerie_mouvements m
      WHERE m.regle = 'h16ter_apport_direction' AND m.source_id = p_ligne::text $$;
-- Une seance de la classe d'enfants : sa paie, sa ligne d'argent, sa fermeture (comme H16-BIS).
CREATE FUNCTION pg_temp.mois_prec() RETURNS date LANGUAGE sql AS
  $$ SELECT (date_trunc('month', (now() AT TIME ZONE 'Europe/Paris')::date) - interval '1 month')::date $$;
CREATE FUNCTION pg_temp.paie(p_seance text) RETURNS bigint LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT m.montant_minor FROM public.tresorerie_mouvements m
      WHERE m.source_type = 'prestation' AND m.source_id = pg_temp.u(p_seance)::text
        AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree' $$;
CREATE FUNCTION pg_temp.fonds(p_seance text) RETURNS public.tresorerie_a_reprendre LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT q FROM public.tresorerie_a_reprendre q
      WHERE q.source_type = 'prestation' AND q.source_id = pg_temp.u(p_seance)::text
        AND q.raison = 'fonds_insuffisants' $$;
CREATE FUNCTION pg_temp.fermer(p_seance text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  ALTER TABLE public.sessions DISABLE TRIGGER sessions_tresorerie_timestamps;
  UPDATE public.sessions SET status = 'preflight' WHERE id = pg_temp.u(p_seance);
  UPDATE public.sessions SET status = 'in_progress' WHERE id = pg_temp.u(p_seance);
  UPDATE public.sessions s
     SET finance_started_at = s.started_at, finance_ended_at = s.ended_at, status = 'ended'
   WHERE s.id = pg_temp.u(p_seance);
  ALTER TABLE public.sessions ENABLE TRIGGER sessions_tresorerie_timestamps;
END $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text, text), pg_temp.ecrire(text), pg_temp.vrai(boolean, text), pg_temp.u(text),
  pg_temp.refuse(text, text, text), pg_temp.dans(jsonb, bigint), pg_temp.n(text), pg_temp.j(text),
  pg_temp.ligne(bigint), pg_temp.manques(), pg_temp.mouvements(), pg_temp.audits(text), pg_temp.solde(text)
  TO authenticated, anon;

-- ------------------------------------------------------------------
-- Personnes, familles, portefeuilles
-- ------------------------------------------------------------------
INSERT INTO auth.users(id, email)
SELECT pg_temp.u(x), 'h16ter-' || x || '@test.invalid'
  FROM unnest(ARRAY['a1','a2','a3','b1','c1','e1','e2']) AS x;
INSERT INTO public.households(id, timezone) VALUES (pg_temp.u('f1'), 'Europe/Paris'), (pg_temp.u('f2'), 'Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x.id), x.mat, x.role::public.app_role,
       CASE WHEN x.role IN ('student', 'guardian') THEN pg_temp.u(x.foyer) END,
       x.prenom, x.nom, (CASE x.role WHEN 'teacher' THEN 'provisional_active' ELSE 'active' END)::public.account_status,
       'female'::public.gender
  FROM (VALUES
   ('a1','H16T-ADM-01','admin','Direction', 'H16TER', NULL),
   ('a3','H16T-ADM-02','admin','Seconde', 'H16TER', NULL),
   ('a2','H16T-CPT-01','accountant','Comptable', 'H16TER', NULL),
   ('b1','H16T-ENS-01','teacher','Titulaire', 'H16TER', NULL),
   ('c1','H16T-TUT-01','guardian','Tutrice', 'Famille-Un', 'f1'),
   ('e1','H16T-ELV-01','student','Eleve A', 'Famille-Un', 'f1'),
   ('e2','H16T-ELV-02','student','Eleve B', 'Payeur-Deux', 'f2')) AS x(id, mat, role, prenom, nom, foyer);
UPDATE public.households SET primary_guardian_id = pg_temp.u('c1') WHERE id = pg_temp.u('f1');
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode)
SELECT pg_temp.u(x), 'minor'::public.student_type, 'standard'::public.interface_mode
  FROM unnest(ARRAY['e1','e2']) AS x;
INSERT INTO public.wallets(id, household_id, currency) VALUES
 (pg_temp.u('d1'), pg_temp.u('f1'), 'USD'), (pg_temp.u('d2'), pg_temp.u('f2'), 'USD');
-- Le telephone de la premiere personne de la direction est abonne aux push ; la seconde n'en a pas.
INSERT INTO public.abonnements_push(profile_id, endpoint, p256dh, auth)
VALUES (pg_temp.u('a1'), 'https://fcm.googleapis.com/fcm/send/h16ter-direction', repeat('B', 87), repeat('a', 22));

SELECT pg_temp.vrai(pg_temp.solde('fonds_clients_engages') = 0 AND pg_temp.solde('tresorerie_libre') = 0
                AND pg_temp.manques() = 0 AND pg_temp.avis('a1') = 0
                AND private.push_marche(pg_temp.u('a1'), 'somme_a_remettre')
                AND NOT private.push_marche(pg_temp.u('a3'), 'somme_a_remettre'),
  'depart : base neuve, caisse et tresorerie libre a zero, aucune somme a remettre ; le push marche pour la premiere personne de la direction, pas pour la seconde');

-- ------------------------------------------------------------------
-- 1. La caisse suffit : aucune ligne
-- ------------------------------------------------------------------
INSERT INTO gestes(etape, n) SELECT 'credit-1', pg_temp.paiement('d1', 5000, 'e1');
INSERT INTO gestes(etape, n) SELECT 'remb-1', pg_temp.rembourser(pg_temp.n('credit-1'), 1000);
SELECT pg_temp.vrai(pg_temp.solde('fonds_clients_engages') = 4000 AND pg_temp.solde('tresorerie_libre') = 0
                AND pg_temp.manques() = 0 AND pg_temp.avis('a1') = 0,
  'remboursement de 10 $, la caisse suffit : aucune somme a remettre');

-- ------------------------------------------------------------------
-- 2. La tresorerie libre complete : aucune ligne
-- ------------------------------------------------------------------
SELECT pg_temp.argent('fonds_clients_engages', 'sortie', 3700, 'vider-2');
SELECT pg_temp.argent('tresorerie_libre', 'entree', 1000, 'libre-2');
INSERT INTO gestes(etape, n) SELECT 'remb-2', pg_temp.rembourser(pg_temp.n('credit-1'), 800);
SELECT pg_temp.vrai(pg_temp.solde('fonds_clients_engages') = 0 AND pg_temp.solde('tresorerie_libre') = 500
                AND pg_temp.manques() = 0 AND pg_temp.avis('a1') = 0 AND pg_temp.avis('a3') = 0,
  'remboursement de 8 $, la caisse n''a que 3 $, la tresorerie libre complete 5 $ : aucune somme a remettre');

-- ------------------------------------------------------------------
-- 3. La tresorerie libre ne suffit pas : une ligne, au montant exact
-- ------------------------------------------------------------------
INSERT INTO gestes(etape, le) SELECT 'avant-3', clock_timestamp();
INSERT INTO gestes(etape, n) SELECT 'remb-3', pg_temp.rembourser(pg_temp.n('credit-1'), 1200);
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM public.tresorerie_mouvements m
           WHERE m.source_type = 'remboursement' AND m.source_id = pg_temp.n('remb-3')::text
             AND m.coffre = 'fonds_clients_engages' AND m.sens = 'sortie' AND m.montant_ref_minor = 1200)
  AND pg_temp.solde('fonds_clients_engages') = 0 AND pg_temp.solde('tresorerie_libre') = -700
  AND pg_temp.manques() = 1
  AND (pg_temp.ligne(pg_temp.n('remb-3'))).manque_ref_minor = 700
  AND (pg_temp.ligne(pg_temp.n('remb-3'))).manque_rembourse_minor = 1200
  AND (pg_temp.ligne(pg_temp.n('remb-3'))).manque_devise = 'USD'
  AND (pg_temp.ligne(pg_temp.n('remb-3'))).manque_foyer = pg_temp.u('f1')
  AND (pg_temp.ligne(pg_temp.n('remb-3'))).manque_constate_le >= (SELECT le FROM gestes WHERE etape = 'avant-3')
  AND (pg_temp.ligne(pg_temp.n('remb-3'))).traite_le IS NULL
  AND (pg_temp.ligne(pg_temp.n('remb-3'))).traite_par IS NULL
  AND (pg_temp.ligne(pg_temp.n('remb-3'))).remise_cle IS NULL
  AND pg_temp.audits('tresorerie_remboursement_manque') = 1,
  'remboursement de 12 $, caisse vide, 5 $ libres : le remboursement part (12 $), une ligne : 7 $ a remettre, le remboursement (12 $), la famille, le moment ; ouverte');
INSERT INTO gestes(etape, n) SELECT 'ligne-1', (pg_temp.ligne(pg_temp.n('remb-3'))).id;
-- L'avis : chaque personne de la direction, cloche ; push la ou le telephone est abonne ; aucun courriel.
SELECT pg_temp.vrai(
  pg_temp.avis('a1') = 1 AND pg_temp.avis('a3') = 1
  AND pg_temp.avis('a2') = 0 AND pg_temp.avis('b1') = 0 AND pg_temp.avis('c1') = 0
  AND (SELECT n.destination = '/admin/finance/paie'
              AND (n.params ->> 'ligne')::bigint = pg_temp.n('ligne-1')
              AND n.params ->> 'source_id' = 'somme_a_remettre:' || pg_temp.n('ligne-1')
              AND n.params ->> 'portee' = 'direction'
              AND n.lu_le IS NULL AND n.ecartee_le IS NULL AND n.foyer_id IS NULL
              AND NOT (n.params ?| ARRAY['famille', 'nom', 'montant', 'manque'])
         FROM public.notifications n WHERE n.evenement = 'somme_a_remettre' AND n.destinataire = pg_temp.u('a1'))
  AND pg_temp.pushs('a1') = 1 AND pg_temp.pushs('a3') = 0
  AND (SELECT s.destination = '/admin/finance/paie' AND s.portee = 'direction' AND s.statut = 'en_attente'
         FROM public.push_sortants s WHERE s.evenement = 'somme_a_remettre' AND s.destinataire = pg_temp.u('a1'))
  AND pg_temp.courriels_direction() = 0,
  'l''avis : les deux personnes de la direction le lisent dans la cloche (le lien mene a la paie des enseignants, ni nom ni montant), la premiere recoit aussi un push ; ni la comptabilite, ni l''enseignant, ni la famille ; aucun courriel');
-- Le plancher rejoue pour le meme remboursement : jamais une seconde ligne, jamais un second avis.
SELECT private.h16bis_couvrir_remboursement(1200, pg_temp.n('remb-3')::text);
SELECT pg_temp.vrai(pg_temp.manques() = 1 AND (pg_temp.ligne(pg_temp.n('remb-3'))).manque_ref_minor = 700
                AND (pg_temp.ligne(pg_temp.n('remb-3'))).id = pg_temp.n('ligne-1')
                AND pg_temp.avis('a1') = 1 AND pg_temp.avis('a3') = 1 AND pg_temp.pushs('a1') = 1,
  'le plancher rejoue pour le meme remboursement : toujours une seule ligne, le meme montant, un seul avis');

-- ------------------------------------------------------------------
-- 4. Une seconde famille, sans responsable : le nom de la personne qui avait paye
-- ------------------------------------------------------------------
INSERT INTO gestes(etape, n) SELECT 'credit-2', pg_temp.paiement('d2', 500, 'e2');
SELECT pg_temp.argent('fonds_clients_engages', 'sortie', 500, 'vider-4');
INSERT INTO gestes(etape, n) SELECT 'remb-4', pg_temp.rembourser(pg_temp.n('credit-2'), 300);
INSERT INTO gestes(etape, n) SELECT 'ligne-2', (pg_temp.ligne(pg_temp.n('remb-4'))).id;
SELECT pg_temp.vrai(pg_temp.manques() = 2 AND pg_temp.solde('tresorerie_libre') = -1000
                AND (pg_temp.ligne(pg_temp.n('remb-4'))).manque_ref_minor = 300
                AND (pg_temp.ligne(pg_temp.n('remb-4'))).manque_foyer = pg_temp.u('f2')
                AND pg_temp.avis('a1') = 2 AND pg_temp.avis('a3') = 2 AND pg_temp.pushs('a1') = 2
                AND EXISTS (SELECT 1 FROM public.notifications n
                             WHERE n.evenement = 'somme_a_remettre' AND n.destinataire = pg_temp.u('a1')
                               AND (n.params ->> 'ligne')::bigint = pg_temp.n('ligne-2'))
                AND pg_temp.courriels_direction() = 0,
  'seconde famille : 3 $ rembourses, tresorerie libre deja sous zero : 3 $ a remettre ; un second avis, pour cette ligne');

-- ------------------------------------------------------------------
-- 5. La liste : la direction et la comptabilite ; personne d'autre ; regarder n'ecrit rien
-- ------------------------------------------------------------------
INSERT INTO gestes(etape, n) SELECT 'audits-avant-lecture', count(*) FROM public.audit_logs;
INSERT INTO gestes(etape, n) SELECT 'mouvements-avant-lecture', pg_temp.mouvements();
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
INSERT INTO gestes(etape, j) SELECT 'liste-direction', public.paie_seances_a_regler();
SELECT pg_temp.qui(pg_temp.u('a2'), 'accountant');
INSERT INTO gestes(etape, j) SELECT 'liste-comptable', public.paie_seances_a_regler();
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai(pg_temp.refuse('SELECT public.paie_seances_a_regler()', '42501'),
  'l''enseignant ne lit pas la liste');
SELECT pg_temp.qui(pg_temp.u('c1'), 'guardian');
SELECT pg_temp.vrai(pg_temp.refuse('SELECT public.paie_seances_a_regler()', '42501'),
  'la famille ne lit pas la liste');
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin', 'aal1');
SELECT pg_temp.vrai(
  (public.paie_seances_a_regler() -> 'manques') = (pg_temp.j('liste-direction') -> 'manques'),
  'la direction lit la liste avant la double verification (comme les seances) ; elle ne peut pas encore decider');
RESET ROLE;
SET LOCAL ROLE anon;
SELECT pg_temp.vrai(pg_temp.refuse('SELECT public.paie_seances_a_regler()', '42501'),
  'anon ne lit pas la liste');
RESET ROLE;
SELECT pg_temp.vrai(
  (pg_temp.j('liste-direction') ->> 'peutDecider')::boolean
  AND jsonb_array_length(pg_temp.j('liste-direction') -> 'manques') = 2
  AND (pg_temp.j('liste-direction') -> 'manques' -> 0 ->> 'id')::bigint = pg_temp.n('ligne-1')
  AND (pg_temp.j('liste-direction') -> 'manques' -> 1 ->> 'id')::bigint = pg_temp.n('ligne-2')
  AND pg_temp.dans(pg_temp.j('liste-direction'), pg_temp.n('ligne-1')) @> jsonb_build_object(
        'remboursementId', pg_temp.n('remb-3')::text,
        'remboursement', jsonb_build_object('mineur', 1200, 'devise', 'USD'),
        'manque', jsonb_build_object('mineur', 700, 'devise', 'USD'),
        'famille', 'Famille-Un', 'etat', 'a_remettre')
  AND (pg_temp.dans(pg_temp.j('liste-direction'), pg_temp.n('ligne-1')) -> 'remisePar') = 'null'::jsonb
  AND (pg_temp.dans(pg_temp.j('liste-direction'), pg_temp.n('ligne-1')) ->> 'le')::timestamptz
        = (pg_temp.ligne(pg_temp.n('remb-3'))).manque_constate_le
  AND pg_temp.dans(pg_temp.j('liste-direction'), pg_temp.n('ligne-2')) @> jsonb_build_object(
        'manque', jsonb_build_object('mineur', 300, 'devise', 'USD'),
        'remboursement', jsonb_build_object('mineur', 300, 'devise', 'USD'),
        'famille', 'Payeur-Deux', 'etat', 'a_remettre'),
  'la direction lit les deux sommes, de la plus ancienne a la plus recente : 7 $ (famille Famille-Un, remboursement de 12 $) et 3 $ (sans responsable : le nom de la personne qui avait paye) ; elle peut decider');
SELECT pg_temp.vrai(
  NOT (pg_temp.j('liste-comptable') ->> 'peutDecider')::boolean
  AND (pg_temp.j('liste-comptable') -> 'manques') = (pg_temp.j('liste-direction') -> 'manques')
  AND (pg_temp.j('liste-direction') -> 'seances') = '[]'::jsonb,
  'la comptabilite lit les memes sommes, sans pouvoir decider ; aucune seance ne s''y melange');
SELECT pg_temp.vrai(
  (SELECT count(*) FROM public.audit_logs) = pg_temp.n('audits-avant-lecture')
  AND pg_temp.mouvements() = pg_temp.n('mouvements-avant-lecture')
  AND pg_temp.manques() = 2
  AND NOT EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre q
                   WHERE q.raison = 'remboursement_manque' AND q.traite_le IS NOT NULL),
  'regarder la liste n''ecrit rien (aucun audit, aucun mouvement, les lignes restent ouvertes)');

-- ------------------------------------------------------------------
-- 6. Le geste refuse : rien n'est ecrit
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin', 'aal1');
SELECT pg_temp.vrai(pg_temp.refuse(format('SELECT public.paie_remboursement_somme_remise(%s, %L::uuid)',
                      pg_temp.n('ligne-1'), gen_random_uuid()), '42501', 'decision_tresorerie_refusee'),
  'la direction sans la double verification : refuse');
SELECT pg_temp.qui(pg_temp.u('a2'), 'accountant');
SELECT pg_temp.vrai(pg_temp.refuse(format('SELECT public.paie_remboursement_somme_remise(%s, %L::uuid)',
                      pg_temp.n('ligne-1'), gen_random_uuid()), '42501', 'decision_tresorerie_refusee'),
  'la comptabilite : refuse (elle lit, elle ne decide pas)');
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai(pg_temp.refuse(format('SELECT public.paie_remboursement_somme_remise(%s, %L::uuid)',
                      pg_temp.n('ligne-1'), gen_random_uuid()), '42501'),
  'l''enseignant : refuse');
SELECT pg_temp.qui(pg_temp.u('c1'), 'guardian');
SELECT pg_temp.vrai(pg_temp.refuse(format('SELECT public.paie_remboursement_somme_remise(%s, %L::uuid)',
                      pg_temp.n('ligne-1'), gen_random_uuid()), '42501'),
  'la famille : refuse');
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT pg_temp.vrai(pg_temp.refuse(format('SELECT public.paie_remboursement_somme_remise(%s, NULL)',
                      pg_temp.n('ligne-1')), '22023', 'ligne_ou_cle_absente')
                AND pg_temp.refuse(format('SELECT public.paie_remboursement_somme_remise(NULL, %L::uuid)',
                      gen_random_uuid()), '22023', 'ligne_ou_cle_absente'),
  'sans ligne ou sans cle : refuse');
SELECT pg_temp.vrai(pg_temp.refuse(format('SELECT public.paie_remboursement_somme_remise(%s, %L::uuid)',
                      999999999, gen_random_uuid()), '22023', 'manque_introuvable'),
  'une ligne qui n''existe pas : refuse');
RESET ROLE;
-- Une ligne de la file qui n'est pas une somme a remettre (une seance) : le geste ne la ferme pas.
SELECT public.x217_mettre_en_file('prestation', pg_temp.u('99')::text, 'duree_indeterminee');
INSERT INTO gestes(etape, n)
SELECT 'ligne-seance', q.id FROM public.tresorerie_a_reprendre q
 WHERE q.source_type = 'prestation' AND q.source_id = pg_temp.u('99')::text;
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT pg_temp.vrai(pg_temp.refuse(format('SELECT public.paie_remboursement_somme_remise(%s, %L::uuid)',
                      pg_temp.n('ligne-seance'), gen_random_uuid()), '22023', 'manque_introuvable'),
  'une ligne de seance n''est pas une somme a remettre : refuse');
RESET ROLE;
SET LOCAL ROLE anon;
SELECT pg_temp.vrai(pg_temp.refuse(format('SELECT public.paie_remboursement_somme_remise(%s, %L::uuid)',
                      pg_temp.n('ligne-1'), gen_random_uuid()), '42501'),
  'anon : refuse');
RESET ROLE;
SELECT pg_temp.vrai(
  pg_temp.audits('tresorerie_remboursement_somme_remise') = 0
  AND (pg_temp.ligne(pg_temp.n('remb-3'))).traite_le IS NULL
  AND (SELECT q.traite_le IS NULL FROM public.tresorerie_a_reprendre q WHERE q.id = pg_temp.n('ligne-seance'))
  AND pg_temp.mouvements() = pg_temp.n('mouvements-avant-lecture'),
  'apres les refus : aucune ligne fermee, aucun audit, aucun mouvement');

-- ------------------------------------------------------------------
-- 7. Une seance dont la paie attend faute d'argent ; "J'ai remis la somme" : l'apport, la
--    ligne fermee, la paie qui repart ; puis rien de plus
-- ------------------------------------------------------------------
-- Cours d'enfants de 60 minutes du mois dernier, politique v2.3.0 (1,90 $ par eleve present
-- et par heure), comme H16-BIS.
ALTER TABLE public.politiques_commerciales DISABLE TRIGGER politiques_commerciales_immuable;
UPDATE public.politiques_commerciales SET date_effet = CASE version
    WHEN 'v1.0.0' THEN DATE '2000-01-01' WHEN 'v2.0.0' THEN DATE '2000-02-01'
    WHEN 'v2.1.0' THEN DATE '2000-03-01' WHEN 'v2.2.0' THEN DATE '2000-04-01'
    WHEN 'v2.3.0' THEN pg_temp.mois_prec() END
 WHERE version IN ('v1.0.0', 'v2.0.0', 'v2.1.0', 'v2.2.0', 'v2.3.0');
ALTER TABLE public.politiques_commerciales ENABLE TRIGGER politiques_commerciales_immuable;
ALTER TABLE public.politique_paie_effet DISABLE TRIGGER politique_paie_effet_immuable;
UPDATE public.politique_paie_effet SET date_effet_paie = pg_temp.mois_prec() WHERE politique_version = 'v2.3.0';
ALTER TABLE public.politique_paie_effet ENABLE TRIGGER politique_paie_effet_immuable;
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
 (pg_temp.u('c9'), pg_temp.u('b1'), 'enfant', 6, 'Classe H16TER enfants', 1, 8, 'Europe/Paris');
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
VALUES (pg_temp.u('71'), pg_temp.u('b1'), pg_temp.mois_prec() + interval '2 days 8 hours',
        pg_temp.mois_prec() + interval '2 days 9 hours', 'planned', pg_temp.u('c9'));
INSERT INTO public.session_participants(session_id, profile_id, role)
VALUES (pg_temp.u('71'), pg_temp.u('e1'), 'student'::public.participant_role);
INSERT INTO public.lesson_reports(session_id, idempotency_key, content, author_profile_id)
VALUES (pg_temp.u('71'), 'h16ter-cahier-71', jsonb_build_object('version', 1, 'eleves', jsonb_build_array()),
        pg_temp.u('b1'));
INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.u('71'), pg_temp.u(x.p), x.t::public.session_event_type,
       pg_temp.mois_prec() + interval '2 days 8 hours' + x.sec * interval '1 second', 'livekit_webhook'
  FROM (VALUES (1, 'b1', 'joined', 0), (2, 'b1', 'left', 3600), (3, 'e1', 'joined', 0), (4, 'e1', 'left', 3600))
       AS x(ordre, p, t, sec)
 ORDER BY x.ordre;
-- De l'argent entre dans la tresorerie libre, pas assez pour la remettre au-dessus de zero.
SELECT pg_temp.argent('tresorerie_libre', 'entree', 600, 'libre-7');
SELECT pg_temp.fermer('71');
SELECT pg_temp.vrai(
  pg_temp.solde('tresorerie_libre') = -400 AND pg_temp.solde('fonds_clients_engages') = 0
  AND pg_temp.paie('71') IS NULL
  AND (pg_temp.fonds('71')).fonds_du_minor = 190 AND (pg_temp.fonds('71')).traite_le IS NULL,
  'le manque : la tresorerie libre est sous zero (-4 $) ; la seance est finie, sa paie (1,90 $) n''est pas ecrite, elle attend faute d''argent');

INSERT INTO gestes(etape, n) SELECT 'mouvements-avant-geste', pg_temp.mouvements();
INSERT INTO gestes(etape, n) SELECT 'libre-avant-geste', pg_temp.solde('tresorerie_libre');
INSERT INTO gestes(etape, n) SELECT 'avis-avant-geste', count(*) FROM public.notifications WHERE evenement = 'somme_a_remettre';
INSERT INTO gestes(etape, j) SELECT 'cle', to_jsonb(gen_random_uuid()::text);
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
INSERT INTO gestes(etape, j)
SELECT 'geste-1', public.paie_remboursement_somme_remise(pg_temp.n('ligne-1'), (pg_temp.j('cle') #>> '{}')::uuid);
RESET ROLE;
SELECT pg_temp.vrai(
  (pg_temp.j('geste-1') ->> 'etat') = 'remise'
  AND (pg_temp.j('geste-1') ->> 'id')::bigint = pg_temp.n('ligne-1')
  AND (pg_temp.j('geste-1') ->> 'deja')::boolean = false
  AND (pg_temp.j('geste-1') ->> 'seancesPayees')::integer = 1
  AND (pg_temp.j('geste-1') ->> 'remisePar') = 'Direction H16TER'
  AND (pg_temp.j('geste-1') ->> 'traiteMotif') =
        'Somme remise par Direction H16TER le '
        || to_char((pg_temp.ligne(pg_temp.n('remb-3'))).traite_le AT TIME ZONE private.bf1_fuseau_comptable(), 'DD/MM/YYYY')
        || ' à '
        || to_char((pg_temp.ligne(pg_temp.n('remb-3'))).traite_le AT TIME ZONE private.bf1_fuseau_comptable(), 'HH24:MI')
        || ' ; apport écrit dans la trésorerie libre.'
  AND (pg_temp.j('geste-1') ->> 'remiseLe')::timestamptz = (pg_temp.ligne(pg_temp.n('remb-3'))).traite_le
  AND (pg_temp.j('geste-1') -> 'manque') = jsonb_build_object('mineur', 700, 'devise', 'USD')
  AND (pg_temp.ligne(pg_temp.n('remb-3'))).traite_par = pg_temp.u('a1')
  AND (pg_temp.ligne(pg_temp.n('remb-3'))).remise_cle = (pg_temp.j('cle') #>> '{}')::uuid
  AND (pg_temp.ligne(pg_temp.n('remb-3'))).manque_apport_id = (pg_temp.apport(pg_temp.n('ligne-1'))).id
  AND (pg_temp.ligne(pg_temp.n('remb-3'))).traite_systeme IS NULL
  AND (pg_temp.ligne(pg_temp.n('remb-3'))).abandon_motif IS NULL
  AND (pg_temp.ligne(pg_temp.n('remb-3'))).manque_ref_minor = 700,
  '« J''ai remis la somme » : la ligne se ferme et dit « Somme remise par Direction H16TER le JJ/MM/AAAA a HH:MI ; apport ecrit dans la tresorerie libre. » (qui, quand, la cle du geste, l''apport)');
SELECT pg_temp.vrai(
  pg_temp.apports(pg_temp.n('ligne-1')) = 1
  AND (SELECT a.coffre = 'tresorerie_libre' AND a.sens = 'entree'
              AND a.montant_minor = 700 AND a.devise = 'USD'
              AND a.montant_ref_minor = 700 AND a.devise_ref = 'USD'
              AND a.source_type = 'correction' AND a.regle = 'h16ter_apport_direction'
              AND a.cree_par = pg_temp.u('a1') AND a.motif IS NOT NULL
              AND a.survenu_le = (pg_temp.ligne(pg_temp.n('remb-3'))).traite_le
         FROM pg_temp.apport(pg_temp.n('ligne-1')) a)
  -- Ce que le geste a ecrit dans la tresorerie libre, hors la paie qui a suivi : l'apport seul.
  AND (SELECT coalesce(sum(CASE WHEN m.sens = 'entree' THEN m.montant_ref_minor ELSE -m.montant_ref_minor END), 0)
         FROM public.tresorerie_mouvements m
        WHERE m.coffre = 'tresorerie_libre' AND m.source_type <> 'prestation'
          AND m.id NOT IN (SELECT t.id FROM public.tresorerie_mouvements t
                            WHERE t.source_type = 'transfert_interne' AND t.source_id = pg_temp.u('71')::text))
      = pg_temp.n('libre-avant-geste') + 700,
  'l''apport : un mouvement entrant de 7 $ (le montant exact de la ligne, rien de saisi) dans la tresorerie libre, ecrit par la direction, au moment du geste ; la tresorerie libre recoit exactement avant + 7 $');
SELECT pg_temp.vrai(
  pg_temp.paie('71') = 190
  AND (pg_temp.fonds('71')).traite_le IS NOT NULL
  AND (pg_temp.fonds('71')).traite_par IS NULL
  AND (pg_temp.fonds('71')).traite_systeme = 'reprise automatique (H16-BIS)'
  AND (pg_temp.fonds('71')).traite_motif =
        'Paie de la séance écrite automatiquement le '
        || to_char(now() AT TIME ZONE private.bf1_fuseau_comptable(), 'DD/MM/YYYY') || ' à '
        || to_char(now() AT TIME ZONE private.bf1_fuseau_comptable(), 'HH24:MI')
        || ', à l''arrivée d''un apport de la direction dans la trésorerie libre.'
  AND (SELECT a.payload ->> 'origineType' = 'apport_direction'
              AND a.payload ->> 'origine' = (pg_temp.apport(pg_temp.n('ligne-1'))).id::text
              AND (a.payload ->> 'montantMineur')::bigint = 190
         FROM public.audit_logs a WHERE a.action = 'tresorerie_seance_reprise_auto' AND a.row_id = pg_temp.u('71')::text)
  AND pg_temp.solde('tresorerie_libre') = pg_temp.n('libre-avant-geste') + 700 - 190
  AND pg_temp.solde('tresorerie_libre') = 110
  AND pg_temp.solde('fonds_clients_engages') = 0,
  'la paie qui attendait repart sans autre geste : 1,90 $ ecrits, sa ligne dit « ecrite automatiquement le ..., a l''arrivee d''un apport de la direction dans la tresorerie libre » ; la tresorerie libre : -4 $ + 7 $ - 1,90 $ = 1,10 $');
SELECT pg_temp.vrai(
  pg_temp.audits('tresorerie_remboursement_somme_remise') = 1
  AND (SELECT a.table_name = 'tresorerie_a_reprendre' AND a.row_id = pg_temp.n('ligne-1')::text
              AND (a.payload ->> 'manqueMineur')::bigint = 700 AND a.payload ->> 'devise' = 'USD'
              AND a.payload ->> 'remboursement' = pg_temp.n('remb-3')::text
              AND a.payload ->> 'cle' = (pg_temp.j('cle') #>> '{}')
              AND a.payload ->> 'apport' = (pg_temp.apport(pg_temp.n('ligne-1'))).id::text
         FROM public.audit_logs a WHERE a.action = 'tresorerie_remboursement_somme_remise')
  AND (SELECT count(*) FROM public.notifications WHERE evenement = 'somme_a_remettre') = pg_temp.n('avis-avant-geste'),
  'une ligne d''audit (7 $, le remboursement, la cle, l''apport) ; le geste n''ajoute aucun avis');

INSERT INTO gestes(etape, n) SELECT 'mouvements-apres-geste', pg_temp.mouvements();
INSERT INTO gestes(etape, n) SELECT 'reprises-apres-geste', count(*) FROM public.audit_logs WHERE action = 'tresorerie_seance_reprise_auto';
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
INSERT INTO gestes(etape, j)
SELECT 'geste-2', public.paie_remboursement_somme_remise(pg_temp.n('ligne-1'), (pg_temp.j('cle') #>> '{}')::uuid);
-- Une autre personne de la direction, une autre cle (deux telephones, deux appuis).
SELECT pg_temp.qui(pg_temp.u('a3'), 'admin');
INSERT INTO gestes(etape, j)
SELECT 'geste-3', public.paie_remboursement_somme_remise(pg_temp.n('ligne-1'), gen_random_uuid());
RESET ROLE;
SELECT pg_temp.vrai(
  (pg_temp.j('geste-2') ->> 'deja')::boolean AND (pg_temp.j('geste-3') ->> 'deja')::boolean
  AND (pg_temp.j('geste-2') - 'deja') = (pg_temp.j('geste-1') - 'deja' - 'seancesPayees')
  AND (pg_temp.j('geste-3') - 'deja') = (pg_temp.j('geste-1') - 'deja' - 'seancesPayees')
  AND (pg_temp.j('geste-3') ->> 'remisePar') = 'Direction H16TER'
  AND (pg_temp.j('geste-3') ->> 'remiseLe') = (pg_temp.j('geste-1') ->> 'remiseLe')
  AND (pg_temp.j('geste-3') ->> 'etat') = 'remise'
  AND pg_temp.audits('tresorerie_remboursement_somme_remise') = 1
  AND (pg_temp.ligne(pg_temp.n('remb-3'))).remise_cle = (pg_temp.j('cle') #>> '{}')::uuid
  AND (pg_temp.ligne(pg_temp.n('remb-3'))).traite_par = pg_temp.u('a1')
  AND pg_temp.apports(pg_temp.n('ligne-1')) = 1
  AND pg_temp.manques() = 2
  AND pg_temp.mouvements() = pg_temp.n('mouvements-apres-geste')
  AND pg_temp.solde('tresorerie_libre') = 110
  AND (SELECT count(*) FROM public.audit_logs WHERE action = 'tresorerie_seance_reprise_auto') = pg_temp.n('reprises-apres-geste')
  AND (SELECT count(*) FROM public.notifications WHERE evenement = 'somme_a_remettre') = pg_temp.n('avis-avant-geste'),
  'rejoue (meme cle, puis une autre personne avec une autre cle) : pas d''erreur, « deja remise » par Direction H16TER, a la meme heure ; rien de plus (ni apport, ni audit, ni ligne, ni paie, ni avis)');

-- ------------------------------------------------------------------
-- 8. La ligne fermee ne revient plus ; aucun autre circuit ne ferme une ligne ouverte
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
INSERT INTO gestes(etape, j) SELECT 'liste-apres', public.paie_seances_a_regler();
SELECT pg_temp.vrai(pg_temp.refuse(format('SELECT public.abandonner_reprise_tresorerie(%s, %L)',
                      pg_temp.n('ligne-2'), 'La direction abandonne cette somme.'), '23514', 'manque_check'),
  'abandonner la ligne par son numero : refuse par la contrainte (un seul circuit pour la fermer)');
SELECT pg_temp.vrai(pg_temp.refuse(format('SELECT public.decider_tresorerie_montant(%s, 300, %L)',
                      pg_temp.n('ligne-2'), 'USD'), '22023', 'decision_tresorerie_introuvable'),
  'fixer un montant sur la ligne : refuse (elle n''est pas une seance)');
INSERT INTO gestes(etape, n)
SELECT 'ecriture-directe', pg_temp.ecrire(format('UPDATE public.tresorerie_a_reprendre SET traite_le = now() WHERE id = %s',
                                                pg_temp.n('ligne-2')));
INSERT INTO gestes(etape, n) SELECT 'reprise-groupee', public.reprendre_alimentation_tresorerie();
RESET ROLE;
SELECT pg_temp.vrai(
  pg_temp.dans(pg_temp.j('liste-apres'), pg_temp.n('ligne-1')) IS NULL
  AND jsonb_array_length(pg_temp.j('liste-apres') -> 'manques') = 1
  AND (pg_temp.dans(pg_temp.j('liste-apres'), pg_temp.n('ligne-2')) ->> 'etat') = 'a_remettre',
  'la ligne fermee ne revient plus dans la liste ; l''autre somme y reste');
SELECT pg_temp.vrai(
  (pg_temp.ligne(pg_temp.n('remb-4'))).traite_le IS NULL
  AND (pg_temp.ligne(pg_temp.n('remb-4'))).abandon_motif IS NULL
  AND (pg_temp.ligne(pg_temp.n('remb-4'))).decide_par IS NULL
  AND pg_temp.n('ecriture-directe') <= 0
  AND pg_temp.audits('tresorerie_remboursement_somme_remise') = 1,
  'ni l''abandon, ni un montant, ni une ecriture directe, ni la reprise groupee ne ferment la ligne ouverte');

-- La contrainte de la file : une ligne de manque porte ce qu'elle doit, et rien d'autre.
SELECT pg_temp.vrai(
  pg_temp.refuse($q$INSERT INTO public.tresorerie_a_reprendre(source_type, source_id, raison, manque_ref_minor,
                      manque_rembourse_minor, manque_devise, manque_constate_le)
                    VALUES ('remboursement', 'h16ter-sans-famille', 'remboursement_manque', 10, 10, 'USD', now())$q$,
                 '23514', 'manque_check')
  AND pg_temp.refuse(format($q$INSERT INTO public.tresorerie_a_reprendre(source_type, source_id, raison, manque_ref_minor,
                      manque_rembourse_minor, manque_devise, manque_foyer, manque_constate_le)
                    VALUES ('remboursement', 'h16ter-zero', 'remboursement_manque', 0, 10, 'USD', %L, now())$q$,
                    pg_temp.u('f1')), '23514', 'manque_check')
  AND pg_temp.refuse(format($q$UPDATE public.tresorerie_a_reprendre SET traite_le = now(), traite_par = %L,
                      traite_motif = 'sans cle' WHERE id = %s$q$, pg_temp.u('a1'), pg_temp.n('ligne-2')),
                    '23514', 'manque_check')
  AND pg_temp.refuse(format($q$UPDATE public.tresorerie_a_reprendre SET traite_le = now(), traite_par = %L,
                      traite_motif = 'sans apport', remise_cle = gen_random_uuid() WHERE id = %s$q$,
                      pg_temp.u('a1'), pg_temp.n('ligne-2')), '23514', 'manque_check')
  AND pg_temp.refuse(format($q$UPDATE public.tresorerie_a_reprendre SET manque_ref_minor = 5 WHERE id = %s$q$,
                    pg_temp.n('ligne-seance')), '23514', 'manque_check'),
  'la contrainte : une somme a remettre a sa famille et un montant positif ; fermee, elle porte la cle du geste et son apport ; une autre ligne ne porte pas de manque');

-- La seconde somme se ferme a son tour (aucune paie n'attend) : la tresorerie libre monte de
-- son montant exact ; la liste est vide.
INSERT INTO gestes(etape, n) SELECT 'libre-avant-geste-2', pg_temp.solde('tresorerie_libre');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a3'), 'admin');
INSERT INTO gestes(etape, j)
SELECT 'geste-ligne-2', public.paie_remboursement_somme_remise(pg_temp.n('ligne-2'), gen_random_uuid());
INSERT INTO gestes(etape, j) SELECT 'liste-vide', public.paie_seances_a_regler();
RESET ROLE;
SELECT pg_temp.vrai((pg_temp.j('liste-vide') -> 'manques') = '[]'::jsonb
                AND (pg_temp.j('liste-vide') -> 'seances') = '[]'::jsonb
                AND NOT (pg_temp.j('geste-ligne-2') ->> 'deja')::boolean
                AND (pg_temp.j('geste-ligne-2') ->> 'seancesPayees')::integer = 0
                AND (pg_temp.j('geste-ligne-2') ->> 'remisePar') = 'Seconde H16TER'
                AND pg_temp.solde('tresorerie_libre') = pg_temp.n('libre-avant-geste-2') + 300
                AND pg_temp.apports(pg_temp.n('ligne-2')) = 1
                AND (pg_temp.apport(pg_temp.n('ligne-2'))).montant_ref_minor = 300
                AND (pg_temp.apport(pg_temp.n('ligne-2'))).cree_par = pg_temp.u('a3')
                AND (pg_temp.ligne(pg_temp.n('remb-4'))).manque_apport_id = (pg_temp.apport(pg_temp.n('ligne-2'))).id
                AND pg_temp.audits('tresorerie_remboursement_somme_remise') = 2
                AND pg_temp.manques() = 2,
  'la seconde somme remise par la seconde personne de la direction : la tresorerie libre monte de 3 $ exactement (avant + 3 $), un apport de 3 $ ; la liste est vide ; les deux lignes restent dans la file, fermees');

-- ------------------------------------------------------------------
-- 9. Les droits
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(NOT EXISTS (
    SELECT 1 FROM unnest(ARRAY[
      'private.h16bis_couvrir_remboursement(bigint,text)', 'private.h16bis_reprendre_paies(uuid,text)',
      'private.h16ter_manque_json(bigint)']) f,
      unnest(ARRAY['anon', 'authenticated', 'service_role', 'agent_ro']) r
     WHERE has_function_privilege(r, f, 'EXECUTE'))
  AND NOT EXISTS (
    SELECT 1 FROM unnest(ARRAY[
      'public.paie_seances_a_regler()', 'public.paie_remboursement_somme_remise(bigint,uuid)']) f,
      unnest(ARRAY['anon', 'service_role', 'agent_ro']) r
     WHERE has_function_privilege(r, f, 'EXECUTE'))
  AND has_function_privilege('authenticated', 'public.paie_seances_a_regler()', 'EXECUTE')
  AND has_function_privilege('authenticated', 'public.paie_remboursement_somme_remise(bigint,uuid)', 'EXECUTE')
  AND (SELECT bool_and(p.prosecdef AND p.proconfig @> ARRAY['search_path=""'])
         FROM pg_proc p WHERE p.oid IN ('private.h16bis_couvrir_remboursement(bigint,text)'::regprocedure,
                                        'private.h16bis_reprendre_paies(uuid,text)'::regprocedure,
                                        'private.h16ter_manque_json(bigint)'::regprocedure,
                                        'public.paie_seances_a_regler()'::regprocedure,
                                        'public.paie_remboursement_somme_remise(bigint,uuid)'::regprocedure)),
  'droits : le plancher et la lecture d''une ligne au serveur seulement ; la liste et le geste a un compte connecte (la garde dit qui), jamais a anon ni a agent_ro');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT pg_temp.vrai(pg_temp.refuse(format('SELECT private.h16ter_manque_json(%s)', pg_temp.n('ligne-1')), '42501')
                AND pg_temp.refuse('SELECT private.h16bis_couvrir_remboursement(1, ''x'')', '42501')
                AND pg_temp.refuse(format('SELECT private.h16bis_reprendre_paies(%L::uuid, ''apport_direction'')',
                                          gen_random_uuid()), '42501'),
  'meme la direction n''appelle pas les fonctions du serveur directement');
RESET ROLE;

\o
SELECT 'H16TER OK scenarios_h16ter_manque_remboursement : la somme qui manque a un remboursement est a remettre, la direction en est avertie (cloche et push, sans courriel), et « J''ai remis la somme » ecrit l''apport une fois, puis la paie qui attendait repart' AS resultat;
ROLLBACK;
