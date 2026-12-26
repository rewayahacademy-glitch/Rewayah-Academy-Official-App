-- VISITE-PARENT-SERVEUR (25/12/2026). Le budget d'une visite se compte pour la
-- personne nommee, et le jeton d'un parent exige une visite ouverte.
--
-- En cas de doute (budget illisible, visite fermee), aucun jeton : la visite se
-- refuse. Tout se passe dans la seule branche `guardian_observer` : l'eleve,
-- l'enseignant, la direction et le controle n'en lisent rien.
--
-- Rejouable. Aucun mot d'effacement. Aucune table touchee.

do $garde$
declare
  v_budget text;
  v_jeton  text;
begin
  -- Sans commentaires ni espaces : la production porte la meme logique, avec
  -- moins de commentaires que le depot.
  select md5(regexp_replace(regexp_replace(p.prosrc, '--[^\n]*', '', 'g'), '\s+', '', 'g'))
    into v_budget from pg_catalog.pg_proc p
   where p.oid = 'public.budget_observation(uuid)'::regprocedure;
  if v_budget not in ('8d8bb8a7679293b7d8d5f09d981c19f0', '1591b05a7b1f76f8f38c7f182688ac57') then
    raise exception 'budget_observation a change (%), rien n''est remplace', v_budget;
  end if;
  select md5(p.prosrc) into v_jeton from pg_catalog.pg_proc p
   where p.oid = 'public.autoriser_jeton_video(uuid,uuid,text,text)'::regprocedure;
  if v_jeton not in ('837f56640b14e99b6ceaaf137b849d63', 'cf3552ea42a785974a635cfa3904ef76') then
    raise exception 'autoriser_jeton_video a change (%), rien n''est remplace', v_jeton;
  end if;
end $garde$;

-- Le calcul d'avant, mot pour mot ; seule la personne est nommee.
create or replace function private.budget_observation_de(p_session_id uuid, p_observateur uuid)
returns jsonb
language plpgsql
stable security definer
set search_path to ''
as $function$
declare
  v_seance  public.sessions%rowtype;
  v_pol     jsonb;
  v_ttl     int;
  v_visites int;
  v_temps   int;
  v_max_v   int;
  v_max_t   int;
  v_max_pv  int;
  v_ouverte int;
  v_reste_t int;
  v_reste_v int;
  v_restant int;
  v_peut    boolean;
  v_motif   text;
begin
  select * into v_seance from public.sessions s
   where s.id = p_session_id and s.deleted_at is null;
  if not found then
    return jsonb_build_object('peut_entrer', false, 'motif_refus', 'seance_non_active');
  end if;

  v_pol   := public.politique_observation_effective(v_seance.groupe_id);
  v_max_v := (v_pol->>'max_visits_per_session')::int;
  v_max_t := (v_pol->>'max_total_observation_seconds')::int;
  v_max_pv := (v_pol->>'max_seconds_per_visit')::int;

  select vc.token_ttl_seconds into v_ttl from public.video_config vc where vc.id;
  v_ttl := coalesce(v_ttl, 300);

  select count(*) into v_visites
    from public.guardian_session_visit v
   where v.session_id = p_session_id
     and v.observateur_profile_id = p_observateur
     and v.role = 'guardian_observer';
  select coalesce(sum(
    case
      when v.left_at is not null
        then coalesce(v.duration_seconds, extract(epoch from (v.left_at - v.entered_at))::int)
      when now() - v.entered_at >= make_interval(secs => v_ttl) then v_ttl
      else extract(epoch from (now() - v.entered_at))::int
    end
  ), 0) into v_temps
    from public.guardian_session_visit v
   where v.session_id = p_session_id
     and v.observateur_profile_id = p_observateur
     and v.role = 'guardian_observer';
  select case
           when now() - v.entered_at >= make_interval(secs => v_ttl) then v_ttl
           else extract(epoch from (now() - v.entered_at))::int
         end
    into v_ouverte
    from public.guardian_session_visit v
   where v.session_id = p_session_id
     and v.observateur_profile_id = p_observateur
     and v.role = 'guardian_observer'
     and v.left_at is null
   order by v.entered_at desc
   limit 1;

  v_reste_t := greatest(0, v_max_t - v_temps);
  v_reste_v := case
                 when v_max_pv is null then v_reste_t
                 else greatest(0, v_max_pv - coalesce(v_ouverte, 0))
               end;
  v_restant := least(v_reste_t, v_reste_v);
  if not (v_pol->>'observation_activee')::boolean then
    v_peut := false; v_motif := 'policy_desactivee';
  elsif v_ouverte is null and v_visites >= v_max_v then
    v_peut := false; v_motif := 'quota_visites_atteint';
  elsif v_restant <= 0 then
    v_peut := false; v_motif := 'temps_epuise';
  else
    v_peut := true; v_motif := null;
  end if;

  return jsonb_build_object(
    'policy_version', v_pol->>'policy_version',
    'visites_utilisees', v_visites,
    'visites_max', v_max_v,
    'temps_consomme_secondes', v_temps,
    'temps_total_max_secondes', v_max_t,
    'restant_secondes', v_restant,
    'visite_en_cours', (v_ouverte is not null),
    'peut_entrer', v_peut,
    'motif_refus', v_motif
  );
