/**
 * Mini-série animée : la chèvre, dans la marque. Une tête qui mâche (la mâchoire tourne, jamais les yeux), un corps souple, et elle dort en boule.
 * Tête : le milieu du front en (0, 0) environ, 330 unités de haut sans les cornes. Corps : le sol à y = 0, elle regarde vers la droite. Seuls ses yeux gardent leur couleur.
 */
import { M, plein, rond, trait } from "./marque";
import { borne, courbe, mix, n1, type Pt } from "./maths";
import { boudin, masse } from "./minou";

const POIL = M.pale, BORD = M.violet, TACHE = M.nuit, OMBRE = M.lilas, CORNE = M.lav, IRIS = "#FFB84D";
type P2 = [number, number];
export type TeteBique = { /** La mâchoire, de côté (−1 à 1) et vers le bas (0 à 1). */ mx: number; my: number; /** Elle bêle : 0 fermée, 1 grande ouverte. */ ouvre: number; /** 0 fermés, 0,55 elle s'en moque, 1 ouverts, 1,3 stupéfaite. */ yeux: number; rx: number; ry: number; lacet: number; tangage: number; roulis: number; /** −1 dressées, 0 à plat, 1 tombantes. */ oreilles: number; /** Ce qui dépasse de sa bouche (un dessin, l'origine au bord des lèvres). */ bouche: string };
export const TETE_BIQUE: TeteBique = { mx: 0, my: 0, ouvre: 0, yeux: 0.6, rx: 0, ry: 0, lacet: 0, tangage: 0, roulis: 0, oreilles: 0, bouche: "" };
/** Elle mâche : `t` en secondes, `v` tours par seconde. */
export const mache = (t: number, v = 1.7, a = 1): Pick<TeteBique, "mx" | "my"> => ({ mx: Math.sin(t * v * 2 * Math.PI) * a, my: (0.45 + 0.55 * Math.cos(t * v * 2 * Math.PI)) * a });

