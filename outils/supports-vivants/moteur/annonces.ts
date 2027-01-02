/**
 * Dans « Apprendre à lire », les pages qui ne sont pas des leçons : l'ouverture du livre, l'annonce d'un chapitre, sa fin, et un petit texte à lire. Le dessin des trois premières est dans `portes.ts` : une idée par page (directeur,
 * 02/01/2027). Leurs mots viennent des livres (`page`, dans outils/supports-classe/lettres.json, voyelles.json et lecture.json) ; aucun n'est écrit ici, sauf « Chapitre » et « Ensuite ». Un enfant est tutoyé, les autres sont vouvoyés.
 */
import { assiette, BD, BG, c, cadre, coins, COURANTE, DR, ecrite, G, haute, large, LARGE, lettre, milieu, ornement, phrase, pied, pleine, posee, rect, reperes, rosace, t, TITRE } from "./dessin";
import type { Age, PageDite, Unite } from "./classe";
import { air, arabe, retourner } from "./langue";
import { annoncer, auFil, couverture, PIED, points, porte } from "./portes";

const PORTES = 8;
const dit = <T,>(x: { tu: T; vous: T }, age: Age): T => (age === "enfants" ? x.tu : x.vous);
const lu = (m: string) => m.replace(/^=/, "");

/** La première page du livre : son nom, et ses huit chapitres. */
export const ouverture = (u: Unite, n: number) => couverture(u.titre!, u.page!.sous!, u.page!.chemin!.map((nom, i) => ({ porte: String(i + 1), nom })), 50) + pied(n);

/** L'annonce d'un chapitre : son nom, une phrase, et une grande porte, posée au bas de la page, qui montre le signe qu'on va apprendre. */
export const annonce = (u: Unite, n: number) => {
  const p = u.page as PageDite, k = Number(u.code.slice(1)), X = p.signe!.split(" "), [s, z] = annoncer(`Chapitre ${k}`, u.titre!, p.dit!, 128, { ou: 42, nom: u.titre!.length > 30 ? 66 : 88, dit: 42 });
  const y = z + 70, h = PIED - y, l = Math.min(780, h * 0.92), x = 500 - l / 2, b = 34; let d = rect(0, 0, LARGE, PIED, c.lavis) + points(k, PORTES, 78, c.accent, c.regle) + s + porte(x, y, l, h, c.fort) + porte(x + b, y + b, l - 2 * b, h - b, c.fond);
  if (X[0][0] === "۝") return d + rosace(500, y + h * 0.58, l * 0.56, 1) + pied(n);
  const e = 0.3, T = X.reduce((a, m) => a + large(m), 0) + (X.length - 1) * e, em = Math.min(430, (h * 0.56) / haute(X), (l - 2 * b - (X.length > 1 ? 180 : 90)) / T), base = milieu(y + h * 0.24, h * 0.72, em, X); let v = 500 + (T * em) / 2;
  for (const m of X) { const w = large(m) * em; d += lettre(m, v - w / 2, base, em, c.surLavis); v -= w + e * em; } return d + pied(n);
};

