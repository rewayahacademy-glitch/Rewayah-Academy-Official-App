/**
 * Une leçon jouée avec Bilal et Khadija, dans l'application : la même que le directeur a gardée (supports/<leçon>/lecon.ts), ouverte de la même façon
 * (moteur/ouverte.ts). Ici, seulement son entrée et sa sortie. Un fichier par leçon : application/lecons/<leçon>.ts dit laquelle.
 *
 * Adresse : /supports/<leçon>.html?ton=enfant&moment=Les%20bras&sombre=1        (tout est facultatif)
 *   ton      enfant et adolescent (tutoiement), ou adulte (vouvoiement)
 *   langue   en, ar, es ou pt ; sinon le français (moteur/mots.ts)
 *   moment   le chapitre du livre qu'on lisait, tel que le livre l'écrit : la leçon s'ouvre à cette étape
 *
 * Bilal et Khadija parlent français, anglais, espagnol ou portugais (voix/dites.py, voix/langues.py : web/supports/voix/), et tout se lit aussi dans leurs bulles. Une voix fabriquée ne dit jamais le Coran,
 * sa traduction, une invocation, le nom d'Allah ni une parole de la prière : ces phrases se lisent en silence, et l'arabe est dit par un vrai lecteur, chez
 * qui le publie. Aucune voix n'est dans ce fichier. Rien ne sort de la page, et rien n'y reste : ni progression, ni nom. Ce qu'elle dit à l'application : entree.js.
 */
import { LECON } from "lecon";
import { el } from "../moteur/base";
import { oublier } from "../moteur/memoire";
import { choisirLangue, dejaEcrit, enArabe, enFrancais, laLangue, manquants, traduireTable } from "../moteur/mots";
import { poserSalle } from "../moteur/ouverte";
import { passages, prendre } from "../moteur/passage";
import { PAROLES } from "../moteur/paroles";
import { ecritures } from "../moteur/polices";
import { Entieres, relierEntieres } from "../moteur/recitation";
import { LETTRES, type Ton } from "../moteur/scene";
import { lecteur, ParolesEntieres, Voix } from "../moteur/sons";
import type { Donnees, Support } from "../moteur/support";
import type { Replique, Troupe } from "../moteur/troupe";
import { Bruits, journal, Piste, reveiller } from "../moteur/voix";
import { LATIN } from "../supports/coran/pages";

/** `avant` : ce qu'il faut savoir avant de commencer ; `moments` : le chapitre du livre, tel qu'il l'écrit, et l'étape où la leçon s'ouvre. */
declare const LECON_DONNEES: { id: string; titre: string; avant: string | null; moments: Record<string, number>; repliques: Record<Ton, Record<string, Replique>>; /** Leurs voix, un fichier par âge (voix/dites.py) ; une phrase qui n'en a pas se lit. */ voix?: Record<Ton, { piste: Piste; poids: number }>; paroles: ParolesEntieres; sources: Voix["sources"]; bruits: Bruits; donnees: Donnees; /** La récitation des sourates de la leçon, ou d'un seul verset, chez qui la publie. */ recitation?: Entieres; verset?: ParolesEntieres };
/** L'entrée (entree.js) est déjà là : la couleur du haut, le retour, et ce que la page dit à l'application. */
declare const dire: (quoi: "arrivee" | "retour") => void;

const q = new URLSearchParams(location.search), ton = (["enfant", "adolescent", "adulte"].find((t) => t === q.get("ton")) ?? "adulte") as Ton, D = LECON_DONNEES, etape = D.moments[q.get("moment") ?? ""] ?? 0;
const ou = (nom: string) => document.querySelector<HTMLMetaElement>(`meta[name="${nom}"]`)!.content; lecteur.relierEntieres(D.paroles, ou("paroles"), D.sources); if (D.verset) lecteur.relierEntieres(D.verset, ou("recitation"), D.sources); void lecteur.preparer();
if (D.recitation) relierEntieres(D.recitation, ou("recitation"));
// Un iPhone n'ouvre le son qu'à la fin du toucher, un autre téléphone dès son début : on écoute les deux, avant le bouton.
for (const x of ["pointerdown", "touchend", "click", "keydown"]) document.addEventListener(x, reveiller, { capture: true });
oublier.add("paroles"); const S = poserSalle(D.donnees, D.bruits);

/** La première image : le nom de la leçon, ce qu'il faut savoir avant, et un seul bouton plein. Le toucher ouvre aussi le son : sans lui, un téléphone reste muet. */
const depart = async (L: Support, T: Troupe): Promise<{ simple: boolean }> => {
  const X = L as unknown as { premiere: () => void; boutons: (b: object[], classe: string) => { p: Promise<string>; oter: () => void } }, d = el("div", "depart"); T.mettre("bas"); X.premiere(); d.append(el("h1", "", D.titre)); if (D.avant) d.append(el("p", "", D.avant)); L.mains.append(d);
  const b = X.boutons([{ v: "va", t: "Commencer", ...(etape ? { sous: L.moments[etape] } : {}), ic: "joue" }, ...(L.simple ? [{ v: "paroles", t: L.simple, fort: false, ic: "liste" }] : [])], "bas depart-b"), r = await b.p; b.oter(); d.classList.add("part"); return { simple: r === "paroles" };
};
/** L'application lui donne sa place quand elle l'entend arriver : on ne dessine rien avant. */
const place = () => new Promise<void>((ok) => { const t0 = Date.now(), f = () => (window.innerHeight > 200 || Date.now() - t0 > 3000 ? ok() : void setTimeout(f, 30)); f(); });
/** Dans une autre langue : ce que Bilal et Khadija disent, les paroles, les lettres et le nom des sourates prennent leurs mots avant l'ouverture. */
const parler = async () => {
  const P = await choisirLangue(D.id); if (!P) return; for (const R of Object.values(D.repliques)) for (const r of Object.values(R)) { const x = P.dites[r.texte]; if (x) { r.fr = r.texte; r.texte = x; } else manquants.add(r.texte); }
  D.voix = P.voix as typeof D.voix; D.titre = P.dites[D.titre] ?? D.titre; if (D.avant) D.avant = P.dites[D.avant] ?? D.avant; dejaEcrit(D.titre, D.avant ?? ""); if (!enArabe()) for (const p of Object.values(PAROLES)) dejaEcrit(p.tr); traduireTable(PAROLES, ["tr", "fr", "quand", "nom"]); for (const p of Object.values(PAROLES)) dejaEcrit(p.fr); traduireTable(LETTRES, ["son", "mot"]); traduireTable(LATIN);
};
const ouvrir = () => S.ouvrir(D.id, LECON, ton, { repliques: D.repliques[ton], ...(D.voix?.[ton] ?? { piste: { fichier: "", repliques: {} }, poids: 0 }) }, { etape, avant: depart, finie: () => {}, quitter: () => dire("retour") });
document.addEventListener("keydown", (e) => { if (e.key === "Escape" && !e.defaultPrevented) dire("retour"); });
const langue = parler(); void ecritures(["Taha", "UthmanicHafs"], document.getElementById("attente")!, ton === "adulte").then(() => langue).then(place).then(ouvrir).then(() => window.focus());
/** Pour les essais (application/essai-lecon.js) : le robot des leçons s'en sert. */
(window as any).__lecon = { get lecon() { return S.lecon; }, get troupe() { return S.troupe; }, lecteur, journal, passages, prendre, manquants, laLangue, enFrancais };
