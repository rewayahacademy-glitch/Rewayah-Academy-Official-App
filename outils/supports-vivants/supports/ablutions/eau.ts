/**
 * L'eau suit le doigt : là où il passe, la peau est mouillée ; là où il n'est pas passé, elle reste sèche, et on le voit. C'est toute la
 * leçon : « aucun endroit oublié ». Et le miroir, où l'on voit le visage de Sayyid Bilal.
 */
import { h, render } from "preact";
import { borne, calme, chaque, Etape, hasard, promesse, Pt, Ressort, svg } from "../../moteur/base";
import { Presentateur } from "../../moteur/Presentateur";
import { Monde, Ton } from "../../moteur/scene";
import { EXPRESSIONS, NomExpression, Visage } from "../../moteur/visages";
import { bruit, eau as clapotis } from "../../moteur/voix";
import { lavabo as lavaboDessin, poignee, robinet, type Rond } from "./dessins";

export const EAU: Record<Ton, string> = { enfant: "#8FD3FF", adolescent: "#7CC7F7", adulte: "#6DBCF0" };
export const METAL: Record<Ton, { metal: string; ombre: string; clair: string }> = { enfant: { metal: "#DCCAFD", ombre: "#A989E6", clair: "#F3ECFF" }, adolescent: { metal: "#BA98FB", ombre: "#8257D6", clair: "#DCCAFD" }, adulte: { metal: "#CDB9F2", ombre: "#A78BDD", clair: "#FFFFFF" } };
export type Zone = { peau: string; dedans: (x: number, y: number) => boolean; boite: [number, number, number, number]; pieges: Record<string, Rond> };
let numero = 0;

/** Une goutte qui tombe. */
export const goutte = (m: Monde, p: Pt, c: string, vx = hasard(-90, 90), vy = hasard(-120, 40), r = hasard(6, 12)) => {
  if (calme) return; const g = svg("path", { d: `M0 ${-r * 1.5} C ${r * 0.9} ${-r * 0.4}, ${r} ${r * 0.2}, ${r} ${r * 0.5} A ${r} ${r} 0 1 1 ${-r} ${r * 0.5} C ${-r} ${r * 0.2}, ${-r * 0.9} ${-r * 0.4}, 0 ${-r * 1.5} Z`, fill: c }, m.devant); let { x, y } = p, v = vy;
  const f = chaque((_, dt) => { v += 2300 * dt; x += vx * dt; y += v * dt; g.setAttribute("transform", `translate(${x.toFixed(1)} ${y.toFixed(1)})`); if (y > 915) { f(); g.remove(); } });
};

