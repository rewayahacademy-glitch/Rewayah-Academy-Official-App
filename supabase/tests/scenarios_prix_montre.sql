-- Migration 20261226390250 : le mois affiche sur une page de paiement ne coute jamais plus que ce qu'elle montrait, quand
-- un prix accorde change pendant qu'elle est ouverte. Rejoue sur une base neuve ; tout est annule a la fin.
\set ON_ERROR_STOP 1
\o /dev/null
BEGIN;
SET LOCAL client_min_messages = warning;
SET CONSTRAINTS ALL IMMEDIATE;
\ir _paiement_fixtures.sql
INSERT INTO public.tresorerie_mouvements (coffre, sens, montant_minor, devise, montant_ref_minor, devise_ref,
                                         survenu_le, source_type, regle, source_id)
VALUES ('fonds_clients_engages', 'entree', 100000000, 'USD', 100000000, 'USD', '2026-01-01', 'encaissement', 'fixture_h16', 'fixture-s1');
-- La politique et la paie en vigueur ce mois-ci : v2.3.0, 1,90 $ par eleve et par heure (enfant).
ALTER TABLE public.politiques_commerciales DISABLE TRIGGER politiques_commerciales_immuable;
UPDATE public.politiques_commerciales SET date_effet = CASE version
    WHEN 'v1.0.0' THEN DATE '2000-01-01' WHEN 'v2.0.0' THEN DATE '2000-02-01' WHEN 'v2.1.0' THEN DATE '2000-03-01'
    WHEN 'v2.2.0' THEN DATE '2000-04-01' WHEN 'v2.3.0' THEN essai.mois() END
 WHERE version IN ('v1.0.0', 'v2.0.0', 'v2.1.0', 'v2.2.0', 'v2.3.0');
ALTER TABLE public.politiques_commerciales ENABLE TRIGGER politiques_commerciales_immuable;
ALTER TABLE public.politique_paie_effet DISABLE TRIGGER politique_paie_effet_immuable;
UPDATE public.politique_paie_effet SET date_effet_paie = essai.mois() WHERE politique_version = 'v2.3.0';
ALTER TABLE public.politique_paie_effet ENABLE TRIGGER politique_paie_effet_immuable;

SELECT essai.creer_foyer(n) FROM generate_series(1,16) n;
CREATE TEMP TABLE c(n int, id uuid);
-- Le mois courant est du, pas encore facture.
CREATE FUNCTION pg_temp.du_non_facture(n int, k int DEFAULT 1) RETURNS void LANGUAGE plpgsql AS $$ BEGIN
  ALTER TABLE public.factures_mensuelles DISABLE TRIGGER USER;
  UPDATE public.factures_mensuelles SET statut='annulee', financee_le=NULL, annulee_le=now(), motif_annulation='essai' WHERE profile_id=essai.eleve(n,k);
  ALTER TABLE public.factures_mensuelles ENABLE TRIGGER USER; END $$;
CREATE FUNCTION pg_temp.dir(q text) RETURNS void LANGUAGE plpgsql AS $$ BEGIN
  PERFORM essai.qui('a0000000-0000-4000-8000-000000000001','admin');
  EXECUTE 'SET LOCAL ROLE authenticated'; EXECUTE q; EXECUTE 'RESET ROLE'; END $$;
CREATE FUNCTION pg_temp.retirer(n int, k int DEFAULT 1) RETURNS void LANGUAGE sql AS $$
  SELECT pg_temp.dir(format('SELECT public.retirer_bourse(%L,%L)', essai.eleve(n,k), 'essai')) $$;
CREATE FUNCTION pg_temp.special(n int, m int, k int DEFAULT 1) RETURNS void LANGUAGE sql AS $$
  SELECT pg_temp.dir(format('SELECT public.accorder_tarif_particulier(%L,%L,NULL,%s,%L,%L)', essai.eleve(n,k), 'prix_special', m, essai.suivant(), 'essai')) $$;
