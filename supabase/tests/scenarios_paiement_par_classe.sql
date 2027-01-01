-- L'interrupteur « Paiement demande » d'une classe (relecture du 01/01/2027). R1 : en classe eteinte, l'eleve entre toujours et
-- sa dette d'avant reste au dossier. R2 : un mois en classe eteinte n'est jamais facture. R3 : trois jours pleins a la reprise.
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
CREATE FUNCTION pg_temp.famille(n int) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb; BEGIN PERFORM essai.qui(essai.titulaire(n), 'guardian', essai.foyer(n));
  SET LOCAL ROLE authenticated;
  v := jsonb_build_object('recharge', public.recharge_beneficiaires() -> 0, 'acces', public.acces_du_foyer() -> 0);
  RESET ROLE; RETURN v; END $$;
CREATE FUNCTION pg_temp.avis(n int) RETURNS int LANGUAGE sql AS $$
  SELECT count(*)::int FROM public.notifications WHERE evenement = 'paiement_relance' AND destinataire = essai.titulaire(n) $$;
CREATE FUNCTION pg_temp.regler(c uuid, p boolean) RETURNS void LANGUAGE plpgsql AS $$
BEGIN PERFORM pg_temp.dir(); PERFORM public.regler_paiement_classe(c, p); END $$;
CREATE FUNCTION pg_temp.etat(c uuid) RETURNS jsonb LANGUAGE plpgsql AS $$
BEGIN PERFORM pg_temp.dir(); RETURN public.paiements_classe_direction(c) -> 0; END $$;
-- Une facture de 33 $ du mois d'avant, deja relancee, et l'entree coupee.
CREATE FUNCTION pg_temp.dette(n int, p_coupee boolean DEFAULT true) RETURNS void LANGUAGE plpgsql AS $$
DECLARE m date := (essai.mois() - interval '1 month')::date; f uuid;
BEGIN
  INSERT INTO public.factures_mensuelles (profile_id, household_id, mois, politique_version, devise, rang_familial, lignes, total_mineur, emise_le)
  VALUES (essai.eleve(n), essai.foyer(n), m, (private.fac_politique_au(essai.mois())).version, 'USD', 1, '[]', 3300, now() - interval '40 days')
  RETURNING id INTO f;
  INSERT INTO public.relances_paiement (facture_id, profile_id, action, jours_avant, jour) VALUES (f, essai.eleve(n), 'relance', 0, m);
  IF p_coupee THEN
    INSERT INTO public.acces_suspensions_paiement (profile_id, facture_id, jour) VALUES (essai.eleve(n), f, m + 5);
  END IF;
END $$;
CREATE FUNCTION pg_temp.sortir(n int, c uuid) RETURNS void LANGUAGE sql AS $$
  UPDATE public.groupe_membres SET left_at = now(), left_by = 'a0000000-0000-4000-8000-000000000001', left_reason = 'essai'
   WHERE student_id = essai.eleve(n) AND groupe_id = c AND left_at IS NULL $$;
CREATE FUNCTION pg_temp.entrer(n int, c uuid) RETURNS void LANGUAGE sql AS $$
  INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at) VALUES (c, essai.eleve(n), now()) $$;
CREATE FUNCTION pg_temp.passer(p int) RETURNS void LANGUAGE sql AS $$
  SELECT FROM private.fac_traiter_relances(private.fac_aujourdhui() + p) $$;
UPDATE public.app_config SET value = 'false'::jsonb WHERE key = 'paiement.premier_avant_cours';
SELECT essai.creer_foyer(n) FROM generate_series(1, 13) n;
-- 1 : coupe, sa classe s'eteint. 2 : coupe, il passe de sa classe a la classe 6, puis 13. 3 a 5 et 8 : R2. 9 : premier paiement.
SELECT essai.creer_eleve(n, 1, 'a_jour', 'ordinaire') FROM unnest(ARRAY[1, 2, 6, 13]) n;
SELECT essai.creer_eleve(n, 1, 'doit', 'ordinaire') FROM unnest(ARRAY[3, 4, 5, 8, 9]) n;
SELECT essai.creer_eleve(10, 1, 'attente_classe', 'ordinaire');
SELECT pg_temp.dette(1), pg_temp.dette(2);

