-- NOS-ENSEIGNANTS : mesure de la page « Nos enseignants » (consigne 29, docs/orchestration/CONSIGNES-DIRECTEUR-EN-VIGUEUR.md :
-- pagination par curseur, index par filtre, EXPLAIN (ANALYZE, BUFFERS) et temps mesure dans la PR). Hors CI : a jouer a
-- la main sur une base jetable (stub_auth puis toutes les migrations). Transaction annulee : aucune donnee ne reste.
--
-- Jeu : 20 000 profils de familles (tuteurs), 3 000 enseignants actifs ou provisoires (genres, langues, fuseaux et
-- prenoms varies), 1 000 candidats en cours avec photo (candidature, reponses), 500 candidats retires. Puis :
--   1. EXPLAIN (ANALYZE, BUFFERS) de la requete de public.nos_enseignants (le plan reel, que la fonction SECURITY
--      DEFINER cache), pour la premiere page, les filtres et une page lointaine (curseur) ;
--   2. EXPLAIN ANALYZE des appels eux-memes, sous authenticated, comme un client (temps total).
begin;

set local session_replication_role = replica;

insert into auth.users (id, email)
select ('e5f00000-0000-0000-0000-' || pg_catalog.lpad(pg_catalog.to_hex(g), 12, '0'))::uuid,
       'mesure-ne-' || g || '@example.test'
  from pg_catalog.generate_series(1, 24500) g;

insert into public.households (id, timezone)
select ('e5f0ffff-0000-0000-0000-' || pg_catalog.lpad(pg_catalog.to_hex(g), 12, '0'))::uuid, 'Europe/Paris'
  from pg_catalog.generate_series(1, 20000) g;

-- 1 a 20000 : tuteurs ; 20001 a 23000 : enseignants ; 23001 a 24000 : candidats en cours ; 24001 a 24500 : retires.
insert into public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
select ('e5f00000-0000-0000-0000-' || pg_catalog.lpad(pg_catalog.to_hex(g), 12, '0'))::uuid,
       'MESNE' || pg_catalog.lpad(g::text, 8, '0'),
       (case when g <= 20000 then 'guardian' else 'teacher' end)::public.app_role,
       case when g <= 20000 then ('e5f0ffff-0000-0000-0000-' || pg_catalog.lpad(pg_catalog.to_hex(g), 12, '0'))::uuid end,
       (array['Aminata', 'Bilal', 'Chafik', 'Djeneba', 'Elhadj', 'Fatou', 'Hawa', 'Ibrahima', 'Khadija', 'Lamine',
              'Mariam', 'Nafissatou', 'Oumar', 'Ramatoulaye', 'Souleymane', 'Yacine'])[1 + g % 16] || ' ' || (g % 97),
       'Nom' || g,
       (case when g <= 20000 then 'active' when g <= 21500 then 'active' when g <= 23000 then 'provisional_active'
             else 'pending_kyc' end)::public.account_status,
       (case when g % 2 = 0 then 'male' else 'female' end)::public.gender
  from pg_catalog.generate_series(1, 24500) g;

insert into public.teacher_profiles (profile_id, languages, weekly_hours_cap, kyc_status, timezone_iana,
                                     photo_storage_key, mot_presentation)
select ('e5f00000-0000-0000-0000-' || pg_catalog.lpad(pg_catalog.to_hex(g), 12, '0'))::uuid,
       case when g <= 23000 then pg_catalog.string_to_array(
              (array['francais', 'francais,poular', 'ar', 'english,francais', 'man'])[1 + g % 5], ',')
            else array[]::text[] end,
       10, case when g <= 23000 then 'approved' else 'pending' end,
       case when g <= 23000 then (array['Europe/Paris', 'Africa/Dakar', 'Africa/Conakry', 'Africa/Casablanca',
                                        'America/Toronto', 'Europe/Brussels', 'Africa/Bamako'])[1 + g % 7]
            else 'Europe/Paris' end,
       case when g % 3 <> 0 or g > 23000 then
         ('e5f00000-0000-0000-0000-' || pg_catalog.lpad(pg_catalog.to_hex(g), 12, '0')) || '/photo.jpg' end,
       'Mot de presentation ' || g
  from pg_catalog.generate_series(20001, 24500) g;

insert into public.candidatures (id, type_code, profile_id, genre, nom_complet, etape, etat, issue, source,
                                 pays_residence, fuseau_iana)
select ('e5f0cccc-0000-0000-0000-' || pg_catalog.lpad(pg_catalog.to_hex(g), 12, '0'))::uuid, 'enseignant',
       ('e5f00000-0000-0000-0000-' || pg_catalog.lpad(pg_catalog.to_hex(g), 12, '0'))::uuid,
       (case when g % 2 = 0 then 'male' else 'female' end)::public.gender, 'Candidat Mesure',
       'verifications', 'en_examen', case when g <= 24000 then 'en_cours' else 'retiree' end, 'lien_public', 'SN',
       (array['Africa/Dakar', 'Europe/Paris', 'Africa/Conakry'])[1 + g % 3]
  from pg_catalog.generate_series(23001, 24500) g;

