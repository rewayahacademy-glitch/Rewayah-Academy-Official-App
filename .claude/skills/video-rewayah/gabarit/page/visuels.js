'use strict';
// Les visuels du gabarit : des décors dessinés en code, en aplats, dans la palette. Aucune photo,
// aucune image générée. Chaque visuel reçoit sa zone (1080 de large, de y 300 au sol : o.SOL - 300 de haut), ses réglages
// (les `quand_*` sont déjà en secondes absolues), le plan et les outils ; il rend sa fonction de mise à jour.
// Un visuel déclare ce que Praxis peut montrer ou regarder : o.cible('nom', element). Il BOUGE toujours : il
// compose des figurants de decors.js (window.DECORS) ou anime ses propres formes d'après T.
// Ajouter un visuel : une fonction de plus ici, une ligne de plus dans le tableau du SKILL.md.
window.VISUELS = {
  // Une ville ancienne au bord d'un fleuve, vivante : palmiers qui se balancent, oiseaux, nuages, barques, reflets,
  // marché, passants, chameau, lanternes, fumée. { etiquette, sous_etiquette, nom, nom_ar, quand_etiquette, quand_sous,
  // quand_nom, vie: false (retire les figurants), figurants: [...] (remplace ceux du premier plan) }
  ville(z, v, plan, o) {
    const D = window.DECORS, H = o.SOL - 300, R = H - 150, P = '#4E2983', A = '#6538E4', L = '#DCCAFD';
    const dome = (x, w, h, c, B) => { const b = B - h + w * 0.55; return `<path d="M${x} ${B} V${b} C${x - w * 0.08} ${b - w * 0.42} ${x + w * 0.3} ${b - w * 0.55} ${x + w / 2} ${B - h} C${x + w * 0.7} ${b - w * 0.55} ${x + w * 1.08} ${b - w * 0.42} ${x + w} ${b} V${B} Z" fill="${c}"/><rect x="${x + w / 2 - 3}" y="${B - h - 34}" width="6" height="40" fill="${c}"/>`; };
    const tour = (x, w, h, c, B) => `<rect x="${x}" y="${B - h + w}" width="${w}" height="${h - w}" fill="${c}"/><rect x="${x - 10}" y="${B - h + w * 1.9}" width="${w + 20}" height="14" fill="${c}"/><path d="M${x} ${B - h + w} C${x} ${B - h + w * 0.3} ${x + w / 2} ${B - h + w * 0.2} ${x + w / 2} ${B - h} C${x + w / 2} ${B - h + w * 0.2} ${x + w} ${B - h + w * 0.3} ${x + w} ${B - h + w} Z" fill="${c}"/>`;
    const mur = (x, w, h, c, n, B, creux) => { let s = `<rect x="${x}" y="${B - h}" width="${w}" height="${h}" fill="${c}"/>`; const pw = w / n; for (let i = 0; i < n; i++) { const ax = x + i * pw + pw * 0.22, aw = pw * 0.56, ah = h * 0.62; s += `<path d="M${ax} ${B} V${B - ah + aw / 2} A${aw / 2} ${aw / 2} 0 0 1 ${ax + aw} ${B - ah + aw / 2} V${B} Z" fill="${creux}"/>`; } return s; };
    const svg = D.s('svg', { width: 1080, height: H, viewBox: `0 0 1080 ${H}`, style: 'position:absolute;left:0;top:0;overflow:hidden' }, null);
    z.appendChild(svg);
    const majs = [];
    const groupe = (html) => { const g = D.s('g', {}, svg); if (html) g.innerHTML = html; return g; };
    const vivant = v.vie !== false;
    // Le ciel.
    const ciel = groupe(`<circle cx="880" cy="250" r="96" fill="${L}"/>`), astre = ciel.firstChild;
    if (vivant) majs.push(...D.ajouter(ciel, [{ type: 'nuages', y: 170, n: 3 }, { type: 'oiseaux', x: 240, y: 360, n: 5, vitesse: 78 }]));
    // La ville du fond, de l'autre côté du fleuve (elle occupe toute la largeur).
    const loin = groupe();
    const lointains = [dome(40, 200, 250, A, R), tour(262, 46, 330, A, R), dome(330, 230, 300, A, R), mur(0, 1080, 96, A, 12, R, '#8652E6'), dome(600, 170, 240, A, R), tour(790, 50, 360, A, R), dome(850, 210, 280, A, R)].map((h) => { const g = D.s('g', {}, loin); g.innerHTML = h; return g; });
    if (vivant) majs.push(...D.ajouter(loin, [{ type: 'fumee', x: 470, y: R - 300, h: 190 }, { type: 'fumee', x: 150, y: R - 240, h: 150, n: 4 }]));
    // Le fleuve.
    const fleuve = groupe();
    majs.push(...D.ajouter(fleuve, [{ type: 'eau', y: R, h: 150, n: vivant ? 22 : 0 }].concat(vivant ? [{ type: 'barque', x: 400, y: R + 50, l: 140, vitesse: 15, sens: 1 }, { type: 'barque', x: 30, y: R + 108, l: 104, vitesse: 9, sens: 1, phase: 2, accent: 'pale' }] : [])));
    // La rive où l'on se tient.
    const pres = groupe();
    const proches = [mur(640, 300, 170, P, 4, H, A), dome(690, 180, 330, P, H), tour(884, 62, 500, P, H), dome(950, 160, 250, P, H)].map((h) => { const g = D.s('g', {}, pres); g.innerHTML = h; return g; });
    const palmes = D.s('g', {}, pres);
    majs.push(...D.ajouter(palmes, [{ type: 'palmier', x: 372, y: H, h: 260, phase: 0 }, { type: 'palmier', x: 612, y: H, h: 190, phase: 1.7 }, { type: 'palmier', x: 1034, y: H, h: 300, phase: 3.1 }]));
    const vie = groupe();
    const figurants = v.figurants || (vivant ? [
      { type: 'lanterne', x: 716, y: H - 150, l: 34, phase: 0.4 }, { type: 'lanterne', x: 866, y: H - 150, l: 34, phase: 2.2 },
      { type: 'marchand', x: 548, y: H, echelle: 0.78, couleur: 'encre' },
      { type: 'chameau', x: 1010, y: H, h: 138, sens: -1, vitesse: 26, couleur: 'encre', accent: 'ombre' },
      { type: 'passant', x: 1100, y: H, h: 112, sens: -1, vitesse: 26, couleur: 'encre', porte: 'baton', phase: 1 },
      { type: 'passant', x: 380, y: H, h: 118, sens: 1, vitesse: 34, couleur: 'encre', porte: 'panier' },
      { type: 'passant', x: 800, y: H, h: 104, sens: -1, vitesse: 30, couleur: 'encre', porte: 'jarre', phase: 2.4 },
    ] : []);
    majs.push(...D.ajouter(vie, figurants));
    const montent = [...lointains, fleuve, ...proches, palmes, vie];
    const et = o.el('div', 'etiquette', z, v.etiquette || ''); Object.assign(et.style, { left: '64px', top: '70px' });
    const se = o.el('div', 'sous-etiquette', z, v.sous_etiquette || ''); Object.assign(se.style, { left: '70px', top: '200px' });
    const nom = o.el('div', 'nom', z); Object.assign(nom.style, { left: '64px', top: '262px' });
    if (v.nom_ar) { const a = o.el('div', '', nom, v.nom_ar); a.lang = 'ar'; Object.assign(a.style, { fontSize: '120px', lineHeight: '1.45', color: L, textAlign: 'left', direction: 'rtl', width: 'max-content' }); }
    if (v.nom) { const n = o.el('div', 'titre-dm', nom, v.nom); Object.assign(n.style, { fontWeight: 800, fontSize: '88px', lineHeight: '1.1', letterSpacing: '-0.02em' }); }
    o.cible('etiquette', et); o.cible('sous_etiquette', se); o.cible('nom', nom); o.cible('astre', astre); o.cible('ville', pres); o.cible('fleuve', fleuve);
    const qe = v.quand_etiquette ?? plan.debut + 0.3, qs = v.quand_sous ?? qe + 0.5, qn = v.quand_nom ?? qs + 0.8;
    return (T) => {
      for (const m of majs) m(T - plan.debut); // les figurants comptent le temps depuis le début du plan : leur x est leur place de départ
      // Parallaxe : le fond glisse moins vite que la rive pendant que la caméra avance.
      const k = o.prog(T, plan.debut, plan.fin - plan.debut);
      montent.forEach((e, i) => { const p = o.douce(o.prog(T, plan.debut + 0.04 + i * 0.03, 0.55)); e.setAttribute('transform', `translate(0 ${((1 - p) * 620).toFixed(1)})`); });
      loin.setAttribute('transform', `translate(${(14 - k * 28).toFixed(1)} 0)`);
      pres.setAttribute('transform', `translate(${(-10 + k * 30).toFixed(1)} 0)`);
      ciel.setAttribute('transform', `translate(${(6 - k * 12).toFixed(1)} ${(8 - k * 16).toFixed(1)})`);
      astre.setAttribute('opacity', o.prog(T, plan.debut + 0.2, 0.5).toFixed(3));
      const p = o.douce(o.prog(T, qe, 0.4));
      et.style.clipPath = `inset(-20px ${((1 - p) * 100).toFixed(1)}% -20px -20px)`;
      const s = o.douce(o.prog(T, qs, 0.3));
      se.style.opacity = s.toFixed(3); se.style.transform = `translateY(${((1 - s) * 18).toFixed(1)}px)`;
      const n = o.douce(o.prog(T, qn, 0.4));
      nom.style.opacity = n.toFixed(3); nom.style.transform = `translateY(${((1 - n) * 30).toFixed(1)}px)`;
    };
  },

  // Un maître, deux élèves : le maître en haut, deux branches, un élève au bout de chacune. Un seul fil pour deux noms.
  // { maitre: { mot, ar, note, quand }, eleves: [{ mot, ar, note, quand, fort }, { ... }] } (deux élèves exactement)
  deux_branches(z, v, plan, o) {
    const m = v.maitre, E = v.eleves;
    const maitre = o.el('div', 'branche-nom', z); Object.assign(maitre.style, { left: '240px', width: '600px', top: '14px' });
    const mm = o.el('div', 'mot', maitre, m.mot); if (m.ar) mm.lang = 'ar';
    if (m.note) o.el('div', 'note', maitre, m.note);
    z.insertAdjacentHTML('beforeend', '<svg width="1080" height="260" viewBox="0 0 1080 260" style="position:absolute;left:0;top:250px;overflow:visible"><path id="b0" d="M540 6 C540 90 300 90 270 232" fill="none" stroke="#DCCAFD" stroke-width="8" stroke-linecap="round"/><path id="b1" d="M540 6 C540 90 780 90 810 232" fill="none" stroke="#DCCAFD" stroke-width="8" stroke-linecap="round"/></svg>');
    const svg = z.lastElementChild, branches = [svg.querySelector('#b0'), svg.querySelector('#b1')];
    const longs = branches.map((b) => b.getTotalLength());
    const el = E.map((e, i) => {
      const d = o.el('div', 'branche-nom' + (e.fort ? ' fort' : ''), z); Object.assign(d.style, { left: (i ? 600 : 60) + 'px', width: '420px', top: '500px' });
      const w = o.el('div', 'mot', d, e.mot); if (e.ar) w.lang = 'ar';
      if (e.note) o.el('div', 'note', d, e.note);
      o.cible('eleve' + (i + 1), w);
      return { d, q: e.quand ?? plan.debut + 1.4 + i * 1.4 };
    });
    o.cible('maitre', mm);
    const qm = m.quand ?? plan.debut + 0.3;
    return (T) => {
      const p = o.douce(o.prog(T, qm, 0.4));
      maitre.style.opacity = p.toFixed(3); maitre.style.transform = `translateY(${((1 - p) * -30 + Math.sin(T * 1.1) * 4).toFixed(1)}px)`;
      el.forEach(({ d, q }, i) => {
        const t = o.douce(o.prog(T, q - 0.5, 0.5)); // la branche se trace, puis l'élève arrive au bout
        branches[i].style.strokeDasharray = longs[i]; branches[i].style.strokeDashoffset = ((1 - t) * longs[i]).toFixed(1);
        const a = o.douce(o.prog(T, q, 0.4));
        d.style.opacity = a.toFixed(3); d.style.transform = `translateY(${((1 - a) * 30 + Math.sin(T * 1.2 + i * 1.7) * 5).toFixed(1)}px)`;
      });
    };
  },

  // Un mot qui voyage, d'étape en étape. { etapes: [{ mot, ar, note, quand, fort }], feuille }
  chaine_mots(z, v, plan, o) {
    let feuille = null;
    if (v.feuille !== false) {
      // Une page de manuscrit stylisée : des lignes, aucun texte inventé.
      let l = '';
      for (let i = 0; i < 9; i++) l += `<rect x="${i % 4 === 3 ? 96 : 36}" y="${54 + i * 40}" width="${i % 4 === 3 ? 180 : 240}" height="10" rx="5" fill="#C9AEFF"/>`;
      z.insertAdjacentHTML('beforeend', `<svg width="312" height="450" viewBox="0 0 312 450" style="position:absolute;left:668px;top:6px;overflow:visible"><g><rect x="14" y="14" width="298" height="436" rx="16" fill="#6538E4"/><rect width="298" height="436" rx="16" fill="#F7F5FE"/>${l}<rect x="36" y="${54 + 9 * 40}" width="120" height="10" rx="5" fill="#8652E6"/></g></svg>`);
      feuille = z.lastElementChild;
    }
    const pas = v.pas ?? 262;
    const et = v.etapes.map((e, i) => {
      const d = o.el('div', 'etape' + (e.fort ? ' fort' : ''), z); d.style.top = (20 + i * pas) + 'px'; d.style.flexDirection = 'column'; d.style.alignItems = 'flex-start'; d.style.gap = '6px';
      const m = o.el('div', 'mot', d, e.mot); if (e.ar) m.lang = 'ar';
      if (e.note) o.el('div', 'note', d, e.note);
      let f = null;
      if (i > 0) { z.insertAdjacentHTML('beforeend', `<svg class="fleche" viewBox="0 0 40 44" style="top:${20 + i * pas - 40}px"><path d="M20 2 V38 M6 24 L20 40 L34 24" fill="none" stroke="#DCCAFD" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/></svg>`); f = z.lastElementChild; }
      o.cible('etape' + (i + 1), m);
      return { d, f, q: e.quand ?? plan.debut + 0.3 + i * 1.2 };
    });
    if (feuille) o.cible('feuille', feuille);
    return (T) => {
      if (feuille) { const p = o.douce(o.prog(T, plan.debut + 0.1, 0.5)); feuille.style.opacity = p.toFixed(3); feuille.style.transform = `translateY(${((1 - p) * 40 + Math.sin(T * 0.9) * 9).toFixed(1)}px) rotate(${(5 + Math.sin(T * 0.6) * 2.2).toFixed(2)}deg)`; }
      for (const { d, f, q } of et) {
        const p = o.douce(o.prog(T, q, 0.35));
        d.style.opacity = p.toFixed(3); d.style.transform = `translateX(${((1 - p) * -40).toFixed(1)}px)`;
        if (f) f.style.opacity = o.prog(T, q - 0.15, 0.25).toFixed(3);
      }
    };
  },

  // Un téléphone qui calcule, puis qui montre un mot. { lignes: ["27 + 15 = 42", ...], mot, sous_mot, quand_mot }
  telephone(z, v, plan, o) {
    const t = o.el('div', 'telephone', z); Object.assign(t.style, { left: '548px', top: '30px', width: '400px', height: '740px' });
    const L = (v.lignes || []).map((x) => o.el('div', 'ligne', t, x));
    const mot = o.el('div', 'mot', t, v.mot || ''), sous = o.el('div', 'sous', t, v.sous_mot || '');
    mot.style.top = '300px'; sous.style.top = '388px';
    o.cible('telephone', t); o.cible('mot', mot);
    const qm = v.quand_mot ?? plan.fin - 1.2, ecart = v.ecart ?? 0.42;
    return (T) => {
      const p = o.douce(o.prog(T, plan.debut + 0.05, 0.5));
      t.style.transform = `translateY(${((1 - p) * 120 + Math.sin(T * 1.0) * 7).toFixed(1)}px) rotate(${(3 + Math.sin(T * 0.7) * 1.3).toFixed(2)}deg)`; // il flotte doucement
      const m = o.douce(o.prog(T, qm, 0.4));
      L.forEach((e, i) => {
        const a = o.douce(o.prog(T, plan.debut + 0.35 + i * ecart, 0.3));
        // Les calculs montent d'un cran à chaque nouvelle ligne, sans jamais sortir de l'écran.
        const recents = L.filter((_, j) => T >= plan.debut + 0.35 + j * ecart).length;
        const rang = i - Math.max(0, recents - 6);
        e.style.top = (70 + rang * 84) + 'px';
        e.style.opacity = (rang < 0 ? 0 : a * (1 - m)).toFixed(3);
      });
      mot.style.opacity = m.toFixed(3); mot.style.transform = `translateY(${((1 - m) * 24).toFixed(1)}px)`;
      sous.style.opacity = o.prog(T, qm + 0.3, 0.3).toFixed(3);
    };
  },

  // Un grand chiffre qui monte, pour la série « Les chiffres ». { valeur, unite, legende, quand, quand_legende, decimales, suspense }
  // Avant `quand`, le plan n'est jamais vide : la légende arrive dès `quand_legende` (défaut : début du plan + 0,2 s) et un « ? » pâle
  // tient la place du chiffre (`suspense: false` le retire). Un mot composé de la légende ne se coupe jamais (États-Unis).
  chiffre(z, v, plan, o) {
    const c = o.el('div', 'chiffre', z); c.style.top = '60px';
    const n = o.el('span', '', c, '?'); const u = v.unite ? o.el('small', '', c, v.unite) : null;
    const l = o.el('div', 'legende', z, ''); l.style.top = '400px';
    l.innerHTML = String(v.legende || '').replace(/[^\s]+-[^\s]+/g, (m) => `<span style="white-space:nowrap">${m}</span>`);
    o.cible('chiffre', c); o.cible('legende', l);
    const q = v.quand ?? plan.debut + 0.3, ql = v.quand_legende ?? Math.min(q + 0.7, plan.debut + 0.2);
    const fantome = v.suspense !== false;
    return (T) => {
      const p = o.douce(o.prog(T, q, 0.9));
      const avant = T < q;
      n.textContent = avant ? '?' : (v.valeur * p).toFixed(v.decimales ?? 0).replace('.', ',');
      if (u) u.style.opacity = avant ? '0' : '1';
      c.style.opacity = avant ? (fantome ? (0.28 * o.prog(T, plan.debut + 0.1, 0.3)).toFixed(3) : '0') : o.prog(T, q, 0.2).toFixed(3);
      const s = o.douce(o.prog(T, ql, 0.35));
      l.style.opacity = s.toFixed(3); l.style.transform = `translateY(${((1 - s) * 22).toFixed(1)}px)`;
    };
  },
};
