/**
 * Les livres illustrés (directeur, 22 et 23/12/2026 : la prière, les ablutions et les invocations, « tout ça doit être illustré » ; « des pages normales, avec des caractères adaptés aux différents âges ») :
 * leurs textes et leurs dessins. Un geste, un dessin, une parole : la page se dessine dans `feuilles.ts`. Les textes viennent de `outils/supports-classe/illustres.py` ; aucune
 * parole n'est écrite ici.
 */
import { APPEL, appel, appuis, assise, compte, Pose, posture, Qui, unite, VUE_APPEL, VUE_APPUIS, VUE_ASSISE, VUE_COMPTE, VUE_UNITE, vueDe, VUES } from "../supports/classe/figures";
import { geste, Geste, GESTES, Image } from "../supports/classe/gestes";
import { Moment, moment, MOMENTS } from "../supports/classe/moments";
import { arabe, dire } from "./langue";

export type Livre3 = "ablutions" | "priere" | "invocations";
type Parole = { ar: string; lit: string; fr: string; /** Pour chaque âge : la taille des mots, les lignes, et la part de la page que remplit une ligne. */ lignes: Record<string, [number, string[], number]>; /** Le verset, quand la parole est du Coran. */ coran?: string };
type Page = { moment: string; dessin: string; geste: string; parole?: string; fois?: number; passage?: string; note?: string; /** La même parole, dite à une femme. */ noteAr?: string; noteLit?: string };
export type Illustres = { paroles: Record<string, Parole>; livres: Record<Livre3, { titre: string; pages: Page[] }>; structures?: Partial<Record<Livre3, Structure>>; unites: [string, string, number][] };
export const HAUT = 1700;

// ───────── La structure d'un livre : son ouverture, ses parties, leurs révisions, la pratique (`structure.ts`) ─────────
/** Les mêmes phrases pour tous ; ou au tutoiement pour un enfant, au vouvoiement pour un adolescent ou un adulte. */
export type Selon<T> = T | { tu: T; vous: T };
/** Ce qu'une révision fait faire, avec ce qui est déjà dans le livre : des dessins, nommés par le rang de leur page dans `illustres.json` (depuis 1), dans le désordre ; ou des paroles, dans leur ordre, dont certaines sont cachées (`null`). `mini`, `maxi` : la hauteur d'un dessin. */
export type Exercice = { dessins: number[]; colonnes: number; mini: number; maxi: number } | { paroles: (string | null)[] };
type Partie = { nom: string; /** Ce qu'elle contient, en une ligne : sur l'ouverture, et sur la révision d'avant. */ dit: string; resume: string; apprend: Selon<string[]>; eleve: Selon<string>; enseignant: string; revision: { /** Une par exercice ; `null` : l'exercice suit le précédent. */ consignes: (Selon<string> | null)[]; questions: Selon<string[]> } };
type Dits = { /** Le nom de la première page. */ avant: string; sous: string; eleve: Selon<string[]>; enseignant: string[]; /** « Révision ». */ revision: string; /** « Partie ». */ partie: string; parties: Partie[]; ensemble: { nom: string; dit: string }; pratique: { nom: string; consigne: Selon<string>; etapes: Selon<string[]>; enseignant?: string[] } };
/** `de`, `a` : les pages d'`illustres.json` qu'une partie contient ; `dessin` : la page dont elle montre le dessin. `ensemble` : ce qui vient après la dernière partie ; sans `de`, la pratique seule. */
export type Structure = { parties: { de: number; a: number; dessin: number; revision: Exercice[] }[]; ensemble: { de?: number; a?: number; dessin: number }; pratique: { dessins: number[]; colonnes: number; mini: number; maxi: number; /** Sous chaque dessin : son rang, ou la page où l'on vérifie. */ dessous: "rang" | "page" }; fr: Dits };
/** Une page de structure : son genre, et le rang de sa partie. */
export type Neuve = ["ouverture" | "annonce" | "revision" | "pratique", number];
/** Une page du livre ouvert : celle d'un geste ou d'une parole (`k`, son rang dans `illustres.json`, depuis zéro), ou une page de structure. */
export type Feuille = Page & { k?: number; neuve?: Neuve };
const faites = new Map<string, Feuille[]>();
/** Les pages d'un livre, dans l'ordre où on les tourne. Un livre sans structure est ce qu'il a toujours été. Aucune page d'avant ne change : elles se suivent dans le même ordre, avec des pages neuves entre elles. */
export const feuilles = (I: Illustres, livre: Livre3): Feuille[] => {
  const deja = faites.get(livre); if (deja) return deja; const P = I.livres[livre].pages.map((p, k): Feuille => ({ ...p, k })), S = I.structures?.[livre]; let F = P;
  if (S) { const D = S.fr, neuve = (moment: string, ...n: Neuve): Feuille => ({ moment, dessin: "", geste: "", neuve: n }); F = [neuve(D.avant, "ouverture", 0), ...S.parties.flatMap((p, i) => [neuve(`${D.partie} ${i + 1}\u00a0: ${D.parties[i].nom}`, "annonce", i), ...P.slice(p.de - 1, p.a), neuve(`${D.revision} ${i + 1}`, "revision", i)]), ...(S.ensemble.de ? P.slice(S.ensemble.de - 1, S.ensemble.a) : []), neuve(D.pratique.nom, "pratique", 0)]; }
  faites.set(livre, F); return F;
};

/** Les neuf gestes des ablutions, en un mot ou deux. */
export const NOMS: Record<string, string> = { mains: "Mains", "bouche-nez": "Bouche et nez", visage: "Visage", "bras-droit": "Bras droit", "bras-gauche": "Bras gauche", tete: "Tête", oreilles: "Oreilles", "pied-droit": "Pied droit", "pied-gauche": "Pied gauche" };
/** Les deux dessins qui portent un mot : en arabe, il prend la police de nos phrases. */
const ecrits = (svg: string) => (arabe() ? svg.replaceAll('font-family="DM Sans,sans-serif"', `font-family="Noto Sans Arabic" direction="rtl"`) : svg);
/** Le dessin d'une page, dans sa version (homme ou garçon, femme ou fille). */
export const dessin = (n: string, q: Qui): Image => {
  if (n === "appuis") return { svg: appuis(q), vue: VUE_APPUIS };
  if (n === "assise") return { svg: ecrits(assise(q, [dire("gauche"), dire("droit")])), vue: VUE_ASSISE };
  if (n === "compte") return { svg: ecrits(compte(q, dire("main droite"))), vue: VUE_COMPTE };
  if (n === "unite") return { svg: unite(q), vue: VUE_UNITE };
  if (n in VUES) return { svg: posture(n as Pose, q), vue: vueDe(n as Pose, q) };
  if ((APPEL as readonly string[]).includes(n)) return { svg: appel(n as (typeof APPEL)[number], q), vue: VUE_APPEL };
  return (GESTES as readonly string[]).includes(n) ? geste(n as Geste, q) : moment(n as Moment, q);
};
export const connu = (n: string) => ["appuis", "assise", "compte", "unite", "ordre", "unites", ...APPEL, ...Object.keys(VUES), ...GESTES, ...MOMENTS].includes(n);

const svg = (g: Image) => `<svg viewBox="${g.vue.join(" ")}" preserveAspectRatio="xMidYMax meet" overflow="visible" aria-hidden="true">${g.svg}</svg>`;
/** Un dessin seul : pour la page de garde. */
export const imageDe = (n: string, q: Qui) => svg(dessin(n, q));
