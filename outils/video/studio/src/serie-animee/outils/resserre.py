"""Mini-série animée : raccourcit les silences à l'intérieur d'une réplique, sans toucher à la voix (ni hauteur, ni vitesse).
Usage : python resserre.py <garde en secondes> <voix.wav> [autre.wav …]      (avec /opt/outils-video/.venv ; le fichier est réécrit sur place)
Un silence plus long que `garde` est ramené à `garde` ; les silences du début et de la fin ne sont pas touchés (c'est `caler.py` qui les coupe)."""
import sys
import numpy as np, soundfile as sf

garde = float(sys.argv[1])
for f in sys.argv[2:]:
    x, sr = sf.read(f); x = x.mean(1) if x.ndim > 1 else x; n = int(.01 * sr); e = np.array([np.sqrt(np.mean(x[i:i + n] ** 2)) for i in range(0, len(x) - n, n)]); calme = e < .035 * e.max(); r, i = [], 0
    while i < len(calme):
        j = i
        while j < len(calme) and calme[j] == calme[i]: j += 1
        if calme[i] and i > 0 and j < len(calme) and (j - i) * .01 > garde: r.append((i, j))
        i = j
    parle = np.flatnonzero(~calme); r = [q for q in r if parle[0] < q[0] and q[1] < parle[-1]]; m = int(garde * 50); k = int(.004 * sr); y = x.copy(); morceaux, a = [], 0
    for i, j in r: c, d = (i + m) * n, (j - m) * n; y[c - k:c] *= np.linspace(1, 0, k); y[d:d + k] *= np.linspace(0, 1, k); morceaux.append(y[a:c]); a = d
    y = np.concatenate(morceaux + [y[a:]]); sf.write(f, y, sr); print(f.split("/")[-1], f"{len(x) / sr:.2f} s devient {len(y) / sr:.2f} s", [f"{(j - i) * .01:.2f}" for i, j in r])
