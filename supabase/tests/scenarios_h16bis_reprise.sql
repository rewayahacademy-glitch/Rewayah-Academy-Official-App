-- H16-BIS (19/12/2026, migration 20261220900000) : qui doit etre paye l'est des que l'argent
-- arrive ; qui doit etre rembourse l'est sans faire passer la caisse sous zero.
-- Carte : docs/current/HARMONISATION-2026-12-17/H16BIS-REPRISE.md.
--
-- Cours d'enfants de 60 minutes, politique v2.3.0 (1,90 $ par eleve present et par heure) :
--  s31  cours du mois dernier, la paie attend faute d'argent ; une famille paie 1,90 $ : la
--       paie s'ecrit seule, la ligne de la file le dit ; elle compte dans le mois du cours ;
--       la contestation s'ouvre a ce moment, jusqu'au 30e jour apres la fin de ce mois
--  s32, s33, s34  trois seances attendent (190, 190, et 50 fixes par la direction) ; 2,50 $
--       arrivent : s32 (la plus ancienne) est payee, s33 manque encore d'argent, la reprise
--       s'arrete la ; s34, plus recente, attend son tour meme si 60 la couvriraient ;
--       1,80 $ arrivent : s33 puis s34 sont payees
--  s35  la direction a abandonne sa ligne : l'argent qui arrive ne la rouvre jamais
--  s36  une ligne abandonnee et une ligne d'argent ouverte : jamais payee seule, elle reste
--       devant la direction
--  s37  la reprise tombe en panne : l'encaissement reste ecrit, la seance garde sa cause ; le
--       bouton de la direction la paie ensuite
--  s38  la reprise entiere echoue (fuseau comptable illisible) : l'encaissement reste ecrit ;
--       l'argent suivant la paie
--  Remboursements : la caisse suffit ; la tresorerie libre complete ; la tresorerie libre ne
--       suffit pas (le manque est ecrit, le remboursement n'est jamais refuse) ; la reprise
--       d'un remboursement sans taux de change (meme plancher)
-- Temoin : apres chaque ecriture de la tresorerie, les fonds clients engages ne sont jamais
-- sous zero. Droits : rien de nouveau ne s'execute hors postgres.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Tout est annule a
-- la fin. Un echec leve 'H16BIS ROUGE : ...' ; chaque etape verifiee ecrit 'H16BIS OK ...'.
\o /dev/null
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'H16BIS ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'H16BIS OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.mois() RETURNS date LANGUAGE sql AS
  $$ SELECT date_trunc('month', (now() AT TIME ZONE 'Europe/Paris')::date)::date $$;
CREATE FUNCTION pg_temp.mois_prec() RETURNS date LANGUAGE sql AS
  $$ SELECT (pg_temp.mois() - interval '1 month')::date $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS
  $$ SELECT ('b16b0000-0000-4000-8000-0000000000' || p)::uuid $$;
CREATE FUNCTION pg_temp.d(p_seance text) RETURNS timestamptz LANGUAGE sql AS
  $$ SELECT s.started_at FROM public.sessions s WHERE s.id = pg_temp.u(p_seance) $$;
CREATE FUNCTION pg_temp.paie(p_seance text) RETURNS bigint LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT m.montant_minor FROM public.tresorerie_mouvements m
      WHERE m.source_type = 'prestation' AND m.source_id = pg_temp.u(p_seance)::text
        AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree' $$;
CREATE FUNCTION pg_temp.paie_le(p_seance text) RETURNS timestamptz LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT m.survenu_le FROM public.tresorerie_mouvements m
      WHERE m.source_type = 'prestation' AND m.source_id = pg_temp.u(p_seance)::text
        AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree' $$;
CREATE FUNCTION pg_temp.solde(p_coffre text) RETURNS bigint LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT coalesce(sum(CASE WHEN m.sens = 'entree' THEN m.montant_ref_minor ELSE -m.montant_ref_minor END), 0)::bigint
       FROM public.tresorerie_mouvements m WHERE m.coffre = p_coffre $$;
-- Le complement pris sur la tresorerie libre pour un remboursement (un transfert interne).
CREATE FUNCTION pg_temp.complement(p_source text) RETURNS bigint LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT CASE WHEN count(*) = 2
                  AND count(DISTINCT m.transfert_id) = 1
                  AND bool_or(m.coffre = 'tresorerie_libre' AND m.sens = 'sortie')
                  AND bool_or(m.coffre = 'fonds_clients_engages' AND m.sens = 'entree')
                 THEN max(m.montant_ref_minor) END
       FROM public.tresorerie_mouvements m
      WHERE m.source_type = 'transfert_interne' AND m.source_id = p_source
        AND m.regle = 'h16bis_complement_remboursement' $$;
CREATE FUNCTION pg_temp.sortie_remboursement(p_entree bigint) RETURNS bigint LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT m.montant_ref_minor FROM public.tresorerie_mouvements m
      WHERE m.source_type = 'remboursement' AND m.source_id = p_entree::text
        AND m.coffre = 'fonds_clients_engages' AND m.sens = 'sortie' $$;
-- Une ligne de fixture : de l'argent qui entre (ou qui sort, pour vider la caisse).
CREATE FUNCTION pg_temp.argent(p_coffre text, p_sens text, p_montant bigint, p_etiquette text) RETURNS void
LANGUAGE sql AS $$
  INSERT INTO public.tresorerie_mouvements (coffre, sens, montant_minor, devise, montant_ref_minor, devise_ref,
                                           survenu_le, source_type, regle, source_id)
  VALUES (p_coffre, p_sens, p_montant, 'USD', p_montant, 'USD', now(),
          CASE p_sens WHEN 'entree' THEN 'encaissement' ELSE 'remboursement' END, 'fixture_h16bis',
          'h16bis-' || p_etiquette) $$;
-- Un vrai paiement confirme par le prestataire (comme une recharge ou un paiement saisi) :
-- il passe par le declencheur des encaissements, qui ecrit l'entree dans la caisse.
CREATE FUNCTION pg_temp.paiement(p_wallet text, p_montant bigint, p_devise text DEFAULT 'USD',
                                 p_beneficiaire text DEFAULT 'e2') RETURNS bigint
LANGUAGE sql AS $$
  INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, beneficiaire_id,
                                    confirme_par_prestataire_le)
  VALUES (pg_temp.u(p_wallet), p_montant, p_devise, 'credit', pg_temp.u(p_beneficiaire), now())
  RETURNING id $$;
