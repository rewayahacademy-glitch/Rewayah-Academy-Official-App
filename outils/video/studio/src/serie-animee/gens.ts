/**
 * Mini-série animée : les gens de la maison. Leur corps, leur visage, leurs vêtements, et comment on les dessine en entier.
 * Repère d'un personnage : le sol sous ses pieds est en (0, 0), le haut est négatif ; Bilal debout mesure environ 1 000 unités.
 * « g » et « d » : le bras ou le pied à gauche et à droite DE L'ÉCRAN.
 */
import { dessinMain, MAINS, PoseMain } from "./mains";
import { borne, courbe, entre, hasard, lentille, manche, melange, mix, n1, os, plie, Pt, RAD, rgba, tourne } from "./maths";
import { Bouche, bouche, creerTete, goutte, Morpho, moustache, MUET, nez, oeil, Peau, sourcil, Visage, voile } from "./tete";

export type Nom = "maman" | "khadija" | "bilal" | "yahya" | "nafi";

type Gens = {
  M: Morpho; P: Peau; kt: number; femme: boolean; poil: string;
  /** Hauteur du bassin debout, du bassin au cou, du cou au centre de la tête. */
  bassin: number; tronc: number; cou: number;
  epaule: number; hanche: number; ventre: number; ourlet: number;
  bras: [number, number]; grosBras: [number, number, number]; jambe: [number, number]; main: number;
  tenue: { base: string; ombre: string; trait: string; clair: string }; voile?: { base: string; fond: string; bord: string };
};
const peau = (base: string, ombre: string, lumiere: string, joue: string, levreH: string, levreB: string): Peau => ({ base, ombre, lumiere, joue, levreH, levreB });

export const GENS: Record<Nom, Gens> = {
  khadija: {
    M: { l: 111, yL: -6, h: -152, b: 150, eH: 2.4, eB: 2.05, joue: 5, yJ: 42, avance: 40, oeil: { x: 49, y: -14, l: 35, h: 28, r: 19 }, sourcil: { y: -62, ep: 8.6, l: 30 }, nez: { y: 40, l: 17 }, bouche: { y: 88, l: 35, ep: 1.02 } },
    P: peau("#8F5B3E", "#683C28", "#AC7452", "#C4604E", "#7A3F3C", "#B0625A"), kt: 0.76, femme: true, poil: "#2A1A1C",
    bassin: 372, tronc: 246, cou: 112, epaule: 100, hanche: 98, ventre: 88, ourlet: 136, bras: [130, 126], grosBras: [68, 58, 46], jambe: [190, 190], main: 0.94,
    tenue: { base: "#DCCDFB", ombre: "#B49BEA", trait: "#8D6FD2", clair: "#F2EBFF" }, voile: { base: "#50279B", fond: "#351670", bord: "#7C50D6" },
  },
  maman: {
    M: { l: 119, yL: 6, h: -138, b: 134, eH: 2.3, eB: 2.35, joue: 13, yJ: 46, avance: 34, oeil: { x: 48, y: -8, l: 28, h: 20, r: 14 }, sourcil: { y: -50, ep: 7, l: 26 }, nez: { y: 40, l: 22 }, bouche: { y: 84, l: 35, ep: 0.8 } },
    P: peau("#855339", "#5D3524", "#A26D4E", "#B9574A", "#6E3A36", "#985650"), kt: 0.8, femme: true, poil: "#C9C2D2",
    bassin: 262, tronc: 204, cou: 98, epaule: 106, hanche: 134, ventre: 142, ourlet: 160, bras: [112, 108], grosBras: [74, 66, 50], jambe: [136, 136], main: 0.92,
    tenue: { base: "#8B3F7D", ombre: "#64285B", trait: "#4C1B47", clair: "#AE5D9D" }, voile: { base: "#F1E7DA", fond: "#CDB9B4", bord: "#D9C3A8" },
  },
  nafi: {
    M: { l: 116, yL: 10, h: -132, b: 118, eH: 2.3, eB: 2.1, joue: 9, yJ: 44, avance: 28, oeil: { x: 51, y: 4, l: 37, h: 36, r: 25 }, sourcil: { y: -50, ep: 7, l: 24 }, nez: { y: 40, l: 12 }, bouche: { y: 74, l: 28, ep: 0.78 } },
    P: peau("#99643F", "#734427", "#B87F56", "#D0694F", "#85443C", "#B9695E"), kt: 0.76, femme: true, poil: "#2A1A1C",
    bassin: 160, tronc: 138, cou: 86, epaule: 66, hanche: 72, ventre: 74, ourlet: 98, bras: [78, 76], grosBras: [48, 42, 34], jambe: [82, 82], main: 0.68,
    tenue: { base: "#7B55D8", ombre: "#5A37B4", trait: "#43278E", clair: "#9A7BEA" }, voile: { base: "#FFB45E", fond: "#D9803A", bord: "#FFD79A" },
  },
  bilal: {
    M: { l: 113, yL: -8, h: -156, b: 160, eH: 2.5, eB: 2.75, joue: 0, yJ: 40, avance: 46, oeil: { x: 48, y: -14, l: 31, h: 24, r: 16.5 }, sourcil: { y: -58, ep: 13, l: 31 }, nez: { y: 40, l: 23 }, bouche: { y: 98, l: 37, ep: 1 } },
    P: peau("#855339", "#5F3826", "#A36D4C", "#A8543F", "#6E3A35", "#96564C"), kt: 0.76, femme: false, poil: "#241B1E",
    bassin: 440, tronc: 276, cou: 126, epaule: 126, hanche: 92, ventre: 108, ourlet: 126, bras: [152, 146], grosBras: [82, 68, 54], jambe: [208, 208], main: 1.1,
    tenue: { base: "#F3EEF9", ombre: "#CBC0DE", trait: "#A598C4", clair: "#FFFFFF" },
  },
  yahya: {
    M: { l: 104, yL: -10, h: -156, b: 152, eH: 2.6, eB: 1.95, joue: 2, yJ: 40, avance: 40, oeil: { x: 47, y: -8, l: 33, h: 27, r: 18.5 }, sourcil: { y: -56, ep: 11, l: 28 }, nez: { y: 42, l: 20 }, bouche: { y: 92, l: 35, ep: 1.05 } },
    P: peau("#7D4D33", "#583322", "#9A6746", "#A34F3D", "#6A3632", "#985850"), kt: 0.71, femme: false, poil: "#1D1519",
    bassin: 480, tronc: 268, cou: 122, epaule: 98, hanche: 72, ventre: 78, ourlet: 96, bras: [160, 154], grosBras: [70, 60, 52], jambe: [228, 228], main: 1.06,
    tenue: { base: "#3A2C78", ombre: "#251A55", trait: "#170F3A", clair: "#54439E" },
  },
};

export const NEUTRE: Visage = { oeil: 1, oeilD: 0, rieur: 0, lourd: 0.2, coin: 0, iris: 1, rx: 0, ry: 0, sg: 0, sd: 0, fronce: 0, inquiet: 0, c: 0.2, o: 0, l: 1, dents: 0, dentsB: 0, dec: 0, joue: 0, rouge: 0, larme: 0, sueur: 0 };

