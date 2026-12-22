/**
 * Sayyid Bilal et Sayyida Khadija sur la page : leurs arches, leur jeu, leur parole et la bulle de celui qui parle.
 * Ils se répondent avec les mêmes voix et les mêmes visages que dans les vidéos ; en plus, ici, ils regardent le doigt de l'élève.
 */
import { h, render } from "preact";
import { borne, C, chaque, el, Etape, jetons, maintenant, mix, nu, promesse, Pt, Ressort } from "./base";
import { Presentateur } from "./Presentateur";
import { Bouche, EXPRESSIONS, NomExpression, NomGeste, Qui, Visage } from "./visages";
import { Lecture, lire, Mesure, Piste } from "./voix";

export type Replique = { id: string; qui: Qui; texte: string; dit?: string; s?: string; e?: string; g?: string; ge?: string; ar?: string };
export type Cadre = "bas" | "gros-b" | "gros-k" | "sortis" | "bas-loin";
/** Ce que la page laisse de place : la scène (carrée), la bulle, les personnages. */
export type Plan = { l: number; h: number; large: boolean; scene: { x: number; y: number; c: number }; bulle: { y: number; h: number; l: number } };

const FORMES: Record<string, Bouche> = {
  X: { ouvre: 0, large: 1, ferme: 0 }, M: { ouvre: 0, large: 0.96, ferme: 1 }, F: { ouvre: 0.12, large: 1.02, ferme: 0.7 }, A: { ouvre: 0.92, large: 1.02, ferme: 0 },
  E: { ouvre: 0.52, large: 1.1, ferme: 0 }, I: { ouvre: 0.28, large: 1.25, ferme: 0 }, O: { ouvre: 0.62, large: 0.68, ferme: 0 }, U: { ouvre: 0.34, large: 0.46, ferme: 0 }, S: { ouvre: 0.2, large: 1.08, ferme: 0 },
};
const FERMEE: Bouche = { ouvre: 0, large: 1, ferme: 0 };
/** La bouche, lissée sur cinq images (même calcul que les vidéos). */
const boucheDe = (m: Mesure, t: number): Bouche => {
  const f0 = Math.round(t * 30), r = { ouvre: 0, large: 0, ferme: 0 }; let somme = 0;
  for (let d = -2; d <= 2; d++) {
    const c = m.l[f0 + d] ?? "X", v = FORMES[c] ?? FORMES.X, p = [0.4, 0.85, 1, 0.85, 0.4][d + 2] * (c === "M" || c === "F" ? 1.7 : 1), vol = c === "M" || c === "X" ? 1 : 0.45 + 0.55 * (Number(m.f[f0 + d] ?? 5) / 9);
    r.ouvre += p * v.ouvre * vol; r.large += p * v.large; r.ferme += p * v.ferme; somme += p;
  }
  return { ouvre: r.ouvre / somme, large: r.large / somme, ferme: r.ferme / somme };
};
const forceDe = (m: Mesure, t: number) => { let v = 0; const f0 = Math.round(t * 30); for (let d = -3; d <= 3; d++) v += Number(m.f[f0 + d] ?? 0) / 9; return v / 7; };

const CLES = Object.keys(EXPRESSIONS.neutre) as (keyof Visage)[];
type Vers = "toi" | "autre" | "scene" | Pt;

