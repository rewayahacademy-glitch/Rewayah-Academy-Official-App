"""Voix off en français avec Chatterbox Multilingual (gratuit, local, processeur suffit).
Usage : python -I voix.py "Texte à dire" sortie.wav [voix_reference.wav]
Une voix de référence (10 s propres) se clone seulement avec l'accord écrit de la personne."""
import sys
import torchaudio as ta
from chatterbox.mtl_tts import ChatterboxMultilingualTTS

texte, sortie = sys.argv[1], sys.argv[2]
ref = sys.argv[3] if len(sys.argv) > 3 else None
m = ChatterboxMultilingualTTS.from_pretrained(device="cpu")
wav = m.generate(texte, language_id="fr", audio_prompt_path=ref) if ref else m.generate(texte, language_id="fr")
ta.save(sortie, wav, m.sr)
