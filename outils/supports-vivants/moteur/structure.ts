/**
 * La structure d'un livre illustré (directeur, 24/12/2026 : « annonce les chapitres à la fin de chaque partie […] Donne une page de début qui annonce, qui montre, qui résume, qui donne des consignes à l'élève et à
 * l'enseignant, bien joli. Et à la fin de chaque chapitre, il y a des révisions ») : l'ouverture du livre, l'annonce d'une partie, sa révision, qui annonce la suivante, puis la pratique complète.
 *
 * Ces pages n'apprennent rien de nouveau : leurs dessins et leurs paroles sont ceux des pages du livre (`illustres.json`), et leurs phrases viennent d'outils/supports-classe/structure-<livre>.json. Ici, il n'y a que les
 * mots qui reviennent. **Un dessin peut être montré dans le désordre ; une parole, jamais** : elle est entière et à sa place, ou elle est cachée, et l'élève la dit.
 * Tout se fait à voix haute : ni case à cocher, ni rond vide, rien qui ressemble à un bouton. Un enfant est tutoyé ; un adolescent, un adulte, est vouvoyé.
 * L'ouverture et l'annonce ont le dessin de celles d'« Apprendre à lire » et de « Juz 'Amma en grands mots » (`annonces.ts`, `ouvertures.ts`).
 * Comme les autres pages d'un livre illustré, celles-ci changent d'un âge à l'autre (directeur, 24/12/2026 : « rien ne change sur l'écran ») : `pour`.
 */
import { ARABE, BAS, BD, BG, c, cadre, coins, COURANTE, DR, fenetre, G, LARGE, largeur, lignesDe, milieu, ornement, parole, phrase, pied, rect, t, taillePour, TITRE, trait } from "./dessin";
import type { Age, Classe } from "./classe";
import { forme, image, MISE, PAROLE } from "./feuilles";
import { Exercice, feuilles, Langue, Livre3, livreEn, Neuve, Selon, Structure } from "./illustre";
import type { Qui } from "../supports/classe/figures";

/** Les mots qui reviennent, dans chaque langue. */
const MOTS = {
  fr: { partie: "Partie", sur: "sur", page: "page", pages: ["Pour vérifier\u00a0: page", "Pour vérifier\u00a0: pages", "à"], eleve: "Pour l'élève", enseignant: "Pour l'enseignant", apprend: { tu: "Ce que tu apprends", vous: "Ce que vous apprenez" }, contient: (n: number) => `${n} page${n > 1 ? "s" : ""}, puis une révision`, questions: "Encore quelques questions", suite: ["Ensuite", "Ensuite\u00a0: partie"], etapes: "Trois fois, de mieux en mieux" },
  en: { partie: "Part", sur: "of", page: "page", pages: ["To check: page", "To check: pages", "to"], eleve: "For the student", enseignant: "For the teacher", apprend: { tu: "What you will learn", vous: "What you will learn" }, contient: (n: number) => `${n} page${n > 1 ? "s" : ""}, then a review`, questions: "A few more questions", suite: ["Next", "Next: part"], etapes: "Three times, better each time" },
} as const;
const AGES: Age[] = ["enfants", "adolescents", "adultes"], r2 = (v: number) => Math.round(v * 100) / 100;
export const selon = <T,>(x: Selon<T>, age: Age): T => (x && typeof x === "object" && "tu" in x ? (age === "enfants" ? x.tu : x.vous) : (x as T));

/** Une porte : un rectangle fini en arche ; le motif de l'académie. */
const porte = (x: number, y: number, l: number, h: number, coul: string) => coins(x, y, l, h, [l / 2, l / 2, 0, 0], coul);
const puce = (cx: number, cy: number) => porte(cx - 10, cy - 14, 20, 26, c.accent);
/** Une petite porte et ce qu'elle dit : le numéro d'une partie, la lettre d'un dessin, le rang d'une parole. */
const plaque = (x: number, y: number, dit: string, k = 1) => porte(x, y, 52 * k, 64 * k, c.accent) + t(dit, x + 26 * k, y + 47 * k, 33 * k, c.fond, { f: TITRE, g: 700 });

