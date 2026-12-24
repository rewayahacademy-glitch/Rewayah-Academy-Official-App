#!/bin/bash
# Amorce LOCALE du remplacement de bout en bout : le collegue et l'enfant peuvent se connecter,
# les titres sont poses. Apres pile.sh et amorcer.sh, sur une base qui a la classe
# d'essai « An-Nour » (un parent et son enfant). Idempotente.
set -euo pipefail
DB_URL=$(grep '^DB_URL=' "${E2E_TRAVAIL:-/tmp/e2e-pile}/statut.env" | cut -d'"' -f2)
case "$DB_URL" in postgresql://*@127.0.0.1:*) ;; *) echo "refus : base non locale"; exit 1 ;; esac
psql "$DB_URL" -v ON_ERROR_STOP=1 -q -v mdp="${E2E_MOT_DE_PASSE:-E2E-motdepasse-2026}" <<'SQL'
update auth.users set instance_id = '00000000-0000-0000-0000-000000000000', aud = 'authenticated', role = 'authenticated',
  encrypted_password = extensions.crypt(:'mdp', extensions.gen_salt('bf')), email_confirmed_at = coalesce(email_confirmed_at, now()),
  raw_app_meta_data = '{"provider":"email","providers":["email"]}'::jsonb, raw_user_meta_data = '{}', created_at = coalesce(created_at, now()),
  updated_at = now(), confirmation_token = '', recovery_token = '', email_change_token_new = '', email_change = ''
 where email in ('e2e-rt-t@example.com', 'e2e-yasmine@example.com');
insert into auth.identities (id, user_id, provider_id, identity_data, provider, created_at, updated_at, last_sign_in_at)
select gen_random_uuid(), u.id, u.id::text, jsonb_build_object('sub', u.id::text, 'email', u.email, 'email_verified', true), 'email', now(), now(), now()
  from auth.users u where u.email in ('e2e-rt-t@example.com', 'e2e-yasmine@example.com') and not exists (select 1 from auth.identities i where i.user_id = u.id);
update public.teacher_profiles set titre = 'sayyid', languages = array(select distinct unnest(languages || '{fr}'::text[]))
 where profile_id in (select id from auth.users where email in ('e2e-rt-t@example.com', 'e2e-enseignant@example.com'));
insert into public.lieux (profil_id, saisi_par, ville_id, ville, pays_code, fuseau_iana, latitude, longitude)
select u.id, u.id, 2988507, 'Paris', 'FR', 'Europe/Paris', 48.853, 2.349 from auth.users u
 where u.email in ('e2e-rt-t@example.com', 'e2e-enseignant@example.com')
   and not exists (select 1 from public.lieux l where l.profil_id = u.id);
-- Les essais precedents ne laissent ni seance ni point a ecrire.
set session_replication_role = replica;
update public.sessions set deleted_at = now() where deleted_at is null and started_at > now() - interval '18 hours'
  and groupe_id = (select id from public.groupes where libelle = 'An-Nour' and ended_at is null);
set session_replication_role = origin;
-- De quoi payer une seance : une base neuve n'a aucun fonds, et la paie attendrait.
insert into public.tresorerie_mouvements (coffre, sens, montant_minor, devise, montant_ref_minor, devise_ref, survenu_le,
    transfert_id, source_type, regle, source_id)
values ('fonds_clients_engages', 'entree', 100000, 'USD', 100000, 'USD', now(), gen_random_uuid(), 'encaissement', 'e2e', 'e2e-remplacement')
on conflict do nothing;
SQL
echo "Amorce du remplacement : faite"
