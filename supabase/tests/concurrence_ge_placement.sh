#!/bin/bash
# GE-PLACEMENT : la concurrence, avec de VRAIES sessions simultanees (un scenario dans une transaction unique ne
# peut pas la prouver). Hors CI (a lancer a la main) : usage
#   supabase/tests/concurrence_ge_placement.sh <base> [commande psql, defaut "psql"]
# La base doit avoir recu stub_auth, toutes les migrations ; les donnees de test y sont COMMITEES (jeter la base apres).
# Trois cas, chacun avec une session qui garde son verrou 2 secondes pendant que la seconde arrive :
#   1. un eleve, deux classes, deux cles : une seule place ;
#   2. deux freres (meme foyer), meme classe : un seul est place (verrou du foyer) ;
#   3. la meme cle deux fois en meme temps : un « fait », un « rejoue », une seule ligne dans la classe ;
#   4. deux freres, meme classe, par l'ANCIENNE porte (ajouter_eleve_groupe, sans cle) : un seul est ajoute (la porte
#      prend elle-meme les verrous foyer, eleve, classe ; avant la correction du 29/11 les deux entraient) ;
#   5. deux PREMIERS eleves de genres differents dans la meme classe vide non reglee (M4 bis) : un seul passe et fixe le
#      genre de la classe, l'autre est refuse (genre_incompatible).
set -u
DB="$1"; PSQL="${2:-psql}"
Q="$PSQL -X -q -A -t -v ON_ERROR_STOP=1 -d $DB"
U() { echo "$1" | md5sum | cut -c1-32 | sed -E 's/(.{8})(.{4})(.{4})(.{4})(.{12})/\1-\2-\3-\4-\5/'; }
ADM=$(U adm); K1=$(U k1); K2=$(U k2); K3=$(U k3); F1=$(U f1); F2=$(U f2); CA=$(U ca); CB=$(U cb); CC=$(U cc); K4=$(U k4); K5=$(U k5); F3=$(U f3); CD=$(U cd); K6=$(U k6); K7=$(U k7); F4=$(U f4); F5=$(U f5); CE=$(U ce)

