/**
 * Une page illustrée : un geste, un dessin, une parole (directeur, 22 et 23/12/2026 : la prière, les ablutions et les invocations, « tout ça doit être illustré » ;
 * « des pages normales, avec des caractères adaptés aux différents âges »). Ni personnage qui parle, ni son, ni jeu.
 *
 * La page est un dessin de 1000 sur 1700, mis à l'échelle de l'écran : elle est la même sur un téléphone et sur un ordinateur, et elle peut entrer telle quelle dans
 * la salle, comme une image. Les textes et la fin des lignes viennent de `outils/supports-classe/illustres.py` ; aucune parole n'est écrite ici.
 */
import { el } from "./base";
import { appuis, assise, Pose, posture, Qui, unite, VUE_APPUIS, VUE_ASSISE, VUE_UNITE, VUES } from "../supports/classe/figures";
import { geste, Geste, GESTES, Image } from "../supports/classe/gestes";
import { Moment, moment, MOMENTS } from "../supports/classe/moments";

export type Livre3 = "ablutions" | "priere" | "invocations";
type Parole = { ar: string; lit: string; fr: string; lignes: Record<string, [number, string[]]> };
type Page = { moment: string; dessin: string; geste: string; parole?: string; fois?: number; passage?: string; note?: string; confirmer?: boolean };
export type Illustres = { paroles: Record<string, Parole>; livres: Record<Livre3, { titre: string; pages: Page[] }>; unites: [string, string, number][] };
export const HAUT = 1700;

const FOIS = ["", "une fois", "", "trois fois"];
const goutte = '<svg viewBox="-13 -20 26 38" aria-hidden="true"><path d="M0 -17 C 10 -5, 11 2, 11 4 A 11 11 0 1 1 -11 4 C -11 2, -10 -5, 0 -17 Z" fill="#86D0FF" stroke="#2F86C5" stroke-width="2.4"/></svg>', rond = '<svg viewBox="-12 -12 24 24" aria-hidden="true"><circle r="9" fill="#6538E4"/></svg>';

/** Le dessin d'une page, dans sa version (homme ou garçon, femme ou fille). */
export const dessin = (n: string, q: Qui): Image => {
  if (n === "appuis") return { svg: appuis(q), vue: VUE_APPUIS };
  if (n === "assise") return { svg: assise(q), vue: VUE_ASSISE };
  if (n === "unite") return { svg: unite(q), vue: VUE_UNITE };
  if (n in VUES) return { svg: posture(n as Pose, q), vue: VUES[n as Pose] };
  return (GESTES as readonly string[]).includes(n) ? geste(n as Geste, q) : moment(n as Moment, q);
};
export const connu = (n: string) => ["appuis", "assise", "unite", "ordre", "unites", ...Object.keys(VUES), ...GESTES, ...MOMENTS].includes(n);

const svg = (g: Image) => `<svg viewBox="${g.vue.join(" ")}" preserveAspectRatio="xMidYMax meet" overflow="visible" aria-hidden="true">${g.svg}</svg>`;
/** Un dessin seul : pour la page de garde. */
export const imageDe = (n: string, q: Qui) => svg(dessin(n, q));
/** Un texte. La formule ﷺ est un seul signe : elle vient de la police arabe de l'application, que la police du français n'a pas. */
const texte = (c: string, t: string, langue = "") => { const p = el("p", c); t.split("\uFDFA").forEach((x, i) => { if (i) { const s = el("span", "salla", "\uFDFA"); s.lang = "ar"; p.append(s); } p.append(x); }); if (langue) { p.lang = langue; p.dir = langue === "ar" ? "rtl" : "ltr"; } return p; };

/** Les neuf gestes des ablutions, dans l'ordre : le dessin de chaque page, en petit. */
const ordre = (I: Illustres, q: Qui) => {
  const z = el("div", "ordre-i"), NOMS: Record<string, string> = { mains: "Mains", "bouche-nez": "Bouche et nez", visage: "Visage", "bras-droit": "Bras droit", "bras-gauche": "Bras gauche", tete: "Tête", oreilles: "Oreilles", "pied-droit": "Pied droit", "pied-gauche": "Pied gauche" };
  I.livres.ablutions.pages.filter((p) => p.dessin in NOMS).forEach((p, i) => { const c = el("div", "pas-i"), a = el("div", "arche-i"); a.innerHTML = svg(dessin(p.dessin, q)); const n = el("p", "", `${i + 1}. ${NOMS[p.dessin]}`), f = el("p", "fois-i"); f.innerHTML = goutte.repeat(p.fois ?? 0); c.append(a, n, f); z.append(c); });
  return z;
};
/** Les cinq prières : un rond par unité. */
const unites = (I: Illustres) => { const z = el("div", "unites-i"); I.unites.forEach(([nom, nomAr, n]) => { const l = el("div", ""), t = el("p", ""); t.append(el("b", "", nom), el("span", "", nomAr)); const u = el("div", "rangee-i"); u.innerHTML = "<i></i>".repeat(n); l.append(t, u, el("strong", "", String(n))); z.append(l); }); return z; };

/** La lecture en lettres latines : un mot ne se coupe pas à son trait d'union. */
const lue = (t: string) => { const p = texte("lit-i", "", "ar-Latn"); t.split(" ").forEach((m, i) => { if (i) p.append(" "); p.append(el("span", "", m)); }); return p; };

/** La page entière, large de `W` points. `lecture` : la parole en lettres latines et son sens, sous l'arabe. */
export const pageIllustree = (I: Illustres, livre: Livre3, i: number, age: string, q: Qui, lecture: boolean, W: number, cadre: { bord: () => HTMLElement; titre: (t: string) => HTMLElement; numero: HTMLElement }): HTMLElement => {
  const { titre, pages } = I.livres[livre], P = pages[i], z = el("article", `feuille-i ${age} ${livre}`), eau = livre === "ablutions"; z.style.setProperty("--x", `${W / 1000}px`); z.lang = "fr"; z.dir = "ltr";
  const haut = el("div", "reperes-i"); haut.append(el("span", "", P.moment), el("span", "", titre)); z.append(cadre.bord(), haut); if (i === 0) z.append(cadre.titre(titre));
  if (P.passage) { const p = el("p", "passage-i"), b = el("b", "", I.paroles.takbir.ar); b.lang = "ar"; b.dir = "rtl"; p.append(el("span", "", P.passage), b); z.append(p); }
  if (P.dessin === "ordre") z.append(ordre(I, q)); else if (P.dessin === "unites") z.append(unites(I)); else { const a = el("div", "arche-i"); a.innerHTML = svg(dessin(P.dessin, q)); z.append(a); }
  z.append(texte(`geste-i${P.parole ? "" : " seul"}`, P.geste));
  if (P.parole) { const R = I.paroles[P.parole], [taille, X] = R.lignes[age], d = el("div", "parole-i"); d.lang = "ar"; d.dir = "rtl"; d.style.setProperty("--t", String(taille)); X.forEach((l) => d.append(el("div", "", l))); z.append(d); if (P.fois) z.append(fois(P.fois, eau)); if (lecture) z.append(lue(R.lit), texte("sens-i", R.fr)); if (P.note) z.append(texte("note-i", P.note)); }
  else if (P.fois) z.append(fois(P.fois, eau));
  const pied = el("div", "pied-i"); pied.append(cadre.numero); z.append(pied, cadre.bord()); return z;
};
const fois = (n: number, eau: boolean) => { const f = el("p", "fois-i"); f.innerHTML = (eau ? goutte : rond).repeat(n); f.append(el("span", "", FOIS[n])); return f; };
