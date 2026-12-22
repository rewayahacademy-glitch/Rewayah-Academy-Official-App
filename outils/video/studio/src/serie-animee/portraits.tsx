/** Mini-série animée : chacun en quatre secondes, avec le geste qui dit qui il est. Se répète sans couture (la première pose revient à la fin). */
import { lampe, PLACARD, table } from "./decors";
import { pantoufle } from "./gens";
import type { Episode } from "./index";
import { acteur, acteurChat, piste } from "./jeu";
import { filtreLumiere } from "./lumiere";
import * as O from "./objets";
import { Plan, PlanDef } from "./plan";

const T = 150, lum = (id: string, x: number, s: string) => `${filtreLumiere(id, x > 0 ? -0.5 : 0.5, -0.86)}<g filter="url(#${id})">${s}</g>`;
const cam = (x: number, y: number, z: number) => [{ t: -1, x, y, z }];
const TOC = `<g transform="translate(20 0)">${O.cuillere(120)}</g>`, PANT = `<g transform="translate(46 0) rotate(-84)">${pantoufle({ x: 20, y: -4 }, 0, 0.95, 1)}</g>`;

const maman = acteur("maman", [
  { t: -1, x: 0, y: T - 30, bas: -44, lacet: -8, humeur: "doux", gx: -56, gy: 196, ga: 4, mainG: "ouverte", gm: -1, dx: 128, dy: 40, da: -96, mainD: "poing", dm: 1, tientD: PANT, coudeD: [176, 150], regard: [0, 0] },
  { t: 0.5, dy: 92, dx: 104, da: -150, vif: 2.6 }, { t: 0.66, dy: 40, dx: 128, da: -96 }, { t: 1.0, dy: 92, dx: 104, da: -150 }, { t: 1.16, dy: 40, dx: 128, da: -96, vif: 1 },
  { t: 1.5, humeur: "malin", lacet: 18, roulis: 6, regard: [0.8, 0] }, { t: 2.7, humeur: "noir", lacet: -4, roulis: -3, tangage: 6, regard: [0, -0.3] }, { t: 3.4, humeur: "doux", lacet: -8, roulis: 0, tangage: 0, regard: [0, 0] },
], 4);
const khadija = acteur("khadija", [
  { t: -1, x: 0, y: T - 20, bas: 6, humeur: "pleure", v: { larme: 0.7, rouge: 0.2 }, lacet: -6, tangage: 12, gx: -84, gy: 176, ga: 30, mainG: "plate", dx: 74, dy: 160, da: 100, mainD: "poing", tientD: `<g transform="translate(30 6) rotate(0)">${O.couteau()}</g>`, dm: -1 },
  { t: 0.15, dy: 180, vif: 2.4 }, { t: 0.3, dy: 158 }, { t: 0.5, dy: 180 }, { t: 0.65, dy: 158, vif: 1 },
  { t: 1.0, gx: -72, gy: -84, ga: -40, mainG: "repos", coudeG: [-128, 74], tangage: 4, roulis: -7 }, { t: 1.75, gx: -84, gy: 176, ga: 30, mainG: "plate", coudeG: null, roulis: 0 },
  { t: 2.0, humeur: "soupcon", v: { larme: 0.5 }, tangage: -3, lacet: 5, regard: [0, 0] }, { t: 3.1, humeur: "malin", v: { larme: 0.4 }, roulis: 5 }, { t: 3.55, humeur: "pleure", v: { larme: 0.7, rouge: 0.2 }, lacet: -6, tangage: 12, roulis: 0 },
], 4);
const bilal = acteur("bilal", [
  { t: -1, x: 0, y: T, humeur: "blase", lacet: 6, regard: [0, 0] },
  { t: 0.5, humeur: "malin", regard: [0.6, 0] }, { t: 1.0, humeur: "content", v: { oeil: 0.2, rieur: 1, o: 0.05, dents: 0.4 }, rit: 0.85, tangage: 6 },
  { t: 2.4, rit: 0, humeur: "doux", dx: 92, dy: -106, da: -114, mainD: "index", dm: 1, coudeD: [156, 86], tangage: 0 }, { t: 3.2, humeur: "blase", dx: 160, dy: 320, da: 88, mainD: "repos", dm: -1, coudeD: null, lacet: 6, regard: [0, 0] },
], 4);
const yahya = acteur("yahya", [
  { t: -1, x: 0, y: T - 20, bas: 60, humeur: "innocent", lacet: 0, gx: -90, gy: 236, dx: 90, dy: 236, regard: [0.4, -0.8] },
  { t: 0.45, humeur: "avale", tremble: 1, tangage: 8, gx: -52, gy: -24, ga: -60, mainG: "plate", coudeG: [-122, 116] }, { t: 1.8, humeur: "rireFou", tremble: 0, rit: 1, vif: 1.7, tangage: -16, penche: -10, gx: -30, gy: 190, ga: 10, coudeG: null, dx: 140, dy: 130, da: -10, mainD: "etoile" },
  { t: 3.15, rit: 0, humeur: "innocent", penche: 0, tangage: 0, gx: -90, gy: 236, ga: 92, mainG: "repos", dx: 90, dy: 236, da: 88, mainD: "repos", regard: [0.4, -0.8] },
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
  ["maman", { id: "maman", d: 4, fond: "cuisine-flou", cam: cam(10, -590, 1.72), scene: (f) => O.pose(O.chaise(), 0, T - 60) + lum("lm", -50, maman.dessine(f, "ma")) + lampeEtTable + lampe() }],
  ["khadija", { id: "khadija", d: 4, fond: "cuisine-flou", cam: cam(0, -690, 1.5), scene: (f) => lum("lk", -50, khadija.dessine(f, "kh")) + lampeEtTable + O.pose(O.planche(), 0, T - 362) + O.pose(O.rondelles(Math.round(coupe[f])), 0, T - 362) + O.pose(O.oignon(0.8), -96, T - 408) + lampe() }],
  ["bilal", { id: "bilal", d: 4, fond: "cuisine-flou", cam: cam(0, -720, 1.36), scene: (f) => lum("lb", -50, bilal.dessine(f, "bi")) + lampe() }],
  ["yahya", { id: "yahya", d: 4, fond: "cuisine-flou", cam: cam(0, -720, 1.42), scene: (f) => lum("ly", -50, yahya.dessine(f, "ya")) + lampeEtTable + lampe() }],
  ["nafi", { id: "nafi", d: 4, fond: "cuisine-flou", cam: cam(-20, -640, 1.72), scene: (f) => O.pose(O.chaise(false), 0, T - 40) + lum("ln", -50, nafi.dessine(f, "na")) + lampeEtTable + lampe() }],
  ["monsieur", { id: "monsieur", d: 4, fond: "cuisine", foyer: { x: 500, y: -1200, r: 1500 }, cam: cam(PLACARD.x + 200, PLACARD.y - 190, 1.5), scene: (f) => O.pose(O.valise(), PLACARD.x + 250, PLACARD.y) + O.pose(O.boite(), PLACARD.x + 92, PLACARD.y - 2, 0, 0.92) + monsieur(f) }],
];
export const PORTRAITS: Episode[] = D.map(([id, plan]) => ({ id: `portrait-${id}`, duree: 4, Vue: () => <Plan plan={plan} /> }));
