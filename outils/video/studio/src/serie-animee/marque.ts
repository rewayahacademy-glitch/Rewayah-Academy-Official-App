/**
 * Mini-série animée : l'image « dans la marque » (décidé le 23/12/2026). Des couleurs unies, celles de l'application et rien d'autre ; seuls la peau, les yeux et la bouche gardent les leurs.
 * Un seul blanc par image : la lumière, ou le cahier. Deux signes : l'arche (une porte, une nappe qui s'écarte) et le fil violet qui la coud.
 * La profondeur se fait par la clarté : derrière un visage, `nuit` ou `encre` (ou `lilas`), jamais `accent` ni `violet`, qui ont la clarté de la peau et l'avalent.
 */
import { GENS, type Nom } from "./gens";
import { dessinMain, type PoseMain } from "./mains";
import { bout, manche, melange, mix, n1, os, RAD } from "./maths";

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
/** Trois points de couture, les mêmes que sur l'arche, puis le bout du fil qui dépasse. Environ 116 × 44 pour `k` = 1, le milieu en (x, y). */
export const troisPoints = (x: number, y: number, k = 1, c = M.lilas) => `<g transform="translate(${n1(x)} ${n1(y)}) rotate(-9) scale(${k})">${[-54, -20, 14].map((u) => trait(`M${u + 5} 2H${u + 25}`, c, 10)).join("")}${trait("M41 2C56 1 62 13 53 17C45 20 42 10 50 5C56 1 62 -1 66 -9", c, 4)}</g>`;

