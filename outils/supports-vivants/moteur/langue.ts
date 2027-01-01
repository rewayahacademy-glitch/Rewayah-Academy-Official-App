/**
 * La langue des pages de classe (directeur, 01/01/2027 : « la traduction effective des supports, actuellement tout est en français, et rien ne suit la langue de l'app »).
 *
 * **Une page se met en place une seule fois, en français ; les autres langues écrivent leurs phrases dans les mêmes places.** La page 12 est donc la page 12 pour tous, le mot du Coran, la ligne et le dessin sont au même endroit :
 * en salle, l'enseignant montre du doigt, chacun voit le même point, et chacun lit dans sa langue. Une phrase trop longue pour sa place rétrécit un peu ; au-delà, les programmes s'arrêtent.
 *
 * Les phrases viennent d'outils/supports-classe/mots-en.json et mots-ar.json (l'anglais des livres dessinés, d'illustres.json et des structures) : chacune est rangée sous la phrase française qui tient la même place. Elles sont écrites
 * dans leur langue, pas traduites (directeur, 23/12/2026). Une phrase qui manque arrête tout : aucune page n'est à moitié en français. « » : la page n'écrit rien à cette place (un nom arabe y est déjà).
 *
 * En arabe, tout ce qui se lit d'un côté à l'autre se retourne : le titre passe à droite, la puce aussi. Ce qui se montre ne bouge pas : les dessins, les lignes, les mots du Coran.
 */
export type Parle = "fr" | "en" | "ar";
/** Les phrases d'une langue : celles de tous les livres (`commun`), puis celles d'un livre. */
export type Mots = Record<string, Record<string, string>>;
let parle: Parle = "fr", livre = "", mots: Mots = {}, noms: Record<string, string> = {};
/** Les phrases qui n'ont pas encore leur place dans une langue, et celles qui n'y tiennent pas : les programmes s'arrêtent sur elles. */
export const manquantes = new Map<string, string>(), serrees = new Map<string, string>();
/** Choisit la langue et le livre dont les pages se dessinent. `N` : le nom de chaque sourate dans cette langue, rangé sous notre nom français. */
export const parler = (l: Parle, L: string, M: Partial<Record<Parle, Mots>> = {}, N: Partial<Record<Parle, Record<string, string>>> = {}) => { parle = l; livre = L; mots = M[l] ?? {}; noms = N[l] ?? {}; };
export const langue = () => parle;
export const autre = () => parle !== "fr";
export const arabe = () => parle === "ar";

