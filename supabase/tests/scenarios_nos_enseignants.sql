-- NOS-ENSEIGNANTS (lot DRAPEAUX-ENSEIGNANTS, PR 2, 03/12/2026) : la page « Nos enseignants ». Migration
-- 20261210207500. Joue sous `authenticated`, comme un client, dans une transaction annulee : aucune donnee ne reste.
--   1. droits : anon n'execute rien ; la vue et la porte privees ne sont lisibles par aucun client ; un enseignant,
--      un candidat et un compte desactive sont refuses ; un tuteur, un eleve (enfant compris) et la direction lisent ;
--   2. population : enseignants actifs (et provisoires) ; candidats en cours AVEC photo ; jamais un candidat retire,
--      sans photo ou confirme sans compte actif, un enseignant desactive ou supprime ;
--   3. contenu : prenom, initiale, genre, langues, photo (aucun statut : tous enseignants de l'academie, 04/12) ; jamais le nom complet, le courriel, le fuseau ni
--      le mot dans la liste ; la fiche ajoute fuseau, mot et parcours declare ;
--   4. filtres : genre, langue (celles des reponses pour un candidat), fuseaux du pays, prenom (jamais le nom) ;
--   5. curseur : pages de 1, sans doublon ni trou, dernier curseur nul ; parametres mal formes refuses ;
--   6. photo : un tuteur sans classe commune voit la photo d'une personne de la page, jamais celle d'un candidat
--      retire.
begin;

-- Les donnees de depart sans les declencheurs (l'activation d'un enseignant exige ses contrats signes, hors sujet ici) ;
-- ils sont rendus avant le premier appel.
set local session_replication_role = replica;

insert into auth.users (id, email) values
  ('e5e00000-0000-0000-0000-000000000001', 'ne-tuteur@example.test'),
  ('e5e00000-0000-0000-0000-000000000002', 'ne-enfant@example.test'),
  ('e5e00000-0000-0000-0000-000000000003', 'ne-direction@example.test'),
  ('e5e00000-0000-0000-0000-000000000011', 'ne-ens1@example.test'),
  ('e5e00000-0000-0000-0000-000000000012', 'ne-ens2@example.test'),
  ('e5e00000-0000-0000-0000-000000000013', 'ne-ens3@example.test'),
  ('e5e00000-0000-0000-0000-000000000014', 'ne-ens4@example.test'),
  ('e5e00000-0000-0000-0000-000000000021', 'ne-cand1@example.test'),
  ('e5e00000-0000-0000-0000-000000000022', 'ne-cand2@example.test'),
  ('e5e00000-0000-0000-0000-000000000023', 'ne-cand3@example.test'),
  ('e5e00000-0000-0000-0000-000000000024', 'ne-cand4@example.test');

insert into public.households (id, timezone) values
  ('e5e0ffff-0000-0000-0000-000000000001', 'Europe/Paris');

insert into public.profiles
  (id, immutable_id, role, household_id, first_name, last_name, account_status, gender, deleted_at)
values
  ('e5e00000-0000-0000-0000-000000000001', 'NETUTEUR00001', 'guardian',
   'e5e0ffff-0000-0000-0000-000000000001', 'Tuteur', 'Famille', 'active', 'male', null),
  ('e5e00000-0000-0000-0000-000000000002', 'NEELEVE000001', 'student',
   'e5e0ffff-0000-0000-0000-000000000001', 'Enfant', 'Famille', 'active', 'male', null),
  ('e5e00000-0000-0000-0000-000000000003', 'NEDIRECTION01', 'admin',
   null, 'Direction', 'Une', 'active', 'female', null),
  -- Enseignante active : Aminata Diallo, Dakar, photo, mot.
  ('e5e00000-0000-0000-0000-000000000011', 'NEENSEIGN0001', 'teacher',
   null, 'Aminata', 'Diallo', 'active', 'female', null),
  -- Enseignant provisoire : Bilal Ndiaye, Paris, sans photo.
  ('e5e00000-0000-0000-0000-000000000012', 'NEENSEIGN0002', 'teacher',
   null, 'Bilal', 'Ndiaye', 'provisional_active', 'male', null),
  -- Enseignant desactive, puis enseignant supprime : jamais montres.
  ('e5e00000-0000-0000-0000-000000000013', 'NEENSEIGN0003', 'teacher',
   null, 'Desactive', 'Compte', 'disabled', 'male', null),
  ('e5e00000-0000-0000-0000-000000000014', 'NEENSEIGN0004', 'teacher',
   null, 'Supprime', 'Compte', 'active', 'male', pg_catalog.now()),
  -- Candidat en cours avec photo : Chafik Sow (langues dans ses reponses).
  ('e5e00000-0000-0000-0000-000000000021', 'NECANDIDAT001', 'teacher',
   null, 'Chafik', 'Sow', 'pending_kyc', 'male', null),
  -- Candidat retire (avec photo), candidat sans photo, candidat confirme sans compte actif : jamais montres.
  ('e5e00000-0000-0000-0000-000000000022', 'NECANDIDAT002', 'teacher',
   null, 'Retire', 'Candidat', 'pending_kyc', 'male', null),
  ('e5e00000-0000-0000-0000-000000000023', 'NECANDIDAT003', 'teacher',
   null, 'Sansphoto', 'Candidat', 'pending_kyc', 'female', null),
  ('e5e00000-0000-0000-0000-000000000024', 'NECANDIDAT004', 'teacher',
   null, 'Confirme', 'Candidat', 'pending_kyc', 'female', null);

insert into public.student_profiles (profile_id, student_type, interface_mode) values
  ('e5e00000-0000-0000-0000-000000000002', 'minor', 'child');

insert into public.teacher_profiles
  (profile_id, languages, weekly_hours_cap, kyc_status, timezone_iana, photo_storage_key, mot_presentation)
values
  ('e5e00000-0000-0000-0000-000000000011', array['francais', 'poular'], 10, 'approved', 'Africa/Dakar',
   'e5e00000-0000-0000-0000-000000000011/photo.jpg', 'J''enseigne la lecture depuis dix ans.'),
  ('e5e00000-0000-0000-0000-000000000012', array['ar'], 10, 'approved', 'Europe/Paris', null, null),
  ('e5e00000-0000-0000-0000-000000000013', array['francais'], 10, 'approved', 'Europe/Paris',
   'e5e00000-0000-0000-0000-000000000013/photo.jpg', null),
  ('e5e00000-0000-0000-0000-000000000014', array['francais'], 10, 'approved', 'Europe/Paris',
   'e5e00000-0000-0000-0000-000000000014/photo.jpg', null),
  ('e5e00000-0000-0000-0000-000000000021', array[]::text[], 40, 'pending', 'Europe/Paris',
   'e5e00000-0000-0000-0000-000000000021/photo.jpg', null),
  ('e5e00000-0000-0000-0000-000000000022', array[]::text[], 40, 'pending', 'Europe/Paris',
   'e5e00000-0000-0000-0000-000000000022/photo.jpg', null),
  ('e5e00000-0000-0000-0000-000000000023', array[]::text[], 40, 'pending', 'Europe/Paris', null, null),
  ('e5e00000-0000-0000-0000-000000000024', array[]::text[], 40, 'pending', 'Europe/Paris',
   'e5e00000-0000-0000-0000-000000000024/photo.jpg', null);

insert into public.candidatures
  (id, type_code, profile_id, genre, nom_complet, etape, etat, issue, source, pays_residence, fuseau_iana)
values
  ('e5e0cccc-0000-0000-0000-000000000021', 'enseignant', 'e5e00000-0000-0000-0000-000000000021', 'male',
   'Chafik Sow', 'verifications', 'entretien_a_planifier', 'en_cours', 'lien_public', 'MA', 'Africa/Casablanca'),
  ('e5e0cccc-0000-0000-0000-000000000022', 'enseignant', 'e5e00000-0000-0000-0000-000000000022', 'male',
   'Retire Candidat', 'prequalification', 'en_examen', 'retiree', 'lien_public', 'FR', 'Europe/Paris'),
  ('e5e0cccc-0000-0000-0000-000000000023', 'enseignant', 'e5e00000-0000-0000-0000-000000000023', 'female',
   'Sansphoto Candidat', 'prequalification', 'en_examen', 'en_cours', 'lien_public', 'FR', 'Europe/Paris'),
  ('e5e0cccc-0000-0000-0000-000000000024', 'enseignant', 'e5e00000-0000-0000-0000-000000000024', 'female',
   'Confirme Candidat', 'confirmee', null, 'en_cours', 'lien_public', 'FR', 'Europe/Paris');

insert into public.candidature_reponses
  (candidature_id, questionnaire_version, reponses, source, soumis_le, brouillon, version)
values
  ('e5e0cccc-0000-0000-0000-000000000021', 'salle-examen-1',
   '{"languesExplication": ["francais", "english"], "niveauMemorisationDeclare": "de_10_a_29_juz",
     "niveauLectureTajwid": "tajwid_enseigne", "riwayat": ["hafs", "warsh"], "ijazaPresentable": "pret_test",
     "paysVersement": "MA", "compteBancaire": true}'::jsonb,
   'candidat', pg_catalog.now() - interval '2 days', false, 1);

