/**
 * La scène : un carré de 1000 unités posé sur une page plus grande (la mer continue sur les côtés). Tout ce qui y bouge est un
 * `Corps` : une forme portée par des ressorts, qu'on peut attraper en plein vol.
 *
 * Les lettres : toujours le dessin de la police du Coran, écrit comme un texte, jamais redessiné (licence du Complexe du Roi Fahd). Leurs
 * points, eux, sont RONDS dans nos leçons (directeur, 22/12/2026 : « adopter des vrais points arrondis ») : le corps sans points est le
 * caractère « ٮ » de la même police, et nos points se posent là où la police place les siens. Pour un mot ou une autre lettre (`arabeRond`),
 * on cache les losanges de la police et on pose nos ronds au même endroit (places mesurées sur le rendu : `POINTS`). Le texte du Coran, lui,
 * ne se touche jamais : il garde les points de sa police.
 */
import { borne, C, calme, chaque, Etape, hasard, mix, promesse, Pt, Ressort, svg } from "./base";
import { bruit, eau } from "./voix";

export type Ton = "enfant" | "adolescent" | "adulte";
type Pose = Partial<{ x: number; y: number; k: number; r: number; o: number }>;

export class Corps {
  g: SVGGElement; x: Ressort; y: Ressort; k: Ressort; r: Ressort; o: Ressort;
  /** Le balancement sur l'eau : ajouté à la pose, jamais dans les ressorts. */
  berce = 0; private phase = hasard(0, 6); dx = 0; dy = 0; dr = 0;
  /** Suivre un point qui bouge (un point posé suit son bateau). */
  ancre: (() => Pt & { r?: number; k?: number }) | null = null;
  constructor(public m: Monde, contenu = "", p: Pose = {}, plan?: SVGGElement) {
    this.g = svg("g", {}, plan ?? m.corps); this.g.innerHTML = contenu;
    this.x = new Ressort(p.x ?? 500); this.y = new Ressort(p.y ?? 500); this.k = new Ressort(p.k ?? 1, 16, 0.7); this.r = new Ressort(p.r ?? 0, 13, 0.7); this.o = new Ressort(p.o ?? 1, 18, 1);
    m.tous.add(this); this.dessine();
  }
  vers(p: Pose, w?: number, z?: number) { (["x", "y", "k", "r", "o"] as const).forEach((c) => { if (p[c] != null) { this[c].c = p[c]!; if (w) this[c].w = w; if (z) this[c].z = z; } }); return this; }
  pose(p: Pose) { (["x", "y", "k", "r", "o"] as const).forEach((c) => { if (p[c] != null) this[c].pose(p[c]!); }); this.dessine(); return this; }
  pousse(vx: number, vy: number, vr = 0) { this.x.v += vx; this.y.v += vy; this.r.v += vr; return this; }
  pas(t: number, dt: number) {
    if (this.ancre) { const a = this.ancre(); this.x.c = a.x; this.y.c = a.y; if (a.r != null) this.r.c = a.r; if (a.k != null) this.k.c = a.k; }
    this.x.pas(dt); this.y.pas(dt); this.k.pas(dt); this.r.pas(dt); this.o.pas(dt);
    if (this.berce && !calme) { this.dy = Math.sin(t * 1.35 + this.phase) * 9 * this.berce; this.dr = Math.sin(t * 1.05 + this.phase * 1.7) * 2.6 * this.berce; this.dx = Math.sin(t * 0.55 + this.phase) * 5 * this.berce; } else this.dx = this.dy = this.dr = 0;
    this.dessine();
  }
  dessine() {
    const o = borne(this.o.x); this.g.setAttribute("transform", `translate(${(this.x.x + this.dx).toFixed(1)} ${(this.y.x + this.dy).toFixed(1)}) rotate(${(this.r.x + this.dr).toFixed(2)}) scale(${Math.max(0.001, this.k.x).toFixed(3)})`);
    this.g.style.opacity = o > 0.995 ? "" : o.toFixed(3); this.g.style.visibility = o < 0.01 ? "hidden" : "";
  }
  get p(): Pt { return { x: this.x.x + this.dx, y: this.y.x + this.dy }; }
  retirer(apres = 0.35) { this.vers({ o: 0 }, 22); setTimeout(() => this.oter(), apres * 1000); }
  oter() { this.m.tous.delete(this); this.g.remove(); }
  /** Un petit non de la tête : jamais de rouge, jamais de croix. */
  refuse() { this.x.v += 900; setTimeout(() => (this.x.v -= 1500), 70); }
  bondit(f = 1) { this.k.v += 5 * f; }
}

