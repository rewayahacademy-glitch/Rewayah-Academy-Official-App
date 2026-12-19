-- H16-TER (19/12/2026, migration 20261221200000) : la somme qui manque a un remboursement
-- devient une ligne de la file de la direction ("Seances a decider"), avec un seul geste :
-- "J'ai remis la somme". Carte : docs/current/HARMONISATION-2026-12-17/H16TER-MANQUE-REMBOURSEMENT.md.
--
--  1. la caisse suffit : aucune ligne
--  2. la tresorerie libre complete : aucune ligne
--  3. la tresorerie libre ne suffit pas : le remboursement part, une ligne au montant exact
--     (manque, remboursement, famille, moment) ; une seule ligne par remboursement
--  4. une seconde famille (sans responsable) : sa ligne porte le nom de la personne qui avait paye
--  5. la liste : la direction et la comptabilite la lisent (seule la direction decide) ;
--     refusee a l'enseignant, a la famille, a anon ; regarder n'ecrit rien
--  6. le geste refuse : sans la double verification, a la comptabilite, a l'enseignant, a anon,
--     sans cle, sur une ligne qui n'est pas une somme a remettre ; rien n'est ecrit
--  7. "J'ai remis la somme" : la ligne se ferme (qui, quand, la phrase, la cle), une ligne
--     d'audit, aucun mouvement d'argent ; rejoue (meme cle ou non) : pas d'erreur, rien de plus
--  8. la ligne fermee ne revient plus ; les autres circuits ne ferment pas une ligne ouverte
--     (abandon par numero, ecriture directe, reprise groupee) ; la contrainte de la file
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
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text, text), pg_temp.ecrire(text), pg_temp.vrai(boolean, text), pg_temp.u(text),
  pg_temp.refuse(text, text, text), pg_temp.dans(jsonb, bigint), pg_temp.n(text), pg_temp.j(text),
  pg_temp.ligne(bigint), pg_temp.manques(), pg_temp.mouvements(), pg_temp.audits(text), pg_temp.solde(text)
  TO authenticated, anon;

-- ------------------------------------------------------------------
-- Personnes, familles, portefeuilles
-- ------------------------------------------------------------------
INSERT INTO auth.users(id, email)
SELECT pg_temp.u(x), 'h16ter-' || x || '@test.invalid'
  FROM unnest(ARRAY['a1','a2','b1','c1','e1','e2']) AS x;
