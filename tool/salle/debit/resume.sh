# resume compact d'un journal
grep -E "BANC (etat|qualite|entrer|camera|micro|quitter|entree_imp|deconn|media)|M maitre|PANNE" $1 | python3 -c "
import sys,re
for l in sys.stdin:
    t=l[:7]
    if 'M maitre' in l:
        b=l.split(' | ')[0]
        g=lambda k:(re.search(r'\"'+k+r'\":\"?([^,\"}]*)',b) or [0,'-'])[1]
        ev=re.findall(r'\"ev(.)\":\"(\d+)(?:/(\d+p\d+))?',b)
        print(t,'rtt',g('rtt')[:5],'rep/dem',g('rep')+'/'+g('dem'),'ra',g('ra')[:5],'rv',g('rv')[:5],'dispo',g('dispo'),'env',g('env'),'audio',g('ea'),'video',ev,g('lim'))
    else: print(l[:190].rstrip())
"
