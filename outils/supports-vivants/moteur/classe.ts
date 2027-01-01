/**
 * Les pages pour la classe (directeur, 23/12/2026 : « d'abord les supports eux-mêmes […] des pages normales, mais avec des caractères adaptés aux
 * différents âges »). On les ouvre, on les tourne. Ni jeu, ni personnage, ni son.
 *
 * Une page est un dessin de 1000 sur 1700, mis à l'échelle de la place (`feuilles.ts`) : toute la classe a donc la même page et les mêmes lignes, sur un téléphone comme sur un ordinateur. Où finissent
 * les lignes et les pages : `composer.ts`, puis `outils/supports-classe/livres`.
 */
import { el } from "./base";
import { c, COULEURS, ORNEMENT, polices, rect, styleDe } from "./dessin";
import { icone } from "./icones";
import { Endroit, Lu, nomUnite, pageCoran, pageIllustree, pageLue, Rappel, seule } from "./feuilles";
import { GARDES, pageDeGarde } from "./garde";
import { feuilles, HAUT, Illustres, imageDe, Livre3 } from "./illustre";
import { dire, manquantes, Mots, Parle, parler, serrees } from "./langue";
import { portrait } from "../supports/classe/figures";
import { retenir, retenu } from "./memoire";
import { ajouterPoints, Boite, ecrit, lettreRonde } from "./scene";
import { Ouvertures, ouvrirJuzAmma } from "./ouvertures";
import { pageDeStructure } from "./structure";

export type Age = "enfants" | "adolescents" | "adultes";
/** Une page du Coran : la sourate, la taille des mots, puis chaque ligne : verset, premier mot, dernier mot exclu, et ainsi de suite si la ligne porte plusieurs versets. La première, sans sourate et sans ligne, ouvre le livre. Un quatrième élément, quand la page suit une coupe : le verset à rappeler en haut (verset, premier mot, dernier mot exclu). */
type Page = [number, number, number[][], number[]?];
type Taille = { debuts: Record<string, number>; P: Page[] };
/**
 * Un livre de lecture (les lettres, les voyelles, puis « Lire dans le Coran ») : les séances du programme, dans l'ordre. `L3` : leçon 3 ; `R2` : révision 2 ; `A` : tout l'alphabet, à la première page. `regle` : le nom
 * arabe de la règle, le jour où elle le reçoit ; toujours à côté du titre français. `colonnes` : les lignes rangées en colonnes, sous leur `entete`. Dans une ligne, « =mot » est un mot du Mushaf : il garde son écriture et ses points ; « ۝5 », le signe
 * de fin de verset. `phrases` : les lignes qui sont un verset entier, ou une phrase entière du Coran, d'un signe d'arrêt à l'autre (`versets.py`), et leur verset ; `fins` : celles qui n'en sont que la fin, et la page le dit. Tout le reste, ce sont des mots. `passages` : les
 * lignes où commence un passage, des versets qui se suivent ; il ouvre sa page, et la page dit sa sourate en haut, comme le Coran aux grands mots.
 * `N8`, `N9` : une règle que l'étape 4 nomme, après la sourate du jour. `court` : son nom, pour dire l'endroit ; `groupes` : la ligne où chaque cas commence, son petit titre et, pour une règle, son nom arabe. Ces neuf noms sont une liste fermée (outils/supports-classe/noms-des-regles.json).
 * « Les sourates courtes » : `sourate` et `versets`, ce que la leçon fait apprendre ; ses lignes sont ses versets, et sa page est celle du Coran aux grands mots. `consigne` : ce qu'on fait des versets d'une révision. `S` : les
 * dix-sept sourates des bases, juste après l'annonce (`noms` : numéro, nom arabe, nom latin, combien de versets).
 * « Apprendre à lire » a aussi des pages qui ne sont pas des leçons (`annonces.ts`) : `O`, l'ouverture du livre ; `C2`, l'annonce du chapitre 2 ; `F2`, sa fin ; `T3`, un petit texte, écrit pour la lecture dans
 * l'écriture de tous les jours. `page` : leurs mots. `chapitre` : son numéro, son nom court, son nom entier. Dans une ligne, « ~mot » est de l'écriture de tous les jours ; « ~mot_mot_mot », seul sur sa ligne, une phrase à nous.
 */
