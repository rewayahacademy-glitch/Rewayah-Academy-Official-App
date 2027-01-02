/**
 * La page qui ouvre « Juz 'Amma en grands mots » : le nom du livre, et ses parts, chacune avec la page où elle commence. Le même dessin que l'ouverture des autres livres (`portes.ts`) : rien de plus (directeur, 02/01/2027 :
 * « trop chargées »). Ce que fait l'enseignant est dans la feuille « À dire ». Les mots viennent d'outils/supports-classe/ouvertures.json. Aucun texte du Coran.
 */
import { pied } from "./dessin";
import type { Sourate } from "./classe";
import { couverture, Ligne } from "./portes";

/** `parts` : où commence chacune des huit parts du juz, telles que le Moushaf les marque (l'étoile ۞) : [sourate, verset]. */
export type Ouvertures = { coran: { titre: string; sous: string; parts: [number, number][] } };

/** « d'An-Naba' », « de Quraysh » ; et une majuscule en tête d'une ligne. */
const de = (nom: string) => (/^'?[AÂEIOU]/.test(nom) ? `d'${nom}` : `de ${nom}`), grande = (s: string) => s[0].toUpperCase() + s.slice(1);
/** Dans une phrase, {1} est le nom de la sourate 1, {de 78} « d'An-Naba' ». */
export const nommer = (s: string, nom: (s: number) => string) => s.replace(/\{(de )?(\d+)\}/g, (_, d, n) => (d ? de(nom(Number(n))) : nom(Number(n))));
const liste = (X: string[]) => (X.length > 1 ? `${X.slice(0, -1).join(", ")} et ${X.at(-1)}` : X[0]);
/** « Juz 'Amma en grands mots » : Al-Fatiha, puis les huit parts du juz. `noms` : le nom de chaque sourate en lettres latines, dans l'écriture de l'académie, comme « Les sourates courtes » et la feuille « À dire ». `P` : les pages du livre, pour dire où chacune commence. */
export const ouvrirJuzAmma = (o: Ouvertures["coran"], coran: Sourate[], noms: Record<string, string>, P: [number, number, number[][], number[]?][], n: number) => {
  const S = coran.filter((x) => x.s > 1).sort((a, b) => a.s - b.s), nom = (s: number) => noms[s], page = (s: number, v: number) => `page ${P.findIndex((p) => p[0] === s && p[2].some((l) => l.some((x, j) => j % 3 === 0 && x === v))) + 1}`;
  const R: Ligne[] = o.parts.map(([s, v], i) => {
    const [s2, v2] = o.parts[i + 1] ?? [115, 1], X = S.filter((x) => x.s >= s && (x.s < s2 || (x.s === s2 && v2 > 1))); const dernier = X.at(-1)!.s;
    return { porte: String(i + 1), nom: v === 1 && X.length < 5 ? liste(X.map((x) => nom(x.s))) : grande(`${de(nom(s))}${v > 1 ? `, verset ${v},` : ""} à ${nom(dernier)}${dernier === s2 ? `, verset ${v2 - 1}` : ""}`), bout: page(s, v) };
  });
  return couverture(o.titre, nommer(o.sous, nom), [{ porte: "", nom: nom(1), bout: page(1, 1) }, ...R], 42) + pied(n);
};
