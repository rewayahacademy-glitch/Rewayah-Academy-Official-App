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
--       la reponse porte fin_prevue_a et coupure_a (point 6) ; ttl entier,
--       arrondi vers le bas (10 min avant la coupure : 600 s pile) ;
--   F12 (arbitrage du 04/12 : la salle vit sur [ouverture, coupure[, et aucun
--       jeton ne dure moins d'une seconde entiere ; livekit-server-sdk fait
--       d'un ttl de 0 un jeton de six heures) : a coupure - 1,5 s et
--       coupure - 1 s, jeton d'une seconde qui expire a la coupure (jamais
--       arrondi au-dela) ; a coupure - 0,4 s, a la coupure et apres : refus
--       « salle fermee » ;
--   F13 l'observation d'un tuteur, budget presque epuise : une seconde
--       restante donne un jeton d'une seconde ; zero, un refus « quota
--       d'observation atteint » ; un budget large mais la coupure a 0,4 s :
--       « salle fermee », pas un refus de quota ;
--   F12b la derniere seconde avant la coupure, motif_refus_salle dit
--        « terminee », comme la garde du jeton (revue adverse finale, 9) ;
--   F14 un entretien : pas de coupure servie (coupure_a NULL), la fin prevue
--       servie, un jeton entier d'au moins une seconde ;
--   F15 la tache ne passe que sur [debut - 1 h, fin + depassement + 5 min] :
--       vrai a fin + 10, faux a fin + 21 (revue adverse du 04/12, G).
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
  if strpos(pg_get_functiondef('public.annoncer_fermeture_salle(text, text[])'::regprocedure),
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

-- F10b (revue finale du 04/12, point 8) : les identites que LiveKit voit
-- dans la salle recoivent leur sortie du serveur, meme sans entree inscrite
-- (webhook `participant_joined` perdu) ; une identite qui n'est pas un profil
-- est ignoree ; un second passage n'ecrit rien de plus.
do $$
declare
  v_n integer;
begin
  if exists (select 1 from public.session_events
              where session_id = 'f150a000-0000-4000-8000-00000000000a'
                and profile_id = 'f1500000-0000-4000-8000-000000000003') then
    raise exception 'F15 ROUGE F10b : le scenario suppose aucune ligne pour le second enseignant';
  end if;
  v_n := public.annoncer_fermeture_salle('f15-salle-a', array[
    'f1500000-0000-4000-8000-000000000003',   -- vu par LiveKit, aucune entree en base
    'f1500000-0000-4000-8000-000000000002',   -- deja sorti par le serveur
    'f1500000-0000-4000-8000-0000000000ff',   -- format juste, aucun profil
    'observateur-cache',                      -- pas un profil
    '']);
  if v_n <> 1 then
    raise exception 'F15 ROUGE F10b : % lignes ecrites au lieu d''une (le second enseignant)', v_n;
  end if;
  if not exists (select 1 from public.session_events
                  where session_id = 'f150a000-0000-4000-8000-00000000000a'
                    and profile_id = 'f1500000-0000-4000-8000-000000000003'
                    and event_type = 'left' and source = 'server') then
    raise exception 'F15 ROUGE F10b : la personne vue par LiveKit n''a pas sa sortie du serveur';
  end if;
  if public.annoncer_fermeture_salle('f15-salle-a', array[
       'f1500000-0000-4000-8000-000000000003']) <> 0 then
    raise exception 'F15 ROUGE F10b : le passage suivant ecrit une seconde sortie';
  end if;
  raise notice 'F15 OK F10b : chaque identite vue par LiveKit sort, une seule fois';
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
   now() - interval '75 minutes', now() - interval '15 minutes' + interval '1500 milliseconds',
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
  -- Dix minutes avant la coupure, un TTL d'une heure : 600 s pile, un entier.
  if v->'ttl_seconds' is distinct from '600'::jsonb then
    raise exception 'F15 ROUGE F11 : ttl % s, 600 attendues', v->>'ttl_seconds';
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
  v_ecart interval;
begin
  -- Une seconde et demie avant la coupure, un TTL d'une heure : le jeton
  -- vaut une seconde (arrondi vers le bas, jamais au-dela de la coupure) et
  -- expire a la coupure.
  v := public.autoriser_jeton_video('f150a000-0000-4000-8000-000000000012',
         'f1500000-0000-4000-8000-000000000012', 'wss://f15.cloud.test', 'wss://f15.auto.test');
  if (v->>'expire_le')::timestamptz is distinct from v_coupure
     or v->'ttl_seconds' is distinct from '1'::jsonb then
    raise exception 'F15 ROUGE F12 : a coupure - 1,5 s, jeton jusqu''a % (ttl % s), la coupure est a %',
      v->>'expire_le', v->>'ttl_seconds', v_coupure;
  end if;
  -- Une seconde avant la coupure : accorde, une seconde entiere.
  update public.sessions set ended_at = now() - interval '15 minutes' + interval '1 second'
   where id = 'f150a000-0000-4000-8000-000000000012';
  v_coupure := now() + interval '1 second';
  v := public.autoriser_jeton_video('f150a000-0000-4000-8000-000000000012',
         'f1500000-0000-4000-8000-000000000012', 'wss://f15.cloud.test', 'wss://f15.auto.test');
  if (v->>'expire_le')::timestamptz is distinct from v_coupure
     or v->'ttl_seconds' is distinct from '1'::jsonb then
    raise exception 'F15 ROUGE F12 : a coupure - 1 s, jeton jusqu''a % (ttl % s), la coupure est a %',
      v->>'expire_le', v->>'ttl_seconds', v_coupure;
  end if;
  -- 0,4 s avant la coupure, a l'instant exact, puis juste apres : refus net,
  -- jamais un jeton de zero seconde.
  foreach v_ecart in array array[interval '400 milliseconds', interval '0', interval '-1 millisecond'] loop
    update public.sessions set ended_at = now() - interval '15 minutes' + v_ecart
     where id = 'f150a000-0000-4000-8000-000000000012';
    begin
      v := public.autoriser_jeton_video('f150a000-0000-4000-8000-000000000012',
             'f1500000-0000-4000-8000-000000000012', 'wss://f15.cloud.test', 'wss://f15.auto.test');
      raise exception 'F15 ROUGE F12 : un jeton signe a coupure - % (ttl % s)', v_ecart, v->>'ttl_seconds';
    exception when check_violation then
      if sqlerrm <> 'salle fermee' then
        raise exception 'F15 ROUGE F12 : refus inattendu a coupure - % : %', v_ecart, sqlerrm;
      end if;
    end;
  end loop;
  raise notice 'F15 OK F12 : a coupure - 1,5 s et - 1 s, jeton d''une seconde qui expire a la coupure ; a - 0,4 s, a la coupure et apres, salle fermee';
end $$;

-- F12b (revue adverse finale du 04/12, point 9) : la derniere seconde avant
-- la coupure, le jeton est refuse (« salle fermee ») et le motif servi a
-- l'enseignant dit « terminee », jamais un refus generique (NULL) ; a
-- coupure - 1,5 s, la salle est ouverte et le motif est NULL.
do $$
declare
  v_ecart interval;
  v_motif jsonb;
begin
  update public.sessions set ended_at = now() - interval '15 minutes' + interval '1500 milliseconds'
   where id = 'f150a000-0000-4000-8000-000000000012';
  v_motif := public.motif_refus_salle('f150a000-0000-4000-8000-000000000012',
               'f1500000-0000-4000-8000-000000000012', null);
  if v_motif is not null then
    raise exception 'F15 ROUGE F12b : a coupure - 1,5 s, motif % au lieu de NULL (salle ouverte)', v_motif;
  end if;
  foreach v_ecart in array array[interval '1 second', interval '400 milliseconds', interval '0',
                                 interval '-1 millisecond'] loop
    update public.sessions set ended_at = now() - interval '15 minutes' + v_ecart
     where id = 'f150a000-0000-4000-8000-000000000012';
    v_motif := public.motif_refus_salle('f150a000-0000-4000-8000-000000000012',
                 'f1500000-0000-4000-8000-000000000012', null);
    if v_motif->>'motif' is distinct from 'terminee' then
      raise exception 'F15 ROUGE F12b : a coupure - %, motif % au lieu de terminee', v_ecart, v_motif;
    end if;
  end loop;
  raise notice 'F15 OK F12b : la derniere seconde avant la coupure, le motif dit terminee, comme la garde du jeton';
end $$;

-- F13 : un tuteur qui observe, budget presque epuise.
insert into auth.users (id, email) values
  ('f1500000-0000-4000-8000-000000000013', 'f15-t13@example.test'),
  ('f1500000-0000-4000-8000-0000000000f1', 'f15-tuteur@example.test'),
  ('f1500000-0000-4000-8000-0000000000c1', 'f15-enfant@example.test');
insert into public.households (id, timezone) values
  ('f150ffff-0000-4000-8000-000000000013', 'Europe/Paris');
insert into public.profiles
  (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
values
  ('f1500000-0000-4000-8000-000000000013', 'TEACH-F15-00013', 'teacher', null, 'Samir', 'Test', 'provisional_active', 'male'),
  ('f1500000-0000-4000-8000-0000000000f1', 'GUARD-F15-000F1', 'guardian',
   'f150ffff-0000-4000-8000-000000000013', 'Tuteur', 'Test', 'active', 'male'),
  ('f1500000-0000-4000-8000-0000000000c1', 'STUD-F15-0000C1', 'student',
   'f150ffff-0000-4000-8000-000000000013', 'Enfant', 'Test', 'active', 'male');
insert into public.teacher_profiles (profile_id, kyc_status) values
  ('f1500000-0000-4000-8000-000000000013', 'approved');
insert into public.app_config (key, value) values
  ('observation.activee', 'true'::jsonb),
  ('observation.ouverture_parents', 'true'::jsonb),
  ('observation.max_visits_per_session', '2'::jsonb),
  ('observation.max_seconds_per_visit', '120'::jsonb),
  ('observation.max_total_seconds', '240'::jsonb)
on conflict (key) do update set value = excluded.value;
insert into public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana)
values ('f150c1a5-0000-4000-8000-000000000013', 'f1500000-0000-4000-8000-000000000013',
        'enfant', 5, 'F15 classe',
        pg_catalog.date_part('isodow', pg_catalog.now() at time zone 'UTC' + interval '3 days')::smallint,
        9, 'UTC');
insert into public.groupe_membres (groupe_id, student_id) values
  ('f150c1a5-0000-4000-8000-000000000013', 'f1500000-0000-4000-8000-0000000000c1');
insert into public.sessions (id, teacher_id, started_at, ended_at, session_type, groupe_id, join_opens_at)
values ('f150a000-0000-4000-8000-000000000013', 'f1500000-0000-4000-8000-000000000013',
        now() - interval '30 minutes', now() + interval '30 minutes',
        'child', 'f150c1a5-0000-4000-8000-000000000013', now() - interval '40 minutes');

select set_config('request.jwt.claim.sub', 'f1500000-0000-4000-8000-0000000000f1', true);
select set_config('request.jwt.claims', pg_catalog.jsonb_build_object(
  'sub', 'f1500000-0000-4000-8000-0000000000f1',
  'app_metadata', pg_catalog.jsonb_build_object(
    'role', 'guardian', 'household_id', 'f150ffff-0000-4000-8000-000000000013'))::text, true);
set local role authenticated;
do $$
declare
  v jsonb;
begin
  v := public.entrer_observation('f150a000-0000-4000-8000-000000000013', 'guardian_observer');
  if not coalesce((v->>'autorise')::boolean, false) then
    raise exception 'F15 ROUGE F13 : le tuteur n''entre pas : %', v;
  end if;
end $$;
reset role;

do $$
declare
  v jsonb;
  v_coupure timestamptz;
begin
  -- 119 s deja vues sur 120 permises : une seconde restante, un jeton d'une
  -- seconde, jamais de zero.
  update public.guardian_session_visit set entered_at = now() - interval '119 seconds'
   where session_id = 'f150a000-0000-4000-8000-000000000013' and left_at is null;
  if (public.budget_observation('f150a000-0000-4000-8000-000000000013')->>'restant_secondes')::int <> 1 then
    raise exception 'F15 ROUGE F13 : budget % au lieu d''une seconde',
      public.budget_observation('f150a000-0000-4000-8000-000000000013');
  end if;
  v := public.autoriser_jeton_video('f150a000-0000-4000-8000-000000000013',
         'f1500000-0000-4000-8000-0000000000f1', 'wss://f15.cloud.test', 'wss://f15.auto.test');
  if v->'ttl_seconds' is distinct from '1'::jsonb
     or (v->>'expire_le')::timestamptz is distinct from now() + interval '1 second'
     or v->>'role' is distinct from 'guardian_observer' then
    raise exception 'F15 ROUGE F13 : une seconde restante donne % (ttl % s)', v->>'expire_le', v->>'ttl_seconds';
  end if;
  -- 120 s vues : plus rien, refus de quota.
  update public.guardian_session_visit set entered_at = now() - interval '120 seconds'
   where session_id = 'f150a000-0000-4000-8000-000000000013' and left_at is null;
  begin
    v := public.autoriser_jeton_video('f150a000-0000-4000-8000-000000000013',
           'f1500000-0000-4000-8000-0000000000f1', 'wss://f15.cloud.test', 'wss://f15.auto.test');
    raise exception 'F15 ROUGE F13 : un jeton signe sans budget (ttl % s)', v->>'ttl_seconds';
  exception when check_violation then
    if sqlerrm not like 'quota d''observation atteint%' then
      raise exception 'F15 ROUGE F13 : refus inattendu sans budget : %', sqlerrm;
    end if;
  end;
  -- Un budget large, mais la coupure dans 0,4 s : la salle est fermee, ce
  -- n'est pas le quota du tuteur.
  update public.guardian_session_visit set entered_at = now()
   where session_id = 'f150a000-0000-4000-8000-000000000013' and left_at is null;
  update public.sessions set ended_at = now() - interval '15 minutes' + interval '400 milliseconds'
   where id = 'f150a000-0000-4000-8000-000000000013';
  begin
    v := public.autoriser_jeton_video('f150a000-0000-4000-8000-000000000013',
           'f1500000-0000-4000-8000-0000000000f1', 'wss://f15.cloud.test', 'wss://f15.auto.test');
    raise exception 'F15 ROUGE F13 : un jeton de tuteur signe a coupure - 0,4 s (ttl % s)', v->>'ttl_seconds';
  exception when check_violation then
    if sqlerrm <> 'salle fermee' then
      raise exception 'F15 ROUGE F13 : a coupure - 0,4 s, refus % au lieu de salle fermee', sqlerrm;
    end if;
  end;
  -- La coupure dans 1 s, budget large : une seconde, a la coupure.
  update public.sessions set ended_at = now() - interval '15 minutes' + interval '1 second'
   where id = 'f150a000-0000-4000-8000-000000000013';
  v_coupure := now() + interval '1 second';
  v := public.autoriser_jeton_video('f150a000-0000-4000-8000-000000000013',
         'f1500000-0000-4000-8000-0000000000f1', 'wss://f15.cloud.test', 'wss://f15.auto.test');
  if v->'ttl_seconds' is distinct from '1'::jsonb
     or (v->>'expire_le')::timestamptz is distinct from v_coupure then
    raise exception 'F15 ROUGE F13 : tuteur a coupure - 1 s : % (ttl % s)', v->>'expire_le', v->>'ttl_seconds';
  end if;
  raise notice 'F15 OK F13 : tuteur, une seconde restante = jeton d''une seconde ; zero = quota atteint ; coupure a 0,4 s = salle fermee ; a 1 s = une seconde';
end $$;
select set_config('request.jwt.claims', '', true);
select set_config('request.jwt.claim.sub', '', true);

-- F14 : un entretien en cours ; un intervieweur demande son jeton.
do $$
declare
  v jsonb;
  v_fin timestamptz := now() + interval '20 minutes';
begin
  perform set_config('session_replication_role', 'replica', true);
  insert into public.sessions (id, teacher_id, started_at, ended_at, status, session_type)
  values ('f150a000-0000-4000-8000-000000000014', 'f1500000-0000-4000-8000-000000000003',
          now() - interval '10 minutes', v_fin, 'in_progress', 'entretien');
  insert into public.session_participants (session_id, profile_id, role) values
    ('f150a000-0000-4000-8000-000000000014', 'f1500000-0000-4000-8000-000000000003', 'intervieweur');
  perform set_config('session_replication_role', 'origin', true);
  v := public.autoriser_jeton_video('f150a000-0000-4000-8000-000000000014',
         'f1500000-0000-4000-8000-000000000003', 'wss://f15.cloud.test', 'wss://f15.auto.test');
  if not (v ? 'coupure_a') or v->'coupure_a' <> 'null'::jsonb then
    raise exception 'F15 ROUGE F14 : un entretien recoit une coupure : %', v->'coupure_a';
  end if;
  if (v->>'fin_prevue_a')::timestamptz is distinct from v_fin then
    raise exception 'F15 ROUGE F14 : fin prevue % au lieu de %', v->>'fin_prevue_a', v_fin;
  end if;
  if jsonb_typeof(v->'ttl_seconds') <> 'number' or (v->>'ttl_seconds')::numeric < 1
     or (v->>'ttl_seconds')::numeric <> floor((v->>'ttl_seconds')::numeric) then
    raise exception 'F15 ROUGE F14 : ttl % pour un entretien', v->>'ttl_seconds';
  end if;
  raise notice 'F15 OK F14 : entretien, coupure_a NULL, fin prevue servie, ttl % s entier', v->>'ttl_seconds';
end $$;

-- F15 : la fenetre de la tache, [debut - 1 h, fin + depassement + 5 min]
-- (revue adverse du 04/12, G). Un cours dans dix heures, seul dans cette
-- partie de la journee : on lit la fonction a des instants choisis.
insert into public.sessions (id, teacher_id, started_at, ended_at, status, session_type)
values ('f150a000-0000-4000-8000-000000000015', 'f1500000-0000-4000-8000-000000000003',
        now() + interval '10 hours', now() + interval '11 hours', 'planned', 'standard');
insert into public.session_video_route (session_id, provider, ws_url, room_name) values
  ('f150a000-0000-4000-8000-000000000015', 'cloud', 'wss://f15.cloud.test', 'f15-salle-g');
do $$
declare
  v_fin timestamptz := now() + interval '11 hours';
  v_debut timestamptz := now() + interval '10 hours';
  v_delai integer := public.app_config_int('grace_after_end_minutes', 15);
begin
  if private.fermeture_salles_a_passer(v_debut - interval '61 minutes') then
    raise exception 'F15 ROUGE F15 : la tache passe plus d''une heure avant le cours';
  end if;
  if not private.fermeture_salles_a_passer(v_debut - interval '59 minutes') then
    raise exception 'F15 ROUGE F15 : la tache ne passe pas une heure avant le cours';
  end if;
  if not private.fermeture_salles_a_passer(v_fin + interval '10 minutes') then
    raise exception 'F15 ROUGE F15 : la tache ne passe pas a fin + 10 min';
  end if;
  if not private.fermeture_salles_a_passer(v_fin + make_interval(mins => v_delai + 5)) then
    raise exception 'F15 ROUGE F15 : la tache ne passe pas a fin + depassement + 5 min';
  end if;
  if private.fermeture_salles_a_passer(v_fin + interval '21 minutes') and v_delai = 15 then
    raise exception 'F15 ROUGE F15 : la tache passe encore a fin + 21 min';
  end if;
  if private.fermeture_salles_a_passer(v_fin + make_interval(mins => v_delai + 5, secs => 1)) then
    raise exception 'F15 ROUGE F15 : la tache passe au-dela de fin + depassement + 5 min';
  end if;
  raise notice 'F15 OK F15 : la tache passe de debut - 1 h a fin + % min, plus apres (fin + 21 : non)', v_delai + 5;
end $$;

-- F8 : les droits.
do $$
begin
  if has_function_privilege('anon', 'public.annoncer_fermeture_salle(text, text[])', 'EXECUTE')
     or has_function_privilege('authenticated', 'public.annoncer_fermeture_salle(text, text[])', 'EXECUTE')
     or has_function_privilege('anon', 'private.fermeture_salles_a_passer(timestamptz)', 'EXECUTE')
     or has_function_privilege('authenticated', 'private.fermeture_salles_a_passer(timestamptz)', 'EXECUTE') then
    raise exception 'F15 ROUGE F8 : une fonction est executable par un client';
  end if;
  if not has_function_privilege('service_role', 'public.annoncer_fermeture_salle(text, text[])', 'EXECUTE') then
    raise exception 'F15 ROUGE F8 : la cle de service ne peut pas annoncer la fermeture';
  end if;
  raise notice 'F15 OK F8 : cle de service seule';
end $$;

rollback;
