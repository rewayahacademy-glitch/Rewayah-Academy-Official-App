"""Finit le son d'une vidéo rendue, sans toucher à l'image (-c:v copy).

Deux passes : on mesure d'abord (force intégrée, pic vrai), puis on applique un gain fixe et un limiteur doux
(suréchantillonné, pour tenir le pic vrai), et on encode en AAC 256 kbit/s. Le résultat est remesuré sur le fichier
écrit ; si l'encodage ou le limiteur l'ont déplacé, on corrige et on recommence (4 essais au plus).

Cible : -14 LUFS intégrés, pic vrai au plus -1,5 dBTP.

Usage : python finir.py rendu.mp4 [fini.mp4]      (par défaut : rendu-fini.mp4, à côté)
"""
import json, re, subprocess, sys
from pathlib import Path

CIBLE, PIC_MAX = -14.0, -1.5
FF = ["ffmpeg", "-nostdin", "-hide_banner", "-threads", "2"]


def mesure(chemin):
    """Force intégrée, pic vrai et étendue du son d'un fichier (filtre loudnorm, en simple lecture)."""
    r = subprocess.run(FF + ["-i", str(chemin), "-map", "0:a:0", "-af", "loudnorm=I=-14:TP=-1.5:LRA=11:print_format=json", "-f", "null", "-"],
                       capture_output=True, text=True)
    blocs = re.findall(r"\{[^{}]*\"input_i\"[^{}]*\}", r.stderr)
    if r.returncode or not blocs:
        sys.exit("mesure impossible :\n" + r.stderr[-800:])
    d = json.loads(blocs[-1])
    return float(d["input_i"]), float(d["input_tp"]), float(d["input_lra"])


def empreinte_image(chemin):
    """Empreinte du flux d'image, pour prouver qu'il n'a pas été réencodé."""
    r = subprocess.run(FF + ["-i", str(chemin), "-map", "0:v:0", "-c", "copy", "-f", "md5", "-"], capture_output=True, text=True)
    return r.stdout.strip()


def finir(source, sortie):
    i0, tp0, lra0 = mesure(source)
    print(f"avant : {i0:.1f} LUFS, pic vrai {tp0:.1f} dBTP, étendue {lra0:.1f} LU")
    if i0 < -60:
        sys.exit("le son est presque vide : rien à finir")
    gain, plafond = CIBLE - i0, PIC_MAX - 0.5
    for essai in range(1, 5):
        # gain fixe (aucune pompe), puis limiteur à 192 kHz pour voir les pics entre les échantillons
        chaine = (f"volume={gain:.2f}dB,aresample=192000:resampler=soxr,"
                  f"alimiter=limit={10 ** (plafond / 20):.4f}:attack=4:release=80:level=false,aresample=48000:resampler=soxr")
        r = subprocess.run(FF + ["-y", "-i", str(source), "-map", "0:v:0", "-map", "0:a:0", "-c:v", "copy", "-af", chaine,
                                 "-c:a", "aac", "-b:a", "256k", "-ar", "48000", "-ac", "2", "-movflags", "+faststart", str(sortie)],
                           capture_output=True, text=True)
        if r.returncode:
            if "soxr" in r.stderr and "resampler" in chaine:
                sys.exit("ffmpeg sans soxr : retirer « :resampler=soxr » de finir.py")
            sys.exit("encodage impossible :\n" + r.stderr[-800:])
        i1, tp1, lra1 = mesure(sortie)
        print(f"essai {essai} : gain {gain:+.2f} dB, plafond {plafond:.2f} dB → {i1:.1f} LUFS, pic vrai {tp1:.1f} dBTP, étendue {lra1:.1f} LU")
        bon_i, bon_tp = abs(i1 - CIBLE) <= 0.3, tp1 <= PIC_MAX
        if bon_i and bon_tp:
            break
        if not bon_i:
            gain += CIBLE - i1
        if not bon_tp:
            plafond -= (tp1 - PIC_MAX) + 0.2
    meme = empreinte_image(source) == empreinte_image(sortie)
    print(f"image : {'identique (copiée telle quelle)' if meme else 'DIFFÉRENTE'}")
    print(f"limiteur : {max(0.0, tp0 + gain - plafond):.1f} dB retenus au plus sur les crêtes")
    verdict = bon_i and bon_tp and meme
    print(("BON : " if verdict else "À REVOIR : ") + f"{sortie}  ({i1:.1f} LUFS pour {CIBLE}, pic vrai {tp1:.1f} dBTP pour {PIC_MAX} au plus)")
    return verdict


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    src = Path(sys.argv[1])
    dst = Path(sys.argv[2]) if len(sys.argv) > 2 else src.with_name(src.stem + "-fini.mp4")
    if dst.resolve() == src.resolve():
        sys.exit("la sortie doit être un autre fichier que le rendu")
    sys.exit(0 if finir(src, dst) else 1)
