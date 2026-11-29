#!/usr/bin/env bash
# Fabrique les sons du gabarit dans <projet>/elements/sons. Tout est du bruit filtré, fondu des deux
# côtés : aucune note, aucune hauteur, aucun rythme, aucune attaque. Aucune licence externe.
#   sons.sh <projet>
# ambiance : fond de pièce calme (bruit brun grave), bouclable.
# souffle  : passage d'air très doux, pour l'entrée de Praxis ou d'un décor (0,7 s).
# papier   : frottement léger et court, pour l'arrivée d'une carte (0,45 s).
set -euo pipefail
D="$1/elements/sons"; mkdir -p "$D"
F="ffmpeg -v error -y -f lavfi"
$F -i "anoisesrc=c=brown:r=48000:d=30:a=0.6:s=11" -f lavfi -i "anoisesrc=c=brown:r=48000:d=30:a=0.6:s=23" \
  -filter_complex "[0][1]join=inputs=2:channel_layout=stereo,highpass=f=70,lowpass=f=420,lowpass=f=420,afade=t=in:d=2,afade=t=out:st=28:d=2,volume=-8dB" "$D/ambiance.wav"
$F -i "anoisesrc=c=pink:r=48000:d=0.7:a=0.5:s=5" \
  -af "highpass=f=350,lowpass=f=1500,lowpass=f=1500,afade=t=in:d=0.32:curve=qsin,afade=t=out:st=0.32:d=0.38:curve=qsin,volume=-10dB,pan=stereo|c0=c0|c1=c0" "$D/souffle.wav"
$F -i "anoisesrc=c=pink:r=48000:d=0.45:a=0.5:s=9" \
  -af "highpass=f=1800,lowpass=f=5200,lowpass=f=5200,afade=t=in:d=0.16:curve=qsin,afade=t=out:st=0.16:d=0.29:curve=qsin,volume=-14dB,pan=stereo|c0=c0|c1=c0" "$D/papier.wav"
ls -la "$D"
