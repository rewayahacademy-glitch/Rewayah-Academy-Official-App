/** Mini-série animée : chacun en quatre secondes, avec le geste qui dit qui il est. Se répète sans couture (la première pose revient à la fin). Cadré pour être coupé en 4:5, au milieu de l'image (1080 × 1350). */
import { lampe, PLACARD, table } from "./decors";
import type { Episode } from "./moteur";
import { acteur, acteurChat, piste } from "./jeu";
import { filtreLumiere } from "./lumiere";
import * as O from "./objets";
import { Plan, PlanDef } from "./plan";

const T = 150, lum = (id: string, x: number, s: string) => `${filtreLumiere(id, x > 0 ? -0.5 : 0.5, -0.86)}<g filter="url(#${id})">${s}</g>`;
const cam = (x: number, y: number, z: number) => [{ t: -1, x, y, z }];
const TOC = `<g transform="translate(20 0)">${O.cuillere(120)}</g>`, PANT = O.pantoufleEnMain();

const maman = acteur("maman", [
  { t: -1, x: 0, y: T - 30, bas: -44, lacet: -8, humeur: "doux", gx: -40, gy: 142, ga: 8, mainG: "ouverte", gm: -1, dx: 152, dy: 62, da: -16, mainD: "poing", dm: 1, tientD: PANT, coudeD: [176, 168], regard: [0, 0] },
  { t: 0.5, dy: 104, dx: 116, da: -84, vif: 2.6 }, { t: 0.66, dy: 62, dx: 152, da: -16 }, { t: 1.0, dy: 104, dx: 116, da: -84 }, { t: 1.16, dy: 62, dx: 152, da: -16, vif: 1 },
  { t: 1.5, humeur: "malin", lacet: 18, roulis: 6, regard: [0.8, 0] }, { t: 2.7, humeur: "noir", lacet: -4, roulis: -3, tangage: 6, regard: [0, -0.3] }, { t: 3.4, humeur: "doux", lacet: -8, roulis: 0, tangage: 0, regard: [0, 0] },
], 4);
const khadija = acteur("khadija", [
  { t: -1, x: 0, y: T - 20, bas: 6, humeur: "pleure", v: { larme: 0.7, rouge: 0.2 }, lacet: -6, tangage: 12, gx: -84, gy: 176, ga: 30, mainG: "plate", dx: 74, dy: 160, da: 100, mainD: "poing", tientD: `<g transform="translate(30 6) rotate(0)">${O.couteau()}</g>`, dm: -1 },
  { t: 0.15, dy: 180, vif: 2.4 }, { t: 0.3, dy: 158 }, { t: 0.5, dy: 180 }, { t: 0.65, dy: 158, vif: 1 },
  { t: 1.0, gx: -72, gy: -84, ga: -40, mainG: "repos", coudeG: [-128, 74], tangage: 4, roulis: -7 }, { t: 1.75, gx: -84, gy: 176, ga: 30, mainG: "plate", coudeG: null, roulis: 0 },
  { t: 2.0, humeur: "soupcon", v: { larme: 0.5 }, tangage: -3, lacet: 5, regard: [0, 0] }, { t: 3.1, humeur: "malin", v: { larme: 0.4 }, roulis: 5 }, { t: 3.55, humeur: "pleure", v: { larme: 0.7, rouge: 0.2 }, lacet: -6, tangage: 12, roulis: 0 },
], 4);
const VERRE = `<g transform="translate(60 -4) rotate(100) scale(1.5)">${O.verreThe()}</g>`, LAIT = `<g transform="translate(40 -20) rotate(74) scale(.62)">${O.brique()}</g>`;
// Un bruit, hors champ. Il a tout vu. Il boit son thé.
const bilal = acteur("bilal", [
  { t: -1, x: 0, y: T, humeur: "doux", lacet: -4, tangage: 4, regard: [0, 0.3], gx: -100, gy: 190, ga: 20, mainG: "plate", dx: 82, dy: 96, da: -100, mainD: "pince", dm: 1, tientD: VERRE, coudeD: [164, 190] },
  { t: 0.45, humeur: "surpris", v: { o: 0, oeil: 1.2 }, lacet: 14, tangage: -2, regard: [1, 0], vif: 2 }, { t: 1.2, regard: [-1, 0], vif: 1.6 }, { t: 1.55, regard: [0, 0], lacet: 0 },
  { t: 1.95, humeur: "doux", v: { oeil: 0.08 }, dx: 56, dy: 18, tangage: -7, regard: [0, 0], vif: 0.9 }, { t: 3.1, humeur: "doux", v: {}, dx: 82, dy: 96, lacet: -4, tangage: 4, regard: [0, 0.3] },
], 4);
// La bouche pleine de lait, et quelque chose de drôle dans son dos.
const yahya = acteur("yahya", [
  { t: -1, x: 0, y: T - 20, bas: 60, humeur: "innocent", v: { joue: 0.7 }, lacet: 0, gx: -90, gy: 236, dx: 128, dy: 30, da: -80, mainD: "poing", dm: 1, tientD: LAIT, coudeD: [190, 176], regard: [0.6, -0.4] },
  { t: 0.45, humeur: "avale", v: { joue: 0.7 }, tremble: 1, tangage: 8, regard: [0, 0] }, { t: 1.8, humeur: "rireFou", v: { joue: 0 }, tremble: 0, rit: 1, vif: 1.7, tangage: -14, penche: -6, gx: -30, gy: 190, ga: 10, mainG: "plate" },
  { t: 3.1, rit: 0, humeur: "innocent", v: { joue: 0.7 }, penche: 0, tangage: 0, gx: -90, gy: 236, ga: 92, mainG: "repos", regard: [0.6, -0.4], vif: 1.2 },
], 4);
const nafi = acteur("nafi", [
  { t: -1, x: 0, y: T - 40, saut: 236, lacet: -10, humeur: "concentre", gx: -112, gy: 6, ga: -100, mainG: "poing", tientG: TOC, dx: 62, dy: 112, da: 150, mainD: "poing", regard: [0, 0.2] },
  { t: 0.4, ga: -150, vif: 2.6 }, { t: 0.54, ga: -100 }, { t: 0.76, ga: -150 }, { t: 0.9, ga: -100, vif: 1 },
  { t: 1.2, humeur: "fier", tangage: -10, lacet: 6 }, { t: 2.3, humeur: "soupcon", tangage: 4, lacet: -4, regard: [0, 0] }, { t: 3.3, humeur: "concentre", tangage: 0, lacet: -10, regard: [0, 0.2] },
], 4);
const monsieur = acteurChat([{ t: -1, x: PLACARD.x + 262, y: PLACARD.y - 152, k: 0.94, lacet: -0.5, tangage: 0.5, rx: -0.6, ry: 0.6 }, { t: 0.8, yeux: 0 }, { t: 1.15, yeux: 0.5, lacet: 0.15, tangage: 0.1, rx: 0.1, ry: 0 }, { t: 2.2, yeux: 0.28, oreilles: 0.35 }, { t: 3.2, yeux: 0.45, oreilles: 0, lacet: -0.5, tangage: 0.5, rx: -0.6, ry: 0.6 }], 4);
const coupe = piste([[-1, 2], [0.3, 3], [0.65, 4], [3.6, 2]], 4, { f: 9, z: 1, r: 0 });
const lampeEtTable = `<g transform="translate(0 ${T})">${table()}</g>`;
const D: [string, PlanDef][] = [
  ["maman", { id: "maman", d: 4, fond: "cuisine-flou", cam: cam(16, -392, 2.5), scene: (f) => O.pose(O.chaise(), 0, T - 60) + lum("lm", -50, maman.dessine(f, "ma")) + lampeEtTable + lampe() }],
  ["khadija", { id: "khadija", d: 4, fond: "cuisine-flou", foyer: { x: 420, y: -640, r: 1500 }, cam: cam(0, -482, 2.2), scene: (f) => lum("lk", -50, khadija.dessine(f, "kh")) + lampeEtTable + O.pose(O.planche(), 0, T - 362) + O.pose(O.rondelles(Math.round(coupe[f])), 0, T - 362) + O.pose(O.oignon(0.8), -96, T - 408) }],
  ["bilal", { id: "bilal", d: 4, fond: "cuisine-flou", foyer: { x: 420, y: -640, r: 1500 }, cam: cam(8, -640, 2.2), scene: (f) => lum("lb", -50, bilal.dessine(f, "bi")) }],
  ["yahya", { id: "yahya", d: 4, fond: "cuisine-flou", foyer: { x: 420, y: -640, r: 1500 }, cam: cam(0, -580, 2.15), scene: (f) => lum("ly", -50, yahya.dessine(f, "ya")) }],
  ["nafi", { id: "nafi", d: 4, fond: "cuisine-flou", cam: cam(-24, -434, 2.7), scene: (f) => O.pose(O.chaise(false), 0, T - 40) + lum("ln", -50, nafi.dessine(f, "na")) + lampeEtTable + lampe() }],
  ["monsieur", { id: "monsieur", d: 4, fond: "cuisine", foyer: { x: 500, y: -1200, r: 1500 }, cam: cam(PLACARD.x + 226, PLACARD.y - 150, 2.3), scene: (f) => O.pose(O.valise(), PLACARD.x + 250, PLACARD.y) + O.pose(O.boite(), PLACARD.x + 92, PLACARD.y - 2, 0, 0.92) + monsieur(f) }],
];
export const PORTRAITS: Episode[] = D.map(([id, plan]) => ({ id: `portrait-${id}`, duree: 4, Vue: () => <Plan plan={plan} /> }));
