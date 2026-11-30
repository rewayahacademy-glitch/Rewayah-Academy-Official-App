#!/bin/bash
# CL-S3 GESTES : la concurrence, avec de VRAIES sessions simultanees (un scenario dans une transaction unique ne peut pas
# la prouver). Hors CI (a lancer a la main) : usage
#   supabase/tests/concurrence_cl_s3.sh <base> [commande psql, defaut "psql"]
# La base doit avoir recu stub_auth, toutes les migrations ; les donnees de test y sont COMMITEES (jeter la base apres).
# Quatre cas, chacun avec une session qui garde son verrou 2 secondes pendant que la seconde arrive :
#   1. fermer_classe, deux cles : une seule fermeture (« fait »), l'autre est « deja_decide » ;
#   2. fermer_classe, la meme cle deux fois : « fait » puis « rejoue », une seule ligne de journal ;
#   3. fixer_date_seance, deux cles, le meme report : une seule nouvelle seance, l'autre est « deja_decide » ;
#   4. designer_remplacant, deux remplacants, la meme seance : un seul est designe.
set -u
DB="$1"; PSQL="${2:-psql}"
Q="$PSQL -X -q -A -t -v ON_ERROR_STOP=1 -d $DB"
U() { echo "$1" | md5sum | cut -c1-32 | sed -E 's/(.{8})(.{4})(.{4})(.{4})(.{12})/\1-\2-\3-\4-\5/'; }
ADM=$(U adm); T1=$(U t1); T2=$(U t2); T3=$(U t3)

$Q <<SQL
SET session_replication_role = replica;
INSERT INTO auth.users (id, email) VALUES ('$ADM','cc-adm@test.invalid'),('$T1','cc-t1@test.invalid'),('$T2','cc-t2@test.invalid'),('$T3','cc-t3@test.invalid');
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender) VALUES
 ('$ADM','CC-ADM-1','admin','Direction','Conc','active','female'),
 ('$T1','CC-ENS-1','teacher','Titulaire','Conc','active','female'),
 ('$T2','CC-ENS-2','teacher','Remplacante','Un','active','female'),
 ('$T3','CC-ENS-3','teacher','Remplacante','Deux','active','female');
INSERT INTO public.teacher_profiles (profile_id, country, languages, kyc_status, timezone_iana, weekly_hours_cap)
 SELECT x, 'FR', ARRAY['francais'], 'approved', 'Europe/Paris', 40 FROM unnest(ARRAY['$T1','$T2','$T3']::uuid[]) x;
RESET session_replication_role;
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

# Trois classes, creees par le geste lui-meme (committees).
creer() { # <jour> <heure> <libelle> <cle>
  session 0 0 "SELECT public.creer_classe('main', '{\"type_public\":\"enfant\",\"genre\":\"femmes\",\"langue\":\"francais\",\"libelle\":\"$3\",\"enseignant\":\"$T1\",\"creneaux\":[{\"jour\":$1,\"heure\":$2,\"duree\":60}]}'::jsonb, 'concurrence', '$(cle $4)')::jsonb->'donnees'->'classe'->>'id';" | grep -E '^[0-9a-f-]{36}$' | grep -v "$ADM" | head -1
}
C1=$(creer 1 9 "Conc 1" c1); C2=$(creer 2 9 "Conc 2" c2); C3=$(creer 3 9 "Conc 3" c3)
[ -n "$C1" ] && [ -n "$C2" ] && [ -n "$C3" ] || { echo "ROUGE : creation des classes"; exit 1; }

echo "-- 1. fermer_classe, deux cles"
A=$(session 0 2 "SELECT public.fermer_classe('$C1','fin','conc 1','$(cle 1)')::jsonb->>'code';") &
B=$(session 0.5 0 "SELECT public.fermer_classe('$C1','erreur','conc 2','$(cle 2)')::jsonb->>'code';") &
wait
J=$($Q -c "SELECT count(*) FROM private.ge_journal WHERE geste='fermer_classe' AND issue='fait' AND cible_id='$C1'")
R=$($Q -c "SELECT count(*) FROM private.ge_journal WHERE geste='fermer_classe' AND issue='refuse' AND code='deja_decide' AND cible_id='$C1'")
echo "fermetures journalisees : $J (attendu 1) ; refus deja_decide : $R (attendu 1)"
[ "$J" = "1" ] && [ "$R" = "1" ] || { echo "ROUGE cas 1"; exit 1; }