export type PageDite = { sous?: string; court?: string; chemin?: [string, string][]; signe?: string; resume?: string; apprend?: string[]; contient?: string; eleve?: { tu: string | string[]; vous: string | string[] }; enseignant?: string | string[]; sais?: { tu: string[]; vous: string[] }; avant?: string; suite?: [string, string, string]; arabe?: string };
export type Unite = { page?: PageDite; chapitre?: [number, string, string];  s: number; code: string; titre?: string; court?: string; groupes?: [number, string, string?][]; regle?: string; lettres?: string; colonnes?: [number, number]; entete?: string[]; passages?: number[]; sourate?: number; versets?: [number, number]; consigne?: string; noms?: [number, string, string, number][]; lignes: string[]; phrases?: Record<string, string>; fins?: number[] };
/** Ses pages : séance, première ligne, dernière ligne. Les lignes sont les mêmes pour tous les âges, avec le même numéro. Pour chaque verset (« séance:ligne »), `rangees` : le rang des mots qui ouvrent une nouvelle rangée ; `tailles` : celle de ses mots. `coran` : pour la page d'une sourate (« séance:première ligne »), la taille de ses mots et ses lignes, comme dans le Coran aux grands mots. `marques` : où une règle s'entend, dans une page de règle ; `duCoran` : dans un verset (« 111:1 »), avec le numéro de la règle devant ; `sansPoints` : la leçon et la ligne où l'on dit que le ya final du Mushaf n'a pas de points. */
export type Lecture = { unites: Unite[]; pages: Record<Age, { debuts: Record<string, number>; P: [number, number, number][]; rangees: Record<string, number[]>; tailles: Record<string, number>; coran?: Record<string, [number, number[][]]> }>; marques?: Record<string, Endroit[]>; duCoran?: Record<string, [number, ...Endroit][]>; sansPoints?: [number, number] };
export type Classe = { tailles: Record<Age, Taille>; lettres: Lecture; voyelles: Lecture; lecture: Lecture; sourates: Lecture; /** Les phrases des autres langues, et le nom de chaque sourate (`langue.ts`). */ mots?: Partial<Record<Parle, Mots>>; nomsEn?: Partial<Record<Parle, Record<string, string>>>; /** Le nom de chaque sourate en lettres latines. */ noms: Record<string, string>; formes: { points: Parameters<typeof ajouterPoints>[0]; descend: Parameters<typeof ajouterPoints>[1]; boites: Record<string, Boite> }; illustres: Illustres };
export type Sourate = { s: number; nom: string; /** Le nom tel que le mushaf l'imprime. */ titre: string; basmala: string; v: string[] };

export const AGES: [Age, string, string][] = [["enfants", "6 à 13 ans", "plus de deux fois"], ["adolescents", "14 à 17 ans", "deux fois"], ["adultes", "Adultes", "presque deux fois"]];
const ornement = (classe = "") => `<svg class="orne ${classe}" viewBox="-30 -30 517 804" aria-hidden="true"><path d="${ORNEMENT}"/></svg>`;

/** Le nom d'une page qui n'est pas une leçon, dans une liste. */
export const nomDe = (u: Unite) => (u.code === "O" ? "Avant de commencer" : u.code[0] === "C" ? `Chapitre ${u.code.slice(1)} : ${u.titre}` : u.code[0] === "T" ? `Texte à lire : ${u.titre}` : u.titre!);
/** Les parties du livre « Apprendre à lire », dans l'ordre du programme. */
export const PARTIES = ["lettres", "voyelles", "lecture", "sourates"] as const;

