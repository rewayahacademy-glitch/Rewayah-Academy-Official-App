#!/bin/bash
# GE V1-DOUBLE-VERROUS (29/11/2026) : le geste « Profil en double » (public.retirer_profil_double) face aux autres
# ecrivains de la meme famille, avec deux sessions reelles en parallele (une troisieme lit pg_locks pendant l'attente).
#   cas 1 : le vrai webhook de recharge (public.recharge_evenement_stripe) sur la commande du double : la commande
#           (FOR UPDATE) est prise d'abord, puis le webhook credite (portefeuille, factures) ;
#   cas 2 : la facturation, dans l'ordre de private.fac_emettre_facture : le verrou du foyer et du mois, puis une facture
#           ecrite (cle etrangere vers le foyer) ;
#   cas 3 : un placement de la direction, dans l'ordre de public.ajouter_eleve_groupe : private.ge_verrouiller('foyer'),
#           puis l'entree en classe emet la facture du mois (declencheur groupe_membres_premier_paiement, reglage
#           paiement.premier_avant_cours) : le verrou de facturation, puis la facture ;
#   cas 4 : un webhook sur une AUTRE commande de la famille (celle du seul garde), dans l'ordre du webhook : la commande,
#           puis la cle etrangere de l'ecriture au portefeuille vers le profil du garde (FOR KEY SHARE), puis le verrou
#           de facturation.
# Le geste part 0,7 s apres l'autre session, qui garde ses verrous 2 s. Attendu pour chaque cas : aucun interblocage ;
# le geste attend l'autre session, puis rend son resultat (cas 1 : historique_a_fusionner, car la commande du double
# reste en cours ; cas 2 a 4 : fait) ; pendant l'attente, il ne tient aucune ligne du foyer ni des profils, et il
# attend la commande (cas 1 et 4), le verrou de facturation (cas 2) ou le verrou consultatif du foyer (cas 3).
# Avant 20261210198200, les cas 1 et 2 finissent en « deadlock detected » ; avec l'ordre « commandes du double,
# facturation, foyer » seul, ce sont les cas 3 et 4.
# Usage : PSQL="psql -h ... -U postgres -d <base apres toutes les migrations>" bash concurrence_ge_double_verrous.sh
# Ecrit des lignes de test (identifiants dd0000..-...) et les laisse : base jetable seulement. Chaque cas est annule.
set -u
P="${PSQL:-psql -U postgres}"
F=dd0000ff-0000-4000-8000-000000000001
DIR=dd000000-0000-4000-8000-000000000001
TIT=dd000000-0000-4000-8000-000000000011
GARDE=dd000000-0000-4000-8000-000000000012
DOUBLE=dd000000-0000-4000-8000-000000000013
C1=dd0000cc-0000-4000-8000-000000000001
C2=dd0000cc-0000-4000-8000-000000000002
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
ROUGES=0

$P -v ON_ERROR_STOP=1 -q <<SQL || { echo "GE-DOUBLE-VERROUS CONCURRENCE : fixture impossible"; exit 1; }
INSERT INTO auth.users (id, email) VALUES
  ('$DIR', 'dd1@example.test'), ('$TIT', 'dd11@example.test'), ('$GARDE', 'dd12@example.test'), ('$DOUBLE', 'dd13@example.test');
INSERT INTO public.households (id, timezone, usage_inscription) VALUES ('$F', 'Europe/Paris', 'famille');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender, created_at) VALUES
  ('$DIR', 'GEDD00000001', 'admin', NULL, 'Direction', 'Verrous', 'active', 'male', now() - interval '9 days'),
  ('$TIT', 'GEDD00000011', 'guardian', '$F', 'Tutrice', 'Verrous', 'active', 'female', now() - interval '8 days'),
  ('$GARDE', 'GEDD00000012', 'student', '$F', 'Enfant', 'Verrous', 'active', 'male', now() - interval '7 days'),
  ('$DOUBLE', 'GEDD00000013', 'student', '$F', 'Enfant', 'Verrous', 'active', 'male', now() - interval '6 days');
UPDATE public.households SET primary_guardian_id = '$TIT' WHERE id = '$F';
INSERT INTO public.student_profiles (profile_id, student_type, interface_mode, camera_policy) VALUES
  ('$GARDE', 'minor', 'child', 'forbidden'), ('$DOUBLE', 'minor', 'child', 'forbidden');
-- Le meme enfant facture deux fois le mois courant : le profil garde (rang 1) et son double (rang 2).
INSERT INTO public.factures_mensuelles (profile_id, household_id, mois, politique_version, devise, rang_familial, lignes, total_mineur, statut) VALUES
  ('$GARDE', '$F', private.fac_mois_courant(), 'v2.2.0', 'USD', 1, '[]', 5500, 'a_financer'),
  ('$DOUBLE', '$F', private.fac_mois_courant(), 'v2.2.0', 'USD', 2, '[]', 5060, 'a_financer');
