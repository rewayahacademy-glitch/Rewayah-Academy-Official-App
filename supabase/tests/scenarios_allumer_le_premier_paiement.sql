-- ALLUMER LE PREMIER PAIEMENT (20261226401800) : rien sans vrai paiement abouti ; un avis par eleve, au bon montant ; tout
-- s'annule au moindre refus ; rejouer ne refait rien ; une famille qui a deja verse n'est pas relancee.
\set ON_ERROR_STOP on
BEGIN;
\ir _paiement_fixtures.sql
CREATE FUNCTION pg_temp.vrai(p boolean, l text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF p IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', l; END IF; RAISE NOTICE 'OK %', l; END $$;
CREATE FUNCTION pg_temp.etat() RETURNS text LANGUAGE sql AS $$
  SELECT coalesce((SELECT value::text FROM public.app_config WHERE key = 'paiement.premier_avant_cours'), 'absent')
    || ' avis ' || (SELECT count(*) FROM public.notifications WHERE evenement = 'paiement_relance')
    || ' factures ' || (SELECT count(*) FROM public.factures_mensuelles)
    || ' journal ' || (SELECT count(*) FROM public.audit_logs WHERE action = 'premier_paiement_allume') $$;
CREATE FUNCTION pg_temp.factures(n int) RETURNS text LANGUAGE sql AS $$
  SELECT string_agg(CASE WHEN mois = essai.mois() THEN 'm0' WHEN mois > essai.mois() THEN 'm+' ELSE 'm-' END || ':' || statut || ':' || total_mineur, ' ' ORDER BY mois, emise_le)
    FROM public.factures_mensuelles WHERE profile_id = essai.eleve(n) $$;
CREATE FUNCTION pg_temp.avis(n int) RETURNS bigint LANGUAGE sql AS $$
  SELECT count(*) FROM public.notifications WHERE evenement = 'paiement_relance' AND destinataire IN (essai.titulaire(n), essai.second(n)) $$;
CREATE FUNCTION pg_temp.attendus(n int) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb; BEGIN PERFORM essai.qui(essai.titulaire(n), 'guardian', essai.foyer(n));
  SET LOCAL ROLE authenticated; v := public.paiements_attendus(); RESET ROLE; RETURN v; END $$;
INSERT INTO public.app_config (key, value) VALUES ('paiement.premier_avant_cours', 'false'::jsonb) ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;

-- 1 : sans enseignant. 2 : avec enseignant, facture due. 3 : 45 $ verses avant toute facture. 4 : ancien mois du, puis le mois en
-- cours. 5 : prix particulier, sans enseignant. 6 : a jour.
SELECT essai.creer_foyer(n) FROM generate_series(1, 20) n;
SELECT essai.creer_eleve(1, 1, 'attente_classe', 'ordinaire'), essai.creer_eleve(2, 1, 'doit', 'ordinaire'),
  essai.creer_eleve(3, 1, 'attente_classe', 'ordinaire'), essai.creer_eleve(4, 1, 'doit', 'ordinaire'),
  essai.creer_eleve(5, 1, 'attente_classe', 'special_500'), essai.creer_eleve(6, 1, 'a_jour', 'ordinaire');
INSERT INTO public.bourses_eleves(profile_id,montant_mineur,devise,mois_debut,mois_fin,motif,accordee_par,nature)
VALUES (essai.eleve(3), 4500, 'USD', essai.mois(), (essai.mois()+interval '11 months')::date, 'essai', 'a0000000-0000-4000-8000-000000000001', 'prix_special');
ALTER TABLE public.factures_mensuelles DISABLE TRIGGER USER;
UPDATE public.factures_mensuelles SET mois = (mois - interval '1 month')::date, emise_le = emise_le - interval '25 days' WHERE profile_id = essai.eleve(4);
ALTER TABLE public.factures_mensuelles ENABLE TRIGGER USER;

-- a. Aucun vrai paiement abouti : rien.
CREATE TEMP TABLE avant AS SELECT pg_temp.etat() AS e;
\ir ../migrations/20261226401800_allumer_le_premier_paiement.sql
SELECT pg_temp.vrai(pg_temp.etat() = (SELECT e FROM avant), 'base sans vrai paiement : rien ne change (' || pg_temp.etat() || ')');

-- La famille 3 verse 45 $ par carte avant toute facture, classe encore sans enseignant ; puis l'enseignant arrive, reglage eteint.
SELECT essai.regler(3, 'cs_live_trois'); RESET ROLE;
SELECT pg_temp.vrai((SELECT count(*) FROM public.commandes_recharge WHERE environnement = 'live' AND etat = 'completed') = 1, 'une commande live aboutie');
SELECT pg_temp.vrai(private.fac_solde_profil(essai.eleve(3)) = 4500 AND pg_temp.factures(3) IS NULL, 'la famille 3 a 45 $ au solde, sans facture : ' || essai.argent(3));
INSERT INTO auth.users(id,email) VALUES (essai.prof(3),'p3@test.invalid');
INSERT INTO public.profiles(id,immutable_id,role,household_id,first_name,last_name,account_status,gender,created_at)
VALUES (essai.prof(3),'ES-ENS-0031','teacher',NULL,'Prof3','ES','provisional_active','female',now()-interval '100 days');
UPDATE public.groupes SET teacher_id = essai.prof(3), etat = 'active' WHERE id = essai.classe(3);

-- b. Refus : tout s'annule.
TRUNCATE avant; INSERT INTO avant SELECT pg_temp.etat();
\set ON_ERROR_STOP off
SAVEPOINT cher;
ALTER TABLE public.factures_mensuelles DISABLE TRIGGER USER;
UPDATE public.factures_mensuelles SET total_mineur = 6501 WHERE profile_id = essai.eleve(2);
\ir ../migrations/20261226401800_allumer_le_premier_paiement.sql
\set dit :LAST_ERROR_MESSAGE
ROLLBACK TO cher;
SELECT pg_temp.vrai(:'dit' LIKE '%6501 (centimes), 6500 au plus' AND pg_temp.etat() = (SELECT e FROM avant), 'plus de 65 $ : refuse, rien n''est ecrit : ' || :'dit');
SAVEPOINT foule;
SELECT essai.creer_eleve(n, 1, 'attente_classe', 'ordinaire') FROM generate_series(7, 15) n;
\ir ../migrations/20261226401800_allumer_le_premier_paiement.sql
\set dit :LAST_ERROR_MESSAGE
ROLLBACK TO foule;
SELECT pg_temp.vrai(:'dit' LIKE '%13 eleves a prevenir, 12 au plus' AND pg_temp.etat() = (SELECT e FROM avant), 'plus de 12 eleves : refuse : ' || :'dit');
SAVEPOINT personne;
UPDATE public.groupe_membres SET left_at = now(), left_reason = 'essai', left_by = student_id WHERE left_at IS NULL;
\ir ../migrations/20261226401800_allumer_le_premier_paiement.sql
\set dit :LAST_ERROR_MESSAGE
ROLLBACK TO personne;
SELECT pg_temp.vrai(:'dit' LIKE '%aucun eleve a prevenir' AND pg_temp.etat() = (SELECT e FROM avant), 'personne a prevenir : refuse : ' || :'dit');
SAVEPOINT empreinte;
CREATE OR REPLACE FUNCTION private.fac_attente_deja_demandee(p_eleve uuid, p_mois date) RETURNS boolean LANGUAGE sql SECURITY DEFINER SET search_path = '' AS 'SELECT false';
\ir ../migrations/20261226401800_allumer_le_premier_paiement.sql
\set dit :LAST_ERROR_MESSAGE
ROLLBACK TO empreinte;
SELECT pg_temp.vrai(:'dit' LIKE '%20261226401700 n''est pas installee%' AND pg_temp.etat() = (SELECT e FROM avant), 'fonction differente : refuse : ' || :'dit');
SAVEPOINT echec;
CREATE FUNCTION pg_temp.casse() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN RAISE EXCEPTION 'panne'; END $$;
CREATE TRIGGER casse BEFORE INSERT ON public.notifications FOR EACH ROW WHEN (NEW.evenement = 'paiement_relance' AND NEW.params ->> 'montant_mineur' = '500') EXECUTE FUNCTION pg_temp.casse();
\ir ../migrations/20261226401800_allumer_le_premier_paiement.sql
\set dit :LAST_ERROR_MESSAGE
ROLLBACK TO echec;
SELECT pg_temp.vrai(:'dit' LIKE '%echecs au journal : 1' AND pg_temp.etat() = (SELECT e FROM avant), 'un eleve en echec : tout s''annule : ' || :'dit');
\set ON_ERROR_STOP on

-- c. L'allumage : un avis par eleve qui doit, au bon montant ; rien a qui a deja verse ou est a jour.
\ir ../migrations/20261226401800_allumer_le_premier_paiement.sql
SELECT pg_temp.vrai((SELECT value FROM public.app_config WHERE key = 'paiement.premier_avant_cours') = 'true', 'le reglage est allume');
SELECT pg_temp.vrai((SELECT string_agg(right(n.params ->> 'eleve_id', 2) || '=' || (n.params ->> 'montant_mineur'), ' ' ORDER BY n.params ->> 'eleve_id')
  FROM public.notifications n WHERE n.evenement = 'paiement_relance') = '01=5500 02=5500 04=5500 05=500',
  'un avis par eleve, au bon montant : ' || (SELECT string_agg(right(n.params ->> 'eleve_id', 2) || '=' || (n.params ->> 'montant_mineur'), ' ' ORDER BY n.params ->> 'eleve_id') FROM public.notifications n WHERE n.evenement = 'paiement_relance'));
SELECT pg_temp.vrai(pg_temp.avis(3) = 0 AND pg_temp.attendus(3) = '[]' AND pg_temp.avis(6) = 0, 'deja verse, ou a jour : rien n''est reclame');

SELECT pg_temp.vrai(private.fac_etat_paiement(essai.eleve(3)) <> 'a_payer' AND NOT private.fac_eleve_suspendu(essai.eleve(3))
  AND private.fac_manque_jusqu_a(essai.eleve(3), essai.mois()) = 0,
  'le soir meme, avant sa facture, la famille 3 est traitee comme a jour : ' || private.fac_etat_paiement(essai.eleve(3)));

-- d. Rejouer ne refait rien.
TRUNCATE avant; INSERT INTO avant SELECT pg_temp.etat();
\ir ../migrations/20261226401800_allumer_le_premier_paiement.sql
SELECT pg_temp.vrai(pg_temp.etat() = (SELECT e FROM avant), 'rejouer : rien (' || pg_temp.etat() || ')');

-- e. Le matin : la facture de la famille 3 s'emet et se regle avec ce qui est au solde, sans relance ni coupure.
SELECT private.fac_emission_planifiee(private.fac_aujourdhui()); SELECT private.fac_traiter_relances(private.fac_aujourdhui());
SELECT pg_temp.vrai(pg_temp.avis(3) = 0 AND pg_temp.attendus(3) = '[]' AND private.fac_etat_paiement(essai.eleve(3)) = 'paye'
  AND NOT EXISTS (SELECT 1 FROM public.factures_mensuelles WHERE profile_id = essai.eleve(3) AND statut = 'a_financer')
  AND NOT private.fac_eleve_suspendu(essai.eleve(3)), 'la famille 3 : facture reglee seule, rien a payer : ' || coalesce(pg_temp.factures(3), 'sans facture') || ', solde ' || essai.solde(3));
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications WHERE evenement = 'paiement_relance') = 4, 'aucun second avis le matin');
ROLLBACK;
