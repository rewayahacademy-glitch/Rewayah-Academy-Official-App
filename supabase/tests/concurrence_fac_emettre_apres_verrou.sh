#!/bin/bash
# GE V1-FACTURE-APRES-VERROU (29/11/2026) : private.fac_emettre_facture face a un geste qui date le profil pendant
# qu'elle attend son verrou de facturation, avec de vraies sessions en parallele (une autre lit pg_locks pendant
# l'attente).
#   cas 1 : le vrai geste "Profil en double" (public.retirer_profil_double) retire le double, annule sa facture du mois
#           sous le verrou de facturation, puis garde ses verrous 2 s avant de valider ; l'emission du double pour ce
#           mois part 0,6 s apres, lit le double encore actif et attend le verrou ;
#   cas 2 : une autre session tient le verrou de facturation du foyer et du mois 2 s ; l'emission d'un eleve adulte
#           part 0,5 s apres et attend ; a 1 s, le vrai geste K2 (public.retirer_profil_eleve) date son profil d'eleve
#           et valide (K2 ne prend pas ce verrou) ;
#   cas 3 (temoin) : comme le cas 2, sans geste : l'emission attend, puis emet. La relecture ne bloque pas une emission
#           legitime.
# Attendu : pendant l'attente, l'emission attend le verrou de facturation (elle a deja lu le profil admissible) ; cas 1
# et 2 : elle rend false et le profil n'a aucune facture non annulee ce mois ; cas 3 : elle rend true.
# Avant 20261210198300, les cas 1 et 2 rendent true : le profil retire recoit une nouvelle facture a_financer pour le
# mois (cas 1 : a cote de sa facture annulee).
# Usage : PSQL="psql -h ... -U postgres -d <base apres toutes les migrations>" bash concurrence_fac_emettre_apres_verrou.sh
# Ecrit des lignes de test (identifiants f90000..-...) et laisse celles des gestes valides : base jetable seulement.
# Chaque emission est annulee (ROLLBACK).
set -u
P="${PSQL:-psql -U postgres}"
DIR=f9000000-0000-4000-8000-000000000001
PROF=f9000000-0000-4000-8000-000000000002
FA=f90000ff-0000-4000-8000-0000000000a1
TA=f9000000-0000-4000-8000-0000000000a1
GA=f9000000-0000-4000-8000-0000000000a2
DA=f9000000-0000-4000-8000-0000000000a3
FB=f90000ff-0000-4000-8000-0000000000b1
TB=f9000000-0000-4000-8000-0000000000b1
EB=f9000000-0000-4000-8000-0000000000b2
FC=f90000ff-0000-4000-8000-0000000000c1
TC=f9000000-0000-4000-8000-0000000000c1
EC=f9000000-0000-4000-8000-0000000000c2
CLA=f90000c1-0000-4000-8000-000000000001
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
ROUGES=0

$P -v ON_ERROR_STOP=1 -q <<SQL || { echo "FACTURE-APRES-VERROU CONCURRENCE : fixture impossible"; exit 1; }
BEGIN;
INSERT INTO auth.users (id, email) VALUES
  ('$DIR', 'f9-1@example.test'), ('$PROF', 'f9-2@example.test'),
  ('$TA', 'f9-a1@example.test'), ('$GA', 'f9-a2@example.test'), ('$DA', 'f9-a3@example.test'),
  ('$TB', 'f9-b1@example.test'), ('$EB', 'f9-b2@example.test'),
  ('$TC', 'f9-c1@example.test'), ('$EC', 'f9-c2@example.test');
