/**
 * Les pages pour la classe (directeur, 23/12/2026 : « d'abord les supports eux-mêmes […] des pages normales, mais avec des caractères adaptés aux
 * différents âges »). On les ouvre, on les tourne. Ni jeu, ni personnage, ni son.
 *
 * La page est dessinée avec les cotes du lecteur de l'application (`page_madina_15.dart`) : un dessin, mis à l'échelle de la place. Toute la classe a donc
 * la même page et les mêmes lignes, sur un téléphone comme sur un ordinateur. Où finissent les lignes et les pages : `outils/supports-classe/`.
 */
import { el } from "./base";
import { icone } from "./icones";
import { GARDES, pageDeGarde } from "./garde";
import { HAUT, Illustres, imageDe, Langue, Livre3, livreEn, pageIllustree } from "./illustre";
import { retenir, retenu } from "./memoire";
import { ajouterPoints, Boite, ecrit, lettreRonde } from "./scene";

export type Age = "enfants" | "adolescents" | "adultes";
/** Une page : la sourate, puis chaque ligne : verset, premier mot, dernier mot exclu, et ainsi de suite si la ligne porte plusieurs versets. */
type Page = [number, number[][]];
type Taille = { large: number; n: number; debuts: Record<string, number>; P: Page[] };
/**
 * Un livre de lecture (les lettres, les voyelles, puis « Lire dans le Coran ») : les séances du programme, dans l'ordre. `L3` : leçon 3 ; `R2` : révision 2. `regle` : le nom arabe de la règle, le
 * jour où elle le reçoit. `colonnes` : les lignes rangées en colonnes, sous leur `entete`. Dans une ligne, « =mot » est un mot du Mushaf : il garde son écriture et ses points ; « ۝5 », le signe de fin
 * de verset. `phrases` : les lignes qui sont un verset entier, ou une phrase entière du Coran, d'un signe d'arrêt à l'autre (`versets.py`), et leur verset. Tout le reste, ce sont des mots. `passages` : les
 * lignes où commence un passage, des versets qui se suivent ; il ouvre sa page, et la page dit sa sourate en haut, comme le Coran aux grands mots.
 * `N8`, `N9` : une règle que l'étape 4 nomme, à la fin du livre (pilote, 23/12/2026). `court` : son nom, pour dire l'endroit ; `groupes` : la ligne où chaque cas commence, et son petit titre.
 */
type Unite = { s: number; code: string; titre?: string; court?: string; groupes?: [number, string][]; regle?: string; lettres?: string; colonnes?: [number, number]; entete?: string[]; passages?: number[]; lignes: string[]; phrases?: Record<string, string> };
/** Ses pages : séance, première ligne, dernière ligne. Les lignes sont les mêmes pour tous les âges, avec le même numéro. `rangees` : où un long verset va à la ligne (« séance:ligne » : le rang des mots qui ouvrent une rangée). `surligne` : où une règle s'entend, [la rangée ou le mot, de, à]. */
type Lecture = { unites: Unite[]; pages: Record<Age, { n: number; debuts: Record<string, number>; P: [number, number, number][]; rangees?: Record<string, number[]>; surligne?: Record<string, [number, number, number][]> }> };
export type Classe = { tailles: Record<Age, Taille>; lettres: Lecture; voyelles: Lecture; lecture: Lecture; /** Le nom des sourates des phrases. */ sourates: Record<string, string>; formes: { points: Parameters<typeof ajouterPoints>[0]; descend: Parameters<typeof ajouterPoints>[1]; boites: Record<string, Boite> }; illustres: Illustres };
type Sourate = { s: number; nom: string; /** Le nom tel que le mushaf l'imprime. */ titre: string; basmala: string; v: string[] };

export const AGES: [Age, string, string][] = [["enfants", "6 à 13 ans", "trois fois"], ["adolescents", "14 à 17 ans", "plus de deux fois"], ["adultes", "Adultes", "presque deux fois"]];
export const TRACE = "M228.502 0C354.698 0 457 102.213 457 228.299V698.096C408.62 720.609 356.414 736.289 301.62 743.89V237.916L38.32 192.029L220.509 296.623V642.457L0 704.176V228.299C0 212.619 -.114 187.909 5.705 173.305C32.073 75.739 122.912 0 228.502 0Z";
const ornement = (classe = "") => `<svg class="orne ${classe}" viewBox="-30 -30 517 804" aria-hidden="true"><path d="${TRACE}"/></svg>`;
const enArabe = (n: number) => String(n).replace(/\d/g, (c) => "٠١٢٣٤٥٦٧٨٩"[Number(c)]);

