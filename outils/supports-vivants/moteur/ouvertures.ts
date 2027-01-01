/**
 * La page qui ouvre un livre de classe (directeur, 24/12/2026 : « Donne une page de début qui annonce, qui montre, qui résume, qui donne des consignes à l'élève et à l'enseignant, bien joli »).
 * La même dans tous les livres : le nom du livre dans l'arche ; ce qu'il contient, une porte par partie, avec la page où elle commence ; puis deux encadrés, l'élève et l'enseignant.
 *
 * Aucun mot n'est écrit ici, sauf les deux titres qui reviennent : les autres viennent d'outils/supports-classe/ouvertures.json. Un enfant est tutoyé ; un adolescent, un adulte, est vouvoyé. Aucun texte du Coran.
 * « Apprendre à lire » a la même page dans `annonces.ts`, avec les mêmes petits outils (porte, encadré, puces).
 */
import { BAS, c, cadre, coins, DR, G, largeur, ornement, phrase, pied, r2, rect, t, TITRE, trait } from "./dessin";
import type { Age, Sourate } from "./classe";
import { coupees, retourner } from "./langue";

type Consignes = { eleve: { tu: string[]; vous: string[] }; enseignant: string[] };
/** `parts` : où commence chacune des huit parts du juz, telles que le Moushaf les marque (l'étoile ۞) : [sourate, verset]. */
export type Ouvertures = { coran: Consignes & { titre: string; sous: string; parts: [number, number][] } };
/** Une ligne de ce que le livre contient : `porte`, son numéro, ou 0 pour l'ornement ; son nom ; ce qu'elle a dedans ; où elle commence. */
type Rang = { porte: number; nom: string; dit: string; page: string };

/** Une porte : un rectangle fini en arche. */
const porte = (x: number, y: number, l: number, h: number, coul: string) => coins(x, y, l, h, [l / 2, l / 2, 0, 0], coul);
const puce = (cx: number, cy: number) => porte(cx - 10, cy - 14, 20, 26, c.accent);
/** Une phrase va à la ligne là où ses lignes se ressemblent le plus : le moins de lignes possible, et jamais un petit mot seul sur la dernière. */
const auFil = (s: string, place: number, taille: number) => {
  const M = s.replaceAll(" ?", "\u00a0?").replaceAll(" :", "\u00a0:").split(" "), W = M.map((m) => largeur(m, taille)), e = largeur("a a", taille) - 2 * largeur("a", taille), memo = new Map<number, { n: number; c: number; L: string[] }>();
  const suite = (a: number): { n: number; c: number; L: string[] } => {
    if (a === M.length) return { n: 0, c: 0, L: [] }; if (memo.has(a)) return memo.get(a)!; let m = { n: 1e9, c: 1e9, L: [] as string[] }, w = -e;
    for (let b = a + 1; b <= M.length; b++) { w += W[b - 1] + e; if (w > place && b > a + 1) break; const q = suite(b), k = { n: q.n + 1, c: q.c + (1 - w / place) ** 2, L: [M.slice(a, b).join(" "), ...q.L] }; if (k.n < m.n || (k.n === m.n && k.c < m.c)) m = k; }
    memo.set(a, m); return m;
  }; return coupees(suite(0).L, s, place);
};
/** Un encadré crème, comme partout ce qui est en français : son titre, puis ses phrases. `H` : sa hauteur, celle de son voisin s'il est plus haut. */
const encadre = (titre: string, L: string[], x: number, l: number, taille: number) => {
  const marge = 24, retrait = 38, saut = 1.32, entre = 13, M = L.map((s) => auFil(s, l - 2 * marge - retrait, taille)), h = 80 + M.reduce((n, m) => n + m.length * taille * saut, 0) + entre * (M.length - 1) + 24;
  return { h, dessine: (y: number, H: number) => retourner(x + l / 2, () => { let k = y + 80, s = coins(x, y, l, H, [28, 28, 28, 28], c.autre) + t(titre, x + marge, y + 54, 35, c.surAutre, { a: "start", f: TITRE, g: 700 }); for (const m of M) { s += puce(x + marge + 12, k + taille * 0.62) + phrase(m, x + marge + retrait, k + taille * 0.96, taille, c.encre, { a: "start" }, saut); k += m.length * taille * saut + entre; } return s; }) };
};