// ───────── La lettre et ses points ─────────
/** Les places de nos points ronds, en cadratins depuis le milieu du corps de la lettre : là où la police pose les siens, un peu plus écartés pour que deux ronds ne se touchent pas. */
const CX = 0.007, CY = -0.17;
/** Le rayon d'un point rond, en cadratins. */
export const RP = 0.049;
export const PLACES = {
  dessous: [[[0.005, 0.148]], [[-0.063, 0.152], [0.073, 0.144]], [[-0.063, 0.152], [0.073, 0.144], [0.005, 0.262]]],
  dessus: [[[-0.022, -0.382]], [[-0.09, -0.376], [0.046, -0.384]], [[-0.09, -0.376], [0.046, -0.384], [-0.022, -0.498]]],
} as const;
export type Zone = "dessus" | "dessous";
const place = (z: Zone, n: number, i: number): [number, number] => {
  if (n <= 3) { const [x, y] = PLACES[z][n - 1][i]; return [x - CX, y - CY]; }
  const [x, y] = PLACES[z][2][i % 3]; return [x - CX + (i > 2 ? 0.11 : 0), y - CY + (i > 2 ? 0.02 : 0)];
};
export type Nom = "ba" | "ta" | "tha";
export const LETTRES: Record<Nom, { ar: string; zone: Zone; n: number; son: string; mot: string }> = {
  ba: { ar: "ب", zone: "dessous", n: 1, son: "b", mot: "bateau" }, ta: { ar: "ت", zone: "dessus", n: 2, son: "t", mot: "têtes" }, tha: { ar: "ث", zone: "dessus", n: 3, son: "th", mot: "three" },
};
export const nomDe = (dessus: number, dessous: number): Nom | null => (dessous === 1 && !dessus ? "ba" : dessus === 2 && !dessous ? "ta" : dessus === 3 && !dessous ? "tha" : null);
export const EM = 330;
export const losange = (h: number) => `M0 ${-h} Q ${h * 0.54} ${-h * 0.54} ${h} 0 Q ${h * 0.54} ${h * 0.54} 0 ${h} Q ${-h * 0.54} ${h * 0.54} ${-h} 0 Q ${-h * 0.54} ${-h * 0.54} 0 ${-h} Z`;
/** Un petit rond, pour les gouttes et les éclats. */
export const rond = (r: number) => `M${-r} 0 a ${r} ${r} 0 1 0 ${2 * r} 0 a ${r} ${r} 0 1 0 ${-2 * r} 0 Z`;
/** Un texte arabe de contenu : la police du Coran, rien d'autre. */
export const arabe = (t: string, em: number, x: number, y: number, couleur: string, plus = "") => `<text x="${x}" y="${y}" font-family="UthmanicHafs" font-size="${em}" text-anchor="middle" direction="rtl" fill="${couleur}" ${plus}>${t}</text>`;