-- Deux commandes en attente du paiement : C1 pour les deux profils, C2 pour le seul garde.
INSERT INTO public.recharges_recapitulatifs (id, titulaire, household_id, devise, total_mineur, taxe_mineur, expire_le, dette_famille_mineur, dettes_famille_ids) VALUES
  ('dd0000aa-0000-4000-8000-000000000001', '$TIT', '$F', 'USD', 11000, 0, now() + interval '1 day', 0, '{}'),
  ('dd0000aa-0000-4000-8000-000000000002', '$TIT', '$F', 'USD', 5500, 0, now() + interval '1 day', 0, '{}');
INSERT INTO public.commandes_recharge (id, reference, recapitulatif_id, titulaire, household_id, cle, devise, total_mineur, etat, session_prestataire, environnement) VALUES
  ('$C1', 'REF-DD-1', 'dd0000aa-0000-4000-8000-000000000001', '$TIT', '$F', gen_random_uuid(), 'USD', 11000, 'awaiting_confirmation', 'cs_dd_1', 'test'),
  ('$C2', 'REF-DD-2', 'dd0000aa-0000-4000-8000-000000000002', '$TIT', '$F', gen_random_uuid(), 'USD', 5500, 'awaiting_confirmation', 'cs_dd_2', 'test');
INSERT INTO public.commandes_recharge_allocations (commande_id, rang, profile_id, montant_mineur) VALUES
  ('$C1', 1, '$GARDE', 5500), ('$C1', 2, '$DOUBLE', 5500), ('$C2', 1, '$GARDE', 5500);
SQL

# Le geste, par la direction, 0,7 s apres l'autre session ; toujours annule.
cat > "$T/geste.sql" <<SQL
SET application_name = 'dd_geste';
SELECT pg_sleep(0.7);
BEGIN;
SELECT set_config('request.jwt.claim.sub', '$DIR', true), set_config('test.uid', '$DIR', true),
       set_config('request.jwt.claims', '{"app_metadata":{"role":"admin"}}', true),
       set_config('test.jwt', '{"app_metadata":{"role":"admin"}}', true);
SELECT set_config('dd.t0', clock_timestamp()::text, true);
SELECT 'GESTE ' || (public.retirer_profil_double('$DOUBLE', '$GARDE', 'Meme enfant inscrit deux fois', gen_random_uuid()) ->> 'code');
SELECT 'ATTENTE ' || round(extract(epoch FROM clock_timestamp() - current_setting('dd.t0')::timestamptz)::numeric, 2);
ROLLBACK;
SQL

# Ce que le geste attend, et les lignes du foyer et des profils qu'il tient deja (FOR UPDATE : RowShareLock sur la table).
cat > "$T/obs.sql" <<SQL
WITH b AS (SELECT a.pid FROM pg_stat_activity a WHERE a.application_name = 'dd_geste' AND a.datname = current_database()),
     k AS (SELECT hashtextextended('facturation:$F:' || private.fac_mois_courant()::text, 0) AS fac,
                  hashtextextended('ge:foyer:$F', 0) AS foyer)
SELECT 'OBS attend=' || coalesce((
         SELECT string_agg(CASE
                  WHEN l.locktype = 'advisory' AND l.classid::bigint = ((k.fac >> 32) & 4294967295)
                       AND l.objid::bigint = (k.fac & 4294967295) THEN 'facturation'
                  WHEN l.locktype = 'advisory' AND l.classid::bigint = ((k.foyer >> 32) & 4294967295)
                       AND l.objid::bigint = (k.foyer & 4294967295) THEN 'foyer_consultatif'
                  ELSE l.locktype END, ',')
           FROM pg_locks l, b, k WHERE l.pid = b.pid AND NOT l.granted), 'rien')
    || ' lignes=' || coalesce((
         SELECT string_agg(c.relname, ',' ORDER BY c.relname)
           FROM pg_locks l JOIN b ON b.pid = l.pid JOIN pg_class c ON c.oid = l.relation
          WHERE l.granted AND l.locktype = 'relation' AND l.mode = 'RowShareLock'
            AND l.relation IN ('public.households'::regclass, 'public.profiles'::regclass)), 'aucune');
SQL

