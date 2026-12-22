/**
 * Les sons du lecteur humain. Un son se lit une seule fois et sert partout où sa lettre, son mot ou sa parole apparaît. Il est décodé dès
 * l'ouverture et gardé en mémoire : au toucher, il part sur-le-champ, sans aller rien chercher. Un son qui manque se dit : jamais une machine.
 *
 * Deux origines : ce que le lecteur de l'académie enregistre au studio (toujours prioritaire), et les vraies voix trouvées, reprises avec le
 * droit de le faire et leur source citée (lecons/lecteur.json).
 */
import { relierCoran, taireRecitation } from "./recitation";
import type { Presentes } from "./recitation";
import { charger, decoder, jouerExtrait, jouerTampon, pret, taireLecteur } from "./voix";

/** Ce que la page contient : un fichier de paroles et de lettres, les sourates présentes, et d'où vient chaque voix. */
export type Voix = { paroles: { fichier: string; poids: number; sons: Record<string, [number, number, string]> } | null; coran: Presentes; sources: Record<string, { qui: string; quoi: string; ou: string; url: string }> };
const banque = new Map<string, AudioBuffer>(), curieux = new Set<() => void>(), extraits = new Map<string, { u: string; a: number; d: number; s: string }>(); let trouvees: Voix | null = null;
export const lecteur = {
  a: (id: string) => banque.has(id) || (extraits.has(id) && pret(extraits.get(id)!.u)),
  /** Ce son est-il de l'académie (enregistré au studio) ? */
  maison: (id: string) => banque.has(id),
  /** D'où vient ce son, quand il a été trouvé. */
  source: (id: string) => { const x = extraits.get(id); return x && !banque.has(id) ? trouvees?.sources[x.s] ?? null : null; },
  sources: () => trouvees?.sources ?? {},
  /** Les vraies voix que la page apporte : on les range, puis on les charge. */
  relier(v: Voix) { trouvees = v; relierCoran(v.coran, (id) => banque.get(id) ?? null); if (v.paroles) for (const [id, [a, d, s]] of Object.entries(v.paroles.sons)) extraits.set(id, { u: v.paroles.fichier, a, d, s }); },
  async preparer() { const P = trouvees?.paroles; if (P && (await charger(P.fichier, P.poids))) curieux.forEach((f) => f()); },
  nombre: (debut = "") => [...banque.keys()].filter((k) => k.startsWith(debut)).length,
  async poser(id: string, brut: ArrayBuffer) { banque.set(id, await decoder(brut)); curieux.forEach((f) => f()); },
  garder(id: string, t: AudioBuffer) { banque.set(id, t); curieux.forEach((f) => f()); },
  oter(id: string) { banque.delete(id); curieux.forEach((f) => f()); },
  /** Joue le son ; rend sa durée en secondes, ou 0 si sa place est encore vide. */
  jouer: (id: string) => { taireRecitation(); const t = banque.get(id); if (t) return jouerTampon(t); const x = extraits.get(id); return x ? jouerExtrait(x.u, x.a, x.d) : 0; },
  taire: () => { taireLecteur(); taireRecitation(); },
  quand(f: () => void) { curieux.add(f); return () => void curieux.delete(f); },
};
/** Les vingt-huit lettres et le nom de leur son dans la banque. */
export const SONS: Record<string, string> = Object.fromEntries([..."ابتثجحخدذرزسشصضطظعغفقكلمنهوي"].map((l, i) => [l, "l-" + "alif ba ta tha jim hha kha dal dhal ra zay sin shin sad dad tta dha ayn ghayn fa qaf kaf lam mim nun ha waw ya".split(" ")[i]]));