-- R1, a l'extinction.
SELECT pg_temp.vrai(NOT private.acces_paye(essai.eleve(1)) AND pg_temp.attendus(1) <> '[]', 'avant : coupe, et la famille le lit');
SELECT pg_temp.regler(essai.classe(1), false);
SELECT pg_temp.vrai(private.acces_paye(essai.eleve(1)) AND NOT EXISTS (SELECT 1 FROM public.acces_suspensions_paiement
   WHERE profile_id = essai.eleve(1) AND retabli_le IS NULL), 'R1 : la coupure est levee, il entre');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'acces_retabli_paiement'),
  'R1 : jamais « le paiement est recu »');
SELECT pg_temp.vrai((SELECT count(*) = 1 FROM public.factures_mensuelles WHERE profile_id = essai.eleve(1) AND statut = 'a_financer'
   AND total_mineur = 3300), 'R1 : la dette d''avant n''est pas effacee');
SELECT pg_temp.vrai(pg_temp.attendus(1) = '[]' AND essai.offre(1) = 'rien a payer'
   AND pg_temp.famille(1) -> 'recharge' ->> 'montantSuggere' IS NULL
   AND (pg_temp.famille(1) -> 'recharge' -> 'dette' -> 'total' ->> 'mineur')::bigint = 0
   AND pg_temp.famille(1) -> 'acces' ->> 'place' IS NULL AND pg_temp.famille(1) -> 'acces' ->> 'datePlace' IS NULL
   AND private.bf1_finance_profil(essai.eleve(1)) ->> 'etat' = 'finance'
   AND private.bf1_finance_profil(essai.eleve(1)) ->> 'manque' IS NULL, 'R1 : la famille ne lit ni « Acces suspendu » ni « Payer »');
SELECT pg_temp.vrai(pg_temp.etat(essai.classe(1)) ->> 'etat' = 'exonere' AND (pg_temp.etat(essai.classe(1)) ->> 'eteint')::boolean
   AND (pg_temp.etat(essai.classe(1)) -> 'montant' ->> 'mineur')::bigint = 3300
   AND (public.fiche_eleve_direction(essai.eleve(1)) -> 'paiement' -> 'paiement_eteint' -> 'reste' ->> 'mineur')::bigint = 3300,
  'R1 : la direction lit les 33 $ du dossier');
SELECT pg_temp.passer(j) FROM unnest(ARRAY[0, 1, 10, 20]) j;
SELECT pg_temp.vrai(pg_temp.avis(1) = 0 AND private.acces_paye(essai.eleve(1)), 'R1 : ni relance ni coupure ensuite');

-- R1, au transfert ; la facture du mois de son ancienne classe allumee reste due, au dossier.
SELECT pg_temp.regler(essai.classe(6), false);
SELECT pg_temp.sortir(2, essai.classe(2));
SELECT pg_temp.vrai(NOT private.acces_paye(essai.eleve(2)), 'sorti de sa classe allumee : rien ne change');
SELECT pg_temp.entrer(2, essai.classe(6));
SELECT pg_temp.vrai(private.acces_paye(essai.eleve(2)) AND pg_temp.attendus(2) = '[]' AND NOT EXISTS (SELECT 1
   FROM public.acces_suspensions_paiement WHERE profile_id = essai.eleve(2) AND retabli_le IS NULL), 'R1 : transfere, il entre');