export class Livre {
  /** `ouvertures` : les mots des pages qui ouvrent un livre (outils/supports-classe/ouvertures.json). `rappels` : les versets rappelés en haut d'une page ; absent, aucune page n'en porte (`rappel`, dans passages.json). */
  constructor(private C: Classe & { ouvertures?: Ouvertures; rappels?: Record<string, Rappel> }, private coran: Sourate[]) { ajouterPoints(C.formes.points, C.formes.descend); }
  genre: "coran" | Lu | Livre3 = "coran"; age: Age = "enfants"; /** La page ouverte, en comptant depuis zéro ; -1 : la page de garde. */ i = 0;
  /** Les pages illustrées : la version (homme ou garçon, femme ou fille), et la parole en lettres latines avec son sens. Celle-ci est cachée aux enfants et aux adolescents, qui apprennent à lire l'arabe, tant qu'on ne la demande pas. */
  langue: Parle = "fr"; femme = false; lecture: Record<Age, boolean> = { enfants: false, adolescents: false, adultes: true };
  /** Sur un écran sombre ; et les couleurs des deux pages, par leur rôle. */
  sombre = false; readonly couleurs = COULEURS;
  get illustre(): Livre3 | null { return this.genre in this.C.illustres.livres ? (this.genre as Livre3) : null; }
  /** Le livre de lecture ouvert. */
  get lecteur() { return this.C[PARTIES.find((p) => p === this.genre) ?? "lettres"]; }
  get PI() { return feuilles(this.C.illustres, this.genre as Livre3); }
  /** Les moments d'un livre illustré, et la page où chacun commence. */
  get moments() { return this.PI.map((p, i) => [i, p.moment] as [number, string]).filter(([i, m]) => !i || this.PI[i - 1].moment !== m); }
  get T() { return this.C.tailles[this.age]; }
  get PL() { return this.lecteur.pages[this.age]; }
  get unites() { return this.lecteur.unites; }
  unite(s: number) { return this.unites.find((u) => u.s === s)!; }
  /** Le nom d'une page qui n'est pas une leçon, dans la table du livre de l'application : elle n'a pas de code. Tout l'alphabet et les dix-sept sourates en ont un. */
  nomDansLaTable(u: Unite) { return seule(u) && !"AS".includes(u.code) ? nomDe(u) : ""; }
  get total() { return this.illustre ? this.PI.length : this.genre === "coran" ? this.T.P.length : this.PL.P.length; }
  /** Le numéro écrit au bas de la première page. « Apprendre à lire » est un seul livre (pilote, 23/12/2026) : ses parties se suivent, et ses pages se comptent du début à la fin. */
  get premier() { let n = 1; for (const p of PARTIES) { if (p === this.genre) return n; n += this.C[p].pages[this.age].P.length; } return 1; }
  /** Où commence un chapitre : une sourate, une séance d'un livre de lecture, un moment de la prière. */
  debut(c: string) { return c === "garde" ? -1 : this.illustre ? Number(c) : (this.genre === "coran" ? this.T.debuts[c] : this.PL.debuts[c]) - 1; }
  get chapitre() { const i = Math.max(0, this.i); return String(this.illustre ? this.moments.filter(([k]) => k <= i).at(-1)![0] : this.genre === "coran" ? this.T.P[i][0] || 1 : this.PL.P[i][0]); }
  /** Où l'on est, en verset : en changeant de taille, on garde l'endroit, pas le numéro de la page. */
  ou(): [number, number] { const [s, , L] = this.T.P[Math.min(this.i, this.T.P.length - 1)]; return [s, L[0]?.[0] ?? 0]; }
  versVerset(s: number, v: number) { const k = this.T.P.findIndex((p) => p[0] === s && p[2].some((l) => l.some((x, j) => j % 3 === 0 && x === v))); this.i = Math.max(0, k); }
  changer(age: Age) {
    if (this.illustre || this.i < 0) { this.age = age; return; }
    if (this.genre === "coran") { const lieu = this.ou(); this.age = age; this.versVerset(...lieu); return; }
    const [u, a] = this.PL.P[Math.min(this.i, this.total - 1)]; this.age = age; this.i = Math.max(0, this.PL.P.findIndex(([x, , b]) => x === u && b >= a));
  }

