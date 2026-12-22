-- DOCUMENTS-ATTESTES (migration 20261222800000) : 1. droits ; 2. exemplaire d'un engagement signé, texte exact, code stable,
-- version sans texte refusée ; 3. certificat d'inscription : le tuteur et la direction, une classe obligatoire, le précédent
-- reste vrai ; 4. vérification publique, contenu minimal ; 5. reçu d'un paiement. Données fictives. Tout est annulé à la fin.
\o /dev/null
BEGIN;
CREATE FUNCTION pg_temp.u(s text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT md5('attestes-' || s)::uuid $$;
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

INSERT INTO auth.users (id, email) SELECT pg_temp.u(x), 'at-' || x || '@test.invalid' FROM unnest(ARRAY['adm', 'mere', 'e1', 'e2', 'prof', 'x1']) x;
SELECT set_config('session_replication_role', 'replica', true);
INSERT INTO public.households (id, primary_guardian_id, timezone) VALUES (pg_temp.u('f'), pg_temp.u('mere'), 'Europe/Paris'),
  (pg_temp.u('autre'), pg_temp.u('adm'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
  (pg_temp.u('adm'), 'AT-ADM-0001', 'admin', NULL, 'Direction', 'AT', 'active', 'male'),
  (pg_temp.u('mere'), 'AT-TUT-0001', 'guardian', pg_temp.u('f'), 'Amina', 'Exemple', 'active', 'female'),
  (pg_temp.u('e1'), 'AT-ELV-0001', 'student', pg_temp.u('f'), 'Nour', 'Exemple', 'active', 'female'),
  (pg_temp.u('e2'), 'AT-ELV-0002', 'student', pg_temp.u('f'), 'Bilal', 'Exemple', 'active', 'male'),
  (pg_temp.u('prof'), 'AT-ENS-0001', 'teacher', NULL, 'Idris', 'Exemple', 'active', 'male'),
  (pg_temp.u('x1'), 'AT-ELV-0003', 'student', pg_temp.u('autre'), 'Sami', 'Autre', 'active', 'male');
INSERT INTO public.student_profiles (profile_id, student_type, interface_mode) VALUES
  (pg_temp.u('e1'), 'minor', 'child'), (pg_temp.u('e2'), 'minor', 'child'), (pg_temp.u('x1'), 'minor', 'child');
INSERT INTO public.teacher_profiles (profile_id, languages, weekly_hours_cap, kyc_status, timezone_iana) VALUES
  (pg_temp.u('prof'), ARRAY['francais'], 10, 'approved', 'Europe/Paris');
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
  (pg_temp.u('g'), pg_temp.u('prof'), 'enfant', 6, 'Classe Exemple', 1, 17, 'Europe/Paris');
INSERT INTO public.groupe_creneaux (groupe_id, weekday, hour_local, duree_minutes, minute_local) VALUES
  (pg_temp.u('g'), 1, 17, 60, 0), (pg_temp.u('g'), 3, 17, 60, 0);
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at) VALUES (pg_temp.u('g'), pg_temp.u('e1'), now() - interval '20 days');
INSERT INTO public.contract_texts (contract_kind, version, locale, body, sha256, is_current) VALUES
  ('teacher_nda', 'at-essai', 'fr', E'Texte d''essai.\nDeuxième ligne.',
   encode(extensions.digest(convert_to(E'Texte d''essai.\nDeuxième ligne.', 'UTF8'), 'sha256'), 'hex'), false);
INSERT INTO public.contract_acceptances (profile_id, contract_kind, version, accepted_at, signer_name) VALUES
  (pg_temp.u('prof'), 'teacher_nda', 'at-essai', '2026-10-20 08:00:00+00', 'Idris Exemple'),
  (pg_temp.u('prof'), 'teacher_conduct_code', 'at-sans-texte', '2026-10-21 08:00:00+00', NULL),
  (pg_temp.u('prof'), 'teacher_conduct_code', '2026-10-19', '2026-10-19 08:00:00+00', NULL);
-- La famille est acceptée.
INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, etape, issue, source) VALUES
  (pg_temp.u('c'), 'famille', pg_temp.u('mere'), 'female', 'Amina Exemple', 'confirmee', 'en_cours', 'lien_public');
SELECT set_config('session_replication_role', 'origin', true);

-- 1. Droits.
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM unnest(ARRAY['public.documents_personne(uuid)',
  'public.emettre_engagement(uuid,text,text,text)', 'public.emettre_certificat_inscription(uuid,text)',
  'public.emettre_recu(bigint,text)', 'private.documents_commande_du_recu(bigint)',
  'private.documents_classe(uuid)', 'private.documents_atteste_json(public.documents_emis)']) f
  WHERE has_function_privilege('anon', f, 'EXECUTE')), '1. rien pour le visiteur');
