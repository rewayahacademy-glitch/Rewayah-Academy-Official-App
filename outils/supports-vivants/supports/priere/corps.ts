/**
 * Le corps de Sayyid Bilal, de profil, articulé : on donne les positions de la prière, et tout ce qu'il y a entre deux se calcule. Les os
 * gardent leur longueur (le genou se déduit de la hanche et de la cheville) : le mouvement reste celui d'un vrai corps.
 *
 * Les positions (cheikh Ibn Baz, livret « La description de la prière du Prophète ﷺ ») : dos et tête au même niveau dans l'inclinaison ; dans la prosternation, le front avec le nez,
 * les deux mains, les deux genoux et le bout des deux pieds touchent le sol, le ventre loin des cuisses, les avant-bras décollés du sol ; assis,
 * le pied gauche est couché sous lui et le droit dressé. On le voit de son côté droit. Le vêtement s'arrête au milieu du tibia.
 */
import { Pt } from "../../moteur/base";
import { CHEVEUX, CRANE_, LUMIERE, OMBRE, PEAU, teteNue } from "../ablutions/dessins";

/** Une position : la hanche, la cheville, l'inclinaison du dos (0 droit, 90 à plat), celle de la tête, le pied, le coude et la main. */
export type Position = { h: [number, number]; c: [number, number]; dos: number; tete: number; pied: number; coude: [number, number]; main: [number, number]; paume: number; /** La cheville et le pied gauches (de l'autre côté), quand ils ne suivent pas les droits. */ cg?: readonly [number, number]; pg?: number };
const TIBIA = 170, CUISSE = 175, DOS = 205, SOL = 862;
export const POSITIONS = {
  debout: { h: [446, 486], c: [440, 828], dos: 0, tete: 6, pied: 0, coude: [432, 402], main: [462, 506], paume: 86 },
  mains: { h: [446, 486], c: [440, 828], dos: 0, tete: 0, pied: 0, coude: [502, 404], main: [552, 306], paume: -84 },
  poitrine: { h: [446, 486], c: [440, 828], dos: 0, tete: 14, pied: 0, coude: [420, 392], main: [462, 366], paume: -14 },
  incline: { h: [404, 500], c: [440, 828], dos: 90, tete: 88, pied: 0, coude: [548, 576], main: [462, 632], paume: 104 },
  accroupi: { h: [498, 588], c: [436, 824], dos: 16, tete: 18, pied: 12, coude: [556, 520], main: [592, 624], paume: 66 },
  genoux: { h: [580, 646], c: [425, 796], dos: 12, tete: 18, pied: 66, coude: [610, 568], main: [640, 664], paume: 66 },
  prosterne: { h: [556, 648], c: [425, 796], dos: 121, tete: 107, pied: 66, coude: [668, 782], main: [712, 842], paume: 2 },
  assis: { h: [438, 736], c: [418, 803], dos: 4, tete: 10, pied: 62, coude: [468, 650], main: [556, 730], paume: 20, cg: [452, 836], pg: 184 },
} as const satisfies Record<string, Position>;
export type NomPosition = keyof typeof POSITIONS;

const mix = (a: number, b: number, k: number) => a + (b - a) * k;
type Nombres = number[];
const enNombres = (p: Position): Nombres => [...p.h, ...p.c, p.dos, p.tete, p.pied, ...p.coude, ...p.main, p.paume, ...(p.cg ?? p.c), p.pg ?? p.pied], enPosition = (v: Nombres): Position => ({ h: [v[0], v[1]], c: [v[2], v[3]], dos: v[4], tete: v[5], pied: v[6], coude: [v[7], v[8]], main: [v[9], v[10]], paume: v[11], cg: [v[12], v[13]], pg: v[14] });
/**
 * La position au point `s` (0 à 1) d'un mouvement qui passe par plusieurs positions : une seule courbe lisse, qui part et arrive sans vitesse
 * et ne marque aucun arrêt au passage. La pente est retenue pour ne jamais dépasser une position (aucun genou sous le sol).
 */
