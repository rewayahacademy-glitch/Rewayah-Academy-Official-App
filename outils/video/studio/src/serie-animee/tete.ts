/**
 * Mini-série animée : la tête. Un empilement de tranches (largeur, profondeur) qu'on tourne vraiment : le visage glisse sur la surface.
 * Principe repris de `composants/Presentateur.tsx` (22/12/2026), dessin refait : grands yeux, paupières, joues, rire qui ouvre tout le visage.
 * Tout sort en texte SVG, dans le repère de la tête (0, 0 = entre les oreilles).
 */
import { borne, courbe, entre, lentille, lisse, melange, mix, n1, Pt, RAD, table, tourne } from "./maths";

export type Morpho = {
  /** Demi-largeur, hauteur du point le plus large, haut (négatif), bas (positif). */
  l: number; yL: number; h: number; b: number;
  /** Rondeur du crâne et de la mâchoire (2 ovale, 3 carré). */
  eH: number; eB: number;
  /** Joues : renflement et hauteur. */
  joue: number; yJ: number;
  /** De combien la mâchoire avance. */
  avance: number;
  oeil: { x: number; y: number; l: number; h: number; r: number };
  sourcil: { y: number; ep: number; l: number };
  nez: { y: number; l: number };
  bouche: { y: number; l: number; ep: number };
};

export type Peau = { base: string; ombre: string; lumiere: string; joue: string; levreH: string; levreB: string };

export type Visage = {
  /** Ouverture des yeux (1 normale, 1,4 stupeur, 0 fermés) ; `oeilD` ferme un seul œil (+ celui de droite à l'écran, − l'autre). */
  oeil: number; oeilD: number;
  /** Les yeux fermés en arc du rire (0 à 1). `lourd` : la paupière tombe (0 à 1). `coin` : −1 colère, +1 tristesse. */
  rieur: number; lourd: number; coin: number;
  iris: number; rx: number; ry: number;
  /** Sourcils : levés (−1 à 1,4) à gauche et à droite de l'écran, froncés, inquiets. */
  sg: number; sd: number; fronce: number; inquiet: number;
  /** Bouche : courbe (−1 à 1), ouverture (0 à 1,4), largeur, dents du haut et du bas, décalage (sourire en coin), joues gonflées. */
  c: number; o: number; l: number; dents: number; dentsB: number; dec: number; joue: number;
  rouge: number; larme: number; sueur: number;
};
export type Bouche = { ouvre: number; large: number; ferme: number };
export const MUET: Bouche = { ouvre: 0, large: 1, ferme: 0 };

