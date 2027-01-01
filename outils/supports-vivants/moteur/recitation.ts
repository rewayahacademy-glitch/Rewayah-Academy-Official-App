/**
 * La récitation d'une sourate par un vrai cheikh : il lit, des enfants répètent. Chaque mot est calé sur sa voix (voix/caler_coran.py) :
 * il s'allume à l'instant où il est dit. Les sons se chargent page par page, un peu d'avance, et restent prêts en mémoire.
 */
import { chaque, Etape, maintenant, promesse } from "./base";
import { Entier, nommer } from "./passage";
import { aLaVitesse, charger, jouerTampon, lecteurParle, lecteurSeTait, Lecture, lire, pret, SonFerme, sonOuvert, taireLecteur, veiller } from "./voix";

/** Une phrase : le rang de son premier mot dans le verset, les mots [début, fin] du cheikh, le passage des enfants, et leurs mots. Après une pause, le
 *  cheikh reprend parfois quelques mots : deux phrases d'un même verset peuvent donc se recouvrir. `j` : il a lu le verset d'après dans le même souffle, et dans ce second verset `z` dit où les enfants reprennent le tout. */
type Phrase = { i: number; m: [number, number][]; e: [number, number]; k?: [number, number][]; j?: 1; z?: number };
type Fiche = { f: [string, number][]; v: Record<string, { f: number; p: Phrase[] }> };
/** Ce que la page sait d'avance : les sourates présentes, et leur poids. */
export type Presentes = Record<string, { n: number; poids: number }>;
let presentes: Presentes = {}, maison: (id: string) => AudioBuffer | null = () => null; const fiches = new Map<number, Promise<Recitation | null>>(); let enCours: Lecture | null = null, toutes: Promise<Record<string, Fiche>> | null = null;
/** `aLaMaison` : le verset enregistré par le lecteur de l'académie, s'il existe ; il prend alors la place du cheikh. */
export const relierCoran = (p: Presentes, aLaMaison: (id: string) => AudioBuffer | null) => { presentes = p; maison = aLaMaison; };
/** Dans l'application : les lectures entières, chez qui les publie, et leurs repères (passage.ts). Un verset est un passage, demandé quand il sert. `ou` : la seule adresse des lectures. */
export type Entieres = Record<string, { f: Omit<Entier, "u">; v: Record<string, Phrase[]> }>;
export const relierEntieres = (E: Entieres, ou: string) => {
  const F: Record<string, Fiche> = {}; presentes = {};
  for (const [s, { f, v }] of Object.entries(E)) {
    const x: Fiche = (F[s] = { f: [], v: {} }); presentes[s] = { n: 1, poids: f.o };
    for (const [k, p] of Object.entries(v)) { const T = p.flatMap((y) => [...y.m.flat(), ...y.e, ...(y.k ?? []).flat(), ...(y.z ? [y.z] : [])]); x.v[k] = { f: x.f.length, p }; x.f.push([nommer(`${s}:${k}`, { f: { ...f, u: `${ou}${s.padStart(3, "0")}.mp3` }, a: Math.min(...T), b: Math.max(...T) + 0.4 }), 0]); }
  }
  toutes = Promise.resolve(F);
};
export const taireRecitation = () => { if (!enCours) return; enCours.arreter(0, 0.12); enCours = null; lecteurSeTait(); };
export const recitee = (s: number) => !!presentes[s];
/** La vitesse de la lecture : 1, celle du lecteur. */
let vitesse = 1; export const lireA = (v: number) => { vitesse = v; };
/** Un mot qui s'allume se voit : un cinquième de seconde au moins. Le mot d'après l'attend, d'un dixième de seconde au plus. */
const visibles = (T: number[]) => { let d = -1e9; return T.map((t) => (d = Math.max(t, d + 0.2))); };

export class Recitation {
  /** La récitation de la sourate `s`, ou rien si elle n'est pas là. */
  static de(s: number): Promise<Recitation | null> {
    if (!presentes[s]) return Promise.resolve(null);
    toutes ??= fetch("lecteur/coran.json", { cache: "no-cache" }).then((r) => (r.ok ? r.json() : Promise.reject(new Error(String(r.status))))); toutes.catch(() => { toutes = null; });
    if (!fiches.has(s)) fiches.set(s, toutes.then((F) => (F[s] ? new Recitation(s, F[s]) : null)).catch(() => { fiches.delete(s); return null; }));
    return fiches.get(s)!;
  }
  private constructor(readonly s: number, private F: Fiche) {}
  a(v: number) { return !!this.F.v[v]; }
  private url(v: number) { return this.F.f[this.F.v[v].f][0]; }
  pret(v: number) { return this.a(v) && pret(this.url(v)); }
  /** Charge les sons de ces versets ; vrai si tous sont là. */
  async preparer(versets: number[]) { const L = [...new Set(versets.filter((v) => this.a(v)).map((v) => this.F.v[v].f))]; const R = await Promise.all(L.map((k) => charger(this.F.f[k][0], this.F.f[k][1]))); return R.every(Boolean); }
  /** Les phrases du verset (le cheikh coupe les plus longs), bornées aux mots `de` à `a` compris. */
  phrases(v: number, de = 0, a = 1e9) {
    const R: { p: Phrase; de: number; a: number; n: number; entiere: boolean }[] = []; for (const p of this.F.v[v]?.p ?? []) { const x = Math.max(0, de - p.i), y = Math.min(p.m.length - 1, a - p.i); if (y >= x) R.push({ p, de: x, a: y, n: p.i, entiere: x === 0 && y === p.m.length - 1 }); }
    // Un verset partagé entre deux pages : le bout de phrase déjà dit par une autre phrase ne se redit pas.
    return R.filter((x, k) => x.entiere || !R.some((y, j) => j !== k && y.n + y.de <= x.n + x.de && y.n + y.a >= x.n + x.a && (y.a - y.de > x.a - x.de || j > k)));
  }

