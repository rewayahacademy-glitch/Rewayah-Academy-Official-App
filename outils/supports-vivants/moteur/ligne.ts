/**
 * Une ligne arabe pleine, du bord droit au bord gauche, comme dans un Moushaf imprimé (directeur, 23/12/2026 : « Voici l'alignement que j'attends pour tous, y compris le coran »).
 *
 * Deux moyens, et deux seulement : l'espace entre les mots, et l'allongement des liaisons entre deux lettres, celui du calligraphe (le « kashida »). L'allongement se fait au dessin : le texte
 * gardé ne change jamais, et le contrôle continue de le comparer au Moushaf, signe pour signe. Aucune lettre n'est étirée, écrasée ni agrandie ; toute la page garde la même taille.
 *
 * Où l'on n'allonge jamais : après une lettre qui ne se lie pas à la suivante ; dans le nom d'Allah ; entre lâm et alif ; dans un mot de deux lettres ; devant ou sur une petite lettre ; après kâf,
 * dont la forme changerait ; et devant jîm, hâ et khâ, qui se dessinent sous la lettre d'avant (« مخ », « نج ») : le trait les séparerait. Les 465 liaisons du juz 'Amma ont été mesurées
 * (23/12/2026) : là où deux lettres se chevauchent, un trait fait gagner bien plus de place qu'ailleurs. Une liaison qui se comporte ainsi est donc écartée aussi, même si aucune règle ne la nomme.
 */
const TRAIT = "\u0640";
/** Les lettres qui se lient à la suivante, et après lesquelles on peut allonger. Ni alif, dâl, dhâl, râ, zây, wâw, tâ marboûta, hamza ; ni kâf ; ni l'alif maqsoura, qu'on laisse tranquille. */
const LIENT = new Set("بتثجحخسشصضطظعغفقلمنهيئ"), DESSOUS = new Set("جحخ"), LONG = 6;
const ALIFS = "اٱأإآ", DENTS = new Set("بتثنيئ");
const signe = (c: string) => /\p{M}/u.test(c) || (c >= "\u06d6" && c <= "\u06ed" && c !== "\u06de" && c !== "\u06e9");
const petite = (c: string) => "\u0670\u06e5\u06e6\u06e7\u06e8".includes(c);

/** Une place où allonger : après quel signe du mot, ce qu'elle coûte, et ce que gagne le mot avec un trait, deux traits, etc. */
type Endroit = { j: number; prix: number; gain: number[] };
/** Un mot mesuré, en cadratins : son avance, et le blanc que la police laisse avant et après son encre. */
export type Mot = { t: string; w: number; avant: number; apres: number; places: Endroit[] };
const toile = document.createElement("canvas").getContext("2d")!, vus = new Map<string, Mot>(); let police = "";
const C = 400;
const brute = (t: string): [number, number, number] => { const m = toile.measureText(t); return [m.width / C, -m.actualBoundingBoxRight / C, (m.width - m.actualBoundingBoxLeft) / C]; };

/** À appeler quand la police est chargée. */
export const preparer = (famille = "UthmanicHafs") => { police = famille; vus.clear(); toile.font = `400 ${C}px ${famille}`; toile.direction = "rtl"; toile.textAlign = "right"; if (!(brute(`س${TRAIT.repeat(3)}ل`)[0] - brute("سل")[0] > 0.3)) throw new Error("la police n'allonge pas les liaisons"); };

/** Où le calligraphe allonge, le plus beau d'abord : après sîn et sâd, puis avant une dernière lettre, puis vers la fin du mot ; en dernier, juste après l'article. */
const places = (t: string, w: number): Endroit[] => {
  const L: [string, number, number][] = []; // les lettres, leur place, et la place d'après leurs signes
  for (let i = 0; i < t.length; i++) if (!signe(t[i])) { let j = i + 1; while (j < t.length && signe(t[j])) j++; L.push([t[i], i, j]); }
  const nu = L.map(([c]) => (ALIFS.includes(c) ? "ا" : c)).join(""); if (L.length < 3 || /لله/.test(nu) || nu.includes(TRAIT)) return [];
  const article = nu.startsWith("ال") ? 1 : /^[وفبك]ال/.test(nu) ? 2 : -1, P: Endroit[] = [];
  L.forEach(([c, i, j], k) => {
    const s = L[k + 1]; if (!s || !LIENT.has(c) || s[0] === "ء" || DESSOUS.has(s[0]) || (c === "ل" && ALIFS.includes(s[0])) || [...t.slice(i, j)].some((x) => petite(x) && x !== "\u0670")) return;
    const gain = Array.from({ length: LONG }, (_, n) => brute(t.slice(0, j) + TRAIT.repeat(n + 1) + t.slice(j))[0] - w); if (gain[0] < 0.04 || gain[0] > 0.35 || gain.some((v, n) => n && v - gain[n - 1] < 0.1)) return;
    const fin = k + 2 === L.length, reste = L.length - 2 - k;
    let p = "سشصض".includes(c) ? 0 : fin && "هةدذ".includes(s[0]) ? 1 : fin && "الكطظ".includes(s[0] === "ٱ" ? "ا" : s[0]) ? 1.6 : DENTS.has(c) && "رزىي".includes(s[0]) ? 2.2 : fin ? 2.4 : 3;
    p += Math.min(3, reste) * 0.35 + (k === article ? 3 : 0) + (k === 0 ? 0.8 : 0); P.push({ j, prix: p, gain });
  });
  return P.sort((a, b) => a.prix - b.prix);
};
export const mesurer = (t: string): Mot => { if (!police) throw new Error("preparer() d'abord"); let m = vus.get(t); if (!m) { const [w, avant, apres] = brute(t); m = { t, w, avant, apres, places: places(t, w) }; vus.set(t, m); } return m; };

