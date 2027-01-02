/**
 * La structure d'un livre illustré (directeur, 24/12/2026 : « annonce les chapitres à la fin de chaque partie […] Donne une page de début qui annonce, qui montre, qui résume, qui donne des consignes à l'élève et à
 * l'enseignant, bien joli. Et à la fin de chaque chapitre, il y a des révisions ») : l'ouverture du livre, l'annonce d'une partie, sa révision, qui annonce la suivante, puis la pratique complète.
 *
 * Ces pages n'apprennent rien de nouveau : leurs dessins et leurs paroles sont ceux des pages du livre (`illustres.json`), et leurs phrases viennent d'outils/supports-classe/structure-<livre>.json. Ici, il n'y a que les
 * mots qui reviennent. **Un dessin peut être montré dans le désordre ; une parole, jamais** : elle est entière et à sa place, ou elle est cachée, et l'élève la dit.
 * Une page dit une seule chose (directeur, 02/01/2027 : « trop chargées ») : les conseils, les questions et les manières de recommencer sont dans la feuille « À dire ».
 * Tout se fait à voix haute : ni case à cocher, ni rond vide, rien qui ressemble à un bouton. Un enfant est tutoyé ; un adolescent, un adulte, est vouvoyé.
 * L'ouverture et l'annonce ont le dessin de celles d'« Apprendre à lire » et de « Juz 'Amma en grands mots » (`annonces.ts`, `ouvertures.ts`).
 * Comme les autres pages d'un livre illustré, celles-ci changent d'un âge à l'autre (directeur, 24/12/2026 : « rien ne change sur l'écran ») : `pour`.
 */
import { ARABE, BAS, BD, BG, c, cadre, coins, COURANTE, DR, fenetre, G, LARGE, largeur, lignesDe, milieu, ornement, parole, phrase, pied, rect, t, taillePour, TITRE, trait } from "./dessin";
import type { Age, Classe } from "./classe";
import { forme, image, MISE, PAROLE } from "./feuilles";
import { Exercice, feuilles, Livre3, Neuve, Selon, Structure } from "./illustre";
import { air, arabe, retourner } from "./langue";
import { annoncer, auFil, PIED, points, porte } from "./portes";
import type { Qui } from "../supports/classe/figures";

/** Les mots qui reviennent. */
const MOTS = { partie: "Partie", page: "page", suite: "Ensuite" };
const AGES: Age[] = ["enfants", "adolescents", "adultes"], r2 = (v: number) => Math.round(v * 100) / 100;
export const selon = <T,>(x: Selon<T>, age: Age): T => (x && typeof x === "object" && "tu" in x ? (age === "enfants" ? x.tu : x.vous) : (x as T));

/** Une petite porte et ce qu'elle dit : le numéro d'une partie, la lettre d'un dessin, le rang d'une parole. */
const plaque = (x: number, y: number, dit: string, k = 1) => porte(x, y, 52 * k, 64 * k, c.accent) + t(dit, x + 26 * k, y + 47 * k, 33 * k, c.fond, { f: TITRE, g: 700 });

/** Un titre posé à gauche. */
const enTitre = (s: string, x: number, y: number, taille: number, coul: string) => t(s, x, y, taille, coul, { a: "start", f: TITRE, g: 700 });

type Bloc = { h: number; dessine: (y: number, h: number) => string; /** Ce bloc prend la place qui reste, jusqu'à cette hauteur. */ jusqua?: number };
type Contexte = { I: Classe["illustres"]; livre: Livre3; age: Age; q: Qui; lire: boolean; n: number; S: Structure; D: Structure["fr"]; titre: string;
  /** Ce que cède une page trop pleine : 0, rien ; 1, tout ce qu'elle peut. `court` : ses paroles prennent les coupes qui font le moins de lignes, au lieu de celles de l'âge. */ serre: number; court?: boolean;
  /** La taille de chaque parole écrite ici ; et la même page à l'âge d'avant. */ mots: Map<string, number>; avant?: Contexte };
