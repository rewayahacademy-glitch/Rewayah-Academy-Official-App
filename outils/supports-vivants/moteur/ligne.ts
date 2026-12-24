/**
 * Une ligne arabe pleine, du bord droit au bord gauche, comme dans un Moushaf imprimé (directeur, 23/12/2026 : « Voici l'alignement que j'attends pour tous, y compris le coran »).
 *
 * Deux moyens, et deux seulement : l'espace entre les mots, et l'allongement des liaisons entre deux lettres, celui du calligraphe (le « kashida »). L'allongement se fait au dessin : le texte
 * gardé ne change jamais, et le contrôle continue de le comparer au Moushaf, signe pour signe. Aucune lettre n'est étirée, écrasée ni agrandie ; toute la page garde la même taille.
 *
 * Où l'on n'allonge jamais : après une lettre qui ne se lie pas à la suivante ; dans le nom d'Allah ; entre lâm et alif ; dans un mot de deux lettres ; devant ou sur une petite lettre ; après kâf,
 * dont la forme changerait ; entre une lettre qui porte un tanwîn et son alif, qui restent ensemble (pilote, 24/12/2026) ; et devant jîm, hâ et khâ, qui se dessinent sous la lettre d'avant (« مخ », « نج ») : le trait les séparerait. Les 465 liaisons du juz 'Amma ont été mesurées
 * (23/12/2026) : là où deux lettres se chevauchent, un trait fait gagner bien plus de place qu'ailleurs. Une liaison qui se comporte ainsi est donc écartée aussi, même si aucune règle ne la nomme.
 */
const TRAIT = "\u0640";
/** Les lettres qui se lient à la suivante, et après lesquelles on peut allonger. Ni alif, dâl, dhâl, râ, zây, wâw, tâ marboûta, hamza ; ni kâf ; ni l'alif maqsoura, qu'on laisse tranquille. */
const LIENT = new Set("بتثجحخسشصضطظعغفقلمنهيئ"), DESSOUS = new Set("جحخ"), TANWIN = /[\u064b\u08f0]/;
/** Le plus long trait entre deux lettres, en cadratins (pilote, 24/12/2026 : « à peu près la largeur de deux lettres ») : trois traits dans l'écriture du Moushaf, deux dans l'écriture courante, qui les a plus longs. */
export const LONG = 0.8;
const ALIFS = "اٱأإآ", DENTS = new Set("بتثنيئ");
const signe = (c: string) => /\p{M}/u.test(c) || (c >= "\u06d6" && c <= "\u06ed" && c !== "\u06de" && c !== "\u06e9");
/** Une vraie lettre. Tout le reste ne se lie à rien : le signe de prosternation (۩), celui du quart (۞), une marque de pause, un chiffre. Un trait ne se pose qu'entre deux lettres du même mot (pilote, 24/12/2026 : au verset 84:21, il allait jusqu'au signe). */
const lettre = (c: string) => /[\u0621-\u063a\u0641-\u064a\u0671-\u06d3]/.test(c);
const petite = (c: string) => "\u0670\u06e5\u06e6\u06e7\u06e8".includes(c);

/** Une place où allonger : après quel signe du mot, ce qu'elle coûte, et ce que gagne le mot avec un trait, deux traits, etc. */
type Endroit = { j: number; prix: number; gain: number[] };
/** Un mot mesuré, en cadratins : son avance, et le blanc que la police laisse avant et après son encre. */
export type Mot = { t: string; w: number; avant: number; apres: number; places: Endroit[] };
const C = 400;
/** Les deux écritures : celle du Moushaf, pour le Coran, au signe près ; l'écriture courante, pour tout le reste, où le yâ final porte ses deux points (pilote, 24/12/2026). */
export type Ecriture = "UthmanicHafs" | "Taha";
const toiles = new Map<Ecriture, { T: CanvasRenderingContext2D; vus: Map<string, Mot>; /** Combien de traits de la police font le plus long. */ traits: number }>();
const brute = (t: string, f: Ecriture): [number, number, number] => { const m = toiles.get(f)!.T.measureText(t); return [m.width / C, -m.actualBoundingBoxRight / C, (m.width - m.actualBoundingBoxLeft) / C]; };