export const enChemin = (L: NomPosition[], s: number): Position => {
  const P = L.map((n) => enNombres(POSITIONS[n])), n = P.length - 1, x = Math.max(0, Math.min(1, s)) * n, i = Math.min(n - 1, Math.floor(x)), t = x - i, t2 = t * t, t3 = t2 * t;
  const pente = (k: number, j: number) => { if (k <= 0 || k >= n) return 0; const a = P[k][j] - P[k - 1][j], b = P[k + 1][j] - P[k][j]; return a * b <= 0 ? 0 : (2 * a * b) / (a + b); };
  return enPosition(P[i].map((a, j) => (2 * t3 - 3 * t2 + 1) * a + (t3 - 2 * t2 + t) * pente(i, j) + (-2 * t3 + 3 * t2) * P[i + 1][j] + (t3 - t2) * pente(i + 1, j)));
};
/** Les points du corps : épaule, tête, genou. */
export const points = (p: Position) => {
  const a = (p.dos * Math.PI) / 180, e: Pt = { x: p.h[0] + DOS * Math.sin(a), y: p.h[1] - DOS * Math.cos(a) }, t = (p.tete * Math.PI) / 180, tete: Pt = { x: e.x + 34 * Math.sin(a) + 78 * Math.sin(t) + 6 * Math.cos(t), y: e.y - 34 * Math.cos(a) - 78 * Math.cos(t) + 6 * Math.sin(t) };
  const dx = p.c[0] - p.h[0], dy = p.c[1] - p.h[1], d = Math.min(TIBIA + CUISSE - 1, Math.max(20, Math.hypot(dx, dy))), u = { x: dx / Math.hypot(dx, dy), y: dy / Math.hypot(dx, dy) }, l = (CUISSE * CUISSE - TIBIA * TIBIA + d * d) / (2 * d), hh = Math.sqrt(Math.max(0, CUISSE * CUISSE - l * l)), genou: Pt = { x: p.h[0] + u.x * l + u.y * hh, y: p.h[1] + u.y * l - u.x * hh };
  return { hanche: { x: p.h[0], y: p.h[1] }, epaule: e, tete, genou, cheville: { x: p.c[0], y: p.c[1] }, main: { x: p.main[0], y: p.main[1] }, coude: { x: p.coude[0], y: p.coude[1] } };
};

const TUNIQUE = "#F6F3FA", TUNIQUE_OMBRE = "#DDD4EA", TRAIT = "#A698C2", PANTALON = "#C9BBE6", PANTALON_LOIN = "#AD9BD3", n1 = (v: number) => Math.round(v * 10) / 10;
const os = (a: Pt, b: Pt, l1: number, l2: number) => { const d = Math.max(0.01, Math.hypot(b.x - a.x, b.y - a.y)), nx = (b.y - a.y) / d, ny = -(b.x - a.x) / d, r1 = l1 / 2, r2 = l2 / 2; return `<path d="M${n1(a.x + nx * r1)} ${n1(a.y + ny * r1)} L ${n1(b.x + nx * r2)} ${n1(b.y + ny * r2)} A ${r2} ${r2} 0 0 1 ${n1(b.x - nx * r2)} ${n1(b.y - ny * r2)} L ${n1(a.x - nx * r1)} ${n1(a.y - ny * r1)} A ${r1} ${r1} 0 0 1 ${n1(a.x + nx * r1)} ${n1(a.y + ny * r1)} Z"/>`; };
const plein = (f: string, c: string, t = TRAIT, b = 5) => `<g fill="${t}" stroke="${t}" stroke-width="${b * 2}" stroke-linejoin="round">${f}</g><g fill="${c}">${f}</g>`;
/** La jambe nue, du milieu du tibia au bout du pied, d'un seul tenant. */
const jambeNue = (g: Pt, c: Pt, a: number, loin = false) => plein(`${os({ x: mix(g.x, c.x, 0.4), y: mix(g.y, c.y, 0.4) }, c, 56, 44)}<path d="M-23 -10 C -30 8, -30 26, -16 27 L 62 27 C 80 26, 80 8, 62 2 C 44 -4, 30 -8, 21 -16 Z" transform="translate(${n1(c.x)} ${n1(c.y)}) rotate(${n1(a)})"/>`, loin ? OMBRE : PEAU, "#54301F", 3);
const mainD = (p: Pt, a: number, loin = false) => `<g transform="translate(${n1(p.x)} ${n1(p.y)}) rotate(${n1(a)})">${plein(`<path d="M-8 -15 C 10 -20, 34 -18, 58 -12 C 68 -9, 68 5, 58 8 L 24 15 C 8 18, -2 16, -8 13 Z"/><path d="M6 -10 C 10 -26, 22 -34, 32 -34 C 40 -33, 40 -25, 34 -21 C 28 -17, 24 -10, 22 -6 Z"/>`, loin ? OMBRE : PEAU, "#54301F", 3)}</g>`;