/** « 7 versets » : en arabe, le mot change avec le nombre. */
const compte = (n: number, [un, deux, peu, beaucoup]: [string, string, string, string]) => (n === 1 ? un : n === 2 ? deux : n % 100 >= 3 && n % 100 <= 10 ? `${n} ${peu}` : `${n} ${beaucoup}`);
const versets = (n: number) => (arabe() ? compte(n, ["آية واحدة", "آيتان", "آيات", "آية"]) : `${n} verse${n > 1 ? "s" : ""}`);
const pages = (n: number) => (arabe() ? compte(n, ["صفحة واحدة", "صفحتان", "صفحات", "صفحة"]) : `${n} page${n > 1 ? "s" : ""}`);
type Regle = [RegExp, (m: string[]) => string];
const en = (e: string, a: string) => (arabe() ? a : e);
/** Les mots qui portent un numéro : ils ne s'écrivent qu'ici, pour toutes les pages. */
const REGLES: Regle[] = [
  [/^Leçon (\d+), la suite$/, ([n]) => en(`Lesson ${n}, continued`, `تتمة الدرس ${n}`)], [/^Révision (\d+), la suite$/, ([n]) => en(`Review ${n}, continued`, `تتمة المراجعة ${n}`)],
  [/^Leçon (\d+)$/, ([n]) => en(`Lesson ${n}`, `الدرس ${n}`)], [/^Révision (\d+)$/, ([n]) => en(`Review ${n}`, `المراجعة ${n}`)], [/^Texte (\d+)$/, ([n]) => en(`Text ${n}`, `النصّ ${n}`)],
  [/^Chapitre (\d+) sur (\d+)$/, ([n, k]) => en(`Chapter ${n} of ${k}`, `الباب ${n} من ${k}`)], [/^Chapitre (\d+)$/, ([n]) => en(`Chapter ${n}`, `الباب ${n}`)], [/^Chapitre (\d+) : (.+)$/, ([n, x]) => `${en(`Chapter ${n}`, `الباب ${n}`)}: ${dire(x)}`],
  [/^Partie (\d+) sur (\d+)$/, ([n, k]) => en(`Part ${n} of ${k}`, `القسم ${n} من ${k}`)], [/^Partie (\d+)$/, ([n]) => en(`Part ${n}`, `القسم ${n}`)], [/^Partie (\d+) : (.+)$/, ([n, x]) => `${en(`Part ${n}`, `القسم ${n}`)}: ${dire(x)}`], [/^Ensuite : partie (\d+)$/, ([n]) => en(`Next: part ${n}`, `يليه القسم ${n}`)],
  [/^Texte à lire : (.+)$/, ([x]) => `${en("A text to read", "نصّ للقراءة")}: ${dire(x)}`],
  [/^ligne (\d+)$/, ([n]) => en(`line ${n}`, `السطر ${n}`)], [/^lignes (\d+) à (\d+)$/, ([a, b]) => en(`lines ${a} to ${b}`, `السطور من ${a} إلى ${b}`)], [/^page (\d+)$/, ([n]) => en(`page ${n}`, `صفحة ${n}`)],
  [/^Pour vérifier : page (\d+)$/, ([n]) => en(`To check: page ${n}`, `للتحقّق: صفحة ${n}`)], [/^Pour vérifier : pages (\d+) à (\d+)$/, ([a, b]) => en(`To check: pages ${a} to ${b}`, `للتحقّق: الصفحات ${a} إلى ${b}`)],
  [/^(\d+) versets?$/, ([n]) => versets(Number(n))], [/^(\d+) pages?, puis une révision$/, ([n]) => en(`${pages(Number(n))}, then a review`, `${pages(Number(n))}، ثم مراجعة`)],
];
/** Un nom de sourate, et ses versets : « An-Nâs », « Al-Kahf 2 à 4 ». */
const nommee = (s: string) => { const m = s.match(/^(.+?)(?: (\d+)(?:( à | et )(\d+))?)?$/)!, nom = noms[m[1]]; if (!nom) return null; return m[2] ? `${nom} ${m[2]}${m[4] ? `${m[3] === " à " ? en(" to ", " إلى ") : en(" and ", " و")}${m[4]}` : ""}` : nom; };
const nette = (s: string) => s.replace(/\u00a0/g, " ").trim();
/** La phrase de la page, dans la langue de la personne. */
export const dire = (s: string): string => {
  if (!autre()) return s; const x = nette(s), su = mots[livre]?.[x] ?? mots.commun?.[x]; if (su !== undefined) return su;
  if (/^[A-F]$/.test(x)) return arabe() ? "أبجدهو"[x.charCodeAt(0) - 65] : x; if (!/[a-zà-ÿœ]/i.test(x)) return s; // un nombre, un signe, un mot arabe : le même partout
  for (const [r, f] of REGLES) { const m = x.match(r); if (m) return f(m.slice(1)); }
  const nom = nommee(x); if (nom) return nom; if (x.includes(" · ")) return x.split(" · ").map(dire).filter(Boolean).join(" · ");
  const L = x.split(", "); if (L.length > 1) { const N = L.map(nommee); if (N.every(Boolean)) return N.join(arabe() ? "، " : ", "); }
  manquantes.set(`${livre} | ${x}`, parle); return s;
};

// ───────── Le retournement ─────────
let axe: number | null = null;
/** Ce qui se dessine ici se retourne autour de ce trait, en arabe seulement. */
export const retourner = <T,>(x: number, f: () => T): T => { const avant = axe; axe = arabe() ? x : null; try { return f(); } finally { axe = avant; } };
/** Ce qui se dessine ici ne se retourne pas. */
export const droit = <T,>(f: () => T): T => { const avant = axe; axe = null; try { return f(); } finally { axe = avant; } };
/** La place d'une forme large de `l`, et vrai quand elle est retournée. */
export const place = (x: number, l = 0) => (axe === null ? x : 2 * axe - x - l);
export const tourne = () => axe !== null;
/** Ce que ces lignes disaient avant d'être coupées, et la largeur qu'elles avaient. */
const SOURCES = new WeakMap<string[], { s: string; l: number }>();
export const coupees = (L: string[], s: string, l: number) => { SOURCES.set(L, { s, l }); return L; };
export const source = (L: string[]) => SOURCES.get(L);
