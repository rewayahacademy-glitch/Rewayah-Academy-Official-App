/**
 * Le lien entre l'enseignant et l'élève, en direct : ce que l'un touche arrive chez l'autre, sur un autre téléphone, en une fraction de seconde.
 * On n'envoie jamais d'image ni de son : « support, étape, geste », puis « devoir », puis « fait, et ce qu'il faut renforcer ».
 *
 * Ici, la démonstration garde cet état avec la page. Dans l'application, ce sera `classe_position_support` et les gestes de la salle.
 */
import type { Ton } from "./scene";
import type { NomSupport } from "../supports";

export type Tache = { h: string; renforcer: string[]; /** Ce qui résiste, pour chaque chose à renforcer. */ quoi?: Record<string, string> | null; buts: number; sur: number };
export type Cours = {
  support: NomSupport; ton: Ton; acte: number; i: number; loin: number; arret: number;
  /** Le dernier geste de l'enseignant sur la planche : un numéro qui monte, et ce qu'il a touché. */
  geste: { n: number; cle: string };
  devoir: { t: string; etapes: number[] } | null; fait: Record<string, Tache>; relances: Record<string, boolean>;
  v: number; par: string;
};
export const vierge = (support: NomSupport = "lettres", ton: Ton = "enfant"): Cours => ({ support, ton, acte: 0, i: 0, loin: 0, arret: 0, geste: { n: 0, cle: "" }, devoir: null, fait: {}, relances: {}, v: 0, par: "" });
const moi = Math.random().toString(36).slice(2, 10), curieux = new Set<(loin: boolean) => void>(); let db: any = null, ecrit = false, encore = false;
const dire = (loin: boolean) => curieux.forEach((f) => f(loin));
export const direct = {
  etat: vierge(), branche: false,
  quand(f: (loin: boolean) => void) { curieux.add(f); return () => void curieux.delete(f); },
  changer(o: Partial<Cours>) { this.etat = { ...this.etat, ...o, v: Math.max(Date.now(), this.etat.v + 1), par: moi }; dire(false); void envoyer(); },
  /** Relie cet appareil aux autres. On n'écrit jamais en ouvrant la page : seulement quand quelqu'un agit. */
  relier(base: any) {
    db = base; if (!db) return; let premier = true; this.branche = true;
    db.doc("demo/cours").onSnapshot((s: any) => { if (!s.exists) { premier = false; dire(true); return; } const d = s.data() as Cours, neuf = d.par !== moi && d.v > this.etat.v && (!premier || Date.now() - d.v < 3 * 3600e3); premier = false; if (neuf) { this.etat = { ...vierge(), ...JSON.parse(JSON.stringify(d)) }; } dire(true); }, () => { this.branche = false; dire(true); }); dire(true);
  },
};
/** Une seule écriture à la fois ; la dernière gagne. */
const envoyer = async () => { if (!db) return; if (ecrit) { encore = true; return; } ecrit = true; try { do { encore = false; await db.doc("demo/cours").set(JSON.parse(JSON.stringify(direct.etat))); } while (encore); } catch { direct.branche = false; dire(false); } ecrit = false; };
