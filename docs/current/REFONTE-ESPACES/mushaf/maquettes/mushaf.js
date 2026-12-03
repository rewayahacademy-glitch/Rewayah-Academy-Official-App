/* Maquettes D4 MUSHAF : composition d'une page du Mushaf de Medine dans le navigateur.
 *
 * Meme principe que lib/features/tc_mushaf/page_madina_15.dart : chaque mot est mesure seul,
 * la ligne est justifiee par l'espace entre les mots. Deux reglages :
 *   regle: 'actuelle'  ce que fait l'application aujourd'hui (preuve du defaut) ;
 *   regle: 'proposee'  page 2 centree, mise a l'echelle horizontale de 0,97 a 1,04,
 *                      ligne centree quand l'ecart depasserait 1,5 corps (DIAGNOSTIC-ENCODAGE.md).
 * Aucune dependance, aucun reseau. La police est celle du depot (assets/fonts).
 */
(function () {
  'use strict';
  const D = window.DONNEES_MUSHAF;
  const POLICE = '"UthmanicHafs"';
  const ECART_MIN = 0.22, ROSACE = 0.9;
  const CHIFFRES = '٠١٢٣٤٥٦٧٨٩';
  const ar = (n) => String(n).replace(/\d/g, (c) => CHIFFRES[+c]);
  window.chiffresArabes = ar;

  let ctx = null;
  const memo = new Map();
  function largeur(mot) {
    if (!ctx) {
      ctx = document.createElement('canvas').getContext('2d');
      ctx.font = '100px ' + POLICE;
      ctx.direction = 'rtl';
    }
    if (!memo.has(mot)) memo.set(mot, ctx.measureText(mot).width / 100);
    return memo.get(mot);
  }

  function analyser(numero) {
    const brut = D.pages[String(numero)];
    if (!brut) return null;
    const parts = brut.split('\n');
    const tete = parts[0].split(';');
    const page = {
      numero, juz: +tete[0], hizb: +tete[1], rub: +tete[2],
      quarts: tete[3] ? tete[3].split(',').map(Number) : [], lignes: [],
    };
    for (let i = 1; i < parts.length; i++) {
      const l = parts[i];
      if (l[0] === 'H') page.lignes.push({ type: 'H', sourate: +l.slice(2) });
      else if (l[0] === 'B') page.lignes.push({ type: 'B', sourate: +l.slice(2) });
      else {
        const sep = l.indexOf(';', 2);
        const flags = +l.slice(2, sep);
        const segs = l.slice(sep + 1).split('¦').map((s) => {
          const a = s.indexOf(':'), b = s.indexOf(':', a + 1), c = s.indexOf(':', b + 1);
          const f = +s.slice(b + 1, c);
          return { sourate: +s.slice(0, a), ayah: +s.slice(a + 1, b), texte: s.slice(c + 1), fin: (f & 2) !== 0 };
        });
        page.lignes.push({ type: 'T', flags, segs });
      }
    }
    const prem = page.lignes.find((l) => l.sourate || l.segs);
    page.sourate = prem.sourate || prem.segs[0].sourate;
    return page;
  }
  window.analyserPageMushaf = analyser;

  function mesurer(page, regle) {
    const prop = regle !== 'actuelle';
    const sMin = prop ? 0.97 : 1, sMax = prop ? 1.04 : 1, cible = 0.40;
    const lignes = page.lignes.filter((l) => l.type === 'T');
    for (const l of lignes) {
      l.els = [];
      for (const s of l.segs) {
        for (const mot of s.texte.split(' ')) if (mot) l.els.push({ mot, w: largeur(mot), v: s.sourate + ':' + s.ayah });
        if (s.fin) l.els.push({ ros: s.ayah, w: ROSACE, v: s.sourate + ':' + s.ayah });
      }
      l.somme = l.els.reduce((a, e) => a + e.w, 0);
      l.nat = l.somme + (l.els.length - 1) * ECART_MIN;
      l.forcee = (l.flags & 1) !== 0 || (prop && page.numero <= 2);
    }
    const just = lignes.filter((l) => !l.forcee && !(l.flags & 2));
    const base = just.length ? just : lignes;
    let ref = Math.max(...base.map((l) => l.somme * sMin + (l.els.length - 1) * ECART_MIN));
    // Une ligne centree garde un ecart de 0,3 corps : elle ne doit jamais depasser le cadre.
    for (const l of lignes) if (l.forcee) ref = Math.max(ref, (l.somme + (l.els.length - 1) * 0.3) * 1.04);
    for (const l of lignes) {
      l.centree = l.forcee || ((l.flags & 2) && l.nat < ref * 0.88) || l.els.length < 2;
      l.s = 1;
      if (!l.centree) {
        const n = l.els.length - 1;
        l.s = Math.min(sMax, Math.max(sMin, (ref - n * cible) / l.somme));
        l.ecart = (ref - l.s * l.somme) / n;
        if (prop && l.ecart > 1.5) { l.centree = true; l.s = 1; }
      }
    }
    return ref;
  }

  const SIGNE = /[ۖ-ۜ۞۩]/;

  /* Compose la page `numero` dans `hote` (qui donne la place : largeur et hauteur).
   * opts : regle, marges ('large' | 'serree'), surlignes (Set 'sourate:verset'), encre ('normale' | 'renforcee'),
   *        cote ('droite' | 'gauche' : la marge exterieure qui porte les bornes). */
  function composer(hote, numero, opts) {
    opts = opts || {};
    const page = analyser(numero);
    hote.innerHTML = '';
    if (!page) { hote.textContent = 'Page ' + numero + ' absente des maquettes'; return null; }
    const ref = mesurer(page, opts.regle);
    const W = hote.clientWidth, H = hote.clientHeight;
    const serree = opts.marges === 'serree';
    // Cotes en corps (em) : marge de papier, bandes de tete et de pied.
    const mx = serree ? 0.62 : 2.0, my = serree ? 0.35 : 0.6, tete = 1.5, pied = 1.55, hl = 1.95;
    const nb = 15;
    const wEm = ref + 2 * mx, hEm = nb * hl + tete + pied + 2 * my;
    let em = opts.em || Math.min(W / wEm, H ? H / hEm : Infinity);
    // L'interligne s'etire (30 % au plus, ou sans limite avec pleineHauteur) pour occuper la hauteur.
    let hlFin = hl;
    if (H) {
      const libre = H / em - (tete + pied + 2 * my);
      hlFin = Math.min(opts.pleineHauteur ? 99 : hl * 1.3, Math.max(hl, libre / nb));
    }
    const el = document.createElement('div');
    el.className = 'mp' + (serree ? ' mp-serree' : '') + (opts.encre === 'renforcee' ? ' mp-encre-forte' : '') +
      (opts.regle === 'actuelle' ? ' mp-actuelle' : '') + (opts.ancien ? ' mp-ancien' : '');
    el.style.fontSize = em + 'px';
    el.style.width = wEm + 'em';
    el.style.setProperty('--mx', mx + 'em');
    el.style.setProperty('--my', my + 'em');
    el.style.setProperty('--hl', hlFin + 'em');
    el.dataset.page = numero;
    const cote = opts.cote || (numero % 2 ? 'droite' : 'gauche');
    const orn = () => '<s class="orn-c"></s><s class="orn-p"></s><s class="orn-c"></s>';

    const hizbQ = page.quarts.length ? page.quarts[0] : null;
    const nomQuart = (q) => ['الحزب', 'ربع الحزب', 'نصف الحزب', 'ثلاثة أرباع الحزب'][(q - 1) % 4] + ' ' + ar(Math.floor((q - 1) / 4) + 1);
    const t = document.createElement('div');
    t.className = 'mp-tete';
    t.innerHTML = '<span>سُورَةُ ' + D.noms[page.sourate - 1] + '</span>' +
      '<span class="mp-tete-centre">' + (hizbQ && (serree || opts.ancien) ? nomQuart(hizbQ) : '') + '</span>' +
      '<span>الجزء ' + ar(page.juz) + '</span>';
    el.appendChild(t);

    const corps = document.createElement('div');
    corps.className = 'mp-corps';
    corps.style.width = ref + 'em';
    const lignesPage = page.numero <= 2 ? page.lignes : page.lignes;
    let rangSigne = -1, rangSajda = -1;
    lignesPage.forEach((l, i) => {
      const d = document.createElement('div');
      d.className = 'mp-l';
      if (l.type === 'H') {
        d.classList.add('mp-sourate');
        d.innerHTML = '<span class="mp-cartouche"><s class="orn-p"></s><i></i><b>سُورَةُ ' + D.noms[l.sourate - 1] + '</b><i></i><s class="orn-p"></s></span>';
      } else if (l.type === 'B') {
        d.classList.add('mp-basmala');
        d.textContent = D.basmala;
      } else {
        if (l.centree) d.classList.add('mp-centree');
        for (const e of l.els) {
          const s = document.createElement('span');
          if (e.ros != null) {
            s.className = 'mp-ros';
            s.innerHTML = '<b>' + ar(e.ros) + '</b>';
          } else {
            s.className = 'mp-m';
            if (l.s !== 1) { s.style.width = e.w * l.s + 'em'; s.innerHTML = '<span style="transform:scaleX(' + l.s + ')"></span>'; }
            const cible = l.s !== 1 ? s.firstChild : s;
            if (SIGNE.test(e.mot)) {
              if (e.mot.indexOf('۞') >= 0) rangSigne = i;
              if (e.mot.indexOf('۩') >= 0) rangSajda = i;
              cible.innerHTML = e.mot.replace(/[ۖ-ۜ۞۩]+/g, '<span class="mp-signe">$&</span>');
            } else cible.textContent = e.mot;
          }
          s.dataset.v = e.v;
          if (opts.surlignes && opts.surlignes.has(e.v)) s.classList.add('mp-sur');
          d.appendChild(s);
        }
      }
      corps.appendChild(d);
    });
    if (page.numero <= 2) corps.classList.add('mp-ouverture');
    corps.style.setProperty('--hll', (page.numero <= 2 ? Math.min(hlFin * 15 / lignesPage.length, hlFin * 1.5) : hlFin) + 'em');
    corps.style.height = 'calc(15 * var(--hl))';
    el.appendChild(corps);

    const p = document.createElement('div');
    p.className = 'mp-pied';
    p.innerHTML = '<span class="mp-num">' + ar(numero) + '</span>';
    el.appendChild(p);
    // L'ornement de la marque de l'application, au milieu du cadre en haut et en bas (CadreMushaf).
    for (const pos of ['haut', 'bas']) {
      const o = document.createElement('div');
      o.className = 'mp-orn mp-orn-' + pos;
      o.innerHTML = orn();
      el.appendChild(o);
    }

    // Les bornes dans la marge exterieure, a la hauteur de la ligne qui porte le signe.
    const bornes = [];
    if (hizbQ != null && rangSigne < 0) {
      // Un quart qui s'ouvre avec une sourate n'a pas de signe dans le texte : la borne se pose
      // sur la premiere ligne de texte apres le cadre de sourate (ou la premiere ligne de la page).
      const h = lignesPage.findIndex((l) => l.type === 'H');
      rangSigne = h >= 0 ? lignesPage.findIndex((l, i) => i > h && l.type === 'T') : 0;
    }
    if (hizbQ != null && rangSigne >= 0) {
      const q = (hizbQ - 1) % 4, h = Math.floor((hizbQ - 1) / 4) + 1;
      const debutJuz = q === 0 && h % 2 === 1;
      // Le signe reste dans la ligne ; l'indication ecrite va dans la marge exterieure, hors du cadre.
      bornes.push({ rang: rangSigne, classe: debutJuz ? 'mp-borne-juz' : '',
        html: debutJuz ? 'الجزء <em>' + ar(page.juz) + '</em>' : nomQuart(hizbQ).replace(/ (\S+)$/, ' <em>$1</em>') });
    }
    if (rangSajda >= 0) bornes.push({ rang: rangSajda, classe: 'mp-borne-sajda', html: 'سجدة' });
    // Les pages 1 et 2 (ouverture) n'ont pas de borne dans la marge : leur bande de tete dit le juz.
    // Au telephone la marge est trop etroite : le signe reste dans la ligne et le nom du quart est dans la tete.
    for (const b of (page.numero <= 2 || serree ? [] : bornes)) {
      const m = document.createElement('div');
      m.className = 'mp-borne mp-borne-' + cote + ' ' + b.classe;
      m.innerHTML = '<span>' + b.html + '</span>';
      m.style.top = 'calc(var(--my) + ' + tete + 'em + ' + (b.rang + 0.5) + ' * var(--hl))';
      el.appendChild(m);
    }
    hote.appendChild(el);
    return { page, em, ref };
  }
  window.composerPageMushaf = composer;

  /* Le texte continu de la page (lecture agrandie) : un paragraphe par sourate, les rosaces dans le fil. */
  function texteContinu(hote, numero, opts) {
    opts = opts || {};
    const page = analyser(numero);
    hote.innerHTML = '';
    if (!page) return null;
    let par = null;
    const nouveau = () => { par = document.createElement('p'); par.className = 'la-par'; hote.appendChild(par); };
    for (const l of page.lignes) {
      if (l.type === 'H') {
        const h = document.createElement('div');
        h.className = 'la-sourate';
        h.innerHTML = '<span class="mp-cartouche"><s class="orn-p"></s><i></i><b>سُورَةُ ' + D.noms[l.sourate - 1] + '</b><i></i><s class="orn-p"></s></span>';
        hote.appendChild(h); par = null;
      } else if (l.type === 'B') {
        const b = document.createElement('div'); b.className = 'la-basmala'; b.textContent = D.basmala; hote.appendChild(b); par = null;
      } else {
        if (!par) nouveau();
        for (const s of l.segs) {
          const v = s.sourate + ':' + s.ayah;
          let sp = par.querySelector('[data-v="' + v + '"]');
          if (!sp) { sp = document.createElement('span'); sp.className = 'la-v'; sp.dataset.v = v; par.appendChild(sp); par.appendChild(document.createTextNode(' ')); }
          sp.insertAdjacentHTML('beforeend', (sp.textContent ? ' ' : '') + s.texte.replace(/[ۖ-ۜ۞۩]+/g, '<span class="mp-signe">$&</span>'));
          if (s.fin) sp.insertAdjacentHTML('beforeend', ' <span class="mp-ros"><b>' + ar(s.ayah) + '</b></span>');
          if (opts.surlignes && opts.surlignes.has(v)) sp.classList.add('la-sur');
        }
      }
    }
    return page;
  }
  window.texteContinuMushaf = texteContinu;

  window.policeMushafPrete = function () {
    return Promise.all([
      document.fonts.load('100px ' + POLICE, 'بِسۡمِ ٱللَّهِ ۞ ۖ'),
      document.fonts.load('16px "DM Sans"', 'Aa'),
      document.fonts.load('16px "Plus Jakarta Sans"', 'Aa'),
      document.fonts.load('600 16px "Plus Jakarta Sans"', 'Aa'),
    ]).then(() => document.fonts.ready);
  };
})();
