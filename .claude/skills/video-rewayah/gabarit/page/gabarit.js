'use strict';
// Gabarit vidéo Rewayah : la page reçoit sortie/montage.json (écrit par rendu.cjs) et sait dessiner
// n'importe quelle image de la vidéo : window.image(n). Aucun minuteur, aucune animation CSS.
// Praxis vient de flutter_rendu (une image par image de la vidéo) ; les décors animés de decors.js.
const SOL = 1344; // ligne du sol (voir gabarit.css) : en dessous, la bande des sous-titres (anglais puis arabe)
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
// Les cibles : ce que Praxis peut montrer du doigt ou regarder. Chaque composant déclare les siennes ;
// rendu.cjs les mesure (window.cibles) et en donne les coordonnées à la performance de Praxis.
const ciblesPlan = {};
let planCourant = null;
function cible(nom, element) { (ciblesPlan[planCourant.n] = ciblesPlan[planCourant.n] || {})[nom] = element; }
const outils = { el, lignes, borne, prog, douce, ressort, image: balise, source, SOL, cible };

// ───────── Praxis ─────────
// Toute sa performance (marche, gestes, regard, bouche, vie au repos, halo, ombre) est rendue image par image
// par flutter_rendu depuis le dessin de référence : la page ne fait que poser l'image de l'instant, plein cadre.
function praxis(plan, parent) {
  const im = balise(parent, 'praxis-perf');
  const f0 = Math.round(plan.debut * M.fps), f1 = Math.round(plan.fin * M.fps) - 1;
  maj.push((T, f) => {
    if (!M.perf || T < plan.debut - 0.05 || T > plan.fin + 0.001) return;
    source(im, `/elements/performance/${M.perf}/${String(borne(f, f0, f1)).padStart(5, '0')}.png`);
  });
}

// ───────── Le fond animé d'un plan : des figurants de decors.js, derrière tout ─────────
function fond(plan, parent) {
  const liste = plan.fond ?? (plan.decor === 'fin' ? [{ type: 'lueurs', n: 14 }] : [{ type: 'lueurs' }, { type: 'nuages', y: 520, n: 2, opacite: 0.1, etendue: 500 }]);
  if (!liste || !liste.length) return;
  const c = window.DECORS.calque(parent, liste, 1080, SOL);
  maj.push((T) => { if (T >= plan.debut - 0.05 && T <= plan.fin + 0.3) c.maj(T - plan.debut); }); // temps compté depuis le début du plan
}

