/**
 * Mini-série animée : les mains. Une paume, quatre doigts et un pouce articulés : chaque pose est une liste d'angles, on passe de l'une à l'autre sans saut.
 * Le poignet est en (0, 0), les doigts partent vers +x ; le pouce est du côté des y négatifs. Une main adulte fait environ 110 unités.
 */
import { courbe, mix, n1, Pt, RAD } from "./maths";

/** Pour chaque doigt : l'angle à la base, puis ce qu'il ajoute aux deux plis (degrés), et sa longueur (1 = entière). */
type Doigt = [number, number, number, number];
export type PoseMain = {
  d: [Doigt, Doigt, Doigt, Doigt]; p: Doigt;
  /** Largeur de la paume (1 à plat, 0,6 de profil). */ l: number;
  /** 1 : le pouce passe devant les doigts. */ devant: number;
  /** 1 : le poing fermé (les doigts se replient sur la paume) ; `index` : l'index reste tendu. */ poing: number; index: number;
};
const D = (a: number, b: number, c: number, l = 1): Doigt => [a, b, c, l];
const FERME: [Doigt, Doigt, Doigt, Doigt] = [D(20, 40, 40, 0.8), D(22, 40, 40, 0.8), D(24, 40, 40, 0.8), D(26, 40, 40, 0.8)];
export const MAINS = {
  /** Au repos, à demi fermée, vue de côté. */
  repos: { d: [D(2, 12, 12), D(5, 15, 14), D(8, 18, 16), D(11, 22, 18)], p: D(-20, 18, 14, 0.95), l: 0.8, devant: 1, poing: 0, index: 0 },
  /** Ouverte, paume offerte. */
  ouverte: { d: [D(-9, 4, 2), D(-2, 5, 3), D(6, 6, 4), D(15, 8, 5)], p: D(-60, 16, 10), l: 1, devant: 0, poing: 0, index: 0 },
  /** Les doigts écartés : la stupeur. */
  etoile: { d: [D(-25, 2, 0), D(-8, 2, 0), D(9, 2, 0), D(28, 2, 0)], p: D(-78, 12, 6, 1.05), l: 1.05, devant: 0, poing: 0, index: 0 },
  poing: { d: FERME, p: D(-10, 40, 30), l: 0.95, devant: 1, poing: 1, index: 0 },
  index: { d: FERME, p: D(-10, 40, 30), l: 0.95, devant: 1, poing: 1, index: 1 },
  /** Tient un petit objet entre le pouce et l'index (un papier, une aiguille). */
  pince: { d: [D(14, 34, 22, 1), D(24, 40, 26, 0.95), D(31, 44, 28, 0.9), D(38, 48, 30, 0.85)], p: D(-4, 16, 14, 1.12), l: 0.82, devant: 1, poing: 0, index: 0 },
  /** À plat sur la table ou sur le cœur, les doigts serrés. */
  plate: { d: [D(-5, 4, 5), D(0, 4, 6), D(5, 5, 7), D(11, 7, 8)], p: D(-38, 16, 12), l: 0.94, devant: 0, poing: 0, index: 0 },
} satisfies Record<string, PoseMain>;
export type NomMain = keyof typeof MAINS;

/** Une pose en nombres, pour la faire passer par un ressort. */
export const mainEnNombres = (m: PoseMain): number[] => [...m.d.flat(), ...m.p, m.l, m.devant, m.poing, m.index];
export const nombresEnMain = (v: ArrayLike<number>): PoseMain => ({ d: [[v[0], v[1], v[2], v[3]], [v[4], v[5], v[6], v[7]], [v[8], v[9], v[10], v[11]], [v[12], v[13], v[14], v[15]]], p: [v[16], v[17], v[18], v[19]], l: v[20], devant: v[21], poing: v[22], index: v[23] });
export const melangeMain = (a: PoseMain, b: PoseMain, k: number): PoseMain => { const x = mainEnNombres(a), y = mainEnNombres(b); return nombresEnMain(x.map((v, i) => mix(v, y[i], k))); };

const LONG = [[23, 17, 13], [26, 19, 14], [24, 18, 13], [18, 14, 11]], GROS = [16, 16.5, 15.5, 13.5], BASE: Pt[] = [{ x: 45, y: -16.5 }, { x: 48, y: -5.2 }, { x: 46, y: 6.4 }, { x: 40, y: 16.6 }];
const chaine = (o: Pt, d: Doigt, l: number[]): Pt[] => {
  let a = d[0]; const r = [o];
  l.forEach((q, i) => { if (i) a += d[i]; const u = r[r.length - 1]; r.push({ x: u.x + Math.cos(a * RAD) * q * d[3], y: u.y + Math.sin(a * RAD) * q * d[3] }); });
  return r;
};
export type PeauMain = { base: string; ombre: string; lumiere: string };
/**
 * Dessine une main. `angle` : la direction des doigts (0 vers la droite, −90 vers le haut). `miroir` −1 : le pouce de l'autre côté.
 * `ongles` : dessus de la main visible.
 */
