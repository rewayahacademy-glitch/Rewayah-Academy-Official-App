/**
 * Les pages des livres de classe, dans les formes que le directeur a choisies (23/12/2026, 23 h 30 : « Pages internes, voici mon choix, ça vient des 3 catégories ») :
 *   - le Coran aux grands mots, la prière, les ablutions, les invocations : des bandes ;
 *   - les lettres et les syllabes : un tableau ;
 *   - les chapitres 6 et 7 d'« Apprendre à lire » : un tableau pour les syllabes, des bandes dès que c'est du texte du Coran ;
 *   - « Les sourates courtes » : la page même du Coran aux grands mots, avec un fond derrière les lettres où deux règles s'entendent.
 * Partout, une ligne va du bord droit au bord gauche (`ligne.ts`), et ce qui est en arabe est sur un fond lilas, ce qui est en français sur un fond crème.
 *
 * Ici, on dessine. Où finissent les lignes et les pages se décide avant, une fois pour toutes (`composer.ts`), et se relit (outils/supports-classe). Aucun texte n'est écrit ici : ceux du Coran viennent du
 * Moushaf de l'application, les autres des livres.
 */
import { annonce, fin, ouverture, texte } from "./annonces";
import { assiette, BAS, BD, BG, boite, c, cadre, coins, DR, enTete, fenetre, G, haute, hautTete, large, largeur, LARGE, lettre, lignesDe, Marque, milieu, numero, parole, phrase, pied, pleine, posee, r2, rect, reperes, rond, rosace, t, taillePour, TEXTE, TITRE, ARABE, COURANTE, tete, teteFine, trait, versetsDe } from "./dessin";
import { allonger, Ecriture, mesurer, Place, ramasser, Traits } from "./ligne";
import type { Age, Classe, Lecture, Sourate, Unite } from "./classe";
import { dessin, Livre3, NOMS } from "./illustre";
import { arabe, coupees, dire, place as placeDe, retourner } from "./langue";
import type { Qui } from "../supports/classe/figures";

// ───────── Le Coran ─────────
/** La taille des mots du Coran, en millièmes de la largeur de la page. La page d'aujourd'hui, avec ses quinze lignes : 50. */
export const CORAN: Record<Age, number> = { enfants: 133, adolescents: 110, adultes: 90 };
/** Où commencent les lignes : sous le nom de la sourate et la basmala, sous son nom seul (Al-Fatiha), en haut d'une page qui suit, ou sous le rappel qu'elle porte. Puis la hauteur d'une ligne, en cadratins : la plus serrée, la plus aérée. */
export const HAUTS = { basmala: 414, nom: 208, suite: 104, rappel: 200 }, PAS = [1.62, 2.02] as const;
const blanc = 14; // entre deux bandes

/** Les morceaux d'une ligne du Coran : [verset, premier mot, dernier mot exclu], à la suite. La marque ferme le verset, et reste près de son dernier mot. */
export const morceaux = (S: Sourate, l: number[]): Marque[] => { const E: Marque[] = []; for (let k = 0; k < l.length; k += 3) { const [v, a, b] = l.slice(k, k + 3), M = S.v[v - 1].split(" "); M.slice(a, b).forEach((mot, i) => E.push({ mot, v, i: a + i })); if (b === M.length) E.push({ w: 0.9, pres: true, v }); } return E; };
/** Le fond d'une ligne : un verset sur deux en lilas, l'autre en crème ; on voit où chacun commence et où il finit. La bande, elle, garde la même longueur. */
const fondsVersets = (P: (Place & Marque)[], y: number, h: number, em: number, r: number) => {
  let x = BD, s = ""; P.forEach((p, k) => { const q = P[k + 1]; if (q && q.v === p.v) return; const fin = q ? G + ((p.x - p.large + q.x) / 2) * em : BG, a = x === BD ? r : 0, b = q ? 0 : r; s += coins(fin, y, x - fin, h, [b, a, a, b], p.v! % 2 ? c.bande : c.autre); x = fin; }); return s;
};
/** Vrai pour la ligne qui ferme la sourate : elle peut rester au milieu (pilote, 23/12/2026, 21 h 56). */
const finDeSourate = (S: Sourate, l: number[]) => l.at(-3) === S.v.length && l.at(-1) === S.v[S.v.length - 1].split(" ").length;
/** Vrai pour « Allâhou-s-samad » (112:2) quand ce verset a une ligne à lui : le nom d'Allah ne s'allonge pas, et deux mots aux deux bouts d'une bande ne se lisent pas ensemble. Il se pose au milieu, comme une dernière ligne. */
export const auMilieu = (S: Sourate, l: number[]) => S.s === 112 && l.length === 3 && l[0] === 2 && l[1] === 0 && l[2] === 2;
/** Le plus grand blanc d'une dernière ligne, en cadratins, avant de la poser au milieu : dans le Coran, puis pour la dernière rangée d'un verset, dans un livre de lecture. */
export const COURTE = { coran: 0.55, phrase: 1 };
/** Un verset rappelé : son contour, et sa largeur, en millièmes de cadratin (outils/supports-classe/rappels.py). */
export type Rappel = { large: number; trace: string };
/**
 * En haut de la page qui suit une coupe (pilote, 24/12/2026 : « deux pages dont la seconde reprend en tête, en plus clair, le début du serment : rappel visuel, pas une répétition récitée ») : le premier verset de la suite, plus
 * petit, plus clair, sans bande et sans numéro ; puis trois points, et un filet. C'est un dessin, pas un texte : ce verset est à sa place une page plus tôt, et un lecteur d'écran ne doit pas le lire ici.
 */
