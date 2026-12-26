/**
 * Où finissent les lignes et les pages des livres de classe. Se calcule une fois, dans le navigateur qui dessine les pages, puis se garde (outils/supports-classe/livres) : la page affichée ne décide de rien.
 *
 * Le Coran : les versets se suivent, comme dans le Moushaf, et chaque ligne est pleine. On cherche, pour toute la sourate à la fois, le partage le plus calme : des blancs réguliers, peu de traits. Une ligne ne
 * finit pas là où ce qu'on vient de lire dirait autre chose (`couts`, venus de outils/supports-classe/versets.py), et une page finit avec un verset, ou à un signe d'arrêt du Moushaf, jamais ailleurs.
 */
import { motsDuTexte, TEXTES } from "./annonces";
import { ARABE, BAS, boite, COURANTE, DR, G, pleine } from "./dessin";
import { auMilieu, bordsParole, CORAN, COURTE, enTable, finVerset, HAUTS, Lu, MISE, morceaux, notre, nouvelles, PAROLE, PAS, PHRASE, placePour, rangee, rangs, seule, traitsDe } from "./feuilles";
import { derniere, Ecriture, ramasser, remplir, Traits } from "./ligne";
import type { Age, Lecture, Sourate, Unite } from "./classe";

/** Ce que coûte une ligne qui finit sur chaque mot, verset par verset ; et une page. -1 : jamais. `r` : une suite de serments, ou de « quand… », plus longue qu'une page d'enfant : son premier verset, celui après lequel la page peut tourner, celui qui répond. `c` : à cet âge, le verset qui ferme la première page, comme en ligne (passages.json, `en_ligne`). */
export type Couts = { coran: Record<string, { l: number[][]; p: number[][]; r?: [number, number, number]; c?: Partial<Record<Age, number>> }>; phrases: Record<string, Record<string, number[]>>; paroles: Record<string, number[]> };
type Pleine = { cout: number; blanc: number; traits: number; fort: boolean };

/** Ce que coûte un mot seul sur sa ligne, au milieu d'une sourate : il se pose au centre, et la page n'est plus d'un bord à l'autre. */
const SEUL = 130;
/** Au-delà, deux mots n'ont plus l'air d'une ligne : il vaut mieux finir sur un petit mot qui attend la suite (pilote, 24/12/2026 : « quand c'est possible sans casser le bord à bord »). */
const TROU = 1.1;
/** Ce que coûte une ligne : des blancs trop larges ou trop serrés, puis les traits. `null` : elle ne tient pas. `courte` : la dernière d'une sourate ou d'un verset, qui peut rester au milieu ; `seul` : ce que coûte un mot seul. */
const juger = (E: Parameters<typeof remplir>[0], large: number, courte?: number, seul = 60, f?: Ecriture, traits: Traits = 3): Pleine | null => {
  const n = E.slice(1).filter((e) => !e.pres).length; let r: ReturnType<typeof derniere>; try { r = courte === undefined ? remplir(E, large, f, traits) : derniere(E, large, courte, f, traits); } catch { return null; }
  if (!n) return { cout: seul + r.blanc, blanc: r.blanc, traits: r.traits, fort: true }; // un mot seul sur sa ligne ne la remplit pas : seulement s'il ne peut pas faire autrement
  if (r.milieu) return { cout: 3, blanc: r.blanc, traits: 0, fort: false }; if (r.blanc < 0.16) return null;
  return { cout: (r.blanc > 0.34 ? 3 * (r.blanc - 0.34) ** 2 : 20 * (0.34 - r.blanc) ** 2) * n + (r.blanc > 0.8 ? 12 + 20 * (r.blanc - 0.8) : 0) + (r.blanc > TROU ? 40 + 60 * (r.blanc - TROU) : 0) + (r.fort ? 1.5 : 0) + 0.12 * r.traits + 0.6 * Math.max(0, r.traits - 6), blanc: r.blanc, traits: r.traits, fort: r.fort };
};