/** Ce que l'âge change ici, comme sur les pages des gestes et des paroles (`MISE`) : plus l'élève est petit, plus ses mots sont grands ; le dessin prend la place qu'ils rendent. */
const PART: Record<Age, number> = { enfants: 1.13, adolescents: 1, adultes: 0.9 };
/** La plus petite taille d'une phrase. */
const PETIT = 28;
/** Quand la page est trop pleine, ce que l'élève doit lire cède à peine (`FERME`), les lettres latines aussi (`LATIN`), les dessins davantage (`DESSIN`), et la porte d'après le plus (`SOUPLE`). */
const FERME = 0.08, LATIN = 0.1, DESSIN = 0.16, SOUPLE = 0.28;
/** D'un âge au suivant, toujours au moins un cran de moins, même quand c'est la place qui commande : celui d'une phrase, celui d'une parole. */
const CRAN = 0.95, CRAN_PAROLE = 0.92;
/** La taille d'une phrase à cet âge, sur cette page. */
const pour = (x: Contexte, taille: number, cede = FERME): number => Math.max(PETIT, Math.round(Math.min(taille * PART[x.age] * (1 - cede * x.serre), x.avant ? pour(x.avant, taille, cede) * CRAN : 1e4)));
/** La page la moins serrée qui tienne, et son contexte. Celle de l'âge d'avant est cherchée d'abord. */
const serrer = <R,>(x: Contexte, essai: (x: Contexte) => R | null, quoi: string): [R, Contexte] => {
  const i = AGES.indexOf(x.age), avant = i ? serrer({ ...x, age: AGES[i - 1] }, essai, quoi)[1] : undefined;
  for (const court of [false, true]) for (let k = 0; k <= 10; k++) { const z = { ...x, serre: k / 10, court, avant, mots: new Map<string, number>() }, r = essai(z); if (r) return [r, z]; } throw new Error(`${quoi}, ${x.age} : la page déborde`);
};

/** Le numéro, dans le livre, de la page `k` d'`illustres.json` (depuis 1), ou d'une page de structure. */
const numero = (x: Contexte, ou: number | Neuve) => 1 + feuilles(x.I, x.livre).findIndex((p) => (typeof ou === "number" ? p.k === ou - 1 : p.neuve?.[0] === ou[0] && p.neuve?.[1] === ou[1]));
/** Le dessin de la page `k`. En petit, l'assise perd sa loupe sur les pieds, dont les mots ne se liraient plus : c'est l'assise de la page « La deuxième unité ». */
const dessinDe = (x: Contexte, k: number) => (X: number, Y: number, l: number, h: number) => { const nom = x.I.livres[x.livre].pages[k - 1].dessin; return image(nom === "assise" ? "assis" : nom, x.q, X, Y, l, h); };


/** La première page : le nom du livre, et ses parties, chacune avec un de ses dessins. Violette d'un bord à l'autre, comme l'ouverture des autres livres (`portes.ts`). */
const ouverture = (x0: Contexte) => serrer(x0, (x) => {
  const { S, D, age } = x, R = [...S.parties.map((p, i) => ({ nom: D.parties[i].nom, k: p.dessin })), { nom: D.ensemble.nom, k: S.ensemble.dessin }], y0 = 430, e = 20, rangs = Math.ceil(R.length / 2), h = (PIED - 30 - y0 - (rangs - 1) * e) / rangs, tn = pour(x, rangs > 3 ? 36 : 42), bas = tn * 1.16 * 2 + 26;
  const grand = Math.min(108 * (0.9 + 0.1 * PART[age]), 800 / largeur(x.titre, 1, TITRE, 700)), petit = Math.min(38 * PART[age], 800 / largeur(D.sous, 1)); let juste = true;
  const s = rect(0, 0, LARGE, PIED, c.fort) + ornement(500, 112, 96, c.douxFort) + t(x.titre, 500, 284, grand, c.surFort, { f: TITRE, g: 700 }) + t(D.sous, 500, 352 + air(26), petit, c.douxFort) + retourner(500, () => R.map((r, i) => {
    const seul = i === R.length - 1 && !(i % 2), l = seul ? BD - BG : (BD - BG - e) / 2, X = BG + (i % 2) * (l + e), y = y0 + Math.floor(i / 2) * (h + e), N = auFil(r.nom, seul ? l * 0.5 - 40 : l - 30, tn, 700); juste = juste && N.length < 3;
    return seul ? fenetre(X, y, l, h, [34, 34, 34, 34], c.lavis, dessinDe(x, r.k)(X + l * 0.52, y + 14, l * 0.44, h - 14)) + phrase(N, X + 40, y + h / 2 - ((N.length - 1) * tn * 1.16) / 2 + tn * 0.34, tn, c.surLavis, { a: "start", g: 700 }, 1.16)
      : fenetre(X, y, l, h, [34, 34, 34, 34], c.lavis, dessinDe(x, r.k)(X + 16, y + 14, l - 32, h - bas - 14) + coins(X, y + h - bas, l, bas, [0, 0, 0, 0], c.fond)) + phrase(N, X + l / 2, y + h - bas / 2 - ((N.length - 1) * tn * 1.16) / 2 + tn * 0.34, tn, c.surLavis, { g: 700 }, 1.16);
  }).join(""));
  return juste ? s + pied(x.n) : null;
}, `${x0.livre}, ouverture`)[0];