set local session_replication_role = origin;

create function pg_temp.etre(p_id uuid, p_role text) returns void language sql
security definer as $$
  select set_config('test.uid', p_id::text, true),
         set_config('test.jwt', pg_catalog.json_build_object('app_metadata',
           pg_catalog.json_build_object('role', p_role, 'household_id',
             (select household_id from public.profiles where id = p_id)))::text, true);
$$;

create function pg_temp.verifier(p_ok boolean, p_message text) returns void language plpgsql as $$
begin
  if p_ok is distinct from true then
    raise exception 'NOS-ENSEIGNANTS : %', p_message;
  end if;
end;
$$;

-- Les prenoms d'une page, dans l'ordre, separes par une virgule.
create function pg_temp.prenoms(p jsonb) returns text language sql as $$
  select coalesce(pg_catalog.string_agg(l ->> 'prenom', ',' order by n), '')
    from pg_catalog.jsonb_array_elements(p -> 'lignes') with ordinality as t(l, n);
$$;

-- Le code SQLSTATE d'un appel, ou 'ok'.
create function pg_temp.etat_appel(p_sql text) returns text language plpgsql as $$
begin
  execute p_sql;
  return 'ok';
exception when others then
  return sqlstate;
end;
$$;

grant execute on function pg_temp.etre(uuid, text) to authenticated;
grant execute on function pg_temp.verifier(boolean, text) to authenticated;
grant execute on function pg_temp.prenoms(jsonb) to authenticated;
grant execute on function pg_temp.etat_appel(text) to authenticated;