const nomUnite = (u: Unite) => u.court ?? `${u.code[0] === "L" ? "Leçon" : "Révision"} ${u.code.slice(1)}`;

/** Le blanc entre deux mots à lire un par un, en cadratins : le double d'un blanc ordinaire. Le signe de fin de verset, et le blanc devant lui : les cotes du lecteur de l'application. */
const ECART = 0.5, ROSACE = 0.9, BLANC = 0.22;
/** `rangs` : combien de rangées prennent les lignes ; un long verset en prend plusieurs. */
type Feuille = { titre: string | null; sous?: HTMLElement; legendes?: string[][]; lignes: HTMLElement[]; rangs: number; reperes: [string, string]; numero: number; arabe: boolean };
/** Le titre d'une leçon, sous son numéro, sur une ligne : plus il est long, plus il est petit. */
const sousTitre = (u: Unite) => { if (!u.titre) return undefined; const s = el("span", "sous-c", u.titre); s.dir = "ltr"; s.style.setProperty("--s", Math.min(0.29, 8.4 / u.titre.length).toFixed(3)); return s; };

/** Les parties du livre « Apprendre à lire », dans l'ordre du programme. */
export const PARTIES = ["lettres", "voyelles", "lecture"] as const;

export class Livre {
  constructor(private C: Classe, private coran: Sourate[]) { ajouterPoints(C.formes.points, C.formes.descend); }
  genre: "coran" | "lettres" | "voyelles" | "lecture" | Livre3 = "coran"; age: Age = "enfants"; /** La page ouverte, en comptant depuis zéro ; -1 : la page de garde. */ i = 0;
  /** Les pages illustrées : la version (homme ou garçon, femme ou fille), et la parole en lettres latines avec son sens. Celle-ci est cachée aux enfants et aux adolescents, qui apprennent à lire l'arabe, tant qu'on ne la demande pas. */
  langue: Langue = "fr"; femme = false; lecture: Record<Age, boolean> = { enfants: false, adolescents: false, adultes: true };
  get illustre(): Livre3 | null { return this.genre in this.C.illustres.livres ? (this.genre as Livre3) : null; }
  /** Le livre de lecture ouvert. */
  get lecteur() { return this.genre === "voyelles" ? this.C.voyelles : this.genre === "lecture" ? this.C.lecture : this.C.lettres; }
  get PI() { return livreEn(this.C.illustres, this.genre as Livre3, this.langue).pages; }
  /** Les moments d'un livre illustré, et la page où chacun commence. */
  get moments() { return this.PI.map((p, i) => [i, p.moment] as [number, string]).filter(([i, m]) => !i || this.PI[i - 1].moment !== m); }
  get T() { return this.C.tailles[this.age]; }
  get PL() { return this.lecteur.pages[this.age]; }
  get unites() { return this.lecteur.unites; }
  get total() { return this.illustre ? this.PI.length : this.genre === "coran" ? this.T.P.length : this.PL.P.length; }
  /** Le numéro écrit au bas de la première page. « Apprendre à lire » est un seul livre (pilote, 23/12/2026) : ses parties se suivent, et ses pages se comptent du début à la fin. */
  get premier() { let n = 1; for (const p of PARTIES) { if (p === this.genre) return n; n += this.C[p].pages[this.age].P.length; } return 1; }
  /** Où commence un chapitre : une sourate, une séance d'un livre de lecture, un moment de la prière. */
  debut(c: string) { return c === "garde" ? -1 : this.illustre ? Number(c) : (this.genre === "coran" ? this.T.debuts[c] : this.PL.debuts[c]) - 1; }
  get chapitre() { const i = Math.max(0, this.i); return String(this.illustre ? this.moments.filter(([k]) => k <= i).at(-1)![0] : this.genre === "coran" ? this.T.P[i][0] : this.PL.P[i][0]); }
  /** Où l'on est, en verset : en changeant de taille, on garde l'endroit, pas le numéro de la page. */
  ou(): [number, number] { const [s, L] = this.T.P[Math.min(this.i, this.T.P.length - 1)]; return [s, L[0][0]]; }
  versVerset(s: number, v: number) { const k = this.T.P.findIndex((p) => p[0] === s && p[1].some((l) => l.some((x, j) => j % 3 === 0 && x === v))); this.i = Math.max(0, k); }
  changer(age: Age) {
    if (this.illustre || this.i < 0) { this.age = age; return; }
    if (this.genre === "coran") { const lieu = this.ou(); this.age = age; this.versVerset(...lieu); return; }
    const [u, a] = this.PL.P[Math.min(this.i, this.total - 1)]; this.age = age; this.i = Math.max(0, this.PL.P.findIndex(([x, , b]) => x === u && b >= a));
  }