/** L'annonce d'une partie : une scène, puis son nom et une phrase. */
const annonce = (x0: Contexte, k: number) => serrer(x0, (x) => {
  const { S, D } = x, d = D.parties[k], haut = 1010, [s, z] = annoncer(`${MOTS.partie} ${k + 1}`, d.nom, selon(d.dit, x.age), haut + 74, { ou: pour(x, 40), nom: pour(x, 78), dit: pour(x, 42) }, 860); if (z > BAS - 80) return null;
  return fenetre(0, 0, LARGE, haut, [0, 0, 220, 220], c.lavis, dessinDe(x, S.parties[k].dessin)(90, 90, 820, haut - 130)) + points(k + 1, S.parties.length, BAS - 40, c.accent, c.regle) + s + pied(x.n);
}, `${x0.livre}, annonce ${k + 1}`)[0];

/** Le bandeau d'une page illustrée : le même que celui des gestes. */
const bandeau = (x: Contexte, dit: string) => { const T = Math.min(MISE[x.age].titre[0], (100 * (DR - G - largeur(x.titre, 28) - 40)) / largeur(dit, 100, TITRE, 700)); return retourner(500, () => rect(0, 0, LARGE, 160, c.fort) + enTitre(dit, G, 80 + T * 0.37, T, c.surFort) + t(x.titre, DR, 98, 28, c.douxFort, { a: "end" })); };
/** Une consigne, au milieu de son encadré, comme la phrase d'un geste. */
const consigne = (x: Contexte, s: string, T = Math.round(MISE[x.age].avant * (1 - FERME * x.serre))): Bloc => { const L = auFil(s, DR - G - 24, T), h = L.length * T * 1.32 + 46; return { h, dessine: (y, H) => rect(BG, y, BD - BG, H, c.autre, 30) + phrase(L, 500, y + (H - h) / 2 + 23 + T * 0.94, T, c.encre, {}, 1.32) }; };
/** Des dessins du livre, en grille. Une révision les mélange : chacun a sa lettre, dans un coin. La pratique les suit : `dessous` dit ce qui est écrit sous chacun, son rang ou sa page. Sur la dernière rangée, s'il reste une place, le dernier la prend ; s'il en reste davantage, ils se partagent la rangée. */
const dessins = (x: Contexte, K: number[], colonnes: number, mini: number, maxi: number, dessous?: (k: number, i: number) => string): Bloc => {
  const e = 14, part = (n: number) => (BD - BG - (n - 1) * e) / n, rangs = Math.ceil(K.length / colonnes), fin = K.length - (rangs - 1) * colonnes, b = dessous ? 44 : 0;
  return { h: rangs * mini * (1 - DESSIN * x.serre) + (rangs - 1) * e, jusqua: rangs * maxi + (rangs - 1) * e, dessine: (y, H) => { const h = (H - (rangs - 1) * e) / rangs; return K.map((p, i) => { const l = part(i >= K.length - fin && colonnes - fin > 1 ? fin : colonnes), X = BG + (i % colonnes) * (l + e), Y = y + Math.floor(i / colonnes) * (h + e), L = i === K.length - 1 ? BD - X : l; return fenetre(X, Y, L, h - b, dessous ? [22, 22, 0, 0] : [26, 26, 26, 26], c.lavis, dessinDe(x, p)(X + 12, Y + 10, L - 24, h - b - 10)) + (dessous ? coins(X, Y + h - b, L, b, [0, 0, 22, 22], c.bande) + t(dessous(p, i), X + L / 2, Y + h - b + 32, 28, c.surLavis, { g: 700 }) : plaque(X + 14, Y + 12, String.fromCharCode(65 + i))); }).join(""); } };
};
/** La plus petite taille d'une parole : celle d'« Allâhu akbar » dans le bandeau d'une page de la prière. */
const LISIBLE = 66;
/** Des paroles du livre, dans leur ordre : chacune entière, avec les fins de ligne d'une de ses pages (celle de cet âge, ou d'un âge plus petit si ses mots deviennent trop petits), ou cachée. */
const paroles = (x: Contexte, P: (string | null)[]): Bloc[] => P.map((nom, i) => {
  const rang = (y: number, h: number) => { const k = Math.min(1, (h - 14) / 64); return plaque(DR + 10 - 52 * k, y + h / 2 - 32 * k, String(i + 1), k); }; if (!nom) return { h: 84 - 20 * x.serre, jusqua: 130, dessine: (y, h) => rect(BG, y, BD - BG, h, c.lavis, 30) + t("?", 470, y + h / 2 + 25 * PART[x.age], 72 * PART[x.age], c.accent, { f: TITRE, g: 700 }) + rang(y, h) };
  const R = x.I.paroles[nom], f = R.coran ? ARABE : COURANTE, x0 = G, W = DR - 70 - x0, place = W * MISE[x.age].large, max = Math.max(LISIBLE, Math.min(PAROLE[x.age] * (0.78 - 0.16 * x.serre), (x.avant?.mots.get(nom) ?? 1e4) * CRAN_PAROLE)), X = (x.court ? AGES : AGES.slice(0, AGES.indexOf(x.age) + 1).reverse()).map((a) => R.lignes[a][1].map((l) => l.replace(/\s+/g, " ").trim())).map((L) => ({ L, em: taillePour(L, place, max, f) })).sort((a, b) => (b.em >= LISIBLE ? 1 : 0) - (a.em >= LISIBLE ? 1 : 0) || (x.court ? a.L.length - b.L.length || b.em - a.em : 0))[0], { L, em } = X, p = em * 1.42, tl = pour(x, 32, LATIN), lit = x.lire ? auFil(R.lit, W, tl) : [], m = 26 - 8 * x.serre, h = L.length * p + m + (lit.length ? lit.length * tl * 1.31 + 18 : 0);
  x.mots.set(nom, em);
  // Deux lignes presque aussi longues ont la même longueur ; une ligne bien plus courte reste au milieu, telle quelle. Ici, aucun mot ne s'étire pour aller d'un bord à l'autre.
  const seules = L.map((l) => W * (em / taillePour([l], W, 1e4, f))), large = Math.min(W, Math.max(...seules) * 1.01), bords = seules.map((l) => { const w = l > large * 0.86 ? large : l * 1.01; return [x0 + (W - w) / 2, x0 + (W + w) / 2]; });
  return { h, jusqua: h + 26, dessine: (y, H) => { const k = y + (H - h) / 2 + m / 2; return rect(BG, y, BD - BG, H, c.bande, 30) + L.map((l, j) => parole(l, bords[j][0], bords[j][1], milieu(k + j * p, p, em, L.flatMap((z) => z.split(" ")), f), em, f)).join("") + (arabe() ? "" : phrase(lit, x0 + W / 2, k + L.length * p + 12 + tl, tl, c.accent, {}, 1.31)) + rang(y, H); } };
});
/** Ce qui vient : une ligne, au bas de la révision. */
const suivante = (x: Contexte, k: number): Bloc => {
  const fin = k >= x.S.parties.length, d = fin ? x.D.ensemble : x.D.parties[k], h = 128, tn = pour(x, 42, SOUPLE), N = Math.min(tn, (BD - 250 - BG - 60) / largeur(d.nom, 1, TITRE, 700));
  return { h, dessine: (y) => retourner(500, () => fenetre(BG, y, BD - BG, h, [36, 36, 36, 36], c.fort, porte(BD - 190, y + 16, 140, h, c.lavis) + dessinDe(x, fin ? x.S.ensemble.dessin : x.S.parties[k].dessin)(BD - 180, y + 30, 120, h - 30)) + t(MOTS.suite, BG + 44, y + 44 - air(6), 28, c.douxFort, { a: "start", g: 700 }) + t(d.nom, BG + 44, y + 48 + N * 1.05 + air(10), N, c.surFort, { a: "start", f: TITRE, g: 700 })) };
};
/** Pose des blocs du haut en bas de la page : les paroles et les textes sont aussi grands que la page le permet ; ce qui reste va d'abord aux blocs qui peuvent grandir, puis entre eux. */
const poser = (x: Contexte, blocs: (x: Contexte) => Bloc[], quoi: string) => {
  const y0 = 180, e = 12, reste = (B: Bloc[]) => BAS - y0 - B.reduce((n, b) => n + b.h, 0) - e * (B.length - 1), [B] = serrer(x, (z) => { const B = blocs(z); return reste(B) < 0 ? null : B; }, quoi); let libre = reste(B);
  const H = B.map((b) => b.h); for (let tour = 0; tour < 6 && libre > 0.5; tour++) { const S = B.map((b, i) => Math.max(0, (b.jusqua ?? 0) - H[i])), T = S.reduce((a, b) => a + b, 0); if (!T) break; const k = Math.min(1, libre / T); S.forEach((v, i) => { H[i] += v * k; }); libre -= T * k; }
  const plus = Math.min(26, libre / Math.max(1, B.length - 1)); let y = y0 + Math.max(0, libre - plus * (B.length - 1)) / 2, s = ""; B.forEach((b, i) => { s += b.dessine(y, H[i]); y += H[i] + e + plus; }); return s;
};
const exercice = (x: Contexte, E: Exercice): Bloc[] => ("dessins" in E ? [dessins(x, E.dessins, E.colonnes, E.mini, E.maxi)] : paroles(x, E.paroles));

