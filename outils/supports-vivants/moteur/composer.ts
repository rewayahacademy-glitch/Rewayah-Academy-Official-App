/**
 * Où finissent les lignes et les pages des livres de classe. Se calcule une fois, dans le navigateur qui dessine les pages, puis se garde (outils/supports-classe/livres) : la page affichée ne décide de rien.
 *
 * Le Coran : les versets se suivent, comme dans le Moushaf, et chaque ligne est pleine. On cherche, pour toute la sourate à la fois, le partage le plus calme : des blancs réguliers, peu de traits. Une ligne ne
 * finit pas là où ce qu'on vient de lire dirait autre chose (`couts`, venus de outils/supports-classe/versets.py), et une page finit avec un verset, ou à un signe d'arrêt du Moushaf, jamais ailleurs.
 */
import { BAS, DR, G } from "./dessin";
import { CORAN, finVerset, HAUTS, Lu, morceaux, nouvelles, PAROLE, PAS, PHRASE, placePour, rangee, rangs } from "./feuilles";
import { remplir } from "./ligne";
import type { Age, Lecture, Sourate, Unite } from "./classe";

/** Ce que coûte une ligne qui finit sur chaque mot, verset par verset ; et une page. -1 : jamais. */
export type Couts = { coran: Record<string, { l: number[][]; p: number[][] }>; phrases: Record<string, Record<string, number[]>>; paroles: Record<string, number[]> };
type Pleine = { cout: number; blanc: number; traits: number; fort: boolean };

/** Ce que coûte une ligne : des blancs trop larges ou trop serrés, puis les traits. `null` : elle ne tient pas. */
const juger = (E: Parameters<typeof remplir>[0], large: number): Pleine | null => {
  const n = E.slice(1).filter((e) => !e.pres).length; let r; try { r = remplir(E, large, 4); } catch { return null; } if (!n) return { cout: 60 + r.blanc, blanc: r.blanc, traits: r.traits, fort: true }; // un mot seul sur sa ligne ne la remplit pas : seulement s'il ne peut pas faire autrement
  if (r.blanc < 0.16) return null;
  return { cout: (r.blanc > 0.34 ? 3 * (r.blanc - 0.34) ** 2 : 20 * (0.34 - r.blanc) ** 2) * n + (r.blanc > 0.8 ? 4 * (r.blanc - 0.8) : 0) + (r.fort ? 4 + 0.12 * r.traits : 0.12 * r.traits), blanc: r.blanc, traits: r.traits, fort: r.fort };
};