-- 1. Droits des roles de l'API.
do $$
begin
  perform pg_temp.verifier(not pg_catalog.has_function_privilege('anon',
    'public.nos_enseignants(text,text,text[],text,jsonb,integer)', 'EXECUTE'), 'anon execute nos_enseignants');
  perform pg_temp.verifier(not pg_catalog.has_function_privilege('anon', 'public.nos_enseignants_filtres()', 'EXECUTE'),
    'anon execute nos_enseignants_filtres');
  perform pg_temp.verifier(not pg_catalog.has_function_privilege('anon', 'public.nos_enseignants_fiche(uuid)', 'EXECUTE'),
    'anon execute nos_enseignants_fiche');
  perform pg_temp.verifier(not pg_catalog.has_table_privilege('authenticated', 'private.nos_enseignants_v', 'SELECT'),
    'authenticated lit la vue privee');
  perform pg_temp.verifier(not pg_catalog.has_function_privilege('authenticated', 'private.nos_enseignants_lecteur()',
    'EXECUTE'), 'authenticated execute la porte privee');
end $$;

set local role authenticated;

-- 2 et 3. Le tuteur lit la page entiere : enseignants d'abord (prenom), puis le candidat.
select pg_temp.etre('e5e00000-0000-0000-0000-000000000001', 'guardian');
do $$
declare
  v jsonb := public.nos_enseignants();
  l jsonb;
