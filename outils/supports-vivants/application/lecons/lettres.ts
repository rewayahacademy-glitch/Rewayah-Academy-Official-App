/** Une forme, trois lettres (ب ت ث), dans l'application. Ce qu'elle dit d'elle-même : LECONS, dans application/construire.mjs. */
import type { Ouverture } from "../../moteur/ouverte";
import { Lettres } from "../../supports/lettres/lecon";
export const LECON: Ouverture = { creer: (h, t, T, D) => new Lettres(h, t, T, D) };