  /** Les phrases de la page, pour les retrouver dans le Coran : « Ash-Shams 2 à 4, Maryam 57 ». */
  versets(): string {
    if (this.illustre || this.genre === "coran" || this.i < 0) return ""; const [q, a, b] = this.PL.P[this.i], P = this.unites[q - 1].phrases ?? {}, G: [string, number, number][] = [];
    for (let i = a; i <= b; i++) if (P[i]) { const [s, v] = P[i].split(":"), n = Number(v), d = G.at(-1); if (d && d[0] === s && d[2] === n - 1) d[2] = n; else G.push([s, n, n]); }
    return G.map(([s, v, w]) => `${this.C.sourates[s]} ${v}${w > v ? (w > v + 1 ? ` à ${w}` : ` et ${w}`) : ""}`).join(", ");
  }

  feuille(): Feuille {
    if (this.genre !== "coran") {
      const [q, a, b] = this.PL.P[this.i], u = this.unites[q - 1], nom = nomUnite(u), livre = u.passages ? this.versets() : GARDES[this.genre].titre, legendes = [u.regle && a === 1 ? [u.regle] : [], u.colonnes && a <= u.colonnes[1] ? u.entete ?? ["au début", "au milieu", "à la fin"] : []].filter((x) => x.length), rangs = u.lignes.slice(a - 1, b).reduce((n, _, k) => n + 1 + (this.PL.rangees?.[`${q}:${a + k}`]?.length ?? 0), 0);
      // Une page de règle : un petit titre au-dessus de chaque cas ; il revient en haut de la page, si le cas continue.
      const titres = (n: number) => { const g = u.groupes?.filter(([d]) => d <= n).at(-1); return g && (g[0] === n || n === a) ? [el("div", "legende-c groupe-c", g[1])] : []; };
      if (this.genre !== "lettres") return { titre: a === 1 ? (u.court ? "Règle" : nom) : null, sous: sousTitre(u), legendes, rangs, reperes: [`${nom} · ${a === b ? `ligne ${a}` : `lignes ${a} à ${b}`}`, livre], numero: this.premier + this.i, arabe: false, lignes: u.lignes.slice(a - 1, b).flatMap((l, k) => [...titres(a + k), this.ligne(l, a + k, u)]) };
      const lignes = u.lignes.slice(a - 1, b).map((l, k) => { const X = l.split(" "), d = el("div", `ligne-c lettres${X.some((x) => x.replace(/\u200d/g, "").length > 1) ? " mots" : ""}`); d.append(el("span", "rang-c", String(a + k))); X.forEach((x) => { const c = el("span", "case-c"); c.append(lettreRonde(x)); d.append(c); }); return d; });
      return { titre: a === 1 ? nom : null, sous: sousTitre(u), legendes, rangs, reperes: [`${nom} · ${a === b ? `ligne ${a}` : `lignes ${a} à ${b}`}`, livre], numero: this.premier + this.i, arabe: false, lignes };
    }
    const [s, L] = this.T.P[this.i], S = this.coran.find((x) => x.s === s)!, debut = this.T.debuts[s] === this.i + 1, lignes: HTMLElement[] = [], v1 = L[0][0], v2 = L[L.length - 1].at(-3)!, versets = v1 === v2 ? enArabe(v1) : `${enArabe(v1)} - ${enArabe(v2)}`; // en haut : la sourate et ses versets, pour s'y retrouver sans numéro de page
    if (debut && S.basmala) { const b = el("div", "ligne-c basmala"); b.append(el("span", "", S.basmala)); lignes.push(b); }
    for (const l of L) {
      const d = el("div", "ligne-c"); for (let k = 0; k < l.length; k += 3) { const [v, de, a] = [l[k], l[k + 1], l[k + 2]], M = S.v[v - 1].split(" "); M.slice(de, a).forEach((m) => d.append(el("span", "", m))); if (a === M.length) d.append(el("span", "rosace-c", enArabe(v))); }
      lignes.push(d);
    }
    return { titre: debut ? `سُورَةُ ${S.titre}` : null, rangs: lignes.length, reperes: [`سُورَةُ ${S.titre} ${versets}`, s === 1 ? "الجزء ١" : "الجزء ٣٠"], numero: this.premier + this.i, arabe: true, lignes };
  }