-- Un remboursement confirme par le prestataire.
CREATE FUNCTION pg_temp.rembourser(p_credit bigint, p_montant bigint) RETURNS bigint
LANGUAGE sql AS $$
  INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, refund_of_entry_id,
                                    confirme_par_prestataire_le)
  SELECT o.wallet_id, p_montant, o.currency, 'refund', o.id, now()
    FROM public.wallet_entries o WHERE o.id = p_credit
  RETURNING id $$;
CREATE FUNCTION pg_temp.fonds(p_seance text) RETURNS public.tresorerie_a_reprendre LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT q FROM public.tresorerie_a_reprendre q
      WHERE q.source_type = 'prestation' AND q.source_id = pg_temp.u(p_seance)::text
        AND q.raison = 'fonds_insuffisants' $$;
CREATE FUNCTION pg_temp.ouvertes(p_seance text) RETURNS integer LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT count(*)::integer FROM public.tresorerie_a_reprendre q
      WHERE q.source_type = 'prestation' AND q.source_id = pg_temp.u(p_seance)::text AND q.traite_le IS NULL $$;
CREATE FUNCTION pg_temp.auto(p_seance text) RETURNS integer LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT count(*)::integer FROM public.audit_logs a
      WHERE a.action = 'tresorerie_seance_reprise_auto' AND a.row_id = pg_temp.u(p_seance)::text $$;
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
CREATE FUNCTION pg_temp.revenus(p_mois date, p_seance text) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT pg_temp.seance_json(public.mes_revenus_enseignant(p_mois) -> 'seances', p_seance) $$;
CREATE FUNCTION pg_temp.file(p_seance text) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT pg_temp.seance_json(public.paie_seances_a_regler() -> 'seances', p_seance) $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text, text), pg_temp.vrai(boolean, text), pg_temp.mois(),
  pg_temp.mois_prec(), pg_temp.refuse(text, text, text), pg_temp.u(text), pg_temp.seance_json(jsonb, text),
  pg_temp.revenus(date, text), pg_temp.file(text), pg_temp.paie(text), pg_temp.solde(text),
  pg_temp.fonds(text), pg_temp.ouvertes(text), pg_temp.auto(text)
  TO authenticated, anon;
-- Le resultat d'un geste, lu par l'instruction suivante.
CREATE TEMP TABLE gestes (etape text PRIMARY KEY, j jsonb, n bigint, le timestamptz);
GRANT ALL ON gestes TO authenticated, anon;

-- ------------------------------------------------------------------
-- Personnes, classe, portefeuilles
-- ------------------------------------------------------------------
INSERT INTO auth.users(id, email)
SELECT pg_temp.u(x), 'h16bis-' || x || '@test.invalid'
  FROM unnest(ARRAY['a1','a2','b1','e1','e2','e3']) AS x;
INSERT INTO public.households(id, timezone) VALUES (pg_temp.u('f1'), 'Europe/Paris'), (pg_temp.u('f2'), 'Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x.id), x.mat, x.role::public.app_role,
       CASE WHEN x.role = 'student' THEN pg_temp.u(x.foyer) END,
       x.prenom, 'H16BIS', (CASE x.role WHEN 'teacher' THEN 'provisional_active' ELSE 'active' END)::public.account_status,
       'female'::public.gender
  FROM (VALUES
   ('a1','H16B-ADM-01','admin','Direction', NULL),
   ('a2','H16B-CPT-01','accountant','Comptable', NULL),
   ('b1','H16B-ENS-01','teacher','Titulaire', NULL),
   ('e1','H16B-ELV-01','student','Eleve A', 'f1'),
   ('e2','H16B-ELV-02','student','Eleve B', 'f1'),
   ('e3','H16B-ELV-03','student','Eleve C', 'f2')) AS x(id, mat, role, prenom, foyer);
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode)
SELECT pg_temp.u(x), 'minor'::public.student_type, 'standard'::public.interface_mode
  FROM unnest(ARRAY['e1','e2','e3']) AS x;
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
 (pg_temp.u('c1'), pg_temp.u('b1'), 'enfant', 6, 'Classe H16BIS enfants', 1, 8, 'Europe/Paris');
INSERT INTO public.wallets(id, household_id, currency) VALUES
 (pg_temp.u('d1'), pg_temp.u('f1'), 'USD'), (pg_temp.u('d2'), pg_temp.u('f2'), 'EUR');

-- v2.3.0 en vigueur depuis le mois dernier, paie comprise.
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

