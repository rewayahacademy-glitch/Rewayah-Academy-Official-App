-- La seance s'ouvre aussi au jeton video de l'enseignant effectif
-- (02/11/2026) : supabase/migrations/20261102800000_seance_ouverte_par_le_jeton.sql.
--
--   J1  le jeton seul ouvre la seance : `planned` -> `in_progress`, temps
--       paye ouvert, sans aucun webhook ;
--   J2  un second jeton ne change rien (pas de double ouverture, temps paye
--       inchange) ;
--   J3  le webhook de l'enseignant apres le jeton ne change rien, et la
--       presence est ecrite ;
--   J4  webhook d'abord, jeton ensuite : une seule ouverture ;
--   J5  le titulaire remplace n'obtient aucun jeton et n'ouvre rien ; le
--       remplacant ouvre ;
--   J6  le jeton d'un eleve n'ouvre rien ;
--   J7  une salle ouverte en avance (`join_opens_at` avancee) delivre le
--       jeton, mais n'ouvre pas la seance ;
--   J8  dans la fenetre d'entree mais avant l'heure : le jeton est delivre,
--       rien ne change d'etat (decision du pilote, 31/10) ;
--   J10 apres une arrivee de l'enseignant, `in_progress` -> `teacher_absent`
--       est refuse par la machine d'etats ;
--   J11 le titulaire ecarte a T+8 par l'absence automatique (A3,
--       20261102500000) ne recoit pas de jeton et n'ouvre rien ; le
--       remplacant ouvre la seance par son jeton ;
--   J9  la cloture : ouverte par le jeton sans arrivee -> `teacher_absent`,
--       jamais `tech_failure`, rien a payer ; ouverte avec arrivee -> `ended`.
--
-- Se rejoue sur un Postgres nu, apres stub_auth.sql et toutes les
-- migrations. Tout est annule a la fin. Un echec leve 'JT ROUGE : ...'.

begin;

insert into auth.users (id, email) values
  ('1e700000-0000-4000-8000-000000000001', 'jt-t1@example.test'),
  ('1e700000-0000-4000-8000-000000000002', 'jt-t2@example.test'),
  ('1e700000-0000-4000-8000-000000000003', 'jt-t3@example.test'),
  ('1e700000-0000-4000-8000-000000000004', 'jt-r@example.test'),
  ('1e700000-0000-4000-8000-000000000005', 'jt-eleve@example.test'),
  ('1e700000-0000-4000-8000-000000000006', 'jt-t6@example.test'),
  ('1e700000-0000-4000-8000-000000000007', 'jt-t7@example.test'),
  ('1e700000-0000-4000-8000-000000000008', 'jt-t8@example.test');

insert into public.households (id, timezone) values
  ('1e70ffff-0000-4000-8000-000000000001', 'Europe/Paris');

