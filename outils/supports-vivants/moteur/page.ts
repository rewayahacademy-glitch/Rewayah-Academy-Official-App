/**
 * La page que le directeur ouvre : la démonstration du cours à la maison, les trois leçons entières, son avis. Et l'habillage d'une leçon
 * ouverte : quitter, les huit étapes, le son. Dans l'application, seules la planche et la leçon serviront.
 */
import { borne, el } from "./base";
import { poserDemo } from "./demo";
import { Demande, Lecon, MOMENTS } from "./lecon";
import { LETTRES, Monde, Nom, Ton } from "./scene";
import { Plan, Replique, Troupe } from "./troupe";
import { Bruits, charger, chargerBruits, couper, Piste, reveiller, son } from "./voix";

type D = { tons: Record<Ton, { repliques: Record<string, Replique & { ar?: string }>; piste: Piste; poids: number }>; bruits: Bruits | null; fatiha: string[]; mot: string; verset: { fr: string; ref: string } };
declare const DONNEES: D;
const $ = (s: string) => document.querySelector(s) as HTMLElement;
const cle = "supports-vivants-e1-l02";
const memoire = { lire: (): Record<string, any> => { try { return JSON.parse(localStorage.getItem(cle) ?? "{}"); } catch { return {}; } }, ecrire: (o: Record<string, any>) => { try { localStorage.setItem(cle, JSON.stringify({ ...memoire.lire(), ...o })); } catch { /* sans mémoire, la page marche */ } } };

// ───────── La leçon ouverte ─────────
const salle = $("#salle"), scene = $("#scene"), barre = $("#moments"), attente = $("#attente");
let troupe: Troupe | null = null, lecon: Lecon | null = null, tonActif: Ton | null = null, ouvre = 0;
/** La place de chacun : la scène est carrée ; sur un grand écran, les personnages se tiennent de chaque côté. */
const plan = (): Plan => {
  const l = salle.clientWidth, h = salle.clientHeight, haut = 54, large = l >= 860 && l / h > 1.02;
  if (large) { const c = Math.min((h - haut) * 0.8, l * 0.5, 820), bh = Math.min(104, h - haut - c - 14); return { l, h, large, scene: { x: (l - c) / 2, y: haut + 4, c }, bulle: { y: haut + c + 10, h: bh, l: Math.min(720, l * 0.46) } }; }
  const c = Math.min(l, (h - haut) * (h < 620 ? 0.5 : 0.55)), bh = h < 620 ? 78 : 92; return { l, h, large, scene: { x: (l - c) / 2, y: haut, c }, bulle: { y: haut + c + 8, h: bh, l: Math.min(l - 24, 620) } };
};
const cadrer = () => { if (!lecon || !troupe) return; const p = plan(); troupe.plan = p; lecon.monde.cadrer(p.l, p.h, p.scene.x, p.scene.y, p.scene.c); const s = lecon.mains.style; s.left = `${p.scene.x}px`; s.top = `${p.scene.y}px`; s.width = `${p.scene.c}px`; s.height = `${p.scene.c}px`; s.setProperty("--u", `${p.scene.c / 100}px`); troupe.placer(true); };
new ResizeObserver(cadrer).observe(salle);

const adresse = (h: string) => { try { history.replaceState(null, "", h); } catch { /* certains lecteurs l'interdisent : sans effet sur la leçon */ } };
const ouvrir = async (ton: Ton, demande: Demande | null = null, fini: (() => void) | null = null) => {
  const tour = ++ouvre; reveiller(); fermer(false); son.planche = false; tonActif = ton; const d = DONNEES.tons[ton]; document.body.dataset.ton = ton; document.body.classList.add("dedans"); salle.hidden = false; attente.hidden = false; const j = $("#jauge"), pc = $("#pourcent"); j.style.transform = "scaleX(0.02)"; pc.textContent = "La leçon arrive…"; $("#accueil").inert = true;
  if (!demande && location.hash !== `#${ton}`) adresse(`#${ton}`);
  const [voix] = await Promise.all([d.piste.fichier ? charger(d.piste.fichier, d.poids, (k) => { if (tour === ouvre) { j.style.transform = `scaleX(${k})`; pc.textContent = `La leçon arrive… ${Math.round(k * 100)} %`; } }) : Promise.resolve(false), DONNEES.bruits ? chargerBruits(DONNEES.bruits) : Promise.resolve(false), document.fonts.load("40px UthmanicHafs", "ب").catch(() => {})]);
  if (tour !== ouvre) return; attente.hidden = true; $("#sans-voix").hidden = voix;
  troupe = new Troupe($("#troupe")); troupe.repliques = d.repliques; troupe.piste = d.piste; lecon = new Lecon($("#mains"), ton, troupe, DONNEES); lecon.demande = demande; lecon.monde = new Monde(scene, ton); lecon.monde.auDoigt = (_, e) => troupe?.suivre(e ? { x: e.x - salle.getBoundingClientRect().left, y: e.y - salle.getBoundingClientRect().top } : null);
  barre.textContent = ""; MOMENTS.forEach((n, i) => { const b = el("button", "moment"); b.type = "button"; b.title = n; b.setAttribute("aria-label", `Étape ${i + 1} : ${n}`); if (demande && !demande.etapes.includes(i)) { b.disabled = true; b.classList.add("hors"); } b.addEventListener("click", () => { reveiller(); void lecon?.aller(i); }); barre.append(b); });
  lecon.quandMoment = (i) => { [...barre.children].forEach((b, k) => { b.classList.toggle("ici", k === i); b.classList.toggle("vu", k < i); }); $("#nom-moment").textContent = MOMENTS[i]; };
  lecon.finie = ({ renforcer }) => { if (fini) { fini(); return; } const h = new Date(); memoire.ecrire({ [ton]: { jour: h.toDateString(), h: `${h.getHours()} h ${String(h.getMinutes()).padStart(2, "0")}`, r: renforcer } }); etats(); }; lecon.quitter = () => fermer(true);
  cadrer(); troupe.cadre = "sortis"; troupe.placer(true); await new Promise((r) => setTimeout(r, 120)); if (tour === ouvre) void lecon.aller(demande?.etapes[0] ?? 0);
};
const fermer = (retour: boolean) => { lecon?.arreter(); lecon = null; $("#troupe").textContent = ""; troupe = null; if (!retour) return; ouvre++; son.planche = true; salle.hidden = true; document.body.classList.remove("dedans"); $("#accueil").inert = false; adresse(location.pathname + location.search); if (tonActif) ($(`[data-ouvre="${tonActif}"]`) as HTMLButtonElement | null)?.focus({ preventScroll: true }); };
salle.addEventListener("pointerdown", (e) => { if ((e.target as HTMLElement).closest("button")) return; const r = salle.getBoundingClientRect(); troupe?.toucher({ x: e.clientX - r.left, y: e.clientY - r.top }); });
$("#quitter").addEventListener("click", () => fermer(true));
const boutonSon = $("#son"); boutonSon.addEventListener("click", () => { reveiller(); couper(!son.coupe); boutonSon.setAttribute("aria-pressed", String(son.coupe)); boutonSon.classList.toggle("coupe", son.coupe); });
document.addEventListener("keydown", (e) => { if (e.key === "Escape" && !salle.hidden) fermer(true); });
document.querySelectorAll<HTMLButtonElement>("[data-ouvre]").forEach((b) => b.addEventListener("click", () => void ouvrir(b.dataset.ouvre as Ton)));