SELECT pg_temp.qui(pg_temp.u('mere'));
SELECT pg_temp.vrai(pg_temp.refus(format('SELECT public.documents_personne(%L)', pg_temp.u('prof'))) = '42501'
  AND pg_temp.refus(format('SELECT public.emettre_engagement(%L, %L, %L)', pg_temp.u('prof'), 'teacher_nda', 'at-essai')) = '42501',
  '1. une famille ne lit ni n''imprime l''engagement d''un enseignant');
SELECT pg_temp.vrai(public.documents_personne(pg_temp.u('e1')) = '{"engagements": [], "certificat": {"classe": "Classe Exemple"}}'::jsonb
  AND public.documents_personne() -> 'certificat' = 'null'::jsonb,
  '1. le tuteur : le certificat de son enfant, aucun pour lui-même');
SELECT pg_temp.vrai(pg_temp.refus(format('SELECT public.emettre_certificat_inscription(%L)', pg_temp.u('x1'))) = '42501',
  '1. jamais le certificat d''un enfant d''une autre famille');
SELECT set_config('t.f', public.emettre_certificat_inscription(pg_temp.u('e1'), 'fr') ->> 'code', true);
SELECT pg_temp.qui(pg_temp.u('e1'));
SELECT pg_temp.vrai(pg_temp.refus(format('SELECT public.emettre_certificat_inscription(%L)', pg_temp.u('e1'))) = '42501',
  '1. un enfant ne crée pas son certificat');

-- 2. L'exemplaire signé, par la personne.
SELECT pg_temp.qui(pg_temp.u('prof'));
SELECT pg_temp.vrai(x -> 'certificat' = 'null'::jsonb AND jsonb_array_length(x -> 'engagements') = 3
  AND x #> '{engagements,1,langues}' = '["fr"]' AND x #> '{engagements,0,langues}' = '[]'
  AND x #> '{engagements,2,langues}' = '["ar", "en", "fr"]', '2. la liste dit ce qui s''imprime')
  FROM (SELECT public.documents_personne() AS x) r;
SELECT pg_temp.vrai((SELECT count(*) FROM public.documents_emis WHERE titulaire_id = pg_temp.u('prof')) = 0, '2. lire n''écrit rien');
SELECT set_config('t.e', public.emettre_engagement(pg_temp.u('prof'), 'teacher_nda', 'at-essai', 'fr')::text, true);
SELECT pg_temp.vrai(x ->> 'texte' = E'Texte d''essai.\nDeuxième ligne.' AND x #>> '{imprime,signataire}' = 'Idris Exemple'
  AND x #>> '{imprime,signe_le}' = '2026-10-20T08:00:00Z' AND x #>> '{imprime,fait}' = 'enseignant'
  AND x #>> '{imprime,empreinte_texte}' = encode(extensions.digest(convert_to(x ->> 'texte', 'UTF8'), 'sha256'), 'hex'),
  '2. texte exact, nom écrit, date et empreinte') FROM (SELECT current_setting('t.e')::jsonb AS x) r;
SELECT pg_temp.vrai(public.emettre_engagement(pg_temp.u('prof'), 'teacher_nda', 'at-essai', 'fr') ->> 'code'
  = current_setting('t.e')::jsonb ->> 'code', '2. le même exemplaire garde son code');
SELECT pg_temp.vrai(pg_temp.refus(format('SELECT public.emettre_engagement(%L, %L, %L)', pg_temp.u('prof'),
  'teacher_conduct_code', 'at-sans-texte')) = 'P0002'
  AND pg_temp.refus(format('SELECT public.emettre_engagement(%L, %L, %L, %L)', pg_temp.u('prof'), 'teacher_nda', 'at-essai',
  'ar')) = 'P0002', '2. sans le texte signé, aucun exemplaire');
SELECT pg_temp.vrai(x ->> 'texte' LIKE '%' || E'\n\n9. Si vous refusez ces règles%' AND x #> '{imprime,signataire}' = 'null'::jsonb
  AND x #>> '{imprime,version}' = '2026-10-19', '2. le code de conduite s''imprime, sans nom écrit')
  FROM (SELECT public.emettre_engagement(pg_temp.u('prof'), 'teacher_conduct_code', '2026-10-19', 'fr') AS x) r;
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM unnest(ARRAY['private.engagements_textes', 'private.documents_textes']) o,
  unnest(ARRAY['anon', 'authenticated', 'service_role']) r WHERE has_table_privilege(r, o, 'SELECT')),
  '2. le texte gardé ne se lit que par les documents');