/** Tout ce qu'il faut pour poser quelqu'un. Les mains sont données par rapport à la base du cou. */
export type Etat = {
  x: number; y: number; k: number;
  /** Le bassin descend de `bas` unités ; tout le corps monte de `saut` ; `etire` : + étiré, − tassé. */
  bas: number; saut: number; etire: number;
  face: number; penche: number; dos: number; ep: number; tourneCorps: number;
  lacet: number; tangage: number; roulis: number; tx: number; ty: number;
  gx: number; gy: number; ga: number; gc: number; gz: number; dx: number; dy: number; da: number; dc: number; dz: number;
  /** Un coude placé à la main (par rapport au cou), et son poids (0 : calculé, 1 : imposé). */
  gex: number; gey: number; gek: number; dex: number; dey: number; dek: number;
  mainG: PoseMain; mainD: PoseMain; gm: number; dm: number;
  pgx: number; pgy: number; pga: number; pdx: number; pdy: number; pda: number;
  /** Le retard du tissu : bas de la robe, bas du voile (ou capuche, casque). */
  vx: number; vv: number;
  v: Visage; b: Bouche; force: number; t: number;
  /** 0 sur le nez, 1 sur le front, −0,45 au bout du nez (maman), −1 pendues au cou. */
  lunettes: number;
  /** Ce qu'une main tient, dessiné sous les doigts : du texte SVG dans le repère de la main (0, 0 = poignet). */
  tientG: string; tientD: string;
  /** Ce que ses lunettes reflètent (un dessin d'environ 70 × 50, centré), et combien on le voit (0 à 1). */
  reflet: string; brille: number;
  /** Une pantoufle manque (maman) : −1 le pied gauche, 1 le droit, 0 aucune. */
  sansPantoufle: number;
  /** Le garçon : rien autour du cou (son casque est sur ses oreilles, le plan le dessine). */ sansCasque?: boolean;
  /** Les yeux fermés pour de bon (1) : il dort. */ dort?: number;
  /** Bilal sans ses lunettes. */ sansLunettes?: boolean; /** Les lunettes rondes de maman, sur un autre nez : on l'imite. */ rondes?: boolean;
  /** Les lunettes de travers (degrés). */ travers?: number;
  /** « corps » : sans les avant-bras (lui : sans les bras), que le plan dessine lui-même, devant une table par exemple. « bras » : eux seuls. */ couche?: "corps" | "bras";
};
export const DEBOUT = (n: Nom): Etat => {
  const g = GENS[n], L = g.bras[0] + g.bras[1];
  return {
    x: 0, y: 0, k: 1, bas: 0, saut: 0, etire: 0, face: 0, penche: 0, dos: 0, ep: 0, tourneCorps: 0, lacet: 0, tangage: 0, roulis: 0, tx: 0, ty: 0,
    gx: -g.epaule - 34, gy: 30 + L * 0.975, ga: 92, gc: 1, gz: 1, dx: g.epaule + 34, dy: 30 + L * 0.975, da: 88, dc: -1, dz: 1,
    gex: 0, gey: 0, gek: 0, dex: 0, dey: 0, dek: 0, mainG: MAINS.repos, mainD: MAINS.repos, gm: 1, dm: -1,
    pgx: -g.hanche * 0.5, pgy: 0, pga: 0, pdx: g.hanche * 0.5, pdy: 0, pda: 0, vx: 0, vv: 0, v: NEUTRE, b: MUET, force: 0, t: 0, lunettes: 0, reflet: "", brille: 0, tientG: "", tientD: "", sansPantoufle: 0,
  };
};

// ─────────── La vie : clignements et petits regards, toujours les mêmes pour un même instant ───────────
const battement = (dt: number) => (dt < 0 || dt > 0.26 ? 0 : dt < 0.07 ? dt / 0.07 : dt < 0.11 ? 1 : 1 - (dt - 0.11) / 0.15);
const cligne = (t: number, graine: number) => {
  let a = 0.9 + hasard(0, graine) * 2, v = 0;
  for (let i = 1; a < t + 0.1 && i < 300; i++) { v = Math.max(v, battement(t - a), hasard(i, graine + 7) < 0.22 ? battement(t - a - 0.3) : 0); a += 2.2 + hasard(i, graine + 3) * 2.8; }
  return v;
};

/** Les points du corps, dans le repère du personnage. */
export const squelette = (n: Nom, e: Etat) => {
  const g = GENS[n], a = e.penche * RAD, w = Math.cos(e.face * 58 * RAD), sf = Math.sin(e.face * 58 * RAD);
  const B: Pt = { x: 0, y: -g.bassin + e.bas - e.saut };
  const tr = g.tronc * (1 + e.etire * 0.5);
  const N: Pt = { x: B.x + tr * Math.sin(a) + e.dos * 0.35 * Math.sign(e.face || 0), y: B.y - tr * Math.cos(a) + Math.abs(e.dos) * 0.12 };
  const dir = tourne({ x: 1, y: 0 }, e.penche + e.tourneCorps);
  const dem = g.epaule * mix(1, w, 0.62), bas = 30 - e.ep;
  const Sg: Pt = { x: N.x - dir.x * dem + sf * 10, y: N.y - dir.y * dem + bas + (e.face > 0 ? -4 : 3) }, Sd: Pt = { x: N.x + dir.x * dem + sf * 10, y: N.y + dir.y * dem + bas + (e.face < 0 ? -4 : 3) };
  const mg: Pt = { x: N.x + e.gx, y: N.y + e.gy }, md: Pt = { x: N.x + e.dx, y: N.y + e.dy };
  const bg = plie(Sg, mg, g.bras[0], g.bras[1], e.gc), bd = plie(Sd, md, g.bras[0], g.bras[1], e.dc);
  if (e.gek > 0) { bg.m = entre(bg.m, { x: N.x + e.gex, y: N.y + e.gey }, e.gek); bg.b = entre(bg.b, mg, e.gek); }
  if (e.dek > 0) { bd.m = entre(bd.m, { x: N.x + e.dex, y: N.y + e.dey }, e.dek); bd.b = entre(bd.b, md, e.dek); }
  const hw = g.hanche * 0.5 * mix(1, w, 0.7), Hg: Pt = { x: B.x - hw, y: B.y + 6 }, Hd: Pt = { x: B.x + hw, y: B.y + 6 };
  const fg: Pt = { x: e.pgx, y: e.pgy - e.saut - 26 }, fd: Pt = { x: e.pdx, y: e.pdy - e.saut - 26 };
  const jg = plie(Hg, fg, g.jambe[0], g.jambe[1], e.face >= 0 ? -1 : 1), jd = plie(Hd, fd, g.jambe[0], g.jambe[1], e.face >= 0 ? -1 : 1);
  const tete: Pt = { x: N.x + e.tx + sf * (8 + Math.abs(e.dos) * 0.55) + Math.sin(a) * 26, y: N.y - g.cou * (1 + e.etire * 0.3) + e.ty + Math.abs(e.dos) * 0.3 };
  return { g, w, sf, B, N, Sg, Sd, coudeG: bg.m, poignetG: bg.b, coudeD: bd.m, poignetD: bd.b, Hg, Hd, genouG: jg.m, piedG: jg.b, genouD: jd.m, piedD: jd.b, tete };
};
export type Os = ReturnType<typeof squelette>;

/** Un disque sans contour qui efface la jointure entre deux morceaux d'un même vêtement. */
const cache = (a: Pt, b: Pt, r: number, c: string) => `<path d="${os(a, b, r * 2, r * 1.7)}" fill="${c}"/>`;
const forme = (d: string, f: string, trait: string, e = 5) => `<path d="${d}" fill="${f}" stroke="${trait}" stroke-width="${e}" stroke-linejoin="round" stroke-linecap="round" paint-order="stroke"/>`;
const ligne = (d: string, c: string, e = 4, o = 1) => `<path d="${d}" fill="none" stroke="${c}" stroke-width="${e}" stroke-linecap="round" stroke-linejoin="round"${o < 1 ? ` opacity="${n1(o)}"` : ""}/>`;