// ───────── Du cours à la maison ─────────
son.planche = true; void document.fonts.load("40px UthmanicHafs", "ب").catch(() => {}).then(() => poserDemo($("#demo"), (t, d, f) => void ouvrir(t, d, f), DONNEES.mot));
document.querySelectorAll<HTMLButtonElement>("#banque button").forEach((b) => b.addEventListener("click", () => { document.querySelectorAll("#banque .choisi").forEach((x) => x.classList.remove("choisi")); b.classList.add("choisi"); $("#banque-dit").textContent = b.dataset.dit!; }));

// ───────── L'état de chaque version, écrit sur sa carte ─────────
const etats = () => { const m = memoire.lire(); (["enfant", "adolescent", "adulte"] as Ton[]).forEach((t) => { const x = m[t], s = document.querySelector(`[data-etat="${t}"]`); if (!s) return; s.textContent = x ? `Leçon faite ${x.jour === new Date().toDateString() ? "aujourd'hui" : "l'autre jour"} à ${x.h}${x.r?.length ? ` · à renforcer : ${x.r.map((n: Nom) => LETTRES[n].ar).join(" ")}` : ""}` : ""; }); };
etats();

// ───────── Son choix : gardé avec la page, relu par Claude ─────────
type Avis = { choix?: string; note?: string; le?: string };
const avis: Record<string, Avis> = {}; let db: any = null;
const peindre = (t: string) => { document.querySelectorAll<HTMLButtonElement>(`[data-avis="${t}"] [data-choix]`).forEach((b) => b.setAttribute("aria-pressed", String(avis[t]?.choix === b.dataset.choix))); const n = document.querySelector<HTMLTextAreaElement>(`#note-${t}`); if (n && document.activeElement !== n && avis[t]?.note != null) n.value = avis[t].note!; };
const garder = async (t: string, o: Avis) => { avis[t] = { ...avis[t], ...o, le: new Date().toISOString() }; peindre(t); const s = document.querySelector(`[data-dit="${t}"]`)!; if (!db) { memoire.ecrire({ avis }); s.textContent = "Gardé sur cet appareil seulement. Dites-le-moi aussi dans la conversation."; return; } s.textContent = "Un instant…"; try { await db.doc(`avis/${t}`).set(avis[t]); s.textContent = "Noté. Je le lirai."; } catch { memoire.ecrire({ avis }); s.textContent = "Pas enregistré : dites-le-moi dans la conversation."; } };
document.querySelectorAll<HTMLElement>("[data-avis]").forEach((z) => { const t = z.dataset.avis!; z.querySelectorAll<HTMLButtonElement>("[data-choix]").forEach((b) => b.addEventListener("click", () => void garder(t, { choix: b.dataset.choix }))); let m = 0; const n = z.querySelector("textarea")!; n.addEventListener("input", () => { clearTimeout(m); m = window.setTimeout(() => void garder(t, { note: n.value.slice(0, 1500) }), 900); }); });
void (async () => { try { const c = (window as any).claude; db = c?.use ? await c.use("db") : null; const depart = memoire.lire().avis ?? {}; if (!db) { Object.assign(avis, depart); Object.keys(avis).forEach(peindre); return; } db.collection("avis").onSnapshot((q: any) => { q.docs.forEach((d: any) => { avis[d.id] = { ...(d.data() ?? {}) }; peindre(d.id); }); }, () => {}); } catch { /* la page reste entière */ } })();

// On peut ouvrir une version directement (#enfant, #adolescent, #adulte) : il faut quand même un toucher, pour le son.
const direct = location.hash.slice(1); if (["enfant", "adolescent", "adulte"].includes(direct)) document.querySelector(`[data-ouvre="${direct}"]`)?.classList.add("appel");
(window as any).__lecon = { ouvrir, fermer, get lecon() { return lecon; }, get troupe() { return troupe; }, borne };
