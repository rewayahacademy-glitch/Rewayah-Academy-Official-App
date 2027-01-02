/**
 * La bouche en coupe : l'élève déplace lui-même la langue, ou ferme les lèvres, et la lettre qui sort de là s'allume.
 * Les lieux (الروضة الندية شرح متن الجزرية, p. 22-23) : ب, les deux lèvres fermées ; ت, le bout de la langue contre la racine des
 * dents du haut ; ث, le bout de la langue au bord des dents du haut. Aucun son arabe n'est joué : on montre, on ne prononce pas.
 */
import { borne, C, chaque, Etape, promesse, Pt, Ressort, svg } from "../../moteur/base";
import { arabeRond, LETTRES, Monde, Nom } from "../../moteur/scene";
import { bruit, souffle } from "../../moteur/voix";

const PEAU = "#8A5A3F", CHAIR = "#C68D72", CHAIR_OMBRE = "#B0775E", OS = "#F0DACB", CREUX = "#4A1A22", FOND = "#66262F", LANGUE = "#DD7782", LANGUE_LUM = "#F0A0A8", LANGUE_OMBRE = "#BF5E6A", LEVRE = "#A65C53", LEVRE_BAS = "#BB6F64", LEVRE_LUM = "#D99A8E", GENCIVE = "#D88A90", DENT = "#FFFDFE", DENT_LOIN = "#E3D9E4", DENT_TRAIT = "#CFC4D6";
/** Où se pose le bout de la langue. */
const LIEU: Record<"repos" | "ta" | "tha", Pt> = { repos: { x: 632, y: 536 }, ta: { x: 668, y: 378 }, tha: { x: 762, y: 468 } };
const n1 = (v: number) => Math.round(v * 10) / 10;

/** La langue : sa ligne centrale va de la racine au bout, son épaisseur s'affine, son bout est rond. */
const langue = (x: number, y: number, loin: number) => {
  const p3 = { x: 505 + 0.12 * (x - 632), y: 556 + 0.2 * (y - 536) }, loinDuRepos = Math.min(1, Math.hypot(x - 632, y - 536) / 120), p4 = { x: (p3.x + x) / 2 + 4, y: (p3.y + y) / 2 - 5 - 20 * loinDuRepos };
  return langueDe([{ x: 430, y: 1080, e: 116 }, { x: 424, y: 800, e: 114 }, { x: 436, y: 632, e: 108 }, { ...p3, e: 82 }, { ...p4, e: 52 }, { x, y, e: 27 - 5 * loin }]);
};
/** La langue, par les points de sa ligne centrale ; `e` : la moitié de son épaisseur. */
export const langueDe = (L: { x: number; y: number; e: number }[]) => {
  const haut: Pt[] = [], bas: Pt[] = [], clair: Pt[] = [];
  const cr = (a: number, b: number, c: number, d: number, t: number) => 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t * t * t);
  const S: { x: number; y: number; e: number }[] = []; for (let i = 0; i < L.length - 1; i++) { const a = L[Math.max(0, i - 1)], b = L[i], c = L[i + 1], d = L[Math.min(L.length - 1, i + 2)]; for (let k = 0; k < 7; k++) { const t = k / 7; S.push({ x: cr(a.x, b.x, c.x, d.x, t), y: cr(a.y, b.y, c.y, d.y, t), e: cr(a.e, b.e, c.e, d.e, t) }); } } S.push(L[L.length - 1]);
  S.forEach((q, i) => { const a = S[Math.max(0, i - 1)], b = S[Math.min(S.length - 1, i + 1)], n = Math.hypot(b.x - a.x, b.y - a.y) || 1, nx = (b.y - a.y) / n, ny = -(b.x - a.x) / n; haut.push({ x: q.x + nx * q.e, y: q.y + ny * q.e }); bas.push({ x: q.x - nx * q.e, y: q.y - ny * q.e }); if (i > 12 && i < 31) clair.push({ x: q.x + nx * q.e * 0.66, y: q.y + ny * q.e * 0.66 }); });
  const r = n1(S[S.length - 1].e), pts = (l: Pt[]) => l.map((q) => `${n1(q.x)} ${n1(q.y)}`).join(" L "); const b = [...bas].reverse(), sous = S.map((q, i) => ({ x: (bas[i].x * 2.4 + q.x) / 3.4, y: (bas[i].y * 2.4 + q.y) / 3.4 })).slice(15);
  // Les petits grains de la langue, sur le dessus.
  const grains = S.map((q, i) => ({ i, x: haut[i].x * 0.86 + q.x * 0.14, y: haut[i].y * 0.86 + q.y * 0.14 })).filter((q) => q.i > 13 && q.i < 33 && q.i % 2 === 0).map((q) => `M${n1(q.x)} ${n1(q.y)} l .1 0`).join(" ");
  return { bord: `M ${pts(haut)} A ${r} ${r} 0 0 1 ${pts(b)} Z`, reflet: `M ${pts(clair)}`, ombre: `M ${pts(sous)} L ${pts([...bas.slice(15)].reverse())} Z`, grains };
};