/** La fin d'un chapitre : trois mots que l'élève sait maintenant lire, et le nom de ce qui vient. */
export const fin = (u: Unite, age: Age, n: number) => {
  const p = u.page as PageDite, k = Number(u.code.slice(1)), [ou, nom] = p.suite!, P = auFil(dit(p.lis!, age), 840, 62, 700, TITRE), M = p.mots!.map((m) => lu(m).split(" ")), FONDS = [c.bande, c.autre, c.second]; let s = points(k + 1, PORTES, 78, c.accent, c.regle);
  s += t(u.titre!, 500, 176 - air(16), 38, c.accent, { g: 700 }) + phrase(P, 500, 262, 62, c.surLavis, { f: TITRE, g: 700 }, 1.16); const y0 = 262 + (P.length - 1) * 72 + 62, H = 200, y1 = PIED - 18 - H, e = 22, h = (y1 - y0 - 3 * e) / 3, em = Math.min(250, ...M.map((X) => Math.min((h * 0.8) / haute(X), 800 / (X.reduce((a, m) => a + large(m), 0) + (X.length - 1) * 0.5))));
  M.forEach((X, i) => { const y = y0 + i * (h + e), T = X.reduce((a, m) => a + large(m), 0) + (X.length - 1) * 0.5, base = milieu(y, h, em, X); let v = 500 + (T * em) / 2; s += rect(BG, y, BD - BG, h, FONDS[i], 44); for (const m of X) { const w = large(m) * em; s += lettre(m, v - w / 2, base, em); v -= w + 0.5 * em; } });
  // Ce qui vient : une bande violette, et la porte d'après.
  const N = auFil(nom, 640, 50, 700, TITRE); return s + retourner(500, () => coins(BG, y1, BD - BG, H, [44, 44, 44, 44], c.fort) + (k < PORTES ? porte(BG + 50, y1 + 34, 110, H - 34, c.douxFort) + t(String(k + 1), BG + 105, y1 + 144, 76, c.fort, { f: TITRE, g: 700 }) : ornement(BG + 105, y1 + H / 2, 124, c.douxFort)) + t(ou, BG + 210, y1 + (N.length > 1 ? 58 : 80) - air(12), 32, c.douxFort, { a: "start", g: 700 }) + phrase(N, BG + 210, y1 + (N.length > 1 ? 112 : 140) + air(8), 50, c.surFort, { a: "start", f: TITRE, g: 700 }, 1.1)) + pied(n);
};

/** Où commence et où finit le texte d'une page de texte, et les deux bords de ses lignes. `air` : ce qui reste, en cadratins, entre l'encre d'un mot et celle du mot d'en dessous. */
export const TEXTES = { haut: 316, bas: 1526, x0: 78, x1: 922, pas: [1.5, 2.5] as const, air: 0.1 };
/** Tous les mots d'un petit texte, à la suite : ses phrases se suivent, comme dans un livre. */
export const motsDuTexte = (u: Unite) => u.lignes.flatMap((l) => l.slice(1).split("_"));
/** Un petit texte à lire, dans l'écriture de tous les jours. Rien n'y ressemble à une page du Coran : ni bande, ni rosace, ni numéro de verset ; et une phrase le dit au bas de la page. Aucun filet entre les lignes : la queue du ع descendait dessous (pilote, 25/12/2026). */
export const texte = (u: Unite, ou: string, nom: string, rangees: number[], em: number, n: number) => {
  const { haut, bas, x0, x1, pas } = TEXTES, M = motsDuTexte(u), R = [0, ...rangees].map((a, i): [number, number] => [a, rangees[i] ?? M.length]), p = Math.min(pas[1] * em, (bas - haut) / R.length), y0 = 108, T = haut - y0 - 8, fond = haut + R.length * p + 10, [ar] = ecrite(u.page!.arabe!); let s = cadre() + reperes(ou, nom);
  // Le titre arabe tient entre le haut du bandeau et la ligne en français : un ي final descend bas, et ses deux points ne touchent jamais le mot d'en dessous.
  const mots = ar.split(" "), et = Math.min(92, 126 / haute(mots, COURANTE)); s += coins(G, y0, DR - G, T, [16, 16, 0, 0], c.lavis) + t(ar, 500, milieu(y0 + 14, 126, et, mots, COURANTE), et, c.surLavis, { f: COURANTE }) + (arabe() ? "" : t(u.titre!, 500, y0 + 177, 31, c.surLavis, { g: 700 }));
  let etire = false; // un mot porte un trait plus long : le bas de la page le dit
  R.forEach(([a, b], i) => { const y = haut + i * p, E = pleine(M.slice(a, b).map((mot) => ({ mot })), x0, x1, em, undefined, COURANTE, 1); if (E.some((x) => x.T.length)) etire = true; s += posee(E, x0, y + p / 2 + assiette(M, p, em, COURANTE), em, COURANTE); });
  return s + rect(G, y0, DR - G, fond - y0, "none", 16, `stroke="${c.violet}" stroke-width="3"`) + t("Une fois mot à mot, puis d'une traite.", 500, 1566 - air(10), 29, c.surLavis, { g: 700 }) + t("Ce texte est écrit pour la lecture : ce n'est pas du Coran.", 500, 1598, 27, c.doux) + pied(n, etire, false, true);
};