const TAILLE_RAPPEL = 60, rappeler = ({ large, trace }: Rappel) => {
  const l = (large * TAILLE_RAPPEL) / 1000, d = 500 + (l + 92) / 2; let z = `<g data-dessin="rappel" transform="translate(${r2(d - l)} 160) scale(${TAILLE_RAPPEL / 1000})"><path d="${trace}" fill="${c.pale}"/></g>`; for (let i = 0; i < 3; i++) z += rond(d - l - 40 - i * 24, 146, 4.5, c.pale);
  return z + trait(G, 190, DR, 190, c.filet, 2.4);
};
/** Au bas des deux pages d'une coupe, hors du cadre du Coran, après les versets (pilote, 24/12/2026) : sur la première, que la phrase n'est pas finie ; sur la seconde, ce qu'est le rappel. */
const AU_BAS = { suite: ["La phrase continue", "à la page suivante."], rappel: ["Un rappel pour les yeux :", "on ne le récite pas."] }, direAuBas = (q: keyof typeof AU_BAS) => retourner(500, () => phrase(coupees(AU_BAS[q], AU_BAS[q].join(" "), 400), G, 1636, 34, c.doux, { a: "start" }, 40 / 34));
/** `rappel` : le verset à rappeler en haut de la page, quand elle suit une coupe. `tourne` : la page finit à cette coupe, et la phrase continue sur la suivante. `lecon` : la même page, ligne pour ligne, dans « Les sourates courtes » : la leçon en haut, à la place du juz ; et les endroits où deux règles s'entendent (`marques`), dits au bas de la page. */
export const pageCoran = (S: Sourate, L: number[][], { em, debut, n, rappel, tourne, lecon, marques = {} }: { em: number; debut: boolean; n: number; rappel?: Rappel; tourne?: boolean; lecon?: string; marques?: Record<string, [number, ...Endroit][]> }) => {
  const nom = `سُورَةُ ${S.titre}`, v1 = L[0][0], v2 = L[L.length - 1].at(-3)!, haut = (h: number, y: number) => rect(0, 0, LARGE, h, c.fort) + versetsDe(nom, v1, v2, DR, y, 34, c.douxFort) + (lecon ? t(lecon, G, y, debut ? 24 : 30, c.surFort, { a: "start", f: TITRE, g: 700 }) : t(S.s === 1 ? "الجزء ١" : "الجزء ٣٠", G, y, 34, c.douxFort, { f: ARABE, a: "end" })), vues = new Set<number>(), y0 = debut ? (S.basmala ? HAUTS.basmala : HAUTS.nom) : rappel ? HAUTS.rappel : HAUTS.suite, pas = Math.min(PAS[1] * em, (BAS + blanc - y0) / L.length), h = pas - blanc, E = L.map((l) => morceaux(S, l)), base = h / 2 + assiette(E.flatMap((X) => X.flatMap((m) => m.mot ?? [])), h, em);
  let s = ""; if (debut) {
    s += haut(190, 60) + enTete(nom, 111);
    if (S.basmala) s += parole(S.basmala, G, DR, 328, 114, ARABE);
  } else s += haut(84, 58) + (rappel ? rappeler(rappel) : "");
  L.forEach((l, i) => {
    const y = y0 + i * pas, P = pleine(E[i], G, DR, em, finDeSourate(S, l) || auMilieu(S, l) ? COURTE.coran : undefined); s += fondsVersets(P, y, h, em, 30);
    if (lecon) for (const v of new Set(P.map((p) => p.v!))) for (const r of [8, 9]) { const M = (marques[`${S.s}:${v}`] ?? []).filter((m) => m[0] === r).map((m) => m.slice(1) as Endroit), z = M.length ? surligner(M, P.filter((p) => p.v === v), G, y + base, em, r === 9 ? c.long : c.regle) : ""; if (z) vues.add(r); s += z; }
    s += posee(P, G, y + base, em);
  });
  return s + pied(n, debut && S.s === 1) + (tourne ? direAuBas("suite") : rappel ? direAuBas("rappel") : "") + legende(vues);
};
/** Au bas de la page d'une sourate : ce que dit chaque couleur. Elle ne se dit que si on la voit. */
const legende = (vues: Set<number>) => retourner(500, () => ([[8, c.regle, "noun ou tanwin"], [9, c.long, "allongement long"]] as const).filter(([r]) => vues.has(r)).map(([r, coul, m]) => (r === 8 ? rect(G, 1626, 30, 30, coul, 6) + t(m, G + 44, 1650, 25, c.doux, { a: "start" }) : rect(DR - 30, 1626, 30, 30, coul, 6) + t(m, DR - 44, 1650, 25, c.doux, { a: "end" }))).join(""));