INSERT INTO public.households (id, timezone, usage_inscription) VALUES
  ('$FA', 'Europe/Paris', 'famille'), ('$FB', 'Europe/Paris', 'famille'), ('$FC', 'Europe/Paris', 'famille');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender, created_at) VALUES
  ('$DIR', 'GEF900000001', 'admin', NULL, 'Direction', 'Facture', 'active', 'male', now() - interval '9 days'),
  ('$PROF', 'GEF900000002', 'teacher', NULL, 'Enseignant', 'Facture', 'pending_kyc', 'male', now() - interval '9 days'),
  ('$TA', 'GEF9000000A1', 'guardian', '$FA', 'Tutrice', 'Facture', 'active', 'female', now() - interval '8 days'),
  ('$GA', 'GEF9000000A2', 'student', '$FA', 'Enfant', 'Facture', 'active', 'male', now() - interval '7 days'),
  ('$DA', 'GEF9000000A3', 'student', '$FA', 'Enfant', 'Facture', 'active', 'male', now() - interval '6 days'),
  ('$TB', 'GEF9000000B1', 'guardian', '$FB', 'Tuteur', 'Facture', 'active', 'male', now() - interval '8 days'),
  ('$EB', 'GEF9000000B2', 'student', '$FB', 'Adulte', 'Facture', 'active', 'male', now() - interval '7 days'),
  ('$TC', 'GEF9000000C1', 'guardian', '$FC', 'Tuteur', 'Temoin', 'active', 'male', now() - interval '8 days'),
  ('$EC', 'GEF9000000C2', 'student', '$FC', 'Enfant', 'Temoin', 'active', 'male', now() - interval '7 days');
UPDATE public.households SET primary_guardian_id = '$TA' WHERE id = '$FA';
UPDATE public.households SET primary_guardian_id = '$TB' WHERE id = '$FB';
UPDATE public.households SET primary_guardian_id = '$TC' WHERE id = '$FC';
INSERT INTO public.student_profiles (profile_id, student_type, interface_mode, camera_policy) VALUES
  ('$GA', 'minor', 'child', 'forbidden'), ('$DA', 'minor', 'child', 'forbidden'),
  ('$EB', 'autonomous', 'standard', 'allowed'), ('$EC', 'minor', 'child', 'forbidden');
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, genre_public) VALUES
  ('$CLA', '$PROF', 'enfant', 5, 'GE classe facture', 3, 17, 'Europe/Paris', 'indetermine');
INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES
  ('$CLA', '$GA'), ('$CLA', '$DA'), ('$CLA', '$EB'), ('$CLA', '$EC');
-- Le meme enfant facture deux fois le mois courant : le profil garde (rang 1) et son double (rang 2).
INSERT INTO public.factures_mensuelles (profile_id, household_id, mois, politique_version, devise, rang_familial, lignes, total_mineur, statut) VALUES
  ('$GA', '$FA', private.fac_mois_courant(), (private.fac_politique_au(private.fac_mois_courant())).version, 'USD', 1, '[]', 5500, 'a_financer'),
  ('$DA', '$FA', private.fac_mois_courant(), (private.fac_politique_au(private.fac_mois_courant())).version, 'USD', 2, '[]', 5060, 'a_financer');
COMMIT;
SQL

# Ce que l'emission attend pendant l'attente (verrou consultatif de facturation du foyer et du mois, ou autre chose).
obs() {
  local foyer="$1"
  cat <<SQL
WITH b AS (SELECT a.pid FROM pg_stat_activity a WHERE a.application_name = 'fav_emission' AND a.datname = current_database()),
     k AS (SELECT hashtextextended('facturation:$foyer:' || private.fac_mois_courant()::text, 0) AS fac)
SELECT 'OBS attend=' || coalesce((
         SELECT string_agg(CASE
                  WHEN l.locktype = 'advisory' AND l.classid::bigint = ((k.fac >> 32) & 4294967295)
                       AND l.objid::bigint = (k.fac & 4294967295) THEN 'facturation'
                  ELSE l.locktype END, ',')
           FROM pg_locks l, b, k WHERE l.pid = b.pid AND NOT l.granted), 'rien');
SQL
}

