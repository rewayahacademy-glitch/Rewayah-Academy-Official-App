-- H16-CAISSE (18/12/2026, migration 20261219100000) : les fonds clients engages ne passent
-- jamais sous zero ; ce qui manque est pris sur la tresorerie libre ; s'il n'y a pas assez,
-- la paie n'est pas ecrite, la seance attend dans la file de la direction avec ce qui est du
-- et ce qui manque, et l'enseignant lit que la seance lui est due et que son versement attend.
-- Decision du directeur du 18/12/2026 (Q11). Carte : docs/current/HARMONISATION-2026-12-17/H16-CAISSE.md.
--
-- Cours d'enfants de 60 minutes, politique v2.3.0 (1,90 $ par eleve present et par heure) :
--  s11  la caisse couvre la paie : 190 ecrits, la caisse revient a 0, rien n'est pris ailleurs
--  s12  la caisse est vide, la tresorerie libre a 3,00 $ : 190 pris sur la tresorerie libre
--  s13  la caisse est vide, la tresorerie libre a 1,10 $ : rien n'est ecrit, la seance attend
--       (il manque 0,80 $) ; « Reessayer » sans argent : elle attend toujours ; l'argent
--       arrive : « Reessayer » ecrit la paie et ferme la ligne
--  s14  duree non mesuree, la direction fixe 1,50 $ sans argent : la decision est ecrite, la
--       paie attend ; l'argent arrive : la paie de 1,50 $ s'ecrit
--  s16  remplacement a 20 minutes (prorata H13, 63 et 127) : chacun lit sa part due
--  s17  remplacant du debut a la fin : il lit 190 dus, la titulaire rien
--  s18  cours conteste, la direction fixe 2,50 $ : refuse sans argent (rien n'est ecrit,
--       l'examen reste ouvert) ; accepte quand la tresorerie libre couvre l'ecart
--  s21  ancien calcul horaire (seance sans classe) : la meme regle
--  s92  la correction de decembre (PAIE-SUITE, ecart +86) : non corrigee sans argent,
--       corrigee quand la tresorerie libre couvre l'ecart
-- Droits : les fonctions de la caisse ne s'executent pas hors postgres ; un enseignant,
-- un comptable ou une direction sans double verification ne reessaie pas une paie.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Tout est annule a
-- la fin. Un echec leve 'H16 ROUGE : ...' ; chaque etape verifiee ecrit 'H16 OK ...'.
\o /dev/null
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'H16 ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'H16 OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.mois() RETURNS date LANGUAGE sql AS
  $$ SELECT date_trunc('month', (now() AT TIME ZONE 'Europe/Paris')::date)::date $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS
  $$ SELECT ('b1600000-0000-4000-8000-0000000000' || p)::uuid $$;
CREATE FUNCTION pg_temp.d(p_seance text) RETURNS timestamptz LANGUAGE sql AS
  $$ SELECT s.started_at FROM public.sessions s WHERE s.id = pg_temp.u(p_seance) $$;
CREATE FUNCTION pg_temp.paie(p_seance text) RETURNS bigint LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT m.montant_minor FROM public.tresorerie_mouvements m
      WHERE m.source_type = 'prestation' AND m.source_id = pg_temp.u(p_seance)::text
        AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree' $$;
-- Le solde d'un coffre (USD, unite mineure), comme les series de la tresorerie.
CREATE FUNCTION pg_temp.solde(p_coffre text) RETURNS bigint LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT coalesce(sum(CASE WHEN m.sens = 'entree' THEN m.montant_ref_minor ELSE -m.montant_ref_minor END), 0)::bigint
       FROM public.tresorerie_mouvements m WHERE m.coffre = p_coffre $$;
-- Le transfert « complement » pris sur la tresorerie libre pour une source.
CREATE FUNCTION pg_temp.complement(p_source text, p_regle text) RETURNS bigint LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT CASE WHEN count(*) = 2
                  AND count(DISTINCT m.transfert_id) = 1
                  AND bool_or(m.coffre = 'tresorerie_libre' AND m.sens = 'sortie')
                  AND bool_or(m.coffre = 'fonds_clients_engages' AND m.sens = 'entree')
                 THEN max(m.montant_ref_minor) END
       FROM public.tresorerie_mouvements m
      WHERE m.source_type = 'transfert_interne' AND m.source_id = p_source AND m.regle = p_regle $$;
-- Une ligne de fixture : de l'argent qui entre (ou qui sort, pour vider la caisse).
CREATE FUNCTION pg_temp.argent(p_coffre text, p_sens text, p_montant bigint, p_etiquette text) RETURNS void
LANGUAGE sql AS $$
  INSERT INTO public.tresorerie_mouvements (coffre, sens, montant_minor, devise, montant_ref_minor, devise_ref,
                                           survenu_le, source_type, regle, source_id)
  VALUES (p_coffre, p_sens, p_montant, 'USD', p_montant, 'USD', now(),
          CASE p_sens WHEN 'entree' THEN 'encaissement' ELSE 'remboursement' END, 'fixture_h16',
          'h16-' || p_etiquette) $$;
CREATE FUNCTION pg_temp.fonds(p_seance text) RETURNS public.tresorerie_a_reprendre LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT q FROM public.tresorerie_a_reprendre q
      WHERE q.source_type = 'prestation' AND q.source_id = pg_temp.u(p_seance)::text
        AND q.raison = 'fonds_insuffisants' $$;
CREATE FUNCTION pg_temp.ouvertes(p_seance text) RETURNS integer LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT count(*)::integer FROM public.tresorerie_a_reprendre q
      WHERE q.source_type = 'prestation' AND q.source_id = pg_temp.u(p_seance)::text AND q.traite_le IS NULL $$;
-- Les ecritures de la paie d'une seance (le complement de la tresorerie libre se lit a part).
CREATE FUNCTION pg_temp.mouvements(p_seance text) RETURNS integer LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT count(*)::integer FROM public.tresorerie_mouvements m
      WHERE m.source_type = 'prestation' AND m.source_id = pg_temp.u(p_seance)::text $$;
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
CREATE FUNCTION pg_temp.seance_json(p_j jsonb, p_seance text) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT x FROM jsonb_array_elements(p_j) x WHERE x ->> 'seanceId' = pg_temp.u(p_seance)::text $$;
CREATE FUNCTION pg_temp.revenus(p_seance text) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT pg_temp.seance_json(public.mes_revenus_enseignant(pg_temp.mois()) -> 'seances', p_seance) $$;
CREATE FUNCTION pg_temp.file(p_seance text) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT pg_temp.seance_json(public.paie_seances_a_regler() -> 'seances', p_seance) $$;
CREATE FUNCTION pg_temp.examen(p_seance text, p_ens text, p_nature text) RETURNS public.paie_examens
LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT e FROM public.paie_examens e
      WHERE e.session_id = pg_temp.u(p_seance) AND e.enseignant_id = pg_temp.u(p_ens) AND e.nature = p_nature $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text, text), pg_temp.vrai(boolean, text), pg_temp.mois(),
  pg_temp.refuse(text, text, text), pg_temp.u(text), pg_temp.seance_json(jsonb, text), pg_temp.revenus(text),
  pg_temp.file(text), pg_temp.examen(text, text, text), pg_temp.paie(text), pg_temp.solde(text),
  pg_temp.fonds(text), pg_temp.ouvertes(text), pg_temp.mouvements(text), pg_temp.complement(text, text)
  TO authenticated, anon;