// ───────── Les livres de lecture ─────────
export type Lu = "lettres" | "voyelles" | "lecture" | "sourates";
/** Le nom de chaque partie d'« Apprendre à lire », tel que la page le porte. */
export const NOM: Record<Lu, string> = { lettres: "Les lettres et les voyelles brèves", voyelles: "De l'allongement à la chadda", lecture: "Les règles de récitation et l'écriture du Mushaf", sourates: "Les sourates courtes" };
/** Une page faite d'un seul tenant, sans rien à couper : tout l'alphabet, les dix-sept sourates ; dans « Apprendre à lire », l'ouverture du livre (`O`), l'annonce d'un chapitre (`C2`), sa fin (`F2`), un petit texte (`T3`). */
export const seule = (u: Unite) => /^(A|S|O|[CFT]\d+)$/.test(u.code);
export const nomUnite = (u: Unite) => u.court ?? (u.code[0] === "T" ? `Texte ${u.code.slice(1)}` : u.code[0] === "C" ? `Chapitre ${u.code.slice(1)}` : seule(u) ? u.titre! : `${u.code[0] === "L" ? "Leçon" : "Révision"} ${u.code.slice(1)}`);
/** L'endroit du livre, en haut de la page : son chapitre, quand la partie en a. */
const endroit = (livre: Lu, u: Unite) => (u.chapitre ? `Chapitre ${u.chapitre[0]} · ${u.chapitre[1]}` : NOM[livre]);
/** Une phrase écrite par nous, dans l'écriture de tous les jours : « ~mot_mot_mot », seule sur sa ligne. Ses mots, ou rien. */
export const notre = (l: string) => (/^~[^ ]*_[^ ]*$/.test(l) ? l.slice(1).split("_") : null);
/** La taille des lettres, des syllabes et des mots à lire un par un, et la plus petite hauteur de leur ligne ; puis la hauteur des lettres nouvelles, côte à côte. */
const MESURES: Record<Lu, Record<Age, { em: number; h: number; neuves: number }>> = {
  lettres: { enfants: { em: 183, h: 176, neuves: 292 }, adolescents: { em: 158, h: 152, neuves: 260 }, adultes: { em: 112, h: 144, neuves: 190 } },
  voyelles: { enfants: { em: 176, h: 226, neuves: 0 }, adolescents: { em: 140, h: 180, neuves: 0 }, adultes: { em: 112, h: 144, neuves: 0 } },
  lecture: { enfants: { em: 156, h: 214, neuves: 0 }, adolescents: { em: 128, h: 176, neuves: 0 }, adultes: { em: 104, h: 144, neuves: 0 } },
  sourates: { enfants: { em: 156, h: 214, neuves: 0 }, adolescents: { em: 128, h: 176, neuves: 0 }, adultes: { em: 104, h: 144, neuves: 0 } },
};
/** Dans la première partie, dès qu'il y a une voyelle ou un mot, les lignes sont hautes : les signes sont au-dessus et au-dessous des lettres. */
const mesure = (livre: Lu, age: Age, u: Unite) => MESURES[livre === "lettres" && u.lignes.some((l) => /[=~]|\p{M}/u.test(l)) ? "voyelles" : livre][age];
/** Un rang de la page. `n` : le numéro de la ligne. Des cases : un tableau. Des mots : chacun sur sa bande. Une phrase : un verset entier, ou une phrase entière du Coran, sur une seule bande, en une rangée ou plus ; `f` : une phrase à nous, dans l'écriture de tous les jours, jamais sur le fond du Coran. */
type Cases = { h: number; s: "cases" | "mots"; n: number; X: string[]; vue?: boolean };
type Rang = Cases | ({ h: number } & ({ s: "neuves"; n: number; X: string[] } | { s: "phrase"; n: number; v: string; f?: Ecriture; em: number; R: [number, number][]; X: string[]; fin?: boolean } | { s: "entete"; X: string[] } | { s: "groupe"; t: string; r?: string }));
const ENTETE = 50, GROUPE = 56;
/** Une phrase qui finit un long verset porte son numéro, comme un verset entier : la page dit, juste dessous, que ce n'en est que la fin (pilote, 25/12/2026). Le texte du Coran ne change pas. `PLACE_FIN` : la hauteur de ces mots. */
const FIN = "la fin du verset", PLACE_FIN = 40;
/** Les lettres et les syllabes : un tableau. Du texte du Coran : des bandes. */
export const enTable = (l: Lu) => l === "lettres" || l === "voyelles";
/** L'écriture d'un verset va d'un bord à l'autre de sa bande, à gauche du numéro de la ligne. */
export const PHRASE: Record<"table" | "bande", [number, number]> = { table: [G + 22, 844], bande: [G, 868] };
/** Combien de lettres nouvelles ouvrent la leçon, une par ligne. */
export const nouvelles = (livre: Lu, u: Unite) => (livre === "lettres" && u.code[0] === "L" ? u.lignes.findIndex((l) => l.includes(" ") || l.replace(/\u200d/g, "").length > 1) : 0);
/** Les rangs d'une page : les lignes `a` à `b` d'une leçon. `rangees` : où un long verset va à la ligne ; `tailles` : celle de chaque verset. Une phrase d'une seule rangée a une carte assez haute pour toute son encre. */
export const rangs = (livre: Lu, age: Age, u: Unite, a: number, b: number, rangees: Record<string, number[]>, tailles: Record<string, number>): Rang[] => {
  const m = mesure(livre, age, u), R: Rang[] = [], neuves = nouvelles(livre, u); let i = a;
  if (u.consigne) R.push({ s: "groupe", t: u.consigne, h: GROUPE });
  if (neuves > 1 && a === 1) { R.push({ s: "neuves", n: 1, X: u.lignes.slice(0, neuves), h: m.neuves }); i = neuves + 1; }
  for (; i <= b; i++) {
    if (u.colonnes && i === Math.max(a, u.colonnes[0]) && i <= u.colonnes[1]) R.push({ s: "entete", X: u.entete ?? ["au début", "au milieu", "à la fin"], h: ENTETE });
    const X = u.lignes[i - 1].split(" "), g = u.groupes?.filter(([d]) => d <= i).at(-1); if (g && (g[0] === i || i === a)) R.push({ s: "groupe", t: g[1], r: g[2], h: GROUPE });
    const v = u.phrases?.[i], N = notre(u.lignes[i - 1]), fin = u.fins?.includes(i); if (v || N) { const M = N ?? X.map((x) => x.slice(1)), k = rangees[`${u.s}:${i}`] ?? [], corps = tailles[`${u.s}:${i}`] ?? CORAN[age], f = N ? COURANTE : ARABE, seule_ = k.length ? 0 : (Math.max(...M.map((x) => boite(x, f).h)) + Math.max(...M.map((x) => boite(x, f).b))) * corps + 20; R.push({ s: "phrase", n: i, v: v ?? "", ...(N ? { f: COURANTE as Ecriture } : {}), em: corps, X: M, R: [0, ...k].map((d, j) => [d, k[j] ?? M.length]), h: Math.max((k.length + 1) * 1.6 * corps + 6, seule_) + (fin ? PLACE_FIN : 0), ...(fin ? { fin } : {}) }); continue; }
    const mots = !enTable(livre) && X.every((x) => x[0] === "=") && !(u.colonnes && i >= u.colonnes[0] && i <= u.colonnes[1]); R.push({ s: mots ? "mots" : "cases", n: i, X, h: m.h, vue: neuves > 0 && X.some((x) => !u.lignes.slice(0, neuves).includes(x)) });
  }
  return R;
};
/** La hauteur du haut de page : le bandeau de la leçon, ou son rappel. */
const titreTable = (u: Unite, a: number) => (a > 1 ? 58 : u.titre || u.regle ? 136 : 104);
/** La place que les rangs se partagent, et le blanc entre deux. */
export const placePour = (livre: Lu, u: Unite, a: number) => (enTable(livre) ? { y: 108 + titreTable(u, a), bas: BAS, e: 0 } : { y: a > 1 ? 104 : 20 + hautTete(nomUnite(u), livre === "lecture" ? u.titre : undefined, u.regle), bas: BAS, e: 12 });
/** La marque de fin de verset ferme un verset dès que ce signe s'apprend (leçon 38, la troisième page à tourner du chapitre 6). Jamais une phrase à nous. */
export const finVerset = (livre: Lu, u: Unite, v: string) => (v && (livre === "sourates" || (livre === "lecture" && u.s >= 3)) ? Number(v.split(":")[1]) : 0);
/** Une rangée d'un verset, prête à remplir. */
export const rangee = (X: string[], [a, b]: [number, number], fin: number): Marque[] => [...X.slice(a, b).map((mot, i): Marque => ({ mot, i: a + i })), ...(fin && b === X.length ? [{ w: 0.9, pres: true, v: fin }] : [])];

/** Une rangée posée d'un bord à l'autre. Dans une leçon ou une révision, deux ou trois mots courts se ramassent au milieu : ils ne se perdent pas aux deux bouts. */
const poser = (r: { X: string[]; em: number; f?: Ecriture }, q: [number, number], fin: number, x0: number, x1: number, T: Traits) => (!T && q[1] - q[0] > 1 ? (ramasser(rangee(r.X, q, fin), (x1 - x0) / r.em, r.f ?? ARABE, T).P as (Place & Marque)[]) : pleine(rangee(r.X, q, fin), x0, x1, r.em, q[1] === r.X.length ? COURTE.phrase : undefined, r.f, T));
/** Une leçon et une révision n'étirent aucune lettre : l'élève y apprend sa forme. Les sourates, qu'il lit quand il connaît toutes les lettres, gardent les lignes du Mushaf. */
export const traitsDe = (livre: Lu): Traits => (livre === "sourates" ? 3 : 0);

/** Les lettres qui finissent un mot par une longue queue : un trait posé juste avant elles n'est pas dessiné devant, il allonge leur queue. Relevé dans la police, lettre par lettre (24/12/2026). */
const QUEUES = new Set("بتثسشصضفقكلنيى"), SOUS = new Set("جحخ"), SEULES = new Set("اأإآٱدذرزوؤءةى");
/**
 * Jusqu'où va un mot après ses `n` premières lettres, depuis son bord droit, en cadratins : on mesure le début du mot, en gardant ses lettres attachées (un liant invisible) et ses traits. Devant une dernière lettre
 * à queue, le trait posé juste avant elle lui appartient : la lettre commence avant lui. Et devant jîm, hâ ou khâ, la lettre d'avant, si elle se lie, est dessinée au-dessus d'eux (« la-khabîr ») : on va jusqu'au bout des deux.
 */