SELECT pg_temp.vrai(pg_temp.solde('fonds_clients_engages') = 0 AND pg_temp.solde('tresorerie_libre') = 0,
  'depart : base neuve, les fonds clients engages et la tresorerie libre sont a zero');
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM pg_trigger t
                             WHERE t.tgrelid = 'public.tresorerie_mouvements'::regclass
                               AND t.tgname = 'tresorerie_mouvements_h16bis_reprise' AND t.tgenabled = 'O'),
  'la reprise a l''arrivee de l''argent est installee et active');

-- Le temoin : apres chaque instruction qui ecrit dans la tresorerie, les fonds clients
-- engages ne sont jamais sous zero (annule avec le reste a la fin).
CREATE TEMP TABLE temoin (n integer NOT NULL);
INSERT INTO temoin VALUES (0);
GRANT ALL ON temoin TO authenticated, anon;
CREATE FUNCTION pg_temp.temoin_caisse() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  UPDATE temoin SET n = n + 1;
  IF pg_temp.solde('fonds_clients_engages') < 0 THEN
    RAISE EXCEPTION 'H16BIS ROUGE : les fonds clients engages sont passes sous zero (%)', pg_temp.solde('fonds_clients_engages');
  END IF;
  RETURN NULL;
END $$;
CREATE TRIGGER h16bis_temoin_caisse AFTER INSERT ON public.tresorerie_mouvements
  FOR EACH STATEMENT EXECUTE FUNCTION pg_temp.temoin_caisse();

-- Les seances : s31 le mois dernier, les autres ce mois-ci (de la plus ancienne a la plus recente).
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
SELECT pg_temp.u(x.id), pg_temp.u('b1'),
       x.mois + x.jour * interval '1 day' + interval '8 hours',
       x.mois + x.jour * interval '1 day' + interval '9 hours',
       'planned', pg_temp.u('c1')
  FROM (VALUES ('31', pg_temp.mois_prec(), 2), ('32', pg_temp.mois(), 0), ('33', pg_temp.mois(), 1),
               ('34', pg_temp.mois(), 2), ('35', pg_temp.mois(), 3), ('36', pg_temp.mois(), 4),
               ('37', pg_temp.mois(), 5), ('38', pg_temp.mois(), 6)) AS x(id, mois, jour);
INSERT INTO public.session_participants(session_id, profile_id, role)
SELECT pg_temp.u(x), pg_temp.u('e1'), 'student'::public.participant_role
  FROM unnest(ARRAY['31','32','33','34','35','36','37','38']) AS x;
INSERT INTO public.lesson_reports(session_id, idempotency_key, content, author_profile_id)
SELECT pg_temp.u(x), 'h16bis-cahier-' || x,
       jsonb_build_object('version', 1, 'eleves', jsonb_build_array()), pg_temp.u('b1')
  FROM unnest(ARRAY['31','32','33','34','35','36','37','38']) AS x;
INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.u(x.s), pg_temp.u(x.p), x.t::public.session_event_type,
       pg_temp.d(x.s) + x.sec * interval '1 second', 'livekit_webhook'
  FROM (SELECT s, p, t, sec, row_number() OVER () AS ordre
          FROM unnest(ARRAY['31','32','33','35','36','37','38']) AS s
         CROSS JOIN (VALUES ('b1','joined',0, 1), ('b1','left',3600, 2), ('e1','joined',0, 3), ('e1','left',3600, 4))
                 AS v(p, t, sec, rang)
         ORDER BY s, v.rang) AS x
 ORDER BY x.ordre;
INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.u('34'), pg_temp.u('e1'), x.t::public.session_event_type,
       pg_temp.d('34') + x.sec * interval '1 second', 'livekit_webhook'
  FROM (VALUES (1, 'joined', 0), (2, 'left', 3600)) AS x(ordre, t, sec) ORDER BY x.ordre;

-- ------------------------------------------------------------------
-- 1. s31 : la paie attend faute d'argent ; une famille paie : la paie s'ecrit seule
-- ------------------------------------------------------------------
SELECT pg_temp.fermer('31');
SELECT pg_temp.vrai(pg_temp.paie('31') IS NULL AND (pg_temp.fonds('31')).fonds_du_minor = 190
                AND (pg_temp.fonds('31')).fonds_manque_ref_minor = 190 AND pg_temp.ouvertes('31') = 1,
  's31 (mois dernier) : caisse et tresorerie libre vides : rien n''est ecrit, 190 dus attendent');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai((pg_temp.revenus(pg_temp.mois_prec(), '31') ->> 'attente') = 'direction'
                AND (pg_temp.revenus(pg_temp.mois_prec(), '31') #>> '{attenteFonds,du,mineur}')::bigint = 190
                AND pg_temp.refuse($q$SELECT public.paie_contester(pg_temp.u('31'), 'Je conteste un cours qui attend son versement.')$q$, '22023', 'cours_en_file'),
  's31 : l''enseignante lit 190 dus dans le mois du cours, son versement attend ; la contestation est fermee tant que la paie attend');
RESET ROLE;

INSERT INTO gestes(etape, n) SELECT 'paiement-31', pg_temp.paiement('d1', 190);
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM public.tresorerie_mouvements m
           WHERE m.source_type = 'encaissement' AND m.source_id = (SELECT n FROM gestes WHERE etape = 'paiement-31')::text
             AND m.coffre = 'fonds_clients_engages' AND m.sens = 'entree' AND m.montant_ref_minor = 190)
  AND pg_temp.paie('31') = 190
  AND pg_temp.ouvertes('31') = 0
  AND (pg_temp.fonds('31')).traite_par IS NULL
  AND (pg_temp.fonds('31')).traite_systeme = 'reprise automatique (H16-BIS)'
  AND (pg_temp.fonds('31')).traite_motif =
        'Paie de la séance écrite automatiquement le '
        || to_char(now() AT TIME ZONE private.bf1_fuseau_comptable(), 'DD/MM/YYYY') || ' à '
        || to_char(now() AT TIME ZONE private.bf1_fuseau_comptable(), 'HH24:MI') || ', à l''arrivée d''un paiement.'
  AND pg_temp.solde('fonds_clients_engages') = 0 AND pg_temp.solde('tresorerie_libre') = 0
  AND pg_temp.auto('31') = 1
  AND (SELECT a.payload ->> 'origineType' = 'encaissement' AND (a.payload ->> 'montantMineur')::bigint = 190
         FROM public.audit_logs a WHERE a.action = 'tresorerie_seance_reprise_auto' AND a.row_id = pg_temp.u('31')::text),
  's31 : la famille paie 1,90 $ : l''encaissement est ecrit, la paie de 190 s''ecrit seule, la ligne dit « payee automatiquement le ..., a l''arrivee d''un paiement », une ligne d''audit');

