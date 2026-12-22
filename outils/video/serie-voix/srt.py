"""Écrit les sous-titres .srt d'une vidéo de la deuxième série : français et anglais, aux mêmes instants que l'image.

Usage : python srt.py v06d [dossier de sortie]     (par défaut : studio/out)
Écrit v06d.fr.srt et v06d.en.srt : à joindre sur YouTube et Facebook ; ils sont déjà incrustés dans l'image.
Les instants suivent `creerMoteur` (studio/src/pubs/serie2/temps.ts) : début 0,12 s, `ecart` entre deux phrases.
"""
import json, re, sys
from pathlib import Path

R = Path(__file__).resolve().parent.parent / "studio"


def heure(t):
    ms = max(0, round(t * 1000))
    return f"{ms // 3600000:02d}:{ms // 60000 % 60:02d}:{ms // 1000 % 60:02d},{ms % 1000:03d}"


def morceaux(texte, maxi):
    """Des lignes lisibles : par phrase, puis coupées près d'une virgule ou du milieu."""
    sortie = []
    for p in re.findall(r"[^.?!…]+[.?!…]+[»”\"]*\s*|[^.?!…]+$", texte.replace("rewayahacademy.com", "rewayahacademy·com")):
        p = p.strip().replace("·", ".")
        while len(p) > maxi:
            coupes = [m.start() for m in re.finditer(" ", p) if 12 < m.start() < len(p) - 12]
            if not coupes:
                break
            but = min(len(p) / 2, maxi)
            c = min(coupes, key=lambda i: abs(i - but) - (10 if p[i - 1] in ",:;" else 0) + (999 if i > maxi else 0))
            sortie.append(p[:c]); p = p[c + 1:]
        sortie.append(p)
    return [x for x in sortie if x]


def ecrire(video, dossier):
    d = json.load(open(R / f"src/pubs/serie2/textes/{video}.json", encoding="utf-8"))
    mes = json.load(open(R / f"src/pubs/serie2/mesures/{video}.json", encoding="utf-8"))
    ecart, t = d.get("ecart", 0.12), 0.12
    lots = {"fr": [], "en": []}
    for l in d["lignes"]:
        t += l.get("avant", 0)
        duree = mes[l["id"]]["duree"]
        for langue, texte in (("fr", l["texte"]), ("en", l["en"])):
            ms = morceaux(texte, 46)
            total, a = sum(len(x) for x in ms), t
            for x in ms:
                b = a + duree * len(x) / total
                lots[langue].append((a, b, x)); a = b
        t += duree + ecart + l.get("apres", 0)
    dossier.mkdir(parents=True, exist_ok=True)
    for langue, lot in lots.items():
        f = dossier / f"{video}.{langue}.srt"
        f.write_text("\n".join(f"{i}\n{heure(a)} --> {heure(b)}\n{x}\n" for i, (a, b, x) in enumerate(lot, 1)), encoding="utf-8")
        print(f, len(lot))


if __name__ == "__main__":
    ecrire(sys.argv[1], Path(sys.argv[2]) if len(sys.argv) > 2 else R / "out")