/** La révision d'une partie : ses gestes dans le désordre, ses paroles à compléter, puis le nom de la partie d'après. Les questions à poser sont dans « À dire ». */
const revision = (x: Contexte, k: number) => {
  const { S, D } = x, P = S.parties[k], d = D.parties[k].revision;
  const blocs = (x: Contexte) => [...P.revision.flatMap((E, i) => { const s = d.consignes[i]; return [...(s ? [consigne(x, selon(s, x.age))] : []), ...exercice(x, E)]; }), suivante(x, k + 1)];
  return bandeau(x, feuilles(x.I, x.livre)[x.n - 1].moment) + poser(x, blocs, `${x.livre}, révision ${k + 1}`) + pied(x.n);
};
/** La pratique complète : tous les dessins, dans l'ordre, sans leur nom ni leur nombre de fois. */
const pratique = (x: Contexte) => {
  const { S, D } = x, d = D.pratique, P = S.pratique, blocs = (x: Contexte) => [consigne(x, selon(d.consigne, x.age), pour(x, 38)), dessins(x, P.dessins, P.colonnes, P.mini, P.maxi, (k, i) => (P.dessous === "page" ? `${MOTS.page} ${numero(x, k)}` : String(i + 1)))];
  return bandeau(x, d.nom) + poser(x, blocs, `${x.livre}, pratique`) + pied(x.n);
};

/** Une page de structure du livre ouvert. `n` : son numéro. */
export const pageDeStructure = (I: Classe["illustres"], livre: Livre3, [genre, k]: Neuve, age: Age, q: Qui, lire: boolean, n: number) => { const S = I.structures![livre]!, x: Contexte = { I, livre, age, q, lire, n, S, D: S.fr, titre: I.livres[livre].titre, serre: 0, mots: new Map() }; return genre === "ouverture" ? ouverture(x) : genre === "annonce" ? annonce(x, k) : genre === "revision" ? revision(x, k) : pratique(x); };