-- Le mois de paie et la contestation (point 3 du lot) : la paie compte dans le mois du cours ;
-- la contestation s'ouvre maintenant, jusqu'au 30e jour apres la fin du mois du cours.
SELECT pg_temp.vrai(
  pg_temp.paie_le('31') = (SELECT s.ended_at FROM public.sessions s WHERE s.id = pg_temp.u('31'))
  AND private.h13_mois_paie(pg_temp.u('31')) = pg_temp.mois_prec()
  AND private.h13_contestation_dernier_jour(pg_temp.u('31')) = (pg_temp.mois() + interval '29 days')::date
  AND NOT private.h13_en_file(pg_temp.u('31'))
  AND EXISTS (SELECT 1 FROM private.pai_releve_seances(pg_temp.mois_prec()::timestamp AT TIME ZONE private.bf1_fuseau_comptable(),
                                                       pg_temp.mois()::timestamp AT TIME ZONE private.bf1_fuseau_comptable()) r
               WHERE r.seance = pg_temp.u('31') AND r.montant = 190 AND NOT r.en_attente)
  AND NOT EXISTS (SELECT 1 FROM private.pai_releve_seances(pg_temp.mois()::timestamp AT TIME ZONE private.bf1_fuseau_comptable(),
                                                           (pg_temp.mois() + interval '1 month')::timestamp AT TIME ZONE private.bf1_fuseau_comptable()) r
                   WHERE r.seance = pg_temp.u('31'))
  AND private.h13_peut_contester(pg_temp.u('31'), pg_temp.u('b1'))
        = ((clock_timestamp() AT TIME ZONE private.bf1_fuseau_comptable())::date <= (pg_temp.mois() + interval '29 days')::date),
  's31 : payee en retard, la paie compte dans le mois du cours (releve du mois dernier, pas de ce mois) ; la contestation s''ouvre jusqu''au 30e jour apres la fin de ce mois');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai((pg_temp.revenus(pg_temp.mois_prec(), '31') ->> 'attente') IS NULL
                AND (pg_temp.revenus(pg_temp.mois_prec(), '31') -> 'attenteFonds') = 'null'::jsonb,
  's31 : l''enseignante ne lit plus d''attente pour ce cours');
SELECT pg_temp.qui(pg_temp.u('a2'), 'accountant');
SELECT pg_temp.vrai(pg_temp.file('31') IS NULL, 's31 : la seance sort de la liste « Seances a decider » de la direction');
RESET ROLE;

-- ------------------------------------------------------------------
-- 2. s32, s33, s34 : de la plus ancienne a la plus recente, jusqu'au manque
-- ------------------------------------------------------------------
SELECT pg_temp.fermer('32');
SELECT pg_temp.fermer('33');
ALTER TABLE public.sessions DISABLE TRIGGER USER;
UPDATE public.sessions s SET status = 'ended' WHERE s.id = pg_temp.u('34');
ALTER TABLE public.sessions ENABLE TRIGGER USER;
SELECT public.x217_mettre_en_file('prestation', pg_temp.u('34')::text, 'duree_indeterminee');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT public.paie_seance_fixer_montant(pg_temp.u('34'), 50, 'Cours tenu, la mesure a echoue.');
RESET ROLE;
SELECT pg_temp.vrai((pg_temp.fonds('32')).fonds_du_minor = 190 AND (pg_temp.fonds('33')).fonds_du_minor = 190
                AND (pg_temp.fonds('34')).fonds_du_minor = 50 AND pg_temp.ouvertes('34') = 2
                AND pg_temp.paie('32') IS NULL AND pg_temp.paie('33') IS NULL AND pg_temp.paie('34') IS NULL,
  's32, s33, s34 attendent : 190, 190, et 50 fixes par la direction');
INSERT INTO gestes(etape, le) SELECT 's34-constate', (pg_temp.fonds('34')).fonds_constate_le;
INSERT INTO gestes(etape, le) SELECT 's33-constate', (pg_temp.fonds('33')).fonds_constate_le;

INSERT INTO gestes(etape, n) SELECT 'paiement-32', pg_temp.paiement('d1', 250);
SELECT pg_temp.vrai(
  pg_temp.paie('32') = 190 AND pg_temp.ouvertes('32') = 0 AND pg_temp.auto('32') = 1
  AND pg_temp.paie('33') IS NULL AND pg_temp.ouvertes('33') = 1
  AND (pg_temp.fonds('33')).fonds_manque_ref_minor = 130
  AND (pg_temp.fonds('33')).fonds_constate_le > (SELECT le FROM gestes WHERE etape = 's33-constate')
  AND pg_temp.paie('34') IS NULL AND pg_temp.ouvertes('34') = 2
  AND (pg_temp.fonds('34')).fonds_constate_le = (SELECT le FROM gestes WHERE etape = 's34-constate')
  AND pg_temp.solde('fonds_clients_engages') = 60 AND pg_temp.solde('tresorerie_libre') = 0,
  '2,50 $ arrivent : s32 (la plus ancienne) est payee ; s33 manque encore de 130, la reprise s''arrete la ; s34, plus recente, n''est pas essayee (60 restent dans la caisse)');