-- Le resultat d'un geste, lu par l'instruction suivante (une instruction ne relit pas ce
-- qu'elle vient d'ecrire, et l'ordre d'un AND n'est pas garanti).
CREATE TEMP TABLE gestes (etape text PRIMARY KEY, j jsonb, n bigint, le timestamptz);
GRANT ALL ON gestes TO authenticated, anon;

-- ------------------------------------------------------------------
-- Personnes et classes
-- ------------------------------------------------------------------
INSERT INTO auth.users(id, email)
SELECT pg_temp.u(x), 'h16-' || x || '@test.invalid'
  FROM unnest(ARRAY['a1','a2','b1','b2','e1','e2']) AS x;
INSERT INTO public.households(id, timezone) VALUES (pg_temp.u('f1'), 'Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x.id), x.mat, x.role::public.app_role,
       CASE WHEN x.role = 'student' THEN pg_temp.u('f1') END,
       x.prenom, 'H16', (CASE x.role WHEN 'teacher' THEN 'provisional_active' ELSE 'active' END)::public.account_status,
       'female'::public.gender
  FROM (VALUES
   ('a1','H16-ADM-01','admin','Direction'),
   ('a2','H16-CPT-01','accountant','Comptable'),
   ('b1','H16-ENS-01','teacher','Titulaire'),
   ('b2','H16-ENS-02','teacher','Remplacante'),
   ('e1','H16-ELV-01','student','Eleve A'),
   ('e2','H16-ELV-02','student','Eleve B')) AS x(id, mat, role, prenom);
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode)
SELECT pg_temp.u(x), 'minor'::public.student_type, 'standard'::public.interface_mode
  FROM unnest(ARRAY['e1','e2']) AS x;
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
 (pg_temp.u('c1'), pg_temp.u('b1'), 'enfant', 6, 'Classe H16 enfants', 1, 8, 'Europe/Paris');

SELECT pg_temp.vrai(pg_temp.solde('fonds_clients_engages') = 0 AND pg_temp.solde('tresorerie_libre') = 0,
  'depart : base neuve, les fonds clients engages et la tresorerie libre sont a zero');

-- Le temoin du scenario : apres chaque instruction qui ecrit dans la tresorerie, les fonds
-- clients engages ne sont jamais sous zero (annule avec le reste a la fin).
CREATE TEMP TABLE temoin (n integer NOT NULL);
INSERT INTO temoin VALUES (0);
GRANT ALL ON temoin TO authenticated, anon;
CREATE FUNCTION pg_temp.temoin_caisse() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  UPDATE temoin SET n = n + 1;
  IF pg_temp.solde('fonds_clients_engages') < 0 THEN
    RAISE EXCEPTION 'H16 ROUGE : les fonds clients engages sont passes sous zero (%)', pg_temp.solde('fonds_clients_engages');
  END IF;
  RETURN NULL;
END $$;
CREATE TRIGGER h16_temoin_caisse AFTER INSERT ON public.tresorerie_mouvements
  FOR EACH STATEMENT EXECUTE FUNCTION pg_temp.temoin_caisse();
-- H16-BIS (19/12/2026, migration 20261220900000) : depuis, l'arrivee de l'argent reprend seule
-- les paies qui l'attendent. Ce scenario prouve le bouton « Reessayer la paie » a la main
-- (toujours la, pour une seance que la reprise a laissee) : la reprise automatique est coupee
-- ici, pour ce scenario seulement (annule a la fin) ; elle se prouve dans
-- scenarios_h16bis_reprise.sql.
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_trigger t WHERE t.tgrelid = 'public.tresorerie_mouvements'::regclass
                AND t.tgname = 'tresorerie_mouvements_h16bis_reprise') THEN
    ALTER TABLE public.tresorerie_mouvements DISABLE TRIGGER tresorerie_mouvements_h16bis_reprise;
  END IF;
