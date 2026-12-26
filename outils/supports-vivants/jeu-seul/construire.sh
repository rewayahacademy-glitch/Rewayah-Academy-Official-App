#!/usr/bin/env bash
# Le vrai jeu « Les points », seul, sans compte ni serveur, prêt pour une page privée. Voir LISEZ-MOI.md.
#   construire.sh <copie de l'application, sur la branche du jeu> <dossier neuf>
# La copie reçoit un fichier de plus, lib/zz_jeu_seul.dart : ne jamais l'enregistrer dans la branche.
set -euo pipefail
ICI=$(cd "$(dirname "$0")" && pwd); APPLI=$1; mkdir -p "$2"; NEUF=$(cd "$2" && pwd)
cp "$ICI/entree.dart.txt" "$APPLI/lib/zz_jeu_seul.dart"
cd "$APPLI"
flutter build web --no-pub -t lib/zz_jeu_seul.dart --no-tree-shake-icons --no-web-resources-cdn --no-wasm-dry-run --dart-define=ENVIRONNEMENT=staging -O2 -o "$NEUF/web"
python3 -I "$ICI/paquet.py" "$NEUF/web" "$NEUF/page"