const jusque = (mot: string, n: number, T: [number, number][] = [], fin = false) => {
  if (!n) return 0; const D: number[] = []; [...mot].reduce((k, x) => { if (!/\p{M}/u.test(x) && !"\u06e5\u06e6".includes(x)) D.push(k); return k + x.length; }, 0); if (fin && SOUS.has(mot[D[n]]) && !SEULES.has(mot[D[n - 1]])) n++; const k = D[n] ?? mot.length, queue = n === D.length - 1 && QUEUES.has(mot[k]);
  return k >= mot.length ? largeur(allonger(mot, T), 1, ARABE) : largeur(allonger(mot.slice(0, k), T.filter(([j]) => (queue ? j < k : j <= k))) + "\u200d", 1, ARABE);
};
/** Là où une règle s'entend : [du mot, après tant de lettres, au mot, après tant de lettres] (outils/supports-classe/regles.py). Un fond derrière les lettres, jamais un trait ni un signe : rien ne doit se confondre avec l'écriture du Moushaf. */
export type Endroit = [number, number, number, number];
/** Un endroit à cheval sur deux lignes se voit des deux côtés : la fin de l'une, le début de l'autre. Deux endroits qui se touchent restent deux : un filet de fond les sépare. */
const surligner = (E: Endroit[], P: (Place & Marque)[], x0: number, y: number, em: number, coul: string = c.regle) => {
  const B: [number, number][] = []; for (const [i, a, k, b] of E) { const p = P.find((x) => x.mot && x.i === i), q = P.find((x) => x.mot && x.i === k); if (!p && !q) continue; const d = p ? p.x - jusque(p.mot!, a, p.T) + 0.05 : q!.x + 0.05, g = q ? q.x - jusque(q.mot!, b, q.T, true) - 0.05 : p!.x - p!.large - 0.05, der = B.at(-1), libre = der ? der[0] - d : 1; if (libre > 0.08) B.push([g, d]); else if (libre < -0.24) der![0] = g; else { const m = (der![0] + d) / 2; der![0] = m + 0.04; B.push([g, m - 0.04]); } }
  return B.map(([g, d]) => rect(x0 + g * em, y - 1.01 * em, (d - g) * em, 1.42 * em, coul, Math.round(0.17 * em))).join("");
};

/** Ce qui se lit dans des cases : tout à la même taille sur la page, chaque lettre au milieu de sa case. */
const cases = (R: Cases, x0: number, x1: number, y: number, h: number, em: number, E: Endroit[] = []) => {
  const l = (x1 - x0) / R.X.length, nu = R.X.filter((x) => x[0] !== "۝"), base = nu.length ? milieu(y, h, em, nu) : 0; let s = ""; for (let k = 1; k < R.X.length; k++) s += trait(x0 + k * l, y, x0 + k * l, y + h, c.filet, 2.4);
  R.X.forEach((x, i) => { const cx = x1 - (i + 0.5) * l; if (x[0] === "۝") { s += rosace(cx, y + h / 2, Math.min(h * 0.72, l * 0.8), Number(x.slice(1).replace(/./g, (d) => String("٠١٢٣٤٥٦٧٨٩".indexOf(d))))); return; } if (x[0] === "=") s += surMot(x.slice(1), i, E, cx, base, em); s += lettre(x, cx, base, em); }); return s;
};
/** Ce qui est surligné dans un mot seul. */
const surMot = (mot: string, i: number, E: Endroit[], cx: number, y: number, em: number, coul: string = c.regle) => { const M = E.filter(([a]) => a === i); if (!M.length) return ""; const w = mesurer(mot).w, b = boite(mot), m = cx / em + (b.g - b.d) / 2; return surligner(M, [{ mot, i, x: m + w / 2, T: [], large: w }], 0, y, em, coul); };
/** La plus grande taille pour ces rangs : dans la hauteur de la ligne, et chaque mot dans sa case. */
const tailleCases = (R: Cases[], max: number, l: number, h: (r: Rang) => number, part = 0.86) => Math.min(max, ...R.flatMap((r) => { const X = r.X.filter((x) => x[0] !== "۝"); return X.length ? [(h(r) * 0.92) / haute(X), ...X.map((x) => ((l / r.X.length) * part) / large(x))] : []; }));

/** Les hauteurs vraies des rangs d'une page : la place qui reste se partage. Un verset sur plusieurs rangées reste serré : on voit que c'est le même. */
const AERE: Record<Rang["s"], number> = { neuves: 1.16, cases: 1.32, mots: 1.26, phrase: 1.18, entete: 1, groupe: 1 };
/** `aere` : dans les sept chapitres, une page de peu de lignes les espace davantage, pour ne pas laisser son bas vide. */
const etirer = (R: Rang[], place: number, e: number, aere = false) => {
  const peu = (aere ? R.filter((r) => "n" in r) : R).length < 5 ? 1.35 : 1, h = (r: Rang, k: number) => r.h * Math.min(k, aere && "n" in r ? AERE.cases * peu : AERE[r.s] * (r.s === "cases" ? peu : 1)), tout = (k: number) => R.reduce((n, r) => n + h(r, k), 0) + e * (R.length - 1); let a = 0.5, b = 1.9; for (let i = 0; i < 30; i++) { const m = (a + b) / 2; if (tout(m) <= place) a = m; else b = m; } return new Map(R.map((r) => [r, h(r, a)]));
};

type Reste = { n: number; rangees: Record<string, number[]>; tailles: Record<string, number>; marques?: Record<string, Endroit[]>; sansPoints?: [number, number]; versets?: string };
/** Ce qui se dit une fois, au bas de la page où on le voit la première fois : [leçon, ligne]. */
const premiereFois = (ou: [number, number] | undefined, u: Unite, a: number, b: number) => ou?.[0] === u.s && ou[1] >= a && ou[1] <= b;
/**
 * Les lignes d'écriture d'une phrase dans sa carte. Un signe d'arrêt est tout en haut d'un mot, et c'est lui qu'on apprend à voir (leçon 44) : il ne colle pas au bord (pilote, 25/12/2026). Toutes les rangées
 * descendent ensemble, ou montent, tant qu'il reste de l'air de l'autre côté ; après, la première seule se rapproche des autres. Dans une carte trop basse, l'encre est au milieu.
 */