insert into public.profiles
  (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
values
  ('1e700000-0000-4000-8000-000000000001', 'TEACH-JT-000001', 'teacher', null, 'Hakim', 'Test', 'provisional_active', 'male'),
  ('1e700000-0000-4000-8000-000000000002', 'TEACH-JT-000002', 'teacher', null, 'Ilyas', 'Test', 'provisional_active', 'male'),
  ('1e700000-0000-4000-8000-000000000003', 'TEACH-JT-000003', 'teacher', null, 'Yusuf', 'Test', 'provisional_active', 'male'),
  ('1e700000-0000-4000-8000-000000000004', 'TEACH-JT-000004', 'teacher', null, 'Rachid', 'Test', 'provisional_active', 'male'),
  ('1e700000-0000-4000-8000-000000000006', 'TEACH-JT-000006', 'teacher', null, 'Anas', 'Test', 'provisional_active', 'male'),
  ('1e700000-0000-4000-8000-000000000007', 'TEACH-JT-000007', 'teacher', null, 'Idris', 'Test', 'provisional_active', 'male'),
  ('1e700000-0000-4000-8000-000000000008', 'TEACH-JT-000008', 'teacher', null, 'Zakaria', 'Test', 'provisional_active', 'male'),
  ('1e700000-0000-4000-8000-000000000005', 'STUD-JT-000005', 'student',
   '1e70ffff-0000-4000-8000-000000000001', 'Yanis', 'Test', 'active', 'male');

insert into public.teacher_profiles (profile_id, kyc_status) values
  ('1e700000-0000-4000-8000-000000000001', 'approved'),
  ('1e700000-0000-4000-8000-000000000002', 'approved'),
  ('1e700000-0000-4000-8000-000000000003', 'approved'),
  ('1e700000-0000-4000-8000-000000000004', 'approved'),
  ('1e700000-0000-4000-8000-000000000006', 'approved'),
  ('1e700000-0000-4000-8000-000000000007', 'approved'),
  ('1e700000-0000-4000-8000-000000000008', 'approved');

-- La classe de f (l'absence automatique ne lit que les seances d'une classe).
insert into public.groupes
  (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana)
values ('1e70c000-0000-4000-8000-000000000007', '1e700000-0000-4000-8000-000000000007',
        'adulte', 6, 'JT Classe F', 1, 6, 'Europe/Paris');

insert into public.student_profiles (profile_id, student_type, interface_mode, camera_policy)
values ('1e700000-0000-4000-8000-000000000005', 'minor', 'standard', 'forbidden');

-- Horloge : une classe active avec son enseignant recoit, a sa creation, ses
-- prochaines seances hebdomadaires (tc_materialiser_apres_creation_groupe). Selon
-- l'heure a laquelle la CI tourne, l'une d'elles chevauche une seance que ce scenario
-- fixe a now() + ... (sessions_no_teacher_overlap, 23P01) : il echouait a certains
-- creneaux de la semaine. Il pose ses propres seances ; celles de l'horaire recurrent
-- n'ont rien a faire ici et se retirent, ce qui le rend independant de l'heure sans
-- changer un seul de ses controles (meme correction que scenarios_fn025_motif_refus_salle).
DELETE FROM public.sessions
 WHERE groupe_id IN ('1e70c000-0000-4000-8000-000000000007');

-- a : t1, commencee il y a 2 min (J1, J2, J3, J6) ;
-- b : t2, commencee il y a 2 min (J4) ;
-- c : t3, remplace par r, commencee il y a 1 min (J5, J9) ;
-- d : t1, dans 3 jours, `join_opens_at` avancee (J7 : depuis C1-FENETRE, elle n'ouvre plus la salle) ;
-- e : t6, dans 4 min, salle deja ouverte (J8 ; la salle d'un cours ouvre 5 min avant, C1-FENETRE) ;
-- f : t7, commencee il y a 9 min, titulaire jamais entre (J11).
insert into public.sessions (id, teacher_id, started_at, ended_at, status, join_opens_at)
values
  ('1e70a000-0000-4000-8000-00000000000a', '1e700000-0000-4000-8000-000000000001',
   now() - interval '2 minutes', now() + interval '58 minutes', 'planned', null),
  ('1e70a000-0000-4000-8000-00000000000b', '1e700000-0000-4000-8000-000000000002',
   now() - interval '2 minutes', now() + interval '58 minutes', 'planned', null),
  ('1e70a000-0000-4000-8000-00000000000c', '1e700000-0000-4000-8000-000000000003',
   now() - interval '1 minute', now() + interval '59 minutes', 'planned', null),
  ('1e70a000-0000-4000-8000-00000000000e', '1e700000-0000-4000-8000-000000000006',
   now() + interval '4 minutes', now() + interval '64 minutes', 'planned', null),
  ('1e70a000-0000-4000-8000-00000000000d', '1e700000-0000-4000-8000-000000000001',
   now() + interval '3 days', now() + interval '3 days 1 hour', 'planned', now() - interval '1 hour');

insert into public.sessions (id, teacher_id, groupe_id, started_at, ended_at, status)
values ('1e70a000-0000-4000-8000-00000000000f', '1e700000-0000-4000-8000-000000000007',
        '1e70c000-0000-4000-8000-000000000007',
        now() - interval '9 minutes', now() + interval '51 minutes', 'planned');

insert into public.session_participants (session_id, profile_id, role) values
  ('1e70a000-0000-4000-8000-00000000000a', '1e700000-0000-4000-8000-000000000005', 'student');

insert into public.remplacements_seance
  (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence)
values
  ('1e70a000-0000-4000-8000-00000000000c', 'remplacement_pris',
   '1e700000-0000-4000-8000-000000000003', '1e700000-0000-4000-8000-000000000004',
   '1e700000-0000-4000-8000-000000000004', '1e70e000-0000-4000-8000-000000000001');

create function pg_temp.statut(p uuid) returns public.session_status language sql as
  $$ select status from public.sessions where id = p $$;
create function pg_temp.debut_paye(p uuid) returns timestamptz language sql as
  $$ select finance_started_at from public.sessions where id = p $$;
create function pg_temp.jeton(p_seance uuid, p_profil uuid) returns jsonb language sql as
  $$ select public.autoriser_jeton_video(p_seance, p_profil, 'wss://jt.cloud.test', 'wss://jt.auto.test') $$;
create function pg_temp.salle(p uuid) returns text language sql as
  $$ select room_name from public.session_video_route where session_id = p $$;

-- J6 d'abord : l'eleve demande son jeton avant l'enseignant.
do $$
begin
  if pg_temp.jeton('1e70a000-0000-4000-8000-00000000000a',
                   '1e700000-0000-4000-8000-000000000005')->>'role' <> 'student' then
    raise exception 'JT ROUGE J6 : jeton eleve non delivre';
  end if;
  if pg_temp.statut('1e70a000-0000-4000-8000-00000000000a') <> 'planned' then
    raise exception 'JT ROUGE J6 : le jeton d''un eleve a ouvert la seance';
  end if;
  raise notice 'JT OK J6 : le jeton d''un eleve n''ouvre rien';
end $$;

-- J1 : le jeton seul, sans aucun webhook.
do $$
begin
  if pg_temp.jeton('1e70a000-0000-4000-8000-00000000000a',
                   '1e700000-0000-4000-8000-000000000001')->>'role' <> 'teacher' then
    raise exception 'JT ROUGE J1 : jeton enseignant non delivre';
  end if;
  if pg_temp.statut('1e70a000-0000-4000-8000-00000000000a') <> 'in_progress' then
    raise exception 'JT ROUGE J1 : attendu in_progress, lu %',
      pg_temp.statut('1e70a000-0000-4000-8000-00000000000a');
  end if;
  if pg_temp.debut_paye('1e70a000-0000-4000-8000-00000000000a') is null then
    raise exception 'JT ROUGE J1 : temps paye non ouvert';
  end if;
  if exists (select 1 from public.livekit_webhook_deliveries d
              where d.room_name = pg_temp.salle('1e70a000-0000-4000-8000-00000000000a')) then
    raise exception 'JT ROUGE J1 : un webhook a ete recu, la preuve ne vaut pas';
  end if;
  raise notice 'JT OK J1 : le jeton seul ouvre la seance';
end $$;

-- J2 et J3.
do $$
declare
  v_debut timestamptz := pg_temp.debut_paye('1e70a000-0000-4000-8000-00000000000a');
begin
  perform pg_temp.jeton('1e70a000-0000-4000-8000-00000000000a',
                        '1e700000-0000-4000-8000-000000000001');
  if pg_temp.statut('1e70a000-0000-4000-8000-00000000000a') <> 'in_progress'
     or pg_temp.debut_paye('1e70a000-0000-4000-8000-00000000000a') is distinct from v_debut then
    raise exception 'JT ROUGE J2 : un second jeton a change la seance';
  end if;
  raise notice 'JT OK J2 : un second jeton ne rouvre rien';

  if not public.enregistrer_webhook_livekit('evt_jt_1', 'participant_joined',
       pg_temp.salle('1e70a000-0000-4000-8000-00000000000a'),
       '1e700000-0000-4000-8000-000000000001', now(), '{}'::jsonb) then
    raise exception 'JT ROUGE J3 : presence de l''enseignant non ecrite';
  end if;
  if pg_temp.statut('1e70a000-0000-4000-8000-00000000000a') <> 'in_progress'
     or pg_temp.debut_paye('1e70a000-0000-4000-8000-00000000000a') is distinct from v_debut then
    raise exception 'JT ROUGE J3 : le webhook apres le jeton a change la seance';
  end if;
  if exists (select 1 from public.livekit_webhook_deliveries
              where event_id = 'evt_jt_1' and detail ? 'statut_seance_erreur') then
    raise exception 'JT ROUGE J3 : le webhook a tente une seconde ouverture';
  end if;
  raise notice 'JT OK J3 : webhook apres jeton, une seule ouverture';
end $$;

-- J4 : webhook d'abord, jeton ensuite.
do $$
declare
  v_debut timestamptz;
begin
  perform r.room_name from public.video_route_de_seance(
    '1e70a000-0000-4000-8000-00000000000b', 'wss://jt.cloud.test', 'wss://jt.auto.test') r;
  perform public.enregistrer_webhook_livekit('evt_jt_2', 'participant_joined',
    pg_temp.salle('1e70a000-0000-4000-8000-00000000000b'),
    '1e700000-0000-4000-8000-000000000002', now(), '{}'::jsonb);
  v_debut := pg_temp.debut_paye('1e70a000-0000-4000-8000-00000000000b');
  if pg_temp.statut('1e70a000-0000-4000-8000-00000000000b') <> 'in_progress' or v_debut is null then
    raise exception 'JT ROUGE J4 : le webhook n''a pas ouvert la seance';
  end if;
  perform pg_temp.jeton('1e70a000-0000-4000-8000-00000000000b',
                        '1e700000-0000-4000-8000-000000000002');
  if pg_temp.statut('1e70a000-0000-4000-8000-00000000000b') <> 'in_progress'
     or pg_temp.debut_paye('1e70a000-0000-4000-8000-00000000000b') is distinct from v_debut then
    raise exception 'JT ROUGE J4 : le jeton apres le webhook a change la seance';
  end if;
  raise notice 'JT OK J4 : jeton apres webhook, une seule ouverture';
end $$;

-- J5 : remplacant, puis titulaire remplace. A3-bis (decision du directeur du
-- 03/11/2026) : c'est l'ENTREE qui ferme la porte ; le remplacant entre le
-- premier, le titulaire est ensuite refuse.
do $$
begin
  if pg_temp.jeton('1e70a000-0000-4000-8000-00000000000c',
                   '1e700000-0000-4000-8000-000000000004')->>'role' <> 'teacher' then
    raise exception 'JT ROUGE J5 : le remplacant n''a pas de jeton enseignant';
  end if;
  if pg_temp.statut('1e70a000-0000-4000-8000-00000000000c') <> 'in_progress' then
    raise exception 'JT ROUGE J5 : le jeton du remplacant n''a pas ouvert la seance';
  end if;
  begin
    perform pg_temp.jeton('1e70a000-0000-4000-8000-00000000000c',
                          '1e700000-0000-4000-8000-000000000003');
    raise exception 'JT ROUGE J5 : le titulaire remplace a obtenu un jeton apres l''entree du remplacant';
  exception when insufficient_privilege then
    null;
  end;
  raise notice 'JT OK J5 : le remplacant entre et ouvre, le titulaire est ensuite refuse';
end $$;

-- J7 : `join_opens_at` avancee, seance dans 3 jours. Depuis C1-FENETRE (03/12/2026), la salle d'un
-- cours n'ouvre jamais plus de 5 minutes avant son debut : le jeton est refuse.
do $$
declare v_refus text;
begin
  begin
    perform pg_temp.jeton('1e70a000-0000-4000-8000-00000000000d',
                          '1e700000-0000-4000-8000-000000000001');
  exception when others then
    v_refus := sqlerrm;
  end;
  if v_refus is distinct from 'salle pas encore ouverte' then
    raise exception 'JT ROUGE J7 : salle ouverte trois jours avant (refus : %)', v_refus;
  end if;
  if pg_temp.statut('1e70a000-0000-4000-8000-00000000000d') <> 'planned'
     or pg_temp.debut_paye('1e70a000-0000-4000-8000-00000000000d') is not null then
    raise exception 'JT ROUGE J7 : seance ouverte trois jours avant son debut';
  end if;
  raise notice 'JT OK J7 : jamais d''ouverture hors de la fenetre normale';
end $$;

-- J8 : dans la fenetre d'entree, avant l'heure.
do $$
begin
  if pg_temp.jeton('1e70a000-0000-4000-8000-00000000000e',
                   '1e700000-0000-4000-8000-000000000006')->>'role' <> 'teacher' then
    raise exception 'JT ROUGE J8 : jeton non delivre dans la fenetre d''entree';
  end if;
  if pg_temp.statut('1e70a000-0000-4000-8000-00000000000e') <> 'planned'
     or pg_temp.debut_paye('1e70a000-0000-4000-8000-00000000000e') is not null then
    raise exception 'JT ROUGE J8 : la seance a change d''etat avant l''heure (%)',
      pg_temp.statut('1e70a000-0000-4000-8000-00000000000e');
  end if;
  raise notice 'JT OK J8 : avant l''heure, le jeton ne change rien';
end $$;

-- J11 : titulaire ecarte a T+8, puis remplacant. Depuis A3-bis
-- (20261105700000), le titulaire n'est ecarte que si un remplacant est pret :
-- l'enseignant 8 s'est declare pret pendant la pre-alerte ; la seance a ete
-- creee la veille (pas « creee tard »).
update public.sessions set created_at = now() - interval '1 day'
 where id = '1e70a000-0000-4000-8000-00000000000f';
insert into public.remplacements_preparation (session_id, evenement) values
  ('1e70a000-0000-4000-8000-00000000000f', 'pre_alerte');
insert into public.remplacements_preparation (session_id, evenement, enseignant_id) values
  ('1e70a000-0000-4000-8000-00000000000f', 'pret', '1e700000-0000-4000-8000-000000000008');
do $$
declare
  v_passage jsonb;
begin
  v_passage := private.remplacement_auto_passer(now());
  -- A3-bis : absence et prise posees ensemble ; le titulaire est ecarte par
  -- la prise (c29), le refus du jeton ci-dessous le prouve.
  if not exists (select 1 from public.remplacements_seance
                  where session_id = '1e70a000-0000-4000-8000-00000000000f'
                    and evenement = 'absence_declaree' and origine = 'auto') then
    raise exception 'JT ROUGE J11 : absence automatique non posee (%)', v_passage;
  end if;
  if pg_temp.statut('1e70a000-0000-4000-8000-00000000000f') <> 'planned'
     or pg_temp.debut_paye('1e70a000-0000-4000-8000-00000000000f') is not null then
    raise exception 'JT ROUGE J11 : la prise a ouvert la seance (%)',
      pg_temp.statut('1e70a000-0000-4000-8000-00000000000f');
  end if;
  -- A3-bis : la prise par l'enseignant pret est posee par le meme passage.
  if not exists (select 1 from public.remplacements_seance
                  where session_id = '1e70a000-0000-4000-8000-00000000000f'
                    and evenement = 'remplacement_pris'
                    and enseignant_remplacant_id = '1e700000-0000-4000-8000-000000000008') then
    raise exception 'JT ROUGE J11 : la prise par l''enseignant pret n''est pas posee (%)', v_passage;
  end if;
  if pg_temp.jeton('1e70a000-0000-4000-8000-00000000000f',
                   '1e700000-0000-4000-8000-000000000008')->>'role' <> 'teacher' then
    raise exception 'JT ROUGE J11 : le remplacant n''a pas de jeton enseignant';
  end if;
  if pg_temp.statut('1e70a000-0000-4000-8000-00000000000f') <> 'in_progress' then
    raise exception 'JT ROUGE J11 : le jeton du remplacant n''a pas ouvert la seance (%)',
      pg_temp.statut('1e70a000-0000-4000-8000-00000000000f');
  end if;
  -- A3-bis (03/11/2026) : le remplacant est entre le premier ; le titulaire
  -- est ensuite refuse.
  begin
    perform pg_temp.jeton('1e70a000-0000-4000-8000-00000000000f',
                          '1e700000-0000-4000-8000-000000000007');
    raise exception 'JT ROUGE J11 : le titulaire a obtenu un jeton apres l''entree du remplacant';
  exception when insufficient_privilege then
    null;
  end;
  raise notice 'JT OK J11 : titulaire ecarte a T+8 sans jeton ni ouverture, le remplacant ouvre';
end $$;

-- J10 : l'enseignant de a est entre (J3) : pas d'absence possible.
do $$
begin
  begin
    update public.sessions set status = 'teacher_absent'
     where id = '1e70a000-0000-4000-8000-00000000000a';
    raise exception 'JT ROUGE J10 : absence posee apres l''arrivee de l''enseignant';
  exception when raise_exception then
    if sqlerrm not like 'transition de session non autoris%' then raise; end if;
  end;
  raise notice 'JT OK J10 : apres une arrivee, l''absence est refusee';
end $$;

-- J9 : cloture trois heures plus tard.
do $$
declare
  v_bilan jsonb;
begin
  v_bilan := private.ses_cloturer_seances_echues(now() + interval '3 hours');
  if pg_temp.statut('1e70a000-0000-4000-8000-00000000000c') <> 'teacher_absent' then
    raise exception 'JT ROUGE J9 : ouverte par le jeton sans arrivee, lu % au lieu de teacher_absent',
      pg_temp.statut('1e70a000-0000-4000-8000-00000000000c');
  end if;
  if exists (select 1 from public.tresorerie_mouvements m
              where m.source_type = 'prestation'
                and m.source_id = '1e70a000-0000-4000-8000-00000000000c') then
    raise exception 'JT ROUGE J9 : une seance sans enseignant a ete payee';
  end if;
  if pg_temp.statut('1e70a000-0000-4000-8000-00000000000a') <> 'ended'
     or pg_temp.statut('1e70a000-0000-4000-8000-00000000000b') <> 'ended' then
    raise exception 'JT ROUGE J9 : seance tenue mal close (%, %)',
      pg_temp.statut('1e70a000-0000-4000-8000-00000000000a'),
      pg_temp.statut('1e70a000-0000-4000-8000-00000000000b');
  end if;
  if (v_bilan->>'tech_failure')::int <> 0 then
    raise exception 'JT ROUGE J9 : la cloture a produit tech_failure : %', v_bilan;
  end if;
  raise notice 'JT OK J9 : jeton sans arrivee -> teacher_absent, rien a payer ; arrivee -> ended';
end $$;

rollback;

select 'scenarios_seance_ouverte_jeton : 11 controles verts' as resultat;
