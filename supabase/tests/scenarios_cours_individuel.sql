-- COURS INDIVIDUEL (22/12/2026, migration 20261222500000).
-- Prouve :
--   1. la direction cree un cours individuel : une place, 79 $ par mois, 2 x 30 minutes, 8,20 $ l'heure pour
--      l'enseignant (45 %) ; ni une famille ni un prix hors bornes ne passent ;
--   2. un second eleve est refuse, la place ne s'augmente pas ;
--   3. le prix du mois : celui du cours pour son eleve, 55 $ pour l'eleve d'une classe de groupe et pour l'eleve sans
--      classe ; la facture suit ;
--   4. la paie : 4,10 $ la seance de 30 minutes, la moitie si l'eleve est absent et son mois paye, la seance entiere
--      des 23 minutes tenues, au prorata en dessous ; la classe de groupe reste a 1,90 $ l'heure ;
--   5. un prix change ne touche jamais un mois deja facture : il vaut au mois suivant ; sans facture, tout de suite ;
--   6. un remboursement compte chaque seance au prix de la classe ou elle a eu lieu.
--   7. l'offre (23/12/2026, 20261226260000) : lue sans compte, 45 minutes au plus, un prix par public ; 3,65 $ l'heure
--      pour un enfant et 4,10 $ pour un adulte a 3 x 45 minutes, le taux de la paie etant inchange.
-- Dates des politiques fixees par le scenario, comme scenarios_paie_45_47.sql. Tout est annule a la fin.
\o /dev/null
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;
-- Le mois du serveur, celui que lisent les fonctions du cours individuel : la derniere heure d'un mois, Paris est deja au suivant.
CREATE FUNCTION pg_temp.mois() RETURNS date LANGUAGE sql AS
  $$ SELECT date_trunc('month', now())::date $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS
  $$ SELECT ('b9300000-0000-4000-8000-0000000000' || p)::uuid $$;
CREATE FUNCTION pg_temp.d(p_seance text) RETURNS timestamptz LANGUAGE sql AS
  $$ SELECT s.started_at FROM public.sessions s WHERE s.id = pg_temp.u(p_seance) $$;
CREATE FUNCTION pg_temp.paie(p_seance text) RETURNS bigint LANGUAGE sql AS
  $$ SELECT m.montant_minor FROM public.tresorerie_mouvements m
      WHERE m.source_type = 'prestation' AND m.source_id = pg_temp.u(p_seance)::text
        AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree' $$;
CREATE FUNCTION pg_temp.motif(p_seance text) RETURNS text LANGUAGE sql AS
  $$ SELECT m.motif FROM public.paie_seances_motifs m WHERE m.session_id = pg_temp.u(p_seance) $$;
CREATE FUNCTION pg_temp.eleve(p_seance text, p_eleve text) RETURNS public.paie_seance_eleves LANGUAGE sql AS
  $$ SELECT e FROM public.paie_seance_eleves e
      WHERE e.session_id = pg_temp.u(p_seance) AND e.profile_id = pg_temp.u(p_eleve) $$;
CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_jwt text := pg_catalog.json_build_object('aal', 'aal1', 'app_metadata',
                        pg_catalog.json_build_object('role', p_role))::text;
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', p_id::text, true);
  PERFORM pg_catalog.set_config('test.uid', p_id::text, true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt, true);
END $$;
CREATE FUNCTION pg_temp.refuse(p_sql text, p_code text) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE p_sql;
  RETURN false;
EXCEPTION WHEN OTHERS THEN
  RETURN SQLSTATE = p_code;
END $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text), pg_temp.vrai(boolean, text), pg_temp.mois(),
  pg_temp.refuse(text, text), pg_temp.u(text) TO authenticated, anon;

