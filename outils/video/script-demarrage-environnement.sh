#!/bin/bash
# Outils vidéo Rewayah (19/12/2026) : voix (Chatterbox), sous-titres (faster-whisper), animation (Remotion),
# effets sonores et ambiances sans musique (Stable Audio Open, modèle téléchargé au premier usage).
# Installés dans /opt/outils-video. Les programmes viennent du dépôt (outils/video). Un échec n'empêche
# jamais la session de démarrer.
installer_video() {
  set -e
  D=/opt/outils-video
  mkdir -p "$D"
  [ -x "$D/.venv/bin/python" ] || python3 -m venv "$D/.venv"
  "$D/.venv/bin/pip" install -q --upgrade pip
  "$D/.venv/bin/pip" install -q torch==2.6.0 torchaudio==2.6.0 --index-url https://download.pytorch.org/whl/cpu
  "$D/.venv/bin/pip" install -q chatterbox-tts==0.1.7 faster-whisper==1.2.1
  "$D/.venv/bin/python" -I -c "from chatterbox.mtl_tts import ChatterboxMultilingualTTS as C; C.from_pretrained(device='cpu')"
  "$D/.venv/bin/python" -I -c "from faster_whisper import WhisperModel as W; W('small', device='cpu', compute_type='int8')"
  [ -x "$D/.venv-sons/bin/python" ] || python3 -m venv "$D/.venv-sons"
  "$D/.venv-sons/bin/pip" install -q --upgrade pip
  "$D/.venv-sons/bin/pip" install -q torch==2.6.0 --index-url https://download.pytorch.org/whl/cpu
  "$D/.venv-sons/bin/pip" install -q diffusers==0.43.0 transformers==5.27.1 accelerate torchsde soundfile sentencepiece
  if [ ! -d "$D/studio/node_modules" ]; then
    (cd "$D" && rm -rf studio && npx -y create-video@4.0.550 --yes --blank studio && cd studio && npm install --no-audit --no-fund)
  fi
  R=https://raw.githubusercontent.com/rewayahacademy-glitch/Rewayah-Academy-Official-App
  for f in voix.py sous_titres.py sons.py; do
    curl -fsSL "$R/main/outils/video/$f" -o "$D/$f" || curl -fsSL "$R/claude/peaceful-babbage-kw51qm/outils/video/$f" -o "$D/$f"
  done
  chmod -R a+rwX "$D"
  echo "Outils vidéo prêts dans $D"
}
( installer_video ) || echo "Outils vidéo : installation incomplète (la session démarre quand même)"
exit 0
