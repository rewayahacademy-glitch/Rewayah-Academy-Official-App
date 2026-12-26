/**
 * Le Coran avec la voix, dans l'application : Al-Fatiha et la partie 'Amma, en grands mots, lus par le cheikh al-Minshâwî, des enfants répètent. C'est la
 * page que le directeur a gardée (« Seulement le texte », supports/coran/mushaf.ts), sans rien changer à ce qu'elle fait : écouter un verset autant de fois
 * qu'on veut, répéter après le cheikh, passer d'un verset à l'autre, cacher les mots pour réciter. Ici, seulement son entrée et sa sortie.
 *
 * Adresse : /supports/coran.html?ton=enfant&s=112&v=1&sombre=1        (tout est facultatif)
 *   ton     enfant (tutoiement), adolescent ou adulte (vouvoiement) ; s, v : la sourate et le verset où ouvrir ; sinon, là où l'on s'était arrêté.
 * Ce qu'elle dit à l'application : entree.js.
 */
import { el } from "../moteur/base";
import { icone } from "../moteur/icones";
import { retenu, retenir } from "../moteur/memoire";
import { passages, prendre } from "../moteur/passage";
import { Entieres, relierEntieres } from "../moteur/recitation";
import type { Donnees } from "../moteur/support";
import { couper, journal, reveiller, son } from "../moteur/voix";
import { Mushaf } from "../supports/coran/mushaf";
import type { Sourate } from "../supports/coran/pages";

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
// La police d'abord : les pages se composent à la largeur de ses mots.
const ouvrir = () => { const s = nombre("s"), ou = s && CORAN.sourates.some((x) => x.s === s) ? { s, v: nombre("v") ?? undefined } : undefined, cadre = document.getElementById("coran")!;
  const m = new Mushaf(cadre, { coran: CORAN.sourates } as unknown as Donnees, ton !== "enfant", ou), titre = document.querySelector(".titre-h")!, T = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 9.5h3.5L12 5.5v13L7.5 14.5H4Z"/><path class="onde" d="M15.5 9.2a4 4 0 0 1 0 5.6M18 6.8a7.4 7.4 0 0 1 0 10.4"/><path class="barre" d="m16 9.5 5 5m0-5-5 5"/></svg>';
  const muet = bouton("Couper le son", T, () => { couper(!son.coupe); muet.setAttribute("aria-pressed", String(son.coupe)); muet.classList.toggle("coupe", son.coupe); }); muet.id = "son"; muet.setAttribute("aria-pressed", "false");
  titre.append(m.titre); titre.after(bouton("Lire à ma façon : la taille, le fond, la voix", icone("reglages"), () => m.regler()), muet);
  document.addEventListener("keydown", (e) => { if (e.key === "Escape" && !e.defaultPrevented && !document.querySelector(".tiroir-m")) dire("retour"); });
  document.getElementById("attente")?.remove(); window.focus();
  /** Pour les essais (application/essai.js). */
  (window as any).__coran = { m, journal, passages, prendre };
};
void Promise.race([document.fonts.load("60px UthmanicHafs", "ب"), new Promise((r) => setTimeout(r, 6000))]).catch(() => {}).then(place).then(ouvrir);