export class Eau {
  private points: { x: number; y: number; m: boolean; p: string }[] = []; private trait: SVGPathElement; private bulles: SVGGElement; private plein: SVGGElement; private trou: SVGCircleElement; private g: SVGGElement; private c: string; private d = ""; private dernier: Pt | null = null; private bruitA = 0;
  /** Ce qu'on lave répond au doigt : il glisse et penche un peu avec lui, puis revient. Et sous le doigt, on voit l'endroit exact que l'eau touche. */
  private elan = { x: new Ressort(0, 17, 0.5), y: new Ressort(0, 17, 0.5), r: new Ressort(0, 15, 0.55) }; private halo: SVGCircleElement; private appel: SVGRectElement;
  /** `fixe` : le dessin a sa propre façon de répondre (le visage tourne tout seul). */
  constructor(private m: Monde, private e: Etape, private z: Zone, hote: SVGGElement, fixe = false) {
    const id = "eau" + ++numero, [x0, y0, x1, y1] = z.boite; this.c = EAU[m.ton]; (globalThis as any).__eau = z.boite;
    for (let y = y0; y <= y1; y += 32) for (let x = x0; x <= x1; x += 32) if (z.dedans(x, y)) this.points.push({ x, y, m: false, p: Object.keys(z.pieges).find((k) => Math.hypot(z.pieges[k].x - x, z.pieges[k].y - y) < z.pieges[k].r * 0.86) ?? "" });
    const ma = svg("mask", { id: id + "m", maskUnits: "userSpaceOnUse", x: 0, y: 0, width: 1000, height: 1000 }, m.defs); svg("rect", { width: 1000, height: 1000, fill: "#fff" }, ma); this.trou = svg("circle", { r: 0, fill: "#000" }, ma); e.apres(() => ma.remove());
    // Une découpe ne connaît pas les groupes imbriqués : la forme de la peau sert donc de masque, elle accepte tout.
    const peau = svg("mask", { id, maskUnits: "userSpaceOnUse", x: 0, y: 0, width: 1000, height: 1000 }, m.defs); peau.innerHTML = `<g fill="#fff">${z.peau}</g>`; e.apres(() => peau.remove());
    this.g = svg("g", { mask: `url(#${id})` }, hote);
    // Avant le premier toucher, l'endroit à laver s'éclaire doucement : on sait où poser le doigt.
    this.appel = svg("rect", { width: 1000, height: 1000, fill: "#fff", class: "appel-z" }, this.g); this.halo = svg("circle", { r: 66, fill: this.c, "fill-opacity": 0.26, stroke: "#fff", "stroke-width": 7, class: "halo" }, m.devant); const E = this.elan, cx = (x0 + x1) / 2, cy = (y0 + y1) / 2;
    if (!fixe && !calme) { const f = chaque((_, dt) => { const a = E.x.x, b = E.y.x, r = E.r.x; E.x.pas(dt); E.y.pas(dt); E.r.pas(dt); if (a !== E.x.x || b !== E.y.x || r !== E.r.x) hote.setAttribute("transform", `translate(${E.x.x.toFixed(2)} ${E.y.x.toFixed(2)}) rotate(${E.r.x.toFixed(3)} ${cx} ${cy})`); }); e.apres(f); } e.apres(() => this.halo.remove());
    this.trait = svg("path", { fill: "none", stroke: this.c, "stroke-linecap": "round", "stroke-linejoin": "round", opacity: 0.55 }, this.g); this.bulles = svg("g", { fill: "#fff" }, this.g);
    // Une peau mouillée garde sa couleur : un voile d'eau léger, des filets qui coulent, des gouttes qui brillent.
    this.plein = svg("g", { class: "nappe", opacity: 0, mask: `url(#${id}m)` }, this.g); let brille = ""; const libres = this.points.filter((_, i) => i % 5 === 2); libres.forEach((p, i) => { const r = 5 + ((i * 7) % 9), x = p.x + ((i * 13) % 17) - 8, y = p.y + ((i * 11) % 15) - 7; brille += `<path d="M${x} ${y - r * 1.5} C ${x + r * 0.9} ${y - r * 0.4}, ${x + r} ${y + r * 0.2}, ${x + r} ${y + r * 0.5} A ${r} ${r} 0 1 1 ${x - r} ${y + r * 0.5} C ${x - r} ${y + r * 0.2}, ${x - r * 0.9} ${y - r * 0.4}, ${x} ${y - r * 1.5} Z" fill="${i % 3 ? "#fff" : this.c}" opacity="${i % 2 ? 0.95 : 0.75}"/>`; });
    this.plein.innerHTML = `<rect width="1000" height="1000" fill="${this.c}" opacity=".15"/>` + Array.from({ length: 11 }, (_, i) => `<path class="filet-eau" style="animation-delay:${-i * 0.37}s" d="M${60 + i * 88} -120 q 18 60 0 120 t 0 120" stroke="${i % 2 ? "#fff" : this.c}" stroke-width="${i % 2 ? 11 : 20}" stroke-linecap="round" fill="none" opacity=".75"/>`).join("") + brille;
  }
  private trace(q: Pt, r: number) { this.d += this.dernier ? ` L ${q.x.toFixed(0)} ${q.y.toFixed(0)}` : ` M ${q.x.toFixed(0)} ${q.y.toFixed(0)} l 0.1 0`; this.trait.setAttribute("d", this.d); this.trait.setAttribute("stroke-width", String(r * 2));
    // Quelques bulles, posées au hasard sous le doigt : l'eau brille, sans rayures.
    if (this.bulles.childElementCount < 70) for (let i = 0; i < 2; i++) svg("circle", { cx: (q.x + hasard(-r, r) * 0.8).toFixed(0), cy: (q.y + hasard(-r, r) * 0.8).toFixed(0), r: hasard(3, 9).toFixed(1), opacity: hasard(0.5, 0.95).toFixed(2) }, this.bulles); }
  /** Le doigt est là : le membre va un peu vers lui. */
  private suit(q: Pt | null, r = 66) { const [x0, y0, x1, y1] = this.z.boite, E = this.elan; if (!q) { E.x.c = E.y.c = E.r.c = 0; this.halo.classList.remove("la"); return; } this.appel.classList.add("vu"); this.halo.classList.add("la"); this.halo.setAttribute("cx", q.x.toFixed(0)); this.halo.setAttribute("cy", q.y.toFixed(0)); this.halo.setAttribute("r", String(r)); E.x.c = borne((q.x - (x0 + x1) / 2) * 0.05, -20, 20); E.y.c = borne((q.y - (y0 + y1) / 2) * 0.03, -14, 14); E.r.c = borne((q.x - (x0 + x1) / 2) * 0.007, -2.2, 2.2); }
  private passe(q: Pt, r: number) {
    const a = this.dernier, n = a ? Math.max(1, Math.ceil(Math.hypot(q.x - a.x, q.y - a.y) / 26)) : 1; if (a && Math.hypot(q.x - a.x, q.y - a.y) < 11) return false;
    for (let k = 1; k <= n; k++) { const x = a ? a.x + ((q.x - a.x) * k) / n : q.x, y = a ? a.y + ((q.y - a.y) * k) / n : q.y; for (const p of this.points) if (!p.m && Math.hypot(p.x - x, p.y - y) < r) p.m = true; }
    this.trace(q, r); this.dernier = q; const t = performance.now(); if (t - this.bruitA > 150) { this.bruitA = t; clapotis(0.34); goutte(this.m, q, this.c); goutte(this.m, { x: q.x + 20, y: q.y + 10 }, this.c); } return true;
  }
  /** Un passage : l'élève frotte. Rend vrai s'il a pensé tout seul à l'endroit qu'on oublie. */
  passer(o: { r?: number; seuil?: number; piege?: string; oubli?: () => void; frotte?: (p: Pt) => void; /** Il faut lever le doigt entre deux passages : c'est lui qui compte. */ leve?: boolean } = {}): Promise<boolean> {
    const { p, ok } = promesse<boolean>(), r = o.r ?? 66, seuil = o.seuil ?? 0.88, libres = this.points.filter((x) => !o.piege || x.p !== o.piege), piege = o.piege ? this.points.filter((x) => x.p === o.piege) : [], rond = o.piege ? this.z.pieges[o.piege] : null; let reste = false, tient = false; this.effacer(false);
    const juste = (L: typeof libres) => (L.length ? L.filter((x) => x.m).length / L.length : 1);
    const fini = (seul: boolean) => { lache(); this.suit(null); this.trou.setAttribute("r", "0"); this.plein.setAttribute("opacity", "1"); this.trait.setAttribute("d", ""); indice?.remove(); ok(seul); };
    let indice: SVGCircleElement | null = null, sursis: ReturnType<typeof setTimeout> | undefined, clos = false; this.e.apres(() => { clearTimeout(sursis); indice?.remove(); });
    /** Il reste l'endroit qu'on oublie : on ne le dit que lorsque l'élève a fini son geste, jamais pendant qu'il y va. */
    const oublie = () => {
      if (clos || reste || !rond || juste(piege) >= 0.5) return; reste = true; this.trou.setAttribute("cx", String(rond.x)); this.trou.setAttribute("cy", String(rond.y)); this.trou.setAttribute("r", String(rond.r)); this.plein.setAttribute("opacity", "1"); this.d = ""; this.dernier = null; piege.forEach((x) => (x.m = false));
      sursis = setTimeout(() => { if (this.e.vivante && !clos) indice = svg("circle", { cx: rond.x, cy: rond.y, r: rond.r, class: "cible", fill: "none", stroke: "#fff", "stroke-width": 8, "stroke-dasharray": "5 17", "stroke-linecap": "round" }, this.m.devant); }, 5200); o.oubli?.();
    };
    const juge = () => {
      if (clos) return; if (reste) { if (juste(piege) > 0.5) { clos = true; clearTimeout(sursis); fini(false); } return; } if (juste(libres) < seuil) return;
      if (!rond || juste(piege) >= 0.5) { clos = true; clearTimeout(sursis); fini(true); return; } if (!sursis) sursis = setTimeout(oublie, 1700);
    };
    const geste = { bas: (q: Pt) => { tient = true; this.dernier = null; this.suit(q, r); if (this.passe(q, r)) { bruit("appui-1", 0.6); o.frotte?.(q); juge(); } return true; }, bouge: (q: Pt) => { if (!tient) return; this.suit(q, r); if (this.passe(q, r)) { o.frotte?.(q); juge(); } }, haut: () => { tient = false; this.dernier = null; this.suit(null); if (sursis && !reste && !clos) { clearTimeout(sursis); sursis = setTimeout(oublie, 380); } } }, lache = this.m.prise(this.e, geste);
    if (!o.leve) this.m.adopter(geste); return this.e.attend(p);
  }
  /** L'eau s'égoutte : la peau est prête pour un autre passage. */
  effacer(gouttes = true) { this.points.forEach((p) => (p.m = false)); this.d = ""; this.dernier = null; this.trait.setAttribute("d", ""); this.bulles.textContent = ""; this.plein.setAttribute("opacity", "0"); this.trou.setAttribute("r", "0"); if (gouttes) { const [x0, , x1, y1] = this.z.boite; for (let i = 0; i < 7; i++) goutte(this.m, { x: hasard(x0 + 40, x1 - 40), y: y1 - hasard(40, 260) }, this.c); } }
  /** Tout est mouillé d'un coup (la planche de l'enseignant). */
  inonder() { this.appel.classList.add("vu"); this.plein.setAttribute("opacity", "1"); }
  /** Des endroits à frotter, pour la main qui montre. */
  chemin(): Pt[] { const [x0, y0, x1, y1] = this.z.boite, L: Pt[] = []; for (let i = 0; i < 5; i++) { const y = y0 + ((y1 - y0) * (i + 0.7)) / 5.4, D = this.points.filter((p) => Math.abs(p.y - y) < 20 && p.x < (x0 + x1) / 2 + 260); if (!D.length) continue; const a = D[0], b = D.find((p) => p.x > a.x + 110) ?? D[D.length - 1]; L.push(i % 2 ? b : a, i % 2 ? a : b); } return L.slice(0, 7); }
}