export const dessinMain = (o: Pt, angle: number, m: PoseMain, miroir: number, k: number, peau: PeauMain, ongles = false): string => {
  const tr = (d: string, w: number, c: string) => `<path d="${d}" stroke="${c}" stroke-width="${n1(w)}" stroke-linecap="round" stroke-linejoin="round" fill="none"/>`;
  const bord = 5, tete = `<g transform="translate(${n1(o.x)} ${n1(o.y)}) rotate(${n1(angle)}) scale(${n1(k * 100) / 100} ${n1(k * miroir * 100) / 100})">`;
  if (m.poing > 0.5) {
    // Le poing : une forme ronde, trois sillons, le pouce posé dessus.
    const ix = m.index > 0.5 ? tr("M30 -15L92 -17", 17.5 + bord, peau.ombre) + tr("M30 -15L92 -17", 17.5, peau.base) + (ongles ? `<ellipse cx="94" cy="-19" rx="5" ry="3.6" fill="${peau.lumiere}"/>` : "") : "";
    const f = "M-6 -17C8 -25 34 -29 50 -23C62 -18 65 -7 63 4C62 17 55 25 42 27C26 29 8 25 -6 17Z";
    return `${tete}${ix}<path d="${f}" fill="${peau.base}" stroke="${peau.ombre}" stroke-width="${bord}" stroke-linejoin="round" paint-order="stroke"/>`
      + `<path d="M40 -7L61 -6M38 5L62 6M36 16L55 18" stroke="${peau.ombre}" stroke-width="2.8" stroke-linecap="round" opacity=".75"/>`
      + tr("M12 -9C24 -13 36 -8 41 1C44 8 41 14 36 17", 15 + bord, peau.ombre) + tr("M4 -8C22 -14 36 -8 41 1C44 8 41 14 36 17", 15, peau.base) + `</g>`;
  }
  const b = BASE.map((q) => ({ x: q.x, y: q.y * m.l }));
  const doigt = (i: number) => {
    const c = chaine(b[i], m.d[i], LONG[i]), d = courbe([{ x: b[i].x - 20, y: b[i].y * 0.8 }, ...c], false, false, 0.85), bout = c[3], avant = c[2], g = GROS[i];
    return tr(d, g + bord, peau.ombre) + tr(d, g, peau.base) + (ongles && m.d[i][1] < 30 ? `<ellipse cx="${n1(bout.x)}" cy="${n1(bout.y)}" rx="4.4" ry="3.3" fill="${peau.lumiere}" transform="rotate(${n1(Math.atan2(bout.y - avant.y, bout.x - avant.x) / RAD)} ${n1(bout.x)} ${n1(bout.y)})"/>` : "");
  };
  const o1 = { x: 15, y: -14 * m.l }, pc = chaine(o1, m.p, [23, 19, 14]), pd = courbe([{ x: 2, y: -5 * m.l }, ...pc], false, false, 0.85);
  const pouce = tr(pd, 17 + bord, peau.ombre) + tr(pd, 17, peau.base);
  const h = 22 * m.l, paume = `M-6 ${n1(-h * 0.76)}C8 ${n1(-h * 1.02)} 30 ${n1(-h * 1.16)} 46 ${n1(-h * 1.06)}C56 ${n1(-h * 0.7)} 56 ${n1(h * 0.75)} 42 ${n1(h * 1.12)}C28 ${n1(h * 1.18)} 8 ${n1(h * 1.0)} -6 ${n1(h * 0.76)}Z`;
  const contour = `<path d="${paume}" fill="${peau.base}" stroke="${peau.ombre}" stroke-width="${bord}" stroke-linejoin="round" paint-order="stroke"/>`;
  // La paume repasse sans contour par-dessus la racine des doigts : ils en sortent, ils ne sont pas collés dessus.
  const dessus = `<path d="M-5 ${n1(-h * 0.72)}C8 ${n1(-h * 0.98)} 28 ${n1(-h * 1.1)} 41 ${n1(-h * 0.98)}C48 ${n1(-h * 0.6)} 48 ${n1(h * 0.62)} 37 ${n1(h * 1.02)}C26 ${n1(h * 1.1)} 8 ${n1(h * 0.94)} -5 ${n1(h * 0.72)}Z" fill="${peau.base}"/>`;
  const racine = `<path d="M-4 ${n1(-8 * m.l)}L${n1(o1.x + 5)} ${n1(o1.y + 1.5)}" stroke="${peau.base}" stroke-width="17" stroke-linecap="round"/>`;
  return `${tete}${m.devant < 0.5 ? pouce : ""}${contour}${doigt(3)}${doigt(2)}${doigt(1)}${doigt(0)}${dessus}${m.devant < 0.5 ? "" : pouce + racine}</g>`;
};
