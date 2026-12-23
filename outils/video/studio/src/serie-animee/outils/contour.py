"""Mini-série animée : la hauteur d'une voix, dixième de seconde par dixième de seconde.
Usage : python contour.py voix.wav [autre.wav …]      (avec /opt/outils-video/.venv ; rapide, aucun modèle)
Un nombre : la hauteur en Hz ; « s » : un son sans hauteur (s, ch, f) ; « · » : un silence. Sert à voir si deux voix se sont échangé une partie d'une réplique (Khadija vers 230, Bilal vers 110) : les mots sont justes, seule la hauteur le dit."""
import sys, numpy as np, soundfile as sf
for f in sys.argv[1:]:
    x,sr=sf.read(f); x=x.mean(1) if x.ndim>1 else x; n=int(.05*sr); r=[]; m=0
    for i in range(0,len(x)-n,int(.1*sr)):
        s=x[i:i+n]*np.hanning(n); e=np.sqrt(np.mean(s**2)+1e-12); c=np.correlate(s,s,'full')[n-1:]; lo,hi=int(sr/600),int(sr/70); j=lo+int(np.argmax(c[lo:hi])); r.append((sr/j if c[j]/c[0]>.45 else 0,e))
    m=max(q[1] for q in r); print(f.split('/')[-2]+'/'+f.split('/')[-1], f"{len(x)/sr:.2f}s", " ".join(f"{int(q[0])}" if q[0] and q[1]>.08*m else ("·" if q[1]<.08*m else "s") for q in r))