begin
  perform pg_temp.verifier(pg_temp.prenoms(v) = 'Aminata,Bilal,Chafik', 'population et ordre : ' || pg_temp.prenoms(v));
  perform pg_temp.verifier(v -> 'suivant' = 'null'::jsonb, 'une seule page : curseur nul');
  l := v -> 'lignes' -> 0;
  perform pg_temp.verifier(l ->> 'initiale' = 'D' and l ->> 'genre' = 'female',
    'ligne d''Aminata : initiale, genre');
  perform pg_temp.verifier(l -> 'photo' ->> 'seau' = 'photos_enseignants'
    and l -> 'photo' ->> 'cle' = 'e5e00000-0000-0000-0000-000000000011/photo.jpg', 'photo d''Aminata');
  perform pg_temp.verifier(l -> 'langues' = '["francais", "poular"]'::jsonb, 'langues d''Aminata');
  perform pg_temp.verifier(
    (select pg_catalog.array_agg(k order by k) from pg_catalog.jsonb_object_keys(l) k)
      = array['fuseau', 'genre', 'id', 'initiale', 'langues', 'photo', 'prenom'],
    'la ligne ne porte que ses sept champs (le fuseau, 12/12 : le drapeau de la liste ; jamais nom, courriel, mot, ni statut)');
  perform pg_temp.verifier(l ->> 'fuseau' = 'Africa/Dakar', 'fuseau d''Aminata dans la liste');
  perform pg_temp.verifier(v::text not like '%Diallo%' and v::text not like '%example.test%',
    'aucun nom de famille ni courriel dans la liste');
  perform pg_temp.verifier((v -> 'lignes' -> 1 -> 'photo') = 'null'::jsonb, 'Bilal sans photo : photo nulle');
  perform pg_temp.verifier(v::text not like '%candidat%' and v::text not like '%statut%',
    'aucune ligne ne dit candidat ni statut (directeur, 04/12)');
  perform pg_temp.verifier(v -> 'lignes' -> 2 -> 'langues' = '["francais", "english"]'::jsonb,
    'candidat : les langues de ses reponses');
end $$;

-- 4. Filtres.
do $$
begin
  perform pg_temp.verifier(pg_temp.prenoms(public.nos_enseignants(p_genre => 'female')) = 'Aminata', 'genre female');
  perform pg_temp.verifier(pg_temp.prenoms(public.nos_enseignants(p_genre => 'male')) = 'Bilal,Chafik', 'genre male');
  perform pg_temp.verifier(pg_temp.prenoms(public.nos_enseignants(p_langue => 'francais')) = 'Aminata,Chafik',
    'langue francais (le candidat par ses reponses)');
  perform pg_temp.verifier(pg_temp.prenoms(public.nos_enseignants(p_langue => 'ar')) = 'Bilal', 'langue ar');
  perform pg_temp.verifier(pg_temp.prenoms(public.nos_enseignants(p_langue => 'pt')) = '', 'langue sans personne');
  perform pg_temp.verifier(pg_temp.prenoms(public.nos_enseignants(p_fuseaux => array['Africa/Dakar'])) = 'Aminata',
    'pays par ses fuseaux (Senegal)');
  perform pg_temp.verifier(
    pg_temp.prenoms(public.nos_enseignants(p_fuseaux => array['Africa/Casablanca', 'Africa/El_Aaiun'])) = 'Chafik',
    'pays du candidat : le fuseau de sa candidature');
  perform pg_temp.verifier(pg_temp.prenoms(public.nos_enseignants(p_recherche => 'ami')) = 'Aminata',
    'recherche dans le prenom');
  perform pg_temp.verifier(pg_temp.prenoms(public.nos_enseignants(p_recherche => 'BIL')) = 'Bilal',
    'recherche sans casse');
  perform pg_temp.verifier(pg_temp.prenoms(public.nos_enseignants(p_recherche => 'Diallo')) = '',
    'le nom de famille n''est jamais cherche');
  perform pg_temp.verifier(
    pg_temp.prenoms(public.nos_enseignants(p_genre => 'male', p_langue => 'francais')) = 'Chafik', 'filtres cumules');