SELECT pg_temp.sortir(3, essai.classe(3)); SELECT pg_temp.entrer(3, essai.classe(6));
SELECT pg_temp.vrai((SELECT count(*) = 1 FROM public.factures_mensuelles WHERE profile_id = essai.eleve(3) AND statut = 'a_financer')
   AND private.fac_etat_paiement(essai.eleve(3)) = 'exonere' AND pg_temp.attendus(3) = '[]',
  'R2 : un mois commence en classe allumee reste facturable, sans etre demande');

-- R3, au passage dans une classe allumee.
SELECT pg_temp.sortir(2, essai.classe(6)); SELECT pg_temp.entrer(2, essai.classe(13));
SELECT pg_temp.vrai(private.acces_paye(essai.eleve(2)) AND private.fac_etat_paiement(essai.eleve(2)) = 'a_payer'
   AND (pg_temp.attendus(2) -> 0 -> 'montant' ->> 'mineur')::bigint >= 3300 AND NOT (pg_temp.attendus(2) -> 0 ->> 'ferme')::boolean
   AND pg_temp.avis(2) = 1, 'R3 : redemande, un avis, l''entree reste ouverte');
SELECT pg_temp.passer(j) FROM generate_series(0, 3) j;
SELECT pg_temp.vrai(private.acces_paye(essai.eleve(2)), 'R3 : trois jours pleins sans coupure');
SELECT pg_temp.passer(4);
SELECT pg_temp.vrai(NOT private.acces_paye(essai.eleve(2)), 'R3 : le quatrieme jour, la regle d''avant reprend');
-- R3, a l'allumage.
SELECT pg_temp.regler(essai.classe(1), true);
SELECT pg_temp.vrai(private.acces_paye(essai.eleve(1)) AND pg_temp.avis(1) = 1 AND pg_temp.attendus(1) <> '[]', 'R3 : rallumee, un avis, rien ne se ferme');
SELECT pg_temp.passer(j) FROM generate_series(0, 3) j;
SELECT pg_temp.vrai(private.acces_paye(essai.eleve(1)), 'R3 : rallumee, trois jours pleins');
SELECT pg_temp.regler(essai.classe(1), false); SELECT pg_temp.regler(essai.classe(1), true);
SELECT pg_temp.vrai(pg_temp.avis(1) = 1, 'eteinte puis rallumee dans la journee : pas de second avis');

-- R2 : 4 est retire d'une classe eteinte, 5 voit sa classe eteinte se fermer.
SELECT pg_temp.regler(essai.classe(4), false), pg_temp.regler(essai.classe(5), false);
SELECT pg_temp.vrai((SELECT count(*) = 2 FROM public.factures_mensuelles WHERE profile_id IN (essai.eleve(4), essai.eleve(5))
   AND statut = 'annulee'), 'les factures du mois eteint sont annulees');
SELECT pg_temp.dir();
DO $$ BEGIN PERFORM public.retirer_eleve_groupe(essai.classe(4), essai.eleve(4), 'essai'); END $$;
DO $$ BEGIN PERFORM public.cloturer_groupe(essai.classe(5), 'essai'); END $$;
SELECT private.fac_emettre_factures_du_mois(essai.mois(), NULL), private.fac_emettre_factures_du_mois(essai.suivant(), NULL);
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.factures_mensuelles WHERE profile_id IN (essai.eleve(4), essai.eleve(5))
   AND statut <> 'annulee'), 'R2 : retire, ou classe fermee : aucune facture');
-- Parti juste avant que sa classe soit rallumee : toujours rien.
SET CONSTRAINTS ALL IMMEDIATE; ALTER TABLE public.groupe_membres DISABLE TRIGGER USER;
UPDATE public.groupe_membres SET left_at = now() - interval '1 second' WHERE groupe_id = essai.classe(4);
ALTER TABLE public.groupe_membres ENABLE TRIGGER USER;
UPDATE private.classes_paiement_eteint SET de = now() - interval '2 seconds' WHERE groupe_id = essai.classe(4);
SELECT pg_temp.regler(essai.classe(4), true);
SELECT pg_temp.vrai(NOT private.fac_emettre_facture(essai.eleve(4), essai.mois(), NULL), 'R2 : rallumer apres son depart ne le facture pas');
-- Parti d'une classe allumee, eteinte ensuite : son mois reste facturable.
SET CONSTRAINTS ALL IMMEDIATE; ALTER TABLE public.groupe_membres DISABLE TRIGGER USER;
UPDATE public.groupe_membres SET left_at = now() - interval '1 second', left_by = 'a0000000-0000-4000-8000-000000000001',
  left_reason = 'essai' WHERE groupe_id = essai.classe(8);
