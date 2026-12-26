/**
 * La page que le directeur ouvre : la démonstration élève-enseignant, les quatre supports entiers, le studio du lecteur, son avis. Et
 * l'habillage d'une leçon ouverte : quitter, les étapes et les portes, le son. Dans l'application, seules la planche et la leçon serviront.
 */
import { SUPPORTS, NomSupport } from "../supports";
import { borne, el } from "./base";
import { Classe, poserClasse } from "./classe";
import { polices } from "./dessin";
import { poserDemo } from "./demo";
import { direct } from "./direct";
import { retenu } from "./memoire";
import { poserSalle } from "./ouverte";
import type { VoixLecon } from "./ouverte";
import type { Ton } from "./scene";
import { lecteur } from "./sons";
import type { Voix as VoixLecteur } from "./sons";
import { poserStudio, relierSons } from "./studio";
import { poserTrouvees } from "./trouvees";
import type { Demande, Donnees, Retour } from "./support";
import { Bruits, journal, reveiller, son } from "./voix";

declare const DONNEES: Donnees & { classe: Classe; lecteur: VoixLecteur; supports: Record<NomSupport, Partial<Record<Ton, VoixLecon>>>; bruits: Bruits | null };
const $ = (s: string) => document.querySelector(s) as HTMLElement, cle = "supports-vivants-2";
const memoire = { lire: (): Record<string, any> => { try { return JSON.parse(localStorage.getItem(cle) ?? "{}"); } catch { return {}; } }, ecrire: (o: Record<string, any>) => { try { localStorage.setItem(cle, JSON.stringify({ ...memoire.lire(), ...o })); } catch { /* sans mémoire, la page marche */ } } };

lecteur.relier(DONNEES.lecteur); document.addEventListener("pointerdown", () => { reveiller(); void lecteur.preparer(); }, { once: true, capture: true });

// ───────── La leçon ouverte (ouverte.ts) ─────────
let dernier: HTMLElement | null = null; const S = poserSalle(DONNEES, DONNEES.bruits);
const adresse = (h: string) => { try { history.replaceState(null, "", h); } catch { /* certains lecteurs l'interdisent : sans effet sur la leçon */ } };
/** Une leçon, ou seulement son texte (`simple`). Au Coran, on rouvre comme la dernière fois. */
const ouvrir = (id: NomSupport, ton: Ton, demande: Demande | null = null, fini: ((r: Retour) => void) | null = null, simple = id === "coran" && (ton === "adulte" || (!demande && retenu("coran-texte", false))), etape = 0) => {
  const d = DONNEES.supports[id][ton] ?? { repliques: {}, piste: { fichier: "", repliques: {} }, poids: 0 }; reveiller(); $("#accueil").inert = true; if (!demande) adresse(`#${id}-${ton}`);
  return S.ouvrir(id, SUPPORTS[id], ton, d, { demande, simple, etape, quitter: () => fermer(), finie: (r) => { if (fini) { fini(r); return; } const h = new Date(); memoire.ecrire({ [`${id}-${ton}`]: { jour: h.toDateString(), h: `${h.getHours()} h ${String(h.getMinutes()).padStart(2, "0")}`, r: r.renforcer } }); etats(); } });
};
const fermer = () => { S.fermer(); $("#accueil").inert = false; adresse(location.pathname + location.search); dernier?.focus({ preventScroll: true }); };
$("#quitter").addEventListener("click", fermer);
document.addEventListener("keydown", (e) => { if (e.key === "Escape" && !$("#salle").hidden && !e.defaultPrevented) fermer(); });

