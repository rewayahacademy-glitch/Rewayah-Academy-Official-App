'use strict';
// Les visuels du gabarit : des décors dessinés en code, en aplats, dans la palette. Aucune photo,
// aucune image générée. Chaque visuel reçoit sa zone (1080 x 1104, de y 300 au sol), ses réglages
// (les `quand_*` sont déjà en secondes absolues), le plan et les outils ; il rend sa fonction de mise à jour.
// Ajouter un visuel : une fonction de plus ici, une ligne de plus dans le tableau du SKILL.md.
window.VISUELS = {
  // Une ville ancienne en silhouette. { etiquette, sous_etiquette, nom, nom_ar, quand_etiquette, quand_sous, quand_nom }
  ville(z, v, plan, o) {
    const H = 1104, P = '#4E2983', A = '#6538E4', L = '#DCCAFD';
    const dome = (x, w, h, c) => { const b = H - h + w * 0.55; return `<g><path d="M${x} ${H} V${b} C${x - w * 0.08} ${b - w * 0.42} ${x + w * 0.3} ${b - w * 0.55} ${x + w / 2} ${H - h} C${x + w * 0.7} ${b - w * 0.55} ${x + w * 1.08} ${b - w * 0.42} ${x + w} ${b} V${H} Z" fill="${c}"/><rect x="${x + w / 2 - 3}" y="${H - h - 34}" width="6" height="40" fill="${c}"/></g>`; };
    const tour = (x, w, h, c) => `<g><rect x="${x}" y="${H - h + w}" width="${w}" height="${h - w}" fill="${c}"/><rect x="${x - 10}" y="${H - h + w * 1.9}" width="${w + 20}" height="14" fill="${c}"/><path d="M${x} ${H - h + w} C${x} ${H - h + w * 0.3} ${x + w / 2} ${H - h + w * 0.2} ${x + w / 2} ${H - h} C${x + w / 2} ${H - h + w * 0.2} ${x + w} ${H - h + w * 0.3} ${x + w} ${H - h + w} Z" fill="${c}"/></g>`;
    const mur = (x, w, h, c, n) => { let s = `<rect x="${x}" y="${H - h}" width="${w}" height="${h}" fill="${c}"/>`; const pw = w / n; for (let i = 0; i < n; i++) { const ax = x + i * pw + pw * 0.22, aw = pw * 0.56, ah = h * 0.62; s += `<path d="M${ax} ${H} V${H - ah + aw / 2} A${aw / 2} ${aw / 2} 0 0 1 ${ax + aw} ${H - ah + aw / 2} V${H} Z" fill="${A}"/>`; } return `<g>${s}</g>`; };
    const palme = (x, h, c) => { let s = `<path d="M${x} ${H} Q${x + 14} ${H - h / 2} ${x + 4} ${H - h}" stroke="${c}" stroke-width="12" fill="none" stroke-linecap="round"/>`; for (const a of [-150, -115, -80, -45, -20, -170]) { const r = 86, ex = x + 4 + r * Math.cos(a * Math.PI / 180), ey = H - h + r * Math.sin(a * Math.PI / 180) + 34; s += `<path d="M${x + 4} ${H - h} Q${(x + 4 + ex) / 2} ${H - h - 46} ${ex} ${ey}" stroke="${c}" stroke-width="11" fill="none" stroke-linecap="round"/>`; } return `<g>${s}</g>`; };
    const formes = [
      dome(430, 190, 300, A), tour(650, 54, 430, A), dome(760, 240, 360, A), mur(330, 760, 120, A, 9),
      palme(420, 250, P), mur(470, 250, 170, P, 3), dome(505, 180, 330, P), tour(735, 62, 520, P), dome(830, 150, 250, P), mur(800, 290, 130, P, 4), palme(1010, 300, P),
    ];
    z.innerHTML = `<svg width="1080" height="${H}" viewBox="0 0 1080 ${H}" style="position:absolute;left:0;top:0;overflow:hidden"><circle id="astre" cx="880" cy="250" r="96" fill="${L}"/>${formes.join('')}</svg>`;
    const g = [...z.querySelectorAll('svg > g')], astre = z.querySelector('#astre');
    const et = o.el('div', 'etiquette', z, v.etiquette || ''); Object.assign(et.style, { left: '64px', top: '44px' });
    const se = o.el('div', 'sous-etiquette', z, v.sous_etiquette || ''); Object.assign(se.style, { left: '70px', top: '176px' });
    const nom = o.el('div', 'nom', z); Object.assign(nom.style, { left: '64px', top: '262px' });
    if (v.nom_ar) { const a = o.el('div', '', nom, v.nom_ar); a.lang = 'ar'; Object.assign(a.style, { fontSize: '120px', lineHeight: '1.45', color: L, textAlign: 'left', direction: 'rtl', width: 'max-content' }); }
    if (v.nom) { const n = o.el('div', 'titre-dm', nom, v.nom); Object.assign(n.style, { fontWeight: 800, fontSize: '88px', lineHeight: '1.1', letterSpacing: '-0.02em' }); }
    const qe = v.quand_etiquette ?? plan.debut + 0.3, qs = v.quand_sous ?? qe + 0.5, qn = v.quand_nom ?? qs + 0.8;
    return (T) => {
      g.forEach((e, i) => { const p = o.douce(o.prog(T, plan.debut + 0.05 + i * 0.035, 0.55)); e.setAttribute('transform', `translate(0 ${((1 - p) * 560).toFixed(1)})`); });
      astre.setAttribute('opacity', o.prog(T, plan.debut + 0.2, 0.5).toFixed(3));
      const p = o.douce(o.prog(T, qe, 0.4));
      et.style.clipPath = `inset(-20px ${((1 - p) * 100).toFixed(1)}% -20px -20px)`;
      const s = o.douce(o.prog(T, qs, 0.3));
      se.style.opacity = s.toFixed(3); se.style.transform = `translateY(${((1 - s) * 18).toFixed(1)}px)`;
      const n = o.douce(o.prog(T, qn, 0.4));
      nom.style.opacity = n.toFixed(3); nom.style.transform = `translateY(${((1 - n) * 30).toFixed(1)}px)`;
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
      if (i > 0) { z.insertAdjacentHTML('beforeend', `<svg class="fleche" viewBox="0 0 40 44" style="top:${20 + i * pas - 52}px"><path d="M20 2 V38 M6 24 L20 40 L34 24" fill="none" stroke="#DCCAFD" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/></svg>`); f = z.lastElementChild; }
      return { d, f, q: e.quand ?? plan.debut + 0.3 + i * 1.2 };
    });
    return (T) => {
      if (feuille) { const p = o.douce(o.prog(T, plan.debut + 0.1, 0.5)); feuille.style.opacity = p.toFixed(3); feuille.style.transform = `translateY(${((1 - p) * 40).toFixed(1)}px) rotate(5deg)`; }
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
    const qm = v.quand_mot ?? plan.fin - 1.2, ecart = v.ecart ?? 0.42;
    return (T) => {
      const p = o.douce(o.prog(T, plan.debut + 0.05, 0.5));
      t.style.transform = `translateY(${((1 - p) * 120).toFixed(1)}px) rotate(3deg)`;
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

  // Un grand chiffre qui monte, pour la série « Les chiffres ». { valeur, unite, legende, quand, decimales }
  chiffre(z, v, plan, o) {
    const c = o.el('div', 'chiffre', z); c.style.top = '60px';
    const n = o.el('span', '', c, '0'); if (v.unite) o.el('small', '', c, v.unite);
    const l = o.el('div', 'legende', z, v.legende || ''); l.style.top = '400px';
    const q = v.quand ?? plan.debut + 0.3;
    return (T) => {
      const p = o.douce(o.prog(T, q, 0.9));
      n.textContent = (v.valeur * p).toFixed(v.decimales ?? 0).replace('.', ',');
      c.style.opacity = o.prog(T, q, 0.2).toFixed(3);
      const s = o.douce(o.prog(T, q + 0.7, 0.35));
      l.style.opacity = s.toFixed(3); l.style.transform = `translateY(${((1 - s) * 22).toFixed(1)}px)`;
    };
  },
};
