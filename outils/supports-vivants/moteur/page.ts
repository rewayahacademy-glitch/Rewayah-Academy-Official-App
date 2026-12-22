/**
 * La page que le directeur ouvre : la démonstration élève-enseignant, les quatre supports entiers, le studio du lecteur, son avis. Et
 * l'habillage d'une leçon ouverte : quitter, les étapes et les portes, le son. Dans l'application, seules la planche et la leçon serviront.
 */
import { SUPPORTS, NomSupport } from "../supports";
import { Coran } from "../supports/coran/lecon";
import { borne, el } from "./base";
import { poserDemo } from "./demo";
import { direct } from "./direct";
import { Monde, Ton } from "./scene";
import { lecteur } from "./sons";
import type { Voix as VoixLecteur } from "./sons";
import { poserStudio, relierSons } from "./studio";
import { poserTrouvees } from "./trouvees";
import type { Demande, Donnees, Retour, Support } from "./support";
import { Plan, Replique, Troupe } from "./troupe";
import { Bruits, charger, chargerBruits, couper, journal, Piste, reveiller, son } from "./voix";

type Voix = { repliques: Record<string, Replique>; piste: Piste; poids: number };
declare const DONNEES: Donnees & { lecteur: VoixLecteur; supports: Record<NomSupport, Partial<Record<Ton, Voix>>>; bruits: Bruits | null };
const $ = (s: string) => document.querySelector(s) as HTMLElement, cle = "supports-vivants-2";
const memoire = { lire: (): Record<string, any> => { try { return JSON.parse(localStorage.getItem(cle) ?? "{}"); } catch { return {}; } }, ecrire: (o: Record<string, any>) => { try { localStorage.setItem(cle, JSON.stringify({ ...memoire.lire(), ...o })); } catch { /* sans mémoire, la page marche */ } } };

lecteur.relier(DONNEES.lecteur); document.addEventListener("pointerdown", () => { reveiller(); void lecteur.preparer(); }, { once: true, capture: true });

// ───────── La leçon ouverte ─────────
const salle = $("#salle"), scene = $("#scene"), barre = $("#moments"), attente = $("#attente");
let troupe: Troupe | null = null, lecon: Support | null = null, ouvre = 0, dernier: HTMLElement | null = null;
/** La place de chacun : la scène est carrée ; sur un grand écran, les personnages se tiennent de chaque côté. */
const plan = (): Plan => {
  const l = salle.clientWidth, h = salle.clientHeight, haut = 54, large = l >= 860 && l / h > 1.02;
  if (large) { const c = Math.min((h - haut) * 0.8, l * 0.5, 820), bh = Math.min(104, h - haut - c - 14); return { l, h, large, scene: { x: (l - c) / 2, y: haut + 4, c }, bulle: { y: haut + c + 10, h: bh, l: Math.min(720, l * 0.46) } }; }
  const c = Math.min(l, (h - haut) * (h < 620 ? 0.5 : 0.55)), bh = h < 620 ? 78 : 92; return { l, h, large, scene: { x: (l - c) / 2, y: haut, c }, bulle: { y: haut + c + 8, h: bh, l: Math.min(l - 24, 620) } };
};
const cadrer = () => { if (!lecon || !troupe) return; const p = plan(); troupe.plan = p; lecon.monde.cadrer(p.l, p.h, p.scene.x, p.scene.y, p.scene.c); const s = lecon.mains.style; s.left = `${p.scene.x}px`; s.top = `${p.scene.y}px`; s.width = `${p.scene.c}px`; s.height = `${p.scene.c}px`; s.setProperty("--u", `${p.scene.c / 100}px`); troupe.placer(true); };
new ResizeObserver(cadrer).observe(salle);
const adresse = (h: string) => { try { history.replaceState(null, "", h); } catch { /* certains lecteurs l'interdisent : sans effet sur la leçon */ } };