/** Un titre posé à gauche. */
const enTitre = (s: string, x: number, y: number, taille: number, coul: string) => t(s, x, y, taille, coul, { a: "start", f: TITRE, g: 700 });

/** Un petit mot qui annonce le suivant (« à », « le », « aux ») n'aime pas finir une ligne. */
const PETIT_MOT = /^(à|aux?|c'est|ce|chez|dans|de|des|du|elle|en|et|ils?|la|les?|ne|on|ou|où|par|qu'on|que|qui|sa|sans|se|ses|son|sur|ta|tes|ton|un|une|vos|votre|a|an|and|at|by|for|in|is|it|of|or|the|to|we|what|with|you|your)$/i;
/** Une phrase va à la ligne là où ses lignes se ressemblent le plus : le moins de lignes possible, jamais un petit mot seul sur la dernière, et le moins possible au bout d'une ligne. */
const auFil = (s: string, place: number, taille: number, g = 600) => {
  const M = s.split(" "), W = M.map((m) => largeur(m, taille, undefined, g)), e = largeur("a a", taille, undefined, g) - 2 * largeur("a", taille, undefined, g), memo = new Map<number, { n: number; c: number; L: string[] }>();
  const suite = (a: number): { n: number; c: number; L: string[] } => {
    if (a === M.length) return { n: 0, c: 0, L: [] }; if (memo.has(a)) return memo.get(a)!; let m = { n: 1e9, c: 1e9, L: [] as string[] }, w = -e;
    for (let b = a + 1; b <= M.length; b++) { w += W[b - 1] + e; if (w > place && b > a + 1) break; const q = suite(b), k = { n: q.n + 1, c: q.c + (1 - w / place) ** 2 + (b < M.length && PETIT_MOT.test(M[b - 1]) ? 0.06 : 0), L: [M.slice(a, b).join(" "), ...q.L] }; if (k.n < m.n || (k.n === m.n && k.c < m.c)) m = k; }
    memo.set(a, m); return m;
  }; return suite(0).L;
};
type Bloc = { h: number; dessine: (y: number, h: number) => string; /** Ce bloc prend la place qui reste, jusqu'à cette hauteur. */ jusqua?: number };
/** Un encadré crème, comme partout ce qui n'est pas de l'arabe : son titre, haut de `tt`, puis ses phrases. `droite` : un mot au bout du titre ; `rangs` : un numéro au lieu d'une puce. */
const encadre = (titre: string, tt: number, L: string[], x: number, l: number, taille: number, { droite = "", rangs = false } = {}): Bloc => {
  const marge = 26, retrait = rangs ? 54 : 40, saut = 1.32, entre = 13, M = L.map((s) => auFil(s, l - 2 * marge - retrait, taille)), h = 45 + tt + M.reduce((n, m) => n + Math.max(m.length * taille * saut, rangs ? 48 : 0), 0) + entre * (M.length - 1) + 24;
  return { h, dessine: (y, H) => { let k = y + 45 + tt, s = coins(x, y, l, H, [28, 28, 28, 28], c.autre) + enTitre(titre, x + marge, y + 19 + tt, tt, c.surAutre) + (droite ? t(droite, x + l - marge, y + 17 + tt, 28, c.doux, { a: "end" }) : ""); M.forEach((m, i) => { s += (rangs ? plaque(x + marge, k + taille * 0.62 - 24, String(i + 1), 0.7) : puce(x + marge + 12, k + taille * 0.62)) + phrase(m, x + marge + retrait, k + taille * 0.96, taille, c.encre, { a: "start" }, saut); k += Math.max(m.length * taille * saut, rangs ? 48 : 0) + entre; }); return s; } };
};
type Contexte = { I: Classe["illustres"]; livre: Livre3; langue: Langue; age: Age; q: Qui; lire: boolean; n: number; S: Structure; D: Structure["fr"]; titre: string;
  /** Ce que cède une page trop pleine : 0, rien ; 1, tout ce qu'elle peut. `court` : ses paroles prennent les coupes qui font le moins de lignes, au lieu de celles de l'âge. */ serre: number; court?: boolean;
  /** La taille de chaque parole écrite ici ; et la même page à l'âge d'avant. */ mots: Map<string, number>; avant?: Contexte };
