/**
 * La bouche en coupe : l'élève déplace lui-même la langue, ou ferme les lèvres, et la lettre qui sort de là s'allume.
 * Les lieux (الروضة الندية شرح متن الجزرية, p. 22-23) : ب, les deux lèvres fermées ; ت, le bout de la langue contre la racine des
 * dents du haut ; ث, le bout de la langue au bord des dents du haut. Aucun son arabe n'est joué : on montre, on ne prononce pas.
 */
import { borne, C, chaque, Etape, promesse, Pt, Ressort, svg } from "./base";
import { arabe, LETTRES, Monde, Nom } from "./scene";
import { bruit, souffle } from "./voix";

const PEAU = "#8A5A3F", CHAIR = "#B77B60", CHAIR_OMBRE = "#A2694F", CREUX = "#3A171C", LANGUE = "#D2727C", LANGUE_LUM = "#E08E96", LEVRE = "#7C443C", LEVRE_BAS = "#99594E";
/** Où se pose le bout de la langue. */
const LIEU: Record<"repos" | "ta" | "tha", Pt> = { repos: { x: 632, y: 536 }, ta: { x: 668, y: 378 }, tha: { x: 762, y: 468 } };
const n1 = (v: number) => Math.round(v * 10) / 10;

/** La langue : sa ligne centrale va de la racine au bout, son épaisseur s'affine, son bout est rond. */
const langue = (x: number, y: number, loin: number) => {
  const p3 = { x: 505 + 0.12 * (x - 632), y: 556 + 0.2 * (y - 536) }, loinDuRepos = Math.min(1, Math.hypot(x - 632, y - 536) / 120), p4 = { x: (p3.x + x) / 2 + 4, y: (p3.y + y) / 2 - 5 - 20 * loinDuRepos };
  const L = [{ x: 430, y: 1080, e: 116 }, { x: 424, y: 800, e: 114 }, { x: 436, y: 632, e: 108 }, { ...p3, e: 82 }, { ...p4, e: 52 }, { x, y, e: 27 - 5 * loin }], haut: Pt[] = [], bas: Pt[] = [], clair: Pt[] = [];
  const cr = (a: number, b: number, c: number, d: number, t: number) => 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t * t * t);
  const S: { x: number; y: number; e: number }[] = []; for (let i = 0; i < L.length - 1; i++) { const a = L[Math.max(0, i - 1)], b = L[i], c = L[i + 1], d = L[Math.min(L.length - 1, i + 2)]; for (let k = 0; k < 7; k++) { const t = k / 7; S.push({ x: cr(a.x, b.x, c.x, d.x, t), y: cr(a.y, b.y, c.y, d.y, t), e: cr(a.e, b.e, c.e, d.e, t) }); } } S.push(L[L.length - 1]);
  S.forEach((q, i) => { const a = S[Math.max(0, i - 1)], b = S[Math.min(S.length - 1, i + 1)], n = Math.hypot(b.x - a.x, b.y - a.y) || 1, nx = (b.y - a.y) / n, ny = -(b.x - a.x) / n; haut.push({ x: q.x + nx * q.e, y: q.y + ny * q.e }); bas.push({ x: q.x - nx * q.e, y: q.y - ny * q.e }); if (i > 12 && i < 31) clair.push({ x: q.x + nx * q.e * 0.66, y: q.y + ny * q.e * 0.66 }); });
  const r = n1(S[S.length - 1].e), pts = (l: Pt[]) => l.map((q) => `${n1(q.x)} ${n1(q.y)}`).join(" L "); const b = [...bas].reverse(); return { bord: `M ${pts(haut)} A ${r} ${r} 0 0 1 ${pts(b)} Z`, reflet: `M ${pts(clair)}` };
};