/** Le regard vers nous (`face` 1) ou de l'autre côté (`face` -1) : pour le salut. */
const teteDessin = (c: Pt, e: Pt, dos: number, a: number, face: number) => {
  if (Math.abs(face) < 0.5) return `<g transform="translate(${n1(c.x)} ${n1(c.y)}) rotate(${n1(a)}) scale(${n1(-0.232 * Math.max(0.3, 1 - Math.abs(face)) * 100) / 100} .232) translate(-590 -392)">${teteNue(true)}</g>`;
  const s = Math.min(1, 0.35 + (Math.abs(face) - 0.5) * 1.5); void e; void dos;
  if (face > 0) return `<g transform="translate(${n1(c.x)} ${n1(c.y)}) rotate(${n1(a * 0.4)}) scale(${n1(s * 38) / 100} .38)"><ellipse cx="-160" cy="-6" rx="24" ry="44" fill="${OMBRE}"/><ellipse cx="160" cy="-6" rx="24" ry="44" fill="${PEAU}"/><path d="M-154 -150 C -154 -250, 154 -250, 154 -150 V 40 C 154 170, 80 230, 0 230 C -80 230, -154 170, -154 40 Z" fill="${PEAU}" stroke="#54301F" stroke-width="13"/><path d="M-154 20 C -112 70, -60 78, 0 78 C 60 78, 112 70, 154 20 V 50 C 154 170, 80 230, 0 230 C -80 230, -154 170, -154 50 Z" fill="${CHEVEUX}"/><path d="M-46 116 Q 0 132 46 116" stroke="#C98A80" stroke-width="14" fill="none" stroke-linecap="round"/><path d="M-94 -40 q 28 14 56 0 M38 -40 q 28 14 56 0" stroke="#2E2834" stroke-width="13" fill="none" stroke-linecap="round"/><path d="M-104 -88 q 36 -22 74 -4 M30 -92 q 38 -18 74 4" stroke="${CHEVEUX}" stroke-width="15" fill="none" stroke-linecap="round"/><path d="M4 -34 C -8 4, -22 26, 2 36" stroke="${OMBRE}" stroke-width="11" fill="none" stroke-linecap="round"/><path d="M-166 -130 C -166 -300, 166 -300, 166 -130 C 60 -158, -60 -158, -166 -130 Z" fill="#F7F5FA" stroke="${TRAIT}" stroke-width="10"/></g>`;
  return `<g transform="translate(${n1(c.x)} ${n1(c.y)}) rotate(${n1(a * 0.4)}) scale(${n1(s * 38) / 100} .38)"><ellipse cx="-160" cy="-6" rx="24" ry="44" fill="${PEAU}"/><ellipse cx="160" cy="-6" rx="24" ry="44" fill="${OMBRE}"/><path d="M-154 -150 C -154 -250, 154 -250, 154 -150 V 60 C 140 150, 90 190, 0 196 C -90 190, -140 150, -154 60 Z" fill="${CHEVEUX}"/><path d="M-96 176 C -40 150, 40 150, 96 176 L 90 236 H -90 Z" fill="${PEAU}"/><path d="M-166 -110 C -166 -300, 166 -300, 166 -110 C 60 -76, -60 -76, -166 -110 Z" fill="#F7F5FA" stroke="${TRAIT}" stroke-width="10"/></g>`;
};