CREATE FUNCTION pg_temp.ouvrir(p_n int, p_ks int[] DEFAULT '{1}') RETURNS void LANGUAGE plpgsql AS $$
DECLARE a record; ch jsonb := '[]'; k int; BEGIN
  FOREACH k IN ARRAY p_ks LOOP ch := ch || essai.choix(p_n,k); END LOOP;
  SELECT * INTO a FROM essai.ouvrir(p_n, essai.recap(p_n, ch), 'cs_m_'||p_n);
  PERFORM essai.vrai(a.dit = 'formulaire ouvert', 'ouverture '||p_n||' : '||a.dit);
  -- Tout l'essai tient dans une transaction : la page est nee « au debut ».
  UPDATE public.commandes_recharge SET session_ouverte_le = now() WHERE id = a.c;
  INSERT INTO c VALUES (p_n, a.c); END $$;
CREATE FUNCTION pg_temp.avis(p_n int, p_type text DEFAULT 'checkout.session.completed') RETURNS text LANGUAGE sql AS $$
  SELECT essai.evenement(id, p_type, 'cs_m_'||p_n) FROM c WHERE n=p_n $$;
CREATE FUNCTION pg_temp.du(n int, k int DEFAULT 1) RETURNS bigint LANGUAGE sql AS $$ SELECT (private.rch_dette(essai.eleve(n,k))->>'totalMineur')::bigint $$;
CREATE FUNCTION pg_temp.f(n int, k int DEFAULT 1) RETURNS text LANGUAGE sql AS $$
  SELECT total_mineur||' '||statut FROM public.factures_mensuelles WHERE profile_id=essai.eleve(n,k) AND mois=essai.mois() AND statut<>'annulee' $$;
CREATE FUNCTION pg_temp.regle(n int, p text, l text, k int DEFAULT 1) RETURNS void LANGUAGE sql AS $$
  SELECT essai.vrai(pg_temp.f(n,k)=p||' financee' AND pg_temp.du(n,k)=0, l||' : '||coalesce(pg_temp.f(n,k),'-')||', du '||pg_temp.du(n,k)) $$;

-- 1. Prix special retire pendant que la page est ouverte
SELECT essai.creer_eleve(n,1,'a_jour','special_500') FROM generate_series(1,6) n;
SELECT pg_temp.du_non_facture(n) FROM generate_series(1,6) n;
SELECT pg_temp.ouvrir(1), pg_temp.retirer(1);
SELECT essai.vrai(pg_temp.avis(1)='credite', '1 : paye');
SELECT pg_temp.regle(1,'500','1 : 5 $ affiches, 5 $ factures');
SELECT essai.vrai((SELECT sum((x->'montant'->>'mineur')::bigint) FROM public.factures_mensuelles f, jsonb_array_elements(f.lignes) x
  WHERE f.profile_id=essai.eleve(1) AND f.statut='financee') = 500, '1 : les lignes de la facture font son total');
SELECT essai.vrai(essai.offre(1) LIKE '1 mois%= 55.00%' AND essai.facture_a_venir(1)=5500, '1 : le mois prochain au tarif : '||essai.offre(1));

-- 2. Releve de 5 $ a 30 $
SELECT pg_temp.ouvrir(2), pg_temp.retirer(2), pg_temp.special(2,3000), pg_temp.avis(2);
SELECT pg_temp.regle(2,'500','2 : releve, ce mois au prix affiche');
SELECT essai.vrai(essai.offre(2) LIKE '1 mois%= 30.00%', '2 : 30 $ le mois prochain : '||essai.offre(2));

-- 3. La page expire sans paiement : le nouveau prix vaut tout de suite
SELECT pg_temp.ouvrir(3), pg_temp.retirer(3);
SELECT essai.vrai(pg_temp.du(3)=500, '3 : page ouverte, 5 $');
SELECT pg_temp.avis(3,'checkout.session.expired');
SELECT essai.vrai(pg_temp.du(3)=5500, '3 : expiree, 55 $');

-- 4. La facture du mois sort pendant que la page est ouverte
SELECT pg_temp.ouvrir(4), pg_temp.retirer(4), private.fac_emettre_facture(essai.eleve(4), essai.mois(), NULL), pg_temp.avis(4);
SELECT pg_temp.regle(4,'500','4 : facture sortie avant le paiement');

-- 5. Retire avant que la page s'ouvre : elle ne s'ouvre pas a l'ancien prix
CREATE TEMP TABLE r AS SELECT essai.commande(5, essai.recap(5, essai.choix(5))) AS id;
SELECT pg_temp.retirer(5);
DO $$ BEGIN
  PERFORM essai.attacher(5, (SELECT id FROM r), 'cs_m_5');
  RAISE EXCEPTION 'ROUGE : 5 : la page s''est ouverte a 5 $';
