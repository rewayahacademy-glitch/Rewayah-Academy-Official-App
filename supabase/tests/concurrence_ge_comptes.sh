#!/bin/bash
# GE COMPTES : deux personnes de la direction corrigent le meme compte en meme temps (K2). La seconde attend le
# verrou de la premiere, puis voit l'etat relu : deja_decide. Une seule ligne de journal « fait », un seul depart.
# Usage : PSQL="psql -h ... -U postgres -d <base apres toutes les migrations>" bash concurrence_ge_comptes.sh
# Ecrit des lignes de test (identifiants ce0000cc-...) et les laisse : base jetable seulement.
set -e
P="${PSQL:-psql -U postgres}"
$P -v ON_ERROR_STOP=1 -q <<'SQL'
INSERT INTO auth.users (id, email) VALUES
  ('ce0000cc-0000-4000-8000-000000000001', 'cc1@example.test'), ('ce0000cc-0000-4000-8000-000000000002', 'cc2@example.test'),
  ('ce0000cc-0000-4000-8000-000000000003', 'cc3@example.test');
INSERT INTO public.households (id, timezone, usage_inscription) VALUES ('ce0000cc-0000-4000-8000-0000000000ff', 'Europe/Paris', 'famille');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
  ('ce0000cc-0000-4000-8000-000000000001', 'CCADMIN00001', 'admin', NULL, 'Direction', 'Un', 'active', 'male'),
  ('ce0000cc-0000-4000-8000-000000000002', 'CCADMIN00002', 'admin', NULL, 'Direction', 'Deux', 'active', 'female'),
  ('ce0000cc-0000-4000-8000-000000000003', 'CCGUARD00003', 'guardian', 'ce0000cc-0000-4000-8000-0000000000ff', 'Tutrice', 'Course', 'active', 'female');
UPDATE public.households SET primary_guardian_id = 'ce0000cc-0000-4000-8000-000000000003' WHERE id = 'ce0000cc-0000-4000-8000-0000000000ff';
INSERT INTO public.student_profiles (profile_id, student_type, interface_mode, camera_policy, titulaire_profile_id)
VALUES ('ce0000cc-0000-4000-8000-000000000003', 'autonomous', 'standard', 'allowed', 'ce0000cc-0000-4000-8000-000000000003');
SQL

appel() {  # $1 = acteur, $2 = pause avant commit
  $P -At -v ON_ERROR_STOP=1 <<SQL
BEGIN;
SELECT set_config('request.jwt.claim.sub', '$1', true);
SELECT set_config('test.uid', '$1', true);
SELECT set_config('request.jwt.claims', '{"app_metadata":{"role":"admin"}}', true);
SELECT set_config('test.jwt', '{"app_metadata":{"role":"admin"}}', true);
SELECT public.retirer_profil_eleve('ce0000cc-0000-4000-8000-000000000003', 'Course entre deux personnes', gen_random_uuid())::jsonb ->> 'code';
SELECT pg_sleep($2);
COMMIT;
SQL
}
R1=$(mktemp); R2=$(mktemp)
appel ce0000cc-0000-4000-8000-000000000001 3 > "$R1" &
sleep 1
appel ce0000cc-0000-4000-8000-000000000002 0 > "$R2" &
wait
C1=$(grep -E '^(fait|deja_fait|deja_decide)$' "$R1" | head -1)
C2=$(grep -E '^(fait|deja_fait|deja_decide)$' "$R2" | head -1)
echo "premiere : $C1 ; seconde : $C2"
N=$($P -At -c "SELECT count(*) FROM private.ge_journal WHERE geste = 'retirer_profil_eleve' AND issue = 'fait' AND cible_id = 'ce0000cc-0000-4000-8000-000000000003'")
D=$($P -At -c "SELECT count(*) FROM public.eleve_departs WHERE eleve_id = 'ce0000cc-0000-4000-8000-000000000003'")
echo "journal fait : $N ; departs : $D"
[ "$C1" = "fait" ] && [ "$C2" = "deja_decide" ] && [ "$N" = "1" ] && [ "$D" = "1" ] && echo "GE-COMPTES CONCURRENCE : OK" || { echo "GE-COMPTES CONCURRENCE : ROUGE"; exit 1; }
rm -f "$R1" "$R2"
