-- B et C (31/12/2026) : le premier paiement se dit des l'affectation, l'allumage du reglage ne coupe personne d'un coup, et
-- une classe peut ne pas demander de paiement.
\set ON_ERROR_STOP on
BEGIN;
\ir _paiement_fixtures.sql
CREATE FUNCTION pg_temp.vrai(p boolean, l text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF p IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', l; END IF; RAISE NOTICE 'OK %', l; END $$;
CREATE FUNCTION pg_temp.dir() RETURNS void LANGUAGE plpgsql AS $$
DECLARE j text := '{"aal":"aal2","app_metadata":{"role":"admin"}}';
BEGIN PERFORM essai.qui('a0000000-0000-4000-8000-000000000001', 'admin');
  PERFORM set_config('request.jwt.claims', j, true); PERFORM set_config('test.jwt', j, true); END $$;
CREATE FUNCTION pg_temp.attendus(n int) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb; BEGIN PERFORM essai.qui(essai.titulaire(n), 'guardian', essai.foyer(n));
  SET LOCAL ROLE authenticated; v := public.paiements_attendus(); RESET ROLE; RETURN v; END $$;
CREATE FUNCTION pg_temp.avis(n int) RETURNS int LANGUAGE sql AS $$
  SELECT count(*)::int FROM public.notifications WHERE evenement = 'paiement_relance' AND destinataire = essai.titulaire(n) $$;
CREATE FUNCTION pg_temp.regler(p boolean) RETURNS void LANGUAGE sql AS $$
  INSERT INTO public.app_config (key, value) VALUES ('paiement.premier_avant_cours', to_jsonb(p))
  ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value $$;
SELECT pg_temp.regler(false);
-- 1 : affecte il y a dix jours, jamais paye. 2 : a jour. 3 : affecte apres l'allumage. 4 : acces offert.
SELECT essai.creer_foyer(n) FROM generate_series(1, 4) n;
SELECT essai.creer_eleve(1, 1, 'doit', 'ordinaire'), essai.creer_eleve(2, 1, 'doit', 'ordinaire'), essai.creer_eleve(4, 1, 'doit', 'offert');
ALTER TABLE public.factures_mensuelles DISABLE TRIGGER USER;
UPDATE public.factures_mensuelles SET emise_le = now() - interval '10 days' WHERE profile_id IN (essai.eleve(1), essai.eleve(2));
ALTER TABLE public.factures_mensuelles ENABLE TRIGGER USER;
SELECT essai.payer((essai.ouvrir(2, essai.recap(2, essai.choix(2)), 'cs_test_deux')).c, 'cs_test_deux');
RESET ROLE;

SELECT pg_temp.vrai(jsonb_array_length(pg_temp.attendus(1)) = 1 AND pg_temp.attendus(1) -> 0 ->> 'limite' IS NULL
  AND NOT (pg_temp.attendus(1) -> 0 ->> 'ferme')::boolean AND jsonb_array_length(pg_temp.attendus(1) -> 0 -> 'mois') = 1
  AND (pg_temp.attendus(1) -> 0 -> 'montant' ->> 'mineur')::bigint > 0, 'reglage eteint : la famille lit deja combien et quel mois');
SELECT pg_temp.vrai(pg_temp.attendus(2) = '[]' AND pg_temp.attendus(4) = '[]', 'a jour, ou offert : rien a demander');

-- L'allumage : aucune coupure d'un coup, un avis, trois jours.
SELECT pg_temp.regler(true);
SELECT pg_temp.vrai(private.fac_etat_paiement(essai.eleve(1)) = 'a_payer' AND private.acces_paye(essai.eleve(1)),
  'une facture de dix jours : l''entree reste ouverte le jour de l''allumage');
SELECT pg_temp.vrai(pg_temp.avis(1) = 1 AND pg_temp.avis(2) = 0 AND pg_temp.avis(4) = 0, 'un avis a qui n''a jamais paye, a personne d''autre');
SELECT pg_temp.vrai((pg_temp.attendus(1) -> 0 ->> 'limite')::timestamptz BETWEEN now() + interval '71 hours' AND now() + interval '73 hours',
  'la date limite est trois jours apres l''allumage');
SELECT pg_temp.regler(false); SELECT pg_temp.regler(true);
SELECT pg_temp.vrai(pg_temp.avis(1) = 1, 'eteint puis rallume dans la journee : pas de second avis');
UPDATE public.app_config SET value = to_jsonb(now() - interval '4 days') WHERE key = 'paiement.premier_avant_cours_depuis';
SELECT pg_temp.vrai(NOT private.acces_paye(essai.eleve(1)) AND private.acces_paye(essai.eleve(2)) AND private.acces_paye(essai.eleve(4)),
  'trois jours apres, seul celui qui n''a jamais paye n''entre plus');
SELECT pg_temp.vrai((pg_temp.attendus(1) -> 0 ->> 'ferme')::boolean
  AND (private.fac_acces_json(essai.eleve(1), true, false) ->> 'place') = 'suspendu_paiement'
  AND private.fac_acces_json(essai.eleve(1), false, false) ->> 'place' IS NULL
  AND NOT (private.fac_acces_json(essai.eleve(1), false, false) ->> 'seancesPayantesOuvertes')::boolean,
  'la famille lit pourquoi ; l''enfant lit seulement que l''entree est fermee');
-- Une affectation neuve : demandee tout de suite, trois jours pleins.
SELECT essai.creer_eleve(3, 1, 'a_jour', 'ordinaire');
ALTER TABLE public.factures_mensuelles DISABLE TRIGGER USER;
UPDATE public.factures_mensuelles SET statut = 'annulee', financee_le = NULL, annulee_le = now() WHERE profile_id = essai.eleve(3);
ALTER TABLE public.factures_mensuelles ENABLE TRIGGER USER;
SET CONSTRAINTS ALL IMMEDIATE;
ALTER TABLE public.groupe_membres DISABLE TRIGGER USER;
UPDATE public.groupe_membres SET left_at = now() - interval '1 day', left_by = 'a0000000-0000-4000-8000-000000000001', left_reason = 'essai' WHERE student_id = essai.eleve(3);
ALTER TABLE public.groupe_membres ENABLE TRIGGER USER;
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at) VALUES (essai.classe(3), essai.eleve(3), now());
SELECT pg_temp.vrai(jsonb_array_length(pg_temp.attendus(3)) = 1 OR EXISTS (SELECT 1 FROM public.factures_mensuelles
   WHERE profile_id = essai.eleve(3) AND statut = 'financee') OR NOT EXISTS (SELECT 1 FROM public.sessions s WHERE s.groupe_id = essai.classe(3)
   AND s.started_at >= now() AND s.started_at < private.fac_mois_courant() + interval '1 month'),
  'affecte apres l''allumage : la famille le lit aussitot (ou aucun cours ne reste ce mois-ci)');

