/**
 * La récitation d'une sourate par un vrai cheikh : il lit, des enfants répètent. Chaque mot est calé sur sa voix (voix/caler_coran.py) :
 * il s'allume à l'instant où il est dit. Les sons se chargent page par page, un peu d'avance, et restent prêts en mémoire.
 */
import { chaque, Etape } from "./base";
import { charger, Lecture, lire, pret } from "./voix";

/** Une phrase : les mots [début, fin] du cheikh, le passage des enfants, et leurs mots. */
type Phrase = { m: [number, number][]; e: [number, number]; k?: [number, number][] };
type Fiche = { f: [string, number][]; v: Record<string, { f: number; p: Phrase[] }> };
/** Ce que la page sait d'avance : les sourates présentes, et leur poids. */
export type Presentes = Record<string, { n: number; poids: number }>;
let presentes: Presentes = {}; const fiches = new Map<number, Promise<Recitation | null>>(); let enCours: Lecture | null = null;
export const relierCoran = (p: Presentes) => { presentes = p; };
export const taireRecitation = () => { enCours?.arreter(0, 0.12); enCours = null; };
export const recitee = (s: number) => !!presentes[s];

export class Recitation {
  /** La récitation de la sourate `s`, ou rien si elle n'est pas là. */
  static de(s: number): Promise<Recitation | null> {
    if (!presentes[s]) return Promise.resolve(null);
    if (!fiches.has(s)) fiches.set(s, fetch(`lecteur/coran-${String(s).padStart(3, "0")}.json`).then((r) => (r.ok ? r.json() : Promise.reject(new Error(String(r.status))))).then((F: Fiche) => new Recitation(s, F)).catch(() => { fiches.delete(s); return null; }));
    return fiches.get(s)!;
  }
  private constructor(readonly s: number, private F: Fiche) {}
  a(v: number) { return !!this.F.v[v]; }
  private url(v: number) { return this.F.f[this.F.v[v].f][0]; }
  pret(v: number) { return this.a(v) && pret(this.url(v)); }
  /** Charge les sons de ces versets ; vrai si tous sont là. */
  async preparer(versets: number[]) { const L = [...new Set(versets.filter((v) => this.a(v)).map((v) => this.F.v[v].f))]; const R = await Promise.all(L.map((k) => charger(this.F.f[k][0], this.F.f[k][1]))); return R.every(Boolean); }
  /** Les phrases du verset (le cheikh coupe les plus longs), bornées aux mots `de` à `a` compris. */
  phrases(v: number, de = 0, a = 1e9) { let n = 0; const R: { p: Phrase; de: number; a: number; n: number; entiere: boolean }[] = []; for (const p of this.F.v[v]?.p ?? []) { const x = Math.max(0, de - n), y = Math.min(p.m.length - 1, a - n); if (y >= x) R.push({ p, de: x, a: y, n, entiere: x === 0 && y === p.m.length - 1 }); n += p.m.length; } return R; }

  /** Joue un passage, et dit à chaque instant quel mot s'entend (`null` : aucun). Se termine avec le son, ou dès qu'on le fait taire. */
  private async passage(e: Etape, v: number, a: number, b: number, mots: [number, number][], n: number, allume: (i: number | null) => void) {
    if (!this.pret(v)) return false; taireRecitation(); const L = (enCours = lire(this.url(v), `v-${this.s}-${v}`, a, 0, Math.max(0.05, b - a))); let vu = -1;
    const f = chaque(() => { const t = a + L.temps() + 0.03; let i = -1; for (let k = 0; k < mots.length && mots[k][0] <= t; k++) i = k; if (i !== vu) { vu = i; if (i >= 0) allume(n + i); } }); const fin = () => { f(); L.arreter(0, 0.12); if (enCours === L) enCours = null; }; e.apres(fin);
    await e.attend(L.fin); fin(); allume(null); return true;
  }
  /** Le cheikh dit la phrase. */
  cheikh(e: Etape, v: number, x: ReturnType<Recitation["phrases"]>[number], allume: (i: number | null) => void) { const { p, de, a } = x, d = p.m[de][0] - 0.07, f = a === p.m.length - 1 ? Math.max(p.m[a][1] + 0.1, p.e[0] - 0.06) : p.m[a][1] + 0.08; return this.passage(e, v, d, f, p.m.slice(de, a + 1), x.n + de, allume); }
  /** Les enfants la répètent. */
  enfants(e: Etape, v: number, x: ReturnType<Recitation["phrases"]>[number], allume: (i: number | null) => void) { const { p } = x; return this.passage(e, v, p.e[0] - 0.06, p.e[1] + 0.35, p.k ?? [], x.n, allume); }
  /** Combien de temps dure la phrase du cheikh, pour laisser la même place à celui qui répète, et l'instant de chaque mot. */
  mesure(x: ReturnType<Recitation["phrases"]>[number]) { const { p, de, a } = x, d = p.m[de][0]; return { duree: Math.max(p.m[a][1], a === p.m.length - 1 ? p.e[0] - 0.1 : 0) - d, mots: p.m.slice(de, a + 1).map((m) => m[0] - d) }; }
  /** Un seul mot, à l'instant du toucher. */
  mot(v: number, i: number) { const x = this.phrases(v, i, i)[0]; if (!x || !this.pret(v)) return 0; taireRecitation(); const m = x.p.m[x.de], s = x.p.m[x.de + 1], a = m[0] - 0.05, b = Math.max(m[1] + 0.06, s ? Math.min(s[0] - 0.02, m[1] + 0.3) : Math.min(x.p.e[0] - 0.05, m[1] + 0.4)); enCours = lire(this.url(v), `m-${this.s}-${v}-${i}`, a, 0, b - a); return b - a; }
}