/** Ce que l'âge change ici, comme sur les pages des gestes et des paroles (`MISE`) : plus l'élève est petit, plus ses mots sont grands ; le dessin prend la place qu'ils rendent. */
const PART: Record<Age, number> = { enfants: 1.13, adolescents: 1, adultes: 0.9 };
/** La plus petite taille d'une phrase ; et celle de ce qui s'adresse à l'enseignant : il lit la même page que l'élève, avec ses yeux d'adulte, quel que soit l'âge du livre. */
const PETIT = 28, ENSEIGNANT = 30;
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
/** Deux encadrés côte à côte, de même hauteur : à gauche l'élève, à droite l'enseignant. Le plus long prend un peu de la largeur de l'autre. */
const deux = (x: Contexte, eleve: string[], enseignant: string[]): Bloc => { const m = MOTS[x.langue], tt = pour(x, 35, SOUPLE), [, E, M] = [443, 460, 426, 480, 406, 500, 386].map((l): [number, Bloc, Bloc] => { const E = encadre(m.eleve, tt, eleve, G, l, pour(x, 32)), M = encadre(m.enseignant, tt, enseignant, G + l + 14, DR - G - l - 14, ENSEIGNANT); return [Math.max(E.h, M.h), E, M]; }).reduce((a, b) => (b[0] < a[0] - 1 ? b : a)), h = Math.max(E.h, M.h); return { h, dessine: (y) => E.dessine(y, h) + M.dessine(y, h) }; };

/** Le numéro, dans le livre, de la page `k` d'`illustres.json` (depuis 1), ou d'une page de structure. */
const numero = (x: Contexte, ou: number | Neuve) => 1 + feuilles(x.I, x.livre, x.langue).findIndex((p) => (typeof ou === "number" ? p.k === ou - 1 : p.neuve?.[0] === ou[0] && p.neuve?.[1] === ou[1]));
/** Le dessin de la page `k`. En petit, l'assise perd sa loupe sur les pieds, dont les mots ne se liraient plus : c'est l'assise de la page « La deuxième unité ». */
const dessinDe = (x: Contexte, k: number) => (X: number, Y: number, l: number, h: number) => { const nom = x.I.livres[x.livre].pages[k - 1].dessin; return image(nom === "assise" ? "assis" : nom, x.q, x.langue, X, Y, l, h); };

/** Ces dessins s'arrêtent à leur bord droit : dans une porte, la manche va jusqu'au cadre. */
const AU_BORD = ["bras-droit"];
/** Un dessin du livre dans une porte ouverte. */
const porteOuverte = (x: Contexte, k: number, X: number, y: number, l: number, h: number, bord: number, coul: string) => {
  const b = l - 2 * bord, nom = x.I.livres[x.livre].pages[k - 1].dessin, haut = y + bord + b * 0.12, H = h - bord - b * 0.12, L = Math.min(b * 0.86, H * forme(nom, x.q)), gauche = X + bord + (AU_BORD.includes(nom) ? b - L : (b - L) / 2); return porte(X, y, l, h, coul) + fenetre(X + bord, y + bord, b, h - bord, [b / 2, b / 2, 0, 0], c.lavis, dessinDe(x, k)(gauche, haut, L, H));
};