/** La page : `R`, ce que le livre contient, une ligne par partie. */
const ouverture = (o: Consignes & { titre: string; sous: string }, R: Rang[], age: Age, n: number) => {
  const haut = 54, arche = 330, y0 = haut + arche, l = 443, E = encadre("Pour l'élève", age === "enfants" ? o.eleve.tu : o.eleve.vous, G, l, 32), M = encadre("Pour l'enseignant", o.enseignant, DR - l, l, 32), H = Math.max(E.h, M.h), y1 = BAS - H, h = (y1 - 18 - y0) / R.length;
  const grand = Math.min(88, 780 / largeur(o.titre, 1, TITRE, 700)), petit = Math.min(36, 780 / largeur(o.sous, 1));
  let s = cadre() + `<path d="M${G} ${y0}V${haut + 180}C${G} ${haut + 70} 250 ${haut} 500 ${haut}S${DR} ${haut + 70} ${DR} ${haut + 180}V${y0}Z" fill="${c.fort}"/>` + ornement(500, haut + 86, 88, c.douxFort) + t(o.titre, 500, haut + 224, grand, c.surFort, { f: TITRE, g: 700 }) + t(o.sous, 500, haut + 282, petit, c.douxFort);
  s += retourner(500, () => { let s = rect(G, y0, 104, h * R.length, c.lavis); R.forEach((x, i) => {
    const y = y0 + i * h, m = y + h / 2; if (i) s += trait(G, y, DR, y, c.filet, 2.4);
    s += (x.porte ? porte(G + 26, m - 34, 52, 66, c.accent) + t(String(x.porte), G + 52, m + 18, 33, c.fond, { f: TITRE, g: 700 }) : ornement(G + 52, m, 62, c.accent)) + t(x.nom, G + 130, m - 6, 34, c.surLavis, { a: "start", g: 700 }) + t(x.dit, G + 130, m + 32, 31, c.doux, { a: "start" }) + t(x.page, DR - 28, m + 32, 31, c.surLavis, { a: "end", g: 700 });
  }); return s; });
  return s + `<path d="M${G} ${y0}V${r2(y1 - 34)}a16 16 0 0 0 16 16H${DR - 16}a16 16 0 0 0 16 -16V${y0}" fill="none" stroke="${c.violet}" stroke-width="3"/>` + E.dessine(y1, H) + M.dessine(y1, H) + pied(n);
};

/** « d'An-Naba' », « de Quraysh » ; et une majuscule en tête d'une ligne. */
const de = (nom: string) => (/^'?[AÂEIOU]/.test(nom) ? `d'${nom}` : `de ${nom}`), grande = (s: string) => s[0].toUpperCase() + s.slice(1);
/** Dans une phrase, {1} est le nom de la sourate 1, {de 78} « d'An-Naba' ». */
export const nommer = (s: string, nom: (s: number) => string) => s.replace(/\{(de )?(\d+)\}/g, (_, d, n) => (d ? de(nom(Number(n))) : nom(Number(n))));
const liste = (X: string[]) => (X.length > 1 ? `${X.slice(0, -1).join(", ")} et ${X.at(-1)}` : X[0]);
/** « Juz 'Amma en grands mots » : Al-Fatiha, puis les huit parts du juz. `noms` : le nom de chaque sourate en lettres latines, dans l'écriture de l'académie, comme « Les sourates courtes » et la feuille « À dire ». `P` : les pages du livre, pour dire où chacune commence. */
export const ouvrirJuzAmma = (o: Ouvertures["coran"], age: Age, coran: Sourate[], noms: Record<string, string>, P: [number, number, number[][], number[]?][], n: number) => {
  const S = coran.filter((x) => x.s > 1).sort((a, b) => a.s - b.s), nom = (s: number) => noms[s], page = (s: number, v: number) => `page ${P.findIndex((p) => p[0] === s && p[2].some((l) => l.some((x, j) => j % 3 === 0 && x === v))) + 1}`, fatiha = coran.find((x) => x.s === 1)!;
  const R: Rang[] = o.parts.map(([s, v], i) => {
    const [s2, v2] = o.parts[i + 1] ?? [115, 1], X = S.filter((x) => x.s >= s && (x.s < s2 || (x.s === s2 && v2 > 1))), versets = X.reduce((k, x) => k + (x.s === s2 ? v2 - 1 : x.v.length) - (x.s === s ? v - 1 : 0), 0), dernier = X.at(-1)!.s;
    return { porte: i + 1, nom: v === 1 && X.length < 5 ? liste(X.map((x) => nom(x.s))) : grande(`${de(nom(s))}${v > 1 ? `, verset ${v},` : ""} à ${nom(dernier)}${dernier === s2 ? `, verset ${v2 - 1}` : ""}`), dit: `${versets} versets`, page: page(s, v) };
  });
  return ouverture({ ...o, sous: nommer(o.sous, nom) }, [{ porte: 0, nom: nom(1), dit: `${fatiha.v.length} versets`, page: page(1, 1) }, ...R], age, n);
};
