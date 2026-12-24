"""Remet à jour les dates de la page « Vos vidéos » sans la refaire (ni les films, ni les aperçus) : part de la page en ligne et de plan.json, change les dates et rien d'autre.
    python3 ../publication/calendrier.py --plan && python3 redater.py <index.html de la page en ligne> <dossier de sortie>
Prendre l'index en ligne (outil read_file), vérifier sa version avant de publier, puis n'envoyer que index.html."""
import json,sys,os
D=os.path.dirname(os.path.abspath(__file__))+'/../'
s=open(sys.argv[1],encoding='utf-8').read(); plan=json.load(open(D+'publication/plan.json',encoding='utf-8'))
i=s.index('[{"id": "v'); L,n=json.JSONDecoder().raw_decode(s[i:]); assert len(L)==len(plan)==116 and all('quand' in x and 'yt' in x for x in L)
chg=[]
for x in L:
    p=plan[x['id']]; neuf={'quand':p['quand'],'fb':p.get('facebook',''),'yt':p['youtube'],'etat':p['etat'],'attend':p['attend']}; avant={k:x.get(k,'') for k in neuf}
    if avant!=neuf: chg.append((x['id'],{k:(avant[k],neuf[k]) for k in neuf if avant[k]!=neuf[k]}))
    x.update(neuf)
s=s[:i]+json.dumps(L,ensure_ascii=False).replace("<","\\u003c")+s[i+n:]
a='...v.quand?[ligne("TikTok et Facebook",jour(v.quand)+", "+heure(v.quand)),ligne("YouTube"'; b='...v.quand?[...v.fb?[ligne("Facebook",jour(v.fb)+", "+heure(v.fb)),ligne("TikTok",jour(v.quand)+", "+heure(v.quand))]:[ligne("TikTok et Facebook",jour(v.quand)+", "+heure(v.quand))],ligne("YouTube"'
if b not in s: assert s.count(a)==1; s=s.replace(a,b)
assert b in open(D+'page-videos/modele.html',encoding='utf-8').read()
os.makedirs(sys.argv[2],exist_ok=True); open(sys.argv[2]+'/index.html','w',encoding='utf-8').write(s)
print(len(chg),'vidéos changées'); [print(*c) for c in chg if any(k!='yt' for k in c[1]) or c[1]['yt'][1]<'2027-01-06']
