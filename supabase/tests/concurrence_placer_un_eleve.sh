#!/usr/bin/env bash
# Placer un élève, deux mains en même temps (20261226402600), sur une base jetable où toutes les migrations sont passées.
#   1 deux directions placent deux élèves chez le même enseignant à la même heure : une seule classe, l'autre refusée en clair ;
#   2 l'enseignant accepte pendant que la direction place le même élève chez lui : une seule classe ;
#   3 deux fois la même réponse au même instant : une seule classe.
# Usage : PSQL="psql -h ... -U postgres" bash supabase/tests/concurrence_placer_un_eleve.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
P="${PSQL:-psql} -v ON_ERROR_STOP=1 -qAt"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
$P > "$T/ids" <<'SQL'
\ir supabase/tests/_vitrine_fixtures.sql
DO $$ DECLARE a uuid; t uuid; t2 uuid; t3 uuid; e1 uuid; e2 uuid; e3 uuid; e4 uuid; r jsonb; BEGIN
  a := pg_temp.admin(); t := pg_temp.ens_dispo('female'); t2 := pg_temp.ens_dispo('female'); t3 := pg_temp.ens_dispo('female');
  e1 := pg_temp.fillette(); e2 := pg_temp.fillette(); e3 := pg_temp.fillette(); e4 := pg_temp.fillette();
  r := public.proposer_eleve(e3, t2, '[{"jour":1,"heure":18},{"jour":3,"heure":18}]', 'Europe/Paris', NULL, gen_random_uuid());
  r := public.proposer_eleve(e4, t3, '[{"jour":1,"heure":18},{"jour":3,"heure":18}]', 'Europe/Paris', NULL, gen_random_uuid());
  PERFORM set_config('pla.ids', concat_ws(' ', a, t, t2, t3, e1, e2, e3, e4, (SELECT id FROM private.propositions_placement WHERE eleve_id = e3),
    (SELECT id FROM private.propositions_placement WHERE eleve_id = e4)), false);
END $$;
SELECT current_setting('pla.ids');
SQL
read -r A T1 T2 T3 E1 E2 E3 E4 P3 P4 < <(tail -1 "$T/ids")
moi() { echo "SELECT set_config('request.jwt.claim.sub','$1',true), set_config('request.jwt.claims','{\"sub\":\"$1\",\"role\":\"authenticated\",\"app_metadata\":{\"role\":\"$2\"}}',true);"; }
C="'[{\"jour\":1,\"heure\":18},{\"jour\":3,\"heure\":18}]','Europe/Paris',NULL,gen_random_uuid()"
# Chacun agit, puis garde sa transaction ouverte une seconde : l'autre attend.
main() { $P > "$T/$1" 2>&1 <<< "BEGIN; $(moi "$2" "$3") SELECT 'R ' || ($4)::text; SELECT pg_sleep(1); COMMIT;" || true; }
placer() { main "$1" "$A" admin "public.placer_chez_enseignant('$2','$3',$C)"; }
repondre() { main "$1" "$2" teacher "public.repondre_proposition_eleve('$3',true)"; }
placer a "$E1" "$T1" & placer b "$E2" "$T1" & wait
repondre c "$T2" "$P3" & placer d "$E3" "$T2" & wait
repondre e "$T3" "$P4" & repondre f "$T3" "$P4" & wait
n() { $P -c "SELECT count(*) FROM public.groupes WHERE teacher_id = '$1' AND ended_at IS NULL"; }
rouge=0
for t in "$T1" "$T2" "$T3"; do [ "$(n "$t")" = 1 ] || { echo "ROUGE : $(n "$t") classes"; rouge=1; }; done
[ "$(grep -h '^R' "$T/a" "$T/b" | grep -c '"ok": true')" = 1 ] && grep -qh enseignant_occupe "$T/a" "$T/b" || { echo "ROUGE 1"; cat "$T/a" "$T/b"; rouge=1; }
grep -qhE 'deja_en_classe|proposition_fermee|"rejoue": true' "$T/c" "$T/d" || { echo "ROUGE 2"; cat "$T/c" "$T/d"; rouge=1; }
[ "$(grep -h '^R' "$T/e" "$T/f" | grep -c '"ok": true')" = 2 ] && grep -qh '"rejoue": true' "$T/e" "$T/f" || { echo "ROUGE 3"; cat "$T/e" "$T/f"; rouge=1; }
[ $rouge = 0 ] && echo "PLACER UN ELEVE, CONCURRENCE : 3 cas verts"; exit $rouge
