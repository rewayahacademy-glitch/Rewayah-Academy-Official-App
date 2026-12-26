"""Où commence chaque verset, qui lit (le cheikh ou les enfants), pour les lectures « enseignant » d'Al-Minshawi (IslamHouse).
Le cheikh a une voix grave (90 à 235 Hz), le chœur d'enfants n'a presque rien sous 250 Hz : on les sépare par là. Les durées des versets
(comptées à part) servent de contrôle : chaque début trouvé doit tomber au même endroit. python couper.py <dossier> <durees.json> <sortie> [sourates]"""
import json,sys,subprocess,numpy as np
from concurrent.futures import ProcessPoolExecutor
SR=16000; H=320; W=1024
def lire(f): return np.frombuffer(subprocess.run(["ffmpeg","-v","quiet","-i",f,"-ac","1","-ar",str(SR),"-f","f32le","-"],capture_output=True).stdout,np.float32)
def traits(x):
    n=(len(x)-W)//H; fen=np.hanning(W).astype(np.float32); fr=np.fft.rfftfreq(W,1/SR); I=np.arange(W)[None,:]+H*np.arange(n)[:,None]; out=[]
    for k in range(0,n,4000):
        P=np.abs(np.fft.rfft(x[I[k:k+4000]]*fen,axis=1))**2; b=lambda a,c: P[:,(fr>=a)&(fr<c)].sum(1)+1e-9
        out.append(np.stack([10*np.log10(b(80,7000)),10*np.log10(b(90,235)/b(255,500)),10*np.log10(b(90,500))],1))
    return np.concatenate(out)
SEUIL=-10.5
def etats(T):
    """0 silence, 1 cheikh, 2 enfants, par le chemin le plus vraisemblable (changer coûte). Un son sans voix (s, f, ch) ne dit rien de qui parle."""
    e=T[:,0]; haut=np.percentile(e,90); s=np.clip((haut-32-e)/6,-3,3); v=T[:,2]; voisee=np.clip((v-(np.percentile(v,90)-24))/8,0,1); g=np.clip((T[:,1]-SEUIL)/4,-2.5,2.5)*voisee
    C=np.stack([-s*1.2, s-g, s+g],1); n=len(C); cout=np.array([[0,9,9],[9,0,20],[9,20,0]],float); D=np.zeros((n,3)); B=np.zeros((n,3),int); D[0]=C[0]
    for i in range(1,n):
        M=D[i-1][:,None]+cout; B[i]=M.argmin(0); D[i]=M.min(0)+C[i]
    z=np.zeros(n,int); z[-1]=D[-1].argmin()
    for i in range(n-1,0,-1): z[i-1]=B[i][z[i]]
    return z
def blocs(z):
    B=[]; i=0
    for j in range(1,len(z)+1):
        if j==len(z) or z[j]!=z[i]:
            B.append([int(z[i]),i*H/SR,j*H/SR]); i=j
    return B
def une(a):
    s,dossier,dur=a; joint={92:20}.get(s)
    if joint: dur=dur[:joint-1]+[dur[joint-1]+dur[joint]]+dur[joint+1:]
    x=lire(f"{dossier}/menshawi_{s:03d}.mp3"); T=traits(x); B=[b for b in blocs(etats(T)) if b[0]]; F=[]
    for b in B:
        if F and F[-1][0]==b[0]: F[-1][2]=b[2]
        elif b[2]-b[1]>=.35: F.append(b[:])
    # les débuts possibles : là où le cheikh commence, juste après les enfants (la première lecture, avant le verset 1, est la basmala ou la demande de protection)
    deb=[b[1] for i,b in enumerate(F) if b[0]==1 and i and F[i-1][0]==2]; L=len(x)/SR; n=len(dur); INF=1e9
    # une suite de débuts toujours croissante, où chaque verset dure ce qu'il doit durer
    D=np.full((n,len(deb)),INF); Q=np.zeros((n,len(deb)),int); D[0,:]=[0 if t<20 else INF for t in deb]
    for i in range(1,n):
        for k,t in enumerate(deb):
            c=[D[i-1,q]+min(abs((t-deb[q])-dur[i-1]),6) if q<k else INF for q in range(k)]
            if c: Q[i,k]=int(np.argmin(c)); D[i,k]=min(c)
    der=F[-1][2]; fin=[D[n-1,k]+min(abs(der-t-dur[-1]),6) for k,t in enumerate(deb)]; k=int(np.argmin(fin)); S_=[k]
    for i in range(n-1,0,-1): k=Q[i,k]; S_.append(k)
    V=[deb[k] for k in reversed(S_)]; d0=V[0]; V2=V+[der+.05]; out=[]
    for i in range(n): out.append([[b[0],round(max(b[1],V2[i]),2),round(min(b[2],V2[i+1]),2)] for b in F if b[2]>V2[i]+.05 and b[1]<V2[i+1]-.05])
    # Un verset où le partage n'est pas crédible (l'un parle bien plus longtemps que l'autre, ou un morceau minuscule) : on coupe au creux le plus proche du milieu.
    e=T[:,0]; repris=[]
    for i in range(n):
        c=sum(b[2]-b[1] for b in out[i] if b[0]==1); f=sum(b[2]-b[1] for b in out[i] if b[0]==2)
        if .62<f/max(c,.1)<1.6 and min(b[2]-b[1] for b in out[i])>.8: continue
        a,z=V2[i],min(V2[i+1],der); m=(a+z)/2; I=np.arange(int((m-.55)*SR/H),int((m+.55)*SR/H)); q=e[I]+np.abs(I*H/SR-m)*6; t=round(float(I[int(np.argmin(q))]*H/SR),2); repris.append(i+1); out[i]=[[1,round(a,2),t],[2,t,round(z-.02,2)]]
    if joint: out.insert(joint,[])
    lon=[V2[i+1]-V2[i]-dur[i] for i in range(n)]; best=(float(np.mean(np.abs(lon))),d0)
    ecarts=[round(v,2) for v in lon]
    return s,{"duree":round(L,2),"debut":round(d0,2),"ecart":round(best[0],2),"pire":max(map(abs,ecarts)),"avant":[[b[0],round(b[1],2),round(b[2],2)] for b in F if b[1]<d0-.05],"versets":out,"repris":repris,"ensemble":[joint,joint+1] if joint else [],"ecarts":ecarts}
if __name__=="__main__":
    dossier,durees,sortie=sys.argv[1:4]; D={int(k):v for k,v in json.load(open(durees)).items()}; K=[int(k) for k in sys.argv[4:]] or list(D)
    with ProcessPoolExecutor(3) as p: R=dict(p.map(une,[(s,dossier,D[s]) for s in K]))
    json.dump(R,open(sortie,"w"))
    for s in K:
        r=R[s]; print(s,"repris",r["repris"],"versets",len(r["versets"]),"écart moyen",r["ecart"],"pire",r["pire"],"avant",r["avant"],"| sans enfants:",[i+1 for i,v in enumerate(r["versets"]) if not any(b[0]==2 for b in v)],"| en plusieurs fois:",{i+1:sum(1 for b in v if b[0]==1) for i,v in enumerate(r["versets"]) if sum(1 for b in v if b[0]==1)>1})
