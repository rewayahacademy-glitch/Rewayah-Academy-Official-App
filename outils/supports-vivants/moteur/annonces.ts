/**
 * Dans « Apprendre à lire », les pages qui ne sont pas des leçons (directeur, 24/12/2026 : « Donne une page de début qui annonce, qui montre, qui résume, qui donne des consignes à l'élève et à l'enseignant, bien
 * joli ») : l'ouverture du livre, l'annonce d'un chapitre, sa fin, qui annonce le suivant, et un petit texte à lire.
 *
 * Le motif est la porte de l'académie : un chapitre est une porte, et le livre en a huit. Leurs mots viennent des livres (`page`, dans outils/supports-classe/lettres.json, voyelles.json, lecture.json et sourates.json) ; aucun
 * n'est écrit ici, sauf les titres qui reviennent. Un enfant est tutoyé, un adolescent ou un adulte est vouvoyé.
 */
import { assiette, BAS, c, cadre, coins, COURANTE, DR, ecrite, G, haute, large, largeur, lettre, lignesDe, milieu, ornement, phrase, pied, pleine, posee, r2, rect, reperes, rond, rosace, t, TITRE, trait } from "./dessin";
import type { Age, PageDite, Unite } from "./classe";
import { arabe, coupees, droit, place, retourner } from "./langue";

const PORTES = 8;
const dit = <T,>(x: { tu: T; vous: T }, age: Age): T => (age === "enfants" ? x.tu : x.vous);
/** Une porte : un rectangle fini en arche. Pleine, ou au trait. */
const porte = (x: number, y: number, l: number, h: number, coul: string) => coins(x, y, l, h, [l / 2, l / 2, 0, 0], coul);
const encadree = (x0: number, y: number, l: number, h: number, coul: string, e: number) => { const x = place(x0, l); return `<path d="M${r2(x)} ${r2(y + h)}V${r2(y + l / 2)}A${r2(l / 2)} ${r2(l / 2)} 0 0 1 ${r2(x + l)} ${r2(y + l / 2)}V${r2(y + h)}Z" fill="none" stroke="${coul}" stroke-width="${e}" stroke-linejoin="round"/>`; };
/** Un petit signe « c'est fait ». */
const coche = (x: number, cy: number, k: number, fond: string, coul: string): string => { const cx = place(x); return droit(() => rond(cx, cy, k, fond) + `<path d="M${r2(cx - k * 0.42)} ${r2(cy + k * 0.04)}L${r2(cx - k * 0.1)} ${r2(cy + k * 0.36)}L${r2(cx + k * 0.46)} ${r2(cy - k * 0.32)}" fill="none" stroke="${coul}" stroke-width="${r2(k * 0.2)}" stroke-linecap="round" stroke-linejoin="round"/>`); };
/** Les huit portes du livre, sur un seuil : celles d'avant sont pleines, celle d'ici est la plus grande, les autres attendent. `ici` = 0 : aucune n'est la plus grande. */
const chemin = (faites: number, ici: number, bas: number, l = 58, h = 76) => retourner(500, () => {
  const pas = 104, x0 = 500 - (pas * (PORTES - 1)) / 2; let s = trait(x0 - 60, bas, x0 + pas * (PORTES - 1) + 60, bas, c.violet, 3);
  for (let i = 1; i <= PORTES; i++) { const g = i === ici ? 1.28 : 1, L = l * g, H = h * g, x = x0 + (i - 1) * pas - L / 2, y = bas - H, plein = i <= faites || i === ici; s += (plein ? porte(x, y, L, H, i === ici ? c.accent : c.violet) : encadree(x, y, L, H, c.violet, 2.4)) + t(String(i), x + L / 2, y + H * 0.68, 34 * g, plein ? c.fond : c.surLavis, { f: TITRE, g: 700 }); }
  return s;
});
type Bloc = { h: number; dessine: (y: number) => string };
/** Une phrase d'un encadré va à la ligne là où ses lignes se ressemblent le plus : le moins de lignes possible, et jamais un petit mot seul sur la dernière. */
const auFil = (s: string, place: number, taille: number) => {
  const M = s.split(" "), W = M.map((m) => largeur(m, taille)), e = largeur("a a", taille) - 2 * largeur("a", taille), memo = new Map<number, { n: number; c: number; L: string[] }>();
  const suite = (a: number): { n: number; c: number; L: string[] } => {
    if (a === M.length) return { n: 0, c: 0, L: [] }; if (memo.has(a)) return memo.get(a)!; let m = { n: 1e9, c: 1e9, L: [] as string[] }, w = -e;
    for (let b = a + 1; b <= M.length; b++) { w += W[b - 1] + e; if (w > place && b > a + 1) break; const q = suite(b), k = { n: q.n + 1, c: q.c + (1 - w / place) ** 2, L: [M.slice(a, b).join(" "), ...q.L] }; if (k.n < m.n || (k.n === m.n && k.c < m.c)) m = k; }
    memo.set(a, m); return m;
  }; return coupees(suite(0).L, s, place);
};
/** Un encadré crème, comme partout ce qui est en français : son titre, puis ses phrases. `H` : sa hauteur, quand il est à côté d'un autre. */
const encadre = (titre: string, L: string[], x: number, l: number, taille: number, puce: (cx: number, cy: number) => string, droite = ""): Bloc & { dessine: (y: number, H?: number) => string } => {
  const marge = 28, retrait = 42, saut = 1.32, entre = 13, M = L.map((s) => auFil(s, l - 2 * marge - retrait, taille)), h = 80 + M.reduce((n, m) => n + m.length * taille * saut, 0) + entre * (M.length - 1) + 24;
  return { h, dessine: (y: number, H: number = h) => retourner(x + l / 2, () => { let k = y + 80, s = coins(x, y, l, H, [28, 28, 28, 28], c.autre) + t(titre, x + marge, y + 54, 35, c.surAutre, { a: "start", f: TITRE, g: 700 }) + (droite ? t(droite, x + l - marge, y + 52, 27, c.doux, { a: "end" }) : ""); for (const m of M) { s += puce(x + marge + 12, k + taille * 0.62) + phrase(m, x + marge + retrait, k + taille * 0.96, taille, c.encre, { a: "start" }, saut); k += m.length * taille * saut + entre; } return s; }) };
};
const point = (cx: number, cy: number) => porte(cx - 10, cy - 14, 20, 26, c.accent), fait = (cx: number, cy: number) => coche(cx + 2, cy - 1, 17, c.accent, c.fond);
/** Deux encadrés côte à côte, de même hauteur : à gauche l'élève, à droite l'enseignant. */
const deux = (eleve: string[], enseignant: string[], taille: number): Bloc => { const l = 443, E = encadre("Pour l'élève", eleve, G, l, taille, point), M = encadre("Pour l'enseignant", enseignant, DR - l, l, taille, point), h = Math.max(E.h, M.h); return { h, dessine: (y) => E.dessine(y, h) + M.dessine(y, h) }; };