  /** Joue un passage, et dit à chaque instant quel mot s'entend (`null` : aucun). Se termine avec le son, ou dès qu'on le fait taire. Le son fermé, avant ou pendant : plus rien ne s'allume (`SonFerme`). */
  private async passage(e: Etape, v: number, a: number, b: number, mots: [number, number][], n: number, allume: (i: number | null) => void) {
    if (!this.pret(v)) return false; if (!sonOuvert()) throw new SonFerme(); taireRecitation(); const k = vitesse, duree = Math.max(0.05, b - a), L = (enCours = k === 1 ? lire(this.url(v), `v-${this.s}-${v}`, a, 0, duree) : lire(aLaVitesse(this.url(v), a, a + duree, k), `v-${this.s}-${v}`, 0, 0, duree / k)), T = visibles(mots.map((m) => m[0])); lecteurParle("cheikh", duree / k); let vu = -1, ferme = false;
    const f = chaque(() => { const t = a + L.temps() * k + 0.03; let i = -1; for (let j = 0; j < T.length && T[j] <= t; j++) i = j; if (i !== vu) { vu = i; if (i >= 0) allume(n + i); } }), garde = veiller(() => { ferme = true; f(); allume(null); taireRecitation(); }); const fin = () => { f(); garde(); L.arreter(0, 0.12); if (enCours === L) enCours = null; }; e.apres(fin);
    await e.attend(L.fin); fin(); allume(null); if (ferme || !sonOuvert()) throw new SonFerme(); return true;
  }
  /** Ce verset est-il dit par le lecteur de l'académie ? */
  aLaMaison(v: number) { return !!maison(`v-${this.s}-${v}`); }
  /** Le verset dit par le lecteur de l'académie : les mots s'allument au rythme du cheikh, étiré ou resserré à la durée de ce lecteur. */
  private async deLAcademie(e: Etape, b: AudioBuffer, x: ReturnType<Recitation["phrases"]>[number], allume: (i: number | null) => void) {
    if (!sonOuvert()) throw new SonFerme(); taireRecitation(); const t0 = maintenant(), M = this.mesure(x), k = b.duration / (M.duree + 0.2); jouerTampon(b); let vu = -1, ferme = false; const f = chaque(() => { const t = (maintenant() - t0) / k; let i = -1; M.mots.forEach((d, j) => { if (d <= t) i = j; }); if (i !== vu) { vu = i; if (i >= 0) allume(x.n + x.de + i); } }), { p, ok } = promesse(), garde = veiller(() => { ferme = true; ok(); }); const fin = () => { f(); garde(); taireLecteur(); }; e.apres(fin); await e.attend(Promise.race([p, e.pause(b.duration + 0.05)])); fin(); allume(null); if (ferme) throw new SonFerme(); return true;
  }
  /** Le cheikh dit la phrase (ou le lecteur de l'académie, s'il a enregistré ce verset). */
  cheikh(e: Etape, v: number, x: ReturnType<Recitation["phrases"]>[number], allume: (i: number | null) => void) { const { p, de, a } = x, b = x.entiere && this.F.v[v].p.length === 1 ? maison(`v-${this.s}-${v}`) : null; if (b) return this.deLAcademie(e, b, x, allume); return this.passage(e, v, p.m[de][0] - 0.07, this.bout(p, a), p.m.slice(de, a + 1), x.n + de, allume); }
  /** Où le cheikh s'arrête après le mot `a` : à la fin de sa phrase, sa voix peut durer jusqu'à ce que les enfants commencent. */
  private bout(p: Phrase, a: number) { return a < p.m.length - 1 ? Math.min(p.m[a][1] + 0.3, p.m[a + 1][0] - 0.05) : p.j ? p.m[a][1] + 0.05 : Math.max(p.m[a][1] - 0.1, (p.z ?? p.e[0]) - 0.08); }
  /** Les enfants la répètent. */
  enfants(e: Etape, v: number, x: ReturnType<Recitation["phrases"]>[number], allume: (i: number | null) => void) { const { p } = x; return this.passage(e, v, p.e[0] - 0.06, p.e[1] + (p.j ? 0.05 : 0.35), p.k ?? [], x.n, allume); }
  /** Combien de temps dure la phrase du cheikh, pour laisser la même place à celui qui répète, et l'instant de chaque mot. */
  mesure(x: ReturnType<Recitation["phrases"]>[number]) { const { p, de, a } = x, d = p.m[de][0]; return { duree: (this.bout(p, a) - d), mots: visibles(p.m.slice(de, a + 1).map((m) => m[0] - d)) }; }
  /** Un seul mot, à l'instant du toucher. Rend sa durée ; 0 si rien ne peut s'entendre. */
  mot(v: number, i: number) { const x = this.phrases(v, i, i).pop(); if (!x || !this.pret(v) || !sonOuvert()) return 0; taireRecitation(); const m = x.p.m[x.de], s = x.p.m[x.de + 1], a = m[0] - 0.05, b = Math.max(m[1] + 0.06, s ? Math.min(s[0] - 0.05, m[1] + 1.5) : this.bout(x.p, x.de)); enCours = lire(this.url(v), `m-${this.s}-${v}-${i}`, a, 0, b - a); lecteurParle("mot", b - a); return b - a; }
}
