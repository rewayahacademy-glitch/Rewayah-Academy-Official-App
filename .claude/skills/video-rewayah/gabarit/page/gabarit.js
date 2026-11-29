'use strict';
// Gabarit vidéo Rewayah : la page reçoit sortie/montage.json (écrit par rendu.cjs) et sait dessiner
// n'importe quelle image de la vidéo : window.image(n). Aucun minuteur, aucune animation CSS.
const SOL = 1404; // ligne du sol (voir gabarit.css)
let M = null;
const maj = []; // fonctions (T en secondes, numéro d'image) appelées à chaque image
const aCharger = new Set();

const borne = (x, a = 0, b = 1) => Math.max(a, Math.min(b, x));
const prog = (T, t0, d) => borne((T - t0) / d);
const douce = (x) => 1 - Math.pow(1 - x, 3); // décélération : tout arrive vite et se pose
const ressort = (x) => 1 + 2.3 * Math.pow(x - 1, 3) + 1.3 * Math.pow(x - 1, 2); // dépasse un peu, puis se pose
function el(tag, cls, parent, texte) {
  const e = document.createElement(tag);
  if (cls) e.className = cls;
  if (texte !== undefined) lignes(e, texte);
  if (parent) parent.appendChild(e);
  return e;
}
// Le texte du scénario n'est jamais du HTML : « \n » fait un retour, « *mot* » met en gras.
function lignes(e, texte) {
  String(texte).split('\n').forEach((l, i) => {
    if (i) e.appendChild(document.createElement('br'));
    l.split(/(\*[^*]+\*)/).forEach((m) => {
      if (/^\*[^*]+\*$/.test(m)) { const b = document.createElement('b'); b.textContent = m.slice(1, -1); e.appendChild(b); } else if (m) e.appendChild(document.createTextNode(m));
    });
  });
}
function balise(parent, cls) { const i = el('img', cls, parent); i.decoding = 'sync'; return i; }
function source(i, url) { if (i.dataset.u !== url) { i.dataset.u = url; i.src = url; aCharger.add(i); } }
const num = (n) => String(n).padStart(4, '0');
const outils = { el, lignes, borne, prog, douce, ressort, image: balise, source, SOL };

// ───────── Praxis ─────────
// conf : { x, largeur, entree, sortie, expressions: [{quand, expression}], halo }
function praxis(plan, parent) {
  const defaut = { duo: { x: 250, largeur: 500 }, praxis: { x: 540, largeur: 760 }, visuel: { x: 196, largeur: 340 }, fin: { x: 540, largeur: 300 } }[plan.decor] || { x: 250, largeur: 500 };
  const c = Object.assign({}, defaut, plan.praxis || {});
  const l = c.largeur, sol = (c.sol ?? SOL + 16), h = l * 1028 / 1024, pied = l * 1002 / 1024;
  if (c.halo !== false) { const ha = el('div', 'praxis-halo', parent); const d = l * 1.5; const haut = sol - l * 0.43 - d / 2; Object.assign(ha.style, { left: (c.x - d / 2) + 'px', top: haut + 'px', width: d + 'px', height: d + 'px', clipPath: `inset(0 0 ${Math.max(0, haut + d - SOL)}px 0)` }); } // la lumière s'arrête au sol
  const om = el('div', 'praxis-ombre', parent);
  Object.assign(om.style, { left: (c.x - l * 0.27) + 'px', top: (sol - l * 0.02) + 'px', width: l * 0.54 + 'px', height: l * 0.05 + 'px' });
  const boite = el('div', 'praxis', parent);
  Object.assign(boite.style, { left: (c.x - l / 2) + 'px', top: (sol - pied) + 'px', width: l + 'px', height: h + 'px' });
  const im = balise(boite);
  const evts = (c.expressions || []).slice().sort((a, b) => a.quand - b.quand);
  maj.push((T, f) => {
    if (T < plan.debut - 0.05 || T > plan.fin + 0.3) return;
    const niveau = M.bouche[Math.min(f, M.bouche.length - 1)] || 0;
    const parle = niveau > 0 && M.paroles.some(([a, b]) => T >= a - 0.05 && T <= b + 0.15);
    // Expression en cours : la dernière commandée, tenue jusqu'à la prochaine prise de parole.
    let ev = null;
    for (const e of evts) if (e.quand <= T) ev = e;
    if (ev && ev.expression !== 'neutre') {
      const reprise = M.paroles.find(([a]) => a >= ev.quand + 0.15);
      if (ev.jusqua === undefined && reprise && T >= reprise[0]) ev = null;
      else if (ev.jusqua !== undefined && T >= ev.quand + ev.jusqua) ev = null;
    } else ev = null;
    let url;
    if (ev && !parle) {
      const n = M.clips[ev.expression] || 1;
      url = `/elements/praxis/${ev.expression}/${num(Math.min(n, Math.floor((T - ev.quand) * M.fps) + 1))}.png`;
    } else {
      // Repos et parole partagent la même pose : la bouche suit la voix, les yeux clignent toutes les 3,1 s.
      const ph = Math.floor((((T + 1.7) % 3.1) + 3.1) % 3.1 * M.fps);
      const clin = ph < 4 ? [1, 2, 2, 1][ph] : 0;
      url = `/elements/praxis/bouche/o${parle ? niveau : 0}_c${clin}.png`;
    }
    source(im, url);
    const respire = 1 + 0.012 * Math.sin((T * 2 * Math.PI) / 3.2);
    let ech = 1, op = 1;
    if (c.entree) { const p = prog(T, plan.debut, 0.45); ech = 0.72 + 0.28 * ressort(p); op = prog(T, plan.debut, 0.18); }
    if (c.sortie) { const p = prog(T, plan.fin - 0.3, 0.3); ech *= 1 - 0.25 * p * p; op *= 1 - p; }
    const saut = parle ? -niveau * 0.7 : 0;
    boite.style.transform = `translateY(${saut.toFixed(2)}px) scale(${ech.toFixed(4)}, ${(ech * respire).toFixed(4)})`;
    boite.style.opacity = op.toFixed(3);
    om.style.opacity = op.toFixed(3);
  });
}