/** Les étapes en haut : un trait par étape, une petite porte là où un objectif attend. Beaucoup de pages : un seul mot, « page 3 sur 29 ». */
const poserBarre = () => {
  const L = lecon!, D = L.demande, M = L.moments; barre.textContent = ""; barre.classList.toggle("texte", M.length > 14); if (M.length > 14) { barre.append(el("span", "ou")); return; }
  M.forEach((n, i) => { const b = el("button", `moment ${L.buts.some((x) => x.etape === i) ? "but" : ""}`); b.type = "button"; b.title = n; b.setAttribute("aria-label", `Étape ${i + 1} : ${n}`); if (D && !D.etapes.includes(i)) { b.disabled = true; b.classList.add("hors"); } b.addEventListener("click", () => { reveiller(); void lecon?.aller(i); }); barre.append(b); });
};
const ouvrir = async (id: NomSupport, ton: Ton, demande: Demande | null = null, fini: ((r: Retour) => void) | null = null) => {
  const tour = ++ouvre, F = SUPPORTS[id], d = DONNEES.supports[id][ton]!; reveiller(); fermer(false); son.planche = false; document.body.dataset.ton = ton; document.body.dataset.support = id; document.body.classList.add("dedans"); salle.hidden = false; attente.hidden = false; const j = $("#jauge"), pc = $("#pourcent"); j.style.transform = "scaleX(0.02)"; pc.textContent = "La leçon arrive…"; $("#accueil").inert = true; if (!demande) adresse(`#${id}-${ton}`);
  const [voix] = await Promise.all([d.piste.fichier ? charger(d.piste.fichier, d.poids, (k) => { if (tour === ouvre) { j.style.transform = `scaleX(${k})`; pc.textContent = `La leçon arrive… ${Math.round(k * 100)} %`; } }) : Promise.resolve(false), DONNEES.bruits ? chargerBruits(DONNEES.bruits) : Promise.resolve(false), lecteur.preparer(), document.fonts.load("40px UthmanicHafs", "ب").catch(() => {})]);
  if (tour !== ouvre) return; attente.hidden = true; $("#sans-voix").hidden = voix;
  troupe = new Troupe($("#troupe")); troupe.repliques = d.repliques; troupe.piste = d.piste; lecon = F.creer($("#mains"), ton, troupe, DONNEES, !!demande); lecon.demande = demande; lecon.monde = new Monde(scene, ton, F.decor); lecon.monde.auDoigt = (_, e) => troupe?.suivre(e ? { x: e.x - salle.getBoundingClientRect().left, y: e.y - salle.getBoundingClientRect().top } : null);
  const L = lecon; if (L instanceof Coran) L.refaire = poserBarre; poserBarre();
  L.quandMoment = (i) => { [...barre.children].forEach((b, k) => { b.classList.toggle("ici", k === i); b.classList.toggle("vu", k < i); }); const o = barre.querySelector(".ou"); if (o) o.textContent = `Page ${i + 1} sur ${L.moments.length}`; $("#nom-moment").textContent = L.moments[i] ?? ""; };
  L.quandBut = (A) => [...barre.children].forEach((b, k) => b.classList.toggle("atteint", L.buts.some((x, n) => x.etape === k && A.has(n)) && L.buts.every((x, n) => x.etape !== k || A.has(n))));
  L.finie = (r) => { if (fini) { fini(r); return; } const h = new Date(); memoire.ecrire({ [`${id}-${ton}`]: { jour: h.toDateString(), h: `${h.getHours()} h ${String(h.getMinutes()).padStart(2, "0")}`, r: r.renforcer } }); etats(); }; L.quitter = () => fermer(true);
  cadrer(); troupe.cadre = "sortis"; troupe.placer(true); await new Promise((r) => setTimeout(r, 120)); if (tour === ouvre) void L.aller(demande?.etapes[0] ?? 0);
};
const fermer = (retour: boolean) => { lecon?.arreter(); lecon = null; troupe?.fermer(); $("#troupe").textContent = ""; troupe = null; if (!retour) return; ouvre++; son.planche = true; salle.hidden = true; document.body.classList.remove("dedans"); $("#accueil").inert = false; adresse(location.pathname + location.search); dernier?.focus({ preventScroll: true }); };
salle.addEventListener("pointerdown", (e) => { if ((e.target as HTMLElement).closest("button")) return; const r = salle.getBoundingClientRect(); troupe?.toucher({ x: e.clientX - r.left, y: e.clientY - r.top }); });
$("#quitter").addEventListener("click", () => fermer(true));
const boutonSon = $("#son"); boutonSon.addEventListener("click", () => { reveiller(); couper(!son.coupe); boutonSon.setAttribute("aria-pressed", String(son.coupe)); boutonSon.classList.toggle("coupe", son.coupe); });
document.addEventListener("keydown", (e) => { if (e.key === "Escape" && !salle.hidden) fermer(true); });