-- Les dates des politiques : v2.3.0 en vigueur ce mois-ci, les autres bien avant.
ALTER TABLE public.politiques_commerciales DISABLE TRIGGER politiques_commerciales_immuable;
UPDATE public.politiques_commerciales SET date_effet = CASE version
    WHEN 'v1.0.0' THEN DATE '2000-01-01' WHEN 'v2.0.0' THEN DATE '2000-02-01'
    WHEN 'v2.1.0' THEN DATE '2000-03-01' WHEN 'v2.2.0' THEN DATE '2000-04-01'
    WHEN 'v2.3.0' THEN pg_temp.mois() END
 WHERE version IN ('v1.0.0', 'v2.0.0', 'v2.1.0', 'v2.2.0', 'v2.3.0');
ALTER TABLE public.politiques_commerciales ENABLE TRIGGER politiques_commerciales_immuable;
-- GUIDE-PRIME (20261211210000) : la paie anticipee de v2.3.0 (01/12/2026) suit la date fixee ici, pour
-- que le scenario ne depende pas de la date du jour (le mois passe reste sous v2.2.0).
ALTER TABLE public.politique_paie_effet DISABLE TRIGGER politique_paie_effet_immuable;
UPDATE public.politique_paie_effet SET date_effet_paie = pg_temp.mois() WHERE politique_version = 'v2.3.0';
ALTER TABLE public.politique_paie_effet ENABLE TRIGGER politique_paie_effet_immuable;


CREATE FUNCTION pg_temp.pol() RETURNS public.politiques_commerciales LANGUAGE sql AS
  $$ SELECT private.pai_politique_au(pg_temp.mois()) $$;

-- ------------------------------------------------------------------
-- Fixtures : une direction, une enseignante, un foyer, trois eleves, une classe de groupe.
-- ------------------------------------------------------------------
INSERT INTO auth.users(id, email)
SELECT pg_temp.u(x), 'ind-' || x || '@test.invalid' FROM unnest(ARRAY['a1','b1','d1','e1','e2','e3']) AS x;
INSERT INTO public.households(id, timezone) VALUES (pg_temp.u('f1'), 'Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x.id), x.mat, x.role::public.app_role,
       CASE WHEN x.role IN ('student', 'guardian') THEN pg_temp.u('f1') END,
       x.prenom, 'IND', (CASE x.role WHEN 'teacher' THEN 'provisional_active' ELSE 'active' END)::public.account_status,
       'female'::public.gender
  FROM (VALUES ('a1','IND-ADM-01','admin','Direction'), ('b1','IND-ENS-01','teacher','Maryam'),
               ('d1','IND-TUT-01','guardian','Amina'), ('e1','IND-ELV-01','student','Yasmine'),
               ('e2','IND-ELV-02','student','Nour'), ('e3','IND-ELV-03','student','Hana')) AS x(id, mat, role, prenom);
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode)
SELECT pg_temp.u(x), 'minor'::public.student_type, 'standard'::public.interface_mode
  FROM unnest(ARRAY['e1','e2','e3']) AS x;
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana)
VALUES (pg_temp.u('c1'), pg_temp.u('b1'), 'enfant', 5, 'Classe de groupe IND', 1, 8, 'Europe/Paris');

-- ------------------------------------------------------------------
-- 1. La creation
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
DO $creation$
DECLARE
  v uuid;
  v_creneaux jsonb := '[{"jour":2,"heure":9,"duree":30},{"jour":4,"heure":9,"duree":30}]';
BEGIN
  PERFORM pg_temp.qui(pg_temp.u('d1'), 'guardian');
  PERFORM pg_temp.vrai(pg_temp.refuse(pg_catalog.format(
    'SELECT public.creer_cours_individuel(NULL, %L, %L, %L, %L::jsonb, %L, 7900)',
    'enfant', 'x', 'Europe/Paris', v_creneaux, 'femmes'), '42501'), '1. une famille ne cree pas de cours');
  PERFORM pg_temp.qui(pg_temp.u('a1'), 'admin');
  PERFORM pg_temp.vrai(pg_temp.refuse(pg_catalog.format(
    'SELECT public.creer_cours_individuel(NULL, %L, %L, %L, %L::jsonb, %L, 0)',
    'enfant', 'x', 'Europe/Paris', v_creneaux, 'femmes'), '22023'), '1. un prix hors bornes est refuse');
  v := public.creer_cours_individuel(NULL, 'enfant', 'Cours de Yasmine', 'Europe/Paris', v_creneaux, 'femmes', 7900);
  PERFORM pg_catalog.set_config('test.classe', v::text, true);
  v := public.creer_cours_individuel(NULL, 'enfant', 'Cours sans eleve', 'Europe/Paris',
         '[{"jour":2,"heure":11,"duree":30},{"jour":4,"heure":11,"duree":30}]', 'femmes', 7900);
  PERFORM pg_catalog.set_config('test.classe2', v::text, true);