$Q <<SQL
INSERT INTO auth.users (id, email) VALUES ('$ADM','conc-adm@test.invalid'),('$K1','conc-k1@test.invalid'),('$K2','conc-k2@test.invalid'),('$K3','conc-k3@test.invalid'),('$K4','conc-k4@test.invalid'),('$K5','conc-k5@test.invalid'),('$K6','conc-k6@test.invalid'),('$K7','conc-k7@test.invalid');
INSERT INTO public.households (id, timezone) VALUES ('$F1','Europe/Paris'),('$F2','Europe/Paris'),('$F3','Europe/Paris'),('$F4','Europe/Paris'),('$F5','Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender, photo_storage_key) VALUES
 ('$ADM','CONC-ADM-1','admin',NULL,'Direction','Conc','active','male',NULL),
 ('$K1','CONC-ELE-1','student','$F1','Frere','Un','active','male','photos/c1.jpg'),
 ('$K2','CONC-ELE-2','student','$F1','Frere','Deux','active','male','photos/c2.jpg'),
 ('$K3','CONC-ELE-3','student','$F2','Autre','Trois','active','male','photos/c3.jpg'),
 ('$K4','CONC-ELE-4','student','$F3','Frere','Quatre','active','male','photos/c4.jpg'),
 ('$K5','CONC-ELE-5','student','$F3','Frere','Cinq','active','male','photos/c5.jpg'),
 ('$K6','CONC-ELE-6','student','$F4','Premier','Six','active','male','photos/c6.jpg'),
 ('$K7','CONC-ELE-7','student','$F5','Premiere','Sept','active','female','photos/c7.jpg');
INSERT INTO public.student_profiles (profile_id, student_type, interface_mode, camera_policy)
 SELECT x, 'minor', 'standard', 'forbidden' FROM unnest(ARRAY['$K1','$K2','$K3','$K4','$K5','$K6','$K7']::uuid[]) x;
INSERT INTO public.groupes (id, teacher_id, etat, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, langue_code, genre_public, niveau) VALUES
 ('$CA',NULL,'en_attente_enseignant','enfant',3,'Conc A',3,18,'Europe/Paris','francais','hommes','debut_lettres'),
 ('$CB',NULL,'en_attente_enseignant','enfant',3,'Conc B',4,18,'Europe/Paris','francais','hommes','debut_lettres'),
 ('$CC',NULL,'en_attente_enseignant','enfant',3,'Conc C',5,18,'Europe/Paris','francais','hommes','debut_lettres'),
 ('$CD',NULL,'en_attente_enseignant','enfant',3,'Conc D',6,18,'Europe/Paris','francais','hommes','debut_lettres'),
 ('$CE',NULL,'en_attente_enseignant','enfant',3,'Conc E',7,18,'Europe/Paris','francais','indetermine','debut_lettres');
SQL

# Une session : le geste (SQL), avec un delai avant de commencer et une attente avant de valider.
session() { # <delai avant> <attente avant commit> <sql du geste>
  sleep "$1"
  $Q <<SQL
BEGIN;
SELECT set_config('request.jwt.claim.sub','$ADM',true);
SELECT set_config('request.jwt.claims','{"sub":"$ADM","role":"authenticated","aal":"aal2","app_metadata":{"role":"admin"}}',true);
SELECT set_config('test.uid','$ADM',true);
SET LOCAL ROLE authenticated;
$3
RESET ROLE;
SELECT pg_sleep($2);
COMMIT;
SQL
}
cle() { U "cle-$1"; }

echo "-- 1. un eleve, deux classes, deux cles"
A=$(session 0 2 "SELECT public.placer_eleve('$K1','$CA','conc 1','$(cle 1)')::jsonb->>'code';") &
B=$(session 0.5 0 "SELECT public.placer_eleve('$K1','$CB','conc 2','$(cle 2)')::jsonb->>'code';") &
wait
N=$($Q -c "SELECT count(*) FROM public.groupe_membres WHERE student_id='$K1' AND left_at IS NULL")
echo "membres actifs de K1 : $N (attendu 1)"; [ "$N" = "1" ] || { echo "ROUGE cas 1"; exit 1; }

echo "-- 2. deux freres, meme classe (K1 est libere de la classe A d'abord)"
$Q -c "UPDATE public.groupe_membres SET left_at=now(), left_by='$ADM', left_reason='conc' WHERE student_id='$K1' AND left_at IS NULL" >/dev/null
session 0 2 "SELECT public.placer_eleve('$K2','$CC','conc 5','$(cle 5)')::jsonb->>'code';" &
session 0.5 0 "SELECT public.placer_eleve('$K1','$CC','conc 6','$(cle 6)')::jsonb->>'code';" &
wait
N=$($Q -c "SELECT count(*) FROM public.groupe_membres WHERE groupe_id='$CC' AND left_at IS NULL")
echo "membres actifs de la classe C : $N (attendu 1, jamais deux freres)"; [ "$N" = "1" ] || { echo "ROUGE cas 2"; exit 1; }

echo "-- 3. la meme cle deux fois"
$Q -c "UPDATE public.groupe_membres SET left_at=now(), left_by='$ADM', left_reason='conc' WHERE student_id='$K3' AND left_at IS NULL" >/dev/null
R1=$(session 0 2 "SELECT public.placer_eleve('$K3','$CB','conc 7','$(cle 7)')::jsonb->>'rejoue';") &
R2=$(session 0.5 0 "SELECT public.placer_eleve('$K3','$CB','conc 7','$(cle 7)')::jsonb->>'rejoue';") &
wait
N=$($Q -c "SELECT count(*) FROM public.groupe_membres WHERE student_id='$K3' AND groupe_id='$CB' AND left_at IS NULL")
J=$($Q -c "SELECT count(*) FROM private.ge_journal WHERE geste='placer_eleve' AND issue='fait' AND motif='conc 7'")
echo "lignes de K3 dans B : $N (attendu 1) ; reussites journalisees : $J (attendu 1)"
[ "$N" = "1" ] && [ "$J" = "1" ] || { echo "ROUGE cas 3"; exit 1; }

echo "-- 4. deux freres, meme classe, par l'ancienne porte (ajouter_eleve_groupe)"
session 0 2 "SELECT public.ajouter_eleve_groupe('$CD','$K4','conc 8');" &
session 0.5 0 "SELECT public.ajouter_eleve_groupe('$CD','$K5','conc 9');" &
wait
N=$($Q -c "SELECT count(*) FROM public.groupe_membres WHERE groupe_id='$CD' AND left_at IS NULL")
echo "membres actifs de la classe D : $N (attendu 1, jamais deux freres)"; [ "$N" = "1" ] || { echo "ROUGE cas 4"; exit 1; }

echo "-- 5. deux premiers eleves de genres differents, classe vide non reglee"
session 0 2 "SELECT public.placer_eleve('$K6','$CE','conc 10','$(cle 10)')::jsonb->>'code';" &
session 0.5 0 "SELECT public.placer_eleve('$K7','$CE','conc 11','$(cle 11)')::jsonb->>'code';" &
wait
N=$($Q -c "SELECT count(*) FROM public.groupe_membres WHERE groupe_id='$CE' AND left_at IS NULL")
G=$($Q -c "SELECT genre_public FROM public.groupes WHERE id='$CE'")
J=$($Q -c "SELECT count(*) FROM private.ge_journal WHERE geste='genre_fixe_par_premier_eleve' AND cible_id='$CE'")
echo "membres de la classe E : $N (attendu 1) ; genre : $G (attendu hommes) ; lignes de journal : $J (attendu 1)"
[ "$N" = "1" ] && [ "$G" = "hommes" ] && [ "$J" = "1" ] || { echo "ROUGE cas 5"; exit 1; }
echo "CONCURRENCE OK"