// ───────── Le directeur, détouré, en noir et blanc dans une arche violet profond ─────────
// conf : { de, a, vitesse, quand, miroir, cadre: { echelle, dx, dy } }
function directeur(plan, parent) {
  const d = plan.directeur, G = 488, T0 = 560, L = 520;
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
  cible('directeur', photo);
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

// ───────── Le directeur en présence continue : toujours en vue, il change de taille et de place en douceur ─────────
// Une seule arche pour toute la vidéo, sous les plans (Praxis passe devant). Chaque plan donne sa taille :
// "grand" (l'arche du duo), "medaillon" (petite arche en haut à droite, hors des zones masquées), "medaillon_bas" (sur le sol, à droite,
// pour le dernier écran). Le passage de l'une à l'autre dure 0,7 s, en accélérant puis ralentissant : jamais d'apparition sèche.
// L'image est celle de la séquence continue (elements/directeur_alpha, une image par image de la vidéo, écrite par composer_directeur.py).
const L_ARCHE = 520, G_ARCHE = 488, T_ARCHE = 560;
const DISPOSITIONS = {
  grand: { X: G_ARCHE, Y: T_ARCHE, s: 1, rb: 0 },
  medaillon: { X: 850, Y: 145, s: 170 / L_ARCHE, rb: 85 },
  medaillon_bas: { X: 800, Y: SOL - 130 * (SOL - T_ARCHE) / L_ARCHE, s: 130 / L_ARCHE, rb: 0 },
};
const doux = (x) => (x < 0.5 ? 4 * x * x * x : 1 - Math.pow(-2 * x + 2, 3) / 2); // départ et arrivée en douceur
function directeurContinu(scene) {
  const arc = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
  const wrap = el('div', 'dir-wrap', scene);
  Object.assign(wrap.style, { position: 'absolute', left: '0px', top: '0px', width: '1080px', height: '1920px', transformOrigin: `${G_ARCHE}px ${T_ARCHE}px` });
  arc.setAttribute('class', 'arc'); arc.setAttribute('width', 1080); arc.setAttribute('height', 1920);
  arc.style.left = '0'; arc.style.top = '0';
  const cx = G_ARCHE + L_ARCHE / 2, cy = T_ARCHE + L_ARCHE / 2, r = L_ARCHE / 2 + 36, pt = (a) => `${(cx + r * Math.cos(a * Math.PI / 180)).toFixed(1)} ${(cy + r * Math.sin(a * Math.PI / 180)).toFixed(1)}`;
  arc.innerHTML = `<path d="M ${pt(288)} A ${r} ${r} 0 0 1 ${pt(350)}" fill="none" stroke="#DCCAFD" stroke-width="22" stroke-linecap="round"/>`;
  wrap.appendChild(arc);
  const arche = el('div', 'arche', wrap);
  Object.assign(arche.style, { left: G_ARCHE + 'px', top: T_ARCHE + 'px', width: L_ARCHE + 'px', height: (SOL - T_ARCHE) + 'px' });
  const cad = { echelle: 0.62, dx: 0, dy: 0 }, w = 1080 * cad.echelle, hh = 1920 * cad.echelle;
  const ombre = balise(arche, 'ombre'), photo = balise(arche, 'photo');
  for (const [i, dec] of [[ombre, 26], [photo, 0]]) Object.assign(i.style, { width: w + 'px', height: hh + 'px', left: (L_ARCHE / 2 - w * 0.52 + dec) + 'px', top: (70 - 377 * cad.echelle + dec / 3) + 'px' });
  const plans = M.plans;
  const dispo = (p) => DISPOSITIONS[p.directeur_taille] || DISPOSITIONS.medaillon;
  for (const p of plans) { planCourant = p; cible('directeur', photo); }
  maj.push((T, f) => {
    // La disposition : celle du plan courant, atteinte en 0,7 s depuis celle du plan précédent (le mouvement commence 0,1 s avant la coupe).
    const k = Math.max(0, plans.findIndex((p) => T >= p.debut - 0.1 && T < p.fin - 0.1));
    const p = plans[k >= 0 ? k : plans.length - 1], q = k > 0 ? plans[k - 1] : p;
    const a = dispo(q), b = dispo(p), e = k > 0 ? doux(prog(T, p.debut - 0.1, 0.7)) : 1;
    const X = a.X + (b.X - a.X) * e, Y = a.Y + (b.Y - a.Y) * e, sc = a.s + (b.s - a.s) * e, rb = a.rb + (b.rb - a.rb) * e;
    wrap.style.transform = `translate(${(X - G_ARCHE).toFixed(2)}px, ${(Y - T_ARCHE).toFixed(2)}px) scale(${sc.toFixed(4)})`;
    arche.style.borderRadius = `${L_ARCHE / 2}px ${L_ARCHE / 2}px ${rb.toFixed(1)}px ${rb.toFixed(1)}px`;
    arc.style.opacity = borne((sc - 0.5) / 0.3).toFixed(3);
    const n = borne(f + 1, 1, M.nb);
    source(photo, `/elements/directeur_alpha/${num(n)}.png`);
    source(ombre, `/elements/directeur_alpha/${num(n)}.png`);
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
  cible('titre', t);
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
function carte(plan, parent, c, rang) {
  const k = el('div', 'carte' + (c.type === 'citation' ? ' citation' : ''), parent);
  cible(rang ? 'carte' + (rang + 1) : 'carte', k);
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

// ───────── Le dernier écran, « comme sur les films » (directeur, 29/11/2026) ─────────
// La série, le logo officiel (nom complet, français et arabe), les réseaux sociaux tels que les affiches validées
// les donnent (compétence affiches-rewayah : mêmes comptes, mêmes icônes, même ordre), puis le GÉNÉRIQUE DES SOURCES :
// en colonnes, classées par type ; il défile vers le haut quand il ne tient pas, et reste fixe sinon.
const RESEAUX = [
  { icones: ['Facebook', 'Instagram'], compte: '@rewayahacademy' },
  { icones: ['TikTok'], compte: '@rewayah.academy' },
  { icones: ['X'], compte: '@rewayahA48452' },
];
const ICONES = {
  Facebook: 'M232,128a104.16,104.16,0,0,1-91.55,103.26,4,4,0,0,1-4.45-4V152h24a8,8,0,0,0,8-8.53,8.17,8.17,0,0,0-8.25-7.47H136V112a16,16,0,0,1,16-16h16a8,8,0,0,0,8-8.53A8.17,8.17,0,0,0,167.73,80H152a32,32,0,0,0-32,32v24H96a8,8,0,0,0-8,8.53A8.17,8.17,0,0,0,96.27,152H120v75.28a4,4,0,0,1-4.44,4A104.15,104.15,0,0,1,24.07,124.09c2-54,45.74-97.9,99.78-100A104.12,104.12,0,0,1,232,128Z',
  Instagram: 'M176,24H80A56.06,56.06,0,0,0,24,80v96a56.06,56.06,0,0,0,56,56h96a56.06,56.06,0,0,0,56-56V80A56.06,56.06,0,0,0,176,24ZM128,176a48,48,0,1,1,48-48A48.05,48.05,0,0,1,128,176Zm60-96a12,12,0,1,1,12-12A12,12,0,0,1,188,80Zm-28,48a32,32,0,1,1-32-32A32,32,0,0,1,160,128Z',
  TikTok: 'M232,80v40a8,8,0,0,1-8,8,103.25,103.25,0,0,1-48-11.71V156a76,76,0,0,1-152,0c0-36.9,26.91-69.52,62.6-75.88A8,8,0,0,1,96,88v42.69a8,8,0,0,1-4.57,7.23A20,20,0,1,0,120,156V24a8,8,0,0,1,8-8h40a8,8,0,0,1,8,8,48.05,48.05,0,0,0,48,48A8,8,0,0,1,232,80Z',
  X: 'M215,219.85a8,8,0,0,1-7,4.15H160a8,8,0,0,1-6.75-3.71l-40.49-63.63L53.92,221.38a8,8,0,0,1-11.84-10.76l61.77-68L41.25,44.3A8,8,0,0,1,48,32H96a8,8,0,0,1,6.75,3.71l40.49,63.63,58.84-64.72a8,8,0,0,1,11.84,10.76l-61.77,67.95,62.6,98.38A8,8,0,0,1,215,219.85Z',
};
const ORDRE_SOURCES = ['Coran', 'Hadith', 'Ouvrage', 'Livre', 'Étude', 'Article', 'Encyclopédie', 'Site'];
function fin(plan, parent) {
  const c = plan.fin_video || {};
  const s = el('div', 'fin-serie', parent);
  el('div', 'de', s, c.sur ?? 'Une série de Rewayah Academy');
  const bandeSerie = el('div', 'bande', s, M.serie);
  bandeSerie.style.fontSize = Math.min(104, Math.floor(860 / (String(M.serie).length * 0.56))) + 'px'; // un nom de série long ne touche jamais les bords (marge de 90 px au moins)
  if (c.appel) el('div', 'appel', s, c.appel);
  cible('serie', s);
  const logo = balise(parent, 'fin-logo'); cible('logo', logo); logo.src = '/marque/blanc/logo-vertical.svg'; // le logo ne bouge jamais : il apparaît avec le plan
  // Les réseaux : pastille lavande, icône violet profond, le compte à côté. Toujours de gauche à droite.
  const res = el('div', 'fin-reseaux', parent); res.dir = 'ltr';
  const groupe = (r) => {
    const g = el('span', 'reseau', res);
    for (const n of r.icones || []) g.insertAdjacentHTML('beforeend', `<span class="pastille" role="img" aria-label="${n}"><svg width="26" height="26" viewBox="0 0 256 256"><path d="${ICONES[n]}" fill="#4E2983"/></svg></span>`);
    el('span', 'compte', g, r.compte);
  };
  RESEAUX.forEach(groupe);
  groupe({ compte: c.site ?? 'rewayahacademy.com/fr' });
  cible('reseaux', res);
  // Le générique des sources.
  const sources = M.sources || [];
  const gen = el('div', 'generique', parent);
  el('div', 'tete', gen, c.titre_sources ?? 'Sources');
  const cadre = el('div', 'cadre', gen), rouleau = el('div', 'rouleau', cadre);
  const types = [...new Set(sources.map((x) => x.type || 'Source'))].sort((a, b) => ((ORDRE_SOURCES.indexOf(a) + 1) || 99) - ((ORDRE_SOURCES.indexOf(b) + 1) || 99));
  for (const t of types) {
    const rang = el('div', 'rang', rouleau);
    el('div', 'g-type', rang, t);
    const liste = el('div', 'liste', rang);
    for (const x of sources.filter((y) => (y.type || 'Source') === t)) {
      const e = el('div', 'g-source', liste);
      const ti = el('div', 'g-titre', e, x.titre); if (x.ar) { ti.lang = 'ar'; }
      const detail = [x.auteur, x.recueil, x.reference].filter(Boolean).join(' · ');
      if (detail) el('div', 'g-detail', e, detail);
      if (x.url) el('div', 'g-url', e, x.url);
    }
  }
  cible('sources', gen);
  const bande = s.querySelector('.bande');
  const duree = plan.fin - plan.debut;
  let depassement = null;
  maj.push((T) => {
    if (T < plan.debut - 0.05) return;
    const p = douce(prog(T, plan.debut + 0.1, 0.4));
    bande.style.clipPath = `inset(-20px ${((1 - p) * 100).toFixed(1)}% -20px -20px)`;
    res.style.opacity = prog(T, plan.debut + 0.35, 0.3).toFixed(3);
    gen.style.opacity = prog(T, plan.debut + 0.55, 0.3).toFixed(3);
    if (depassement === null && T >= plan.debut && rouleau.scrollHeight > 0) {
      depassement = Math.max(0, rouleau.scrollHeight - cadre.clientHeight);
      cadre.classList.toggle('defile', depassement > 0);
      if (depassement > 0) depassement = Math.max(0, rouleau.scrollHeight - cadre.clientHeight); // avec les marges du défilement
      // Vitesse confortable : 1,2 s d'arrêt au début, 1 s à la fin, le reste pour défiler.
      const v = depassement / Math.max(0.1, duree - 2.2);
      if (depassement > 0 && v > 95) console.warn(`générique des sources trop rapide (${v.toFixed(0)} px/s) : allonger "duree_min" du plan de fin à ${(2.2 + depassement / 75).toFixed(1)} s`);
    }
    const k = prog(T, plan.debut + 1.2, Math.max(0.1, duree - 2.2));
    rouleau.style.transform = `translateY(${(-(depassement || 0) * k).toFixed(1)}px)`;
  });
}

// ───────── Construction ─────────
window.preparer = async function () {
  M = await (await fetch('/sortie/montage.json')).json();
  const scene = document.getElementById('scene');
  el('div', '', scene).id = 'sol';
  if (M.continu) directeurContinu(scene);
  const dernierFin = M.plans.find((p) => p.decor === 'fin');
  const plansDom = {};
  window.plansDom = plansDom;
  for (const p of M.plans) {
    const d = el('div', 'plan', scene);
    planCourant = p;
    plansDom[p.n] = d;
    fond(p, d);
    if (p.decor === 'fin') { fin(p, d); if (p.praxis) praxis(p, d); } else {
      if (p.visuel) {
        const z = el('div', 'visuel', d);
        const fab = window.VISUELS[p.visuel.type];
        if (!fab) throw new Error('visuel inconnu : ' + p.visuel.type);
        const m = fab(z, p.visuel, p, outils);
        if (m) maj.push((T) => { if (T >= p.debut - 0.05 && T <= p.fin + 0.3) m(T); });
      }
      if (p.directeur && !M.continu) directeur(p, d);
      if (p.praxis !== false) praxis(p, d);
      if (p.titre) titre(p, d);
      for (const [i, c] of (p.cartes || []).entries()) carte(p, d, c, i);
    }
    // La caméra : une avancée lente (zoom) et un léger glissement, autour d'un point du sol pour que la ligne du
    // sol ne bouge pas. Par défaut une avancée de 2,5 % ; "camera": false la retire ; jamais sur la carte de fin (le logo ne bouge pas).
    const cam = p.decor === 'fin' || p.camera === false ? null : Object.assign({ zoom: p.n % 2 ? [1, 1.025] : [1.025, 1], dx: [0, 0] }, p.camera || {});
    d.style.transformOrigin = `${cam && cam.centre !== undefined ? cam.centre : 540}px ${SOL}px`;
    maj.push((T) => {
      // Entre deux plans : le sortant s'efface juste avant la coupe, l'entrant monte juste après (jamais deux Praxis à la fois).
      const dernier = p.n === M.plans.length;
      const entre = p.n === 1 ? 1 : prog(T, p.debut, 0.2), sort = dernier ? 1 : 1 - prog(T, p.fin - 0.12, 0.12);
      const o = Math.min(entre, sort);
      d.style.display = T < p.debut - 0.001 || (T >= p.fin - 0.001 && !dernier) ? 'none' : 'block';
      d.style.opacity = o.toFixed(3);
      let tr = `translateY(${((1 - douce(entre)) * 22).toFixed(1)}px)`;
      if (cam) { const k = prog(T, p.debut, p.fin - p.debut), e = k * k * (3 - 2 * k); tr += ` translateX(${(cam.dx[0] + (cam.dx[1] - cam.dx[0]) * e).toFixed(2)}px) scale(${(cam.zoom[0] + (cam.zoom[1] - cam.zoom[0]) * e).toFixed(5)})`; }
      d.style.transform = tr;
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
  // Sous-titres : l'anglais d'abord (piste principale, mot à mot), l'arabe en seconde ligne (phrase entière, de droite à gauche).
  const st = el('div', '', scene); st.id = 'st';
  const lignesSt = M.sousTitres.map((s) => {
    const l = el('div', 'ligne', st); l.style.display = 'none';
    return { s, l, mots: s.mots.map((w) => ({ w, e: el('span', 'mot', l, w.m) })) };
  });
  const stAr = el('div', '', scene); stAr.id = 'st-ar'; stAr.lang = 'ar'; stAr.dir = 'rtl';
  const lignesAr = (M.sousTitresAr || []).map((s) => { const l = el('div', 'ligne', stAr); l.textContent = s.texte; l.style.display = 'none'; return { s, l }; });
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
    for (const { s, l } of lignesAr) {
      const actif = T >= s.debut - 1e-6 && T < s.fin - 1e-6;
      l.style.display = actif ? 'block' : 'none';
      if (actif) l.style.opacity = Math.min(prog(T, s.debut, 0.15), 1).toFixed(3);
    }
  });
  await document.fonts.ready;
  await Promise.all([...document.images].filter((i) => i.src).map((i) => i.decode().catch(() => {})));
  // Une ligne de sous-titre trop large pour sa zone se voit ici, pas sur le téléphone du spectateur.
  for (const { l, s } of lignesSt) { l.style.display = 'block'; if (l.scrollWidth > 850) console.warn('sous-titre trop large : ' + s.mots.map((w) => w.m).join(' ')); l.style.display = 'none'; }
  for (const { l, s } of lignesAr) { l.style.display = 'block'; if (l.scrollWidth > 850) console.warn('sous-titre arabe trop large (le couper en deux segments) : ' + s.texte); l.style.display = 'none'; }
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

// Où sont les cibles de chaque plan (centre, en pixels de l'image), mesurées quand tout est en place.
window.cibles = async function () {
  const r = {};
  for (const p of M.plans) {
    await window.image(Math.max(0, Math.round((p.fin - 0.2) * M.fps)));
    const d = window.plansDom[p.n], avant = d.style.transform;
    d.style.transform = 'none'; // sans la caméra ni l'entrée : la place de repos
    r[p.n] = {};
    for (const [nom, e] of Object.entries(ciblesPlan[p.n] || {})) {
      const b = e.getBoundingClientRect();
      r[p.n][nom] = { x: Math.round(b.left + b.width / 2), y: Math.round(b.top + b.height / 2), gauche: Math.round(b.left), droite: Math.round(b.right), haut: Math.round(b.top), bas: Math.round(b.bottom) };
    }
    d.style.transform = avant;
  }
  await window.image(0);
  return r;
};
window.definirPerformance = function (id) { M.perf = id; };