echo "-- 2. fermer_classe, la meme cle deux fois"
session 0 2 "SELECT public.fermer_classe('$C2','fin','conc 3','$(cle 3)')::jsonb->>'rejoue';" &
session 0.5 0 "SELECT public.fermer_classe('$C2','fin','conc 3','$(cle 3)')::jsonb->>'rejoue';" &
wait
J=$($Q -c "SELECT count(*) FROM private.ge_journal WHERE geste='fermer_classe' AND issue='fait' AND cible_id='$C2'")
echo "fermetures journalisees : $J (attendu 1)"; [ "$J" = "1" ] || { echo "ROUGE cas 2"; exit 1; }

echo "-- 3. fixer_date_seance, deux cles, le meme report"
$Q <<SQL
INSERT INTO public.seances_reportees (session_id, groupe_id, enseignant_titulaire_id)
 SELECT s.id, s.groupe_id, s.teacher_id FROM public.sessions s WHERE s.groupe_id='$C3' AND s.status='planned' AND s.started_at > now() ORDER BY s.started_at LIMIT 1;
UPDATE public.sessions SET status='teacher_absent' WHERE id IN (SELECT session_id FROM public.seances_reportees WHERE groupe_id='$C3');
SQL
RP=$($Q -c "SELECT id FROM public.seances_reportees WHERE groupe_id='$C3' LIMIT 1")
D1=$($Q -c "SELECT (date_trunc('day', now() + interval '20 days') + interval '3 hours')::text")
D2=$($Q -c "SELECT (date_trunc('day', now() + interval '21 days') + interval '3 hours')::text")
session 0 2 "SELECT public.fixer_date_seance('$RP','$D1','conc 4','$(cle 4)')::jsonb->>'code';" &
session 0.5 0 "SELECT public.fixer_date_seance('$RP','$D2','conc 5','$(cle 5)')::jsonb->>'code';" &
wait
J=$($Q -c "SELECT count(*) FROM private.ge_journal WHERE geste='fixer_date_seance' AND issue='fait' AND cible_id='$C3'")
N=$($Q -c "SELECT count(*) FROM public.sessions s WHERE s.groupe_id='$C3' AND s.id = (SELECT seance_nouvelle_id FROM public.seances_reportees WHERE id='$RP')")
echo "dates fixees journalisees : $J (attendu 1) ; nouvelle seance : $N (attendu 1)"
[ "$J" = "1" ] && [ "$N" = "1" ] || { echo "ROUGE cas 3"; exit 1; }

echo "-- 4. designer_remplacant, deux remplacants, la meme seance"
S=$($Q -c "SELECT id FROM public.sessions WHERE groupe_id='$C3' AND status='planned' AND started_at > now() + interval '2 days' ORDER BY started_at LIMIT 1")
session 0 2 "SELECT public.designer_remplacant('$S','$T2',false,'conc 6','$(cle 6)')::jsonb->>'code';" &
session 0.5 0 "SELECT public.designer_remplacant('$S','$T3',false,'conc 7','$(cle 7)')::jsonb->>'code';" &
wait
N=$($Q -c "SELECT count(*) FROM public.remplacements_seance WHERE session_id='$S' AND evenement='remplacement_designe_admin'")
J=$($Q -c "SELECT count(*) FROM private.ge_journal WHERE geste='designer_remplacant' AND issue='fait' AND cible_id='$C3'")
echo "remplacants designes : $N (attendu 1) ; gestes journalises : $J (attendu 1)"
[ "$N" = "1" ] && [ "$J" = "1" ] || { echo "ROUGE cas 4"; exit 1; }
echo "CONCURRENCE OK"
