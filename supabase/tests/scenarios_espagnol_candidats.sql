-- L'espagnol dans le formulaire des candidats (20261226350000). Rejoué après stub_auth.sql et toutes les migrations.
\set ON_ERROR_STOP on
BEGIN;
CREATE FUNCTION pg_temp.vrai(p boolean, m text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p IS NOT TRUE THEN RAISE EXCEPTION 'ESPAGNOL ROUGE : %', m; END IF;
  RAISE NOTICE 'OK %', m;
END $$;
CREATE TEMP TABLE q AS SELECT definition, version FROM private.questionnaire_courant('enseignant');
CREATE TEMP TABLE l AS SELECT o ->> 'code' AS code, o -> 'referentiel' AS cours, rang
  FROM q, jsonb_array_elements(private.questionnaire_langues(q.definition)) WITH ORDINALITY AS x(o, rang);

SELECT pg_temp.vrai((SELECT count(*) FROM l WHERE code = 'es') = 1 AND (SELECT cours FROM l WHERE code = 'es') = 'false'::jsonb,
  '1 l''espagnol est proposé, une fois, hors des langues de cours');
SELECT pg_temp.vrai((SELECT rang FROM l WHERE code = 'autre') = (SELECT max(rang) FROM l)
  AND (SELECT rang FROM l WHERE code = 'es') = (SELECT max(rang) - 1 FROM l), '2 juste avant « autre », qui reste en dernier');
SELECT pg_temp.vrai((SELECT bool_and(private.questionnaire_permis(q.definition, c, 'es', NULL)) AND count(*) = 2
    FROM q, jsonb_array_elements(q.definition -> 'champs') c WHERE c ->> 'liste' = 'langues'),
  '3 permis pour la langue maternelle et pour les langues d''explication');
SELECT pg_temp.vrai((SELECT version FROM q) = 'salle-examen-2' AND NOT EXISTS (SELECT 1 FROM public.langues_cours WHERE code = 'es'),
  '4 la version ne change pas (aucun dossier envoyé ne devient périmé), les langues de cours non plus');
SELECT pg_temp.vrai(private.questionnaire_langues('{}'::jsonb)::text NOT LIKE '%"es"%'
  AND (SELECT count(*) FROM jsonb_array_elements(private.questionnaire_langues('{"languesHorsReferentiel": ["es", "autre"]}'::jsonb)) o
        WHERE o ->> 'code' = 'es') = 1, '5 rien sans liste, jamais deux fois');
SELECT md5(pg_get_functiondef('private.questionnaire_langues(jsonb)'::regprocedure)) AS avant \gset
\ir ../migrations/20261226350000_espagnol_candidats.sql
SELECT pg_temp.vrai(md5(pg_get_functiondef('private.questionnaire_langues(jsonb)'::regprocedure)) = :'avant', '6 la migration se rejoue');

-- 7. Un dossier déjà envoyé ne devient pas périmé. Le corps d'avant est remis, le dossier est envoyé, puis la migration passe.
DO $avant$
DECLARE v_def text := pg_get_functiondef('private.questionnaire_langues(jsonb)'::regprocedure);
BEGIN
  EXECUTE regexp_replace(v_def, '    UNION ALL\n    -- L''espagnol.*?code = ''es''\)\n', '');
  PERFORM pg_temp.vrai(md5(pg_get_functiondef('private.questionnaire_langues(jsonb)'::regprocedure)) = '4933f414f4cbe140ba6631e998c872ed',
    '7a le corps d''avant est celui de la production');
END $avant$;
SET LOCAL session_replication_role = replica;
INSERT INTO auth.users (id, email) VALUES ('e5000000-0000-4000-8000-000000000001', 'espagnol-1@test.invalid');
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender)
VALUES ('e5000000-0000-4000-8000-000000000001', 'ESP-01', 'teacher', 'Candidat', 'Fixture', 'pending_kyc', 'male');
INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, etape, etat, issue, source)
VALUES ('e500cccc-0000-4000-8000-000000000001', 'enseignant', 'e5000000-0000-4000-8000-000000000001', 'male', 'Candidat Fixture',
        'prequalification', 'en_examen', 'en_cours', 'lien_public');
SET LOCAL session_replication_role = origin;
CREATE FUNCTION pg_temp.envoyer(p_langues jsonb) RETURNS void LANGUAGE sql AS $$
  INSERT INTO public.candidature_reponses (candidature_id, questionnaire_version, reponses, source, soumis_le, envoye_le)
  VALUES ('e500cccc-0000-4000-8000-000000000001', 'salle-examen-2',
    '{"langueMaternelle": "ar", "niveauMemorisationDeclare": "coran_entier", "niveauLectureTajwid": "tajwid_enseigne",
      "riwayat": ["hafs", "warsh"], "ijazaPresentable": "oui", "experienceDebutants": "oui",
      "disponibilitesDeclarees": [{"jour": 1, "debut": "20:00", "fin": "22:00"}], "fuseauIana": "Asia/Riyadh",
      "classesSouhaitees": "2", "debutPossible": "immediat", "publics": ["6_9", "adultes"], "paysResidence": "SA",
      "paysVersement": "SA", "compteBancaire": true}'::jsonb || jsonb_build_object('languesExplication', p_langues),
    'candidat', clock_timestamp(), clock_timestamp()) $$;
CREATE FUNCTION pg_temp.dossier() RETURNS text LANGUAGE sql AS $$
  SELECT private.candidature_questionnaire_envoye(c) FROM public.candidatures c WHERE c.id = 'e500cccc-0000-4000-8000-000000000001' $$;
SELECT pg_temp.envoyer('["francais", "poular"]');
SELECT pg_temp.vrai(pg_temp.dossier() = 'complet', '7b avant la migration, le dossier envoyé est complet');
\ir ../migrations/20261226350000_espagnol_candidats.sql
SELECT pg_temp.vrai(md5(pg_get_functiondef('private.questionnaire_langues(jsonb)'::regprocedure)) = :'avant', '7c la migration est passée');
SELECT pg_temp.vrai(pg_temp.dossier() = 'complet', '7d après la migration, le même dossier reste complet, jamais périmé');
SELECT pg_temp.envoyer('["francais", "es"]');
SELECT pg_temp.vrai(pg_temp.dossier() = 'complet', '7e un dossier envoyé avec l''espagnol est complet');
-- La preuve par le contraire : une nouvelle version du questionnaire l'aurait périmé.
INSERT INTO public.candidature_questionnaires (version, type_code, definition, courant)
SELECT 'essai-3', type_code, definition, false FROM public.candidature_questionnaires WHERE version = 'salle-examen-2';
UPDATE public.candidature_questionnaires SET courant = false WHERE version = 'salle-examen-2';
UPDATE public.candidature_questionnaires SET courant = true WHERE version = 'essai-3';
SELECT pg_temp.vrai(pg_temp.dossier() = 'perime', '7f une nouvelle version l''aurait rendu périmé');
ROLLBACK;
