#!/usr/bin/env bash
# Réunir des élèves, deux mains en même temps (20261226402730), sur une base jetable où toutes les migrations sont passées.
#   1 deux familles de la même petite classe disent oui au même instant : réunis une fois, tous les deux ;
#   2 la dernière famille dit oui pendant que la direction retire sa demande : l'un ou l'autre, jamais les deux ;
#   3 la dernière place se prend pendant le dernier oui : la classe ne dépasse jamais ses places.
# Usage : PSQL="psql -h ... -U postgres" bash supabase/tests/concurrence_reunir_des_eleves.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
P="${PSQL:-psql} -v ON_ERROR_STOP=1 -qAt"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
$P > "$T/ids" <<'SQL'
\ir supabase/tests/_vitrine_fixtures.sql
CREATE FUNCTION pg_temp.petite(p_jour integer, OUT c uuid, OUT e uuid, OUT g uuid) LANGUAGE plpgsql AS $$
DECLARE f uuid := pg_temp.mk_foyer(); BEGIN
  e := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f); UPDATE public.households SET primary_guardian_id = g WHERE id = f;
  PERFORM public.placer_sans_enseignant(e, jsonb_build_array(jsonb_build_object('jour', p_jour, 'heure', 18, 'minute', 0, 'duree', 45)), 'Europe/Paris', NULL, gen_random_uuid());
  SELECT groupe_id INTO c FROM groupe_membres WHERE student_id = e AND left_at IS NULL;
END $$;
DO $$ DECLARE a uuid; x record; y record; z record; u record; v record; w record; n uuid; r jsonb; BEGIN
  a := pg_temp.admin();
  SELECT * INTO x FROM pg_temp.petite(5); SELECT * INTO y FROM pg_temp.petite(6); SELECT * INTO z FROM pg_temp.petite(6);
  SELECT * INTO u FROM pg_temp.petite(5); SELECT * INTO v FROM pg_temp.petite(6); SELECT * INTO w FROM pg_temp.petite(7); n := pg_temp.fillette();
  PERFORM public.reunir_eleves(y.c, ARRAY[z.c], NULL, NULL, gen_random_uuid());
  PERFORM public.reunir_eleves(x.c, ARRAY[y.c], NULL, NULL, gen_random_uuid());
  PERFORM public.reunir_eleves(u.c, ARRAY[v.c, w.c], NULL, NULL, gen_random_uuid());
  PERFORM set_config('reu.ids', concat_ws(' ', a, x.c, y.e, y.g, z.e, z.g, u.c, v.e, v.g, w.e, w.g, n, (SELECT id FROM private.reunions_classes WHERE source_id = y.c),
    (SELECT id FROM private.reunions_classes WHERE source_id = v.c), (SELECT id FROM private.reunions_classes WHERE source_id = w.c)), false);
END $$;
SELECT current_setting('reu.ids');
SQL
read -r A XC YE YG ZE ZG UC VE VG WE WG N R1 R2 R3 < <(tail -1 "$T/ids")
moi() { echo "SELECT set_config('request.jwt.claim.sub','$1',true), set_config('request.jwt.claims',jsonb_build_object('sub','$1','role','authenticated','app_metadata',jsonb_strip_nulls(jsonb_build_object('role','$2','household_id',(SELECT household_id FROM public.profiles WHERE id='$1'))))::text,true);"; }
main() { $P > "$T/$1" 2>&1 <<< "BEGIN; $(moi "$2" "$3") SELECT 'R ' || ($4)::text; SELECT pg_sleep(1); COMMIT;" || true; }
oui() { main "$1" "$2" guardian "public.repondre_reunion('$3','$4',true)"; }
classe() { $P -c "SELECT groupe_id FROM public.groupe_membres WHERE student_id = '$1' AND left_at IS NULL"; }
oui a "$YG" "$R1" "$YE" & oui b "$ZG" "$R1" "$ZE" & wait
oui c "$VG" "$R2" "$VE" & main d "$A" admin "public.annuler_reunion('$R2',NULL,gen_random_uuid())" & wait
# Une seule place reste : une nouvelle eleve la prend pendant le dernier oui.
$P -c "UPDATE public.groupes SET seuil_max = (SELECT count(*) FROM public.groupe_membres WHERE groupe_id = '$UC' AND left_at IS NULL) + 1 WHERE id = '$UC'"
oui e "$WG" "$R3" "$WE" & main f "$A" admin "public.placer_eleve('$N','$UC','essai de concurrence',gen_random_uuid())" & wait
rouge=0
[ "$(classe "$YE")" = "$XC" ] && [ "$(classe "$ZE")" = "$XC" ] && [ "$(grep -h '^R' "$T/a" "$T/b" | grep -c '"reunie": true')" = 1 ] || { echo "ROUGE 1"; cat "$T/a" "$T/b"; rouge=1; }
[ "$(grep -h '^R' "$T/c" "$T/d" | grep -c '"ok": true')" = 1 ] || { echo "ROUGE 2"; cat "$T/c" "$T/d"; rouge=1; }
[ "$($P -c "SELECT count(*) <= max(g.seuil_max) FROM public.groupes g JOIN public.groupe_membres m ON m.groupe_id = g.id AND m.left_at IS NULL WHERE g.id = '$UC'")" = t ] \
  && [ "$(grep -h '^R' "$T/e" "$T/f" | grep -c '"ok": true')" = 1 ] || { echo "ROUGE 3"; cat "$T/e" "$T/f"; rouge=1; }
grep -l deadlock "$T"/? && rouge=1
[ $rouge = 0 ] && echo "REUNIR DES ELEVES, CONCURRENCE : 3 cas verts"; exit $rouge