EXCEPTION WHEN invalid_parameter_value THEN EXECUTE 'RESET ROLE'; END $$;
SELECT essai.vrai(pg_temp.du(5)=5500, '5 : 55 $');

-- 6. Rembourse, le mois ne garde plus le prix de la page
SELECT pg_temp.ouvrir(6), pg_temp.avis(6);
SELECT essai.vrai(essai.rembourser((SELECT id FROM c WHERE n=6), 500, 'm6')='rembourse', '6 : rembourse');
SELECT pg_temp.retirer(6);
SELECT essai.vrai(private.rch_plafond_montre(essai.eleve(6), essai.mois(), 5500) IS NULL, '6 : rembourse, plus de plafond');

-- 6 bis. Stripe refuse le remboursement : l'argent est revenu, le mois garde le prix affiche
SELECT essai.creer_eleve(13,1,'a_jour','special_500'); SELECT pg_temp.du_non_facture(13);
SELECT pg_temp.ouvrir(13), pg_temp.avis(13);
UPDATE public.commandes_recharge SET paiement_prestataire='pi_m13' WHERE id=(SELECT id FROM c WHERE n=13);
SELECT essai.vrai(essai.rembourser((SELECT id FROM c WHERE n=13), 500, 'm13')='rembourse', '6 bis : rembourse');
SELECT pg_temp.retirer(13);
SELECT essai.vrai(private.rch_plafond_montre(essai.eleve(13), essai.mois(), 5500) IS NULL, '6 bis : rembourse, plus de plafond');
SELECT public.remboursement_echec_stripe('evt_m13e','refund.failed',(SELECT environnement FROM public.commandes_recharge WHERE id=(SELECT id FROM c WHERE n=13)),
  're_m13','pi_m13',500,'usd','failed','expired_card');
SELECT essai.vrai(private.rch_plafond_montre(essai.eleve(13), essai.mois(), 5500)=500, '6 bis : refuse, 5 $ pour ce mois');

