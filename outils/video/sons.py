"""Effets sonores et ambiances (jamais de musique : style Silhouette). Stable Audio Open 1.0 (licence
Stability Community : gratuite sous 1 M$ de revenus annuels), accord donné sur Hugging Face le 19/12/2026.
python sons.py "description en anglais" sortie.wav [secondes] [nombre_de_variantes]"""
import os, sys
os.environ.setdefault("HF_TOKEN", "hf_proxyinjectedplaceholder000000000")
import soundfile as sf, torch
from diffusers import StableAudioPipeline
texte, sortie = sys.argv[1], sys.argv[2]
duree = float(sys.argv[3]) if len(sys.argv) > 3 else 3.0
n = int(sys.argv[4]) if len(sys.argv) > 4 else 1
etapes = int(os.environ.get("ETAPES", "30"))
pipe = StableAudioPipeline.from_pretrained("stabilityai/stable-audio-open-1.0", torch_dtype=torch.float32)
sons = pipe(texte + ", sound effect, no music, no melody, no instruments",
            negative_prompt="music, melody, song, instruments, drums, beat, vocals, low quality",
            num_inference_steps=etapes, audio_end_in_s=duree, num_waveforms_per_prompt=n,
            generator=torch.Generator("cpu").manual_seed(0)).audios
for i, s in enumerate(sons):
    nom = sortie if n == 1 else sortie.replace(".wav", f"_{i + 1}.wav")
    sf.write(nom, s.T.float().numpy(), pipe.vae.sampling_rate)
    print(nom)