/** Les points de la police, en cadratins depuis le milieu du mot et sa ligne : [x, y, combien côte à côte] (outils : mesuré sur le rendu, le 22/12/2026). */
const POINTS: Record<string, [number, number, 1 | 2][]> = {
  ب: [[0.005, 0.146, 1]], ت: [[-0.023, -0.381, 2]], ث: [[-0.022, -0.38, 2], [-0.04, -0.483, 1]], ج: [[0.061, -0.039, 1]], خ: [[-0.044, -0.491, 1]], ذ: [[-0.052, -0.518, 1]], ز: [[-0.015, -0.361, 1]],
  ش: [[0.189, -0.368, 2], [0.172, -0.471, 1]], ض: [[0.155, -0.435, 1]], ظ: [[0.134, -0.425, 1]], غ: [[-0.147, -0.645, 1]], ف: [[0.202, -0.56, 1]], ق: [[0.083, -0.46, 2]], ن: [[0.004, -0.426, 1]],
  "بَاب": [[0.452, 0.149, 1], [-0.233, 0.146, 1]], "بَيْت": [[0.513, 0.143, 1], [0.237, 0.142, 2], [-0.311, -0.31, 2]], "تَمْر": [[0.4, -0.423, 2]], "تُفَّاح": [[0.619, -0.423, 2], [0.303, -0.459, 1]],
  "ثَلْج": [[0.412, -0.402, 2], [0.394, -0.5, 1], [-0.227, 0.09, 1]], "ثَوْب": [[0.509, -0.402, 2], [0.492, -0.5, 1], [-0.268, 0.146, 1]],
};
/** Les points des autres formes (début, milieu, fin, mots du livre des lettres) : mesurés par outils/supports-classe/points.py. */
export const ajouterPoints = (p: Record<string, [number, number, 1 | 2][]>, descend: typeof DESCEND = {}) => { for (const t in p) POINTS[t] ??= p[t]; Object.assign(DESCEND, descend); };
/** Ce qui doit descendre pour laisser la place à nos points : [sous quelle hauteur, de combien]. Un seul cas : la kasra du yâ seul. */
const DESCEND: Record<string, [number, number]> = {};
let decoupe = 0;
/** Une lettre ou un mot d'une leçon, avec des points ronds. (Jamais un texte du Coran.) */
export const arabeRond = (t: string, em: number, x: number, y: number, couleur: string, plus = ""): string => {
  const P = POINTS[t]; if (!P) return arabe(t, em, x, y, couleur, plus); const id = `pr${++decoupe}`, n = (v: number) => (v * em).toFixed(2), dessus = P.find((p) => p[2] === 2),
    // Le trou du point du haut s'arrête où commence celui des deux du bas : s'ils se couvraient, une pointe du losange resterait visible.
    trou = P.map(([a, b, k]) => { const l = k === 2 ? 0.118 : 0.066, bas = k === 1 && dessus && b < dessus[1] && b + 0.072 > dessus[1] - 0.072 && Math.abs(a - dessus[0]) < 0.19 ? dessus[1] - 0.072 : b + 0.072; return `M${n(a - l)} ${n(b - 0.072)} H${n(a + l)} V${n(bas)} H${n(a - l)} Z`; }).join("");
  const R = P.flatMap(([a, b, k]) => (k === 2 ? [[a + 0.064, b - 0.004], [a - 0.064, b + 0.004]] : dessus && b < dessus[1] && Math.abs(a - dessus[0]) < 0.05 ? [[dessus[0], dessus[1] - 0.114]] : [[a, b]]));
  const lettre = arabe(t, em, 0, 0, couleur), D = DESCEND[t], pan = (i: string, h: number, b: number) => `<clipPath id="${i}"><path d="M${n(-3)} ${n(h)} H${n(3)} V${n(b)} H${n(-3)} Z"/></clipPath>`;
  const corps = D ? `${pan(id, -2, D[0])}${pan(`${id}b`, D[0], 2)}<g clip-path="url(#${id})">${lettre}</g><g transform="translate(0 ${n(D[1])})"><g clip-path="url(#${id}b)">${lettre}</g></g>` : `<clipPath id="${id}"><path clip-rule="evenodd" d="M${n(-3)} ${n(-2)} H${n(3)} V${n(2)} H${n(-3)} Z ${trou}"/></clipPath><g clip-path="url(#${id})">${lettre}</g>`;
  return `<g transform="translate(${x} ${y})" ${plus}>${corps}${R.map(([a, b]) => `<circle cx="${n(a)}" cy="${n(b)}" r="${n(RP)}" fill="${couleur}"/>`).join("")}</g>`;
};
/** La même, à poser dans une page (un bouton, une phrase) : elle suit la taille du texte autour. */
export const lettreRonde = (t: string): SVGSVGElement => { const nu = t.replace(/\u200d/g, ""), mot = nu.length > 1, v = svg("svg", { viewBox: mot ? "-110 -72 220 118" : "-60 -72 120 118", class: mot ? "lettre-ronde mot-rond" : "lettre-ronde", role: "img", "aria-label": nu }); v.innerHTML = arabeRond(t, 100, 0, 0, "currentColor"); return v; };
/** La place d'une forme, en cadratins : gauche, haut, droite, bas (outils/supports-classe/points.py). */
export type Boite = [number, number, number, number];
/** Une syllabe, ou un mot du Mushaf (« =mot » : tel quel, avec ses points à lui). Toutes ont la même hauteur, donc la même ligne : `haut` et `bas`, en centièmes de cadratin. `fonds` : ce qui est surligné,
 * de gauche à droite, en cadratins depuis le milieu ; un fond derrière les lettres, jamais un signe (outils/supports-classe/regles.py). */
