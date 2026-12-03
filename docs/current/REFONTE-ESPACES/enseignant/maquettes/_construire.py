#!/usr/bin/env python3
"""Construit les maquettes HTML autonomes de l'espace enseignant (lot D2, 03/12/2026).

Usage : python3 _construire.py   (depuis ce dossier). Chaque page produite embarque sa feuille de style.
Paramètres d'adresse lus par chaque page : ?theme=sombre, ?rail=plie, ?cap=1 (masque les liens de maquette).
Données fictives : aucun nom réel.
"""
from pathlib import Path

ICI = Path(__file__).parent
CSS = (ICI / "_style.css").read_text(encoding="utf-8")

DRAPEAUX_CSS = """
/* Drapeau accolé à chaque personne (directeur, 03/12/2026) : pastille au coin bas-début de l'avatar ;
   le coin bas-fin reste à l'indicateur d'état, le haut-fin au halo de notification. */
.av{position:relative}
.fl{position:absolute;bottom:-3px;inset-inline-start:-3px;width:12px;height:12px;border-radius:50%;border:1.5px solid var(--raised);box-sizing:content-box;background:#ccc}
.av.lg .fl{width:18px;height:18px;bottom:-2px;inset-inline-start:-2px}
.fl.f2{inset-inline-start:6px}.av.lg .fl.f2{inset-inline-start:12px}
.avs .av{margin-inline-start:2px!important}
.av .on-l{position:absolute;bottom:-2px;inset-inline-end:-2px;width:10px;height:10px;border-radius:50%;background:var(--i-ok);border:2px solid var(--raised);box-sizing:content-box}
.fl.fr{background:linear-gradient(90deg,#1F3A93 33%,#fff 33% 66%,#D52B1E 66%)}
.fl.sn{background:linear-gradient(90deg,#00853F 33%,#FDEF42 33% 66%,#E31B23 66%)}
.fl.gn{background:linear-gradient(90deg,#CE1126 33%,#FCD116 33% 66%,#009460 66%)}
.fl.ci{background:linear-gradient(90deg,#F77F00 33%,#fff 33% 66%,#009E60 66%)}
.fl.be{background:linear-gradient(90deg,#000 33%,#FDDA24 33% 66%,#EF3340 66%)}
.fl.it{background:linear-gradient(90deg,#009246 33%,#fff 33% 66%,#CE2B37 66%)}
.fl.de{background:linear-gradient(180deg,#000 33%,#DD0000 33% 66%,#FFCE00 66%)}
.fl.nl{background:linear-gradient(180deg,#AE1C28 33%,#fff 33% 66%,#21468B 66%)}
.fl.ml{background:linear-gradient(90deg,#14B53A 33%,#FCD116 33% 66%,#CE1126 66%)}
.fl.id{background:linear-gradient(180deg,#CE1126 50%,#fff 50%)}
"""

IC = {
 "cal": '<rect x="3" y="4.5" width="18" height="16.5" rx="3"/><path d="M8 2.5v4M16 2.5v4M3 10h18M8.5 15l2.3 2.3 4.7-4.6"/>',
 "cap": '<path d="M22 9.5 12 5 2 9.5l10 4.5 10-4.5zM6 11.6V16c3 2.6 9 2.6 12 0v-4.4M22 9.5V15"/>',
 "chat": '<path d="M21 12a8.5 8.5 0 0 1-12.4 7.5L4 20.5l1-4.4A8.5 8.5 0 1 1 21 12z"/>',
 "user": '<circle cx="12" cy="8" r="4"/><path d="M4 21c0-4 3.6-6 8-6s8 2 8 6"/>',
 "users": '<circle cx="9" cy="8" r="3.5"/><path d="M2 20c0-3.6 3-5.5 7-5.5s7 1.9 7 5.5M16 4.7a3.5 3.5 0 0 1 0 6.6M18.5 14.9c2.2.7 3.5 2.4 3.5 5.1"/>',
 "book": '<path d="M12 6.5C10 5 7 4.5 3 5v14c4-.5 7 0 9 1.5 2-1.5 5-2 9-1.5V5c-4-.5-7 0-9 1.5zM12 6.5v14"/>',
 "lib": '<path d="M4 4h4v16H4zM10 4h4v16h-4zM16.2 6.6l3.3-.9 3 13.4-3.3.9z"/>',
 "bell": '<path d="M6 9.5a6 6 0 1 1 12 0c0 5 2 6 2 7.5H4c0-1.5 2-2.500 2-7.5zM10 20.500a2 2 0 0 0 4 0"/>',
 "search": '<circle cx="11" cy="11" r="7"/><path d="m20 20-4-4"/>',
 "clock": '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
 "video": '<rect x="3" y="6" width="12" height="12" rx="2.5"/><path d="m15 10.500 6-3.500v10l-6-3.500"/>',
 "mic": '<rect x="9" y="3" width="6" height="11" rx="3"/><path d="M5 11a7 7 0 0 0 14 0M12 18v3"/>',
 "check": '<path d="m5 12.5 4.5 4.500L19 7.500"/>',
 "arrow": '<path d="M5 12h14M13 6l6 6-6 6"/>',
 "chev": '<path d="m9 6 6 6-6 6"/>',
 "back": '<path d="m15 6-6 6 6 6"/>',
 "wallet": '<rect x="3" y="6" width="18" height="13" rx="3"/><path d="M3 10h18M16 14.500h2"/>',
 "alert": '<path d="M12 3.500 22 20H2zM12 10v4M12 17.200v.300"/>',
 "wifi": '<path d="M2 8.500a15 15 0 0 1 20 0M5.500 12a10 10 0 0 1 13 0M9 15.500a5 5 0 0 1 6 0M12 19v.300M3 3l18 18"/>',
 "horn": '<path d="M4 10v4a1 1 0 0 0 1 1h2l8 4V5L7 9H5a1 1 0 0 0-1 1zM18.500 9a4 4 0 0 1 0 6"/>',
 "grid": '<rect x="4" y="4" width="7" height="7" rx="2"/><rect x="13" y="4" width="7" height="7" rx="2"/><rect x="4" y="13" width="7" height="7" rx="2"/><rect x="13" y="13" width="7" height="7" rx="2"/>',
 "list": '<path d="M9 6h11M9 12h11M9 18h11M4.500 6h.010M4.500 12h.010M4.500 18h.010"/>',
 "panel": '<rect x="3" y="4" width="18" height="16" rx="3"/><path d="M9 4v16"/>',
 "devices": '<rect x="2" y="5" width="14" height="10" rx="2"/><rect x="15" y="9" width="7" height="11" rx="1.500"/><path d="M5 19h6"/>',
 "target": '<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="5"/><circle cx="12" cy="12" r="1"/>',
 "trend": '<path d="m3 17 6-6 4 4 8-8M15 7h6v6"/>',
 "flag": '<path d="M5 21V4M5 4h12l-2.500 4 2.500 4H5"/>',
 "pin": '<path d="M12 21s7-6.200 7-11.500a7 7 0 0 0-14 0C5 14.800 12 21 12 21z"/><circle cx="12" cy="9.500" r="2.500"/>',
 "swap": '<path d="M4 8h13M13 4l4 4-4 4M20 16H7M11 12l-4 4 4 4"/>',
 "doc": '<path d="M6 3h8l5 5v13H6zM14 3v5h5M9 13h6M9 17h6"/>',
 "send": '<path d="M4 12 20 4l-6 16-3-7z"/>',
 "moon": '<path d="M20 14.500A8.500 8.500 0 1 1 9.500 4 7 7 0 0 0 20 14.500z"/>',
 "x": '<path d="M6 6l12 12M18 6 6 18"/>',
 "ruler": '<path d="M4 20V4h4v12h12v4zM8 8h2M8 12h2M12 16v-2M16 16v-2"/>',
 "brake": '<circle cx="12" cy="12" r="9"/><path d="M8 12h8"/>',
 "history": '<path d="M3 12a9 9 0 1 0 3-6.700M3 4v4h4M12 8v4l3 2"/>',
 "refresh": '<path d="M20 12a8 8 0 1 1-2.300-5.600M20 4v4h-4"/>',
 "plus": '<path d="M12 5v14M5 12h14"/>',
 "gear": '<circle cx="12" cy="12" r="3"/><path d="M12 3v2.500M12 18.500V21M3 12h2.500M18.500 12H21M5.600 5.600l1.800 1.800M16.600 16.600l1.800 1.800M5.600 18.400l1.800-1.800M16.600 7.400l1.800-1.800"/>',
}