// ───────── Le directeur, détouré, en noir et blanc dans une arche violet profond ─────────
// conf : { de, a, vitesse, quand, miroir, cadre: { echelle, dx, dy } }
function directeur(plan, parent) {
  const d = plan.directeur, G = 488, T0 = 600, L = 520;
  const arc = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
  arc.setAttribute('class', 'arc'); arc.setAttribute('width', 1080); arc.setAttribute('height', 1920);
  arc.style.left = '0'; arc.style.top = '0';
  const cx = G + L / 2, cy = T0 + L / 2, r = L / 2 + 36, pt = (a) => `${(cx + r * Math.cos(a * Math.PI / 180)).toFixed(1)} ${(cy + r * Math.sin(a * Math.PI / 180)).toFixed(1)}`;
  arc.innerHTML = `<path d="M ${pt(288)} A ${r} ${r} 0 0 1 ${pt(350)}" fill="none" stroke="#DCCAFD" stroke-width="22" stroke-linecap="round"/>`;
  parent.appendChild(arc);
  const arche = el('div', 'arche', parent);
  Object.assign(arche.style, { left: G + 'px', top: T0 + 'px', width: L + 'px', height: (SOL - T0) + 'px', borderRadius: `${L / 2}px ${L / 2}px 0 0` });
  const cad = Object.assign({ echelle: 0.62, dx: 0, dy: 0 }, d.cadre || {});
  const w = 1080 * cad.echelle, hh = 1920 * cad.echelle;
  const ombre = balise(arche, 'ombre'), photo = balise(arche, 'photo');
  for (const [i, dec] of [[ombre, 26], [photo, 0]]) {
    Object.assign(i.style, { width: w + 'px', height: hh + 'px', left: (L / 2 - w * 0.52 + cad.dx + dec) + 'px', top: (70 - 377 * cad.echelle + cad.dy + dec / 3) + 'px' });
    if (d.miroir) i.style.transform = 'scaleX(-1)';
  }
  const trait = arc.firstChild, long = trait.getTotalLength();
  trait.style.strokeDasharray = long;
  maj.push((T) => {
    if (T < plan.debut - 0.05 || T > plan.fin + 0.3) return;
    const t = borne(d.de + Math.max(0, T - d.quand) * d.vitesse, d.de, d.a);
    const n = borne(Math.round(t * M.fps) + 1, 1, M.nbDir);
    source(photo, `/elements/directeur_alpha/${num(n)}.png`);
    source(ombre, `/elements/directeur_alpha/${num(n)}.png`);
    trait.style.strokeDashoffset = plan.n === 1 ? 0 : long * (1 - douce(prog(T, plan.debut + 0.1, 0.5)));
  });
}