// ───────── Trois gouttes : le nombre de fois ─────────
export const compteur = (m: Monde, n = 3, x = 890, y = 84) => { const c = EAU[m.ton], trait = m.ton === "adulte" ? "#5B4B7A" : "#fff", d = "M0 -34 C 20 -8, 26 4, 26 14 A 26 26 0 1 1 -26 14 C -26 4, -20 -8, 0 -34 Z", g = svg("g", {}, m.devant), L = Array.from({ length: n }, (_, i) => { const q = svg("g", { transform: `translate(${x - i * 74} ${y})` }, g); svg("path", { d, fill: "none", stroke: trait, "stroke-width": 6, opacity: 0.75 }, q); return svg("path", { d, fill: c, class: "goutte-c", stroke: trait, "stroke-width": 6 }, q); }); return { met: (k: number) => L.forEach((p, i) => p.classList.toggle("pleine", i < k)), oter: () => g.remove() }; };

// ───────── Le filet d'eau ─────────
export class Filet {
  private g: SVGGElement; private a: SVGPathElement; private b: SVGPathElement; private l = new Ressort(0, 12, 0.9); private arret: () => void; private t = 0;
  constructor(private m: Monde, private x: number, private y0: number, private y1: number, plan?: SVGGElement) { this.g = svg("g", {}, plan ?? m.arriere); this.a = svg("path", { fill: EAU[m.ton], opacity: 0.86 }, this.g); this.b = svg("path", { stroke: "#fff", "stroke-width": 6, "stroke-linecap": "round", opacity: 0.6, "stroke-dasharray": "46 58", fill: "none" }, this.g); this.arret = chaque((_, dt) => { this.t += dt; const L = Math.max(0, this.l.pas(dt)), v = Math.sin(this.t * 13) * 1.6; this.a.setAttribute("d", L < 0.6 ? "" : `M${x - L} ${y0} C ${x - L + v} ${y0 + 160}, ${x - L * 0.8 - v} ${y1 - 160}, ${x - L * 0.9} ${y1} L ${x + L * 0.9} ${y1} C ${x + L * 0.8 + v} ${y1 - 160}, ${x + L - v} ${y0 + 160}, ${x + L} ${y0} Z`); this.b.setAttribute("d", L < 5 ? "" : `M${x - L * 0.25} ${y0 + 12} V ${y1 - 10}`); this.b.setAttribute("stroke-dashoffset", (-this.t * 620).toFixed(0)); if (L > 7 && Math.random() < dt * 9) goutte(this.m, { x: x + hasard(-L, L), y: y1 - 14 }, EAU[m.ton], hasard(-190, 190), hasard(-420, -180), hasard(4, 8)); }); }
  ouvrir(l: number) { this.l.c = l; }
  fermer() { this.arret(); this.g.remove(); }
}

