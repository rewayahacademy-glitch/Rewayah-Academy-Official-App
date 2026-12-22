/** Les autres gestes de l'élève : toucher une carte, trier, suivre une lettre du doigt, retrouver une lettre dans un mot du Coran. */
import { borne, C, chaque, el, Etape, hasard, melange, promesse, Pt, Ressort, svg } from "./base";
import { arabe, Corps, EM, Lettre, LETTRES, losange, Monde, Nom } from "./scene";
import { bruit, eau } from "./voix";

const arche = (l: number, h: number) => `M${-l / 2} ${h / 2} V ${-h / 2 + l / 2} A ${l / 2} ${l / 2} 0 0 1 ${l / 2} ${-h / 2 + l / 2} V ${h / 2} Z`;

// ───────── Des cartes en forme d'arche ─────────
export type Carte = { ar: string; bonne?: boolean; nom?: string; vrai?: string; dy?: number };
export const cartes = (m: Monde, liste: Carte[], places: [number, number][], l: number, h: number, em: number): (Corps & { c: Carte })[] =>
  liste.map((c, i) => {
    const [x, y] = places[i], g = new Corps(m, `<path d="${arche(l, h)}" fill="${m.theme.carte}" ${m.ton === "adulte" ? `stroke="${C.filet}" stroke-width="4"` : ""}/>${arabe(c.ar, em, 0, (c.dy ?? 0.12) * em + (c.nom ? -h * 0.05 : h * 0.06), m.theme.surCarte)}${c.nom ? `<g class="nomc" transform="translate(0 ${h * 0.34})"><text class="latin" font-size="${h * 0.17}" text-anchor="middle" y="${h * 0.055}" fill="${m.theme.surCarte}">${c.nom}</text></g>` : ""}`, { x, y: y + 260, k: 0.7, o: 0 }) as Corps & { c: Carte };
    g.c = c; setTimeout(() => { g.vers({ y, k: 1, o: 1 }, undefined, 0.68); bruit(["tic-1", "tic-2", "tic-3"][i % 3]); }, i * 90); return g;
  });
/** Attend qu'on touche une des cartes ; `f` dit si c'est fini. */
export const toucher = (m: Monde, e: Etape, L: (Corps & { c: Carte })[], l: number, h: number, f: (g: Corps & { c: Carte }) => boolean): Promise<Corps & { c: Carte }> => {
  const { p, ok } = promesse<Corps & { c: Carte }>();
  const lache = m.prise(e, { bas: (q) => { const g = L.find((x) => Math.abs(q.x - x.p.x) < l / 2 + 12 && Math.abs(q.y - x.p.y) < h / 2 + 12); if (!g) return; bruit("appui-1"); g.k.v -= 2.4; if (f(g)) { lache(); ok(g); } return true; } });
  return e.attend(p);
};