  /** Les phrases de la page, pour les retrouver dans le Coran : « Ash-Shams 2 à 4, Maryam 57 ». */
  versets(): string {
    if (this.illustre || this.genre === "coran" || this.i < 0) return ""; const [q, a, b] = this.PL.P[this.i], P = this.unite(q).phrases ?? {}, G: [string, number, number][] = [];
    for (let i = a; i <= b; i++) if (P[i]) { const [s, v] = P[i].split(":"), n = Number(v), d = G.at(-1); if (d && d[0] === s && d[2] === n - 1) d[2] = n; else G.push([s, n, n]); }
    return G.map(([s, v, w]) => `${this.C.noms[s]} ${v}${w > v ? (w > v + 1 ? ` à ${w}` : ` et ${w}`) : ""}`).join(", ");
  }

  /** Ses pages, ses titres et sa table parlent la langue choisie. */
  parle() { parler(this.langue, this.genre, this.C.mots, this.C.nomsEn); }
  /** Une phrase du livre, dans la langue choisie ; et celles qui manquent encore, ou qui ne tiennent pas à leur place. */
  dire(s: string) { this.parle(); return dire(s); }
  get manquantes() { return [...manquantes.keys()]; }
  get serrees() { return [...serrees].map((x) => x.join(" : ")); }
  /** Le dessin de la page ouverte : 1000 sur 1700. */
  dessin(): string {
    this.parle();
    if (this.illustre) { const { k, neuve } = this.PI[this.i], q = { femme: this.femme, enfant: this.age !== "adultes", ado: this.age === "adolescents" }, lire = this.lecture[this.age], n = this.i + 1; return neuve ? pageDeStructure(this.C.illustres, this.illustre, neuve, this.age, q, lire, n) : pageIllustree(this.C.illustres, this.illustre, k!, this.age, q, lire, n); }
    if (this.genre === "coran") { const [s, em, L, suit] = this.T.P[this.i]; return s ? pageCoran(this.coran.find((x) => x.s === s)!, L, { em, debut: this.T.debuts[s] === this.i + 1, n: this.i + 1, rappel: suit && this.C.rappels?.[s], tourne: !!this.T.P[this.i + 1]?.[3] }) : ouvrirJuzAmma(this.C.ouvertures!.coran, this.age, this.coran, this.C.noms, this.T.P, this.i + 1); }
    const [q, a, b] = this.PL.P[this.i], u = this.unite(q); if (u.sourate) { const [em, L] = this.PL.coran![`${q}:${a}`]; return pageCoran(this.coran.find((x) => x.s === u.sourate)!, L, { em, debut: L[0][0] === 1, n: this.premier + this.i, lecon: `${nomUnite(u)} · ${this.C.noms[u.sourate]}`, marques: this.lecteur.duCoran }); }
    return pageLue(this.genre as Lu, this.age, u, a, b, { n: this.premier + this.i, rangees: this.PL.rangees, tailles: this.PL.tailles, marques: this.lecteur.marques, sansPoints: this.lecteur.sansPoints, versets: this.versets() });
  }
  /** Le signe d'un âge, en haut du livre dans l'application (`figures-application.js`) : 370 sur 370. */
  signe(age: Age, femme: boolean): HTMLElement { const z = el("div", ""); z.innerHTML = `<svg viewBox="0 0 370 370" width="370" height="370">${portrait({ femme, enfant: age !== "adultes", ado: age === "adolescents" })}</svg>`; return z; }
  /** La page, dans une place de `W` sur `H`, aussi grande que possible. Les polices doivent être prêtes (`polices`). */
  dessiner(W: number, H: number): HTMLElement {
    const w = Math.min(W, (H * 1000) / HAUT); if (this.i < 0) return this.garde(w);
    const z = el("article", `feuille-p f-${this.genre} f-${this.age}`); z.style.cssText = `width:${w}px;height:${(w * HAUT) / 1000}px;${styleDe(this.sombre)}`; z.lang = this.genre === "coran" && !this.ouvre ? "ar" : this.langue;
    z.innerHTML = `<svg viewBox="0 0 1000 ${HAUT}" role="img" aria-label="${this.ouvre ? "Avant de commencer" : this.lieu}">${rect(0, 0, 1000, HAUT, c.fond)}${this.dessin()}</svg>`; return z;
  }
  /** La page qui ouvre le livre : elle n'est dans aucune sourate. */
  get ouvre() { return this.genre === "coran" && this.i >= 0 && !this.T.P[this.i][0]; }
  /** L'endroit du livre, en mots. */
  get lieu() { if (this.illustre) return this.PI[this.i].moment; if (this.genre === "coran") { const [s, , L] = this.T.P[this.i]; return `Sourate ${this.coran.find((x) => x.s === s)!.nom}, versets ${L[0][0]} à ${L.at(-1)!.at(-3)}`; } const [q, a, b] = this.PL.P[this.i], u = this.unite(q); if (seule(u)) return nomDe(u); const d = u.versets ? u.versets[0] - 1 : 0; return u.sourate ? `${nomUnite(u)}, sourate ${this.C.noms[u.sourate]}, versets ${a + d} à ${b + d}` : `${nomUnite(u)}, lignes ${a} à ${b}`; }