def i(n, c=""):
    return f'<svg class="i {c}" viewBox="0 0 24 24" aria-hidden="true">{IC[n]}</svg>'


def av(lettre, k="", drapeau="fr", cls="", etat=False):
    e = '<i class="on-l"></i>' if etat else ""
    # Origine puis résidence : deux pastilles quand elles diffèrent (« gn+fr »), une seule sinon.
    f = "".join(f'<i class="fl {d}{" f2" if n else ""}"></i>' for n, d in enumerate(drapeau.split("+")))
    return f'<span class="av {k} {cls}">{lettre}{f}{e}</span>'


NAV = [("aujourdhui.html", "cal", "Aujourd'hui", "aujourdhui", "1"),
       ("classes.html", "cap", "Classes", "classes", ""),
       ("messages.html", "chat", "Messages", "messages", "2")]
NAV2 = [("bibliotheque.html", "lib", "Bibliothèque", "bibliotheque"),
        ("revenus.html", "wallet", "Revenus", "revenus")]

JS = """<script>
(function(){var q=new URLSearchParams(location.search),h=document.documentElement;
if(q.get('theme')==='sombre')h.setAttribute('data-theme','sombre');
if(q.get('cap'))h.classList.add('cap');
window.addEventListener('DOMContentLoaded',function(){var a=document.querySelector('.app');
if(q.get('rail')==='plie')a.classList.add('plie');
var f=document.querySelector('.fold');if(f)f.onclick=function(){a.classList.toggle('plie')};
var t=document.getElementById('th');if(t)t.onclick=function(e){e.preventDefault();h.getAttribute('data-theme')?h.removeAttribute('data-theme'):h.setAttribute('data-theme','sombre')};});})();
</script>"""


def page(fichier, titre, actif, corps, sous_titre="", miettes=None, extra="", outils="", sans_h1=False):
    nav = ""
    for href, ic, lib, cle, n in NAV:
        on = " on" if cle == actif else ""
        badge = f'<span class="n">{n}</span><span class="dot"></span>' if n else ""
        nav += f'<a class="d{on}" href="{href}">{i(ic, "l")}<span>{lib}</span>{badge}</a>'
    bar = ""
    for href, ic, lib, cle, n in NAV:
        on = " on" if cle == actif else ""
        dot = '<span class="dot"></span>' if n else ""
        bar += f'<a class="{on.strip()}" href="{href}">{i(ic, "l")}{lib}{dot}</a>'
    bar += f'<a href="#">{av("I", "k2", "sn+fr")}Compte</a>'
    mi = ""
    if miettes:
        parts = [f'<a href="{h}">{l}</a>' if h else f'<span>{l}</span>' for l, h in miettes]
        mi = '<nav class="crumbs" aria-label="Chemin">' + f' {i("chev", "s")} '.join(parts) + '</nav>'
    retour = f'<a class="tool back" href="{miettes[-2][1]}" aria-label="Retour">{i("back")}</a>' if miettes else ""
    st = f'<div class="sub">{sous_titre}</div>' if sous_titre else ""
    html = f"""<!doctype html>
<html lang="fr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>{titre} · Enseignant · maquette D2</title>
<style>{CSS}{DRAPEAUX_CSS}</style>{JS}</head>
<body>
<div class="app">
<aside class="nav" aria-label="Navigation">
  <div class="brand"><span class="logo">R</span><b>Rewayah</b><button class="fold" aria-label="Replier la barre">{i("panel")}</button></div>
  {nav}
  <a class="me" href="#">{av("I", "k2", "sn+fr")}<span class="lbl">Compte</span><span class="who"><b>Sayyid Idriss</b><br><span class="muted small">Compte · Enseignant</span></span></a>
</aside>
<main class="main"><div class="inner">
  {mi}
  <header class="top">{retour}<div class="tt">{"" if sans_h1 else "<h1>" + titre + "</h1>"}{st}</div>{outils}
    <a class="tool lg" href="#" aria-label="Thème clair ou sombre">{i("moon")}</a>
    <a class="tool" href="#" aria-label="Rechercher">{i("search")}</a>
    <a class="tool" href="#" aria-label="Notifications et annonces">{i("bell")}<span class="pt">3</span></a>
  </header>
  {corps}
</div></main>
</div>
<nav class="bar" aria-label="Navigation">{bar}</nav>
{extra}
<div class="mock"><a href="index.html">Index</a><a href="#" id="th">Clair / sombre</a></div>
</body></html>"""
    (ICI / fichier).write_text(html, encoding="utf-8")


# ---------------------------------------------------------------- Aujourd'hui
ELEVES = [("Y", "k1", "fr", "Yusuf"), ("A", "k2", "sn+fr", "Aïcha"), ("I", "", "gn+be", "Ibrahim"), ("S", "k4", "be", "Salma"), ("B", "k1", "ci", "Bilal")]
avs = '<span class="avs">' + "".join(av(l, k, d) for l, k, d, _ in ELEVES) + '</span>'