/** À appeler quand les polices sont chargées. */
export const preparer = () => { for (const f of ["UthmanicHafs", "Taha"] as const) { const T = document.createElement("canvas").getContext("2d")!; T.font = `400 ${C}px ${f}`; T.direction = "rtl"; T.textAlign = "right"; toiles.set(f, { T, vus: new Map(), traits: 0 }); const un = (brute(`س${TRAIT.repeat(3)}ل`, f)[0] - brute(`س${TRAIT}ل`, f)[0]) / 2; if (!(un > 0.1)) throw new Error("la police n'allonge pas les liaisons"); toiles.get(f)!.traits = Math.floor(LONG / un); } };

/** Où le calligraphe allonge, le plus beau d'abord : après sîn et sâd, puis avant une dernière lettre, puis vers la fin du mot ; en dernier, juste après l'article. */
const places = (t: string, w: number, f: Ecriture): Endroit[] => {
  const L: [string, number, number][] = []; // les lettres, leur place, et la place d'après leurs signes
  for (let i = 0; i < t.length; i++) if (lettre(t[i])) { let j = i + 1; while (j < t.length && signe(t[j])) j++; L.push([t[i], i, j]); }
  const nu = L.map(([c]) => (ALIFS.includes(c) ? "ا" : c)).join(""); if (L.length < 3 || /لله/.test(nu) || t.includes(TRAIT)) return [];
  const article = nu.startsWith("ال") ? 1 : /^[وفبك]ال/.test(nu) ? 2 : -1, P: Endroit[] = [];
  L.forEach(([c, i, j], k) => {
    const s = L[k + 1]; if (!s || !LIENT.has(c) || s[0] === "ء" || DESSOUS.has(s[0]) || (c === "ل" && ALIFS.includes(s[0])) || TANWIN.test(t.slice(i, j)) || [...t.slice(i, j)].some((x) => petite(x) && x !== "\u0670")) return;
    const gain = [1, 2, 3].map((n) => brute(t.slice(0, j) + TRAIT.repeat(n) + t.slice(j), f)[0] - w); if (gain[0] < 0.04 || gain[0] > 0.35 || gain.some((v, n) => n && v - gain[n - 1] < 0.1)) return; gain.length = Math.min(3, toiles.get(f)!.traits);
    const fin = k + 2 === L.length, reste = L.length - 2 - k;
    let p = "سشصض".includes(c) ? 0 : fin && "هةدذ".includes(s[0]) ? 1 : fin && "الكطظ".includes(s[0] === "ٱ" ? "ا" : s[0]) ? 1.6 : DENTS.has(c) && "رزىي".includes(s[0]) ? 2.2 : fin ? 2.4 : 3;
    p += Math.min(3, reste) * 0.35 + (k === article ? 3 : 0) + (k === 0 ? 0.8 : 0); P.push({ j, prix: p, gain });
  });
  return P.sort((a, b) => a.prix - b.prix);
};
export const mesurer = (t: string, f: Ecriture = "UthmanicHafs"): Mot => { const vus = toiles.get(f)?.vus; if (!vus) throw new Error("preparer() d'abord"); let m = vus.get(t); if (!m) { const [w, avant, apres] = brute(t, f); m = { t, w, avant, apres, places: places(t, w, f) }; vus.set(t, m); } return m; };

/** Ce qui se pose sur une ligne : un mot, ou autre chose de large (`w`), comme la marque de fin de verset, qui reste près du mot qu'elle ferme (`pres`). */
export type Element = { mot?: string; w?: number; pres?: boolean; libre?: boolean };
/** Un élément placé : `x`, son bord droit, en cadratins depuis le bord gauche de la ligne ; `T`, les traits ajoutés au dessin : [après quel signe du mot, combien]. */
export type Place = Element & { x: number; T: [number, number][]; texte?: string; large: number };
/** Un mot avec ses traits. Le texte gardé, lui, n'en a jamais. */
export const allonger = (mot: string, T: [number, number][]) => { let s = "", i = 0; for (const [j, n] of T) { s += mot.slice(i, j) + TRAIT.repeat(n); i = j; } return s + mot.slice(i); };