export const creerTete = (M: Morpho, lacet: number, tangage: number, machoire: number) => {
  const th = lacet * RAD, c = Math.cos(th), s = Math.sin(th), sp = Math.sin(tangage * RAD);
  const HAUT = M.h, BAS = M.b;
  const demi = (Y: number) => {
    const y = borne(Y, HAUT, BAS);
    const base = y < M.yL
      ? M.l * Math.pow(Math.max(0, 1 - Math.pow((M.yL - y) / (M.yL - HAUT), M.eH)), 1 / M.eH)
      : M.l * Math.pow(Math.max(0, 1 - Math.pow((y - M.yL) / (BAS - M.yL), M.eB)), 1 / M.eB);
    return base + M.joue * Math.exp(-(((y - M.yJ) / 34) ** 2)) * borne((BAS - y) / 30);
  };
  const centre = table([[HAUT, -8], [-28, -8], [30, -2], [70, 0.45 * M.avance], [100, 0.8 * M.avance], [140, M.avance], [172, M.avance * 1.06]]);
  const profond = table([[HAUT, 0.95], [-28, 0.94], [30, 0.9], [70, 0.7], [100, 0.58], [140, 0.46], [172, 0.4]]);
  const descend = (Y: number) => (Y > 48 ? machoire * 20 * Math.min(1, (Y - 48) / (BAS - 48)) : 0);
  const fond = (Y: number) => profond(Y) * demi(Y);
  const bord = (Y: number, cote: number) => { const a = demi(Y), d = fond(Y); return centre(Y) * s + cote * Math.sqrt(a * a * c * c + d * d * s * s); };
  const yTranche = (Y: number) => Y + descend(Y) - (centre(Y) + 0.35 * fond(Y)) * sp;
  const p3 = (X: number, Y: number, Z: number): Pt => ({ x: X * c + Z * s, y: Y + descend(Y) - Z * sp });
  const z = (X: number, Y: number) => { const r = borne(X / Math.max(1, demi(Y)), -1, 1); return centre(Y) + fond(Y) * Math.sqrt(1 - r * r); };
  const p = (X: number, Y: number, leve = 0): Pt => p3(X, Y, z(X, Y) + leve);
  /** Comme `p`, mais un point passé derrière l'horizon s'arrête sur le contour. */
  const pv = (X: number, Y: number, leve = 0): Pt => {
    const a = Math.max(1, demi(Y)), q = (c * a) / Math.max(0.001, Math.abs(s) * fond(Y)), h = (a * q) / Math.sqrt(1 + q * q);
    const passe = s >= 0 ? X > h : X < -h;
    return p(s >= 0 ? Math.min(X, h) : Math.max(X, -h), Y, leve + (passe ? 4 + Math.min(10, Math.abs(Math.abs(X) - h) * 0.6) : 0));
  };
  const ech = (X: number, Y: number) => {
    const a = Math.max(1, demi(Y)), r = borne(X / a, -0.97, 0.97);
    return Math.max(0.26, c - (s * fond(Y) * r) / (a * Math.sqrt(1 - r * r)));
  };
  const N = 26, droite: (Pt & { Y: number })[] = [], gauche: (Pt & { Y: number })[] = [];
  for (let i = 0; i <= N; i++) {
    const Y = (HAUT + BAS) / 2 - ((BAS - HAUT) / 2) * Math.cos((Math.PI * i) / N);
    droite.push({ x: bord(Y, 1), y: yTranche(Y), Y });
    gauche.push({ x: bord(Y, -1), y: yTranche(Y), Y });
  }
  const contour = courbe([...droite, ...gauche.slice(1, N).reverse()], true);
  return { M, c, s, sp, lacet, tangage, machoire, p, pv, p3, ech, bord, yTranche, contour, droite, gauche, demi };
};
export type Tete = ReturnType<typeof creerTete>;

const GOSIER = "#3A1218", LANGUE = "#C4606A", DENT = "#FFFBF4", BLANC = "#FFFDF8", CIL = "#1E1420";

