#!/usr/bin/env bash
# Fabrique les sons du gabarit dans <projet>/elements/sons.
#   sons.sh <projet>
# Les trois sons de base (ambiance, souffle, papier) sont du bruit filtré, fondu des deux côtés : aucune
# note, aucune hauteur, aucun rythme, aucune attaque, aucune licence externe.
# Les quatre ambiances de lieu (oiseaux, eau, marche, ambiance_bagdad) viennent de VRAIS enregistrements
# CC0 (Freesound, domaine public, aucune attribution exigée), retéléchargés à chaque fois depuis leur
# URL : aucun binaire audio n'est dans le dépôt. Licences et auteurs : SKILL.md §10 bis.
# Il faut le réseau pour ces quatre-là ; sans lui, les trois sons de base sont quand même écrits.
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

# ---------------------------------------------------------------------------------------------------
# Ambiances de lieu : oiseaux.wav, eau.wav, marche.wav (30 s, 48 kHz stéréo, bouclables), puis le
# mélange ambiance_bagdad.wav (vers -30 LUFS). Aucune musique : on ne garde que des fenêtres sans motif.
# ---------------------------------------------------------------------------------------------------
ambiances() {
  local S="$D/sources_cc0" T="$D/.tmp"; mkdir -p "$S" "$T"
  # nom|URL de l'aperçu 128 kb/s (Freesound, page CC0 vérifiée le 29/11/2026)|sha256 attendu
  local liste="
oiseaux_334526|https://cdn.freesound.org/previews/334/334526_5875655-hq.mp3|fc4420538450bcfd99c8a2d09719cd582e5b2277066feac26bfe92448e5126b5
riviere_156014|https://cdn.freesound.org/previews/156/156014_1661766-hq.mp3|a36c0799303fd2bfbcf74815f2fd1838890617d6455da92150fa5e0c724a77a0
fontaine_460559|https://cdn.freesound.org/previews/460/460559_1287465-hq.mp3|389ca82fe44b3753aee513d0e91a5fb9e125e5e1901b9b83eb91cbf0480e074e
marche_559874|https://cdn.freesound.org/previews/559/559874_7529214-hq.mp3|3192b5b2e13960caea36211d534a31de4d6d59a2522773acc166a93c92d6b5fc"
  local n u h
  while IFS='|' read -r n u h; do
    [ -z "$n" ] && continue
    [ -s "$S/$n.mp3" ] || curl -fsSL --retry 6 --retry-delay 8 --retry-all-errors -m 180 -A "Mozilla/5.0" -o "$S/$n.mp3" "$u"
    [ "$(sha256sum "$S/$n.mp3" | cut -d' ' -f1)" = "$h" ] || echo "ATTENTION : $n a changé depuis le 29/11/2026 (somme différente) : réécouter" >&2
  done <<< "$liste"
  local FF="ffmpeg -v error -y"
  # fenêtre de 33 s, ré-échantillonnée en 48 kHz stéréo, puis filtrée : $1 source, $2 début (s), $3 filtres, $4 sortie
  fen() { $FF -ss "$2" -t 33 -i "$1" -af "aresample=48000,pan=stereo|c0=c0|c1=c$([ "${5:-st}" = mono ] && echo 0 || echo 1),$3" -c:a pcm_f32le "$4"; }
  # boucle sans couture : les 3 dernières secondes fondent vers les 3 premières (fondu enchaîné à puissance égale)
  boucle() { $FF -i "$1" -filter_complex "[0]atrim=30:33,asetpts=N/SR/TB,afade=t=out:d=3:curve=qsin[t];[0]atrim=0:3,asetpts=N/SR/TB,afade=t=in:d=3:curve=qsin[h];[0]atrim=3:30,asetpts=N/SR/TB[m];[t][h]amix=inputs=2:normalize=0:duration=longest[x];[x][m]concat=n=2:v=0:a=1[o]" -map "[o]" -c:a pcm_f32le "$2"; }
  # mise au niveau par un gain fixe (jamais loudnorm : il ferait varier le gain et casserait la boucle). La mesure
  # LUFS dépend des portes de silence quand le son est clairsemé (oiseaux) : on corrige donc en 4 passes, puis on limite les crêtes.
  mesure() { ffmpeg -nostats -i "$1" -af ebur128 -f null - 2>&1 | awk '/Integrated loudness:/{f=1} f&&/ I:/{print $2; exit}'; }
  niveau() { local cur="$1" I g i
    for i in 1 2 3 4; do
      I=$(mesure "$cur"); g=$(awk -v a="$I" -v b="$3" 'BEGIN{printf "%.3f", b-a}')
      $FF -i "$cur" -af "volume=${g}dB" -c:a pcm_f32le "$T/niv$i.wav"; cur="$T/niv$i.wav"
    done
    $FF -i "$cur" -af "alimiter=limit=0.708:attack=5:release=50:level=disabled,aresample=48000" -c:a pcm_s16le -ar 48000 -ac 2 "$2"; }
  # OISEAUX : chants épars. Passe-haut 3,2 kHz en cascade (24 dB/octave ; coupe grondements, vent, trafic, cris graves), passe-bas 9,5 kHz, débruitage
  # léger, pseudo-stéréo (retard de 7 ms). Source mono.
  fen "$S/oiseaux_334526.mp3" 0 "highpass=f=3200:poles=2,highpass=f=3200:poles=2,lowpass=f=9500,afftdn=nr=8,adelay=0|7" "$T/o.wav" mono
  boucle "$T/o.wav" "$T/o_b.wav"; niveau "$T/o_b.wav" "$D/oiseaux.wav" -30
  # EAU : rivière du Haut Atlas + fontaine de cour (plus bas), passe-haut 80 Hz, passe-bas 7 kHz (adoucit les éclaboussures)
  fen "$S/riviere_156014.mp3" 10 "highpass=f=80,lowpass=f=7000" "$T/r.wav"
  fen "$S/fontaine_460559.mp3" 10 "highpass=f=150,lowpass=f=7000,volume=-9dB" "$T/f.wav"
  $FF -i "$T/r.wav" -i "$T/f.wav" -filter_complex "amix=inputs=2:normalize=0" -c:a pcm_f32le "$T/e.wav"
  boucle "$T/e.wav" "$T/e_b.wav"; niveau "$T/e_b.wav" "$D/eau.wav" -30
  # MARCHÉ : rumeur lointaine. Deux fenêtres de la même prise (à 22 s et à 66 s ; pas au-delà de 114 s : un sifflement
  # continu à 1153 Hz, +21 dB) sommées pour que les voix se brouillent ; passe-haut 140 Hz (ronflement à 100 Hz),
  # passe-bas 2,4 kHz en cascade (voix étouffées, loin ; coupe aussi un sifflement à 5,5 kHz), encoches sur les raies fixes du lieu (230, 716, 807, 1047, 1153 Hz) pour
  # qu'aucune note tenue ne subsiste ; déclic ; compresseur doux.
  local mf="highpass=f=140:poles=2,lowpass=f=2400:poles=2,lowpass=f=2400:poles=2"
  for hz in 230 716 807 1047 1153; do mf="$mf,bandreject=f=$hz:width_type=h:w=14"; done
  mf="$mf,adeclick,acompressor=threshold=0.04:ratio=3:attack=60:release=500:makeup=1"
  fen "$S/marche_559874.mp3" 22 "$mf" "$T/m1.wav"
  fen "$S/marche_559874.mp3" 66 "$mf,volume=-1dB" "$T/m2.wav"
  $FF -i "$T/m1.wav" -i "$T/m2.wav" -filter_complex "amix=inputs=2:normalize=0" -c:a pcm_f32le "$T/m.wav"
  boucle "$T/m.wav" "$T/m_b.wav"; niveau "$T/m_b.wav" "$D/marche.wav" -30
  # AMBIANCE BAGDAD : marché lointain (0 dB) + eau (-5 dB) + oiseaux épars (-6 dB), remise à -30 LUFS
  $FF -i "$D/marche.wav" -i "$D/eau.wav" -i "$D/oiseaux.wav" -filter_complex "[1]volume=-5dB[e];[2]volume=-6dB[o];[0][e][o]amix=inputs=3:normalize=0" -c:a pcm_f32le "$T/b.wav"
  niveau "$T/b.wav" "$D/ambiance_bagdad.wav" -30
  rm -rf "$T"
}
if ! ambiances; then echo "ATTENTION : les ambiances de lieu (oiseaux, eau, marche, ambiance_bagdad) n'ont pas pu être faites (réseau ?) ; les trois sons de base sont prêts." >&2; fi
ls -la "$D"