  /**
   * Une ligne du livre des voyelles, ou de « Lire dans le Coran », toujours sur la même ligne d'écriture. Des lettres seules avec leur voyelle, plus grandes ; des syllabes et des mots, bien écartés, à lire
   * un par un ; ou une phrase entière du Coran, d'un trait, sur un fond à elle (pilote, 23/12/2026 : un groupe de mots se présente « comme des mots, et non comme une phrase »).
   */
  private ligne(l: string, rang: number, u: Unite) {
    const X = l.split(" "), verset = u.phrases?.[rang], fonds = (i: number) => (this.PL.surligne?.[`${u.s}:${rang}`] ?? []).filter(([r]) => r === i).map(([, a, b]): [number, number] => [a, b]), d = el("div", "ligne-c lettres"); d.append(el("span", "rang-c", String(rang)));
    if (verset) {
      // Une longue phrase va à la ligne, sous le même numéro et sur le même fond. Dès que le signe de fin de verset s'apprend (étape 3, leçon 4), il la ferme. Dans l'étape 3, les mots ont la taille du Coran aux grands mots.
      const suite = this.genre === "lecture", fin = suite && u.s >= 5 ? Number(verset.split(":")[1]) : 0, c = this.PL.rangees?.[`${u.s}:${rang}`] ?? [], R = [0, ...c].map((a, i) => `=${X.slice(a, c[i] ?? X.length).map((x) => x.slice(1)).join(" ")}`), B = R.map((x) => this.C.formes.boites[x]);
      const large = Math.max(...B.map(([g, , f], i) => f - g + (fin && i === R.length - 1 ? ROSACE + BLANC : 0))), k = Math.min(suite ? 1 : 1.2, (this.T.large - Math.max(0.35, this.T.large / 19) - 0.36) / large), z = el("span", "case-c");
      R.forEach((x, i) => { const r = el("span", "rangee-c"); r.append(ecrit(x, B[i], 112, 56, fonds(i))); if (fin && i === R.length - 1) { const o = el("span", "rosace-c"); o.append(fin > 99 ? el("b", "", enArabe(fin)) : enArabe(fin)); r.append(o); } z.append(r); });
      d.classList.add("phrase-c"); d.style.setProperty("--k", k.toFixed(3)); d.style.setProperty("--n", String(R.length)); d.append(z); return d;
    }
    const B = X.map((x): Boite => (x[0] === "۝" ? [-ROSACE / 2, -0.73, ROSACE / 2, 0.17] : this.C.formes.boites[x])), L = B.map(([g, , f]) => f - g), n = X.length, encre = L.reduce((a, b) => a + b, 0), place = this.T.large - 0.7;
    const seules = n < 4 && X.every((x) => /^[^=۝]/.test(x) && [...x].filter((c) => /\p{L}/u.test(c)).length === 1), k = seules ? 1.4 : Math.min(1.2, (place - ECART * (n - 1)) / encre);
    // Des colonnes égales, tant que chaque mot tient dans la sienne ; sinon le blanc se partage, avec au moins `ECART` entre deux mots.
    const serre = Math.max(...L) * k > place / n - ECART; if (serre) d.classList.add("serre-c"); d.style.setProperty("--k", k.toFixed(3)); if (serre) d.style.setProperty("--g", Math.max(ECART, (place - encre * k) / n).toFixed(3));
    X.forEach((x, i) => { const c = el("span", "case-c"); c.append(x[0] === "۝" ? el("span", "rosace-c", x.slice(1)) : seules ? ecrit(x, B[i], 96, 46) : ecrit(x, B[i], 112, 56, fonds(i))); d.append(c); }); return d;
  }