// Un objet étranger à la marque prend le violet de même clarté.
const RAMPE: [number, string][] = [[0, M.encre], [0.1, M.nuit], [0.2, M.ombre], [0.29, M.prof], [0.45, M.violet], [0.68, M.lav], [0.83, M.lilas], [0.93, M.pale], [1, M.pale]];
const hex = (h: string) => { const q = h.length === 4 ? [...h.slice(1)].map((c) => c + c).join("") : h.slice(1); return [0, 2, 4].map((i) => parseInt(q.slice(i, i + 2), 16)); };
const ramene = (h: string) => { const [a, b, c] = hex(h), y = (0.3 * a + 0.59 * b + 0.11 * c) / 255, i = Math.max(1, RAMPE.findIndex(([v]) => y <= v)), [u, A] = RAMPE[i - 1], [v, B] = RAMPE[i], k = (y - u) / (v - u), X = hex(A), Y = hex(B); return `#${X.map((q, j) => Math.round(mix(q, Y[j], k)).toString(16).padStart(2, "0")).join("")}`; };
/** Repeint un dessin entier ; `garde` : ce qui ne bouge pas (une peau). */
export const enMarque = (s: string, garde: Record<string, string> = {}) => s.replace(/#(?:[0-9A-Fa-f]{6}|[0-9A-Fa-f]{3})\b/g, (h) => garde[h.toUpperCase()] ?? ramene(h));

/** Leurs habits. La peau et le visage ne sont pas dans cette liste : ils ne changent jamais. */
const bord = (c: string) => melange(c, "#110E20", 0.35).toUpperCase(); // le contour du voile, calculé dans `gens.ts`
const HABITS: Record<Nom, Record<string, string>> = {
  khadija: { [bord("#351670")]: M.lav, "#6F48C9": M.lav, "#43278E": M.violet, "#C98B3C": M.violet },
  bilal: { "#F3EEF9": M.lilas, "#FBF9FE": M.pale, "#CBC0DE": M.lav, "#DDD5EA": M.lilas, "#CFC4E2": M.lav, "#A598C4": M.violet, "#9C8DBD": M.violet, "#AA9FC3": M.lav },
  maman: { [bord("#CDB9B4")]: M.violet, "#F1E7DA": M.lilas, "#D9C3A8": M.lav, "#CDB9B4": M.lav, "#FFF3E0": M.pale, "#8B3F7D": M.accent, "#4C1B47": M.ombre, "#64285B": M.prof, "#AE5D9D": M.violet, "#D98BC4": M.violet, "#C98B3C": M.violet, "#C9743F": M.violet, "#E29A63": M.lav, "#F7C58B": M.lilas, "#FFB45E": M.lav, "#8B7D80": M.lav, "#F3D9B8": M.lilas, "#B98F66": M.lav },
  nafi: { [bord("#D9803A")]: M.accent, "#FFB45E": M.lav, "#D9803A": M.violet, "#FFD79A": M.lilas, "#FFF3E0": M.lilas, "#D9C3A8": M.lav },
  yahya: { "#FFB45E": M.lilas, "#C97A34": M.violet, "#3A2C78": M.prof, "#251A55": M.ombre, "#170F3A": M.lav, "#54439E": M.violet, "#7D6FB0": M.lav, "#4B3F7C": M.violet, [melange("#7D6FB0", "#251A55", 0.22).toUpperCase()]: M.violet },
};
export const habille = (n: Nom, s: string) => s.replace(/#[0-9A-Fa-f]{6}\b/g, (h) => HABITS[n][h.toUpperCase()] ?? h);

/** Une ombre plate et franche, du côté opposé à la lumière (`dx`). */
export const ombrePlate = (id: string, dx: number, s: string, c = M.prof, o = 0.38) => `<filter id="${id}" x="-12%" y="-8%" width="124%" height="116%" color-interpolation-filters="sRGB"><feOffset in="SourceAlpha" dx="${dx}" dy="10" result="d"/><feComposite in="SourceAlpha" in2="d" operator="out" result="f"/><feFlood flood-color="${c}" flood-opacity="${o}"/><feComposite in2="f" operator="in" result="o"/><feMerge><feMergeNode in="SourceGraphic"/><feMergeNode in="o"/></feMerge></filter><g filter="url(#${id})">${s}</g>`;

/** La pantoufle, basse et longue, ouverte au talon, un bourrelet de laine au bord. (0, 0) : sous la semelle, au milieu ; la pointe à gauche ; environ 340 × 140. */
const SEMELLE = plein("M-158 0C-188 -2 -190 -32 -166 -36H150C180 -36 182 -2 152 0Z", M.prof, `stroke="${M.nuit}" stroke-width="8" stroke-linejoin="round"`), COUTURE = trait("M-150 -20H138", M.violet, 5, 'stroke-dasharray="16 12"');
const DESSUS = plein("M-60 -38C0 -72 128 -74 158 -40Z", M.lilas, `stroke="${M.nuit}" stroke-width="8" stroke-linejoin="round"`) + plein("M-20 -40C30 -60 110 -62 134 -44Z", M.lav)
  + plein("M-170 -34C-190 -76 -160 -108 -112 -120C-56 -132 10 -108 44 -36Z", M.lav, `stroke="${M.nuit}" stroke-width="8" stroke-linejoin="round"`) + trait("M-150 -58C-156 -80 -136 -98 -108 -104", M.lilas, 10);
const LAINE = (() => { const p = [[-64, -124], [-40, -118], [-18, -106], [2, -90], [18, -72], [32, -52]]; return p.map(([x, y]) => rond(x, y, 19, M.pale, `stroke="${M.nuit}" stroke-width="8"`)).join("") + p.map(([x, y]) => rond(x, y, 19, M.pale)).join("") + p.slice(1, 5).map(([x, y]) => trait(`M${x - 6} ${y + 4}q6 -8 13 -2`, M.lilas, 5)).join(""); })();
export const PANTOUFLE = SEMELLE + DESSUS + COUTURE + LAINE;
/** La même, décousue : la semelle pend du bout, tenue au talon (`ouvre` : degrés) ; `points` : combien de gros points de travers la recousent (0 à 8), `fil` : le bout qui dépasse, à dessiner par le plan. */
export const POINTS: [number, number, number][] = [[-146, 24, 46], [-112, -38, 54], [-76, 14, 40], [-44, -26, 58], [-6, 38, 48], [30, -12, 60], [68, 30, 44], [106, -32, 56]];
export const pantoufleDecousue = (ouvre: number, points = 0) => `<g transform="rotate(${n1(-ouvre)} 156 -18)">${SEMELLE}${COUTURE}</g>` + (ouvre > 1.5 ? plein(`M-164 -36H150L-150 ${n1(-36 + Math.min(10, ouvre * 0.7))}Z`, M.nuit) : "") + DESSUS + LAINE
  + POINTS.slice(0, Math.ceil(points)).map(([x, a, l], i) => { const u = Math.min(1, points - i); return `<g transform="translate(${x} -36) rotate(${a})">${trait(`M0 ${-l / 2}V${n1(-l / 2 + l * u)}`, M.nuit, 15)}${trait(`M0 ${-l / 2}V${n1(-l / 2 + l * u)}`, M.violet, 9)}${rond(0, -l / 2, 5, M.nuit)}</g>`; }).join("");
/** Une corde tressée le long d'un tracé. */
export const corde = (d: string, e = 15) => trait(d, M.nuit, e + 8) + trait(d, M.lav, e) + trait(d, M.violet, e, `stroke-dasharray="${n1(e * 0.34)} ${n1(e * 0.95)}" stroke-linecap="butt"`).replace('stroke-linecap="round"', "");
/** Une aiguille, la pointe en (0, 0), son chas au bout ; `a` : vers où elle pointe. */
export const aiguille = (x: number, y: number, a: number, k = 1) => `<g transform="translate(${n1(x)} ${n1(y)}) rotate(${n1(a)}) scale(${k})">${plein("M0 0C-30 -7 -104 -8 -124 -5Q-134 0 -124 5C-104 8 -30 7 0 0Z", M.pale, `stroke="${M.nuit}" stroke-width="5" stroke-linejoin="round" paint-order="stroke"`)}${trait("M-120 0H-108", M.nuit, 4)}</g>`;

/** Un liseré de lumière sur le bord d'où elle vient (`dx`, `dy` : vers où l'ombre fuit). */
export const lisere = (id: string, dx: number, dy: number, s: string, c = M.lilas, o = 0.5) => `<filter id="${id}" x="-5%" y="-5%" width="110%" height="110%" color-interpolation-filters="sRGB"><feOffset in="SourceAlpha" dx="${dx}" dy="${dy}" result="d"/><feComposite in="SourceAlpha" in2="d" operator="out" result="b"/><feFlood flood-color="${c}" flood-opacity="${o}"/><feComposite in2="b" operator="in" result="l"/><feMerge><feMergeNode in="SourceGraphic"/><feMergeNode in="l"/></feMerge></filter><g filter="url(#${id})">${s}</g>`;

/** Une ombre portée, plate et franche : elle décolle un bras d'une table. */
export const ombrePortee = (id: string, dx: number, dy: number, s: string, c = M.prof, o = 0.5) => `<filter id="${id}" x="-30%" y="-30%" width="160%" height="160%" color-interpolation-filters="sRGB"><feOffset in="SourceAlpha" dx="${dx}" dy="${dy}" result="d"/><feFlood flood-color="${c}" flood-opacity="${o}"/><feComposite in2="d" operator="in" result="o"/><feMerge><feMergeNode in="o"/><feMergeNode in="SourceGraphic"/></feMerge></filter><g filter="url(#${id})">${s}</g>`;

/** La manche de chacun, dans la marque : le tissu, son trait, son pli, son revers. */
export const TISSU: Record<"bilal" | "khadija" | "maman", { base: string; trait: string; pli: string; revers: string }> = {
  bilal: { base: M.lilas, trait: M.violet, pli: M.lav, revers: M.violet }, khadija: { base: "#DCCDFB", trait: "#8D6FD2", pli: "#B49BEA", revers: M.violet }, maman: { base: M.accent, trait: M.nuit, pli: M.prof, revers: M.lav },
};
type P2 = [number, number];
/**
 * Un bras en très gros : l'épaule, le coude, le poignet, la main. La manche a un revers et s'arrête avant le poignet : on voit la peau, puis la main.
 * `l` : ses largeurs à l'épaule, au coude, au revers. `paume` : on voit le creux de la main, plus clair, ses lignes, pas les ongles. `fondu` : le coude se perd dans un corps déjà dessiné (l'épaule ne sert qu'à donner la direction).
 */
export const membre = (n: keyof typeof TISSU, S: P2, C: P2, P: P2, angle: number, m: PoseMain, miroir: 1 | -1, k: number, l: P3, fondu = false, paume = false) => {
  const T = TISSU[n], q0 = GENS[n].P, q = q0, qm = paume ? { ...q0, base: melange(q0.base, "#E0AC86", 0.42) } : q0, d = Math.hypot(P[0] - C[0], P[1] - C[1]) || 1, u = [(P[0] - C[0]) / d, (P[1] - C[1]) / d], v = [-u[1], u[0]], a = angle * RAD, main = [Math.cos(a), Math.sin(a)];
  const sur = (r: number) => ({ x: P[0] - u[0] * r * k, y: P[1] - u[1] * r * k }), fin = sur(21), s = { x: S[0], y: S[1] }, c = { x: C[0], y: C[1] }, avant = (r: number) => ({ x: P[0] + main[0] * r * k, y: P[1] + main[1] * r * k });
  // La main d'abord, puis le poignet par-dessus (il cache la racine de la paume), puis un aplat qui efface son trait dans la paume.
  const e = Math.max(m.l, 0.86), lignes = paume ? `<g transform="translate(${n1(P[0])} ${n1(P[1])}) rotate(${n1(angle)}) scale(${n1(k * 100) / 100} ${n1(k * miroir * 100) / 100})" fill="none" stroke="${q0.ombre}" stroke-width="2.6" stroke-linecap="round" opacity=".55"><path d="M16 -15C28 -8 33 4 30 17M27 -19C36 -12 44 -8 52 -9M24 21C32 10 42 4 52 3M66 -19v5M68 -8v5M67 5v5M58 16v4"/></g>` : "", peau = `${dessinMain({ x: P[0], y: P[1] }, angle, m, miroir, k, qm, !paume)}${lignes}<path d="${manche(sur(46), sur(0), avant(17), 38 * k, 37 * k * e, 41 * k * m.l)}" fill="${qm.base}" stroke="${q.ombre}" stroke-width="${n1(5 * k)}" stroke-linejoin="round" paint-order="stroke"/><path d="${os(sur(3), avant(25), 34 * k * e, 37 * k * m.l)}" fill="${qm.base}"/>`;
  const robe = `fill="${T.base}" stroke="${T.trait}" stroke-width="7" stroke-linejoin="round" paint-order="stroke"`;
  const tissu = fondu ? `<path d="${bout(c, fin, l[1], l[2])}" ${robe}/>${rond(c.x + (s.x - c.x) * 0.07, c.y + (s.y - c.y) * 0.07, l[1] / 2 - 1, T.base)}` : `<path d="${manche(s, c, fin, l[0], l[1], l[2])}" ${robe}/>`;
  const travers = (r: number, e: number) => { const o = sur(r); return `M${n1(o.x + v[0] * e)} ${n1(o.y + v[1] * e)}L${n1(o.x - v[0] * e)} ${n1(o.y - v[1] * e)}`; }, w = l[2] / 2;
  const plis = [0.28, 0.52].map((t, i) => { const o = { x: mix(c.x, fin.x, t), y: mix(c.y, fin.y, t) }, g = i ? 1 : -1; return trait(`M${n1(o.x + v[0] * w * 0.86 * g)} ${n1(o.y + v[1] * w * 0.86 * g)}q${n1(-v[0] * w * 0.5 * g + u[0] * 14)} ${n1(-v[1] * w * 0.5 * g + u[1] * 14)} ${n1(-v[0] * w * 0.95 * g + u[0] * 6)} ${n1(-v[1] * w * 0.95 * g + u[1] * 6)}`, T.pli, 6); }).join("");
  return peau + tissu + plis + trait(travers(22, w), T.trait, 30) + trait(travers(22, w), T.revers, 17);
};
type P3 = [number, number, number];
/** Un bras sans sa manche : la peau, et à l'épaule le bout de tissu déchiré qui reste (`reste` : de l'épaule au coude, 0 à 1). `l` : ses largeurs à l'épaule, au coude, au poignet. */
export const membreNu = (n: keyof typeof TISSU, S: P2, C: P2, P: P2, angle: number, m: PoseMain, miroir: 1 | -1, k: number, l: P3, reste = 0.42) => {
  const T = TISSU[n], q = GENS[n].P, d = Math.hypot(P[0] - C[0], P[1] - C[1]) || 1, u = [(P[0] - C[0]) / d, (P[1] - C[1]) / d], a = angle * RAD, main = [Math.cos(a), Math.sin(a)], s = { x: S[0], y: S[1] }, c = { x: C[0], y: C[1] }, sur = (r: number) => ({ x: P[0] - u[0] * r * k, y: P[1] - u[1] * r * k }), avant = (r: number) => ({ x: P[0] + main[0] * r * k, y: P[1] + main[1] * r * k });
  const peau = `${dessinMain({ x: P[0], y: P[1] }, angle, m, miroir, k, q, true)}<path d="${manche(s, c, sur(-2), l[0], l[1], l[2])}" fill="${q.base}" stroke="${q.ombre}" stroke-width="${n1(5 * k)}" stroke-linejoin="round" paint-order="stroke"/><path d="${manche(sur(30), sur(0), avant(17), l[2] * 0.98, l[2] * 0.96, 41 * k * m.l)}" fill="${q.base}"/>${trait(`M${n1(mix(c.x, P[0], 0.2) - u[1] * l[1] * 0.24)} ${n1(mix(c.y, P[1], 0.2) + u[0] * l[1] * 0.24)}L${n1(mix(c.x, P[0], 0.62) - u[1] * l[2] * 0.26)} ${n1(mix(c.y, P[1], 0.62) + u[0] * l[2] * 0.26)}`, q.ombre, 5, 'opacity=".5"')}`;
  if (reste <= 0) return peau;
  // Le bout de manche : un tube court, dont le bord est en dents de tissu.
  const dl = Math.hypot(C[0] - S[0], C[1] - S[1]) || 1, w = [(C[0] - S[0]) / dl, (C[1] - S[1]) / dl], v = [-w[1], w[0]], L = dl * reste, r = l[0] * 0.56, pt = (x: number, y: number) => `${n1(S[0] + w[0] * x + v[0] * y)} ${n1(S[1] + w[1] * x + v[1] * y)}`, dents = [0, 0.34, 0.06, 0.4, 0.1, 0.3, 0.02].map((h, i) => `L${pt(L * (0.82 + h * 0.6), r * (1.06 - (i / 6) * 2.12))}`).join("");
  return peau + plein(`M${pt(0, -l[0] / 2)}A${n1(l[0] / 2)} ${n1(l[0] / 2)} 0 0 0 ${pt(0, l[0] / 2)}${dents}Z`, T.base, `stroke="${T.trait}" stroke-width="7" stroke-linejoin="round" paint-order="stroke"`) + trait(`M${pt(L * 0.86, r * 0.62)}l${n1(w[0] * 30 + v[0] * 6)} ${n1(w[1] * 30 + v[1] * 6)}M${pt(L * 0.86, -r * 0.3)}l${n1(w[0] * 24 - v[0] * 7)} ${n1(w[1] * 24 - v[1] * 7)}`, T.trait, 4);
};
