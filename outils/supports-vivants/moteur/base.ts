/**
 * Le socle des leçons vivantes : couleurs de la marque, ressorts, boucle d'images, et l'étape qu'on peut quitter à tout moment.
 * Couleurs : copie de `lib/core/theme/app_palette.dart` (en cas d'écart, l'application gagne).
 */
export const C = {
  violet: "#8652E6", lavande: "#BA98FB", lilas: "#DCCAFD", lilasPale: "#EEE6FA", blanc: "#FFFFFF", encre: "#110E20", nuit: "#16161E",
  nuitViolette: "#25113F", toile: "#F8F7FA", creux: "#F0EDF4", doux: "#655E70", accent: "#6538E4", filet: "#E3DEE9", lavisTexte: "#4E2983",
  sol: "#4E2983", archeB: "#6538E4", archeK: "#C9AEFF", mushaf: "#F3EAD9", encreMushaf: "#1C1D21",
} as const;

export type Pt = { x: number; y: number };
export const borne = (v: number, a = 0, b = 1) => (v < a ? a : v > b ? b : v);
export const lisse = (v: number) => { const t = borne(v); return t * t * (3 - 2 * t); };
export const mix = (a: number, b: number, k: number) => a + (b - a) * k;
const hex = (c: string) => [1, 3, 5].map((i) => parseInt(c.slice(i, i + 2), 16));
export const melange = (a: string, b: string, t: number) => { const x = hex(a), y = hex(b), k = borne(t); return "#" + x.map((v, i) => Math.round(v + (y[i] - v) * k).toString(16).padStart(2, "0")).join(""); };
export const rgba = (c: string, alpha: number) => { const [r, g, b] = hex(c); return `rgba(${r},${g},${b},${Math.round(borne(alpha) * 1000) / 1000})`; };
export const hasard = (a: number, b: number) => a + Math.random() * (b - a);
export const calme = typeof matchMedia === "function" && matchMedia("(prefers-reduced-motion: reduce)").matches;

// ───────── La boucle : une seule pour toute la page ─────────
type Tic = (t: number, dt: number) => void;
const tics = new Set<Tic>();
let avant = 0, roule = false;
const image = (ms: number) => {
  const t = ms / 1000, dt = Math.min(0.05, Math.max(0.001, t - avant)); avant = t;
  tics.forEach((f) => f(t, dt));
  if (tics.size) requestAnimationFrame(image); else roule = false;
};
export const chaque = (f: Tic) => {
  tics.add(f);
  if (!roule) { roule = true; avant = performance.now() / 1000; requestAnimationFrame(image); }
  return () => void tics.delete(f);
};
export const maintenant = () => performance.now() / 1000;

/** Une valeur qui rejoint sa cible comme un ressort ; on peut changer la cible à tout moment, rien ne casse. */
export class Ressort {
  v = 0; c: number;
  constructor(public x: number, public w = 14, public z = 0.82) { this.c = x; }
  pas(dt: number) {
    if (this.x === this.c && this.v === 0) return this.x;
    const n = Math.max(1, Math.ceil(dt / 0.008)), h = dt / n;
    for (let i = 0; i < n; i++) { this.v += (-this.w * this.w * (this.x - this.c) - 2 * this.z * this.w * this.v) * h; this.x += this.v * h; }
    if (Math.abs(this.x - this.c) < 1e-4 && Math.abs(this.v) < 1e-3) { this.x = this.c; this.v = 0; }
    return this.x;
  }
  pose(x: number) { this.x = this.c = x; this.v = 0; }
}

// ───────── L'étape : tout ce qui s'y attend s'arrête quand on la quitte ─────────
export class Saut extends Error {}
export class Etape {
  vivante = true;
  private menage: (() => void)[] = [];
  private rejette!: (e: Error) => void;
  private quittee: Promise<never>;
  constructor() { this.quittee = new Promise<never>((_, r) => (this.rejette = r)); this.quittee.catch(() => {}); }
  /** On quitte d'abord, on range ensuite : une voix qui s'arrête en rangeant ferait sinon continuer, en cachette, l'étape qu'on vient de fermer. */
  finir() { if (!this.vivante) return; this.vivante = false; this.rejette(new Saut()); const M = this.menage; this.menage = []; M.forEach((f) => f()); }
  apres(f: () => void) { if (this.vivante) this.menage.push(f); else f(); }
  attend<T>(p: Promise<T>): Promise<T> { return Promise.race([p, this.quittee]); }
  pause(s: number): Promise<void> { return this.attend(new Promise<void>((r) => { const i = setTimeout(r, s * 1000); this.apres(() => clearTimeout(i)); })); }
  /** Écoute un évènement jusqu'à la fin de l'étape. */
  ecoute(el: EventTarget, noms: string, f: (e: any) => void, o?: AddEventListenerOptions) {
    const n = noms.split(" "); n.forEach((x) => el.addEventListener(x, f, o));
    const fin = () => n.forEach((x) => el.removeEventListener(x, f, o)); this.apres(fin); return fin;
  }
}
export const promesse = <T = void>() => { let ok!: (v: T) => void; const p = new Promise<T>((r) => (ok = r)); return { p, ok }; };

/** Le DOM, sans détour. */
export const el = <K extends keyof HTMLElementTagNameMap>(nom: K, classe = "", texte = ""): HTMLElementTagNameMap[K] => {
  const e = document.createElement(nom); if (classe) e.className = classe; if (texte) e.textContent = texte; return e;
};
const NS = "http://www.w3.org/2000/svg";
export const svg = <K extends keyof SVGElementTagNameMap>(nom: K, attributs: Record<string, string | number> = {}, parent?: Element): SVGElementTagNameMap[K] => {
  const e = document.createElementNS(NS, nom); for (const a in attributs) e.setAttribute(a, String(attributs[a])); parent?.appendChild(e); return e;
};
/** Un mot sans accent ni ponctuation, pour retrouver l'instant où il est dit. */
export const nu = (m: string) => m.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase().replace(/œ/g, "oe").replace(/[^a-z0-9]/g, "");
/** Les mots tels que la mesure des voix les découpe : la ponctuation double reste collée au mot. */
export const jetons = (t: string) => t.replace(/ ([?!:;»…])/g, "\u00a0$1").replace(/« /g, "«\u00a0").split(" ");
