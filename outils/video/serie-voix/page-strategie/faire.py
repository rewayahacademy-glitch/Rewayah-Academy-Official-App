"""Fabrique la page « Stratégie des vidéos » du directeur, à partir des textes de production (serie2/textes/).

Usage : python faire.py <image du haut.png> <sortie.html>     (il faut Pillow, fonttools et brotli)
L'image du haut : dans `out/v06d.mp4`, la fin de « Tu as raison, ma sœur », recadrée de y 392 à 1462.
La page se met à jour à la même adresse : https://claude.ai/artifact/Vimhks78oU8bAtEiAPQuoH
"""
import base64, html, io, json, os, sys
from fontTools import subset
from fontTools.ttLib import TTFont
from PIL import Image
R=os.path.join(os.path.dirname(os.path.abspath(__file__)),"..","..","studio")
T=R+"/src/pubs/serie2/textes/"
IMAGE,SORTIE=sys.argv[1],sys.argv[2]
e=html.escape

ARABE={  # texte, coran ?
"v01a":("وَقَدْ تَعَلَّمَ أَصْحَابُ النَّبِيِّ ﷺ فِي كِبَرِ سِنِّهِمْ",0),
"v01b":("وَالَّذِي يَقْرَأُ الْقُرْآنَ وَيَتَتَعْتَعُ فِيهِ وَهُوَ عَلَيْهِ شَاقٌّ لَهُ أَجْرَانِ",0),
"v02":("ٱهْدِنَا ٱلصِّرَٰطَ ٱلْمُسْتَقِيمَ",1),
"v03":("وَأَنَّ أَحَبَّ الأَعْمَالِ أَدْوَمُهَا إِلَى اللَّهِ، وَإِنْ قَلَّ",0),
"v04":("فَإِنَّ مَنْعَ الصَّبِيِّ مِنَ اللَّعِبِ وَإِرْهَاقَهُ إِلَى التَّعَلُّمِ دَائِمًا يُمِيتُ قَلْبَهُ وَيُبْطِلُ ذَكَاءَهُ وَيُنَغِّصُ عَلَيْهِ الْعَيْشَ حَتَّى يَطْلُبَ الْحِيلَةَ فِي الْخَلَاصِ مِنْهُ رَأْسًا",0),
"v05":("خُذُوا الْقُرْآنَ مِنْ أَرْبَعَةٍ مِنْ عَبْدِ اللَّهِ بْنِ مَسْعُودٍ وَسَالِمٍ وَمُعَاذٍ وَأُبَىِّ بْنِ كَعْبٍ",0),
"v06":("كَانَ يَلْقَاهُ فِي كُلِّ لَيْلَةٍ مِنْ رَمَضَانَ فَيُدَارِسُهُ الْقُرْآنَ",0),
"v07a":("إِذَا مَاتَ الإِنْسَانُ انْقَطَعَ عَنْهُ عَمَلُهُ إِلاَّ مِنْ ثَلاَثَةٍ إِلاَّ مِنْ صَدَقَةٍ جَارِيَةٍ أَوْ عِلْمٍ يُنْتَفَعُ بِهِ أَوْ وَلَدٍ صَالِحٍ يَدْعُو لَهُ",0),
"v07b":("مَنْ دَلَّ عَلَى خَيْرٍ فَلَهُ مِثْلُ أَجْرِ فَاعِلِهِ",0),
"v08":("صِرَٰطَ ٱلَّذِينَ أَنْعَمْتَ عَلَيْهِمْ",1),
}
def police(src,textes):
    o=subset.Options(); o.flavor="woff2"; o.layout_features=["*"]; o.notdef_outline=True
    f=subset.load_font(src,o); s=subset.Subsetter(o); s.populate(text="".join(textes)+" "); s.subset(f)
    b=io.BytesIO(); f.flavor="woff2"; f.save(b); return base64.b64encode(b.getvalue()).decode()
naskh=police(R+"/public/polices/UthmanTahaNaskh-Regular.otf",[t for t,c in ARABE.values() if not c])
hafs=police(R+"/public/polices/UthmanicHafs-v-3.0.ttf",[t for t,c in ARABE.values() if c])
im=Image.open(IMAGE).convert("RGB")
# Le sol violet profond ne dépasse pas de chaque côté des arches : sur la page, elles sont posées sur le bord de la bande.
px=im.load()
for y in range(int(im.height*0.93),im.height):
    for x in range(im.width):
        if sum(abs(u-v) for u,v in zip(px[x,y],(78,41,131)))<40: px[x,y]=(134,82,230)
