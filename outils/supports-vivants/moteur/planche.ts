/**
 * Le visage « classe » de la leçon : les lettres, en grand, et rien d'autre. Ni voix, ni personnages, ni bruit, ni réponse automatique :
 * l'enseignant enseigne. Il touche, et la même chose arrive sur l'écran de chaque élève. On ne partage pas une image : on partage
 * seulement « leçon, étape, geste » (deux mots), comme pour la page du Coran ; chaque appareil dessine lui-même.
 */
import { Bouche } from "./bouche";
import { C, Etape, svg } from "./base";
import { arche, Carte, cartes, MotCoran, tableau, TRAIT } from "./gestes";
import { arabe, Corps, EM, Lettre, LETTRES, Monde, Nom } from "./scene";

const NOMS: Nom[] = ["ba", "ta", "tha"], PLACES = [820, 500, 180];
/** Ce que fait un toucher, dit à l'enseignant en une ligne. */
export const AIDES = ["Touchez une lettre : elle s'allume chez tous.", "Touchez une lettre : ses points s'en vont, puis reviennent.", "Touchez la bouche : la langue change de place.", "Deux noms sont faux. Touchez-les quand la classe les a trouvés.", "Touchez la lettre : une autre arrive.", "Touchez la lettre : elle s'écrit, de droite à gauche.", "Touchez le mot : les trois lettres s'allument, une par une.", "La classe voit le chemin parcouru."];

export class Planche {
  monde: Monde; private e = new Etape(); private joue: (cle: string) => void = () => {}; private cle: (x: number, y: number) => string | null = () => null; private taille = new ResizeObserver(() => this.cadrer());
  constructor(private hote: HTMLElement, meneur: boolean, agir: (cle: string) => void, private mot: string) {
    this.monde = new Monde(hote, "adulte"); this.monde.decor.style.display = "none"; this.cadrer(); this.taille.observe(hote);
    if (meneur) this.monde.svg.addEventListener("pointerdown", (e) => { const r = this.monde.svg.getBoundingClientRect(), k = this.cle(((e.clientX - r.left) / r.width) * 1000, ((e.clientY - r.top) / r.height) * 1000); if (k) agir(k); });
  }
  private cadrer() { const l = this.hote.clientWidth, h = this.hote.clientHeight, c = Math.min(l, h); if (c) this.monde.cadrer(l, h, (l - c) / 2, (h - c) / 2, c); }
  jouer(cle: string) { this.joue(cle); }
  fermer() { this.taille.disconnect(); this.e.finir(); this.monde.fermer(); }