END $$;

-- ------------------------------------------------------------------
-- 1. La correction de decembre (PAIE-SUITE) : s92, ecart +86
-- ------------------------------------------------------------------
-- Copie reduite de scenarios_paie_suite.sql : e2 a son mois de decembre paye (absente,
-- elle compte pour moitie sous v2.3.0) ; s92 est payee 199 sous v2.2.0 avant GUIDE-PRIME.
INSERT INTO public.wallets(id, household_id, currency) VALUES (pg_temp.u('d9'), pg_temp.u('f1'), 'USD');
INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, beneficiaire_id, confirme_par_prestataire_le)
VALUES (pg_temp.u('d9'), 5500, 'USD', 'credit', pg_temp.u('e2'), now());
INSERT INTO public.factures_mensuelles
  (profile_id, household_id, mois, politique_version, devise, rang_familial, lignes, total_mineur, statut)
VALUES (pg_temp.u('e2'), pg_temp.u('f1'), DATE '2026-12-01', 'v2.2.0', 'USD', 1, '[]'::jsonb, 5500, 'a_financer');
SELECT private.fac_financer_profil(pg_temp.u('e2'));
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
VALUES (pg_temp.u('92'), pg_temp.u('b1'), TIMESTAMPTZ '2026-12-02 08:00+01', TIMESTAMPTZ '2026-12-02 09:00+01',
        'planned', pg_temp.u('c1'));
INSERT INTO public.session_participants(session_id, profile_id, role)
SELECT pg_temp.u('92'), pg_temp.u(x), 'student'::public.participant_role FROM unnest(ARRAY['e1','e2']) AS x;
INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.u('92'), pg_temp.u(x.p), x.t::public.session_event_type,
       pg_temp.d('92') + x.sec * interval '1 second', 'livekit_webhook'
  FROM (VALUES (1,'b1','joined',0), (2,'b1','left',3600), (3,'e1','joined',0), (4,'e1','left',3600)) AS x(ordre, p, t, sec)
 ORDER BY x.ordre;
INSERT INTO public.lesson_reports(session_id, idempotency_key, content, author_profile_id)
VALUES (pg_temp.u('92'), 'h16-cahier-92', jsonb_build_object('version', 1, 'session_id', pg_temp.u('92')), pg_temp.u('b1'));
ALTER TABLE public.politique_paie_effet DISABLE TRIGGER politique_paie_effet_immuable;
UPDATE public.politique_paie_effet SET date_effet_paie = DATE '2027-01-01' WHERE politique_version = 'v2.3.0';
SELECT pg_temp.fermer('92');
UPDATE public.politique_paie_effet SET date_effet_paie = DATE '2026-12-01' WHERE politique_version = 'v2.3.0';
ALTER TABLE public.politique_paie_effet ENABLE TRIGGER politique_paie_effet_immuable;
SELECT pg_temp.vrai(pg_temp.paie('92') = 199, 's92 payee 199 sous v2.2.0 (la caisse avait l''argent)');

-- La caisse se vide (fixture) : ni les fonds clients engages ni la tresorerie libre ne
-- couvrent l'ecart de +86.
SELECT pg_temp.argent('fonds_clients_engages', 'sortie', pg_temp.solde('fonds_clients_engages'), 'vider-1');
SELECT pg_temp.vrai(pg_temp.solde('fonds_clients_engages') = 0, 'fixture : la caisse est vide');
INSERT INTO gestes(etape, n) SELECT 'corriger-1', private.pai_corriger_politique_paie(DATE '2026-12-01');
SELECT pg_temp.vrai((SELECT n FROM gestes WHERE etape = 'corriger-1') = 0
                AND NOT EXISTS (SELECT 1 FROM public.paie_corrections_seance k WHERE k.session_id = pg_temp.u('92'))
                AND NOT EXISTS (SELECT 1 FROM public.tresorerie_mouvements m
                                 WHERE m.source_type IN ('correction', 'transfert_interne')
                                   AND m.source_id = pg_temp.u('92')::text)
                AND pg_temp.solde('fonds_clients_engages') = 0,
  'correction sans argent : s92 n''est pas corrigee, rien n''est ecrit, la caisse reste a zero');
SELECT pg_temp.argent('tresorerie_libre', 'entree', 100, 'libre-92');
INSERT INTO gestes(etape, n) SELECT 'corriger-2', private.pai_corriger_politique_paie(DATE '2026-12-01');
SELECT pg_temp.vrai((SELECT n FROM gestes WHERE etape = 'corriger-2') = 1
                AND (SELECT k.ecart_minor FROM public.paie_corrections_seance k WHERE k.session_id = pg_temp.u('92')) = 86
                AND pg_temp.complement(pg_temp.u('92')::text, 'h16_complement_correction') = 86
                AND pg_temp.solde('fonds_clients_engages') = 0 AND pg_temp.solde('tresorerie_libre') = 14,
  'correction quand la tresorerie libre couvre : +86 ecrits, 86 pris sur la tresorerie libre, la caisse a zero');
SELECT pg_temp.argent('tresorerie_libre', 'sortie', 14, 'vider-libre-92');