const AIR = 26;
const assises = (X: string[], R: [number, number][], y: number, H1: number, em: number, f: Ecriture = ARABE) => {
  const n = R.length, p = H1 / n, a = assiette(X, p, em, f), encre = (j: number) => X.slice(...R[j]).map((x) => boite(x, f)), h = Math.max(...encre(0).map((b) => b.h)) * em, d = Math.max(...encre(n - 1).map((b) => b.b)) * em;
  let B = R.map((_, j) => y + (j + 0.5) * p + a), haut = B[0] - h - y - AIR, bas = y + H1 - AIR - B[n - 1] - d; if (n === 1 && haut + bas < 0) return [B[0] + (bas - haut) / 2];
  const s = haut < 0 && bas > 0 ? Math.min(-haut, bas) : bas < 0 && haut > 0 ? -Math.min(-bas, haut) : 0; B = B.map((b) => b + s); haut += s; bas -= s; return n === 1 ? B : B.map((b, j) => b + Math.max(0, -haut) * (1 - j / (n - 1)) - Math.max(0, -bas) * (j / (n - 1)));
};
/** Un petit titre, au milieu de la page. Quand sa règle a un nom arabe, il est juste à côté, sur la même ligne, dans l'écriture de tous les jours : un titre pour l'enseignant, jamais une ligne à lire. */
const petitTitre = (g: { t: string; r?: string }, y: number, taille: number, place = 1e4) => {
  if (!g.r) return t(g.t, 500, y, taille, c.surLavis, { g: 700 }); const nom = g.r, e = 32, A = Math.min(40, place / haute(g.r.split(" "), COURANTE)), a = largeur(g.r, A, COURANTE), k = Math.min(taille, (taille * (DR - G - e - a)) / largeur(g.t, taille, TEXTE, 700)), w = largeur(g.t, k, TEXTE, 700), x = 500 - (w + e + a) / 2;
  if (!dire(g.t)) return t(nom, 500, place > 1e3 ? y + 2 : milieu(y - 38 + (GROUPE - place) / 2, place, A, nom.split(" "), COURANTE), A, c.surLavis, { f: COURANTE });
  return retourner(500, () => t(g.t, x, y, k, c.surLavis, { a: "start", g: 700 }) + t(nom, x + w + e + a, place > 1e3 ? y + 2 : milieu(y - 38 + (GROUPE - place) / 2, place, A, nom.split(" "), COURANTE), A, c.surLavis, { f: COURANTE, a: "start" }));
};
/** Une page des lettres ou des voyelles : un seul tableau, le numéro de chaque ligne dans sa colonne, à droite. */
const pageTable = (livre: Lu, age: Age, u: Unite, a: number, b: number, o: Reste) => {
  const M = 866, y0 = 108, T = titreTable(u, a), nom = nomUnite(u), R = rangs(livre, age, u, a, b, o.rangees, o.tailles), P = placePour(livre, u, a), H = etirer(R, P.bas - P.y, 0, true), h = (r: Rang) => H.get(r)!, bas = P.y + R.reduce((n, r) => n + h(r), 0), m = mesure(livre, age, u), lignes = `${nom} · ${a === b ? `ligne ${a}` : `lignes ${a} à ${b}`}`;
  let s = cadre() + reperes(endroit(livre, u), lignes) + coins(G, y0, DR - G, bas - y0, [16, 16, 16, 16], c.fond) + coins(G, y0, DR - G, T, [16, 16, 0, 0], c.lavis) + coins(M, P.y, DR - M, bas - P.y, [0, 0, 16, 0], c.lavis), y = P.y, vues = false;
  if (a > 1) s += t(`${nom}, la suite`, 500, y0 + 39, 28, c.surLavis, { f: TITRE, g: 700 }); else if (u.regle) s += t(u.regle, 500, y0 + 56, 50, c.surLavis, { f: COURANTE }) + t(`${nom}${u.titre ? ` · ${u.titre}` : ""}`, 500, y0 + 118, 28, c.surLavis, { g: 700 }); else s += t(nom, 500, y0 + (u.titre ? 60 : 69), 50, c.surLavis, { f: TITRE, g: 700 }) + (u.titre ? t(u.titre, 500, y0 + 108, 29, c.surLavis) : "");
  const C = R.filter((r): r is Cases => r.s === "cases"), lettres = C.filter((r) => r.X.every((x) => x.replace(/[\u200d]|\p{M}/gu, "").length === 1)), em1 = tailleCases(lettres, m.em, M - G, h), em2 = tailleCases(C.filter((r) => !lettres.includes(r)), Math.min(m.em, em1), M - G, h);
  R.forEach((r, k) => {
    const H1 = h(r), ligne = k ? trait(G, y, DR, y, c.filet, 2.4) : "";
    if (r.s === "entete") s += ligne + r.X.map((x, i) => t(x, M - ((i + 0.5) * (M - G)) / r.X.length, y + 34, 25, c.doux, { g: 700 })).join("");
    else if (r.s === "groupe") s += rect(G, y, DR - G, H1, c.lavis) + ligne + petitTitre(r, y + 38, 27, H1 - 10);
    else if (r.s === "neuves") { const l = (M - G) / r.X.length, em = Math.min((H1 * 0.86) / haute(r.X), ...r.X.map((x) => (l * 0.72) / large(x)), m.em * 2.1); r.X.forEach((x, i) => { const d = M - i * l; s += lettre(x, d - l / 2, milieu(y, H1, em, r.X), em) + (i ? trait(d, y, d, y + H1, c.filet, 2.4) + coins(d - 47, y, 46, 44, [0, 0, 0, 14], c.lavis) + t(String(i + 1), d - 24, y + 32, 25, c.surLavis, { g: 700 }) : ""); }); s += t("1", (M + DR) / 2, y + H1 / 2 + 11, 31, c.surLavis, { g: 700 }); }
    else {
      if (r.s === "phrase") { const [x0, x1] = PHRASE.table; s += (r.f ? "" : rect(G, y, M - G, H1, c.bande)) + ligne; const B1 = assises(r.X, r.R, y, H1, r.em, r.f); r.R.forEach((q, j) => { const em = r.em, X = poser(r, q, 0, x0, x1, traitsDe(livre)), base = B1[j]; s += surligner(o.marques?.[`${u.s}:${r.n}`] ?? [], X, x0, base, em) + posee(X, x0, base, em, r.f); }); }
      else { if (r.vue) { s += rect(G, y, M - G, H1, c.autre); vues = true; } s += ligne + cases(r, G, M, y, H1, lettres.includes(r) ? em1 : em2, o.marques?.[`${u.s}:${r.n}`]); }
      s += t(String(r.n), (M + DR) / 2, y + H1 / 2 + 11, 31, c.surLavis, { g: 700 });
    }
    y += H1;
  });
  s += trait(M, P.y, M, bas, c.filet, 2.4) + rect(G, y0, DR - G, bas - y0, "none", 16, `stroke="${c.violet}" stroke-width="3"`); if (vues) s += retourner(500, () => rect(G, 1626, 30, 30, c.autre, 6, `stroke="${c.filet}" stroke-width="2"`) + t("avec une lettre déjà vue", G + 44, 1650, 25, c.doux, { a: "start" })); return s + pied(o.n, false, premiereFois(o.sansPoints, u, a, b), true);
};