// ─────────── Les pieds ───────────
export const pantoufle = (o: Pt, a: number, k = 1, cote = 1) => `<g transform="translate(${n1(o.x)} ${n1(o.y)}) rotate(${n1(a)}) scale(${n1(k * cote * 100) / 100} ${n1(k * 100) / 100})">`
  + `<path d="M-46 14C-52 26 -44 34 -30 34L54 34C72 34 80 26 76 16L70 10L-40 8Z" fill="#3A1F63" stroke="#241043" stroke-width="4" stroke-linejoin="round"/>`
  + `<path d="M-6 12C-8 -18 14 -36 42 -30C66 -24 78 -4 76 16C54 22 20 20 -6 12Z" fill="#8652E6" stroke="#4E2983" stroke-width="4" stroke-linejoin="round"/><path d="M-6 12C-7 0 -4 -10 2 -18" fill="none" stroke="#DCCAFD" stroke-width="8" stroke-linecap="round"/>`
  + `<circle cx="40" cy="-16" r="13" fill="#FFF3E0" stroke="#D9C3A8" stroke-width="3"/><circle cx="36" cy="-20" r="4" fill="#FFF"/></g>`;
const chaussette = (o: Pt, a: number, k: number, cote: number, c: string, t: string) => `<g transform="translate(${n1(o.x)} ${n1(o.y)}) rotate(${n1(a)}) scale(${n1(k * cote * 100) / 100} ${n1(k * 100) / 100})"><path d="M-26 -26C-30 4 -36 24 -20 30L50 30C70 30 74 8 54 0C36 -6 26 -12 24 -28Z" fill="${c}" stroke="${t}" stroke-width="4.5" stroke-linejoin="round"/><path d="M40 28C40 18 44 8 52 2" fill="none" stroke="${t}" stroke-width="3" opacity=".6"/></g>`;