-- ------------------------------------------------------------------
-- Les seances du mois (v2.3.0 en vigueur ce mois-ci, paie comprise)
-- ------------------------------------------------------------------
ALTER TABLE public.politiques_commerciales DISABLE TRIGGER politiques_commerciales_immuable;
UPDATE public.politiques_commerciales SET date_effet = CASE version
    WHEN 'v1.0.0' THEN DATE '2000-01-01' WHEN 'v2.0.0' THEN DATE '2000-02-01'
    WHEN 'v2.1.0' THEN DATE '2000-03-01' WHEN 'v2.2.0' THEN DATE '2000-04-01'
    WHEN 'v2.3.0' THEN pg_temp.mois() END
 WHERE version IN ('v1.0.0', 'v2.0.0', 'v2.1.0', 'v2.2.0', 'v2.3.0');
ALTER TABLE public.politiques_commerciales ENABLE TRIGGER politiques_commerciales_immuable;
ALTER TABLE public.politique_paie_effet DISABLE TRIGGER politique_paie_effet_immuable;
UPDATE public.politique_paie_effet SET date_effet_paie = pg_temp.mois() WHERE politique_version = 'v2.3.0';
ALTER TABLE public.politique_paie_effet ENABLE TRIGGER politique_paie_effet_immuable;

INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
SELECT pg_temp.u(x.id), pg_temp.u('b1'),
       pg_temp.mois() + x.jour * interval '1 day' + interval '8 hours',
       pg_temp.mois() + x.jour * interval '1 day' + interval '9 hours',
       'planned', pg_temp.u('c1')
  FROM (VALUES ('11', 0), ('12', 1), ('13', 2), ('14', 3), ('16', 4), ('17', 5), ('18', 6)) AS x(id, jour);
INSERT INTO public.session_participants(session_id, profile_id, role)
SELECT pg_temp.u(x), pg_temp.u('e1'), 'student'::public.participant_role
  FROM unnest(ARRAY['11','12','13','14','16','17','18']) AS x;
INSERT INTO public.lesson_reports(session_id, idempotency_key, content, author_profile_id)
SELECT pg_temp.u(x), 'h16-cahier-' || x,
       jsonb_build_object('version', 1, 'eleves', jsonb_build_array()), pg_temp.u('b1')
  FROM unnest(ARRAY['11','12','13','14','16','17','18']) AS x;
-- s16 : remplacee a 20 minutes par b2 ; s17 : b2 remplace des le debut.
INSERT INTO public.remplacements_seance
  (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence, cree_le)
VALUES (pg_temp.u('16'), 'remplacement_pris', pg_temp.u('b1'), pg_temp.u('b2'), pg_temp.u('b2'),
        pg_temp.u('96'), pg_temp.d('16') + interval '20 minutes'),
       (pg_temp.u('17'), 'remplacement_pris', pg_temp.u('b1'), pg_temp.u('b2'), pg_temp.u('b2'),
        pg_temp.u('97'), pg_temp.d('17') - interval '5 minutes');
INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.u(x.s), pg_temp.u(x.p), x.t::public.session_event_type,
       pg_temp.d(x.s) + x.sec * interval '1 second', 'livekit_webhook'
  FROM (VALUES
    (1,'11','b1','joined',0), (2,'11','b1','left',3600),
    (3,'12','b1','joined',0), (4,'12','b1','left',3600),
    (5,'13','b1','joined',0), (6,'13','b1','left',3600),
    (11,'16','b1','joined',0), (12,'16','b1','left',1200),
    (13,'16','b2','joined',1200), (14,'16','b2','left',3600),
    (15,'17','b2','joined',0), (16,'17','b2','left',3600),
    (17,'18','b1','joined',0), (18,'18','b1','left',3600),
    (20,'11','e1','joined',0), (21,'11','e1','left',3600),
    (22,'12','e1','joined',0), (23,'12','e1','left',3600),
    (24,'13','e1','joined',0), (25,'13','e1','left',3600),
    (26,'14','e1','joined',0), (27,'14','e1','left',3600),
    (30,'16','e1','joined',0), (31,'16','e1','left',3600),
    (32,'17','e1','joined',0), (33,'17','e1','left',3600),
    (34,'18','e1','joined',0), (35,'18','e1','left',3600)
  ) AS x(ordre, s, p, t, sec)
 ORDER BY x.ordre;

-- ------------------------------------------------------------------
-- 2. s11 : la caisse couvre la paie
-- ------------------------------------------------------------------
SELECT pg_temp.argent('fonds_clients_engages', 'entree', 190, 'encaissement-11');
SELECT pg_temp.fermer('11');
SELECT pg_temp.vrai(pg_temp.paie('11') = 190 AND pg_temp.solde('fonds_clients_engages') = 0
                AND pg_temp.complement(pg_temp.u('11')::text, 'h16_complement_paie') IS NULL
                AND pg_temp.fonds('11') IS NULL AND pg_temp.ouvertes('11') = 0,
  's11 : la caisse couvre : 190 ecrits, la caisse revient a zero, rien n''est pris sur la tresorerie libre');