export const ecrit = (x: string, [g, , d]: Boite, haut: number, bas: number, fonds: [number, number][] = []): SVGSVGElement => {
  const mot = x[0] === "=", t = mot ? x.slice(1) : x, v = svg("svg", { viewBox: `${Math.round(g * 100 - 2)} ${-haut} ${Math.round((d - g) * 100 + 4)} ${haut + bas}`, class: "ecrit", role: "img", "aria-label": t });
  v.style.setProperty("--w", ((d - g) + 0.04).toFixed(2)); v.style.setProperty("--h", ((haut + bas) / 100).toFixed(2)); v.innerHTML = fonds.map(([a, b]) => `<rect class="fond-c" x="${Math.round(a * 100)}" y="-101" width="${Math.round((b - a) * 100)}" height="142" rx="17"/>`).join("") + (mot ? arabe(t, 100, 0, 0, "currentColor") : arabeRond(t, 100, 0, 0, "currentColor")); return v;
};

export class Point extends Corps {
  libre = true; chez: { l: Lettre; z: Zone } | null = null; maison: Pt = { x: 500, y: 930 };
  constructor(m: Monde, couleur: string, p: Pose = {}) {
    super(m, `<circle class="point" r="${(RP * EM).toFixed(2)}" fill="${couleur}"/>`, p, m.devant); this.x.w = this.y.w = 17; this.x.z = this.y.z = 0.66;
  }
  rentrer() { this.libre = true; this.chez = null; this.ancre = null; this.vers({ ...this.maison, k: this.m.taillePoint, r: 0 }, 13, 0.66); }
}

export class Lettre extends Corps {
  points: Record<Zone, Point[]> = { dessus: [], dessous: [] };
  /** Les points de la lettre finie : les nôtres, ronds, attachés à son corps. */
  private siens: SVGGElement;
  constructor(m: Monde, public couleur: string, p: Pose = {}, public nom: Nom | null = null) {
    super(m, arabe("ٮ", EM, -CX * EM, -CY * EM, couleur, 'class="corps-l"') + '<g class="siens"></g>', p); this.siens = this.g.querySelector(".siens")!; if (nom) this.entiere(nom);
  }
  /** Montre la lettre finie : ses points font partie d'elle, ils ne peuvent plus ni bouger ni disparaître. */
  entiere(nom: Nom | null) { this.nom = nom; const c = nom && LETTRES[nom]; this.siens.innerHTML = c ? Array.from({ length: c.n }, (_, i) => { const [x, y] = place(c.zone, c.n, i); return `<circle cx="${(x * EM).toFixed(1)}" cy="${(y * EM).toFixed(1)}" r="${(RP * EM).toFixed(2)}" fill="${this.couleur}"/>`; }).join("") : ""; }
  /** Un point de la lettre, en unités de la scène (suit le balancement). */
  monde(ex: number, ey: number): Pt { const a = ((this.r.x + this.dr) * Math.PI) / 180, k = this.k.x * EM, x = ex * k, y = ey * k; return { x: this.x.x + this.dx + x * Math.cos(a) - y * Math.sin(a), y: this.y.x + this.dy + x * Math.sin(a) + y * Math.cos(a) }; }
  /** Où tombe un doigt : au-dessus, au-dessous, ou ailleurs. */
  zone(p: Pt): Zone | null { const k = this.k.x * EM, x = (p.x - this.p.x) / k, y = (p.y - this.p.y) / k; if (Math.abs(x) > 0.48 || y < -0.72 || y > 0.5) return null; return y < 0.04 ? "dessus" : "dessous"; }
  recevoir(pt: Point, z: Zone, i?: number) {
    this.quitter(pt); const L = this.points[z]; L.splice(i ?? L.length, 0, pt); pt.libre = false; pt.chez = { l: this, z };
    pt.ancre = () => { const n = L.length, j = L.indexOf(pt), [ex, ey] = place(z, n, Math.max(0, j)), q = this.monde(ex, ey); return { ...q, r: this.r.x + this.dr, k: this.k.x }; }; pt.x.w = pt.y.w = 24; pt.x.z = pt.y.z = 0.62;
  }
  quitter(pt: Point) { (["dessus", "dessous"] as Zone[]).forEach((z) => { const i = this.points[z].indexOf(pt); if (i >= 0) this.points[z].splice(i, 1); }); if (pt.chez?.l === this) { pt.chez = null; pt.ancre = null; } }
  get lue(): Nom | null { return nomDe(this.points.dessus.length, this.points.dessous.length); }
  get nb() { return this.points.dessus.length + this.points.dessous.length; }
  /** Les points posés deviennent ceux de la lettre, au même endroit. */
  figer() { const n = this.lue; if (!n) return; const P = [...this.points.dessus, ...this.points.dessous]; this.nom = n; setTimeout(() => { this.entiere(n); P.forEach((p) => p.oter()); this.points = { dessus: [], dessous: [] }; }, 420); }
  /** Sépare de nouveau la lettre et ses points (pour qu'ils s'envolent). */
  detacher(couleur: string): Point[] {
    if (!this.nom) return []; const { zone, n } = LETTRES[this.nom]; this.entiere(null); const P: Point[] = [];
    for (let i = 0; i < n; i++) { const [ex, ey] = place(zone, n, i), q = this.monde(ex, ey), p = new Point(this.m, couleur, { ...q, k: this.k.x }); this.recevoir(p, zone); P.push(p); } return P;
  }
}

