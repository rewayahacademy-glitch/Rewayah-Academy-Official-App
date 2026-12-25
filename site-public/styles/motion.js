/*
 * Couche de mouvement du site public.
 *
 * Le defilement reste natif : rien n'intercepte la molette ni le toucher
 * (SITE_03, dossier maitre 17.5). Les scenes lisent seulement la position de la
 * page et posent des variables CSS ; la feuille de style decide du dessin.
 * Sans JavaScript, ou quand le systeme demande de reduire le mouvement, tout le
 * contenu est la, immobile. Le logo ne bouge jamais.
 */
(function () {
  'use strict';
  window.__mv = true;
  var racine = document.documentElement;
  racine.classList.add('js');
  // Les polices des citations arabes (466 Ko) ne se demandent qu'une fois la page chargee (voir site.css, « polices-citations »).
  var polices = function () { racine.classList.add('polices-citations'); };
  if (document.readyState === 'complete') polices(); else window.addEventListener('load', function () { setTimeout(polices, 0); });

  var reduit = window.matchMedia('(prefers-reduced-motion: reduce)');
  var large = window.matchMedia('(min-width: 840px)');
  // Au telephone, le navigateur fait suivre le decor au pouce lui-meme (animations liees au defilement) : aucun script a chaque
  // image. Un navigateur qui ne sait pas le faire garde le meme decor, immobile. Voir site.css, « Au telephone ».
  var natif = !!(window.CSS && CSS.supports && CSS.supports('animation-timeline: scroll()') && CSS.supports('animation-range: 0px 100px') && CSS.supports('height: 1dvh'));
  var borne = function (v) { return v < 0 ? 0 : v > 1 ? 1 : v; };
  var adoucie = function (t) { return 1 - Math.pow(1 - t, 3); };

  /* En-tete : un fond plein des que la page a quitte son haut. */
  var entete = document.querySelector('[data-entete]');
  var contenu = document.querySelector('.site-main');

  /* Entrees des sections : titre, puis texte, puis image, une seule fois. */
  function preparerEntrees() {
    document.querySelectorAll('[data-revele-enfants]').forEach(function (bloc) {
      Array.prototype.forEach.call(bloc.children, function (enfant, i) { enfant.style.setProperty('--rang', String(Math.min(i, 5))); });
    });
    var elements = document.querySelectorAll('[data-revele], [data-revele-enfants]');
    var rangs = new Map();
    elements.forEach(function (el) {
      if (!el.hasAttribute('data-revele')) return;
      var parent = el.parentElement;
      var rang = rangs.get(parent) || 0;
      el.style.setProperty('--rang', String(Math.min(rang, 5)));
      rangs.set(parent, rang + 1);
    });
    if (!('IntersectionObserver' in window) || reduit.matches) {
      elements.forEach(function (el) { el.classList.add('est-visible'); });
      return;
    }
    var vue = new IntersectionObserver(function (entrees) {
      entrees.forEach(function (entree) {
        if (entree.isIntersecting) {
          entree.target.classList.add('est-visible');
          vue.unobserve(entree.target);
        }
      });
    }, { rootMargin: '0px', threshold: 0 });
    elements.forEach(function (el) { vue.observe(el); });
  }

  /* Au telephone (sous 840 px), les memes blocs entrent un par un, sous les yeux (directeur, 24/12/2026 : « sur le telephone, il
     n'y a pas d'effet »). Jusque-la, un bloc s'animait des que son premier point touchait le bas de l'ecran, en 220 ms, sur
     16 px, pendant que la page en parcourait 139 : on en voyait le quart. Dans une liste empilee, tous partaient avec le premier.
     Et les deux scenes de l'ordinateur (la porte, les chapitres), coupees sous 840 px, n'avaient rien a leur place.
     Trois gestes, ceux du premier ecran : un titre se leve ligne par ligne, une image s'ouvre comme une porte, de bas en haut, le
     reste monte. Chacun une seule fois ; ensuite l'element redevient ordinaire. Ce qui est a l'ecran depuis un instant se montre
     de toute facon : jamais un vide au repos. [retour] : le telephone, tourne, revient debout ; ce qui est a l'ecran ou au-dessus a
     deja ete vu et ne bouge plus, la suite de la page garde ses entrees. */
  var CADRES = '.scene__cadre, .portrait__cadre';
  var SANS_ENTREE = '.porte .rassurance, .porte__phrase, .porte__halqa, .chapitre__image-mobile, .chapitre__texte, .simulator--page, .appel--sobre, .lecture__sommaire';
  var gestes = null;

  function preparerGestes(retour) {
    if (gestes || large.matches || reduit.matches || !('IntersectionObserver' in window)) return;
    var h = window.innerHeight;
    var liste = [], pris = new Set();
    var peint = function (el) { var cs = getComputedStyle(el); return cs.backgroundColor !== 'rgba(0, 0, 0, 0)' || cs.backgroundImage !== 'none'; };
    var choisir = function (el) {
      if (pris.has(el) || !el.getClientRects().length) return;   // deja vu, ou cache (la composition d'un ordinateur)
      if (retour && el.getBoundingClientRect().top < h) return;
      pris.add(el);
      var geste = 'monte', dedans = false;
      if (el.matches(CADRES)) geste = 'porte';
      else if ((el.tagName === 'H2' && !el.firstElementChild) || el.matches('.porte__phrase')) geste = 'lignes';
      else if (peint(el)) dedans = el.offsetHeight > h * 0.7;   // une carte entre d'un seul bloc ; plus haute que l'ecran, ce qu'elle porte entre aussi
      else if (el.querySelector('h2, [data-revele], [data-revele-enfants], ' + CADRES)) {
        Array.prototype.forEach.call(el.children, choisir);
        return;
      }
      liste.push({ el: el, geste: geste });
      if (dedans) Array.prototype.forEach.call(el.children, choisir);
      else el.querySelectorAll('*').forEach(function (e) { pris.add(e); });
    };
    document.querySelectorAll('.site-main [data-revele], .site-main [data-revele-enfants] > *').forEach(choisir);
    document.querySelectorAll(SANS_ENTREE).forEach(function (el) {
      // Ceux-la etaient deja peints : ce qui est a l'ecran, ou au-dessus, ne disparait pas pour rejouer son entree.
      if (el.getBoundingClientRect().top < h) return;
      choisir(el);
    });
    gestes = { liste: liste, vues: [] };
    liste.forEach(function (g) { g.el.setAttribute('data-geste', g.geste); });
    racine.classList.add('gestes');
    var titres = liste.filter(function (g) { return g.geste === 'lignes'; }).map(function (g) { return g.el; });
    var couper = function () {
      if (!gestes) return;
      var prets = titres.filter(function (t) { return t.hasAttribute('data-geste') && !t.hasAttribute('data-vu'); });
      prets.forEach(function (t) { t.__avant = t.innerHTML; });
      decouper(prets);
      prets.forEach(function (t) { t.setAttribute('data-coupe', ''); });
    };
    if (document.fonts && document.fonts.status !== 'loaded') document.fonts.ready.then(couper); else couper();

    var montrer = function (el, rang) {
      if (!el.hasAttribute('data-geste') || el.hasAttribute('data-vu')) return;
      el.style.setProperty('--rang', String(Math.min(rang, 3)));
      if (el.getAttribute('data-geste') === 'porte') {
        var r = el.getBoundingClientRect();
        el.style.setProperty('--ouvre', Math.min(100, Math.max(0, (window.innerHeight - r.top) / r.height * 100) + 24).toFixed(1) + '%');
        getComputedStyle(el).clipPath;   // la porte prend cette place avant de s'ouvrir
      }
      el.setAttribute('data-vu', '');
      oublier(el);
      setTimeout(function () { finirGeste(el); }, 800);
    };
    // Une porte fermee est decoupee jusqu'a rien : le navigateur la croit hors de l'ecran. C'est sa figure qu'on surveille.
    var repere = function (el) { return el.getAttribute('data-geste') === 'porte' || !el.hasAttribute('data-geste') && el.matches(CADRES) ? el.parentElement : el; };
    var portes = new Map();
    var oublier = function (el) { gestes.vues.forEach(function (v) { v.unobserve(repere(el)); }); };
    var observer = function (marge, suite) {
      var v = new IntersectionObserver(function (entrees) {
        var arrivees = [];
        entrees.forEach(function (e) {
          var el = portes.get(e.target) || e.target;
          if (e.isIntersecting) arrivees.push([e.boundingClientRect.top, el]);
          // Deja au-dessus de l'ecran (page rouverte plus bas, lien vers une section) : a sa place, sans mouvement.
          else if (e.boundingClientRect.bottom < 0) { oublier(el); finirGeste(el); }
        });
        arrivees.sort(function (a, b) { return a[0] - b[0]; }).forEach(function (a, i) { suite(a[1], i); });
      }, { rootMargin: marge });
      gestes.vues.push(v);
      return v;
    };
    // Une porte fermee cache son image au navigateur, qui ne la demandait qu'a l'ouverture : le cadre s'ouvrait vide. On la demande
    // un ecran et demi a l'avance, et la porte attend qu'elle soit prete, d'ou que vienne l'ordre de s'ouvrir : sur un reseau lent,
    // l'image arrive avec sa porte. Une image qui ne vient pas (coupure) ouvre la porte aussitot ; une qui traine, apres quatre
    // secondes : le reste de la page se lit pendant ce temps.
    var pretes = new WeakMap();
    var preparer = function (el) {
      if (!pretes.has(el)) pretes.set(el, Promise.all(Array.prototype.map.call(el.querySelectorAll('img'), function (img) {
        img.loading = 'eager';
        return img.decode ? img.decode().catch(function () {}) : null;
      })));
      return pretes.get(el);
    };
    var ouvrir = function (el, rang) {
      if (el.getAttribute('data-geste') !== 'porte') return montrer(el, rang);
      Promise.race([preparer(el), new Promise(function (r) { setTimeout(r, 4000); })]).then(function () { montrer(el, rang); });
    };
    // Un texte part quand son haut a passe le bas de l'ecran de 18 % ; une image, de 34 % : il faut en voir assez pour la voir s'ouvrir.
    var texte = observer('0px 0px -18% 0px', montrer), image = observer('0px 0px -34% 0px', ouvrir);
    var proche = observer('0px 0px 150% 0px', preparer);
    var repos = observer('0px', function (el) { setTimeout(function () { ouvrir(el, 0); }, 450); });
    liste.forEach(function (g) {
      var r = repere(g.el);
      if (g.geste === 'porte') { portes.set(r, g.el); image.observe(r); proche.observe(r); } else texte.observe(r);
      repos.observe(r);
    });
  }

  function finirGeste(el) {
    if (el.hasAttribute('data-coupe')) { el.innerHTML = el.__avant; el.removeAttribute('data-texte'); }
    ['data-geste', 'data-vu', 'data-coupe'].forEach(function (a) { el.removeAttribute(a); });
    el.style.removeProperty('--rang');
    el.style.removeProperty('--ouvre');
  }

  // L'ecran s'elargit (telephone tourne) : tout ce qui attendait se montre, et la page prend les entrees de l'ordinateur.
  function quitterGestes() {
    if (!gestes) return;
    gestes.vues.forEach(function (v) { v.disconnect(); });
    gestes.liste.forEach(function (g) { finirGeste(g.el); });
    document.querySelectorAll('[data-revele], [data-revele-enfants]').forEach(function (el) { el.classList.add('est-visible'); });
    racine.classList.remove('gestes');
    gestes = null;
  }

  /* Titres ligne a ligne : le texte reste le meme, on l'entoure seulement. Pour plusieurs titres : tous les mots s'ecrivent,
     puis toutes les hauteurs se lisent, puis toutes les lignes s'ecrivent ; la page ne se remet en forme qu'une fois. */
  function decouper(titres) {
    titres.map(function (titre) {
      if (titre.matches('.porte__phrase')) {   // ses deux lignes sont deja ecrites
        return { titre: titre, spans: Array.prototype.slice.call(titre.querySelectorAll('span')) };
      }
      var texte = titre.getAttribute('data-texte') || titre.textContent;
      titre.setAttribute('data-texte', texte);
      titre.textContent = '';
      var mots = texte.split(/[ \t\n\r]+/).filter(Boolean); // l'espace insecable reste dans le mot
      return { titre: titre, spans: mots.map(function (mot, i) {
        var s = document.createElement('span');
        s.textContent = mot + (i < mots.length - 1 ? ' ' : '');
        titre.appendChild(s);
        return s;
      }) };
    }).map(function (t) {
      var lignes = [];
      var haut = null;
      t.spans.forEach(function (s) {
        if (haut === null || Math.abs(s.offsetTop - haut) > 4) { lignes.push([]); haut = s.offsetTop; }
        lignes[lignes.length - 1].push(s.textContent);
      });
      return { titre: t.titre, lignes: lignes };
    }).forEach(function (t) {
      t.titre.textContent = '';
      t.lignes.forEach(function (ligne, i) {
        var l = document.createElement('span');
        l.className = 'ligne';
        var dedans = document.createElement('span');
        dedans.className = 'ligne__in';
        dedans.style.setProperty('--rang', String(i));
        dedans.textContent = ligne.join('');
        l.appendChild(dedans);
        t.titre.appendChild(l);
      });
    });
  }

  function preparerTitres() {
    if (reduit.matches) return;
    var titres = Array.prototype.map.call(document.querySelectorAll('[data-lignes]'), function (bloc) { return bloc.querySelector('h1'); }).filter(Boolean);
    /* Le titre ne se decoupe que si les polices arrivent tout de suite. Sinon il reste tel quel : un titre
       deja peint ne doit jamais disparaitre pour rejouer son entree (ni flash, ni decalage de mise en page). */
    var trop_tard = false;
    var faire = function () {
      if (trop_tard) return;
      decouper(titres);
      requestAnimationFrame(function () {
        requestAnimationFrame(function () { titres.forEach(function (t) { t.classList.add('est-dit'); }); });
      });
    };
    if (document.fonts && document.fonts.status !== 'loaded') {
      setTimeout(function () { trop_tard = document.fonts.status !== 'loaded'; }, 100);
      document.fonts.ready.then(faire);
    } else { faire(); }
    var attente = null;
    var derniereLargeur = window.innerWidth;
    window.addEventListener('resize', function () {
      if (window.innerWidth === derniereLargeur) return;
      derniereLargeur = window.innerWidth;
      clearTimeout(attente);
      attente = setTimeout(function () { decouper(titres); titres.forEach(function (t) { t.classList.add('est-dit'); }); }, 150);
    });
  }

  /* Les scenes liees au defilement : une seule boucle, lue a chaque image. */
  var porte = document.querySelector('[data-porte]');
  var chapitres = document.querySelector('.chapitres');
  var imagesChapitres = chapitres ? chapitres.querySelectorAll('[data-chapitre-image]') : [];
  var textesChapitres = chapitres ? chapitres.querySelectorAll('[data-chapitre]') : [];
  var parallaxes = document.querySelectorAll('[data-parallaxe]');
  var appels = document.querySelectorAll('.appel__lien');
  var demande = false;

  function scenePorte(h) {
    if (!porte || !large.matches) return;
    var r = porte.getBoundingClientRect();
    var course = r.height - h;
    if (course <= 0) return;
    var p = borne(-r.top / course);
    var z = borne(p / 0.62);
    /* La classe s'ouvre avant que l'arche ne soit tres agrandie. */
    var c = adoucie(borne((p - 0.42) / 0.42));
    porte.style.setProperty('--z', z.toFixed(4));
    porte.style.setProperty('--z2', (z * z).toFixed(4));
    porte.style.setProperty('--c', c.toFixed(4));
    var passee = porte.hasAttribute('data-passee');
    if (z > 0.28) porte.setAttribute('data-passee', ''); else porte.removeAttribute('data-passee');
    if (passee !== z > 0.28) deciderFilms();
    if (c > 0.3) porte.setAttribute('data-cercle', ''); else porte.removeAttribute('data-cercle');
    if (c > 0.98) porte.setAttribute('data-plein', ''); else porte.removeAttribute('data-plein');
  }

  // Au clavier, on revient sur un bouton du premier ecran, qui ne se voit plus : la page remonte le montrer.
  if (porte) porte.addEventListener('focusin', function (e) {
    if (large.matches && porte.hasAttribute('data-passee') && e.target.closest('.porte__texte')) window.scrollTo(0, 0);
  });

  var chapitreMontre = 0;
  function sceneChapitres(h) {
    if (!chapitres || !large.matches || !textesChapitres.length) return;
    // Les chapitres se collent sous l'en-tete, leur texte au milieu de l'arche epinglee, et le suivant monte par-dessus.
    // Pendant ses derniers 24 % d'ecran de montee : le texte en place s'efface (premiere moitie), l'arche change
    // d'image, puis le nouveau texte apparait sur les 30 derniers % de la course, presque a sa place. Jamais deux
    // textes lisibles a la fois, toujours a cote de leur image.
    var entete = parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--entete')) || 0;
    var course = h * 0.24;
    var restes = Array.prototype.map.call(textesChapitres, function (t, i) {
      return i === 0 ? 0 : Math.max(0, t.getBoundingClientRect().top - entete);
    });
    var entrees = restes.map(function (r, i) { return i === 0 ? 1 : 1 - borne(r / (course * 0.3)); });
    var courante = 0;
    restes.forEach(function (r, i) { if (i > 0 && r <= course * 0.4) courante = i; });
    imagesChapitres.forEach(function (img, j) {
      img.style.setProperty('--o', j === courante ? '1' : '0');
    });
    if (courante !== chapitreMontre) { chapitreMontre = courante; deciderFilms(); }
    Array.prototype.forEach.call(textesChapitres, function (t, i) {
      var bloc = t.querySelector('.chapitre__texte') || t;
      var sortie = i + 1 < restes.length ? borne((restes[i + 1] - course * 0.5) / (course * 0.5)) : 1;
      var visible = Math.min(entrees[i], sortie);
      bloc.style.setProperty('--sortie', visible.toFixed(3));
      bloc.toggleAttribute('data-efface', visible < 0.05);
    });
  }

  /* Lecture d'abord, ecriture ensuite : une seule mise en page par image, jamais de lecture apres une ecriture.
     Les elements hors ecran sont connus par un IntersectionObserver (marge d'un ecran) : on ne mesure que les visibles. */
  var visibles = new Set();
  var vueDefilement = 'IntersectionObserver' in window ? new IntersectionObserver(function (entrees) {
    entrees.forEach(function (e) { if (e.isIntersecting) visibles.add(e.target); else visibles.delete(e.target); });
  }, { rootMargin: '100% 0px 100% 0px' }) : null;
  [parallaxes, appels].forEach(function (liste) {
    liste.forEach(function (el) { if (vueDefilement) vueDefilement.observe(el); else visibles.add(el); });
  });
  function dansEcran(el) { return visibles.has(el); }

  function sceneParallaxes(h) {
    var ecritures = [];
    parallaxes.forEach(function (el) {
      if (!dansEcran(el)) return;
      var r = el.getBoundingClientRect();
      if (r.bottom < 0 || r.top > h) return;
      ecritures.push([el, '--par', ((r.top + r.height / 2 - h / 2) * 0.06).toFixed(1)]);
    });
    appels.forEach(function (el) {
      if (!dansEcran(el)) return;
      var r = el.getBoundingClientRect();
      ecritures.push([el, '--v', adoucie(borne((h - r.top) / (h * 0.6))).toFixed(3)]);
    });
    ecritures.forEach(function (w) {
      if (w[0]['__' + w[1]] === w[2]) return;
      w[0]['__' + w[1]] = w[2];
      w[0].style.setProperty(w[1], w[2]);
    });
  }

  /* L'en-tete s'efface en descendant et revient en remontant ; jamais menu ouvert, jamais mouvement reduit. */
  var dernierY = window.scrollY;
  function enteteSuit(y) {
    if (y > 8) entete.setAttribute('data-flotte', ''); else entete.removeAttribute('data-flotte');
    var menuOuvert = entete.querySelector('details[open]');
    /* Un seul logo visible a la fois : l'en-tete s'efface aussi quand le pied de page se decouvre, c'est-a-dire
       quand la fin du contenu remonte dans l'ecran (le pied peut etre colle au bas de l'ecran, sous le contenu). */
    var piedVisible = contenu && contenu.getBoundingClientRect().bottom < window.innerHeight - 40;
    if (!menuOuvert && (piedVisible || (!reduit.matches && y > 480 && y > dernierY + 4))) entete.setAttribute('data-cache', '');
    else if (!piedVisible && (y < dernierY - 4 || y <= 480 || menuOuvert || reduit.matches)) entete.removeAttribute('data-cache');
    dernierY = y;
  }

  /* Au telephone, l'en-tete suit le sens du pouce, sans rien lire a chaque image : il s'efface en descendant, revient des qu'on
     remonte. Les memes regles qu'enteteSuit : toujours la sur les 480 premiers px, jamais menu ouvert, efface devant le pied. */
  function preparerEnteteAuPouce() {
    if (!entete || !contenu || !('IntersectionObserver' in window)) return function () {};
    var haut = true, sommet = true, pied = false, descend = false, y0 = null, dernier = window.scrollY;
    var poser = function () {
      if (large.matches) return;
      entete.toggleAttribute('data-flotte', !sommet);
      entete.toggleAttribute('data-cache', !entete.querySelector('details[open]') && (pied || (descend && !haut && !reduit.matches)));
    };
    var repere = function (hauteur, suite) {
      var r = document.createElement('span');
      r.className = 'repere-haut';
      r.setAttribute('aria-hidden', 'true');
      r.style.height = hauteur + 'px';
      document.body.insertBefore(r, document.body.firstChild);
      new IntersectionObserver(function (e) { suite(e[e.length - 1].isIntersecting); poser(); }).observe(r);
    };
    repere(8, function (vu) { sommet = vu; });
    repere(480, function (vu) { haut = vu; });
    var bas = document.querySelector('.site-footer');
    if (bas) new IntersectionObserver(function (e) { pied = e[e.length - 1].isIntersecting; poser(); }, { rootMargin: '0px 0px -40px 0px' }).observe(bas);
    var sens = function (d) { if (Math.abs(d) < 12) return false; descend = d > 0; poser(); return true; };
    window.addEventListener('touchstart', function (e) { y0 = e.touches[0].clientY; }, { passive: true });
    window.addEventListener('touchmove', function (e) { var y = e.touches[0].clientY; if (y0 !== null && sens(y0 - y)) y0 = y; }, { passive: true });
    window.addEventListener('wheel', function (e) { sens(e.deltaY); }, { passive: true });
    window.addEventListener('scrollend', function () { var y = window.scrollY; sens(y - dernier); dernier = y; }, { passive: true });
    return poser;
  }

  function image() {
    demande = false;
    var h = window.innerHeight;
    if (entete) enteteSuit(window.scrollY);
    sceneVoyage(h);
    if (reduit.matches) return;
    scenePorte(h);
    sceneChapitres(h);
    sceneParallaxes(h);
  }

  function auDefilement() {
    if (!demande) { demande = true; requestAnimationFrame(image); }
  }

  /* Sommaire des pages longues : la section lue est marquee. */
  function preparerSommaire() {
    var liens = document.querySelectorAll('.lecture__sommaire a');
    if (!liens.length || !('IntersectionObserver' in window)) return;
    var parCible = {};
    liens.forEach(function (a) { parCible[a.getAttribute('href').slice(1)] = a; });
    var vue = new IntersectionObserver(function (entrees) {
      entrees.forEach(function (entree) {
        if (!entree.isIntersecting) return;
        liens.forEach(function (a) { a.removeAttribute('aria-current'); });
        var a = parCible[entree.target.id];
        if (a) a.setAttribute('aria-current', 'true');
      });
    }, { rootMargin: '-30% 0px -60% 0px' });
    document.querySelectorAll('.lecture__section').forEach(function (s) { vue.observe(s); });
  }

  /* Une seule question ouverte a la fois, meme ou l'attribut name n'est pas encore pris en charge. */
  function preparerTuiles() {
    document.querySelectorAll('details.tuile[name]').forEach(function (d) {
      d.addEventListener('toggle', function () {
        if (!d.open) return;
        document.querySelectorAll('details.tuile[name="' + d.getAttribute('name') + '"]').forEach(function (autre) {
          if (autre !== d) autre.open = false;
        });
      });
    });
  }

  /* Halo : une lumiere douce suit la souris, avec un leger retard. Ambiance violette, souris seulement. */
  function preparerHalo() {
    var halo = document.querySelector('.halo');
    if (!halo || reduit.matches || !window.matchMedia('(hover: hover) and (pointer: fine)').matches) return;
    var cx = window.innerWidth * 0.72, cy = window.innerHeight * 0.28, tx = cx, ty = cy, actif = false;
    function pas() {
      cx += (tx - cx) * 0.12;
      cy += (ty - cy) * 0.12;
      halo.style.setProperty('--hx', cx.toFixed(1) + 'px');
      halo.style.setProperty('--hy', cy.toFixed(1) + 'px');
      if (Math.abs(tx - cx) > 0.5 || Math.abs(ty - cy) > 0.5) requestAnimationFrame(pas); else actif = false;
    }
    window.addEventListener('pointermove', function (e) {
      tx = e.clientX; ty = e.clientY;
      if (!actif) { actif = true; requestAnimationFrame(pas); }
    }, { passive: true });
  }

  /* Schema « la classe se forme » : les eleves (des points) rejoignent leur place autour de l'enseignant ; la classe
     ouvre au nombre d'inscrits requis. Joue une fois quand le schema entre a l'ecran, puis a la demande. Les chiffres
     viennent du build (tarifs) ; sans JavaScript ou en mouvement reduit, la classe complete reste affichee. */
  function preparerSchemas() {
    document.querySelectorAll('[data-schema="classe"]').forEach(function (bloc) {
      var NS = 'http://www.w3.org/2000/svg';
      var ouverture = +bloc.dataset.ouverture, tailles = { enfants: +bloc.dataset.enfants, adultes: +bloc.dataset.adultes };
      var places = bloc.querySelector('.schema-classe__places'), eleves = bloc.querySelector('.schema-classe__eleves');
      var anneau = bloc.querySelector('.schema-classe__anneau'), etat = bloc.querySelector('.schema-classe__etat');
      var etapes = bloc.querySelectorAll('.schema-classe__etapes li');
      var boutons = bloc.querySelectorAll('[data-public]');
      var departs = [[40, 60], [560, 50], [580, 400], [30, 410], [300, 20], [20, 230], [580, 230]];
      var publicChoisi = 'enfants', minuteurs = [];
      function point(i, n) { var a = -Math.PI / 2 + i * 2 * Math.PI / n; return [300 + 150 * Math.cos(a), 220 + 150 * Math.sin(a)]; }
      function etape(k) { etapes.forEach(function (li, i) { li.classList.toggle('est-active', i === k); }); }
      function plus(ms, f) { minuteurs.push(setTimeout(f, ms)); }
      function ouvrir(oui) { anneau.setAttribute('stroke-dasharray', oui ? '0' : '10 14'); anneau.style.opacity = oui ? '1' : '.6'; }
      function nom(k) { return k + ' ' + (publicChoisi === 'enfants' ? 'enfants' : 'adultes'); }
      function dessiner(final) {
        minuteurs.forEach(clearTimeout); minuteurs = [];
        places.replaceChildren(); eleves.replaceChildren();
        var n = tailles[publicChoisi];
        for (var i = 0; i < n; i++) {
          var p = point(i, n), c = document.createElementNS(NS, 'circle');
          c.setAttribute('cx', p[0]); c.setAttribute('cy', p[1]); c.setAttribute('r', 22);
          c.setAttribute('fill', 'none'); c.setAttribute('stroke', '#BA98FB'); c.setAttribute('stroke-width', 2); c.setAttribute('stroke-dasharray', '4 6');
          places.appendChild(c);
        }
        for (var j = 0; j < n; j++) {
          (function (j) {
            var p = point(j, n), d = departs[j], c = document.createElementNS(NS, 'circle');
            c.setAttribute('r', 16); c.setAttribute('fill', '#FFFFFF');
            c.style.transition = final ? 'none' : 'transform .9s cubic-bezier(.2, 0, 0, 1)';
            c.style.transform = 'translate(' + (final ? p[0] : d[0]) + 'px,' + (final ? p[1] : d[1]) + 'px)';
            eleves.appendChild(c);
            if (!final) plus(1200 + j * 1000, function () { c.style.transform = 'translate(' + p[0] + 'px,' + p[1] + 'px)'; });
          })(j);
        }
        if (final) { ouvrir(true); etape(3); etat.textContent = 'Classe complète : ' + nom(n); return; }
        ouvrir(false); etape(0); etat.textContent = 'En attente sur l’horaire choisi';
        plus(900, function () { etape(1); etat.textContent = 'Les demandes se regroupent'; });
        for (var k = 1; k <= n; k++) {
          (function (k) {
            plus(1200 + k * 1000, function () {
              if (k < ouverture) etat.textContent = k + (k > 1 ? ' inscrits' : ' inscrit');
              else if (k === ouverture) { ouvrir(true); etape(2); etat.textContent = k + ' inscrits : la direction crée la classe'; }
              else if (k < n) etat.textContent = k + ' inscrits';
              else { etape(3); etat.textContent = 'Classe complète : ' + nom(n); }
            });
          })(k);
        }
      }
      function jouer() { dessiner(reduit.matches); }
      boutons.forEach(function (b) {
        b.addEventListener('click', function () {
          publicChoisi = b.dataset.public;
          boutons.forEach(function (x) { x.setAttribute('aria-pressed', String(x === b)); });
          jouer();
        });
      });
      bloc.querySelector('[data-rejouer]').addEventListener('click', jouer);
      dessiner(true);
      if (reduit.matches || !('IntersectionObserver' in window)) return;
      var vu = new IntersectionObserver(function (entrees) {
        if (!entrees[0].isIntersecting) return;
        vu.disconnect();
        dessiner(false);
      }, { threshold: 0.5 });
      vu.observe(bloc);
    });
  }

  /* Cours : au survol d'une arche, ses lettres arabes s'ecrivent de nouveau (styles/site.css). Changer le nom de
     l'animation la relance : on alterne entre deux noms au dessin identique. */
  function preparerArches() {
    if (reduit.matches || !window.matchMedia('(hover: hover)').matches) return;
    document.querySelectorAll('.parcours__etape').forEach(function (arche) {
      if (!arche.querySelector('.parcours__lettre, .parcours__mot')) return;
      var tour = 0;
      arche.addEventListener('pointerenter', function () {
        if (!arche.parentElement.classList.contains('est-visible')) return;
        tour += 1;
        arche.classList.toggle('rejoue-a', tour % 2 === 1);
        arche.classList.toggle('rejoue-b', tour % 2 === 0);
      });
    });
  }

  /* Le chemin de lumiere (teinte jour ; directeur, 04/11/2026). Le dessin et ses raisons sont dans styles/site.css (« Le
     chemin de lumiere ») ; ici, on mesure la page (au chargement et quand elle change de taille), puis, a chaque image, on
     ne lit que la position de defilement. */
  var voyage = null;
  var LECTURE = 0.58; // la ligne de lecture, ou se tient la pointe du fil : 58 % de la hauteur de l'ecran
  var hexa = function (t) { var m = /^#([0-9a-f]{6})$/i.exec(t || ''); if (!m) return null; var n = parseInt(m[1], 16); return [n >> 16, (n >> 8) & 255, n & 255]; };
  var lisse = function (t) { return t * t * (3 - 2 * t); };
  var lin = function (x) { x /= 255; return x <= 0.04045 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4); };
  var lum = function (c) { return 0.2126 * lin(c[0]) + 0.7152 * lin(c[1]) + 0.0722 * lin(c[2]); };
  var ecart = function (a, b) { var x = lum(a), y = lum(b); return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05); };
  var rvb = function (s) { var m = /rgba?\(([^)]+)\)/.exec(s || ''); if (!m) return null; var v = m[1].split(/[\s,/]+/).filter(Boolean).map(Number); return v.length > 3 && v[3] < 1 ? null : v.slice(0, 3); };
  // Fonds du parcours sous un titre sans fond propre : les teintes des sections, et la lavande ourlee de lilas de la lumiere.
  var FONDS = [[255, 255, 255], [247, 245, 254], [241, 239, 244], [238, 230, 250], [233, 222, 251]];

  function preparerVoyage() {
    if (racine.getAttribute('data-teinte') !== 'jour' || !contenu) return;
    var NS = 'http://www.w3.org/2000/svg';
    var couche = document.createElement('div');
    couche.className = 'voyage';
    couche.setAttribute('aria-hidden', 'true');
    couche.innerHTML = '<span class="voyage__lumiere voyage__lumiere--1"></span><span class="voyage__lumiere voyage__lumiere--2"></span>' +
      '<span class="voyage__lumiere voyage__lumiere--3"></span><span class="voyage__lumiere voyage__lumiere--4"></span>' +
      '<span class="voyage__eclat"></span><span class="voyage__grain"></span>';
    document.body.insertBefore(couche, document.body.firstChild);
    var fil = document.createElementNS(NS, 'svg');
    fil.setAttribute('class', 'chemin-fil');
    fil.setAttribute('aria-hidden', 'true');
    fil.setAttribute('focusable', 'false');
    var trace = document.createElementNS(NS, 'path');
    trace.setAttribute('class', 'chemin-fil__trace');
    var bout = document.createElementNS(NS, 'circle');
    bout.setAttribute('class', 'chemin-fil__bout');
    fil.appendChild(trace);
    fil.appendChild(bout);
    // Trois boites autour du fil : a l'ordinateur elles n'existent pas (display: contents) ; au telephone, une fenetre fixe
    // decouvre le fil jusqu'a la ligne de lecture, et le navigateur le fait glisser dessous.
    var fenetre = document.createElement('div'), glisse = document.createElement('div'), pointe = document.createElement('span');
    fenetre.className = 'fil';
    glisse.className = 'fil__defile';
    pointe.className = 'fil__pointe';
    [fenetre, pointe].forEach(function (e) { e.setAttribute('aria-hidden', 'true'); contenu.parentNode.insertBefore(e, contenu); });
    fenetre.appendChild(glisse);
    glisse.appendChild(fil);
    var panneau = contenu.querySelector(':scope > .panneau');
    if (panneau) {
      var lueur = document.createElement('span');
      lueur.className = 'panneau__lueur';
      lueur.setAttribute('aria-hidden', 'true');
      panneau.insertBefore(lueur, panneau.firstChild);
    }
    voyage = {
      couche: couche, fil: fil, trace: trace, bout: bout, eclat: couche.querySelector('.voyage__eclat'),
      lumieres: Array.prototype.map.call(couche.querySelectorAll('.voyage__lumiere'), function (el, i) {
        return { el: el, vitesse: [0.06, 0.14, 0.22, 0.32][i], depart: [-0.3, 0.18, 0.62, 0.92][i], h: 0 };
      }),
      arches: Array.prototype.slice.call(contenu.querySelectorAll(':scope > :is(.panneau, .appel--porte, .appel--centre)')),
      blocs: [], points: [], longueur: 0, attenues: [], debut: 0, fin: 0, y0: 0, l: 0, couleur: '', mesure: false,
      passages: [], style: null, teintes: null, tour: 0, largeur: racine.clientWidth
    };
    racine.classList.add('voyage-actif');
    // Allègement (H8, 17/12/2026) : la mesure complète du fil (zones occupées, échantillonnage du tracé, titres qui
    // s'atténuent) bloquait le fil principal avant le premier écran, puis se refaisait au « load ». Au chargement du
    // script, on ne mesure plus que les sections (teinte du fond, lumières) ; la mesure complète se fait une fois la
    // page chargée, puis à chaque changement de taille, comme avant. Le fil n'est visible qu'après un défilement.
    mesurerVoyage(true);
    var attente = null;
    var remesurer = function () {
      clearTimeout(attente);
      attente = setTimeout(function () {
        if (document.readyState !== 'complete') return; // l'évènement « load » rappelle remesurer
        if (!large.matches) { voyageAuPouce(); return; }
        racine.classList.remove('voyage-natif', 'fil-pret');
        mesurerVoyage();
        auDefilement();
      }, 120);
    };
    voyage.refaire = remesurer;
    if ('ResizeObserver' in window) new ResizeObserver(remesurer).observe(contenu);
    // Au telephone, la barre d'adresse qui se cache ou revient est annoncee comme un changement de taille : la page, elle, n'a
    // pas change. La remesurer la bloquait jusqu'a 440 ms en plein defilement (mesure du 24/12/2026).
    window.addEventListener('resize', function () {
      if (!large.matches && racine.clientWidth === voyage.largeur) return;
      voyage.largeur = racine.clientWidth;
      remesurer();
    }, { passive: true });
    if (document.fonts && document.fonts.ready) document.fonts.ready.then(remesurer);
    window.addEventListener('load', remesurer);
  }

  /* Au telephone : la teinte change quand une section arrive, et tout le reste est ecrit une fois pour toutes dans des
     animations que le navigateur attache au defilement (site.css, « Au telephone »). */
  function voyageAuPouce() {
    var v = voyage, tour = ++v.tour;
    var plusTard = window.requestIdleCallback ? function (f) { requestIdleCallback(f, { timeout: 1500 }); } : function (f) { setTimeout(f, 30); };
    teinterAuPouce();
    if (!natif || reduit.matches) racine.classList.remove('voyage-natif');
    // La page se mesure par morceaux de 6 ms, quand elle est au repos : jamais un blocage.
    var zones = lireZones();
    var morceau = function () {
      if (tour !== v.tour || large.matches) return;
      var fin = performance.now() + 6;
      while (performance.now() < fin) if (zones.lire(12)) { plusTard(tracer); return; }
      plusTard(morceau);
    };
    var tracer = function () {
      if (tour !== v.tour || large.matches) return;
      mesurerVoyage(false, zones.fusion());
      if (natif && !reduit.matches) { ecrireAnimations(); racine.classList.add('voyage-natif'); }
      racine.classList.add('fil-pret');
    };
    plusTard(morceau);
  }

  // La teinte de la section qui a passe 70 % de la hauteur de l'ecran ; le fondu est une transition de la feuille.
  function teinterAuPouce() {
    var v = voyage;
    if (v.teintes) v.teintes.disconnect();
    if (!('IntersectionObserver' in window)) return;
    var passees = v.blocs.map(function () { return false; });
    v.teintes = new IntersectionObserver(function (entrees) {
      if (large.matches) return;
      entrees.forEach(function (e) {
        var k = v.blocs.findIndex(function (b) { return b.el === e.target; });
        passees[k] = e.isIntersecting || e.boundingClientRect.bottom < 0;
      });
      var b = v.blocs[Math.max(0, passees.lastIndexOf(true))];
      v.couleur = 'rgb(' + b.c.join(' ') + ')';
      v.couche.style.setProperty('--voyage', v.couleur);
    }, { rootMargin: '0px 0px -30% 0px' });
    v.blocs.forEach(function (b) { v.teintes.observe(b.el); });
  }

  /* Les animations du decor, ecrites d'apres la mesure. Une image cle par evenement du fil (un depart, une traversee, sa fin), sur
     une regle de 100 000 px : 1 % vaut 1 000 px de page. La traversee du fil est une courbe dont la forme, ecrite en vitesse,
     est exactement cubic-bezier(.5, 0, .5, 1) : la pointe reste sur le trait. */
  var REGLE = 100000;
  function ecrireAnimations() {
    var v = voyage, W = racine.clientWidth, h = window.innerHeight;
    var pc = function (px) { return (Math.min(REGLE, Math.max(0, px)) / REGLE * 100).toFixed(4) + '%'; };
    var courbe = 'animation-timing-function:cubic-bezier(.5,0,.5,1)';
    var x0 = v.passages.length ? v.passages[0].x : v.xFin;
    var pointe = [[0, x0, 0, 0], [v.debut, x0, 0, 0], [v.debut + 24, x0, 0, 1]];
    var lumiere = [[0, x0, 0], [v.debut, x0, 0], [v.debut + 200, x0, 1]];
    var css = '@keyframes fil-pointe{';
    var ligneP = function (y, x, dy, o, fin) { return pc(y) + '{transform:translate(' + x.toFixed(1) + 'px,' + dy.toFixed(0) + 'px);opacity:' + o + (fin ? ';' + fin : '') + '}'; };
    var large_ = function (x) { return W / 2 + (x - W / 2) * 0.45; };
    var ligneL = function (y, x, o, fin) { return pc(y) + '{transform:translateX(' + x.toFixed(1) + 'px);opacity:' + o + (fin ? ';' + fin : '') + '}'; };
    css += pointe.map(function (p) { return ligneP(p[0], p[1], p[2], p[3]); }).join('');
    v.passages.forEach(function (p) { css += ligneP(p.a, p.x, 0, 1, courbe) + ligneP(p.b, p.nx, 0, 1); });
    css += ligneP(v.fin, v.xFin, 0, 1) + ligneP(REGLE, v.xFin, v.fin - REGLE, 1) + '}@keyframes fil-lumiere{';
    css += lumiere.map(function (p) { return ligneL(p[0], large_(p[1]), p[2]); }).join('');
    v.passages.forEach(function (p) { if (p.a > v.debut + 200) css += ligneL(p.a, large_(p.x), 1, courbe) + ligneL(p.b, large_(p.nx), 1); });
    css += ligneL(v.fin, large_(v.xFin), 1) + ligneL(v.fin + h * 0.3, W / 2, 1) + ligneL(REGLE, W / 2, 1) + '}';
    // Les quatre lumieres : elles montent a leur vitesse, sortent par le haut, reviennent par le bas.
    v.lumieres.forEach(function (l, i) {
      var periode = h + l.h + h * 0.4, y = ((l.depart * h + l.h) % periode + periode) % periode - l.h, sortie = (y + l.h) / periode * 100;
      css += '@keyframes lumiere-' + (i + 1) + '{0%,100%{transform:translateY(' + y.toFixed(0) + 'px)}' + sortie.toFixed(3) + '%{transform:translateY(' + (-l.h) + 'px)}' +
        (sortie + 0.001).toFixed(3) + '%{transform:translateY(' + (h * 1.4).toFixed(0) + 'px)}}' +
        '.voyage-natif .voyage__lumiere--' + (i + 1) + '{animation-name:lumiere-' + (i + 1) + ';animation-iteration-count:' + (REGLE * l.vitesse / periode).toFixed(4) + '}';
    });
    if (!v.style) { v.style = document.createElement('style'); document.head.appendChild(v.style); }
    if (v.style.textContent !== css) v.style.textContent = css;
  }

  /* Les zones occupees de la page, sur toute sa largeur : un texte, une image, un champ, une surface peinte. Un element colle
     (sticky) occupe toute la hauteur ou il peut glisser. */
  function lireZones() {
    var zones = [], sy = window.scrollY;
    var collants = new Map();
    var colle = function (el) {
      if (collants.has(el)) return collants.get(el);
      var r = null;
      if (el !== contenu && el.parentElement) r = getComputedStyle(el).position === 'sticky' ? el : colle(el.parentElement);
      collants.set(el, r);
      return r;
    };
    // Au telephone, un bloc qui attend son tour est dessine plus bas que sa place : on compte sa place.
    var decales = new Map();
    var decale = function (el) {
      var g = gestes && el.closest('[data-geste="monte"]:not([data-vu])');
      if (!g) return 0;
      if (!decales.has(g)) { var t = getComputedStyle(g).transform.split(','); decales.set(g, t.length === 6 ? parseFloat(t[5]) : 0); }
      return decales.get(g);
    };
    // Une bande qui coupe ce qui deborde (overflow) borne ce qu'elle contient : la lueur du panneau ne deborde pas.
    var bornes = new Map();
    Array.prototype.forEach.call(contenu.children, function (bloc) {
      var o = getComputedStyle(bloc).overflowY;
      if (o !== 'visible') { var rb = bloc.getBoundingClientRect(); bornes.set(bloc, [rb.top + sy, rb.bottom + sy]); }
    });
    var tous = contenu.querySelectorAll('*'), rang = 0;
    var lireUn = function (el) {
      if (el.closest('svg') && el.tagName.toLowerCase() !== 'svg') return;
      var r = el.classList.contains('ligne__in') ? el.parentElement.getBoundingClientRect() : el.getBoundingClientRect();
      if (r.width < 2 || r.height < 2) return; // ni vide, ni texte reserve aux lecteurs d'ecran (1 px)
      var cs = getComputedStyle(el);
      if (cs.visibility === 'hidden') return;
      var nom = el.tagName.toLowerCase();
      var visuel = /^(img|svg|video|canvas|picture|input|select|textarea|button|iframe)$/.test(nom) ||
        cs.backgroundColor !== 'rgba(0, 0, 0, 0)' || cs.backgroundImage !== 'none' || cs.boxShadow !== 'none' ||
        parseFloat(cs.borderTopWidth) > 0 || parseFloat(cs.borderBottomWidth) > 0;
      if (!visuel) {
        for (var n = el.firstChild; n; n = n.nextSibling) { if (n.nodeType === 3 && n.textContent.trim()) { visuel = true; break; } }
      }
      if (!visuel) return;
      var plusBas = decale(el), haut = r.top - plusBas, bas = r.bottom - plusBas;
      var c = colle(el);
      if (c) { haut = Math.min(haut, c.getBoundingClientRect().top); bas = Math.max(bas, c.parentElement.getBoundingClientRect().bottom); }
      var bloc = el;
      while (bloc.parentElement && bloc.parentElement !== contenu) bloc = bloc.parentElement;
      var lim = bornes.get(bloc);
      if (lim) { haut = Math.max(haut, lim[0] - sy); bas = Math.min(bas, lim[1] - sy); if (bas <= haut) return; }
      // 24 px au-dessus : un texte qui n'est pas encore entre est 24 px plus bas que sa place (il monte en entrant).
      zones.push([haut + sy - 24, bas + sy + 8]);
    };
    return {
      // Lit au plus n elements ; vrai quand tout est lu. La page a pu defiler entre deux morceaux : sa position se relit.
      lire: function (n) {
        sy = window.scrollY;
        for (; n > 0 && rang < tous.length; n--) lireUn(tous[rang++]);
        return rang >= tous.length;
      },
      fusion: function () {
        zones.sort(function (a, b) { return a[0] - b[0]; });
        var fusion = [];
        zones.forEach(function (z) {
          var der = fusion[fusion.length - 1];
          if (der && z[0] <= der[1]) der[1] = Math.max(der[1], z[1]); else fusion.push([z[0], z[1]]);
        });
        return fusion;
      }
    };
  }
  function zonesOccupees() { var z = lireZones(); z.lire(Infinity); return z.fusion(); }

  // Pas d'échantillonnage du tracé (px) : 16 au lieu de 6 ; le point suit le tracé par interpolation, l'écart à la courbe
  // reste sous 0,3 px sur les courbes du fil, et la mesure appelle 2,7 fois moins getPointAtLength.
  var PAS_ECHANTILLON = 16;

  function mesurerVoyage(rapide, zones) {
    var v = voyage, pouce = !large.matches;
    var sy = window.scrollY, vh = window.innerHeight, W = racine.clientWidth;
    var y0 = contenu.getBoundingClientRect().top + sy;
    v.y0 = y0;
    v.fil.style.top = y0 + 'px';
    v.blocs = Array.prototype.filter.call(contenu.children, function (e) { return e.getClientRects().length; }).map(function (e) {
      var r = e.getBoundingClientRect();
      return { el: e, haut: r.top + sy, bas: r.bottom + sy, c: hexa(getComputedStyle(e).getPropertyValue('--teinte-voyage').trim()) || [247, 245, 254] };
    });
    v.lumieres.forEach(function (l) { l.h = l.el.offsetHeight; });
    if (!v.blocs.length) return;
    if (rapide) { v.mesure = true; return; }
    // Le fil : la moitie de la marge, de chaque cote du contenu.
    var largeur = parseFloat(getComputedStyle(racine).getPropertyValue('--contenu')) || 1200;
    var marge = parseFloat(getComputedStyle(racine).getPropertyValue('--marge')) || 16;
    var bord = Math.max(marge, (W - largeur) / 2) / 2;
    var gauche = bord, droite = W - bord;
    // Au telephone, la marge ne fait que 16 px : au milieu, le fil touchait presque les lettres. Il suit le bord de l'ecran.
    if (W < 600) { gauche = 4; droite = W - 4; }
    var premier = v.blocs[0], dernier = v.blocs[v.blocs.length - 1];
    var debut = premier.bas - 40;
    var finBloc = dernier.bas - 160;
    var petit = W < 600;
    var vide = petit ? 56 : 64, pas = vh * 0.35;
    var libres = [];
    var occupees = zones || zonesOccupees();
    var y = debut;
    occupees.forEach(function (z) { if (z[0] > y) libres.push([y, z[0]]); y = Math.max(y, z[1]); });
    if (y < finBloc) libres.push([y, finBloc]);
    // L'appel de fin : le fil vient se poser au milieu, dans le vide juste au-dessus de la derniere bande d'appel ; sans ce
    // vide, il entre dans l'arche de l'appel par sa marge (l'arche le recouvre), ou s'arrete dans sa marge.
    var appel = /\bappel\b/.test(dernier.el.className) ? dernier : null;
    var arche = appel && v.arches.indexOf(appel.el) >= 0;
    var arrivee = null;
    if (appel) {
      for (var a = libres.length - 1; a >= 0; a--) {
        var g = libres[a];
        if (g[1] <= appel.haut + 240 && g[1] >= appel.haut - vh * 0.5 && g[1] - g[0] >= vide && g[0] > debut + vh * 0.5) { arrivee = g; break; }
      }
    }
    if (arche && !arrivee) finBloc = Math.min(finBloc, appel.haut + 80);
    var x = gauche, d = 'M ' + x.toFixed(1) + ' ' + (debut - y0).toFixed(1), dernierPassage = debut;
    v.passages = [];
    libres.forEach(function (g) {
      if (arrivee && g[0] >= arrivee[0]) return;
      var h = g[1] - g[0];
      if (h < vide || g[0] - dernierPassage < pas || g[1] > finBloc) return;
      var course = Math.min(h - 24, 240);
      var ya = g[0] + (h - course) / 2, yb = ya + course, nx = x === gauche ? droite : gauche;
      d += ' L ' + x.toFixed(1) + ' ' + (ya - y0).toFixed(1) +
        ' C ' + x.toFixed(1) + ' ' + ((ya + yb) / 2 - y0).toFixed(1) + ', ' + nx.toFixed(1) + ' ' + ((ya + yb) / 2 - y0).toFixed(1) + ', ' + nx.toFixed(1) + ' ' + (yb - y0).toFixed(1);
      v.passages.push({ a: ya, b: yb, x: x, nx: nx });
      x = nx;
      dernierPassage = yb;
    });
    var finY;
    if (arrivee) {
      var hA = arrivee[1] - arrivee[0], ca = Math.min(hA - 24, 240), ya2 = arrivee[0] + (hA - ca) / 2;
      finY = ya2 + ca;
      d += ' L ' + x.toFixed(1) + ' ' + (ya2 - y0).toFixed(1) +
        ' C ' + x.toFixed(1) + ' ' + ((ya2 + finY) / 2 - y0).toFixed(1) + ', ' + (W / 2).toFixed(1) + ' ' + ((ya2 + finY) / 2 - y0).toFixed(1) + ', ' + (W / 2).toFixed(1) + ' ' + (finY - y0).toFixed(1);
      v.passages.push({ a: ya2, b: finY, x: x, nx: W / 2 });
      x = W / 2;
    } else {
      finY = Math.max(finBloc, dernierPassage + 40);
      d += ' L ' + x.toFixed(1) + ' ' + (finY - y0).toFixed(1);
    }
    v.trace.setAttribute('d', d);
    v.xFin = x;
    var H = Math.max(contenu.offsetHeight, finY - y0 + 20);
    v.fil.setAttribute('viewBox', '0 0 ' + W + ' ' + H);
    v.fil.setAttribute('width', W);
    v.fil.setAttribute('height', H);
    v.fil.style.height = H + 'px';
    v.points = [];
    if (pouce) {   // une fenetre fixe le decouvre : rien a mesurer le long du trace
      v.trace.style.removeProperty('stroke-dasharray');
      v.trace.style.removeProperty('stroke-dashoffset');
      v.bout.setAttribute('r', '0');
    } else {
      v.longueur = v.trace.getTotalLength();
      v.trace.style.strokeDasharray = v.longueur + ' ' + (v.longueur + 2);
      // Le fil, echantillonne : sa hauteur ne fait que croitre le long du trace, on y cherche la pointe par dichotomie.
      for (var l = 0; l <= v.longueur; l += PAS_ECHANTILLON) { var p = v.trace.getPointAtLength(l); v.points.push([l, p.x, p.y + y0]); }
      var pf = v.trace.getPointAtLength(v.longueur);
      v.points.push([v.longueur, pf.x, pf.y + y0]);
    }
    v.debut = debut;
    v.fin = finY;
    v.l = -1;
    // Ce qui s'attenue loin de la pointe : les titres de section et les illustrations, hors de l'en-tete de page et des cartes.
    v.attenues.forEach(function (a) { a.el.removeAttribute('data-attenue'); a.el.style.removeProperty('--eclat'); });
    v.attenues = [];
    if (pouce && !natif) { v.mesure = true; return; }
    contenu.querySelectorAll('h2').forEach(function (el) {
      if (premier.el.contains(el) || el.closest('a, .article-carte, .avis-carte, .fiche, .individuel, summary, figure figure')) return;
      if (el.tagName.toLowerCase() === 'figure' && el.parentElement.closest('figure, .bande-image')) return;
      // Une illustration ne s'attenue que si elle ne porte aucun texte (legende, citation) : le texte ne s'attenue jamais.
      if (el.tagName.toLowerCase() !== 'h2' && el.textContent.trim()) return;
      var r = el.getBoundingClientRect();
      if (r.height < 1) return;
      var plancher = 0.55;
      if (el.tagName.toLowerCase() === 'h2') {
        var cs = getComputedStyle(el), couleur = rvb(cs.color);
        if (!couleur) return;
        var fonds = null;
        for (var n = el; n && n !== contenu.parentElement; n = n.parentElement) { var f = rvb(getComputedStyle(n).backgroundColor); if (f) { fonds = [f]; break; } }
        // Un titre loin de la lumiere s'attenue a peine, « mais lisible » (directeur, 04/11/2026) : il garde un contraste de
        // 7 pour 1 au moins et les quatre cinquiemes de son encre. A 3 pour 1, il semblait desactive (directeur, 23/12/2026 :
        // « il y a certains textes, c'est difficile de les lire »).
        var seuil = 7;
        plancher = 0.8;
        (fonds || FONDS).forEach(function (fond) {
          var o = plancher;
          while (o < 1 && ecart(couleur.map(function (c, i) { return c * o + fond[i] * (1 - o); }), fond) < seuil) o += 0.02;
          plancher = Math.min(1, Math.max(plancher, o));
        });
      }
      var c = el.closest('[data-chapitre-image], .chapitres__fenetre, .section__titre, .faq-ouverte__tete');
      el.setAttribute('data-attenue', '');
      el.style.setProperty('--eclat-min', plancher.toFixed(2));
      v.attenues.push({ el: el, haut: r.top + sy, bas: r.bottom + sy, plancher: plancher, vivant: !!c, o: -1 });
    });
    v.mesure = true;
  }

  function sceneVoyage(h) {
    var v = voyage;
    if (!v || !v.mesure || !v.blocs.length) return;
    var sy = window.scrollY, bas = sy + h;
    // 1. La teinte : d'une section a la suivante, pendant que la jonction monte du bas de l'ecran jusqu'a 40 % de sa hauteur
    //    (au plus la hauteur de la section qui arrive : deux passages ne se chevauchent jamais).
    var c = v.blocs[0].c.slice();
    for (var k = 1; k < v.blocs.length; k++) {
      var b = v.blocs[k], w = Math.min(h * 0.6, Math.max(1, b.bas - b.haut));
      var t = borne((bas - b.haut) / w);
      if (t <= 0) break;
      t = lisse(t);
      c = c.map(function (x, i) { return x + (b.c[i] - x) * t; });
    }
    var couleur = 'rgb(' + c.map(Math.round).join(' ') + ')';
    if (couleur !== v.couleur) { v.couche.style.setProperty('--voyage', couleur); v.couleur = couleur; }
    if (reduit.matches) {
      if (v.l !== v.longueur) {
        v.l = v.longueur;
        v.trace.style.strokeDashoffset = '0';
        v.bout.setAttribute('r', '0');
        v.eclat.style.setProperty('--eclat-fil', '0');
        v.arches.forEach(function (a) { a.__courbe = '0px'; a.style.setProperty('--courbe', '0px'); });
        v.attenues.forEach(function (a) { a.el.style.removeProperty('--eclat'); a.o = -1; });
      }
      return;
    }
    // Les lumieres a quatre profondeurs : plus elles sont loin, plus elles vont lentement ; elles reviennent par le bas.
    v.lumieres.forEach(function (l) {
      var periode = h + l.h + h * 0.4;
      var y = ((l.depart * h + l.h - sy * l.vitesse) % periode + periode) % periode - l.h;
      l.el.style.transform = 'translate3d(0,' + y.toFixed(1) + 'px,0)';
    });
    // 4. (avant le fil : elles ne dependent pas de la mesure complete) Les arches : la grande courbe quand la section entre par le bas, a plat quand son haut atteint le tiers de l'ecran.
    var posArches = v.arches.map(function (el) { return el.getBoundingClientRect().top; });
    var courbe = Math.min(260, window.innerWidth * 0.18);
    v.arches.forEach(function (el, k) {
      var top = posArches[k];
      var val = Math.round(courbe * borne((top - h * 0.33) / (h * 0.67)) / 8) * 8 + 'px';   // pas de 8 px : l'arche est un grand aplat repeint a chaque pas
      if (el.__courbe !== val) { el.__courbe = val; el.style.setProperty('--courbe', val); }
    });
    // 2. Le fil se dessine jusqu'a la ligne de lecture (une fois la mesure complete faite).
    if (!v.points.length) return;
    var cible = sy + h * LECTURE, pts = v.points, lo = 0, hi = pts.length - 1;
    if (cible <= pts[0][2]) hi = 0;
    else if (cible >= pts[hi][2]) lo = hi;
    else { while (hi - lo > 1) { var mi = (lo + hi) >> 1; if (pts[mi][2] < cible) lo = mi; else hi = mi; } }
    var a0 = pts[lo], a1 = pts[hi], u = a1[2] > a0[2] ? (cible - a0[2]) / (a1[2] - a0[2]) : 1;
    u = borne(u);
    var L = a0[0] + (a1[0] - a0[0]) * u, px = a0[1] + (a1[1] - a0[1]) * u, py = a0[2] + (a1[2] - a0[2]) * u;
    if (Math.abs(L - v.l) > 0.5) {
      v.l = L;
      v.trace.style.strokeDashoffset = (v.longueur - L).toFixed(1);
      v.bout.setAttribute('cx', px.toFixed(1));
      v.bout.setAttribute('cy', (py - v.y0).toFixed(1));
      v.bout.setAttribute('r', L > 1 ? '4' : '0');
    }
    // 3. Sa lumiere, sous le contenu, toujours sur la ligne de lecture (meme apres la fin du fil : l'appel de fin reste eclaire) ;
    //    elle s'allume quand le fil part. Elle se tient entre le milieu de la page et la pointe : elle eclaire ce qu'on lit, et
    //    glisse d'un cote a l'autre avec le fil ; le fil fini, elle revient au milieu.
    var allume = borne((cible - v.debut) / 200);
    v.eclat.style.setProperty('--eclat-fil', allume.toFixed(3));
    var finie = borne((cible - v.fin) / (h * 0.3));
    var lx = window.innerWidth / 2 + (px - window.innerWidth / 2) * 0.45 * (1 - finie);
    v.eclat.style.transform = 'translate3d(' + lx.toFixed(1) + 'px,' + (h * LECTURE).toFixed(1) + 'px,0)';
    // Ce qui est loin de la lumiere s'attenue : pleinement eclaire a moins de 10 % d'ecran, au plus bas a 50 %.
    var r0 = h * 0.1, r1 = h * 0.5;
    var posVivants = v.attenues.map(function (a) { return a.vivant ? a.el.getBoundingClientRect() : null; });
    v.attenues.forEach(function (a, k) {
      var haut = a.haut, fin = a.bas;
      if (posVivants[k]) { haut = posVivants[k].top + sy; fin = posVivants[k].bottom + sy; }
      if (fin < sy - h || haut > bas + h) return;
      var dist = Math.max(0, haut - cible, cible - fin);
      var o = a.plancher + (1 - a.plancher) * (1 - lisse(borne((dist - r0) / (r1 - r0))));
      o = Math.round(o * 20) / 20;   // par pas de 5 % : l'oeil ne voit pas la difference, le navigateur repeint dix fois moins
      if (o !== a.o) { a.o = o; a.el.style.setProperty('--eclat', o.toFixed(2)); }
    });
  }

  /* Choix de la langue : le menu (details) se referme au clic ailleurs et a Echap ; sans script il reste un menu qui s'ouvre
     et se ferme (les liens sont de vrais liens). */
  function preparerLangue() {
    var menu = document.querySelector('[data-langue]');
    if (!menu) return;
    document.addEventListener('click', function (e) { if (menu.open && !menu.contains(e.target)) menu.open = false; });
    menu.addEventListener('keydown', function (e) { if (e.key === 'Escape' && menu.open) { menu.open = false; menu.querySelector('summary').focus(); } });
  }

  /* Les films (directeur, 24/12/2026 : « ces ecrans pourraient etre animes, montrer quelque chose, quelques actions »). L'image reste ;
     un film tourne dans la vraie application, dont la premiere image est la meme, se pose dessus pendant qu'on la regarde.
     Rien ne se demande avant : la page est chargee, et l'ecran est aux deux tiers visible depuis un instant. Il s'arrete des qu'on
     passe. L'image suffit si les animations sont reduites, si l'appareil refuse, sur un reseau 2G, ou si la personne economise ses
     donnees ; mais Safari et Firefox ne disent pas cette derniere chose aux sites, et la 3G n'arrete rien.
     Plusieurs ecrans dans une image jouent a tour de role (data-tour), un seul geste a la fois ; ceux d'un meme tour montrent le
     meme geste, le profil touche et le travail qui change, et partent ensemble. */
  var scenes = [];
  var deciderFilms = function () {};
  function preparerFilms() {
    var places = document.querySelectorAll('[data-film]');
    var reseau = navigator.connection || {};
    if (!places.length || scenes.length || reduit.matches || reseau.saveData || /2g/.test(reseau.effectiveType || '') || !('IntersectionObserver' in window)) return;
    var arretes = false;
    try { arretes = sessionStorage.getItem('films') === 'non'; } catch (e) { /* navigation privee */ }

    var duTour = function (s) { return s.films.filter(function (f) { return f.tour === s.tour; }); };
    var creer = function (s, f) {
      var v = f.video = document.createElement('video');
      v.className = 'ecran__film';
      v.muted = true;   // la propriete, et l'attribut : un iPhone lit l'un, les autres lisent l'autre
      v.setAttribute('muted', '');
      v.setAttribute('playsinline', '');
      v.setAttribute('aria-hidden', 'true');   // l'image dessous garde sa description
      v.disablePictureInPicture = v.disableRemotePlayback = true;
      v.tabIndex = -1;
      v.loop = s.films.length === 1 && !s.chapitre;
      (/Apple/.test(navigator.vendor) ? ['mp4', 'webm'] : ['webm', 'mp4']).forEach(function (type) {
        var source = document.createElement('source');
        source.src = f.place.getAttribute('data-film') + '.' + type + '?v=' + f.place.getAttribute('data-version');   // un film refait change d'adresse
        source.type = 'video/' + type;
        v.appendChild(source);
      });
      // Il ne se montre qu'une fois sa premiere image peinte : jamais un cadre noir ni un saut.
      var peint = function () { v.setAttribute('data-peint', ''); if (s.bouton) s.bouton.hidden = false; };
      v.addEventListener('playing', function () {
        if (v.requestVideoFrameCallback) v.requestVideoFrameCallback(peint); else requestAnimationFrame(peint);
        // Le dernier arrive donne le depart : les autres montraient encore l'image fixe, les remettre a l'heure ne se voit pas.
        f.parti = true;
        var ensemble = duTour(s);
        if (ensemble.length > 1 && ensemble.every(function (x) { return x.parti; })) ensemble.forEach(function (x) { x.video.currentTime = v.currentTime; });
      }, { once: true });
      v.addEventListener('ended', function () { f.fini = true; if (duTour(s).every(function (x) { return x.fini; })) suivant(s); });
      v.lastChild.addEventListener('error', function () { retirer(s); });
      f.place.appendChild(v);
    };
    var jouer = function (s) {
      duTour(s).forEach(function (f) {
        if (f.fini) return;
        if (!f.video) creer(s, f);
        // Refuse (economie d'energie d'un iPhone) : l'image reste, sans bouton.
        var essai = f.video.play();
        if (essai) essai.catch(function (e) { if (e.name === 'NotAllowedError' || e.name === 'NotSupportedError') retirer(s); });
      });
    };
    var remettre = function (s, tour) {
      s.tour = tour;
      s.films.forEach(function (f) { f.fini = false; if (f.video) f.video.currentTime = 0; });
    };
    var suivant = function (s) {
      remettre(s, (s.tour + 1) % s.tours);
      if (s.chapitre && !s.tour) s.vue = true;   // dans l'arche epinglee, chaque ecran joue une fois par chapitre
      else if (s.joue) jouer(s);
    };
    var poserBouton = function (s) {
      if (s.chapitre || s.bouton) return;   // dans l'arche epinglee, rien ne dure : rien a arreter
      var b = s.bouton = document.createElement('button');
      b.type = 'button';
      b.className = 'ecran__pause';
      b.hidden = !arretes;   // il vient avec le film ; arrete, il est la pour le relancer
      b.addEventListener('click', function () {
        arretes = !arretes;   // un geste arrete tous les films du site, jusqu'a ce qu'on les relance
        try { sessionStorage.setItem('films', arretes ? 'non' : 'oui'); } catch (e) { /* navigation privee */ }
        deciderFilms();
      });
      s.films[s.films.length - 1].place.after(b);
    };
    var retirer = function (s) {
      s.refuse = true;
      s.films.forEach(function (f) { if (f.video) f.video.remove(); f.video = null; });
      if (s.bouton) s.bouton.remove();
      s.bouton = null;
    };
    deciderFilms = function () {
      scenes.forEach(function (s) {
        // Dans l'arche epinglee, le chapitre montre ; sur la porte, tant qu'on ne l'a pas passee (la classe la couvre ensuite).
        var montre = !document.hidden && !s.refuse && s.films.every(function (f) { return f.vu; })
          && (!s.chapitre || imagesChapitres[chapitreMontre] === s.chapitre) && !(s.porte && large.matches && porte.hasAttribute('data-passee'));
        if (montre) poserBouton(s);
        if (s.bouton) {
          s.bouton.setAttribute('aria-label', s.films[0].place.getAttribute(arretes ? 'data-relancer' : 'data-arreter'));
          s.bouton.toggleAttribute('data-arrete', arretes);
        }
        if (!montre && s.chapitre && (s.vue || s.joue)) { s.vue = false; remettre(s, 0); }   // rouvert, un chapitre se rejoue du debut
        if (montre && !arretes) {
          if (s.joue || s.vue) return;
          s.joue = true;
          jouer(s);
        } else if (s.joue) { s.joue = false; s.films.forEach(function (f) { if (f.video) f.video.pause(); }); }
      });
    };
    var vue = new IntersectionObserver(function (entrees) {
      entrees.forEach(function (e) {
        var f = e.target.film;
        clearTimeout(f.attente);
        if (e.intersectionRatio >= 0.6) f.attente = setTimeout(function () { f.vu = true; deciderFilms(); }, 300);
        else if (e.intersectionRatio < 0.3) { f.vu = false; deciderFilms(); }
      });
    }, { threshold: [0, 0.3, 0.6] });
    places.forEach(function (place) {
      var cadre = place.parentNode;
      var s = scenes.find(function (x) { return x.cadre === cadre; });
      if (!s) scenes.push(s = { cadre: cadre, films: [], tour: 0, tours: 1, chapitre: place.closest('[data-chapitre-image]'), porte: porte && place.closest('.porte__scene') });
      var f = place.film = { place: place, tour: +place.getAttribute('data-tour') || 0 };
      s.films.push(f);
      s.tours = Math.max(s.tours, f.tour + 1);
      vue.observe(place);
    });
    document.addEventListener('visibilitychange', deciderFilms);
    quitterFilms = function () { vue.disconnect(); document.removeEventListener('visibilitychange', deciderFilms); scenes.forEach(retirer); scenes = []; deciderFilms = quitterFilms = function () {}; };
  }
  var quitterFilms = function () {};

  /* La page n'est ecoutee pendant qu'elle defile qu'a l'ordinateur, pour ses deux grandes scenes. Au telephone, ecouter suffisait
     a faire attendre chaque image du defilement : 93 images sautees et 249 en retard sur 1 137, contre 0 et 11 sans ecoute
     (accueil, processeur ralenti quatre fois, 24/12/2026). */
  var ecoute = false;
  function ecouter() {
    if (large.matches !== ecoute) {
      ecoute = large.matches;
      if (ecoute) window.addEventListener('scroll', auDefilement, { passive: true });
      else window.removeEventListener('scroll', auDefilement);
    }
    if (ecoute) auDefilement(); else poserEntete();
  }

  var poserEntete = function () {};
  try {
    preparerGestes();
    preparerEntrees();
    preparerLangue();
    preparerVoyage();
    preparerArches();
    preparerHalo();
    preparerTitres();
    preparerSommaire();
    preparerTuiles();
    preparerSchemas();
    poserEntete = preparerEnteteAuPouce();
    if (document.readyState === 'complete') preparerFilms(); else window.addEventListener('load', preparerFilms);
    window.addEventListener('resize', function () { if (ecoute) auDefilement(); }, { passive: true });
    reduit.addEventListener('change', function () { if (reduit.matches) { quitterGestes(); quitterFilms(); } else { preparerGestes(true); preparerFilms(); } if (voyage) voyage.refaire(); ecouter(); });
    large.addEventListener('change', function () { if (large.matches) quitterGestes(); else preparerGestes(true); if (voyage) voyage.refaire(); ecouter(); });
    if (large.matches) image();
    ecouter();
  } catch (e) {
    // Quoi qu'il arrive au script, aucun texte ne reste cache.
    racine.classList.remove('js', 'gestes');
    throw e;
  }
})();