# L'emission du profil pour le mois courant, partie apres <delai> s ; toujours annulee.
emission() {
  local profil="$1" delai="$2"
  cat <<SQL
SET application_name = 'fav_emission';
SELECT pg_sleep($delai);
BEGIN;
SELECT set_config('fav.t0', clock_timestamp()::text, true);
SELECT 'EMET ' || private.fac_emettre_facture('$profil', private.fac_mois_courant(), NULL)::text;
SELECT 'ATTENTE ' || round(extract(epoch FROM clock_timestamp() - current_setting('fav.t0')::timestamptz)::numeric, 2);
SELECT 'NONANNULEES ' || count(*) FROM public.factures_mensuelles
 WHERE profile_id = '$profil' AND mois = private.fac_mois_courant() AND statut <> 'annulee';
SELECT 'FACTURES ' || coalesce(string_agg(statut, ',' ORDER BY emise_le, id), 'aucune') FROM public.factures_mensuelles
 WHERE profile_id = '$profil' AND mois = private.fac_mois_courant();
SELECT 'PROFIL ' || CASE WHEN pr.deleted_at IS NULL AND sp.deleted_at IS NULL THEN 'admissible' ELSE 'date' END
  FROM public.profiles pr JOIN public.student_profiles sp ON sp.profile_id = pr.id WHERE pr.id = '$profil';
ROLLBACK;
SQL
}

# cas <numero> <libelle> <foyer> <profil> <delai de l'emission> <fichier de l'autre session> <ligne attendue de
#     l'autre session> <fichier du geste ou ''> <ligne attendue du geste> <emission attendue (true|false)>
#     <factures non annulees attendues> <etat du profil attendu>
cas() {
  local n="$1" libelle="$2" foyer="$3" profil="$4" delai="$5" autre="$6" fin_autre="$7" geste="$8" fin_geste="$9"
  local emet_att="${10}" nonann_att="${11}" profil_att="${12}" raison=""
  emission "$profil" "$delai" > "$T/e$n.sql"
  obs "$foyer" > "$T/obs$n.sql"
  $P -At < "$autre" > "$T/a$n.txt" 2>&1 &
  local pa=$!
  $P -At < "$T/e$n.sql" > "$T/e$n.txt" 2>&1 &
  local pe=$!
  local pg=""
  if [ -n "$geste" ]; then
    $P -At < "$geste" > "$T/g$n.txt" 2>&1 &
    pg=$!
  fi
  sleep 1.4
  $P -At < "$T/obs$n.sql" > "$T/o$n.txt" 2>&1
  wait $pa $pe $pg
  local o emet attente nonann factures etat g
  o=$(grep '^OBS ' "$T/o$n.txt" | head -1)
  emet=$(grep '^EMET ' "$T/e$n.txt" | head -1 | cut -d' ' -f2)
  attente=$(grep '^ATTENTE ' "$T/e$n.txt" | head -1 | cut -d' ' -f2)
  nonann=$(grep '^NONANNULEES ' "$T/e$n.txt" | head -1 | cut -d' ' -f2)
  factures=$(grep '^FACTURES ' "$T/e$n.txt" | head -1 | cut -d' ' -f2)
  etat=$(grep '^PROFIL ' "$T/e$n.txt" | head -1 | cut -d' ' -f2)
  g=""
  if [ -n "$geste" ]; then g=$(grep "^$fin_geste" "$T/g$n.txt" | head -1); fi
  if grep -q 'ERROR:' "$T/a$n.txt" "$T/e$n.txt" ${geste:+"$T/g$n.txt"}; then
    raison="erreur ($(grep -h 'ERROR:' "$T/a$n.txt" "$T/e$n.txt" ${geste:+"$T/g$n.txt"} | head -1))"
  elif ! grep -q "^$fin_autre" "$T/a$n.txt"; then raison="l'autre session n'a pas fini ($(tr '\n' ' ' < "$T/a$n.txt"))"
  elif [ -n "$geste" ] && [ -z "$g" ]; then raison="geste : '$fin_geste' attendu ($(tr '\n' ' ' < "$T/g$n.txt"))"
  elif ! awk -v a="${attente:-0}" 'BEGIN { exit !(a >= 1.0) }'; then raison="l'emission n'a pas attendu (${attente:-?} s)"
  elif [ "$o" != "OBS attend=facturation" ]; then raison="pendant l'attente : '$o' au lieu de 'attend=facturation'"
  elif [ "$etat" != "$profil_att" ]; then raison="profil '$etat' au lieu de '$profil_att'"
  elif [ "$emet" != "$emet_att" ] || [ "$nonann" != "$nonann_att" ]; then
    if [ "$emet" = "true" ] && [ "$etat" = "date" ]; then
      raison="COURSE : le profil date recoit une facture (emission '$emet', $nonann facture(s) non annulee(s) ce mois)"
    else
      raison="emission '$emet' et $nonann facture(s) non annulee(s), au lieu de '$emet_att' et $nonann_att"
    fi
  fi
  [ -z "$geste" ] && g=$(grep '^GESTE ' "$T/a$n.txt" | head -1)
  echo "cas $n ($libelle) : ${g:+« $g », }emission « ${emet:-?} » apres ${attente:-?} s ; profil ${etat:-?} ; factures du mois : ${factures:-?} ; pendant l'attente : ${o#OBS }"
  if [ -z "$raison" ]; then echo "  -> VERT"; else echo "  -> ROUGE : $raison"; ROUGES=$((ROUGES + 1)); fi
}