/** Ses deux cornes seules, pour les faire dépasser derrière quelqu'un. (0, 0) : entre leurs racines. */
export const cornes = (x: number, y: number, k: number, r = 0) => `<g transform="translate(${n1(x)} ${n1(y)}) rotate(${n1(r)}) scale(${n1(k * 1000) / 1000})">${[-1, 1].map((c) => { const p: P2[] = [[c * 38, 24], [c * 58, -62], [c * 112, -132], [c * 178, -150]]; return masse([boudin(p, [50, 42, 29, 11])], CORNE, BORD, 6) + [0.12, 0.26, 0.4, 0.54, 0.68].map((u) => { const i = Math.min(2, Math.floor(u * 3)), f = u * 3 - i, o: P2 = [mix(p[i][0], p[i + 1][0], f), mix(p[i][1], p[i + 1][1], f)], d = Math.atan2(p[i + 1][1] - p[i][1], p[i + 1][0] - p[i][0]), l = mix(20, 9, u); return trait(`M${n1(o[0] - Math.sin(d) * l)} ${n1(o[1] + Math.cos(d) * l)}Q${n1(o[0] + Math.cos(d) * 7)} ${n1(o[1] + Math.sin(d) * 7)} ${n1(o[0] + Math.sin(d) * l)} ${n1(o[1] - Math.cos(d) * l)}`, BORD, 6); }).join(""); }).join("")}</g>`;
/** `couche` : « dessous » (oreilles, cornes, mâchoire), « dessus » (le crâne, les yeux) ; entre les deux, le plan glisse ce qu'elle a dans la bouche. */
export const teteBique = (x: number, y: number, k: number, e: Partial<TeteBique>, id: string, couche: "tout" | "dessous" | "dessus" = "tout") => {
  const h = { ...TETE_BIQUE, ...e }, lx = borne(h.lacet, -1.3, 1.3) * 26, ty = borne(h.tangage, -1.3, 1.3) * 16, m = h.mx * 17, bas = h.my * 13 + h.ouvre * 58;
  const C: Pt[] = [[0, -170], [-64, -160], [-100, -102], [-97, -38], [-80, 30], [-66, 86], [-60, 118], [0, 134], [60, 118], [66, 86], [80, 30], [97, -38], [100, -102], [64, -160]].map(([X, Y]) => ({ x: X + (Y > 20 ? lx * 0.6 : 0), y: Y })), crane = courbe(C, true);
  const oreille = (c: number) => `<g transform="rotate(${n1(c * h.oreilles * 34)} ${c * 88} -96)">${masse([boudin([[c * 84, -98], [c * 158, -104], [c * 236, -74]], [40, 62, 14])], c < 0 ? TACHE : POIL, BORD, 6)}${plein(boudin([[c * 104, -96], [c * 160, -98], [c * 214, -78]], [16, 34, 8]), M.lav)}</g>`;
  const oeil = (c: number) => {
    const o = borne(h.yeux, 0, 1.35), X = c * 63 + lx, Y = -36 + ty, l = 33, hh = 20 * Math.min(1.35, 0.45 + o * 0.62), haut = -hh + (1 - Math.min(1, o)) * hh * 1.8, i = `${id}y${c > 0 ? 1 : 0}`, sombre = c < 0;
    if (o < 0.08) return trait(`M${n1(X - l)} ${n1(Y + 2)}q${l} 15 ${l * 2} 0`, sombre ? M.lav : M.prof, 7);
    const f = `M${n1(X - l)} ${n1(Y)}Q${n1(X)} ${n1(Y + haut * 1.5)} ${n1(X + l)} ${n1(Y)}Q${n1(X)} ${n1(Y + hh * 1.6)} ${n1(X - l)} ${n1(Y)}Z`, px = X + h.rx * 11, py = Y + 2 + h.ry * 7;
    return `<clipPath id="${i}"><path d="${f}"/></clipPath><path d="${f}" fill="${IRIS}"/><g clip-path="url(#${i})"><rect x="${n1(px - 19)}" y="${n1(py - 6.5)}" width="38" height="13" rx="6.5" fill="${M.encre}"/>${rond(px - 12, py - 9, 4.4, M.pale)}</g>` + trait(`M${n1(X - l - 3)} ${n1(Y)}Q${n1(X)} ${n1(Y + haut * 1.56)} ${n1(X + l + 3)} ${n1(Y)}`, sombre ? M.lav : M.nuit, 7);
  };
  const X = (v: number) => n1(v + lx), gx = (v: number) => n1(v + lx * 1.15), Yb = 116 + bas, menton = `M${n1(-50 + m + lx)} ${n1(Yb - 34 - bas * 0.5)}C${n1(-56 + m + lx)} ${n1(Yb + 10)} ${n1(-34 + m + lx)} ${n1(Yb + 40)} ${n1(m + lx)} ${n1(Yb + 40)}C${n1(34 + m + lx)} ${n1(Yb + 40)} ${n1(56 + m + lx)} ${n1(Yb + 10)} ${n1(50 + m + lx)} ${n1(Yb - 34 - bas * 0.5)}Z`;
  const barbe = `M${n1(-26 + m + lx)} ${n1(Yb + 30)}C${n1(-30 + m * 1.4 + lx)} ${n1(Yb + 70)} ${n1(-12 + m * 2 + lx)} ${n1(Yb + 96)} ${n1(4 + m * 2.4 + lx)} ${n1(Yb + 122)}C${n1(10 + m * 2 + lx)} ${n1(Yb + 92)} ${n1(30 + m * 1.4 + lx)} ${n1(Yb + 66)} ${n1(26 + m + lx)} ${n1(Yb + 30)}Z`;
  const g = (d: string) => `<g transform="translate(${n1(x)} ${n1(y)}) rotate(${n1(h.roulis)}) scale(${n1(k * 1000) / 1000})">${d}</g>`, dessous = `${oreille(-1)}${oreille(1)}${cornes(0, -160, 1)}`
    // La mâchoire d'en bas et la barbe, puis l'intérieur de la bouche, puis le museau par-dessus.
    + masse([barbe, menton], OMBRE, BORD, 6) + trait(`M${n1(-8 + m * 1.3 + lx)} ${n1(Yb + 46)}Q${n1(-4 + m * 1.6 + lx)} ${n1(Yb + 74)} ${n1(4 + m * 2 + lx)} ${n1(Yb + 94)}`, M.lav, 6)
    + (h.ouvre > 0.03 ? plein(`M${n1(-42 + m * 0.6 + lx)} ${n1(112)}H${n1(42 + m * 0.6 + lx)}Q${n1(46 + m + lx)} ${n1(112 + bas * 0.9)} ${n1(m + lx)} ${n1(120 + bas)}Q${n1(-46 + m + lx)} ${n1(112 + bas * 0.9)} ${n1(-42 + m * 0.6 + lx)} ${n1(112)}Z`, M.encre) + plein(`M${n1(-26 + m + lx)} ${n1(118 + bas * 0.82)}Q${n1(m + lx)} ${n1(104 + bas * 0.5)} ${n1(26 + m + lx)} ${n1(118 + bas * 0.82)}Q${n1(m + lx)} ${n1(122 + bas)} ${n1(-26 + m + lx)} ${n1(118 + bas * 0.82)}Z`, M.violet) : "")
;
  const dessus = `<path d="${crane}" fill="${POIL}" stroke="${BORD}" stroke-width="12" stroke-linejoin="round" paint-order="stroke"/><clipPath id="${id}c"><path d="${crane}"/></clipPath><g clip-path="url(#${id}c)">${plein(`M-130 -200H${X(-16)}C${X(-2)} -120 ${X(-14)} -70 ${X(-30)} -10C${X(-44)} 34 ${X(-70)} 60 -130 66Z`, TACHE)}<ellipse cx="${gx(0)}" cy="${n1(92 + ty * 0.6)}" rx="72" ry="54" fill="${OMBRE}"/></g>`
    + plein(boudin([[X(-34) as number, -172], [X(-10) as number, -140], [X(-22) as number, -108]], [22, 30, 8]) + boudin([[X(22) as number, -174], [X(6) as number, -136], [X(14) as number, -96]], [24, 30, 8]), POIL, `stroke="${BORD}" stroke-width="5"`)
    + oeil(-1) + oeil(1) + [-1, 1].map((c) => trait(`M${gx(c * 30)} ${n1(70 + ty)}q${c * -14} 2 ${c * -14} 16`, M.prof, 9)).join("") + trait(`M${gx(0)} ${n1(94 + ty)}V${n1(108 + ty * 0.7)}`, M.prof, 6)
    + (h.ouvre < 0.12 ? trait(`M${n1(-46 + lx + m * 0.4)} ${n1(110 + h.my * 4)}Q${n1(-22 + lx + m * 0.8)} ${n1(124 + h.my * 7)} ${n1(lx + m)} ${n1(112 + h.my * 5)}Q${n1(22 + lx + m * 0.8)} ${n1(124 + h.my * 7)} ${n1(46 + lx + m * 0.4)} ${n1(110 + h.my * 4)}`, M.prof, 7) : "") + (h.bouche ? `<g transform="translate(${n1(lx + m * 0.9)} ${n1(116 + h.my * 7)})">${h.bouche}</g>` : "");
  return g(couche === "dessous" ? dessous : couche === "dessus" ? dessus : dessous + dessus);
};

