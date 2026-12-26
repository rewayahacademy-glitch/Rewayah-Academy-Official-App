/** Les supports : une fiche par support, et la page, la démonstration et l'essai du robot n'ont plus rien d'autre à savoir. */
import type { Montre } from "../moteur/planche";
import type { Monde, Ton } from "../moteur/scene";
import type { Donnees, Support } from "../moteur/support";
import type { Troupe } from "../moteur/troupe";
import { Ablutions, decorEau, MOMENTS as M_ABLUTIONS } from "./ablutions/lecon";
import * as PA from "./ablutions/planche";
import { Coran, decorCoran } from "./coran/lecon";
import { mettreEnPages } from "./coran/pages";
import * as PC from "./coran/planche";
import { Lettres, MOMENTS as M_LETTRES } from "./lettres/lecon";
import * as PL from "./lettres/planche";
import { decorSalle, MOMENTS as M_PRIERE, Priere } from "./priere/lecon";
import * as PP from "./priere/planche";

export type NomSupport = "lettres" | "ablutions" | "priere" | "coran";
/** Un devoir tout prêt : l'enseignant le donne d'un toucher. */
export type Devoir = { t: string; etapes: number[] };
export type Fiche = { id: NomSupport; titre: string; lecon: string; tons: Ton[]; moments: (t: Ton, D: Donnees) => readonly string[]; aide: (i: number) => string; decor?: (m: Monde) => void; creer: (hote: HTMLElement, t: Ton, T: Troupe, D: Donnees, demo?: boolean) => Support; planche: (D: Donnees, t: Ton) => Montre; decorPlanche?: (m: Monde) => void; devoirs: Devoir[] };
export const SUPPORTS: Record<NomSupport, Fiche> = {
  lettres: { id: "lettres", titre: "Les lettres", lecon: "ب ت ث, leçon 2", tons: ["enfant", "adolescent", "adulte"], moments: () => M_LETTRES, aide: (i) => PL.AIDES[i], creer: (h, t, T, D) => new Lettres(h, t, T, D), planche: (D) => PL.planche(D.mot), devoirs: [{ t: "Trier les lettres", etapes: [4] }, { t: "Placer sa langue", etapes: [2] }, { t: "Écrire les lettres", etapes: [6] }] },
  ablutions: { id: "ablutions", titre: "Les ablutions", lecon: "geste après geste", tons: ["enfant", "adolescent", "adulte"], moments: () => M_ABLUTIONS, aide: (i) => PA.AIDES[i], decor: decorEau, creer: (h, t, T, D) => new Ablutions(h, t, T, D), planche: () => PA.planche, decorPlanche: decorEau, devoirs: [{ t: "Apprendre les trois paroles", etapes: [0, 7] }, { t: "Tout remettre dans l'ordre", etapes: [8] }, { t: "Toutes les ablutions", etapes: [0, 1, 2, 3, 4, 5, 6, 7, 8] }] },
  priere: { id: "priere", titre: "La prière", lecon: "une unité, geste après geste", tons: ["enfant", "adolescent", "adulte"], moments: () => M_PRIERE, aide: (i) => PP.AIDES[i], decor: decorSalle, creer: (h, t, T, D) => new Priere(h, t, T, D), planche: () => PP.planche, decorPlanche: decorSalle, devoirs: [{ t: "L'inclinaison et la prosternation", etapes: [1, 3] }, { t: "Les positions dans l'ordre", etapes: [6] }, { t: "Toute l'unité", etapes: [0, 1, 2, 3, 4, 5, 6] }] },
  coran: { id: "coran", titre: "Le Coran, en grands mots", lecon: "Al-Fatiha", tons: ["enfant", "adolescent"], moments: (t, D) => mettreEnPages(D.coran.find((s) => s.s === 1)!, t).map((_, i) => `Page ${i + 1}`), aide: () => PC.AIDE, decor: decorCoran, creer: (h, t, T, D, demo) => { const c = new Coran(h, t, T, D); if (demo) c.choisir(1); return c; }, planche: (D, t) => PC.planche(D, t), devoirs: [{ t: "Apprendre la première page", etapes: [0] }, { t: "Apprendre les deux premières pages", etapes: [0, 1] }] },
};
export const LISTE = Object.values(SUPPORTS);