HERO = f"""
<section class="card hero c1" aria-label="Prochaine séance">
  <div class="hero-h">
    <span class="tile">AN</span>
    <div class="g"><h2>Classe An-Nour</h2>
      <div class="muted">Enfants 6-9 ans · Étape 2 · Lire avec les voyelles</div></div>
    <span class="pill ok">Salle ouverte</span>
  </div>
  <div class="hero-grid">
    <div>
      <div class="sunk">
        <h3>Lundi 7 décembre</h3>
        <div class="kv" style="margin-top:12px">
          <div><div class="k">Votre heure</div><div class="v num">19:00 Paris</div><div class="small muted num">21:00 à La Mecque</div></div>
          <div><div class="k">Durée</div><div class="v num">1 h</div><div class="small muted">Pause de 5 min proposée</div></div>
        </div>
        <div class="count">{i("clock", "l")}Séance dans 13 min</div>
      </div>
      <div class="cta">
        <a class="btn block" href="#">Rejoindre la salle {i("arrow")}</a>
        <a class="btn ghost sm" href="remplacement.html?vue=absence">Signaler mon absence</a>
      </div>
      <div class="hint">{i("devices")}<span>Tablette ou ordinateur conseillé. Le téléphone reste pris en charge.</span></div>
    </div>
    <div class="avant">
      <h3>Avant de rentrer</h3>
      <div class="rows">
        <a class="row" href="classe.html#seance"><span class="ic">{i("target")}</span><span class="g"><b>Ce qui est prévu</b><span>Séance 14 : la kasra longue. Reprise page 24, ligne 3.</span></span><span class="more">Préparer</span></a>
        <a class="row" href="bibliotheque.html"><span class="ic">{i("book")}</span><span class="g"><b>Document de la séance</b><span>Livre de lecture de Rewayah, page 24</span></span><span class="more">Ouvrir</span></a>
        <a class="row" href="#"><span class="ic ok">{i("video")}</span><span class="g"><b>Caméra et micro</b><span>Testés sur cet appareil il y a 2 min</span></span><span class="st ok">Prêts</span></a>
        <a class="row" href="classe.html#eleves"><span class="ic">{i("users")}</span><span class="g"><b>Élèves attendus : 4 sur 5</b><span>Salma est en pause d'un mois</span><span style="margin-top:8px">{avs}</span></span><span class="more">Voir</span></a>
      </div>
      <div class="note">{i("alert", "s")}<span>Yusuf n'a pas rattrapé le cours de samedi. Il reprend à la page 23.</span></div>
    </div>
  </div>
</section>"""

A_TERMINER = f"""
<section aria-label="À terminer">
  <div class="sec"><h2>À terminer</h2><span class="pill alert">Obligatoire</span></div>
  <div class="card oblig c2" style="padding:16px 20px">
    <div class="row wrapm" style="padding:0"><span class="tile sm">AF</span>
      <span class="g"><b>Point de fin de séance · Classe Al-Fajr</b><span>Séance du dimanche 6 décembre, 17:00. Moins de 20 secondes.</span></span>
      <a class="btn sm" href="#">Faire le point</a></div>
  </div>
</section>"""

A_SAVOIR = f"""
<section aria-label="Alertes utiles">
  <div class="sec"><h2>Alertes utiles</h2><span class="cnt">2</span><a class="more" href="#">Tout voir {i("arrow", "s")}</a></div>
  <div class="card" style="padding:4px 20px"><div class="rows">
    <a class="row" href="eleve.html"><span class="ic acc">{i("user")}</span><span class="g"><b>Nouvel élève : Bilal</b><span>Il rejoint la Classe An-Nour ce soir.</span></span>{i("chev", "s")}</a>
    <a class="row" href="#"><span class="ic">{i("pin")}</span><span class="g"><b>Votre pays d'origine manque</b><span>Il sert à afficher votre drapeau. À renseigner dans Compte.</span></span>{i("chev", "s")}</a>
  </div></div>
</section>"""

JOURNEE = f"""
<section aria-label="Ma journée">
  <div class="sec"><h2>Ma journée</h2><span class="cnt">lundi 7 décembre</span></div>
  <div class="card" style="padding:12px 20px"><div class="tl">
    <div class="e done"><span class="h">17:00</span><span class="p"></span><div><b>Classe Al-Fajr</b><span>1 h · 4 élèves · terminée</span></div></div>
    <div class="e pause"><span class="h">18:10</span><span class="p"></span><div><b>Pause de prière</b><span>20 min</span></div></div>
    <div class="e now"><span class="h">19:00</span><span class="p"></span><div><b>Classe An-Nour</b><span>1 h · 4 élèves attendus · dans 13 min</span></div></div>
    <div class="e"><span class="h">21:00</span><span class="p"></span><div><b>Classe As-Safa</b><span>1 h 30 · 6 élèves</span></div></div>
  </div>
  <div class="rows" style="margin-top:8px;border-top:1px solid var(--hair)">
   <a class="row" href="#"><span class="ic">{i("users")}</span><span class="g"><b>Communauté des enseignants</b><span>Les échanges entre enseignants</span></span>{i("chev", "s")}</a>
   <a class="row" href="revenus.html"><span class="ic">{i("wallet")}</span><span class="g"><b>Mes revenus de décembre</b><span>Estimation du mois, classe par classe</span></span>{i("chev", "s")}</a>
  </div></div>
</section>"""

REVENUS_LIGNE = f"""
<section aria-label="Revenus">
  <a class="card row" href="revenus.html" style="padding:12px 20px"><span class="ic">{i("wallet")}</span><span class="g"><b>Mes revenus de décembre</b><span>Estimation du mois, classe par classe</span></span>{i("chev", "s")}</a>
</section>"""

URGENT = f"""
<a class="urgent" href="remplacement.html" role="alert">
  <span class="ic alert w">{i("swap")}</span>
  <span class="g"><b>Remplacement urgent : ce soir à 20:30</b><span>Un enseignant est absent. Classe Ar-Rahma, 1 h, 3 élèves.</span></span>
  <span class="btn sm danger">Voir et accepter</span>
</a>"""


def aujourdhui(urgent=False):
    u = URGENT if urgent else ""
    return f"""{u}<div class="cols"><div class="stack">{HERO}{A_TERMINER}</div>
<aside class="side" aria-label="En appui">{JOURNEE}{A_SAVOIR}</aside></div>"""


page("aujourdhui.html", "Aujourd'hui", "aujourdhui", aujourdhui(), "Lundi 7 décembre · 18:47")

# ------------------------------------------------------- Alerte de remplacement
FEUILLE = f"""<div class="veil"></div>
<div class="sheet" role="dialog" aria-label="Remplacement urgent"><div class="grab"></div>
  <div class="row" style="padding:0 0 12px"><span class="ic alert">{i("swap")}</span><span class="g"><h2>Remplacement urgent</h2><span>Ce soir, lundi 7 décembre, à 20:30</span></span><a class="tool" href="aujourdhui.html" aria-label="Fermer">{i("x")}</a></div>
  <p class="muted">Un enseignant est absent. Assurez cette séance à sa place : elle vous sera payée après validation en fin de mois.</p>
  <div class="sunk c4" style="margin-top:16px"><div class="row" style="padding:0 0 12px"><span class="tile sm">AR</span><span class="g"><b>Classe Ar-Rahma</b><span>Garçons 14-17 ans · 3 élèves</span></span></div>
    <div class="kv"><div><div class="k">Votre heure</div><div class="v num">20:30</div><div class="small muted num">22:30 à La Mecque</div></div><div><div class="k">Durée</div><div class="v">1 h</div></div></div>
  </div>
  <div class="rows" style="margin-top:8px">
    <div class="row"><span class="ic">{i("target")}</span><span class="g"><b>Où reprendre</b><span>Étape 4 · Al-Humaza, verset 5. Séance 9 du plan.</span></span></div>
    <div class="row"><span class="ic">{i("book")}</span><span class="g"><b>Document</b><span>Les 17 sourates, page 12</span></span></div>
  </div>
  <p class="small muted" style="margin-top:8px">Le premier qui accepte prend la séance. La salle ouvre tout de suite après.</p>
  <div class="acts"><a class="btn sec2" href="aujourdhui.html">Pas cette fois</a><a class="btn" href="#">J'accepte</a></div>
</div>"""
page("remplacement.html", "Aujourd'hui", "aujourdhui", aujourdhui(True), "Lundi 7 décembre · 18:47", extra=FEUILLE)