// ─────────── La tête ───────────
const dessinTete = (n: Nom, e: Etat, q: Os, id: string) => {
  const g = GENS[n], v = e.v, souffle = Math.sin(e.t * 1.6 + g.epaule);
  const M: Morpho = v.joue > 0.02 ? { ...g.M, joue: g.M.joue + v.joue * 24, yJ: mix(g.M.yJ, g.M.bouche.y - 18, v.joue) } : g.M;
  const T = creerTete(M, borne(e.lacet, -62, 62), borne(e.tangage - e.force * 2.6, -34, 34), borne(v.o + e.b.ouvre * 0.5, 0, 1.3));
  const kt = g.kt, r = e.roulis, sx = kt * (1 - e.etire * 0.12), sy = kt * (1 + e.etire * 0.12), o = { x: q.tete.x, y: q.tete.y + souffle * 0.8 };
  const H = (p: Pt): Pt => { const u = tourne({ x: p.x * sx, y: p.y * sy }, r); return { x: o.x + u.x, y: o.y + u.y }; };
  const c = Math.max(e.dort ?? 0, Math.max(cligne(e.t, g.epaule * 0.37), 0) * (v.oeil > 1.2 ? 0 : 1) * (v.rieur > 0.5 ? 0 : 1));
  const loupe = n === "maman" || e.rondes ? mix(1.24, 1, borne(Math.abs(e.lunettes))) : 1;
  const m = bouche(T, g.P, v, e.b, g.femme, id);
  const yeux = oeil(T, g.P, -1, v, c, g.femme, `${id}a`, loupe) + oeil(T, g.P, 1, v, c, g.femme, `${id}c`, loupe);
  const poil = n === "maman" ? "#8C7F8E" : g.poil;
  const bj = (cote: number) => { const p = T.p(cote * (g.M.oeil.x + 17), g.M.nez.y + 6 - v.rieur * 5, 4), s = T.ech(cote * (g.M.oeil.x + 17), g.M.nez.y); return `<ellipse cx="${n1(p.x)}" cy="${n1(p.y)}" rx="${n1(31 * s)}" ry="21" fill="url(#${id}j)" opacity="${n1(borne(0.42 + v.rieur * 0.3 + v.rouge * 0.8) * (g.femme || n === "yahya" ? 1 : 0.5) * 10) / 10}"/>`; };
  const gonfle = v.joue > 0.05 ? [-1, 1].map((k) => { const p = T.p(k * (M.l + M.joue) * 0.62, g.M.bouche.y - 16, 3); return ligne(`M${n1(p.x)} ${n1(p.y - 17)}q${n1(k * 12)} 17 0 34`, g.P.ombre, 3, v.joue * 0.7); }).join("") : "";
  let dessus = "", devant = "", avant = "", rides = "";
  const bordL = (Y: number, c0: number) => T.p(c0, Y, 2);
  if (n === "maman") {
    // Les rides disent son âge et son humeur : le front quand les sourcils montent, les yeux et les joues quand elle rit.
    const f = Math.max(v.sg, v.sd, 0);
    rides = [-88, -76].map((Y, i) => ligne(courbe([bordL(Y - f * 7, -42 + i * 8), bordL(Y - 4 - f * 9, 0), bordL(Y - f * 7, 42 - i * 8)]), g.P.ombre, 2.6, 0.28 + f * 0.4)).join("")
      + [-1, 1].map((k) => ligne(courbe([bordL(28, k * 34), bordL(52, k * 49), bordL(78, k * 54)]), g.P.ombre, 3.2, 0.5 + v.rieur * 0.3) + [-6, 4, 14].map((dy, i) => ligne(courbe([bordL(-8 + dy, k * 82), bordL(-12 + dy * 1.7, k * (92 - i * 2))]), g.P.ombre, 2.4, 0.3 + v.rieur * 0.5)).join("") + ligne(courbe([bordL(16, k * 28), bordL(23, k * 46), bordL(17, k * 66)]), g.P.ombre, 2.6, 0.38)).join("");
  }
  if (!g.femme) {
    const psi0 = Math.atan2(g.M.l * T.c, 104 * T.s);
    const oreille = (cote: number, d: boolean) => { const p = T.p3(cote * (g.M.l + 1), 4, -10), pr = borne((-cote * T.lacet) / 14 - 0.25); return d && pr < 0.02 ? "" : `<g opacity="${n1(d ? pr : 1)}"><ellipse cx="${n1(p.x)}" cy="${n1(p.y)}" rx="${n1((n === "yahya" ? 21 : 17) - 4 * pr)}" ry="${n === "yahya" ? 34 : 31}" fill="${g.P.base}" stroke="${g.P.ombre}" stroke-width="4"/><path d="M${n1(p.x + cote * 3)} ${n1(p.y - 15)}q${-cote * 10} 14 ${cote} 30" fill="none" stroke="${g.P.ombre}" stroke-width="3" stroke-linecap="round" opacity=".7"/></g>`; };
    devant += oreille(-1, false) + oreille(1, false);
    avant += oreille(-1, true) + oreille(1, true);
    if (n === "bilal") {
      const lb: [number, number][] = [[-111, 20], [-104, 52], [-86, 76], [-60, 88], [-32, 103], [0, 107], [32, 103], [60, 88], [86, 76], [104, 52], [111, 20]];
      const bb = lb.map(([x, y]) => T.pv(x, y + m.vide * 0.08)), barbe = `M-280 ${n1(bb[0].y - 2)}L${n1(bb[0].x)} ${n1(bb[0].y)}${courbe(bb, false, true)}L280 ${n1(bb[10].y - 2)}L280 340L-280 340Z`;
      dessus += `<path d="${barbe}" fill="none" stroke="#5A3A2C" stroke-width="13" opacity=".5"/><path d="${barbe}" fill="${g.poil}"/>` + [-1, 1].map((k) => ligne(courbe([T.p(k * 92, 94), T.p(k * 76, 124), T.p(k * 48, 147)]), "#6B6472", 3, 0.4)).join("");
      // La calotte : un anneau penché autour du crâne, plus haut devant ; sa broderie tourne avec la tête.
      const an = (psi: number, dy: number, ar = 111): Pt => { const Z = -7 + 104 * Math.cos(psi); return T.p3(ar * Math.sin(psi), -92 - 0.16 * Z + dy, Z); };
      const arc = (dy: number, ar = 111) => Array.from({ length: 21 }, (_, i) => an(psi0 - Math.PI + (Math.PI * i) / 20, dy, ar)), b0 = arc(0), b1 = arc(-20, 110), so = { x: -6 * T.s, y: -218 + 18 * T.sp }, l0 = b0[0], r0 = b0[20];
      const dome = `${courbe(b0)}C${n1(r0.x + 1)} ${n1(r0.y - 0.66 * (r0.y - so.y))} ${n1(so.x + 0.56 * (r0.x - so.x))} ${n1(so.y)} ${n1(so.x)} ${n1(so.y)}C${n1(so.x + 0.56 * (l0.x - so.x))} ${n1(so.y)} ${n1(l0.x - 1)} ${n1(l0.y - 0.66 * (l0.y - so.y))} ${n1(l0.x)} ${n1(l0.y)}Z`;
      let pts = "";
      for (let j = -24; j <= 24; j++) { const psi = j * 9.5 * RAD; if (psi > psi0 - Math.PI + 0.12 && psi < psi0 - 0.12) { const p = an(psi, -10, 111); pts += `<circle cx="${n1(p.x)}" cy="${n1(p.y)}" r="3.4" fill="#8652E6"/>`; } }
      avant += forme(dome, "#FBF9FE", "#A598C4", 5) + `<path d="${lentille(b0, b1)}" fill="#DDD5EA"/>${pts}<clipPath id="${id}cal"><path d="${dome}"/></clipPath><g clip-path="url(#${id}cal)">${ligne(`M${n1(b1[3].x + 8)} ${n1(b1[3].y - 40)}C${n1(b1[3].x + 24)} ${n1(so.y + 46)} ${n1(so.x - 50)} ${n1(so.y + 18)} ${n1(so.x - 4)} ${n1(so.y + 15)}`, "#DDD5EA", 6, 0.9)}</g>`;
    } else {
      // Yahya : cheveux courts et drus, coupés net, et trois poils de moustache dont il est fier.
      const lg: [number, number][] = [[-104, 2], [-101, -40], [-92, -78], [-62, -92], [-20, -97], [20, -97], [62, -92], [92, -78], [101, -40], [104, 2]];
      const bd = lg.map(([x, y]) => T.pv(x, y, 2));
      const haut = [...T.gauche, ...[...T.droite].reverse()].filter((p) => p.Y < 4);
      const cx = -6 * T.s, tour = T.gauche.filter((p) => p.Y < 6).reverse().concat(T.droite.filter((p) => p.Y < 6)).map((p, i) => { const f = p.Y < -60 ? 1.14 + 0.022 * Math.sin(i * 2.6) : 1.045; return { x: cx + (p.x - cx) * (p.Y < -60 ? 1.06 : 1.03), y: p.Y < -60 ? -60 + (p.y + 60) * f : p.y }; });
      void haut;
      avant += `<path d="${courbe(tour)}L${n1(bd[9].x)} ${n1(bd[9].y)}${courbe([...bd].reverse(), false, true)}Z" fill="${g.poil}" stroke="${g.poil}" stroke-width="9" stroke-linejoin="round"/>` + Array.from({ length: 9 }, (_, i) => { const p = T.p(-64 + i * 16, -122 - 10 * Math.sin((i / 8) * Math.PI), 4); return ligne(`M${n1(p.x - 5)} ${n1(p.y + 4)}q5 -11 10 0`, "#3B2D33", 3.4, 0.9); }).join("");
      dessus += [-13, -6, 7, 15].map((x) => { const p = T.p(x, m.Ym - 21, 6); return ligne(`M${n1(p.x)} ${n1(p.y)}l${x < 0 ? -2.4 : 2.4} 7`, "#2A1A1C", 2.2, 0.55); }).join("");
    }
  }
  // Les lunettes.
  let lunettes = "";
  if ((n === "bilal" && !e.sansLunettes) || (n === "maman" && e.lunettes > -0.5) || e.rondes) {
    const rond = n === "maman" || !!e.rondes, rho = g.M.l + 5, leve = borne(e.lunettes) * (rond ? 72 : 60) + Math.max(-0.5, Math.min(0, e.lunettes)) * (rond ? 58 : 0), cyl = (X: number, Y: number): Pt => { const a = Math.asin(borne(X / rho, -1, 1)) + T.lacet * RAD; return { x: rho * Math.sin(a), y: Y - leve - rho * Math.cos(a) * T.sp * 0.9 }; };
    const cy = g.M.oeil.y + (rond ? 3 : 1), lw = rond ? 43 : 37, lh = rond ? 40 : 27, ex = rond ? 1 : 0.6, cxv = g.M.oeil.x + (rond ? 2 : 0);
    const verre = (cote: number) => courbe(Array.from({ length: 22 }, (_, i) => { const a = (i / 22) * 2 * Math.PI, ca = Math.cos(a), sa = Math.sin(a); return cyl(cote * cxv + lw * Math.sign(ca) * Math.pow(Math.abs(ca), ex), cy + lh * Math.sign(sa) * Math.pow(Math.abs(sa), ex)); }), true);
    const br = (cote: number) => { const a = cyl(cote * (cxv + lw), cy - 5), b = T.p3(cote * (g.M.l + 1), cy - leve * 0.55 + 2, -8); return (b.x - a.x) * cote > 1.5 ? `M${n1(a.x)} ${n1(a.y)}L${n1(b.x)} ${n1(b.y)}` : ""; };
    const mt = rond ? "#C98B3C" : "#4A4458", ep = rond ? 6 : 4.6, rf = (cote: number) => { const a = cyl(cote * cxv - lw * 0.42, cy - lh * 0.46), b = cyl(cote * cxv - lw * 0.02, cy - lh * 0.62); return ligne(`M${n1(a.x)} ${n1(a.y)}L${n1(b.x)} ${n1(b.y)}`, "#FFF", 6, 0.6); };
    lunettes = `<g fill="#FFFFFF" fill-opacity=".1" stroke="${mt}" stroke-width="${ep}" stroke-linejoin="round" stroke-linecap="round"><path d="${verre(-1)}"/><path d="${verre(1)}"/><path d="${courbe([cyl(-(cxv - lw), cy - 5), cyl(0, cy - 11), cyl(cxv - lw, cy - 5)])}" fill="none"/><path d="${br(-1)}${br(1)}" fill="none"/></g>${e.reflet && e.brille > 0.02 ? [-1, 1].map((c) => { const o = cyl(c * cxv, cy); return `<clipPath id="${id}v${c + 1}"><path d="${verre(c)}"/></clipPath><g clip-path="url(#${id}v${c + 1})" opacity="${n1(e.brille * 10) / 10}"><g transform="translate(${n1(o.x)} ${n1(o.y)})">${e.reflet}</g></g>`; }).join("") : ""}${rf(-1)}${rf(1)}`;
  }
  const larmes = v.larme > 0.55 ? [-1, 1].map((k) => { const y = ((e.t * 0.42 + (k > 0 ? 0.45 : 0)) % 1), a = borne((v.larme - 0.55) * 3) * borne((1 - y) * 4), ou = (u: number) => T.p(k * (g.M.oeil.x + 4 + u * 9), g.M.oeil.y + g.M.oeil.h * 0.95 + u * 72, 5); return ligne(courbe([0, y * 0.35, y * 0.7, y].map(ou)), "#FFFFFF", 6, a * 0.38) + goutte(ou(y), a, 10); }).join("") : "";
  const sueur = v.sueur > 0.05 ? goutte(T.p(g.M.l * 0.72, -66 + ((e.t * 0.7) % 1) * 22, 8), v.sueur, 11) : "";
  const tr = `translate(${n1(o.x)} ${n1(o.y)}) rotate(${n1(r)}) scale(${n1(sx * 1000) / 1000} ${n1(sy * 1000) / 1000})`;
  const defs = `<radialGradient id="${id}j"><stop offset="0" stop-color="${g.P.joue}" stop-opacity=".75"/><stop offset="1" stop-color="${g.P.joue}" stop-opacity="0"/></radialGradient><linearGradient id="${id}p" gradientUnits="userSpaceOnUse" x1="${-g.M.l}" x2="${g.M.l}" y1="-60" y2="80"><stop offset="0" stop-color="${melange(g.P.base, g.P.lumiere, 0.75)}"/><stop offset=".5" stop-color="${g.P.base}"/><stop offset="1" stop-color="${melange(g.P.base, g.P.ombre, 0.55)}"/></linearGradient><clipPath id="${id}t"><path d="${T.contour}"/></clipPath>`;
  const visage = `<g transform="${tr}"><defs>${defs}</defs>${devant}<path d="${T.contour}" fill="url(#${id}p)" stroke="${g.P.ombre}" stroke-width="${g.femme ? 0 : 5}" paint-order="stroke"/><g clip-path="url(#${id}t)">${bj(-1)}${bj(1)}${dessus}${rides}${gonfle}</g>`
    + `${m.svg}${n === "bilal" ? `<path d="${moustache(T, m, g.poil).split('"')[1]}" fill="${g.poil}"/>` : ""}${nez(T, g.P, v.rieur + v.fronce * 0.6)}<g clip-path="url(#${id}t)">${yeux}${sourcil(T, -1, v, poil, e.force, g.femme)}${sourcil(T, 1, v, poil, e.force, g.femme)}</g>${avant}${e.travers ? `<g transform="rotate(${n1(e.travers)} 0 -12)">${lunettes}</g>` : lunettes}${larmes}${sueur}</g>`;
  return { T, H, visage, m };
};

