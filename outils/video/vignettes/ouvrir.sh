#!/usr/bin/env bash
# Un film qui commence par sa vignette, le temps d'un clin d'œil : c'est la première image que Facebook montre en couverture.
#   bash ouvrir.sh <film.mp4> <vignette.png> <sortie.mp4> [images]      images : 2 par défaut, soit un quinzième de seconde
# Les premières images sont remplacées, pas ajoutées : même nombre d'images, même durée, et le son est recopié tel quel, au bit près.
# Les couleurs de la vignette sont écrites comme celles de nos films (bt601, sans étiquette) : mesuré le 24/12/2026 sur trois couvertures Facebook.
# Finit par ses propres contrôles et s'arrête au premier qui échoue.
set -euo pipefail
film=$1; vignette=$2; sortie=$3; n=${4:-2}
ffmpeg -nostdin -loglevel error -y -i "$film" -i "$vignette" -filter_complex \
  "[1:v]scale=1080:1920:flags=lanczos:out_color_matrix=bt601:out_range=tv,format=yuv420p[v];[0:v][v]overlay=enable='lt(n,$n)':format=yuv420:eof_action=repeat[s]" \
  -map "[s]" -map 0:a -c:a copy -c:v libx264 -preset slow -crf 14 -profile:v high -level 4.0 -pix_fmt yuv420p -g 250 -force_key_frames "expr:eq(n,0)+eq(n,$n)" \
  -color_range tv -color_primaries bt709 -color_trc iec61966-2-1 -movflags +faststart "$sortie"
python3 - "$film" "$vignette" "$sortie" "$n" <<'PY'
import json, re, subprocess, sys
film, vignette, sortie, n = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4]); mal = []
def sonde(f): return json.loads(subprocess.run(["ffprobe", "-v", "error", "-count_frames", "-show_streams", "-show_format", "-of", "json", f], capture_output=True, text=True).stdout)
def son(f): return subprocess.run(["ffmpeg", "-v", "error", "-i", f, "-map", "0:a", "-c", "copy", "-f", "md5", "-"], capture_output=True, text=True).stdout.strip()
a, b = sonde(film), sonde(sortie); va, vb = a["streams"][0], b["streams"][0]
def dit(quoi, vrai, detail=""):
    print("vrai " if vrai else "FAUX ", quoi, detail); mal.append(quoi) if not vrai else None
dit("même nombre d'images", va["nb_read_frames"] == vb["nb_read_frames"], vb["nb_read_frames"])
dit("même durée", a["format"]["duration"] == b["format"]["duration"], b["format"]["duration"] + " s")
dit("même son, au bit près", son(film) == son(sortie))
r = subprocess.run(["ffmpeg", "-nostdin", "-v", "info", "-i", film, "-i", sortie, "-lavfi", f"[0:v]trim=start_frame={n},setpts=PTS-STARTPTS[a];[1:v]trim=start_frame={n},setpts=PTS-STARTPTS[b];[a][b]ssim=stats_file=-", "-f", "null", "-"], capture_output=True, text=True)
s = [float(x) for x in re.findall(r"All:([\d.]+)", r.stdout)]
dit("le reste du film est pareil", min(s) > 0.985 and sum(s) / len(s) > 0.995, f"ressemblance {sum(s) / len(s):.4f} en moyenne, {min(s):.4f} au plus bas, sur {len(s)} images")
r = subprocess.run(["ffmpeg", "-nostdin", "-v", "info", "-i", sortie, "-i", vignette, "-lavfi", f"[0:v]trim=end_frame=1,scale=in_color_matrix=bt601:in_range=tv,format=rgb24[a];[1:v]scale=1080:1920,format=rgb24[b];[a][b]ssim", "-f", "null", "-"], capture_output=True, text=True)
x = float(re.findall(r"All:([\d.]+)", r.stderr)[-1]); dit("la première image est la vignette", x > 0.97, f"{x:.4f}")
print(f"poids {int(a['format']['size']) / 1e6:.1f} Mo, puis {int(b['format']['size']) / 1e6:.1f} Mo"); sys.exit(1 if mal else 0)
PY