# ---------------------------------------------------------------------- Classes
CLASSES = [
 ("c1", "AN", "Classe An-Nour", "Enfants 6-9 ans", "Lun · Mer · Sam · 19:00", "Aujourd'hui 19:00", "ok", 5, "Étape 2 · Lire avec les voyelles", "Séance 14 sur 22", 64, "", ELEVES),
 ("c2", "AF", "Classe Al-Fajr", "Enfants 10-13 ans", "Mar · Jeu · Dim · 17:00", "Demain 17:00", "", 4, "Étape 1 · Les lettres", "Séance 6 sur 18", 33, "Point de fin de séance à faire", ELEVES[:4]),
 ("c3", "AS", "Classe As-Safa", "Adultes · Hommes", "Lun · Mer · Ven · 21:00", "Aujourd'hui 21:00", "", 6, "Étape 3 · Lire dans le Coran", "Séance 11 sur 15", 73, "", ELEVES + [("M", "k2", "it", "Moussa")]),
 ("c4", "AR", "Classe Ar-Rahma", "Garçons 14-17 ans", "Mar · Jeu · Dim · 20:30", "Demain 20:30", "", 3, "Étape 4 · Les sourates courtes", "Séance 9 sur 20", 45, "", ELEVES[:3]),
]


def carte_classe(c):
    k, sig, nom, cat, hor, proch, etat, n, etape, pos, pc, todo, el = c
    pile = '<span class="avs">' + "".join(av(l, kk, d) for l, kk, d, _ in el[:4]) + '</span>'
    rempl = '<span class="pill warn nodot">Remplacement</span>' if k == "c4" else ""
    ft = f'<div class="ft todo">{todo}<span class="sp"></span>{i("arrow", "s")}</div>' if todo else f'<div class="ft">Ouvrir la classe<span class="sp"></span>{i("arrow", "s")}</div>'
    return f"""<a class="cc {k}" href="classe.html">
  <div class="bd"><span class="tile">{sig}</span><span class="pill {etat}">{proch}</span></div>
  <div class="bo"><div><h3>{nom}</h3><div class="muted" style="font-size:13px">{cat} {rempl}</div></div>
    <div class="ln">{i("cal", "s")}{hor}</div>
    <div class="ln">{pile}<span>{n} élèves</span></div>
    <div><div class="ln" style="margin-bottom:6px">{i("flag", "s")}{etape}</div><div class="bar-p"><i style="width:{pc}%"></i></div><div class="small muted" style="margin-top:4px">{pos}</div></div>
    {ft}</div></a>"""


def ligne_classe(c):
    k, sig, nom, cat, hor, proch, etat, n, etape, pos, pc, todo, el = c
    t = '<small class="st alert" style="color:var(--w-alert-ink);font-weight:600">● Point de fin de séance à faire</small>' if todo else ""
    court = etape.split(" · ")[0]
    return f"""<tr class="{k}"><td><a class="nm" href="classe.html"><span class="tile sm">{sig}</span><span style="white-space:nowrap">{nom}<small>{cat}</small>{t}</span></a></td>
<td class="num" style="white-space:nowrap">{proch}<div class="small muted hs2">{hor}</div></td><td class="num">{n}</td><td class="hs" style="white-space:nowrap">{court}<div class="small muted">{pos}</div></td><td>{i("chev", "s")}</td></tr>"""


COMMUN = f"""
<aside class="side" aria-label="Commun à toutes vos classes">
  <section class="wide"><div class="sec"><h2>Commun à toutes vos classes</h2></div>
  <div class="card" style="padding:4px 20px"><div class="rows">
    <a class="row" href="bibliotheque.html"><span class="ic acc">{i("lib")}</span><span class="g"><b>Bibliothèque</b><span>Tous les documents des cours, au même endroit</span></span>{i("chev", "s")}</a>
    <a class="row" href="eleve.html"><span class="ic">{i("users")}</span><span class="g"><b>Tous mes élèves</b><span>18 élèves · 2 à renforcer</span></span>{i("chev", "s")}</a>
    <a class="row" href="#"><span class="ic">{i("history")}</span><span class="g"><b>Historique des séances</b><span>Ce que l'application a écrit après chaque séance</span></span>{i("chev", "s")}</a>
    <a class="row" href="#"><span class="ic">{i("horn")}</span><span class="g"><b>Annoncer à mes classes</b><span>Une annonce pour une ou plusieurs classes</span></span>{i("chev", "s")}</a>
  </div></div></section>
  <section class="wide"><div class="sec"><h2>Documents des prochaines séances</h2><a class="more" href="bibliotheque.html">Bibliothèque {i("arrow", "s")}</a></div>
  <div class="card" style="padding:4px 20px"><div class="rows">
    <a class="row c1" href="bibliotheque.html"><span class="tile sm">AN</span><span class="g"><b>Livre de lecture, page 24</b><span>Classe An-Nour · ce soir 19:00</span></span></a>
    <a class="row c3" href="bibliotheque.html"><span class="tile sm">AS</span><span class="g"><b>Le Coran, page 3</b><span>Classe As-Safa · ce soir 21:00</span></span></a>
  </div></div></section>
</aside>"""


def bascule(vue):
    g = " on" if vue == "grille" else ""
    l = " on" if vue == "liste" else ""
    return f'<span class="seg" role="tablist" aria-label="Affichage"><a class="{g.strip()}" href="classes.html" aria-label="Grille">{i("grid")}<span class="only-d">Grille</span></a><a class="{l.strip()}" href="classes-liste.html" aria-label="Liste">{i("list")}<span class="only-d">Liste</span></a></span>'


page("classes.html", "Classes", "classes",
     f'<div class="cols"><section aria-label="Vos classes"><div class="catalog">{"".join(carte_classe(c) for c in CLASSES)}</div></section>{COMMUN}</div>',
     "4 classes · 18 élèves", outils=bascule("grille"))
page("classes-liste.html", "Classes", "classes",
     f"""<div class="cols"><section aria-label="Vos classes"><div class="tablewrap"><table class="tb"><thead><tr><th>Classe</th><th>Prochaine séance</th><th>Élèves</th><th class="hs">Étape</th><th></th></tr></thead>
<tbody>{"".join(ligne_classe(c) for c in CLASSES)}</tbody></table></div></section>{COMMUN}</div>""",
     "4 classes · 18 élèves", outils=bascule("liste"))