// ───────── Suivre la lettre du doigt, de droite à gauche ─────────
/** Le milieu du trait, en cadratins (dessiné par nous, pour guider le doigt ; la lettre elle-même reste celle de la police). */
export const TRAIT: [number, number][] = [[0.262, -0.3], [0.296, -0.245], [0.316, -0.18], [0.3, -0.128], [0.2, -0.088], [0.1, -0.06], [0, -0.045], [-0.1, -0.039], [-0.19, -0.046], [-0.27, -0.086], [-0.312, -0.145], [-0.32, -0.2], [-0.305, -0.25], [-0.292, -0.283]];
export const suivre = (m: Monde, e: Etape, em: number, x: number, y: number, dun: boolean, erreur: () => void): Promise<void> => {
  const { p, ok } = promesse(), id = "encre" + Math.round(Math.random() * 1e6), P = TRAIT.map(([a, b]) => ({ x: x + a * em, y: y + b * em }));
  let d = `M${P[0].x} ${P[0].y}`; for (let i = 0; i < P.length - 1; i++) { const a = P[Math.max(0, i - 1)], b = P[i], c = P[i + 1], f = P[Math.min(P.length - 1, i + 2)]; d += ` C ${b.x + (c.x - a.x) / 6} ${b.y + (c.y - a.y) / 6}, ${c.x - (f.x - b.x) / 6} ${c.y - (f.y - b.y) / 6}, ${c.x} ${c.y}`; }
  const mask = svg("mask", { id, maskUnits: "userSpaceOnUse", x: -200, y: -200, width: 1400, height: 1400 }, m.defs), revele = svg("path", { d, fill: "none", stroke: "#fff", "stroke-width": em * 0.17, "stroke-linecap": "round", "stroke-linejoin": "round" }, mask);
  const g = svg("g", { class: "apparait" }, m.corps); g.innerHTML = arabe("ٮ", em, x, y, m.theme.encre, 'opacity=".2"') + arabe("ٮ", em, x, y, m.theme.encre, `mask="url(#${id})"`);
  const L = revele.getTotalLength(), N = 160, pts = Array.from({ length: N + 1 }, (_, i) => revele.getPointAtLength((L * i) / N)); revele.style.strokeDasharray = `${L} ${L + 400}`; let s = 0; const reste = (k: number) => { revele.style.strokeDashoffset = String(L * (1 - k) + (k === 0 ? em * 0.1 : 0)); }; reste(0);
  const guide = svg("g", {}, m.devant), fleche = svg("path", { d, fill: "none", stroke: m.theme.accent, "stroke-width": 9, "stroke-dasharray": "2 26", "stroke-linecap": "round", class: "marche" }, guide), rond = svg("g", {}, guide); svg("circle", { r: 58, fill: m.theme.accent, opacity: 0.28 }, rond); svg("circle", { r: 26, fill: m.theme.accent }, rond);
  const px = new Ressort(pts[0].x, 30, 0.9), py = new Ressort(pts[0].y, 30, 0.9), arret = chaque((t, dt) => { px.pas(dt); py.pas(dt); rond.setAttribute("transform", `translate(${px.x.toFixed(1)} ${py.x.toFixed(1)}) scale(${(1 + 0.07 * Math.sin(t * 5)).toFixed(3)})`); });
  const fin = () => { arret(); guide.remove(); mask.remove(); g.remove(); }; e.apres(fin);
  const tol = Math.max(0.17 * em, 40 / m.echelle); let tient = false, loin = 0;
  const avance = (q: Pt) => {
    let mieux = -1, dm = tol; for (let i = s; i <= Math.min(N, s + 22); i++) { const dd = Math.hypot(pts[i].x - q.x, pts[i].y - q.y); if (dd < dm) { dm = dd; mieux = i; } }
    if (mieux > s) { s = mieux; loin = 0; reste(s / N); px.c = pts[s].x; py.c = pts[s].y; if (s % 24 === 0 && m.ton === "enfant") eau(0.25); if (s >= N - 5) { reste(1); tient = false; lache(); bruit("pose-1", 1.6); setTimeout(() => { fin(); ok(); }, 260); } } else if (mieux < 0 && ++loin === 26) erreur();
  };
  const lache = m.prise(e, { bas: (q) => { if (Math.hypot(q.x - pts[s].x, q.y - pts[s].y) > tol * 1.5) { erreur(); return true; } tient = true; loin = 0; bruit("appui-1"); fleche.style.opacity = "0"; avance(q); return true; }, bouge: (q) => { if (tient) avance(q); }, haut: () => { if (!tient) return; tient = false; fleche.style.opacity = ""; if (dun && s < N - 5) { s = 0; reste(0); px.c = pts[0].x; py.c = pts[0].y; } } });
  return e.attend(p);
};

// ───────── Un mot du Coran, en très grand ─────────
/** يُثَبِّتُ (14:27) : la place de chaque lettre et de ses points, en cadratins depuis le milieu du mot, mesurée sur la police. */
export type Cible = { n: Nom | "ya"; x: [number, number]; p: [number, number][] };
const deux = (x: number, y: number): [number, number][] => [[x - 0.052, y + 0.0035], [x + 0.052, y - 0.0035]];
export const MOT = { largeur: 1.613, cibles: [
  { n: "ya", x: [0.55, 0.82], p: deux(0.67, 0.139) }, { n: "tha", x: [0.245, 0.55], p: [[0.367, -0.509], ...deux(0.385, -0.406)] }, { n: "ba", x: [-0.03, 0.245], p: [[0.122, 0.121]] }, { n: "ta", x: [-0.82, -0.03], p: deux(-0.432, -0.31) },
] as Cible[] };
export class MotCoran extends Corps {
  constructor(m: Monde, texte: string, public em: number, x: number, y: number) {
    super(m, `<rect x="-475" y="${-em * 0.9}" width="950" height="${em * 1.38}" rx="46" fill="${C.mushaf}"/>${arabe(texte, em, 0, 0, C.encreMushaf)}<g class="points-c"></g>`, { x, y: y + 120, o: 0, k: 0.94 }); this.vers({ y, o: 1, k: 1 });
  }
  /** Allume les points d'une lettre : la lettre reste noire, ses points prennent la couleur de la leçon. */
  allume(n: Cible["n"]) { const c = MOT.cibles.find((x) => x.n === n)!, g = this.g.querySelector(".points-c")!; c.p.forEach(([x, y], i) => svg("path", { d: losange(0.0635 * this.em), transform: `translate(${x * this.em} ${y * this.em})`, fill: C.violet, class: "naissant", style: `animation-delay:${i * 70}ms` }, g)); }
  cible(q: Pt): Cible | null { const x = (q.x - this.x.x) / this.em, y = (q.y - this.y.x) / this.em; if (y < -1.1 || y > 0.62) return null; return MOT.cibles.find((c) => x >= c.x[0] && x < c.x[1]) ?? null; }
}
export const chercher = (m: Monde, e: Etape, mot: MotCoran, f: (c: Cible) => boolean): Promise<Cible> => { const { p, ok } = promesse<Cible>(); const lache = m.prise(e, { bas: (q) => { const c = mot.cible(q); if (!c) return; bruit("appui-1"); if (f(c)) { lache(); ok(c); } return true; } }); return e.attend(p); };