const MINI = 0.2, BEAU = 0.34, ROSACE = 0.16, LARGE = 0.8;
/**
 * Jusqu'où une ligne allonge ses mots (pilote, 24/12/2026 : « pour un enfant qui apprend, une lettre étirée ressemble à une autre forme »). `3` : comme le calligraphe, pour les sourates et les paroles, qu'on sait déjà lire.
 * `1` : un seul petit trait dans un mot, et seulement quand les espaces deviendraient trop larges, pour un petit texte. `0` : aucun, dans une leçon ou une révision ; l'espace entre les mots fait seule la ligne pleine.
 */
export type Traits = 0 | 1 | 3;
/**
 * Remplit une ligne large de `large` cadratins. On cherche le partage le plus calme : peu de mots allongés, des traits courts, des espaces réguliers. Si les blancs restent trop larges (deux mots courts sur une ligne), les traits se partagent entre plusieurs liaisons, et un mot peut en porter deux : `fort`. Rend aussi l'espace entre deux mots.
 */
export const remplir = (E: Element[], large: number, f: Ecriture = "UthmanicHafs", traits: Traits = 3): { P: Place[]; blanc: number; traits: number; fort: boolean } => {
  const M = E.map((e) => (e.mot ? mesurer(e.mot, f) : null)), W = E.map((e, i) => M[i]?.w ?? e.w!), N = E.length, premier = M[0]?.avant ?? 0, dernier = M[N - 1]?.apres ?? 0;
  const joints = E.slice(1).map((e) => (e.pres ? 0 : 1)), n = joints.reduce((a: number, b) => a + b, 0), fixe = (N - 1 - n) * ROSACE;
  const reste = large - W.reduce((a, b) => a + b, 0) + premier + dernier - fixe; // ce que se partagent les espaces et les traits
  if (reste < n * MINI * 0.7 - 1e-6) throw new Error(`une ligne est trop longue : ${E.map((e) => e.mot ?? "·").join(" ")}`);
  const S = M.map((m, i) => ({ i, p: m && traits && !E[i].libre ? m.places[0] : undefined })).filter((s): s is { i: number; p: Endroit } => Boolean(s.p)).sort((a, b) => a.p.prix - b.p.prix).slice(0, 5), gagne = (p: Endroit, t: number) => (t ? p.gain[t - 1] : 0);
  let mieux = { cout: 1e18, T: [] as number[] };
  // `pris` : la place que prennent les traits.
  const chercher = (k: number, T: number[], pris: number, cout: number) => {
    if (cout >= mieux.cout) return;
    if (k === S.length) { const b = n ? (reste - pris) / n : 0; if (n && b < MINI && pris) return; const c = cout + (n ? n * (b > BEAU ? 26 * (b - BEAU) ** 2 : 60 * (b - BEAU) ** 2) : 40 * Math.abs(reste - pris)); if (c < mieux.cout) mieux = { cout: c, T: [...T] }; return; }
    for (let t = 0; t <= Math.min(traits, S[k].p.gain.length); t++) chercher(k + 1, [...T, t], pris + gagne(S[k].p, t), cout + (t ? (0.35 + 0.3 * S[k].p.prix + 0.16 * t * t) * (traits === 1 ? 4 : 1) : 0));
  };
  chercher(0, [], 0, 0); const T: [number, number][][] = E.map(() => []); S.forEach((s, k) => { if (mieux.T[k]) T[s.i] = [[s.p.j, mieux.T[k]]]; }); let pris = S.reduce((a, s, k) => a + gagne(s.p, mieux.T[k] ?? 0), 0), fort = false;
  const vide = () => (n ? (reste - pris) / n : reste - pris);
  if (!n) { const p = S[0]?.p; if (p) { let t = 0; while (t < Math.min(traits, p.gain.length) && gagne(p, t + 1) <= reste) t++; T[S[0].i] = t ? [[p.j, t]] : []; pris = gagne(p, t); } } // un mot seul : à peine allongé, jamais jusqu'au bord
  if (n && traits === 3 && vide() > LARGE) {
    // Un trait après l'autre, là où il se voit le moins : jamais plus de deux places dans un mot.
    fort = true; const Q = M.flatMap((m, i) => (m && !E[i].libre ? m.places.slice(0, 2).map((p) => ({ i, p, t: T[i].find(([j]) => j === p.j)?.[1] ?? 0 })) : [])), but = 0.7;
    for (;;) { const X = Q.filter((q) => q.t < q.p.gain.length && vide() > but).map((q) => ({ q, c: q.p.prix * 0.5 + 0.32 * (2 * q.t + 1) * 0.5 + (q.t ? 0 : 0.6) })).sort((a, b) => a.c - b.c); if (!X.length) break; const { q } = X[0]; pris += gagne(q.p, q.t + 1) - gagne(q.p, q.t); q.t++; }
    T.forEach((_, i) => { T[i] = Q.filter((q) => q.i === i && q.t).map((q): [number, number] => [q.p.j, q.t]).sort((a, b) => a[0] - b[0]); });
  }
  // La vraie largeur de chaque mot, traits compris : deux places dans un mot ne s'ajoutent pas tout à fait.
  const X = E.map((e, i) => (T[i].length ? allonger(e.mot!, T[i]) : e.mot)), V = X.map((x, i) => (T[i].length ? brute(x!, f) : null)), l = W.map((w, i) => V[i]?.[0] ?? w), a0 = V[0]?.[1] ?? premier, a1 = V[N - 1]?.[2] ?? dernier, place = large - l.reduce((a, b) => a + b, 0) + a0 + a1 - fixe, blanc = n ? place / n : 0;
  let x = large + a0; const P: Place[] = E.map((e, i) => { if (i) x -= joints[i - 1] ? blanc : ROSACE; const p: Place = { ...e, x, T: T[i], large: l[i], texte: X[i] }; x -= l[i]; return p; });
  return { P, blanc: n ? blanc : place, traits: T.flat().reduce((a, [, t]) => a + t, 0), fort };
};
export type Remplie = ReturnType<typeof remplir>;
/**
 * La dernière ligne d'une sourate, ou d'un verset dans un livre de lecture : pleine, si elle peut l'être ; sinon (`courte` : le plus grand blanc permis), au milieu, comme dans un Moushaf imprimé : ses mots à leur
 * distance habituelle, sans aucun trait. Une seule ligne d'un seul mot reste aussi au milieu (`pleine`, dans dessin.ts).
 */