// ───────── Titre en deux graisses ─────────
// conf : { fin, fort, quand, souligne, haut, petit }
function titre(plan, parent) {
  const c = plan.titre;
  const t = el('div', 'titre' + (c.petit ? ' petit' : ''), parent);
  t.style.top = (c.haut ?? 330) + 'px';
  if (c.largeur) t.style.width = c.largeur + 'px';
  if (c.fin) el('div', 'fin', t, c.fin);
  let trait = null, long = 0;
  if (c.fort) {
    const f = el('div', 'fort', t, c.fort);
    if (c.souligne !== false) {
      f.insertAdjacentHTML('beforeend', '<svg viewBox="0 0 400 22" preserveAspectRatio="none"><path d="M4 12 Q 29 0 54 12 T 104 12 T 154 12 T 204 12 T 254 12 T 304 12 T 354 12 T 396 12" fill="none" stroke="#DCCAFD" stroke-width="8" stroke-linecap="round" vector-effect="non-scaling-stroke"/></svg>');
      trait = f.querySelector('path'); long = trait.getTotalLength() * 3; trait.style.strokeDasharray = long;
    }
  }
  const q = c.quand ?? plan.debut;
  maj.push((T) => {
    const p = douce(prog(T, q, 0.35));
    t.style.opacity = p.toFixed(3);
    t.style.transform = `translateX(${((1 - p) * -36).toFixed(1)}px) rotate(-2deg)`;
    if (trait) trait.style.strokeDashoffset = long * (1 - douce(prog(T, q + 0.3, 0.45)));
  });
}

// ───────── Cartes : fait sourcé, citation ─────────
// conf : { type: "fait" | "citation", quand, sur, texte, source, ar, position: "haut"|"milieu"|"bas", gauche, haut, largeur }
function carte(plan, parent, c) {
  const k = el('div', 'carte' + (c.type === 'citation' ? ' citation' : ''), parent);
  const avecPraxis = plan.decor === 'visuel' && plan.praxis !== false;
  const gauche = c.gauche ?? ((c.position ?? 'bas') === 'bas' && avecPraxis ? 384 : 96), largeur = c.largeur ?? (gauche === 384 ? 540 : 820);
  Object.assign(k.style, { left: gauche + 'px', width: largeur + 'px' });
  if (c.haut !== undefined) k.style.top = c.haut + 'px';
  else if ((c.position ?? 'bas') === 'bas') k.style.bottom = (1920 - SOL + 36) + 'px';
  else k.style.top = (c.position === 'haut' ? 340 : 760) + 'px';
  if (c.sur) el('div', 'sur', k, c.sur);
  if (c.type === 'citation' && c.ar) { const a = el('div', 'ar', k, c.ar); a.lang = 'ar'; }
  if (c.texte) el('div', 'texte', k, c.texte);
  if (c.source) el('div', 'source', k, c.source);
  const q = c.quand ?? plan.debut + 0.3;
  maj.push((T) => {
    const p = douce(prog(T, q, 0.32));
    k.style.opacity = p.toFixed(3);
    k.style.transform = `translateY(${((1 - p) * 44).toFixed(1)}px) rotate(-2deg)`;
  });
}

// ───────── Fin de vidéo : la série, la marque, la mention ─────────
function fin(plan, parent) {
  const c = plan.fin_video || {};
  const s = el('div', 'fin-serie', parent); s.style.top = '330px';
  el('div', 'de', s, c.sur ?? 'Une série de Rewayah Academy');
  el('div', 'bande', s, M.serie);
  if (c.appel) el('div', 'appel', s, c.appel);
  const logo = balise(parent, 'fin-logo'); logo.src = '/marque/blanc/logo-vertical.svg'; // le logo ne bouge jamais : il apparaît avec le plan
  el('div', 'fin-mention', parent, c.mention ?? 'Praxis est une IA. Sa voix est générée par une IA.\nrewayahacademy.com');
  const bande = s.querySelector('.bande');
  maj.push((T) => {
    const p = douce(prog(T, plan.debut + 0.1, 0.4));
    bande.style.clipPath = `inset(-20px ${((1 - p) * 100).toFixed(1)}% -20px -20px)`;
  });
}

