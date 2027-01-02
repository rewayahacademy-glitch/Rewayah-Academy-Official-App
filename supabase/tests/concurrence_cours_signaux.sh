#!/usr/bin/env bash
# Le signal d'un cours (20261227100400) n'empêche ni ne fait attendre personne, sur une base jetable où toutes les
# migrations sont passées.
#   1 la ligne du signal est tenue cinq secondes par quelqu'un d'autre : l'élève entre en moins d'une seconde ;
#   1 bis la même panne avec dix écritures dans la même transaction : une seule attente, pas dix ;
#   2 vingt entrées dans le même cours au même instant : les vingt sont écrites ;
#   3 deux transactions signalent deux cours dans l'ordre inverse : les quatre entrées sont écrites, aucun blocage croisé.
# Usage : PSQL="psql -h ... -U postgres" bash supabase/tests/concurrence_cours_signaux.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
P="${PSQL:-psql} -v ON_ERROR_STOP=1 -qAt"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
$P > /dev/null <<'SQL'
\ir supabase/tests/_cours_en_ce_moment_fixtures.sql
SELECT pg_temp.semer(2, 5);
SELECT pg_temp.ev(c, 0, 'joined', 0) FROM generate_series(1, 2) c;
SQL
s() { printf 'ec500000-0000-4000-8000-%06d000000' "$1"; }
e() { printf 'ec100000-0000-4000-8000-%06d%06d' "$1" "$2"; }
entre() { echo "INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source) VALUES ('$(s "$1")', '$(e "$1" "$2")', 'joined', clock_timestamp(), 'livekit_webhook');"; }
n() { $P -c "SELECT count(*) FROM public.session_events WHERE event_type = 'joined' AND session_id::text LIKE 'ec5%'"; }
rouge=0; n0=$(n)

$P -c "BEGIN; UPDATE public.cours_signaux SET rang = rang; SELECT pg_sleep(5); COMMIT;" > /dev/null & tient=$!
sleep 1; a=$(date +%s%N); $P -c "$(entre 1 1)" 2> "$T/un" || { echo "ROUGE 1 : l'entrée a échoué"; cat "$T/un"; rouge=1; }
ms=$(( ($(date +%s%N) - a) / 1000000 )); wait $tient
[ "$(n)" = $((n0 + 1)) ] && [ "$ms" -lt 1000 ] && echo "OK 1 : verrou tenu, l'élève est entré en $ms ms" || { echo "ROUGE 1 : $ms ms"; rouge=1; }

$P -c "BEGIN; UPDATE public.cours_signaux SET rang = rang; SELECT pg_sleep(5); COMMIT;" > /dev/null & tient=$!
sleep 1; a=$(date +%s%N); $P -c "BEGIN; $(for i in $(seq 10); do entre 1 $((i % 5 + 1)); done) COMMIT;" 2> "$T/dix" || { echo "ROUGE 1 bis"; cat "$T/dix"; rouge=1; }
ms=$(( ($(date +%s%N) - a) / 1000000 )); wait $tient
[ "$(n)" = $((n0 + 11)) ] && [ "$ms" -lt 1000 ] && echo "OK 1 bis : dix entrées dans une transaction, $ms ms" || { echo "ROUGE 1 bis : $ms ms"; rouge=1; }
n0=$((n0 + 10))

for i in $(seq 20); do $P -c "$(entre 1 $((i % 5 + 1)))" 2>> "$T/deux" & done; wait
[ "$(n)" = $((n0 + 21)) ] && echo "OK 2 : vingt entrées au même instant, vingt écrites" || { echo "ROUGE 2 : $(n)"; cat "$T/deux"; rouge=1; }

$P -c "BEGIN; $(entre 1 2) $(entre 2 2) SELECT pg_sleep(0.5); COMMIT;" > /dev/null 2> "$T/a" &
$P -c "BEGIN; $(entre 2 3) $(entre 1 3) SELECT pg_sleep(0.5); COMMIT;" > /dev/null 2> "$T/b" & wait
[ "$(n)" = $((n0 + 25)) ] && echo "OK 3 : ordre inverse, quatre entrées écrites" || { echo "ROUGE 3 : $(n)"; cat "$T/a" "$T/b"; rouge=1; }
[ $rouge = 0 ] && echo "SIGNAL D'UN COURS, CONCURRENCE : 3 cas verts"; exit $rouge