# Cas 1 : le geste "Profil en double", par la direction ; il garde ses verrous 2 s puis valide.
cat > "$T/double.sql" <<SQL
BEGIN;
SELECT set_config('request.jwt.claim.sub', '$DIR', true), set_config('test.uid', '$DIR', true),
       set_config('request.jwt.claims', '{"app_metadata":{"role":"admin"}}', true),
       set_config('test.jwt', '{"app_metadata":{"role":"admin"}}', true);
SELECT set_config('fav.code',
         public.retirer_profil_double('$DA', '$GA', 'Meme enfant inscrit deux fois', gen_random_uuid()) ->> 'code', false);
SELECT pg_sleep(2);
COMMIT;
SELECT 'GESTE valide, code ' || current_setting('fav.code');
SQL
cas 1 "geste Profil en double pendant l'attente" "$FA" "$DA" 0.6 "$T/double.sql" "GESTE valide, code fait" "" "" false 0 date

# Cas 2 : une session tient le verrou de facturation 2 s ; K2 date le profil d'eleve a 1 s et valide aussitot.
cat > "$T/verrou_b.sql" <<SQL
BEGIN;
SELECT pg_advisory_xact_lock(hashtextextended('facturation:$FB:' || private.fac_mois_courant()::text, 0));
SELECT pg_sleep(2);
COMMIT;
SELECT 'A verrou rendu';
SQL
cat > "$T/k2.sql" <<SQL
SELECT pg_sleep(1.0);
BEGIN;
SELECT set_config('request.jwt.claim.sub', '$DIR', true), set_config('test.uid', '$DIR', true),
       set_config('request.jwt.claims', '{"app_metadata":{"role":"admin"}}', true),
       set_config('test.jwt', '{"app_metadata":{"role":"admin"}}', true);
SELECT set_config('fav.code',
         public.retirer_profil_eleve('$EB', 'Profil d''eleve cree par erreur', gen_random_uuid()) ->> 'code', false);
COMMIT;
SELECT 'K2 valide, code ' || current_setting('fav.code');
SQL
cas 2 "K2 date le profil d'eleve pendant l'attente" "$FB" "$EB" 0.5 "$T/verrou_b.sql" "A verrou rendu" "$T/k2.sql" "K2 valide, code fait" false 0 date

# Cas 3 (temoin) : le meme verrou tenu 2 s, aucun geste : l'emission attend puis emet.
cat > "$T/verrou_c.sql" <<SQL
BEGIN;
SELECT pg_advisory_xact_lock(hashtextextended('facturation:$FC:' || private.fac_mois_courant()::text, 0));
SELECT pg_sleep(2);
COMMIT;
SELECT 'A verrou rendu';
SQL
cas 3 "temoin, aucun geste" "$FC" "$EC" 0.5 "$T/verrou_c.sql" "A verrou rendu" "" "" true 1 admissible

if [ "$ROUGES" -eq 0 ]; then
  echo "FACTURE-APRES-VERROU CONCURRENCE : OK (3 cas, aucun profil date ne recoit de facture)"
else
  echo "FACTURE-APRES-VERROU CONCURRENCE : ROUGE ($ROUGES cas sur 3)"
  exit 1
fi