export type LigneFaible = { ou: string; blanc: number; traits?: number; mots: string };
type Suite = { cout: number; pages: { em: number; L: [number, number][] }[] };
/** La page que le directeur a choisie (23/12/2026, 23 h 30) : An-Naba', cinq lignes, jusqu'au verset 5, à la taille de son image. [la plus petite taille permise, le verset qui ferme la première page] */
const CHOISIES: Record<string, [number, number]> = { "enfants 78": [0.98, 5] };
/** Quatre sourates, chez les enfants, s'écrivent un peu plus petit que les autres (à peu près comme chez les adolescents) : Al-Kâfirûn y tient sur une page, un verset par ligne ; Al-Masad sur une page, et « Abî Lahab » n'y est pas coupé ; At-Tîn, sans finir une page sur « au plus bas des bas », ni une ligne sur « sauf » ; Al-Ikhlâs, un verset par ligne (`UN_PAR_LIGNE`). Et une, chez les adultes, un peu plus grand : Al-Kawthar, un verset par ligne ; à la taille des autres, elle tenait en deux lignes, son deuxième verset coupé. [sa taille, en part de celle de l'âge] */
const TAILLES: Record<string, number> = { "enfants 95": 0.82, "enfants 109": 0.8, "enfants 111": 0.84, "enfants 112": 0.86, "adultes 108": 1.22 };
/** Al-Ikhlâs, chez les enfants : un verset par ligne (pilote, 24/12/2026 : « ahad » était seul sur la dernière). Son quatrième verset ne se coupe nulle part ailleurs sans dire le contraire (112:4) : il lui faut une ligne, donc une taille un peu plus petite. */
const UN_PAR_LIGNE = new Set(["enfants 112"]);
/** Deux sourates dont une page peut s'écrire plus petit que les autres, chez les enfants, quand c'est ce qui garde une condition avec sa réponse : An-Nâzi'ât, 34 à 39 (« quand viendra la catastrophe », puis « l'Enfer sera son refuge »), et At-Takwîr, 7 à 14 (« quand… », puis « chaque âme saura »). [la plus petite taille permise] */
const DEPUIS: Record<string, number> = { "enfants 79": 0.84, "enfants 81": 0.8 };
/** Ce que coûte un changement de taille d'une page à la suivante. Sur une page, toutes les lignes ont la même taille ; d'une page à l'autre, elle peut changer de quelques centièmes, à peine visibles, pour que les lignes se remplissent. */
const CHANGER = 60;
/** Une sourate apprise en deux leçons (PROGRAMME-SEANCE-PAR-SEANCE.md, étape 4) : la seconde ouvre une page, dans le Coran aux grands mots aussi. Un verset est alors à la même place dans les deux livres. */
const OUVRE: Record<number, number> = { 100: 7 };
/** Une suite trop longue pour une page à la taille de l'âge (`K.r`) : tant que ses mots y gardent au moins cette part de la taille de l'âge, elle reste entière (pilote, 24/12/2026). En dessous, la page serait nettement plus petite que ses voisines, dans un livre « en grands mots » : elle tourne alors à la seule place juste, et la suivante en rappelle le début. */
const MOINDRE_TAILLE_ENTIERE = 4 / 5;
/** Une sourate, page par page. La suite qui ne tient pas toujours sur une page est d'abord essayée entière, puis coupée une fois, avec son rappel. */
export const composerCoran = (S: Sourate, K: Couts["coran"][string], age: Age): ReturnType<typeof partager> => { if (!K.r) return partager(S, K, age); try { return partager(S, K, age, true); } catch { return partager(S, K, age); } };
/** Pour toute la sourate à la fois, le partage le plus calme. `entiere` : la suite `K.r` ne se coupe pas ; la page qui la porte, et elle seule, peut descendre jusqu'à `MOINDRE_TAILLE_ENTIERE`. */
const partager = (S: Sourate, K: Couts["coran"][string], age: Age, entiere = false) => {
  let T = Array.from({ length: age === "enfants" ? 10 : 8 }, (_, i) => (age === "enfants" ? 0.88 : 0.92) + i / 50); const normale = T[0], bas = entiere ? Array.from({ length: Math.round((normale - MOINDRE_TAILLE_ENTIERE) * 100) }, (_, i) => MOINDRE_TAILLE_ENTIERE + i / 100) : [];
  const seule = TAILLES[`${age} ${S.s}`], depuis0 = entiere ? 0 : DEPUIS[`${age} ${S.s}`]; T = [...bas, ...T]; if (seule) T = [seule]; else if (depuis0) T = [...Array.from({ length: Math.round((T[0] - depuis0) * 50) }, (_, i) => depuis0 + i / 50), ...T];
  const M = S.v.flatMap((v, k) => v.split(" ").map((mot, i, X) => ({ mot, v: k + 1, i, fin: i === X.length - 1 }))), N = M.length, [petite, choisie] = CHOISIES[`${age} ${S.s}`] ?? [0, K.c?.[age]], ems = T.map((k) => Math.round(CORAN[age] * k * 10) / 10), memo = T.map(() => new Map<number, Pleine | null>());
  const mur = M.findIndex((m) => m.v === OUVRE[S.s]); // aucune page ne passe par-dessus ce mot
  const apresVerset = (v?: number) => M.findIndex((m) => m.v === v && m.fin) + 1, tourne = entiere ? 0 : apresVerset(K.r?.[1]), portee = entiere ? [M.findIndex((m) => m.v === K.r![0]), apresVerset(K.r![2])] : null; // la seule place où la suite trop longue peut se couper ; ou les mots qu'elle prend, quand elle reste entière
  const bout = (i: number) => (UN_PAR_LIGNE.has(`${age} ${S.s}`) ? M.findIndex((m, k) => k >= i && m.fin) + 1 : 0); // là où une ligne doit finir, quand chaque verset a la sienne
  const coupe = (i: number, j: number) => { const l: number[] = []; for (let k = i; k < j; k++) { const m = M[k]; if (!l.length || l.at(-3) !== m.v) l.push(m.v, m.i, m.i + 1); else l[l.length - 1] = m.i + 1; } return l; };
  const ligne = (t: number, i: number, j: number) => { const cle = i * 1000 + j, large = (DR - G) / ems[t]; if (!memo[t].has(cle)) memo[t].set(cle, j === N || auMilieu(S, coupe(i, j)) ? juger(morceaux(S, coupe(i, j)), large, COURTE.coran, 4) : juger(morceaux(S, coupe(i, j)), large, undefined, SEUL)); return memo[t].get(cle)!; };
  const fin = (j: number) => { const m = M[j - 1]; return j === N ? 0 : K.l[m.v - 1][m.i]; }, page = (j: number) => { const m = M[j - 1]; return j === N || (m.v === K.c?.[age] && m.fin) ? 0 : j === tourne ? 4 : K.p[m.v - 1][m.i]; };
  // F[i][t] : la meilleure suite depuis le mot i, quand la page qui commence là est à la taille t.
  const F: (Suite | null)[][] = Array.from({ length: N + 1 }, () => T.map(() => null)); F[N] = T.map(() => ({ cout: 0, pages: [] }));
  const apres = (j: number, t: number): Suite | null => { if (j === N) return F[N][t]; let m: Suite | null = null; F[j].forEach((f, q) => { if (!f) return; const k = f.cout + CHANGER * Math.abs(T[q] - T[t]); if (!m || k < m.cout) m = { cout: k, pages: f.pages }; }); return m; };
  const depuis = (i: number, t: number, y0: number, choisie?: number): Suite | null => {
    const em = ems[t], place = BAS + 14 - y0, cap = Math.floor(place / (PAS[0] * em) + 1e-6); let ici = new Map<number, { cout: number; L: [number, number][] }>([[i, { cout: 0, L: [] }]]), mieux: Suite | null = null;
    for (let r = 1; r <= cap; r++) {
      const suite: typeof ici = new Map();
      for (const [a, x] of ici) for (let b = a + 1; b <= (i < mur ? mur : N); b++) { if (bout(a) && b !== bout(a)) continue; const l = ligne(t, a, b); if (!l) { if (b > a + 1) break; continue; } if (fin(b) < 0) continue; const k = x.cout + (l.cout + 2.2 * Math.max(0, 1 - T[t])) / T[t] + fin(b) * 2, y = suite.get(b); if (!y || k < y.cout) suite.set(b, { cout: k, L: [...x.L, [a, b]] }); }
      const pas = place / r / em, vide = Math.max(0, 1 - PAS[1] / pas), serre = Math.max(0, 1.72 - pas);
      for (const [b, x] of suite) { const p = page(b), f = apres(b, t); if (p < 0 || !f || (choisie && (M[b - 1].v !== choisie || !M[b - 1].fin)) || (portee && T[t] < normale && (i > portee[0] || b < portee[1]))) continue; const k = x.cout + f.cout + 0.8 + p * 0.5 + serre * 8 + (b === N ? 0.6 : 26) * vide * vide * (i ? 1 : 2) + [0, 5, 1.5][r <= 2 && N > 12 ? r : 0]; if (!mieux || k < mieux.cout) mieux = { cout: k, pages: [{ em, L: x.L }, ...f.pages] }; }
      ici = suite;
    }
    return mieux;
  };
  for (let i = N - 1; i > 0; i--) if (page(i) >= 0) T.forEach((_, t) => { F[i][t] = depuis(i, t, i === tourne ? HAUTS.rappel : HAUTS.suite); });
  let tout: Suite | null = null; T.forEach((k, t) => { const f = k < petite ? null : depuis(0, t, S.basmala ? HAUTS.basmala : HAUTS.nom, choisie); if (f && (!tout || f.cout < tout.cout)) tout = f; }); if (!tout) throw new Error(`${S.s}, ${age} : aucune page possible`);
  const P = (tout as Suite).pages, faibles: LigneFaible[] = [], lignes = P.flatMap((p) => p.L.map(([a, b]) => ({ a, b, l: ligne(ems.indexOf(p.em), a, b)! }))); for (const { a, b, l } of lignes) if (l.blanc > 0.8 || l.traits > 6) faibles.push({ ou: `${S.s}:${M[a].v}`, blanc: +l.blanc.toFixed(2), traits: l.traits, mots: M.slice(a, b).map((m) => m.mot + (m.fin ? " ۝" : "")).join(" ") });
  return { cout: (tout as Suite).cout, pages: P.map((p) => ({ em: p.em, L: p.L.map(([a, b]) => coupe(a, b)), ...(tourne && p.L[0][0] === tourne ? { rappel: [K.r![0], 0, S.v[K.r![0] - 1].split(" ").length] } : {}) })), faibles, lignes: lignes.length, blancs: lignes.map((x) => x.l.blanc), traits: lignes.map((x) => x.l.traits) };
};

