#!/bin/bash
# SALLE-1A : donnees du banc LOCAL. Un eleve adulte (demonstration), une classe
# d'adultes de l'enseignant de test, une seance ouverte maintenant (debut dans
# 5 minutes ou deja commence). Pur SQL local ; rejouable. Les inscriptions par
# l'interface (parcours 2 a 4) ne suivent plus les ecrans actuels : on amorce.
# Usage : salle_1a_donnees.sh [debut_en_minutes (defaut -3)] [duree_minutes (defaut 90)]
set -euo pipefail
TRAVAIL="${E2E_TRAVAIL:-/tmp/e2e-pile}"
DB=$(grep '^DB_URL=' "$TRAVAIL/statut.env" | cut -d'"' -f2)
case "$DB" in postgresql://*@127.0.0.1:*) ;; *) echo "refus : base non locale"; exit 1 ;; esac
DEBUT="${1:--3}"; DUREE="${2:-90}"
ID=$(psql "$DB" -Atq -v c=e2e-adulte-1a@example.com -v mdp=E2E-motdepasse-2026 <<'SQL'
with existant as (select id from auth.users where email = :'c'),
nouveau as (
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password,
    email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
    confirmation_token, recovery_token, email_change_token_new, email_change)
  select '00000000-0000-0000-0000-000000000000', gen_random_uuid(), 'authenticated',
    'authenticated', :'c', extensions.crypt(:'mdp', extensions.gen_salt('bf')), now(),
    '{"provider":"email","providers":["email"]}', '{}', now(), now(), '', '', '', ''
  where not exists (select 1 from existant) returning id),
ident as (
  insert into auth.identities (id, user_id, provider_id, identity_data, provider, created_at, updated_at, last_sign_in_at)
  select gen_random_uuid(), n.id, n.id::text, jsonb_build_object('sub', n.id::text, 'email', :'c', 'email_verified', true),
    'email', now(), now(), now() from nouveau n returning user_id)
select id from nouveau union all select id from existant;
SQL
)
echo "adulte auth id: $ID"
if [ -z "$(psql "$DB" -Atc "select 1 from public.profiles where id='$ID'")" ]; then
psql "$DB" -v ON_ERROR_STOP=1 -q <<SQL >/dev/null
set role authenticated;
select set_config('request.jwt.claim.sub', '$ID', false);
select set_config('request.jwt.claims', '{"sub":"$ID","role":"authenticated"}', false);
select id from public.inscrire_titulaire('moi', 'Adulte', 'Apprenant', 'male'::public.gender, 'Europe/Paris', true, null, null, 'fr', null);
SQL
fi

psql "$DB" -v ON_ERROR_STOP=1 -q <<SQL
-- Admission : la direction accepte la candidature de l'eleve adulte.
do \$\$
declare v_cand uuid; v_adm uuid; v_ver int;
begin
  select id, version into v_cand, v_ver from public.candidatures where profile_id = '$ID' and type_code = 'eleve_adulte';
  select id into v_adm from auth.users where email = 'e2e-direction@example.com';
  if (select account_status from public.profiles where id = '$ID') <> 'active' then
    perform set_config('request.jwt.claim.sub', v_adm::text, true);
    perform set_config('request.jwt.claims', '{"sub":"' || v_adm || '","role":"authenticated","app_metadata":{"role":"admin"}}', true);
    set local role authenticated;
    perform public.accepter_admission(v_cand, v_ver, 'e2e-1a-adulte-' || v_ver);
    reset role;
  end if;
end \$\$;
SQL
PROF=$(psql "$DB" -Atc "select id from auth.users where email='e2e-enseignant@example.com'")
ADM=$(psql "$DB" -Atc "select id from auth.users where email='e2e-direction@example.com'")
psql "$DB" -v ON_ERROR_STOP=1 -q <<SQL
update public.teacher_profiles set timezone_iana = 'Europe/Paris' where profile_id = '$PROF';
update public.groupe_membres set left_at = now(), left_by = '$ADM', left_reason = 'E2E : nettoyage' where left_at is null and student_id = '$ID';
update public.groupes set ended_at = now(), ended_by = '$ADM', end_reason = 'E2E : nettoyage' where libelle like 'E2E %' and ended_at is null;
update public.sessions set status = 'canceled' where deleted_at is null and teacher_id = '$PROF' and status in ('planned','preflight');
update public.sessions set status = 'ended' where deleted_at is null and teacher_id = '$PROF' and status = 'in_progress';
update public.sessions set deleted_at = now() where deleted_at is null and teacher_id = '$PROF' and status in ('canceled','ended');
with g as (
  insert into public.groupes (teacher_id, type_public, seuil_max, libelle, weekday, hour_local, minute_local, timezone_iana, genre_public)
  values ('$PROF', 'adulte', 6, 'E2E Classe adultes salle 1A',
    extract(isodow from (now() at time zone 'Europe/Paris'))::int,
    extract(hour from ((now() + interval '$DEBUT minutes') at time zone 'Europe/Paris'))::int,
    (floor(extract(minute from ((now() + interval '$DEBUT minutes') at time zone 'Europe/Paris')) / 15) * 15)::int,
    'Europe/Paris', 'hommes') returning id)
insert into public.groupe_membres (groupe_id, student_id) select id, '$ID' from g;
update public.sessions set started_at = x.debut, ended_at = x.debut + interval '$DUREE minutes', join_opens_at = x.debut - interval '20 minutes'
from (select s.id, (((now() + interval '$DEBUT minutes') at time zone 'Europe/Paris')::date
        + make_time(g.hour_local, g.minute_local, 0)) at time zone 'Europe/Paris' as debut
      from public.sessions s join public.groupes g on g.id = s.groupe_id
      where g.libelle = 'E2E Classe adultes salle 1A' and g.ended_at is null and s.deleted_at is null
      order by s.started_at limit 1) x
where public.sessions.id = x.id;
SQL
psql "$DB" -Atc "select s.id, s.started_at, s.ended_at, s.status, g.libelle from public.sessions s join public.groupes g on g.id=s.groupe_id where s.deleted_at is null order by s.created_at desc limit 1"