export type LigneFaible = { ou: string; blanc: number; mots: string };
const composerSourate = (S: Sourate, K: Couts["coran"][string], em: number, choisie?: number) => {
  const large = (DR - G) / em, M = S.v.flatMap((v, k) => v.split(" ").map((mot, i, X) => ({ mot, v: k + 1, i, fin: i === X.length - 1 }))), N = M.length, memo = new Map<number, Pleine | null>();
  const coupe = (i: number, j: number) => { const l: number[] = []; for (let k = i; k < j; k++) { const m = M[k]; if (!l.length || l.at(-3) !== m.v) l.push(m.v, m.i, m.i + 1); else l[l.length - 1] = m.i + 1; } return l; };
  const ligne = (i: number, j: number) => { const cle = i * 1000 + j; if (!memo.has(cle)) memo.set(cle, juger(morceaux(S, coupe(i, j)), large)); return memo.get(cle)!; };
  const fin = (j: number) => { const m = M[j - 1]; return j === N ? 0 : K.l[m.v - 1][m.i]; }, page = (j: number) => { const m = M[j - 1]; return j === N ? 0 : K.p[m.v - 1][m.i]; };
  type Suite = { cout: number; P: [number, number][][] }; const F: (Suite | null)[] = new Array(N + 1).fill(null); F[N] = { cout: 0, P: [] };
  const depuis = (i: number, y0: number, choisie?: number): Suite | null => {
    const place = BAS + 14 - y0, cap = Math.floor(place / (PAS[0] * em) + 1e-6); let ici = new Map<number, { cout: number; L: [number, number][] }>([[i, { cout: 0, L: [] }]]), mieux: Suite | null = null;
    for (let r = 1; r <= cap; r++) {
      const suite: typeof ici = new Map();
      for (const [a, x] of ici) for (let b = a + 1; b <= N; b++) { const l = ligne(a, b); if (!l) { if (b > a + 1 || !ligneCourte(a, b)) break; continue; } if (fin(b) < 0) continue; const k = x.cout + l.cout + fin(b) * 0.5, y = suite.get(b); if (!y || k < y.cout) suite.set(b, { cout: k, L: [...x.L, [a, b]] }); }
      const pas = place / r / em, vide = Math.max(0, 1 - PAS[1] / pas), serre = Math.max(0, 1.72 - pas);
      for (const [b, x] of suite) { const p = page(b), apres = F[b]; if (p < 0 || !apres || (choisie && (M[b - 1].v !== choisie || !M[b - 1].fin))) continue; const k = x.cout + apres.cout + 0.8 + p * 0.5 + serre * 8 + (b === N ? 0.6 : 26) * vide * vide * (i ? 1 : 2) + [0, 5, 1.5][r <= 2 && N > 12 ? r : 0]; if (!mieux || k < mieux.cout) mieux = { cout: k, P: [x.L, ...apres.P] }; }
      ici = suite;
    }
    return mieux;
  };
  const ligneCourte = (a: number, b: number) => b === a + 1; // un mot seul ne se remplit pas : on essaie d'en ajouter un autre
  for (let i = N - 1; i > 0; i--) F[i] = page(i) >= 0 ? depuis(i, HAUTS.suite) : null; const tout = depuis(0, S.basmala ? HAUTS.basmala : HAUTS.nom, choisie); if (!tout) return null;
  const faibles: LigneFaible[] = []; for (const P of tout.P) for (const [a, b] of P) { const l = ligne(a, b)!; if (l.fort || l.blanc > 0.8) faibles.push({ ou: `${S.s}:${M[a].v}`, blanc: +l.blanc.toFixed(2), mots: M.slice(a, b).map((m) => m.mot + (m.fin ? " ۝" : "")).join(" ") }); }
  return { em, cout: tout.cout, pages: tout.P.map((P) => P.map(([a, b]) => coupe(a, b))), faibles, lignes: tout.P.flat().length, blancs: tout.P.flat().map(([a, b]) => ligne(a, b)!.blanc), traits: tout.P.flat().map(([a, b]) => ligne(a, b)!.traits) };
};

/** La page que le directeur a choisie (23/12/2026, 23 h 30) : An-Naba', cinq lignes, jusqu'au verset 5, à la taille de son image. [la plus petite taille permise, le verset qui ferme la première page] */
const CHOISIES: Record<string, [number, number]> = { "enfants 78": [0.98, 5] };
/** Une sourate garde une seule taille du début à la fin ; d'une sourate à l'autre, elle change de quelques centièmes, à peine visibles, pour que ses lignes se remplissent. */
export const composerCoran = (S: Sourate, K: Couts["coran"][string], age: Age, ecarts = Array.from({ length: age === "enfants" ? 19 : 15 }, (_, i) => (age === "enfants" ? 0.88 : 0.92) + i / 100)) => {
  const [petite, fin] = CHOISIES[`${age} ${S.s}`] ?? [0]; let m: ReturnType<typeof composerSourate> = null, c = 1e18; for (const k of ecarts) { if (k < petite) continue; const x = composerSourate(S, K, Math.round(CORAN[age] * k * 10) / 10, fin), n = x ? x.cout / x.lignes + 1.5 * Math.max(0, 1 - k) : 1e18; if (n < c) { c = n; m = x; } } if (!m) throw new Error(`${S.s}, ${age} : aucune page possible`); return m;
};