END
$creation$;
RESET ROLE;
CREATE FUNCTION pg_temp.c() RETURNS uuid LANGUAGE sql AS $$ SELECT pg_catalog.current_setting('test.classe')::uuid $$;
CREATE FUNCTION pg_temp.c2() RETURNS uuid LANGUAGE sql AS $$ SELECT pg_catalog.current_setting('test.classe2')::uuid $$;
GRANT EXECUTE ON FUNCTION pg_temp.c(), pg_temp.c2() TO authenticated;
SELECT pg_temp.vrai((SELECT g.format = 'individuel' AND g.seuil_max = 1 FROM public.groupes g WHERE g.id = pg_temp.c()),
  '1. une classe individuelle, une place');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT pg_temp.vrai((SELECT x ->> 'prix_mineur' = '7900' AND x ->> 'enseignant_heure_mineur' = '820'
                            AND x ->> 'minutes_par_semaine' = '60' AND x ->> 'seances_par_semaine' = '2'
                            AND x -> 'prix_suivant_mineur' = 'null'::jsonb
                       FROM public.cours_individuel(pg_temp.c()) x),
  '1. 79 $ par mois, 2 x 30 minutes, 8,20 $ l''heure pour l''enseignant');
SELECT pg_temp.vrai((SELECT x ->> 'enseignant_heure_mineur' = '1038' FROM public.cours_individuel(pg_temp.c(), 10000) x),
  '1. l''effet d''un prix se lit avant de le poser');
SELECT pg_temp.vrai((SELECT x ->> 'prix_mineur' = '7900' AND x ->> 'prix_adulte_mineur' = '8500'
                            AND x ->> 'duree_minutes' = '45' AND x ->> 'seances_par_semaine' = '3' AND x ->> 'devise' = 'USD'
                       FROM public.cours_individuel(NULL) x),
  '1. les valeurs de depart : 79 $ enfant, 85 $ adulte, 3 x 45 minutes (directeur, 23/12/2026)');
SELECT pg_temp.vrai(public.cours_individuel(pg_temp.u('c1')) IS NULL, '1. rien a lire sur une classe de groupe');
RESET ROLE;

-- ------------------------------------------------------------------
-- 2. Une seule place
-- ------------------------------------------------------------------
UPDATE public.groupes SET teacher_id = pg_temp.u('b1'), etat = 'active' WHERE id = pg_temp.c();
INSERT INTO public.groupe_membres(groupe_id, student_id, joined_at) VALUES
 (pg_temp.c(), pg_temp.u('e1'), pg_temp.mois()), (pg_temp.u('c1'), pg_temp.u('e2'), pg_temp.mois());
SELECT pg_temp.vrai(pg_temp.refuse(pg_catalog.format(
  'INSERT INTO public.groupe_membres(groupe_id, student_id) VALUES (%L, %L)', pg_temp.c(), pg_temp.u('e3')), 'P0001'),
  '2. un second eleve est refuse');
SELECT pg_temp.vrai(pg_temp.refuse(pg_catalog.format(
  'UPDATE public.groupes SET seuil_max = 2 WHERE id = %L', pg_temp.c()), '23514'), '2. la place ne s''augmente pas');

-- ------------------------------------------------------------------
-- 3. Le prix du mois
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(private.fac_tarif_profil(pg_temp.u('e1'), pg_temp.pol()) = 7900
                AND private.fac_tarif_profil(pg_temp.u('e2'), pg_temp.pol()) = 5500
                AND private.fac_tarif_profil(pg_temp.u('e3'), pg_temp.pol()) = 5500,
  '3. 79 $ pour l''eleve du cours, 55 $ en classe de groupe et sans classe');