im=im.resize((900,892),Image.LANCZOS)
b=io.BytesIO(); im.quantize(96,method=Image.Quantize.MEDIANCUT,dither=Image.Dither.NONE).save(b,"PNG",optimize=True); hero=base64.b64encode(b.getvalue()).decode()

VALEUR=[
 ("v04","4","Au départ : la tablette. C'était une publicité.","Le jeu n'est pas l'ennemi du Coran. Al-Ghazâlî l'a écrit il y a plus de neuf cents ans.","Envoyer","Deux : Sayyida Khadija répond à Sayyid Bilal"),
 ("v07","7","Le sujet le plus touchant, mais dix-sept secondes d'écran presque vide.","Apprendre la Fatiha à son enfant, c'est un bien qui se répète plus de six mille fois par an.","Envoyer","Un seul : Sayyida Khadija"),
 ("v08","8","Trois erreurs en quarante secondes : on n'en retient aucune.","Un seul signe, à la fin d'un seul mot de la Fatiha, change toute la phrase. C'est l'exemple de votre article.","Enregistrer","Deux : Sayyid Bilal montre, Sayyida Khadija découvre"),
 ("v01","1","Bonne première phrase, mais l'arche la cache, et on parle vite de nos classes.","Les compagnons aussi ont appris à l'âge adulte. Commencer tard, c'est commencer comme eux.","Envoyer","Deux : elle pose la question que beaucoup n'osent pas poser, il répond"),
 ("v06","6","Une phrase très forte, perdue au milieu.","On n'entend pas ses propres erreurs. Même le Prophète ﷺ étudiait le Coran avec quelqu'un.","Envoyer","Deux, comme un frère et une sœur. Elle vous est envoyée"),
 ("v02","2","Quatre lettres d'un coup, et rien d'écrit pendant les deux premières secondes.","Une seule lettre, celle qui sépare « cœur » de « chien ». Elle est dans chaque Fatiha.","Enregistrer","Deux : il montre, elle n'y croit pas"),
 ("v03","3","Le calcul est bon, la méthode reste vague.","Ce qui fait arrêter, c'est de commencer trop grand. Cinq minutes, après toujours la même prière.","Commenter : « après quelle prière ? »","Deux : Sayyid Bilal rêve trop grand, Sayyida Khadija le ramène"),
 ("v05","5","Une présentation de l'académie du début à la fin.","La question qui fait reconnaître un bon enseignant : de qui l'avez-vous appris ? Et à la fin, le sens de notre nom.","Enregistrer","Deux : Sayyida Khadija mène, Sayyid Bilal complète"),
]
PROMO=[
 ("v09","9","Une liste de trois avantages, sans surprise.","Une académie en ligne qui répond « pas toujours ». C'est votre position, déjà écrite sur le site : le présentiel d'abord, quand il existe.","S'inscrire","Deux : elle pose les vraies questions, il répond franchement"),
 ("v10","10","La belle scène du dîner arrive trop tard, après vingt secondes.","La scène du dîner ouvre la vidéo : l'enfant corrige son père. Ensuite seulement, chacun sa classe.","S'inscrire en famille","Un seul : Sayyida Khadija raconte, la scène se joue"),
 ("v11","11","« Comment s'inscrire » : six secondes seulement montrent l'inscription.","Ce qui se passe vraiment après le bouton : une personne lit la demande, on choisit ses jours, le premier mois est rendu si aucune classe n'ouvre.","S'inscrire","Deux : elle demande, il montre sur le téléphone. Elle vous est envoyée"),
]
POT={
"v04":("Fort","Le contraire de ce qu'on attend. Un parent l'envoie à l'autre."),
"v07":("Fort","Une émotion et un calcul que tout le monde peut refaire."),
"v08":("Fort","Tout le monde récite cette phrase. On veut vérifier tout de suite."),
"v01":("Fort","Beaucoup ont honte et ne le disent pas. Quelqu'un le dit pour eux."),
"v06":("Fort","Une question à laquelle on répond dans sa tête."),
"v02":("Moyen","Très curieux, mais il manque une vraie voix qui prononce les deux lettres."),
"v03":("Moyen","Utile, mais le sujet est courant. C'est la question finale qui fait écrire."),
"v05":("Moyen","On la garde plus qu'on ne la partage."),
"v09":("Fort","Personne n'attend cette réponse d'une académie en ligne."),
"v10":("Moyen","Une scène tendre, à montrer à son conjoint."),
"v11":("Faible, et c'est normal","Elle ne sert pas à être partagée, elle sert à inscrire."),
}
def lit(v):
    return json.load(open(T+(v if v!="v06" else "v06d")+".json"))
