"""Un mp3 publié ailleurs, lu sans le copier ni le couper : ses repères (l'octet dit l'instant, parce que son débit est constant) et sa force."""
import subprocess, sys
import numpy as np

def images(f):
    """L'octet de la première image, le débit, les échantillons ; et la preuve que rien ne change d'une image à l'autre."""
    b = open(f, "rb").read(); i = 10 + ((b[6] & 127) << 21 | (b[7] & 127) << 14 | (b[8] & 127) << 7 | (b[9] & 127)) if b[:3] == b"ID3" else 0
    while not (b[i] == 0xFF and b[i + 1] & 0xE0 == 0xE0): i += 1
    if any(x in b[i:i + 200] for x in (b"Xing", b"Info", b"VBRI")): e0 = None
    h, vus = i, set()
    while i + 4 < len(b) and b[i] == 0xFF and b[i + 1] & 0xE0 == 0xE0:
        v = (b[i + 1] >> 3) & 3; d = ([0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320] if v == 3 else [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160])[b[i + 2] >> 4] * 1000; e = {3: [44100, 48000, 32000], 2: [22050, 24000, 16000], 0: [11025, 12000, 8000]}[v][(b[i + 2] >> 2) & 3]; m = 1152 if v == 3 else 576
        vus.add((d, e, m)); i += m // 8 * d // e + ((b[i + 2] >> 1) & 1)
    if len(vus) != 1 or len(b) - i > 200: sys.exit(f"ARRÊT : {f} n'a pas un débit constant, {vus}, reste {len(b) - i}")
    d, e, m = vus.pop(); return {"o": len(b), "h": h, "d": d, "e": e, "n": m}, any(x in b[h:h + 200] for x in (b"Xing", b"Info", b"VBRI"))
def lis(f, a, b, sr): return np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", f, "-ac", "1", "-ar", str(sr), "-f", "f32le", "-"], capture_output=True, check=True).stdout, np.float32)[int(a * sr):int(b * sr)].copy()
def force(x):
    h = int(.03 * 44100); e = np.sqrt((x[:len(x) // h * h].reshape(-1, h) ** 2).mean(1)); return float(np.sqrt((e[e > e.max() * .16] ** 2).mean()))