/** La première page : le nom du livre dans l'arche ; ses parties, chacune avec un de ses dessins et la page où elle commence ; puis ce que fait l'élève et ce que fait l'enseignant. */
const ouverture = (x0: Contexte) => serrer(x0, (x) => {
  const { S, D, age } = x, m = MOTS[x.langue], haut = 54, arche = 330 - 30 * x.serre, y0 = haut + arche, B = deux(x, selon(D.eleve, age), D.enseignant), y1 = BAS - B.h, tn = pour(x, 36), td = pour(x, 30, SOUPLE), sn = tn * 1.11, sd = td * 1.23, R = [...S.parties.map((p, i) => ({ porte: String(i + 1), ...D.parties[i], k: p.dessin, page: numero(x, ["annonce", i]) })), { porte: "", ...D.ensemble, k: S.ensemble.dessin, page: S.ensemble.de ? numero(x, S.ensemble.de) : numero(x, ["pratique", 0]) }], h = (y1 - 18 - y0) / R.length;
  const grand = Math.min(84 * PART[age], 78000 / largeur(x.titre, 100, TITRE, 700)), petit = Math.min(36 * PART[age], 780 / largeur(D.sous, 1)), v = h - 24, lv = Math.min(210, v * 1.2), place = DR - 16 - lv - 24 - (G + 130);
  let juste = true, s = cadre() + `<path d="M${G} ${y0}V${haut + 180}C${G} ${haut + 70} 250 ${haut} 500 ${haut}S${DR} ${haut + 70} ${DR} ${haut + 180}V${y0}Z" fill="${c.fort}"/>` + ornement(500, haut + 86, 88, c.douxFort) + t(x.titre, 500, haut + 224, grand, c.surFort, { f: TITRE, g: 700 }) + t(D.sous, 500, haut + 282, petit, c.douxFort) + rect(G, y0, 104, h * R.length, c.lavis);
  R.forEach((r, i) => {
    const y = y0 + i * h, milieu = y + h / 2, nom = auFil(r.nom, place, tn, 700), dit = auFil(r.dit, place, td), H = nom.length * sn + dit.length * sd + 32, k = milieu - H / 2; juste = juste && H + 30 - 10 * x.serre <= h; if (i) s += trait(G, y, DR, y, c.filet, 2.4);
    s += (r.porte ? plaque(G + 26, milieu - 32, r.porte) : ornement(G + 52, milieu, 62, c.accent)) + phrase(nom, G + 130, k + tn * 0.86, tn, c.surLavis, { a: "start", g: 700 }, 1.11) + phrase(dit, G + 130, k + nom.length * sn + td * 0.93, td, c.doux, { a: "start" }, 1.23) + t(`${m.page} ${r.page}`, G + 130, k + nom.length * sn + dit.length * sd + 26, 28, c.surLavis, { a: "start", g: 700 });
    s += fenetre(DR - 16 - lv, y + 12, lv, v, [20, 20, 20, 20], c.lavis, dessinDe(x, r.k)(DR - 16 - lv + 8, y + 20, lv - 16, v - 8));
  });
  return juste ? s + `<path d="M${G} ${y0}V${r2(y1 - 34)}a16 16 0 0 0 16 16H${DR - 16}a16 16 0 0 0 16 -16V${y0}" fill="none" stroke="${c.violet}" stroke-width="3"/>` + B.dessine(y1, B.h) + pied(x.n) : null;
}, `${x0.livre}, ouverture`)[0];

/** Tout en haut d'une annonce : le nom du livre, et où l'on en est. */
const enHaut = (x: Contexte, droite: string) => { const T = 30 * PART[x.age]; return t(x.titre, G, 82, T, c.doux, { a: "start" }) + t(droite, DR, 82, T, c.doux, { a: "end" }); };
/** L'annonce d'une partie : sa porte, ouverte sur un de ses dessins ; ce qu'elle apporte ; une consigne pour l'élève, une pour l'enseignant. */
const annonce = (x0: Contexte, k: number) => serrer(x0, (x) => {
  const { S, D, age } = x, m = MOTS[x.langue], P = S.parties[k], d = D.parties[k], tn = pour(x, 60), tr = pour(x, 34), tp = pour(x, 36), nom = lignesDe(d.nom, 860, tn, { f: TITRE, g: 700 }), resume = auFil(d.resume, 860, tr);
  const A = encadre(selon(m.apprend, age), pour(x, 35), selon(d.apprend, age), G, DR - G, pour(x, 33), { droite: m.contient(P.a - P.de + 1) }), B = deux(x, [selon(d.eleve, age)], [d.enseignant]);
  /** La page, pour une porte de cette hauteur et ces blancs entre les blocs ; et où elle finit. */
  const batir = (h: number, e: number): [string, number] => {
    const l = h * 0.86, X = 500 - l / 2, y = 118; let s = porteOuverte(x, P.dessin, X, y, l, h, 26, c.fort) + rect(X - 34, y + h, l + 68, 16, c.fort, 4) + rect(X - 70, y + h + 22, l + 140, 16, c.violet, 4);
    let z = y + h + 38 + e + tp * 0.78; s += t(`${m.partie} ${k + 1}`, 500, z, tp, c.accent, { g: 700 }); z += tn + 10; s += phrase(nom, 500, z, tn, c.surLavis, { f: TITRE, g: 700 }, 1.13); z += (nom.length - 1) * tn * 1.13 + 26 + tr; s += phrase(resume, 500, z, tr, c.encre, {}, 1.38); z += (resume.length - 1) * tr * 1.38 + 14 + e;
    return [s + A.dessine(z, A.h) + B.dessine(z + A.h + Math.min(e, 30), B.h), z + A.h + Math.min(e, 30) + B.h];
  };
  // Ce qui reste de la page agrandit la porte, puis se partage entre les blocs.
  const libre = BAS - batir(330, 26)[1], h = 330 + Math.max(0, Math.min(250, libre * 0.8)), e = 26 + Math.max(0, Math.min(48, (libre - (h - 330)) / 2)); return libre < 0 ? null : cadre() + enHaut(x, `${m.partie} ${k + 1} ${m.sur} ${S.parties.length}`) + batir(h, e)[0] + pied(x.n);
}, `${x0.livre}, annonce ${k + 1}`)[0];