end $$;

-- 5. Curseur : pages de 1.
do $$
declare
  p1 jsonb := public.nos_enseignants(p_limite => 1);
  p2 jsonb;
  p3 jsonb;
begin
  p2 := public.nos_enseignants(p_apres => p1 -> 'suivant', p_limite => 1);
  p3 := public.nos_enseignants(p_apres => p2 -> 'suivant', p_limite => 1);
  perform pg_temp.verifier(pg_temp.prenoms(p1) || '|' || pg_temp.prenoms(p2) || '|' || pg_temp.prenoms(p3)
    = 'Aminata|Bilal|Chafik', 'trois pages sans doublon ni trou');
  perform pg_temp.verifier(p1 -> 'suivant' <> 'null'::jsonb and p2 -> 'suivant' <> 'null'::jsonb,
    'curseurs intermediaires');
  perform pg_temp.verifier(p3 -> 'suivant' = 'null'::jsonb, 'derniere page : curseur nul');
  perform pg_temp.verifier((p1 ->> 'total')::integer = 3 and (p3 ->> 'total')::integer = 3,
    'le total ne depend pas du curseur');
  perform pg_temp.verifier((p1 ->> 'taille')::integer = 1, 'la taille appliquee est rendue');
  perform pg_temp.verifier((public.nos_enseignants(p_genre => 'male') ->> 'total')::integer = 2,
    'le total suit les filtres');
  perform pg_temp.verifier((public.nos_enseignants(p_limite => 500) ->> 'taille')::integer = 50,
    'la taille rendue est la taille bornee');
  perform pg_temp.verifier(pg_temp.etat_appel($q$select public.nos_enseignants(p_apres => '{"r": "x"}'::jsonb)$q$)
    = '22023', 'curseur mal forme refuse');
  perform pg_temp.verifier(pg_temp.etat_appel($q$select public.nos_enseignants(p_genre => 'autre')$q$) = '22023',
    'genre inconnu refuse');
  perform pg_temp.verifier(pg_temp.etat_appel($q$select public.nos_enseignants(p_fuseaux => array[]::text[])$q$)
    = '22023', 'liste de fuseaux vide refusee');
  perform pg_temp.verifier(
    pg_catalog.jsonb_array_length(public.nos_enseignants(p_limite => 500) -> 'lignes') = 3, 'limite bornee a 50');
end $$;

-- 3. La fiche.
do $$
declare
  f jsonb := public.nos_enseignants_fiche('e5e00000-0000-0000-0000-000000000021');