end;
$function$;
revoke all on function private.budget_observation_de(uuid, uuid) from public, anon, authenticated;

-- L'application lit toujours son propre budget, et lui seul.
create or replace function public.budget_observation(p_session_id uuid)
returns jsonb
language sql
stable security definer
set search_path to ''
as $function$ select private.budget_observation_de(p_session_id, auth.uid()) $function$;
revoke all on function public.budget_observation(uuid) from public, anon;
grant execute on function public.budget_observation(uuid) to authenticated, service_role;

do $jeton$
declare
  v_def  text := pg_catalog.pg_get_functiondef('public.autoriser_jeton_video(uuid,uuid,text,text)'::regprocedure);
  v_neuf text;
  v_a constant text := $a$    v_budget := public.budget_observation(p_session_id);
    if not (v_budget->>'peut_entrer')::boolean then
      raise exception 'quota d''observation atteint : %', v_budget->>'motif_refus'
        using errcode = 'check_violation';
    end if;
$a$;
  v_b constant text := $b$    v_budget := private.budget_observation_de(p_session_id, p_profile_id);
    if (v_budget->>'peut_entrer')::boolean is distinct from true
       or (v_budget->>'visite_en_cours')::boolean is distinct from true then
      raise exception 'quota d''observation atteint : %',
        coalesce(v_budget->>'motif_refus', 'aucune visite ouverte')
        using errcode = 'check_violation';
    end if;
$b$;
begin
  if pg_catalog.strpos(v_def, v_b) > 0 then
    return;
  end if;
  v_neuf := pg_catalog.replace(v_def, v_a, v_b);
  if v_neuf = v_def
     or pg_catalog.length(v_neuf) <> pg_catalog.length(v_def) - pg_catalog.length(v_a) + pg_catalog.length(v_b) then
    raise exception 'autoriser_jeton_video : ancre absente ou double';
  end if;
  execute v_neuf;
end $jeton$;
revoke all on function public.autoriser_jeton_video(uuid, uuid, text, text) from public, anon, authenticated;
grant execute on function public.autoriser_jeton_video(uuid, uuid, text, text) to service_role;

do $preuve$
begin
  if (select md5(p.prosrc) from pg_catalog.pg_proc p
       where p.oid = 'public.autoriser_jeton_video(uuid,uuid,text,text)'::regprocedure) <> 'cf3552ea42a785974a635cfa3904ef76'
     or has_function_privilege('authenticated', 'private.budget_observation_de(uuid,uuid)', 'execute')
     or has_function_privilege('authenticated', 'public.autoriser_jeton_video(uuid,uuid,text,text)', 'execute')
     or not has_function_privilege('authenticated', 'public.budget_observation(uuid)', 'execute') then
    raise exception 'visite du parent : installation incomplete';
  end if;
end $preuve$;