# ------------------------------------------------------------ Dossier de classe
ROSTER = [
 ("Y", "k1", "fr", "Yusuf", "RA-26-4817", "n'a pas rattrapé samedi", "alert"),
 ("A", "k2", "sn+fr", "Aïcha", "RA-26-2203", "A suivi", "ok"),
 ("I", "", "gn+be", "Ibrahim", "RA-26-7751", "À renforcer : brève ou longue", "warn"),
 ("B", "k1", "ci", "Bilal", "RA-26-9034", "Nouveau · commence ce soir", ""),
 ("S", "k4", "be", "Salma", "RA-26-5126", "En pause jusqu'au 31 décembre", ""),
]
roster = "".join(f'<a class="row" href="eleve.html">{av(l, k, d)}<span class="g"><b>{n} <small class="muted num" style="font-weight:400">{m}</small></b><span class="st {c}" style="white-space:normal">{s}</span></span>{i("chev", "s")}</a>' for l, k, d, n, m, s, c in ROSTER)

CLASSE = f"""
<section class="klass c1" aria-label="La classe">
  <span class="tile lg">AN</span>
  <div class="g"><h1>Classe An-Nour</h1>
    <div class="meta"><span class="pill nodot">Enfants 6-9 ans</span><span class="pill nodot">5 élèves sur 5 places</span><span class="pill nodot">Cours en français</span><span class="pill nodot">Lun · Mer · Sam · 19:00 · 21:00 à La Mecque</span></div></div>
  <div class="act"><a class="btn" href="#">Rejoindre la salle {i("arrow")}</a></div>
</section>
<nav class="anchors" aria-label="Dans cette classe">
  <a href="#seance"><b>Séance</b> ce soir</a><a href="#progression"><b>Progression</b></a><a href="#eleves"><b>Élèves</b> 5</a><a href="#historique"><b>Historique</b></a><a href="#annonces"><b>Annonces</b> 1</a><a href="#echanges"><b>Échanges</b> 2</a><a href="#documents"><b>Documents</b></a>
</nav>
<div class="cols c1">
 <div class="stack">
  <section id="seance"><div class="sec"><h2>Prochaine séance et préparation</h2><span class="pill ok">Salle ouverte</span></div>
   <div class="card">
    <div class="kv"><div><div class="k">Lundi 7 décembre</div><div class="v num">19:00 Paris</div><div class="small muted">Dans 13 min · 1 h</div></div>
     <div><div class="k">Séance prévue par le programme</div><div class="v">Séance 14</div><div class="small muted">La kasra longue</div></div></div>
    <div class="rows" style="margin-top:12px;border-top:1px solid var(--hair)">
     <div class="row"><span class="ic">{i("pin")}</span><span class="g"><b>La classe s'est arrêtée ici</b><span>Livre de lecture, page 24, ligne 3 (samedi 5 décembre)</span></span><a class="more" href="bibliotheque.html">Ouvrir la page</a></div>
     <div class="row"><span class="ic">{i("target")}</span><span class="g"><b>Objectif de la séance</b><span>Lire sans aide les lignes 3 à 8 : la kasra longue avec le ya.</span></span></div>
     <div class="row"><span class="ic">{i("refresh")}</span><span class="g"><b>À revoir en début de séance</b><span>Brève ou longue (Ibrahim) · le cours de samedi pour Yusuf</span></span></div>
    </div>
   </div>
  </section>
  <section id="reglages"><div class="sec"><h2>Réglages de la classe</h2></div>
   <div class="card" style="padding:4px 20px"><div class="rows">
    <a class="row" href="#"><span class="ic">{i("book")}</span><span class="g"><b>Sourates à retirer</b><span>Aucune sourate retirée</span></span>{i("chev", "s")}</a>
    <a class="row" href="#"><span class="ic">{i("doc")}</span><span class="g"><b>Cartes de la classe</b><span>2 cartes</span></span>{i("chev", "s")}</a>
    <a class="row" href="#"><span class="ic">{i("refresh")}</span><span class="g"><b>Pause pendant la séance</b><span>5 minutes, proposée au milieu du cours</span></span>{i("chev", "s")}</a>
   </div></div></section>
  <section id="progression"><div class="sec"><h2>Progression de la classe</h2><span class="pill ok">Dans les temps</span></div>
   <div class="card">
    <div class="kv"><div><div class="k">Où en est la classe</div><div class="v">Étape 2 sur 4</div><div class="small muted">Lire avec les voyelles</div></div>
     <div><div class="k">À finir avant le</div><div class="v num">14 février</div><div class="small muted">22 séances prévues, 14 faites</div></div></div>
    <div style="margin-top:16px"><div class="bar-p"><i style="width:64%"></i><u style="left:59%"></u></div>
     <div class="small muted" style="margin-top:8px">Le trait noir montre où le programme attend la classe aujourd'hui : elle a une séance d'avance.</div></div>
    <div class="rows" style="margin-top:8px;border-top:1px solid var(--hair)"><div class="row"><span class="ic">{i("ruler")}</span><span class="g"><b>Prochain petit bilan</b><span>Fin de l'étape 2, pendant un cours normal, vers le 12 février</span></span></div></div>
   </div>
  </section>
  <section id="historique"><div class="sec"><h2>Historique des séances</h2><a class="more" href="#">Tout voir {i("arrow", "s")}</a></div>
   <div class="card" style="padding:4px 20px"><div class="rows">
    <div class="row"><span class="g"><b>Samedi 5 décembre · séance 13</b><span>Vu comme prévu · arrêt page 24, ligne 3</span></span><span class="st warn">4 présents sur 5</span></div>
    <div class="row"><span class="g"><b>Mercredi 2 décembre · séance 12</b><span>On a vu moins · arrêt page 22, ligne 6</span></span><span class="st ok">5 présents sur 5</span></div>
    <div class="row"><span class="g"><b>Lundi 30 novembre · séance de consolidation</b><span>Vu comme prévu</span></span><span class="st ok">5 présents sur 5</span></div>
   </div></div>
  </section>
  <section id="documents"><div class="sec"><h2>Documents de la classe</h2><a class="more" href="bibliotheque.html">Bibliothèque {i("arrow", "s")}</a></div>
   <div class="card" style="padding:4px 20px"><div class="rows">
    <a class="row" href="bibliotheque.html"><span class="ic">{i("book")}</span><span class="g"><b>Livre de lecture de Rewayah</b><span>Document de l'étape 2 · page 24</span></span></a>
    <a class="row" href="bibliotheque.html"><span class="ic">{i("doc")}</span><span class="g"><b>Al-Fatiha, verset par verset</b><span>Matière secondaire</span></span></a>
   </div></div></section>
  <section id="annonces"><div class="sec"><h2>Annonces de la classe</h2><a class="more" href="#">{i("plus", "s")} Publier</a></div>
   <div class="card" style="padding:4px 20px"><div class="rows"><a class="row" href="#"><span class="ic">{i("horn")}</span><span class="g"><b>Pas de cours le samedi 19 décembre</b><span>Publiée le 1er décembre · lue par 4 familles sur 5</span></span></a></div></div></section>
  <section id="echanges"><div class="sec"><h2>Échanges</h2><span class="cnt">2 non lus</span></div>
   <div class="card" style="padding:4px 20px"><div class="rows">
    <a class="row" href="messages.html"><span class="ic acc">{i("chat")}</span><span class="g"><b>Messages de cette classe</b><span>Ouvre Messages, filtré sur la Classe An-Nour</span></span><span class="unread" style="margin:0">2</span></a>
    <a class="row" href="messages.html"><span class="ic">{i("send")}</span><span class="g"><b>Écrire à la direction</b><span>À propos de cette classe</span></span>{i("chev", "s")}</a>
   </div></div></section>
 </div>
 <aside class="side" aria-label="Autour de la classe">
  <section id="eleves" class="wide"><div class="sec"><h2>Élèves</h2><span class="cnt">5</span><a class="more" href="#">Revue de la classe {i("arrow", "s")}</a></div>
   <div class="card" style="padding:4px 20px"><div class="rows">{roster}</div></div></section>
 </aside>
</div>"""
page("classe.html", "Classe An-Nour", "classes", CLASSE, miettes=[("Classes", "classes.html"), ("Classe An-Nour", "")], sans_h1=True)

