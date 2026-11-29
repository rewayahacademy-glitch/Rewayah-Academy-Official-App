#!/bin/bash
# GE V2-VITRINE VT-S1 : la concurrence de la vitrine, avec de VRAIES sessions simultanees (un scenario dans une transaction
# unique ne peut pas la prouver). Hors CI (a lancer a la main) : usage
#   supabase/tests/concurrence_vitrine.sh <base> [commande psql, defaut "psql"]
# La base doit avoir recu stub_auth, toutes les migrations ; les donnees de test y sont COMMITEES (jeter la base apres).
# Trois cas :
#   1. LA DERNIERE PLACE (critere 7) : la direction place A dans la derniere place d'une classe (session qui garde son verrou 2 s),
#      pendant que la famille B choisit la carte de cette classe. B voit encore la place au recalcul, attend le verrou de la
#      classe, puis la porte la refuse : code « place_prise », aucune demande ecrite pour B ;
#   2. LA MEME CLE deux fois en meme temps : un « demande_envoyee », un « rejoue », une seule ligne de demande ;
#   3. DEUX FAMILLES choisissent la meme carte en meme temps (une carte ne reserve rien) : deux demandes, aucune attente infinie.
set -u
DB="$1"; PSQL="${2:-psql}"
Q="$PSQL -X -q -A -t -v ON_ERROR_STOP=1 -d $DB"
U() { echo "$1" | md5sum | cut -c1-32 | sed -E 's/(.{8})(.{4})(.{4})(.{4})(.{12})/\1-\2-\3-\4-\5/'; }
ADM=$(U adm); GA=$(U ga); GB=$(U gb); GC=$(U gc); EA=$(U ea); EB=$(U eb); EC=$(U ec); EM=$(U em)
FA=$(U fa); FB=$(U fb); FC=$(U fc); FM=$(U fm); CL=$(U classe)

$Q <<SQL
INSERT INTO auth.users (id, email) VALUES ('$ADM','v-adm@test.invalid'),('$GA','v-ga@test.invalid'),('$GB','v-gb@test.invalid'),('$GC','v-gc@test.invalid'),
  ('$EA','v-ea@test.invalid'),('$EB','v-eb@test.invalid'),('$EC','v-ec@test.invalid'),('$EM','v-em@test.invalid');