// ───────── Le monde ─────────
export type Theme = { ciel: string; sol: string; encre: string; point: string; carte: string; surCarte: string; doux: string; accent: string; surAccent: string; filet: string };
export const THEMES: Record<Ton, Theme> = {
  enfant: { ciel: C.violet, sol: C.sol, encre: C.blanc, point: C.blanc, carte: C.blanc, surCarte: C.encre, doux: "rgba(255,255,255,.72)", accent: C.lilas, surAccent: C.encre, filet: "rgba(255,255,255,.22)" },
  adolescent: { ciel: "#1C1130", sol: "#120A22", encre: C.blanc, point: C.lilas, carte: "#34205A", surCarte: C.blanc, doux: "rgba(245,242,250,.66)", accent: C.lavande, surAccent: C.encre, filet: "rgba(220,202,253,.24)" },
  adulte: { ciel: C.toile, sol: "#E7DCF8", encre: C.encre, point: C.violet, carte: C.blanc, surCarte: C.encre, doux: C.doux, accent: C.violet, surAccent: C.blanc, filet: C.filet },
};

type Prise = { bas?: (p: Pt, e: PointerEvent) => boolean | void; bouge?: (p: Pt) => void; haut?: (p: Pt) => void };
export class Monde {
  svg: SVGSVGElement; monde: SVGGElement; decor: SVGGElement; arriere: SVGGElement; corps: SVGGElement; devant: SVGGElement; /** La main qui montre : dans sa propre feuille, par-dessus tout (les cartes et la page du Coran aussi), jamais effacée avec la scène. */ guide: SVGGElement; private dessus: SVGSVGElement; defs: SVGDefsElement;
  tous = new Set<Corps>(); theme: Theme; taillePoint = 1.7; echelle = 0.38; ox = 0; oy = 50; auDoigt: (p: Pt | null, ecran?: Pt) => void = () => {};
  private prises: Prise[] = []; /** Le geste en cours, le doigt qui le fait, et où il est. */ private actif: Prise | null = null; private id = -1; private ou: Pt | null = null; private arret: () => void; private ciel: SVGRectElement; astre: SVGCircleElement | null = null;
  constructor(hote: HTMLElement, public ton: Ton, decor?: (m: Monde) => void) {
    this.theme = THEMES[ton]; this.svg = svg("svg", { class: "monde", "aria-hidden": "true" }, hote); this.defs = svg("defs", {}, this.svg); this.monde = svg("g", {}, this.svg);
    this.decor = svg("g", { class: "decor" }, this.monde); this.arriere = svg("g", {}, this.monde); this.corps = svg("g", { class: "corps" }, this.monde); this.devant = svg("g", {}, this.monde); this.dessus = svg("svg", { class: "monde dessus", "aria-hidden": "true" }, hote); this.guide = svg("g", {}, this.dessus);
    this.ciel = svg("rect", { x: -6000, y: -6000, width: 13000, height: 13000, fill: this.theme.ciel }, this.decor); this.ciel.style.transition = "fill 2.4s";
    if (decor) decor(this); else this.decorer(); this.arret = chaque((t, dt) => this.tous.forEach((c) => c.pas(t, dt)));
    const pt = (e: PointerEvent): Pt => { const r = this.svg.getBoundingClientRect(); return { x: (e.clientX - r.left - this.ox) / this.echelle, y: (e.clientY - r.top - this.oy) / this.echelle }; };
    this.svg.addEventListener("pointerdown", (e) => { if (this.id >= 0) return; const p = pt(e); this.auDoigt(p, { x: e.clientX, y: e.clientY }); for (const q of [...this.prises].reverse()) if (q.bas?.(p, e)) { this.actif = this.prises.includes(q) ? q : null; this.id = e.pointerId; this.ou = p; try { this.svg.setPointerCapture(e.pointerId); } catch { /* rien */ } e.preventDefault(); return; } });
    this.svg.addEventListener("pointermove", (e) => { if (e.pointerId !== this.id) return; const p = (this.ou = pt(e)); this.actif?.bouge?.(p); this.auDoigt(p, { x: e.clientX, y: e.clientY }); });
    const fin = (e: PointerEvent) => { if (e.pointerId !== this.id) return; const a = this.actif; this.actif = null; this.id = -1; this.ou = null; a?.haut?.(pt(e)); }; this.svg.addEventListener("pointerup", fin); this.svg.addEventListener("pointercancel", fin);
  }
  /** Les deux bords de ce qu'on voit, dans la scène : couché, et sur un ordinateur, on voit bien plus large qu'elle. Ce qui entre et ce qui part passe par là. */
  bords: [number, number] = [0, 1000];
  cadrer(l: number, h: number, x: number, y: number, c: number) { this.ox = x; this.oy = y; this.echelle = c / 1000; this.bords = [(-x * 1000) / c, ((l - x) * 1000) / c]; [this.svg, this.dessus].forEach((s) => s.setAttribute("viewBox", `0 0 ${l} ${h}`)); [this.monde, this.guide].forEach((g) => g.setAttribute("transform", `translate(${x} ${y}) scale(${c / 1000})`)); }
  /** Un geste fini ne répond plus, même si le doigt est encore posé. */
  prise(e: Etape, p: Prise) { this.prises.push(p); const f = () => { this.prises = this.prises.filter((q) => q !== p); if (this.actif === p) this.actif = null; }; e.apres(f); return f; }
  /** Le doigt est resté posé : le geste suivant le reprend, sans qu'il ait à se lever. */
  adopter(p: Prise) { if (this.id >= 0 && this.ou && !this.actif) { this.actif = p; p.bas?.(this.ou, new PointerEvent("pointerdown")); } }
  vider() { [...this.tous].forEach((c) => c.oter()); this.arriere.innerHTML = this.corps.innerHTML = this.devant.innerHTML = ""; this.prises = []; }
  fermer() { this.vider(); this.arret(); this.svg.remove(); this.dessus.remove(); }