insert into public.candidature_reponses (candidature_id, questionnaire_version, reponses, source, soumis_le,
                                         brouillon, version)
select ('e5f0cccc-0000-0000-0000-' || pg_catalog.lpad(pg_catalog.to_hex(g), 12, '0'))::uuid, 'salle-examen-1',
       pg_catalog.jsonb_build_object('languesExplication',
         (array['["francais"]', '["english"]', '["ar", "francais"]'])[1 + g % 3]::jsonb,
         'niveauMemorisationDeclare', 'coran_entier', 'riwayat', '["hafs"]'::jsonb),
       'candidat', pg_catalog.now() - interval '1 day', false, 1
  from pg_catalog.generate_series(23001, 24500) g;

set local session_replication_role = origin;

analyze public.profiles;
analyze public.teacher_profiles;
analyze public.candidatures;
analyze public.candidature_reponses;

-- 1. Le plan de la requete de la fonction (copie mot pour mot de son corps), premiere page sans filtre.
\echo '=== 1a. premiere page, sans filtre'
explain (analyze, buffers, costs off, timing on)
SELECT v.id, v.prenom, v.initiale, v.genre, v.statut, v.rang, v.cle, v.langues, v.photo_cle,
       pg_catalog.row_number() OVER (ORDER BY v.rang, v.cle, v.id) AS n
  FROM private.nos_enseignants_v v
 ORDER BY v.rang, v.cle, v.id
 LIMIT 21;

\echo '=== 1b. genre + langue'
explain (analyze, buffers, costs off, timing on)
SELECT v.id, v.prenom, v.rang, v.cle
  FROM private.nos_enseignants_v v
 WHERE v.genre = 'female' AND v.langues @> ARRAY['poular']
 ORDER BY v.rang, v.cle, v.id
 LIMIT 21;

\echo '=== 1c. pays (fuseaux du Senegal)'
explain (analyze, buffers, costs off, timing on)
SELECT v.id, v.prenom, v.rang, v.cle
  FROM private.nos_enseignants_v v
 WHERE v.fuseau = ANY (ARRAY['Africa/Dakar'])
 ORDER BY v.rang, v.cle, v.id
 LIMIT 21;

\echo '=== 1d. page lointaine (curseur au milieu des candidats)'
explain (analyze, buffers, costs off, timing on)
SELECT v.id, v.prenom, v.rang, v.cle
  FROM private.nos_enseignants_v v
 WHERE (v.rang, v.cle, v.id) > (1::smallint, 'mariam 40', '00000000-0000-0000-0000-000000000000'::uuid)
 ORDER BY v.rang, v.cle, v.id
 LIMIT 21;

-- 2. Les appels, sous authenticated, comme un client (un tuteur du jeu).
select set_config('test.uid', 'e5f00000-0000-0000-0000-000000000001', true),
       set_config('test.jwt', '{"app_metadata": {"role": "guardian"}}', true);
set local role authenticated;

\echo '=== 2a. appel : premiere page'
explain (analyze, costs off, timing on) select public.nos_enseignants();
\echo '=== 2b. appel : genre + langue + pays'
explain (analyze, costs off, timing on)
  select public.nos_enseignants(p_genre => 'female', p_langue => 'francais', p_fuseaux => array['Africa/Dakar']);
\echo '=== 2c. appel : recherche dans le prenom'
explain (analyze, costs off, timing on) select public.nos_enseignants(p_recherche => 'ramatou');
\echo '=== 2d. appel : page suivante par curseur (curseur lu avant, hors mesure)'
select (public.nos_enseignants() -> 'suivant')::text as curseur \gset
explain (analyze, costs off, timing on)
  select public.nos_enseignants(p_apres => :'curseur'::jsonb);
\echo '=== 2e. appel : valeurs des filtres'
explain (analyze, costs off, timing on) select public.nos_enseignants_filtres();
\echo '=== 2f. appel : une fiche'
explain (analyze, costs off, timing on)
  select public.nos_enseignants_fiche(('e5f00000-0000-0000-0000-' || pg_catalog.lpad(pg_catalog.to_hex(23010), 12, '0'))::uuid);
\echo '=== 2g. photos de la page (20 personnes)'
explain (analyze, costs off, timing on)
  select * from public.photos_personnes(array(
    select ('e5f00000-0000-0000-0000-' || pg_catalog.lpad(pg_catalog.to_hex(g), 12, '0'))::uuid
      from pg_catalog.generate_series(20001, 20020) g));

reset role;
rollback;
