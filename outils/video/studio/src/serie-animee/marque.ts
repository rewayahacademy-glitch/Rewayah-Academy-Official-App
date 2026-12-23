/**
 * Mini-série animée : l'image « dans la marque » (décidé le 23/12/2026). Des couleurs unies, celles de l'application et rien d'autre ; seuls la peau, les yeux et la bouche gardent les leurs.
 * Un seul blanc par image : la lumière, ou le cahier. Deux signes : l'arche (une porte, une nappe qui s'écarte) et le fil violet qui la coud.
 */
import type { Nom } from "./gens";
import { melange, mix, n1 } from "./maths";

export const M = { encre: "#110E20", nuit: "#25113F", ombre: "#3A1F63", prof: "#4E2983", accent: "#6538E4", violet: "#8652E6", lav: "#BA98FB", lilas: "#DCCAFD", pale: "#EEE6FA", blanc: "#FFFFFF", trame: "#7A45DE" };
export const plein = (d: string, f: string, plus = "") => `<path d="${d}" fill="${f}" ${plus}/>`;
export const trait = (d: string, c: string, e: number, plus = "") => `<path d="${d}" fill="none" stroke="${c}" stroke-width="${e}" stroke-linecap="round" stroke-linejoin="round" ${plus}/>`;
export const bloc = (x: number, y: number, w: number, h: number, f: string, q = 0) => `<rect x="${n1(x)}" y="${n1(y)}" width="${n1(w)}" height="${n1(h)}" rx="${q}" fill="${f}"/>`;
export const rond = (x: number, y: number, r: number, f: string, plus = "") => `<circle cx="${n1(x)}" cy="${n1(y)}" r="${n1(r)}" fill="${f}" ${plus}/>`;

/** L'arche : des montants droits, un plein cintre. `x` : son axe ; `y` : son pied. */
export const arche = (x: number, y: number, w: number, h: number) => `${archeOuverte(x, y, w, h)}Z`;
export const archeOuverte = (x: number, y: number, w: number, h: number) => `M${n1(x - w / 2)} ${n1(y)}V${n1(y - h + w / 2)}A${n1(w / 2)} ${n1(w / 2)} 0 0 1 ${n1(x + w / 2)} ${n1(y - h + w / 2)}V${n1(y)}`;
/** Le fil : une couture qui suit un tracé. */
export const fil = (d: string, e = 6, c = M.lilas) => trait(d, c, e, `stroke-dasharray="${n1(e * 4.6)} ${n1(e * 3.4)}"`);
/** Trois points, le signe de la série. */
export const troisPoints = (x: number, y: number, k = 1, c = M.violet) => [-1, 0, 1].map((i) => trait(`M${n1(x + (i * 34 - 11) * k)} ${n1(y + 15 * k)}L${n1(x + (i * 34 + 11) * k)} ${n1(y - 15 * k)}`, c, 10 * k)).join("");