# ---------------------------------------------------------------- Fiche élève
ELEVE = f"""
<div class="cols">
 <div class="q">
  <div class="card full c1"><div class="ident">{av("Y", "k1", "fr", "lg")}<div style="flex:1;min-width:0"><h1>Yusuf</h1><div class="muted num">RA-26-4817 · 8 ans · Classe An-Nour</div></div><span class="pill warn">Un cours à rattraper</span></div></div>
  <div class="card"><h3><span class="ic acc">{i("pin")}</span>Où il en est</h3>
   <div class="big">Étape 2 · Lire avec les voyelles</div><p class="muted">Arrêt : Livre de lecture, page 23, ligne 6 (la classe est page 24, ligne 3).</p>
   <div class="chips" style="margin-top:12px"><span class="pill ok">Fatha · Acquis</span><span class="pill ok">Kasra · Acquis</span><span class="pill warn">Brève ou longue · À renforcer</span></div></div>
  <div class="card"><h3><span class="ic acc">{i("target")}</span>Où il va</h3>
   <div class="big">Lire seul une ligne avec ses voyelles</div><p class="muted">Objectif de l'étape 2. À finir avant le 14 février.</p>
   <p class="muted" style="margin-top:12px">Ensuite : étape 3, lire dans le Coran. En matière secondaire, Al-Fatiha : 5 versets sur 7.</p></div>
  <div class="card"><h3><span class="ic acc">{i("ruler")}</span>Comment on le mesure</h3>
   <div class="rows"><div class="row"><span class="g"><b>Petit bilan de fin d'étape 1</b><span>12 novembre</span></span><span class="st ok">Étape validée</span></div>
   <div class="row"><span class="g"><b>Tiré à tour de rôle</b><span>4 fois depuis le début de l'étape : 3 « Acquis », 1 « À renforcer »</span></span></div>
   <div class="row"><span class="g"><b>Prochain petit bilan</b><span>Fin de l'étape 2, vers le 12 février</span></span></div></div></div>
  <div class="card"><h3><span class="ic acc">{i("trend")}</span>À quelle vitesse</h3>
   <div class="big">13 séances suivies sur 14</div><p class="muted">Prévu pour l'étape : 22 séances, 9 semaines. Il en est à la semaine 6.</p>
   <div style="margin-top:16px"><div class="bar-p"><i style="width:59%"></i><u style="left:59%"></u></div><div class="small muted" style="margin-top:8px">Dans les temps, une séance derrière sa classe.</div></div></div>
  <div class="card full"><h3><span class="ic warn">{i("brake")}</span>Ce qui le freine</h3>
   <div class="rows"><div class="row"><span class="g"><b>Le cours de samedi 5 décembre n'est pas rattrapé</b><span>Page 23, ligne 6 à page 24, ligne 3, avec la lecture enregistrée.</span></span><span class="st alert">n'a pas rattrapé</span></div>
   <div class="row"><span class="g"><b>Brève ou longue</b><span>Noté « À renforcer » le 2 décembre et le 25 novembre.</span></span><span class="st warn">À renforcer</span></div></div></div>
 </div>
 <aside class="side" aria-label="Autour de l'élève">
  <section><div class="sec"><h2>Présence récente</h2><span class="cnt">8 séances</span></div>
   <div class="card"><div class="dots"><i></i><i></i><i></i><i class="r"></i><i></i><i></i><i></i><i class="a"></i></div><p class="small muted" style="margin-top:10px">7 présences, dont 1 retard · 1 absence</p></div></section>
  <section><div class="sec"><h2>Agir</h2></div>
   <div class="card" style="padding:4px 20px"><div class="rows">
    <a class="row" href="messages.html"><span class="ic acc">{i("chat")}</span><span class="g"><b>Écrire à la famille de Yusuf</b><span>Ouvre la conversation dans Messages</span></span>{i("chev", "s")}</a>
    <a class="row" href="#"><span class="ic">{i("flag")}</span><span class="g"><b>Signaler un besoin</b><span>À la direction, sans recopier le contexte</span></span>{i("chev", "s")}</a>
   </div></div></section>
 </aside>
</div>"""
page("eleve.html", "Yusuf", "classes", ELEVE, sans_h1=True, miettes=[("Classes", "classes.html"), ("Classe An-Nour", "classe.html"), ("Yusuf", "")])

# ---------------------------------------------------------------- Bibliothèque
DOCS = [("c1", "ب", "Livre de lecture de Rewayah", "Étapes 1 à 3 · 64 pages"), ("c3", "قرآن", "Le Coran", "Mushaf · 604 pages"), ("c2", "17", "Les 17 sourates des bases", "Étape 4 · 105 versets"),
        ("c4", "9", "Les 9 règles du tajwid", "Fiches, une par règle"), ("c1", "صلاة", "Les paroles de la prière", "Matière secondaire"), ("c2", "وضوء", "Les ablutions en images", "Matière secondaire")]
