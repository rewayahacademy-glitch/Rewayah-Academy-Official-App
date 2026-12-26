#!/bin/bash
# UNE CONTESTATION ET UN REMBOURSEMENT LUS EN MEME TEMPS (20261226400400 a 400420), avec deux vraies sessions.
# Hors CI : supabase/tests/concurrence_contestation.sh <base> [commande psql, defaut "psql"]
# La base a recu stub_auth et toutes les migrations ; les donnees d'essai y sont ECRITES (prendre une copie).
# Douze cas : deux avis d'un meme paiement partent ensemble, le premier garde ses verrous 2 s, le second part 0,6 s apres. Tous les avis sont
# ensuite relus deux par deux. La famille doit finir comme sa jumelle, dont les avis ont ete lus dans l'ordre des faits.
set -u
DB="$1"; PSQL="${2:-psql}"; Q="$PSQL -X -q -A -t -v ON_ERROR_STOP=1 -d $DB"
ICI="$(cd "$(dirname "$0")" && pwd)"
# Les outils (essai.*) sont ceux du scenario, jusqu'a son premier groupe.
{ echo "\\i $ICI/_paiement_fixtures.sql"; sed -n '/^CREATE FUNCTION essai.appel/,/^-- 1\. /p' "$ICI/scenarios_s2k_contestation.sql"; } | $Q >/dev/null || exit 1
$Q >/dev/null <<'SQL' || exit 1
-- avant : avis deja lus ; puis x et y ensemble ; puis le reste.
CREATE TABLE essai.cas(n int PRIMARY KEY, enfants int, faits text[], avant int[], x int, y int, attend text);
INSERT INTO essai.cas VALUES
 (1,2,'{R 1 5500 f,O 5000,W}','{}',1,2), (2,2,'{R 1 5500 f,O 5000,W}','{}',2,1),
 (3,2,'{R 1 5500 f,X 1,O 10560}','{1}',2,3), (4,2,'{R 1 5500 f,X 1,O 10560}','{1}',3,2),
 (5,2,'{R 1 5500 f,O 5060,W,X 1}','{2}',3,4), (6,2,'{R 1 5500 f,O 5060,W,X 1}','{2}',4,3),
 (7,2,'{R 1 5500 f,O 5060,W}','{2}',1,3), (8,2,'{R 1 5500 f,O 5060,W}','{2}',3,1),
 (9,3,'{R 1 5500 f,R 2 2000 t,O 7735,L}','{3}',4,2), (10,3,'{R 1 5500 f,R 2 2000 t,O 7735,L}','{3}',1,4),
 (11,2,'{R 1 5500 t,O 6000,X 1,L}','{}',2,3), (12,2,'{R 1 5500 t,O 6000,X 1,L}','{}',3,2);
SELECT essai.monde(n,enfants,'doit',faits,avant), essai.monde(n+100,enfants,'doit',faits,NULL) FROM essai.cas ORDER BY n;
SQL
un() { # <cas>
  local n=$1 x y w pa pb i t
  IFS='|' read -r x y t <<<"$($Q -c "SELECT x, y, cardinality(faits) FROM essai.cas WHERE n=$n")"
  $Q -c "BEGIN; SELECT essai.lire($n,$x); SELECT pg_sleep(2); COMMIT" >/dev/null & pa=$!
  sleep 0.6; $Q -c "SET application_name='contest_$n'; SELECT essai.lire($n,$y)" >/dev/null & pb=$!
  sleep 0.7; w=$($Q -c "SELECT count(*) > 0 FROM pg_stat_activity WHERE datname=current_database() AND application_name='contest_$n' AND wait_event_type='Lock'")
  wait $pa || echo "ROUGE $n : le premier avis a echoue"; wait $pb || echo "ROUGE $n : le second avis a echoue"
  $Q -c "UPDATE essai.cas SET attend='$w' WHERE n=$n"
  for i in $(seq 1 "$t"); do
    $Q -c "SELECT essai.lire($n,$i)" >/dev/null & pa=$!; $Q -c "SELECT essai.lire($n,$((t+1-i)))" >/dev/null & pb=$!
    wait $pa || echo "ROUGE $n : relecture"; wait $pb || echo "ROUGE $n : relecture"
  done
}
KO=$(for d in 1 7; do for n in $(seq $d $((d+5))); do un $n & done; wait; done)
[ -z "$KO" ] || echo "$KO"
LU=$($Q <<'SQL'
SELECT CASE WHEN attend='t' AND essai.vu(n,enfants)=essai.vu(n+100,enfants) AND split_part(essai.tient(n),' / ',1)=split_part(essai.tient(n),' / ',2) THEN 'vert' ELSE 'ROUGE' END
  ||' '||n||' '||array_to_string(faits,', ')||' ; ensemble '||x||' et '||y||CASE WHEN attend='t' THEN '' ELSE ' | le second n''a pas attendu' END
  ||CASE WHEN essai.vu(n,enfants)=essai.vu(n+100,enfants) THEN '' ELSE ' | '||replace(essai.vu(n,enfants),E'\n',' //') END||' | compte / Stripe '||essai.tient(n) FROM essai.cas ORDER BY n;
SQL
)
echo "$LU"; [ -z "$KO" ] && [ "$(grep -c '^vert' <<<"$LU")" = 12 ] && { echo "VERT : douze cas, deux sessions"; exit 0; }
exit 1
