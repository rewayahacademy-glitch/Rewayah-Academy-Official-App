/**
 * Le dessin des pages qui annoncent (directeur, 02/01/2027 : « Les pages de résumé ou d'annonce des chapitres sont moches visuellement trop chargées, je veux d'autres styles »).
 *
 * Une page qui annonce dit une seule chose, en grand : un nom, une phrase, un signe ou un dessin. Ce que l'enseignant doit savoir est dans « À dire » ; ce que l'élève apprend, il le voit à la page d'après. Quatre pages, quatre dessins,
 * pour qu'on sache où l'on est sans lire : l'ouverture d'un livre est violette d'un bord à l'autre ; l'annonce d'un chapitre est une grande porte posée au bas de la page ; celle d'une partie illustrée, une scène ; la fin d'un
 * chapitre, des mots qu'on sait lire.
 */
import { BAS, c, coins, DR, G, LARGE, largeur, ornement, phrase, r2, rect, rond, t, TITRE } from "./dessin";
import { air, coupees, place, retourner } from "./langue";

/** Là où finit la couleur d'une page pleine : le numéro reste dessous, sur le fond de la page. */
export const PIED = 1596;
/** Une porte : un rectangle fini en arche ; le motif de l'académie. */
export const porte = (x: number, y: number, l: number, h: number, coul: string) => coins(x, y, l, h, [l / 2, l / 2, 0, 0], coul);
/** Un petit mot qui annonce le suivant (« à », « le », « aux ») n'aime pas finir une ligne. */
const PETIT_MOT = /^(à|aux?|c'est|ce|chez|dans|de|des|du|elle|en|et|ils?|la|les?|ne|on|ou|où|par|qu'on|que|qui|sa|sans|se|ses|son|sur|ta|tes|ton|un|une|vos|votre|a|an|and|at|by|for|in|is|it|of|or|the|to|we|what|with|you|your)$/i;
/** Une phrase va à la ligne là où ses lignes se ressemblent le plus : le moins de lignes possible, jamais un petit mot seul sur la dernière, et le moins possible au bout d'une ligne. */
export const auFil = (s: string, large: number, taille: number, g = 600, f?: string) => {
  const M = s.split(" "), W = M.map((m) => largeur(m, taille, f, g)), e = largeur("a a", taille, f, g) - 2 * largeur("a", taille, f, g), memo = new Map<number, { n: number; c: number; L: string[] }>();
  const suite = (a: number): { n: number; c: number; L: string[] } => {
    if (a === M.length) return { n: 0, c: 0, L: [] }; if (memo.has(a)) return memo.get(a)!; let m = { n: 1e9, c: 1e9, L: [] as string[] }, w = -e;
    for (let b = a + 1; b <= M.length; b++) { w += W[b - 1] + e; if (w > large && b > a + 1) break; const q = suite(b), k = { n: q.n + 1, c: q.c + (1 - w / large) ** 2 + (b < M.length && PETIT_MOT.test(M[b - 1]) ? 0.06 : 0), L: [M.slice(a, b).join(" "), ...q.L] }; if (k.n < m.n || (k.n === m.n && k.c < m.c)) m = k; }
    memo.set(a, m); return m;
  }; return coupees(suite(0).L, s, large);
};
/** Où l'on en est : un point par chapitre ; ceux qu'on a faits sont pleins, celui d'ici est un trait. */
export const points = (k: number, n: number, y: number, plein: string, vide: string) => retourner(500, () => { const pas = 34, L = (n - 1) * pas + 34; let x = 500 - L / 2, s = ""; for (let i = 1; i <= n; i++) { const ici = i === k; s += ici ? rect(x, y - 8, 50, 16, plein, 8) : rond(x + 8, y, 8, i < k ? plein : vide); x += ici ? 50 + 18 : pas; } return s; });
/** Le haut d'une page qui annonce : « Chapitre 3 », le nom, une phrase. Rend aussi la ligne où il finit. */
export const annoncer = (ou: string, nom: string, dit: string, y: number, T: { ou: number; nom: number; dit: number }, large = 820): [string, number] => {
  const N = auFil(nom, large, T.nom, 700, TITRE), P = auFil(dit, large, T.dit); let z = y + T.ou, s = t(ou, 500, z - air(T.nom * 0.24), T.ou, c.accent, { g: 700 }); z += T.nom * 1.08 + 10; s += phrase(N, 500, z, T.nom, c.surLavis, { f: TITRE, g: 700 }, 1.1); z += (N.length - 1) * T.nom * 1.1 + T.dit * 1.5 + 14; s += phrase(P, 500, z + air(T.nom * 0.24), T.dit, c.encre, {}, 1.36);
  return [s, z + (P.length - 1) * T.dit * 1.36 + T.dit * 0.4];
};
/** Une ligne d'un sommaire : `signe`, le numéro dans sa porte, ou rien pour l'ornement ; `bout`, ce qui est dit au bout de la ligne. */
export type Ligne = { porte: string; nom: string; bout?: string };
/** L'ouverture d'un livre : violette d'un bord à l'autre, le nom du livre en haut, puis ses chapitres, un par ligne. Rien d'autre. */
export const couverture = (titre: string, sous: string, R: Ligne[], T = 46) => {
  const grand = Math.min(104, 800 / largeur(titre, 1, TITRE, 700)), y0 = 470, h = (PIED - 50 - y0) / R.length, k = Math.min(1.15, h / 104), bout = Math.max(0, ...R.map((r) => (r.bout ? largeur(r.bout, T * 0.72) + 30 : 0))), x = G + 62 + 60 * k + 34, taille = Math.min(T, ...R.map((r) => ((DR - 30 - bout - x) / largeur(r.nom, 1, undefined, 700))));
  return rect(0, 0, LARGE, PIED, c.fort) + ornement(500, 128, 116, c.douxFort) + t(titre, 500, 316, grand, c.surFort, { f: TITRE, g: 700 }) + t(sous, 500, 386 + air(26), Math.min(40, 840 / largeur(sous, 1)), c.douxFort) + retourner(500, () => R.map((r, i) => {
    const m = y0 + (i + 0.5) * h; return (r.porte ? porte(G + 30, m - 36 * k, 60 * k, 72 * k, c.douxFort) + t(r.porte, G + 30 + 30 * k, m + 17 * k, 38 * k, c.fort, { f: TITRE, g: 700 }) : ornement(G + 30 + 30 * k, m, 70 * k, c.douxFort)) + t(r.nom, x, m + taille * 0.34, taille, c.surFort, { a: "start", g: 700 }) + (r.bout ? t(r.bout, DR - 20, m + T * 0.25, T * 0.72, c.douxFort, { a: "end" }) : "");
  }).join(""));
};
export { BAS, r2, place };