INSERT INTO gestes(etape, n) SELECT 'paiement-33', pg_temp.paiement('d1', 180);
SELECT pg_temp.vrai(
  pg_temp.paie('33') = 190 AND pg_temp.ouvertes('33') = 0 AND pg_temp.auto('33') = 1
  AND pg_temp.paie('34') = 50 AND pg_temp.ouvertes('34') = 0 AND pg_temp.auto('34') = 1
  AND NOT EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre q
                   WHERE q.source_type = 'prestation' AND q.source_id = pg_temp.u('34')::text
                     AND (q.traite_systeme IS DISTINCT FROM 'reprise automatique (H16-BIS)'
                          OR q.traite_motif NOT LIKE 'Paie de la séance écrite automatiquement le %, à l''arrivée d''un paiement.'))
  AND (SELECT count(*) FROM public.tresorerie_a_reprendre q
        WHERE q.source_type = 'prestation' AND q.source_id = pg_temp.u('34')::text) = 2
  AND pg_temp.solde('fonds_clients_engages') = 0,
  '1,80 $ arrivent : s33 puis s34 sont payees (les 50 fixes par la direction) ; leurs lignes disent qu''elles ont ete payees automatiquement ; la caisse a zero');
-- Rejouer : rien n'attend plus, rien ne s'ecrit.
INSERT INTO gestes(etape, n) SELECT 'rejouer', private.h16bis_reprendre_paies(NULL, 'encaissement');
SELECT pg_temp.vrai((SELECT n FROM gestes WHERE etape = 'rejouer') = 0
                AND (SELECT count(*) FROM public.tresorerie_mouvements m
                      WHERE m.source_type = 'prestation' AND m.source_id IN (pg_temp.u('32')::text, pg_temp.u('33')::text, pg_temp.u('34')::text)) = 6,
  'rejouer la reprise n''ecrit rien de plus');

-- ------------------------------------------------------------------
-- 3. s35, s36 : une ligne abandonnee ne se rouvre jamais
-- ------------------------------------------------------------------
SELECT pg_temp.fermer('35');
SELECT pg_temp.fermer('36');
SELECT public.x217_mettre_en_file('prestation', pg_temp.u('36')::text, 'duree_indeterminee');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT public.abandonner_reprise_tresorerie((pg_temp.fonds('35')).id, 'La direction ne paie pas ce cours.');
SELECT public.abandonner_reprise_tresorerie(
  (SELECT q.id FROM public.tresorerie_a_reprendre q
    WHERE q.source_type = 'prestation' AND q.source_id = pg_temp.u('36')::text AND q.raison = 'duree_indeterminee'),
  'La duree de ce cours ne sera pas mesuree.');
RESET ROLE;
INSERT INTO gestes(etape, le) SELECT 's35-ferme', (pg_temp.fonds('35')).traite_le;
SELECT pg_temp.vrai(pg_temp.ouvertes('35') = 0 AND (pg_temp.fonds('35')).abandon_motif IS NOT NULL
                AND pg_temp.ouvertes('36') = 1 AND (pg_temp.fonds('36')).traite_le IS NULL,
  's35 : la direction a abandonne la ligne ; s36 : une ligne abandonnee, la ligne d''argent ouverte');
INSERT INTO gestes(etape, n) SELECT 'paiement-35', pg_temp.paiement('d1', 500);
SELECT pg_temp.vrai(
  pg_temp.paie('35') IS NULL AND pg_temp.ouvertes('35') = 0 AND pg_temp.auto('35') = 0
  AND (pg_temp.fonds('35')).traite_le = (SELECT le FROM gestes WHERE etape = 's35-ferme')
  AND (pg_temp.fonds('35')).abandon_motif = 'La direction ne paie pas ce cours.'
  AND (pg_temp.fonds('35')).traite_systeme IS NULL
  AND (SELECT count(*) FROM public.tresorerie_a_reprendre q
        WHERE q.source_type = 'prestation' AND q.source_id = pg_temp.u('35')::text) = 1
  AND pg_temp.paie('36') IS NULL AND pg_temp.ouvertes('36') = 1 AND pg_temp.auto('36') = 0
  AND pg_temp.solde('fonds_clients_engages') = 500,
  '5,00 $ arrivent : s35 abandonnee ne se rouvre pas et n''est pas payee ; s36 (une ligne abandonnee) n''est pas payee seule ; l''argent reste dans la caisse');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT pg_temp.vrai(pg_temp.file('35') IS NULL AND (pg_temp.file('36') ->> 'etat') = 'en_file',
  's36 reste devant la direction, qui decide');
RESET ROLE;
SELECT pg_temp.argent('fonds_clients_engages', 'sortie', pg_temp.solde('fonds_clients_engages'), 'vider-35');