  // Le décor : la mer pour l'enfant, de grandes arches de nuit pour l'adolescent, une table claire pour l'adulte.
  private decorer() {
    const d = this.decor, vague = (y: number, a: number, l: number) => { let s = `M-3200 ${y}`; for (let x = -3200; x < 4400; x += l) s += ` q ${l / 4} ${-a} ${l / 2} 0 t ${l / 2} 0`; return s + ` V 1500 H -3200 Z`; };
    if (this.ton === "enfant") {
      this.astre = svg("circle", { cx: 770, cy: 330, r: 150, fill: "#A07AF0" }, d); this.astre.style.transition = "transform 3.2s cubic-bezier(.4,0,.3,1), fill 2.4s";
      const nuage = (x: number, y: number, k: number, s: number) => { const g = svg("g", { class: "nuage", style: `animation-duration:${s}s` }, d); svg("path", { transform: `translate(${x} ${y}) scale(${k})`, d: "M0 0 a34 34 0 0 1 34 -34 a52 52 0 0 1 98 -14 a40 40 0 0 1 66 22 a26 26 0 0 1 4 52 H 30 A 26 26 0 0 1 0 0 Z", fill: "#9A6CF0" }, g); };
      nuage(60, 150, 1, 46); nuage(520, 90, 0.7, 60); nuage(-700, 210, 1.2, 70); nuage(1300, 160, 1.1, 58);
      [[560, 10, 460, "#7443D6", 15], [650, 13, 560, "#6636C6", 11], [780, 16, 680, "#5A2FB0", 8]].forEach(([y, a, l, c, s], i) => { const g = svg("g", { class: "vague", style: `--l:${-(l as number)}px;animation-duration:${s}s` }, i === 2 ? this.svg.querySelector(".avant-plan") ?? d : d); svg("path", { d: vague(y as number, a as number, l as number), fill: c as string }, g); });
      svg("rect", { x: -6000, y: 985, width: 13000, height: 6000, fill: this.theme.sol }, d); svg("rect", { x: -6000, y: 985, width: 13000, height: 14, fill: "#61379F" }, d);
    } else if (this.ton === "adolescent") {
      const arche = (x: number, l: number, h: number, c: string) => svg("path", { d: `M${x - l / 2} 1000 V ${1000 - h + l / 2} A ${l / 2} ${l / 2} 0 0 1 ${x + l / 2} ${1000 - h + l / 2} V 1000 Z`, fill: c }, d);
      arche(500, 1180, 1120, "#25153F"); arche(-900, 900, 900, "#221339"); arche(1900, 900, 900, "#221339"); svg("rect", { x: -6000, y: 1000, width: 13000, height: 6000, fill: this.theme.sol }, d);
    } else {
      const arche = (x: number, l: number, h: number, c: string) => svg("path", { d: `M${x - l / 2} 1000 V ${1000 - h + l / 2} A ${l / 2} ${l / 2} 0 0 1 ${x + l / 2} ${1000 - h + l / 2} V 1000 Z`, fill: c }, d);
      arche(500, 1180, 1120, "#F1EAFB"); arche(-900, 900, 900, "#F4EFFB"); arche(1900, 900, 900, "#F4EFFB"); svg("rect", { x: -6000, y: 1000, width: 13000, height: 6000, fill: this.theme.sol }, d);
    }
  }
  /** Le soir tombe sur la mer. */
  soir(oui = true) { if (this.ton !== "enfant") return; this.ciel.setAttribute("fill", oui ? "#5B34B4" : this.theme.ciel); if (this.astre) { this.astre.style.transform = oui ? "translate(0px, 210px)" : ""; this.astre.setAttribute("fill", oui ? "#C9AEFF" : "#A07AF0"); } }