/** Un œil. `cote` −1 : à gauche de l'écran. `loupe` : grossi par des lunettes épaisses. */
export const oeil = (T: Tete, P: Peau, cote: number, v: Visage, cligne: number, femme: boolean, id: string, loupe = 1): string => {
  const E = T.M.oeil, X = cote * E.x, o = T.p(X, E.y, 1), sx = T.ech(X, E.y);
  const l = E.l * loupe, h = E.h * loupe;
  const propre = borne(v.oeil - Math.max(0, v.oeilD * cote) - (v.oeil > 0.12 ? 0 : 0), 0, 1.6) * (1 - cligne);
  const pas = [-1, -0.86, -0.62, -0.32, 0, 0.32, 0.62, 0.86, 1];
  const penche = (q: number) => cote * q * (v.coin * 5.5 - (femme ? 2.4 : 1.2));
  const plein = Math.min(1, propre), grand = Math.max(0, propre - 1);
  // La courbe des paupières closes : vers le bas quand on dort, en arc quand on rit.
  const clos = (q: number) => mix(h * 0.34 * (1 - q * q), h * (0.5 - 0.95 * (1 - q * q)), v.rieur) + penche(q);
  const hautO = (q: number) => -h * (1 + grand * 0.55) * (1 - v.lourd * 0.62) * Math.pow(1 - Math.pow(Math.abs(q), 2.3), 0.72) + v.lourd * h * 0.06 + penche(q) + Math.max(0, -v.coin) * h * 0.34 * (0.5 - cote * q * 0.5);
  const basO = (q: number) => h * (0.62 + grand * 0.35) * (1 - v.rieur * 0.72) * Math.pow(1 - q * q, 0.8) - v.rieur * h * 0.12 + penche(q);
  const k = Math.pow(plein, 0.85);
  const haut = pas.map((q) => ({ x: q * l, y: mix(clos(q), hautO(q), k) })), bas = pas.map((q) => ({ x: q * l, y: Math.max(mix(clos(q), basO(q), k), mix(clos(q), hautO(q), k)) }));
  const orbite = pas.map((q) => ({ x: q * l * 1.03, y: -h * (1.04 + grand * 0.6) * Math.pow(1 - Math.pow(Math.abs(q), 2.4), 0.7) + penche(q) - 1 }));
  const forme = lentille(haut, bas), r = E.r * loupe * v.iris;
  const ix = borne(v.rx, -1.4, 1.4) * l * 0.36, iy = borne(v.ry, -1.4, 1.4) * h * 0.36 + (v.rieur > 0.3 ? -2 : 0) + v.lourd * 2;
  // Le bord des cils : plus épais au milieu, avec une petite pointe dehors pour une femme.
  const ep = femme ? 5.2 : 4.2, trait = pas.map((q, i) => ({ x: haut[i].x, y: haut[i].y - ep * (0.35 + 0.65 * (1 - q * q)) - (femme && cote * q > 0.8 ? 2 : 0) }));
  const pointe = cote * (l + (femme ? 8 : 2.5)), bout = { x: pointe, y: haut[cote > 0 ? 8 : 0].y - (femme ? 7 : 1.5) };
  const cils = cote > 0 ? lentille([...trait, bout], [...haut, bout]) : lentille([bout, ...trait], [bout, ...haut]);
  const pliY = -h * (1.12 + grand * 0.55) - 5;
  return `<g transform="translate(${n1(o.x)} ${n1(o.y)}) scale(${n1(sx * 100) / 100} 1)">`
    + `<path d="${lentille(orbite, haut)}" fill="${melange(P.base, P.ombre, 0.45)}"/>`
    + (k > 0.04 ? `<clipPath id="${id}o"><path d="${forme}"/></clipPath><g clip-path="url(#${id}o)"><path d="${forme}" fill="${BLANC}"/>`
      + `<g transform="translate(${n1(ix)} ${n1(iy)})"><circle r="${n1(r)}" fill="#4A2A1A"/><circle r="${n1(r * 0.82)}" cy="${n1(r * 0.16)}" fill="#6E4326"/><circle r="${n1(r * 0.56)}" fill="#160C10"/>`
      + `<circle cx="${n1(-r * 0.34)}" cy="${n1(-r * 0.4)}" r="${n1(r * 0.32)}" fill="#FFF"/><circle cx="${n1(r * 0.38)}" cy="${n1(r * 0.36)}" r="${n1(r * 0.14)}" fill="#FFF" opacity=".8"/></g>`
      + `<path d="${courbe(haut.map((q) => ({ x: q.x, y: q.y + 3 })))}" stroke="#4E2983" stroke-opacity=".28" stroke-width="7" fill="none"/>`
      + (v.larme > 0.05 ? `<path d="${courbe(bas.map((q) => ({ x: q.x, y: q.y - 2.5 })))}" stroke="#FFF" stroke-opacity="${n1(v.larme * 0.9)}" stroke-width="5" fill="none"/>` : "") + `</g>` : "")
    + `<path d="${cils}" fill="${CIL}" stroke="${CIL}" stroke-width="1.6" stroke-linejoin="round"/>`
    + `<path d="M${n1(-l * 0.86)} ${n1(pliY + 9 + penche(-1))}Q0 ${n1(pliY - 7)} ${n1(l * 0.86)} ${n1(pliY + 9 + penche(1))}" stroke="${P.ombre}" stroke-width="2.8" stroke-linecap="round" fill="none" opacity="${n1(0.75 * (1 - v.lourd * 0.4))}"/>`
    + (v.rieur > 0.4 || (propre < 1 && v.rieur > 0.15) ? `<path d="M${n1(-l * 0.7)} ${n1(h * 0.78)}Q0 ${n1(h * 1.12)} ${n1(l * 0.7)} ${n1(h * 0.78)}" stroke="${P.ombre}" stroke-width="2.6" stroke-linecap="round" fill="none" opacity="${n1(v.rieur * 0.55)}"/>` : "")
    + `</g>`;
};