/** Une page des chapitres 6 et 7. Une syllabe est dans une case ; un mot du Coran a sa bande à lui ; un verset entier est d'un trait, sur une seule bande ; une phrase à nous est sur un fond blanc. */
const pageBandes = (livre: Lu, age: Age, u: Unite, a: number, b: number, o: Reste) => {
  const R = rangs(livre, age, u, a, b, o.rangees, o.tailles), P = placePour(livre, u, a), H = etirer(R, P.bas - P.y, P.e, livre === "lecture"), h = (r: Rang) => H.get(r)!, m = mesure(livre, age, u), fondR = u.code === "N9" ? c.long : c.regle, nom = u.regle && u.code[0] === "N" ? "Règle" : nomUnite(u), lignes = a === b ? `ligne ${a}` : `lignes ${a} à ${b}`, ou = u.passages ? o.versets! : endroit(livre, u), B = 874, N = 916;
  let s = a > 1 ? teteFine(u.court ?? nom, `${ou} · ${lignes}`) : tete(nom, u.regle && livre === "sourates" ? [`${u.titre} · ${lignes}`] : [u.titre!, `${ou} · ${lignes}`], u.regle), y = P.y;
  const C = R.filter((r): r is Cases => r.s === "cases" || r.s === "mots"), libre = (r: { X: string[] }) => B - BG - (r.X.length - 1) * P.e, em1 = Math.min(...C.filter((r) => r.s === "cases").map((r) => tailleCases([r], m.em, B - BG, h)), m.em), em2 = Math.min(...C.filter((r) => r.s === "mots").map((r) => Math.min((h(r) * 0.92) / haute(r.X.map((x) => x.slice(1))), (libre(r) - r.X.length * 40) / r.X.reduce((n, x) => n + large(x.slice(1)), 0))), m.em);
  for (const r of R) {
    const H1 = h(r), coul = "n" in r && r.n % 2 ? c.bande : c.autre, sur = "n" in r && r.n % 2 ? c.surLavis : c.surAutre, E = ("n" in r && o.marques?.[`${u.s}:${r.n}`]) || [];
    if (r.s === "entete") s += r.X.map((x, i) => t(x, B - ((i + 0.5) * (B - BG)) / r.X.length, y + 36, 26, c.doux, { g: 700 })).join("");
    else if (r.s === "groupe") s += petitTitre(r, y + 40, 29);
    else if (r.s === "cases") s += coins(BG, y, BD - BG, H1, [26, 26, 26, 26], c.fond) + coins(B, y, BD - B, H1, [0, 26, 26, 0], c.lavis) + cases(r, BG, B, y, H1, em1, E) + trait(B, y, B, y + H1, c.filet, 2.4) + rect(BG, y, BD - BG, H1, "none", 26, `stroke="${c.filet}" stroke-width="2.4"`) + t(String(r.n), N, y + H1 / 2 + 11, 30, c.surLavis, { g: 700 });
    else if (r.s === "mots") {
      // Chaque mot sur sa bande, d'autant plus large que le mot est long ; la première porte aussi le numéro de la ligne.
      const W = r.X.map((x) => large(x.slice(1)) * em2), reste = (libre(r) - W.reduce((n, w) => n + w, 0)) / W.length, base = milieu(y, H1, em2, r.X.map((x) => x.slice(1))); let x1 = B; r.X.forEach((x, i) => { const l = W[i] + reste, d = i ? x1 : BD; s += coins(x1 - l, y, d - x1 + l, H1, [26, 26, 26, 26], coul) + surMot(x.slice(1), i, E, x1 - l / 2, base, em2, fondR) + lettre(x, x1 - l / 2, base, em2); x1 -= l + P.e; }); s += numero(r.n, N, y + H1 / 2, sur);
    } else if (r.s === "phrase") {
      const [x0, x1] = PHRASE.bande, em = r.em, B1 = assises(r.X, r.R, y, H1 - (r.fin ? PLACE_FIN : 0), em, r.f); s += (r.f ? rect(BG, y, BD - BG, H1, c.fond, 30, `stroke="${c.filet}" stroke-width="2.4"`) : rect(BG, y, BD - BG, H1, coul, 30)) + numero(r.n, N, y + H1 / 2, r.f ? c.surLavis : sur);
      r.R.forEach((q, j) => { const X = poser(r, q, finVerset(livre, u, r.v), x0, x1, traitsDe(livre)), base = B1[j]; s += surligner(E, X, x0, base, em, fondR) + posee(X, x0, base, em, r.f); }); if (r.fin) s += t(FIN, x0 + 8, y + H1 - 24, 27, sur, { a: "start", g: 600 });
    }
    y += H1 + P.e;
  }
  return s + pied(o.n, false, premiereFois(o.sansPoints, u, a, b));
};

/** Les vingt-huit lettres ensemble, chacune avec ses trois formes. */
const pageAlphabet = (u: Unite, n: number) => {
  const y0 = 108, T = 62, h = 203, l = (DR - G) / 4, Z = "\u200d", R = u.lignes.map((x) => x.split(" ")), em = Math.min(118, ...R.map((X) => (142 * 0.9) / haute(X))), formes = (x: string) => ("ادذرزو".includes(x) ? [x, Z + x, Z + x] : [x + Z, Z + x + Z, Z + x]);
  let s = cadre() + reperes(endroit("lettres", u), u.titre!) + coins(G, y0, DR - G, T + 7 * h, [16, 16, 16, 16], c.fond) + coins(G, y0, DR - G, T, [16, 16, 0, 0], c.lavis) + t("La lettre, puis au début, au milieu et à la fin d'un mot", 500, y0 + 41, 28, c.surLavis, { g: 700 });
  for (let i = 0; i < 7; i++) s += trait(G, y0 + T + i * h, DR, y0 + T + i * h, c.filet); for (let i = 1; i < 4; i++) s += trait(G + i * l, y0 + T, G + i * l, y0 + T + 7 * h, c.filet);
  R.forEach((X, r) => X.forEach((x, k) => { const cx = DR - (k + 0.5) * l, y = y0 + T + r * h; s += lettre(x, cx, milieu(y + 2, 134, em, X), em) + formes(x).map((f, j) => lettre(f, cx + 64 - j * 64, y + 174, 50, c.accent)).join(""); }));
  return s + rect(G, y0, DR - G, T + 7 * h, "none", 16, `stroke="${c.violet}" stroke-width="3"`) + pied(n);
};
/** Après l'annonce des sourates courtes : les dix-sept sourates des bases, dans l'ordre où on les apprend. L'enseignant en montre une, l'élève la récite. */
const pageNoms = (u: Unite, n: number) => {
  const y0 = 108, T = 62, h = 237, l = (DR - G) / 3, N = u.noms!, em = Math.min(84, ...N.map(([, x]) => (l * 0.78) / large(x)));
  let s = cadre() + reperes(NOM.sourates, u.titre!) + coins(G, y0, DR - G, T + 6 * h, [16, 16, 16, 16], c.fond) + coins(G, y0, DR - G, T, [16, 16, 0, 0], c.lavis) + t("L'enseignant montre une sourate, l'élève la récite", 500, y0 + 41, 28, c.surLavis, { g: 700 });
  for (let i = 0; i < 6; i++) s += trait(G, y0 + T + i * h, DR, y0 + T + i * h, c.filet); for (let i = 1; i < 3; i++) s += trait(G + i * l, y0 + T, G + i * l, y0 + T + 6 * h, c.filet);
  N.forEach(([k, ar, nom, v], i) => { const cx = DR - ((i % 3) + 0.5) * l, y = y0 + T + Math.floor(i / 3) * h; s += t(ar, cx, milieu(y + 6, 128, em, N.map((x) => x[1])), em, c.encre, { f: ARABE }) + (arabe() ? "" : t(nom, cx, y + 168, 31, c.surLavis, { g: 700 })) + t(`${k} · ${v} versets`, cx, y + 204, 25, c.doux); });
  return s + rect(G, y0, DR - G, T + 6 * h, "none", 16, `stroke="${c.violet}" stroke-width="3"`) + pied(n);
};
export const pageLue = (livre: Lu, age: Age, u: Unite, a: number, b: number, o: Reste) => {
  switch (seule(u) ? u.code[0] : "") {
    case "A": return pageAlphabet(u, o.n);
    case "S": return pageNoms(u, o.n);
    case "O": return ouverture(u, age, o.n);
    case "C": return annonce(u, age, o.n);
    case "F": return fin(u, age, o.n);
    case "T": return texte(u, endroit(livre, u), nomUnite(u), o.rangees[`${u.s}:0`], o.tailles[`${u.s}:0`], o.n);
    default: return enTable(livre) ? pageTable(livre, age, u, a, b, o) : pageBandes(livre, age, u, a, b, o);
  }
};

