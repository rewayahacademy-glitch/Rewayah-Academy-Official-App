/**
 * Mini-série animée : le temps d'un épisode. Un seul fichier (privé) dit les plans, les répliques et les bruits ; l'image et le son le lisent tous les deux.
 * Tous les instants sont donnés à partir du début de leur plan : allonger un plan décale toute la suite.
 */
import type { Nom } from "./gens";
import { borne } from "./maths";
import type { Parole } from "./jeu";
import type { Bouche } from "./tete";

export type Qui = Nom | "maitre" | "demba" | "tata";
export type Ligne = { id: string; plan: string; a: number; qui: Qui; texte: string; en: string; dit?: string; effet?: "chuchote" | "porte" | "telephone"; g?: number; pan?: number; /** Hauteur du sous-titre, s'il gêne. */ y?: number; /** Son milieu : un mot court se place à côté de celui qui le dit. */ x?: number; /** Sa largeur, avec `x` (460 par défaut). */ l?: number; /** Sans sous-titre (un souffle, un rire). */ muet?: boolean; /** Dans la scène dessinée, qui bouge les lèvres sur cette voix : le narrateur l'imite. */ comme?: Nom };
export type Son = { plan: string; a: number; nom: string; g?: number; pan?: number | [number, number]; d?: number; v?: number; /** Se répète (des pas) : tant par seconde, jusqu'à `fin`, avec `n` variantes. */ cadence?: number; fin?: number; n?: number };
export type Fiche = { id: string; numero: number; titre: string; plans: { id: string; d: number }[]; lignes: Ligne[]; sons: Son[]; fonds?: { nom: string; de: string; a: string; g: number }[] };
export type Mesure = { duree: number; mots: [number, number][]; levres: string; force: string };

const IPS = 30;
const FORMES: Record<string, Bouche> = {
  X: { ouvre: 0, large: 1, ferme: 0 }, M: { ouvre: 0, large: 0.96, ferme: 1 }, F: { ouvre: 0.12, large: 1.02, ferme: 0.7 }, A: { ouvre: 0.96, large: 1.02, ferme: 0 }, E: { ouvre: 0.55, large: 1.1, ferme: 0 },
  I: { ouvre: 0.3, large: 1.26, ferme: 0 }, O: { ouvre: 0.66, large: 0.66, ferme: 0 }, U: { ouvre: 0.36, large: 0.44, ferme: 0 }, S: { ouvre: 0.2, large: 1.08, ferme: 0 },
};
/** Les mots tels qu'ils s'affichent : la ponctuation double reste collée au mot. */
export const jetons = (t: string) => t.replace(/ ([?!:;»…])/g, "\u00a0$1").replace(/« /g, "«\u00a0").split(" ");

export const temps = (F: Fiche, M: Record<string, Mesure>) => {
  const debut: Record<string, number> = {}; let c = 0;
  for (const p of F.plans) { debut[p.id] = c; c += Math.round(p.d * IPS) / IPS; }
  const duree = c, D = (id: string) => { if (!(id in debut)) throw new Error(`plan inconnu : ${id}`); return debut[id]; };
  const L = F.lignes.map((l) => { const m = M[l.id], js = jetons(l.texte), d = m?.duree ?? Math.max(0.6, js.length * 0.33), a = D(l.plan) + l.a; return { ...l, a, b: a + d, m, mots: js.map((mot, i) => ({ mot, a: a + (m?.mots[i]?.[0] ?? (d * i) / js.length), b: a + (m?.mots[i]?.[1] ?? (d * (i + 1)) / js.length) })) }; });
  const ligne = (id: string) => { const l = L.find((x) => x.id === id); if (!l) throw new Error(`réplique inconnue : ${id}`); return l; };
  /** Dans le plan `plan`, l'instant où commence la réplique (ou son n-ième mot). */
  const dans = (plan: string, id: string, mot = -1) => { const l = ligne(id); return (mot < 0 ? l.a : l.mots[Math.min(mot, l.mots.length - 1)].a) - D(plan); };
  const finDans = (plan: string, id: string) => ligne(id).b - D(plan);
  const bouche = (l: (typeof L)[number] | undefined, t: number) => {
    if (!l) return { b: FORMES.X, force: 0 };
    const f0 = (t - l.a) * IPS;
    if (!l.m) { const w = Math.abs(Math.sin(t * 13)); return { b: { ouvre: 0.55 * w, large: 1, ferme: 0 }, force: 0.4 }; }
    const r = { ouvre: 0, large: 0, ferme: 0 }; let s = 0, fo = 0;
    for (let d = -2; d <= 2; d++) { const i = Math.round(f0) + d, k = l.m.levres[i] ?? "X", v = FORMES[k] ?? FORMES.X, p = [0.4, 0.85, 1, 0.85, 0.4][d + 2] * (k === "M" || k === "F" ? 1.7 : 1), vol = k === "M" || k === "X" ? 1 : 0.5 + 0.5 * (Number(l.m.force[i] ?? 5) / 9); r.ouvre += p * v.ouvre * vol; r.large += p * v.large; r.ferme += p * v.ferme; s += p; }
    for (let d = -3; d <= 3; d++) fo += Number(l.m.force[Math.round(f0) + d] ?? 0) / 9;
    return { b: { ouvre: r.ouvre / s, large: r.large / s, ferme: r.ferme / s }, force: borne(fo / 7) };
  };
  const dit = (l: (typeof L)[number], t: number) => t >= l.a - 0.12 && t < l.b + 0.12;
  const parole: Parole = (nom, t) => bouche(L.find((x) => x.qui === nom && dit(x, t)), t);
  /** Les personnages de la scène racontée : ils n'ont pas de voix à eux, ils bougent les lèvres sur celle du narrateur qui les imite (`comme`). */
  const role: Parole = (nom, t) => bouche(L.find((x) => x.comme === nom && dit(x, t)), t);
  return { F, L, duree, debut: D, dureePlan: (id: string) => Math.round((F.plans.find((p) => p.id === id)?.d ?? 0) * IPS) / IPS, dans, finDans, parole, role, ligne };
};
export type Temps = ReturnType<typeof temps>;