-- ------------------------------------------------------------------
-- 4. s37 : la reprise d'une seance tombe en panne ; l'encaissement reste ecrit
-- ------------------------------------------------------------------
SELECT pg_temp.fermer('37');
INSERT INTO gestes(etape, le) SELECT 's37-constate', (pg_temp.fonds('37')).fonds_constate_le;
CREATE TEMP TABLE panne (active boolean NOT NULL);
INSERT INTO panne VALUES (true);
CREATE FUNCTION pg_temp.panne_paie() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF (SELECT active FROM panne) AND NEW.coffre = 'paie_a_decaisser' THEN
    RAISE EXCEPTION 'panne simulee de l''ecriture de la paie';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER h16bis_panne BEFORE INSERT ON public.tresorerie_mouvements
  FOR EACH ROW EXECUTE FUNCTION pg_temp.panne_paie();
INSERT INTO gestes(etape, n) SELECT 'paiement-37', pg_temp.paiement('d1', 190);
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM public.wallet_entries w WHERE w.id = (SELECT n FROM gestes WHERE etape = 'paiement-37'))
  AND EXISTS (SELECT 1 FROM public.tresorerie_mouvements m
               WHERE m.source_type = 'encaissement' AND m.source_id = (SELECT n FROM gestes WHERE etape = 'paiement-37')::text
                 AND m.coffre = 'fonds_clients_engages' AND m.sens = 'entree')
  AND pg_temp.solde('fonds_clients_engages') = 190
  AND pg_temp.paie('37') IS NULL AND pg_temp.ouvertes('37') = 1 AND pg_temp.auto('37') = 0
  AND (pg_temp.fonds('37')).fonds_constate_le = (SELECT le FROM gestes WHERE etape = 's37-constate')
  AND (private.h1s_seance_json(pg_temp.u('37')) ->> 'cause') = 'fonds_insuffisants',
  's37 : la reprise tombe en panne : le paiement et son encaissement restent ecrits, la seance garde sa cause (rien d''ecrit pour elle)');
UPDATE panne SET active = false;
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
INSERT INTO gestes(etape, j) SELECT 's37-bouton', public.paie_seance_reprendre(pg_temp.u('37'));
RESET ROLE;
SELECT pg_temp.vrai((SELECT j ->> 'etat' FROM gestes WHERE etape = 's37-bouton') = 'payee'
                AND pg_temp.paie('37') = 190 AND pg_temp.ouvertes('37') = 0
                AND (pg_temp.fonds('37')).traite_par = pg_temp.u('a1')
                AND (pg_temp.fonds('37')).traite_motif = 'Paie de la séance écrite.'
                AND pg_temp.solde('fonds_clients_engages') = 0,
  's37 : la panne passee, le bouton de la direction ecrit la paie (le meme geste qu''avant)');

-- ------------------------------------------------------------------
-- 5. s38 : la reprise entiere echoue ; l'encaissement reste ecrit, l'argent suivant paie
-- ------------------------------------------------------------------
SELECT pg_temp.fermer('38');
UPDATE public.app_config SET value = '"Mars/Olympus"'::jsonb WHERE key = 'fuseau_comptable';
INSERT INTO gestes(etape, n) SELECT 'paiement-38', pg_temp.paiement('d1', 190);
UPDATE public.app_config SET value = '"Europe/Paris"'::jsonb WHERE key = 'fuseau_comptable';
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM public.tresorerie_mouvements m
           WHERE m.source_type = 'encaissement' AND m.source_id = (SELECT n FROM gestes WHERE etape = 'paiement-38')::text)
  AND pg_temp.solde('fonds_clients_engages') = 190
  AND pg_temp.paie('38') IS NULL AND pg_temp.ouvertes('38') = 1 AND pg_temp.auto('38') = 0,
  's38 : la reprise entiere echoue (fuseau illisible) : le paiement et son encaissement restent ecrits, la seance attend');
SELECT pg_temp.argent('fonds_clients_engages', 'entree', 1, 'un-centime-38');
SELECT pg_temp.vrai(pg_temp.paie('38') = 190 AND pg_temp.ouvertes('38') = 0 AND pg_temp.auto('38') = 1
                AND (pg_temp.fonds('38')).traite_systeme = 'reprise automatique (H16-BIS)'
                AND pg_temp.solde('fonds_clients_engages') = 1,
  's38 : l''argent suivant reprend la seance : 190 ecrits');
SELECT pg_temp.argent('fonds_clients_engages', 'sortie', 1, 'vider-38');

-- ------------------------------------------------------------------
-- 6. Remboursements : sous le plancher et le verrou de la caisse
-- ------------------------------------------------------------------
INSERT INTO gestes(etape, n) SELECT 'credit-r', pg_temp.paiement('d1', 5000);
SELECT pg_temp.vrai(pg_temp.solde('fonds_clients_engages') = 5000 AND pg_temp.paie('36') IS NULL,
  'une famille paie 50 $ : la caisse a 50 $ (s36 n''est toujours pas payee seule)');
-- 6.1 la caisse suffit
INSERT INTO gestes(etape, n) SELECT 'remb-1', pg_temp.rembourser((SELECT n FROM gestes WHERE etape = 'credit-r'), 1000);
SELECT pg_temp.vrai(pg_temp.sortie_remboursement((SELECT n FROM gestes WHERE etape = 'remb-1')) = 1000
                AND pg_temp.complement((SELECT n FROM gestes WHERE etape = 'remb-1')::text) IS NULL
                AND pg_temp.solde('fonds_clients_engages') = 4000 AND pg_temp.solde('tresorerie_libre') = 0,
  'remboursement de 10 $, la caisse suffit : 10 $ sortent de la caisse, rien n''est pris ailleurs');