export class Acteur {
  racine = el("div", "acteur"); arche = el("div", "arche"); arc = el("div", "arc"); corps = el("div", "corps");
  x = new Ressort(0, 12, 0.9); y = new Ressort(0, 12, 0.9); taille = new Ressort(300, 12, 0.9);
  private vis = {} as Record<keyof Visage, Ressort>;
  private lacet = new Ressort(0, 11, 0.86); private tangage = new Ressort(0, 11, 0.86); private roulis = new Ressort(0, 9, 0.9); private penche = new Ressort(0, 8, 1); private ecoute = new Ressort(0, 9, 1);
  private rx = new Ressort(0, 26, 1); private ry = new Ressort(0, 26, 1); langue = new Ressort(0, 16, 0.8); private kg = new Ressort(0, 13, 0.82);
  private geste: NomGeste | null = null; private saut = new Ressort(0, 22, 0.42);
  vers: Vers = "toi"; parole: { m: Mesure; l: Lecture } | null = null; bouche: Bouche = FERMEE; private force = 0; private n = 0;
  constructor(public qui: Qui, private troupe: Troupe) {
    CLES.forEach((c) => (this.vis[c] = new Ressort(EXPRESSIONS.tendre[c], 15, 0.9)));
    this.arche.style.background = qui === "b" ? C.archeB : C.archeK; this.racine.dataset.qui = qui; this.racine.append(this.arc, this.arche, this.corps);
  }
  visage(nom: NomExpression) { const v = EXPRESSIONS[nom] ?? EXPRESSIONS.tendre; CLES.forEach((c) => (this.vis[c].c = v[c])); }
  mains(nom: NomGeste | null) { if (nom) { this.geste = nom; this.kg.c = 1; } else this.kg.c = 0; }
  ecouter(oui: boolean) { this.ecoute.c = oui ? 1 : 0; }
  pencher(k: number) { this.penche.c = k * (this.qui === "k" ? 4 : -4); }
  hocher(k: number) { this.roulis.c = k; }
  sursaute(force = 1) { this.saut.v += 260 * force; }
  tete(): Pt { const k = this.taille.x / 760; return { x: this.x.x, y: this.y.x - 438 * k }; }
  /** Où va le regard : la personne, l'autre, la scène, ou un point (le doigt). */
  private viser(dt: number) {
    const T = this.troupe, sens = this.qui === "k" ? 1 : -1, t = this.tete(), k = this.taille.x;
    let l = 0.07 * sens, g = 0, rx = 0, ry = 0;
    const cible = this.vers === "autre" ? T.a[this.qui === "k" ? "b" : "k"].tete() : this.vers === "scene" ? { x: T.plan.scene.x + T.plan.scene.c / 2, y: T.plan.scene.y + T.plan.scene.c * 0.5 } : this.vers === "toi" ? null : this.vers;
    if (cible) {
      const dx = (cible.x - t.x) / (k * 0.85), dy = (t.y - cible.y) / (k * 0.95);
      l = borne(dx * 0.75, -0.78, 0.78); g = borne(dy * 0.55, -0.45, 0.62); rx = borne(dx * 0.55, -0.85, 0.85); ry = borne(dy * 0.6, -0.8, 0.8);
    }
    this.lacet.c = l; this.tangage.c = g; this.rx.c = rx; this.ry.c = ry;
    this.lacet.pas(dt); this.tangage.pas(dt); this.rx.pas(dt); this.ry.pas(dt);
  }
  pas(t: number, dt: number) {
    this.x.pas(dt); this.y.pas(dt); this.taille.pas(dt); this.viser(dt); this.saut.pas(dt);
    [this.roulis, this.penche, this.ecoute, this.langue, this.kg].forEach((r) => r.pas(dt)); CLES.forEach((c) => this.vis[c].pas(dt));
    if (this.kg.c === 0 && this.kg.x < 0.01) this.geste = null;
    const tp = this.parole ? this.parole.l.temps() : -1;
    this.bouche = this.parole ? boucheDe(this.parole.m, tp) : FERMEE; this.force = this.parole ? forceDe(this.parole.m, tp) : Math.max(0, this.force - dt * 5);
    // Quand rien ne bouge, une image sur trois suffit (petit téléphone).
    this.n++; if (!this.parole && !this.geste && this.taille.v === 0 && this.x.v === 0 && this.langue.x === this.langue.c && this.saut.v === 0 && this.n % 3 && this.vers !== "scene" && typeof this.vers === "string") return;
    const taille = this.taille.x, k = taille / 760, x = this.x.x, y = this.y.x, haut = y - 750 * k, r = 235 * k, dehors = haut > this.troupe.plan.h + 20;
    this.racine.style.visibility = dehors ? "hidden" : "visible"; if (dehors) return;
    const a = this.arche.style; a.transform = `translate(${(x - r).toFixed(1)}px,${haut.toFixed(1)}px)`; a.width = `${(2 * r).toFixed(1)}px`; a.height = `${Math.max(2 * r, this.troupe.plan.h - haut + 40).toFixed(1)}px`; a.borderRadius = `${r.toFixed(1)}px ${r.toFixed(1)}px 0 0`;
    const e = this.arc.style, ra = r + 30 * k; e.transform = `translate(${(x - ra).toFixed(1)}px,${(haut + r - ra).toFixed(1)}px) rotate(${this.qui === "k" ? 38 : -38}deg)`; e.width = e.height = `${(2 * ra).toFixed(1)}px`; e.borderWidth = `${(9 * k).toFixed(1)}px`;
    const visage = {} as Visage; CLES.forEach((c) => (visage[c] = this.vis[c].x)); if (this.langue.x > 0.05) visage.dents = Math.max(visage.dents, borne(this.langue.x));
    render(h(Presentateur as any, {
      qui: this.qui, x, y: y - this.saut.x * k, taille, t: t + (this.qui === "k" ? 40 : 0), lacet: this.lacet.x, tangage: this.tangage.x, roulis: this.roulis.x, regard: { x: this.rx.x, y: this.ry.x }, visage,
      bouche: this.langue.x > 0.05 ? { ouvre: mix(this.bouche.ouvre, 0.42, this.langue.x), large: mix(this.bouche.large, 1, this.langue.x), ferme: this.bouche.ferme * (1 - this.langue.x) } : this.bouche,
      force: this.force, ecoute: this.ecoute.x, penche: this.penche.x, langue: borne(this.langue.x), geste: this.geste ? { nom: this.geste, k: borne(this.kg.x) } : undefined,
    }), this.corps);
  }
}