docs = "".join(f'<a class="doc {k}" href="#"><div class="cv">{s}</div><div class="bo"><b>{t}</b><span class="small muted">{d}</span></div></a>' for k, s, t, d in DOCS)
BIB = f"""
<div class="cols">
 <div>
  <div class="search">{i("search")}<span>Chercher un document, une page, une sourate</span></div>
  <div class="filters"><span class="chip on">Documents des cours</span><span class="chip">Pour aller plus loin</span><span class="chip">Étape 1</span><span class="chip">Étape 2</span><span class="chip">Étape 3</span><span class="chip">Étape 4</span></div>
  <div class="docs">{docs}</div>
 </div>
 <aside class="side" aria-label="Pour vos classes">
  <section class="wide"><div class="sec"><h2>Reprendre où vos classes se sont arrêtées</h2></div>
  <div class="card" style="padding:4px 20px"><div class="rows">
   <a class="row c1" href="#"><span class="tile sm">AN</span><span class="g"><b>Livre de lecture, page 24, ligne 3</b><span>Classe An-Nour · ce soir 19:00</span></span><span class="more">Ouvrir</span></a>
   <a class="row c3" href="#"><span class="tile sm">AS</span><span class="g"><b>Le Coran, page 3</b><span>Classe As-Safa · ce soir 21:00</span></span><span class="more">Ouvrir</span></a>
   <a class="row c2" href="#"><span class="tile sm">AF</span><span class="g"><b>Livre de lecture, page 9, ligne 2</b><span>Classe Al-Fajr · demain 17:00</span></span><span class="more">Ouvrir</span></a>
   <a class="row c4" href="#"><span class="tile sm">AR</span><span class="g"><b>Les 17 sourates, page 12</b><span>Classe Ar-Rahma · demain 20:30</span></span><span class="more">Ouvrir</span></a>
  </div></div></section>
 </aside>
</div>"""
page("bibliotheque.html", "Bibliothèque", "bibliotheque", BIB, "Les mêmes documents qu'en salle")

# -------------------------------------------------------------------- Messages
FILS = [
 ("A", "k2", "sn+fr", "Famille d'Aïcha", "Merci Sayyid, elle a relu la page 23 hier soir.", "18:20", 1, "Classe An-Nour", True),
 ("Y", "k1", "fr", "Famille de Yusuf", "Vous : il lui reste le cours de samedi à rattraper.", "Hier", 0, "Classe An-Nour", False),
 ("D", "k4", "fr", "La direction", "À propos de la Classe An-Nour : Bilal arrive lundi.", "Ven.", 1, "Classe An-Nour", False),
]
fils = "".join(f'<a class="cv-row{" on" if on else ""}" href="#">{av(l, k, d)}<span class="g"><b>{n}</b><span>{t}</span><span class="ctx">{c}</span></span><span class="t2">{h}<br>{"<span class=unread>%d</span>" % u if u else ""}</span></a>' for l, k, d, n, t, h, u, c, on in FILS)
MSG = f"""
<div class="ld">
 <div class="list">
  <div class="filt">{i("cap", "s")}<span>Filtré sur la <b>Classe An-Nour</b></span><a href="#">Tout afficher</a></div>
  <div class="filters" style="margin-bottom:8px"><span class="chip on">Toutes</span><span class="chip">Familles</span><span class="chip">Direction</span><span class="chip">Non lues 2</span></div>
  {fils}
 </div>
 <div class="detail">
  <div class="th-h">{av("A", "k2", "sn+fr")}<span class="g"><b>Famille d'Aïcha</b><br><span class="small muted">À propos de la <a class="more" style="font-size:12px" href="classe.html">Classe An-Nour</a></span></span><a class="tool" href="eleve.html" aria-label="Fiche de l'élève">{i("user")}</a></div>
  <div class="th-b"><div class="msg me">Bonjour. Aïcha lit bien la kasra. Pour lundi : relire la page 23, lignes 1 à 6.<small>Sam. 20:05</small></div>
   <div class="msg">Merci Sayyid, elle a relu la page 23 hier soir.<small>18:20</small></div></div>
  <div class="th-f"><span class="in">Écrire un message</span><a class="btn sm" href="#" aria-label="Envoyer">{i("send")}</a></div>
 </div>
</div>
<p class="small muted" style="margin-top:12px;max-width:800px">Une seule boîte. Depuis une classe ou une fiche d'élève, « Messages de cette classe » ouvre cette page avec le filtre posé : le même fil, jamais un second écran.</p>"""
page("messages.html", "Messages", "messages", MSG)

# --------------------------------------------------------------------- Revenus
REV = f"""
<div class="cols">
 <div class="stack">
  <section class="card"><div class="small muted">Estimation de décembre, au 7 décembre</div>
   <div class="t num" style="font-size:36px;line-height:44px;font-weight:700;margin:4px 0 12px">83,25 $</div>
   <div class="kv"><div><div class="k">Heures assurées</div><div class="v num">12 h 30</div></div><div><div class="k">Jour de paie</div><div class="v num">5 janvier</div></div></div>
   <p class="small muted" style="margin-top:12px">Une estimation, jamais une paie définitive : le relevé de l'académie fait foi.</p></section>
  <section><div class="sec"><h2>Par classe</h2></div>
   <div class="tablewrap"><table class="tb"><thead><tr><th>Classe</th><th class="hs">Heures</th><th>Présences payées</th><th>Estimation</th></tr></thead><tbody>
    <tr class="c1"><td><span class="nm"><span class="tile sm">AN</span>Classe An-Nour</span></td><td class="hs num">3 h</td><td class="num">13 élèves-heures</td><td class="num b">25,87 $</td></tr>
    <tr class="c2"><td><span class="nm"><span class="tile sm">AF</span>Classe Al-Fajr</span></td><td class="hs num">3 h</td><td class="num">11 élèves-heures</td><td class="num b">21,89 $</td></tr>
    <tr class="c3"><td><span class="nm"><span class="tile sm">AS</span>Classe As-Safa</span></td><td class="hs num">4 h 30</td><td class="num">15 élèves-heures</td><td class="num b">23,55 $</td></tr>
    <tr class="c4"><td><span class="nm"><span class="tile sm">AR</span>Classe Ar-Rahma</span></td><td class="hs num">2 h</td><td class="num">6 élèves-heures</td><td class="num b">11,94 $</td></tr>
   </tbody></table></div></section>
 </div>
 <aside class="side">
  <section><div class="sec"><h2>La règle</h2></div><div class="card"><p>Vous recevez 47 % du prix payé. La paie se compte par élève présent et par heure : 1,99 $ pour un enfant, 1,57 $ pour un adulte. Un élève absent n'est pas payé.</p></div></section>
  <section><div class="sec"><h2>Versements</h2></div><div class="card" style="padding:4px 20px"><div class="rows">
   <a class="row" href="#"><span class="ic">{i("wallet")}</span><span class="g"><b>Versements reçus</b><span>Les mois arrêtés par l'académie</span></span>{i("chev", "s")}</a>
   <a class="row" href="#"><span class="ic">{i("gear")}</span><span class="g"><b>Mes coordonnées de versement</b><span>Dans Compte</span></span>{i("chev", "s")}</a></div></div></section>
 </aside>
</div>"""
page("revenus.html", "Mes revenus", "revenus", REV, "Décembre 2026")