/** Le bandeau d'une page illustrée : le même que celui des gestes. */
const bandeau = (x: Contexte, dit: string) => { const T = Math.min(MISE[x.age].titre[0], (100 * (DR - G - largeur(x.titre, 28) - 40)) / largeur(dit, 100, TITRE, 700)); return rect(0, 0, LARGE, 160, c.fort) + enTitre(dit, G, 80 + T * 0.37, T, c.surFort) + t(x.titre, DR, 98, 28, c.douxFort, { a: "end" }); };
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
  return { h, jusqua: h + 26, dessine: (y, H) => { const k = y + (H - h) / 2 + m / 2; return rect(BG, y, BD - BG, H, c.bande, 30) + L.map((l, j) => parole(l, bords[j][0], bords[j][1], milieu(k + j * p, p, em, L.flatMap((z) => z.split(" ")), f), em, f)).join("") + phrase(lit, x0 + W / 2, k + L.length * p + 12 + tl, tl, c.accent, {}, 1.31) + rang(y, H); } };
});
/** « Pour vérifier : pages 3 à 6 » : les réponses sont dans le livre. */
const verifier = (x: Contexte, de: number, a: number) => { const [un, plusieurs, et] = MOTS[x.langue].pages; return de === a ? `${un} ${de}` : `${plusieurs} ${de} ${et} ${a}`; };
/** La porte d'après, ouverte sur son dessin. */
const suivante = (x: Contexte, k: number): Bloc => {
  const m = MOTS[x.langue], fin = k >= x.S.parties.length, d = fin ? x.D.ensemble : x.D.parties[k], px = BG + 34, l = 230, X = px + l + 36, place = BD - 40 - X, tn = pour(x, 52, SOUPLE), tp = pour(x, 34, SOUPLE), N = lignesDe(d.nom, place, tn, { f: TITRE, g: 700 }), P = auFil(d.dit, place, tp), sn = tn * 1.15, y1 = 14 - 4 * x.serre + tn, y2 = y1 + (N.length - 1) * sn + 20 - 6 * x.serre + tp, T = tp + y2 + (P.length - 1) * tp * 1.32;
  return { h: Math.max(200 - 60 * x.serre, T + 44 - 22 * x.serre), jusqua: 330, dessine: (y, h) => { const y0 = y + (h - T) / 2 + tp * 0.82, L = Math.min(l, h - 28); return coins(BG, y, BD - BG, h, [30, 30, 30, 30], c.fort) + porteOuverte(x, fin ? x.S.ensemble.dessin : x.S.parties[k].dessin, px + (l - L) / 2, y + 28, L, h - 28, 14, c.douxFort) + t(fin ? m.suite[0] : `${m.suite[1]} ${k + 1}`, X, y0, tp, c.douxFort, { a: "start", g: 700 }) + N.map((l, i) => enTitre(l, X, y0 + y1 + i * sn, tn, c.surFort)).join("") + phrase(P, X, y0 + y2, tp, c.surFort, { a: "start" }, 1.32); } };
};
/** Pose des blocs du haut en bas de la page : les paroles et les textes sont aussi grands que la page le permet ; ce qui reste va d'abord aux blocs qui peuvent grandir, puis entre eux. */
const poser = (x: Contexte, blocs: (x: Contexte) => Bloc[], quoi: string) => {
  const y0 = 180, e = 12, reste = (B: Bloc[]) => BAS - y0 - B.reduce((n, b) => n + b.h, 0) - e * (B.length - 1), [B] = serrer(x, (z) => { const B = blocs(z); return reste(B) < 0 ? null : B; }, quoi); let libre = reste(B);
  const H = B.map((b) => b.h); for (let tour = 0; tour < 6 && libre > 0.5; tour++) { const S = B.map((b, i) => Math.max(0, (b.jusqua ?? 0) - H[i])), T = S.reduce((a, b) => a + b, 0); if (!T) break; const k = Math.min(1, libre / T); S.forEach((v, i) => { H[i] += v * k; }); libre -= T * k; }
  const plus = Math.min(26, libre / Math.max(1, B.length - 1)); let y = y0 + Math.max(0, libre - plus * (B.length - 1)) / 2, s = ""; B.forEach((b, i) => { s += b.dessine(y, H[i]); y += H[i] + e + plus; }); return s;
};
const exercice = (x: Contexte, E: Exercice): Bloc[] => ("dessins" in E ? [dessins(x, E.dessins, E.colonnes, E.mini, E.maxi)] : paroles(x, E.paroles));