type Rangees = { cout: number; c: number[]; blancs: number[]; forts: boolean[] };
/** Où un verset d'un livre de lecture va à la ligne : peu de rangées, et des rangées pleines. `null` : il ne tient pas à cette taille. */
const composerPhrase = (livre: Lu, em: number, u: Unite, n: number, K: number[]): Rangees | null => {
  const X = u.lignes[n - 1].split(" ").map((x) => x.slice(1)), v = finVerset(livre, u, u.phrases![n]), [x0, x1] = PHRASE[livre === "lecture" ? "bande" : "table"], N = X.length, memo = new Map<string, Rangees | null>();
  const suite = (a: number, r: number): Rangees | null => {
    if (a === N) return { cout: 0, c: [], blancs: [], forts: [] }; if (r === 5) return null; const cle = `${a} ${r}`; if (memo.has(cle)) return memo.get(cle)!; let m: Rangees | null = null;
    for (let b = a + 1; b <= N; b++) { const l = juger(rangee(X, [a, b], v), (x1 - x0) / em); if (!l) { if (b > a + 1) break; continue; } if (K[b - 1] < 0) continue; const q = suite(b, r + 1), cout = (N === 1 ? 0 : l.cout) + K[b - 1] + 2.2; if (q && (!m || cout + q.cout < m.cout)) m = { cout: cout + q.cout, c: b < N ? [b, ...q.c] : [], blancs: [l.blanc, ...q.blancs], forts: [l.fort, ...q.forts] }; }
    memo.set(cle, m); return m;
  }; return suite(0, 0);
};
/** Les pages d'un livre de lecture : des pages pleines, et de même hauteur dans une leçon ; une page de colonnes ne porte pas d'autres lignes ; un passage ouvre sa page. */
export const composerLu = (livre: Lu, age: Age, unites: Unite[], K: Record<string, number[]>) => {
  const rangees: Record<string, number[]> = {}, tailles: Record<string, number> = {}, faibles: LigneFaible[] = [], P: [number, number, number][] = [], debuts: Record<string, number> = {};
  // Dans une leçon, tous les versets ont la même taille : celle du Coran aux grands mots, ou un peu moins, si un verset se lit alors d'un trait.
  for (const u of unites) {
    const V = Object.keys(u.phrases ?? {}).map(Number); if (!V.length) continue; let m: { cout: number; em: number; R: Rangees[] } | null = null;
    for (const k of [1, 0.97, 0.94, 0.91, 0.88, 0.85, 0.82, 0.79, 0.76]) { if (m && k < 0.88) break; const em = Math.round(CORAN[age] * k * 10) / 10, R = V.map((n) => composerPhrase(livre, em, u, n, K[`${u.s}:${n}`])); if (!R.every((r): r is Rangees => !!r)) continue; const cout = R.reduce((n, r) => n + r.cout, 0) / V.length + 14 * (1 - k); if (!m || cout < m.cout) m = { cout, em, R }; }
    if (!m) throw new Error(`${livre}, ${age}, ${u.code} : un verset ne tient pas`);
    // Un verset très court s'écrit un peu plus grand : il remplit sa bande avec de plus petits traits.
    V.forEach((n, j) => { let r = m!.R[j], em = m!.em; if (!r.c.length) for (const k of [1.05, 1.1, 1.15, 1.2, 1.25]) { const q = composerPhrase(livre, Math.round(m!.em * k * 10) / 10, u, n, K[`${u.s}:${n}`]); if (q && !q.c.length && q.cout + 5 * (k - 1) < r.cout + (5 * em) / m!.em - 5 - 0.01) { r = q; em = Math.round(m!.em * k * 10) / 10; } } tailles[`${u.s}:${n}`] = em; const X = u.lignes[n - 1].split(" ").map((x) => x.slice(1)); if (r.c.length) rangees[`${u.s}:${n}`] = r.c; [0, ...r.c].forEach((a, i) => { if (X.length > 1 && (r.forts[i] || r.blancs[i] > 0.8)) faibles.push({ ou: `${u.code} ligne ${n}`, blanc: +r.blancs[i].toFixed(2), mots: X.slice(a, r.c[i] ?? X.length).join(" ") }); }); });
  }
  for (const u of unites) {
    const N = u.lignes.length, neuves = nouvelles(livre, u), memo: ({ cout: number; P: [number, number][] } | undefined)[] = []; debuts[u.s] = P.length + 1; if (u.code === "A") { P.push([u.s, 1, N]); continue; }
    const suite = (a: number): { cout: number; P: [number, number][] } => {
      if (a > N) return { cout: 0, P: [] }; if (memo[a]) return memo[a]!; let m = { cout: 1e9, P: [] as [number, number][] };
      for (let b = a === 1 && neuves > 1 ? neuves : a; b <= N; b++) {
        if (livre !== "lecture" && u.colonnes && a <= u.colonnes[1] && b > u.colonnes[1]) break; if (u.passages?.some((d) => d > a && d <= b)) break; const R = rangs(livre, age, u, a, b, rangees, tailles), p = placePour(livre, u, a), plein = (R.reduce((n, r) => n + r.h, 0) + p.e * (R.length - 1)) / (p.bas - p.y); if (plein > 1.0001) break;
        const q = suite(b + 1), vide = Math.max(0, 1 / 1.32 - plein), k = q.cout + 1 + 6 * vide * vide + 0.8 * (1 - plein) ** 2 + (R.filter((r) => "n" in r).length < 2 && plein < 0.6 ? 2 : 0); if (k < m.cout) m = { cout: k, P: [[a, b], ...q.P] };
      }
      return (memo[a] = m);
    }; const q = suite(1); if (q.cout > 1e8) throw new Error(`${livre}, ${age}, ${u.code} : une ligne ne tient sur aucune page`); q.P.forEach(([a, b]) => P.push([u.s, a, b]));
  }
  return { P, debuts, rangees, tailles, faibles };
};
/** Où une parole va à la ligne, et sa taille : les lignes les plus pleines, aux pauses de la parole quand c'est possible. `K` : ce que coûte une ligne qui finit sur chaque mot (`-1` : jamais ; négatif ailleurs qu'à -1 : une pause). */
export const composerParole = (mots: string[], K: number[], age: Age) => {
  const N = mots.length, max = N < 3 ? PAROLE[age] * 1.5 : PAROLE[age]; let mieux: { cout: number; em: number; L: string[]; blancs: number[] } | null = null;
  for (let em = max; em >= max * 0.76; em -= 1) {
    const large = (DR - G) / em, memo = new Map<string, { cout: number; c: number[]; blancs: number[] } | null>();
    const suite = (a: number, n: number): { cout: number; c: number[]; blancs: number[] } | null => {
      if (a === N) return { cout: 0, c: [], blancs: [] }; if (n === 4) return null; const cle = `${a} ${n}`; if (memo.has(cle)) return memo.get(cle)!; let m: { cout: number; c: number[]; blancs: number[] } | null = null;
      for (let b = a + 1; b <= N; b++) { const l = juger(mots.slice(a, b).map((mot) => ({ mot })), large); if (!l) { if (b > a + 1) break; continue; } if (b < N && K[b - 1] === -1) continue; const q = suite(b, n + 1), cout = (N === 1 ? 0 : l.cout) + (b < N ? K[b - 1] : 0) + 0.7; if (q && (!m || cout + q.cout < m.cout)) m = { cout: cout + q.cout, c: [b, ...q.c], blancs: [l.blanc, ...q.blancs] }; }
      memo.set(cle, m); return m;
    }; const r = suite(0, 0); if (!r) continue; const cout = r.cout + 18 * (1 - em / max); if (!mieux || cout < mieux.cout) { let a = 0; mieux = { cout, em: Math.round(em), L: r.c.map((b) => { const l = mots.slice(a, b).join(" "); a = b; return l; }), blancs: r.blancs }; }
  }
  if (!mieux) throw new Error(`cette parole ne tient pas : ${mots.join(" ")}`); return mieux;
};
export type Compose = ReturnType<typeof composerLu>;
export type { Lecture };
