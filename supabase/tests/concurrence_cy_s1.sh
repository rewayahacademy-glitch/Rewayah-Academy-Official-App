#!/bin/bash
# CY-S1 (amendement 20261210207300) : la derniere place d'une cellule de la vitrine, avec de VRAIES sessions simultanees (un
# scenario dans une transaction unique ne peut pas la prouver). Hors CI (a lancer a la main) : usage
#   supabase/tests/concurrence_cy_s1.sh <base> [commande psql, defaut "psql"]
# La base doit avoir recu stub_auth et toutes les migrations ; les donnees de test y sont COMMITEES (jeter la base apres).
# Le cas : une seule candidate (lundi, mercredi, vendredi de 18 h a 19 h, filles 6-9 ans, francais) : une cellule, 5 places ;
# 4 demandes vivantes : 1 place. La famille A choisit la cellule et garde sa transaction 2 s ; la famille B choisit la meme
# cellule 0,5 s apres. B attend le verrou de la carte, puis voit la demande de A : « carte_perimee », aucune demande pour B.
# Sans le verrou, B verrait encore la place et les deux demandes passeraient (6 demandes pour 5 places).
set -u
DB="$1"; PSQL="${2:-psql}"
Q="$PSQL -X -q -A -t -v ON_ERROR_STOP=1 -d $DB"
U() { echo "$1" | md5sum | cut -c1-32 | sed -E 's/(.{8})(.{4})(.{4})(.{4})(.{12})/\1-\2-\3-\4-\5/'; }
T=$(U cy-ens); C=$(U cy-cand); GA=$(U cy-ga); GB=$(U cy-gb); EA=$(U cy-ea); EB=$(U cy-eb); FA=$(U cy-fa); FB=$(U cy-fb)
$Q <<SQL
SET session_replication_role = replica;
INSERT INTO auth.users (id, email) SELECT x, x::text || '@test.invalid'
  FROM unnest(ARRAY['$T','$GA','$GB','$EA','$EB']::uuid[]) x;
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender)
VALUES ('$T', 'CYCONC-T', 'teacher', 'Candidate', 'Conc', 'active', 'female');
INSERT INTO public.teacher_profiles (profile_id, country, languages, kyc_status, timezone_iana, weekly_hours_cap)
VALUES ('$T', 'FR', ARRAY[]::text[], 'approved', 'Europe/Paris', 40);
INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, etape, etat, issue, source, recue_le)
VALUES ('$C', 'enseignant', '$T', 'female', 'Candidate Conc', 'verifications', 'entretien_a_planifier', 'en_cours', 'invitation',
        now() - interval '1 hour');
INSERT INTO public.candidature_reponses (candidature_id, questionnaire_version, reponses, source, soumis_le)
VALUES ('$C', 'fixture', '{"languesExplication":["francais"],"publics":["6_9"],"debutPossible":"immediat","classesSouhaitees":"2",
  "fuseauIana":"Europe/Paris","disponibilitesDeclarees":[{"jour":1,"debut":"18:00","fin":"19:00"},{"jour":3,"debut":"18:00","fin":"19:00"},
  {"jour":5,"debut":"18:00","fin":"19:00"}]}'::jsonb, 'candidat', now());
INSERT INTO public.households (id, timezone) VALUES ('$FA', 'Europe/Paris'), ('$FB', 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender, photo_storage_key) VALUES
 ('$GA', 'CYCONC-GA', 'guardian', '$FA', 'Tuteur', 'A', 'active', 'female', NULL),
 ('$GB', 'CYCONC-GB', 'guardian', '$FB', 'Tuteur', 'B', 'active', 'female', NULL),
 ('$EA', 'CYCONC-EA', 'student', '$FA', 'Enfant', 'A', 'active', 'female', 'avatars/a.jpg'),
 ('$EB', 'CYCONC-EB', 'student', '$FB', 'Enfant', 'B', 'active', 'female', 'avatars/b.jpg');
