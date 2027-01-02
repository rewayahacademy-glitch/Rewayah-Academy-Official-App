/**
 * Le Coran avec la voix, dans l'application : Al-Fatiha et la partie 'Amma, en grands mots, lus par le cheikh al-Minshâwî, des enfants répètent. C'est la
 * page que le directeur a gardée (« Seulement le texte », supports/coran/mushaf.ts), sans rien changer à ce qu'elle fait : écouter un verset autant de fois
 * qu'on veut, répéter après le cheikh, passer d'un verset à l'autre, cacher les mots pour réciter. Ici, seulement son entrée et sa sortie.
 *
 * Adresse : /supports/coran.html?ton=enfant&s=112&v=1&sombre=1        (tout est facultatif)
 *   ton     enfant (tutoiement), adolescent ou adulte (vouvoiement) ; s, v : la sourate et le verset où ouvrir ; sinon, là où l'on s'était arrêté.
 *   langue  en, ar, es ou pt ; sinon le français (moteur/mots.ts)
 * Ce qu'elle dit à l'application : entree.js.
 */
import { el } from "../moteur/base";
import { icone } from "../moteur/icones";
import { retenu, retenir } from "../moteur/memoire";
import { choisirLangue, manquants, traduireTable } from "../moteur/mots";
import { passages, prendre } from "../moteur/passage";
import { Entieres, relierEntieres } from "../moteur/recitation";
import type { Donnees } from "../moteur/support";
import { ecritures } from "../moteur/polices";
import { journal, reveiller } from "../moteur/voix";
import { Mushaf } from "../supports/coran/mushaf";
import { LATIN, type Sourate } from "../supports/coran/pages";

declare const CORAN: { sourates: Sourate[]; voix: Entieres };
const q = new URLSearchParams(location.search), ton = ["enfant", "adolescent", "adulte"].find((t) => t === q.get("ton")) ?? "adulte", sombre = q.get("sombre") === "1", nombre = (k: string) => { const n = Number(q.get(k)); return Number.isInteger(n) && n >= 0 && q.get(k) ? n : null; };
/** L'entrée (entree.js) est déjà là : la couleur du haut, le retour, et ce que la page dit à l'application. */
declare const dire: (quoi: "arrivee" | "retour") => void;

relierEntieres(CORAN.voix, document.querySelector<HTMLMetaElement>('meta[name="recitation"]')!.content);
// La première fois, dans une application sombre, la page s'ouvre en « Nuit » ; ensuite, elle garde ce que la personne a choisi.
if (sombre && retenu<{ fond?: string }>("mushaf", {}).fond === undefined) retenir("mushaf", { ...retenu<object>("mushaf", {}), fond: "nuit" });
// Un iPhone n'ouvre le son qu'à la fin du toucher, un autre téléphone dès son début : on écoute les deux, avant le bouton.
for (const x of ["pointerdown", "touchend", "click", "keydown"]) document.addEventListener(x, reveiller, { capture: true });

const bouton = (nom: string, trait: string, f: () => void) => { const b = el("button"); b.type = "button"; b.setAttribute("aria-label", nom); b.innerHTML = trait; b.addEventListener("click", f); return b; };
/** L'application lui donne sa place quand elle l'entend arriver : on ne compose rien avant. */
const place = () => new Promise<void>((ok) => { const t0 = Date.now(), f = () => (window.innerHeight > 200 || Date.now() - t0 > 3000 ? ok() : void setTimeout(f, 30)); f(); });
// L'écriture d'abord : les pages se composent à la largeur de ses mots, et aucun mot ne se montre sans elle.
const ouvrir = () => { const s = nombre("s"), ou = s && CORAN.sourates.some((x) => x.s === s) ? { s, v: nombre("v") ?? undefined } : undefined, cadre = document.getElementById("coran")!;
  const m = new Mushaf(cadre, { coran: CORAN.sourates } as unknown as Donnees, ton !== "enfant", ou), titre = document.querySelector(".titre-h")!;
  titre.append(m.titre); titre.after(bouton("Réglages : la voix, la vitesse, la taille, le fond", icone("reglages"), () => m.regler()));
  document.addEventListener("keydown", (e) => { if (e.key === "Escape" && !e.defaultPrevented && !document.querySelector(".tiroir-m")) dire("retour"); });
  document.getElementById("attente")?.remove(); window.focus();
  /** Pour les essais (application/essai.js). */
  (window as any).__coran = { m, journal, passages, prendre, manquants };
};
const arabe = q.get("langue") === "ar", langue = choisirLangue("coran").then(() => traduireTable(LATIN));
void ecritures(arabe ? ["UthmanicHafs", "Taha"] : ["UthmanicHafs"], document.getElementById("attente")!, ton !== "enfant").then(() => langue).then(place).then(ouvrir);
