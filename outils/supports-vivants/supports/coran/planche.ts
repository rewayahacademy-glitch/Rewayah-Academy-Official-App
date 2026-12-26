/** La planche du Coran aux grands mots : la même page que chez l'élève ; le mot que l'enseignant touche s'allume sur tous les écrans. */
import type { Donnees } from "../../moteur/support";
import type { Montre } from "../../moteur/planche";
import type { Ton } from "../../moteur/scene";
import { pageCoran } from "./lecon";
import { mettreEnPages } from "./pages";

export const AIDE = "Touchez un mot : il s'allume chez tous. L'élève lit, vous corrigez.";
export const planche = (D: Donnees, ton: Ton, sourate = 1): Montre => (_m, e, i, hote) => {
  const S = D.coran.find((x) => x.s === sourate)!, P = mettreEnPages(S, ton), C = pageCoran(P[Math.min(i, P.length - 1)], S, ton); hote.append(C.d); C.peindre(0.4); e.apres(() => C.d.remove());
  let touche: string | null = null; const lis = (ev: Event) => { const b = (ev.target as HTMLElement).closest(".mot-g"), k = C.mots.findIndex((x) => x.b === b); touche = k < 0 ? null : String(k); }; hote.addEventListener("pointerdown", lis, { capture: true }); e.apres(() => hote.removeEventListener("pointerdown", lis, { capture: true }));
  return { cle: () => touche, joue: (c) => C.mots.forEach((x, k) => x.b.classList.toggle("lu", k === Number(c))) };
};