begin
  perform pg_temp.verifier(f ->> 'fuseau' = 'Africa/Casablanca', 'fiche du candidat : fuseau de sa candidature, pas le Paris par defaut de sa fiche');
  perform pg_temp.verifier(f -> 'parcours' ->> 'memorisation' = 'de_10_a_29_juz'
    and f -> 'parcours' ->> 'lecture' = 'tajwid_enseigne'
    and f -> 'parcours' -> 'riwayat' = '["hafs", "warsh"]'::jsonb
    and f -> 'parcours' ->> 'ijaza' = 'pret_test', 'parcours coranique declare');
  perform pg_temp.verifier(f::text not like '%paysVersement%' and f::text not like '%compteBancaire%'
    and f::text not like '%Sow%', 'la fiche ne porte ni versement ni nom de famille');
  perform pg_temp.verifier(
    public.nos_enseignants_fiche('e5e00000-0000-0000-0000-000000000011') ->> 'mot'
      = 'J''enseigne la lecture depuis dix ans.', 'mot de presentation de l''enseignante');
  perform pg_temp.verifier(
    public.nos_enseignants_fiche('e5e00000-0000-0000-0000-000000000011') ->> 'fuseau' = 'Africa/Dakar',
    'fuseau de l''enseignante');
  perform pg_temp.verifier(public.nos_enseignants_fiche('e5e00000-0000-0000-0000-000000000022') is null,
    'candidat retire : aucune fiche');
  perform pg_temp.verifier(public.nos_enseignants_fiche('e5e00000-0000-0000-0000-000000000023') is null,
    'candidat sans photo : aucune fiche');
  perform pg_temp.verifier(public.nos_enseignants_fiche('e5e00000-0000-0000-0000-000000000024') is null,
    'candidature confirmee sans compte actif : aucune fiche');
  perform pg_temp.verifier(public.nos_enseignants_fiche('e5e00000-0000-0000-0000-000000000013') is null,
    'enseignant desactive : aucune fiche');
  perform pg_temp.verifier(public.nos_enseignants_fiche('e5e00000-0000-0000-0000-000000000014') is null,
    'enseignant supprime : aucune fiche');
end $$;

-- Les valeurs des filtres.
do $$
declare
  f jsonb := public.nos_enseignants_filtres();
begin
  perform pg_temp.verifier((f ->> 'total')::integer = 3, 'total des filtres');
  perform pg_temp.verifier(f -> 'genres' @> '["female", "male"]'::jsonb, 'genres');
  perform pg_temp.verifier(f -> 'fuseaux' @> '["Africa/Dakar", "Europe/Paris", "Africa/Casablanca"]'::jsonb
    and pg_catalog.jsonb_array_length(f -> 'fuseaux') = 3, 'fuseaux presents, sans ceux des exclus');
  perform pg_temp.verifier(f -> 'langues' @> '["francais", "poular", "ar", "english"]'::jsonb
    and pg_catalog.jsonb_array_length(f -> 'langues') = 4, 'langues presentes');
end $$;

-- 6. Photos : le tuteur n'a aucune classe avec ces personnes.
do $$
begin
  perform pg_temp.verifier(
    (select pg_catalog.count(*) from public.photos_personnes(array[
       'e5e00000-0000-0000-0000-000000000011', 'e5e00000-0000-0000-0000-000000000021',
       'e5e00000-0000-0000-0000-000000000022', 'e5e00000-0000-0000-0000-000000000013']::uuid[])) = 2,
    'photos : enseignante et candidat en cours seulement');
  perform pg_temp.verifier(public.photo_visible('e5e00000-0000-0000-0000-000000000011'),
    'seau : la photo de l''enseignante');
  perform pg_temp.verifier(not public.photo_visible('e5e00000-0000-0000-0000-000000000022'),
    'seau : jamais la photo du candidat retire');
  perform pg_temp.verifier(not public.photo_visible('e5e00000-0000-0000-0000-000000000013'),
    'seau : jamais la photo d''un enseignant desactive');
end $$;

-- 1. L'eleve (enfant) et la direction lisent ; un enseignant, un candidat ne lisent pas.
select pg_temp.etre('e5e00000-0000-0000-0000-000000000002', 'student');
do $$
begin
  perform pg_temp.verifier(pg_temp.prenoms(public.nos_enseignants()) = 'Aminata,Bilal,Chafik', 'l''eleve lit');
  perform pg_temp.verifier(public.photo_visible('e5e00000-0000-0000-0000-000000000021'),
    'l''eleve voit la photo du candidat en cours');
end $$;

select pg_temp.etre('e5e00000-0000-0000-0000-000000000003', 'admin');
do $$
begin
  perform pg_temp.verifier(pg_temp.prenoms(public.nos_enseignants()) = 'Aminata,Bilal,Chafik', 'la direction lit');