/** Ce qui se pose sur une ligne : un mot, ou autre chose de large (`w`), comme la marque de fin de verset, qui reste près du mot qu'elle ferme (`pres`). */
export type Element = { mot?: string; w?: number; pres?: boolean; libre?: boolean };
/** Un élément placé : `x`, son bord droit, en cadratins depuis le bord gauche de la ligne ; `n`, les traits ajoutés au dessin, à la place `j`. */
export type Place = Element & { x: number; n: number; j: number; texte?: string; large: number };

const MINI = 0.2, BEAU = 0.34, ROSACE = 0.16;
/**
 * Remplit une ligne large de `large` cadratins. On cherche le partage le plus calme : peu de mots allongés, des traits courts, des espaces réguliers. `traits` : le plus long trait permis ;
 * 0 : seulement l'espace entre les mots. Rend aussi l'espace trouvé entre deux mots.
 */
export const remplir = (E: Element[], large: number, traits = 3): { P: Place[]; blanc: number; traits: number } => {
  const M = E.map((e) => (e.mot ? mesurer(e.mot) : null)), W = E.map((e, i) => M[i]?.w ?? e.w!), N = E.length, premier = M[0]?.avant ?? 0, dernier = M[N - 1]?.apres ?? 0;
  const joints = E.slice(1).map((e) => (e.pres ? 0 : 1)), n = joints.reduce((a: number, b) => a + b, 0), fixe = (N - 1 - n) * ROSACE;
  const reste = large - W.reduce((a, b) => a + b, 0) + premier + dernier - fixe; // ce que se partagent les espaces et les traits
  if (reste < n * MINI * 0.7 - 1e-6) throw new Error(`une ligne est trop longue : ${E.map((e) => e.mot ?? "·").join(" ")}`);
  const S = traits ? M.map((m, i) => ({ i, p: m && !E[i].libre ? m.places[0] : undefined })).filter((s): s is { i: number; p: Endroit } => Boolean(s.p)).sort((a, b) => a.p.prix - b.p.prix).slice(0, 5) : [], gagne = (p: Endroit, t: number) => (t ? p.gain[t - 1] : 0);
  let mieux = { cout: 1e18, T: [] as number[] };
  // `pris` : la place que prennent les traits.
  const chercher = (k: number, T: number[], pris: number, cout: number) => {
    if (cout >= mieux.cout) return;
    if (k === S.length) { const b = n ? (reste - pris) / n : 0; if (n && b < MINI && pris) return; const c = cout + (n ? n * (b > BEAU ? 26 * (b - BEAU) ** 2 : 60 * (b - BEAU) ** 2) : 40 * Math.abs(reste - pris)); if (c < mieux.cout) mieux = { cout: c, T: [...T] }; return; }
    for (let t = 0; t <= Math.min(traits, LONG); t++) chercher(k + 1, [...T, t], pris + gagne(S[k].p, t), cout + (t ? 0.35 + 0.3 * S[k].p.prix + 0.16 * t * t : 0));
  };
  chercher(0, [], 0, 0); const T = new Map(S.map((s, k) => [s.i, mieux.T[k] ?? 0])), pris = S.reduce((a, s) => a + gagne(s.p, T.get(s.i)!), 0), somme = [...T.values()].reduce((a, b) => a + b, 0), blanc = n ? (reste - pris) / n : 0;
  let x = large + premier; const P: Place[] = E.map((e, i) => {
    if (i) x -= joints[i - 1] ? blanc : ROSACE; const t = T.get(i) ?? 0, j = M[i]?.places[0]?.j ?? 0, l = W[i] + (t ? gagne(M[i]!.places[0], t) : 0), p: Place = { ...e, x, n: t, j, large: l, texte: e.mot && (t ? e.mot.slice(0, j) + TRAIT.repeat(t) + e.mot.slice(j) : e.mot) }; x -= l; return p;
  });
  return { P, blanc, traits: somme };
};