// ───────── Les quatre supports entiers : un ton, une porte ─────────
let ton: Ton = "enfant";
const etats = () => { const m = memoire.lire(); document.querySelectorAll<HTMLElement>("[data-ouvre]").forEach((b) => { const id = b.dataset.ouvre as NomSupport, x = m[`${id}-${ton}`], s = b.querySelector(".etat")!, la = SUPPORTS[id].tons.includes(ton); (b as HTMLButtonElement).disabled = !la; s.textContent = !la ? "Enfants et adolescents" : x ? `Fait ${x.jour === new Date().toDateString() ? "aujourd'hui" : "l'autre jour"} à ${x.h}${x.r?.length ? `, à renforcer : ${x.r.join(" ")}` : ""}` : ""; }); };
document.querySelectorAll<HTMLButtonElement>("[data-ton-choix]").forEach((b) => b.addEventListener("click", () => { ton = b.dataset.tonChoix as Ton; document.querySelectorAll("[data-ton-choix]").forEach((x) => x.setAttribute("aria-pressed", String(x === b))); $("#portes").dataset.ton = ton; etats(); }));
document.querySelectorAll<HTMLButtonElement>("[data-ouvre]").forEach((b) => b.addEventListener("click", () => { dernier = b; void ouvrir(b.dataset.ouvre as NomSupport, ton); }));
document.querySelectorAll<HTMLButtonElement>("[data-essai]").forEach((b) => b.addEventListener("click", () => { dernier = b; void ouvrir("lettres", b.dataset.essai as Ton); }));
etats();

// ───────── L'élève et l'enseignant, et le studio du lecteur ─────────
son.planche = true; void document.fonts.load("40px UthmanicHafs", "ب").catch(() => {}).then(() => { poserDemo($("#demo"), DONNEES, (s, t, d, f) => { dernier = document.activeElement as HTMLElement; void ouvrir(s, t, d, f); }); poserTrouvees($("#trouvees"), DONNEES); poserStudio($("#studio"), DONNEES); });

// ───────── Son avis : gardé avec la page, relu par Claude ─────────
type Avis = { choix?: string; note?: string; le?: string };
const avis: Record<string, Avis> = {}; let db: any = null;
const peindre = (t: string) => { document.querySelectorAll<HTMLButtonElement>(`[data-avis="${t}"] [data-choix]`).forEach((b) => b.setAttribute("aria-pressed", String(avis[t]?.choix === b.dataset.choix))); const n = document.querySelector<HTMLTextAreaElement>(`#note-${t}`); if (n && document.activeElement !== n && avis[t]?.note != null) n.value = avis[t].note!; };
const garder = async (t: string, o: Avis) => { avis[t] = { ...avis[t], ...o, le: new Date().toISOString() }; peindre(t); const s = document.querySelector(`[data-dit="${t}"]`)!; if (!db) { memoire.ecrire({ avis }); s.textContent = "Gardé sur cet appareil seulement. Dites-le-moi aussi dans la conversation."; return; } s.textContent = "Un instant…"; try { await db.doc(`avis/${t}`).set(avis[t]); s.textContent = "Noté. Je le lirai."; } catch { memoire.ecrire({ avis }); s.textContent = "Pas enregistré : dites-le-moi dans la conversation."; } };
document.querySelectorAll<HTMLElement>("[data-avis]").forEach((z) => { const t = z.dataset.avis!; z.querySelectorAll<HTMLButtonElement>("[data-choix]").forEach((b) => b.addEventListener("click", () => void garder(t, { choix: b.dataset.choix }))); let m = 0; const n = z.querySelector("textarea")!; n.addEventListener("input", () => { clearTimeout(m); m = window.setTimeout(() => void garder(t, { note: n.value.slice(0, 1500) }), 900); }); });
void (async () => { try { const c = (window as any).claude; db = c?.use ? await c.use("db") : null; if (!db) { const depart = memoire.lire().avis ?? {}; Object.assign(avis, depart); Object.keys(avis).forEach(peindre); return; } direct.relier(db); void relierSons(db); db.collection("avis").onSnapshot((q: any) => { q.docs.forEach((d: any) => { avis[d.id] = { ...(d.data() ?? {}) }; peindre(d.id); }); }, () => {}); } catch { /* la page reste entière */ } })();
(window as any).__lecon = { ouvrir, fermer, direct, lecteur, journal, get lecon() { return lecon; }, get troupe() { return troupe; }, borne };
