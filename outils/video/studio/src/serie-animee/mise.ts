/** Mini-série animée : de quoi monter une scène vite. Places dans la cuisine, ombres au sol, lumière sur chacun, dessus du placard. */
import { cuisine, lampe, LAMPE, PLACARD, PORTE, TABLE, table } from "./decors";
import type { Acteur } from "./jeu";
import { filtreLumiere, Heure } from "./lumiere";
import { borne, n1 } from "./maths";
import * as O from "./objets";

/** Le pied de la table, et le dessus de la table dans le repère du décor. */
export const T = 150, DESSUS = T + TABLE.y;
export const OU = { maman: { x: -250, y: T - 30 }, yahya: { x: 40, y: T - 30 }, nafi: { x: 330, y: T - 40 }, placard: PLACARD.x + PLACARD.l / 2, porte: PORTE.x + PORTE.l / 2 };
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
export const carte = (lettre: string, x: number, y: number, a = -3, k = 1) => `<g transform="translate(${n1(x)} ${n1(y)}) rotate(${a}) scale(${k})">${O.carte()}<text x="0" y="-86" font-size="176" text-anchor="middle" fill="#50279B" font-family="'Uthman Taha Naskh'">${lettre}</text></g>`;
export { cuisine, lampe, PLACARD, PORTE };