UPDATE public.households SET primary_guardian_id = '$GA' WHERE id = '$FA';
UPDATE public.households SET primary_guardian_id = '$GB' WHERE id = '$FB';
INSERT INTO public.student_profiles (profile_id, student_type, cohorte, langue_cours, niveau_declare, avatar_storage_key)
SELECT x, 'minor', 'enfant_6_9', 'francais', 'lecture_lente', 'avatars/x.jpg' FROM unnest(ARRAY['$EA','$EB']::uuid[]) x;
-- Quatre autres fillettes de 6-9 ans ont deja demande cette cellule : il reste une place.
DO \$f\$ DECLARE i integer; f uuid; e uuid; BEGIN
  FOR i IN 1 .. 4 LOOP
    f := gen_random_uuid(); e := gen_random_uuid();
    INSERT INTO auth.users (id, email) VALUES (e, e::text || '@test.invalid');
    INSERT INTO public.households (id, timezone) VALUES (f, 'Europe/Paris');
    INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
    VALUES (e, 'CYCONC-D' || i, 'student', f, 'Enfant', 'D', 'active', 'female');
    INSERT INTO public.student_profiles (profile_id, student_type, cohorte, langue_cours, niveau_declare)
    VALUES (e, 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
    INSERT INTO public.demandes_horaires_famille (eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales, source, etat,
                                                  niveau_declare)
    VALUES (e, 'enfant', 'francais', 'Europe/Paris', ARRAY[1,3,5]::smallint[], ARRAY[18,18,18]::smallint[], 'personnalisee', 'envoyee',
            'lecture_lente');
  END LOOP;
END \$f\$;
SQL
claims() { echo "SELECT set_config('request.jwt.claim.sub','$1',true); SELECT set_config('request.jwt.claims','{\"sub\":\"$1\",\"role\":\"authenticated\",\"aal\":\"aal2\",\"app_metadata\":{\"role\":\"guardian\",\"household_id\":\"$2\"}}',true);"; }
carte() { # la carte de la cellule, lue par la famille
  $Q <<SQL | grep -v '^$' | tail -1
BEGIN;
$(claims "$1" "$2")
SET LOCAL ROLE authenticated;
SELECT (public.vitrine_pour_eleve('$3', 'Europe/Paris'))::jsonb -> 'cartes' -> 0 ->> 'carte';
COMMIT;
SQL
}
session() { # <tuteur> <foyer> <eleve> <carte> <delai avant> <attente avant commit>
  sleep "$5"
  $Q <<SQL | grep -v '^$' | tail -1
BEGIN;
$(claims "$1" "$2")
SET LOCAL ROLE authenticated;
SELECT public.choisir_carte_vitrine('$3', '$4', 'Europe/Paris', gen_random_uuid())::jsonb ->> 'code';
RESET ROLE;
SELECT pg_sleep($6);
COMMIT;
SQL
}
KA=$(carte "$GA" "$FA" "$EA"); KB=$(carte "$GB" "$FB" "$EB")
[ -n "$KA" ] && [ "$KA" = "$KB" ] || { echo "ROUGE : la cellule n'est pas rendue aux deux familles ($KA / $KB)"; exit 1; }
echo "-- la derniere place : A garde sa transaction 2 s, B choisit 0,5 s apres"
session "$GA" "$FA" "$EA" "$KA" 0 2 > /tmp/cyconc.a &
session "$GB" "$FB" "$EB" "$KB" 0.5 0 > /tmp/cyconc.b &
wait
RA=$(cat /tmp/cyconc.a); RB=$(cat /tmp/cyconc.b)
echo "famille A : $RA ; famille B : $RB"
[ "$RA" = "demande_envoyee" ] || { echo "ROUGE : A devait obtenir la place ($RA)"; exit 1; }
[ "$RB" = "carte_perimee" ] || { echo "ROUGE : B devait recevoir carte_perimee ($RB)"; exit 1; }
N=$($Q -c "SELECT count(*) FROM public.demandes_horaires_famille WHERE eleve_id = '$EB'")
[ "$N" = "0" ] || { echo "ROUGE : une demande a ete ecrite pour B"; exit 1; }
V=$($Q -c "SELECT count(*) FROM public.demandes_horaires_famille WHERE etat = 'envoyee' AND jours = ARRAY[1,3,5]::smallint[] AND heures_locales = ARRAY[18,18,18]::smallint[]")
echo "demandes vivantes sur la cellule : $V (attendu 5 : jamais 6)"; [ "$V" = "5" ] || { echo "ROUGE : la cellule est depassee"; exit 1; }
echo "VERT : la derniere place ne se vend qu'une fois"