type Rangees = { cout: number; c: number[]; blancs: number[]; forts: boolean[] };
/** Dans nos phrases et nos textes, une ligne ne finit pas sur un petit mot qui attend la suite (« dans », « vers », « avec »). Tout le reste se coupe où l'on veut. */
const PETITS = new Set(["في", "إلى", "على", "من", "مع", "عن", "ثم", "إن", "ما", "كان", "بعد", "قبل", "تحت", "قرب", "كل", "هذا", "هذه"]), petit = (m: string) => PETITS.has(m.replace(/\p{M}/gu, "").replace(/^[وف](?=في$|إلى$|على$|من$|مع$|عن$|هذ)/, ""));
export const souffles = (M: string[]) => M.map((m, i) => (i === M.length - 1 ? 0 : petit(m) ? 5 : /[.؟!:]$/.test(m) ? -0.3 : /،$/.test(m) ? -0.15 : 0));
/** Une rangée de leçon ou de révision. Elle va d'un bord à l'autre par ses seuls espaces ; quand ils seraient trop larges (deux mots courts), ses mots se ramassent au milieu (`ramasser`). Dans les sourates, la dernière rangée d'un verset peut rester au milieu. */
const jugee = (E: Parameters<typeof remplir>[0], large: number, f: Ecriture | undefined, T: Traits, derniere_: boolean): Pleine | null => {
  const l = juger(E, large, T && derniere_ ? COURTE.phrase : undefined, derniere_ ? 20 : undefined, f, T); if (T || !l || l.blanc <= 1 || !E.slice(1).some((e) => !e.pres)) return l;
  const r = ramasser(E, large, f ?? ARABE, T), v = r.P[0].x - (r.P[r.P.length - 1].x - r.P[r.P.length - 1].large); return { cout: 3 + 14 * (1 - v / large), blanc: 0.6, traits: r.traits, fort: false };
};
/** Où un verset d'un livre de lecture, ou une phrase à nous, va à la ligne : peu de rangées, et des rangées pleines ; une phrase à nous se coupe à sa virgule, jamais après un petit mot (« dans », « puis »). `null` : elle ne tient pas à cette taille. */
const composerPhrase = (livre: Lu, em: number, u: Unite, n: number, K0?: number[]): Rangees | null => {
  const N0 = notre(u.lignes[n - 1]), X = N0 ?? u.lignes[n - 1].split(" ").map((x) => x.slice(1)), K = N0 ? souffles(N0).map((x) => (x > 0 ? 14 : x < 0 ? 0 : 3)) : K0!, f: Ecriture | undefined = N0 ? COURANTE : undefined, v = finVerset(livre, u, u.phrases?.[n] ?? ""), [x0, x1] = PHRASE[enTable(livre) ? "table" : "bande"], N = X.length, memo = new Map<string, Rangees | null>(), T = traitsDe(livre);
  const suite = (a: number, r: number): Rangees | null => {
    if (a === N) return { cout: 0, c: [], blancs: [], forts: [] }; if (r === 5) return null; const cle = `${a} ${r}`; if (memo.has(cle)) return memo.get(cle)!; let m: Rangees | null = null;
    for (let b = a + 1; b <= N; b++) { if (f && N > 1 && (b - a === 1 || N - b === 1)) continue; const l = jugee(rangee(X, [a, b], v), (x1 - x0) / em, f, T, b === N); if (!l) { if (b > a + 1) break; continue; } if (K[b - 1] < 0) continue; const q = suite(b, r + 1), cout = (N === 1 ? 0 : l.cout) + K[b - 1] + 2.2; if (q && (!m || cout + q.cout < m.cout)) m = { cout: cout + q.cout, c: b < N ? [b, ...q.c] : [], blancs: [l.blanc, ...q.blancs], forts: [l.fort, ...q.forts] }; }
    memo.set(cle, m); return m;
  }; return suite(0, 0);
};
/** La taille des mots d'un petit texte : la plus grande, et la plus petite. Tout le texte tient sur sa page. */
const TEXTE_EM: Record<Age, [number, number]> = { enfants: [118, 78], adolescents: [104, 70], adultes: [92, 62] };
/** Deux lignes d'un petit texte ne se touchent pas : sous la queue d'un mot, le signe le plus haut du mot d'en dessous reste à distance (pilote, 25/12/2026 : « le ع de مَعَ […] touche presque la ligne suivante »). */
const aere = (M: string[], c: number[], em: number) => {
  const { haut, bas, x0, x1, pas, air } = TEXTES, R = [0, ...c].map((a, i) => pleine(M.slice(a, c[i] ?? M.length).map((mot) => ({ mot })), x0, x1, em, undefined, COURANTE, 1)), p = Math.min(pas[1] * em, (bas - haut) / R.length) / em;
  return R.slice(1).every((L, i) => R[i].every((x) => L.every((y) => Math.min(x.x, y.x) <= Math.max(x.x - x.large, y.x - y.large) || p - boite(x.mot!, COURANTE).b - boite(y.mot!, COURANTE).h >= air)));
};
/** Un petit texte : ses mots se suivent d'un bord à l'autre, du premier au dernier. On cherche la taille où toutes les lignes sont pleines, la dernière comprise, et où aucune ne touche la suivante. */
const composerTexte = (M: string[], age: Age) => {
  const [grand, petite] = TEXTE_EM[age], { haut, bas, x0, x1, pas } = TEXTES, K = souffles(M), N = M.length; let mieux: { cout: number; em: number; c: number[]; pire: number } | null = null;
  for (let em = grand; em >= petite; em--) {
    const rangs_ = Math.floor((bas - haut) / (pas[0] * em)), large = (x1 - x0) / em, memo = new Map<string, { cout: number; c: number[]; pire: number } | null>();
    const suite = (a: number, r: number): { cout: number; c: number[]; pire: number } | null => {
      if (a === N) return { cout: 0, c: [], pire: 0 }; if (r === rangs_) return null; const cle = `${a} ${r}`; if (memo.has(cle)) return memo.get(cle)!; let m: { cout: number; c: number[]; pire: number } | null = null;
      for (let b = a + 1; b <= N; b++) { const l = juger(M.slice(a, b).map((mot) => ({ mot })), large, undefined, 60, COURANTE, 1); if (!l) { if (b > a + 1) break; continue; } const q = suite(b, r + 1), cout = l.cout + K[b - 1]; if (q && (!m || cout + q.cout < m.cout)) m = { cout: cout + q.cout, c: b < N ? [b, ...q.c] : [], pire: Math.max(l.blanc, q.pire) }; }
      memo.set(cle, m); return m;
    }; const r = suite(0, 0); if (!r || !aere(M, r.c, em)) continue; const cout = r.cout + 40 * (1 - em / grand); if (!mieux || cout < mieux.cout) mieux = { cout, em, c: r.c, pire: r.pire };
  }
  if (!mieux) throw new Error(`un texte ne tient pas sur sa page : ${M.slice(0, 4).join(" ")}`); return mieux;
};
/** Les pages d'un livre de lecture : des pages pleines, et de même hauteur dans une leçon ; une page de colonnes ne porte pas d'autres lignes ; un passage ouvre sa page. */
export const composerLu = (livre: Lu, age: Age, unites: Unite[], K: Record<string, number[]>, pagesCoran: [number, number, number[][]][] = []) => {
  const coran: Record<string, [number, number[][]]> = {}, rangees: Record<string, number[]> = {}, tailles: Record<string, number> = {}, faibles: LigneFaible[] = [], P: [number, number, number][] = [], debuts: Record<string, number> = {};
  // Dans une leçon, les versets ont à peu près la même taille : celle du Coran aux grands mots, ou un peu moins. Chacun s'en écarte un peu quand ses rangées se remplissent mieux ainsi : un verset très court s'écrit
  // plus grand, un verset qui tient presque d'un trait s'écrit un peu plus petit. Jamais deux petits mots seuls aux deux bouts d'une longue bande.
  for (const u of unites) {
    if (u.sourate || seule(u)) continue; const V = u.lignes.flatMap((l, i) => (u.phrases?.[i + 1] || notre(l) ? [i + 1] : [])), memo = new Map<string, Rangees | null>(), corps = (k: number) => Math.round(CORAN[age] * k * 10) / 10; if (!V.length) continue; type Choix = { cout: number; k: number; r: Rangees };
    const rangees_ = (n: number, k: number) => { const cle = `${n} ${k}`; if (!memo.has(cle)) memo.set(cle, composerPhrase(livre, corps(k), u, n, K[`${u.s}:${n}`])); return memo.get(cle)!; };
    const pour = (n: number, base: number): Choix | null => { let m: Choix | null = null; for (let i = 67.5; i <= 125; i += 2.5) { const k = i / 100, r = k > base * 1.25 + 1e-9 ? null : rangees_(n, k); if (!r) continue; const cout = r.cout + (k < base ? 60 : 40) * Math.abs(k / base - 1); if (!m || cout < m.cout - 1e-9) m = { cout, k, r }; } return m; };
    let m: { cout: number; C: Choix[] } | null = null; for (const base of [1, 0.95, 0.9, 0.85, 0.8]) { const C = V.map((n) => pour(n, base)); if (!C.every((x): x is Choix => !!x)) continue; const cout = C.reduce((n, x) => n + x.cout, 0) / V.length + 14 * (1 - base); if (!m || cout < m.cout) m = { cout, C }; }
    if (!m) throw new Error(`${livre}, ${age}, ${u.code} : un verset ne tient pas`);
    V.forEach((n, j) => { const { k, r } = m!.C[j], X = notre(u.lignes[n - 1]) ?? u.lignes[n - 1].split(" ").map((x) => x.slice(1)); tailles[`${u.s}:${n}`] = corps(k); if (r.c.length) rangees[`${u.s}:${n}`] = r.c; [0, ...r.c].forEach((a, i) => { if (X.length > 1 && (r.forts[i] || r.blancs[i] > 0.8)) faibles.push({ ou: `${u.code} ligne ${n}`, blanc: +r.blancs[i].toFixed(2), mots: X.slice(a, r.c[i] ?? X.length).join(" ") }); }); });
  }
  for (const u of unites) {
    const N = u.lignes.length, neuves = nouvelles(livre, u), memo: ({ cout: number; P: [number, number][] } | undefined)[] = []; debuts[u.s] = P.length + 1;
    if (seule(u)) { P.push([u.s, 1, Math.max(1, N)]); if (u.code[0] === "T") { const r = composerTexte(motsDuTexte(u), age); rangees[`${u.s}:0`] = r.c; tailles[`${u.s}:0`] = r.em; if (r.pire > 0.8) faibles.push({ ou: u.code, blanc: +r.pire.toFixed(2), mots: u.titre! }); } continue; }
    // La leçon d'une sourate : ses pages sont celles du Coran aux grands mots, telles quelles. Une page de sourate porte des versets entiers.
    if (u.sourate) { const [v1, v2] = u.versets!; for (const [s, em, L] of pagesCoran) if (s === u.sourate && L[0][0] >= v1 && L.at(-1)!.at(-3)! <= v2) { const a = L[0][0] - v1 + 1; P.push([u.s, a, L.at(-1)!.at(-3)! - v1 + 1]); coran[`${u.s}:${a}`] = [em, L]; } continue; }
    const suite = (a: number): { cout: number; P: [number, number][] } => {
      if (a > N) return { cout: 0, P: [] }; if (memo[a]) return memo[a]!; let m = { cout: 1e9, P: [] as [number, number][] };
      for (let b = a === 1 && neuves > 1 ? neuves : a; b <= N; b++) {
        if (enTable(livre) && u.colonnes && a <= u.colonnes[1] && b > u.colonnes[1]) break; if (u.passages?.some((d) => d > a && d <= b)) break; const R = rangs(livre, age, u, a, b, rangees, tailles), p = placePour(livre, u, a), plein = (R.reduce((n, r) => n + r.h, 0) + p.e * (R.length - 1)) / (p.bas - p.y); if (plein > 1.0001) break;
        const q = suite(b + 1), vide = Math.max(0, 1 / 1.32 - plein), k = q.cout + 1 + 6 * vide * vide + 0.8 * (1 - plein) ** 2 + (R.filter((r) => "n" in r).length < 2 && plein < 0.6 ? 2 : 0); if (k < m.cout) m = { cout: k, P: [[a, b], ...q.P] };
      }
      return (memo[a] = m);
    }; const q = suite(1); if (q.cout > 1e8) throw new Error(`${livre}, ${age}, ${u.code} : une ligne ne tient sur aucune page`); q.P.forEach(([a, b]) => P.push([u.s, a, b]));
  }
  return { P, debuts, rangees, tailles, faibles, ...(Object.keys(coran).length ? { coran } : {}) };
};
/** Où une parole va à la ligne, et sa taille, un peu plus grande quand ses lignes sont courtes : les lignes les plus pleines, aux pauses de la parole quand c'est possible. `K` : ce que coûte une ligne qui finit sur chaque mot (`-1` : jamais ; négatif ailleurs qu'à -1 : une pause). Une parole est courte : un mot qui attend sa suite, ou un mot seul sur sa ligne sans pause devant lui, y coûtent plus cher que des mots un peu plus petits. */
export const composerParole = (mots: string[], K: number[], age: Age, f: Ecriture) => {
  // Une longue parole d'une seule ligne deviendrait trop petite pour cet âge : sa ligne s'allonge alors, jusqu'aux bords de la page.
  for (let part = MISE[age].large; ; part = Math.min(1, part + 0.02)) { const m = composerLarge(mots, K, age, f, part); if (m.em >= MISE[age].plancher || part === 1) return { ...m, part: Math.round(part * 100) / 100 }; }
};
const composerLarge = (mots: string[], K: number[], age: Age, f: Ecriture, part: number) => {
  const N = mots.length, max = N < 3 ? PAROLE[age] * 1.5 : PAROLE[age], haut = N < 3 ? max * 1.2 : max * 1.3; let mieux: { cout: number; em: number; L: string[]; blancs: number[] } | null = null;
  for (let em = haut; em >= max * 0.7; em -= 1) {
    const [g0, d0] = bordsParole(part), large = (d0 - g0) / em, memo = new Map<string, { cout: number; c: number[]; blancs: number[] } | null>();
    const suite = (a: number, n: number): { cout: number; c: number[]; blancs: number[] } | null => {
      if (a === N) return { cout: 0, c: [], blancs: [] }; if (n === 4) return null; const cle = `${a} ${n}`; if (memo.has(cle)) return memo.get(cle)!; let m: { cout: number; c: number[]; blancs: number[] } | null = null;
      for (let b = a + 1; b <= N; b++) { const E = mots.slice(a, b).map((mot) => ({ mot })); let l = juger(E, large, undefined, 60, f); if (l && l.blanc > 1 && b === N && E.length > 1) { const r = ramasser(E, large, f), v = r.P[0].x - (r.P[r.P.length - 1].x - r.P[r.P.length - 1].large); l = { cout: 3 + 14 * (1 - v / large), blanc: r.blanc, traits: r.traits, fort: false }; } if (!l) { if (b > a + 1) break; continue; } if (b < N && K[b - 1] === -1) continue; const q = suite(b, n + 1), cout = (N === 1 ? 0 : l.cout) + (b < N ? K[b - 1] * (K[b - 1] > 0 ? 3 : 1) : 0) + (N > 2 && b === a + 1 && (!a || (b === N && K[a - 1] >= 0)) ? 8 : 0) + 0.7; if (q && (!m || cout + q.cout < m.cout)) m = { cout: cout + q.cout, c: [b, ...q.c], blancs: [l.blanc, ...q.blancs] }; }
      memo.set(cle, m); return m;
    }; const r = suite(0, 0); if (!r || (em > PAROLE[age] && r.c.length > 1)) continue; const cout = r.cout + (em < max ? 18 : 3) * Math.abs(1 - em / max); // sur deux lignes, plus grand prendrait la place du dessin
    if (!mieux || cout < mieux.cout) { let a = 0; mieux = { cout, em: Math.round(em), L: r.c.map((b) => { const l = mots.slice(a, b).join(" "); a = b; return l; }), blancs: r.blancs }; }
  }
  if (!mieux) throw new Error(`cette parole ne tient pas : ${mots.join(" ")}`); return mieux;
};
export type Compose = ReturnType<typeof composerLu>;
export type { Lecture };
