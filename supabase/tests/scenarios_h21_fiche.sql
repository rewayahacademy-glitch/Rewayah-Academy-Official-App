-- H21 (directeur, 18/12/2026) : la fiche humaine d'un enseignant et sa bio. Migration 20261220010000. Joue sous
-- `authenticated`, comme un client, dans une transaction annulee : aucune donnee ne reste. Donnees inventees.
--   1. droits : anon n'execute ni la fiche ni le reglage ;
--   2. la fiche rend les trois reponses de plus, nettoyees (langue maternelle en code, jamais « autre » ni un texte
--      libre ; publics connus seulement, dans l'ordre ; debutants oui ou non) et le booleen de la bio ; rien de
--      sensible : ni nom de famille, ni courriel, ni telephone, ni ville, ni disponibilites, ni versement, ni etat ;
--   3. l'enseignant accepte lit SA fiche, jamais celle d'un autre ; un candidat et un enseignant desactive ne lisent
--      pas la leur ;
--   4. la bio : l'enseignant accepte l'ecrit ; un numero (chiffres arabes compris), un courriel, un lien sont refuses
--      avec le code RWBIO, et rien n'est ecrit ; un texte avec des nombres ordinaires passe, un intervalle d'annees
--      (« 1998-2005 », « de 2015 a 2020 ») et deux mots colles par un point (« p.ex. », « fin.et ») aussi ; un
--      candidat et un compte qui n'est pas enseignant sont refuses (42501) ; effacer la bio rend `bio_ecrite` faux.
begin;

set local session_replication_role = replica;

insert into auth.users (id, email) values
  ('a2100000-0000-0000-0000-000000000001', 'h21-tuteur@example.test'),
  ('a2100000-0000-0000-0000-000000000011', 'h21-ens1@example.test'),
  ('a2100000-0000-0000-0000-000000000012', 'h21-ens2@example.test'),
  ('a2100000-0000-0000-0000-000000000013', 'h21-ens3@example.test'),
  ('a2100000-0000-0000-0000-000000000021', 'h21-cand1@example.test');

insert into public.households (id, timezone) values
  ('a210ffff-0000-0000-0000-000000000001', 'Europe/Paris');

insert into public.profiles
  (id, immutable_id, role, household_id, first_name, last_name, account_status, gender, deleted_at)
values
  ('a2100000-0000-0000-0000-000000000001', 'H21TUTEUR0001', 'guardian',
   'a210ffff-0000-0000-0000-000000000001', 'Tuteur', 'Famille', 'active', 'male', null),
  -- Enseignante active, au Nigeria, quatre riwayat, sans bio.
  ('a2100000-0000-0000-0000-000000000011', 'H21ENSEIGN001', 'teacher',
   null, 'Sahura', 'Bakare', 'active', 'female', null),
  -- Enseignant actif, des reponses a nettoyer.
  ('a2100000-0000-0000-0000-000000000012', 'H21ENSEIGN002', 'teacher',
   null, 'Ousmane', 'Keita', 'active', 'male', null),
  -- Enseignant desactive.
  ('a2100000-0000-0000-0000-000000000013', 'H21ENSEIGN003', 'teacher',
   null, 'Desactive', 'Compte', 'disabled', 'male', null),
  -- Candidat en cours, avec photo (sur la page, mais pas encore accepte).
  ('a2100000-0000-0000-0000-000000000021', 'H21CANDIDA001', 'teacher',
   null, 'Idrissa', 'Camara', 'pending_kyc', 'male', null);

insert into public.teacher_profiles
  (profile_id, languages, weekly_hours_cap, kyc_status, timezone_iana, photo_storage_key, mot_presentation)
values
  ('a2100000-0000-0000-0000-000000000011', array['english', 'ar', 'ha'], 10, 'approved', 'Africa/Lagos',
   'a2100000-0000-0000-0000-000000000011/photo.jpg', null),
  ('a2100000-0000-0000-0000-000000000012', array['francais'], 10, 'approved', 'Africa/Bamako', null, null),
  ('a2100000-0000-0000-0000-000000000013', array['francais'], 10, 'approved', 'Europe/Paris', null, null),
  ('a2100000-0000-0000-0000-000000000021', array[]::text[], 40, 'pending', 'Europe/Paris',
   'a2100000-0000-0000-0000-000000000021/photo.jpg', null);

insert into public.candidatures
  (id, type_code, profile_id, genre, nom_complet, etape, etat, issue, source, pays_residence, fuseau_iana)
values
  ('a210cccc-0000-0000-0000-000000000011', 'enseignant', 'a2100000-0000-0000-0000-000000000011', 'female',
   'Sahura Bakare', 'confirmee', null, 'en_cours', 'lien_public', 'NG', 'Africa/Lagos'),
  ('a210cccc-0000-0000-0000-000000000012', 'enseignant', 'a2100000-0000-0000-0000-000000000012', 'male',
   'Ousmane Keita', 'confirmee', null, 'en_cours', 'lien_public', 'ML', 'Africa/Bamako'),
  ('a210cccc-0000-0000-0000-000000000021', 'enseignant', 'a2100000-0000-0000-0000-000000000021', 'male',
   'Idrissa Camara', 'verifications', 'entretien_a_planifier', 'en_cours', 'lien_public', 'GN', 'Africa/Conakry');

-- Des reponses completes, avec ce qui ne doit jamais sortir (telephone, ville, disponibilites, versement...).
insert into public.candidature_reponses
  (candidature_id, questionnaire_version, reponses, source, soumis_le, brouillon, version)
values
  ('a210cccc-0000-0000-0000-000000000011', 'salle-examen-1',
   '{"langueMaternelle": "ar", "languesExplication": ["english", "ar", "ha"],
     "niveauMemorisationDeclare": "coran_entier", "niveauLectureTajwid": "tajwid_enseigne",
     "riwayat": ["hafs", "warsh", "as_susi", "khalaf_an_hamza"], "ijazaPresentable": "oui",
     "publics": ["14_17"], "experienceDebutants": "oui",
     "telephone": "+2348031234567", "villeResidence": "Ibadan", "classesSouhaitees": 3,
     "debutPossible": "immediat", "disponibilitesDeclarees": {"lundi": [18, 19]},
     "paysVersement": "NG", "compteBancaire": true, "dateNaissance": "1990-01-01"}'::jsonb,
   'candidat', pg_catalog.now() - interval '30 days', false, 1),
  ('a210cccc-0000-0000-0000-000000000012', 'salle-examen-1',
   '{"langueMaternelle": "autre", "langueMaternelleAutre": "ma langue secrete",
     "publics": ["adultes", "inconnu", "6_9", 7], "experienceDebutants": "peut-etre",
     "niveauMemorisationDeclare": "aucune", "niveauLectureTajwid": "lecture_sans_regles_tajwid",
     "ijazaPresentable": "non"}'::jsonb,
   'candidat', pg_catalog.now() - interval '30 days', false, 1),
  ('a210cccc-0000-0000-0000-000000000021', 'salle-examen-1',
   '{"langueMaternelle": "Une langue <b>libre</b>", "publics": "adultes", "experienceDebutants": "non"}'::jsonb,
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
    raise exception 'H21 : %', p_message;
  end if;
end;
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

-- La bio en base, lue sans les droits du client.
create function pg_temp.bio(p_id uuid) returns text language sql security definer as $$
  select tp.mot_presentation from public.teacher_profiles tp where tp.profile_id = p_id;
$$;

grant execute on function pg_temp.etre(uuid, text) to authenticated;
grant execute on function pg_temp.verifier(boolean, text) to authenticated;
grant execute on function pg_temp.etat_appel(text) to authenticated;
grant execute on function pg_temp.bio(uuid) to authenticated;

-- 1. Droits des roles de l'API.
do $$
begin
  perform pg_temp.verifier(not pg_catalog.has_function_privilege('anon', 'public.nos_enseignants_fiche(uuid)',
    'EXECUTE'), 'anon execute la fiche');
  perform pg_temp.verifier(not pg_catalog.has_function_privilege('anon',
    'public.regler_presentation_aux_familles(boolean,text,text,text)', 'EXECUTE'), 'anon execute le reglage');
  perform pg_temp.verifier(pg_catalog.has_function_privilege('authenticated', 'public.nos_enseignants_fiche(uuid)',
    'EXECUTE'), 'authenticated execute la fiche');
end $$;

set local role authenticated;

-- 2. Le tuteur lit la fiche de Sahura.
select pg_temp.etre('a2100000-0000-0000-0000-000000000001', 'guardian');
do $$
declare
  f jsonb := public.nos_enseignants_fiche('a2100000-0000-0000-0000-000000000011');
begin
  perform pg_temp.verifier(
    (select pg_catalog.array_agg(k order by k) from pg_catalog.jsonb_object_keys(f) k)
      = array['bio_ecrite', 'fuseau', 'genre', 'id', 'initiale', 'langues', 'mot', 'parcours', 'photo', 'prenom'],
    'la fiche ne porte que ses dix champs');
  perform pg_temp.verifier(
    (select pg_catalog.array_agg(k order by k) from pg_catalog.jsonb_object_keys(f -> 'parcours') k)
      = array['debutants', 'ijaza', 'langue_maternelle', 'lecture', 'memorisation', 'publics', 'riwayat'],
    'le parcours ne porte que ses sept reponses');
  perform pg_temp.verifier(f ->> 'prenom' = 'Sahura' and f ->> 'initiale' = 'B' and f ->> 'genre' = 'female',
    'prenom, initiale, genre');
  perform pg_temp.verifier(f ->> 'fuseau' = 'Africa/Lagos', 'fuseau (le pays, lu par l''application)');
  perform pg_temp.verifier(f -> 'parcours' ->> 'langue_maternelle' = 'ar', 'langue maternelle');
  perform pg_temp.verifier(f -> 'parcours' -> 'publics' = '["14_17"]'::jsonb, 'publics');
  perform pg_temp.verifier(f -> 'parcours' ->> 'debutants' = 'oui', 'debutants');
  perform pg_temp.verifier(f -> 'parcours' -> 'riwayat' = '["hafs", "warsh", "as_susi", "khalaf_an_hamza"]'::jsonb,
    'riwayat');
  perform pg_temp.verifier(f -> 'bio_ecrite' = 'false'::jsonb and f -> 'mot' = 'null'::jsonb,
    'sans bio : bio_ecrite faux');
  perform pg_temp.verifier(f::text not like '%Bakare%' and f::text not like '%example.test%'
    and f::text not like '%2348031234567%' and f::text not like '%Ibadan%' and f::text not like '%lundi%'
    and f::text not like '%paysVersement%' and f::text not like '%compteBancaire%' and f::text not like '%1990%'
    and f::text not like '%immediat%' and f::text not like '%en_cours%' and f::text not like '%confirmee%',
    'rien de sensible : ni nom, ni courriel, ni telephone, ni ville, ni disponibilites, ni versement, ni etat');
end $$;

-- 2 bis. Les reponses a nettoyer : « autre » et un texte libre ne sortent jamais.
do $$
declare
  f jsonb := public.nos_enseignants_fiche('a2100000-0000-0000-0000-000000000012');
  c jsonb := public.nos_enseignants_fiche('a2100000-0000-0000-0000-000000000021');
begin
  perform pg_temp.verifier(f -> 'parcours' -> 'langue_maternelle' = 'null'::jsonb, '« autre » n''est pas une langue');
  perform pg_temp.verifier(f::text not like '%secrete%', 'le texte libre de la langue ne sort jamais');
  perform pg_temp.verifier(f -> 'parcours' -> 'publics' = '["6_9", "adultes"]'::jsonb,
    'publics : connus seulement, dans l''ordre');
  perform pg_temp.verifier(f -> 'parcours' -> 'debutants' = 'null'::jsonb, 'debutants : oui ou non seulement');
  perform pg_temp.verifier(c -> 'parcours' -> 'langue_maternelle' = 'null'::jsonb and c::text not like '%libre%',
    'un texte libre en langue maternelle ne sort jamais');
  perform pg_temp.verifier(c -> 'parcours' -> 'publics' = '[]'::jsonb, 'publics qui ne sont pas une liste : aucun');
  perform pg_temp.verifier(c -> 'parcours' ->> 'debutants' = 'non', 'debutants non');
end $$;

-- 3. L'enseignante acceptee lit SA fiche, pas celle d'un autre, et ne lit pas la liste.
select pg_temp.etre('a2100000-0000-0000-0000-000000000011', 'teacher');
do $$
begin
  perform pg_temp.verifier(
    public.nos_enseignants_fiche('a2100000-0000-0000-0000-000000000011') ->> 'prenom' = 'Sahura',
    'l''enseignante acceptee lit sa fiche');
  perform pg_temp.verifier(
    pg_temp.etat_appel($q$select public.nos_enseignants_fiche('a2100000-0000-0000-0000-000000000012')$q$) = '42501',
    'l''enseignante ne lit pas la fiche d''un collegue');
  perform pg_temp.verifier(pg_temp.etat_appel('select public.nos_enseignants()') = '42501',
    'l''enseignante ne lit pas la liste');
  perform pg_temp.verifier(pg_temp.etat_appel('select public.nos_enseignants_fiche(null)') = '42501',
    'aucune fiche sans identifiant');
end $$;

-- Le candidat (compte en attente) ne lit pas sa fiche ; l'enseignant desactive non plus.
select pg_temp.etre('a2100000-0000-0000-0000-000000000021', 'teacher');
do $$
begin
  perform pg_temp.verifier(
    pg_temp.etat_appel($q$select public.nos_enseignants_fiche('a2100000-0000-0000-0000-000000000021')$q$) = '42501',
    'un candidat ne lit pas sa fiche');
end $$;
select pg_temp.etre('a2100000-0000-0000-0000-000000000013', 'teacher');
do $$
begin
  perform pg_temp.verifier(
    pg_temp.etat_appel($q$select public.nos_enseignants_fiche('a2100000-0000-0000-0000-000000000013')$q$) = '42501',
    'un enseignant desactive ne lit pas sa fiche');
end $$;

-- 4. La bio.
select pg_temp.etre('a2100000-0000-0000-0000-000000000011', 'teacher');
do $$
declare
  v_tel text;
begin
  -- Les refus : un numero (chiffres latins, arabes, separes), un courriel, un lien ; rien n'est ecrit.
  foreach v_tel in array array[
    'Appelez-moi au +234 803 123 4567.',
    'Mon WhatsApp : 0803.123.45.67',
    'رقمي ٠٨٠٣١٢٣٤٥٦٧ للتواصل',
    'Ecrivez-moi : sahura.enseigne@exemple.com',
    'Mon site : www.exemple.org',
    'Voir https://exemple.net/coran',
    'Retrouvez-moi sur wa.me/moi',
    'Ma page Exemple.com',
    -- Reprise du pilote (18/12) : les vrais liens et un vrai numero de 9 chiffres restent refuses.
    'Ecrivez-moi sur wa.me/221771234567',
    'www.exemple.com',
    'exemple.com',
    'Mon numero : 771234567'
  ] loop
    perform pg_temp.verifier(
      pg_temp.etat_appel(pg_catalog.format(
        'select public.regler_presentation_aux_familles(true, null, %L, %L)', 'NG', v_tel)) = 'RWBIO',
      'refus RWBIO attendu pour : ' || v_tel);
  end loop;
  perform pg_temp.verifier(pg_temp.bio('a2100000-0000-0000-0000-000000000011') is null,
    'apres les refus, aucune bio n''est ecrite');

  -- Reprise du pilote (18/12) : un intervalle d'annees n'est pas un numero, deux mots colles par un point ne sont
  -- pas un lien ; chacune de ces bios est ecrite telle quelle.
  foreach v_tel in array array[
    'J''ai etudie a Dakar de 1998-2005.',
    'J''ai enseigne de 2015 à 2020 a Conakry.',
    'Ijaza obtenue en 2015/2020, p.ex. en lecture Hafs.',
    'Je reprends la lecture a la fin.et je recommence.'
  ] loop
    perform public.regler_presentation_aux_familles(true, null, 'NG', v_tel);
    perform pg_temp.verifier(pg_temp.bio('a2100000-0000-0000-0000-000000000011') = v_tel,
      'bio acceptee attendue pour : ' || v_tel);
  end loop;

  -- Une bio ordinaire, avec des nombres qui ne sont pas un numero.
  perform public.regler_presentation_aux_familles(true, null, 'NG',
    'Assalamou alaykum. J''ai memorise 30 juz en 2015 et j''enseigne a 12 eleves, sourate 2, verset 255.');
  perform pg_temp.verifier(pg_temp.bio('a2100000-0000-0000-0000-000000000011') like 'Assalamou alaykum.%',
    'la bio ordinaire est ecrite');
  perform pg_temp.verifier(
    public.nos_enseignants_fiche('a2100000-0000-0000-0000-000000000011') -> 'bio_ecrite' = 'true'::jsonb,
    'bio ecrite : bio_ecrite vrai');

  -- Un refus ne touche pas la bio deja ecrite.
  perform pg_temp.verifier(pg_temp.etat_appel(
    $q$select public.regler_presentation_aux_familles(true, null, 'NG', 'Nouveau : moi@exemple.com')$q$) = 'RWBIO',
    'refus d''un courriel');
  perform pg_temp.verifier(pg_temp.bio('a2100000-0000-0000-0000-000000000011') like 'Assalamou alaykum.%',
    'un refus laisse la bio deja ecrite');

  -- Trop long : refus ordinaire (22023), inchange.
  perform pg_temp.verifier(pg_temp.etat_appel(pg_catalog.format(
    'select public.regler_presentation_aux_familles(true, null, null, %L)', pg_catalog.repeat('a', 501))) = '22023',
    '501 caracteres refuses');

  -- Effacer la bio : l'application montre de nouveau le texte de l'academie.
  perform public.regler_presentation_aux_familles(true, null, 'NG', '   ');
  perform pg_temp.verifier(pg_temp.bio('a2100000-0000-0000-0000-000000000011') is null, 'bio effacee');
  perform pg_temp.verifier(
    public.nos_enseignants_fiche('a2100000-0000-0000-0000-000000000011') -> 'bio_ecrite' = 'false'::jsonb,
    'bio effacee : bio_ecrite faux');
end $$;

-- Un candidat et un compte qui n'est pas enseignant n'ecrivent pas de bio.
select pg_temp.etre('a2100000-0000-0000-0000-000000000021', 'teacher');
do $$
begin
  perform pg_temp.verifier(pg_temp.etat_appel(
    $q$select public.regler_presentation_aux_familles(true, null, null, 'Je suis candidat.')$q$) = '42501',
    'un candidat n''ecrit pas de bio');
  perform pg_temp.verifier(pg_temp.bio('a2100000-0000-0000-0000-000000000021') is null, 'rien d''ecrit (candidat)');
end $$;
select pg_temp.etre('a2100000-0000-0000-0000-000000000001', 'guardian');
do $$
begin
  perform pg_temp.verifier(pg_temp.etat_appel(
    $q$select public.regler_presentation_aux_familles(true, null, null, 'Je suis un tuteur.')$q$) = '42501',
    'un tuteur n''ecrit pas de bio');
end $$;

-- La fiche, vue par le tuteur, ne lit pas `montre_aux_familles` (comportement garde) : la bio y reste.
select pg_temp.etre('a2100000-0000-0000-0000-000000000011', 'teacher');
select public.regler_presentation_aux_familles(false, null, null, 'Ma bio, montree sur la fiche.');
select pg_temp.etre('a2100000-0000-0000-0000-000000000001', 'guardian');
do $$
begin
  perform pg_temp.verifier(
    public.nos_enseignants_fiche('a2100000-0000-0000-0000-000000000011') ->> 'mot' = 'Ma bio, montree sur la fiche.',
    'la fiche montre la bio, quel que soit le choix de la carte du suivi');
end $$;

reset role;
rollback;
