import sys, json, itertools
from datetime import datetime, timedelta
from zoneinfo import ZoneInfo
from functools import lru_cache
SRC=sys.argv[1]
BANDS=['6_9','10_13','14_17','adultes']
MONDAY=datetime(2026,11,30)  # lundi de reference (heure d'hiver)
Q=4*24*7
def parse(line):
    i,g,et,pub,k,tz,dp,ij,dispo=line.split('|')
    pubs=set(pub.split(',')) if pub else set()
    loc=set()
    for p in dispo.split(';'):
        if not p: continue
        j,r=p.split(':'); a,b=r.split('-'); j=int(j);a=int(a);b=int(b)
        for h in range(a,b): loc.add((j,h))
    z=ZoneInfo(tz)
    q=set()
    for (j,h) in loc:
        lt=(MONDAY+timedelta(days=j-1,hours=h)).replace(tzinfo=z)
        off=lt.utcoffset()
        ut=MONDAY+timedelta(days=j-1,hours=h)-off
        m=int((ut-MONDAY).total_seconds()//60)
        for s in range(4):
            q.add(((m//15)+s)%Q)
    slots=set()
    for H in range(168):
        if all(((H*4+s)%Q) in q for s in range(4)): slots.add(H)
    return dict(id=i,g=g,et=et,pubs=pubs,K=int(k),tz=tz,dp=dp,ij=ij,slots=slots)
T=[parse(l) for l in open(SRC).read().splitlines() if l.strip()]
T=[t for t in T if t['et'] in ('v','c')]
DAYS=range(7)
def starts(t,dur):  # par heure h: ensemble de jours (bitmask) ou un cours peut commencer
    n=1 if dur==60 else 2
    av=[0]*24
    for h in range(24):
        for d in DAYS:
            if all(((d*24+h+k)%168) in t['slots'] for k in range(n)): av[h]|=1<<d
    return av
def rot(m): return ((m<<1)|(m>>6))&127
POP=[bin(i).count('1') for i in range(128)]
def solve(av,dur,choices):
    """max de classes sans chevauchement; choices(h, libres)->[(S,gain)]"""
    if dur==60:
        return sum(max(g for S,g in choices(h,av[h])) for h in range(24))
    best=0
    # point de coupure : heure c dont la precedente n'a aucun debut
    cut=next((c for c in range(24) if av[(c-1)%24]==0),None)
    inits=[0] if cut is not None else range(128)
    c=cut or 0
    for m0 in inits:
        @lru_cache(None)
        def f(i,mask):
            if i==24:
                return 0 if (cut is not None or mask==m0) else -10**9
            h=(c+i)%24
            free=av[h]&~mask
            r=-10**9
            for S,g in choices(h,free):
                nm=S if h!=23 else rot(S)
                r=max(r,g+f(i+1,nm))
            return r
        best=max(best,f(0,m0)); f.cache_clear()
    return best
SUBS={}
def subsets(free):
    if free not in SUBS:
        SUBS[free]=[S for S in range(128) if S&~free==0 and POP[S]%3==0]
    return SUBS[free]
def ch_week(h,free): return [(S,POP[S]//3) for S in subsets(free)]
def ch_day(d):
    def f(h,free):
        out=[(0,0)]
        if free>>d&1:
            for a,b in itertools.combinations([x for x in DAYS if x!=d and free>>x&1],2):
                out.append(((1<<d)|(1<<a)|(1<<b),1))
        return out
    return f
def ch_pat(P):
    M=sum(1<<x for x in P)
    return lambda h,free: [(0,0)]+([(M,1)] if free&M==M else [])
JOURS=['lundi','mardi','mercredi','jeudi','vendredi','samedi','dimanche']
PATS=list(itertools.combinations(DAYS,3))
res={'n':{}, 'semaine':{}, 'jour':{}, 'pat':{}, 'heures':{}}
for g in ('male','female'):
    for b in BANDS+['enfants','toutes']:
        if b=='enfants': grp=[t for t in T if t['g']==g and t['pubs']&{'6_9','10_13','14_17'}]
        elif b=='toutes': grp=[t for t in T if t['g']==g]
        else: grp=[t for t in T if t['g']==g and b in t['pubs']]
        key=f'{g}|{b}'
        res['n'][key]=len(grp)
        wk=0; wk_nc=0; day=[0]*7; pat=[0]*35; hours=[0]*24
        for t in grp:
            ped = (t['pubs']&{'6_9','10_13','14_17'}) if b=='toutes' else (b!='adultes')
            dur=60 if ped else 90
            av=starts(t,dur)
            w=solve(av,dur,ch_week); wk_nc+=w; wk+=min(t['K'],w)
            for d in DAYS: day[d]+=min(t['K'],solve(av,dur,ch_day(d)))
            for i,P in enumerate(PATS): pat[i]+=min(t['K'],solve(av,dur,ch_pat(P)))
            for h in range(24):
                if any(POP[S]>=3 for S in [av[h]]): hours[h]+=1
        res['semaine'][key]=[wk,wk_nc]; res['jour'][key]=day; res['pat'][key]=pat; res['heures'][key]=hours
res['pats']=[[JOURS[x] for x in P] for P in PATS]
res['total_cand']=len(T)
res['K']={g:sum(t['K'] for t in T if t['g']==g) for g in ('male','female')}
res['ij']={g:{v:sum(1 for t in T if t['g']==g and t['ij']==v) for v in ('oui','pret_test','non')} for g in ('male','female')}
res['zero']={g:sum(1 for t in T if t['g']==g and solve(starts(t,60 if t['pubs']&{'6_9','10_13','14_17'} else 90), 60 if t['pubs']&{'6_9','10_13','14_17'} else 90, ch_week)==0) for g in ('male','female')}
json.dump(res,open(sys.argv[2],'w'),ensure_ascii=False)
print(json.dumps({k:res[k] for k in ('n','semaine','K','ij','zero','total_cand')},ensure_ascii=False,indent=0))
