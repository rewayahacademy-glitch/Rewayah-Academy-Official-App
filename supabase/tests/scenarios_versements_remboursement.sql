-- VERSEMENTS AUX ENSEIGNANTS ET REMBOURSEMENT D'UNE FAMILLE (25/12/2026) : l'un pendant l'autre.
-- Le mois dernier est terminé. Chaque enseignante a une élève ; la famille a payé ; deux séances tenues, une élève venue,
-- puis absente : 1,90 $ + 0,95 $. La famille est remboursée en entier et l'élève sort, à chaque étape du versement.
--   1 le montage ; 2 rien ne bouge pour l'enseignante ; 3 le versement va au bout, une seule fois ; 4 « À valider » ;
--   5 la seule exception, qui n'est pas du ressort des versements : une séance dont la paie n'était pas encore écrite,
--   faute d'argent dans la caisse des familles, s'écrit selon l'état du mois au moment où elle s'écrit (S1c).
-- Une transaction annulée à la fin. Aucune donnée réelle, aucun appel à un prestataire : Stripe est joué par la base.
\set ON_ERROR_STOP 1
\o /dev/null

\ir _versements_outils.sql
BEGIN;
SET LOCAL client_min_messages = warning;
SET CONSTRAINTS ALL IMMEDIATE;
\ir _paiement_fixtures.sql
\ir _paie_fixtures.sql
SELECT pg_temp.poser();
SELECT pg_temp.ouvrir();

-- La paie en vigueur (v2.3.0) vaut dès le mois dernier.
CREATE FUNCTION essai.dernier() RETURNS date LANGUAGE sql AS $$ SELECT (essai.mois() - interval '1 month')::date $$;
ALTER TABLE public.politiques_commerciales DISABLE TRIGGER politiques_commerciales_immuable;
UPDATE public.politiques_commerciales SET date_effet = essai.dernier() WHERE version = 'v2.3.0';
ALTER TABLE public.politiques_commerciales ENABLE TRIGGER politiques_commerciales_immuable;
ALTER TABLE public.politique_paie_effet DISABLE TRIGGER politique_paie_effet_immuable;
UPDATE public.politique_paie_effet SET date_effet_paie = essai.dernier() WHERE politique_version = 'v2.3.0';
ALTER TABLE public.politique_paie_effet ENABLE TRIGGER politique_paie_effet_immuable;

-- Une séance du mois dernier, il y a p_jours jours avant ce mois-ci, avec son cahier : elle est payable.
CREATE FUNCTION pg_temp.tenir(n int, i int, p_jours int, p_present boolean) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.tenir(n, i, essai.mois() - p_jours, p_present);
  INSERT INTO public.lesson_reports(session_id, idempotency_key, content, author_profile_id)
  VALUES (essai.seance_id(n, i), 'vr-' || n || '-' || i, '{"eleves": []}', essai.prof(n));
END $$;
-- L'argent des familles arrive ou sort, sans passer par une famille.
CREATE FUNCTION pg_temp.caisse(p_sens text, p_montant bigint, p_nom text) RETURNS void LANGUAGE sql AS $$
  INSERT INTO public.tresorerie_mouvements (coffre, sens, montant_minor, devise, montant_ref_minor, devise_ref, survenu_le,
                                           source_type, regle, source_id)
  VALUES ('fonds_clients_engages', p_sens, p_montant, 'USD', p_montant, 'USD', now(),
          CASE p_sens WHEN 'entree' THEN 'encaissement' ELSE 'remboursement' END, 'fixture_vr', p_nom) $$;

-- Les familles 1 à 8 paient le mois dernier et celui-ci : 110 $.
SELECT essai.creer_foyer(n), essai.creer_eleve(n, 1, 'doit', 'ordinaire') FROM generate_series(1, 8) n;
SELECT essai.vrai(private.fac_emettre_facture(essai.eleve(n), essai.dernier(), NULL), 'facture du mois dernier') FROM generate_series(1, 8) n;
CREATE TEMP TABLE payees AS SELECT n, essai.regler(n, 'cs_vr_' || n) AS commande FROM generate_series(1, 8) n;
INSERT INTO public.versement_beneficiaires(enseignant_id, voie, environnement, reference_prestataire, reference_moyen,
                                           pays, devise, quatre_derniers, etat_prestataire, valide_par, valide_le)
