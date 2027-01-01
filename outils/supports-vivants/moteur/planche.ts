/**
 * Le visage « classe » d'un support : le dessin ou les lettres, en grand, et rien d'autre. Ni voix, ni personnages, ni bruit, ni réponse
 * automatique : l'enseignant enseigne. Il touche, et la même chose arrive sur l'écran de chaque élève. On ne partage pas une image : on
 * partage seulement « support, étape, geste » (trois mots), comme pour la page du Coran ; chaque appareil dessine lui-même.
 */
import { Etape } from "./base";
import { Monde } from "./scene";

/** Une étape de la planche : ce qu'un toucher veut dire (une clé), et ce que cette clé fait sur tous les écrans. */
export type Jeu = { cle: (x: number, y: number) => string | null; joue: (cle: string) => void };
export type Montre = (m: Monde, e: Etape, i: number, hote: HTMLElement) => Jeu;
/** Des touchers qui avancent d'un pas, puis recommencent. */
export const enSuite = (L: (() => void)[]): Jeu => { let k = 0; return { cle: () => "suite", joue: () => { L[k++ % L.length]?.(); } }; };

export class Planche {
  monde: Monde; private e = new Etape(); /** Tout ce qui dure autant que la planche. */ private vie = new Etape(); private jeu: Jeu = { cle: () => null, joue: () => {} }; private taille = new ResizeObserver(() => this.cadrer());
  constructor(private hote: HTMLElement, meneur: boolean, agir: (cle: string) => void, private montre: Montre, decor?: (m: Monde) => void) {
    this.monde = new Monde(hote, "adulte", decor); if (!decor) this.monde.decor.style.display = "none"; this.cadrer(); this.taille.observe(hote);
    if (meneur) this.vie.ecoute(hote, "pointerdown", (e: PointerEvent) => { const r = hote.getBoundingClientRect(), c = Math.min(r.width, r.height), k = this.jeu.cle(((e.clientX - r.left - (r.width - c) / 2) / c) * 1000, ((e.clientY - r.top - (r.height - c) / 2) / c) * 1000); if (k) agir(k); });
  }
  private cadrer() { const l = this.hote.clientWidth, h = this.hote.clientHeight, c = Math.min(l, h); if (c) { this.monde.cadrer(l, h, (l - c) / 2, (h - c) / 2, c); this.hote.style.setProperty("--u", `${c / 100}px`); } }
  jouer(cle: string) { this.jeu.joue(cle); }
  fermer() { this.taille.disconnect(); this.vie.finir(); this.e.finir(); this.monde.fermer(); }
  montrer(i: number) { this.e.finir(); this.monde.vider(); this.e = new Etape(); this.jeu = this.montre(this.monde, this.e, i, this.hote); }
}