export const sourcil = (T: Tete, cote: number, v: Visage, couleur: string, force: number, femme: boolean): string => {
  const S = T.M.sourcil, x0 = T.M.oeil.x, leve = ((cote < 0 ? v.sg : v.sd) + force * 0.1) * 21;
  const haut: Pt[] = [], bas: Pt[] = [];
  [0, 0.3, 0.64, 1].forEach((u, i) => {
    const arc = [0, -8, -9.5, 0][i];
    const X = cote * (x0 + (u - 0.5) * 2 * S.l - v.fronce * 6 * (1 - u)), Y = S.y + arc - leve - v.inquiet * 15 * Math.pow(1 - u, 1.4) + v.inquiet * 7 * u + v.fronce * 15 * (1 - u) - v.fronce * 4 * u;
    const e = (S.ep / 2) * (femme ? [0.8, 1, 0.8, 0.3][i] : [0.85, 1.05, 0.9, 0.45][i]);
    haut.push(T.pv(X, Y - e, 2)); bas.push(T.pv(X, Y + e, 2));
  });
  return `<path d="${lentille(haut, bas)}" fill="${couleur}" stroke="${couleur}" stroke-width="2.4" stroke-linejoin="round"/>`;
};

export const nez = (T: Tete, P: Peau, plisse: number): string => {
  const { y, l } = T.M.nez, sn = Math.tanh(T.lacet / 9 - 0.3), leve = plisse * 3;
  const ailes = [T.p(-l, y - 8 - leve, 3), T.p(-l * 0.86, y + 2 - leve, 9), T.p(-l * 0.4, y + 3 - leve * 0.5, 16), T.p(0, y + 7, 19), T.p(l * 0.4, y + 3 - leve * 0.5, 16), T.p(l * 0.86, y + 2 - leve, 9), T.p(l, y - 8 - leve, 3)];
  const bout = T.p(0, y - 7, 18), arete = [T.p(sn * 4, y - 50, 3), T.p(sn * 7, y - 28, 9), T.p(sn * l * 0.72, y - 7, 9)];
  return `<ellipse cx="${n1(bout.x)}" cy="${n1(bout.y)}" rx="${n1(l * 0.62)}" ry="${n1(l * 0.5)}" fill="${P.lumiere}" opacity=".55"/>`
    + `<g fill="none" stroke="${P.ombre}" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"><path d="${courbe(ailes)}"/><path d="${courbe(arete)}" opacity="${n1(0.75 * Math.abs(sn))}"/></g>`;
};

