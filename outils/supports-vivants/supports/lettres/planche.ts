/** La planche des lettres : les lettres, les points, la bouche, les images. Aucun son : c'est l'enseignant qui parle. */
import { C, svg } from "../../moteur/base";
import { arche, Carte, cartes, MotCoran, tableau, TRAIT } from "../../moteur/gestes";
import type { Montre } from "../../moteur/planche";
import { arabe, arabeRond, Corps, Lettre, Nom } from "../../moteur/scene";
import { Bouche } from "./bouche";
import { IMAGES } from "./images";

const NOMS: Nom[] = ["ba", "ta", "tha"], PLACES = [820, 500, 180];
export const AIDES = ["Touchez une lettre : elle s'allume chez tous.", "Touchez une lettre : ses points s'en vont, puis reviennent.", "Touchez la bouche : la langue change de place.", "Deux noms sont faux. Touchez-les quand la classe les a trouvés.", "Touchez la lettre : une autre arrive.", "Touchez : l'image rejoint sa lettre.", "Touchez la lettre : elle s'écrit, de droite à gauche.", "Touchez le mot : les trois lettres s'allument, une par une.", "La classe voit le chemin parcouru."];
export const planche = (mot: string): Montre => (m, e, i) => {
  const carte = (x: number, y: number, X: number[], Y: number[], l: number, h: number) => { const a = X.findIndex((v) => Math.abs(v - x) < l / 2 + 14), b = Y.findIndex((v) => Math.abs(v - y) < h / 2 + 14); return a < 0 || b < 0 ? null : String(b * X.length + a); };
  if (i === 0) { const G = cartes(m, [{ ar: "ب", dy: 0.1 }, { ar: "ا", dy: 0.32 }, { ar: "ء", dy: 0.13 }], PLACES.map((x) => [x, 500] as [number, number]), 280, 440, 270); return { cle: (x, y) => carte(x, y, PLACES, [500], 280, 440), joue: (k) => { const g = G[Number(k)]; g.bondit(0.9); m.rond({ x: g.x.c, y: g.y.c }, C.violet, 130, 260); } }; }
  if (i === 1) {
    const L = NOMS.map((n, j) => { const l = new Lettre(m, C.encre, { x: PLACES[j], y: 640, k: 1, o: 0 }, n); setTimeout(() => l.vers({ y: 500, o: 1 }), j * 90); return l; });
    return { cle: (x, y) => carte(x, y, PLACES, [480], 310, 620), joue: (k) => { const l = L[Number(k)], n = NOMS[Number(k)]; if (l.nom) { l.detacher(C.violet).forEach((p, j) => { l.quitter(p); p.x.w = p.y.w = 8; p.vers({ x: p.x.x + (j - 1) * 30, y: 1060, o: 0 }); setTimeout(() => p.oter(), 700); }); } else { l.entiere(n); l.bondit(0.6); } } };
  }
  if (i === 2) { const b = new Bouche(m, e), S: (Nom | null)[] = ["ba", "ta", "tha", null]; let k = -1; return { cle: () => "suite", joue: () => { k = (k + 1) % S.length; b.montre(S[k]); } }; }
  if (i === 3) {
    const X = [820, 500, 180], Y = [270, 720], K: Carte[] = [{ ar: "ث", nom: "th", bonne: true, dy: 0.16 }, { ar: "ب", nom: "t", vrai: "b", dy: 0.02 }, { ar: "ت", nom: "t", bonne: true, dy: 0.13 }, { ar: "ب", nom: "b", bonne: true, dy: 0.02 }, { ar: "ت", nom: "th", vrai: "t", dy: 0.13 }, { ar: "ث", nom: "th", bonne: true, dy: 0.16 }];
    const G = cartes(m, K, K.map((_, j) => [X[j % 3], Y[Math.floor(j / 3)]] as [number, number]), 270, 410, 205);
    return { cle: (x, y) => carte(x, y, X, Y, 270, 410), joue: (c) => { const g = G[Number(c)]; if (g.c.bonne) { g.refuse(); return; } const t = g.g.querySelector(".nomc")!; t.classList.add("tourne"); setTimeout(() => { t.querySelector("text")!.textContent = g.c.vrai!; t.classList.add("juste"); }, 190); g.bondit(0.8); } };
  }
  if (i === 4) { const S: Nom[] = ["tha", "ba", "ta", "tha", "ta", "ba", "ba", "tha", "ta"]; let k = 0, l: Lettre | null = null; const pose = () => { l?.vers({ x: -260, o: 0 }, 11, 1); const v = l; setTimeout(() => v?.oter(), 500); l = new Lettre(m, C.encre, { x: 1200, y: 500, k: 2, o: 0 }, S[k++ % S.length]); l.vers({ x: 500, o: 1 }, 11, 0.85); }; pose(); return { cle: () => "suite", joue: pose }; }
  if (i === 5) {
    const B = NOMS.map((n, j) => { const l = new Lettre(m, C.encre, { x: PLACES[j], y: 700, k: 0.92, o: 0 }, n); setTimeout(() => l.vers({ y: 602, o: 1 }), j * 80); return l; }); let g: Corps | null = null, k = 0, pose = true; const n = [0, 0, 0];
    const ordre = [0, 2, 4, 1, 3, 5], avance = () => { if (pose) { if (k >= 6) return; const c = IMAGES[ordre[k]]; g = new Corps(m, `<path d="${arche(300, 470)}" fill="#fff" stroke="${C.filet}" stroke-width="5"/><path d="${arche(272, 292)}" transform="translate(0 -66)" fill="#C9AEFF"/><g transform="translate(0 -44) scale(1.06)">${c.svg}</g>${arabeRond(c.ar, 118, 0, 178, C.encre)}`, { x: 500, y: -260, k: 0.84 }, m.devant); g.vers({ y: 238 }, 12, 0.8); } else { const c = IMAGES[ordre[k++]], j = NOMS.indexOf(c.n); if (g) m.arriere.append(g.g); g?.vers({ x: PLACES[j] + (n[j]++ ? -76 : 76), y: 866, k: 0.45 }, 11, 0.8); B[j].bondit(0.8); } pose = !pose; }; avance(); return { cle: () => "suite", joue: avance };
  }
  if (i === 6) {
    const em = 900, x = 500, y = 640, id = "trace" + Math.round(Math.random() * 1e6), P = TRAIT.map(([a, b]) => ({ x: x + a * em, y: y + b * em })); let d = `M${P[0].x} ${P[0].y}`; for (let j = 0; j < P.length - 1; j++) { const a = P[Math.max(0, j - 1)], b = P[j], c = P[j + 1], f = P[Math.min(P.length - 1, j + 2)]; d += ` C ${b.x + (c.x - a.x) / 6} ${b.y + (c.y - a.y) / 6}, ${c.x - (f.x - b.x) / 6} ${c.y - (f.y - b.y) / 6}, ${c.x} ${c.y}`; }
    const mask = svg("mask", { id, maskUnits: "userSpaceOnUse", x: -200, y: -200, width: 1400, height: 1400 }, m.defs), r = svg("path", { d, fill: "none", stroke: "#fff", "stroke-width": em * 0.17, "stroke-linecap": "round", "stroke-linejoin": "round", pathLength: 1, "stroke-dasharray": "1 1.4", "stroke-dashoffset": 1.15 }, mask); e.apres(() => mask.remove());
    new Corps(m, arabe("ٮ", em, x, y, C.encre, 'opacity=".16"') + arabe("ٮ", em, x, y, C.encre, `mask="url(#${id})"`), { x: 0, y: 0 }); return { cle: () => "ecrit", joue: () => { r.style.transition = "none"; r.style.strokeDashoffset = "1.15"; void r.getBoundingClientRect(); r.style.transition = "stroke-dashoffset 1.9s cubic-bezier(.45,.05,.4,1)"; r.style.strokeDashoffset = "0"; } };
  }
  if (i === 7) { const M = new MotCoran(m, mot, 540, 500, 590), S: Nom[] = ["tha", "ba", "ta"]; let k = 0; return { cle: () => "suite", joue: () => { if (k < 3) M.allume(S[k++]); } }; }
  tableau(m, ["ا", "ب"], ["ت", "ث"]); return { cle: () => null, joue: () => {} };
};
