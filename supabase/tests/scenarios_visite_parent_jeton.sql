-- VISITE-PARENT-SERVEUR (25/12/2026), migration 20261226399000 : le jeton d'un
-- parent en visite, demande comme le fait `create-room-token`.
-- Fixtures sans donnee personnelle ; tout est annule a la fin.
begin;

insert into public.app_config (key, value) values
  ('observation.activee', 'true'::jsonb),
  ('observation.ouverture_parents', 'true'::jsonb),
  ('observation.max_visits_per_session', '2'::jsonb),
  ('observation.max_seconds_per_visit', '120'::jsonb),
  ('observation.max_total_seconds', '240'::jsonb)
on conflict (key) do update set value = excluded.value;

insert into auth.users (id, email) values
  ('9a000000-0000-4000-8000-0000000000e1', 'vp-enseignant@example.test'),
  ('9a000000-0000-4000-8000-0000000000f1', 'vp-tuteur1@example.test'),
  ('9a000000-0000-4000-8000-0000000000c1', 'vp-enfant1@example.test'),
  ('9a000000-0000-4000-8000-0000000000f2', 'vp-tuteur2@example.test'),
  ('9a000000-0000-4000-8000-0000000000c2', 'vp-enfant2@example.test');
insert into public.households (id, timezone) values
  ('9a000000-0000-4000-8000-00000000f001', 'Europe/Paris'),
  ('9a000000-0000-4000-8000-00000000f002', 'Europe/Paris');
insert into public.profiles
  (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
values
  ('9a000000-0000-4000-8000-0000000000e1', 'VPTEACHER000001', 'teacher', null, 'Fixture', 'Enseignante', 'provisional_active', 'female'),
  ('9a000000-0000-4000-8000-0000000000f1', 'VPTUTEUR0000001', 'guardian', '9a000000-0000-4000-8000-00000000f001', 'Fixture', 'Tuteur Un', 'active', 'female'),
  ('9a000000-0000-4000-8000-0000000000c1', 'VPENFANT0000001', 'student', '9a000000-0000-4000-8000-00000000f001', 'Fixture', 'Enfant Un', 'active', 'female'),
  ('9a000000-0000-4000-8000-0000000000f2', 'VPTUTEUR0000002', 'guardian', '9a000000-0000-4000-8000-00000000f002', 'Fixture', 'Tuteur Deux', 'active', 'female'),
  ('9a000000-0000-4000-8000-0000000000c2', 'VPENFANT0000002', 'student', '9a000000-0000-4000-8000-00000000f002', 'Fixture', 'Enfant Deux', 'active', 'female');
insert into public.teacher_profiles
  (profile_id, country, languages, weekly_hours_cap, kyc_status, timezone_iana, deleted_at)
values ('9a000000-0000-4000-8000-0000000000e1', 'FR', array['francais'], 40, 'approved', 'Europe/Paris', null);
insert into public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana)
values ('9a000000-0000-4000-8000-00000000c1a5', '9a000000-0000-4000-8000-0000000000e1', 'enfant', 5, 'VP classe',
        pg_catalog.date_part('isodow', pg_catalog.now() at time zone 'UTC' + interval '3 days')::smallint, 9, 'UTC');
insert into public.groupe_membres (groupe_id, student_id) values
  ('9a000000-0000-4000-8000-00000000c1a5', '9a000000-0000-4000-8000-0000000000c1'),
  ('9a000000-0000-4000-8000-00000000c1a5', '9a000000-0000-4000-8000-0000000000c2');
insert into public.sessions (id, teacher_id, started_at, ended_at, session_type, groupe_id, join_opens_at)
values ('9a000000-0000-4000-8000-0000005e55e0', '9a000000-0000-4000-8000-0000000000e1',
        now() - interval '10 minutes', now() + interval '50 minutes', 'child',
        '9a000000-0000-4000-8000-00000000c1a5', now() - interval '30 minutes');
insert into public.session_participants (session_id, profile_id, role) values
  ('9a000000-0000-4000-8000-0000005e55e0', '9a000000-0000-4000-8000-0000000000c1', 'student'),
  ('9a000000-0000-4000-8000-0000005e55e0', '9a000000-0000-4000-8000-0000000000c2', 'student')
on conflict do nothing;

-- `p_id` null : personne n'est connecte.
create function pg_temp.etre(p_id uuid, p_foyer uuid default null) returns void
language plpgsql as $$
declare
  v text := case when p_id is null then '' else pg_catalog.jsonb_build_object('sub', p_id,
    'app_metadata', pg_catalog.jsonb_build_object('role', 'guardian', 'household_id', p_foyer))::text end;
begin
  perform set_config('request.jwt.claim.sub', coalesce(p_id::text, ''), true);
  perform set_config('request.jwt.claims', v, true);
  perform set_config('test.uid', coalesce(p_id::text, ''), true);
  perform set_config('test.jwt', v, true);