-- 6 ter. Un centime rendu, une contestation gagnee, un paiement a verifier : la famille a paye en lisant 5 $
SELECT essai.creer_foyer(n), essai.creer_eleve(n,1,'a_jour','special_500'), pg_temp.du_non_facture(n) FROM generate_series(17,21) n;
-- La direction lit, avant de retirer, ce que la page garde.
CREATE FUNCTION pg_temp.retenu(n int) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM essai.qui('a0000000-0000-4000-8000-000000000001','admin');
  EXECUTE 'SET LOCAL ROLE authenticated'; v := public.bourses_lister(); EXECUTE 'RESET ROLE';
  RETURN (SELECT coalesce(concat_ws(' ', x#>>'{prixRetenu,montant,mineur}', x#>>'{prixRetenu,premierMois}', x#>>'{prixRetenu,pageOuverte}'), '')
            FROM jsonb_array_elements(v) x WHERE x->>'profilId' = essai.eleve(n)::text);
END $$;
SELECT essai.vrai(pg_temp.retenu(17)='', '6 ter : sans page, rien de retenu : '||pg_temp.retenu(17));
SELECT pg_temp.ouvrir(n) FROM generate_series(17,21) n;
SELECT essai.vrai(pg_temp.retenu(17)='500 false true', '6 ter : page ouverte, 5 $ ce mois : '||pg_temp.retenu(17));
UPDATE public.commandes_recharge SET paiement_prestataire='pi_m'||c.n FROM c WHERE c.id=commandes_recharge.id AND c.n BETWEEN 17 AND 19;
SELECT pg_temp.avis(17), pg_temp.avis(18);
SELECT essai.vrai(pg_temp.retenu(17)='', '6 ter : facture sortie, rien a dire : '||pg_temp.retenu(17));
SELECT essai.vrai(essai.rembourser((SELECT id FROM c WHERE n=17), 1, 'm17')='rembourse', '6 ter : un centime');
CREATE FUNCTION pg_temp.litige(n int, p_type text, p_statut text) RETURNS text LANGUAGE sql AS $$
  SELECT public.remboursement_evenement_stripe('evt_lm_'||n||p_type, p_type, environnement, paiement_prestataire, total_mineur, 'usd', 'dp_m'||n, p_statut, 0::bigint)
    FROM public.commandes_recharge WHERE id=(SELECT id FROM c WHERE c.n=$1) $$;
SELECT pg_temp.litige(18,'charge.dispute.created','needs_response');
SELECT essai.vrai(private.rch_plafond_montre(essai.eleve(18), essai.mois(), 5500) IS NULL, '6 ter : contestation ouverte, l''argent est parti');
SELECT pg_temp.litige(18,'charge.dispute.closed','won');
SELECT essai.evenement(id,'checkout.session.completed','cs_m_19',NULL,400) FROM c WHERE n=19;
SELECT pg_temp.retirer(n) FROM generate_series(17,19) n;
SELECT essai.vrai(private.rch_plafond_montre(essai.eleve(n), essai.mois(), 5500)=500, '6 ter : 5 $ pour ce mois, '||n) FROM generate_series(17,19) n;
SELECT essai.vrai(pg_temp.du(19)=500, '6 ter : a verifier, 5 $ dus et non 55 : '||pg_temp.du(19));
-- 6 quater. Une page dont l'avis s'est perdu ne garde plus rien apres quatre jours
UPDATE public.commandes_recharge SET etat='stale', session_ouverte_le=now()-CASE c.n WHEN 20 THEN interval '3 days' ELSE interval '5 days' END
  FROM c WHERE c.id=commandes_recharge.id AND c.n IN (20,21);
SELECT pg_temp.retirer(n) FROM generate_series(20,21) n;
SELECT essai.vrai(pg_temp.du(20)=500 AND pg_temp.du(21)=5500, '6 quater : trois jours 5 $, cinq jours 55 $ : '||pg_temp.du(20)||' '||pg_temp.du(21));

-- 7. Un prix plus bas s'applique tout de suite, l'argent en plus reste au solde
SELECT essai.creer_eleve(7,1,'a_jour','ordinaire'), essai.creer_eleve(8,1,'doit','ordinaire');
SELECT pg_temp.du_non_facture(7);
SELECT pg_temp.ouvrir(n), pg_temp.special(n,500), pg_temp.avis(n) FROM generate_series(7,8) n;
SELECT pg_temp.regle(n,'500','7 : baisse, '||n), essai.vrai(essai.solde(n)=5000, '7 : 50 $ au solde, '||n) FROM generate_series(7,8) n;

-- 8. Un prix accorde au premier enfant change le rang du second : le second paie ce que la page montrait
SELECT essai.creer_eleve(9,k,'a_jour','ordinaire'), pg_temp.du_non_facture(9,k) FROM generate_series(1,2) k;
SELECT essai.vrai(pg_temp.du(9,2)=5060, '8 : 50,60 $ pour le second');
SELECT pg_temp.ouvrir(9,'{1,2}'), pg_temp.special(9,500,1), pg_temp.avis(9);
SELECT pg_temp.regle(9,'5060','8 : le second ne doit pas 4,40 $ de plus',2);

-- 9. Le premier mois paye avant que la classe commence, prix retire ensuite ; le mois d'apres est au tarif
INSERT INTO auth.users(id,email) SELECT essai.prof(n), 'pm'||n||'@test.invalid' FROM generate_series(11,12) n;
INSERT INTO public.profiles(id,immutable_id,role,first_name,last_name,account_status,gender,created_at)
SELECT essai.prof(n),'ES-ENS-90'||n,'teacher','Prof','ES','provisional_active','female',now()-interval '100 days' FROM generate_series(11,12) n;
INSERT INTO public.groupes(id,teacher_id,type_public,seuil_max,libelle,weekday,hour_local,timezone_iana,etat,format)
SELECT essai.classe(n),essai.prof(n),'enfant',CASE n WHEN 12 THEN 1 ELSE 5 END,'Classe essai m'||n,2,9,'Europe/Paris','active',
       CASE n WHEN 12 THEN 'individuel' ELSE 'groupe' END FROM generate_series(11,12) n;
SELECT essai.creer_eleve(11,1,'demande','special_500'), essai.creer_eleve(12,1,'demande','ordinaire');
SELECT pg_temp.ouvrir(11);
SELECT essai.vrai(pg_temp.retenu(11)='500 true true', '9 : page ouverte, 5 $ le premier mois : '||pg_temp.retenu(11));
SELECT pg_temp.retirer(11), pg_temp.avis(11), pg_temp.ouvrir(12), pg_temp.avis(12);
SELECT essai.vrai(essai.offre(11)='rien a payer', '9 : rien de plus avant la classe : '||essai.offre(11));
INSERT INTO public.groupe_membres(groupe_id,student_id,joined_at) SELECT essai.classe(n),essai.eleve(n),essai.mois()-interval '20 days' FROM generate_series(11,12) n;
SELECT private.fac_emettre_facture(essai.eleve(n),essai.mois(),NULL), private.fac_financer_profil(essai.eleve(n)) FROM generate_series(11,12) n;
SELECT pg_temp.regle(11,'500','9 : le premier mois au prix affiche');
SELECT essai.vrai(essai.facture_a_venir(11)=5500, '9 : le deuxieme mois au tarif');
-- 10. Une classe payee, puis un cours individuel : le cours individuel a son prix
SELECT essai.vrai(pg_temp.f(12) LIKE '7900 %', '10 : 79 $ : '||pg_temp.f(12));

-- 11. La paie de l'enseignant : la meme avec un prix retire et avec le prix ordinaire
SELECT essai.creer_eleve(10,1,'doit','ordinaire');
SELECT essai.regler(10,'cs_m_10');
CREATE FUNCTION pg_temp.s(n int, i int) RETURNS uuid LANGUAGE sql AS
$$ SELECT ('ab00000'||i||'-0000-4000-8000-'||lpad(n::text,12,'0'))::uuid $$;
-- A 14 h UTC : jamais l'heure du vrai cours de la classe (9 h a Paris), deja pose quand le 2 ou le 3 du mois est a venir.
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
SELECT pg_temp.s(n,i), essai.prof(n), essai.mois() + i * interval '1 day' + interval '14 hours',
       essai.mois() + i * interval '1 day' + interval '15 hours', 'planned', essai.classe(n)
  FROM unnest(ARRAY[1,10]) n, generate_series(1,2) i;
INSERT INTO public.session_participants(session_id, profile_id, role)
SELECT pg_temp.s(n,i), essai.eleve(n), 'student'::public.participant_role FROM unnest(ARRAY[1,10]) n, generate_series(1,2) i
ON CONFLICT DO NOTHING;
INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.s(n,i), CASE q WHEN 'prof' THEN essai.prof(n) ELSE essai.eleve(n) END, t::public.session_event_type,
       s.started_at + m * interval '1 minute', 'livekit_webhook'
  FROM unnest(ARRAY[1,10]) n, generate_series(1,2) i, (VALUES ('joined',0),('left',60)) x(t,m), (VALUES ('prof'),('eleve')) y(q),
       public.sessions s
 WHERE s.id = pg_temp.s(n,i) AND (q = 'prof' OR i = 1) ORDER BY m;
ALTER TABLE public.sessions DISABLE TRIGGER sessions_tresorerie_timestamps;
UPDATE public.sessions SET status = 'preflight' WHERE id::text LIKE 'ab00000%';
UPDATE public.sessions SET status = 'in_progress' WHERE id::text LIKE 'ab00000%';
UPDATE public.sessions SET finance_started_at = started_at, finance_ended_at = ended_at, status = 'ended' WHERE id::text LIKE 'ab00000%';
ALTER TABLE public.sessions ENABLE TRIGGER sessions_tresorerie_timestamps;

CREATE FUNCTION pg_temp.paie(n int, i int) RETURNS bigint LANGUAGE sql AS
$$ SELECT coalesce((SELECT montant_minor FROM public.tresorerie_mouvements WHERE source_type = 'prestation'
     AND source_id = pg_temp.s(n,i)::text AND regle = 'remuneration_due' AND coffre = 'paie_a_decaisser' AND sens = 'entree'), 0) $$;
SELECT essai.vrai(pg_temp.paie(1,1)=190 AND pg_temp.paie(1,2)=95 AND pg_temp.paie(10,1)=190 AND pg_temp.paie(10,2)=95, '11 : la meme paie : '||pg_temp.paie(1,1)||' '||pg_temp.paie(1,2));
\o
SELECT 'LE MOIS MONTRE NE MONTE PAS : scenarios verts' AS resultat;
ROLLBACK;