// ───────── Les livres illustrés ─────────
/** La plus grande taille d'une parole, par âge ; une parole d'un ou deux mots peut la dépasser, pour aller elle aussi d'un bord à l'autre (`composer.ts`). */
export const PAROLE: Record<Age, number> = { enfants: 134, adolescents: 108, adultes: 86 };
/**
 * Ce que l'âge change dans une page illustrée, dès la première (directeur, 24/12/2026 : « quand tu cliques entre les différents types d'affichage, rien ne change sur l'écran » ; pilote, le même jour : les pages sont
 * refaites, aucun mot ne change). Les plus petits lisent les plus grands mots ; le dessin prend la place qui reste, donc il grandit quand les mots rapetissent. `large` : la part de la page que remplit une ligne de la
 * parole. Toutes les lignes d'une page gardent la même longueur, mais une ligne plus courte a des mots plus petits : sans cela, une parole longue avait la même taille pour tous. `plancher` : la parole ne descend
 * jamais plus bas ; sa ligne s'allonge d'abord (`composer.ts`).
 */
export const MISE: Record<Age, { titre: [number, number, number, number]; phrase: number; avant: number; passage: number; note: number; lit: number; sens: number; large: number; plancher: number }> = {
  enfants: { titre: [60, 50, 52, 1], phrase: 58, avant: 47, passage: 38, note: 36, lit: 41, sens: 38, large: 1, plancher: 94 },
  adolescents: { titre: [52, 44, 45, 0.92], phrase: 47, avant: 39, passage: 33, note: 32, lit: 37, sens: 34, large: 0.89, plancher: 80 },
  adultes: { titre: [46, 38, 39, 0.84], phrase: 39, avant: 33, passage: 29, note: 29, lit: 33, sens: 31, large: 0.78, plancher: 68 },
};
/** Le titre du haut : sur une ligne, sinon sur deux, jamais plus ; aussi grand que l'âge le permet, et toujours un cran plus petit qu'à l'âge d'avant, même quand c'est la place qui commande. `titre` : la plus grande taille sur une ligne, la plus petite, la plus grande sur deux, la part de la place. */
const titreDe = (dit: string, place: number, [un, moins, deux, part]: [number, number, number, number]): [number, string[]] => {
  const seul = Math.floor(Math.min(un, (part * 100 * place) / largeur(dit, 100, TITRE, 700))); if (seul >= moins) return [seul, coupees([dit], dit, place)]; const enDeux = (k: number) => lignesDe(dit, place, k, { f: TITRE, g: 700 });
  let k = 52; while (k > 24 && enDeux(k).length > 2) k--; const T = Math.min(deux, Math.floor(part * k)); return [T, enDeux(T)];
};
/** Où commence et où finit une ligne de la parole, qui remplit cette part de la page. */
export const bordsParole = (part: number): [number, number] => { const l = ((DR - G) * part) / 2, m = (G + DR) / 2; return [m - l, m + l]; };
const FOIS = ["", "une fois", "", "trois fois"];
const goutte = (x: number, y: number, k: number) => `<g transform="translate(${placeDe(x)} ${y}) scale(${k})"><path d="M0 -17 C 10 -5, 11 2, 11 4 A 11 11 0 1 1 -11 4 C -11 2, -10 -5, 0 -17 Z" fill="#86D0FF" stroke="#2F86C5" stroke-width="2.4"/></g>`;
/** « trois fois » : autant de gouttes, ou de ronds, puis les mots. */
const fois = (n: number, eau: boolean, cx: number, y: number) => retourner(cx, () => { const m = FOIS[n], l = largeur(m, 34, undefined, 700), p = 40, x = cx - (n * p + 12 + l) / 2; return Array.from({ length: n }, (_, i) => (eau ? goutte(x + p * (i + 0.5), y - 9, 1.05) : rond(x + p * (i + 0.5), y - 12, 12, c.accent))).join("") + t(m, x + n * p + 12, y, 34, c.encre, { a: "start", g: 700 }); });
/** Un dessin dans son cadre : debout sur le bas du cadre, aussi grand que possible. `monte` : la part du vide qui passe sous lui, pour une scène qui a son propre sol. */
export const image = (n: string, q: Qui, x0: number, y: number, l: number, haut: number, monte = 0) => { const x = placeDe(x0, l), { svg, vue } = dessin(n, q), [vx, vy, vl, vh] = vue, k = Math.min(l / vl, haut / vh), h = haut - (haut - vh * k) * monte; return `<g data-dessin="1" transform="translate(${(x + (l - vl * k) / 2 - vx * k).toFixed(2)} ${(y + h - vh * k - vy * k).toFixed(2)}) scale(${k.toFixed(4)})">${svg}</g>`; };
export const forme = (n: string, q: Qui) => { const [, , l, h] = dessin(n, q).vue; return l / h; };

