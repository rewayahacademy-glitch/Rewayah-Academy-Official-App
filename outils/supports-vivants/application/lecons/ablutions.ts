/** Les ablutions, dans l'application : ouvertes depuis le livre « Les ablutions ». Ce qu'elle dit d'elle-même : LECONS, dans application/construire.mjs. */
import type { Ouverture } from "../../moteur/ouverte";
import { Ablutions, decorEau } from "../../supports/ablutions/lecon";
export const LECON: Ouverture = { decor: decorEau, creer: (h, t, T, D) => new Ablutions(h, t, T, D) };