FAITES={"V06D":44,"V11":35}
def duree(d):
    if d["video"] in FAITES: return FAITES[d["video"]]
    m=sum(len((x.get("dit") or x["texte"]).split()) for x in d["lignes"]); return round((m/3.55+len(d["lignes"])*0.12+2.1))
def carte(v,num,avant,idee,demande,qui):
    d=lit(v); l0=d["lignes"][0]["texte"]
    if v=="v09": l0="Faut-il apprendre le Coran en ligne ? « Pas toujours. »"
    noms={"b":"Sayyid Bilal","k":"Sayyida Khadija"}
    prec=None; lignes=""
    for x in d["lignes"]:
        n="" if x["qui"]==prec else f'<b>{noms[x["qui"]]}</b>'; prec=x["qui"]
        lignes+=f'<li>{n}<p>{e(x["texte"])}</p><p lang="en">{e(x["en"])}</p></li>'
    return f'''<article id="video-{num}"><header><span class="n">{num}</span><h3>{e(d["titre"])}</h3></header>
<p class="q">{e(l0)}</p>
<p>{e(idee)}</p>
<dl><div><dt>Aujourd'hui</dt><dd>{e(avant)}</dd></div><div><dt>Qui parle</dt><dd>{e(qui)}</dd></div><div><dt>On lui demande</dt><dd>{e(demande)}</dd></div><div><dt>Partage</dt><dd>{POT[v][0]}<span class="pq">{e(POT[v][1])}</span></dd></div><div><dt>Durée</dt><dd>{"" if d["video"] in FAITES else "environ "}{duree(d)} secondes</dd></div></dl>
<details><summary>Lire le texte entier, français et anglais</summary><ol>{lignes}</ol></details></article>'''
def ar(k):
    t,c=ARABE[k]; return f'<p dir="rtl" lang="ar" class="{"hafs" if c else "naskh"}">{t}</p>'
SRC=[
 ("1","Abou Bakr avait presque quarante ans quand le premier verset est descendu.",None,"Né deux ans et demi après le Prophète ﷺ (Ibn Hajar, al-Isâba) : environ trente-huit ans."),
 ("1","Les compagnons ont appris à un âge avancé.","v01a","Phrase d'al-Boukhari lui-même, Livre du savoir, chapitre 15. J'ai ajouté les voyelles : à vérifier."),
 ("1","Celui qui lit en butant, avec peine, a deux récompenses.","v01b","Muslim 798."),
 ("2","Cœur (avec qâf) et chien (avec kâf). La lettre est dans la Fatiha.","v02","Votre article « Apprendre seul ». Verset 1:6."),
 ("3","Les actes les plus aimés d'Allah sont les plus constants.","v03","Al-Boukhari 6464."),
 ("4","Empêcher l'enfant de jouer fait mourir son cœur.","v04","Al-Ghazâlî, Ihyâ', tome 3, page 73. Cité dans votre article sur l'enfant fatigué."),
 ("5","Prenez le Coran de quatre.","v05","Al-Boukhari 4999."),
 ("6","Chaque nuit de Ramadan, Jibril étudiait le Coran avec lui.","v06","Al-Boukhari 6."),
 ("7","Les œuvres s'arrêtent, sauf trois.","v07a","Muslim 1631."),
 ("7","Celui qui indique un bien a la même récompense que celui qui l'accomplit.","v07b","Muslim 1893. Je l'applique à la Fatiha apprise à son enfant : dites-moi si vous êtes d'accord."),
 ("8","Le trait sur la dernière lettre veut dire « Toi ». Avec un autre signe : « j'ai comblé ».","v08","Verset 1:7. Exemple d'Ibn al-Jazarî (at-Tamhîd, page 21), cité dans votre article."),
]
src="".join(f'<li><span class="n">{n}</span><div><p><b>{e(t)}</b></p>{ar(k) if k else ""}<p class="s">{e(s)}</p></div></li>' for n,t,k,s in SRC)
ORDRE=[("7","Sept versets","v"),("8","Un seul signe","v"),("9","Pas toujours","p"),("4","Laissez-le jouer","v"),("1","Trop vieux ?","v"),("10","Ce soir, au dîner","p"),("3","Cinq minutes","v"),("6","Qui vous écoute ?","v"),("5","La question à poser","v"),("2","Cœur ou chien ?","v")]
ordre="".join(f'<li class="{c}"><b>Jour {1+2*i}</b><span>{e(t)}</span></li>' for i,(n,t,c) in enumerate(ORDRE))

