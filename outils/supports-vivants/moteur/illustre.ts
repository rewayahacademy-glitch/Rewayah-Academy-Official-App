/**
 * Une page illustrée : un geste, un dessin, une parole (directeur, 22 et 23/12/2026 : la prière, les ablutions et les invocations, « tout ça doit être illustré » ;
 * « des pages normales, avec des caractères adaptés aux différents âges »). Ni personnage qui parle, ni son, ni jeu.
 *
 * La page est un dessin de 1000 sur 1700, mis à l'échelle de l'écran : elle est la même sur un téléphone et sur un ordinateur, et elle peut entrer telle quelle dans
 * la salle, comme une image. Les textes et la fin des lignes viennent de `outils/supports-classe/illustres.py` ; aucune parole n'est écrite ici.
 */
import { el } from "./base";
import { APPEL, appel, appuis, assise, Pose, posture, Qui, unite, VUE_APPEL, VUE_APPUIS, VUE_ASSISE, VUE_UNITE, VUES } from "../supports/classe/figures";
import { geste, Geste, GESTES, Image } from "../supports/classe/gestes";
import { Moment, moment, MOMENTS } from "../supports/classe/moments";

export type Livre3 = "ablutions" | "priere" | "invocations";
type Parole = { ar: string; lit: string; fr: string; lignes: Record<string, [number, string[]]> };
type Page = { moment: string; dessin: string; geste: string; parole?: string; fois?: number; passage?: string; note?: string; /** La même parole, dite à une femme. */ noteAr?: string; noteLit?: string };
/** Les langues des phrases (pilote, 23/12/2026) : le français et l'anglais, écrit directement en anglais (`outils/supports-classe/anglais.py`). Les pages, les dessins, les paroles et leur lecture ne changent pas. */
export type Langue = "fr" | "en";
type Phrases = Pick<Page, "moment" | "geste" | "passage" | "note">;
export type Illustres = { paroles: Record<string, Parole>; livres: Record<Livre3, { titre: string; pages: Page[] }>; unites: [string, string, number][]; en: { paroles: Record<string, { sens: string }>; livres: Record<Livre3, { titre: string; pages: Phrases[] }>; unites: string[] } };
/** Un livre, dans une langue. */
export const livreEn = (I: Illustres, livre: Livre3, langue: Langue) => { const L = I.livres[livre], E = I.en.livres[livre]; return langue === "fr" ? L : { titre: E.titre, pages: L.pages.map((p, i): Page => ({ ...p, ...E.pages[i] })) }; };
export const HAUT = 1700;

const FOIS: Record<Langue, string[]> = { fr: ["", "une fois", "", "trois fois"], en: ["", "once", "", "three times"] };
/** Les neuf gestes des ablutions, en un mot ou deux. */
const NOMS: Record<Langue, Record<string, string>> = {
  fr: { mains: "Mains", "bouche-nez": "Bouche et nez", visage: "Visage", "bras-droit": "Bras droit", "bras-gauche": "Bras gauche", tete: "Tête", oreilles: "Oreilles", "pied-droit": "Pied droit", "pied-gauche": "Pied gauche" },
  en: { mains: "Hands", "bouche-nez": "Mouth and nose", visage: "Face", "bras-droit": "Right arm", "bras-gauche": "Left arm", tete: "Head", oreilles: "Ears", "pied-droit": "Right foot", "pied-gauche": "Left foot" },
};
const goutte = '<svg viewBox="-13 -20 26 38" aria-hidden="true"><path d="M0 -17 C 10 -5, 11 2, 11 4 A 11 11 0 1 1 -11 4 C -11 2, -10 -5, 0 -17 Z" fill="#86D0FF" stroke="#2F86C5" stroke-width="2.4"/></svg>', rond = '<svg viewBox="-12 -12 24 24" aria-hidden="true"><circle r="9" fill="#6538E4"/></svg>';

/** Le dessin d'une page, dans sa version (homme ou garçon, femme ou fille). */
export const dessin = (n: string, q: Qui, langue: Langue = "fr"): Image => {
  if (n === "appuis") return { svg: appuis(q), vue: VUE_APPUIS };
  if (n === "assise") return { svg: assise(q, langue === "en" ? ["left", "right"] : undefined), vue: VUE_ASSISE };
  if (n === "unite") return { svg: unite(q), vue: VUE_UNITE };
  if (n in VUES) return { svg: posture(n as Pose, q), vue: VUES[n as Pose] };
  if ((APPEL as readonly string[]).includes(n)) return { svg: appel(n as (typeof APPEL)[number], q), vue: VUE_APPEL };
  return (GESTES as readonly string[]).includes(n) ? geste(n as Geste, q) : moment(n as Moment, q);
};
export const connu = (n: string) => ["appuis", "assise", "unite", "ordre", "unites", ...APPEL, ...Object.keys(VUES), ...GESTES, ...MOMENTS].includes(n);