end $$;

select pg_temp.etre('e5e00000-0000-0000-0000-000000000011', 'teacher');
do $$
begin
  perform pg_temp.verifier(pg_temp.etat_appel('select public.nos_enseignants()') = '42501', 'un enseignant est refuse');
  perform pg_temp.verifier(pg_temp.etat_appel('select public.nos_enseignants_filtres()') = '42501',
    'un enseignant est refuse (filtres)');
  perform pg_temp.verifier(
    pg_temp.etat_appel($q$select public.nos_enseignants_fiche('e5e00000-0000-0000-0000-000000000012')$q$) = '42501',
    'un enseignant est refuse (fiche)');
end $$;

select pg_temp.etre('e5e00000-0000-0000-0000-000000000021', 'teacher');
do $$
begin
  perform pg_temp.verifier(pg_temp.etat_appel('select public.nos_enseignants()') = '42501',
    'un candidat (compte en attente) est refuse');
end $$;

-- Un compte supprime, meme avec un jeton de tuteur, est refuse.
select pg_temp.etre('e5e00000-0000-0000-0000-000000000014', 'guardian');
do $$
begin
  perform pg_temp.verifier(pg_temp.etat_appel('select public.nos_enseignants()') = '42501',
    'un compte supprime est refuse');
end $$;


-- 7. Photos (NOS-ENSEIGNANTS-PHOTOS, 12/12/2026) : le seau `photos_enseignants` laisse lire la photo PUBLIEE d'une
-- personne de la page a qui peut lire la page, hors de ses classes ; jamais une autre photo du meme dossier ; jamais a
-- un anonyme.
reset role;
insert into storage.objects (bucket_id, name) values
  ('photos_enseignants', 'e5e00000-0000-0000-0000-000000000011/photo.jpg'),
  ('photos_enseignants', 'e5e00000-0000-0000-0000-000000000011/ancienne.jpg'),
  ('photos_enseignants', 'e5e00000-0000-0000-0000-000000000013/photo.jpg');

-- Le stub de stockage ne donne aucun droit : comme un projet Supabase, les roles de l'API lisent le seau.
grant usage on schema storage to authenticated, anon;
grant select on storage.objects to authenticated, anon;
grant execute on function storage.foldername(text) to authenticated, anon;

create function pg_temp.lus_seau(p_nom text) returns integer language sql as $$
  select pg_catalog.count(*)::integer from storage.objects
   where bucket_id = 'photos_enseignants' and name = p_nom;
$$;
grant execute on function pg_temp.lus_seau(text) to authenticated, anon;

set local role authenticated;
select pg_temp.etre('e5e00000-0000-0000-0000-000000000001', 'guardian');
do $$
begin
  perform pg_temp.verifier(pg_temp.lus_seau('e5e00000-0000-0000-0000-000000000011/photo.jpg') = 1,
    'le tuteur lit la photo publiee d''une enseignante hors de ses classes');
  perform pg_temp.verifier(pg_temp.lus_seau('e5e00000-0000-0000-0000-000000000011/ancienne.jpg') = 0,
    'le tuteur ne lit pas une autre photo du meme dossier');
  perform pg_temp.verifier(pg_temp.lus_seau('e5e00000-0000-0000-0000-000000000013/photo.jpg') = 0,
    'le tuteur ne lit pas la photo d''un enseignant desactive');
end $$;

select pg_temp.etre('e5e00000-0000-0000-0000-000000000011', 'teacher');
do $$
begin
  perform pg_temp.verifier(pg_temp.lus_seau('e5e00000-0000-0000-0000-000000000013/photo.jpg') = 0,
    'un enseignant ne lit pas la photo d''un collegue par cette politique');
end $$;

reset role;
set local role anon;
do $$
begin
  perform pg_temp.verifier(pg_temp.lus_seau('e5e00000-0000-0000-0000-000000000011/photo.jpg') = 0,
    'un anonyme ne lit rien');
end $$;

reset role;
rollback;