INSERT INTO public.households (id, timezone) VALUES ('$FA','Europe/Paris'),('$FB','Europe/Paris'),('$FC','Europe/Paris'),('$FM','Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender, photo_storage_key) VALUES
 ('$ADM','VCONC-ADM','admin',NULL,'Direction','Conc','active','male',NULL),
 ('$GA','VCONC-GA','guardian','$FA','Tuteur','A','active','female',NULL),
 ('$GB','VCONC-GB','guardian','$FB','Tuteur','B','active','female',NULL),
 ('$GC','VCONC-GC','guardian','$FC','Tuteur','C','active','female',NULL),
 ('$EA','VCONC-EA','student','$FA','Enfant','A','active','female','photos/va.jpg'),
 ('$EB','VCONC-EB','student','$FB','Enfant','B','active','female','photos/vb.jpg'),
 ('$EC','VCONC-EC','student','$FC','Enfant','C','active','female','photos/vc.jpg'),
 ('$EM','VCONC-EM','student','$FM','Membre','M','active','female','photos/vm.jpg');
INSERT INTO public.student_profiles (profile_id, student_type, interface_mode, camera_policy, cohorte, langue_cours, niveau_declare, avatar_storage_key)
 SELECT x, 'minor', 'standard', 'forbidden', 'enfant_6_9', 'francais', 'lecture_lente', 'photos/v.jpg'
   FROM unnest(ARRAY['$EA','$EB','$EC','$EM']::uuid[]) x;
-- une classe de filles, 2 places au maximum, 1 membre : une seule place libre
INSERT INTO public.groupes (id, teacher_id, etat, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, langue_code, genre_public, niveau)
 VALUES ('$CL', NULL, 'en_attente_enseignant', 'enfant', 2, 'Vitrine conc', 3, 18, 'Europe/Paris', 'francais', 'femmes', 'lecture_lente');
INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES ('$CL', '$EM');
SQL

# Une session de la direction ou d'une famille : le geste (SQL), un delai avant, une attente avant de valider.
session() { # <acteur> <role> <foyer ou ''> <delai avant> <attente avant commit> <sql du geste>
  sleep "$4"
  # seule la derniere ligne non vide (le resultat du geste) est rendue : les set_config et pg_sleep affichent aussi
  $Q <<SQL | grep -v '^$' | tail -1
BEGIN;
SELECT set_config('request.jwt.claim.sub','$1',true);
SELECT set_config('request.jwt.claims','{"sub":"$1","role":"authenticated","aal":"aal2","app_metadata":{"role":"$2"$( [ -n "$3" ] && echo ",\"household_id\":\"$3\"" )}}',true);
SELECT set_config('test.uid','$1',true);
SET LOCAL ROLE authenticated;
$6
RESET ROLE;
SELECT pg_sleep($5);
COMMIT;
SQL
}
cle() { U "vcle-$1"; }
carte() { # la carte (jeton) de la classe, lue par la famille $1 pour l'eleve $2
  $Q <<SQL | grep -v '^$' | tail -1
BEGIN;
SELECT set_config('request.jwt.claim.sub','$1',true);
SELECT set_config('request.jwt.claims','{"sub":"$1","role":"authenticated","aal":"aal2","app_metadata":{"role":"guardian","household_id":"$3"}}',true);
SET LOCAL ROLE authenticated;
SELECT (public.vitrine_pour_eleve('$2', 'Europe/Paris'))::jsonb -> 'cartes' -> 0 ->> 'carte';
COMMIT;
SQL
}

TA=$(carte "$GA" "$EA" "$FA"); TB=$(carte "$GB" "$EB" "$FB"); TC=$(carte "$GC" "$EC" "$FC")
[ -n "$TA" ] && [ "$TA" = "$TB" ] || { echo "ROUGE : la carte n'est pas rendue aux deux familles ($TA / $TB)"; exit 1; }

echo "-- 1. la derniere place : la direction place A, B choisit pendant ce temps"
session "$ADM" admin "" 0 2 "SELECT public.placer_eleve('$EA','$CL','conc vitrine 1','$(cle 1)')::jsonb->>'code';" > /tmp/vconc1.a &
session "$GB" guardian "$FB" 0.5 0 "SELECT public.choisir_carte_vitrine('$EB','$TB','Europe/Paris','$(cle 2)')::jsonb->>'code';" > /tmp/vconc1.b &
wait
RA=$(cat /tmp/vconc1.a); RB=$(cat /tmp/vconc1.b)
echo "direction : $RA ; famille B : $RB"
[ "$RA" = "fait" ] || { echo "ROUGE cas 1 : la direction n'a pas place A ($RA)"; exit 1; }
[ "$RB" = "place_prise" ] || { echo "ROUGE cas 1 : B devait recevoir place_prise ($RB)"; exit 1; }
N=$($Q -c "SELECT count(*) FROM public.demandes_horaires_famille WHERE eleve_id='$EB'")
echo "demandes de B : $N (attendu 0)"; [ "$N" = "0" ] || { echo "ROUGE cas 1 : une demande a ete ecrite"; exit 1; }
M=$($Q -c "SELECT count(*) FROM public.groupe_membres WHERE groupe_id='$CL' AND left_at IS NULL")
echo "membres de la classe : $M (attendu 2 : jamais 3)"; [ "$M" = "2" ] || { echo "ROUGE cas 1 : classe depassee"; exit 1; }
J=$($Q -c "SELECT count(*) FROM private.ge_journal WHERE geste='choisir_carte_vitrine' AND issue='refuse' AND code='place_prise' AND cible_id='$EB'")
echo "lignes de journal place_prise : $J (attendu 1)"; [ "$J" = "1" ] || { echo "ROUGE cas 1 : refus non journalise"; exit 1; }

echo "-- 2. la meme cle deux fois en meme temps (carte du creneau : on rouvre une place)"
$Q -c "UPDATE public.groupe_membres SET left_at=now(), left_by='$ADM', left_reason='conc' WHERE student_id='$EA' AND left_at IS NULL" >/dev/null
TC=$(carte "$GC" "$EC" "$FC")
session "$GC" guardian "$FC" 0 2 "SELECT public.choisir_carte_vitrine('$EC','$TC','Europe/Paris','$(cle 3)')::jsonb->>'code';" > /tmp/vconc2.a &
session "$GC" guardian "$FC" 0.5 0 "SELECT public.choisir_carte_vitrine('$EC','$TC','Europe/Paris','$(cle 3)')::jsonb->>'code';" > /tmp/vconc2.b &
wait
echo "premier : $(cat /tmp/vconc2.a) ; second : $(cat /tmp/vconc2.b)"
N=$($Q -c "SELECT count(*) FROM public.demandes_horaires_famille WHERE eleve_id='$EC'")
echo "demandes de C : $N (attendu 1)"; [ "$N" = "1" ] || { echo "ROUGE cas 2"; exit 1; }
[ "$(cat /tmp/vconc2.a)" = "demande_envoyee" ] && [ "$(cat /tmp/vconc2.b)" = "demande_envoyee" ] || { echo "ROUGE cas 2 : codes inattendus"; exit 1; }
RJ=$($Q -c "SELECT count(*) FROM private.ge_journal WHERE geste='choisir_carte_vitrine' AND issue='fait' AND cible_id='$EC'")
echo "lignes de journal « fait » pour C : $RJ (attendu 1)"; [ "$RJ" = "1" ] || { echo "ROUGE cas 2 : deux effets"; exit 1; }

echo "-- 3. deux familles, meme carte, en meme temps"
$Q -c "UPDATE public.demandes_horaires_famille SET etat='retiree', motif='conc' WHERE eleve_id='$EC' AND etat='envoyee'" >/dev/null
session "$GA" guardian "$FA" 0 2 "SELECT public.choisir_carte_vitrine('$EA','$TA','Europe/Paris','$(cle 4)')::jsonb->>'code';" > /tmp/vconc3.a &
session "$GB" guardian "$FB" 0.2 0 "SELECT public.choisir_carte_vitrine('$EB','$TB','Europe/Paris','$(cle 5)')::jsonb->>'code';" > /tmp/vconc3.b &
wait
echo "A : $(cat /tmp/vconc3.a) ; B : $(cat /tmp/vconc3.b)"
N=$($Q -c "SELECT count(*) FROM public.demandes_horaires_famille WHERE eleve_id IN ('$EA','$EB') AND etat='envoyee'")
echo "demandes vivantes de A et B : $N (attendu 2 : une carte ne reserve rien)"; [ "$N" = "2" ] || { echo "ROUGE cas 3"; exit 1; }
echo "VERT : les trois cas de concurrence"
