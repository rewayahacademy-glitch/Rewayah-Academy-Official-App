/** Mini-série animée : de quoi monter une scène vite. Places dans la cuisine, ombres au sol, lumière sur chacun, dessus du placard. */
import { cuisine, lampe, LAMPE, PLACARD, PORTE, TABLE, table } from "./decors";
import type { Acteur } from "./jeu";
import { GENS, Nom } from "./gens";
import { filtreLumiere, Heure } from "./lumiere";
import { dessinMain, MAINS, NomMain } from "./mains";
import { borne, n1 } from "./maths";
import * as O from "./objets";

/** Le pied de la table, et le dessus de la table dans le repère du décor. */
export const T = 150, DESSUS = T + TABLE.y;
export const OU = { maman: { x: -214, y: T - 30 }, yahya: { x: 34, y: T - 30 }, nafi: { x: 276, y: T - 40 }, placard: PLACARD.x + PLACARD.l / 2, porte: PORTE.x + PORTE.l / 2 };
export const ombre = (x: number, y: number, l = 170, o = 0.32) => `<ellipse cx="${n1(x)}" cy="${n1(y + 5)}" rx="${n1(l)}" ry="${n1(l * 0.12)}" fill="#2A1650" opacity="${o}"/>`;
/** La lampe éclaire quelqu'un : le liseré se met du bon côté selon sa place. */
export const eclaire = (id: string, x: number, svg: string, heure: Heure = "soir", force = 1, lampeX = LAMPE.x) => `${filtreLumiere(id, borne((lampeX - x) / 520, -0.8, 0.8), -0.84, heure, force)}<g filter="url(#${id})">${svg}</g>`;
/** Un acteur, éclairé, avec son ombre s'il est debout. */
export const joue = (a: Acteur, f: number, id: string, o: { ombre?: number; heure?: Heure; force?: number } = {}) => { const e = a.etat(f); return (o.ombre ? ombre(e.x, e.y, o.ombre, 0.32 - borne(e.saut / 400) * 0.2) : "") + eclaire(`L${id}`, e.x, a.dessine(f, id), o.heure, o.force); };
export const nappe = (dx = 0) => `<g transform="translate(${dx} ${T})">${table()}</g>`;
export const chaise = (x: number, y = T - 60, dos = true) => O.pose(O.chaise(dos), x, y);
export const valise = () => O.pose(O.valise(), PLACARD.x + 262, PLACARD.y);
export const boiteEnPlace = (dx = 0, a = 0) => O.pose(O.boite(), PLACARD.x + 88 + dx, PLACARD.y, a, 0.9);
export const chaussures = () => O.pose(O.chaussures(), PORTE.x + 272, 36);
export const CHAT_HAUT = { x: PLACARD.x + 268, y: PLACARD.y - 152, k: 0.92 };
/** La carte de la maîtresse, avec une lettre arabe dans la vraie police. */
export const carte = (lettre: string, x: number, y: number, a = -3, k = 1, crayon = "") => `<g transform="translate(${n1(x)} ${n1(y)}) rotate(${a}) scale(${k})">${O.carte()}${crayon}<text x="0" y="-86" font-size="176" text-anchor="middle" fill="#50279B" font-family="'Uthman Taha Naskh'">${lettre}</text></g>`;
export { cuisine, lampe, PLACARD, PORTE };
/** Vue d'en haut : la nappe remplit l'image. Pour les gros plans d'objets (une lettre, des ciseaux, un cahier). */
export const toile = (l = 1400, h = 2200) => `${table().slice(0, table().indexOf("</defs>") + 7)}<rect x="${-l / 2}" y="${-h / 2}" width="${l}" height="${h}" fill="#F6E6D6"/><g transform="scale(1.5)"><rect x="${-l / 3}" y="${-h / 3}" width="${l / 1.5}" height="${h / 1.5}" fill="url(#cire)" opacity=".72"/></g>`;
/** Une main et sa manche qui entrent dans l'image (gros plan) : `a` la direction des doigts, `l` la longueur de manche visible. */
export const mainSeule = (nom: Nom, x: number, y: number, a: number, m: NomMain, miroir: 1 | -1, k = 1.5, l = 900) => {
  const g = GENS[nom], t = g.tenue, w = g.grosBras[1] * k, w2 = g.grosBras[2] * k * 0.98;
  return `<g transform="translate(${n1(x)} ${n1(y)}) rotate(${n1(a)})"><path d="M${n1(-l)} ${n1(-w * 1.05)}L${n1(-6 * k)} ${n1(-w2 * 0.62)}Q${n1(4 * k)} 0 ${n1(-6 * k)} ${n1(w2 * 0.62)}L${n1(-l)} ${n1(w * 1.05)}Z" fill="${t.base}" stroke="${t.trait}" stroke-width="${n1(5 * k)}" stroke-linejoin="round" paint-order="stroke"/><path d="M${n1(-60 * k)} ${n1(-w2 * 0.3)}Q${n1(-110 * k)} ${n1(w2 * 0.2)} ${n1(-190 * k)} ${n1(-w2 * 0.1)}M${n1(-90 * k)} ${n1(w2 * 0.5)}Q${n1(-150 * k)} ${n1(w2 * 0.4)} ${n1(-210 * k)} ${n1(w2 * 0.66)}" fill="none" stroke="${t.trait}" stroke-width="${n1(4 * k)}" stroke-linecap="round" opacity=".6"/><path d="M${n1(-16 * k)} ${n1(-w2 * 0.6)}Q${n1(-6 * k)} 0 ${n1(-16 * k)} ${n1(w2 * 0.6)}" fill="none" stroke="${t.clair}" stroke-width="${n1(7 * k)}" stroke-linecap="round" opacity=".7"/></g>`
    + dessinMain({ x, y }, a, MAINS[m], miroir, g.main * k, g.P, true);
};
/** Le ronflement qu'on voit : des « z » qui flottent depuis la porte. `ronfle(t)` dit s'il ronfle ; dès qu'il s'arrête, plus rien ne part. */
export const zzz = (t: number, x: number, y: number, ronfle: (t: number) => boolean, sens: 1 | -1 = -1, k = 1) => {
  let s = "";
  for (let i = Math.floor((t - 2.6) / 0.62); i * 0.62 <= t; i++) { const n = i * 0.62, a = t - n; if (a < 0 || a > 2.4 || !ronfle(n)) continue; const u = a / 2.4, c = (0.55 + u * 0.75 + (((i % 3) + 3) % 3) * 0.12) * k; s += `<text x="${n1(x + sens * (u * 300 + Math.sin(a * 2.4 + i) * 26) * k)}" y="${n1(y - u * 250 * k)}" font-family="'DM Sans',sans-serif" font-weight="800" font-size="${n1(92 * c)}" fill="#F2EBFF" stroke="#3A2378" stroke-width="${n1(13 * c)}" stroke-linejoin="round" paint-order="stroke" opacity="${n1(borne(a * 5) * borne((2.4 - a) * 1.6) * 10) / 10}" transform="rotate(${n1(Math.sin(a * 2 + i) * 12)} ${n1(x + sens * u * 300 * k)} ${n1(y - u * 250 * k)})">z</text>`; }
  return s;
};
/** Le bateau, dessiné au crayon par la petite maîtresse autour de la lettre ب : une voile, trois vagues. Se passe à `carte`. */
export const BATEAU = `<g fill="none" stroke-linecap="round" stroke-linejoin="round"><path d="M-3 -134V-212M-3 -208L40 -152H-3M-14 -196L-40 -152H-14Z" stroke="#E08A2E" stroke-width="6" opacity=".9"/><path d="M-84 -66q9 -11 18 0t18 0M48 -66q9 -11 18 0t18 0M-70 -20q9 -10 18 0t18 0M34 -20q9 -10 18 0t18 0" stroke="#5B8BD8" stroke-width="5.5" opacity=".85"/></g>`;