SELECT pg_temp.vrai((private.fac_mensualite(pg_temp.u('e1'), pg_temp.mois(), pg_temp.pol(), 1, false)
                       -> 'lignes' -> 0 -> 'montant' ->> 'montantMineur')::bigint = 7900
                 OR (private.fac_mensualite(pg_temp.u('e1'), pg_temp.mois(), pg_temp.pol(), 1, false) ->> 'total')::bigint = 7900,
  '3. la facture du mois part de 79 $');
SELECT pg_temp.vrai((private.fac_mensualite(pg_temp.u('e2'), pg_temp.mois(), pg_temp.pol(), 1, false) ->> 'total')::bigint = 5500,
  '3. celle d''une classe de groupe reste a 55 $');
SELECT pg_temp.vrai(private.ind_tarif_seance(pg_temp.u('e1'), pg_temp.pol(), pg_temp.c(), pg_catalog.now()) = 7900
                AND private.ind_tarif_seance(pg_temp.u('e1'), pg_temp.pol(), pg_temp.u('c1'), pg_catalog.now()) = 5500,
  '6. un remboursement compte chaque seance au prix de sa classe');

-- ------------------------------------------------------------------
-- 4. La paie : mois paye pour e1 et e2.
-- ------------------------------------------------------------------
INSERT INTO public.wallets(id, household_id, currency) VALUES (pg_temp.u('d9'), pg_temp.u('f1'), 'USD')
ON CONFLICT DO NOTHING;
INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, beneficiaire_id, confirme_par_prestataire_le)
SELECT w.id, 20000, 'USD', 'credit', pg_temp.u(x), now()
  FROM unnest(ARRAY['e1','e2']) AS x CROSS JOIN (SELECT id FROM public.wallets WHERE household_id = pg_temp.u('f1') LIMIT 1) w;
INSERT INTO public.factures_mensuelles
  (profile_id, household_id, mois, politique_version, devise, rang_familial, lignes, total_mineur, statut)
SELECT pg_temp.u(x.id), pg_temp.u('f1'), pg_temp.mois(), 'v2.3.0', 'USD', 1, '[]'::jsonb, x.total, 'a_financer'
  FROM (VALUES ('e1', 7900), ('e2', 5500)) AS x(id, total);
SELECT private.fac_financer_profil(pg_temp.u(x)) FROM unnest(ARRAY['e1','e2']) AS x;
SELECT pg_temp.vrai((SELECT count(*) = 2 FROM public.factures_mensuelles
                      WHERE statut = 'financee' AND household_id = pg_temp.u('f1')), 'fixture : deux mois payes');

INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
SELECT pg_temp.u(x.id), pg_temp.u('b1'),
       pg_temp.mois() + x.jour * interval '1 day' + interval '3 hours',
       pg_temp.mois() + x.jour * interval '1 day' + interval '3 hours' + x.duree * interval '1 minute',
       'planned', CASE x.classe WHEN 'ind' THEN pg_temp.c() ELSE pg_temp.u('c1') END
  FROM (VALUES ('71', 0, 30, 'ind'), ('72', 1, 30, 'ind'), ('73', 2, 30, 'ind'), ('74', 3, 30, 'ind'),
               ('75', 4, 60, 'c1')) AS x(id, jour, duree, classe);
INSERT INTO public.session_participants(session_id, profile_id, role)
SELECT pg_temp.u(x.s), pg_temp.u(x.e), 'student'::public.participant_role
  FROM (VALUES ('71','e1'), ('72','e1'), ('73','e1'), ('74','e1'), ('75','e2')) AS x(s, e)
