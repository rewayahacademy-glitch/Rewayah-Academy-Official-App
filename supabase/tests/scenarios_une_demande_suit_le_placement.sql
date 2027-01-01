-- UNE DEMANDE SUIT LE PLACEMENT (directeur, 01/01/2027 ; 20261226402000) : un eleve place a la main ne lit plus une demande
-- perimee, sans avis de plus ; une vraie nouvelle demande reste ; la reprise est silencieuse.
\set ON_ERROR_STOP on
BEGIN;
\ir _paiement_fixtures.sql
CREATE FUNCTION pg_temp.vrai(p boolean, l text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF p IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', l; END IF; RAISE NOTICE 'OK %', l; END $$;
-- Ce que la famille et l'eleve lisent : etat de la demande, et si l'accueil la montre.
CREATE FUNCTION pg_temp.accueil(n int) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_f text; v_e text;
BEGIN
  PERFORM essai.qui(essai.titulaire(n), 'guardian', essai.foyer(n)); SET LOCAL ROLE authenticated;
  SELECT coalesce(string_agg(cas || CASE WHEN visible_accueil THEN ' montre' ELSE ' cache' END, ',' ORDER BY demande_id), 'rien') INTO v_f FROM public.suivi_attente_foyer(); RESET ROLE;
  PERFORM essai.qui(essai.eleve(n), 'student', essai.foyer(n)); SET LOCAL ROLE authenticated;
  SELECT coalesce(string_agg(cas || CASE WHEN visible_accueil THEN ' montre' ELSE ' cache' END, ',' ORDER BY demande_id), 'rien') INTO v_e FROM public.suivi_attente_foyer(); RESET ROLE;
  IF v_f <> v_e THEN RAISE EXCEPTION 'ROUGE : famille « % », eleve « % »', v_f, v_e; END IF;
  RETURN v_f;
END $$;
CREATE FUNCTION pg_temp.etat(n int) RETURNS text LANGUAGE sql AS $$
  SELECT coalesce(string_agg(etat || coalesce(' ' || right(groupe_id::text, 2), ''), ',' ORDER BY created_at), 'rien') FROM public.demandes_horaires_famille WHERE eleve_id = essai.eleve(n) $$;
CREATE FUNCTION pg_temp.avis(n int) RETURNS text LANGUAGE sql AS $$
  SELECT coalesce(string_agg(evenement, ',' ORDER BY evenement), 'rien') FROM public.notifications WHERE destinataire IN (essai.titulaire(n), essai.second(n), essai.eleve(n)) AND evenement NOT IN ('demande_recue') $$;
CREATE FUNCTION pg_temp.classe(n int, p_prof boolean, p_format text DEFAULT 'groupe', k int DEFAULT 1) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_prof THEN
    INSERT INTO auth.users(id,email) VALUES (essai.prof(n,k),'p'||n||'-'||k||'@test.invalid');
    INSERT INTO public.profiles(id,immutable_id,role,first_name,last_name,account_status,gender,created_at)
    VALUES (essai.prof(n,k),'DP-ENS-'||lpad(n::text,3,'0')||k,'teacher','Prof'||n,'ES','provisional_active','female',now()-interval '100 days');
  END IF;
  INSERT INTO public.groupes(id,teacher_id,type_public,seuil_max,libelle,weekday,hour_local,timezone_iana,etat,format)
  VALUES (essai.classe(n,k), CASE WHEN p_prof THEN essai.prof(n,k) END, 'enfant', CASE p_format WHEN 'individuel' THEN 1 ELSE 5 END, 'Classe '||n||'-'||k, 1+(n%5), 8+k, 'Europe/Paris',
          CASE WHEN p_prof THEN 'active' ELSE 'en_attente_enseignant' END, p_format);
END $$;
CREATE FUNCTION pg_temp.placer(n int, k int DEFAULT 1, p_le timestamptz DEFAULT now()) RETURNS void LANGUAGE sql AS $$
  INSERT INTO public.groupe_membres(groupe_id, student_id, joined_at) VALUES (essai.classe(n,k), essai.eleve(n), p_le) $$;

SELECT essai.creer_foyer(n) FROM generate_series(1, 9) n;
SELECT essai.creer_eleve(n, 1, 'demande', 'ordinaire') FROM generate_series(1, 9) n;
UPDATE public.demandes_horaires_famille SET created_at = now() - interval '30 days';
SELECT pg_temp.vrai(pg_temp.accueil(1) = 'chemin montre', 'avant : la demande se suit');

-- 1. Place a la main dans une classe qui a son enseignant.
SELECT pg_temp.classe(1, true); SELECT pg_temp.placer(1); SET CONSTRAINTS ALL IMMEDIATE; SET CONSTRAINTS ALL DEFERRED;
SELECT pg_temp.vrai(pg_temp.etat(1) = 'enseignant_affecte 01' AND pg_temp.accueil(1) = 'chemin cache', 'place : la demande est satisfaite, l''accueil ne la montre plus (' || pg_temp.etat(1) || ', ' || pg_temp.accueil(1) || ')');
SELECT pg_temp.vrai(pg_temp.avis(1) !~ 'tout_est_pret|classe_validee|demande_close', 'aucun avis de plus : ' || pg_temp.avis(1));
SELECT pg_temp.vrai(private.ge_demande_en_cours(essai.eleve(1)) IS NULL AND (SELECT etat_cy FROM private.cy_base() WHERE id IN (SELECT id FROM public.demandes_horaires_famille WHERE eleve_id = essai.eleve(1))) = 'placee', 'la direction : placee, plus a traiter');
SELECT private.suivi_attente_notifier_pret(essai.classe(1));
SELECT pg_temp.vrai(pg_temp.avis(1) !~ 'tout_est_pret', 'un autre eleve entre plus tard : toujours aucun avis en double');

-- 2. Place dans une classe sans enseignant : la demande avance d'une etape, et se suit ; l'enseignant arrive, elle disparait.
SELECT pg_temp.classe(2, false); SELECT pg_temp.placer(2); SET CONSTRAINTS ALL IMMEDIATE; SET CONSTRAINTS ALL DEFERRED;
SELECT pg_temp.vrai(pg_temp.etat(2) = 'classe_validee 02' AND pg_temp.accueil(2) = 'en_attente_enseignant montre', 'sans enseignant : classe confirmee, l''enseignant a venir (' || pg_temp.accueil(2) || ')');
INSERT INTO auth.users(id,email) VALUES (essai.prof(2),'p2@test.invalid');
INSERT INTO public.profiles(id,immutable_id,role,first_name,last_name,account_status,gender) VALUES (essai.prof(2),'DP-ENS-0021','teacher','Prof2','ES','provisional_active','female');
UPDATE public.groupes SET teacher_id = essai.prof(2), etat = 'active' WHERE id = essai.classe(2); SET CONSTRAINTS ALL IMMEDIATE; SET CONSTRAINTS ALL DEFERRED;
SELECT pg_temp.vrai(pg_temp.etat(2) = 'enseignant_affecte 02' AND pg_temp.accueil(2) = 'chemin cache', 'l''enseignant arrive : la demande se termine');

-- 3. Une demande faite APRES l'entree en classe reste ouverte et montree ; son ancienne demande etait close.
UPDATE public.demandes_horaires_famille SET etat = 'retiree', motif = 'retrait_famille' WHERE eleve_id = essai.eleve(3);
SELECT pg_temp.classe(3, true); SELECT pg_temp.placer(3, 1, now() - interval '5 days'); SET CONSTRAINTS ALL IMMEDIATE; SET CONSTRAINTS ALL DEFERRED;
INSERT INTO public.demandes_horaires_famille(id,eleve_id,type_public,langue_code,fuseau_iana,jours,heures_locales,source)
VALUES ('dd000000-0000-4000-8000-000000000003', essai.eleve(3),'enfant','francais','Europe/Paris',ARRAY[2]::smallint[],ARRAY[11]::smallint[],'personnalisee');
SELECT pg_temp.vrai(private.demandes_suivre_placement(essai.eleve(3), essai.classe(3)) = 0 AND pg_temp.etat(3) LIKE '%envoyee' AND pg_temp.accueil(3) LIKE '%chemin montre%', 'une vraie nouvelle demande reste visible : ' || pg_temp.accueil(3));

-- 4. Une demande de cours individuel n'est satisfaite que par un cours individuel.
UPDATE public.demandes_horaires_famille SET format = 'individuel', duree_minutes = 60, seances_semaine = 1, prix_mineur = 9000 WHERE eleve_id IN (essai.eleve(4), essai.eleve(5));
SELECT pg_temp.classe(4, true); SELECT pg_temp.placer(4); SET CONSTRAINTS ALL IMMEDIATE; SET CONSTRAINTS ALL DEFERRED;
SELECT pg_temp.vrai(pg_temp.etat(4) = 'envoyee' AND pg_temp.accueil(4) = 'chemin montre', 'cours individuel demande, place en groupe : la demande reste');

-- 5. Les deux files d'avant la vitrine se ferment aussi, sans avis.
UPDATE public.demandes_horaires_famille SET etat = 'retiree', motif = 'retrait_famille' WHERE eleve_id = essai.eleve(6);
INSERT INTO public.demandes_creneau_personnalise(eleve_id,type_public,langue_code,fuseau_iana,jours,heure_locale,created_at) VALUES (essai.eleve(6),'enfant','francais','Europe/Paris',ARRAY[1]::smallint[],10::smallint,now()-interval '9 days');
INSERT INTO public.matching_requests(kind,subject_profile_id,reason,requested_by,requester_role,created_at) VALUES ('horaire_insatisfait',essai.eleve(6),'essai',essai.titulaire(6),'guardian',now()-interval '9 days');
CREATE TEMP TABLE avant AS SELECT pg_temp.avis(6) AS a;
SELECT pg_temp.classe(6, true); SELECT pg_temp.placer(6); SET CONSTRAINTS ALL IMMEDIATE; SET CONSTRAINTS ALL DEFERRED;
SELECT pg_temp.vrai(private.ge_demande_en_cours(essai.eleve(6)) IS NULL AND pg_temp.avis(6) !~ 'demande_close.*demande_close', 'les deux files d''avant la vitrine se ferment : ' || pg_temp.avis(6));

-- 6. Une fusion ne satisfait rien ; un transfert voulu, oui.
SELECT pg_temp.classe(7, true); SELECT pg_temp.classe(7, true, 'groupe', 2);
UPDATE public.demandes_horaires_famille SET created_at = now() - interval '1 day' WHERE eleve_id = essai.eleve(7);
ALTER TABLE public.groupe_membres DISABLE TRIGGER demandes_suivre_entree; SELECT pg_temp.placer(7, 1, now() - interval '5 days'); SET CONSTRAINTS ALL IMMEDIATE; SET CONSTRAINTS ALL DEFERRED;
ALTER TABLE public.groupe_membres ENABLE TRIGGER demandes_suivre_entree;
SAVEPOINT fusion;
SELECT app_private.deplacer_membre_classe(essai.eleve(7), essai.classe(7), essai.classe(7,2), 'fusion de classes'); SET CONSTRAINTS ALL IMMEDIATE;
SELECT pg_temp.vrai(pg_temp.etat(7) = 'envoyee', 'une fusion ne satisfait pas la demande');
ROLLBACK TO fusion;
SELECT app_private.deplacer_membre_classe(essai.eleve(7), essai.classe(7), essai.classe(7,2), 'changement de classe'); SET CONSTRAINTS ALL IMMEDIATE; SET CONSTRAINTS ALL DEFERRED;
SELECT pg_temp.vrai(pg_temp.etat(7) = 'enseignant_affecte 07', 'un transfert la satisfait : ' || pg_temp.etat(7));

-- 7. La reprise : deja en classe avant la migration, la demande est reprise sans prevenir personne ; rejouer ne fait rien.
ALTER TABLE public.groupe_membres DISABLE TRIGGER demandes_suivre_entree;
SELECT pg_temp.classe(8, true); SELECT pg_temp.placer(8); SELECT pg_temp.classe(9, false); SELECT pg_temp.placer(9); SET CONSTRAINTS ALL IMMEDIATE; SET CONSTRAINTS ALL DEFERRED;
ALTER TABLE public.groupe_membres ENABLE TRIGGER demandes_suivre_entree;
CREATE TEMP TABLE photo AS SELECT (SELECT count(*) FROM public.notifications) AS n;
SELECT pg_temp.vrai(pg_temp.etat(8) = 'envoyee' AND pg_temp.etat(9) = 'envoyee', 'avant la reprise : deux demandes perimees');
\ir ../migrations/20261226402000_une_demande_suit_le_placement.sql
SELECT pg_temp.vrai(pg_temp.etat(8) = 'enseignant_affecte 08' AND pg_temp.etat(9) = 'classe_validee 09' AND (SELECT count(*) FROM private.demandes_suivies_au_placement WHERE reprise) = 2, 'deux reprises');
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications) = (SELECT n FROM photo), 'aucun avis envoye');
\ir ../migrations/20261226402000_une_demande_suit_le_placement.sql
SELECT pg_temp.vrai((SELECT count(*) FROM private.demandes_suivies_au_placement WHERE reprise) = 2 AND pg_temp.etat(4) = 'envoyee' AND pg_temp.etat(3) LIKE '%envoyee', 'rejouer ne change rien ; les vraies demandes restent');
ROLLBACK;