# ----------------------------------------------------------------------- États
SK = """<div class="cols"><div class="stack"><div class="card"><div style="display:flex;gap:16px"><div class="sk" style="width:56px;height:56px;border-radius:16px"></div><div style="flex:1"><div class="sk" style="height:14px;width:30%"></div><div class="sk" style="height:22px;width:55%;margin-top:8px"></div></div></div><div class="sk" style="height:132px;margin-top:20px;border-radius:16px"></div><div class="sk" style="height:52px;width:240px;max-width:100%;margin-top:16px;border-radius:16px"></div></div><div class="card"><div class="sk" style="height:20px;width:40%"></div><div class="sk" style="height:40px;margin-top:12px"></div></div></div>
<aside class="side"><div class="card"><div class="sk" style="height:20px;width:50%"></div><div class="sk" style="height:16px;margin-top:16px"></div><div class="sk" style="height:16px;margin-top:12px;width:80%"></div><div class="sk" style="height:16px;margin-top:12px;width:65%"></div></div><div class="card"><div class="sk" style="height:20px;width:35%"></div><div class="sk" style="height:40px;margin-top:12px"></div></div></aside></div>"""
page("etat-chargement.html", "Aujourd'hui", "aujourdhui", SK, "Lundi 7 décembre")

VIDE_CL = f"""<div class="cols"><section><div class="card"><div class="state" style="margin:24px auto"><span class="ic acc">{i("cap", "l")}</span><h2>Aucune classe attribuée</h2><p class="muted">La direction compose les classes. Dès qu'une classe vous est confiée, elle apparaît ici, avec ses élèves et son horaire.</p><a class="btn sec2 sm" href="#">Voir mes disponibilités</a></div></div></section>
<aside class="side"><section class="wide"><div class="sec"><h2>Commun à toutes vos classes</h2></div><div class="card" style="padding:4px 20px"><div class="rows">
<a class="row" href="bibliotheque.html"><span class="ic acc">{i("lib")}</span><span class="g"><b>Bibliothèque</b><span>Les documents des cours sont déjà ouverts : préparez-vous</span></span>{i("chev", "s")}</a>
</div></div></section></aside></div>"""
page("etat-aucune-classe.html", "Classes", "classes", VIDE_CL, "Aucune classe pour l'instant", outils=bascule("grille"))

VIDE_J = f"""<div class="cols"><div class="stack"><section class="card hero c2"><div class="hero-h"><span class="ic acc" style="width:56px;height:56px;border-radius:16px">{i("cal", "l")}</span><div class="g"><h2>Rien de prévu aujourd'hui</h2><div class="muted">Votre prochain cours est demain à 17:00 : Classe Al-Fajr.</div></div></div>
<div class="cta"><a class="btn sec2 sm" href="classe.html">Préparer la séance de demain</a><a class="btn ghost sm" href="classes.html">Voir mes classes</a></div></section>{A_TERMINER}</div>
<aside class="side"><section><div class="sec"><h2>Ma journée</h2><span class="cnt">mardi 8 décembre</span></div><div class="card"><p class="muted">Aucun cours aujourd'hui.</p></div></section>{A_SAVOIR}</aside></div>"""
page("etat-aucune-seance.html", "Aujourd'hui", "aujourdhui", VIDE_J, "Mardi 8 décembre · 09:12")

ERR = f"""<div class="card" style="max-width:800px"><div class="state" style="margin:24px auto"><span class="ic alert">{i("alert", "l")}</span><h2>La journée n'a pas pu être lue</h2><p class="muted">Le serveur n'a pas répondu. Vos classes et vos séances ne sont pas touchées.</p><a class="btn sm" href="#">{i("refresh")} Réessayer</a></div></div>"""
page("etat-erreur.html", "Aujourd'hui", "aujourdhui", ERR, "Lundi 7 décembre")

HL = f"""<div class="offline" role="status">{i("wifi")}<span><b>Hors ligne.</b> Voici ce qui a été lu à 18:31. La salle s'ouvrira quand la connexion reviendra.</span></div>""" + aujourdhui().replace('<a class="btn block" href="#">Rejoindre la salle', '<a class="btn block" href="#" style="opacity:.45" aria-disabled="true">Rejoindre la salle').replace('<span class="pill ok">Salle ouverte</span>', '<span class="pill">Connexion perdue</span>')
page("etat-hors-ligne.html", "Aujourd'hui", "aujourdhui", HL, "Lundi 7 décembre · 18:47")

# ----------------------------------------------------------------------- Index
ECRANS = [("aujourdhui", "Aujourd'hui", "aujourdhui.html"), ("classes", "Classes, en grille", "classes.html"), ("classes-liste", "Classes, en liste", "classes-liste.html"),
          ("classe", "Dossier d'une classe", "classe.html"), ("eleve", "Fiche d'un élève", "eleve.html"), ("bibliotheque", "Bibliothèque", "bibliotheque.html"),
          ("messages", "Messages (raccourci depuis la classe)", "messages.html"), ("revenus", "Mes revenus", "revenus.html"), ("remplacement", "Alerte de remplacement", "remplacement.html"),
          ("etat-chargement", "État : chargement", "etat-chargement.html"), ("etat-aucune-classe", "État : aucune classe", "etat-aucune-classe.html"),
          ("etat-aucune-seance", "État : aucune séance aujourd'hui", "etat-aucune-seance.html"), ("etat-erreur", "État : erreur", "etat-erreur.html"), ("etat-hors-ligne", "État : hors ligne", "etat-hors-ligne.html")]
lignes = ""
for cle, nom, f in ECRANS:
    caps = " · ".join(f'<a href="../captures/{cle}-{w}.png">{w}</a>' for w in (412, 820, 1280, 1440))
    sombre = f' · <a href="{f}?theme=sombre">sombre</a>' + (f' (<a href="../captures/aujourdhui-412-sombre.png">412</a>, <a href="../captures/aujourdhui-1440-sombre.png">1440</a>)' if cle == "aujourdhui" else "")
    lignes += f'<tr><td><a class="b" style="color:var(--accent)" href="{f}">{nom}</a>{sombre}</td><td>{caps}</td></tr>'
INDEX = f"""<!doctype html><html lang="fr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Espace enseignant · maquettes D2</title>
<style>{CSS}body{{padding:32px 16px}}.w{{max-width:800px;margin:0 auto}}td{{padding:10px 12px;border-bottom:1px solid var(--hair);vertical-align:top}}td a{{color:var(--accent)}}</style></head><body><div class="w stack">
<h1>Espace enseignant : maquettes (lot D2, 03/12/2026)</h1>
<p class="muted">Maquettes HTML autonomes, à ouvrir dans un navigateur et à redimensionner : téléphone (412), tablette (820), ordinateur (1280, 1440). Rien n'est codé dans l'application. Données fictives. Lire d'abord <a class="more" href="../ARCHITECTURE.md">ARCHITECTURE.md</a>, puis <a class="more" href="../INVENTAIRE.md">INVENTAIRE.md</a> et <a class="more" href="../AUTOCRITIQUE.md">AUTOCRITIQUE.md</a>.</p>
<div class="tablewrap"><table class="tb"><thead><tr><th>Écran (ouvrir la maquette)</th><th>Captures</th></tr></thead><tbody>{lignes}</tbody></table></div>
<p class="small muted">Paramètres d'adresse : <b>?theme=sombre</b> (thème sombre), <b>?rail=plie</b> (barre latérale repliée, ordinateur). Le bouton en haut de la barre latérale la replie aussi.</p>
</div></body></html>"""
(ICI / "index.html").write_text(INDEX, encoding="utf-8")
print("ok", len(ECRANS), "écrans")