ON CONFLICT DO NOTHING;
INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.u(x.s), pg_temp.u(x.p), x.t::public.session_event_type,
       pg_temp.d(x.s) + x.sec * interval '1 second', 'livekit_webhook'
  FROM (VALUES
    (1,'71','b1','joined',0), (2,'71','b1','left',1800), (3,'71','e1','joined',0), (4,'71','e1','left',1800),
    (5,'72','b1','joined',0), (6,'72','b1','left',1800),
    (7,'73','b1','joined',0), (8,'73','b1','left',1380), (9,'73','e1','joined',0), (10,'73','e1','left',1380),
    (11,'74','b1','joined',0), (12,'74','b1','left',900), (13,'74','e1','joined',0), (14,'74','e1','left',900),
    (15,'75','b1','joined',0), (16,'75','b1','left',3600), (17,'75','e2','joined',0), (18,'75','e2','left',3600)
  ) AS x(ordre, s, p, t, sec) ORDER BY x.ordre;
ALTER TABLE public.sessions DISABLE TRIGGER sessions_tresorerie_timestamps;
UPDATE public.sessions SET status = 'preflight' WHERE id::text LIKE 'b9300000-0000-4000-8000-00000000007_';
UPDATE public.sessions SET status = 'in_progress' WHERE id::text LIKE 'b9300000-0000-4000-8000-00000000007_';
UPDATE public.sessions s SET finance_started_at = s.started_at, finance_ended_at = s.ended_at, status = 'ended'
 WHERE s.id::text LIKE 'b9300000-0000-4000-8000-00000000007_';
ALTER TABLE public.sessions ENABLE TRIGGER sessions_tresorerie_timestamps;

SELECT pg_temp.vrai(pg_temp.paie('71') = 410, '4. seance de 30 minutes, eleve present : 4,10 $');
SELECT pg_temp.vrai(pg_temp.paie('72') = 205, '4. eleve absent, mois paye : la moitie, 2,05 $');
SELECT pg_temp.vrai(pg_temp.paie('73') = 410, '4. 23 minutes tenues sur 30 : la seance entiere');
SELECT pg_temp.vrai(pg_temp.paie('74') = 205, '4. 15 minutes tenues sur 30 : 15 minutes payees');
SELECT pg_temp.vrai(pg_temp.paie('75') = 190, '4. la classe de groupe : 1,90 $ l''heure, inchangee');
SELECT pg_temp.vrai(private.pai_minutes_payees(pg_temp.u('71'), pg_temp.pol()) = 30
                AND private.pai_minutes_payees(pg_temp.u('74'), pg_temp.pol()) = 15
                AND (SELECT e.montant = 410 AND e.taux = 820
                       FROM private.h1s_due_estimee(pg_temp.u('71'), pg_temp.pol()) e),
  '4. la duree payee et l''estimation disent la meme chose que la paie');

-- ------------------------------------------------------------------
-- 5. Changer le prix
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('d1'), 'guardian');
SELECT pg_temp.vrai(pg_temp.refuse(pg_catalog.format('SELECT public.cours_individuel_fixer_prix(%L, 9900)', pg_temp.c()), '42501')
                AND pg_temp.refuse(pg_catalog.format('SELECT public.cours_individuel(%L)', pg_temp.c()), '42501'),
  '5. une famille ne lit ni ne change le prix');
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT pg_temp.vrai(pg_temp.refuse(pg_catalog.format('SELECT public.cours_individuel_fixer_prix(%L, 9900)', pg_temp.u('c1')), 'P0002'),
  '5. une classe de groupe n''a pas de prix propre');
SELECT pg_temp.vrai((SELECT x ->> 'prix_mineur' = '9900' AND x -> 'prix_suivant_mineur' = 'null'::jsonb
                       FROM public.cours_individuel_fixer_prix(pg_temp.c2(), 9900) x),
  '5. sans facture ce mois-ci, le prix vaut tout de suite');
SELECT pg_temp.vrai((SELECT x ->> 'prix_mineur' = '7900' AND x ->> 'prix_suivant_mineur' = '9900'
                            AND (x ->> 'prix_suivant_le')::date = (pg_temp.mois() + interval '1 month')::date
                       FROM public.cours_individuel_fixer_prix(pg_temp.c(), 9900) x),
  '5. mois deja facture : 79 $ jusqu''a la fin du mois, 99 $ ensuite');