export const derniere = (E: Element[], large: number, courte: number, f: Ecriture = "UthmanicHafs", traits: Traits = 3): Remplie & { milieu?: boolean } => {
  const r = remplir(E, large, f, traits); if (!E.slice(1).some((e) => !e.pres) || r.blanc <= courte) return r;
  const M = E.map((e) => (e.mot ? mesurer(e.mot, f) : null)), W = E.map((e, i) => M[i]?.w ?? e.w!), a0 = M[0]?.avant ?? 0, a1 = M[E.length - 1]?.apres ?? 0, ecarts = E.map((e, i): number => (!i ? 0 : e.pres ? ROSACE : BEAU)), l = W.reduce((a, b) => a + b, 0) + ecarts.reduce((a, b) => a + b, 0) - a0 - a1;
  let x = (large + l) / 2 + a0; const P: Place[] = E.map((e, i) => { x -= ecarts[i]; const p: Place = { ...e, x, T: [], large: W[i], texte: e.mot }; x -= W[i]; return p; }); return { P, blanc: BEAU, traits: 0, fort: false, milieu: true };
};
/** Une parole de deux ou trois mots courts, seule dans sa bande : allongée autant que permis, puis posée au milieu, ses mots à une distance de lecture ; jamais perdus aux deux bouts. Ailleurs, une ligne pleine. */
export const ramasser = (E: Element[], large: number, f: Ecriture, traits: Traits = 3, trop = 1, ecart = 0.6): Remplie & { milieu?: boolean } => {
  const r = remplir(E, large, f, traits), n = E.slice(1).filter((e) => !e.pres).length; if (!n || r.blanc <= trop) return r;
  const vide = (n * (r.blanc - ecart)) / 2; let k = 0; const P = r.P.map((p, i) => { if (i && !p.pres) k++; return { ...p, x: p.x - vide + k * (r.blanc - ecart) }; }); return { ...r, P, blanc: ecart, milieu: true };
};