  /** La page, dans une place de `W` sur `H` : le plus grand caractère pour lequel la largeur et la hauteur tiennent. Quelques pages portent une à trois lignes de plus : un verset qu'on ne coupe pas. */
  dessiner(W: number, H: number): HTMLElement {
    if (this.i < 0) return this.garde(Math.min(W, (H * 1000) / HAUT));
    const bord = () => { const b = el("div", "bord-c"); b.innerHTML = `<i></i>${ornement("creux")}${ornement()}${ornement("creux")}<i></i>`; return b; }, titre = (t: string, sous?: HTMLElement) => { const l = el("div", "ligne-c titre-c"), c = el("div", "cartouche"); c.innerHTML = `${ornement()}<b></b>${ornement()}`; const b = c.querySelector("b")!; b.append(el("span", "", t)); if (sous) b.append(sous); l.append(c); return l; };
    if (this.illustre) return pageIllustree(this.C.illustres, this.illustre, this.langue, this.i, this.age, { femme: this.femme, enfant: this.age !== "adultes" }, this.lecture[this.age], Math.min(W, (H * 1000) / HAUT), { bord, titre, numero: el("span", "rosace-c", enArabe(this.i + 1)) });
    const { large } = this.T, F = this.feuille(), n = Math.max(this.genre === "coran" ? this.T.n : this.PL.n, F.rangs + (F.titre ? 1 : 0)), page = large + 0.6, bande = H * 0.02, em = Math.min(W / page, (H - 2 * bande) / ((2.6 * page) / 21 + n * ({ voyelles: 2.1, lecture: 2 }[this.genre as string] ?? 1.95))), rep = (em * page) / 21, z = el("article", `feuille-c ${this.genre === "coran" ? "coran" : "lecture-c"} ${this.age}`);
    z.style.cssText = `width:${W}px;height:${H}px;--e:${em.toFixed(2)}px;--r:${rep.toFixed(2)}px;--b:${bande.toFixed(1)}px;--l:${(em * large).toFixed(1)}px`; z.lang = F.arabe ? "ar" : "fr"; z.dir = "rtl";
    const reperes = el("div", "reperes-c"), corps = el("div", "corps-c"), pied = el("div", "pied-c");
    reperes.append(el("span", "", F.reperes[0]), el("span", "", F.reperes[1])); pied.append(el("span", "rosace-c", enArabe(F.numero)));
    if (F.titre) corps.append(titre(F.titre, F.sous));
    for (const T of F.legendes ?? []) { const arabe = /[\u0621-\u06ff]/.test(T[0]), l = el("div", `legende-c${arabe ? " regle-c" : ""}`); if (arabe) { l.lang = "ar"; l.dir = "rtl"; } T.forEach((t) => l.append(el("span", "", t))); corps.append(l); }
    F.lignes.forEach((l) => corps.append(l));
    if (this.genre === "lecture") {
      // Un long verset reste serré sur son fond ; le blanc qui reste sur la page se partage entre les lignes, sans trop les éloigner.
      const nature = F.lignes.reduce((h, l) => h + (l.classList.contains("groupe-c") ? 0.5 : l.classList.contains("phrase-c") ? 1.82 * Number(l.style.getPropertyValue("--n")) + 0.18 : 2), 0) + (F.titre ? 1.7 : 0) + 0.5 * (F.legendes?.length ?? 0), libre = (H - 2 * bande - 2.7 * rep) / em - nature;
      corps.classList.add("libre-c"); corps.style.setProperty("--v", Math.max(0, Math.min(0.75, libre / (F.lignes.filter((l) => l.classList.contains("ligne-c")).length + (F.titre ? 1 : 0) + 1))).toFixed(3));
    } else for (let k = F.rangs + (F.titre ? 1 : 0); k < n; k++) corps.append(el("div", "ligne-c"));
    z.append(bord(), reperes, corps, pied, bord()); return z;
  }