  montrer(i: number) {
    this.e.finir(); const m = this.monde, e = (this.e = new Etape()); m.vider(); this.joue = () => {}; this.cle = () => null;
    const carte = (x: number, y: number, X: number[], Y: number[], l: number, h: number) => { const a = X.findIndex((v) => Math.abs(v - x) < l / 2 + 14), b = Y.findIndex((v) => Math.abs(v - y) < h / 2 + 14); return a < 0 || b < 0 ? null : String(b * X.length + a); };
    if (i === 0) {
      const G = cartes(m, [{ ar: "ب", dy: 0.1 }, { ar: "ا", dy: 0.32 }, { ar: "ء", dy: 0.13 }], PLACES.map((x) => [x, 500] as [number, number]), 280, 440, 270);
      this.cle = (x, y) => carte(x, y, PLACES, [500], 280, 440); this.joue = (k) => { const g = G[Number(k)]; g.bondit(0.9); m.rond({ x: g.x.c, y: g.y.c }, C.violet, 130, 260); };
    } else if (i === 1) {
      const L = NOMS.map((n, j) => { const l = new Lettre(m, C.encre, { x: PLACES[j], y: 640, k: 1, o: 0 }, n); setTimeout(() => l.vers({ y: 500, o: 1 }), j * 90); return l; });
      this.cle = (x, y) => carte(x, y, PLACES, [480], 310, 620); this.joue = (k) => { const l = L[Number(k)], n = NOMS[Number(k)]; if (l.nom) { const P = l.detacher(C.violet); P.forEach((p, j) => { l.quitter(p); p.x.w = p.y.w = 8; p.vers({ x: p.x.x + (j - 1) * 30, y: 1060, o: 0 }); setTimeout(() => p.oter(), 700); }); } else { l.entiere(n); l.bondit(0.6); } };
    } else if (i === 2) {
      const b = new Bouche(m, e), S: (Nom | null)[] = ["ba", "ta", "tha", null]; let k = -1; this.cle = () => "suite"; this.joue = () => { k = (k + 1) % S.length; b.montre(S[k]); };
    } else if (i === 3) {
      const X = [820, 500, 180], Y = [270, 720], K: Carte[] = [{ ar: "ث", nom: "th", bonne: true, dy: 0.16 }, { ar: "ب", nom: "t", vrai: "b", dy: 0.02 }, { ar: "ت", nom: "t", bonne: true, dy: 0.13 }, { ar: "ب", nom: "b", bonne: true, dy: 0.02 }, { ar: "ت", nom: "th", vrai: "t", dy: 0.13 }, { ar: "ث", nom: "th", bonne: true, dy: 0.16 }];
      const G = cartes(m, K, K.map((_, j) => [X[j % 3], Y[Math.floor(j / 3)]] as [number, number]), 270, 410, 205);
      this.cle = (x, y) => carte(x, y, X, Y, 270, 410); this.joue = (c) => { const g = G[Number(c)]; if (g.c.bonne) { g.refuse(); return; } const t = g.g.querySelector(".nomc")!; t.classList.add("tourne"); setTimeout(() => { t.querySelector("text")!.textContent = g.c.vrai!; t.classList.add("juste"); }, 190); g.bondit(0.8); };
    } else if (i === 4) {
      const S: Nom[] = ["tha", "ba", "ta", "tha", "ta", "ba", "ba", "tha", "ta"]; let k = 0, l: Lettre | null = null; const pose = () => { l?.vers({ x: -260, o: 0 }, 11, 1); const v = l; setTimeout(() => v?.oter(), 500); l = new Lettre(m, C.encre, { x: 1200, y: 500, k: 2, o: 0 }, S[k++ % S.length]); l.vers({ x: 500, o: 1 }, 11, 0.85); }; pose(); this.cle = () => "suite"; this.joue = pose;
    } else if (i === 5) {
      const em = 900, x = 500, y = 640, id = "trace" + Math.round(Math.random() * 1e6), P = TRAIT.map(([a, b]) => ({ x: x + a * em, y: y + b * em })); let d = `M${P[0].x} ${P[0].y}`; for (let j = 0; j < P.length - 1; j++) { const a = P[Math.max(0, j - 1)], b = P[j], c = P[j + 1], f = P[Math.min(P.length - 1, j + 2)]; d += ` C ${b.x + (c.x - a.x) / 6} ${b.y + (c.y - a.y) / 6}, ${c.x - (f.x - b.x) / 6} ${c.y - (f.y - b.y) / 6}, ${c.x} ${c.y}`; }
      const mask = svg("mask", { id, maskUnits: "userSpaceOnUse", x: -200, y: -200, width: 1400, height: 1400 }, m.defs), r = svg("path", { d, fill: "none", stroke: "#fff", "stroke-width": em * 0.17, "stroke-linecap": "round", "stroke-linejoin": "round", pathLength: 1, "stroke-dasharray": "1 1.4", "stroke-dashoffset": 1.15 }, mask); e.apres(() => mask.remove());
      new Corps(m, arabe("ٮ", em, x, y, C.encre, 'opacity=".16"') + arabe("ٮ", em, x, y, C.encre, `mask="url(#${id})"`), { x: 0, y: 0 }); this.cle = () => "ecrit"; this.joue = () => { r.style.transition = "none"; r.style.strokeDashoffset = "1.15"; void r.getBoundingClientRect(); r.style.transition = "stroke-dashoffset 1.9s cubic-bezier(.45,.05,.4,1)"; r.style.strokeDashoffset = "0"; };
    } else if (i === 6) { const M = new MotCoran(m, this.mot, 540, 500, 590), S: Nom[] = ["tha", "ba", "ta"]; let k = 0; this.cle = () => "suite"; this.joue = () => { if (k < 3) M.allume(S[k++]); }; }
    else tableau(m, ["ا", "ب"], ["ت", "ث"]);
  }
}
export { arche, EM, LETTRES };
