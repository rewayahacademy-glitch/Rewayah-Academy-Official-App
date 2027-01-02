/**
 * La langue d'une page servie par l'application (directeur, 01/01/2027 : « rien ne suit la langue de l'app »). La leçon s'écrit une fois, en français ; les
 * autres langues ont chacune leurs phrases, écrites dans la langue et non traduites (outils/supports-vivants/langues/<langue>.json). Chaque personne ne télécharge
 * que la sienne (directeur, 02/01/2027 : « le user n'en a besoin que d'une ») : web/supports/langues/<page>-<langue>.json, demandé seulement ici.
 *
 * Ce que disent Bilal et Khadija se remplace avant l'ouverture. Le reste (boutons, titres, étiquettes) passe par un seul endroit : avant chaque image, ce qui vient
 * de s'écrire en français prend sa phrase dans la langue. Une phrase qui manque reste en français et se note : les robots la refusent.
 */
export type Langue = "fr" | "en" | "ar" | "es" | "pt";
export type Phrases = { dites: Record<string, string>; ecran: Record<string, string>; /** Les voix de cette langue, par âge ; rien : elles se lisent. */ voix?: Record<string, unknown> };
/** Ce qui s'est écrit sans avoir sa phrase dans la langue. */
export const manquants = new Set<string>();
let langue: Langue = "fr", mots: Record<string, string> = {}, gabarits: [RegExp, string][] = [];
const ecrits = new Set<string>(), nette = (s: string) => s.replace(/\u00a0/g, " ").replace(/\s+/g, " ").trim(), LETTRES = /[a-zà-öø-ÿœ]/i;
export const laLangue = () => langue;
export const enArabe = () => langue === "ar";

const poser = (P: Record<string, string>) => {
  mots = {}; gabarits = []; for (const k in P) { const n = nette(k); mots[n] = P[k]; ecrits.add(nette(P[k])); if (n.includes("{}")) gabarits.push([new RegExp("^" + n.split("{}").map((x) => x.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")).join("(.+?)") + "$"), P[k]]); }
  // Le plus précis d'abord : celui qui a le plus de mots à lui.
  gabarits.sort((a, b) => b[0].source.replace(/\(\.\+\?\)/g, "").length - a[0].source.replace(/\(\.\+\?\)/g, "").length);
};
/** La phrase dans la langue de la personne ; les espaces du bord restent. Une phrase déjà écrite, un nombre, un mot arabe : tels quels. */
export const trad = (s: string): string => {
  if (langue === "fr" || !LETTRES.test(s)) return s; const n = nette(s), bord = (x: string) => s.match(/^\s*/)![0] + x + s.match(/\s*$/)![0]; if (!n) return s;
  if (mots[n] !== undefined) return bord(mots[n]); if (ecrits.has(n)) return s;
  for (const [r, v] of gabarits) { const m = n.match(r); if (!m) continue; let i = 1; const x = v.replace(/\{\}/g, () => trad(m[i++])); ecrits.add(nette(x)); return bord(x); }
  manquants.add(n); return s;
};

/** Ce qui est déjà dans la langue, ou pareil dans toutes : ne pas le chercher. */
export const dejaEcrit = (...L: string[]) => L.forEach((s) => s.split("|").concat(s, s.split("|").map((x) => x.trim()).join(" ")).forEach((x) => ecrits.add(nette(x))));

/** Ces places s'écrivent déjà dans la langue (moteur/troupe.tsx), ou ne se traduisent pas. */
const DEJA = ".bulle .dit,.consigne,.murmure,script,style", NOMS = ["aria-label", "title", "aria-valuetext", "alt"] as const;
const texte = (t: Text) => { const p = t.parentElement; if (!p || !LETTRES.test(t.data) || p.closest(DEJA)) return; const x = trad(t.data); if (x === t.data) return; t.data = x; if (langue === "ar" && !(p instanceof SVGElement)) p.dir = "rtl"; };
const attributs = (e: Element) => { for (const a of NOMS) { const v = e.getAttribute(a); if (v && LETTRES.test(v)) { const x = trad(v); if (x !== v) e.setAttribute(a, x); } } const d = (e as HTMLElement).dataset?.etiquette; if (d) { const x = trad(d); if (x !== d) (e as HTMLElement).dataset.etiquette = x; } };
const passer = (n: Node) => { if (n instanceof Text) { texte(n); return; } if (!(n instanceof Element)) return; attributs(n); const w = document.createTreeWalker(n, NodeFilter.SHOW_TEXT | NodeFilter.SHOW_ELEMENT); while (w.nextNode()) { const x = w.currentNode; if (x instanceof Text) texte(x); else attributs(x as Element); } };

/** La langue demandée dans l'adresse, même avant que ses phrases soient là. */
export const demandee = () => new URLSearchParams(location.search).get("langue");
/** Prend les phrases de la langue demandée dans l'adresse (`langue`). Elles n'arrivent pas : la page s'ouvre en français, la langue de secours. */
export const choisirLangue = async (page: string): Promise<Phrases | null> => {
  const l = demandee() as Langue; if (!["en", "ar", "es", "pt"].includes(l)) return null;
  for (let essai = 0; essai < 2; essai++) {
    const arret = new AbortController(), t = setTimeout(() => arret.abort(), 10000);
    try {
      const r = await fetch(`langues/${page}-${l}.json`, { signal: arret.signal, ...(essai ? { cache: "reload" as RequestCache } : {}) }); if (!r.ok) continue; const P = (await r.json()) as Phrases;
      langue = l; poser(P.ecran); document.documentElement.lang = l; document.body.dataset.langue = l; passer(document.body);
      new MutationObserver((L) => L.forEach((m) => { if (m.type === "childList") m.addedNodes.forEach(passer); else if (m.type === "characterData") texte(m.target as Text); else attributs(m.target as Element); })).observe(document.body, { subtree: true, childList: true, characterData: true, attributes: true, attributeFilter: [...NOMS, "data-etiquette"] });
      return P;
    } catch { /* un réseau qui hésite : une seconde demande */ } finally { clearTimeout(t); }
  }
  return null;
};
/** Pour les robots : ce que cette place dirait en français. */
export const enFrancais = (e: Node): string => (e instanceof Text ? (Object.keys(mots).find((k) => mots[k] && nette(mots[k]) === nette(e.data)) ?? e.data) : [...e.childNodes].map(enFrancais).join(""));
/** Une table du code (les paroles, les sourates, les lettres) dont ces champs prennent leur phrase dans la langue, avant de servir. */
export const traduireTable = (T: Record<string, unknown>, champs?: string[]) => { if (langue === "fr") return; for (const k in T) { const x = T[k]; if (typeof x === "string") T[k] = trad(x); else if (champs) for (const c of champs) { const o = x as Record<string, unknown>; if (typeof o[c] === "string") o[c] = trad(o[c] as string); } } };
