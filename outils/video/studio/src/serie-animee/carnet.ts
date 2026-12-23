/**
 * Mini-série animée : le carnet. Le passé ne ressemble pas au présent : il se dessine tout seul, au crayon, sur du papier de patron, et le trait tremble
 * comme dans un dessin animé fait à la main (trois dessins qui tournent, huit par seconde). Dès qu'on voit ce papier, on sait qu'on est en arrière.
 */
import { borne, hasard, lisse, n1 } from "./maths";

export const CRAYON = "#4A2C9A", JAUNE = "#F0B23C", ROUGE = "#C4504A";
/** À poser une fois par scène : `<g filter="url(#id)">` fait trembler tout ce qu'il contient. */
export const tremblement = (id: string, f: number, force = 6): string => {
  const g = Math.floor(f / 4) % 3;
  return `<filter id="${id}" x="-10%" y="-10%" width="120%" height="120%" color-interpolation-filters="sRGB"><feTurbulence type="fractalNoise" baseFrequency=".021" numOctaves="2" seed="${7 + g * 13}" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="${force}" xChannelSelector="R" yChannelSelector="G" result="d"/><feTurbulence type="fractalNoise" baseFrequency=".55" numOctaves="1" seed="${3 + g}" result="g"/><feColorMatrix in="g" type="matrix" values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 -2.2 2.05" result="m"/><feComposite in="d" in2="m" operator="in"/></filter>`;
};
/** Le papier : brun, un peu froissé, avec les lignes d'un patron de couture. Centré en (0, 0). */
export const papierDePatron = (l = 1500, h = 1300): string => {
  let s = `<defs><radialGradient id="carnetp"><stop offset="0" stop-color="#F1D7AC"/><stop offset=".7" stop-color="#E3C08D"/><stop offset="1" stop-color="#C99E68"/></radialGradient></defs><rect x="${-l / 2}" y="${-h / 2}" width="${l}" height="${h}" fill="url(#carnetp)"/>`;
  for (let i = 0; i < 90; i++) s += `<path d="M${n1((hasard(i, 1) - 0.5) * l)} ${n1((hasard(i, 2) - 0.5) * h)}l${n1(6 + hasard(i, 3) * 16)} ${n1((hasard(i, 4) - 0.5) * 9)}" stroke="#A97C48" stroke-width="2" opacity=".3"/>`;
  return s + `<g fill="none" stroke="#A97C48" stroke-width="4" opacity=".55"><path d="M${-l / 2} ${n1(-h * 0.2)}C${n1(-l * 0.3)} ${n1(-h * 0.36)} ${n1(-l * 0.16)} ${n1(-h * 0.3)} ${n1(-l * 0.05)} ${n1(-h * 0.5)}" stroke-dasharray="20 13"/><path d="M${n1(l * 0.24)} ${-h / 2}C${n1(l * 0.2)} ${n1(-h * 0.1)} ${n1(l * 0.4)} ${n1(h * 0.12)} ${n1(l * 0.33)} ${h / 2}" stroke-dasharray="20 13"/><path d="M${-l / 2} ${n1(h * 0.31)}H${n1(-l * 0.2)}M${n1(-l * 0.36)} ${n1(h * 0.31 - 12)}v24M${n1(-l * 0.27)} ${n1(h * 0.31 - 12)}v24"/></g>`;
};
/** Un trait qui se trace : `k` de 0 à 1. */
export const trace = (d: string, k: number, c = CRAYON, e = 8): string => (k <= 0.005 ? "" : `<path d="${d}" pathLength="1" fill="none" stroke="${c}" stroke-width="${e}" stroke-linecap="round" stroke-linejoin="round" stroke-dasharray="1.02" stroke-dashoffset="${n1((1 - lisse(k)) * 1000) / 1000}"/>`);
/** Une surface qu'on remplit au crayon, à grands coups. */
export const hachure = (x: number, y: number, l: number, h: number, k: number, c = CRAYON, e = 6, pas = 17): string => { let d = "", s = 1; for (let i = 0; i * pas < l + h; i++) { const a = i * pas, p = a < h ? [x, y + a] : [x + a - h, y + h], q = a < l ? [x + a, y] : [x + l, y + a - l]; d += (i ? "L" : "M") + (s > 0 ? `${n1(p[0])} ${n1(p[1])}L${n1(q[0])} ${n1(q[1])}` : `${n1(q[0])} ${n1(q[1])}L${n1(p[0])} ${n1(p[1])}`); s = -s; } return trace(d, k, c, e); };
/** L'instant `t` ramené entre 0 et 1, à partir de `a`, pendant `d` secondes : pour enchaîner des traits. */
export const puis = (t: number, a: number, d = 0.35) => borne((t - a) / d);
