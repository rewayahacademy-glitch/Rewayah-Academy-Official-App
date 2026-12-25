#!/usr/bin/env bash
# L'APPLICATION ANDROID INSTALLEE SE MET A JOUR SEULE (directeur, 25/12/2026 :
# « fais en sorte que l'app ait les mises a jour sans toujours devoir generer un
# nouveau fichier et l'installer manuellement a chaque fois », puis « oui,
# prepare l'application Android avec Shorebird »).
#
# Lance par le travail GitHub « Application Android », jamais depuis un poste
# d'agent. Mode d'emploi : docs/current/MAGASINS/ANDROID-MISE-A-JOUR.md.
#
#   publier.sh etat        dit s'il y a quelque chose a envoyer
#   publier.sh construire  construit et envoie
#
# Une mise a jour silencieuse ne transporte que le code Dart. Une image, un son,
# une police ou du code Android change : Shorebird refuse et ce travail echoue
# en le disant ; il faut alors un nouveau fichier. Ne jamais ajouter
# --allow-asset-diffs ni --allow-native-diffs pour le faire taire.
set -euo pipefail

FLUTTER_VERSION="${FLUTTER_VERSION:-3.47.9}"
ETAT="${RUNNER_TEMP:?}/android"
NOUVEAU_FICHIER='Nouveau fichier a installer'

resume() { echo "$1" >> "${GITHUB_STEP_SUMMARY:-/dev/stdout}"; }
sortie() { echo "$1=$2" >> "${GITHUB_OUTPUT:-/dev/stdout}"; }
arret() { echo "::error::$1"; exit 1; }

etat() {
  mkdir -p "$ETAT"
  local etiquette
  # Le plus grand numero, pas la date : GitHub donne celle du commit.
  etiquette=$(gh release list --limit 100 --json tagName \
    --jq '[.[].tagName|select(startswith("android-"))]|sort_by(split("-")|last|tonumber)|last // ""')
  if [ -n "$etiquette" ]; then
    gh release download "$etiquette" --dir "$ETAT" --clobber \
      --pattern shorebird.yaml --pattern version.txt --pattern dernier-envoi.txt
    echo "$etiquette" > "$ETAT/etiquette.txt"
  fi

  if [ "${GESTE:-}" = "$NOUVEAU_FICHIER" ]; then sortie faire fichier; return; fi
  if [ -z "$etiquette" ]; then
    resume "Aucun fichier Android n'a encore ete construit : rien a mettre a jour."
    sortie faire rien; return
  fi
  local dernier
  # Repere absent (un depot interrompu) : on envoie, plutot que de s'arreter.
  dernier=$(cat "$ETAT/dernier-envoi.txt" 2>/dev/null | tr -d '[:space:]' || true)
  if [ -n "$dernier" ] && git diff --quiet "$dernier" HEAD -- lib assets android pubspec.yaml pubspec.lock; then
    resume "Rien de nouveau dans l'application depuis le dernier envoi."
    sortie faire rien
  else
    sortie faire maj
  fi
}

verifier_secrets() {
  local manquants="" nom
  for nom in SHOREBIRD_TOKEN ANDROID_SIGNATURE_BASE64 ANDROID_SIGNATURE_MOT_DE_PASSE SUPABASE_URL SUPABASE_ANON_KEY; do
    if [ -z "${!nom:-}" ]; then manquants="$manquants $nom"; fi
  done
  if [ -n "$manquants" ]; then arret "Secrets GitHub absents :$manquants (voir docs/current/MAGASINS/ANDROID-MISE-A-JOUR.md)"; fi
}

# Le jeton n'est donne qu'a Shorebird, pas aux autres outils de construction.
avec_jeton() { SHOREBIRD_TOKEN="$SHOREBIRD_TOKEN" "$@"; }

poser_signature() {
  trap 'rm -f "$ETAT/rewayah.jks" "$ETAT/key.properties"' EXIT
  (
    umask 077
    printf '%s' "$ANDROID_SIGNATURE_BASE64" | tr -d '[:space:]' | base64 --decode > "$ETAT/rewayah.jks"
    {
      echo "storeFile=$ETAT/rewayah.jks"
      echo "storePassword=$ANDROID_SIGNATURE_MOT_DE_PASSE"
      echo "keyAlias=rewayah"
      echo "keyPassword=$ANDROID_SIGNATURE_MOT_DE_PASSE"
    } > "$ETAT/key.properties"
  )
  # Verifiee avant tout envoi : une version envoyee ne se reprend pas.
  MOT="$ANDROID_SIGNATURE_MOT_DE_PASSE" keytool -list -keystore "$ETAT/rewayah.jks" \
    -storepass:env MOT -alias rewayah > /dev/null 2>&1 \
    || arret "La signature ou son mot de passe est faux : rien n'est construit."
  export REWAYAH_CLE_ANDROID="$ETAT/key.properties"
}

