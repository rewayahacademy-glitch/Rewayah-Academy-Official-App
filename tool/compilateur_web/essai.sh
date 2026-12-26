#!/usr/bin/env bash
# essai.sh : le detecteur nomme exactement les fonctions « touchee… » d'exemples.dart et la preuve du 23/12 (erreur_catch.dart), et aucune autre.
# Quand l'outil sera corrige (Dart 3.15 stable), cet essai echoue : le detecteur, la garde et la note peuvent alors partir.
set -euo pipefail
cd "$(dirname "$0")/../.."
trouver() { { tool/compilateur_web/chercher.sh "$1" || true; } | sed -nE 's/^TOUCHEE ([^ ]+) .*/\1/p' | sort | tr '\n' ' '; }
# Le mot « Try » d'un message d'erreur n'est pas un try (Uuid.v5, l'Overlay de Flutter).
MOT=$(printf '%s\n' begin_compilation 'name "Faux.mot"' end_compilation begin_cfg 'name "codegen"' begin_block '0 2 u1 LateValue: u6 [null]' '0 1 v3 Constant: "Try again"' end_block end_cfg | python3 -I tool/compilateur_web/lire.py -)
A=$(trouver tool/compilateur_web/exemples.dart); B=$(trouver tool/compilateur_web/erreur_catch.dart)
echo "$MOT"; echo "exemples.dart : $A"; echo "erreur_catch.dart : $B"
[ "$A" = "Page.toucheeNullDansLeTry Page.toucheeSansAttente Page.toucheeTestPuisSetState " ] && [ "$B" = "Ecran.envoyer " ] && [ "$MOT" = "1 fonctions lues, 0 avec un try, 0 touchees" ] && echo "JUSTE" || { echo "FAUX"; exit 1; }