/** La révision d'une partie : ses gestes dans le désordre, ses paroles à compléter, deux ou trois questions, puis la partie d'après. */
const revision = (x: Contexte, k: number) => {
  const { S, D } = x, m = MOTS[x.langue], P = S.parties[k], d = D.parties[k].revision;
  const blocs = (x: Contexte) => [...P.revision.flatMap((E, i) => { const s = d.consignes[i]; return [...(s ? [consigne(x, selon(s, x.age))] : []), ...exercice(x, E)]; }), encadre(m.questions, pour(x, 35), selon(d.questions, x.age), BG, BD - BG, pour(x, 34), { droite: verifier(x, numero(x, P.de), numero(x, P.a)) }), suivante(x, k + 1)];
  return bandeau(x, feuilles(x.I, x.livre, x.langue)[x.n - 1].moment) + poser(x, blocs, `${x.livre}, révision ${k + 1}`) + pied(x.n);
};
/** La pratique complète : tous les dessins, dans l'ordre, sans leur nom ni leur nombre de fois ; puis trois manières de recommencer. */
const pratique = (x: Contexte) => {
  const { S, D } = x, m = MOTS[x.langue], d = D.pratique, P = S.pratique, blocs = (x: Contexte) => [consigne(x, selon(d.consigne, x.age), pour(x, 36)), dessins(x, P.dessins, P.colonnes, P.mini, P.maxi, (k, i) => (P.dessous === "page" ? `${m.page} ${numero(x, k)}` : String(i + 1))), encadre(m.etapes, pour(x, 35), selon(d.etapes, x.age), BG, BD - BG, pour(x, 33), { rangs: true }), ...(d.enseignant ? [encadre(m.enseignant, pour(x, 35), d.enseignant, BG, BD - BG, ENSEIGNANT)] : [])];
  return bandeau(x, d.nom) + poser(x, blocs, `${x.livre}, pratique`) + pied(x.n);
};

/** Une page de structure du livre ouvert. `n` : son numéro. */
export const pageDeStructure = (I: Classe["illustres"], livre: Livre3, langue: Langue, [genre, k]: Neuve, age: Age, q: Qui, lire: boolean, n: number) => { const S = I.structures![livre]!, x: Contexte = { I, livre, langue, age, q, lire, n, S, D: S[langue], titre: livreEn(I, livre, langue).titre, serre: 0, mots: new Map() }; return genre === "ouverture" ? ouverture(x) : genre === "annonce" ? annonce(x, k) : genre === "revision" ? revision(x, k) : pratique(x); };
