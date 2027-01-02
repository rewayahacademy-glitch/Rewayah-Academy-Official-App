#!/usr/bin/env bash
# Placer un élève, deux mains en même temps (20261226402700), sur une base jetable où toutes les migrations sont passées.
#   1 deux directions placent deux élèves chez le même enseignant à la même heure : une seule classe, l'autre refusée en clair ;
#   2 l'enseignant accepte pendant que la direction place le même élève chez lui : une seule classe ;
#   3 deux fois la même réponse au même instant : une seule classe ;
#   4 l'enseignante accepte pendant que la direction déplace une heure de la classe : elle n'hérite pas de la nouvelle heure ;
#   5 l'enseignante accepte pendant que la direction propose une autre heure à la famille : aucune classe à l'ancienne heure.
# Usage : PSQL="psql -h ... -U postgres" bash supabase/tests/concurrence_placer_un_eleve.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
P="${PSQL:-psql} -v ON_ERROR_STOP=1 -qAt"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
$P > "$T/ids" <<'SQL'
\ir supabase/tests/_vitrine_fixtures.sql
DO $$ DECLARE a uuid; t uuid; t2 uuid; t3 uuid; t4 uuid; t5 uuid; e1 uuid; e2 uuid; e3 uuid; e4 uuid; e5 uuid; e6 uuid; d6 uuid; r jsonb; BEGIN
  a := pg_temp.admin(); t := pg_temp.ens_dispo('female'); t2 := pg_temp.ens_dispo('female'); t3 := pg_temp.ens_dispo('female');
  e1 := pg_temp.fillette(); e2 := pg_temp.fillette(); e3 := pg_temp.fillette(); e4 := pg_temp.fillette();
  r := public.proposer_eleve(e3, t2, '[{"jour":1,"heure":18},{"jour":3,"heure":18}]', 'Europe/Paris', NULL, gen_random_uuid());
  r := public.proposer_eleve(e4, t3, '[{"jour":1,"heure":18},{"jour":3,"heure":18}]', 'Europe/Paris', NULL, gen_random_uuid());
  t4 := pg_temp.ens_dispo('female'); t5 := pg_temp.ens_dispo('female'); e5 := pg_temp.fillette(); e6 := pg_temp.fillette();
  r := public.placer_sans_enseignant(e5, '[{"jour":1,"heure":18},{"jour":3,"heure":18}]', 'Europe/Paris', NULL, gen_random_uuid());
  r := public.proposer_eleve(e5, t4, NULL, NULL, NULL, gen_random_uuid());
  d6 := pg_temp.mk_demande(e6, ARRAY[1,3,5], ARRAY[18,18,18], 'Europe/Paris', 'enfant', 'francais', 'lecture_lente');
  PERFORM pg_temp.mk_dispo(t5, ARRAY[1,3,5], ARRAY[17,17,17]);
  r := public.proposer_eleve(e6, t5, NULL, NULL, NULL, gen_random_uuid());
  PERFORM set_config('pla.ids', concat_ws(' ', a, t, t2, t3, e1, e2, e3, e4, (SELECT id FROM private.propositions_placement WHERE eleve_id = e3),
    (SELECT id FROM private.propositions_placement WHERE eleve_id = e4), t4, t5, d6, (SELECT groupe_id FROM public.groupe_membres WHERE student_id = e5 AND left_at IS NULL),
    (SELECT id FROM private.propositions_placement WHERE eleve_id = e5), (SELECT id FROM private.propositions_placement WHERE eleve_id = e6)), false);
END $$;
SELECT current_setting('pla.ids');
SQL
read -r A T1 T2 T3 E1 E2 E3 E4 P3 P4 T4 T5 D6 C5 P5 P6 < <(tail -1 "$T/ids")
moi() { echo "SELECT set_config('request.jwt.claim.sub','$1',true), set_config('request.jwt.claims','{\"sub\":\"$1\",\"role\":\"authenticated\",\"app_metadata\":{\"role\":\"$2\"}}',true);"; }
C="'[{\"jour\":1,\"heure\":18},{\"jour\":3,\"heure\":18}]','Europe/Paris',NULL,gen_random_uuid()"
# Chacun agit, puis garde sa transaction ouverte une seconde : l'autre attend.
main() { $P > "$T/$1" 2>&1 <<< "BEGIN; $(moi "$2" "$3") SELECT 'R ' || ($4)::text; SELECT pg_sleep(1); COMMIT;" || true; }
placer() { main "$1" "$A" admin "public.placer_chez_enseignant('$2','$3',$C)"; }
repondre() { main "$1" "$2" teacher "public.repondre_proposition_eleve('$3',true)"; }
placer a "$E1" "$T1" & placer b "$E2" "$T1" & wait
repondre c "$T2" "$P3" & placer d "$E3" "$T2" & wait
repondre e "$T3" "$P4" & repondre f "$T3" "$P4" & wait
main g "$A" admin "public.modifier_creneau_classe_admin('$C5',1,18,2,9,NULL,'essai')" & sleep 0.4; repondre h "$T4" "$P5" & wait
main i "$A" admin "public.contre_proposer('$D6','{\"jours\":[1,3,5],\"heure\":17}','essai',gen_random_uuid())" & sleep 0.4; repondre j "$T5" "$P6" & wait
n() { $P -c "SELECT count(*) FROM public.groupes WHERE teacher_id = '$1' AND ended_at IS NULL"; }
rouge=0
for t in "$T1" "$T2" "$T3"; do [ "$(n "$t")" = 1 ] || { echo "ROUGE : $(n "$t") classes"; rouge=1; }; done
[ "$(grep -h '^R' "$T/a" "$T/b" | grep -c '"ok": true')" = 1 ] && grep -qh enseignant_occupe "$T/a" "$T/b" || { echo "ROUGE 1"; cat "$T/a" "$T/b"; rouge=1; }
grep -qhE 'deja_en_classe|proposition_fermee|"rejoue": true' "$T/c" "$T/d" || { echo "ROUGE 2"; cat "$T/c" "$T/d"; rouge=1; }
[ "$(grep -h '^R' "$T/e" "$T/f" | grep -c '"ok": true')" = 2 ] && grep -qh '"rejoue": true' "$T/e" "$T/f" || { echo "ROUGE 3"; cat "$T/e" "$T/f"; rouge=1; }
grep -q '^R' "$T/g" && grep -q heures_changees "$T/h" && [ "$(n "$T4")" = 0 ] || { echo "ROUGE 4"; cat "$T/g" "$T/h"; rouge=1; }
grep -q '"ok": true' "$T/i" && grep -q heures_changees "$T/j" && [ "$(n "$T5")" = 0 ] || { echo "ROUGE 5"; cat "$T/i" "$T/j"; rouge=1; }
[ "$($P -c "SELECT count(*) FROM private.propositions_placement WHERE id IN ('$P5','$P6') AND etat = 'annulee' AND raison = 'perimee'")" = 2 ] || { echo "ROUGE 4-5 : proposition ouverte"; rouge=1; }
[ $rouge = 0 ] && echo "PLACER UN ELEVE, CONCURRENCE : 5 cas verts"; exit $rouge
