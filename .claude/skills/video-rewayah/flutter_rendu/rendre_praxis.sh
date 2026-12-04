#!/usr/bin/env bash
# Rend Praxis depuis le dessin de référence (compétence praxis-rewayah), sans jamais le redessiner.
#
#   1. La performance d'une vidéo entière (le cas normal ; rendu.cjs lance cette commande lui-même) :
#        rendre_praxis.sh --performance <dossier_de_travail> <sortie/performance.json> <dossier_sortie> [images 0,12,300]
#      Une image PNG transparente de 1080 x 1920 par image de la vidéo, Praxis à sa place, en mouvement.
#   2. Les anciens clips fixes (expressions seules, 1024 x 1028), encore utiles pour une image fixe :
#        rendre_praxis.sh <dossier_de_travail> <dossier_sortie_praxis> [clips séparés par des virgules]
#
# Demande le SDK Flutter dans le PATH (flutter --version) et python3. Rien n'est écrit dans le dépôt :
# le dossier de travail est hors du dépôt.
set -euo pipefail
ICI="$(cd "$(dirname "$0")" && pwd)"
REF="$ICI/../../praxis-rewayah/reference/source"
MODE=clips
if [ "${1:-}" = "--performance" ]; then MODE=performance; shift; fi
TRAVAIL="$1"
mkdir -p "$TRAVAIL/lib" "$TRAVAIL/test"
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
cp "$ICI"/test/*_test.dart "$TRAVAIL/test/"
# Le dessin n'est jamais recopié dans cette compétence : il vient de praxis-rewayah, tel quel.
for f in entree_lumiere entree_praxis entree_textes vivant; do cp "$REF/$f.dart.txt" "$TRAVAIL/lib/$f.dart"; done
# Les seules retouches : des PRISES pour piloter la simulation depuis la piste d'actions. Aucune ne touche
# au dessin (yeux, toque, couleurs, volumes). Chaque retouche doit trouver son texte exactement une fois :
# si le code de référence change, le script s'arrête ici au lieu de rendre un Praxis faux.
python3 - "$TRAVAIL/lib/entree_praxis.dart" <<'FIN'
import sys
f = sys.argv[1]
s = open(f, encoding='utf-8').read()
def remplace(avant, apres, n=1):
    global s
    assert s.count(avant) == n, f"prise introuvable ({s.count(avant)} fois) : {avant!r}"
    s = s.replace(avant, apres)
# 1. Les minuteries des clignements et des micro-regards deviennent publiques (anciens clips).
remplace('_prochainClin', 'prochainClin', 4)
remplace('_prochainMicro', 'prochainMicro', 4)
# 2. Des champs de pilotage : inclinaison tenue, hochement tenu, mains placées, doigt orienté.
remplace('  Expr expr = Expr.neutre;\n', '  Expr expr = Expr.neutre;\n  double pencheEn = 0, hocheEn = 0;\n  List<double>? mainsEn; // gauche x, y, z puis droite x, y, z ; NaN = laisser le geste décider\n  Offset? doigtD, doigtG; // un doigt tendu depuis la main, dans cette direction\n')
remplace('    penche.cible = pencheCible;\n', '    penche.cible = pencheCible + pencheEn;\n    if (hocheEn != 0) hoche.cible = hocheEn;\n')
remplace('    return (gx_, gy_, gz_, dx_, dy_, dz_);\n', '    final List<double>? m_ = mainsEn;\n    if (m_ != null) return (m_[0].isNaN ? gx_ : m_[0], m_[1].isNaN ? gy_ : m_[1], m_[2].isNaN ? gz_ : m_[2], m_[3].isNaN ? dx_ : m_[3], m_[4].isNaN ? dy_ : m_[4], m_[5].isNaN ? dz_ : m_[5]);\n    return (gx_, gy_, gz_, dx_, dy_, dz_);\n')
# 3. Le doigt orienté réutilise le doigt de référence (celui de « pointe », « un », « porte »).
remplace('  switch (s.geste) {\n    case Geste.presque:\n', '  if (s.doigtD != null) doigt(md, s.doigtD!);\n  if (s.doigtG != null) doigt(mg, s.doigtG!);\n  switch (s.geste) {\n    case Geste.presque:\n')
open(f, 'w', encoding='utf-8').write(s)
FIN
cd "$TRAVAIL"
flutter pub get >/dev/null
if [ "$MODE" = performance ]; then
  mkdir -p "$3"
  PERF="$2" SORTIE="$3" IMAGES="${4:-}" flutter test test/performance_praxis_test.dart
else
  mkdir -p "$2"
  SORTIE="$2" CLIPS="${3:-}" flutter test test/rendu_praxis_test.dart
fi