type Cle = [number, () => void];
export class Troupe {
  a: Record<Qui, Acteur>; calque = el("div", "troupe"); bulle = el("button", "bulle"); private corpsBulle = el("span", "dit"); private arabe = el("span", "arabe"); private pointe = el("span", "pointe");
  plan: Plan = { l: 390, h: 760, large: false, scene: { x: 0, y: 50, c: 380 }, bulle: { y: 430, h: 90, l: 360 } };
  cadre: Cadre = "sortis"; parleur: Qui = "k"; repliques: Record<string, Replique> = {}; piste: Piste = { fichier: "", repliques: {} };
  private mots: HTMLElement[] = []; private temps: [number, number][] = []; private cles: Cle[] = []; private en: { l: Lecture; qui: Qui } | null = null; private courant = -1; private doigt: Pt | null = null; private doigtA = 0;
  passer: () => void = () => {};
  constructor(hote: HTMLElement) {
    this.a = { k: new Acteur("k", this), b: new Acteur("b", this) }; this.calque.append(this.a.k.racine, this.a.b.racine);
    this.bulle.type = "button"; this.bulle.hidden = true; this.bulle.setAttribute("aria-live", "polite"); this.arabe.lang = "ar"; this.bulle.append(this.corpsBulle, this.arabe, this.pointe); this.bulle.title = "Toucher pour passer";
    this.bulle.addEventListener("click", () => this.taire()); hote.append(this.calque, this.bulle);
    chaque((t, dt) => this.pas(t, dt));
  }
  /** Où se tient chacun, selon le cadre et selon qui parle. */
  placer(vite = false) {
    const { l, h: H, large, scene, bulle } = this.plan;
    (["k", "b"] as Qui[]).forEach((q) => {
      const a = this.a[q], cote = q === "k" ? -1 : 1, parle = q === this.parleur; let x: number, y: number, taille: number;
      if (large) {
        const marge = (l - scene.c) / 2; taille = Math.min(H * 0.7, marge * 1.42) * (parle ? 1 : 0.9); x = cote < 0 ? marge * 0.5 : l - marge * 0.5; y = H + taille * 0.03;
      } else {
        const place = H - bulle.y - bulle.h; taille = borne(place * 1.04, 120, 380) * (parle ? 1 : 0.85); const ecart = Math.min(l * 0.26, taille * 0.62); x = l / 2 + cote * ecart; y = H + taille * 0.07;
      }
      if (this.cadre === "sortis") y = H + taille * 1.2;
      if (this.cadre === "bas-loin") { taille *= 0.8; y = H + taille * 0.2; }
      if (this.cadre === "gros-b" || this.cadre === "gros-k") {
        if (this.cadre === `gros-${q}`) { taille = Math.min(H * 1.02, l * 1.85); x = l / 2; y = H + taille * 0.12; } else { y = H + taille * 1.2; }
      }
      a.racine.style.zIndex = parle ? "2" : "1";
      if (vite) { a.x.pose(x); a.y.pose(y); a.taille.pose(taille); } else { a.x.c = x; a.y.c = y; a.taille.c = taille; }
    });
    const b = this.bulle.style, gros = this.cadre.startsWith("gros");
    b.maxWidth = `${bulle.l}px`; b.top = gros ? "auto" : `${bulle.y}px`; b.bottom = gros ? "max(26px, env(safe-area-inset-bottom))" : "auto"; b.height = gros || !bulle.h ? "auto" : `${bulle.h}px`;
    this.bulle.classList.toggle("libre", gros);
  }
  mettre(c: Cadre) { this.cadre = c; this.placer(); }
  /** Le doigt de l'élève : les deux le suivent des yeux un moment. */
  suivre(p: Pt | null) { this.doigt = p; this.doigtA = maintenant(); }

