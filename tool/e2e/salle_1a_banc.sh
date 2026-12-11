#!/bin/bash
# SALLE-1A : reglage du banc LOCAL seulement (jamais la production). La regle
# NOM-PROPRE (14/11) refuse les chiffres dans un nom ; les comptes de test se
# nomment « E2E ... ». On l'assouplit dans la base locale de la pile.
set -euo pipefail
TRAVAIL="${E2E_TRAVAIL:-/tmp/e2e-pile}"
DB_URL=$(grep '^DB_URL=' "$TRAVAIL/statut.env" | cut -d'"' -f2)
case "$DB_URL" in postgresql://*@127.0.0.1:*) ;; *) echo "refus : base non locale"; exit 1 ;; esac
psql "$DB_URL" -v ON_ERROR_STOP=1 -q <<'SQL'
create or replace function private.nom_propre_valide(p text) returns boolean
  language sql immutable set search_path = '' as $$ select p is not null and length(btrim(p)) >= 2 $$;
SQL
echo "banc : regle du nom propre assouplie (local)"