/** Le corps entier dans une position. `autre` : une autre tête, une autre main, ou sans le bras de derrière (les pages de classe dessinent sans visage, et montrent une main à la fois). */
export const dessinCorps = (p: Position, face = 0, autre: { tete?: (c: Pt, penche: number) => string; main?: (p: Pt, paume: number) => string; seul?: boolean } = {}): string => {
  const q = points(p), a = (p.dos * Math.PI) / 180, u = { x: Math.sin(a), y: -Math.cos(a) }, v = { x: Math.cos(a), y: Math.sin(a) }, loin = (o: Pt): Pt => ({ x: o.x - 15, y: o.y - 4 }), chevG: Pt = p.cg ? { x: p.cg[0], y: p.cg[1] } : loin(q.cheville);
  // La tunique : le dos, le ventre, et le pan qui couvre la cuisse.
  const bas = { x: mix(q.hanche.x, q.genou.x, 0.7), y: mix(q.hanche.y, q.genou.y, 0.7) }, haut = { x: q.epaule.x - u.x * 10, y: q.epaule.y - u.y * 10 }, tunique = os(q.hanche, haut, 146, 118) + os(q.hanche, bas, 146, 128);
  const col = { x: q.epaule.x + u.x * 40, y: q.epaule.y + u.y * 40 }, cou = os({ x: q.epaule.x + u.x * 16, y: q.epaule.y + u.y * 16 }, { x: mix(col.x, q.tete.x, 0.34), y: mix(col.y, q.tete.y, 0.34) }, 62, 58);
  const bras = os(q.epaule, q.coude, 60, 52) + os(q.coude, { x: mix(q.coude.x, q.main.x, 0.9), y: mix(q.coude.y, q.main.y, 0.9) }, 52, 42), bl = os(loin(q.epaule), loin(q.coude), 56, 50) + os(loin(q.coude), loin({ x: mix(q.coude.x, q.main.x, 0.9), y: mix(q.coude.y, q.main.y, 0.9) }), 50, 42);
  // Le pantalon s'arrête au milieu du tibia : chez un homme, le vêtement ne descend jamais jusqu'à la cheville (directeur, 22/12/2026, selon la sunna).
  const mi = (a: Pt, b: Pt): Pt => ({ x: mix(a.x, b.x, 0.46), y: mix(a.y, b.y, 0.46) }), ourletP = (a: Pt, b: Pt, c: string) => { const m = mi(a, b), d = Math.max(1, Math.hypot(b.x - a.x, b.y - a.y)), nx = (b.y - a.y) / d, ny = -(b.x - a.x) / d, tx = (b.x - a.x) / d, ty = (b.y - a.y) / d, o = { x: m.x + tx * 20, y: m.y + ty * 20 }; return `<path d="M${n1(o.x + nx * 35)} ${n1(o.y + ny * 35)} L ${n1(o.x - nx * 35)} ${n1(o.y - ny * 35)}" stroke="${c}" stroke-width="7" stroke-linecap="round"/>`; };
  const jl = os(loin(q.genou), mi(loin(q.genou), chevG), 84, 76), j = os(q.hanche, q.genou, 120, 88) + os(q.genou, mi(q.genou, q.cheville), 88, 78), pli = { x: q.hanche.x + v.x * 30, y: q.hanche.y + v.y * 30 };
  const ourlet = (() => { const d = Math.max(1, Math.hypot(q.genou.x - q.hanche.x, q.genou.y - q.hanche.y)), nx = (q.genou.y - q.hanche.y) / d, ny = -(q.genou.x - q.hanche.x) / d, tx = (q.genou.x - q.hanche.x) / d, ty = (q.genou.y - q.hanche.y) / d, o = { x: bas.x + tx * 44, y: bas.y + ty * 44 }; return `<path d="M${n1(o.x + nx * 46)} ${n1(o.y + ny * 46)} Q ${n1(o.x + tx * 16)} ${n1(o.y + ty * 16)} ${n1(o.x - nx * 46)} ${n1(o.y - ny * 46)}" fill="none" stroke="#8652E6" stroke-width="6" stroke-linecap="round" opacity=".8"/>`; })();
  return `<g>${jambeNue(loin(q.genou), chevG, p.pg ?? p.pied, true)}${plein(jl, PANTALON_LOIN)}${autre.seul ? "" : mainD(loin(q.main), p.paume, true) + plein(bl, TUNIQUE_OMBRE)}${jambeNue(q.genou, q.cheville, p.pied)}${plein(j, PANTALON)}${ourletP(q.genou, q.cheville, PANTALON_LOIN)}${plein(cou, OMBRE, "#54301F", 3)}${plein(tunique, TUNIQUE)}${ourlet}<path d="M${n1(pli.x)} ${n1(pli.y)} q ${n1(-u.x * 40 + v.x * 14)} ${n1(-u.y * 40 + v.y * 14)} ${n1(-v.x * 60)} ${n1(-v.y * 60)}" fill="none" stroke="${TUNIQUE_OMBRE}" stroke-width="7" stroke-linecap="round"/><path d="M${n1(q.epaule.x + v.x * 34 + u.x * 26)} ${n1(q.epaule.y + v.y * 34 + u.y * 26)} L ${n1(q.epaule.x - v.x * 30 + u.x * 34)} ${n1(q.epaule.y - v.y * 30 + u.y * 34)}" stroke="#8652E6" stroke-width="15" stroke-linecap="round"/>${autre.tete ? autre.tete(q.tete, p.tete) : teteDessin(q.tete, q.epaule, p.dos, p.tete, face)}${autre.main ? autre.main(q.main, p.paume) : mainD(q.main, p.paume)}${plein(bras, TUNIQUE)}<path d="M${n1(mix(q.coude.x, q.main.x, 0.78))} ${n1(mix(q.coude.y, q.main.y, 0.78))} L ${n1(mix(q.coude.x, q.main.x, 0.9))} ${n1(mix(q.coude.y, q.main.y, 0.9))}" stroke="#8652E6" stroke-width="7" stroke-linecap="round" opacity="0"/></g>`;
};
export { CRANE_, LUMIERE, SOL };