  private touches: Record<Qui, number> = { k: 0, b: 0 };
  /** L'élève touche l'un d'eux, quand personne ne parle : Bilal sursaute, Khadija lève un sourcil. Sans un mot, pour ne pas couper la leçon. */
  toucher(p: Pt) {
    if (this.en) return; const q = (["b", "k"] as Qui[]).find((x) => { const a = this.a[x], t = a.tete(); return Math.hypot(p.x - t.x, p.y - t.y) < a.taille.x * 0.2; }); if (!q) return;
    const a = this.a[q], n = this.touches[q]++; a.visage(q === "b" ? ["surpris", "amuse", "gene", "complice"][n % 4] : ["interroge", "amuse", "complice"][n % 3]); a.sursaute(q === "b" ? 0.55 : 0.15); a.hocher(n % 2 ? -3.5 : 3.5); a.vers = "toi";
    setTimeout(() => { if (!this.en && this.touches[q] === n + 1) { a.visage("tendre"); a.hocher(0); } }, 1300);
  }

  /** Dit une réplique (ou un de ses morceaux). La promesse se tient quand la voix finit, ou quand on touche la bulle. */
  dire(etape: Etape, id: string, o: { seg?: number; surMot?: Record<string, () => void>; vers?: Vers; ecouteVers?: Vers; garde?: boolean } = {}): Promise<void> {
    this.taire(); const r = this.repliques[id]; if (!r) { console.warn("réplique inconnue", id); return Promise.resolve(); }
    const js = jetons(r.texte), me = this.piste.repliques[id] ?? estime(r), segs: [number, number][] = []; let d0 = 0;
    js.forEach((m, i) => { if (m === "|") { segs.push([d0, i]); d0 = i + 1; } }); segs.push([d0, js.length]);
    const [i0, i1] = o.seg != null ? segs[Math.min(o.seg, segs.length - 1)] : [0, js.length];
    const debut = o.seg != null && i0 > 0 ? Math.max(0, me.m[i0][0] - 0.06) : 0, fin = o.seg != null && i1 < js.length ? Math.min(me.d, (me.m[i1 - 1][1] + (me.m[i1 + 1]?.[0] ?? me.d)) / 2) : me.d;
    const l = lire(this.piste.fichier, id, me.a, debut, fin - debut), q = r.qui, autre: Qui = q === "k" ? "b" : "k", A = this.a[q], B = this.a[autre];
    this.parleur = q; this.placer(); A.parole = { m: me, l }; B.parole = null; this.en = { l, qui: q };
    // La bulle : tous les mots, celui qui est dit sur une puce.
    this.mots = []; this.temps = []; this.corpsBulle.textContent = "";
    for (let i = i0; i < i1; i++) { if (js[i] === "|") continue; const s = el("span", "mot", js[i]); this.corpsBulle.append(s, " "); this.mots.push(s); this.temps.push(me.m[i] ?? [0, 0]); }
    this.arabe.textContent = r.ar ?? ""; this.arabe.hidden = !r.ar; this.bulle.hidden = false; this.bulle.dataset.qui = q; this.courant = -1; this.bulle.classList.remove("entre"); void this.bulle.offsetWidth; this.bulle.classList.add("entre");
    // Le jeu : visages, mains, regards, calés sur les mots.
    const quand = (mot: string, n = 0) => { const c = nu(mot); let k = 0; for (let i = i0; i < i1; i++) if (nu(js[i]).startsWith(c) && k++ === n) return Math.max(debut, (me.m[i]?.[0] ?? 0) - 0.1); return debut; };
    const cles: Cle[] = []; const lis = (x: string, f: (v: string) => void) => x.split(" ").forEach((y) => { const i = y.lastIndexOf(":"); if (i < 0) f(y); else cles.push([quand(y.slice(0, i)), () => f(y.slice(i + 1))]); });
    lis(r.s ?? "tendre", (v) => A.visage(v)); lis(r.e ?? "tendre", (v) => B.visage(v)); A.mains(null); B.mains(null); if (r.g) lis(r.g, (v) => A.mains(v === "rien" ? null : (v as NomGeste))); if (r.ge) lis(r.ge, (v) => B.mains(v === "rien" ? null : (v as NomGeste)));
    A.ecouter(false); B.ecouter(true); A.vers = o.vers ?? "toi"; B.vers = o.ecouteVers ?? "autre"; A.pencher(0.2); B.pencher(0.5); const dernier = me.m[i1 - 1]?.[0] ?? 0;
    cles.push([dernier, () => { A.hocher(Math.random() < 0.5 ? 2.5 : -2.5); B.vers = o.ecouteVers ?? "toi"; }]);
    for (const m in o.surMot ?? {}) { const [w, n] = m.split("#"); cles.push([w === "fin" ? fin - 0.05 : quand(w, Number(n ?? 0)), o.surMot![m]]); }
    this.cles = cles.sort((x, y) => x[0] - y[0]);
    const { p, ok } = promesse(); void l.fin.then(() => { if (this.en?.l === l) { this.cles.forEach((c) => c[1]()); this.cles = []; this.en = null; A.parole = null; A.mains(null); this.mots.forEach((m) => m.classList.remove("dit", "avant")); if (!o.garde) setTimeout(() => { if (!this.en) this.bulle.hidden = true; }, 900); } ok(); });
    etape.apres(() => l.arreter()); return etape.attend(p);
  }
  /** Coupe la parole (l'élève a déjà répondu, ou il passe). Les évènements attendus sur un mot ont lieu quand même. */
  taire() { if (this.en) { const l = this.en.l; this.cles.forEach((c) => c[1]()); this.cles = []; this.a[this.en.qui].parole = null; this.en = null; l.arreter(); } }
  get parle() { return !!this.en; }
  cacher() { this.bulle.hidden = true; }