SELECT essai.prof(n), 'stripe', 'reel', 'compte_vr_' || n, 'moyen_vr_' || n, 'SN', 'XOF', '0001', 'pret', pg_temp.id('a1'), now()
  FROM generate_series(1, 8) n;
SELECT pg_temp.tenir(n, 1, 10, true) FROM generate_series(1, 8) n;
SELECT pg_temp.tenir(n, 2, 9, false) FROM generate_series(1, 6) n;
-- Pour 7 et 8, la caisse des familles est vide : deux séances de plus attendent l'argent (élève venue, puis absente).
SELECT pg_temp.caisse('sortie', private.h16_solde_ref('fonds_clients_engages'), 'vr-vider');
SELECT pg_temp.tenir(n, 2, 9, true), pg_temp.tenir(n, 3, 8, false) FROM generate_series(7, 8) n;

-- Ce qu'il reste à verser à chaque enseignante, comme la direction le lit : « 1=285, 2=285 ».
CREATE FUNCTION pg_temp.restes(VARIADIC p int[]) RETURNS text LANGUAGE sql AS $$
  SELECT string_agg(n || '=' || (x ->> 'resteMineur'), ', ' ORDER BY n)
    FROM pg_catalog.jsonb_array_elements(private.versement_reste_du(essai.dernier()) -> 'enseignants') x
    JOIN unnest(p) n ON essai.prof(n)::text = x ->> 'enseignantId' $$;
CREATE FUNCTION pg_temp.direction() RETURNS void LANGUAGE sql AS $$ SELECT essai.qui(pg_temp.id('a1'), 'admin', NULL) $$;
-- Ce que l'enseignante lit de son mois.
CREATE FUNCTION pg_temp.page(n int) RETURNS jsonb LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.qui(essai.prof(n), 'teacher', NULL);
  RETURN public.mes_revenus_enseignant(essai.dernier());