end $$;
-- Le jeton de quelqu'un, demande sans personne connectee ; le refus en texte.
create function pg_temp.jeton(p_id text) returns jsonb
language plpgsql as $$
begin
  perform pg_temp.etre(null);
  if auth.uid() is not null then raise exception 'VP ROUGE : quelqu''un est connecte'; end if;
  return public.autoriser_jeton_video('9a000000-0000-4000-8000-0000005e55e0', p_id::uuid,
    'wss://cloud.example.test', 'wss://self.example.test');
exception when others then
  return pg_catalog.jsonb_build_object('refus', sqlerrm, 'code', sqlstate);
end $$;
create function pg_temp.visiter(p_n text) returns jsonb
language plpgsql as $$
begin
  perform pg_temp.etre(('9a000000-0000-4000-8000-0000000000f' || p_n)::uuid,
                       ('9a000000-0000-4000-8000-00000000f00' || p_n)::uuid);
  return public.entrer_observation('9a000000-0000-4000-8000-0000005e55e0', 'guardian_observer');
end $$;
create function pg_temp.vrai(p boolean, p_dit text) returns void
language plpgsql as $$
begin
  if p is distinct from true then raise exception 'VP ROUGE : %', p_dit; end if;
  raise notice 'VP OK : %', p_dit;
end $$;

do $$
declare
  v jsonb;
  tuteur constant text := '9a000000-0000-4000-8000-0000000000f1';
begin
  v := pg_temp.jeton(tuteur);
  perform pg_temp.vrai(v ? 'refus', '(1) sans visite, aucun jeton');

  perform pg_temp.vrai((pg_temp.visiter('1')->>'autorise')::boolean, '(2) la visite s''ouvre');
  v := pg_temp.jeton(tuteur);
  perform pg_temp.vrai(v->>'role' = 'guardian_observer' and (v->>'ttl_seconds')::int between 1 and 120,
    '(2) visite ouverte : un jeton de parent, borne par le reste');

  -- 100 s vues sur 120 : le jeton ne vit que le reste.
  update public.guardian_session_visit set entered_at = now() - interval '100 seconds'
   where observateur_profile_id = tuteur::uuid and left_at is null;
  v := pg_temp.jeton(tuteur);
  perform pg_temp.vrai((v->>'ttl_seconds')::int = 20, '(3) le temps deja vu est compte : 20 s');

  perform pg_temp.vrai((pg_temp.visiter('2')->>'autorise')::boolean
    and (pg_temp.jeton('9a000000-0000-4000-8000-0000000000f2')->>'ttl_seconds')::int = 120,
    '(4) le budget d''un parent ne prend rien a celui d''un autre');

  -- La visite se ferme : la ligne de presence reste, le jeton non.
  update public.guardian_session_visit set left_at = now(), fin_de_visite = 'sortie_volontaire'
   where observateur_profile_id = tuteur::uuid and left_at is null;
  v := pg_temp.jeton(tuteur);
  perform pg_temp.vrai(v->>'refus' like 'quota d''observation atteint%' and v->>'code' = '23514',
    '(5) visite fermee, une visite encore permise : aucun jeton sans la rouvrir');

  perform pg_temp.vrai((pg_temp.visiter('1')->>'autorise')::boolean and pg_temp.jeton(tuteur) ? 'ttl_seconds',
    '(6) la seconde visite, ouverte, a son jeton');
  update public.guardian_session_visit set left_at = now(), fin_de_visite = 'sortie_volontaire'
   where observateur_profile_id = tuteur::uuid and left_at is null;
  perform pg_temp.vrai(pg_temp.jeton(tuteur)->>'refus' like '%quota_visites_atteint',
    '(7) les deux visites faites : le quota est tenu');
end $$;

-- (8) La panne : le budget rend rien, puis leve. Le parent est refuse ; l'eleve
-- et l'enseignant entrent, ils n'en lisent rien.
create or replace function private.budget_observation_de(p_session_id uuid, p_observateur uuid)
returns jsonb language sql stable as $$ select null::jsonb $$;
select pg_temp.vrai(pg_temp.jeton('9a000000-0000-4000-8000-0000000000f2') ? 'refus',
  '(8) budget illisible : le parent est refuse');
create or replace function private.budget_observation_de(p_session_id uuid, p_observateur uuid)
returns jsonb language plpgsql stable as $$ begin raise exception 'panne'; end $$;
select pg_temp.vrai(pg_temp.jeton('9a000000-0000-4000-8000-0000000000f2') ? 'refus',
  '(8) budget en panne : le parent est refuse');
select pg_temp.vrai(pg_temp.jeton('9a000000-0000-4000-8000-0000000000e1')->>'role' = 'teacher',
  '(8) budget en panne : l''enseignant entre');
select pg_temp.vrai(pg_temp.jeton('9a000000-0000-4000-8000-0000000000c1')->>'role' = 'student',
  '(8) budget en panne : l''eleve entre');

rollback;