/** La même bouche, vue de face : `o` l'ouverture, `l` la langue (0 rentrée, 1 derrière les dents du haut, 2 entre les dents), `f` lèvres pressées. */
const deFace = (o: number, l: number, f: number, id: string) => {
  const w = 88 - 6 * f, h = (10 + 92 * o) * (1 - 0.98 * f), a = h * 0.34, b = h * 0.66, hi = -4 - a * 1.25, bi = b * 1.15;
  const haut = `M${n1(-w)} 0 C ${n1(-0.74 * w)} ${n1(-30 - a)}, ${n1(-0.3 * w)} ${n1(-48 - a + 10 * f)}, 0 ${n1(-33 - a + 8 * f)} C ${n1(0.3 * w)} ${n1(-48 - a + 10 * f)}, ${n1(0.74 * w)} ${n1(-30 - a)}, ${n1(w)} 0 C ${n1(0.6 * w)} ${n1(-3 - a * 1.1)}, ${n1(0.25 * w)} ${n1(-6 - a * 1.25)}, 0 ${n1(hi)} C ${n1(-0.25 * w)} ${n1(-6 - a * 1.25)}, ${n1(-0.6 * w)} ${n1(-3 - a * 1.1)}, ${n1(-w)} 0 Z`;
  const bas = `M${n1(-w)} 0 C ${n1(-0.6 * w)} ${n1(b)}, ${n1(-0.25 * w)} ${n1(bi)}, 0 ${n1(bi)} C ${n1(0.25 * w)} ${n1(bi)}, ${n1(0.6 * w)} ${n1(b)}, ${n1(w)} 0 C ${n1(0.78 * w)} ${n1(34 + b)}, ${n1(0.34 * w)} ${n1(54 + b - 10 * f)}, 0 ${n1(54 + b - 10 * f)} C ${n1(-0.34 * w)} ${n1(54 + b - 10 * f)}, ${n1(-0.78 * w)} ${n1(34 + b)}, ${n1(-w)} 0 Z`;
  const dents = (y: number, sens: number, c: string) => [-62, -38, -13, 13, 38, 62].map((x, i) => { const g = [20, 23, 26, 26, 23, 20][i], ht = [26, 31, 35, 35, 31, 26][i]; return `<rect x="${x - g / 2}" y="${n1(sens > 0 ? y : y - ht)}" width="${g}" height="${ht}" rx="6" fill="${c}" stroke="${DENT_TRAIT}" stroke-width="2"/>`; }).join("");
  const lg = l > 1 ? l - 1 : 0, yl = hi + 40 + 10 * lg, tongue = l > 0.05 ? `<ellipse cx="0" cy="${n1(yl + 10 * lg)}" rx="${n1(46 - 4 * lg)}" ry="${n1(20 + 10 * lg)}" fill="${LANGUE}"/><path d="M0 ${n1(yl - 4)} V ${n1(yl + 16 + 14 * lg)}" stroke="${LANGUE_OMBRE}" stroke-width="4" stroke-linecap="round"/><path d="M-24 ${n1(yl + 4 + 12 * lg)} q 24 12 48 0" stroke="${LANGUE_LUM}" stroke-width="5" fill="none" stroke-linecap="round" opacity=".8"/>` : `<ellipse cx="0" cy="${n1(bi + 6)}" rx="50" ry="18" fill="${LANGUE_OMBRE}"/>`;
  const trou = `M${n1(-w)} 0 C ${n1(-0.6 * w)} ${n1(-3 - a * 1.1)}, ${n1(-0.25 * w)} ${n1(-6 - a * 1.25)}, 0 ${n1(hi)} C ${n1(0.25 * w)} ${n1(-6 - a * 1.25)}, ${n1(0.6 * w)} ${n1(-3 - a * 1.1)}, ${n1(w)} 0 C ${n1(0.6 * w)} ${n1(b)}, ${n1(0.25 * w)} ${n1(bi)}, 0 ${n1(bi)} C ${n1(-0.25 * w)} ${n1(bi)}, ${n1(-0.6 * w)} ${n1(b)}, ${n1(-w)} 0 Z`;
  return `<clipPath id="${id}"><path d="${trou}"/></clipPath><path d="M-34 -96 C -30 -82, -12 -78, 0 -84 C 12 -78, 30 -82, 34 -96" fill="none" stroke="#6E432D" stroke-width="7" stroke-linecap="round"/><path d="M-9 -72 L -7 -52 M9 -72 L 7 -52" stroke="#6E432D" stroke-width="5" stroke-linecap="round" opacity=".55"/><path d="M-30 96 q 30 14 60 0" fill="none" stroke="#6E432D" stroke-width="7" stroke-linecap="round" opacity=".6"/><g clip-path="url(#${id})"><path d="${trou}" fill="${CREUX}"/>${l > 1 ? dents(bi + 14, -1, DENT) + tongue + dents(hi - 2, 1, DENT) : tongue + dents(bi + 14, -1, DENT) + dents(hi - 2, 1, DENT)}</g><path d="${haut}" fill="${LEVRE}"/><path d="${bas}" fill="${LEVRE_BAS}"/><path d="M-34 ${n1(26 + b)} q 34 14 68 0" stroke="${LEVRE_LUM}" stroke-width="8" fill="none" stroke-linecap="round" opacity=".75"/>${f > 0.5 ? `<path d="M${n1(-w + 4)} 0 Q 0 9 ${n1(w - 4)} 0" stroke="#5B2B27" stroke-width="5" fill="none" stroke-linecap="round"/>` : ""}`;
};