const svg = (g: Image) => `<svg viewBox="${g.vue.join(" ")}" preserveAspectRatio="xMidYMax meet" overflow="visible" aria-hidden="true">${g.svg}</svg>`;
/** Un dessin seul : pour la page de garde. */
export const imageDe = (n: string, q: Qui) => svg(dessin(n, q));
/** Un texte. La formule ﷺ est un seul signe : elle vient de la police arabe de l'application, que la police du français n'a pas. Un nom à trait d'union (« Al-Fatiha ») ne se coupe pas en deux. */
const texte = (c: string, t: string, langue = "") => { const p = el("p", c); t.split("\uFDFA").forEach((x, i) => { if (i) { const s = el("span", "salla", "\uFDFA"); s.lang = "ar"; p.append(s); } x.split(/([^\s\u00a0]*-[^\s\u00a0]*)/).forEach((m, k) => { if (m) p.append(k % 2 ? el("span", "uni-i", m) : m); }); }); if (langue) { p.lang = langue; p.dir = langue === "ar" ? "rtl" : "ltr"; } return p; };

/** Les neuf gestes des ablutions, dans l'ordre : le dessin de chaque page, en petit. */
const ordre = (I: Illustres, q: Qui, langue: Langue) => {
  const z = el("div", "ordre-i"), N = NOMS[langue];
  I.livres.ablutions.pages.filter((p) => p.dessin in N).forEach((p, i) => { const c = el("div", "pas-i"), a = el("div", "arche-i"); a.innerHTML = svg(dessin(p.dessin, q)); const n = el("p", "", `${i + 1}. ${N[p.dessin]}`), f = el("p", "fois-i"); f.innerHTML = goutte.repeat(p.fois ?? 0); c.append(a, n, f); z.append(c); });
  return z;
};
/** Les cinq prières : un rond par unité. */
const unites = (I: Illustres, langue: Langue) => { const z = el("div", "unites-i"); I.unites.forEach(([nom, nomAr, n], i) => { const l = el("div", ""), t = el("p", ""); t.append(el("b", "", langue === "fr" ? nom : I.en.unites[i]), el("span", "", nomAr)); const u = el("div", "rangee-i"); u.innerHTML = "<i></i>".repeat(n); l.append(t, u, el("strong", "", String(n))); z.append(l); }); return z; };

/** La lecture en lettres latines : un mot ne se coupe pas à son trait d'union. */
const lue = (t: string) => { const p = texte("lit-i", "", "ar-Latn"); t.split(" ").forEach((m, i) => { if (i) p.append(" "); p.append(el("span", "", m)); }); return p; };

/** La page entière, large de `W` points. `lecture` : la parole en lettres latines et son sens, sous l'arabe. */
export const pageIllustree = (I: Illustres, livre: Livre3, langue: Langue, i: number, age: string, q: Qui, lecture: boolean, W: number, cadre: { bord: () => HTMLElement; titre: (t: string) => HTMLElement; numero: HTMLElement }): HTMLElement => {
  const { titre, pages } = livreEn(I, livre, langue), P = pages[i], z = el("article", `feuille-i ${age} ${livre}`), eau = livre === "ablutions"; z.style.setProperty("--x", `${W / 1000}px`); z.lang = langue; z.dir = "ltr";
  const haut = el("div", "reperes-i"); haut.append(el("span", "", P.moment), el("span", "", titre)); z.append(cadre.bord(), haut); if (i === 0) z.append(cadre.titre(titre));
  if (P.passage) { const p = el("p", "passage-i"), b = el("b", "", I.paroles.takbir.ar); b.lang = "ar"; b.dir = "rtl"; p.append(el("span", "", P.passage), b); z.append(p); }
  if (P.dessin === "ordre") z.append(ordre(I, q, langue)); else if (P.dessin === "unites") z.append(unites(I, langue)); else { const a = el("div", "arche-i"); a.innerHTML = svg(dessin(P.dessin, q, langue)); z.append(a); }
  z.append(texte(`geste-i${P.parole ? "" : " seul"}`, P.geste));
  if (P.parole) { const R = I.paroles[P.parole], [taille, X] = R.lignes[age], d = el("div", "parole-i"); d.lang = "ar"; d.dir = "rtl"; d.style.setProperty("--t", String(taille)); X.forEach((l) => d.append(el("div", "", l))); z.append(d); if (P.fois) z.append(fois(P.fois, eau, langue)); if (lecture) z.append(lue(R.lit), texte("sens-i", langue === "fr" ? R.fr : I.en.paroles[P.parole].sens)); if (P.note) z.append(texte("note-i", P.note)); if (P.noteAr) { const f = el("p", "parole-i femme-i", P.noteAr); f.lang = "ar"; f.dir = "rtl"; z.append(f); if (lecture && P.noteLit) z.append(lue(P.noteLit)); } }
  else if (P.fois) z.append(fois(P.fois, eau, langue));
  const pied = el("div", "pied-i"); pied.append(cadre.numero); z.append(pied, cadre.bord()); return z;
};
const fois = (n: number, eau: boolean, langue: Langue) => { const f = el("p", "fois-i"); f.innerHTML = (eau ? goutte : rond).repeat(n); f.append(el("span", "", FOIS[langue][n])); return f; };