INSERT INTO public.households(id, timezone) VALUES (pg_temp.u('f1'), 'Europe/Paris'), (pg_temp.u('f2'), 'Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x.id), x.mat, x.role::public.app_role,
       CASE WHEN x.role IN ('student', 'guardian') THEN pg_temp.u(x.foyer) END,
       x.prenom, x.nom, (CASE x.role WHEN 'teacher' THEN 'provisional_active' ELSE 'active' END)::public.account_status,
       'female'::public.gender
  FROM (VALUES
   ('a1','H16T-ADM-01','admin','Direction', 'H16TER', NULL),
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

SELECT pg_temp.vrai(pg_temp.solde('fonds_clients_engages') = 0 AND pg_temp.solde('tresorerie_libre') = 0
                AND pg_temp.manques() = 0,
  'depart : base neuve, caisse et tresorerie libre a zero, aucune somme a remettre');

-- ------------------------------------------------------------------
-- 1. La caisse suffit : aucune ligne
-- ------------------------------------------------------------------
INSERT INTO gestes(etape, n) SELECT 'credit-1', pg_temp.paiement('d1', 5000, 'e1');
INSERT INTO gestes(etape, n) SELECT 'remb-1', pg_temp.rembourser(pg_temp.n('credit-1'), 1000);
SELECT pg_temp.vrai(pg_temp.solde('fonds_clients_engages') = 4000 AND pg_temp.solde('tresorerie_libre') = 0
                AND pg_temp.manques() = 0,
  'remboursement de 10 $, la caisse suffit : aucune somme a remettre');

-- ------------------------------------------------------------------
-- 2. La tresorerie libre complete : aucune ligne
-- ------------------------------------------------------------------
SELECT pg_temp.argent('fonds_clients_engages', 'sortie', 3700, 'vider-2');
SELECT pg_temp.argent('tresorerie_libre', 'entree', 1000, 'libre-2');
INSERT INTO gestes(etape, n) SELECT 'remb-2', pg_temp.rembourser(pg_temp.n('credit-1'), 800);
SELECT pg_temp.vrai(pg_temp.solde('fonds_clients_engages') = 0 AND pg_temp.solde('tresorerie_libre') = 500
                AND pg_temp.manques() = 0,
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
-- Le plancher rejoue pour le meme remboursement : jamais une seconde ligne.
SELECT private.h16bis_couvrir_remboursement(1200, pg_temp.n('remb-3')::text);
SELECT pg_temp.vrai(pg_temp.manques() = 1 AND (pg_temp.ligne(pg_temp.n('remb-3'))).manque_ref_minor = 700
                AND (pg_temp.ligne(pg_temp.n('remb-3'))).id = pg_temp.n('ligne-1'),
  'le plancher rejoue pour le meme remboursement : toujours une seule ligne, le meme montant');

-- ------------------------------------------------------------------
-- 4. Une seconde famille, sans responsable : le nom de la personne qui avait paye
-- ------------------------------------------------------------------
INSERT INTO gestes(etape, n) SELECT 'credit-2', pg_temp.paiement('d2', 500, 'e2');
SELECT pg_temp.argent('fonds_clients_engages', 'sortie', 500, 'vider-4');
INSERT INTO gestes(etape, n) SELECT 'remb-4', pg_temp.rembourser(pg_temp.n('credit-2'), 300);
INSERT INTO gestes(etape, n) SELECT 'ligne-2', (pg_temp.ligne(pg_temp.n('remb-4'))).id;
SELECT pg_temp.vrai(pg_temp.manques() = 2 AND pg_temp.solde('tresorerie_libre') = -1000
                AND (pg_temp.ligne(pg_temp.n('remb-4'))).manque_ref_minor = 300
                AND (pg_temp.ligne(pg_temp.n('remb-4'))).manque_foyer = pg_temp.u('f2'),
  'seconde famille : 3 $ rembourses, tresorerie libre deja sous zero : 3 $ a remettre');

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
-- 7. "J'ai remis la somme" : ferme une fois, puis rien de plus
-- ------------------------------------------------------------------
INSERT INTO gestes(etape, n) SELECT 'mouvements-avant-geste', pg_temp.mouvements();
INSERT INTO gestes(etape, j) SELECT 'cle', to_jsonb(gen_random_uuid()::text);
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
INSERT INTO gestes(etape, j)
SELECT 'geste-1', public.paie_remboursement_somme_remise(pg_temp.n('ligne-1'), (pg_temp.j('cle') #>> '{}')::uuid);
RESET ROLE;
SELECT pg_temp.vrai(
  (pg_temp.j('geste-1') ->> 'etat') = 'remise'
  AND (pg_temp.j('geste-1') ->> 'id')::bigint = pg_temp.n('ligne-1')
  AND (pg_temp.j('geste-1') ->> 'remisePar') = 'Direction H16TER'
  AND (pg_temp.j('geste-1') ->> 'traiteMotif') =
        'Somme remise par Direction H16TER le '
        || to_char((pg_temp.ligne(pg_temp.n('remb-3'))).traite_le AT TIME ZONE private.bf1_fuseau_comptable(), 'DD/MM/YYYY')
        || ' à '
        || to_char((pg_temp.ligne(pg_temp.n('remb-3'))).traite_le AT TIME ZONE private.bf1_fuseau_comptable(), 'HH24:MI') || '.'
  AND (pg_temp.j('geste-1') ->> 'remiseLe')::timestamptz = (pg_temp.ligne(pg_temp.n('remb-3'))).traite_le
  AND (pg_temp.j('geste-1') -> 'manque') = jsonb_build_object('mineur', 700, 'devise', 'USD')
  AND (pg_temp.ligne(pg_temp.n('remb-3'))).traite_par = pg_temp.u('a1')
  AND (pg_temp.ligne(pg_temp.n('remb-3'))).remise_cle = (pg_temp.j('cle') #>> '{}')::uuid
  AND (pg_temp.ligne(pg_temp.n('remb-3'))).traite_systeme IS NULL
  AND (pg_temp.ligne(pg_temp.n('remb-3'))).abandon_motif IS NULL
  AND (pg_temp.ligne(pg_temp.n('remb-3'))).manque_ref_minor = 700,
  '« J''ai remis la somme » : la ligne se ferme et dit « Somme remise par Direction H16TER le JJ/MM/AAAA a HH:MI. » (qui, quand, la cle du geste)');
SELECT pg_temp.vrai(
  pg_temp.audits('tresorerie_remboursement_somme_remise') = 1
  AND (SELECT a.table_name = 'tresorerie_a_reprendre' AND a.row_id = pg_temp.n('ligne-1')::text
              AND (a.payload ->> 'manqueMineur')::bigint = 700 AND a.payload ->> 'devise' = 'USD'
              AND a.payload ->> 'remboursement' = pg_temp.n('remb-3')::text
              AND a.payload ->> 'cle' = (pg_temp.j('cle') #>> '{}')
         FROM public.audit_logs a WHERE a.action = 'tresorerie_remboursement_somme_remise')
  AND pg_temp.mouvements() = pg_temp.n('mouvements-avant-geste')
  AND pg_temp.solde('tresorerie_libre') = -1000 AND pg_temp.solde('fonds_clients_engages') = 0,
  'une ligne d''audit (7 $, le remboursement, la cle) ; aucun mouvement d''argent n''est ecrit : le geste constate');

SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
INSERT INTO gestes(etape, j)
SELECT 'geste-2', public.paie_remboursement_somme_remise(pg_temp.n('ligne-1'), (pg_temp.j('cle') #>> '{}')::uuid);
INSERT INTO gestes(etape, j)
SELECT 'geste-3', public.paie_remboursement_somme_remise(pg_temp.n('ligne-1'), gen_random_uuid());
RESET ROLE;
SELECT pg_temp.vrai(
  pg_temp.j('geste-2') = pg_temp.j('geste-1') AND pg_temp.j('geste-3') = pg_temp.j('geste-1')
  AND pg_temp.audits('tresorerie_remboursement_somme_remise') = 1
  AND (pg_temp.ligne(pg_temp.n('remb-3'))).remise_cle = (pg_temp.j('cle') #>> '{}')::uuid
  AND pg_temp.manques() = 2
  AND pg_temp.mouvements() = pg_temp.n('mouvements-avant-geste'),
  'rejoue (meme cle, puis une autre) : pas d''erreur, la meme reponse, rien de plus (ni audit, ni ligne, ni mouvement)');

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
  AND pg_temp.refuse(format($q$UPDATE public.tresorerie_a_reprendre SET manque_ref_minor = 5 WHERE id = %s$q$,
                    pg_temp.n('ligne-seance')), '23514', 'manque_check'),
  'la contrainte : une somme a remettre a sa famille et un montant positif ; fermee, elle porte la cle du geste ; une autre ligne ne porte pas de manque');

-- La seconde somme se ferme a son tour : la liste est vide.
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT public.paie_remboursement_somme_remise(pg_temp.n('ligne-2'), gen_random_uuid());
INSERT INTO gestes(etape, j) SELECT 'liste-vide', public.paie_seances_a_regler();
RESET ROLE;
SELECT pg_temp.vrai((pg_temp.j('liste-vide') -> 'manques') = '[]'::jsonb
                AND pg_temp.audits('tresorerie_remboursement_somme_remise') = 2
                AND pg_temp.manques() = 2,
  'la seconde somme remise : la liste est vide ; les deux lignes restent dans la file, fermees');

-- ------------------------------------------------------------------
-- 9. Les droits
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(NOT EXISTS (
    SELECT 1 FROM unnest(ARRAY[
      'private.h16bis_couvrir_remboursement(bigint,text)', 'private.h16ter_manque_json(bigint)']) f,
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
                                        'private.h16ter_manque_json(bigint)'::regprocedure,
                                        'public.paie_seances_a_regler()'::regprocedure,
                                        'public.paie_remboursement_somme_remise(bigint,uuid)'::regprocedure)),
  'droits : le plancher et la lecture d''une ligne au serveur seulement ; la liste et le geste a un compte connecte (la garde dit qui), jamais a anon ni a agent_ro');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT pg_temp.vrai(pg_temp.refuse(format('SELECT private.h16ter_manque_json(%s)', pg_temp.n('ligne-1')), '42501')
                AND pg_temp.refuse('SELECT private.h16bis_couvrir_remboursement(1, ''x'')', '42501'),
  'meme la direction n''appelle pas les fonctions du serveur directement');
RESET ROLE;

\o
SELECT 'H16TER OK scenarios_h16ter_manque_remboursement : la somme qui manque a un remboursement est a remettre, dans la liste de la direction, et se ferme une fois' AS resultat;
ROLLBACK;