# cas <numero> <libelle> <fichier de l'autre session> <ligne attendue de l'autre session> <code attendu du geste>
#     <attente attendue (observateur)>
cas() {
  local n="$1" libelle="$2" autre="$3" fin_autre="$4" code="$5" attend="$6" raison=""
  $P -At < "$autre" > "$T/a$n.txt" 2>&1 &
  local pa=$!
  $P -At < "$T/geste.sql" > "$T/b$n.txt" 2>&1 &
  local pb=$!
  sleep 1.5
  $P -At < "$T/obs.sql" > "$T/o$n.txt" 2>&1
  wait $pa $pb
  local obs geste attente
  obs=$(grep '^OBS ' "$T/o$n.txt" | head -1)
  geste=$(grep '^GESTE ' "$T/b$n.txt" | head -1 | cut -d' ' -f2)
  attente=$(grep '^ATTENTE ' "$T/b$n.txt" | head -1 | cut -d' ' -f2)
  if grep -qi 'deadlock' "$T/a$n.txt" "$T/b$n.txt"; then raison="interblocage ($(grep -hi 'deadlock' "$T/a$n.txt" "$T/b$n.txt" | head -1))"
  elif ! grep -q "^$fin_autre" "$T/a$n.txt"; then raison="l'autre session n'a pas fini ($(tr '\n' ' ' < "$T/a$n.txt"))"
  elif [ "$geste" != "$code" ]; then raison="geste : '$geste' au lieu de '$code' ($(tr '\n' ' ' < "$T/b$n.txt"))"
  elif ! awk -v a="${attente:-0}" 'BEGIN { exit !(a >= 1.0) }'; then raison="le geste n'a pas attendu (${attente:-?} s)"
  elif [ "$obs" != "OBS attend=$attend lignes=aucune" ]; then raison="ordre : '$obs' au lieu de 'attend=$attend lignes=aucune'"
  fi
  echo "cas $n ($libelle) : autre session « $(grep "^$fin_autre" "$T/a$n.txt" | head -1) », geste « ${geste:-?} » apres ${attente:-?} s ; pendant l'attente : ${obs#OBS }"
  if [ -z "$raison" ]; then echo "  -> VERT"; else echo "  -> ROUGE : $raison"; ROUGES=$((ROUGES + 1)); fi
}

cat > "$T/webhook.sql" <<SQL
BEGIN;
SELECT 'A tient la commande' FROM public.commandes_recharge WHERE id = '$C1' FOR UPDATE;
SELECT pg_sleep(2);
SELECT 'A webhook ' || public.recharge_evenement_stripe('evt_dd_1', 'checkout.session.completed', 'test', '$C1', 'cs_dd_1', 'pi_dd_1', 'paid', 11000, 'USD');
ROLLBACK;
SQL
cas 1 "webhook sur la commande du double" "$T/webhook.sql" "A webhook credite" "historique_a_fusionner" "transactionid"

# La commande du double n'est plus en cours pour la suite : le geste peut aller au bout (puis il est annule).
$P -q -c "UPDATE public.commandes_recharge SET etat = 'stale', motif = 'session_expiree' WHERE id = '$C1'" >/dev/null

cat > "$T/facturation.sql" <<SQL
BEGIN;
SELECT pg_advisory_xact_lock(hashtextextended('facturation:$F:' || private.fac_mois_courant()::text, 0));
SELECT pg_sleep(2);
INSERT INTO public.factures_mensuelles (profile_id, household_id, mois, politique_version, devise, rang_familial, lignes, total_mineur, statut)
VALUES ('$TIT', '$F', private.fac_mois_courant(), 'v2.2.0', 'USD', 3, '[]', 6500, 'a_financer');
SELECT 'A facture ecrite';
ROLLBACK;
SQL
cas 2 "facturation du foyer et du mois" "$T/facturation.sql" "A facture ecrite" "fait" "facturation"

cat > "$T/placement.sql" <<SQL
BEGIN;
SELECT private.ge_verrouiller('foyer', '$F');
SELECT pg_sleep(2);
SELECT pg_advisory_xact_lock(hashtextextended('facturation:$F:' || private.fac_mois_courant()::text, 0));
INSERT INTO public.factures_mensuelles (profile_id, household_id, mois, politique_version, devise, rang_familial, lignes, total_mineur, statut)
VALUES ('$TIT', '$F', private.fac_mois_courant(), 'v2.2.0', 'USD', 3, '[]', 6500, 'a_financer');
SELECT 'A placement fini';
ROLLBACK;
SQL
cas 3 "placement dans la meme famille" "$T/placement.sql" "A placement fini" "fait" "foyer_consultatif"

cat > "$T/webhook_garde.sql" <<SQL
BEGIN;
SELECT 'A tient la commande du garde' FROM public.commandes_recharge WHERE id = '$C2' FOR UPDATE;
SELECT 'A cle du garde' FROM public.profiles WHERE id = '$GARDE' FOR KEY SHARE;
SELECT pg_sleep(2);
SELECT pg_advisory_xact_lock(hashtextextended('facturation:$F:' || private.fac_mois_courant()::text, 0));
SELECT 'A webhook du garde fini';
ROLLBACK;
SQL
cas 4 "webhook sur une autre commande de la famille" "$T/webhook_garde.sql" "A webhook du garde fini" "fait" "transactionid"

if [ "$ROUGES" -eq 0 ]; then
  echo "GE-DOUBLE-VERROUS CONCURRENCE : OK (4 cas, aucun interblocage)"
else
  echo "GE-DOUBLE-VERROUS CONCURRENCE : ROUGE ($ROUGES cas sur 4)"
  exit 1
fi