/** La bouche. Rend le dessin, et de quoi poser une moustache. */
export const bouche = (T: Tete, P: Peau, v: Visage, b: Bouche, femme: boolean, id: string) => {
  const M = T.M.bouche, Ym = M.y, e = Math.max(0, v.o);
  const ouvre = borne((e + b.ouvre * (1 - 0.55 * Math.min(1, e))) * (1 - b.ferme), 0, 1.5);
  const rond = borne((1 - b.large * Math.min(1, v.l)) / 0.6), w = borne(M.l * v.l * b.large, M.l * 0.34, M.l * 1.55);
  const fv = b.ferme * borne(b.ouvre * 5), cv = v.c * (1 - 0.55 * rond);
  const rire = borne(cv) * borne(ouvre - 0.25);
  const yc = -cv * M.l * 0.3 + ouvre * 2 - rire * 7, y0 = cv * 3.4 - ouvre * 5 - rire * 3, vide = ouvre * M.l * 1.12 + fv * 5, dx = v.dec * M.l * 0.34;
  const serre = 1 - 0.35 * b.ferme * (1 - fv);
  const eh = (femme ? 8.8 : 6.6) * M.ep * serre * (1 + 0.25 * rond) * (1 - rire * 0.3), eb = (femme ? 12.8 : 9.8) * M.ep * serre * (1 + 0.2 * rond) * (1 - rire * 0.25);
  const pas = [-1, -0.9, -0.72, -0.5, -0.25, 0, 0.25, 0.5, 0.72, 0.9, 1];
  const biais = (q: number) => -v.dec * q * M.l * 0.16;
  const bordure = (milieu: number, ex: number, arc = 0) => pas.map((q) => T.p(dx + q * w, Ym + yc + biais(q) + (milieu - yc) * Math.pow(1 - q * q, ex) + arc * Math.exp(-(q * q) / 0.03), -8));
  const dessus = bordure(y0 - eh, 0.72, 2.2), iH = bordure(y0, 0.9), iB = bordure(y0 + vide, 0.8 - 0.3 * Math.min(1, ouvre)), dessous = bordure(y0 + vide + eb, 0.6);
  const dents = borne(Math.max(v.dents, borne(b.ouvre * 3) * borne((b.large - 0.6) * 4) * 0.9, fv));
  const hD = mix(Math.min(vide * 0.42, 15) * borne((vide - 4) / 7), vide + 3, fv) * dents, hB = Math.min(vide * 0.3, 10) * v.dentsB;
  const bD = pas.map((q) => T.p(dx + q * w, Ym + yc + biais(q) + (y0 - yc) * Math.pow(1 - q * q, 0.9) + hD * Math.pow(1 - q * q, 0.25), -8));
  const hBas = pas.map((q) => T.p(dx + q * w, Ym + yc + biais(q) + (y0 + vide - yc) * Math.pow(1 - q * q, 0.8 - 0.3 * Math.min(1, ouvre)) - hB * Math.pow(1 - q * q, 0.3), -8));
  const hL = Math.max(0, vide - 12) * 0.52;
  const lg = pas.map((q) => T.p(dx + q * w * 0.74, Ym + yc + (y0 + vide - yc) * Math.pow(1 - q * q * 0.55, 0.7) - hL * (1 - q * q) * (1 - 0.18 * Math.exp(-(q * q) / 0.02)), -8));
  const coin = (cote: number) => { const q = T.p(dx + cote * (w + 4), Ym + yc + biais(cote) - 1, -8), k = T.ech(dx + cote * w, Ym); return `<path d="M${n1(q.x)} ${n1(q.y - 7 - rire * 9)}q${n1(cote * (5 + rire * 5) * k)} ${n1(6 + rire * 5)} 0 ${n1(14 + rire * 14)}" stroke="${P.ombre}" stroke-width="3" stroke-linecap="round" fill="none" opacity="${n1(borne((cv - 0.3) * 1.2) * 0.8)}"/>`; };
  const trou = lentille(iH, iB);
  const svg = `<path d="${lentille(dessus, dessous)}" fill="${P.levreB}"/><path d="${lentille(dessus, iH)}" fill="${P.levreH}" stroke="${P.levreH}" stroke-width="1.5" stroke-linejoin="round"/>`
    + (vide > 0.6 ? `<clipPath id="${id}b"><path d="${trou}"/></clipPath><path d="${trou}" fill="${GOSIER}"/><g clip-path="url(#${id}b)">`
      + (hL > 0.5 ? `<path d="${courbe(lg)}L${n1(lg[10].x)} ${n1(lg[10].y + 70)}L${n1(lg[0].x)} ${n1(lg[0].y + 70)}Z" fill="${LANGUE}"/>` : "")
      + (hD > 0.5 ? `<path d="${lentille(iH, bD)}" fill="${DENT}"/>` : "") + (hB > 0.5 ? `<path d="${lentille(hBas, iB)}" fill="${melange(DENT, P.ombre, 0.12)}"/>` : "") + `</g>` : "")
    + `<path d="${courbe(iH)}" stroke="${GOSIER}" stroke-width="${vide > 0.6 ? 1.4 : 3}" stroke-linecap="round" fill="none" opacity=".85"/>` + coin(-1) + coin(1);
  return { svg, cv, vide, yc, w, dx, Ym, rire };
};
export type DessinBouche = ReturnType<typeof bouche>;