  /** La page de garde : dans l'arche, le nom des deux parties du Coran, quatre lettres, quatre syllabes, le premier mot révélé (« lis »), ou un dessin du livre. */
  private garde(W: number) {
    const d = el("div", `image-g g-${this.genre}`), qui = { femme: this.femme, enfant: this.age !== "adultes", ado: this.age === "adolescents" };
    if (this.genre === "coran") { d.lang = "ar"; d.dir = "rtl"; d.append(el("p", "", this.coran.find((s) => s.s === 1)!.titre), el("p", "", "جُزْءُ عَمَّ")); }
    else if (this.genre === "lettres") ["ا", "ب", "ت", "ث"].forEach((l) => d.append(lettreRonde(l)));
    else if (this.genre === "voyelles") ["بَ", "بِ", "بُ", "بًا"].forEach((x) => d.append(ecrit(x, this.C.formes.boites[x], 82, 44)));
    else if (this.genre === "lecture") { d.lang = "ar"; d.dir = "rtl"; d.append(el("p", "", this.coran.find((s) => s.s === 96)!.v[0].split(" ")[0])); }
    else if (this.genre === "sourates") { d.lang = "ar"; d.dir = "rtl"; for (const n of [111, 99]) d.append(el("p", "", this.coran.find((s) => s.s === n)!.titre)); }
    else d.innerHTML = imageDe({ ablutions: "mains", priere: "poitrine", invocations: "reveil" }[this.genre], qui);
    return pageDeGarde(this.genre, this.age, AGES.find(([a]) => a === this.age)![1], d, ornement(), W, this.illustre ? this.langue : "fr");
  }
}

/** Le livre ouvert : la page, et de quoi la tourner. La suivante est à gauche, comme dans un livre arabe : on la tire vers la droite. */
const tourner = (hote: HTMLElement, livre: Livre, apres: () => void) => {
  const va = (d: 1 | -1) => { const k = livre.i + d; if (k < -1 || k >= livre.total) return; livre.i = k; apres(); }; let x0: number | null = null;
  hote.addEventListener("pointerdown", (e) => { x0 = e.clientX; }); hote.addEventListener("pointercancel", () => { x0 = null; }); hote.addEventListener("pointerup", (e) => { if (x0 === null) return; const dx = e.clientX - x0; x0 = null; if (Math.abs(dx) > 40) va(dx > 0 ? 1 : -1); });
  return va;
};
const bouton = (classe: string, i: Parameters<typeof icone>[0] | null, t: string, a: () => void, avant = true) => { const b = el("button", classe); b.type = "button"; const s = el("span", "", t); if (i) b.innerHTML = icone(i); if (avant) b.append(s); else b.prepend(s); b.addEventListener("click", a); return b; };

