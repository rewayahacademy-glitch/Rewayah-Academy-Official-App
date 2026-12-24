"""Des prises aux films : python3 monter.py <dossier des prises> <langue> [films...]
Même découpe que les images fixes (decouper.py), un doigt là où l'on touche, un fondu pour la boucle. Écrit
site-public/assets/film-<nom>-<langue>.mp4 et .webm, et dit l'écart entre la première image et l'image fixe : rien ne doit sauter.
Demande ffmpeg (libx264, libvpx-vp9), Pillow et numpy."""
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

R = Path(sys.argv[1])
A = Path(__file__).resolve().parents[4] / "site-public" / "assets"
FILMS={ # nom : (prise, cadre en points, pixels par point, largeur du film, images tenues au début, fondu d'entrée vers la suite)
 'accueil':('accueil_{l}',(0,0,390,844),3,780,24,0),
 'salle':('classe_ordi_{l}',(0,0,1280,800),2,1440,18,9),
 'salle-telephone':('classe_tel_{l}',(6,231,384,609),3,740,18,9),
 'recitation':('recitation_{l}',(6,46,384,420),3,780,24,0),
}
ease=lambda t:t*t*(3-2*t)
def doigt(im,x,y,k,alpha,ech):
    """Le bout d'un doigt : un rond clair cerné de violet profond, lisible sur le blanc comme sur le violet."""
    n=4; r=23*k*ech; c=Image.new('RGBA',(int(r*2+12)*n,)*2,(0,0,0,0)); d=ImageDraw.Draw(c); m=c.width/2; R_=r*n
    d.ellipse((m-R_,m-R_,m+R_,m+R_),fill=(78,41,131,int(92*alpha)),outline=(255,255,255,int(235*alpha)),width=int(2.4*k*n))
    c=c.resize((c.width//n,)*2,Image.LANCZOS); im=im.convert('RGBA'); im.alpha_composite(c,(int(x-c.width/2),int(y-c.height/2))); return im.convert('RGB')
def monter(nom,l):
    prise,boite,dens,larg,tenue,entree=FILMS[nom]; d=R/prise.format(l=l); fichiers=sorted(d.glob('*.png')); k=larg/(boite[2]-boite[0]); haut=round((boite[3]-boite[1])*k)
    lire=lambda f:Image.open(f).convert('RGB').crop(tuple(round(v*dens) for v in boite)).resize((larg,haut),Image.LANCZOS)
    vues=[lire(f) for f in fichiers]; fixe=vues[0]
    images=[(fixe,None)]*tenue
    if entree: images+=[(Image.blend(fixe,vues[1],ease((i+1)/(entree+1))),None) for i in range(entree)]
    debut=len(images)-1                                  # la prise n° p est l'image debut+p du film
    images+=[(v,None) for v in vues[1:]]; images+=[(vues[-1],None)]*4
    images=[i for i,_ in images]
    for ligne in (d/'repere.txt').read_text().split('\n'):
        if not ligne.startswith('doigt'): continue
        _,n,x,y,t=ligne.split(); n,t=int(n),int(t); x,y=(float(x)-boite[0])*k,(float(y)-boite[1])*k; p=debut+n
        for i in range(-9,t+4):
            if not 0<=p+i<len(images): continue
            if i<0: a=ease((i+10)/10); images[p+i]=doigt(images[p+i],x+(1-a)*16*k,y+(1-a)*26*k,k,a,1.1)
            elif i<t: images[p+i]=doigt(images[p+i],x,y,k,1,.9)
            else: a=1-(i-t+1)/5; images[p+i]=doigt(images[p+i],x,y,k,a,.9+.35*(1-a))
    fin=images[-1]; images+=[Image.blend(fin,fixe,ease((i+1)/11)) for i in range(10)]
    # l'image fixe en ligne et la première image du film
    en_ligne=Image.open(A/f'app-{nom}-{l}-{larg}.webp').convert('RGB')
    e=np.abs(np.asarray(en_ligne,int)-np.asarray(fixe,int)); print(nom,l,len(images),'images',round(len(images)/30,2),'s ; écart avec l’image en ligne : moyen',round(e.mean(),2),', plus de 24/255 :',round((e.max(2)>24).mean()*100,3),'%')
    base=['ffmpeg','-v','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s',f'{larg}x{haut}','-r','30','-i','-','-an','-vf','scale=out_color_matrix=bt709:out_range=tv,format=yuv420p','-color_primaries','bt709','-color_trc','iec61966-2-1','-colorspace','bt709','-g','300']
    brut=b''.join(i.tobytes() for i in images)
    for ext,opts in (('mp4',['-c:v','libx264','-preset','veryslow','-tune','animation','-crf','25','-profile:v','high','-movflags','+faststart']),('webm',['-c:v','libvpx-vp9','-crf',{'accueil':'42','salle':'36','salle-telephone':'38','recitation':'42'}[nom],'-b:v','0','-deadline','good','-cpu-used','1','-row-mt','1','-tune-content','screen','-auto-alt-ref','1','-lag-in-frames','25'])):
        subprocess.run(base+opts+[str(A/f'film-{nom}-{l}.{ext}')],input=brut,check=True)
    print('   ',{ext:round((A/f'film-{nom}-{l}.{ext}').stat().st_size/1024) for ext in ('mp4','webm')},'Ko')
if __name__=='__main__':
    for nom in (sys.argv[3:] or FILMS): monter(nom,sys.argv[2])
