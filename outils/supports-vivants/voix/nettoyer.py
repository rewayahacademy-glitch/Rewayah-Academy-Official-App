"""Nettoie une vraie voix (souffle, écho) sans rien y ajouter : chaque fréquence est seulement baissée là où ce n'est pas la voix. Aucun son n'est fabriqué.

Usage : python voix/nettoyer.py <modèle deepfilter.onnx> <entrée> <sortie.wav> [plafond en dB, 16]
Le modèle : DeepFilterNet3 (Hendrik Schröter, MIT ou Apache-2.0), version ONNX de huggingface.co/soniqo/DeepFilterNet3-ONNX. Il faut `pip install deepfilterlib onnxruntime`.
On ne descend jamais une fréquence de plus que le plafond : la voix garde son grain. Un enseignant écoute quand même avant tout usage par un élève."""
import subprocess, sys
import numpy as np, soundfile as sf, onnxruntime as ort
from libdf import DF, erb, erb_norm, unit_norm
SR = 48000

def nettoyer(x, modele, plafond=16.0):
    d, s = DF(sr=SR, fft_size=960, hop_size=480, nb_bands=32, min_nb_erb_freqs=2), ort.InferenceSession(modele, providers=["CPUExecutionProvider"]); n = len(x); x = np.concatenate([x, np.zeros(960 + (-n) % 480, np.float32)]).astype(np.float32)
    S = d.analysis(x[None]); fe, fs = erb_norm(erb(S, d.erb_widths()), .99), unit_norm(S[..., :96].copy(), .99); T = S.shape[1]
    m, c = s.run(None, {"feat_erb": fe[None].astype(np.float32), "feat_spec": np.stack([fs.real, fs.imag], 1).astype(np.float32)}); S0, W = S[0], np.asarray(d.erb_widths()).astype(int)
    haut = S0 * np.repeat(m[0, 0], W, axis=1); C = c[0, ..., 0] + 1j * c[0, ..., 1]; P = np.pad(S0[:, :96], ((2, 2), (0, 0))); bas = sum(P[i:i + T] * C[i] for i in range(5)); Y = haut.copy(); Y[:, :96] = bas
    k = 10 ** (-plafond / 20); Y = S0 * k + Y * (1 - k); y = d.synthesis(Y[None].astype(np.complex64))[0]; return y[480:480 + n]

if __name__ == "__main__":
    m, e, o = sys.argv[1:4]; x = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", e, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout, np.float32).copy()
    sf.write(o, nettoyer(x, m, float(sys.argv[4]) if len(sys.argv) > 4 else 16.0), SR, subtype="FLOAT"); print("NET", o)
