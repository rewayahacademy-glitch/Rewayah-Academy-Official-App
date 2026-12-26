-- PAUSE ET PAIEMENT (25/12/2026, migrations 20261226400200 a 400250) : un mois en pause ne se paie pas.
-- Un cas par fonction ; chacun part du meme montage et s'annule. Tous les cas rouges sont nommes, puis l'essai s'arrete.
-- Les gestes passent par les vraies fonctions de la direction ; le jour est celui de l'horloge, quel qu'il soit.
-- Rejoue apres stub_auth.sql et toutes les migrations. Tout est annule a la fin.
\set ON_ERROR_STOP on
\o /dev/null
BEGIN;
SET LOCAL client_min_messages = error;
\ir _paiement_fixtures.sql
CREATE FUNCTION essai.m(k int) RETURNS date LANGUAGE sql AS $$ SELECT (essai.mois() + make_interval(months => k))::date $$;
CREATE FUNCTION essai.fin(k int) RETURNS date LANGUAGE sql AS $$ SELECT (essai.m(k+1) - 1)::date $$;
CREATE FUNCTION essai.dir() RETURNS void LANGUAGE sql AS $$ SELECT essai.qui('a0000000-0000-4000-8000-000000000001','admin') $$;
-- Une pause d'un mois demandee, puis acceptee par la direction.
CREATE FUNCTION essai.pause(n int, p_mois int, k int DEFAULT 1) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid;
BEGIN
  INSERT INTO public.pauses_eleve(student_id,type,debut,fin,statut,demandee_par,repondre_avant)
  VALUES (essai.eleve(n,k),'mois',essai.m(p_mois),essai.fin(p_mois),'demandee',essai.titulaire(n),current_date) RETURNING id INTO v;
  PERFORM essai.dir(); PERFORM public.pause_decider(v,true,NULL);
  RETURN v;
END $$;
-- Une pause d'un mois deja commence ou passe, accordee dix jours avant lui (aucun geste ne permet de l'ecrire aujourd'hui).
CREATE FUNCTION essai.pause_ancienne(n int, p_debut date, p_fin date, k int DEFAULT 1) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  SET LOCAL session_replication_role = replica;
  INSERT INTO public.pauses_eleve(student_id,type,debut,fin,statut,acceptation,motif,demandee_par,demandee_le,decidee_par,decidee_par_nom,decidee_le)
  VALUES (essai.eleve(n,k),'exception',p_debut,p_fin,'acceptee','direction','essai','a0000000-0000-4000-8000-000000000001',p_debut-10,
          'a0000000-0000-4000-8000-000000000001','Direction ES',p_debut-10);
  SET LOCAL session_replication_role = origin;
END $$;
-- Les factures vivantes d'un mois.
CREATE FUNCTION essai.fact(n int, p_mois int, k int DEFAULT 1) RETURNS text LANGUAGE sql AS $$
  SELECT coalesce(string_agg(statut||' '||total_mineur, ', '),'aucune') FROM public.factures_mensuelles
   WHERE profile_id=essai.eleve(n,k) AND mois=essai.m(p_mois) AND statut<>'annulee' $$;
CREATE FUNCTION essai.emettre(p_mois int) RETURNS void LANGUAGE sql AS $$ SELECT private.fac_emettre_factures_du_mois(essai.m(p_mois),NULL) $$;
-- L'argent de la famille : ce qui est au compte et ce qui paie des mois factures. Il doit faire ce qui a ete verse.
CREATE FUNCTION essai.tout(n int) RETURNS bigint LANGUAGE sql AS $$
  SELECT coalesce(sum(private.fac_solde_profil(p.id)),0)::bigint
       + coalesce((SELECT sum(total_mineur) FROM public.factures_mensuelles WHERE household_id=essai.foyer(n) AND statut='financee'),0)::bigint
    FROM public.profiles p WHERE p.household_id=essai.foyer(n) AND p.role='student' $$;
CREATE FUNCTION essai.relances(n int, k int DEFAULT 1) RETURNS text LANGUAGE sql AS $$
  SELECT coalesce(string_agg(action, ',' ORDER BY id),'aucune') FROM public.relances_paiement WHERE profile_id=essai.eleve(n,k) $$;