-- 6.2 la tresorerie libre complete (la confirmation arrive apres l'ecriture du remboursement)
SELECT pg_temp.argent('fonds_clients_engages', 'sortie', 3700, 'vider-r2');
SELECT pg_temp.argent('tresorerie_libre', 'entree', 1000, 'libre-r2');
INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, refund_of_entry_id)
VALUES (pg_temp.u('d1'), 800, 'USD', 'refund', (SELECT n FROM gestes WHERE etape = 'credit-r'));
INSERT INTO gestes(etape, n)
SELECT 'remb-2', max(w.id) FROM public.wallet_entries w WHERE w.reference_type = 'refund' AND w.wallet_id = pg_temp.u('d1');
SELECT pg_temp.vrai(pg_temp.sortie_remboursement((SELECT n FROM gestes WHERE etape = 'remb-2')) IS NULL
                AND pg_temp.solde('fonds_clients_engages') = 300,
  'un remboursement non confirme ne sort rien de la caisse');
UPDATE public.wallet_entries SET confirme_par_prestataire_le = now() WHERE id = (SELECT n FROM gestes WHERE etape = 'remb-2');
SELECT pg_temp.vrai(pg_temp.sortie_remboursement((SELECT n FROM gestes WHERE etape = 'remb-2')) = 800
                AND pg_temp.complement((SELECT n FROM gestes WHERE etape = 'remb-2')::text) = 500
                AND (SELECT bool_and(m.motif IS NOT NULL AND m.note LIKE 'caisse 300, remboursement 800, complement 500, tresorerie libre 1000%')
                       FROM public.tresorerie_mouvements m
                      WHERE m.source_type = 'transfert_interne' AND m.source_id = (SELECT n FROM gestes WHERE etape = 'remb-2')::text)
                AND pg_temp.solde('fonds_clients_engages') = 0 AND pg_temp.solde('tresorerie_libre') = 500
                AND NOT EXISTS (SELECT 1 FROM public.audit_logs a WHERE a.action = 'tresorerie_remboursement_manque'),
  'remboursement de 8 $, la caisse n''a que 3 $ : 5 $ pris sur la tresorerie libre (un transfert interne avec son motif), la caisse a zero, aucun manque');
-- 6.3 la tresorerie libre ne suffit pas : le remboursement n'est jamais refuse, le manque est ecrit
INSERT INTO gestes(etape, n) SELECT 'remb-3', pg_temp.rembourser((SELECT n FROM gestes WHERE etape = 'credit-r'), 1200);
SELECT pg_temp.vrai(pg_temp.sortie_remboursement((SELECT n FROM gestes WHERE etape = 'remb-3')) = 1200
                AND pg_temp.complement((SELECT n FROM gestes WHERE etape = 'remb-3')::text) = 1200
                AND pg_temp.solde('fonds_clients_engages') = 0 AND pg_temp.solde('tresorerie_libre') = -700
                AND (SELECT m.note LIKE '%il manquait 700 a la tresorerie libre, somme a reprendre par la direction%'
                       FROM public.tresorerie_mouvements m
                      WHERE m.source_type = 'transfert_interne' AND m.source_id = (SELECT n FROM gestes WHERE etape = 'remb-3')::text
                        AND m.coffre = 'tresorerie_libre')
                AND (SELECT (a.payload ->> 'manqueMineur')::bigint = 700 AND a.payload ->> 'devise' = 'USD'
                            AND a.table_name = 'wallet_entries'
                       FROM public.audit_logs a
                      WHERE a.action = 'tresorerie_remboursement_manque'
                        AND a.row_id = (SELECT n FROM gestes WHERE etape = 'remb-3')::text),
  'remboursement de 12 $, caisse vide, 5 $ libres : le remboursement est ecrit, la caisse reste a zero, la tresorerie libre passe a -7 $ : le manque de 7 $ est ecrit (note et audit), a reprendre par la direction');
-- Une tresorerie libre sous zero ne paie jamais une seance.
INSERT INTO gestes(etape, n) SELECT 'couvrir-paie', private.h16_couvrir(1, 'h16_complement_paie', 'h16bis-essai', 'essai');
SELECT pg_temp.vrai((SELECT n FROM gestes WHERE etape = 'couvrir-paie') = 1
                AND NOT EXISTS (SELECT 1 FROM public.tresorerie_mouvements m WHERE m.source_id = 'h16bis-essai')
                AND pg_temp.solde('tresorerie_libre') = -700,
  'la tresorerie libre sous zero ne couvre aucune paie (il manque tout, rien n''est ecrit)');
SELECT pg_temp.vrai(pg_temp.refuse(
    format($q$SELECT pg_temp.rembourser(%s, 3001)$q$, (SELECT n FROM gestes WHERE etape = 'credit-r')),
    '23514', 'remboursement_source_invalide'),
  'un remboursement au-dela du paiement d''origine reste refuse (inchange)');

-- 6.4 la reprise d'un remboursement sans taux de change : le meme plancher
INSERT INTO gestes(etape, n) SELECT 'credit-eur', pg_temp.paiement('d2', 1000, 'EUR', 'e3');
INSERT INTO gestes(etape, n) SELECT 'remb-eur', pg_temp.rembourser((SELECT n FROM gestes WHERE etape = 'credit-eur'), 400);
SELECT pg_temp.vrai(pg_temp.sortie_remboursement((SELECT n FROM gestes WHERE etape = 'remb-eur')) IS NULL
                AND EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre q
                             WHERE q.source_type = 'remboursement' AND q.raison = 'taux_change_absent'
                               AND q.source_id = (SELECT n FROM gestes WHERE etape = 'remb-eur')::text AND q.traite_le IS NULL)
                AND pg_temp.solde('fonds_clients_engages') = 0,
  'un remboursement en euros sans taux de change attend dans la file, rien ne sort');