-- 3. Le certificat.
SELECT pg_temp.qui(pg_temp.u('adm'));
SELECT pg_temp.vrai(public.documents_personne(pg_temp.u('e1')) #>> '{certificat,classe}' = 'Classe Exemple'
  AND public.documents_personne(pg_temp.u('e2')) -> 'certificat' = '{"classe": null}'::jsonb
  AND public.documents_personne(pg_temp.u('prof')) -> 'certificat' = 'null'::jsonb, '3. qui peut avoir un certificat');
SELECT pg_temp.vrai(pg_temp.refus(format('SELECT public.emettre_certificat_inscription(%L)', pg_temp.u('e2'))) = 'P0002',
  '3. sans classe, pas de certificat');
SELECT set_config('t.c', public.emettre_certificat_inscription(pg_temp.u('e1'), 'fr')::text, true);
SELECT pg_temp.vrai(x #>> '{imprime,classe}' = 'Classe Exemple' AND (x #>> '{imprime,seances_semaine}')::int = 2
  AND (x #>> '{imprime,minutes}')::int = 60 AND (x ->> 'expire_le')::timestamptz > now() + interval '80 days',
  '3. les faits du certificat') FROM (SELECT current_setting('t.c')::jsonb AS x) r;
SELECT pg_temp.vrai(public.emettre_certificat_inscription(pg_temp.u('e1'), 'fr') ->> 'code'
  = current_setting('t.c')::jsonb ->> 'code' AND current_setting('t.f') = current_setting('t.c')::jsonb ->> 'code',
  '3. deux touchers, ou la famille puis la direction : un seul certificat');
SELECT set_config('t.c2', public.emettre_certificat_inscription(pg_temp.u('e1'), 'ar') ->> 'code', true);

-- 4. La vérification publique.
SELECT pg_temp.vrai(public.verifier_document(current_setting('t.c')::jsonb ->> 'code') ->> 'etat' = 'authentique'
  AND public.verifier_document(current_setting('t.c2')) ->> 'etat' = 'authentique'
  AND public.verifier_document(current_setting('t.c2')) ->> 'type' = 'certificat_inscription'
  AND public.verifier_document(current_setting('t.e')::jsonb ->> 'code') ->> 'etat' = 'authentique', '4. le certificat français reste vrai après l''arabe');
SELECT pg_temp.vrai(NOT x ?| ARRAY['classe', 'nom', 'signataire', 'texte'] AND NOT x -> 'faits' ?| ARRAY['classe', 'nom', 'individuel']
  AND x -> 'faits' ?& ARRAY['membre_depuis', 'seances', 'minutes'], '4. le rythme, ni classe, ni nom entier')
  FROM (SELECT public.verifier_document(current_setting('t.c2')) AS x) r;
SELECT pg_temp.vrai(x -> 'faits' ->> 'empreinte_texte' = e -> 'imprime' ->> 'empreinte_texte'
  AND x -> 'faits' ->> 'sorte' = e -> 'imprime' ->> 'sorte' AND x -> 'faits' ->> 'version' = e -> 'imprime' ->> 'version'
  AND x -> 'faits' ->> 'signe_le' = left(e -> 'imprime' ->> 'signe_le', 10) AND NOT x -> 'faits' ? 'signataire',
  '4. l''engagement : les faits que porte le papier, sans le nom écrit à la signature')
  FROM (SELECT public.verifier_document(current_setting('t.e')::jsonb ->> 'code') AS x, current_setting('t.e')::jsonb AS e) r;

-- 5. Le reçu : un paiement entier, confirmé et réel ; ni le voisin, ni un essai, ni un paiement remboursé.
SELECT set_config('session_replication_role', 'replica', true);
INSERT INTO public.wallets (id, household_id, currency) VALUES (pg_temp.u('w'), pg_temp.u('f'), 'USD');
INSERT INTO public.wallet_entries (id, wallet_id, amount_minor, currency, reference_type, created_at, confirme_par_prestataire_le, beneficiaire_id)
OVERRIDING SYSTEM VALUE VALUES
  (990001, pg_temp.u('w'), 5500, 'USD', 'credit', '2026-12-20 10:00+00', '2026-12-20 10:01+00', pg_temp.u('e1')),
  (990002, pg_temp.u('w'), 5500, 'USD', 'credit', '2026-12-20 10:00+00', '2026-12-20 10:01+00', pg_temp.u('e2'));
INSERT INTO public.commandes_recharge (id, reference, recapitulatif_id, titulaire, household_id, cle, devise, total_mineur, etat, environnement, confirme_le, termine_le)
VALUES (pg_temp.u('cmd'), 'RCH-ESSAI-1', pg_temp.u('recap'), pg_temp.u('mere'), pg_temp.u('f'), pg_temp.u('cle'), 'USD', 11000, 'completed', 'live',
        '2026-12-20 10:01+00', '2026-12-20 10:02+00');
INSERT INTO public.commandes_recharge_allocations (commande_id, rang, profile_id, montant_mineur, entry_id, mois_debut, nb_mois) VALUES
  (pg_temp.u('cmd'), 1, pg_temp.u('e1'), 5500, 990001, '2027-01-01', 1), (pg_temp.u('cmd'), 2, pg_temp.u('e2'), 5500, 990002, '2027-01-01', 1);
SELECT set_config('session_replication_role', 'origin', true);
SELECT pg_temp.qui(pg_temp.u('mere'));
SELECT pg_temp.vrai((SELECT bool_and((x ->> 'justificatifDisponible')::boolean) AND count(*) = 2
  FROM jsonb_array_elements(public.paiements_foyer()) x), '5. la page Paiements annonce le reçu');
SELECT set_config('t.r', public.emettre_recu(990001, 'fr')::text, true);
SELECT pg_temp.vrai((x #>> '{imprime,total_mineur}')::int = 11000 AND jsonb_array_length(x #> '{imprime,lignes}') = 2
  AND x #>> '{imprime,reference}' = 'RCH-ESSAI-1' AND x #>> '{imprime,paye_le}' = '2026-12-20' AND x #>> '{imprime,prenom}' = 'Amina',
  '5. le paiement entier, tous ses élèves') FROM (SELECT current_setting('t.r')::jsonb AS x) r;
SELECT pg_temp.vrai(public.emettre_recu(990002, 'fr') ->> 'code' = current_setting('t.r')::jsonb ->> 'code',
  '5. une ligne ou l''autre : le même reçu');
SELECT pg_temp.vrai(public.verifier_document(current_setting('t.r')::jsonb ->> 'code') ->> 'etat' = 'authentique'
  AND public.verifier_document(current_setting('t.r')::jsonb ->> 'code') -> 'faits' =
      jsonb_build_object('total_mineur', 11000, 'devise', 'USD', 'paye_le', '2026-12-20', 'reference', 'RCH-ESSAI-1'),
  '5. vérifiable : le montant entier et sa date, jamais le détail par enfant');
SELECT pg_temp.vrai(pg_temp.refus('SELECT public.emettre_recu(990003)') = 'P0002', '5. un paiement inconnu');
SELECT pg_temp.qui(pg_temp.u('prof'));
SELECT pg_temp.vrai(pg_temp.refus('SELECT public.emettre_recu(990001)') = '42501', '5. jamais le reçu d''une autre personne');
SELECT set_config('session_replication_role', 'replica', true);
UPDATE public.commandes_recharge SET environnement = 'test' WHERE id = pg_temp.u('cmd');
SELECT set_config('session_replication_role', 'origin', true);
SELECT pg_temp.qui(pg_temp.u('mere'));
SELECT pg_temp.vrai(pg_temp.refus('SELECT public.emettre_recu(990001)') = 'P0002', '5. un paiement d''essai n''a pas de reçu');
\o
SELECT 'DOCUMENTS-ATTESTES : tout est vert' AS resultat;
ROLLBACK;