// ───────── Les quatre supports entiers : un ton, une porte ─────────
let ton: Ton = "enfant";
const etats = () => { const m = memoire.lire(); document.querySelectorAll<HTMLElement>("[data-ouvre]").forEach((b) => { const id = b.dataset.ouvre as NomSupport, x = m[`${id}-${ton}`], s = b.querySelector(".etat")!, la = SUPPORTS[id].tons.includes(ton) || id === "coran"; (b as HTMLButtonElement).disabled = !la; s.textContent = id === "coran" && ton === "adulte" ? "Seulement le texte" : x ? `Fait ${x.jour === new Date().toDateString() ? "aujourd'hui" : "l'autre jour"} à ${x.h}${x.r?.length ? `, à renforcer : ${x.r.join(" ")}` : ""}` : ""; }); };
document.querySelectorAll<HTMLButtonElement>("[data-ton-choix]").forEach((b) => b.addEventListener("click", () => { ton = b.dataset.tonChoix as Ton; document.querySelectorAll("[data-ton-choix]").forEach((x) => x.setAttribute("aria-pressed", String(x === b))); $("#portes").dataset.ton = ton; etats(); }));
document.querySelectorAll<HTMLButtonElement>("[data-ouvre]").forEach((b) => b.addEventListener("click", () => { dernier = b; void ouvrir(b.dataset.ouvre as NomSupport, ton); }));
document.querySelectorAll<HTMLButtonElement>("[data-essai]").forEach((b) => b.addEventListener("click", () => { dernier = b; void ouvrir("lettres", b.dataset.essai as Ton); }));
// Tout de suite au bon endroit : « support, ton, étape », ou « support, ton, texte ».
document.querySelectorAll<HTMLButtonElement>("[data-va]").forEach((b) => b.addEventListener("click", () => { dernier = b; const [id, t, ou] = b.dataset.va!.split(","), etape = Number(ou); void ouvrir(id as NomSupport, t as Ton, null, null, ou === "texte", etape || 0); }));
document.querySelectorAll<HTMLButtonElement>("[data-vers]").forEach((b) => b.addEventListener("click", () => document.getElementById(b.dataset.vers!)?.scrollIntoView({ behavior: "smooth" })));
etats();

// ───────── L'élève et l'enseignant, et le studio du lecteur ─────────
son.planche = true; void polices().then(() => { (window as any).__classe = poserClasse($("#classe"), DONNEES.classe, DONNEES.coran); poserDemo($("#demo"), DONNEES, (s, t, d, f) => { dernier = document.activeElement as HTMLElement; void ouvrir(s, t, d, f); }); poserTrouvees($("#trouvees"), DONNEES); poserStudio($("#studio"), DONNEES); });

// ───────── Son avis : gardé avec la page, relu par Claude ─────────
type Avis = { choix?: string; note?: string; le?: string };
const avis: Record<string, Avis> = {}; let db: any = null;
const peindre = (t: string) => { document.querySelectorAll<HTMLButtonElement>(`[data-avis="${t}"] [data-choix]`).forEach((b) => b.setAttribute("aria-pressed", String(avis[t]?.choix === b.dataset.choix))); const n = document.querySelector<HTMLTextAreaElement>(`#note-${t}`); if (n && document.activeElement !== n && avis[t]?.note != null) n.value = avis[t].note!; };
const garder = async (t: string, o: Avis) => { avis[t] = { ...avis[t], ...o, le: new Date().toISOString() }; peindre(t); const s = document.querySelector(`[data-dit="${t}"]`)!; if (!db) { memoire.ecrire({ avis }); s.textContent = "Gardé sur cet appareil seulement. Dites-le-moi aussi dans la conversation."; return; } s.textContent = "Un instant…"; try { await db.doc(`avis/${t}`).set(avis[t]); s.textContent = "Noté. Je le lirai."; } catch { memoire.ecrire({ avis }); s.textContent = "Pas enregistré : dites-le-moi dans la conversation."; } };
document.querySelectorAll<HTMLElement>("[data-avis]").forEach((z) => { const t = z.dataset.avis!; z.querySelectorAll<HTMLButtonElement>("[data-choix]").forEach((b) => b.addEventListener("click", () => void garder(t, { choix: b.dataset.choix }))); let m = 0; const n = z.querySelector("textarea")!; n.addEventListener("input", () => { clearTimeout(m); m = window.setTimeout(() => void garder(t, { note: n.value.slice(0, 1500) }), 900); }); });
void (async () => { try { const c = (window as any).claude; db = c?.use ? await c.use("db") : null; if (!db) { const depart = memoire.lire().avis ?? {}; Object.assign(avis, depart); Object.keys(avis).forEach(peindre); return; } direct.relier(db); void relierSons(db); db.collection("avis").onSnapshot((q: any) => { q.docs.forEach((d: any) => { avis[d.id] = { ...(d.data() ?? {}) }; peindre(d.id); }); }, () => {}); } catch { /* la page reste entière */ } })();
(window as any).__lecon = { ouvrir, fermer, direct, lecteur, journal, get lecon() { return S.lecon; }, get troupe() { return S.troupe; }, borne };