/** La première page du livre : son nom, le chemin en huit chapitres, puis ce que fait l'élève et ce que fait l'enseignant. */
export const ouverture = (u: Unite, age: Age, n: number) => {
  const p = u.page as PageDite, haut = 54, arche = 330; let s = cadre();
  s += `<path d="M${G} ${haut + arche}V${haut + 180}C${G} ${haut + 70} 250 ${haut} 500 ${haut}S${DR} ${haut + 70} ${DR} ${haut + 180}V${haut + arche}Z" fill="${c.fort}"/>` + ornement(500, haut + 86, 88, c.douxFort) + t(u.titre!, 500, haut + 224, 88, c.surFort, { f: TITRE, g: 700 }) + t(p.sous!, 500, haut + 282, 36, c.douxFort);
  const y0 = haut + arche, R = p.chemin!, B = deux(dit(p.eleve as { tu: string[]; vous: string[] }, age), p.enseignant as string[], 30), y1 = BAS - B.h, h = (y1 - 18 - y0) / R.length;
  s += retourner(500, () => { let s = rect(G, y0, 104, h * R.length, c.lavis); R.forEach(([nom, phrase1], i) => { const y = y0 + i * h, m = y + h / 2; if (i) s += trait(G, y, DR, y, c.filet, 2.4); s += porte(G + 26, m - 34, 52, 66, c.accent) + t(String(i + 1), G + 52, m + 18, 33, c.fond, { f: TITRE, g: 700 }) + t(nom, G + 130, m - 6, nom.length > 44 ? 31 : 34, c.surLavis, { a: "start", g: 700 }) + t(phrase1, G + 130, m + 31, 29, c.doux, { a: "start" }); }); return s; });
  s += `<path d="M${G} ${y0}V${r2(y1 - 34)}a16 16 0 0 0 16 16H${DR - 16}a16 16 0 0 0 16 -16V${y0}" fill="none" stroke="${c.violet}" stroke-width="3"/>`;
  return s + B.dessine(y1) + pied(n);
};