# L'identite de l'application chez Shorebird n'est pas un secret. Elle est creee
# une seule fois, puis reprise du dernier fichier publie : une seconde identite
# couperait les mises a jour des telephones deja servis.
poser_identite() {
  if [ -f shorebird.yaml ]; then return; fi
  if [ -f "$ETAT/shorebird.yaml" ]; then
    cp "$ETAT/shorebird.yaml" shorebird.yaml
  elif [ -f "$ETAT/etiquette.txt" ]; then
    arret "Un fichier Android existe deja, mais son identite est introuvable : rien n'est construit."
  else
    # `shorebird init` lance android/gradlew, qui n'est pas dans le depot.
    flutter build apk --config-only
    avec_jeton shorebird init --display-name "Rewayah Academy"
  fi
  # `shorebird init` declare deja la ressource ; sinon, on l'ajoute dans la
  # copie de travail de la machine GitHub (rien n'est ecrit dans le depot).
  if ! grep -qE '^[[:space:]]*-[[:space:]]*shorebird\.yaml[[:space:]]*$' pubspec.yaml; then
    sed -i '0,/^  assets:.*$/s//&\n    - shorebird.yaml/' pubspec.yaml
    grep -qE '^    - shorebird\.yaml$' pubspec.yaml || arret "Section « assets » introuvable dans pubspec.yaml."
  fi
}

# Les memes reglages pour le fichier et pour ses mises a jour : Shorebird refuse
# une mise a jour construite autrement.
# --no-tree-shake-icons : sans lui, la moindre icone nouvelle change la police
# et empeche la mise a jour silencieuse.
REGLAGES=(
  --no-tree-shake-icons
  --dart-define=MAGASIN=true
  --dart-define=ENVIRONNEMENT=production
  "--dart-define=SUPABASE_URL=${SUPABASE_URL:-}"
  "--dart-define=SUPABASE_ANON_KEY=${SUPABASE_ANON_KEY:-}"
  "--dart-define=SENTRY_DSN_FLUTTER=${SENTRY_DSN_FLUTTER:-}"
  --dart-define=GALERIE=false
  --dart-define=PLAYGROUND=false
  --dart-define=AUTH_PAR_MOT_DE_PASSE=false
)

nouveau_fichier() {
  local nom numero version apk apksigner etiquette
  nom=$(sed -nE 's/^version: *([0-9.]+).*/\1/p' pubspec.yaml)
  numero=$((10000 + GITHUB_RUN_NUMBER))
  version="$nom+$numero"
  avec_jeton shorebird release android --artifact=apk --flutter-version="$FLUTTER_VERSION" \
    --target-platform=android-arm,android-arm64 \
    --build-name="$nom" --build-number="$numero" "${REGLAGES[@]}"

  apk=$(find build/app/outputs -name app-release.apk | head -1)
  [ -n "$apk" ] || arret "Le fichier Android est introuvable apres la construction."
  apksigner=$(find "$ANDROID_HOME/build-tools" -name apksigner | sort -V | tail -1)
  "$apksigner" verify --print-certs "$apk" > "$ETAT/certificat.txt"
  if grep -qi 'CN=Android Debug' "$ETAT/certificat.txt"; then
    arret "Le fichier porte la signature provisoire : rien n'est depose."
  fi

  cp "$apk" "$ETAT/rewayah-academy.apk"
  cp shorebird.yaml "$ETAT/shorebird.yaml"
  echo "$version" > "$ETAT/version.txt"
  git rev-parse HEAD > "$ETAT/dernier-envoi.txt"
  etiquette="android-$nom-$numero"
  gh release create "$etiquette" --target "$GITHUB_SHA" --title "Rewayah Academy pour Android ($nom, $numero)" \
    --notes "Téléchargez rewayah-academy.apk et ouvrez-le. Les mises à jour suivantes arrivent toutes seules." \
    "$ETAT/rewayah-academy.apk" "$ETAT/shorebird.yaml" "$ETAT/version.txt" "$ETAT/dernier-envoi.txt"
  resume "Fichier a installer : $GITHUB_SERVER_URL/$GITHUB_REPOSITORY/releases/download/$etiquette/rewayah-academy.apk"
}

mise_a_jour() {
  local version
  version=$(tr -d '[:space:]' < "$ETAT/version.txt")
  if ! avec_jeton shorebird patch android --release-version="$version" --track=stable "${REGLAGES[@]}"; then
    arret "Mise a jour non envoyee. Si le message ci-dessus parle d'images, de sons ou de code Android, il faut un nouveau fichier : relancer avec « $NOUVEAU_FICHIER »."
  fi
  git rev-parse HEAD > "$ETAT/dernier-envoi.txt"
  gh release upload "$(cat "$ETAT/etiquette.txt")" "$ETAT/dernier-envoi.txt" --clobber
  resume "Mise a jour envoyee. Chaque telephone la telecharge a l'ouverture et l'applique a la suivante."
}

construire() {
  verifier_secrets
  export -n SHOREBIRD_TOKEN ANDROID_SIGNATURE_BASE64 ANDROID_SIGNATURE_MOT_DE_PASSE
  if [ -n "${JAVA_HOME_17_X64:-}" ]; then export JAVA_HOME="$JAVA_HOME_17_X64"; fi
  poser_signature
  flutter pub get
  poser_identite
  dart run slang
  dart run build_runner build --delete-conflicting-outputs
  case "${FAIRE:?}" in
    fichier) nouveau_fichier ;;
    maj) mise_a_jour ;;
    *) arret "Geste inconnu : $FAIRE" ;;
  esac
}

case "${1:-}" in
  etat) etat ;;
  construire) construire ;;
  *) arret "Usage : publier.sh etat|construire" ;;
esac