ALTER TABLE public.groupe_membres ENABLE TRIGGER USER;
SELECT pg_temp.regler(essai.classe(8), false);
SELECT pg_temp.vrai(private.cl_adhesion_facturable(essai.eleve(8), essai.mois())
   AND (SELECT count(*) = 1 FROM public.factures_mensuelles WHERE profile_id = essai.eleve(8) AND statut = 'a_financer'
        AND mois = essai.mois()),
  'R2 : parti avant l''extinction, son mois reste facturable');

-- R3, le premier paiement exige : jamais une date passee, ni celle d'une facture pas encore emise.
SET CONSTRAINTS ALL IMMEDIATE; ALTER TABLE public.factures_mensuelles DISABLE TRIGGER USER;
UPDATE public.factures_mensuelles SET emise_le = now() - interval '10 days' WHERE profile_id = essai.eleve(9);
ALTER TABLE public.factures_mensuelles ENABLE TRIGGER USER;
INSERT INTO public.app_config (key, value) VALUES ('paiement.premier_avant_cours', 'true') ON CONFLICT (key) DO UPDATE SET value = 'true';
UPDATE public.app_config SET value = to_jsonb(now() - interval '9 days') WHERE key = 'paiement.premier_avant_cours_depuis';
SELECT pg_temp.vrai(NOT private.acces_paye(essai.eleve(9)) AND pg_temp.attendus(9) -> 0 ->> 'limite' IS NULL
   AND (pg_temp.attendus(9) -> 0 ->> 'ferme')::boolean, 'premier paiement en retard : ferme, sans date passee');
SELECT pg_temp.regler(essai.classe(9), false);
SELECT pg_temp.vrai(private.acces_paye(essai.eleve(9)), 'R1 : il entre');
SELECT pg_temp.regler(essai.classe(9), true);
SELECT pg_temp.vrai(private.acces_paye(essai.eleve(9)) AND jsonb_array_length(pg_temp.attendus(9)) = 1
   AND pg_temp.attendus(9) -> 0 ->> 'limite' IS NULL, 'R3 : rallumee, facture pas encore emise : aucune date, entree ouverte');
SELECT private.fac_emettre_facture(essai.eleve(9), essai.mois(), NULL);
SELECT pg_temp.vrai((pg_temp.attendus(9) -> 0 ->> 'limite')::timestamptz > now() + interval '71 hours', 'puis trois jours pleins');

-- Une classe qui attend son enseignant. Regle changee le 01/01/2027 (directeur : « lors de la creation de la classe, que le
-- systeme demande le paiement directement » ; A8 caduque, migration 20261226401500) : reglage allume, le paiement est demande
-- des le placement (« a payer », jamais « en retard ») ; eteint, rien n'est demande : ni « a jour », ni « a payer ».
SELECT pg_temp.vrai(pg_temp.etat(essai.classe(10)) ->> 'etat' = CASE WHEN private.fac_premier_exige() THEN 'a_payer' ELSE 'pas_encore' END,
  'sans enseignant : demande seulement quand le reglage est allume : ' || private.fac_premier_exige());
SELECT pg_temp.vrai(NOT has_table_privilege('authenticated', 'private.classes_paiement_eteint', 'SELECT')
   AND (SELECT relrowsecurity FROM pg_class WHERE oid = 'private.classes_paiement_eteint'::regclass), 'les periodes ne se lisent pas');
ROLLBACK;