CREATE FUNCTION essai.refus(p_sql text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN EXECUTE p_sql; RETURN 'accepte'; EXCEPTION WHEN OTHERS THEN RETURN SQLERRM; END $$;
CREATE FUNCTION essai.egal(p_lu anyelement, p_attendu anyelement, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF p_lu IS DISTINCT FROM p_attendu THEN RAISE EXCEPTION '% : lu « % », attendu « % »', p_label, p_lu, p_attendu; END IF; END $$;
CREATE FUNCTION essai.finance(n int, k int DEFAULT 1) RETURNS jsonb LANGUAGE sql AS $$ SELECT private.bf1_finance_profil(essai.eleve(n,k)) $$;
-- Une dette du mois p_mois, relancee ce jour-la, d'un eleve qui a deja paye une fois.
CREATE FUNCTION essai.dette(n int, p_mois int) RETURNS void LANGUAGE plpgsql AS $$
DECLARE f uuid;
BEGIN
  INSERT INTO public.wallet_entries(wallet_id,amount_minor,currency,reference_type,beneficiaire_id,confirme_par_prestataire_le)
  SELECT (private.fac_portefeuille(essai.foyer(n),'USD')).id,1,'USD','credit',essai.eleve(n),now()-interval '200 days';
  INSERT INTO public.factures_mensuelles(profile_id,household_id,mois,politique_version,devise,rang_familial,lignes,total_mineur,statut,emise_le)
  VALUES (essai.eleve(n),essai.foyer(n),essai.m(p_mois),(private.fac_politique_au(essai.mois())).version,'USD',1,'[]',5500,'a_financer',essai.m(p_mois))
  RETURNING id INTO f;
  INSERT INTO public.relances_paiement(facture_id,profile_id,action,jours_avant,jour) VALUES (f,essai.eleve(n),'relance',0,essai.m(p_mois));
END $$;
-- Un cours du mois p_mois, tenu par l'enseignant : l'eleve k=1 absent. Ce que la paie compte pour lui, en pour mille.
CREATE FUNCTION essai.paie(n int, p_mois int) RETURNS text LANGUAGE plpgsql AS $$
DECLARE s uuid := gen_random_uuid(); v text;
  d timestamptz := essai.m(p_mois) + interval '10 days' + (SELECT count(*) FROM public.sessions WHERE teacher_id=essai.prof(n,1)) * interval '1 day';
BEGIN
  INSERT INTO public.sessions(id,teacher_id,started_at,ended_at,status,groupe_id) VALUES (s,essai.prof(n,1),d,d+interval '1 hour','planned',essai.classe(n,1));
  INSERT INTO public.session_participants(session_id,profile_id,role) VALUES (s,essai.eleve(n,1),'student') ON CONFLICT DO NOTHING;
  SELECT w.motif||' '||w.poids_pour_mille INTO v FROM private.pai_poids_eleves(s,(SELECT g FROM public.politique_regles_paie g WHERE g.politique_version='v2.3.0')) w
   WHERE w.profile_id=essai.eleve(n,1);
  RETURN v;
END $$;

-- 01. Pause acceptee avant l'emission : ni facture, ni rappel, ni coupure ; le mois suivant se paie, a sa place.
CREATE FUNCTION essai.c01() RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.pause(1,1);
  FOR i IN 1..10 LOOP PERFORM essai.emettre(1); END LOOP;
  PERFORM essai.egal(essai.fact(1,1),'aucune','facture du mois en pause');
  PERFORM private.fac_traiter_relances(essai.m(1)-7); PERFORM private.fac_traiter_relances(essai.m(1)); PERFORM private.fac_traiter_relances(essai.m(1)+5);
  PERFORM essai.egal(essai.relances(1),'aucune','rappels et coupure');
  PERFORM essai.egal(essai.offre(1),'1 mois ('||to_char(essai.m(2),'YYYY-MM')||') = 55.00 [avance]','page de paiement');
  PERFORM essai.egal(essai.finance(1)->'prochainDebit'->>'date',essai.m(2)::text,'prochain mois a payer');
  PERFORM essai.egal(essai.finance(1)->'pause'->>'fin',essai.fin(1)::text,'periode de pause lue par la famille');
  PERFORM essai.emettre(2);
  PERFORM essai.egal(essai.fact(1,2),'a_financer 5500','le mois du retour se facture');
END $$;
-- 02. Acceptee apres l'emission, facture impayee : annulee avec sa phrase, plus aucun rappel ; la tache rejouee dix fois ne la refait pas.
CREATE FUNCTION essai.c02() RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.emettre(1); PERFORM essai.egal(essai.fact(1,1),'a_financer 5500','montage');
  PERFORM essai.pause(1,1);
  FOR i IN 1..10 LOOP PERFORM essai.emettre(1); PERFORM private.fac_traiter_relances(essai.m(1)+i-1); END LOOP;
  PERFORM essai.egal(essai.fact(1,1),'aucune','facture du mois en pause');
  PERFORM essai.egal(essai.relances(1),'aucune','rappels et coupure');
  PERFORM essai.vrai((SELECT motif_annulation LIKE 'Mois en pause : rien à payer%' FROM public.factures_mensuelles WHERE profile_id=essai.eleve(1) AND mois=essai.m(1)),'phrase sur la facture');
  PERFORM essai.egal(essai.solde(1),0::bigint,'aucun argent invente');
END $$;
-- 03. Acceptee apres l'emission, facture deja payee : la somme passe au mois suivant, au centime, et ne sert qu'une fois.
CREATE FUNCTION essai.c03() RETURNS void LANGUAGE plpgsql AS $$
DECLARE c uuid;
BEGIN
  PERFORM essai.emettre(1); c := essai.regler(1,'cs_03');
  PERFORM essai.egal(essai.fact(1,1),'financee 5500','montage'); PERFORM essai.egal(essai.tout(1),5500::bigint,'argent avant');
  PERFORM essai.pause(1,1);
  PERFORM essai.egal(essai.tout(1),5500::bigint,'argent apres'); PERFORM essai.egal(essai.solde(1),5500::bigint,'la somme attend au compte');
  PERFORM essai.egal(essai.offre(1),'rien a payer','rien n''est redemande');
  FOR i IN 1..10 LOOP PERFORM essai.emettre(1); PERFORM essai.emettre(2); END LOOP;
  PERFORM essai.egal(essai.fact(1,1),'aucune','mois en pause'); PERFORM essai.egal(essai.fact(1,2),'financee 5500','mois suivant');
  PERFORM essai.egal(essai.tout(1),5500::bigint,'argent a la fin'); PERFORM essai.egal(essai.solde(1),0::bigint,'compte a la fin');
  PERFORM essai.emettre(3); PERFORM essai.egal(essai.fact(1,3),'a_financer 5500','le mois d''apres reste a payer');
END $$;
-- 04. Mois paye d'avance avant toute facture : l'avance passe au mois suivant ; la famille lit ou ; rien n'est redemande.
CREATE FUNCTION essai.c04() RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.regler(1,'cs_04');
  PERFORM essai.vrai(essai.argent(1) LIKE '%engagements '||to_char(essai.m(1),'YYYY-MM')||' x1 55.00%','montage : '||essai.argent(1));
  PERFORM essai.pause(1,1);
  PERFORM essai.vrai(essai.argent(1) LIKE '%engagements '||to_char(essai.m(2),'YYYY-MM')||' x1 55.00%','avance decalee : '||essai.argent(1));
  PERFORM essai.egal(essai.offre(1),'rien a payer','rien n''est redemande');
  PERFORM essai.egal(essai.finance(1)->'pause'->>'reporteAu',essai.m(2)::text,'mois ou passe la somme');
  FOR i IN 1..10 LOOP PERFORM essai.emettre(1); PERFORM essai.emettre(2); END LOOP;
  PERFORM essai.egal(essai.fact(1,1),'aucune','mois en pause'); PERFORM essai.egal(essai.fact(1,2),'financee 5500','mois suivant');
  PERFORM essai.egal(essai.tout(1),5500::bigint,'argent a la fin');
END $$;
-- 05. Paye d'avance et deja facture (J-7) : meme resultat.
CREATE FUNCTION essai.c05() RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.regler(1,'cs_05'); PERFORM essai.emettre(1); PERFORM essai.egal(essai.fact(1,1),'financee 5500','montage');
  PERFORM essai.pause(1,1);
  PERFORM essai.egal(essai.tout(1),5500::bigint,'argent apres'); PERFORM essai.egal(essai.offre(1),'rien a payer','rien n''est redemande');
  PERFORM essai.vrai(essai.argent(1) LIKE '%engagements '||to_char(essai.m(2),'YYYY-MM')||' x1 55.00%','avance decalee : '||essai.argent(1));
  PERFORM essai.emettre(2); PERFORM essai.egal(essai.fact(1,2),'financee 5500','mois suivant'); PERFORM essai.egal(essai.solde(1),0::bigint,'compte a la fin');
END $$;
-- 06. Paiement note a la main par la direction : meme resultat, et une saisie apres la pause aussi.
CREATE FUNCTION essai.c06() RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.emettre(1); PERFORM essai.dir(); PERFORM public.enregistrer_paiement(essai.eleve(1),5500,'USD','essai',gen_random_uuid());
  PERFORM essai.egal(essai.fact(1,1),'financee 5500','montage');
  PERFORM essai.pause(1,1); PERFORM essai.egal(essai.tout(1),5500::bigint,'argent apres');
  PERFORM essai.emettre(1); PERFORM essai.emettre(2); PERFORM essai.egal(essai.fact(1,2),'financee 5500','mois suivant');
  PERFORM essai.pause(2,1); PERFORM essai.dir(); PERFORM public.enregistrer_paiement(essai.eleve(2),5500,'USD','essai',gen_random_uuid());
  PERFORM essai.emettre(1); PERFORM essai.emettre(2);
  PERFORM essai.egal(essai.fact(2,1)||' / '||essai.fact(2,2),'aucune / financee 5500','saisie apres la pause');
END $$;
-- 07. Le prix paye tient, meme si le prix monte pendant la pause (prix special retire), par l'avance et par la facture.
CREATE FUNCTION essai.c07() RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.regler(3,'cs_07a'); PERFORM essai.emettre(1); PERFORM essai.regler(4,'cs_07b');
  PERFORM essai.egal(essai.fact(4,1),'financee 500','montage');
  PERFORM essai.pause(3,1); PERFORM essai.pause(4,1);
  UPDATE public.bourses_eleves SET retiree_le=now(), retiree_par='a0000000-0000-4000-8000-000000000001' WHERE profile_id IN (essai.eleve(3),essai.eleve(4));
  PERFORM essai.egal(essai.offre(3)||' / '||essai.offre(4),'rien a payer / rien a payer','aucun complement demande');
  PERFORM essai.emettre(2);
  PERFORM essai.egal(essai.fact(3,2)||' / '||essai.fact(4,2),'financee 500 / financee 500','le mois suivant garde le prix paye');
  PERFORM essai.emettre(3); PERFORM essai.egal(essai.fact(4,3),'a_financer 5500','pas le mois d''apres');
END $$;
-- 08. Pause annulee avant son debut : l'avance revient a son mois ; une seule facture, payee.
CREATE FUNCTION essai.c08() RETURNS void LANGUAGE plpgsql AS $$
DECLARE p uuid;
BEGIN
  PERFORM essai.regler(1,'cs_08a'); p := essai.pause(1,1); PERFORM essai.dir(); PERFORM public.pause_annuler(p);
  PERFORM essai.vrai(essai.argent(1) LIKE '%engagements '||to_char(essai.m(1),'YYYY-MM')||' x1%','avance revenue : '||essai.argent(1));
  PERFORM essai.emettre(1); PERFORM essai.regler(2,'cs_08b'); p := essai.pause(2,1); PERFORM essai.egal(essai.fact(2,1),'aucune','pendant la pause');
  PERFORM essai.dir(); PERFORM public.pause_annuler(p);
  FOR i IN 1..10 LOOP PERFORM essai.emettre(1); END LOOP;
  PERFORM essai.egal(essai.fact(1,1)||' / '||essai.fact(2,1),'financee 5500 / financee 5500','une facture, payee');
  PERFORM essai.egal(essai.tout(1)+essai.tout(2),11000::bigint,'argent');
END $$;
-- 09. Page de paiement ouverte avant la pause, payee apres : credite une fois, meme rejoue ; la somme passe au mois suivant.
CREATE FUNCTION essai.c09() RETURNS void LANGUAGE plpgsql AS $$
DECLARE a record; b record;
BEGIN
  SELECT * INTO a FROM essai.ouvrir(1,essai.recap(1,essai.choix(1)),'cs_09a');
  PERFORM essai.emettre(1); SELECT * INTO b FROM essai.ouvrir(2,essai.recap(2,essai.choix(2)),'cs_09b');
  PERFORM essai.pause(1,1); PERFORM essai.pause(2,1);
  PERFORM essai.egal(essai.payer(a.c,'cs_09a')||essai.payer(b.c,'cs_09b'),'creditecredite','premier avis de Stripe');
  PERFORM essai.payer(a.c,'cs_09a'); PERFORM essai.payer(a.c,'cs_09a'); PERFORM essai.payer(b.c,'cs_09b'); PERFORM essai.payer(b.c,'cs_09b');
  PERFORM essai.egal(essai.tout(1)||' '||essai.tout(2),'5500 5500','argent, avis rejoues deux fois');
  FOR i IN 1..10 LOOP PERFORM essai.emettre(1); PERFORM essai.emettre(2); END LOOP;
  PERFORM essai.egal(essai.fact(1,1)||' / '||essai.fact(1,2),'aucune / financee 5500','avance'); PERFORM essai.egal(essai.fact(2,1)||' / '||essai.fact(2,2),'aucune / financee 5500','facture');
END $$;
-- 10. Remboursement d'un mois decale : tout est rendu, dans le delai et apres, par l'avance et par la facture ; puis plus rien n'est du.
CREATE FUNCTION essai.c10() RETURNS void LANGUAGE plpgsql AS $$
DECLARE c1 uuid; c2 uuid;
BEGIN
  c1 := essai.regler(1,'cs_10a'); PERFORM essai.emettre(1); c2 := essai.regler(2,'cs_10b');
  PERFORM essai.pause(1,1); PERFORM essai.pause(2,1);
  PERFORM essai.egal(essai.rendu(c1,1)||' '||essai.rendu(c2,2),'55.00 (delai) 55.00 (delai)','dans le delai');
  UPDATE public.commandes_recharge SET confirme_le=confirme_le-interval '40 days', cree_le=cree_le-interval '40 days' WHERE id IN (c1,c2);
  PERFORM essai.egal(essai.rendu(c1,1)||' '||essai.rendu(c2,2),'55.00 (prepaiement) 55.00 (prepaiement)','apres le delai');
  PERFORM essai.rembourser(c1,5500,'10a'); PERFORM essai.rembourser(c2,5500,'10b');
  PERFORM essai.egal(essai.tout(1)||' '||essai.tout(2),'0 0','argent rendu');
  PERFORM essai.vrai(NOT EXISTS (SELECT 1 FROM public.engagements_prepaiement WHERE annule_le IS NULL),'plus aucune avance');
  PERFORM essai.emettre(1); PERFORM essai.emettre(2);
  PERFORM essai.egal(essai.fact(1,1)||' / '||essai.fact(1,2),'aucune / a_financer 5500','le mois du retour redevient a payer');
END $$;
-- 11. Trois mois payes d'avance : la pause du premier decale l'avance entiere, au meme prix ; celle du deuxieme est refusee.
CREATE FUNCTION essai.c11() RETURNS void LANGUAGE plpgsql AS $$
DECLARE v text; p uuid;
BEGIN
  UPDATE public.app_config SET value=to_jsonb(3) WHERE key='paiement.mois_max';
  UPDATE public.app_config SET value='true' WHERE key='pause.demande_famille_ouverte';
  FOR i IN 1..2 LOOP PERFORM essai.payer((SELECT c FROM essai.ouvrir(i,essai.recap(i,essai.choix(i,1,3)),'cs_11'||i)),'cs_11'||i); END LOOP;
  v := (SELECT total_mineur::text FROM public.engagements_prepaiement WHERE profile_id=essai.eleve(1));
  PERFORM essai.pause(1,1);
  PERFORM essai.egal((SELECT to_char(mois_debut,'YYYY-MM')||' '||nb_mois||' '||total_mineur FROM public.engagements_prepaiement WHERE profile_id=essai.eleve(1)),
    to_char(essai.m(2),'YYYY-MM')||' 3 '||v,'avance entiere decalee');
  PERFORM essai.egal(essai.refus($q$SELECT essai.pause(2,2)$q$),'pause_avance_plusieurs_mois','pause au milieu de l''avance');
  PERFORM essai.egal((SELECT to_char(mois_debut,'YYYY-MM')||' '||nb_mois FROM public.engagements_prepaiement WHERE profile_id=essai.eleve(2)),to_char(essai.m(1),'YYYY-MM')||' 3','rien ne bouge');
  PERFORM essai.qui(essai.titulaire(2),'guardian',essai.foyer(2));
  PERFORM essai.egal(public.pause_demander(essai.eleve(2),essai.m(2))->>'statut','demandee','la demande de la famille va a la direction');
END $$;
-- 12. Retour en cours de mois : refuse a la creation et a la fin anticipee ; une pause qui finit dans le mois deja commence passe.
CREATE FUNCTION essai.c12() RETURNS void LANGUAGE plpgsql AS $$
DECLARE p uuid;
BEGIN
  PERFORM essai.dir();
  PERFORM essai.egal(essai.refus(format('SELECT public.pause_exception_accorder(%L,NULL,%L,%L)',essai.eleve(1),essai.m(1)+9,'essai')),'pause_fin_de_mois','fin au milieu d''un mois a venir');
  PERFORM essai.egal(essai.refus(format('SELECT public.pause_exception_accorder(%L,NULL,%L,%L)',essai.eleve(2),essai.fin(0),'essai')),'accepte','fin dans le mois commence');
  p := public.pause_exception_accorder(essai.eleve(1),NULL,essai.fin(1),'essai');
  PERFORM essai.egal(essai.refus(format('SELECT public.pause_exception_terminer(%L,%L)',p,essai.m(1)+9)),'pause_fin_de_mois','fin anticipee au milieu du mois a venir');
  PERFORM essai.egal((SELECT fin FROM public.pauses_eleve WHERE id=p),essai.fin(1),'la pause n''a pas bouge');
  PERFORM essai.emettre(1); PERFORM essai.egal(essai.fact(1,1),'aucune','mois entier en pause');
END $$;
-- 13. Une pause ancienne qui finit au milieu du mois : rien n'est emis pour elle, la direction est prevenue, les autres sont factures.
CREATE FUNCTION essai.c13() RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.pause_ancienne(1,essai.m(1),essai.m(1)+14);
  FOR i IN 1..3 LOOP PERFORM essai.emettre(1); END LOOP;
  PERFORM essai.egal(essai.fact(1,1)||' / '||essai.fact(2,1),'aucune / a_financer 5500','lui / les autres');
  PERFORM essai.egal((SELECT count(*) FROM private.notifications_echecs WHERE evenement='pause_fin_en_cours_de_mois'),1::bigint,'signalement, une fois par jour');
  PERFORM essai.vrai(EXISTS (SELECT 1 FROM private.sante_constats(clock_timestamp()) WHERE sujet='notifications'),'la surveillance le dit a la direction');
END $$;
-- 14. Accordee le mois commence : ce mois reste du, le mois suivant entier ne l'est pas ; la famille lit les deux.
CREATE FUNCTION essai.c14() RETURNS void LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM essai.dir(); PERFORM public.pause_exception_accorder(essai.eleve(5),NULL,essai.fin(1),'essai');
  PERFORM essai.emettre(0); PERFORM essai.emettre(1);
  PERFORM essai.egal(essai.fact(5,0)||' / '||essai.fact(5,1),'a_financer 5500 / aucune','mois commence / mois suivant');
  SELECT params INTO v FROM public.notifications WHERE evenement='pause_repondue' AND destinataire=essai.titulaire(5);
  PERFORM essai.vrai((v->>'mois_du')::boolean AND v->>'type'='exception','avis a la famille : '||coalesce(v::text,'aucun'));
END $$;
-- 15. Mois en pause en cours : rien a payer pour ce mois ; une dette d'avant reste due, visible, sans rappel ni coupure.
CREATE FUNCTION essai.c15() RETURNS void LANGUAGE plpgsql AS $$
DECLARE j date := private.fac_aujourdhui();
BEGIN
  PERFORM essai.dette(6,-1); PERFORM essai.pause_ancienne(6,essai.m(0),essai.fin(0)); PERFORM essai.pause_ancienne(7,essai.m(0),essai.fin(0));
  PERFORM essai.emettre(0);
  FOR i IN 0..9 LOOP PERFORM private.fac_traiter_relances(least(j+i,essai.fin(0))); END LOOP;
  PERFORM private.fac_couper(essai.eleve(6),'remboursement');
  PERFORM essai.egal(essai.relances(6),'relance','aucun rappel, aucune coupure');
  PERFORM essai.egal((private.rch_dette(essai.eleve(6))->>'totalMineur')||' '||(private.rch_dette(essai.eleve(7))->>'totalMineur'),'5499 0','ce qui est du');
  PERFORM essai.egal((essai.finance(6)->>'etat')||' '||(essai.finance(6)->'manque'->>'mineur'),'pause 5499','la famille lit la pause et la dette');
  PERFORM essai.egal(private.fac_etat_paiement(essai.eleve(6)),'a_payer','etat lu par la direction');
  PERFORM essai.egal(essai.offre(7),'1 mois ('||to_char(essai.m(1),'YYYY-MM')||') = 55.00 [avance]','le retour se paie');
END $$;
-- 16. Au retour : un nouvel avis, le delai du reglage, puis la coupure. Un acces deja suspendu le reste pendant la pause.
CREATE FUNCTION essai.c16() RETURNS void LANGUAGE plpgsql AS $$
DECLARE j date := private.fac_aujourdhui();
BEGIN
  PERFORM essai.dette(6,-2); PERFORM essai.pause_ancienne(6,essai.m(-1),essai.fin(-1));
  PERFORM private.fac_traiter_relances(j); PERFORM essai.egal(essai.relances(6),'relance,rappel','un avis au retour, pas de coupure');
  PERFORM essai.egal((SELECT count(*) FROM public.notifications WHERE evenement='paiement_relance' AND destinataire=essai.titulaire(6)),1::bigint,'un avis a la famille');
  PERFORM private.fac_traiter_relances(j+1); PERFORM private.fac_traiter_relances(j+2);
  PERFORM essai.egal(essai.relances(6),'relance,rappel','delai');
  PERFORM private.fac_traiter_relances(j+3); PERFORM essai.egal(essai.relances(6),'relance,rappel,suspension','coupure apres le delai');
  PERFORM essai.dette(7,-1); PERFORM private.fac_couper(essai.eleve(7),'essai'); PERFORM essai.pause_ancienne(7,essai.m(0),essai.fin(0));
  PERFORM private.fac_traiter_relances(j); PERFORM essai.vrai(private.fac_eleve_suspendu(essai.eleve(7)),'deja suspendu : reste suspendu');
END $$;
-- 17. Freres et soeurs : le cadet garde sa remise pendant la pause de l'aine, et l'aine reprend sa place.
CREATE FUNCTION essai.c17() RETURNS void LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  PERFORM essai.creer_eleve(1,2,'a_jour','ordinaire'); PERFORM essai.pause(1,1);
  PERFORM essai.emettre(1); PERFORM essai.emettre(2);
  v := essai.fact(1,2,2);
  PERFORM essai.egal(essai.fact(1,1)||' / '||essai.fact(1,1,2),'aucune / '||v,'aine en pause / cadet au meme prix');
  PERFORM essai.vrai(v <> 'a_financer 5500','le cadet a bien une remise : '||v); PERFORM essai.egal(essai.fact(1,2),'a_financer 5500','aine au retour');
END $$;
-- 18. Paie de l'enseignant, eleve absent : rien pour le mois en pause, une seule fois ensuite, par les trois chemins ; inchangee pour un mois du.
CREATE FUNCTION essai.c18() RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.regler(1,'cs_18a'); PERFORM essai.emettre(1); PERFORM essai.regler(2,'cs_18b');
  PERFORM essai.dir(); PERFORM public.enregistrer_paiement(essai.eleve(5),5500,'USD','essai',gen_random_uuid()); PERFORM essai.dir(); PERFORM public.enregistrer_paiement(essai.eleve(5),5500,'USD','essai',gen_random_uuid());
  PERFORM essai.egal(essai.fact(1,1)||essai.fact(2,1)||essai.fact(5,0)||essai.fact(5,1),'financee 5500financee 5500financee 5500financee 5500','montage');
  PERFORM essai.egal(essai.paie(1,1),'absent_moitie 500','mois paye, sans pause');
  PERFORM essai.pause(1,1); PERFORM essai.pause(2,1); PERFORM essai.pause(5,1);
  PERFORM essai.emettre(1); PERFORM essai.emettre(2); PERFORM essai.emettre(3);
  PERFORM essai.egal(essai.paie(1,1)||', '||essai.paie(2,1)||', '||essai.paie(5,1),'absent_rien 0, absent_rien 0, absent_rien 0','mois en pause');
  PERFORM essai.egal(essai.paie(1,2)||', '||essai.paie(2,2)||', '||essai.paie(5,2),'absent_moitie 500, absent_moitie 500, absent_moitie 500','mois suivant');
  PERFORM essai.egal(essai.paie(1,3)||', '||essai.paie(2,3)||', '||essai.paie(5,3),'absent_rien 0, absent_rien 0, absent_rien 0','jamais une seconde fois');
  PERFORM essai.egal(essai.paie(5,0),'absent_moitie 500','mois commence, reste du et paye');
END $$;
-- 19. Acces offert : la facture a zero du mois en pause s'annule aussi, sans aucune ecriture d'argent.
CREATE FUNCTION essai.c19() RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.emettre(1); PERFORM essai.egal(essai.fact(8,1),'financee 0','montage'); PERFORM essai.pause(8,1); PERFORM essai.emettre(1);
  PERFORM essai.egal(essai.fact(8,1),'aucune','mois en pause');
  PERFORM essai.vrai(NOT EXISTS (SELECT 1 FROM public.wallet_entries WHERE beneficiaire_id=essai.eleve(8)),'aucune ecriture');
END $$;
-- 20. « Demander le paiement maintenant » pendant la pause, sans dette : ni facture ni avis. Aucune fonction interne n'est ouverte.
CREATE FUNCTION essai.c20() RETURNS void LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM essai.pause_ancienne(7,essai.m(0),essai.fin(0)); PERFORM essai.dir(); v := public.demander_paiement_maintenant(essai.eleve(7));
  PERFORM essai.egal((v->>'facture_emise')||' '||(v->>'avertis'),'false 0','demande de paiement');
  PERFORM essai.vrai((SELECT count(*)>=13 AND bool_and(prosecdef OR proname='pause_motif') AND bool_and(proconfig @> ARRAY['search_path=""'])
      AND NOT bool_or(has_function_privilege('anon',oid,'EXECUTE') OR has_function_privilege('authenticated',oid,'EXECUTE') OR has_function_privilege('service_role',oid,'EXECUTE'))
    FROM pg_proc WHERE pronamespace='private'::regnamespace AND proname IN ('pause_mois','pause_mois_payable','pause_mois_sautes','pause_motif','pause_prix_tenu','pause_report',
      'pause_dette','pause_ni_coupure','pause_ni_retard','pause_signaler','pause_recaler','pause_avance_bloquee','pause_rappeler','pause_suivre')),'droits');
END $$;
-- 21. Deux mois de pause de suite, un par un : la meme somme passe au premier mois libre ; un mois paye n'est jamais perdu.
CREATE FUNCTION essai.c21() RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.regler(1,'cs_21a'); PERFORM essai.emettre(1); PERFORM essai.regler(2,'cs_21b');
  PERFORM essai.pause(1,1); PERFORM essai.pause(2,1); PERFORM essai.emettre(2); PERFORM essai.pause(1,2); PERFORM essai.pause(2,2);
  PERFORM essai.egal(essai.tout(1)||' '||essai.tout(2),'5500 5500','argent');
  PERFORM essai.egal(essai.offre(1)||' / '||essai.offre(2),'rien a payer / rien a payer','rien n''est redemande');
  FOR i IN 1..10 LOOP PERFORM essai.emettre(1); PERFORM essai.emettre(2); PERFORM essai.emettre(3); END LOOP;
  PERFORM essai.egal(essai.fact(1,2)||' / '||essai.fact(1,3),'aucune / financee 5500','avance'); PERFORM essai.egal(essai.fact(2,2)||' / '||essai.fact(2,3),'aucune / financee 5500','facture');
END $$;
-- 22. Pause d'exception ecourtee au dernier jour d'un mois : l'avance revient au premier mois libre.
CREATE FUNCTION essai.c22() RETURNS void LANGUAGE plpgsql AS $$
DECLARE p uuid;
BEGIN
  PERFORM essai.regler(1,'cs_22'); PERFORM essai.dir(); p := public.pause_exception_accorder(essai.eleve(1),NULL,essai.fin(2),'essai');
  PERFORM essai.vrai(essai.argent(1) LIKE '%engagements '||to_char(essai.m(3),'YYYY-MM')||' x1%','deux mois plus loin : '||essai.argent(1));
  PERFORM public.pause_exception_terminer(p,essai.fin(1));
  PERFORM essai.vrai(essai.argent(1) LIKE '%engagements '||to_char(essai.m(2),'YYYY-MM')||' x1%','retour avance : '||essai.argent(1));
  PERFORM essai.emettre(1); PERFORM essai.emettre(2); PERFORM essai.egal(essai.fact(1,1)||' / '||essai.fact(1,2),'aucune / financee 5500','factures');
END $$;
-- 23. Sans pause, rien ne change : offre, facture, relances, coupure.
CREATE FUNCTION essai.c23() RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.egal(essai.offre(1),'1 mois ('||to_char(essai.m(1),'YYYY-MM')||') = 55.00 [avance]','offre');
  PERFORM essai.dette(6,-1); PERFORM essai.emettre(1); PERFORM private.fac_traiter_relances(essai.m(1)-7); 
  PERFORM essai.egal(essai.fact(1,1)||' '||essai.relances(1),'a_financer 5500 relance','facture et rappel');
  PERFORM private.fac_traiter_relances(private.fac_aujourdhui()); PERFORM essai.vrai(private.fac_eleve_suspendu(essai.eleve(6)),'dette ancienne : coupure');
  PERFORM essai.egal(essai.finance(1)->>'pause',NULL::text,'aucune periode de pause');
END $$;

-- 24. Le releve de paie : un cours deja paye (fige) ne bouge pas quand la pause arrive ; un cours tenu pendant le mois en pause ne compte
--     que l'eleve present ; au retour, l'absent compte une fois. L'argent ecrit pour l'enseignant, en centimes, enfant, 60 minutes.
CREATE FUNCTION essai.cours(p_mois int, OUT s uuid, OUT du bigint) LANGUAGE plpgsql AS $$
DECLARE d timestamptz := essai.m(p_mois) + interval '9 days 9 hours';
BEGIN
  s := gen_random_uuid();
  INSERT INTO public.sessions(id,teacher_id,started_at,ended_at,status,groupe_id) VALUES (s,essai.prof(1,1),d,d+interval '1 hour','planned',essai.classe(1,1));
  INSERT INTO public.session_participants(session_id,profile_id,role) VALUES (s,essai.eleve(1,1),'student'),(s,essai.eleve(1,2),'student') ON CONFLICT DO NOTHING;
  INSERT INTO public.session_events(session_id,profile_id,event_type,server_ts,source)
  SELECT s,x.p,x.t::public.session_event_type,d+x.k*interval '1 hour','livekit_webhook'
    FROM (VALUES (essai.prof(1,1),'joined',0),(essai.eleve(1,2),'joined',0),(essai.eleve(1,2),'left',1),(essai.prof(1,1),'left',1)) x(p,t,k);
  UPDATE public.sessions SET status='preflight' WHERE id=s; UPDATE public.sessions SET status='in_progress' WHERE id=s;
  UPDATE public.sessions SET finance_started_at=started_at, finance_ended_at=ended_at, status='ended' WHERE id=s;
  du := essai.ecrit(s);
END $$;
CREATE FUNCTION essai.ecrit(p_s uuid) RETURNS bigint LANGUAGE sql AS $$ SELECT coalesce(sum(montant_minor),0)::bigint FROM public.tresorerie_mouvements
  WHERE source_type='prestation' AND source_id=p_s::text AND regle='remuneration_due' AND coffre='paie_a_decaisser' AND sens='entree' $$;
CREATE FUNCTION essai.c24() RETURNS void LANGUAGE plpgsql AS $$
DECLARE a record; b record; c record; k int;
BEGIN
  PERFORM essai.creer_eleve(1,2,'doit','ordinaire');
  UPDATE public.groupe_membres SET groupe_id=essai.classe(1,1) WHERE student_id=essai.eleve(1,2);
  -- Le mois en cours de l'eleve 1 : une vraie facture, payee ; le mois suivant paye d'avance.
  SET LOCAL session_replication_role = replica;
  UPDATE public.factures_mensuelles SET statut='annulee', annulee_le=now(), financee_le=NULL WHERE profile_id=essai.eleve(1);
  SET LOCAL session_replication_role = origin;
  PERFORM essai.emettre(0); PERFORM essai.dir();
  PERFORM public.enregistrer_paiement(essai.eleve(1),5500,'USD','essai',gen_random_uuid());
  PERFORM essai.regler(1,'cs_24');
  PERFORM essai.egal(essai.fact(1,0),'financee 5500','montage');
  SELECT * INTO a FROM essai.cours(0); PERFORM essai.egal(a.du,285::bigint,'cours deja paye : 190 present + 95 absent');
  PERFORM essai.pause(1,1); PERFORM essai.emettre(1);
  PERFORM private.pai_due_seance(a.s,private.pai_politique_au(essai.mois())); PERFORM essai.egal(essai.ecrit(a.s),285::bigint,'cours deja paye, relu apres la pause');
  SELECT * INTO b FROM essai.cours(1); PERFORM essai.egal(b.du,190::bigint,'mois en pause : le present seul');
  PERFORM essai.emettre(2); SELECT * INTO c FROM essai.cours(2); PERFORM essai.egal(c.du,285::bigint,'mois du retour : 190 + 95');
  PERFORM essai.egal((SELECT count(*) FROM public.tresorerie_mouvements WHERE source_id IN (a.s::text,b.s::text,c.s::text) AND regle='remuneration_due' AND sens='entree'),3::bigint,'une ecriture par cours');
END $$;

ALTER TABLE public.sessions DISABLE TRIGGER sessions_tresorerie_timestamps;
-- 25. Ce que la direction lit avant son geste : la regle est en service, et une demande dont le mois est commence le dit.
CREATE FUNCTION essai.lu(p int) RETURNS text LANGUAGE sql AS $$
  SELECT (x->>'mois_paye')||' '||(x->>'dette_avant') FROM jsonb_array_elements(public.pauses_a_traiter()->'a_traiter') x
   WHERE x->>'eleve_id' = essai.eleve(p)::text AND (x->>'debut')::date = essai.m(1) $$;
CREATE FUNCTION essai.demande(p int) RETURNS void LANGUAGE sql AS $$
  INSERT INTO public.pauses_eleve(student_id,type,debut,fin,statut,demandee_par,repondre_avant)
  VALUES (essai.eleve(p),'mois',essai.m(1),essai.fin(1),'demandee',essai.titulaire(p),current_date+1) $$;
CREATE FUNCTION essai.c25() RETURNS void LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  INSERT INTO public.pauses_eleve(student_id,type,debut,fin,statut,demandee_par,repondre_avant)
  VALUES (essai.eleve(1),'mois',essai.m(0),essai.fin(0),'demandee',essai.titulaire(1),current_date),
         (essai.eleve(1),'mois',essai.m(1),essai.fin(1),'demandee',essai.titulaire(1),current_date+1);
  PERFORM essai.dir(); v := public.pauses_a_traiter();
  PERFORM essai.egal(v->'regle'->>'mois_entier_non_paye','true','regle en service');
  PERFORM essai.egal((SELECT string_agg(x->>'mois_commence',' ' ORDER BY x->>'debut') FROM jsonb_array_elements(v->'a_traiter') x),'true false','mois commence, mois a venir');
  PERFORM essai.egal(essai.lu(1),'false false','rien de paye, aucune dette');
  PERFORM public.pause_decider((SELECT id FROM public.pauses_eleve WHERE student_id=essai.eleve(1) AND debut=essai.m(1)),true,NULL);
  PERFORM essai.egal((SELECT params->>'mois_du' FROM public.notifications WHERE evenement='pause_repondue' AND destinataire=essai.titulaire(1)),'false','la famille lit que ce mois ne se paie pas');
END $$;

-- 26. Elle lit aussi si le mois est deja paye (d'avance, puis avec sa facture), et s'il reste une dette d'avant ; une facture du
--     mois demande n'est pas une dette d'avant.
CREATE FUNCTION essai.c26() RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.demande(1); PERFORM essai.demande(6); PERFORM essai.demande(7);
  PERFORM essai.emettre(1); PERFORM essai.dette(6,-1); PERFORM essai.dir();
  PERFORM essai.egal(essai.lu(1),'false false','facture du mois demande, impayee');
  PERFORM essai.egal(essai.lu(6),'false true','dette d''avant');
  PERFORM essai.regler(1,'cs_26'); PERFORM essai.dir();
  PERFORM essai.egal(essai.lu(1),'true false','facture du mois payee');
  PERFORM essai.regler(7,'cs_26b'); PERFORM essai.dir();
  PERFORM essai.egal(essai.lu(7),'true false','paye');
END $$;
-- 27. Le mois paye d'avance, avant toute facture.
CREATE FUNCTION essai.c27() RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.demande(1); PERFORM essai.regler(1,'cs_27');
  PERFORM essai.vrai(essai.argent(1) LIKE '%engagements '||to_char(essai.m(1),'YYYY-MM')||' x1 55.00%','montage : '||essai.argent(1));
  PERFORM essai.dir(); PERFORM essai.egal(essai.lu(1),'true false','paye d''avance');
END $$;

DO $$
DECLARE i int; v text; v_rouges text := ''; n int := 0;
BEGIN
  -- 1, 2 a jour ; 3, 4 prix special ; 5 doit le mois en cours ; 6, 7 a jour ; 8 acces offert.
  FOR i IN 1..8 LOOP PERFORM essai.creer_foyer(i); END LOOP;
  PERFORM essai.creer_eleve(1,1,'a_jour','ordinaire'),essai.creer_eleve(2,1,'a_jour','ordinaire'),essai.creer_eleve(3,1,'a_jour','special_500'),
          essai.creer_eleve(4,1,'a_jour','special_500'),essai.creer_eleve(5,1,'doit','ordinaire');
  FOR i IN 6..7 LOOP
    PERFORM essai.creer_eleve(i,1,'attente_classe','ordinaire');
    INSERT INTO auth.users(id,email) VALUES (essai.prof(i,1),'p'||i||'@test.invalid');
    INSERT INTO public.profiles(id,immutable_id,role,first_name,last_name,account_status,gender,created_at) VALUES (essai.prof(i,1),'ES-ENS-'||i,'teacher','Prof','ES','provisional_active','female',now()-interval '300 days');
    UPDATE public.groupes SET teacher_id=essai.prof(i,1), etat='active' WHERE id=essai.classe(i,1);
    UPDATE public.groupe_membres SET joined_at=essai.m(-4) WHERE student_id=essai.eleve(i);
  END LOOP;
  PERFORM essai.creer_eleve(8,1,'a_jour','offert');
  FOR i IN 1..27 LOOP
    BEGIN
      EXECUTE 'SELECT essai.c'||lpad(i::text,2,'0')||'()';
      RAISE EXCEPTION 'cas_vert';
    EXCEPTION WHEN OTHERS THEN
      IF SQLERRM <> 'cas_vert' THEN v_rouges := v_rouges||E'\n  '||lpad(i::text,2,'0')||' '||SQLERRM; n := n+1; END IF;
    END;
  END LOOP;
  IF n > 0 THEN RAISE EXCEPTION 'ROUGE : % cas%', n, v_rouges; END IF;
END $$;
ROLLBACK;
\o
SELECT 'PAUSE ET PAIEMENT : 27 cas verts' AS bilan;