// ───────── Le miroir ─────────
const LARGE = 112, demi = (Y: number) => { const y = borne(Y, -160, 172); return y < -10 ? LARGE * Math.pow(Math.max(0, 1 - Math.pow((-10 - y) / 150, 2.5)), 0.4) : LARGE * Math.pow(Math.max(0, 1 - Math.pow((y + 10) / 182, 3)), 1 / 3); };
export class Miroir {
  g: SVGGElement; lunettes = true; calotte = true; joues = { cote: 0, k: new Ressort(0, 14, 0.7) }; private vis = {} as Record<keyof Visage, Ressort>; ouvre = new Ressort(0, 18, 0.9); private dedans: SVGGElement; private arret: () => void; private n = 0; private t = 0; penche = new Ressort(0, 10, 0.8); lacet = new Ressort(0, 9, 0.9); tangage = new Ressort(0, 9, 0.9); secousse = new Ressort(0, 30, 0.35);
  constructor(m: Monde, e: Etape, public k = 1.9, public cy = 520, cadre = true) {
    const id = "mir" + ++numero, M = METAL[m.ton], d = "M112 966 V 470 A 388 388 0 0 1 888 470 V 966 Z", cp = svg("clipPath", { id }, m.defs); svg("path", { d }, cp); this.g = svg("g", { class: "apparait" }, m.corps); if (cadre) svg("path", { d, fill: m.ton === "adulte" ? "#E9DDFB" : m.ton === "enfant" ? "#7443D6" : "#2C1A4B", stroke: M.metal, "stroke-width": 26 }, this.g);
    const f = svg("g", { "clip-path": `url(#${id})` }, this.g); this.dedans = svg("g", {}, f); if (cadre) svg("path", { d: "M176 470 A 324 324 0 0 1 330 194", fill: "none", stroke: "#fff", "stroke-width": 16, "stroke-linecap": "round", opacity: 0.22 }, this.g);
    (Object.keys(EXPRESSIONS.tendre) as (keyof Visage)[]).forEach((c) => (this.vis[c] = new Ressort(EXPRESSIONS.tendre[c], 13, 0.9)));
    this.arret = chaque((_, dt) => { this.t += dt; Object.values(this.vis).forEach((r) => r.pas(dt)); [this.joues.k, this.ouvre, this.penche, this.lacet, this.tangage, this.secousse].forEach((r) => r.pas(dt)); if (this.n++ % 2) return; this.dessine(); }); this.dessine(); e.apres(() => { cp.remove(); this.fermer(); });
  }
  visage(n: NomExpression, plus: Partial<Visage> = {}) { const v = { ...EXPRESSIONS[n], ...plus }; (Object.keys(v) as (keyof Visage)[]).forEach((c) => (this.vis[c].c = v[c])); }
  private dessine() {
    const k = this.k, v = {} as Visage; (Object.keys(this.vis) as (keyof Visage)[]).forEach((c) => (v[c] = this.vis[c].x)); this.dedans.setAttribute("transform", `translate(${(500 - 300 * k + this.secousse.x).toFixed(1)} ${(this.cy - 322 * k).toFixed(1)})`); const j = borne(this.joues.k.x);
    render(h(Presentateur as any, { qui: "b", x: 300 * k, y: 760 * k, taille: 760 * k, t: this.t, lacet: this.lacet.x, tangage: this.tangage.x, roulis: this.penche.x, regard: { x: 0, y: 0 }, visage: v, bouche: { ouvre: borne(this.ouvre.x), large: j > 0.1 ? 0.7 : 1, ferme: j > 0.1 ? 1 : 0 }, force: 0, ecoute: 0, lunettes: this.lunettes, calotte: this.calotte, joues: j > 0.02 ? { cote: this.joues.cote, k: j } : undefined }), this.dedans);
  }
  /** Un point du visage (le milieu des oreilles est à 0, 0) dans la scène. */
  point(X: number, Y: number): Pt { return { x: 500 + X * this.k, y: this.cy + Y * this.k }; }
  /** Le visage à laver : du bord de la calotte au menton, d'une oreille à l'autre. */
  zone(): Zone {
    const B: Pt[] = [], haut = -84; for (let Y = haut; Y <= 171; Y += 8) B.push({ x: demi(Y), y: Y }); const p = (q: Pt, c: number) => { const r = this.point(q.x * c, q.y); return `${r.x.toFixed(1)} ${r.y.toFixed(1)}`; }, d = `M ${B.map((q) => p(q, 1)).join(" L ")} L ${[...B].reverse().map((q) => p(q, -1)).join(" L ")} Z`, a = this.point(-112, haut), b = this.point(112, 172), g = this.point(-88, 14);
    return { peau: `<path d="${d}"/>`, dedans: (x, y) => { const X = (x - 500) / this.k, Y = (y - this.cy) / this.k; return Y > haut + 5 && Y < 166 && Math.abs(X) < demi(Y) - 5; }, boite: [a.x, a.y, b.x, b.y], pieges: { cote: { x: g.x, y: g.y, r: 62 } } };
  }
  fermer() { this.arret(); this.g.remove(); }
}
/** Le lavabo, sans bruit, pour la planche de l'enseignant. */
export const lavaboPlanche = (m: Monde, e: Etape, x: number, y1: number) => { const M = METAL[m.ton], g = (s: string) => { const n = svg("g", {}, m.arriere); n.innerHTML = s; return n; }; g(lavaboDessin(M, EAU[m.ton])); const f = new Filet(m, x, 116, y1, m.arriere); g(`<g transform="translate(${x - 500} 0)">${robinet(M)}</g><g transform="translate(${x + 128} 70)">${poignee(M)}</g>`); e.apres(() => f.fermer()); return f; };
