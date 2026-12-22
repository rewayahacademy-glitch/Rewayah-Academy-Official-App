"""Mini-série animée : note plusieurs prises d'une même phrase, sans oreille. Une ligne par prise : les mots sont-ils là (0 à 1), combien de temps, quelle hauteur, quelle vie.
Usage : python noter.py <demandes.json> <dossier des prises>      (avec /opt/outils-video/.venv ; prises <id>.pNN.wav)
Ces nombres écartent les prises ratées ; ils ne disent pas laquelle est belle. C'est le directeur qui l'entend."""
import glob, json, os, sys, warnings; warnings.filterwarnings("ignore")
import librosa, numpy as np, soundfile as sf, torch, torchaudio as ta
from caler import jetons, lettres, levres_du_mot


def main(demandes, dossier):
    p = ta.pipelines.MMS_FA; m, dico = p.get_model(with_star=False).eval(), p.get_dict(star=None)
    for d in json.load(open(demandes, encoding="utf-8")):
        suite = [c for w in jetons(d["texte"]) if lettres(w) for c in levres_du_mot(w)[0]]
        for f in sorted(glob.glob(f"{dossier}/{d['id']}.p*.wav")):
            x, sr = sf.read(f, always_2d=True); y = librosa.resample(x.mean(1).astype(np.float32), orig_sr=sr, target_sr=16000)
            with torch.inference_mode(): em, _ = m(torch.tensor(y)[None])
            try: a, s = ta.functional.forced_align(em, torch.tensor([[dico[c] for c in suite]], dtype=torch.int32), blank=0); sp = ta.functional.merge_tokens(a[0], s[0].exp()); note = float(np.mean([q.score for q in sp]))
            except Exception: note = 0.0
            e = librosa.feature.rms(y=y, frame_length=800, hop_length=160)[0]; on = np.where(e > max(0.01, e.max() * 0.08))[0]; f0 = librosa.yin(y, fmin=70, fmax=560, sr=16000, frame_length=1024, hop_length=160)[: len(e)]; g = f0[: len(e)][e[: len(f0)] > e.max() * 0.3]
            print(f"{d['id']} {os.path.basename(f)[-7:-4]}  mots {note:.2f}  parole {(on[-1] - on[0]) / 100 if len(on) else 0:4.2f} s  hauteur {np.median(g):3.0f} Hz  vie {12 * np.log2(np.percentile(g, 90) / np.percentile(g, 10)):4.1f} demi-tons  force {20 * np.log10(e.max()):5.1f} dB  {d['texte']}")


if __name__ == "__main__": main(*sys.argv[1:3])
