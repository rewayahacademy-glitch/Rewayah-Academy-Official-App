'use strict';
// La bibliothèque des figurants et des décors animés du gabarit. Règle du directeur (29/11/2026) :
// « l'arrière-plan doit être animé […] c'est une vraie production que je veux ». Tout décor bouge,
// discrètement mais en continu.
//
// Chaque figurant est dessiné en code (SVG), en aplats de la palette, sans visage, et ne bouge que
// d'après T (le temps de la vidéo, en secondes) : jamais de minuteur, d'animation CSS ni de hasard
// (le « hasard » vient de alea(i, k), toujours le même). Un figurant reçoit un groupe SVG, ses
// réglages et les outils ; il rend sa fonction de mise à jour (T) => void.
//
// Dans un scénario : "fond": [ { "type": "oiseaux", "y": 420 }, { "type": "lueurs" } ] sur un plan
// (calque plein cadre, derrière tout), ou "figurants": [...] dans un visuel qui les accepte (`ville`).
// Réglages communs : x, y (y = le sol du figurant), echelle, couleur (nom de la palette), phase,
// et pour ceux qui se déplacent : sens (1 vers la droite, -1 vers la gauche), vitesse (px/s), de, a
// (bornes en x entre lesquelles il passe et repasse).
// Ajouter un figurant : une fonction de plus ici, une ligne de plus dans le tableau du SKILL.md.
(function () {
  const NS = 'http://www.w3.org/2000/svg';
  const C = { violet: '#8652E6', profond: '#4E2983', lavande: '#DCCAFD', pale: '#F7F5FE', encre: '#110E20', blanc: '#FFFFFF', ombre: '#6538E4', ombre_profond: '#3A1F63', ombre_lavande: '#C9AEFF' };
  const coul = (n, d) => C[n] || n || C[d];
  const alea = (i, k = 0) => { const v = Math.sin(i * 12.9898 + k * 78.233 + 0.5) * 43758.5453; return v - Math.floor(v); };
  const mod = (a, n) => ((a % n) + n) % n;
  const f1 = (v) => v.toFixed(1);
  function s(tag, attrs, parent) {
    const e = document.createElementNS(NS, tag);
    for (const [k, v] of Object.entries(attrs || {})) e.setAttribute(k, v);
    if (parent) parent.appendChild(e);
    return e;
  }
  // Où est un figurant qui passe et repasse entre `de` et `a`.
  function passage(c, T, marge = 0) {
    const sens = c.sens ?? 1, de = (c.de ?? -160) - marge, a = (c.a ?? 1240) + marge, v = c.vitesse ?? 40, l = a - de;
    const x0 = c.x ?? (sens > 0 ? de : a);
    return sens > 0 ? de + mod(x0 - de + v * T, l) : a - mod(a - x0 + v * T, l);
  }

  const F = {
    // Un palmier dont le tronc et les palmes se balancent. { x, y, h, couleur, phase }
    palmier(g, c) {
      const h = c.h ?? 250, col = coul(c.couleur, 'profond'), ph = c.phase ?? 0, k = h / 250;
      const tronc = s('path', { fill: 'none', stroke: col, 'stroke-width': f1(12 * k), 'stroke-linecap': 'round' }, g);
      const angles = [-172, -150, -118, -84, -50, -24, -4];
      const palmes = angles.map(() => s('path', { fill: 'none', stroke: col, 'stroke-width': f1(11 * k), 'stroke-linecap': 'round' }, g));
      return (T) => {
        const bal = Math.sin(T * 0.8 + ph) * 7 * k + Math.sin(T * 1.9 + ph * 2) * 2 * k;
        const cx = c.x + 4 * k + bal, cy = c.y - h;
        tronc.setAttribute('d', `M${c.x} ${c.y} Q${f1(c.x + 14 * k + bal * 0.3)} ${f1(c.y - h / 2)} ${f1(cx)} ${f1(cy)}`);
        angles.forEach((a0, i) => {
          const a = (a0 + Math.sin(T * 1.2 + ph + i * 0.9) * 5 + bal * 0.5) * Math.PI / 180, r = 88 * k;
          const ex = cx + r * Math.cos(a), ey = cy + r * Math.sin(a) + 36 * k;
          palmes[i].setAttribute('d', `M${f1(cx)} ${f1(cy)} Q${f1((cx + ex) / 2)} ${f1(cy - 46 * k)} ${f1(ex)} ${f1(ey)}`);
        });
      };
    },

    // Des oiseaux qui traversent le ciel en battant des ailes. { n, y, vitesse, sens, taille, couleur, de, a }
    oiseaux(g, c) {
      const n = c.n ?? 5, col = coul(c.couleur, 'lavande'), t = c.taille ?? 17;
      const o = Array.from({ length: n }, (_, i) => ({ e: s('path', { fill: 'none', stroke: col, 'stroke-width': 5, 'stroke-linecap': 'round', 'stroke-linejoin': 'round' }, g), dx: -i * 58 - alea(i, 1) * 30, dy: (i % 2 ? 1 : -1) * Math.ceil(i / 2) * 30 + alea(i, 2) * 14, ph: alea(i, 3) * 6, k: 0.75 + alea(i, 4) * 0.5 }));
      return (T) => {
        const x0 = passage({ x: c.x ?? 200, sens: c.sens ?? 1, vitesse: c.vitesse ?? 70, de: c.de ?? -260, a: c.a ?? 1400 }, T);
        for (const b of o) {
          const x = x0 + b.dx * (c.sens ?? 1), y = (c.y ?? 200) + b.dy + Math.sin(T * 0.9 + b.ph) * 9, w = t * b.k, a = w * 0.75 * Math.sin(T * 8.2 + b.ph);
          b.e.setAttribute('d', `M${f1(x - w)} ${f1(y - a)} Q${f1(x - w / 2)} ${f1(y - a * 0.2 - w * 0.3)} ${f1(x)} ${f1(y)} Q${f1(x + w / 2)} ${f1(y - a * 0.2 - w * 0.3)} ${f1(x + w)} ${f1(y - a)}`);
        }
      };
    },

    // Des nuages plats qui dérivent. { n, y, vitesse, opacite, couleur, sens }
    nuages(g, c) {
      const n = c.n ?? 3, col = coul(c.couleur, 'lavande');
      const o = Array.from({ length: n }, (_, i) => {
        const gg = s('g', { opacity: c.opacite ?? 0.2 }, g), k = 0.7 + alea(i, 5) * 0.7;
        for (const [dx, dy, rx, ry] of [[0, 0, 90, 30], [-56, 8, 52, 22], [58, 6, 60, 24], [10, -22, 46, 26]]) s('ellipse', { cx: dx * k, cy: dy * k, rx: rx * k, ry: ry * k, fill: col }, gg);
        return { gg, x: alea(i, 6) * 1500, y: (c.y ?? 180) + (alea(i, 7) - 0.5) * (c.etendue ?? 160), v: (c.vitesse ?? 9) * (0.7 + alea(i, 8) * 0.6) };
      });
      return (T) => { for (const b of o) b.gg.setAttribute('transform', `translate(${f1(mod(b.x + (c.sens ?? 1) * b.v * T, 1500) - 210)} ${f1(b.y)})`); };
    },

    // Une silhouette qui marche (robe longue, tête ronde, sans visage). { x, y, h, sens, vitesse, de, a, couleur, porte: "panier" | "jarre" | "baton" }
    passant(g, c) {
      const h = c.h ?? 120, col = coul(c.couleur, 'profond'), ph = c.phase ?? 0, sens = c.sens ?? 1;
      const gg = s('g', {}, g);
      const jg = s('line', { stroke: col, 'stroke-width': f1(h * 0.075), 'stroke-linecap': 'round' }, gg), jd = s('line', { stroke: col, 'stroke-width': f1(h * 0.075), 'stroke-linecap': 'round' }, gg);
      const bras = s('line', { stroke: col, 'stroke-width': f1(h * 0.06), 'stroke-linecap': 'round' }, gg);
      s('path', { d: `M${-h * 0.11} ${-h * 0.74} Q0 ${-h * 0.84} ${h * 0.11} ${-h * 0.74} L${h * 0.17} ${-h * 0.14} Q0 ${-h * 0.09} ${-h * 0.17} ${-h * 0.14} Z`, fill: col }, gg);
      s('circle', { cx: 0, cy: -h * 0.88, r: h * 0.095, fill: col }, gg);
      if (c.porte === 'panier') s('path', { d: `M${-h * 0.15} ${-h * 1.0} H${h * 0.15} L${h * 0.11} ${-h * 0.96} H${-h * 0.11} Z M${-h * 0.11} ${-h * 1.0} Q0 ${-h * 1.12} ${h * 0.11} ${-h * 1.0} Z`, fill: col }, gg);
      if (c.porte === 'jarre') s('ellipse', { cx: h * 0.02, cy: -h * 1.06, rx: h * 0.075, ry: h * 0.1, fill: col }, gg);
      const baton = c.porte === 'baton' ? s('line', { stroke: col, 'stroke-width': f1(h * 0.035), 'stroke-linecap': 'round' }, gg) : null;
      const cad = (c.vitesse ?? 40) / (h * 0.16); // la cadence suit la vitesse : les pieds ne patinent pas
      return (T) => {
        const x = passage({ ...c, sens }, T, h), a = T * cad + ph, p = Math.sin(a) * h * 0.11;
        gg.setAttribute('transform', `translate(${f1(x)} ${f1(c.y - Math.abs(Math.cos(a)) * h * 0.02)}) scale(${sens} 1)`);
        jg.setAttribute('x1', 0); jg.setAttribute('y1', -h * 0.16); jg.setAttribute('x2', f1(p)); jg.setAttribute('y2', f1(-Math.max(0, Math.cos(a)) * h * 0.035));
        jd.setAttribute('x1', 0); jd.setAttribute('y1', -h * 0.16); jd.setAttribute('x2', f1(-p)); jd.setAttribute('y2', f1(-Math.max(0, -Math.cos(a)) * h * 0.035));
        bras.setAttribute('x1', f1(h * 0.06)); bras.setAttribute('y1', f1(-h * 0.68)); bras.setAttribute('x2', f1(h * 0.1 - p * 0.9)); bras.setAttribute('y2', f1(-h * 0.4));
        if (baton) { baton.setAttribute('x1', f1(h * 0.2 - p * 0.9)); baton.setAttribute('y1', f1(-h * 0.78)); baton.setAttribute('x2', f1(h * 0.24 - p * 0.4)); baton.setAttribute('y2', 0); }
      };
    },

    // Un étal de marché : auvent qui frémit, marchandises, un marchand qui fait signe. { x, y, echelle, couleur, accent }
    marchand(g, c) {
      const k = c.echelle ?? 1, col = coul(c.couleur, 'profond'), acc = coul(c.accent, 'lavande');
      const gg = s('g', { transform: `translate(${c.x} ${c.y}) scale(${k})` }, g);
      s('path', { d: 'M-96 0 V-150 M96 0 V-150', stroke: col, 'stroke-width': 9, 'stroke-linecap': 'round', fill: 'none' }, gg);
      const auvent = s('path', { fill: col }, gg), frange = s('path', { fill: acc }, gg);
      const bras = s('line', { stroke: col, 'stroke-width': 9, 'stroke-linecap': 'round' }, gg);
      s('path', { d: 'M-22 -70 Q0 -84 22 -70 L26 -52 H-26 Z', fill: col }, gg);
      s('circle', { cx: 0, cy: -90, r: 13, fill: col }, gg);
      s('rect', { x: -104, y: -56, width: 208, height: 56, rx: 6, fill: col }, gg);
      for (const [x, r] of [[-70, 13], [-42, 11], [-12, 14], [20, 12], [50, 13], [78, 10]]) s('circle', { cx: x, cy: -58 - r * 0.5, r, fill: acc }, gg);
      return (T) => {
        const v = (i) => Math.sin(T * 2.1 + i * 1.3) * 3.5;
        auvent.setAttribute('d', `M-118 -150 L-104 -196 H104 L118 -150 Z`);
        let d = 'M-118 -150';
        for (let i = 0; i < 6; i++) { const x0 = -118 + i * 39.3; d += ` Q${f1(x0 + 19.6)} ${f1(-118 + v(i))} ${f1(x0 + 39.3)} -150`; }
        frange.setAttribute('d', d + ' Z');
        const a = -1.0 + Math.sin(T * 1.7) * 0.35;
        bras.setAttribute('x1', 18); bras.setAttribute('y1', -66); bras.setAttribute('x2', f1(18 + Math.cos(a) * 34)); bras.setAttribute('y2', f1(-66 + Math.sin(a) * 34));
      };
    },

    // Un chameau qui marche, avec sa charge. { x, y, h, sens, vitesse, de, a, couleur, charge }
    chameau(g, c) {
      const h = c.h ?? 150, k = h / 150, col = coul(c.couleur, 'profond'), sens = c.sens ?? 1, ph = c.phase ?? 0;
      const gg = s('g', {}, g);
      const pattes = [[-46, 0], [-30, Math.PI], [34, Math.PI], [50, 0]].map(([x, p]) => ({ x, p, e: s('path', { fill: 'none', stroke: col, 'stroke-width': 9, 'stroke-linecap': 'round', 'stroke-linejoin': 'round' }, gg) }));
      const queue = s('path', { fill: 'none', stroke: col, 'stroke-width': 5, 'stroke-linecap': 'round' }, gg);
      const corps = s('g', {}, gg);
      s('ellipse', { cx: 0, cy: -92, rx: 64, ry: 30, fill: col }, corps);
      s('path', { d: 'M-34 -112 Q-8 -164 22 -112 Z', fill: col }, corps);
      if (c.charge !== false) s('path', { d: 'M-40 -118 Q-8 -150 26 -118 L34 -84 H-46 Z', fill: coul(c.accent, 'ombre') }, corps);
      const cou = s('path', { fill: 'none', stroke: col, 'stroke-width': 17, 'stroke-linecap': 'round' }, corps), tete = s('path', { fill: col }, corps);
      const cad = (c.vitesse ?? 26) / 30;
      return (T) => {
        const x = passage({ ...c, sens }, T, h * 1.2), a = T * cad * 2.2 + ph;
        gg.setAttribute('transform', `translate(${f1(x)} ${f1(c.y)}) scale(${sens * k} ${k})`);
        corps.setAttribute('transform', `translate(0 ${f1(Math.sin(a * 2) * 2.2)})`);
        for (const p of pattes) { const sw = Math.sin(a + p.p) * 17, lev = Math.max(0, Math.cos(a + p.p)) * 7; p.e.setAttribute('d', `M${p.x} -80 L${f1(p.x + sw * 0.35)} ${f1(-40 - lev * 0.5)} L${f1(p.x + sw)} ${f1(-lev)}`); }
        const hx = 96 + Math.sin(a * 2 + 1) * 3, hy = -152 + Math.sin(a * 2) * 3.5;
        cou.setAttribute('d', `M52 -98 Q74 -104 ${f1(hx - 12)} ${f1(hy + 6)}`);
        tete.setAttribute('d', `M${f1(hx - 20)} ${f1(hy - 4)} Q${f1(hx - 6)} ${f1(hy - 18)} ${f1(hx + 22)} ${f1(hy - 2)} L${f1(hx + 24)} ${f1(hy + 9)} Q${f1(hx)} ${f1(hy + 16)} ${f1(hx - 20)} ${f1(hy + 12)} Z`);
        queue.setAttribute('d', `M-62 -98 Q${f1(-78 + Math.sin(a) * 5)} -80 ${f1(-74 + Math.sin(a + 1) * 9)} -58`);
      };
    },

    // Une barque à voile qui glisse sur l'eau. { x, y, l, sens, vitesse, de, a, couleur, voile }
    barque(g, c) {
      const l = c.l ?? 150, k = l / 150, col = coul(c.couleur, 'profond'), sens = c.sens ?? 1, ph = c.phase ?? 0;
      const gg = s('g', {}, g), reflet = s('ellipse', { cx: 0, cy: 10, rx: 62, ry: 5, fill: col, opacity: 0.35 }, gg), bat = s('g', {}, gg);
      s('path', { d: 'M-76 -20 Q-40 8 0 8 Q44 8 80 -26 Q40 -8 0 -8 Q-40 -8 -76 -20 Z', fill: col }, bat);
      s('line', { x1: -6, y1: -6, x2: -6, y2: -118, stroke: col, 'stroke-width': 6, 'stroke-linecap': 'round' }, bat);
      const voile = c.voile === false ? null : s('path', { fill: coul(c.accent, 'lavande') }, bat);
      s('path', { d: 'M-34 -10 Q-30 -30 -22 -30 Q-14 -30 -12 -10 Z', fill: col }, bat); // le batelier, une simple forme
      return (T) => {
        const x = passage({ ...c, sens, vitesse: c.vitesse ?? 14 }, T, l);
        gg.setAttribute('transform', `translate(${f1(x)} ${f1(c.y)}) scale(${sens * k} ${k})`);
        bat.setAttribute('transform', `translate(0 ${f1(Math.sin(T * 1.5 + ph) * 2.5)}) rotate(${f1(Math.sin(T * 1.1 + ph) * 2.2)})`);
        reflet.setAttribute('rx', f1(62 + Math.sin(T * 2.3 + ph) * 8));
        if (voile) { const b = 16 + Math.sin(T * 1.7 + ph) * 7; voile.setAttribute('d', `M-2 -116 Q${f1(30 + b)} -70 64 -22 Q${f1(26 + b * 0.4)} -30 -2 -24 Z`); }
      };
    },

    // Une bande d'eau dont les reflets bougent. { x, y, l, h, couleur, opacite, reflets, n }  (y = le haut de l'eau)
    eau(g, c) {
      const x0 = c.x ?? 0, l = c.l ?? 1080, h = c.h ?? 110, ref = coul(c.reflets, 'lavande'), n = c.n ?? 18;
      s('rect', { x: x0, y: c.y, width: l, height: h, fill: coul(c.couleur, 'lavande'), opacity: c.opacite ?? 0.26 }, g);
      const o = Array.from({ length: n }, (_, i) => ({ e: s('line', { stroke: ref, 'stroke-width': 5, 'stroke-linecap': 'round' }, g), x: x0 + alea(i, 9) * l, y: c.y + 12 + alea(i, 10) * (h - 24), w: 26 + alea(i, 11) * 50, ph: alea(i, 12) * 6 }));
      return (T) => {
        for (const r of o) {
          const w = r.w * (0.6 + 0.4 * Math.sin(T * 1.3 + r.ph)), x = r.x + Math.sin(T * 0.7 + r.ph) * 16 + ((T * 6) % 1) * 0;
          r.e.setAttribute('x1', f1(x - w / 2)); r.e.setAttribute('x2', f1(x + w / 2)); r.e.setAttribute('y1', f1(r.y)); r.e.setAttribute('y2', f1(r.y));
          r.e.setAttribute('opacity', (0.28 + 0.3 * (0.5 + 0.5 * Math.sin(T * 1.9 + r.ph * 2))).toFixed(2));
        }
      };
    },

    // Une lanterne suspendue qui se balance, avec sa lueur. { x, y, l, couleur, lueur }  (y = le point d'attache)
    lanterne(g, c) {
      const l = c.l ?? 80, col = coul(c.couleur, 'profond'), lu = coul(c.lueur, 'lavande'), ph = c.phase ?? 0;
      const gg = s('g', {}, g);
      const halo = s('circle', { cx: 0, cy: l + 22, r: 34, fill: lu }, gg);
      s('line', { x1: 0, y1: 0, x2: 0, y2: l, stroke: col, 'stroke-width': 4 }, gg);
      s('path', { d: `M-13 ${l + 4} Q0 ${l - 8} 13 ${l + 4} L16 ${l + 38} Q0 ${l + 48} -16 ${l + 38} Z`, fill: col }, gg);
      s('rect', { x: -8, y: l + 12, width: 16, height: 20, rx: 6, fill: lu }, gg);
      return (T) => {
        gg.setAttribute('transform', `translate(${c.x} ${c.y}) rotate(${f1(Math.sin(T * 1.25 + ph) * 5 + Math.sin(T * 2.9 + ph) * 1.2)})`);
        halo.setAttribute('opacity', (0.2 + 0.07 * Math.sin(T * 2.2 + ph) + 0.03 * Math.sin(T * 5.1 + ph)).toFixed(3));
      };
    },

    // Une fumée qui monte et se défait. { x, y, n, h, couleur }
    fumee(g, c) {
      const n = c.n ?? 5, h = c.h ?? 170, col = coul(c.couleur, 'lavande');
      const o = Array.from({ length: n }, () => s('circle', { fill: col }, g));
      return (T) => o.forEach((e, i) => {
        const p = mod(T * 0.22 + i / n, 1);
        e.setAttribute('cx', f1(c.x + Math.sin(p * 5 + i * 1.7) * 16 * p + p * (c.vent ?? 26))); e.setAttribute('cy', f1(c.y - p * h));
        e.setAttribute('r', f1(8 + p * 24)); e.setAttribute('opacity', (Math.sin(p * Math.PI) * 0.3).toFixed(3));
      });
    },

    // Des poussières de lumière qui montent lentement : le fond par défaut de tout plan. { n, zone: [x0, y0, x1, y1], couleur }
    lueurs(g, c) {
      const n = c.n ?? 18, z = c.zone ?? [0, 140, 1080, 1340], col = coul(c.couleur, 'lavande');
      const o = Array.from({ length: n }, (_, i) => ({ e: s('circle', { r: f1(3 + alea(i, 13) * 6), fill: col }, g), x: z[0] + alea(i, 14) * (z[2] - z[0]), y: alea(i, 15), v: 0.012 + alea(i, 16) * 0.02, ph: alea(i, 17) * 6 }));
      return (T) => {
        for (const m of o) {
          const p = mod(m.y - m.v * T, 1);
          m.e.setAttribute('cx', f1(m.x + Math.sin(T * 0.6 + m.ph) * 22)); m.e.setAttribute('cy', f1(z[1] + p * (z[3] - z[1])));
          m.e.setAttribute('opacity', (Math.sin(p * Math.PI) * (0.16 + 0.14 * (0.5 + 0.5 * Math.sin(T * 1.4 + m.ph)))).toFixed(3));
        }
      };
    },

    // Des étoiles qui scintillent doucement. { n, zone, couleur }
    etoiles(g, c) {
      const n = c.n ?? 14, z = c.zone ?? [0, 300, 1080, 800], col = coul(c.couleur, 'lavande');
      const o = Array.from({ length: n }, (_, i) => ({ e: s('circle', { cx: f1(z[0] + alea(i, 18) * (z[2] - z[0])), cy: f1(z[1] + alea(i, 19) * (z[3] - z[1])), r: f1(2.5 + alea(i, 20) * 3.5), fill: col }, g), ph: alea(i, 21) * 6 }));
      return (T) => { for (const m of o) m.e.setAttribute('opacity', (0.3 + 0.3 * Math.sin(T * 1.6 + m.ph)).toFixed(3)); };
    },

    // Une voiture qui passe, roues qui tournent. { x, y, l, sens, vitesse, de, a, couleur, accent }
    voiture(g, c) {
      const l = c.l ?? 220, k = l / 220, col = coul(c.couleur, 'profond'), acc = coul(c.accent, 'lavande'), sens = c.sens ?? 1;
      const gg = s('g', {}, g), caisse = s('g', {}, gg);
      s('path', { d: 'M-104 -26 Q-104 -62 -70 -64 L-48 -100 Q-42 -108 -30 -108 H38 Q50 -108 58 -98 L80 -64 Q108 -60 108 -34 V-26 Z', fill: col }, caisse);
      s('path', { d: 'M-40 -66 L-24 -94 H2 V-66 Z M12 -66 V-94 H36 L56 -66 Z', fill: acc }, caisse);
      const roues = [-62, 62].map((x) => { const r = s('g', {}, gg); s('circle', { cx: 0, cy: 0, r: 25, fill: coul('encre') }, r); s('circle', { cx: 0, cy: 0, r: 11, fill: acc }, r); s('path', { d: 'M-22 0 H22 M0 -22 V22', stroke: acc, 'stroke-width': 4 }, r); return { r, x }; });
      return (T) => {
        const v = c.vitesse ?? 170, x = passage({ ...c, sens, vitesse: v }, T, l);
        gg.setAttribute('transform', `translate(${f1(x)} ${f1(c.y)}) scale(${sens * k} ${k})`);
        caisse.setAttribute('transform', `translate(0 ${f1(Math.sin(T * 6.1) * 1.2)})`);
        for (const w of roues) w.r.setAttribute('transform', `translate(${w.x} -25) rotate(${f1(mod(v * T / (25 * k) * 57.3, 360))})`);
      };
    },

    // Une foule vue de dos ou de loin : des bustes qui bougent chacun à son rythme. { x, y, n, l, h, couleur }
    foule(g, c) {
      const n = c.n ?? 9, l = c.l ?? 620, h = c.h ?? 110, col = coul(c.couleur, 'profond');
      const o = Array.from({ length: n }, (_, i) => {
        const k = 0.8 + alea(i, 22) * 0.4, gg = s('g', {}, g);
        s('path', { d: `M${-h * 0.3 * k} 0 Q${-h * 0.3 * k} ${-h * 0.62 * k} 0 ${-h * 0.64 * k} Q${h * 0.3 * k} ${-h * 0.62 * k} ${h * 0.3 * k} 0 Z`, fill: col }, gg);
        s('circle', { cx: 0, cy: -h * 0.8 * k, r: h * 0.17 * k, fill: col }, gg);
        return { gg, x: (c.x ?? 0) + (i + 0.5) * l / n + (alea(i, 23) - 0.5) * 20, ph: alea(i, 24) * 6, w: 0.7 + alea(i, 25) * 0.8 };
      });
      return (T) => { for (const b of o) b.gg.setAttribute('transform', `translate(${f1(b.x + Math.sin(T * b.w + b.ph) * 4)} ${f1(c.y + Math.abs(Math.sin(T * b.w * 0.8 + b.ph)) * -4)}) rotate(${f1(Math.sin(T * b.w * 0.6 + b.ph) * 2)})`); };
    },

    // Des feuilles qui tombent en tournant. { n, zone, couleur }
    feuilles(g, c) {
      const n = c.n ?? 10, z = c.zone ?? [0, 140, 1080, 1340], col = coul(c.couleur, 'lavande');
      const o = Array.from({ length: n }, (_, i) => ({ e: s('path', { d: 'M-12 0 Q0 -10 12 0 Q0 10 -12 0 Z', fill: col, opacity: 0.55 }, g), x: z[0] + alea(i, 26) * (z[2] - z[0]), y: alea(i, 27), v: 0.04 + alea(i, 28) * 0.04, ph: alea(i, 29) * 6 }));
      return (T) => { for (const m of o) { const p = mod(m.y + m.v * T, 1); m.e.setAttribute('transform', `translate(${f1(m.x + Math.sin(T * 1.1 + m.ph) * 46)} ${f1(z[1] + p * (z[3] - z[1]))}) rotate(${f1(Math.sin(T * 1.1 + m.ph) * 50 + T * 20)})`); } };
    },

    // Des signes qui flottent (calcul, lettres, ponctuation). { signes: ["+", "×"], n, zone, taille, couleur, opacite }
    symboles(g, c) {
      const signes = c.signes ?? ['+', '×', '÷', '=', '−'], n = c.n ?? 9, z = c.zone ?? [60, 500, 520, 1000], col = coul(c.couleur, 'lavande');
      const o = Array.from({ length: n }, (_, i) => {
        const e = s('text', { 'font-family': 'DM Sans', 'font-weight': 800, 'font-size': f1((c.taille ?? 60) * (0.7 + alea(i, 30) * 0.7)), fill: col, 'text-anchor': 'middle' }, g);
        e.textContent = signes[i % signes.length];
        return { e, x: z[0] + alea(i, 31) * (z[2] - z[0]), y: alea(i, 32), v: 0.035 + alea(i, 33) * 0.03, ph: alea(i, 34) * 6 };
      });
      return (T) => {
        for (const m of o) {
          const p = mod(m.y - m.v * T, 1);
          m.e.setAttribute('transform', `translate(${f1(m.x + Math.sin(T * 0.8 + m.ph) * 18)} ${f1(z[1] + p * (z[3] - z[1]))}) rotate(${f1(Math.sin(T * 0.7 + m.ph) * 12)})`);
          m.e.setAttribute('opacity', (Math.sin(p * Math.PI) * (c.opacite ?? 0.38)).toFixed(3));
        }
      };
    },

    // Des ondes qui partent d'un point (un téléphone qui travaille, un appel). { x, y, n, r, couleur }
    ondes(g, c) {
      const n = c.n ?? 3, r = c.r ?? 170, col = coul(c.couleur, 'lavande');
      const o = Array.from({ length: n }, () => s('circle', { cx: c.x, cy: c.y, fill: 'none', stroke: col, 'stroke-width': 6 }, g));
      return (T) => o.forEach((e, i) => { const p = mod(T * 0.4 + i / n, 1); e.setAttribute('r', f1(30 + p * r)); e.setAttribute('opacity', ((1 - p) * 0.4).toFixed(3)); });
    },

    // Des pages de manuscrit qui flottent (des lignes, aucun texte). { n, zone, echelle }
    feuillets(g, c) {
      const n = c.n ?? 3, z = c.zone ?? [560, 420, 1000, 1000], k = c.echelle ?? 0.5;
      const o = Array.from({ length: n }, (_, i) => {
        const gg = s('g', { opacity: 0.5 }, g);
        s('rect', { x: -70, y: -100, width: 140, height: 200, rx: 10, fill: C.pale }, gg);
        for (let j = 0; j < 5; j++) s('rect', { x: -48, y: -70 + j * 30, width: j === 4 ? 56 : 96, height: 8, rx: 4, fill: C.ombre_lavande }, gg);
        return { gg, x: z[0] + alea(i, 35) * (z[2] - z[0]), y: z[1] + alea(i, 36) * (z[3] - z[1]), ph: alea(i, 37) * 6, r: (alea(i, 38) - 0.5) * 30 };
      });
      return (T) => { for (const m of o) m.gg.setAttribute('transform', `translate(${f1(m.x + Math.sin(T * 0.5 + m.ph) * 26)} ${f1(m.y + Math.sin(T * 0.8 + m.ph * 2) * 18)}) rotate(${f1(m.r + Math.sin(T * 0.6 + m.ph) * 7)}) scale(${k})`); };
    },
  };

  // Pose une liste de figurants dans un calque SVG et rend leur mise à jour commune.
  function calque(parent, liste, largeur = 1080, hauteur = 1920, style = '') {
    const svg = s('svg', { width: largeur, height: hauteur, viewBox: `0 0 ${largeur} ${hauteur}`, style: 'position:absolute;left:0;top:0;overflow:hidden;' + style }, null);
    parent.appendChild(svg);
    const majs = ajouter(svg, liste);
    return { svg, maj: (T) => { for (const m of majs) m(T); } };
  }
  function ajouter(parentSvg, liste) {
    return (liste || []).map((c) => {
      const fab = F[c.type];
      if (!fab) throw new Error('figurant inconnu : ' + c.type);
      const g = s('g', c.opacite_groupe !== undefined ? { opacity: c.opacite_groupe } : {}, parentSvg);
      return fab(g, c);
    });
  }
  window.DECORS = { F, calque, ajouter, s, alea, coul, C };
})();
