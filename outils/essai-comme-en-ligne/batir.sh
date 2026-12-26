#!/usr/bin/env bash
# batir.sh <copie propre de l'application> <dossier de travail neuf> <sortie web neuve> : construit l'application comme flutter-deploy.yml (--release), avec
# l'entree d'essai (personnes inventees, faux compte), sans rien changer a la copie. Rien n'est efface. La carte des sources sert a lire les erreurs.
# SONDE=1 : l'ecran dit aussi, a chaque image, ce qu'il montre (doigt/), et ?mushaf=1 ouvre le Coran.
set -euo pipefail
ICI=$(cd "$(dirname "$0")" && pwd); DE=$1; VERS=$2; SORTIE=$3
[ ! -e "$VERS" ] && [ ! -e "$SORTIE" ] || { echo "$VERS ou $SORTIE existe deja"; exit 1; }
mkdir -p "$VERS/.dart_tool"; cd "$DE"; [ -z "$(git status --short | head -1)" ] || { echo "copie pas propre"; exit 1; }; git log --oneline -1 | cat
cp -r lib assets web tool test pubspec.yaml pubspec.lock analysis_options.yaml .metadata .flutter-plugins-dependencies "$VERS/"
cp .dart_tool/package_config.json .dart_tool/package_graph.json .dart_tool/version "$VERS/.dart_tool/"; [ -d .dart_tool/pub ] && cp -r .dart_tool/pub "$VERS/.dart_tool/"
cp "$ICI/entree.dart.txt" "$VERS/test/zz_entree_essai.dart"
if [ "${SONDE:-}" = 1 ]; then cp "$ICI/doigt/sonde.dart.txt" "$VERS/test/zz_sonde.dart"; python3 -I - "$VERS/test/zz_entree_essai.dart" <<'P'
import sys
p = sys.argv[1]; t = open(p, encoding='utf8').read(); L = t.split('\n'); L.insert(max(i for i, l in enumerate(L) if l.startswith('import ')) + 1, "import 'zz_sonde.dart';"); t = '\n'.join(L)
for a, b in (("  final String depart = point != null ?", "  final String depart = q['mushaf'] != null ? Routes.tcMushaf : point != null ?"), ("\n  runApp(", "\n  poserSonde();\n  runApp(")):
    assert t.count(a) == 1, a; t = t.replace(a, b)
open(p, 'w', encoding='utf8').write(t)
P
fi
# Une copie sans le cahier par eleve (#1184) : la fin de cours garde la lecon d'avant.
[ -f "$VERS/lib/core/passage/suite_reperes.dart" ] || python3 -I - "$VERS/test/zz_entree_essai.dart" <<'P'
import sys
p = sys.argv[1]; t = open(p, encoding='utf8').read(); i, j = t.index("/// ?point=coran|priere"), t.index("/// ?compte=1")
t = t[:i] + "Map<String, Object?> _cahier(String _) => pointAFaireBrut(page: 4);\n\n" + t[j:]
open(p, 'w', encoding='utf8').write(t.replace("import 'package:rewayah_academy/core/passage/suite_reperes.dart';\n", ""))
P
# La base locale des essais (drift, natif) n'existe pas dans un navigateur : personne ne s'en sert dans ces parcours.
python3 -I - "$VERS/test/support/harnais.dart" <<'P'
import sys
p = sys.argv[1]; t = open(p, encoding='utf8').read()
a = "import 'package:drift/native.dart';\n"; b = "AppDatabase.surExecuteur(NativeDatabase.memory())"; assert a in t and b in t
open(p, 'w', encoding='utf8').write(t.replace(a, '').replace(b, "(throw UnsupportedError('navigateur') as AppDatabase)"))
P
cd "$VERS"; flutter build web --release --no-pub -t test/zz_entree_essai.dart --source-maps --no-web-resources-cdn --no-wasm-dry-run --dart-define=ENVIRONNEMENT=staging \
  --dart-define=GALERIE=false --dart-define=PLAYGROUND=false --dart-define=AUTH_PAR_MOT_DE_PASSE=false -o "$SORTIE"
echo "python3 -m http.server 8165 --bind 127.0.0.1 --directory $SORTIE"