END $$;
CREATE FUNCTION pg_temp.preparer_pour(n int, p_cle text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.par('ac', 'accountant', pg_catalog.format('SELECT public.versement_ordre_preparer(%L, %L, ''stripe'', %L, NULL)',
    essai.prof(n), essai.dernier(), pg_temp.id(p_cle))) $$;
CREATE FUNCTION pg_temp.valider(p_ordre jsonb, p_cle text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.par('a1', 'admin', pg_temp.decider(p_ordre, 'valider', p_cle)) $$;
CREATE FUNCTION pg_temp.commencer(p_ordre jsonb) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.par('ac', 'accountant', pg_catalog.format('SELECT public.versement_ordre_commencer(%L, false)', p_ordre ->> 'id')) $$;
CREATE FUNCTION pg_temp.noter_envoi(p_ordre jsonb, p_cle text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.par('ac', 'accountant', pg_catalog.format('SELECT public.versement_ordre_noter_envoi(%L, %L, ''VRT-VR'', %L)',
    p_ordre ->> 'id', (now() AT TIME ZONE 'UTC')::date, pg_temp.id(p_cle))) $$;
CREATE FUNCTION pg_temp.etat(p_ordre jsonb) RETURNS text LANGUAGE sql AS $$
  SELECT etat || ' ' || montant_minor FROM public.versement_ordres WHERE id = (p_ordre ->> 'id')::uuid $$;
CREATE FUNCTION pg_temp.verse_a(n int) RETURNS text LANGUAGE sql AS $$
  SELECT count(*) || '/' || coalesce(sum(montant_minor), 0) FROM public.versements_paie
   WHERE enseignant_id = essai.prof(n) AND annule_le IS NULL $$;
-- La direction rend tout à la famille n, l'élève sort ; puis la banque confirme.
CREATE FUNCTION pg_temp.paiement_de(p_n int) RETURNS bigint LANGUAGE sql AS $$
  SELECT a.entry_id FROM public.commandes_recharge_allocations a JOIN payees p ON p.commande = a.commande_id WHERE p.n = p_n $$;
CREATE FUNCTION pg_temp.rendre(p_n int) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE
  v jsonb := pg_temp.par('a1', 'admin', pg_catalog.format(
    'SELECT public.remboursement_rendre(%s, 11000, ''autre'', ''Départ.'', false, NULL, %L)', pg_temp.paiement_de(p_n), gen_random_uuid()));
BEGIN
  IF v ? 'refus' THEN RAISE EXCEPTION 'VERSEMENTS ROUGE : remboursement % : %', p_n, v; END IF;
  RETURN essai.rembourser((SELECT commande FROM payees WHERE n = p_n), 11000, 'vr' || p_n) = 'rembourse';
END $$;

-- ------------------------------------------------------------------
-- 1. Le montage
-- ------------------------------------------------------------------
SELECT pg_temp.direction();
SELECT pg_temp.vrai((SELECT bool_and(essai.paie(n, 1) = 190 AND essai.paie(n, 2) = 95) FROM generate_series(1, 6) n)
  AND pg_temp.restes(1, 2, 3, 4, 5, 6) = '1=285, 2=285, 3=285, 4=285, 5=285, 6=285',
  '1.1 élève venue 1,90 $, élève absente d''un mois payé 0,95 $ : il reste 2,85 $ à verser à chaque enseignante');
SELECT pg_temp.vrai(pg_temp.restes(7, 8) = '7=190, 8=190'
  AND (SELECT bool_and(essai.paie(n, 1) = 190 AND essai.paie(n, 2) = 0 AND essai.paie(n, 3) = 0) FROM generate_series(7, 8) n)
  AND (SELECT count(*) = 4 FROM public.tresorerie_a_reprendre WHERE raison = 'fonds_insuffisants' AND traite_le IS NULL
        AND source_id IN (SELECT essai.seance_id(n, i)::text FROM generate_series(7, 8) n, generate_series(2, 3) i)),
  '1.2 enseignantes 7 et 8 : une séance payée, deux qui attendent l''argent');
-- Un ordre à chaque étape : 1 à valider, 2 validé, 3 virement commencé, 4 parti ; 5 est le témoin sans remboursement.
SELECT pg_temp.preparer_pour(1, '01') AS o1 \gset
SELECT pg_temp.preparer_pour(2, '02') AS o2 \gset
SELECT pg_temp.preparer_pour(3, '03') AS o3 \gset
SELECT pg_temp.preparer_pour(4, '04') AS o4 \gset
SELECT pg_temp.preparer_pour(5, '05') AS o5 \gset
SELECT pg_temp.preparer_pour(7, '07') AS o7 \gset
SELECT pg_temp.preparer_pour(8, '08') AS o8 \gset
SELECT pg_temp.valider(:'o2', 'd2'), pg_temp.valider(:'o3', 'd3'), pg_temp.valider(:'o4', 'd4');
SELECT pg_temp.commencer(:'o3'), pg_temp.commencer(:'o4');
SELECT pg_temp.noter_envoi(:'o4', '24');
SELECT pg_temp.vrai(pg_temp.etat(:'o1') = 'a_valider 285' AND pg_temp.etat(:'o2') = 'valide 285' AND pg_temp.etat(:'o3') = 'a_confirmer 285'
  AND pg_temp.etat(:'o4') = 'parti 285' AND pg_temp.etat(:'o7') = 'a_valider 190' AND pg_temp.verse_a(4) = '1/285',
  '1.3 un ordre à chaque étape');

-- ------------------------------------------------------------------
-- 2. Les familles 1, 2, 3, 4, 6 et 7 sont remboursées en entier : rien ne bouge pour l'enseignante
-- ------------------------------------------------------------------
SELECT pg_temp.direction();
SELECT pg_temp.restes(1, 2, 3, 4, 5, 6, 7, 8) AS restes \gset
CREATE TEMP TABLE avant AS SELECT n, essai.empreinte(n) AS ecrit FROM generate_series(1, 8) n;
CREATE TEMP TABLE avant_page AS SELECT n, pg_temp.page(n) AS page FROM generate_series(1, 6) n;
CREATE TEMP TABLE avant_paie AS SELECT private.h16_solde_ref('paie_a_decaisser') AS solde;
SELECT pg_temp.vrai(pg_temp.rendre(n), '2.1 famille ' || n || ' : remboursement accepté, puis confirmé') FROM unnest(ARRAY[1, 2, 3, 4, 6, 7]) n;
SELECT pg_temp.vrai(
  (SELECT count(*) = 12 AND bool_and(f.statut = 'annulee') FROM public.factures_mensuelles f
    WHERE f.profile_id IN (SELECT essai.eleve(n) FROM unnest(ARRAY[1, 2, 3, 4, 6, 7]) n))
  AND NOT EXISTS (SELECT 1 FROM public.groupe_membres m WHERE m.left_at IS NULL
                   AND m.student_id IN (SELECT essai.eleve(n) FROM unnest(ARRAY[1, 2, 3, 4, 6, 7]) n)),
  '2.2 les deux mois sont annulés, les élèves sont sorties de leur classe');
SELECT pg_temp.direction();
SELECT pg_temp.vrai((SELECT bool_and(essai.empreinte(n) = ecrit) FROM avant) AND pg_temp.restes(1, 2, 3, 4, 5, 6, 7, 8) = :'restes',
  '2.3 la paie écrite et ce qu''il reste à verser : identiques, ligne à ligne');
SELECT pg_temp.vrai((SELECT solde = private.h16_solde_ref('paie_a_decaisser') FROM avant_paie),
  '2.4 l''argent rendu ne sort jamais de la paie à verser');
SELECT pg_temp.vrai((SELECT bool_and(essai.relancer(n, 1) = 190 AND essai.relancer(n, 2) = 95) FROM generate_series(1, 6) n)
  AND (SELECT bool_and(essai.empreinte(n) = ecrit) FROM avant WHERE n < 7),
  '2.5 même relancée après le remboursement, la paie d''une séance déjà écrite ne change pas');
SELECT pg_temp.vrai((SELECT bool_and(pg_temp.page(n) = page) FROM avant_page), '2.6 l''enseignante lit la même page de revenus');

-- ------------------------------------------------------------------
-- 3. Le versement va au bout, une seule fois
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.valider(:'o1', 'd1') ->> 'etat' = 'validee' AND pg_temp.commencer(:'o1') -> 'ordre' ->> 'etat' = 'a_confirmer'
  AND pg_temp.noter_envoi(:'o1', '21') ->> 'etat' = 'parti' AND pg_temp.verse_a(1) = '1/285',
  '3.1 remboursée avant la validation : l''ordre se valide, part et se note, 2,85 $');
SELECT pg_temp.vrai(pg_temp.commencer(:'o2') -> 'ordre' ->> 'etat' = 'a_confirmer' AND pg_temp.noter_envoi(:'o2', '22') ->> 'etat' = 'parti'
  AND pg_temp.verse_a(2) = '1/285', '3.2 remboursée après la validation : le virement se fait, 2,85 $');
SELECT pg_temp.vrai(pg_temp.noter_envoi(:'o3', '23') ->> 'etat' = 'parti' AND pg_temp.verse_a(3) = '1/285',
  '3.3 remboursée pendant le virement : l''envoi se note, 2,85 $');
SELECT pg_temp.vrai(pg_temp.etat(:'o4') = 'parti 285' AND pg_temp.verse_a(4) = '1/285',
  '3.4 remboursée après l''envoi : le versement reste, rien n''est repris à l''enseignante');
SELECT pg_temp.refus(pg_temp.preparer_pour(4, '14'), 'versement_rien_a_verser', '3.5 et rien de plus ne se prépare pour ce mois');
SELECT pg_temp.preparer_pour(6, '06') AS o6 \gset
SELECT pg_temp.vrai(pg_temp.etat(:'o6') = 'a_valider 285', '3.6 remboursée avant la préparation : le même montant');
SELECT pg_temp.vrai(pg_temp.valider(:'o5', 'd5') ->> 'etat' = 'validee' AND pg_temp.commencer(:'o5') -> 'ordre' ->> 'etat' = 'a_confirmer'
  AND pg_temp.noter_envoi(:'o5', '25') ->> 'etat' = 'parti' AND pg_temp.verse_a(5) = '1/285', '3.7 le témoin, sans remboursement : le même montant');

-- ------------------------------------------------------------------
-- 4. « À valider » : une demande de la famille et un versement côte à côte, chacun par son geste
-- ------------------------------------------------------------------
SELECT pg_temp.paiement_de(5) AS p5, essai.qui(essai.titulaire(5), 'guardian', essai.foyer(5)) \gset
SET LOCAL ROLE authenticated;
SELECT public.remboursement_demander(:'p5', NULL, NULL, gen_random_uuid()) AS r5 \gset
RESET ROLE;
SELECT pg_temp.vrai((SELECT array_agg(x ->> 'nature' ORDER BY x ->> 'nature')
                       FROM pg_catalog.jsonb_array_elements(pg_temp.par('a1', 'admin', 'SELECT public.finance_validations_lister(''en_attente'', NULL, NULL)')) x
                      WHERE x ->> 'id' IN (:'r5'::jsonb ->> 'id', :'o6'::jsonb ->> 'validationId')) = ARRAY['remboursement', 'versement'],
  '4.1 la direction lit les deux dans la même liste');
SELECT pg_temp.refus(pg_temp.par('a1', 'admin', pg_catalog.format(
    'SELECT public.remboursement_demande_decider(%L, ''accepter'', NULL, NULL, NULL, NULL, %L)', :'o6'::jsonb ->> 'validationId', gen_random_uuid())),
  'P0002', '4.2 un versement ne se décide pas comme un remboursement');
SELECT pg_temp.vrai(pg_temp.par('a1', 'admin', pg_catalog.format('SELECT public.finance_validation_decider(%L, ''valider'', NULL, %L)',
    :'r5'::jsonb ->> 'id', gen_random_uuid())) ->> 'etat' = 'validee' AND pg_temp.etat(:'o6') = 'a_valider 285',
  '4.3 accepter le remboursement ne touche pas au versement qui attend');

-- ------------------------------------------------------------------
-- 5. Une séance dont la paie attendait l'argent s'écrit après le remboursement
-- ------------------------------------------------------------------
SELECT pg_temp.caisse('entree', 10000000, 'vr-remplir');
SELECT pg_temp.direction();
SELECT pg_temp.vrai(essai.paie(7, 2) = 190 AND essai.paie(8, 2) = 190 AND essai.paie(8, 3) = 95,
  '5.1 l''argent arrive : la séance où l''élève est venue s''écrit au même prix, mois rendu ou non');
SELECT pg_temp.vrai(essai.paie(7, 3) = 0, '5.2 mois rendu, élève absente : 0,00 $ au lieu de 0,95 $ (règle S1c, inchangée ici)');
SELECT pg_temp.vrai(pg_temp.restes(7, 8) = '7=380, 8=475' AND pg_temp.etat(:'o7') = 'a_valider 190'
  AND pg_temp.valider(:'o7', 'd7') ->> 'etat' = 'validee' AND pg_temp.commencer(:'o7') -> 'ordre' ->> 'etat' = 'a_confirmer'
  AND pg_temp.noter_envoi(:'o7', '27') ->> 'etat' = 'parti' AND pg_temp.verse_a(7) = '1/190',
  '5.3 l''ordre préparé avant part avec son montant, 1,90 $');
SELECT pg_temp.preparer_pour(7, '17') AS o7 \gset
SELECT pg_temp.vrai(pg_temp.etat(:'o7') = 'a_valider 190', '5.4 le reste, 1,90 $, se prépare à part');
\o
SELECT 'VERSEMENTS ET REMBOURSEMENT : ' || last_value || ' controles verts' AS resultat FROM controles;
ROLLBACK;