/** Les noms approuvés par le directeur (23/12/2026, 23 h 19). « Apprendre à lire » est un seul livre ; ici, on ouvre chacune de ses parties. */
const LIVRES: [string, string][] = [["coran", "Juz 'Amma en grands mots"], ["lettres", "1. Les lettres et les voyelles brèves"], ["voyelles", "2. De l'allongement à la chadda"], ["lecture", "3. Les règles de récitation et l'écriture du Mushaf"], ["sourates", "4. Les sourates courtes"], ["ablutions", "Les ablutions"], ["priere", "La prière"], ["invocations", "Les invocations quotidiennes"]];
/** Ce qu'on ajoute quand les phrases sont dans une autre langue. */
const AILLEURS = " Les phrases sont écrites dans leur langue, pas traduites du français. La parole et sa lecture ne changent pas.";
const DIT: Record<Livre3, string> = {
  ablutions: "Un geste par page, dans l'ordre. En bleu, là où l'eau doit passer. Une fille garde son voile : quand il faut le baisser, ses cheveux ne sont pas dessinés.",
  priere: "Un geste, un dessin, une parole. Les gestes suivent le livret du cheikh Ibn Baz sur la prière. Les pages sont les mêmes pour tous les âges ; la taille des mots change.",
  invocations: "Une parole par page, avec un petit dessin qui dit quand. Dix-neuf paroles courtes, chacune avec sa source.",
};
export const poserClasse = (el_: HTMLElement, C: Classe, coran: Sourate[]) => {
  const M = retenu<{ genre?: string; age?: Age; i?: number; femme?: boolean; langue?: Parle }>("classe", {}), L = new Livre(C, coran); if (LIVRES.some(([g]) => g === M.genre)) L.genre = M.genre as Livre["genre"]; L.femme = !!M.femme; if (M.langue === "en" || M.langue === "ar") L.langue = M.langue; if (M.age && M.age in C.tailles) L.age = M.age; L.i = Math.max(-1, Math.min(L.total - 1, M.i ?? -1));
  const choix = (nom: string, X: [string, string][], pris: () => string, a: (v: string) => void) => { const z = el("div", "tons"); z.setAttribute("role", "group"); z.setAttribute("aria-label", nom); const B = X.map(([v, t]) => { const b = bouton("", null, t, () => { a(v); peindre(); }); z.append(b); return [v, b] as const; }); return { z, peindre: () => B.forEach(([v, b]) => b.setAttribute("aria-pressed", String(v === pris()))) }; };
  const genre = choix("Le livre", LIVRES, () => L.genre, (v) => { if (v === L.genre) return; L.genre = v as Livre["genre"]; L.i = -1; });
  const qui = el("div", "qui-c"), version = choix("Le dessin", [["", "Garçon"], ["f", "Fille"]], () => (L.femme ? "f" : ""), (v) => { L.femme = v === "f"; }), lire = el("div", "tons"), lecture = bouton("", null, "Lecture et sens", () => { L.lecture[L.age] = !L.lecture[L.age]; peindre(); }); lire.append(lecture); const langue = choix("La langue des phrases", [["fr", "Français"], ["en", "English"], ["ar", "العربية"]], () => L.langue, (v) => { L.langue = v as Parle; }); langue.z.querySelectorAll("button").forEach((b, i) => b.setAttribute("lang", ["fr", "en", "ar"][i])); qui.append(version.z, lire, langue.z); genre.z.classList.add("livres-c");
  const age = choix("L'âge", AGES.map(([a, t]) => [a, t]), () => L.age, (v) => L.changer(v as Age));
  const place = el("div", "place-c"), dit = el("p", "dit-c"), ou = el("span", "ou-c"), nav = el("div", "nav-p"), refs = el("p", "refs-c"), saut = el("select", "saut-c"), photos = el("div", "photos-c"), tout = el("div", "tout-c"); dit.setAttribute("aria-live", "polite"); let sauts = "";
  /** Aller à une sourate, ou à une leçon. */
  const remplir = () => { const cle = `${L.genre} ${L.illustre ? L.langue : ""}`; if (sauts === cle) return; sauts = cle; saut.textContent = ""; const X: [number, string][] = L.illustre ? L.moments : L.genre === "coran" ? coran.map((s) => [s.s, `${s.s}. ${s.titre}`]) : L.unites.map((u) => [u.s, seule(u) ? nomDe(u) : `${nomUnite(u)}, ${u.sourate ? u.titre : u.titre ? u.titre[0].toLowerCase() + u.titre.slice(1) : `\u2067${u.lettres}\u2069`}`]); ([["garde", "La couverture"], ...X] as [number | string, string][]).forEach(([v, t]) => { const o = el("option", "", t); o.value = String(v); saut.append(o); }); saut.setAttribute("aria-label", L.illustre ? "Aller à un moment" : L.genre === "coran" ? "Aller à une sourate" : "Aller à une leçon"); };
  saut.addEventListener("change", () => { L.i = L.debut(saut.value); peindre(); });
  const va = tourner(place, L, () => peindre()), suivante = bouton("b", "gauche", "Page suivante", () => va(1)), avant = bouton("b", "droite", "Page d'avant", () => va(-1), false); nav.append(suivante, ou, avant);
  const plein = bouton("b fort", null, "En grand, comme dans la classe", () => ouvrir()), gauche = el("div", "livre-c"), droite = el("div", "salle-c"); gauche.append(genre.z, age.z, qui, place, nav, refs, saut, plein); droite.append(dit, tout, photos); el_.append(gauche, droite);

  // ───────── En grand : la page prend tout l'écran, à la taille qu'elle a dans la salle ─────────
  const ouvrir = (image?: string, alt = "") => {
    const d = el("dialog", "grand-c"), z = el("div", "place-c"), fermer = bouton("croix-c", "croix", "Fermer", () => d.close()); fermer.setAttribute("aria-label", "Fermer"); const page = () => { z.textContent = ""; z.append(L.dessiner(innerWidth - 12, innerHeight - 12)); };
    if (image) { const f = el("div", "defile-c"), i = el("img"); i.src = image; i.alt = alt; f.append(i); d.append(f, fermer); }
    else { const v = tourner(z, L, () => { page(); peindre(); }), A = bouton("cote-c a-gauche", "gauche", "Page suivante", () => v(1)), B = bouton("cote-c a-droite", "droite", "Page d'avant", () => v(-1)); d.append(A, z, B, fermer); d.addEventListener("keydown", (e) => { if (e.key === "ArrowLeft") v(1); else if (e.key === "ArrowRight") v(-1); }); }
    const taille = () => { if (!image) page(); }; document.body.append(d); d.showModal(); taille(); addEventListener("resize", taille); d.addEventListener("close", () => { removeEventListener("resize", taille); d.remove(); });
  };

  // ───────── Les photos de la vraie salle ─────────
  const photo = (f: string, l: number, h: number, t: string) => { const z = el("figure", l > h ? "ordi" : "tel"), b = el("button"), i = el("img"), alt = `${t}. ${LIVRES.find(([g]) => g === L.genre)![1]}${L.genre === "coran" ? ", sourate An-Naba'" : ""}.`; b.type = "button"; b.setAttribute("aria-label", `Agrandir : ${alt}`); i.src = `classe/${f}.webp`; i.width = l; i.height = h; i.alt = alt; i.loading = "lazy"; b.append(i); b.addEventListener("click", () => ouvrir(i.src, alt)); z.append(b, el("figcaption", "", t)); return z; };
  let montre = "";
  /** Toutes les pages d'un livre illustré, en petit : on en touche une, elle s'ouvre. */
  const toutes = () => {
    const l = droite.clientWidth || gauche.clientWidth, n = Math.max(3, Math.floor((l + 10) / 112)), w = (l - 10 * (n - 1)) / n, G = el("div", "grille-c"), ici = L.i; G.style.gridTemplateColumns = `repeat(${n},minmax(0,1fr))`;
    for (L.i = -1; L.i < L.total; L.i++) { const k = L.i, b = el("button"); b.type = "button"; b.setAttribute("aria-label", k < 0 ? "La couverture" : `Page ${k + 1} : ${L.PI[k].moment}`); const f = L.dessiner(w, 1e4); f.setAttribute("aria-hidden", "true"); f.inert = true; b.append(f); b.addEventListener("click", () => { L.i = k; peindre(); if (matchMedia("(max-width:899px)").matches) age.z.scrollIntoView({ block: "start" }); }); G.append(b); }
    L.i = ici; tout.append(el("h3", "", "Toutes les pages"), G);
  };
  const peindre = () => {
    genre.peindre(); age.peindre(); version.peindre(); langue.peindre(); qui.hidden = !L.illustre; const N = version.z.querySelectorAll("button span"), G = L.age === "adultes" ? ["Homme", "Femme"] : ["Garçon", "Fille"]; N.forEach((x, k) => { x.textContent = G[k]; }); lecture.setAttribute("aria-pressed", String(L.lecture[L.age])); const W = Math.min(gauche.clientWidth || 340, 420); place.textContent = ""; place.append(L.dessiner(W, 1e4)); ou.textContent = L.i < 0 ? "Couverture" : `${L.i + 1} / ${L.total}`; ou.setAttribute("aria-label", L.i < 0 ? "La couverture" : `Page ${L.i + 1} sur ${L.total}`); const V = L.versets(); refs.textContent = V ? `Phrases du Coran sur cette page\u00a0: ${V}.` : ""; refs.hidden = !V; suivante.disabled = L.i >= L.total - 1; avant.disabled = L.i < 0; remplir(); saut.value = L.i < 0 ? "garde" : L.chapitre;
    const [, , fois] = AGES.find((a) => a[0] === L.age)!; dit.textContent = L.illustre ? DIT[L.illustre] + (L.langue !== "fr" ? AILLEURS : "") : L.genre === "coran" ? `Les versets se suivent, comme dans le Moushaf, et chaque ligne va d'un bord à l'autre. La couleur change avec le verset. Les mots sont ${fois} plus grands que dans le Coran d'aujourd'hui.` : L.genre === "voyelles" ? `Chapitres 2 à 5 : les allongements, le soukoun, le tanwin, la chadda. Sur un fond lilas, un verset entier ; sur un fond blanc, des mots, ou une phrase écrite pour la lecture.` : L.genre === "lecture" ? `Chapitres 6 et 7 : les règles de récitation, puis l'écriture du Mushaf. Une bande, c'est un verset entier ; des mots séparés ont chacun la leur ; une syllabe est dans une case ; une phrase écrite pour la lecture est sur un fond blanc.` : L.genre === "sourates" ? `Quatorze leçons et sept révisions, d'Al-Masad à Az-Zalzalah. La page d'une sourate est la même que dans le Juz 'Amma : l'élève retrouve chaque verset à sa place. Les endroits des deux dernières règles sont surlignés. Aux révisions, on lit un verset, puis on récite la suite.` : `Chapitre 1 : les lettres, puis la fatha, la kasra et la damma. Les mêmes lignes pour tous les âges, avec le même numéro : « ligne 3 » est la même pour toute la classe.`;
    const cle = `${L.genre}-${L.age}`, montree = L.illustre ? `${cle}-${L.femme}-${L.lecture[L.age]}-${L.langue}` : cle; if (montree !== montre) {
      montre = montree; photos.textContent = ""; tout.textContent = ""; tout.hidden = !L.illustre;
      // Pas de photo du livre des voyelles : il est fermé dans l'application, tant que ses mots ne sont pas relus. Ni des sourates courtes, pas encore dans l'application. Ni de l'anglais.
      const f = L.illustre ?? cle; if (L.illustre) toutes(); if (!["voyelles", "sourates"].includes(L.genre) && L.langue === "fr") photos.append(photo(`${f}-tel`, 390, 844, "Le téléphone de l'élève"), ...(L.genre === "coran" ? [photo("aujourdhui-tel", 390, 844, "La page du Mushaf entier, pour comparer")] : []), photo(`${f}-prof`, 1280, 800, "L'ordinateur de l'enseignant"));
    }
    tout.querySelectorAll("button").forEach((b, k) => (k - 1 === L.i ? b.setAttribute("aria-current", "page") : b.removeAttribute("aria-current")));
    retenir("classe", { genre: L.genre, age: L.age, i: L.i, femme: L.femme, langue: L.langue });
  };
  peindre(); let l0 = gauche.clientWidth; new ResizeObserver(() => { if (Math.abs(gauche.clientWidth - l0) > 2) { l0 = gauche.clientWidth; montre = ""; peindre(); } }).observe(gauche); return L;
};
