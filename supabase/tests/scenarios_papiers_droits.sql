-- PAPIERS (02/01/2027), droits : pour chaque papier, la lecture serveur qui le nourrit refuse (ou ne rend rien a) un autre
-- parent, un autre enseignant et un candidat. Donnees fictives. Tout est annule a la fin.
\set ON_ERROR_STOP on
\o /dev/null
BEGIN;
CREATE FUNCTION pg_temp.u(s text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT md5('papiers-' || s)::uuid $$;
CREATE FUNCTION pg_temp.vrai(p boolean, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF p IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', p_label; END IF; END $$;
CREATE FUNCTION pg_temp.qui(p uuid) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', p::text, true);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated', 'app_metadata',
    (SELECT json_build_object('role', x.role, 'household_id', x.household_id) FROM public.profiles x WHERE x.id = p)
    )::text, true);
END $$;
CREATE FUNCTION pg_temp.refus(p_sql text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN EXECUTE p_sql; RETURN 'aucun'; EXCEPTION WHEN OTHERS THEN RETURN SQLSTATE; END $$;

-- Ce que rend une requete : le nombre de lignes non nulles, ou le code du refus.
CREATE FUNCTION pg_temp.lu(p_sql text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE n bigint;
BEGIN
  EXECUTE format('SELECT count(*) FROM (%s) q WHERE NOT (to_jsonb(q) = jsonb_build_object(''r'', NULL))', p_sql) INTO n;
  RETURN n::text;
-- P0002 : « ce paiement n'a pas de recu » pour qui n'en est pas le titulaire.
EXCEPTION WHEN insufficient_privilege OR no_data_found THEN RETURN 'refus';
END $$;

INSERT INTO auth.users (id, email) SELECT pg_temp.u(x), 'pd-' || x || '@test.invalid'
  FROM unnest(ARRAY['adm', 'mere', 'e1', 'prof', 'mere2', 'x1', 'prof2', 'cand']) x;
SELECT set_config('session_replication_role', 'replica', true);
INSERT INTO public.households (id, primary_guardian_id, timezone) VALUES
  (pg_temp.u('f'), pg_temp.u('mere'), 'Europe/Paris'), (pg_temp.u('f2'), pg_temp.u('mere2'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
  (pg_temp.u('adm'), 'PD-ADM-0001', 'admin', NULL, 'Direction', 'PD', 'active', 'male'),
  (pg_temp.u('mere'), 'PD-TUT-0001', 'guardian', pg_temp.u('f'), 'Amina', 'Exemple', 'active', 'female'),
  (pg_temp.u('e1'), 'PD-ELV-0001', 'student', pg_temp.u('f'), 'Nour', 'Exemple', 'active', 'female'),
  (pg_temp.u('prof'), 'PD-ENS-0001', 'teacher', NULL, 'Idris', 'Exemple', 'active', 'male'),
  (pg_temp.u('mere2'), 'PD-TUT-0002', 'guardian', pg_temp.u('f2'), 'Sara', 'Autre', 'active', 'female'),
  (pg_temp.u('x1'), 'PD-ELV-0002', 'student', pg_temp.u('f2'), 'Sami', 'Autre', 'active', 'male'),
  (pg_temp.u('prof2'), 'PD-ENS-0002', 'teacher', NULL, 'Omar', 'Autre', 'active', 'male'),
  (pg_temp.u('cand'), 'PD-CAN-0001', 'teacher', NULL, 'Ali', 'Candidat', 'pending_kyc', 'male');
INSERT INTO public.student_profiles (profile_id, student_type, interface_mode) VALUES
  (pg_temp.u('e1'), 'minor', 'child'), (pg_temp.u('x1'), 'minor', 'child');
INSERT INTO public.teacher_profiles (profile_id, languages, weekly_hours_cap, kyc_status, timezone_iana) VALUES
  (pg_temp.u('prof'), ARRAY['francais'], 10, 'approved', 'Europe/Paris'),
  (pg_temp.u('prof2'), ARRAY['francais'], 10, 'approved', 'Europe/Paris');
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
  (pg_temp.u('g'), pg_temp.u('prof'), 'enfant', 6, 'Classe Exemple', 1, 17, 'Europe/Paris');
INSERT INTO public.groupe_creneaux (groupe_id, weekday, hour_local, duree_minutes, minute_local) VALUES
  (pg_temp.u('g'), 1, 17, 60, 0);
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at) VALUES
  (pg_temp.u('g'), pg_temp.u('e1'), now() - interval '20 days');
INSERT INTO public.sessions (id, teacher_id, groupe_id, started_at, ended_at, status, room, session_type) VALUES
  (pg_temp.u('s'), pg_temp.u('prof'), pg_temp.u('g'), now() + interval '2 days', now() + interval '2 days 1 hour',
   'planned', 'pd-salle', 'standard');
INSERT INTO public.session_participants (session_id, profile_id, role) VALUES (pg_temp.u('s'), pg_temp.u('e1'), 'student');
INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, etape, issue, source) VALUES
  (pg_temp.u('c-prof'), 'enseignant', pg_temp.u('prof'), 'male', 'Idris Exemple', 'confirmee', 'en_cours', 'lien_public'),
  (pg_temp.u('c-cand'), 'enseignant', pg_temp.u('cand'), 'male', 'Ali Candidat', 'recue', 'en_cours', 'lien_public');
INSERT INTO public.wallets (id, household_id, currency) VALUES (pg_temp.u('w'), pg_temp.u('f'), 'USD');
INSERT INTO public.wallet_entries (id, wallet_id, amount_minor, currency, reference_type, created_at, confirme_par_prestataire_le, beneficiaire_id)
OVERRIDING SYSTEM VALUE VALUES (990101, pg_temp.u('w'), 5500, 'USD', 'credit', now() - interval '3 days', now() - interval '3 days', pg_temp.u('e1'));
INSERT INTO public.commandes_recharge (id, reference, recapitulatif_id, titulaire, household_id, cle, devise, total_mineur, etat,
  environnement, confirme_le, termine_le)
VALUES (pg_temp.u('cmd'), 'RCH-PD-1', pg_temp.u('recap'), pg_temp.u('mere'), pg_temp.u('f'), pg_temp.u('cle'), 'USD', 5500,
  'completed', 'live', now() - interval '3 days', now() - interval '3 days');
INSERT INTO public.commandes_recharge_allocations (commande_id, rang, profile_id, montant_mineur, entry_id, mois_debut, nb_mois)
VALUES (pg_temp.u('cmd'), 1, pg_temp.u('e1'), 5500, 990101, date_trunc('month', now())::date, 1);
SELECT set_config('session_replication_role', 'origin', true);

-- Les temoins : la famille, l'enseignant de la classe et la direction lisent bien (sinon les refus ne prouveraient rien).
SELECT pg_temp.qui(pg_temp.u('mere'));
SELECT pg_temp.vrai(pg_temp.lu(format('SELECT session_id AS r FROM public.mes_seances_v WHERE student_id = %L', pg_temp.u('e1'))) = '1',
  'temoin : la famille lit la seance de son enfant');
SELECT pg_temp.vrai(public.documents_personne(pg_temp.u('e1')) #>> '{certificat,classe}' = 'Classe Exemple', 'temoin : certificat');
SELECT pg_temp.vrai(pg_temp.lu('SELECT public.emettre_recu(990101) AS r') = '1', 'temoin : la famille a son recu');
SELECT pg_temp.qui(pg_temp.u('prof'));
SELECT pg_temp.vrai(pg_temp.lu(format('SELECT * FROM public.groupe_roster_enseignant(%L)', pg_temp.u('g'))) = '1',
  'temoin : l''enseignant lit sa classe');
SELECT pg_temp.qui(pg_temp.u('adm'));
SELECT pg_temp.vrai(public.fiche_eleve_direction(pg_temp.u('e1')) IS NOT NULL
  AND public.fiche_enseignant_direction(pg_temp.u('c-prof')) IS NOT NULL, 'temoin : la direction lit les deux fiches');

-- Les trois autres : rien.
DO $$
DECLARE
  qui text;
  t record;
  r text;
BEGIN
  FOREACH qui IN ARRAY ARRAY['mere2', 'prof2', 'cand'] LOOP
    PERFORM pg_temp.qui(pg_temp.u(qui));
    FOR t IN SELECT * FROM (VALUES
      ('seances du foyer', format('SELECT session_id AS r FROM public.mes_seances_v WHERE student_id = %L', pg_temp.u('e1'))),
      ('seances de l''enseignant', format('SELECT session_id AS r FROM public.mes_seances_enseignant_v WHERE groupe_id = %L', pg_temp.u('g'))),
      ('heures des interlocuteurs', format('SELECT public.horloge_interlocuteurs(%L) AS r', pg_temp.u('g'))),
      ('liste de la classe', format('SELECT * FROM public.groupe_roster_enseignant(%L)', pg_temp.u('g'))),
      ('fiche eleve', format('SELECT public.fiche_eleve_direction(%L) AS r', pg_temp.u('e1'))),
      ('dossier eleve', format('SELECT public.dossier_eleve(%L) AS r', pg_temp.u('e1'))),
      ('fiche enseignant', format('SELECT public.fiche_enseignant_direction(%L) AS r', pg_temp.u('c-prof'))),
      ('documents', format('SELECT public.documents_personne(%L) AS r', pg_temp.u('e1'))),
      ('certificat', format('SELECT public.emettre_certificat_inscription(%L) AS r', pg_temp.u('e1'))),
      ('recu', 'SELECT public.emettre_recu(990101) AS r'),
      ('numero WhatsApp', format('SELECT public.whatsapp_fiche_direction(NULL, %L) AS r', pg_temp.u('mere'))),
      ('compte rendu', format('SELECT public.compte_rendu_famille(%L, %L) AS r', pg_temp.u('s'), pg_temp.u('e1')))
    ) v(nom, q) LOOP
      r := pg_temp.lu(t.q);
      IF r NOT IN ('0', 'refus') THEN RAISE EXCEPTION 'ROUGE : % obtient « % » (%)', qui, t.nom, r; END IF;
    END LOOP;
  END LOOP;
  -- « Nos enseignants » est la page publique de l'ecole : les familles la lisent toutes, un candidat et un
  -- autre enseignant non.
  FOREACH qui IN ARRAY ARRAY['prof2', 'cand'] LOOP
    PERFORM pg_temp.qui(pg_temp.u(qui));
    IF pg_temp.lu(format('SELECT public.nos_enseignants_fiche(%L) AS r', pg_temp.u('prof'))) NOT IN ('0', 'refus') THEN
      RAISE EXCEPTION 'ROUGE : % lit la page de l''enseignant', qui;
    END IF;
  END LOOP;
  -- Les revenus sont ceux de la personne connectee, sans parametre d'enseignant : un parent n'en a pas.
  PERFORM pg_temp.qui(pg_temp.u('mere2'));
  IF pg_temp.lu('SELECT public.mes_revenus_enseignant(NULL) AS r') <> 'refus' THEN
    RAISE EXCEPTION 'ROUGE : un parent lit des revenus';
  END IF;
  RAISE NOTICE 'papiers_droits : OK';
END $$;
ROLLBACK;
