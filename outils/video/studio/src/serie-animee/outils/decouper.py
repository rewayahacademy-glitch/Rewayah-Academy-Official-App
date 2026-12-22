"""Mini-série animée : une prise entière d'un personnage devient une voix par réplique.
Un personnage enregistre toutes ses répliques d'un seul souffle (son timbre reste le même) ; ici on retrouve chaque mot dans le son et on coupe dans les silences.
Usage : python decouper.py <fiche.json> <qui[,qui]> <prise.wav> <dossier de sortie>      (avec /opt/outils-video/.venv)
Écrit <id>.wav par réplique et dit, pour chacune, si les mots sont bien là (note de 0 à 1 ; sous 0,35 la phrase est à réécouter ou à refaire)."""
import json, os, sys
import numpy as np, soundfile as sf, torch, torchaudio as ta
from caler import DIRE, jetons, lettres, levres_du_mot


def main(fiche, qui, prise, sortie):
    L = [l for l in json.load(open(fiche, encoding="utf-8"))["lignes"] if l["qui"] in qui.split(",") and not l.get("muet")]; os.makedirs(sortie, exist_ok=True)
    x, sr = sf.read(prise, always_2d=True); x = x.mean(1); paquet = ta.pipelines.MMS_FA; modele, dico = paquet.get_model(with_star=False).eval(), paquet.get_dict(star=None)
    suite, bornes = [], []
    for l in L:
        dit = l.get("dit") or l["texte"]
        for u, v in DIRE: dit = dit.replace(u, v)
        a = len(suite); [suite.extend(levres_du_mot(m)[0]) for m in jetons(dit) if lettres(m)]; bornes.append((a, len(suite)))
    with torch.inference_mode(): em, _ = modele(ta.functional.resample(torch.tensor(x, dtype=torch.float32)[None], sr, 16000))
    ali, sc = ta.functional.forced_align(em, torch.tensor([[dico[c] for c in suite]], dtype=torch.int32), blank=0); sp = ta.functional.merge_tokens(ali[0], sc[0].exp()); r = len(x) / sr / em.shape[1]
    pas = int(sr * 0.01); e = np.array([np.sqrt(np.mean(x[i:i + pas] ** 2) + 1e-12) for i in range(0, len(x) - pas, pas)]); e = np.convolve(e, np.ones(5) / 5, "same")
    seuil = max(0.0035, 0.05 * np.percentile(e, 98))
    def creux(t1):
        """Juste avant la réplique qui commence vers `t1` : la fin du dernier silence (0,12 s au moins) qui la précède."""
        k = min(len(e) - 1, int((t1 + 0.07) * 100))
        while k > 0:
            if e[k] < seuil:
                m = k
                while m > 0 and e[m] < seuil: m -= 1
                if k - m >= 12: return max((m + k) / 200, k / 100 - 0.09)
                k = m
            k -= 1
        return max(0.0, t1 - 0.05)
    coupes = [0.0] + [creux(sp[bornes[k + 1][0]].start * r) for k in range(len(L) - 1)] + [len(x) / sr]
    for k, l in enumerate(L):
        a, b = bornes[k]; note = float(np.mean([s.score for s in sp[a:b]])); y = x[int(coupes[k] * sr):int(coupes[k + 1] * sr)]; sf.write(f"{sortie}/{l['id']}.wav", y, sr, subtype="PCM_16")
        print(f"{l['id']}  {coupes[k]:6.2f} à {coupes[k + 1]:6.2f}  parole {sp[a].start * r:6.2f} à {sp[b - 1].end * r:6.2f}  note {note:.2f}{'  À REVOIR' if note < 0.35 else ''}  {l['texte']}")


if __name__ == "__main__": main(*sys.argv[1:5])