export const moustache = (T: Tete, m: DessinBouche, couleur: string, l = 57): string => {
  const pas = [-1, -0.75, -0.42, -0.12, 0, 0.12, 0.42, 0.75, 1], leve = m.cv * 3 + m.rire * 5;
  const haut = pas.map((q) => T.p(m.dx * 0.5 + q * l, m.Ym - 29 - 8 * Math.sin(Math.PI * Math.min(1, Math.abs(q) * 1.25)) + 21 * Math.pow(Math.abs(q), 2.6) - leve * Math.abs(q) + 3 * Math.exp(-(q * q) / 0.01) - m.rire * 3, 3));
  const bas = pas.map((q) => T.p(m.dx * 0.5 + q * l, m.Ym - 10 + 5 * Math.sin(Math.PI * Math.abs(q)) - leve * Math.abs(q) + m.yc * 0.3 * Math.abs(q) - 5 * borne(m.vide / 30) * (1 - q * q) - m.rire * 3, 3));
  return `<path d="${lentille(haut, bas)}" fill="${couleur}"/>`;
};

/** Une larme qui coule (`k` 0 à 1), ou une goutte de sueur au front. */
export const goutte = (o: Pt, t: number, r: number) => `<g opacity="${n1(t)}" transform="translate(${n1(o.x)} ${n1(o.y)}) scale(${n1(r * 10) / 100})"><path d="M0 -21C3 -12 10 -6 10 2A10 10 0 0 1 -10 2C-10 -6 -3 -12 0 -21Z" fill="#DDEBFF" stroke="#7F9FE0" stroke-opacity=".7" stroke-width="2"/><path d="M-5 0A5.5 5.5 0 0 0 0 6" fill="none" stroke="#FFF" stroke-width="3" stroke-linecap="round"/><circle cx="4" cy="-3" r="2" fill="#FFF"/></g>`;

/** L'ouverture d'un khimar autour du visage, et son capuchon, dans le repère que donne `H`. `gros` : l'épaisseur du voile au sommet et sur les côtés. */
export const voile = (T: Tete, H: (q: Pt) => Pt, gros: [number, number], front: number, ferme = 1) => {
  const ax = (T.bord(-20, 1) + T.bord(-20, -1)) / 2 - T.s * 7;
  const gonfle = (q: Pt & { Y: number }): Pt => H({ x: ax + (q.x - ax) * gros[0], y: -20 + (q.y + 20) * (q.Y < -20 ? gros[1] : 1) });
  const capG = T.gauche.filter((q) => q.Y <= 34).map(gonfle).reverse(), capD = T.droite.filter((q) => q.Y <= 34).map(gonfle);
  const cap = [...capG, ...capD.slice(1)];
  // L'ouverture : un arc au-dessus du front, puis les joues, qui rejoignent peu à peu le contour du visage jusque sous le menton.
  const Ys = 4, Xs = T.demi(Ys) * 0.975, top = front - 26, cm = { x: (T.bord(96, 1) + T.bord(96, -1)) / 2, y: T.yTranche(96) };
  const large = (q: Pt): Pt => ({ x: cm.x + (q.x - cm.x) * 1.02 * ferme, y: cm.y + (q.y - cm.y) * 1.035 + 1 });
  const cote = (c: number): Pt[] => {
    const r: Pt[] = [];
    for (let i = 0; i <= 7; i++) { const a = (i / 7) * (Math.PI / 2); r.push(T.pv(c * Xs * Math.pow(Math.sin(a), 0.88), Ys - (Ys - top) * Math.pow(Math.cos(a), 0.94), 3)); }
    const bas = T.M.b;
    for (let i = 1; i <= 9; i++) { const u = i / 9, Y = Ys + (bas - Ys) * Math.sin(u * (Math.PI / 2)), q = T.pv(c * T.demi(Y) * mix(0.975, 0.99, u), Y, 3); r.push(entre(q, large(q), lisse(u * 1.6))); }
    return r;
  };
  const cD = cote(1), cG = cote(-1), oD = cD.slice(0, 8).map(H), oG8 = cG.slice(0, 8).map(H);
  const trouPts = [...cD, ...cG.slice(1, -1).reverse()].map(H);
  const pli = (u: number) => { const n = capD.length - 1, gg = [...capG].reverse(); const L = (c: number) => [0, 1, 2, 3, 4, 5, 6].map((i) => entre((c > 0 ? oD : oG8)[i], (c > 0 ? capD : gg)[Math.round((i / 6) * 0.86 * n)], u)); return courbe([...L(-1).reverse(), ...L(1).slice(1)]); };
  return { cap, trou: courbe(trouPts, true), pli };
};
export { tourne };