  /** Des gouttes (ou des éclats clairs) autour d'un point. */
  eclat(p: Pt, n = 9, couleur?: string, force = 1) {
    const c = couleur ?? (this.ton === "enfant" ? C.lilas : this.theme.accent); if (calme) return;
    for (let i = 0; i < n; i++) {
      const a = -Math.PI * (0.1 + (0.8 * (i + 0.5)) / n), v = hasard(420, 760) * force, g = svg("circle", { r: hasard(5, 11), fill: c }, this.devant); let x = p.x, y = p.y, vx = Math.cos(a) * v, vy = Math.sin(a) * v, vie = 0; const d = hasard(0.5, 0.8);
      const f = chaque((_, dt) => { vie += dt; vy += 2100 * dt; x += vx * dt; y += vy * dt; g.setAttribute("transform", `translate(${x.toFixed(1)} ${y.toFixed(1)}) rotate(${(vie * 300).toFixed(0)}) scale(${(1 - vie / d).toFixed(2)})`); if (vie >= d) { f(); g.remove(); } });
    }
  }
  rond(p: Pt, couleur: string, r0 = 20, r1 = 120, duree = 0.7) { const c = svg("circle", { cx: p.x, cy: p.y, r: r0, fill: "none", stroke: couleur, "stroke-width": 8 }, this.arriere); let t = 0; const f = chaque((_, dt) => { t += dt / duree; if (t >= 1) { f(); c.remove(); return; } c.setAttribute("r", mix(r0, r1, 1 - (1 - t) ** 2).toFixed(1)); c.setAttribute("opacity", (1 - t).toFixed(2)); }); }