INSERT INTO public.fx_rates(from_currency, to_currency, rate, effective_at)
VALUES ('EUR', 'USD', 1.10, now() - interval '1 day');
SELECT public.x217_alimenter_wallet_entry_reprise((SELECT n FROM gestes WHERE etape = 'remb-eur'));
SELECT pg_temp.vrai(pg_temp.sortie_remboursement((SELECT n FROM gestes WHERE etape = 'remb-eur')) = 440
                AND pg_temp.complement((SELECT n FROM gestes WHERE etape = 'remb-eur')::text) = 440
                AND pg_temp.solde('fonds_clients_engages') = 0 AND pg_temp.solde('tresorerie_libre') = -1140,
  'reprise du remboursement (4,40 $) caisse vide : pris sur la tresorerie libre, la caisse reste a zero');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
INSERT INTO gestes(etape, n) SELECT 'reprise-groupee', public.reprendre_alimentation_tresorerie();
RESET ROLE;
SELECT pg_temp.vrai(
  (SELECT count(*) FROM public.tresorerie_mouvements m
    WHERE m.source_type = 'remboursement' AND m.source_id = (SELECT n FROM gestes WHERE etape = 'remb-eur')::text) = 1
  AND pg_temp.complement((SELECT n FROM gestes WHERE etape = 'remb-eur')::text) = 440
  AND EXISTS (SELECT 1 FROM public.tresorerie_mouvements m
               WHERE m.source_type = 'encaissement' AND m.source_id = (SELECT n FROM gestes WHERE etape = 'credit-eur')::text
                 AND m.montant_ref_minor = 1100)
  AND NOT EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre q
                   WHERE q.source_type IN ('encaissement', 'remboursement') AND q.traite_le IS NULL
                     AND q.raison <> 'remboursement_manque')
  AND pg_temp.solde('fonds_clients_engages') = 1100,
  'la reprise groupee de la direction ferme les deux lignes sans rien ecrire deux fois ; le paiement en euros entre (11 $)');
-- H16-TER (20261221200000) : les deux sommes qui manquaient a la tresorerie libre (7 $ pour
-- remb-3, 4,40 $ pour la reprise en euros) sont des lignes de la file, a remettre par la
-- direction par son seul geste ; la reprise groupee ne les ferme pas.
SELECT pg_temp.vrai(
  (SELECT array_agg(q.manque_ref_minor ORDER BY q.manque_ref_minor) FROM public.tresorerie_a_reprendre q
    WHERE q.raison = 'remboursement_manque' AND q.traite_le IS NULL) = ARRAY[440, 700]::bigint[]
  AND EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre q
               WHERE q.raison = 'remboursement_manque' AND q.source_id = (SELECT n FROM gestes WHERE etape = 'remb-3')::text
                 AND q.manque_rembourse_minor = 1200 AND q.manque_devise = 'USD' AND q.manque_foyer = pg_temp.u('f1'))
  AND EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre q
               WHERE q.raison = 'remboursement_manque' AND q.source_id = (SELECT n FROM gestes WHERE etape = 'remb-eur')::text
                 AND q.manque_rembourse_minor = 400 AND q.manque_devise = 'EUR' AND q.manque_foyer = pg_temp.u('f2')),
  'H16-TER : les deux manques (7 $ et 4,40 $) restent a remettre par la direction ; la reprise groupee ne les ferme pas');

-- ------------------------------------------------------------------
-- 7. Jamais sous zero, et les droits
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.solde('fonds_clients_engages') >= 0 AND (SELECT n FROM temoin) >= 20,
  'de bout en bout : apres chacune des ecritures de la tresorerie, les fonds clients engages n''ont jamais ete sous zero');
SELECT pg_temp.vrai(NOT EXISTS (
    SELECT 1 FROM unnest(ARRAY[
      'private.h16bis_couvrir_remboursement(bigint,text)', 'private.h16bis_reprendre_paies(uuid,text)',
      'private.h16bis_apres_entree()', 'public.x217_alimenter_wallet_entry()',
      'public.x217_alimenter_wallet_entry_reprise(bigint)']) f,
      unnest(ARRAY['anon', 'authenticated', 'service_role', 'agent_ro']) r
     WHERE has_function_privilege(r, f, 'EXECUTE')),
  'droits : la reprise et le plancher des remboursements ne s''executent qu''au serveur (ni anon, ni authenticated, ni service_role, ni agent_ro)');
SET LOCAL ROLE anon;
SELECT pg_temp.vrai(pg_temp.refuse($q$SELECT private.h16bis_reprendre_paies(NULL, 'encaissement')$q$, '42501')
                AND pg_temp.refuse($q$SELECT private.h16bis_couvrir_remboursement(1, 'x')$q$, '42501'),
  'anon : refuse a la reprise et au plancher');
RESET ROLE;
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT pg_temp.vrai(pg_temp.refuse($q$SELECT private.h16bis_reprendre_paies(NULL, 'encaissement')$q$, '42501')
                AND pg_temp.refuse($q$SELECT private.h16bis_couvrir_remboursement(1, 'x')$q$, '42501')
                AND pg_temp.refuse($q$SELECT public.x217_alimenter_wallet_entry_reprise(1)$q$, '42501'),
  'meme la direction n''appelle pas la reprise ni le plancher directement (seulement par l''arrivee de l''argent et ses gestes)');
RESET ROLE;

\o
SELECT 'H16BIS OK scenarios_h16bis_reprise : la paie repart seule a l''arrivee de l''argent, les remboursements respectent la caisse' AS resultat;
ROLLBACK;