/** L'annonce d'un chapitre : sa porte, avec le signe qu'on y apprend ; ce qu'il apporte ; une consigne pour l'élève, une pour l'enseignant. */
export const annonce = (u: Unite, age: Age, n: number) => {
  const p = u.page as PageDite, k = Number(u.code.slice(1)), X = p.signe!.split(" "), nom = lignesDe(u.titre!, 860, 60, { f: TITRE, g: 700 }), resume = lignesDe(p.resume!, 880, 34);
  const A = encadre(dit({ tu: "Ce que tu apprends", vous: "Ce que vous apprenez" }, age), p.apprend!, G, DR - G, 33, point, p.contient), D = deux([dit(p.eleve as { tu: string; vous: string }, age)], [p.enseignant as string], 31);
  /** La page, pour une porte de cette hauteur et ces blancs entre les blocs ; et où elle finit. */
  const batir = (h: number, e: number): [string, number] => {
    const l = h * 0.86, x = 500 - l / 2, y = 118;
    // La porte, ouverte : deux arches, l'une dans l'autre, sur deux marches.
    let s = porte(x, y, l, h, c.fort) + porte(x + 26, y + 26, l - 52, h - 26, c.lavis) + rect(x - 34, y + h, l + 68, 16, c.fort, 4) + rect(x - 70, y + h + 22, l + 140, 16, c.violet, 4);
    if (X[0][0] === "۝") s += rosace(500, y + h * 0.56, l * 0.58, 1);
    else { const em = Math.min(230, 236 / haute(X), (l - 96) / (X.reduce((a, m) => a + large(m), 0) + (X.length - 1) * 0.32)), T = X.reduce((a, m) => a + large(m) * em, 0) + (X.length - 1) * 0.32 * em, base = milieu(y + h * 0.2, h * 0.8, em, X); let d = 500 + T / 2; for (const m of X) { const w = large(m) * em; s += lettre(m, d - w / 2, base, em, c.surLavis); d -= w + 0.32 * em; } }
    let z = y + h + 38 + e + 28; s += t(`Chapitre ${k}`, 500, z, 36, c.accent, { g: 700 }); z += 70; s += phrase(nom, 500, z, 60, c.surLavis, { f: TITRE, g: 700 }, 68 / 60); z += (nom.length - 1) * 68 + 60; s += phrase(resume, 500, z, 34, c.encre, {}, 47 / 34); z += (resume.length - 1) * 47 + 14 + e;
    return [s + A.dessine(z) + D.dessine(z + A.h + Math.min(e, 30)), z + A.h + Math.min(e, 30) + D.h];
  };
  // Ce qui reste de la page agrandit la porte, puis se partage entre les blocs.
  const libre = BAS - batir(330, 26)[1], h = 330 + Math.max(0, Math.min(170, libre * 0.7)), e = 26 + Math.max(0, Math.min(48, (libre - (h - 330)) / 2)); return cadre() + reperes("Apprendre à lire", `Chapitre ${k} sur ${PORTES}`) + batir(h, e)[0] + pied(n);
};

/** La fin d'un chapitre : le chemin déjà fait, ce que l'élève sait maintenant, ce qu'on vérifie avant de tourner la page, puis la porte d'après. */
export const fin = (u: Unite, age: Age, n: number) => {
  const p = u.page as PageDite, k = Number(u.code.slice(1)), [ou, nom, suite] = p.suite!; let s = cadre() + reperes("Apprendre à lire", `Chapitre ${k} sur ${PORTES}`) + chemin(k, 0, 262, 66, 88), z = 372;
  s += t(u.titre!, 500, z, 62, c.surLavis, { f: TITRE, g: 700 }) + t(u.chapitre![2], 500, z + 54, 32, c.doux); z += 104;
  const A = encadre(dit({ tu: "Tu sais maintenant", vous: "Vous savez maintenant" }, age), dit(p.sais!, age), G, DR - G, 34, fait), B = encadre("Avant de tourner la page", [p.avant!], G, DR - G, 33, point), H = 440, libre = BAS - z - A.h - B.h - H, e = Math.max(16, Math.min(44, libre / 2)); s += A.dessine(z); z += A.h + e; s += B.dessine(z); z += B.h + e;
  // La porte d'après, ouverte sur la lumière.
  const h = BAS - z, x = 366, place = DR - 40 - x, L = lignesDe(nom, place, 56, { f: TITRE, g: 700 }), S = lignesDe(suite, place, 34), T = 34 + 72 + (L.length - 1) * 64 + 62 + (S.length - 1) * 46, y0 = z + (h - T) / 2 + 26, l = 220, ph = Math.min(330, h - 70), px = G + 56, py = z + h - ph; s += retourner(500, () => coins(G, z, DR - G, h, [28, 28, 28, 28], c.fort) + porte(px, py, l, ph, c.douxFort) + porte(px + 18, py + 18, l - 36, ph - 18, c.fond) + t(String(k + 1), px + l / 2, py + ph * 0.7, 136, c.surLavis, { f: TITRE, g: 700 }) + t(ou, x, y0, 34, c.douxFort, { a: "start", g: 700 }) + phrase(L, x, y0 + 72, 56, c.surFort, { a: "start", f: TITRE, g: 700 }, 64 / 56) + phrase(S, x, y0 + 72 + (L.length - 1) * 64 + 62, 34, c.surFort, { a: "start" }, 46 / 34)); return s + pied(n);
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
  return s + rect(G, y0, DR - G, fond - y0, "none", 16, `stroke="${c.violet}" stroke-width="3"`) + t("Une fois mot à mot, puis d'une traite.", 500, 1566, 29, c.surLavis, { g: 700 }) + t("Ce texte est écrit pour la lecture : ce n'est pas du Coran.", 500, 1598, 27, c.doux) + pied(n, etire, false, true);
};