  /** L'élève pose des points sur une lettre (ou plusieurs) : glisser, ou toucher au-dessus ou au-dessous. Rend la main quand `juge` dit « fini ». */
  poser(e: Etape, ls: Lettre[], reserve: Point[], juge: (l: Lettre, z: Zone, pt: Point) => "garde" | "rend" | "fini", bouge0?: () => void): Promise<void> {
    const { p, ok } = promesse(); let tenu: Point | null = null, depart: Pt = { x: 0, y: 0 }, bouge = false, venait: Zone | null = null, fini = false; /** Les points mal posés, qui vont rentrer : si la lettre se termine avant, ils rentrent tout de suite. */ const aRendre = new Set<Point>();
    const fantomes = svg("g", { class: "zones" }, this.arriere), zone = (z: Zone) => svg("ellipse", { class: `zone ${z}`, fill: this.theme.encre }, fantomes), Z = { dessus: zone("dessus"), dessous: zone("dessous") };
    let ici: Lettre = ls[0];
    const suit = chaque(() => (["dessus", "dessous"] as Zone[]).forEach((z) => { const q = ici.monde(0, z === "dessus" ? -0.25 : 0.33), k = ici.k.x * EM; Z[z].setAttribute("cx", q.x.toFixed(1)); Z[z].setAttribute("cy", q.y.toFixed(1)); Z[z].setAttribute("rx", (0.25 * k).toFixed(1)); Z[z].setAttribute("ry", ((z === "dessus" ? 0.2 : 0.12) * k).toFixed(1)); }));
    const vise = (q: Pt): { l: Lettre; z: Zone } | null => { for (const l of ls) { if (l.nom) continue; const z = l.zone(q); if (z) return { l, z }; } return null; };
    const lumiere = (v: { l: Lettre; z: Zone } | null, montre: boolean) => { if (v) ici = v.l; fantomes.classList.toggle("montre", montre && (!!v || ls.length === 1)); (["dessus", "dessous"] as Zone[]).forEach((y) => Z[y].classList.toggle("vise", y === v?.z)); };
    const depose = (pt: Point, l: Lettre, z: Zone) => {
      l.recevoir(pt, z); bruit(["pose-1", "pose-2", "pose-3"][l.nb % 3], 1.3); if (this.ton === "enfant" && z === "dessous") eau(0.7); l.y.v += z === "dessus" ? 180 : -120;
      const v = juge(l, z, pt); if (v === "rend") aRendre.add(pt); if (v === "rend") setTimeout(() => { aRendre.delete(pt); if (pt.chez?.l === l && !fini) { if (this.ton === "enfant") { this.eclat(pt.p, 7); eau(); } l.quitter(pt); pt.rentrer(); pt.pousse(0, -900, 300); } }, 620); if (v === "fini") { fini = true; suit(); fantomes.remove(); lache(); aRendre.forEach((x) => { x.chez?.l.quitter(x); x.rentrer(); }); ok(); }
    };
    const proche = (q: Pt, L: Point[], r: number) => L.map((x) => ({ x, d: Math.hypot(x.p.x - q.x, x.p.y - q.y) })).filter((x) => x.d < r).sort((a, b) => a.d - b.d)[0]?.x ?? null;
    /** Le point qu'on tient se montre un peu au-dessus du doigt ; jamais plus haut qu'un sixième de la lettre, sinon « dessous » deviendrait « dessus » sur un petit écran. */ const doigtPx = 34 / this.echelle, leve = () => Math.min(32 / this.echelle, 0.16 * EM * ls[0].k.x);
    const lache = this.prise(e, {
      bas: (q) => {
        if (fini) return; bouge0?.(); const poses = ls.filter((l) => !l.nom).flatMap((l) => [...l.points.dessus, ...l.points.dessous]), pt = proche(q, reserve.filter((x) => x.libre), Math.max(70, doigtPx * 1.5)) ?? proche(q, poses, Math.max(52, doigtPx));
        if (pt) { tenu = pt; depart = q; bouge = false; venait = pt.chez?.z ?? null; pt.ancre = null; pt.x.w = pt.y.w = 34; pt.x.z = pt.y.z = 0.9; pt.vers({ k: Math.max(this.taillePoint, ls[0].k.x) * 1.2 }); this.devant.appendChild(pt.g); bruit("appui-1"); return true; }
        const v = vise(q), libre = reserve.find((x) => x.libre); if (v && libre) { depose(libre, v.l, v.z); return true; }
      },
      bouge: (q) => { if (!tenu) return; if (!bouge && Math.hypot(q.x - depart.x, q.y - depart.y) > 14) { if (tenu.chez) { const t = tenu; t.chez!.l.quitter(t); } bouge = true; } if (bouge) { const y = q.y - leve(); tenu.vers({ x: q.x, y }); lumiere(vise({ x: q.x, y }), true); } },
      haut: (q) => {
        const pt = tenu; tenu = null; lumiere(null, false); if (!pt || fini) return;
        if (!bouge) { if (venait && pt.chez) {
          // Toucher un point déjà posé en pose un autre à côté (« un, deux, trois », du même doigt) ; quand il n'y a plus de place, il s'en va.
          const l = pt.chez.l, libre = reserve.find((x) => x.libre); if (libre && l.points[venait].length < 3) { l.recevoir(pt, venait, l.points[venait].indexOf(pt)); depose(libre, l, venait); } else { l.quitter(pt); pt.rentrer(); bruit("appui-2"); }
        } else { pt.rentrer(); pt.pousse(0, -700, 200); } return; }
        const chezLui = Math.hypot(q.x - pt.maison.x, q.y - pt.maison.y) < 120 && depart.y > 860; const v = chezLui ? null : vise({ x: q.x, y: q.y - leve() }) ?? vise(q); if (v) depose(pt, v.l, v.z); else { pt.rentrer(); bruit("appui-2"); }
      },
    });
    e.apres(() => { suit(); fantomes.remove(); }); return e.attend(p);
  }
}