// Un objet étranger à la marque prend le violet de même clarté.
const RAMPE: [number, string][] = [[0, M.encre], [0.1, M.nuit], [0.2, M.ombre], [0.29, M.prof], [0.45, M.violet], [0.68, M.lav], [0.83, M.lilas], [0.93, M.pale], [1, M.pale]];
const hex = (h: string) => { const q = h.length === 4 ? [...h.slice(1)].map((c) => c + c).join("") : h.slice(1); return [0, 2, 4].map((i) => parseInt(q.slice(i, i + 2), 16)); };
const ramene = (h: string) => { const [a, b, c] = hex(h), y = (0.3 * a + 0.59 * b + 0.11 * c) / 255, i = Math.max(1, RAMPE.findIndex(([v]) => y <= v)), [u, A] = RAMPE[i - 1], [v, B] = RAMPE[i], k = (y - u) / (v - u), X = hex(A), Y = hex(B); return `#${X.map((q, j) => Math.round(mix(q, Y[j], k)).toString(16).padStart(2, "0")).join("")}`; };
/** Repeint un dessin entier ; `garde` : ce qui ne bouge pas (une peau). */
export const enMarque = (s: string, garde: Record<string, string> = {}) => s.replace(/#(?:[0-9A-Fa-f]{6}|[0-9A-Fa-f]{3})\b/g, (h) => garde[h.toUpperCase()] ?? ramene(h));

/** Leurs habits. La peau et le visage ne sont pas dans cette liste : ils ne changent jamais. */
const bord = (c: string) => melange(c, "#110E20", 0.35).toUpperCase(); // le contour du voile, calculé dans `gens.ts`
const HABITS: Record<Nom, Record<string, string>> = {
  khadija: {},
  bilal: { "#F3EEF9": M.pale, "#FBF9FE": M.pale, "#CBC0DE": M.lilas, "#DDD5EA": M.lilas, "#CFC4E2": M.lilas, "#A598C4": M.lav, "#9C8DBD": M.lav, "#AA9FC3": M.lav },
  maman: { [bord("#CDB9B4")]: M.violet, "#F1E7DA": M.lilas, "#D9C3A8": M.lav, "#CDB9B4": M.lav, "#FFF3E0": M.pale, "#8B3F7D": M.accent, "#4C1B47": M.ombre, "#64285B": M.prof, "#AE5D9D": M.violet, "#D98BC4": M.violet, "#C98B3C": M.violet, "#C9743F": M.violet, "#E29A63": M.lav, "#F7C58B": M.lilas, "#FFB45E": M.lav, "#8B7D80": M.lav, "#F3D9B8": M.lilas, "#B98F66": M.lav },
  nafi: { [bord("#D9803A")]: M.accent, "#FFB45E": M.lav, "#D9803A": M.violet, "#FFD79A": M.lilas, "#FFF3E0": M.lilas, "#D9C3A8": M.lav },
  yahya: { "#FFB45E": M.lav, "#C97A34": M.violet },
};
export const habille = (n: Nom, s: string) => s.replace(/#[0-9A-Fa-f]{6}\b/g, (h) => HABITS[n][h.toUpperCase()] ?? h);

/** Une ombre plate et franche, du côté opposé à la lumière (`dx`). */
export const ombrePlate = (id: string, dx: number, s: string, c = M.prof, o = 0.38) => `<filter id="${id}" x="-12%" y="-8%" width="124%" height="116%" color-interpolation-filters="sRGB"><feOffset in="SourceAlpha" dx="${dx}" dy="10" result="d"/><feComposite in="SourceAlpha" in2="d" operator="out" result="f"/><feFlood flood-color="${c}" flood-opacity="${o}"/><feComposite in2="f" operator="in" result="o"/><feMerge><feMergeNode in="SourceGraphic"/><feMergeNode in="o"/></feMerge></filter><g filter="url(#${id})">${s}</g>`;

/** La pantoufle. (0, 0) : sous le talon et la pointe, au milieu ; la pointe à gauche. */
export const PANTOUFLE = plein("M-150 0C-176 -2 -178 -34 -152 -40H138C170 -38 172 -2 142 0Z", M.nuit) + plein("M-20 -38C30 -64 118 -66 146 -38Z", M.lilas) + plein("M-156 -36C-176 -112 -110 -168 -30 -152C14 -142 34 -96 36 -34Z", M.lav, `stroke="${M.nuit}" stroke-width="8" stroke-linejoin="round"`)
  + trait("M-26 -150C14 -138 30 -94 32 -40", M.pale, 16) + trait("M-134 -58C-142 -96 -114 -126 -82 -130", M.lilas, 9) + Array.from({ length: 9 }, (_, i) => { const a = (i / 9) * Math.PI * 2; return rond(-70 + Math.cos(a) * 26, -150 + Math.sin(a) * 26, 14, M.pale, `stroke="${M.nuit}" stroke-width="6"`); }).join("") + rond(-70, -150, 30, M.pale) + trait("M-84 -160q8 -10 20 -8", M.lilas, 6);
