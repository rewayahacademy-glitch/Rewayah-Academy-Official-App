-- FERMETURE-15 (directeur, 03/12/2026) : la tache planifiee passe sur toutes
-- les salles de cours, et la fermeture par le serveur n'inscrit personne
-- « deconnecte » : supabase/migrations/20261210215000_fermeture_15_toutes_salles.sql.
--
--   F1  un cours dont la salle est ouverte et dont l'heure de coupure est
--       passee (fin + 16 min) : la tache passe ;
--   F2  la tache ne passe pas pour rien : ni pour un entretien, ni pour un
--       cours sans salle, ni pour un cours retire, ni pour un cours fini
--       depuis plus de douze heures, ni pour un cours qui commence dans deux
--       heures ;
--   F3  la fermeture annoncee : une ligne `left` de source `server` pour
--       chaque personne encore entree (l'eleve), aucune pour celle qui est
--       deja sortie (l'enseignant, par « Quitter ») ;
--   F4  le webhook de sortie qui suit n'ecrit pas de doublon ;
--   F5  l'eleve se lit `sortie`, jamais `en_reconnexion` ni `deconnectee` ;
--   F6  ses minutes de presence sont les memes avant et apres la fermeture
--       (bornees a la fin prevue) ;
--   F7  un entretien : rien n'est ecrit ;
--   F8  ni anon ni authenticated n'executent les deux fonctions.
--   F9  deux annonces de suite : une seule sortie du serveur par personne
--       (revue du pilote du 04/12, point 5 ; le verrou de la seance
--       ordonne deux appels simultanes de la meme facon) ;
--   F10 deleteRoom en echec puis recommence une minute plus tard : le
--       webhook de sortie qui arrive alors n'ecrit toujours rien (point 8) ;
--   F11 le jeton d'un cours ne vit pas au-dela de l'heure de la coupure, et
--       la reponse porte fin_prevue_a et coupure_a (point 6) ;
--   F12 a une demi-seconde de la coupure, le jeton expire a la coupure ; a la coupure et apres, aucun jeton (point 6).
--
-- Se rejoue sur un Postgres nu, apres stub_auth.sql et toutes les
-- migrations. Tout est annule a la fin. Un echec leve 'F15 ROUGE : ...'.

begin;

insert into auth.users (id, email) values
  ('f1500000-0000-4000-8000-000000000001', 'f15-t1@example.test'),
  ('f1500000-0000-4000-8000-000000000002', 'f15-eleve@example.test'),
  ('f1500000-0000-4000-8000-000000000003', 'f15-t2@example.test');

insert into public.households (id, timezone) values
  ('f150ffff-0000-4000-8000-000000000001', 'Europe/Paris');

insert into public.profiles
  (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
values
  ('f1500000-0000-4000-8000-000000000001', 'TEACH-F15-00001', 'teacher', null, 'Hakim', 'Test', 'provisional_active', 'male'),
  ('f1500000-0000-4000-8000-000000000003', 'TEACH-F15-00003', 'teacher', null, 'Ilyas', 'Test', 'provisional_active', 'male'),
  ('f1500000-0000-4000-8000-000000000002', 'STUD-F15-000002', 'student',
   'f150ffff-0000-4000-8000-000000000001', 'Yanis', 'Test', 'active', 'male');

insert into public.teacher_profiles (profile_id, kyc_status) values
  ('f1500000-0000-4000-8000-000000000001', 'approved'),
  ('f1500000-0000-4000-8000-000000000003', 'approved');

insert into public.student_profiles (profile_id, student_type, interface_mode, camera_policy)
values ('f1500000-0000-4000-8000-000000000002', 'minor', 'standard', 'forbidden');

-- a : cours fini il y a 16 minutes (heure de coupure passee), salle ouverte ;
-- b : entretien fini il y a 16 minutes, salle ouverte ;
-- c : cours fini il y a 13 heures, salle ouverte ;
-- d : cours qui commence dans 2 heures, salle ouverte ;
-- e : cours fini il y a 16 minutes, sans salle.
insert into public.sessions (id, teacher_id, started_at, ended_at, status, session_type)
values
  ('f150a000-0000-4000-8000-00000000000a', 'f1500000-0000-4000-8000-000000000001',
   now() - interval '76 minutes', now() - interval '16 minutes', 'in_progress', 'standard'),
  ('f150a000-0000-4000-8000-00000000000c', 'f1500000-0000-4000-8000-000000000003',
   now() - interval '14 hours', now() - interval '13 hours', 'ended', 'standard'),
  ('f150a000-0000-4000-8000-00000000000d', 'f1500000-0000-4000-8000-000000000003',
   now() + interval '2 hours', now() + interval '3 hours', 'planned', 'standard'),
  ('f150a000-0000-4000-8000-00000000000e', 'f1500000-0000-4000-8000-000000000003',
   now() - interval '76 minutes', now() - interval '16 minutes', 'in_progress', 'child');

insert into public.session_participants (session_id, profile_id, role) values
  ('f150a000-0000-4000-8000-00000000000a', 'f1500000-0000-4000-8000-000000000002', 'student');

insert into public.session_video_route (session_id, provider, ws_url, room_name) values
  ('f150a000-0000-4000-8000-00000000000c', 'cloud', 'wss://f15.cloud.test', 'f15-salle-c'),
  ('f150a000-0000-4000-8000-00000000000d', 'cloud', 'wss://f15.cloud.test', 'f15-salle-d');

-- F2 d'abord : rien que des salles qui n'ont plus (ou pas encore) personne.
do $$
begin
  if private.fermeture_salles_a_passer(now()) then
    raise exception 'F15 ROUGE F2 : la tache passe pour un cours fini depuis 13 h ou qui commence dans 2 h';
  end if;
  raise notice 'F15 OK F2 : ni vieux cours, ni cours a venir, ni cours sans salle';
end $$;

-- F2 (suite) : un entretien dont la salle est ouverte ne fait pas passer la
-- tache. L'entretien est pose a part : sa table d'entretien n'est pas
-- necessaire a cette lecture.
do $$
begin
  perform set_config('session_replication_role', 'replica', true);
  insert into public.sessions (id, teacher_id, started_at, ended_at, status, session_type)
  values ('f150a000-0000-4000-8000-00000000000b', 'f1500000-0000-4000-8000-000000000003',
          now() - interval '46 minutes', now() - interval '16 minutes', 'in_progress', 'entretien');
  perform set_config('session_replication_role', 'origin', true);
  insert into public.session_video_route (session_id, provider, ws_url, room_name) values
    ('f150a000-0000-4000-8000-00000000000b', 'cloud', 'wss://f15.cloud.test', 'f15-salle-b');
  if private.fermeture_salles_a_passer(now()) then
    raise exception 'F15 ROUGE F2 : la tache passe pour un entretien';
  end if;
  raise notice 'F15 OK F2 : un entretien ne fait pas passer la tache';
end $$;

-- F1 : le cours a sa salle ; son heure de coupure est passee.
insert into public.session_video_route (session_id, provider, ws_url, room_name) values
  ('f150a000-0000-4000-8000-00000000000a', 'cloud', 'wss://f15.cloud.test', 'f15-salle-a');

do $$
begin
  if not private.fermeture_salles_a_passer(now()) then
    raise exception 'F15 ROUGE F1 : la tache ne passe pas sur un cours dont la salle est ouverte';
  end if;
  -- Sans tuteur en observation : c'est la nouvelle clause qui fait passer.
  if exists (select 1 from public.guardian_session_visit) then
    raise exception 'F15 ROUGE F1 : une visite de tuteur fausse la preuve';
  end if;
  raise notice 'F15 OK F1 : la tache passe, sans aucun tuteur en observation';
end $$;

-- F2 (fin) : le meme cours retire ne fait plus passer la tache.
do $$
begin
  update public.sessions set deleted_at = now() where id = 'f150a000-0000-4000-8000-00000000000a';
  if private.fermeture_salles_a_passer(now()) then
    raise exception 'F15 ROUGE F2 : la tache passe pour un cours retire';
  end if;
  update public.sessions set deleted_at = null where id = 'f150a000-0000-4000-8000-00000000000a';
  raise notice 'F15 OK F2 : un cours retire ne fait pas passer la tache';
end $$;

-- La seance a : l'enseignant entre puis touche « Quitter » ; l'eleve entre et reste.
do $$
begin
  perform public.enregistrer_webhook_livekit('evt_f15_1', 'participant_joined', 'f15-salle-a',
    'f1500000-0000-4000-8000-000000000001', now() - interval '70 minutes', '{}'::jsonb);
  perform public.enregistrer_webhook_livekit('evt_f15_2', 'participant_joined', 'f15-salle-a',
    'f1500000-0000-4000-8000-000000000002', now() - interval '65 minutes', '{}'::jsonb);
  insert into public.session_events (session_id, profile_id, event_type, server_ts, source)
  values ('f150a000-0000-4000-8000-00000000000a', 'f1500000-0000-4000-8000-000000000001',
          'left', now() - interval '20 minutes', 'user_action');
end $$;

create temp table f15_minutes as
  select t.minutes from private.presence_temps_reel(
    'f150a000-0000-4000-8000-00000000000a', 'f1500000-0000-4000-8000-000000000002') t;

-- F3 : la fermeture annoncee.
do $$
declare
  v_n integer;
begin
  v_n := public.annoncer_fermeture_salle('f15-salle-a');
  if v_n <> 1 then
    raise exception 'F15 ROUGE F3 : % lignes ecrites au lieu d''une (l''eleve seul)', v_n;
  end if;
  if not exists (select 1 from public.session_events
                  where session_id = 'f150a000-0000-4000-8000-00000000000a'
                    and profile_id = 'f1500000-0000-4000-8000-000000000002'
                    and event_type = 'left' and source = 'server') then
    raise exception 'F15 ROUGE F3 : la sortie de l''eleve n''est pas inscrite par le serveur';
  end if;
  if exists (select 1 from public.session_events
              where session_id = 'f150a000-0000-4000-8000-00000000000a'
                and profile_id = 'f1500000-0000-4000-8000-000000000001'
                and source = 'server') then
    raise exception 'F15 ROUGE F3 : l''enseignant deja sorti a recu une seconde sortie';
  end if;
  -- Rejouee : rien de plus (le dernier evenement de l'eleve est deja une sortie).
  if public.annoncer_fermeture_salle('f15-salle-a') <> 0 then
    raise exception 'F15 ROUGE F3 : l''annonce rejouee ecrit encore';
  end if;
  raise notice 'F15 OK F3 : une sortie du serveur pour qui etait encore la, une seule';
end $$;

-- F4 : le webhook de sortie qui suit la fermeture.
do $$
declare
  v_avant integer;
begin
  select count(*) into v_avant from public.session_events
   where session_id = 'f150a000-0000-4000-8000-00000000000a';
  if public.enregistrer_webhook_livekit('evt_f15_3', 'participant_left', 'f15-salle-a',
       'f1500000-0000-4000-8000-000000000002', now() + interval '2 seconds', '{}'::jsonb) then
    raise exception 'F15 ROUGE F4 : le webhook a ecrit une sortie en double';
  end if;
  if (select count(*) from public.session_events
       where session_id = 'f150a000-0000-4000-8000-00000000000a') <> v_avant then
    raise exception 'F15 ROUGE F4 : une ligne de plus apres le webhook';
  end if;
  raise notice 'F15 OK F4 : le webhook qui suit ne note pas l''eleve deconnecte';
end $$;

-- F5 : l'eleve, vu par lui-meme.
do $$
declare
  v_etat text;
begin
  perform set_config('request.jwt.claims', pg_catalog.jsonb_build_object(
    'sub', 'f1500000-0000-4000-8000-000000000002',
    'app_metadata', pg_catalog.jsonb_build_object('role', 'student'))::text, true);
  perform set_config('request.jwt.claim.sub', 'f1500000-0000-4000-8000-000000000002', true);
  v_etat := public.etat_presence('f150a000-0000-4000-8000-00000000000a',
                                 'f1500000-0000-4000-8000-000000000002')::text;
  perform set_config('request.jwt.claims', '', true);
  perform set_config('request.jwt.claim.sub', '', true);
  if v_etat <> 'sortie' then
    raise exception 'F15 ROUGE F5 : l''eleve se lit % au lieu de sortie', v_etat;
  end if;
  raise notice 'F15 OK F5 : l''eleve se lit sortie';
end $$;

-- F6 : aucune minute perdue.
do $$
declare
  v_apres integer;
begin
  select t.minutes into v_apres from private.presence_temps_reel(
    'f150a000-0000-4000-8000-00000000000a', 'f1500000-0000-4000-8000-000000000002') t;
  -- Entre a -65 min, fin prevue a -16 min : 49 minutes, bornees a la fin prevue.
  if v_apres is distinct from (select minutes from f15_minutes) or v_apres <> 49 then
    raise exception 'F15 ROUGE F6 : minutes % apres la fermeture, % avant (49 attendues)',
      v_apres, (select minutes from f15_minutes);
  end if;
  raise notice 'F15 OK F6 : 49 minutes avant et apres la fermeture';
end $$;

-- F7 : un entretien n'est pas touche.
do $$
begin
  if public.annoncer_fermeture_salle('f15-salle-b') <> 0
     or public.annoncer_fermeture_salle('salle-inconnue') <> 0
     or public.annoncer_fermeture_salle(null) <> 0 then
    raise exception 'F15 ROUGE F7 : une salle d''entretien ou inconnue a recu une ecriture';
  end if;
  raise notice 'F15 OK F7 : entretien et salle inconnue intouches';
end $$;

-- F9 : deux annonces de suite, une seule sortie par personne.
do $$
begin
  perform public.annoncer_fermeture_salle('f15-salle-a');
  perform public.annoncer_fermeture_salle('f15-salle-a');
  if exists (select 1 from public.session_events
              where session_id = 'f150a000-0000-4000-8000-00000000000a'
                and source = 'server'
              group by profile_id having count(*) > 1) then
    raise exception 'F15 ROUGE F9 : deux sorties du serveur pour la meme personne';
  end if;
  if strpos(pg_get_functiondef('public.annoncer_fermeture_salle(text)'::regprocedure),
            'pg_advisory_xact_lock') = 0 then
    raise exception 'F15 ROUGE F9 : l''annonce n''est pas verrouillee par seance';
  end if;
  raise notice 'F15 OK F9 : une sortie du serveur par personne, appels verrouilles';
end $$;

-- F10 : la salle n'a pas pu etre fermee ; le passage suivant (une minute
-- plus tard) la ferme, et le webhook arrive alors.
do $$
begin
  if public.enregistrer_webhook_livekit('evt_f15_10', 'participant_left', 'f15-salle-a',
       'f1500000-0000-4000-8000-000000000002', now() + interval '75 seconds', '{}'::jsonb) then
    raise exception 'F15 ROUGE F10 : le webhook tardif a note l''eleve deconnecte';
  end if;
  raise notice 'F15 OK F10 : une fermeture recommencee ne note personne deconnecte';
end $$;

-- F11 et F12 : le jeton d'un cours.
insert into auth.users (id, email) values
  ('f1500000-0000-4000-8000-000000000011', 'f15-t11@example.test'),
  ('f1500000-0000-4000-8000-000000000012', 'f15-t12@example.test');
insert into public.profiles
  (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
values
  ('f1500000-0000-4000-8000-000000000011', 'TEACH-F15-00011', 'teacher', null, 'Karim', 'Test', 'provisional_active', 'male'),
  ('f1500000-0000-4000-8000-000000000012', 'TEACH-F15-00012', 'teacher', null, 'Nabil', 'Test', 'provisional_active', 'male');
insert into public.teacher_profiles (profile_id, kyc_status) values
  ('f1500000-0000-4000-8000-000000000011', 'approved'),
  ('f1500000-0000-4000-8000-000000000012', 'approved');
insert into public.sessions (id, teacher_id, started_at, ended_at, status, session_type)
values
  ('f150a000-0000-4000-8000-000000000011', 'f1500000-0000-4000-8000-000000000011',
   now() - interval '50 minutes', now() - interval '5 minutes', 'in_progress', 'standard'),
  ('f150a000-0000-4000-8000-000000000012', 'f1500000-0000-4000-8000-000000000012',
   now() - interval '75 minutes', now() - interval '15 minutes' + interval '500 milliseconds',
   'in_progress', 'standard');
update public.video_config set token_ttl_seconds = 3600;

do $$
declare
  v jsonb;
  v_coupure timestamptz := (select ended_at + make_interval(mins => public.app_config_int('grace_after_end_minutes', 15))
                              from public.sessions where id = 'f150a000-0000-4000-8000-000000000011');
begin
  v := public.autoriser_jeton_video('f150a000-0000-4000-8000-000000000011',
         'f1500000-0000-4000-8000-000000000011', 'wss://f15.cloud.test', 'wss://f15.auto.test');
  if (v->>'expire_le')::timestamptz is distinct from v_coupure then
    raise exception 'F15 ROUGE F11 : le jeton vit jusqu''a %, la coupure est a %', v->>'expire_le', v_coupure;
  end if;
  if (v->>'ttl_seconds')::int > 600 then
    raise exception 'F15 ROUGE F11 : ttl % s au-dela de la coupure', v->>'ttl_seconds';
  end if;
  if (v->>'coupure_a')::timestamptz is distinct from v_coupure
     or (v->>'fin_prevue_a')::timestamptz is distinct from
        (select ended_at from public.sessions where id = 'f150a000-0000-4000-8000-000000000011') then
    raise exception 'F15 ROUGE F11 : fin_prevue_a % et coupure_a % absentes ou fausses',
      v->>'fin_prevue_a', v->>'coupure_a';
  end if;
  raise notice 'F15 OK F11 : jeton borne a l''heure de la coupure, heures servies pour la seance';
end $$;

do $$
declare
  v jsonb;
  v_coupure timestamptz := (select ended_at + make_interval(mins => public.app_config_int('grace_after_end_minutes', 15))
                              from public.sessions where id = 'f150a000-0000-4000-8000-000000000012');
begin
  -- Une demi-seconde avant la coupure, un TTL d'une heure : le jeton expire
  -- a la coupure, pas une heure plus tard.
  v := public.autoriser_jeton_video('f150a000-0000-4000-8000-000000000012',
         'f1500000-0000-4000-8000-000000000012', 'wss://f15.cloud.test', 'wss://f15.auto.test');
  if (v->>'expire_le')::timestamptz is distinct from v_coupure
     or (v->>'ttl_seconds')::int > 1 then
    raise exception 'F15 ROUGE F12 : jeton jusqu''a % (ttl % s), la coupure est a %',
      v->>'expire_le', v->>'ttl_seconds', v_coupure;
  end if;
  -- A l'instant exact de la coupure, puis juste apres : refus net.
  update public.sessions set ended_at = now() - interval '15 minutes'
   where id = 'f150a000-0000-4000-8000-000000000012';
  begin
    perform public.autoriser_jeton_video('f150a000-0000-4000-8000-000000000012',
              'f1500000-0000-4000-8000-000000000012', 'wss://f15.cloud.test', 'wss://f15.auto.test');
    raise exception 'F15 ROUGE F12 : un jeton signe a l''instant de la coupure';
  exception when check_violation then
    if sqlerrm <> 'salle fermee' then
      raise exception 'F15 ROUGE F12 : refus inattendu a la coupure : %', sqlerrm;
    end if;
  end;
  update public.sessions set ended_at = now() - interval '15 minutes' - interval '1 millisecond'
   where id = 'f150a000-0000-4000-8000-000000000012';
  begin
    perform public.autoriser_jeton_video('f150a000-0000-4000-8000-000000000012',
              'f1500000-0000-4000-8000-000000000012', 'wss://f15.cloud.test', 'wss://f15.auto.test');
    raise exception 'F15 ROUGE F12 : un jeton signe apres la coupure';
  exception when check_violation then
    if sqlerrm <> 'salle fermee' then
      raise exception 'F15 ROUGE F12 : refus inattendu : %', sqlerrm;
    end if;
  end;
  raise notice 'F15 OK F12 : avant la coupure le jeton expire a la coupure ; a la coupure et apres, aucun jeton';
end $$;

-- F8 : les droits.
do $$
begin
  if has_function_privilege('anon', 'public.annoncer_fermeture_salle(text)', 'EXECUTE')
     or has_function_privilege('authenticated', 'public.annoncer_fermeture_salle(text)', 'EXECUTE')
     or has_function_privilege('anon', 'private.fermeture_salles_a_passer(timestamptz)', 'EXECUTE')
     or has_function_privilege('authenticated', 'private.fermeture_salles_a_passer(timestamptz)', 'EXECUTE') then
    raise exception 'F15 ROUGE F8 : une fonction est executable par un client';
  end if;
  if not has_function_privilege('service_role', 'public.annoncer_fermeture_salle(text)', 'EXECUTE') then
    raise exception 'F15 ROUGE F8 : la cle de service ne peut pas annoncer la fermeture';
  end if;
  raise notice 'F15 OK F8 : cle de service seule';
end $$;

rollback;
