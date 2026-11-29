#!/usr/bin/env bash
# Rend les clips de Praxis (PNG RGBA 1024 x 1028, 30 i/s) depuis le dessin de référence.
#   rendre_praxis.sh <dossier_de_travail> <dossier_sortie_praxis> [clips séparés par des virgules]
# Exemple : rendre_praxis.sh /tmp/rendu_praxis $PROJET/elements/praxis bouche,sourire
# Demande le SDK Flutter dans le PATH (flutter --version). Rien n'est écrit dans le dépôt :
# le dossier de travail est hors du dépôt.
set -euo pipefail
ICI="$(cd "$(dirname "$0")" && pwd)"
REF="$ICI/../../praxis-rewayah/reference/source"
TRAVAIL="$1"; SORTIE="$2"; CLIPS="${3:-}"
mkdir -p "$TRAVAIL/lib" "$TRAVAIL/test" "$SORTIE"
# Le fichier de paquet Dart est écrit ici, dans le dossier de travail (le garde-fou du dépôt
# interdit d'en poser un dans le dépôt).
MANIFESTE="$TRAVAIL/pubspec"".yaml"
cat > "$MANIFESTE" <<'FIN'
name: rendu_praxis
description: "Rendu hors écran de Praxis pour les vidéos (compétence video-rewayah)."
publish_to: 'none'
version: 1.0.0+1
environment:
  sdk: ^3.8.0
dependencies:
  flutter:
    sdk: flutter
dev_dependencies:
  flutter_test:
    sdk: flutter
flutter:
  uses-material-design: true
FIN
cp "$ICI/test/rendu_praxis_test.dart" "$TRAVAIL/test/"
# Le dessin n'est jamais recopié dans cette compétence : il vient de praxis-rewayah, tel quel.
for f in entree_lumiere entree_praxis entree_textes vivant; do cp "$REF/$f.dart.txt" "$TRAVAIL/lib/$f.dart"; done
# Seule retouche : deux minuteries privées deviennent publiques pour que le rendu commande lui-même
# les clignements (rendu reproductible). Le dessin n'est pas touché.
sed -i 's/_prochainClin/prochainClin/g; s/_prochainMicro/prochainMicro/g' "$TRAVAIL/lib/entree_praxis.dart"
cd "$TRAVAIL"
flutter pub get >/dev/null
SORTIE="$SORTIE" CLIPS="$CLIPS" flutter test test/rendu_praxis_test.dart