// ─────────── Le personnage entier ───────────
export const personnage = (n: Nom, e: Etat, id: string): string => {
  const g = GENS[n], q = squelette(n, e), t = g.tenue, tt = dessinTete(n, e, q, id), { N, B, Sg, Sd } = q;
  const haute = -e.saut, sol = haute;
  const bras = (cote: number) => {
    const S = cote < 0 ? Sg : Sd, c = cote < 0 ? q.coudeG : q.coudeD, p = cote < 0 ? q.poignetG : q.poignetD, [l1, l2, l3] = g.grosBras, m = cote < 0 ? e.mainG : e.mainD, a = cote < 0 ? e.ga : e.da, mi = cote < 0 ? e.gm : e.dm;
    const u = { x: p.x - c.x, y: p.y - c.y }, d = Math.max(1, Math.hypot(u.x, u.y)), av = { x: p.x - (u.x / d) * 4, y: p.y - (u.y / d) * 4 };
    const ev = g.femme ? 1.22 : 1, bo = { x: (-u.y / d) * (l3 / 2) * ev, y: (u.x / d) * (l3 / 2) * ev };
    const mainS = `${cote < 0 ? e.tientG : e.tientD ? e.tientD : ""}`;
    const tenu = mainS ? `<g transform="translate(${n1(p.x)} ${n1(p.y)}) rotate(${n1(a)}) scale(${g.main} ${n1(g.main * mi * 100) / 100})">${mainS}</g>` : "";
    return `<g>${tenu}${dessinMain(p, a, m, mi, g.main, g.P, true)}${forme(manche(S, c, av, l1, l2, l3 * ev), t.base, t.trait, 5)}${cache(S, entre(S, N, 0.3), l1 / 2 - 1.5, t.base)}${ligne(`M${n1(av.x + bo.x * 0.86)} ${n1(av.y + bo.y * 0.86)}L${n1(av.x - bo.x * 0.86)} ${n1(av.y - bo.y * 0.86)}`, n === "bilal" ? "#8652E6" : t.ombre, 6)}</g>`;
  };
  const debut = `<g transform="translate(${n1(e.x)} ${n1(e.y)}) scale(${n1(e.k * 1000) / 1000})">`;
  const sway = e.vx, hy = -14 + haute;
  let s = debut;
  const arriere = (e.gz < 0 ? bras(-1) : "") + (e.dz < 0 ? bras(1) : ""), devant = (e.gz >= 0 ? bras(-1) : "") + (e.dz >= 0 ? bras(1) : "");
  /** Le haut du bras (sous le voile), puis l'avant-bras et la main (par-dessus). */
  const hautBras = (cote: number) => forme(os(cote < 0 ? Sg : Sd, cote < 0 ? q.coudeG : q.coudeD, g.grosBras[0], g.grosBras[1]), t.base, t.trait, 5);
  const avantBras = (cote: number) => {
    const c = cote < 0 ? q.coudeG : q.coudeD, p = cote < 0 ? q.poignetG : q.poignetD, [, l2, l3] = g.grosBras, m = cote < 0 ? e.mainG : e.mainD, a = cote < 0 ? e.ga : e.da, mi = cote < 0 ? e.gm : e.dm, mainS = cote < 0 ? e.tientG : e.tientD;
    const u = { x: p.x - c.x, y: p.y - c.y }, d = Math.max(1, Math.hypot(u.x, u.y)), av = { x: p.x - (u.x / d) * 4, y: p.y - (u.y / d) * 4 }, l = l3 * 1.26, nx = -u.y / d, ny = u.x / d, r = l2 / 2;
    const g1 = `M${n1(c.x + nx * r)} ${n1(c.y + ny * r)}Q${n1(mix(c.x, av.x, 0.6) + nx * r * 0.86)} ${n1(mix(c.y, av.y, 0.6) + ny * r * 0.86)} ${n1(av.x + nx * l / 2)} ${n1(av.y + ny * l / 2)}`, g2 = `L${n1(av.x - nx * l / 2)} ${n1(av.y - ny * l / 2)}Q${n1(mix(c.x, av.x, 0.6) - nx * r * 0.86)} ${n1(mix(c.y, av.y, 0.6) - ny * r * 0.86)} ${n1(c.x - nx * r)} ${n1(c.y - ny * r)}`;
    const man = `${g1}${g2}A${n1(r)} ${n1(r)} 0 0 0 ${n1(c.x + nx * r)} ${n1(c.y + ny * r)}Z`;
    const tenu = mainS ? `<g transform="translate(${n1(p.x)} ${n1(p.y)}) rotate(${n1(a)}) scale(${g.main} ${n1(g.main * mi * 100) / 100})">${mainS}</g>` : "";
    return `<g>${tenu}${dessinMain(p, a, m, mi, g.main, g.P, true)}${ligne(g1 + g2, t.trait, 10)}<path d="${man}" fill="${t.base}"/>${ligne(`M${n1(av.x + nx * l * 0.42)} ${n1(av.y + ny * l * 0.42)}L${n1(av.x - nx * l * 0.42)} ${n1(av.y - ny * l * 0.42)}`, t.ombre, 6)}</g>`;
  };
  if (e.couche === "bras") return `${s}${g.femme ? (e.gz >= 0 ? avantBras(-1) : "") + (e.dz >= 0 ? avantBras(1) : "") : devant}</g>`;
  if (g.femme) {
    // La robe : des épaules au sol, le bas suit avec un peu de retard et couvre toujours les pieds.
    const og = Math.min(-g.ourlet * mix(1, q.w, 0.35), e.pgx - 34, e.pdx - 34) + sway, od = Math.max(g.ourlet * mix(1, q.w, 0.35), e.pgx + 34, e.pdx + 34) + sway, vw = mix(1, q.w, 0.3);
    const robe = [{ x: N.x, y: N.y + 6 }, { x: Sd.x - 4, y: Sd.y - 14 }, { x: Sd.x + 6, y: Sd.y + 46 }, { x: mix(Sd.x, B.x + g.ventre * vw, 0.7), y: mix(Sd.y, B.y, 0.62) }, { x: B.x + g.hanche * vw + sway * 0.12, y: B.y + 14 }, { x: mix(B.x + g.hanche * vw, od, 0.6), y: mix(B.y, hy, 0.6) }, { x: od, y: hy }];
    const robeG = [{ x: og, y: hy }, { x: mix(B.x - g.hanche * vw, og, 0.6), y: mix(B.y, hy, 0.6) }, { x: B.x - g.hanche * vw + sway * 0.12, y: B.y + 14 }, { x: mix(Sg.x, B.x - g.ventre * vw, 0.7), y: mix(Sg.y, B.y, 0.62) }, { x: Sg.x - 6, y: Sg.y + 46 }, { x: Sg.x + 4, y: Sg.y - 14 }, { x: N.x, y: N.y + 6 }];
    const pas = 6, onde = Array.from({ length: pas + 1 }, (_, i) => ({ x: mix(od, og, i / pas), y: hy + (i % 2 ? 9 : -1) + Math.sin(i / pas * Math.PI) * 6 }));
    const d = `${courbe(robe)}${courbe(onde, false, true).replace(/^ C/, " C")}${courbe(robeG, false, true)}Z`;
    const pied = (cote: number) => { const p = cote < 0 ? { x: e.pgx, y: e.pgy + haute } : { x: e.pdx, y: e.pdy + haute }, a = cote < 0 ? e.pga : e.pda, dir = e.face < -0.15 ? -1 : e.face > 0.15 ? 1 : cote; const sans = n === "maman" && e.sansPantoufle === cote;
      return n === "maman" && !sans ? pantoufle({ x: p.x, y: p.y - 30 }, a, 0.92, dir) : chaussette({ x: p.x, y: p.y - 27 }, a, n === "nafi" ? 0.66 : 0.86, dir, n === "maman" ? "#F3D9B8" : n === "nafi" ? "#FFF3E0" : "#6F48C9", n === "maman" ? "#B98F66" : n === "nafi" ? "#D9C3A8" : "#43278E"); };
    s += `<g>${pied(e.face >= 0 ? -1 : 1)}${pied(e.face >= 0 ? 1 : -1)}</g>${arriere}`;
    const motif = n === "maman" ? `<defs><pattern id="${id}m" width="74" height="66" patternUnits="userSpaceOnUse" patternTransform="rotate(${n1(e.penche * 0.5)})"><path d="M14 46V26C14 12 38 12 38 26V46M22 46V30C22 23 30 23 30 30V46" fill="none" stroke="#FFB45E" stroke-width="4.5" stroke-linecap="round"/><circle cx="58" cy="16" r="5.5" fill="#F7C58B"/><circle cx="58" cy="50" r="3.6" fill="#D98BC4"/></pattern></defs>` : "";
    s += motif + forme(d, t.base, t.trait, 6) + (motif ? `<path d="${d}" fill="url(#${id}m)" opacity=".85"/>` : "");
    // Les plis de la robe tombent de la hanche.
    s += [-0.5, -0.12, 0.3, 0.62].map((u, i) => ligne(`M${n1(B.x + g.hanche * u * vw)} ${n1(B.y + 40 + i * 9)}Q${n1(mix(B.x + g.hanche * u, mix(og, od, (u + 1) / 2), 0.4))} ${n1(mix(B.y, hy, 0.6))} ${n1(mix(og, od, (u + 1) / 2))} ${n1(hy - 10)}`, t.ombre, 5, 0.75)).join("");
    if (n !== "maman") s += ligne(courbe(onde.map((p) => ({ x: mix(p.x, (og + od) / 2, 0.02), y: p.y - 24 }))), n === "khadija" ? "#8652E6" : "#FFB45E", 7, 0.85) + ligne(`M${n1(N.x + q.sf * 30)} ${n1(N.y + 70)}Q${n1(mix(N.x, B.x, 0.5) + q.sf * 36)} ${n1(mix(N.y, B.y, 0.5))} ${n1(B.x + q.sf * 24)} ${n1(B.y - 10)}`, t.ombre, 4, 0.7);
    s += (e.gz >= 0 ? hautBras(-1) : "") + (e.dz >= 0 ? hautBras(1) : "");
    // Le voile : le capuchon, puis il tombe sur les épaules et la poitrine, porté par les coudes quand ils montent.
    const V = g.voile!, court = n === "nafi" ? 0.62 : n === "maman" ? 0.82 : 0.66, gros: [number, number] = n === "nafi" ? [1.17, 1.13] : n === "maman" ? [1.2, 1.14] : [1.22, 1.2];
    const vo = voile(tt.T, tt.H, gros, n === "nafi" ? -84 : n === "maman" ? -92 : -98), cap = vo.cap, lg = cap[0], ld = cap[cap.length - 1], sv = e.vv;
    const yBas = N.y + g.tronc * court, et = (S: Pt, C: Pt, cote: number) => { const dehors = (C.x - S.x) * cote, monte = borne((S.y + 70 - C.y) / 90); return { x: S.x + cote * (16 + Math.max(0, dehors) * 0.5 * (0.4 + monte)), y: S.y + 6 }; };
    const eg = et(Sg, q.coudeG, -1), ed = et(Sd, q.coudeD, 1), bp = (S: Pt, C: Pt, cote: number): Pt => { const c1 = Math.min(1, Math.max(0, (C.x - S.x) * cote) / 60); return { x: S.x + cote * (20 + c1 * 34) + sv, y: mix(yBas, Math.min(yBas, C.y + 30), 0.55 * c1) - (n === "khadija" && cote > 0 ? 34 : 10) }; };
    const pg = bp(Sg, q.coudeG, -1), pd = bp(Sd, q.coudeD, 1), cou = (l: Pt, S: Pt) => entre(l, S, 0.42);
    const drapD = [ld, { x: cou(ld, ed).x - 4, y: cou(ld, ed).y + 4 }, ed, { x: mix(ed.x, pd.x, 0.62) + 5, y: mix(ed.y, pd.y, 0.55) }, pd, { x: mix(pd.x, N.x, 0.5) + sv, y: mix(pd.y, yBas, 0.75) + 9 }, { x: N.x + sv * 1.1 + (n === "khadija" ? -26 : 0), y: yBas + 12 }, { x: mix(pg.x, N.x, 0.42) + sv, y: mix(pg.y, yBas, 0.7) + 10 }, pg, { x: mix(eg.x, pg.x, 0.62) - 5, y: mix(eg.y, pg.y, 0.55) }, eg, { x: cou(lg, eg).x + 4, y: cou(lg, eg).y + 4 }, lg];
    const plein = `${courbe(cap)}${courbe(drapD, false, true)}Z`;
    s += forme(plein, V.fond, melange(V.fond, "#110E20", 0.35), 6) + tt.visage;
    s += `<path d="${plein}${vo.trou}" fill="${V.base}" fill-rule="evenodd"/>`;
    const plis = n === "khadija"
      ? [[{ x: entre(lg, eg, 0.24).x + 16, y: entre(lg, eg, 0.24).y + 4 }, { x: N.x - 40, y: N.y + 70 }, { x: N.x + 30, y: N.y + 96 }, { x: pd.x - 34, y: pd.y - 34 }], [{ x: entre(ld, ed, 0.36).x - 16, y: entre(ld, ed, 0.36).y + 6 }, { x: N.x + 34, y: N.y + 52 }, { x: N.x - 30, y: N.y + 100 }, { x: pg.x + 34, y: pg.y - 16 }]]
      : [[{ x: entre(lg, eg, 0.42).x + 20, y: entre(lg, eg, 0.42).y + 12 }, { x: mix(eg.x, N.x, 0.35), y: N.y + 62 }, { x: mix(pg.x, N.x, 0.3), y: yBas - 18 }], [{ x: entre(ld, ed, 0.42).x - 20, y: entre(ld, ed, 0.42).y + 12 }, { x: mix(ed.x, N.x, 0.35), y: N.y + 62 }, { x: mix(pd.x, N.x, 0.3), y: yBas - 18 }], [{ x: N.x + q.sf * 20 - 6, y: N.y + 48 }, { x: N.x + q.sf * 16 + 4, y: mix(N.y, yBas, 0.7) }, { x: N.x + sv, y: yBas - 8 }]];
    s += plis.map((p) => ligne(courbe(p), V.fond, 5, 0.85)).join("") + ligne(vo.pli(0.5), V.bord, 4, 0.75) + ligne(vo.trou, V.bord, 5.5);
    const ourl = courbe(drapD.slice(4, 9).map((p) => ({ x: p.x, y: p.y - 9 })));
    s += ligne(ourl, V.bord, n === "nafi" ? 6 : 4.5, 0.85);
    if (n === "maman" && e.lunettes < -0.5) s += `<g transform="translate(${n1(N.x + q.sf * 20)} ${n1(N.y + 96)})"><path d="M-54 -92C-50 -40 -36 -20 -24 -8M54 -92C50 -40 36 -20 24 -8" fill="none" stroke="#C98B3C" stroke-width="3"/><g fill="#FFFFFF" fill-opacity=".35" stroke="#C98B3C" stroke-width="5"><circle cx="-21" cy="6" r="19"/><circle cx="21" cy="6" r="19"/></g></g>`;
    // L'avant-bras et la main passent devant le voile.
    if (e.couche !== "corps") s += (e.gz >= 0 ? avantBras(-1) : "") + (e.dz >= 0 ? avantBras(1) : "");
  } else {
    const jambe = (cote: number, loin: boolean) => {
      const H0 = cote < 0 ? q.Hg : q.Hd, G = cote < 0 ? q.genouG : q.genouD, P0 = cote < 0 ? q.piedG : q.piedD, a = cote < 0 ? e.pga : e.pda, dir = e.face < -0.15 ? -1 : e.face > 0.15 ? 1 : cote;
      const bas = entre(G, P0, n === "bilal" ? 0.52 : 0.74), c = n === "bilal" ? "#CFC4E2" : "#7D6FB0", tr = n === "bilal" ? "#9C8DBD" : "#4B3F7C", ch = n === "bilal" ? "#F3EEF9" : "#FFB45E", cht = n === "bilal" ? "#9C8DBD" : "#C97A34";
      return `<g>${forme(os(entre(G, P0, 0.4), P0, 42, 38), GENS[n].P.base, GENS[n].P.ombre, 4)}${chaussette({ x: P0.x, y: P0.y - 1 }, a, 1.02, dir, ch, cht)}${forme(manche(H0, G, bas, n === "bilal" ? 92 : 86, n === "bilal" ? 78 : 66, n === "bilal" ? 74 : 56), loin ? melange(c, "#251A55", 0.22) : c, tr, 5)}</g>`;
    };
    const loinG = e.face >= 0;
    s += arriere + jambe(loinG ? -1 : 1, true) + jambe(loinG ? 1 : -1, false);
    const w = mix(1, q.w, 0.4);
    if (n === "bilal") {
      const lon = g.bassin * 0.75, og = -g.ourlet * w + sway + Math.min(0, e.pgx * 0.3), od = g.ourlet * w + sway + Math.max(0, e.pdx * 0.3), y1 = B.y + lon;
      const d = `${courbe([{ x: N.x - 34, y: N.y - 4 }, { x: Sg.x + 8, y: Sg.y - 20 }, { x: Sg.x - 12, y: Sg.y + 30 }, { x: mix(Sg.x, B.x - g.ventre * w, 0.75), y: mix(Sg.y, B.y, 0.6) }, { x: B.x - g.hanche * w * 1.08, y: B.y + 20 }, { x: og, y: y1 }])}${courbe([{ x: og, y: y1 }, { x: mix(og, od, 0.33), y: y1 + 10 }, { x: mix(og, od, 0.66), y: y1 + 8 }, { x: od, y: y1 }], false, true)}${courbe([{ x: od, y: y1 }, { x: B.x + g.hanche * w * 1.08, y: B.y + 20 }, { x: mix(Sd.x, B.x + g.ventre * w, 0.75), y: mix(Sd.y, B.y, 0.6) }, { x: Sd.x + 12, y: Sd.y + 30 }, { x: Sd.x - 8, y: Sd.y - 20 }, { x: N.x + 34, y: N.y - 4 }], false, true)}Z`;
      s += forme(d, t.base, t.trait, 6) + [-0.45, 0.1, 0.55].map((u) => ligne(`M${n1(B.x + g.hanche * u * w)} ${n1(B.y + 30)}Q${n1(B.x + g.hanche * u + sway * 0.4)} ${n1(B.y + lon * 0.5)} ${n1(mix(og, od, (u + 1) / 2))} ${n1(y1 - 12)}`, t.ombre, 5, 0.8)).join("");
      const px = q.sf * 34;
      s += ligne(`M${n1(N.x + px)} ${n1(N.y + 26)}Q${n1(mix(N.x, B.x, 0.3) + px * 1.2)} ${n1(N.y + 100)} ${n1(mix(N.x, B.x, 0.55) + px * 1.2)} ${n1(N.y + 168)}`, "#8652E6", 5) + [44, 92, 140].map((dy) => `<circle cx="${n1(mix(N.x, B.x, dy / g.tronc) + px * 1.12)}" cy="${n1(N.y + dy)}" r="6" fill="#8652E6"/>`).join("");
      const c1 = tt.H({ x: -44 - 8 * tt.T.s, y: 100 }), c2 = tt.H({ x: 44 - 8 * tt.T.s, y: 100 });
      s += forme(`M${n1(c1.x)} ${n1(c1.y)}L${n1(N.x - 36)} ${n1(N.y + 10)}Q${n1(N.x)} ${n1(N.y + 30)} ${n1(N.x + 36)} ${n1(N.y + 10)}L${n1(c2.x)} ${n1(c2.y)}Z`, g.P.ombre, melange(g.P.ombre, "#241B1E", 0.4), 4) + `<path d="M${n1(N.x - 46)} ${n1(N.y - 2)}C${n1(N.x - 22)} ${n1(N.y + 40)} ${n1(N.x + 22)} ${n1(N.y + 40)} ${n1(N.x + 46)} ${n1(N.y - 2)}" fill="none" stroke="#8652E6" stroke-width="14" stroke-linecap="round"/>`;
    } else {
      const y1 = B.y + 44;
      const cap = `${courbe([{ x: Sg.x + 4, y: Sg.y - 8 }, { x: N.x - 76, y: N.y - 26 + e.vv * 0.2 }, { x: N.x, y: N.y - 44 }, { x: N.x + 76, y: N.y - 26 - e.vv * 0.2 }, { x: Sd.x - 4, y: Sd.y - 8 }])}L${n1(N.x)} ${n1(N.y + 60)}Z`;
      s += forme(cap, t.ombre, t.trait, 6);
      const d = `${courbe([{ x: N.x - 40, y: N.y - 6 }, { x: Sg.x + 6, y: Sg.y - 18 }, { x: Sg.x - 14, y: Sg.y + 36 }, { x: mix(Sg.x, B.x - g.ventre * w, 0.8) - 8, y: mix(Sg.y, B.y, 0.6) }, { x: B.x - g.hanche * w * 1.2 + sway * 0.4, y: y1 }])}${courbe([{ x: B.x - g.hanche * w * 1.2 + sway * 0.4, y: y1 }, { x: B.x + sway * 0.4, y: y1 + 12 }, { x: B.x + g.hanche * w * 1.2 + sway * 0.4, y: y1 }], false, true)}${courbe([{ x: B.x + g.hanche * w * 1.2 + sway * 0.4, y: y1 }, { x: mix(Sd.x, B.x + g.ventre * w, 0.8) + 8, y: mix(Sd.y, B.y, 0.6) }, { x: Sd.x + 14, y: Sd.y + 36 }, { x: Sd.x - 6, y: Sd.y - 18 }, { x: N.x + 40, y: N.y - 6 }], false, true)}Z`;
      s += forme(d, t.base, t.trait, 6);
      const px = q.sf * 26, bw = g.hanche * w;
      s += ligne(`M${n1(B.x - bw * 0.72 + px)} ${n1(B.y - 6)}L${n1(B.x - bw * 0.46 + px)} ${n1(B.y - 74)}L${n1(B.x + bw * 0.46 + px)} ${n1(B.y - 74)}L${n1(B.x + bw * 0.72 + px)} ${n1(B.y - 6)}`, t.ombre, 5) + ligne(`M${n1(B.x - bw * 1.1 + sway * 0.4)} ${n1(y1 - 18)}Q${n1(B.x)} ${n1(y1 - 4)} ${n1(B.x + bw * 1.1 + sway * 0.4)} ${n1(y1 - 18)}`, t.ombre, 5);
      const c1 = tt.H({ x: -38 - 8 * tt.T.s, y: 104 }), c2 = tt.H({ x: 38 - 8 * tt.T.s, y: 104 });
      s += forme(`M${n1(c1.x)} ${n1(c1.y)}L${n1(N.x - 30)} ${n1(N.y + 14)}Q${n1(N.x)} ${n1(N.y + 36)} ${n1(N.x + 30)} ${n1(N.y + 14)}L${n1(c2.x)} ${n1(c2.y)}Z`, g.P.ombre, melange(g.P.ombre, "#241B1E", 0.4), 4) + `<path d="M${n1(N.x - 44)} ${n1(N.y - 4)}C${n1(N.x - 24)} ${n1(N.y + 46)} ${n1(N.x + 24)} ${n1(N.y + 46)} ${n1(N.x + 44)} ${n1(N.y - 4)}" fill="none" stroke="${t.clair}" stroke-width="13" stroke-linecap="round"/>`;
      s += [-1, 1].map((k) => ligne(`M${n1(N.x + k * 17 + px)} ${n1(N.y + 38)}Q${n1(N.x + k * 20 + px + e.vv * 0.3)} ${n1(N.y + 70)} ${n1(N.x + k * 18 + px + e.vv * 0.6)} ${n1(N.y + 104)}`, "#DCCAFD", 5)).join("");
      // Le casque, posé autour du cou.
      if (!e.sansCasque) s += `<path d="M${n1(N.x - 66)} ${n1(N.y + 22)}C${n1(N.x - 40)} ${n1(N.y + 74 + e.vv * 0.2)} ${n1(N.x + 40)} ${n1(N.y + 74 - e.vv * 0.2)} ${n1(N.x + 66)} ${n1(N.y + 22)}" fill="none" stroke="#FFB45E" stroke-width="12" stroke-linecap="round"/>` + [-1, 1].map((k) => `<ellipse cx="${n1(N.x + k * 68)}" cy="${n1(N.y + 8)}" rx="19" ry="28" fill="#FFB45E" stroke="#C97A34" stroke-width="5" transform="rotate(${k * 16} ${n1(N.x + k * 68)} ${n1(N.y + 8)})"/>`).join("");
    }
    s += tt.visage + (e.couche === "corps" ? "" : devant);
  }
  void sol; void rgba;
  return s + "</g>";
};

