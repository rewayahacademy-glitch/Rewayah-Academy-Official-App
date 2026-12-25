"""Un film refait à côté de l'ancien : même durée, même son, et l'image ne change qu'au passage corrigé.
usage : python3 comparer_films.py <ancien.mp4> <nouveau.mp4> <sortie.png> [début fin]      (secondes où le changement est attendu)"""
import sys,subprocess,json,hashlib,numpy as np
A,B,S=sys.argv[1:4]; att=tuple(map(float,sys.argv[4:6])) if len(sys.argv)>5 else (150,162)
def sonde(p):
    d=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-show_format','-of','json',p])); v=next(s for s in d['streams'] if s['codec_type']=='video'); a=next(s for s in d['streams'] if s['codec_type']=='audio')
    n,m=map(int,v['avg_frame_rate'].split('/')); h=hashlib.sha256(open(p,'rb').read()).hexdigest()
    return dict(empreinte=h[:16],octets=int(d['format']['size']),secondes=float(d['format']['duration']),taille=(v['width'],v['height']),video=v['codec_name'],pix=v.get('pix_fmt'),couleurs=(v.get('color_space'),v.get('color_transfer'),v.get('color_primaries')),ips=n/m,images=v.get('nb_frames'),son=a['codec_name'],hz=a['sample_rate'],canaux=a['channels']),h
a,ha=sonde(A); b,hb=sonde(B)
for k in a: print(f"{k:10}",a[k],'|',b[k],'' if a[k]==b[k] else '   <- différent')
print('empreinte entière du nouveau :',hb)
pcm=lambda p: np.frombuffer(subprocess.check_output(['ffmpeg','-v','error','-i',p,'-vn','-ac','1','-ar','16000','-f','s16le','-']),np.int16).astype(np.float32)
x,y=pcm(A),pcm(B); n=min(len(x),len(y)); e=np.abs(x[:n]-y[:n]); print('son : écart de longueur',abs(len(x)-len(y)),'échantillons ; écart moyen',round(float(e.mean()),3),'; écart le plus fort',float(e.max()),'à',round(float(e.argmax())/16000,2),'s')
w,h=(192,108) if a['taille'][0]>a['taille'][1] else (108,192)
ouvre=lambda p: subprocess.Popen(['ffmpeg','-v','error','-i',p,'-an','-vf',f'scale={w}:{h}:flags=area,format=gray','-f','rawvideo','-'],stdout=subprocess.PIPE,bufsize=10**7)
P,Q=ouvre(A),ouvre(B); D=[]; t=w*h
while True:
    u,v=P.stdout.read(t),Q.stdout.read(t)
    if len(u)<t or len(v)<t: print('images lues :',len(D),'; reste',len(u),len(v)); break
    d=np.abs(np.frombuffer(u,np.uint8).astype(np.int16)-np.frombuffer(v,np.uint8)); D.append((d.mean(),d.max()))
D=np.array(D); f=a['ips']; seuil=(D[:,1]>14); Z=[]; i=0
while i<len(seuil):
    if seuil[i]:
        j=i
        while j+1<len(seuil) and seuil[j+1:j+1+int(f/2)].any(): j+=1
        Z.append((round(i/f,2),round(j/f,2),round(float(D[i:j+1,1].max()),1),round(float(D[i:j+1,0].max()),2))); i=j
    i+=1
print('passages où l\'image change (début, fin, plus fort écart, écart moyen) :'); [print('  ',z,'' if att[0]<=z[0] and z[1]<=att[1] else '   <- PAS ATTENDU') for z in Z]
if not Z: print('   aucun')
hors=np.concatenate([D[:int(att[0]*f),0],D[int(att[1]*f):,0]]); print('hors du passage attendu : écart moyen le plus haut',round(float(hors.max()),3) if len(hors) else 'aucune image')
dur=a['secondes']; x,y=(Z[0][0],Z[-1][1]) if Z else (0,dur); T=[x+(y-x)*k/7 for k in range(1,7)]      # six images du passage changé, à lire de ses yeux
sw=540 if h>w else 960
subprocess.run(['ffmpeg','-v','error','-y']+sum([['-ss',str(z),'-i',B] for z in T],[])+['-filter_complex',''.join(f'[{i}:v]trim=end_frame=1,scale={sw}:-1[v{i}];' for i in range(len(T)))+''.join(f'[v{i}]' for i in range(len(T)))+(f'xstack=inputs={len(T)}:layout=0_0|w0_0|w0+w1_0|0_h0|w0_h0|w0+w1_h0' if len(T)==6 else 'copy'),'-frames:v','1',S],check=True); print('vue :',S)