-- La direction lit l'etat de chacun ; une famille non.
SELECT pg_temp.dir();
SELECT pg_temp.vrai(public.paiements_classe_direction(essai.classe(1)) -> 0 ->> 'etat' = 'en_retard'
  AND public.paiements_classe_direction(essai.classe(2)) -> 0 ->> 'etat' = 'paye'
  AND public.paiements_classe_direction(essai.classe(4)) -> 0 ->> 'etat' = 'exonere', 'la direction voit qui doit encore payer');

SELECT essai.creer_foyer(5); SELECT essai.creer_eleve(5, 1, 'a_jour', 'ordinaire');
SELECT pg_temp.dir();
SELECT pg_temp.vrai(public.paiements_classe_direction(essai.classe(5)) -> 0 ->> 'etat' = 'paye', 'une facture nulle : a jour, jamais 0 a payer');

-- C : la classe 1 ne demande plus de paiement.
SELECT pg_temp.vrai(NOT (public.regler_paiement_classe(essai.classe(1), false) ->> 'paiement')::boolean, 'paiement eteint');
SELECT pg_temp.vrai(private.acces_paye(essai.eleve(1)) AND private.fac_etat_paiement(essai.eleve(1)) = 'exonere'
  AND pg_temp.attendus(1) = '[]' AND essai.offre(1) = 'rien a payer', 'plus rien a payer, l''entree est ouverte');
SELECT pg_temp.vrai((SELECT count(*) = 1 FROM public.factures_mensuelles WHERE profile_id = essai.eleve(1) AND statut = 'annulee'
  AND motif_annulation IS NOT NULL), 'la facture est annulee avec sa phrase, jamais effacee');
SELECT pg_temp.vrai(NOT private.fac_emettre_facture(essai.eleve(1), essai.mois(), NULL)
  AND NOT private.fac_emettre_facture(essai.eleve(1), (essai.mois() + interval '1 month')::date, NULL), 'aucune facture a venir');
SELECT private.fac_traiter_relances((essai.mois() + interval '20 days')::date);
SELECT pg_temp.vrai(pg_temp.avis(1) = 1 AND NOT private.fac_eleve_suspendu(essai.eleve(1)), 'ni relance ni coupure');
SELECT pg_temp.dir();
SELECT public.regler_paiement_classe(essai.classe(2), false);
SELECT pg_temp.vrai((SELECT count(*) = 1 FROM public.factures_mensuelles WHERE profile_id = essai.eleve(2) AND statut = 'financee'),
  'ce qui est paye ne bouge pas');
-- Rallume : l'emission reprend.
SELECT pg_temp.dir();
SELECT public.regler_paiement_classe(essai.classe(1), true);
SELECT pg_temp.vrai(private.fac_emettre_facture(essai.eleve(1), essai.mois(), NULL), 'rallume : la facture du mois est emise');
SELECT pg_temp.vrai((SELECT count(*) = 3 FROM public.audit_logs WHERE action = 'classe_paiement_regle'), 'chaque geste au journal');
DO $$ BEGIN
  PERFORM essai.qui(essai.titulaire(1), 'guardian', essai.foyer(1)); SET LOCAL ROLE authenticated;
  BEGIN PERFORM public.paiements_classe_direction(essai.classe(1)); RAISE EXCEPTION 'ROUGE : une famille a lu la classe';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN PERFORM public.regler_paiement_classe(essai.classe(1), false); RAISE EXCEPTION 'ROUGE : une famille a regle';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  PERFORM essai.qui(essai.second(1), 'guardian', essai.foyer(1));
  BEGIN PERFORM public.paiements_attendus(); RAISE EXCEPTION 'ROUGE : le second adulte a lu';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  PERFORM essai.qui(essai.eleve(1), 'student', essai.foyer(1));
  BEGIN PERFORM public.paiements_attendus(); RAISE EXCEPTION 'ROUGE : un enfant a lu l''argent';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
ROLLBACK;