  private pas(t: number, dt: number) {
    if (this.en) {
      const tp = this.en.l.temps(); while (this.cles.length && this.cles[0][0] <= tp) this.cles.shift()![1]();
      let i = -1; for (let k = 0; k < this.temps.length; k++) if (this.temps[k][0] - 0.05 <= tp) i = k;
      if (i !== this.courant) { this.courant = i; this.mots.forEach((m, k) => { m.classList.toggle("dit", k === i); m.classList.toggle("avant", k > i); }); }
    }
    // La pointe de la bulle vise celui qui parle.
    if (!this.bulle.hidden && !this.cadre.startsWith("gros") && !this.plan.large) { const r = this.bulle.getBoundingClientRect(), x = this.a[this.parleur].x.x; this.pointe.style.left = `${borne(x - r.left, 26, r.width - 26).toFixed(1)}px`; }
    if (this.doigt && t - this.doigtA < 1.1) { (["k", "b"] as Qui[]).forEach((q) => { if (this.en?.qui !== q || t - this.doigtA < 0.5) this.a[q].vers = this.doigt!; }); }
    else if (this.doigt) { this.doigt = null; (["k", "b"] as Qui[]).forEach((q) => (this.a[q].vers = "toi")); }
    this.a.k.pas(t, dt); this.a.b.pas(t, dt);
  }
}
/** Sans mesure (voix pas encore prêtes) : un rythme estimé, pour que la leçon marche en silence. */
const estime = (r: Replique): Mesure => {
  const js = jetons(r.texte); let t = 0.05; const m: [number, number][] = js.map((x) => { const d = x === "|" ? 0 : 0.16 + x.length * 0.045, a = t; t += d; return [a, t]; });
  const n = Math.ceil(t * 30) + 4; return { a: 0, d: t + 0.15, m, l: Array.from({ length: n }, (_, i) => "XEASO"[i % 5]).join(""), f: "6".repeat(n) };
};