const sabot = (x: number, y: number, a = 0) => `<g transform="translate(${n1(x)} ${n1(y)}) rotate(${n1(a)})">${plein("M-15 -26H15L21 0H-19Z", M.nuit, `stroke="${BORD}" stroke-width="5" stroke-linejoin="round"`)}${trait("M2 -20V-3", M.prof, 4)}</g>`;
/** Debout, de profil. `pas` : la marche (radians), `ampleur` : la foulée ; `cou` : où est la tête (depuis le sol, au milieu du corps) ; `penche` : elle tire en arrière (degrés). Rend aussi où est son collier. */
export const bique = (o: { x: number; y: number; k?: number; miroir?: 1 | -1; pas?: number; ampleur?: number; cou?: P2; penche?: number; q?: number; tete?: Partial<TeteBique>; kt?: number; /** Sans sa tête : le plan la dessine lui-même, en deux couches, à `tete`. */ sans?: boolean }, id: string) => {
  const k = o.k ?? 1, m = o.miroir ?? 1, u = o.pas ?? 0, A = o.ampleur ?? 0, T = o.cou ?? [206, -408], ph = [0, Math.PI, Math.PI, 0], c = (i: number) => Math.cos(u + ph[i]) * A, l = (i: number) => (A ? Math.max(0, Math.sin(u + ph[i])) * 24 : 0);
  const av = (i: number, dx: number): [P2[], number, number] => { const x = 98 + dx + c(i), y = -l(i); return [[[104 + dx * 0.6, -190], [102 + dx + c(i) * 0.4, -98 + y * 0.8], [x, y - 24]], x, y]; }, ar = (i: number, dx: number): [P2[], number, number] => { const x = -122 + dx + c(i), y = -l(i); return [[[-112 + dx * 0.6, -200], [-146 + dx + c(i) * 0.5, -104 + y * 0.7], [x, y - 24]], x, y]; };
  const [a1, ax1, ay1] = av(0, 0), [a2, ax2, ay2] = av(1, -34), [r1, rx1, ry1] = ar(2, 0), [r2, rx2, ry2] = ar(3, 34), corps = boudin([[-124, -224], [-10, -216], [112, -232]], [154, 176, 156]), b = Math.sin(u * 2) * (A ? 4 : 0), q = o.q ?? 0;
  const cou = boudin([[110, -246], [(110 + T[0]) / 2 + 22, (-246 + T[1]) / 2 + 4], [T[0] - 6, T[1] + 20]], [138, 104, 92]), nuque: P2 = [mix(110, T[0], 0.62) + 14, mix(-246, T[1], 0.62) + 8];
  const s = `<g transform="translate(${n1(o.x)} ${n1(o.y)}) scale(${n1(k * m * 1000) / 1000} ${n1(k * 1000) / 1000})"><ellipse cx="0" cy="2" rx="190" ry="18" fill="${M.encre}" opacity=".35"/>${sabot(ax2, ay2)}${sabot(rx2, ry2)}${masse([boudin(a2, [50, 30, 25]), boudin(r2, [74, 36, 27])], M.lav, BORD, 5)}`
    + `<g transform="translate(0 ${n1(b)}) rotate(${n1(o.penche ?? 0)} 0 -20)">${sabot(ax1, ay1 - b)}${sabot(rx1, ry1 - b)}${masse([boudin([[-184, -270], [-214, -302 - Math.abs(q)], [-206 + q, -338]], [32, 26, 10]), corps, cou, boudin(a1, [58, 32, 26]), boudin(r1, [88, 38, 28])], POIL, BORD, 6)}`
    + `<clipPath id="${id}b"><path d="${corps}"/></clipPath><g clip-path="url(#${id}b)">${plein("M-230 -330H-20C10 -300 0 -232 -44 -218C-74 -208 -70 -168 -112 -170C-150 -172 -160 -210 -230 -200Z", TACHE)}</g>${trait("M-86 -160Q-78 -120 -108 -96", OMBRE, 8)}`
    + `<g transform="translate(${n1(nuque[0])} ${n1(nuque[1])}) rotate(${n1((Math.atan2(T[1] + 246, T[0] - 110) * 180) / Math.PI + 90)})">${trait("M-46 0Q0 13 46 0", M.accent, 20)}${rond(0, 16, 11, M.lilas, `stroke="${M.accent}" stroke-width="6"`)}</g>`
    + `${o.sans ? "" : `<g transform="translate(${n1(T[0])} ${n1(T[1])}) scale(${m} 1)">${teteBique(0, 0, o.kt ?? 0.66, { ...o.tete, roulis: (o.tete?.roulis ?? 0) - (o.penche ?? 0) * m }, id)}</g>`}</g></g>`;
  const r = ((o.penche ?? 0) * Math.PI) / 180, nx = nuque[0] - 40, ny = nuque[1] + 20, X = nx * Math.cos(r) - ny * Math.sin(r), Y = nx * Math.sin(r) + ny * Math.cos(r) - 20;
  return { s, collier: [o.x + X * k * m, o.y + Y * k] as P2, tete: [o.x + T[0] * k * m, o.y + T[1] * k] as P2 };
};
/** Couchée, endormie, la tête posée devant elle, à droite. (0, 0) : le sol sous son ventre. `s` : le souffle (−1 à 1). */
export const biqueDort = (o: { x: number; y: number; k?: number; miroir?: 1 | -1; s?: number; tete?: [number, number, number]; kt?: number; /** Faux : ses pattes sont repliées sous elle, on ne les voit pas. */ pattes?: boolean }, id: string) => {
  const k = o.k ?? 1, m = o.miroir ?? 1, P = o.pattes ?? true, s = (o.s ?? 0) * 5, [tx, ty, tr] = o.tete ?? [214, -92, 74], corps = boudin([[-128, -74], [0, -86 - s * 0.5], [104, -80]], [132, 164 + s, 136]);
  return `<g transform="translate(${n1(o.x)} ${n1(o.y)}) scale(${n1(k * m * 1000) / 1000} ${n1(k * 1000) / 1000})">${P ? `<ellipse cx="10" cy="4" rx="230" ry="20" fill="${M.encre}" opacity=".35"/>` : ""}${masse([boudin([[-176, -110], [-204, -136], [-198, -168]], [30, 24, 10]), corps, boudin([[96, -96], [150, -112], [tx - 20, ty]], [120, 100, 84]), ...(P ? [boudin([[-60, -30], [-10, -18], [36, -20]], [60, 40, 30]), boudin([[96, -40], [140, -18], [184, -18]], [54, 36, 28])] : [])], POIL, BORD, 6)}<clipPath id="${id}b"><path d="${corps}"/></clipPath><g clip-path="url(#${id}b)">${plein("M-230 -200H-30C0 -170 -4 -120 -44 -104C-80 -90 -70 -50 -118 -52C-150 -54 -160 -80 -230 -70Z", TACHE)}</g>${trait("M-104 -34Q-70 -66 -30 -40", OMBRE, 8)}${P ? sabot(40, -4, -82) + sabot(190, -4, -82) : ""}<g transform="translate(${n1(tx)} ${n1(ty)}) scale(${m} 1)">${teteBique(0, 0, o.kt ?? 0.62, { yeux: 0, oreilles: 0.7, roulis: tr * m, my: 0.1 + (o.s ?? 0) * 0.08 }, id)}</g></g>`;
};