/** Le dessin garde au moins un cinquième de la page. */
export const DESSIN_MIN = 330;
/** Avec « Lecture et sens », une parole longue ne laissait presque rien au dessin : elle prend alors les coupes de l'âge au-dessus, moins de lignes, toujours aussi longues ; le reste de la page ne change pas. */
/** En arabe, la lecture en lettres latines et le sens ne s'écrivent pas ; leur place reste, pour que chacun voie la même page en salle. */
/** `i` : le rang de la page parmi celles d'`illustres.json` ; `n` : son numéro dans le livre, avec les pages de structure. */
export const pageIllustree = (I: Classe["illustres"], livre: Livre3, i: number, age: Age, q: Qui, lire: boolean, n = i + 1) => {
  const ages = (["enfants", "adolescents", "adultes"] as Age[]).slice(["enfants", "adolescents", "adultes"].indexOf(age)), toutes = ages.map((coupes) => () => mettre(I, livre, i, age, q, lire, coupes, n)); let mieux = toutes[0]();
  for (const suivante of toutes.slice(1)) { if (mieux.dessin >= DESSIN_MIN) break; const p = suivante(); if (p.dessin > mieux.dessin) mieux = p; } return mieux.page;
};
const mettre = (I: Classe["illustres"], livre: Livre3, i: number, age: Age, q: Qui, lire: boolean, coupes: Age, n: number) => {
  const { titre, pages } = I.livres[livre], P = pages[i], M = MISE[age], W = DR - G, e = 14, y0 = 180, eau = livre === "ablutions", court = livre === "invocations"; let s = "";
  // En haut : dans les invocations, ce que l'on fait (« Au réveil, on dit : ») ; ailleurs, le moment, et la phrase vient sous le dessin.
  const place = W - largeur(titre, 28) - 40, dit = court ? P.geste : P.moment, [T0, L0] = titreDe(dit, place, M.titre); s += retourner(500, () => rect(0, 0, LARGE, 160, c.fort) + phrase(L0, G, 80 + T0 * 0.37 - ((L0.length - 1) * T0 * 1.25) / 2, T0, c.surFort, { a: "start", f: TITRE, g: 700 }, 1.25) + t(titre, DR, 98, 28, c.douxFort, { a: "end" }));
  type Bloc = { h: number; dessine: (y: number, h: number) => string }; const H: Bloc[] = [], boiteTexte = (L: { l: string[]; T: number; coul: string; o?: Parameters<typeof t>[5]; avant?: number; latin?: boolean }[], plus = 0, bas?: (y: number) => string, marge = 28): Bloc => { const h = L.reduce((n, x) => n + x.l.length * x.T * 1.32 + (x.avant ?? 0), 0) + 2 * marge + plus; return { h, dessine: (y, H1) => { const tait = (x: { latin?: boolean }) => !!x.latin && arabe(); let z = L.every(tait) ? "" : rect(BG, y, BD - BG, H1, c.autre, 30), k = y + (H1 - h) / 2 + marge; for (const x of L) { k += x.avant ?? 0; if (!tait(x)) z += phrase(x.l, 500, k + x.T * 0.94, x.T, x.coul, x.o, 1.32); k += x.l.length * x.T * 1.32; } return z + (bas?.(k) ?? ""); } }; };
  if (P.passage) { const ar = I.paroles.takbir.ar, k = M.passage, em = 2 * k, x = 650 + (66 - em) * 2, L = lignesDe(P.passage, x - G - 40, k); H.push({ h: Math.max(em * 1.7, L.length * k * 1.27 + 40), dessine: (y, h) => retourner(500, () => rect(BG, y, BD - BG, h, c.autre, 30) + rect(x, y + 10, BD - x - 10, h - 20, c.bande, 22) + phrase(L, G + 8, y + h / 2 + k * 0.36 - ((L.length - 1) * k * 1.27) / 2, k, c.encre, { a: "start" }, 1.27) + parole(ar, x + 28, BD - 38, milieu(y, h, em, ar.split(" "), COURANTE), em)) }); }
  const seul = P.dessin === "ordre" || P.dessin === "unites", iDessin = H.length; H.push({ h: 0, dessine: () => "" });
  if (!court) { const T = P.parole ? M.avant : M.phrase, L = lignesDe(P.geste, W - 24, T), f = !P.parole && P.fois; H.push(boiteTexte([{ l: L, T, coul: c.encre }], f ? 58 : 0, f ? (y) => fois(f, eau, 500, y + 44) : undefined, P.parole ? 20 : 32)); }
  const texteBas: Parameters<typeof boiteTexte>[0] = []; let femme: Bloc | null = null;
  if (P.parole) {
    const R = I.paroles[P.parole], [em0, coupees, part0] = R.lignes[coupes], L = coupees.map((l) => l.replace(/\s+/g, " ").trim()), k0 = coupes === age ? 1 : Math.max(1, M.large / part0), em = em0 * k0, [g0, d0] = bordsParole(part0 * k0), f = R.coran ? ARABE : COURANTE; // une demande qui est un verset du Coran garde l'écriture du Moushaf
    L.forEach((l) => H.push({ h: em * 1.5 + 34, dessine: (y, h) => rect(BG, y, BD - BG, h, c.bande, 30) + parole(l, g0, d0, milieu(y, h, em, l.split(" "), f), em, f) }));
    if (P.fois) H.push({ h: 58, dessine: (y, h) => fois(P.fois!, eau, 500, y + h / 2 + 12) });
    if (P.noteAr) { const ar = P.noteAr, m = taillePour([ar], 420 * M.large, 2.8 * M.passage); femme = { h: 4 * M.passage, dessine: (y, h) => retourner(500, () => rect(BG, y, BD - BG, h, c.bande, 30) + t(P.note!, G + 8, y + h / 2 + 11, M.passage, c.encre, { a: "start" }) + parole(ar, DR - 10 - 430, DR - 10, milieu(y, h, m, ar.split(" "), COURANTE), m)) }; H.push(femme); }
    if (lire) texteBas.push({ l: lignesDe(R.lit, W - 40, M.lit), T: M.lit, coul: c.accent, latin: true }, { l: lignesDe(R.fr, W - 40, M.sens, { g: 500 }), T: M.sens, coul: c.encre, o: { g: 500 }, avant: 8, latin: true }); if (lire && P.noteLit) texteBas.push({ l: lignesDe(`${P.note} ${P.noteLit}`, W - 40, 33), T: 33, coul: c.accent, avant: 10, latin: true });
  }
  if (P.note && !P.noteAr) texteBas.push({ l: lignesDe(P.note, W - 40, M.note, { g: 500 }), T: M.note, coul: c.doux, o: { g: 500 }, avant: texteBas.length ? 12 : 0 }); if (texteBas.length) H.push(boiteTexte(texteBas));
  // Le dessin prend la place qui reste, sans dépasser sa propre forme ; s'il en reste encore, les bandes et les textes respirent, puis le cadre du dessin monte jusqu'en haut : aucune page ne finit sur un vide.
  const pris = H.reduce((n, b) => n + b.h, 0) + e * (H.length - 1), reste = BAS - y0 - pris, plein = seul ? 1e4 : W / forme(P.dessin, q) + 56, juste = Math.min(reste, Math.max(plein, 520)), libre = Math.min(60, (reste - juste) / (H.length - 1 || 1)), hd = reste - libre * (H.length - 1);
  H[iDessin] = { h: hd, dessine: (y, h) => (P.dessin === "unites" ? cinqPrieres(I, age, y, h) : P.dessin === "ordre" ? neufGestes(I, q, y, h) : fenetre(BG, y, BD - BG, h, [34, 34, 34, 34], c.lavis, image(P.dessin, q, G, y + 14, W, h - 14, court && P.dessin !== "eternuer" ? 0.4 : 0))) };
  let y = y0; H.forEach((b, k) => { const h = b.h + (k === iDessin ? 0 : libre); s += b.dessine(y, h); y += h + e; }); return { page: s + pied(n, !i), dessin: hd };
};
/** Les cinq prières : un rond par unité. Le nom français, puis le nom arabe en lettres latines, dessous. */
const cinqPrieres = (I: Classe["illustres"], age: Age, y: number, h: number) => retourner(500, () => { const e = 14, p = (h - 4 * e) / 5, k = MISE[age].passage / 33; return I.unites.map(([nom, latin, n], i) => { const Y = y + i * (p + e), m = Y + p / 2; return rect(BG, Y, BD - BG, p, i % 2 ? c.autre : c.bande, 30) + t(nom, G + 14, m - 4, 44 * k, c.encre, { a: "start", f: TITRE, g: 700 }) + t(latin, G + 14, m + 44 * k, 31 * k, c.doux, { a: "start" }) + Array.from({ length: n }, (_, k) => rond(590 + k * 54, m, 18, c.accent)).join("") + t(String(n), DR - 34, m + 21 * k, 60 * k, c.surLavis, { f: TITRE, g: 700 }); }).join(""); });
/** Les neuf gestes des ablutions, dans l'ordre : le dessin de chaque page, en petit. */
const neufGestes = (I: Classe["illustres"], q: Qui, y: number, h: number) => { const e = 14, l = (BD - BG - 2 * e) / 3, p = (h - 2 * e) / 3, N = NOMS; return I.livres.ablutions.pages.filter((x) => x.dessin in N).map((x, i) => { const X = BG + (i % 3) * (l + e), Y = y + Math.floor(i / 3) * (p + e), n = x.fois ?? 0; return fenetre(X, Y, l, p - 92, [26, 26, 0, 0], c.lavis, image(x.dessin, q, X + 12, Y + 10, l - 24, p - 102)) + coins(X, Y + p - 92, l, 92, [0, 0, 26, 26], c.bande) + t(`${i + 1}. ${N[x.dessin]}`, X + l / 2, Y + p - 54, 28, c.encre, { g: 700 }) + Array.from({ length: n }, (_, k) => goutte(X + l / 2 + (k - (n - 1) / 2) * 34, Y + p - 22, 0.8)).join(""); }).join(""); };