// ───────── Construction ─────────
window.preparer = async function () {
  M = await (await fetch('/sortie/montage.json')).json();
  const scene = document.getElementById('scene');
  el('div', '', scene).id = 'sol';
  const dernierFin = M.plans.find((p) => p.decor === 'fin');
  for (const p of M.plans) {
    const d = el('div', 'plan', scene);
    if (p.decor === 'fin') { fin(p, d); if (p.praxis) praxis(p, d); } else {
      if (p.visuel) {
        const z = el('div', 'visuel', d);
        const fab = window.VISUELS[p.visuel.type];
        if (!fab) throw new Error('visuel inconnu : ' + p.visuel.type);
        const m = fab(z, p.visuel, p, outils);
        if (m) maj.push(m);
      }
      if (p.directeur) directeur(p, d);
      if (p.praxis !== false) praxis(p, d);
      if (p.titre) titre(p, d);
      for (const c of p.cartes || []) carte(p, d, c);
    }
    maj.push((T) => {
      // Entre deux plans : le sortant s'efface juste avant la coupe, l'entrant monte juste après (jamais deux Praxis à la fois).
      const dernier = p.n === M.plans.length;
      const entre = p.n === 1 ? 1 : prog(T, p.debut, 0.2), sort = dernier ? 1 : 1 - prog(T, p.fin - 0.12, 0.12);
      const o = Math.min(entre, sort);
      d.style.display = T < p.debut - 0.001 || (T >= p.fin - 0.001 && !dernier) ? 'none' : 'block';
      d.style.opacity = o.toFixed(3);
      d.style.transform = `translateY(${((1 - douce(entre)) * 22).toFixed(1)}px)`;
    });
  }
  // Générique d'une seconde : le symbole, la bande de la série, le numéro. Il se pose pendant l'accroche.
  const serie = el('div', '', scene); serie.id = 'serie';
  const sym = balise(serie); sym.src = '/marque/blanc/symbole-plein.svg';
  const bande = el('div', 'bande', serie, M.serie);
  const numero = el('div', 'num', serie, M.numero || '');
  const mention = el('div', '', scene, M.mention_ia ?? 'Praxis · voix générée par IA'); mention.id = 'mention';
  const tFin = dernierFin ? dernierFin.debut : Infinity;
  maj.push((T) => {
    const part = 1 - prog(T, tFin - 0.05, 0.2);
    const p = douce(prog(T, 0.1, 0.5));
    serie.style.opacity = part.toFixed(3);
    bande.style.clipPath = `inset(-12px ${((1 - p) * 100).toFixed(1)}% -12px -12px)`;
    numero.style.opacity = prog(T, 0.6, 0.3).toFixed(3);
    mention.style.opacity = (prog(T, 0.7, 0.3) * part).toFixed(3);
  });
  // Sous-titres anglais mot à mot.
  const st = el('div', '', scene); st.id = 'st';
  const lignesSt = M.sousTitres.map((s) => {
    const l = el('div', 'ligne', st); l.style.display = 'none';
    return { s, l, mots: s.mots.map((w) => ({ w, e: el('span', 'mot', l, w.m) })) };
  });
  maj.push((T) => {
    for (const { s, l, mots } of lignesSt) {
      const actif = T >= s.debut - 1e-6 && T < s.fin - 1e-6;
      l.style.display = actif ? 'block' : 'none';
      if (!actif) continue;
      for (const [i, { w, e }] of mots.entries()) {
        const suiv = mots[i + 1];
        e.className = 'mot' + (T >= w.debut && (!suiv || T < suiv.w.debut) ? ' vif' : T >= w.debut ? ' dit' : '');
      }
    }
  });
  await document.fonts.ready;
  await Promise.all([...document.images].filter((i) => i.src).map((i) => i.decode().catch(() => {})));
  // Une ligne de sous-titre trop large pour sa zone se voit ici, pas sur le téléphone du spectateur.
  for (const { l, s } of lignesSt) { l.style.display = 'block'; if (l.scrollWidth > 850) console.warn('sous-titre trop large : ' + s.mots.map((w) => w.m).join(' ')); l.style.display = 'none'; }
  await window.image(0);
};

window.image = async function (f) {
  const T = f / M.fps;
  for (const m of maj) m(T, f);
  const att = [...aCharger].map((i) => i.decode().catch(() => console.warn('image illisible : ' + i.dataset.u)));
  aCharger.clear();
  await Promise.all(att);
  await new Promise((ok) => requestAnimationFrame(() => requestAnimationFrame(ok)));
};