export class Bouche {
  g: SVGGElement; private tete: SVGPathElement; private creux: SVGPathElement; private langue: SVGPathElement; private reflet: SVGPathElement; private ombre: SVGPathElement; private grains: SVGPathElement; private bas: SVGGElement; private haut: SVGGElement; private face: SVGGElement; private fo = new Ressort(0.34, 18, 0.9); private fl = new Ressort(0, 18, 0.9); private machoire: SVGGElement; private anneau: SVGGElement; private doigtLevre: SVGGElement; private air: SVGGElement; private puces = {} as Record<Nom, SVGGElement>; private lieu: SVGCircleElement;
  private lx = new Ressort(LIEU.repos.x, 20, 0.78); private ly = new Ressort(LIEU.repos.y, 20, 0.78); private lev = new Ressort(0, 24, 0.7); private arret: () => void;
  private vuFace = ""; private nomFace = "face" + Math.round(Math.random() * 1e6); private souffleA = 0; private poufs: { x: number; y: number; t: number; f: number }[] = []; lettre: Nom | null = null; private t = 0;
  constructor(private m: Monde, private e: Etape) {
    const id = "fenetre" + Math.round(Math.random() * 1e6), clair = m.ton === "adulte", fond = m.ton === "enfant" ? C.sol : clair ? "#E4D8F8" : "#3A2467";
    const cp = svg("clipPath", { id }, m.defs); svg("path", { d: "M70 960 V 480 A 430 430 0 0 1 930 480 V 960 Z" }, cp); e.apres(() => { cp.remove(); this.fermer(); });
    this.g = svg("g", { class: "bouche apparait" }, m.corps); const f = svg("g", { "clip-path": `url(#${id})` }, this.g);
    svg("rect", { x: 0, y: 0, width: 1000, height: 1000, fill: fond }, f);
    this.tete = svg("path", { fill: CHAIR, stroke: PEAU, "stroke-width": 26, "stroke-linejoin": "round" }, f);
    // Le nez, le palais (l'os, puis la partie souple et la luette).
    svg("path", { d: "M690 300 C 640 256, 560 230, 456 230 C 396 230, 340 244, 306 270 C 346 190, 434 168, 540 172 C 622 176, 676 226, 704 288 Z", fill: CHAIR_OMBRE }, f); svg("path", { d: "M420 208 C 480 186, 570 190, 630 226 M452 226 C 510 210, 560 212, 604 236", fill: "none", stroke: CHAIR, "stroke-width": 9, "stroke-linecap": "round", opacity: 0.8 }, f);
    this.creux = svg("path", { fill: CREUX }, f); svg("path", { d: "M318 470 C 314 420, 330 350, 380 318 C 440 296, 560 300, 640 356 L 676 470 C 560 520, 420 520, 318 470 Z", fill: FOND, opacity: 0.55 }, f);
    // Les dents de l'autre côté, en retrait : on voit qu'il y en a toute une rangée.
    const rang = (hote: SVGGElement, L: [number, number, number, number, number][], sens: number) => L.forEach(([x, y, l, h2, r]) => svg("path", { d: sens > 0 ? `M${-l / 2} 0 H ${l / 2} V ${h2 * 0.62} C ${l / 2} ${h2}, ${l * 0.18} ${h2 * 1.04}, 0 ${h2 * 0.92} C ${-l * 0.18} ${h2 * 1.04}, ${-l / 2} ${h2}, ${-l / 2} ${h2 * 0.62} Z` : `M${-l / 2} 0 H ${l / 2} V ${-h2 * 0.62} C ${l / 2} ${-h2}, ${l * 0.18} ${-h2 * 1.04}, 0 ${-h2 * 0.92} C ${-l * 0.18} ${-h2 * 1.04}, ${-l / 2} ${-h2}, ${-l / 2} ${-h2 * 0.62} Z`, transform: `translate(${x} ${y}) rotate(${r})`, fill: DENT_LOIN, stroke: DENT_TRAIT, "stroke-width": 3 }, hote));
    svg("path", { d: "M700 330 C 650 296, 580 282, 500 284 L 500 306 C 580 306, 640 318, 690 352 Z", fill: GENCIVE, opacity: 0.85 }, f); rang(f, [[662, 330, 36, 56, 22], [622, 314, 38, 56, 15], [578, 305, 44, 54, 8], [528, 302, 48, 52, 3]], 1);
    svg("path", { d: "M700 330 C 640 274, 560 254, 456 254 C 420 254, 392 258, 366 270", fill: "none", stroke: OS, "stroke-width": 15, "stroke-linecap": "round" }, f); svg("path", { d: "M366 268 C 320 290, 294 340, 284 398 C 280 424, 264 424, 262 400 C 258 340, 290 272, 352 256 Z", fill: "#C9727C" }, f);
    this.machoire = svg("g", {}, f); svg("path", { d: "M700 596 C 650 606, 590 616, 540 630 L 540 654 C 600 640, 650 632, 700 624 Z", fill: GENCIVE, opacity: 0.8 }, this.machoire); rang(this.machoire, [[664, 606, 34, 52, -6], [624, 614, 36, 50, -8], [580, 622, 42, 48, -10]], -1);
    this.langue = svg("path", { fill: LANGUE }, f); this.ombre = svg("path", { fill: LANGUE_OMBRE, opacity: 0.55 }, f); this.reflet = svg("path", { fill: "none", stroke: LANGUE_LUM, "stroke-width": 15, "stroke-linecap": "round", opacity: 0.85 }, f); this.grains = svg("path", { fill: "none", stroke: LANGUE_LUM, "stroke-width": 7, "stroke-linecap": "round", opacity: 0.9 }, f);
    this.air = svg("g", { fill: "none", stroke: clair ? C.violet : C.blanc, "stroke-width": 9, "stroke-linecap": "round" }, this.g);
    // La dent du haut et sa gencive, la lèvre du haut.
    svg("path", { d: "M676 296 C 700 288, 738 298, 748 318 L 744 356 C 728 346, 706 346, 692 356 Z", fill: GENCIVE }, f); svg("path", { d: "M692 340 C 706 332, 730 334, 742 342 C 748 380, 746 420, 738 440 C 730 452, 716 450, 710 438 C 700 410, 692 372, 692 340 Z", fill: DENT, stroke: DENT_TRAIT, "stroke-width": 4 }, f); svg("path", { d: "M728 358 C 732 386, 732 408, 728 426", fill: "none", stroke: DENT_TRAIT, "stroke-width": 6, "stroke-linecap": "round", opacity: 0.7 }, f);
    this.bas = svg("g", {}, f); svg("path", { d: "M688 560 C 704 552, 730 552, 744 562 L 746 612 L 684 616 Z", fill: GENCIVE }, this.bas); svg("path", { d: "M706 496 C 714 485, 729 487, 735 498 C 743 524, 743 552, 739 574 C 726 584, 704 584, 692 574 C 692 546, 697 520, 706 496 Z", fill: DENT, stroke: DENT_TRAIT, "stroke-width": 4 }, this.bas);
    svg("path", { d: "M742 512 C 760 488, 800 488, 818 516 C 832 544, 820 576, 790 594 C 766 606, 744 604, 738 590 Z", fill: LEVRE_BAS }, this.bas); svg("path", { d: "M784 508 C 802 516, 810 534, 805 552", fill: "none", stroke: LEVRE_LUM, "stroke-width": 11, "stroke-linecap": "round", opacity: 0.85 }, this.bas);
    this.haut = svg("g", {}, f); svg("path", { d: "M744 326 C 768 326, 798 344, 812 372 C 824 400, 818 428, 798 438 C 778 447, 754 441, 745 426 Z", fill: LEVRE }, this.haut); svg("path", { d: "M776 352 C 794 364, 802 384, 800 402", fill: "none", stroke: LEVRE_LUM, "stroke-width": 9, "stroke-linecap": "round", opacity: 0.7 }, this.haut);
    // La même bouche, de face, dans son médaillon.
    const md = svg("g", { transform: "translate(206 226)" }, this.g); svg("circle", { r: 152, fill: clair ? "#fff" : m.theme.accent }, md); const mc = svg("clipPath", { id: id + "f" }, m.defs); svg("circle", { r: 140 }, mc); e.apres(() => mc.remove()); const mg = svg("g", { "clip-path": `url(#${id}f)` }, md); svg("circle", { r: 140, fill: "#A06C4E" }, mg); svg("path", { d: "M-150 150 V 40 C -110 96, -60 126, 0 126 C 60 126, 110 96, 150 40 V 150 Z", fill: PEAU, opacity: 0.5 }, mg); this.face = svg("g", { transform: "translate(0 6) scale(1.12)" }, mg);
    this.lieu = svg("circle", { r: 30, fill: "none", stroke: C.blanc, "stroke-width": 6, "stroke-dasharray": "4 13", "stroke-linecap": "round", class: "cible", opacity: 0 }, this.g);
    this.anneau = svg("g", { class: "anneau", opacity: 0 }, this.g); svg("circle", { r: 52, fill: "rgba(255,255,255,.18)" }, this.anneau); svg("circle", { r: 27, fill: C.blanc, stroke: C.violet, "stroke-width": 9 }, this.anneau);
    this.doigtLevre = svg("g", { class: "anneau", opacity: 0 }, this.g); svg("circle", { r: 58, fill: "rgba(255,255,255,.18)" }, this.doigtLevre); svg("circle", { r: 27, fill: C.blanc, stroke: C.violet, "stroke-width": 9 }, this.doigtLevre);
    (["ba", "ta", "tha"] as Nom[]).forEach((n, i) => { const p = svg("g", { class: "puce-l", transform: `translate(${[888, 750, 612][i]} 896)` }, this.g); p.innerHTML = `<path d="M-62 64 V -8 A 62 62 0 0 1 62 -8 V 64 Z" fill="${m.theme.carte}"/>${arabeRond(LETTRES[n].ar, 118, -1, n === "ba" ? 26 : 42, m.theme.surCarte)}`; this.puces[n] = p; });
    this.m.prise(e, { bas: (q) => { const i = [888, 750, 612].findIndex((x) => Math.abs(q.x - x) < 66 && q.y > 822); if (i < 0) return; this.surLettre((["ba", "ta", "tha"] as Nom[])[i]); return true; } });
    this.arret = chaque((_, dt) => this.pas(dt)); this.dessine();
  }
  private pas(dt: number) {
    this.t += dt; this.lx.pas(dt); this.ly.pas(dt); this.lev.pas(dt); this.fo.c = this.lettre === "ba" || this.lev.c > 0.5 ? 0 : this.lettre === "ta" ? 0.42 : this.lettre === "tha" ? 0.5 : 0.36; this.fl.c = this.lettre === "ta" ? 1 : this.lettre === "tha" ? 2 : 0; this.fo.pas(dt); this.fl.pas(dt); this.poufs = this.poufs.filter((p) => (p.t += dt) < 0.6); if (this.lettre === "tha") this.souffleA = Math.min(1, this.souffleA + dt * 4); else this.souffleA = Math.max(0, this.souffleA - dt * 6); this.dessine();
  }
  private dessine() {
    const j = -44 * this.lev.x, b = (y: number, f = 1) => n1(y + j * f), x = this.lx.x, y = this.ly.x;
    this.tete.setAttribute("d", `M-60 -60 L 600 -60 C 640 60, 690 150, 742 196 C 790 236, 836 244, 832 274 C 828 300, 780 300, 748 310 C 742 324, 742 340, 752 350 L 744 440 L 744 ${b(500)} L 744 ${b(596)} C 730 ${b(612)}, 732 ${b(640)}, 752 ${b(668)} C 776 ${b(706)}, 756 ${b(770)}, 690 ${b(790)} C 610 ${b(812, 0.8)}, 540 ${b(816, 0.4)}, 512 860 C 494 900, 490 940, 490 1100 L -60 1100 Z`);
    this.creux.setAttribute("d", `M 772 446 L 712 446 L 690 360 C 640 306, 560 282, 450 280 C 372 280, 322 306, 292 366 C 284 392, 280 416, 268 444 C 262 424, 262 400, 258 380 C 252 356, 246 344, 240 338 L 240 1100 L 330 1100 L 344 800 C 420 ${b(716, 0.5)}, 560 ${b(660, 0.8)}, 692 ${b(596)} L 706 ${b(494)} L 770 ${b(494)} C 794 ${b(484)}, 794 ${b(462, 0.4)}, 772 446 Z`);
    const { bord, reflet, ombre, grains } = langue(x, y, borne((x - 632) / 130)); this.langue.setAttribute("d", bord); this.reflet.setAttribute("d", reflet); this.ombre.setAttribute("d", ombre); this.grains.setAttribute("d", grains);
    const cle = `${this.fo.x.toFixed(2)}|${this.fl.x.toFixed(2)}|${this.lev.x.toFixed(1)}`; if (cle !== this.vuFace) { this.vuFace = cle; this.face.innerHTML = deFace(borne(this.fo.x), Math.max(0, this.fl.x), borne(this.lev.x), this.nomFace); }
    this.bas.setAttribute("transform", `translate(0 ${n1(j)})`); this.machoire.setAttribute("transform", `translate(0 ${n1(j * 0.8)})`); this.haut.setAttribute("transform", `translate(0 ${n1(4 * this.lev.x)})`);
    this.anneau.setAttribute("transform", `translate(${n1(x)} ${n1(y)}) scale(${n1(1 + 0.05 * Math.sin(this.t * 5))})`); this.doigtLevre.setAttribute("transform", `translate(790 ${n1(548 + j)}) scale(${n1(1 + 0.05 * Math.sin(this.t * 5))})`);
    let a = ""; const s = this.souffleA; if (s > 0.02) for (let i = 0; i < 3; i++) { const y0 = 446 + i * 26, d = (this.t * 1.6 + i * 0.33) % 1; a += `<path d="M${n1(822 + d * 90)} ${y0} q 14 -9 28 0 t 28 0" opacity="${(s * Math.sin(Math.PI * d)).toFixed(2)}"/>`; }
    for (const p of this.poufs) { const k = p.t / 0.6; for (let i = -1; i <= 1; i++) a += `<path d="M${n1(p.x + 14 + k * 80)} ${n1(p.y + i * (16 + k * 40))} l ${n1((1 - k) * 34)} ${n1(i * (1 - k) * 14)}" opacity="${(1 - k).toFixed(2)}"/>`; }
    this.air.innerHTML = a;
  }
  private allume(n: Nom | null) {
    if (n === this.lettre) return; this.lettre = n; (Object.keys(this.puces) as Nom[]).forEach((k) => this.puces[k].classList.toggle("oui", k === n));
    if (n) bruit("pose-2"); if (n === "ta") this.poufs.push({ x: 806, y: 462, t: 0, f: 1 }); if (n === "tha") souffle(0.05, 0.5, 2600, 3400);
  }
  /** Montre une lettre tout seul (démonstration, ou aide). */
  montre(n: Nom | null) { if (n === "ba") { this.lev.c = 1; this.lx.c = LIEU.repos.x; this.ly.c = LIEU.repos.y; } else { this.lev.c = 0; const l = LIEU[n ?? "repos"]; this.lx.c = l.x; this.ly.c = l.y; } this.allume(n); }
  /** Attend que l'élève ferme les lèvres, puis les ouvre. */
  levres(): Promise<void> {
    const { p, ok } = promesse(); this.doigtLevre.setAttribute("opacity", "1"); let serre = false;
    const lache = this.m.prise(this.e, { bas: (q) => { if (Math.hypot(q.x - 780, q.y - 500) > 190) return; serre = true; this.lev.c = 1; bruit("appui-1"); this.doigtLevre.setAttribute("opacity", "0"); return true; }, haut: () => { if (!serre) return; serre = false; const ouvre = () => { this.lev.c = 0; this.lev.v -= 14; this.allume("ba"); this.poufs.push({ x: 806, y: 466, t: 0, f: 1 }); bruit("bulle-1", 1.4); lache(); ok(); }; if (this.lev.x < 0.8) setTimeout(ouvre, 170); else ouvre(); } });
    return this.e.attend(p);
  }
  /** Attend que l'élève amène le bout de la langue au bon endroit ; `libre` : il joue, rien n'est attendu. */
  pousser(but: Nom | null, passe?: (n: Nom | null) => void): Promise<void> {
    const { p, ok } = promesse(); this.anneau.setAttribute("opacity", "1"); let tient = false;
    if (but && but !== "ba") { const l = LIEU[but]; this.lieu.setAttribute("cx", String(l.x)); this.lieu.setAttribute("cy", String(l.y)); this.lieu.setAttribute("opacity", "1"); }
    const lache = this.m.prise(this.e, {
      bas: (q) => { if (Math.hypot(q.x - this.lx.x, q.y - this.ly.x) > 170 && Math.hypot(q.x - 780, q.y - 540) < 110 && !but) { this.lev.c = 1; tient = false; this.allume("ba"); setTimeout(() => { this.lev.c = 0; this.poufs.push({ x: 806, y: 466, t: 0, f: 1 }); bruit("bulle-1", 1.2); }, 240); return true; } if (Math.hypot(q.x - this.lx.x, q.y - this.ly.x) > 190) return; tient = true; bruit("appui-1"); return true; },
      bouge: (q) => { if (!tient) return; const t = { x: borne(q.x - 26, 560, 782), y: borne(q.y - 20, 366, 560) }; const aimant = (["ta", "tha"] as const).find((n) => Math.hypot(t.x - LIEU[n].x, t.y - LIEU[n].y) < 40); const c = aimant ? LIEU[aimant] : t; this.lx.c = c.x; this.ly.c = c.y; const avant = this.lettre; this.allume(aimant ?? null); if (aimant !== avant) passe?.(aimant ?? null); if (aimant && aimant === but) { tient = false; this.lieu.setAttribute("opacity", "0"); this.anneau.setAttribute("opacity", "0"); lache(); ok(); } },
      haut: () => { if (tient && !this.lettre) { this.lx.c = LIEU.repos.x; this.ly.c = LIEU.repos.y; } tient = false; },
    });
    return this.e.attend(p);
  }
  /** Où va la langue pour une lettre. */
  lieu_(n: Nom): Pt { return n === "ba" ? { x: 784, y: 508 } : LIEU[n]; }
  /** Toucher la petite carte d'une lettre : on veut l'entendre. */
  surLettre: (n: Nom) => void = () => {};
  /** Sans aide : l'élève place la langue, ou ferme les lèvres, et lâche. Rend la lettre qu'il a faite. */
  essai(): Promise<Nom> {
    // Chaque essai part du repos : une langue restée entre les dents empêcherait de fermer les lèvres.
    this.montre(null); const { p, ok } = promesse<Nom>(); this.anneau.setAttribute("opacity", "1"); this.doigtLevre.setAttribute("opacity", "1"); let tient = false, garde: ReturnType<typeof setTimeout> | null = null;
    const rendre = (n: Nom) => { if (garde) clearTimeout(garde); this.anneau.setAttribute("opacity", "0"); this.doigtLevre.setAttribute("opacity", "0"); lache(); ok(n); };
    const lache = this.m.prise(this.e, {
      bas: (q) => { const levres = Math.hypot(q.x - 792, q.y - 520); if (levres > 90 && Math.hypot(q.x - this.lx.x, q.y - this.ly.x) < 130) { tient = true; bruit("appui-1"); return true; } if (levres < 130) { this.lev.c = 1; this.allume("ba"); bruit("appui-1"); setTimeout(() => { this.lev.c = 0; this.lev.v -= 14; this.poufs.push({ x: 806, y: 466, t: 0, f: 1 }); bruit("bulle-1", 1.3); rendre("ba"); }, 260); return true; } },
      bouge: (q) => { if (!tient) return; const t = { x: borne(q.x - 26, 560, 782), y: borne(q.y - 20, 366, 560) }, a = (["ta", "tha"] as const).find((n) => Math.hypot(t.x - LIEU[n].x, t.y - LIEU[n].y) < 42), c = a ? LIEU[a] : t; this.lx.c = c.x; this.ly.c = c.y; const avant = this.lettre; this.allume(a ?? null); if (a !== avant) { if (garde) clearTimeout(garde); garde = a ? setTimeout(() => { tient = false; rendre(a); }, 620) : null; } },
      haut: () => { if (!tient) return; tient = false; if (this.lettre === "ta" || this.lettre === "tha") rendre(this.lettre); else { this.lx.c = LIEU.repos.x; this.ly.c = LIEU.repos.y; } },
    });
    return this.e.attend(p);
  }
  get bout(): Pt { return { x: this.lx.x, y: this.ly.x }; }
  sortir() { this.g.classList.add("disparait"); setTimeout(() => this.fermer(), 320); }
  fermer() { this.arret(); this.g.remove(); }
}