export class Bouche {
  g: SVGGElement; private tete: SVGPathElement; private creux: SVGPathElement; private langue: SVGPathElement; private reflet: SVGPathElement; private bas: SVGGElement; private haut: SVGPathElement; private anneau: SVGGElement; private doigtLevre: SVGGElement; private air: SVGGElement; private puces = {} as Record<Nom, SVGGElement>; private lieu: SVGCircleElement;
  private lx = new Ressort(LIEU.repos.x, 20, 0.78); private ly = new Ressort(LIEU.repos.y, 20, 0.78); private lev = new Ressort(0, 24, 0.7); private arret: () => void;
  private souffleA = 0; private poufs: { x: number; y: number; t: number; f: number }[] = []; lettre: Nom | null = null; private t = 0;
  constructor(private m: Monde, private e: Etape) {
    const id = "fenetre" + Math.round(Math.random() * 1e6), clair = m.ton === "adulte", fond = m.ton === "enfant" ? C.sol : clair ? "#E4D8F8" : "#3A2467";
    const cp = svg("clipPath", { id }, m.defs); svg("path", { d: "M70 960 V 480 A 430 430 0 0 1 930 480 V 960 Z" }, cp); e.apres(() => { cp.remove(); this.fermer(); });
    this.g = svg("g", { class: "bouche apparait" }, m.corps); const f = svg("g", { "clip-path": `url(#${id})` }, this.g);
    svg("rect", { x: 0, y: 0, width: 1000, height: 1000, fill: fond }, f);
    this.tete = svg("path", { fill: CHAIR, stroke: PEAU, "stroke-width": 26, "stroke-linejoin": "round" }, f);
    svg("path", { d: "M688 306 C 640 262, 560 236, 450 236 C 390 236, 330 250, 296 280 C 340 200, 430 176, 540 180 C 620 184, 672 232, 700 292 Z", fill: CHAIR_OMBRE }, f);
    this.creux = svg("path", { fill: CREUX }, f); this.langue = svg("path", { fill: LANGUE }, f); this.reflet = svg("path", { fill: "none", stroke: LANGUE_LUM, "stroke-width": 9, "stroke-linecap": "round" }, f);
    this.air = svg("g", { fill: "none", stroke: clair ? C.violet : C.blanc, "stroke-width": 9, "stroke-linecap": "round" }, this.g);
    svg("path", { d: "M692 338 C 706 330, 728 332, 740 340 C 746 380, 744 420, 736 440 C 728 450, 716 448, 710 438 C 700 410, 692 372, 692 338 Z", fill: "#FBF8FF" }, f);
    this.bas = svg("g", {}, f); svg("path", { d: "M706 494 C 714 484, 728 486, 734 496 C 742 524, 742 560, 738 596 L 690 596 C 690 556, 696 522, 706 494 Z", fill: "#FBF8FF" }, this.bas);
    svg("path", { d: "M742 512 C 760 494, 792 496, 806 524 C 814 552, 800 582, 762 600 C 746 604, 738 590, 740 560 Z", fill: LEVRE_BAS }, this.bas);
    this.haut = svg("path", { d: "M744 334 C 776 340, 806 366, 810 398 C 812 424, 796 442, 772 440 C 752 438, 744 420, 746 392 Z", fill: LEVRE }, f);
    this.lieu = svg("circle", { r: 30, fill: "none", stroke: C.blanc, "stroke-width": 6, "stroke-dasharray": "4 13", "stroke-linecap": "round", class: "cible", opacity: 0 }, this.g);
    this.anneau = svg("g", { class: "anneau", opacity: 0 }, this.g); svg("circle", { r: 52, fill: "rgba(255,255,255,.18)" }, this.anneau); svg("circle", { r: 27, fill: C.blanc, stroke: C.violet, "stroke-width": 9 }, this.anneau);
    this.doigtLevre = svg("g", { class: "anneau", opacity: 0 }, this.g); svg("circle", { r: 58, fill: "rgba(255,255,255,.18)" }, this.doigtLevre); svg("circle", { r: 27, fill: C.blanc, stroke: C.violet, "stroke-width": 9 }, this.doigtLevre);
    (["ba", "ta", "tha"] as Nom[]).forEach((n, i) => { const p = svg("g", { class: "puce-l", transform: `translate(${[888, 750, 612][i]} 896)` }, this.g); p.innerHTML = `<path d="M-62 64 V -8 A 62 62 0 0 1 62 -8 V 64 Z" fill="${m.theme.carte}"/>${arabe(LETTRES[n].ar, 118, -1, n === "ba" ? 26 : 42, m.theme.surCarte)}`; this.puces[n] = p; });
    this.arret = chaque((_, dt) => this.pas(dt)); this.dessine();
  }
  private pas(dt: number) {
    this.t += dt; this.lx.pas(dt); this.ly.pas(dt); this.lev.pas(dt); this.poufs = this.poufs.filter((p) => (p.t += dt) < 0.6); if (this.lettre === "tha") this.souffleA = Math.min(1, this.souffleA + dt * 4); else this.souffleA = Math.max(0, this.souffleA - dt * 6); this.dessine();
  }
  private dessine() {
    const j = -44 * this.lev.x, b = (y: number, f = 1) => n1(y + j * f), x = this.lx.x, y = this.ly.x;
    this.tete.setAttribute("d", `M-60 -60 L 600 -60 C 640 60, 690 150, 742 196 C 790 236, 836 244, 832 274 C 828 300, 780 300, 748 310 C 742 324, 742 340, 752 350 L 744 440 L 744 ${b(500)} L 744 ${b(596)} C 730 ${b(612)}, 732 ${b(640)}, 752 ${b(668)} C 776 ${b(706)}, 756 ${b(770)}, 690 ${b(790)} C 610 ${b(812, 0.8)}, 540 ${b(816, 0.4)}, 512 860 C 494 900, 490 940, 490 1100 L -60 1100 Z`);
    this.creux.setAttribute("d", `M 772 446 L 712 446 L 690 360 C 640 306, 560 282, 450 280 C 372 280, 322 306, 292 366 C 284 392, 280 416, 268 444 C 262 424, 262 400, 258 380 C 252 356, 246 344, 240 338 L 240 1100 L 330 1100 L 344 800 C 420 ${b(716, 0.5)}, 560 ${b(660, 0.8)}, 692 ${b(596)} L 706 ${b(494)} L 770 ${b(494)} C 794 ${b(484)}, 794 ${b(462, 0.4)}, 772 446 Z`);
    const { bord, reflet } = langue(x, y, borne((x - 632) / 130)); this.langue.setAttribute("d", bord); this.reflet.setAttribute("d", reflet);
    this.bas.setAttribute("transform", `translate(0 ${n1(j)})`); this.haut.setAttribute("transform", `translate(0 ${n1(4 * this.lev.x)})`);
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
  get bout(): Pt { return { x: this.lx.x, y: this.ly.x }; }
  sortir() { this.g.classList.add("disparait"); setTimeout(() => this.fermer(), 320); }
  fermer() { this.arret(); this.g.remove(); }
}