  /** La page de garde : dans l'arche, le nom des deux parties du Coran, quatre lettres, quatre syllabes, le premier mot révélé (« lis »), ou un dessin du livre. */
  private garde(W: number) {
    const d = el("div", `image-g g-${this.genre}`), qui = { femme: this.femme, enfant: this.age !== "adultes" };
    if (this.genre === "coran") { d.lang = "ar"; d.dir = "rtl"; d.append(el("p", "", this.coran.find((s) => s.s === 1)!.titre), el("p", "", "جُزْءُ عَمَّ")); }
    else if (this.genre === "lettres") ["ا", "ب", "ت", "ث"].forEach((l) => d.append(lettreRonde(l)));
    else if (this.genre === "voyelles") ["بَ", "بِ", "بُ", "بًا"].forEach((x) => d.append(ecrit(x, this.C.formes.boites[x], 82, 44)));
    else if (this.genre === "lecture") { d.lang = "ar"; d.dir = "rtl"; d.append(el("p", "", this.coran.find((s) => s.s === 96)!.v[0].split(" ")[0])); }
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

const LIVRES: [string, string][] = [["coran", "Le Coran"], ["lettres", "Les lettres"], ["voyelles", "Les voyelles"], ["lecture", "Lire dans le Coran"], ["ablutions", "Les ablutions"], ["priere", "La prière"], ["invocations", "Les invocations"]];
/** Ce qu'on ajoute quand les phrases sont en anglais. */
const EN_ANGLAIS = " Les phrases sont écrites en anglais, pas traduites du français. La parole et sa lecture ne changent pas.";
const DIT: Record<Livre3, string> = {
  ablutions: "Un geste par page, dans l'ordre. En bleu, là où l'eau doit passer. Une fille garde son voile : quand il faut le baisser, ses cheveux ne sont pas dessinés.",
  priere: "Un geste, un dessin, une parole. Les gestes suivent le livret du cheikh Ibn Baz sur la prière. Les pages sont les mêmes pour tous les âges ; la taille des mots change.",
  invocations: "Une parole par page, avec un petit dessin qui dit quand. Dix-neuf paroles courtes, chacune avec sa source.",
};
export const poserClasse = (el_: HTMLElement, C: Classe, coran: Sourate[]) => {
  const M = retenu<{ genre?: string; age?: Age; i?: number; femme?: boolean; langue?: Langue }>("classe", {}), L = new Livre(C, coran); if (LIVRES.some(([g]) => g === M.genre)) L.genre = M.genre as Livre["genre"]; L.femme = !!M.femme; if (M.langue === "en") L.langue = "en"; if (M.age && M.age in C.tailles) L.age = M.age; L.i = Math.max(-1, Math.min(L.total - 1, M.i ?? -1));
  const choix = (nom: string, X: [string, string][], pris: () => string, a: (v: string) => void) => { const z = el("div", "tons"); z.setAttribute("role", "group"); z.setAttribute("aria-label", nom); const B = X.map(([v, t]) => { const b = bouton("", null, t, () => { a(v); peindre(); }); z.append(b); return [v, b] as const; }); return { z, peindre: () => B.forEach(([v, b]) => b.setAttribute("aria-pressed", String(v === pris()))) }; };
  const genre = choix("Le livre", LIVRES, () => L.genre, (v) => { if (v === L.genre) return; L.genre = v as Livre["genre"]; L.i = -1; });
  const qui = el("div", "qui-c"), version = choix("Le dessin", [["", "Garçon"], ["f", "Fille"]], () => (L.femme ? "f" : ""), (v) => { L.femme = v === "f"; }), lire = el("div", "tons"), lecture = bouton("", null, "Lecture et sens", () => { L.lecture[L.age] = !L.lecture[L.age]; peindre(); }); lire.append(lecture); const langue = choix("La langue des phrases", [["fr", "Français"], ["en", "English"]], () => L.langue, (v) => { L.langue = v as Langue; }); langue.z.querySelector("button:last-child")!.setAttribute("lang", "en"); qui.append(version.z, lire, langue.z); genre.z.classList.add("livres-c");
  const age = choix("L'âge", AGES.map(([a, t]) => [a, t]), () => L.age, (v) => L.changer(v as Age));
  const place = el("div", "place-c"), dit = el("p", "dit-c"), ou = el("span", "ou-c"), nav = el("div", "nav-p"), refs = el("p", "refs-c"), saut = el("select", "saut-c"), photos = el("div", "photos-c"), tout = el("div", "tout-c"); dit.setAttribute("aria-live", "polite"); let sauts = "";
  /** Aller à une sourate, ou à une leçon. */
  const remplir = () => { const cle = `${L.genre} ${L.illustre ? L.langue : ""}`; if (sauts === cle) return; sauts = cle; saut.textContent = ""; const X: [number, string][] = L.illustre ? L.moments : L.genre === "coran" ? coran.map((s) => [s.s, `${s.s}. ${s.titre}`]) : L.unites.map((u) => [u.s, `${nomUnite(u)}, ${u.titre ? u.titre[0].toLowerCase() + u.titre.slice(1) : `\u2067${u.lettres}\u2069`}`]); ([["garde", "La couverture"], ...X] as [number | string, string][]).forEach(([v, t]) => { const o = el("option", "", t); o.value = String(v); saut.append(o); }); saut.setAttribute("aria-label", L.illustre ? "Aller à un moment" : L.genre === "coran" ? "Aller à une sourate" : "Aller à une leçon"); };
  saut.addEventListener("change", () => { L.i = L.debut(saut.value); peindre(); });
  const va = tourner(place, L, () => peindre()), suivante = bouton("b", "gauche", "Page suivante", () => va(1)), avant = bouton("b", "droite", "Page d'avant", () => va(-1), false); nav.append(suivante, ou, avant);
  const plein = bouton("b fort", null, "En grand, comme dans la classe", () => ouvrir()), gauche = el("div", "livre-c"), droite = el("div", "salle-c"); gauche.append(genre.z, age.z, qui, place, nav, refs, saut, plein); droite.append(dit, tout, photos); el_.append(gauche, droite);

  // ───────── En grand : la page prend tout l'écran, à la taille qu'elle a dans la salle ─────────
  const ouvrir = (image?: string, alt = "") => {
    const d = el("dialog", "grand-c"), z = el("div", "place-c"), fermer = bouton("croix-c", "croix", "Fermer", () => d.close()); fermer.setAttribute("aria-label", "Fermer"); const page = () => { z.textContent = ""; const h = innerHeight - 12, w = Math.min(innerWidth - 12, L.illustre ? 1e4 : h * 0.75); z.append(L.dessiner(w, L.illustre ? h : Math.min(h, w * 1.96))); };
    if (image) { const f = el("div", "defile-c"), i = el("img"); i.src = image; i.alt = alt; f.append(i); d.append(f, fermer); }
    else { const v = tourner(z, L, () => { page(); peindre(); }), A = bouton("cote-c a-gauche", "gauche", "Page suivante", () => v(1)), B = bouton("cote-c a-droite", "droite", "Page d'avant", () => v(-1)); d.append(A, z, B, fermer); d.addEventListener("keydown", (e) => { if (e.key === "ArrowLeft") v(1); else if (e.key === "ArrowRight") v(-1); }); }
    const taille = () => { if (!image) page(); }; document.body.append(d); d.showModal(); taille(); addEventListener("resize", taille); d.addEventListener("close", () => { removeEventListener("resize", taille); d.remove(); });
  };

  // ───────── Les photos de la vraie salle ─────────
  const photo = (f: string, l: number, h: number, t: string) => { const z = el("figure", l > h ? "ordi" : "tel"), b = el("button"), i = el("img"), alt = `${t}. ${L.genre === "coran" ? "Le Coran, sourate An-Naba'" : LIVRES.find(([g]) => g === L.genre)![1]}.`; b.type = "button"; b.setAttribute("aria-label", `Agrandir : ${alt}`); i.src = `classe/${f}.webp`; i.width = l; i.height = h; i.alt = alt; i.loading = "lazy"; b.append(i); b.addEventListener("click", () => ouvrir(i.src, alt)); z.append(b, el("figcaption", "", t)); return z; };
  let montre = "";
  /** Toutes les pages d'un livre illustré, en petit : on en touche une, elle s'ouvre. */
  const toutes = () => {
    const l = droite.clientWidth || gauche.clientWidth, n = Math.max(3, Math.floor((l + 10) / 112)), w = (l - 10 * (n - 1)) / n, G = el("div", "grille-c"), ici = L.i; G.style.gridTemplateColumns = `repeat(${n},minmax(0,1fr))`;
    for (L.i = -1; L.i < L.total; L.i++) { const k = L.i, b = el("button"); b.type = "button"; b.setAttribute("aria-label", k < 0 ? "La couverture" : `Page ${k + 1} : ${L.PI[k].moment}`); const f = L.dessiner(w, 1e4); f.setAttribute("aria-hidden", "true"); f.inert = true; b.append(f); b.addEventListener("click", () => { L.i = k; peindre(); if (matchMedia("(max-width:899px)").matches) age.z.scrollIntoView({ block: "start" }); }); G.append(b); }
    L.i = ici; tout.append(el("h3", "", "Toutes les pages"), G);
  };
  const peindre = () => {
    genre.peindre(); age.peindre(); version.peindre(); langue.peindre(); qui.hidden = !L.illustre; const N = version.z.querySelectorAll("button span"), G = L.age === "adultes" ? ["Homme", "Femme"] : ["Garçon", "Fille"]; N.forEach((x, k) => { x.textContent = G[k]; }); lecture.setAttribute("aria-pressed", String(L.lecture[L.age])); const W = Math.min(gauche.clientWidth || 340, 420); place.textContent = ""; place.append(L.dessiner(W, L.illustre ? 1e4 : Math.round(W * 1.72))); ou.textContent = L.i < 0 ? "Couverture" : `${L.i + 1} / ${L.total}`; ou.setAttribute("aria-label", L.i < 0 ? "La couverture" : `Page ${L.i + 1} sur ${L.total}`); const V = L.versets(); refs.textContent = V ? `Phrases du Coran sur cette page\u00a0: ${V}.` : ""; refs.hidden = !V; suivante.disabled = L.i >= L.total - 1; avant.disabled = L.i < 0; remplir(); saut.value = L.i < 0 ? "garde" : L.chapitre;
    const [, , fois] = AGES.find((a) => a[0] === L.age)!; dit.textContent = L.illustre ? DIT[L.illustre] + (L.langue === "en" ? EN_ANGLAIS : "") : L.genre === "coran" ? `${["", "", "", "", "Quatre", "", "Six", "", "Huit"][L.T.n]} lignes par page, au lieu de quinze. Les mots sont ${fois} plus grands que dans le Coran d'aujourd'hui.` : L.genre === "voyelles" ? `Vingt-huit leçons et quatorze révisions, de la première voyelle à la lettre doublée. Chaque mot est pris dans le Coran de l'application, sans changer un signe. Sur fond violet, une phrase entière du Coran ; sans fond, des mots à lire un par un.` : L.genre === "lecture" ? `Dix leçons et cinq révisions, puis l'élève passe au Coran aux grands mots. Presque tout est déjà un verset entier, sur fond violet, avec des mots aussi grands que dans ce Coran, ou presque. À la fin du livre, deux règles à ouvrir le jour d'Al-Kâfiroûn et le jour d'Al-Fîl : l'endroit où la règle s'entend est surligné.` : `Seize leçons et huit révisions, dans l'ordre du programme. Les mêmes lignes pour tous les âges, avec le même numéro : « ligne 3 » est la même pour toute la classe.`;
    const cle = `${L.genre}-${L.age}`, montree = L.illustre ? `${cle}-${L.femme}-${L.lecture[L.age]}-${L.langue}` : cle; if (montree !== montre) {
      montre = montree; photos.textContent = ""; tout.textContent = ""; tout.hidden = !L.illustre;
      if (L.illustre) { toutes(); if (L.langue === "fr") photos.append(photo(`${L.genre}-tel`, 390, 844, "Le téléphone de l'élève"), photo(`${L.genre}-tel-prof`, 390, 844, "Le téléphone de l'enseignant"), photo(`${L.genre}-prof`, 1280, 800, "L'ordinateur de l'enseignant")); }
      else photos.append(photo(`${cle}-tel`, 390, 844, "Le téléphone de l'élève"), L.genre === "coran" ? photo("aujourdhui-tel", 390, 844, "La page d'aujourd'hui, pour comparer") : photo(`${cle}-tel-prof`, 390, 844, "Le téléphone de l'enseignant"), photo(`${cle}-ordi`, 1280, 800, "L'ordinateur de l'élève"), photo(`${cle}-prof`, 1280, 800, "L'ordinateur de l'enseignant"));
    }
    tout.querySelectorAll("button").forEach((b, k) => (k - 1 === L.i ? b.setAttribute("aria-current", "page") : b.removeAttribute("aria-current")));
    retenir("classe", { genre: L.genre, age: L.age, i: L.i, femme: L.femme, langue: L.langue });
  };
  peindre(); let l0 = gauche.clientWidth; new ResizeObserver(() => { if (Math.abs(gauche.clientWidth - l0) > 2) { l0 = gauche.clientWidth; montre = ""; peindre(); } }).observe(gauche); return L;
};