RESET ROLE;
SELECT pg_temp.vrai(private.fac_tarif_profil(pg_temp.u('e1'), pg_temp.pol()) = 7900
                AND private.fac_tarif_profil_au(pg_temp.u('e1'), pg_temp.pol(), (pg_temp.mois() + interval '1 month')::date) = 9900,
  '5. la facture du mois suivant part de 99 $');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.factures_mensuelles f
                                 WHERE f.profile_id = pg_temp.u('e1') AND f.total_mineur <> 7900),
  '5. la facture emise n''a pas change');

-- ------------------------------------------------------------------
-- 7. L'offre publique et ses reglages
-- ------------------------------------------------------------------
SET LOCAL ROLE anon;
SELECT pg_temp.vrai(public.tarifs_publics() -> 'individuel' = pg_catalog.jsonb_build_object(
  'prixEnfantMineur', 7900, 'prixAdulteMineur', 8500, 'dureeMinutes', 45, 'seancesParSemaine', 3),
  '7. le site lit l''offre sans compte');
SELECT pg_temp.vrai(public.tarifs_publics() ? 'courante' AND public.tarifs_publics() ? 'suivante',
  '7. les tarifs des classes sont toujours rendus');
RESET ROLE;
SELECT pg_temp.vrai(pg_temp.refuse(
  'UPDATE public.app_config SET value = ''46'' WHERE key = ''individuel.duree_minutes''', '22023'),
  '7. 46 minutes : refuse');
SELECT pg_temp.vrai(pg_temp.refuse(
  'UPDATE public.app_config SET value = ''8'' WHERE key = ''individuel.seances_par_semaine''', '22023'),
  '7. 8 seances par semaine : refuse');
SELECT pg_temp.vrai(pg_temp.refuse(
  'UPDATE public.app_config SET value = ''900'' WHERE key = ''individuel.prix_mensuel_adulte_mineur''', '22023'),
  '7. un prix adulte de 9 $ : refuse');
UPDATE public.app_config SET value = '9000' WHERE key = 'individuel.prix_mensuel_adulte_mineur';
SELECT pg_temp.vrai(public.tarifs_publics() #>> '{individuel,prixAdulteMineur}' = '9000',
  '7. un prix change par la direction se lit aussitot sur le site');
UPDATE public.app_config SET value = '8500' WHERE key = 'individuel.prix_mensuel_adulte_mineur';
SET LOCAL ROLE authenticated;
DO $paie$
DECLARE
  v uuid;
BEGIN
  PERFORM pg_temp.qui(pg_temp.u('a1'), 'admin');
  v := public.creer_cours_individuel(NULL, 'enfant', 'Cours enfant 3 x 45', 'Europe/Paris',
    '[{"jour":1,"heure":14,"duree":45},{"jour":3,"heure":14,"duree":45},{"jour":5,"heure":14,"duree":45}]', 'femmes', 7900);
  PERFORM pg_temp.vrai(public.cours_individuel(v) ->> 'enseignant_heure_mineur' = '365', '7. enfant, 3 x 45 : 3,65 $ l''heure');
  v := public.creer_cours_individuel(NULL, 'adulte', 'Cours adulte 3 x 45', 'Europe/Paris',
    '[{"jour":1,"heure":16,"duree":45},{"jour":3,"heure":16,"duree":45},{"jour":5,"heure":16,"duree":45}]', 'femmes', 8500);
  PERFORM pg_temp.vrai(public.cours_individuel(v) ->> 'enseignant_heure_mineur' = '410', '7. adulte, 3 x 45 : 4,10 $ l''heure');
  PERFORM pg_catalog.set_config('test.adulte', v::text, true);
END $paie$;
RESET ROLE;
DELETE FROM private.prix_cours_individuel WHERE groupe_id = pg_catalog.current_setting('test.adulte')::uuid;
SELECT pg_temp.vrai(private.ind_prix(pg_catalog.current_setting('test.adulte')::uuid, pg_temp.mois()) = 8500,
  '7. sans prix pose, un cours d''adulte part du prix adulte');

ROLLBACK;
