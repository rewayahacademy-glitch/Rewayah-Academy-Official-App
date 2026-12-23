/**
 * Mini-série animée : un robot aspirateur, dans la marque. Un disque vu d'un peu haut, posé sur (x, y), environ 420 de large pour `k` = 1.
 * Deux fentes de lumière lui font un regard ; son bouton est une arche.
 */
import { arche, M, plein, rond, trait } from "./marque";
import { borne, mix, n1 } from "./maths";

const bord = (c = M.nuit, e = 8) => `stroke="${c}" stroke-width="${e}" stroke-linejoin="round"`;
export type Robot = {
  x: number; y: number; k?: number;
  /** Allumé : ses yeux et l'anneau du bouton brillent. */
  allume?: number;
  /** Où il regarde : −1 à gauche, 0 vers nous, 1 à droite, 2 on le voit de dos. */
  vers?: number;
  /** Son air : 0 tranquille, 1 bien décidé (les fentes penchent). */
  decide?: number;
  /** Le tour de ses brosses, en degrés. */
  brosse?: number;
  /** Le bouton enfoncé (0 à 1), et où il est sur le dessus (en points, depuis le milieu). */
  appui?: number; bouton?: [number, number];
  /** Tout le corps penche (degrés) et tremble (pixels). */
  penche?: number; tremble?: number;
};
/** Le milieu du bouton, à l'écran : c'est là qu'un doigt, un orteil ou une patte se pose. */
export const boutonRobot = (r: Robot): [number, number] => { const k = r.k ?? 1; const [u, v] = r.bouton ?? [0, 0]; return [r.x + u * k, r.y + (v - 118) * k]; };
/** Le dessus, où l'on pose quelque chose. */
export const dessusRobot = (r: Robot): number => r.y - 104 * (r.k ?? 1);
/** Une petite brosse qui tourne, au ras du sol. */
const brosse = (x: number, a: number) => [0, 120, 240].map((d) => { const t = ((a + d) * Math.PI) / 180, X = Math.cos(t) * 52, Y = Math.sin(t) * 15; return trait(`M${n1(x)} -4Q${n1(x + X * 0.6)} ${n1(-4 + Y * 0.3)} ${n1(x + X)} ${n1(-2 + Y)}`, M.nuit, 9) + trait(`M${n1(x)} -4Q${n1(x + X * 0.6)} ${n1(-4 + Y * 0.3)} ${n1(x + X)} ${n1(-2 + Y)}`, M.lav, 4); }).join("");
export const robot = (r: Robot): string => {
  const k = r.k ?? 1, on = borne(r.allume ?? 1), v = r.vers ?? 0, dos = v > 1.5, cx = dos ? 0 : v * 96, d = r.decide ?? 0.6, ap = borne(r.appui ?? 0), [bu, bv] = r.bouton ?? [0, 0], tr = r.tremble ?? 0;
  const oeil = (c: 1 | -1) => { const w = 52 * (1 - Math.max(0, c * v) * 0.42), X = cx + c * 58 * (1 - Math.abs(v) * 0.2); return `<g transform="translate(${n1(X)} ${n1(-34 + Math.abs(X) * 0.05)}) rotate(${n1(c * d * 13)})"><rect x="${n1(-w / 2 - 5)}" y="-14" width="${n1(w + 10)}" height="28" rx="14" fill="${M.nuit}"/><rect x="${n1(-w / 2)}" y="-9" width="${n1(w)}" height="18" rx="9" fill="${on > 0.5 ? M.pale : M.prof}"/></g>`; };
  return `<g transform="translate(${n1(r.x + tr)} ${n1(r.y)}) rotate(${n1(r.penche ?? 0)}) scale(${n1(k * 1000) / 1000})">`
    + `<ellipse cx="0" cy="2" rx="222" ry="24" fill="${M.encre}" opacity=".42"/>` + brosse(-172, r.brosse ?? 0) + brosse(172, -(r.brosse ?? 0) + 40)
    // Le flanc, puis le pare-chocs : une bande qui fait le tour.
    + plein("M-210 -104V-66C-210 -22 -116 0 0 0S210 -22 210 -66V-104Z", M.lav, bord()) + plein("M-210 -72C-206 -28 -112 -8 0 -8S206 -28 210 -72V-60C206 -18 112 0 0 0S-206 -18 -210 -60Z", M.violet) + trait("M-206 -76C-196 -36 -108 -16 0 -16S196 -36 206 -76", M.violet, 34) + (dos ? "" : oeil(-1) + oeil(1))
    + `<ellipse cx="0" cy="-104" rx="210" ry="60" fill="${M.pale}" ${bord()}/><ellipse cx="0" cy="-107" rx="172" ry="45" fill="none" stroke="${M.lilas}" stroke-width="7"/>` + trait("M-150 -128C-120 -146 -70 -154 -30 -155", M.blanc, 7)
    + `<g transform="translate(${n1(bu)} ${n1(bv + mix(-118, -112, ap))})"><ellipse cx="0" cy="${n1(mix(9, 5, ap))}" rx="54" ry="17" fill="${M.violet}" stroke="${M.nuit}" stroke-width="6"/><ellipse cx="0" cy="0" rx="54" ry="17" fill="${on > 0.5 ? M.accent : M.prof}" stroke="${M.nuit}" stroke-width="6"/><g transform="translate(0 -1) scale(1 .42)">${plein(arche(0, 18, 34, 40), on > 0.5 ? M.pale : M.lav)}</g></g>` + "</g>";
};
/** Le bouton seul, vu de tout près et de dessus : l'arche, son anneau de lumière. */
export const boutonPres = (x: number, y: number, k = 1, on = 1, appui = 0) => `<g transform="translate(${n1(x)} ${n1(y + 10 * appui)}) scale(${k})">${rond(0, 14, 128, M.nuit)}${rond(0, 0, 124, on > 0.5 ? M.lav : M.prof, bord())}${rond(0, 0, 96, on > 0.5 ? M.accent : M.ombre, bord(M.nuit, 6))}${plein(arche(0, 50, 72, 96), on > 0.5 ? M.pale : M.lav)}</g>`;