page=f'''<title>Stratégie des vidéos</title>
<meta name="claude:search" content="Plan des onze vidéos courtes de Rewayah Academy : huit vidéos à garder et à partager, trois vidéos pour inscrire. Pour chacune, l'accroche, le sujet unique, qui parle, ce qu'on demande, le texte français et les sous-titres anglais. Aussi : les défauts actuels, l'ordre de publication et les paroles religieuses à relire.">
<meta name="claude:viewport-fit-sides" content="cover">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=DM+Sans:opsz,wght@9..40,500;9..40,700;9..40,800&family=Plus+Jakarta+Sans:wght@400;600;700&display=swap">
<style>
@font-face{{font-family:Naskh;src:url(data:font/woff2;base64,{naskh}) format("woff2")}}
@font-face{{font-family:Hafs;src:url(data:font/woff2;base64,{hafs}) format("woff2")}}
:root{{color-scheme:light dark;--bg:light-dark(#ffffff,#16101f);--ink:light-dark(#110e20,#f5f2fa);--soft:light-dark(#5b5468,#b9b2cc);--card:light-dark(#f4effd,#241a38);--violet:#8652e6;--deep:#4e2983;--lilas:#dccafd;--mark:light-dark(#6538e4,#c9aeff);--line:light-dark(#e3dee9,#3a2d55)}}
:root[data-theme=light]{{color-scheme:light}}:root[data-theme=dark]{{color-scheme:dark}}
*{{box-sizing:border-box;min-width:0}}
body{{background:var(--bg);color:var(--ink);font:17px/1.55 "Plus Jakarta Sans",system-ui,sans-serif;overflow-x:clip}}
h1,h2,h3,.q,.n{{font-family:"DM Sans",system-ui,sans-serif;font-weight:800;letter-spacing:-.02em;line-height:1.08;text-wrap:balance}}
h1{{font-size:clamp(34px,6.4vw,58px);margin:0}}h2{{font-size:clamp(27px,4vw,38px);margin:0 0 .5em}}h3{{font-size:24px;margin:0}}
p{{margin:0 0 .7em}}a{{color:inherit}}
.band{{padding-block:clamp(36px,5vw,72px);padding-left:max(5vw,16px,env(safe-area-inset-left,0px));padding-right:max(5vw,16px,env(safe-area-inset-right,0px))}}
.in{{max-width:1160px;margin:auto}}.txt{{max-width:68ch}}
.hero{{background:var(--violet);color:#fff;padding-bottom:0;margin-top:calc(-1*env(safe-area-inset-top,0px));padding-top:calc(env(safe-area-inset-top,0px) + 3rem)}}
.hero .in{{display:grid;grid-template-columns:minmax(0,1.1fr) minmax(0,1fr);gap:clamp(20px,4vw,56px);align-items:end}}
.hero p{{font-size:19px;max-width:34em;margin:1em 0 0}}.hero .in>div{{padding-bottom:clamp(32px,5vw,64px)}}.hero img{{display:block;width:100%}}
.lilas{{background:var(--lilas);color:#110e20}}.deep{{background:var(--deep);color:#fff}}
ol,ul{{margin:0;padding:0;list-style:none}}
.faire{{display:grid;gap:18px;grid-template-columns:repeat(3,minmax(0,1fr))}}.faire li{{font-size:18px}}.faire b{{display:block;font:800 22px/1.15 "DM Sans",system-ui,sans-serif;margin-bottom:.35em}}
.maux{{display:grid;gap:26px 40px;grid-template-columns:repeat(2,minmax(0,1fr))}}.maux b{{display:block;font:700 20px/1.2 "DM Sans",system-ui,sans-serif;margin-bottom:.25em}}.maux p{{margin:0;color:var(--soft)}}
.temps{{display:grid;grid-template-columns:3fr 7fr 15fr 10fr 6fr;gap:6px;margin-top:22px}}.temps li{{background:#6538e4;border-radius:26px 26px 0 0;padding:26px 16px 18px;color:#fff}}.temps li:nth-child(even){{background:#8652e6}}.temps b{{display:block;font:800 18px/1.15 "DM Sans",system-ui,sans-serif}}.temps span{{font-size:15px}}
.cartes{{display:grid;gap:20px;grid-template-columns:repeat(2,minmax(0,1fr));align-items:start}}
article{{background:var(--card);border-radius:28px;padding:clamp(20px,3vw,32px)}}
article header{{display:flex;align-items:center;gap:12px;margin-bottom:14px}}
.n{{flex:none;display:inline-grid;place-items:center;min-width:38px;height:38px;padding:0 8px;border-radius:19px 19px 6px 6px;background:var(--violet);color:#fff;font-size:18px;letter-spacing:0}}
.q{{font-size:clamp(23px,2.7vw,29px);line-height:1.16;color:var(--mark);margin:0 0 .6em}}
dl{{margin:18px 0 0;display:grid;gap:9px}}dl div{{display:grid;grid-template-columns:118px minmax(0,1fr);gap:12px}}dt{{color:var(--soft);font-size:15px}}dd{{margin:0;font-size:16px;font-weight:600}}.pq{{display:block;font-weight:400;color:var(--soft)}}
details{{margin-top:16px}}summary{{cursor:pointer;font-weight:700;color:var(--mark);min-height:44px;display:flex;align-items:center;text-decoration:underline;text-underline-offset:4px}}
details ol{{display:grid;gap:12px;padding-top:6px}}details li b{{font-size:14px;color:var(--soft)}}details li p{{margin:0}}details li p[lang=en]{{color:var(--soft);font-size:15px}}
.dire{{display:grid;gap:18px;grid-template-columns:repeat(2,minmax(0,1fr))}}.dire>div{{background:#fff;color:#110e20;border-radius:28px;padding:26px}}.dire p:last-child{{margin:0}}
.ang{{display:grid;gap:22px}}.ang li{{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:8px 26px;padding-bottom:22px;border-bottom:1px solid var(--line)}}.ang small{{display:block;color:var(--soft);font-size:14px;margin-bottom:3px}}.ang s{{text-decoration-thickness:1px}}.ang strong{{color:var(--mark)}}
.ordre{{display:grid;gap:8px;grid-template-columns:repeat(5,minmax(0,1fr));margin-top:20px}}.ordre li{{border-radius:22px 22px 8px 8px;padding:20px 14px 14px;background:#6538e4;min-height:112px}}.ordre li.p{{background:#dccafd;color:#110e20}}.ordre b{{display:block;font-size:14px;opacity:.85}}.ordre span{{font:800 19px/1.12 "DM Sans",system-ui,sans-serif}}
.src{{display:grid;gap:22px}}.src li{{display:grid;grid-template-columns:auto minmax(0,1fr);gap:16px}}.src p{{margin:0 0 .3em}}.src .s{{color:var(--soft);font-size:15px}}
.naskh{{font:26px/1.9 Naskh,serif}}.hafs{{font:28px/1.9 Hafs,serif}}
@media(max-width:820px){{.hero .in,.faire,.maux,.cartes,.dire,.ang li{{grid-template-columns:minmax(0,1fr)}}.hero .in>div{{padding-bottom:0}}.temps{{grid-template-columns:minmax(0,1fr)}}.temps li{{border-radius:18px;padding:16px}}.ordre{{grid-template-columns:repeat(2,minmax(0,1fr))}}.hero img{{max-width:520px;margin:auto}}}}
:focus-visible{{outline:3px solid var(--mark);outline-offset:3px;border-radius:6px}}
</style>
<section class="band hero"><div class="in"><div><h1>Huit vidéos qu'on garde, trois qui inscrivent</h1><p>Vous aimez surtout le dialogue, avec plus de chaleur entre les deux et des voix moins monotones. C'est fait sur la vidéo 6 et sur « Comment s'inscrire ». Les textes des autres sont réécrits dans le même esprit.</p><p>Rien n'est publié. Les neuf autres vidéos seront faites quand vous aurez choisi les voix.</p></div><img alt="Sayyid Bilal, la main sur le cœur, dit à Sayyida Khadija : « Tu as raison, ma sœur. »" src="data:image/png;base64,{hero}"></div></section>
<section class="band lilas"><div class="in"><h2>Ce que j'attends de vous</h2><ul class="faire"><li><b>Choisir les voix : A ou B</b>La vidéo 6 vous est envoyée deux fois, avec la même image. A : deux nouvelles voix, les plus naturelles. B : les voix d'avant, qui parlent autrement ; celle de Sayyida Khadija y reste plus plate.</li><li><b>Lire les onze premières phrases</b>Elles sont en violet dans les cartes. Dites-moi lesquelles ne vous plaisent pas.</li><li><b>Relire les paroles religieuses</b>Elles sont en bas de la page, en arabe, avec leur source. Deux points attendent votre avis.</li></ul></div></section>
<section class="band"><div class="in"><h2>Ce qui a changé après votre avis</h2><ul class="maux">
<li><b>Les voix jouent, elles ne lisent plus</b><p>Avant, la machine lisait chaque phrase toute seule. Maintenant, elle dit toute la conversation d'un seul souffle : les deux voix se répondent, s'étonnent, sourient. Mesuré sur la version A : environ un quart de mélodie en plus pour Sayyida Khadija, un tiers pour Sayyid Bilal.</p></li>
<li><b>Ils se disent « tu »</b><p>Comme un frère et une sœur : « Et toi, mon frère ? », « Tu as raison, ma sœur. » À la personne qui regarde, ils disent toujours « vous ». Si vous préférez « vous » entre eux, dites-le-moi.</p></li>
<li><b>Ils se regardent et réagissent</b><p>Chacun se penche vers l'autre, sourit avant de répondre, met la main sur le cœur. Ils finissent même la phrase l'un de l'autre. Chacun reste dans son arche.</p></li>
<li><b>Ils vous disent au revoir</b><p>Les deux restent avec vous jusqu'à « on est là ». La fin officielle ne vient qu'avec l'adresse.</p></li>
</ul></div></section>
<section class="band"><div class="in"><h2>Ce qui n'allait pas dans les vidéos du 21 décembre</h2><ul class="maux">
<li><b>La première phrase est cachée</b><p>Dans six vidéos, l'arche passe devant le texte. Dans la vidéo 2, rien n'est écrit pendant deux secondes.</p></li>
<li><b>Quatre secondes perdues juste après</b><p>Dans dix vidéos, le présentateur se présente dès la deuxième phrase. C'est là qu'on risque de perdre la personne.</p></li>
<li><b>On parle de nous trop tôt</b><p>La même scène, une classe sur un écran, revient dans huit vidéos. Un conseil devient alors une publicité.</p></li>
<li><b>Trop d'idées à la fois</b><p>Quatre lettres, trois erreurs, trois conditions. On regarde, et on ne retient rien.</p></li>
<li><b>Des écrans presque vides</b><p>Jusqu'à dix-sept secondes de texte fixe dans la vidéo 7, qui est pourtant la plus touchante. Et un clin d'œil juste après un hadith sur la mort.</p></li>
<li><b>Des phrases qu'on entend de travers</b><p>« On ose lire » s'entend « on n'ose lire », le contraire. « À deux » s'entend « adieu ». Et les bruitages sont si faibles qu'on ne les entend pas.</p></li>
</ul></div></section>
<section class="band deep"><div class="in"><h2>La même construction pour toutes</h2><p class="txt">Une seule idée par vidéo, creusée jusqu'au bout. Son nom est écrit à l'écran, il ne se présente plus à voix haute.</p><ul class="temps"><li><b>3 s</b><span>La phrase qui touche</span></li><li><b>7 s</b><span>Ce que la personne croit</span></li><li><b>15 s</b><span>Ce qu'elle ne savait pas, avec la source à l'écran</span></li><li><b>10 s</b><span>Ce qu'elle peut faire dès ce soir</span></li><li><b>6 s</b><span>Une seule demande, puis l'invitation</span></li></ul></div></section>
<section class="band"><div class="in"><h2>Huit vidéos à garder et à envoyer</h2><p class="txt">Leur but : que la personne se dise « ça, je dois le garder ». L'invitation tient en une phrase, à la fin. La ligne « Partage » est mon estimation : seuls les premiers jours de publication diront les vrais chiffres.</p><div class="cartes">{"".join(carte(*c) for c in VALEUR)}</div></div></section>
<section class="band" style="padding-top:0"><div class="in"><h2>Trois vidéos pour inscrire</h2><p class="txt">Leur but : lever les doutes d'une famille qui hésite, et l'amener à l'inscription d'ici le début de 2027.</p><div class="cartes">{"".join(carte(*c) for c in PROMO)}<article><header><h3>Le site et l'application ne disent pas la même chose</h3></header><p>Le site écrit : « Rien n'est facturé avant l'ouverture de la classe. » L'application propose de payer le premier mois dès la demande, et le rend en entier si aucune classe n'ouvre. C'est votre décision du 1er décembre : mes vidéos suivent donc l'application.</p><p>Le site écrit aussi qu'une classe ouvre dès trois inscrits. Le réglage de l'application est à quatre. Aucune vidéo ne donne ce nombre.</p><p><b>Ces deux phrases du site sont à corriger avant de publier les vidéos 9 et 11.</b> Je ne les ai pas touchées.</p></article></div></div></section>
<section class="band lilas"><div class="in"><h2>Neuf vidéos à deux, deux avec une seule voix</h2><p class="txt">Vous aimez les deux styles, surtout le dialogue. Le dialogue devient donc la règle.</p><div class="dire"><div><h3>À deux, presque partout</h3><p></p><p>L'un dit ce que la personne pense tout bas, l'autre répond avec le sourire. Aucun des deux n'est ridicule, et chacun apprend quelque chose à l'autre.</p></div><div><h3>Seule, pour la 7 et la 10</h3><p></p><p>Un rappel sur la mort et une scène de famille : il faut une seule voix, les yeux dans la caméra. Avec les nouvelles voix, elles aussi seront plus vivantes.</p></div></div></div></section>
<section class="band"><div class="in"><h2>Des sous-titres anglais, pas une traduction</h2><p class="txt">Le français reste au centre. L'anglais est plus petit, dessous, écrit comme quelqu'un le dirait.</p><ul class="ang">
<li><div><small>Ce qu'on entend</small>Même lui, il avait quelqu'un. Et nous ?</div><div><small>Traduit mot à mot</small><s>Even him had somebody. And us?</s></div><div><small>Ce que j'écris</small><strong>Even he had someone. So what about us?</strong></div></li>
<li><div><small>Ce qu'on entend</small>Donc commencer tard, c'est commencer comme eux !</div><div><small>Traduit mot à mot</small><s>So to begin late, it is to begin like them!</s></div><div><small>Ce que j'écris</small><strong>So starting late means starting like them!</strong></div></li>
<li><div><small>Ce qu'on entend</small>C'est le repos qui le fait revenir demain.</div><div><small>Traduit mot à mot</small><s>It is the rest which makes him return tomorrow.</s></div><div><small>Ce que j'écris</small><strong>It's the rest that brings him back tomorrow.</strong></div></li>
</ul></div></section>
<section class="band deep"><div class="in"><h2>L'ordre de publication que je propose</h2><p class="txt">Une vidéo tous les deux jours, à partir du jour où vous dites oui. En clair, celles qui inscrivent. « Après le bouton » est la seule qui ne suit pas ce rythme : elle reste épinglée en haut du profil dès le premier jour.</p><ul class="ordre">{ordre}</ul></div></section>
<section class="band"><div class="in"><h2>Les paroles religieuses à relire</h2><p class="txt">Le français est un sens, jamais présenté comme une traduction exacte. La voix ne prononce jamais l'arabe : il est écrit à l'écran.</p><ul class="src">{src}</ul></div></section>
<section class="band lilas"><div class="in"><h2>Un détail qui changerait beaucoup</h2><p class="txt">Les vidéos 2 et 8 parlent de prononciation, mais aucune voix de synthèse ne prononce bien ces lettres. Si vous le voulez, envoyez-moi un message vocal de dix secondes, de vous ou d'un enseignant qui accepte d'être publié : « qalb », « kalb », puis le passage du verset 7 avec le bon signe. Je le place dans la vidéo. Sans cela, tout reste montré à l'écran.</p></div></section>
'''
import re
def insecable(t):
    a,b=t.split("</style>",1)
    b=re.sub(r" ([:;?!»])",lambda m:"\u00a0"+m.group(1),b).replace("« ","«\u00a0").replace("passe-t-il",'<span style="white-space:nowrap">passe-t-il</span>')
    return a+"</style>"+b
page=insecable(page)
open(SORTIE,"w",encoding="utf-8").write(page)
print(len(page)//1024,"Ko")