// ───────── La Fatiha entière, à fouiller du doigt ─────────
/** Les mots où se trouvent ب et ت, la largeur du mot et la place des points (mesurés sur la police) ; aucune ث dans la Fatiha. */
export const FATIHA: Record<string, { n: Nom; l: number; p: [number, number][] }> = {
  "1:0": { n: "ba", l: 1.208, p: [[0.471, 0.131]] }, "2:2": { n: "ba", l: 1.069, p: [[-0.155, 0.146]] }, "5:1": { n: "ba", l: 1.437, p: [[-0.104, 0.121]] }, "5:3": { n: "ta", l: 2.214, p: deux(0.177, -0.335) },
  "6:2": { n: "ta", l: 2.775, p: deux(-0.168, -0.335) }, "7:2": { n: "ta", l: 2.118, p: deux(-0.684, -0.31) }, "7:5": { n: "ba", l: 2.941, p: [[-1.091, 0.146]] },
};
export const pageFatiha = (versets: string[], trouve: (cle: string, n: Nom) => void, rien: () => void) => {
  const page = el("div", "fatiha"); page.dir = "rtl"; page.lang = "ar"; const mots = new Map<string, HTMLButtonElement>();
  versets.forEach((v, i) => { const l = el("span", "verset"); v.split(" ").forEach((w, j) => { const cle = `${i + 1}:${j}`, b = el("button", "mot-c"); b.type = "button"; const o = el("i", "o"); b.append(o, document.createTextNode(w)); l.append(b, " "); mots.set(cle, b); b.addEventListener("click", () => { if (b.classList.contains("vu")) return; const c = FATIHA[cle]; if (c) { allume(cle); trouve(cle, c.n); } else { b.classList.remove("non"); void b.offsetWidth; b.classList.add("non"); rien(); } }); }); l.append(el("span", "fin-v", String.fromCharCode(0x0661 + i))); page.append(l, " "); });
  const allume = (cle: string) => { const c = FATIHA[cle], b = mots.get(cle)!; if (b.classList.contains("vu")) return; b.classList.add("vu"); const o = b.querySelector(".o")!; c.p.forEach(([x, y]) => { const d = el("b", "pt"); d.style.left = `${(x - c.l / 2).toFixed(3)}em`; d.style.top = `${y.toFixed(3)}em`; o.append(d); }); bruit("bulle-1", 1.1); };
  return { page, allume, toutes: () => Object.keys(FATIHA) };
};

// ───────── Les vingt-huit lettres ─────────
export const ALPHABET = [..."ابتثجحخدذرزسشصضطظعغفقكلمنهوي"];
export const tableau = (m: Monde, connues: string[], neuves: string[]) => ALPHABET.map((l, i) => {
  const c = i % 7, r = Math.floor(i / 7), x = 890 - c * 130, y = 170 + r * 172, oui = connues.includes(l) || neuves.includes(l), neuf = neuves.includes(l), t = m.theme;
  const g = new Corps(m, `<path d="${arche(112, 148)}" fill="${oui ? t.carte : t.filet}" ${m.ton === "adulte" && oui ? `stroke="${C.violet}" stroke-width="4"` : ""}/>${arabe(l, 86, 0, "عغجحخ".includes(l) ? 14 : 30, oui ? t.surCarte : t.doux, oui ? "" : 'opacity=".55"')}`, { x, y: y + 60, k: 0.5, o: 0 });
  setTimeout(() => { g.vers({ y, k: 1, o: 1 }); if (neuf) setTimeout(() => { g.bondit(1.3); m.rond({ x, y }, t.accent, 40, 130); bruit("bulle-2"); }, 900 + i * 160); }, i * 26); return g;
});
export { arche, borne, eau, EM, hasard, Lettre, LETTRES, melange };
