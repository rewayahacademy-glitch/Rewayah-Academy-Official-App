/** La prière, dans l'application : ouverte depuis le livre « La prière ». Ce qu'elle dit d'elle-même : LECONS, dans application/construire.mjs. */
import type { Ouverture } from "../../moteur/ouverte";
import { decorSalle, Priere } from "../../supports/priere/lecon";
export const LECON: Ouverture = { decor: decorSalle, creer: (h, t, T, D) => new Priere(h, t, T, D) };