-- ------------------------------------------------------------------
-- 3. s12 : la caisse est vide, la tresorerie libre complete
-- ------------------------------------------------------------------
SELECT pg_temp.argent('tresorerie_libre', 'entree', 300, 'libre-12');
SELECT pg_temp.fermer('12');
SELECT pg_temp.vrai(pg_temp.paie('12') = 190
                AND pg_temp.complement(pg_temp.u('12')::text, 'h16_complement_paie') = 190
                AND pg_temp.solde('fonds_clients_engages') = 0 AND pg_temp.solde('tresorerie_libre') = 110
                AND (SELECT bool_and(m.motif IS NOT NULL AND m.note LIKE 'caisse 0, sortie 190, complement 190%')
                       FROM public.tresorerie_mouvements m
                      WHERE m.source_type = 'transfert_interne' AND m.source_id = pg_temp.u('12')::text),
  's12 : 190 pris sur la tresorerie libre (un transfert interne avec son motif), la caisse a zero, 110 restent libres');
INSERT INTO gestes(etape, n) SELECT 's12-rejouer', public.remuneration_due_seance(pg_temp.u('12'));
SELECT pg_temp.vrai((SELECT n FROM gestes WHERE etape = 's12-rejouer') = 190 AND pg_temp.mouvements('12') = 2
                AND (SELECT count(*) FROM public.tresorerie_mouvements m
                      WHERE m.source_type = 'transfert_interne' AND m.source_id = pg_temp.u('12')::text) = 2,
  's12 : rejouer la paie n''ecrit rien de plus, ni paie ni complement');

-- ------------------------------------------------------------------
-- 4. s13 : ni la caisse ni la tresorerie libre ne suffisent
-- ------------------------------------------------------------------
SELECT pg_temp.fermer('13');
SELECT pg_temp.vrai(pg_temp.paie('13') IS NULL AND pg_temp.mouvements('13') = 0
                AND pg_temp.complement(pg_temp.u('13')::text, 'h16_complement_paie') IS NULL
                AND pg_temp.solde('fonds_clients_engages') = 0 AND pg_temp.solde('tresorerie_libre') = 110
                AND (pg_temp.fonds('13')).fonds_du_minor = 190 AND (pg_temp.fonds('13')).fonds_devise = 'USD'
                AND (pg_temp.fonds('13')).fonds_manque_ref_minor = 80
                AND (pg_temp.fonds('13')).fonds_constate_le IS NOT NULL
                AND (pg_temp.fonds('13')).traite_le IS NULL,
  's13 : rien n''est ecrit ; la seance attend dans la file : 190 dus, il manque 80, constate maintenant');
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.paie_seances_motifs mo WHERE mo.session_id = pg_temp.u('13'))
                AND EXISTS (SELECT 1 FROM public.paie_seance_eleves pe WHERE pe.session_id = pg_temp.u('13')),
  's13 : le motif du montant est ecrit (qui est compte, combien de minutes), la paie non');

SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a2'), 'accountant');
SELECT pg_temp.vrai(
  (pg_temp.file('13') ->> 'etat') = 'en_file'
  AND (pg_temp.file('13') ->> 'cause') = 'fonds_insuffisants'
  AND (pg_temp.file('13') ->> 'geste') = 'reprendre'
  AND (pg_temp.file('13') #>> '{fonds,du,mineur}')::bigint = 190
  AND (pg_temp.file('13') #>> '{fonds,du,devise}') = 'USD'
  AND (pg_temp.file('13') #>> '{fonds,manque,mineur}')::bigint = 80
  AND (pg_temp.file('13') #>> '{fonds,depuis}') IS NOT NULL
  AND (pg_temp.file('13') ->> 'montant') IS NULL
  AND (pg_temp.file('13') ->> 'payeeLe') IS NULL,
  's13 : la file dit la cause, ce qui est du, ce qui manque, depuis quand ; aucun montant paye');
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai(
  (pg_temp.revenus('13') ->> 'attente') = 'direction'
  AND (pg_temp.revenus('13') #>> '{attenteFonds,du,mineur}')::bigint = 190
  AND (pg_temp.revenus('13') #>> '{attenteFonds,depuis}') IS NOT NULL
  AND (pg_temp.revenus('11') -> 'attenteFonds') = 'null'::jsonb
  AND (SELECT count(*) FROM public.tresorerie_a_reprendre) = 0,
  's13 : l''enseignant lit que la seance lui est due (190) et que son versement attend ; il ne lit pas la file');
SELECT pg_temp.vrai(pg_temp.refuse($q$SELECT public.paie_seance_reprendre(pg_temp.u('13'))$q$, '42501'),
  'un enseignant ne reessaie pas une paie');
SELECT pg_temp.vrai(pg_temp.refuse($q$SELECT public.paie_contester(pg_temp.u('13'), 'Je conteste un cours qui attend son versement.')$q$, '22023', 'cours_en_file'),
  's13 : un cours dont la paie attend ne se conteste pas (la direction l''a deja devant elle)');
SELECT pg_temp.qui(pg_temp.u('a2'), 'accountant');
SELECT pg_temp.vrai(pg_temp.refuse($q$SELECT public.paie_seance_reprendre(pg_temp.u('13'))$q$, '42501'),
  'un comptable lit la file mais ne reessaie pas une paie');
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin', 'aal1');
SELECT pg_temp.vrai(pg_temp.refuse($q$SELECT public.paie_seance_reprendre(pg_temp.u('13'))$q$, '42501'),
  'sans double verification, la direction ne reessaie pas une paie');

-- « Reessayer » sans argent : la seance attend toujours, le manque est relu.
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
INSERT INTO gestes(etape, le) SELECT 's13-constate', (pg_temp.fonds('13')).fonds_constate_le;
INSERT INTO gestes(etape, j) SELECT 's13-a', public.paie_seance_reprendre(pg_temp.u('13'));
SELECT pg_temp.vrai(
  (SELECT j ->> 'cause' FROM gestes WHERE etape = 's13-a') = 'fonds_insuffisants'
  AND (SELECT j ->> 'etat' FROM gestes WHERE etape = 's13-a') = 'en_file'
  AND (pg_temp.file('13') ->> 'etat') = 'en_file'
  AND (pg_temp.file('13') #>> '{fonds,manque,mineur}')::bigint = 80
  AND pg_temp.paie('13') IS NULL AND pg_temp.mouvements('13') = 0
  AND (pg_temp.fonds('13')).fonds_constate_le > (SELECT le FROM gestes WHERE etape = 's13-constate')
  AND pg_temp.ouvertes('13') = 1,
  's13 : reessayer sans argent : rien n''est ecrit, la seance attend toujours, le manque est relu (80)');
RESET ROLE;

-- Un essai qui s'arreterait ailleurs : la ligne n'est plus la cause en cours.
SELECT private.h16_essai(pg_temp.u('13'));
SELECT pg_temp.vrai((private.h1s_seance_json(pg_temp.u('13')) ->> 'cause') <> 'fonds_insuffisants'
                AND (private.h1s_seance_json(pg_temp.u('13')) -> 'fonds') = 'null'::jsonb
                AND private.h16_attente_fonds_json(pg_temp.u('13'), pg_temp.u('b1')) IS NULL,
  's13 : un essai plus recent que le manque constate : la file ne dit plus « fonds insuffisants »');
SELECT public.remuneration_due_seance(pg_temp.u('13'));
SELECT pg_temp.vrai((private.h1s_seance_json(pg_temp.u('13')) ->> 'cause') = 'fonds_insuffisants',
  's13 : un nouvel essai arrete faute d''argent : la cause revient');

-- L'argent arrive (une famille paie 0,80 $) : « Reessayer » ecrit la paie.
SELECT pg_temp.argent('fonds_clients_engages', 'entree', 80, 'encaissement-13');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
INSERT INTO gestes(etape, j) SELECT 's13-b', public.paie_seance_reprendre(pg_temp.u('13'));
SELECT pg_temp.vrai(
  (SELECT j ->> 'etat' FROM gestes WHERE etape = 's13-b') = 'payee'
  AND pg_temp.paie('13') = 190
  AND pg_temp.complement(pg_temp.u('13')::text, 'h16_complement_paie') = 110
  AND pg_temp.solde('fonds_clients_engages') = 0 AND pg_temp.solde('tresorerie_libre') = 0
  AND pg_temp.ouvertes('13') = 0
  AND (pg_temp.fonds('13')).traite_par = pg_temp.u('a1')
  AND (pg_temp.fonds('13')).traite_motif = 'Paie de la séance écrite.'
  AND pg_temp.file('13') IS NULL,
  's13 : l''argent est la : 190 ecrits (80 de la caisse, 110 de la tresorerie libre), la ligne se ferme, qui et quoi ecrits');
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai((pg_temp.revenus('13') ->> 'attente') IS NULL
                AND (pg_temp.revenus('13') -> 'attenteFonds') = 'null'::jsonb,
  's13 : l''enseignant ne lit plus d''attente');
RESET ROLE;

-- ------------------------------------------------------------------
-- 5. s14 : la direction fixe le montant, l'argent manque
-- ------------------------------------------------------------------
ALTER TABLE public.sessions DISABLE TRIGGER USER;
UPDATE public.sessions s SET status = 'ended' WHERE s.id = pg_temp.u('14');
ALTER TABLE public.sessions ENABLE TRIGGER USER;
SELECT public.x217_mettre_en_file('prestation', pg_temp.u('14')::text, 'duree_indeterminee');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT pg_temp.vrai((pg_temp.file('14') ->> 'cause') = 'duree_non_mesuree',
  's14 : la duree n''est pas mesuree, la direction decide');
INSERT INTO gestes(etape, j)
SELECT 's14-a', public.paie_seance_fixer_montant(pg_temp.u('14'), 150, 'Cours tenu, la mesure a echoue.');
SELECT pg_temp.vrai(
  (SELECT j ->> 'cause' FROM gestes WHERE etape = 's14-a') = 'fonds_insuffisants'
  AND pg_temp.paie('14') IS NULL AND pg_temp.mouvements('14') = 0
  AND (pg_temp.file('14') #>> '{decision,montant,mineur}')::bigint = 150
  AND (pg_temp.file('14') #>> '{decision,par}') IS NOT NULL
  AND (pg_temp.file('14') #>> '{fonds,du,mineur}')::bigint = 150
  AND (pg_temp.file('14') #>> '{fonds,manque,mineur}')::bigint = 150
  AND pg_temp.solde('fonds_clients_engages') = 0,
  's14 : montant fixe sans argent : la decision est ecrite (150, par qui), la paie attend, il manque 150');
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai((pg_temp.revenus('14') ->> 'attente') = 'direction'
                AND (pg_temp.revenus('14') #>> '{attenteFonds,du,mineur}')::bigint = 150,
  's14 : l''enseignant lit les 150 qui lui sont dus');
RESET ROLE;
SELECT pg_temp.argent('fonds_clients_engages', 'entree', 150, 'encaissement-14');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
INSERT INTO gestes(etape, j) SELECT 's14-b', public.paie_seance_reprendre(pg_temp.u('14'));
SELECT pg_temp.vrai((SELECT j ->> 'etat' FROM gestes WHERE etape = 's14-b') = 'payee'
                AND pg_temp.paie('14') = 150 AND pg_temp.ouvertes('14') = 0
                AND pg_temp.solde('fonds_clients_engages') = 0,
  's14 : l''argent est la : les 150 fixes par la direction sont ecrits, toutes les lignes se ferment');
RESET ROLE;

-- ------------------------------------------------------------------
-- 6. s16 (prorata H13) et s17 (remplacant seul)
-- ------------------------------------------------------------------
SELECT pg_temp.fermer('16');
SELECT pg_temp.fermer('17');
SELECT pg_temp.vrai(pg_temp.paie('16') IS NULL AND pg_temp.paie('17') IS NULL
                AND (pg_temp.fonds('16')).fonds_du_minor = 190 AND (pg_temp.fonds('17')).fonds_du_minor = 190
                AND pg_temp.solde('fonds_clients_engages') = 0,
  's16 et s17 : rien n''est ecrit, chacune attend avec 190 dus');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai((pg_temp.revenus('16') #>> '{attenteFonds,du,mineur}')::bigint = 63
                AND pg_temp.revenus('17') IS NULL,
  's16 : la titulaire lit sa part due (63, 20 minutes) ; s17 n''est pas a elle');
SELECT pg_temp.qui(pg_temp.u('b2'), 'teacher');
SELECT pg_temp.vrai((pg_temp.revenus('16') #>> '{attenteFonds,du,mineur}')::bigint = 127
                AND (pg_temp.revenus('17') ->> 'attente') = 'direction'
                AND (pg_temp.revenus('17') #>> '{attenteFonds,du,mineur}')::bigint = 190,
  's16 : la remplacante lit sa part due (127, 40 minutes) ; s17 : 190 dus, toute la seance');
RESET ROLE;
SELECT pg_temp.argent('fonds_clients_engages', 'entree', 380, 'encaissement-16-17');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT public.paie_seance_reprendre(pg_temp.u('16'));
SELECT public.paie_seance_reprendre(pg_temp.u('17'));
RESET ROLE;
SELECT pg_temp.vrai(pg_temp.paie('16') = 190 AND pg_temp.paie('17') = 190
                AND private.h13_montant_enseignant(pg_temp.u('16'), pg_temp.u('b1')) = 63
                AND private.h13_montant_enseignant(pg_temp.u('16'), pg_temp.u('b2')) = 127
                AND private.h13_montant_enseignant(pg_temp.u('17'), pg_temp.u('b2')) = 190
                AND pg_temp.ouvertes('16') = 0 AND pg_temp.ouvertes('17') = 0
                AND pg_temp.solde('fonds_clients_engages') = 0,
  's16 et s17 : l''argent est la : 63 et 127 au prorata, 190 a la remplacante ; les lignes se ferment');

-- ------------------------------------------------------------------
-- 7. s18 : un cours conteste, la direction fixe plus, l'argent manque
-- ------------------------------------------------------------------
SELECT pg_temp.argent('fonds_clients_engages', 'entree', 190, 'encaissement-18');
SELECT pg_temp.fermer('18');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT public.paie_contester(pg_temp.u('18'), 'J''ai prepare un support en plus pour ce cours.');
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
INSERT INTO gestes(etape, n)
SELECT 's18-refus', pg_temp.refuse(format($q$SELECT public.paie_examen_decider(%L, 250, 'Le support merite 2,50 $.')$q$,
                                          (pg_temp.examen('18','b1','contestation')).id), '22023', 'fonds_insuffisants')::int;
SELECT pg_temp.vrai(pg_temp.paie('18') = 190 AND pg_temp.solde('fonds_clients_engages') = 0
                AND (SELECT n FROM gestes WHERE etape = 's18-refus') = 1
                AND (pg_temp.examen('18','b1','contestation')).statut = 'ouvert'
                AND NOT EXISTS (SELECT 1 FROM public.tresorerie_mouvements m
                                 WHERE m.source_id = (pg_temp.examen('18','b1','contestation')).id::text)
                AND pg_temp.solde('fonds_clients_engages') = 0,
  's18 : fixer 250 sans argent est refuse, rien n''est ecrit, l''examen reste ouvert');
RESET ROLE;
CREATE TEMP TABLE detail_18 (d jsonb);
DO $$
BEGIN
  PERFORM pg_temp.qui(pg_temp.u('a1'), 'admin');
  SET LOCAL ROLE authenticated;
  PERFORM public.paie_examen_decider((pg_temp.examen('18','b1','contestation')).id, 250, 'Le support merite 2,50 $.');
EXCEPTION WHEN OTHERS THEN
  DECLARE v_detail text;
  BEGIN
    GET STACKED DIAGNOSTICS v_detail = PG_EXCEPTION_DETAIL;
    RESET ROLE;
    INSERT INTO detail_18 VALUES (v_detail::jsonb);
  END;
END $$;
RESET ROLE;
SELECT pg_temp.vrai((SELECT (d ->> 'manqueMineur')::bigint = 60 AND d ->> 'devise' = 'USD' FROM detail_18),
  's18 : le refus dit ce qui manque (60, USD) dans son detail');
SELECT pg_temp.argent('tresorerie_libre', 'entree', 60, 'libre-18');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT public.paie_examen_decider((pg_temp.examen('18','b1','contestation')).id, 250, 'Le support merite 2,50 $.');
RESET ROLE;
SELECT pg_temp.vrai((pg_temp.examen('18','b1','contestation')).statut = 'montant_fixe'
                AND private.h13_montant_enseignant(pg_temp.u('18'), pg_temp.u('b1')) = 250
                AND pg_temp.complement((pg_temp.examen('18','b1','contestation')).id::text, 'h16_complement_examen') = 60
                AND pg_temp.solde('fonds_clients_engages') = 0 AND pg_temp.solde('tresorerie_libre') = 0,
  's18 : la tresorerie libre couvre l''ecart : 250 fixes, 60 pris sur la tresorerie libre, la caisse a zero');

-- ------------------------------------------------------------------
-- 8. s21 : l'ancien calcul horaire (seance sans classe)
-- ------------------------------------------------------------------
INSERT INTO public.regles_remuneration_enseignant(enseignant_id, taux_minor_par_heure, devise, date_effet, motif, cree_par)
VALUES (NULL, 18000, 'USD', DATE '2000-01-01', 'H16 regle de test', pg_temp.u('a1'));
INSERT INTO public.politique_allocation_coffres(date_effet, taux_taxes_permille, taux_charges_permille, taux_reserve_permille, cree_par)
VALUES (DATE '2000-01-01', 100, 100, 100, pg_temp.u('a1'));
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status)
VALUES (pg_temp.u('21'), pg_temp.u('b1'), pg_temp.mois() + interval '7 days 8 hours',
        pg_temp.mois() + interval '7 days 8 hours 30 minutes', 'planned');
INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, reference_id)
VALUES (pg_temp.u('d9'), 10000, 'USD', 'debit', pg_temp.u('21'));
SELECT pg_temp.argent('fonds_clients_engages', 'sortie', pg_temp.solde('fonds_clients_engages'), 'vider-21')
 WHERE pg_temp.solde('fonds_clients_engages') > 0;
SELECT pg_temp.fermer('21');
SELECT pg_temp.vrai(pg_temp.paie('21') IS NULL AND pg_temp.mouvements('21') = 0
                AND (pg_temp.fonds('21')).fonds_du_minor = 9000
                AND (pg_temp.fonds('21')).fonds_manque_ref_minor = 10000
                AND (private.h1s_seance_json(pg_temp.u('21')) ->> 'cause') = 'fonds_insuffisants'
                AND pg_temp.solde('fonds_clients_engages') = 0,
  's21 : ancien calcul : le debit de 100 $ ne sort pas d''une caisse vide ; 90 $ dus attendent');
SELECT pg_temp.argent('fonds_clients_engages', 'entree', 10000, 'encaissement-21');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
INSERT INTO gestes(etape, n) SELECT 's21-reprise', public.reprendre_alimentation_tresorerie();
RESET ROLE;
SELECT pg_temp.vrai((SELECT n FROM gestes WHERE etape = 's21-reprise') >= 1
                AND pg_temp.paie('21') = 9000 AND pg_temp.ouvertes('21') = 0
                AND pg_temp.solde('fonds_clients_engages') = 0,
  's21 : l''argent est la : la reprise ecrit 90 $, la caisse a zero, la ligne se ferme');

-- ------------------------------------------------------------------
-- 9. Jamais sous zero, et les droits
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.solde('fonds_clients_engages') >= 0 AND pg_temp.solde('tresorerie_libre') >= 0
                AND (SELECT n FROM temoin) >= 20,
  'de bout en bout : apres chacune des ecritures de la tresorerie, les fonds clients engages n''ont jamais ete sous zero');

SELECT pg_temp.vrai(NOT EXISTS (
    SELECT 1 FROM unnest(ARRAY[
      'private.h16_solde_ref(text)', 'private.h16_couvrir(bigint,text,text,text)',
      'private.h16_mettre_en_file_fonds(uuid,bigint,text,bigint)', 'private.h16_essai(uuid)',
      'private.h16_fonds_actuel(uuid)', 'private.h16_attente_fonds_json(uuid,uuid)']) f,
      unnest(ARRAY['anon', 'authenticated', 'service_role']) r
     WHERE has_function_privilege(r, f, 'EXECUTE'))
  AND NOT has_function_privilege('anon', 'public.paie_seance_reprendre(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.paie_examen_decider(uuid,bigint,text)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.mes_revenus_enseignant(date)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.paie_seances_a_regler()', 'EXECUTE')
  AND has_function_privilege('authenticated', 'public.paie_seance_reprendre(uuid)', 'EXECUTE'),
  'droits : la caisse ne s''ouvre qu''au serveur ; anon n''a aucun geste ni aucune lecture de paie');
SET LOCAL ROLE anon;
SELECT pg_temp.vrai(pg_temp.refuse($q$SELECT private.h16_couvrir(1, 'h16_complement_paie', 'x', 'motif')$q$, '42501')
                AND pg_temp.refuse($q$SELECT public.paie_seance_reprendre(pg_temp.u('13'))$q$, '42501')
                AND pg_temp.refuse($q$SELECT count(*) FROM public.tresorerie_a_reprendre$q$, '42501'),
  'anon : refuse a la caisse, au geste et a la file');
RESET ROLE;
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai(pg_temp.refuse($q$SELECT private.h16_couvrir(1, 'h16_complement_paie', 'x', 'motif')$q$, '42501')
                AND pg_temp.refuse($q$SELECT public.paie_seances_a_regler()$q$, '42501'),
  'un enseignant n''ouvre ni la caisse ni la file de la direction');
RESET ROLE;

\o
SELECT 'H16 OK scenarios_h16_caisse : la caisse des familles ne passe jamais sous zero' AS resultat;
ROLLBACK;