/** Le sens du coude pour qu'il tombe vers le bas (ou monte, `haut`) dans cette pose : à appeler quand on écrit une pose, jamais pendant le mouvement. */
export const sensCoude = (n: Nom, e: Etat, cote: -1 | 1, haut = false): number => {
  const essai = (s: number) => { const q = squelette(n, cote < 0 ? { ...e, gc: s } : { ...e, dc: s }); return cote < 0 ? { c: q.coudeG, S: q.Sg } : { c: q.coudeD, S: q.Sd }; };
  const a = essai(1), b = essai(-1), dy = a.c.y - b.c.y;
  if (Math.abs(dy) < 24) return (a.c.x - b.c.x) * cote > 0 ? 1 : -1;
  return (dy > 0) !== haut ? 1 : -1;
};
/** Une pose complète : ce qui n'est pas dit vient de la pose debout ; les coudes tombent tout seuls. */
export const pose = (n: Nom, p: Partial<Etat> & { coudes?: "bas" | "haut"; coudeG?: [number, number]; coudeD?: [number, number] }): Etat => {
  const { coudes, coudeG, coudeD, ...r } = p, e: Etat = { ...DEBOUT(n), ...r };
  if (coudeG) { e.gex = coudeG[0]; e.gey = coudeG[1]; e.gek = 1; }
  if (coudeD) { e.dex = coudeD[0]; e.dey = coudeD[1]; e.dek = 1; }
  if (r.gc === undefined) e.gc = sensCoude(n, e, -1, coudes === "haut");
  if (r.dc === undefined) e.dc = sensCoude(n, e, 1, coudes === "haut");
  return e;
};
