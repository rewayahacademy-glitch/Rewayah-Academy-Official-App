/**
 * La page que le directeur ouvre : la démonstration élève-enseignant, les quatre supports entiers, le studio du lecteur, son avis. Et
 * l'habillage d'une leçon ouverte : quitter, les étapes et les portes, le son. Dans l'application, seules la planche et la leçon serviront.
 */
import { SUPPORTS, NomSupport } from "../supports";
import { Coran } from "../supports/coran/lecon";
import { borne, el } from "./base";
import { Classe, poserClasse } from "./classe";
import { poserDemo } from "./demo";
import { direct } from "./direct";
import { icone } from "./icones";
import { retenu } from "./memoire";
import { Monde, Ton } from "./scene";
import { lecteur } from "./sons";
import type { Voix as VoixLecteur } from "./sons";
import { poserStudio, relierSons } from "./studio";
import { poserTrouvees } from "./trouvees";
import type { Demande, Donnees, Retour, Support } from "./support";
import { Plan, Replique, Troupe } from "./troupe";
import { Bruits, charger, chargerBruits, couper, journal, Piste, reveiller, son } from "./voix";

type Voix = { repliques: Record<string, Replique>; piste: Piste; poids: number };
declare const DONNEES: Donnees & { classe: Classe; lecteur: VoixLecteur; supports: Record<NomSupport, Partial<Record<Ton, Voix>>>; bruits: Bruits | null };
const $ = (s: string) => document.querySelector(s) as HTMLElement, cle = "supports-vivants-2";
const memoire = { lire: (): Record<string, any> => { try { return JSON.parse(localStorage.getItem(cle) ?? "{}"); } catch { return {}; } }, ecrire: (o: Record<string, any>) => { try { localStorage.setItem(cle, JSON.stringify({ ...memoire.lire(), ...o })); } catch { /* sans mémoire, la page marche */ } } };

lecteur.relier(DONNEES.lecteur); document.addEventListener("pointerdown", () => { reveiller(); void lecteur.preparer(); }, { once: true, capture: true });

// ───────── La leçon ouverte ─────────
const salle = $("#salle"), scene = $("#scene"), barre = $("#moments"), attente = $("#attente");
let troupe: Troupe | null = null, lecon: Support | null = null, ouvre = 0, dernier: HTMLElement | null = null;
/**
 * La place de chacun : la scène est carrée ; sur un grand écran, et sur un téléphone couché, les personnages se tiennent de chaque côté. Quand une
 * carte s'ouvre (une parole à apprendre, une page du Coran), elle prend plus de hauteur et les personnages se font petits ; ils sortent s'il n'y a pas la place.
 */
const plan = (): Plan => {
  const l = salle.clientWidth, h = salle.clientHeight, haut = 54, couche = l / h > 1.3 && h < 520, large = couche || (l >= 860 && l / h > 1.02), vue = lecon?.vue ?? "scene";
  if (large) {
    const c = couche ? h - haut - 58 : Math.min((h - haut) * 0.8, l * 0.5, 820), bh = couche ? 48 : Math.min(104, h - haut - c - 14); if (vue === "scene") return { l, h, large, scene: { x: (l - c) / 2, y: haut + 4, c }, bulle: { y: haut + c + (couche ? 6 : 10), h: bh, l: Math.min(720, l * 0.46) } };
    const bas = couche ? 40 : 62; return { l, h, large, sans: couche || vue === "plein", scene: { x: (l - c) / 2, y: haut + 4, c }, carte: { l: couche ? Math.min(l * 0.94, 860) : Math.min(l * (vue === "plein" ? 0.86 : 0.5), 760), h: h - haut - bas - 14 }, bulle: { y: h - bas - 4, h: bas, l: Math.min(720, l * 0.5) } };
  }
  const c = Math.min(l, (h - haut) * (h < 620 ? 0.5 : 0.55)), bh = h < 620 ? 78 : 92; if (vue === "scene") return { l, h, large, scene: { x: (l - c) / 2, y: haut, c }, bulle: { y: haut + c + 8, h: bh, l: Math.min(l - 24, 620) } };
  const amis = vue === "carte" && h >= 730 ? Math.min(230, h * 0.2) : 0, bas = vue === "carte" ? 70 : 60, z = h - haut - bas - 12 - amis; return { l, h, large, sans: !amis, scene: { x: (l - c) / 2, y: haut, c }, carte: { l: Math.min(l, 640), h: z }, bulle: { y: haut + z + 6, h: bas, l: Math.min(l - 24, 620) } };
};
const cadrer = (doux = false) => {
  if (!lecon || !troupe) return; document.body.dataset.vue = lecon.vue; const p = plan(), z = p.carte ?? { l: p.scene.c, h: p.scene.c }; troupe.plan = p; lecon.monde.cadrer(p.l, p.h, p.scene.x, p.scene.y, p.scene.c); const s = lecon.mains.style; s.left = `${(p.l - z.l) / 2}px`; s.top = `${p.carte ? 56 : p.scene.y}px`; s.width = `${z.l}px`; s.height = `${z.h}px`; s.setProperty("--u", `${(p.carte ? Math.min(z.l, z.h * 0.86, 620) : p.scene.c) / 100}px`); troupe.placer(!doux);
};
new ResizeObserver(() => cadrer()).observe(salle);
const adresse = (h: string) => { try { history.replaceState(null, "", h); } catch { /* certains lecteurs l'interdisent : sans effet sur la leçon */ } };

/** Les étapes en haut : un trait par étape, une petite porte là où un objectif attend. Le Coran : la page, et de quoi passer à la suivante (à gauche, comme dans le livre). */
const poserBarre = () => {
  const L = lecon!, D = L.demande, M = L.moments, seul = L.seul; barre.textContent = ""; barre.className = ""; if (seul) { if (L.titre) barre.append(L.titre); barre.classList.add("texte"); }
  else if (L instanceof Coran && L.sourate) {
    barre.classList.add("texte"); const fleche = (d: 1 | -1) => { const b = el("button", "fleche"); b.type = "button"; b.setAttribute("aria-label", d > 0 ? "Page suivante" : "Page d'avant"); b.innerHTML = icone(d > 0 ? "gauche" : "droite"); b.addEventListener("click", () => { const i = L.i + d; reveiller(); if (i >= 0 && i < M.length && (!D || D.etapes.includes(i))) void L.aller(i); }); return b; }; barre.append(fleche(1), el("span", "ou"), fleche(-1));
  } else if (M.length > 1) M.forEach((n, i) => { const b = el("button", `moment ${L.buts.some((x) => x.etape === i) ? "but" : ""}`); b.type = "button"; b.title = n; b.setAttribute("aria-label", `Étape ${i + 1} : ${n}`); if (D && !D.etapes.includes(i)) { b.disabled = true; b.classList.add("hors"); } b.addEventListener("click", () => { reveiller(); void lecon?.aller(i); }); barre.append(b); });
  // D'une façon à l'autre : avec Bilal et Khadija, ou seulement le texte (les paroles).
  const s = $("#simple"), jeu = !(L instanceof Coran && L.ton === "adulte"); s.hidden = !L.simple || !jeu; s.innerHTML = icone(seul ? "duo" : L instanceof Coran ? "texte" : "liste"); const t = seul ? "Avec Bilal et Khadija" : L.simple ?? ""; s.title = t; s.setAttribute("aria-label", t); $("#reglages").hidden = !L.reglages; $("#reglages").innerHTML = icone("reglages");
};
/** Où l'on en est, dans la barre du haut. */
const situer = (i: number) => { const L = lecon; if (!L || L.seul) return; [...barre.children].forEach((b, k) => { b.classList.toggle("ici", k === i); b.classList.toggle("vu", k < i); }); const o = barre.querySelector(".ou"); if (o) o.textContent = `Page ${i + 1} sur ${L.moments.length}`; $("#nom-moment").textContent = L.moments[i] ?? ""; };
$("#simple").addEventListener("click", () => { reveiller(); lecon?.basculer(); }); $("#reglages").addEventListener("click", () => lecon?.reglages?.());
/** Une leçon, ou seulement son texte (`simple`). Au Coran, on rouvre comme la dernière fois. */
const ouvrir = async (id: NomSupport, ton: Ton, demande: Demande | null = null, fini: ((r: Retour) => void) | null = null, simple = id === "coran" && (ton === "adulte" || (!demande && retenu("coran-texte", false))), etape = 0) => {
  const tour = ++ouvre, F = SUPPORTS[id], d = DONNEES.supports[id][ton] ?? { repliques: {}, piste: { fichier: "", repliques: {} }, poids: 0 }; reveiller(); fermer(false); son.planche = false; document.body.dataset.ton = ton; document.body.dataset.support = id; document.body.classList.add("dedans"); salle.hidden = false; attente.hidden = false; const j = $("#jauge"), pc = $("#pourcent"); j.style.transform = "scaleX(0.02)"; pc.textContent = "La leçon arrive…"; $("#accueil").inert = true; if (!demande) adresse(`#${id}-${ton}`);
  const [voix] = await Promise.all([d.piste.fichier ? charger(d.piste.fichier, d.poids, (k) => { if (tour === ouvre) { j.style.transform = `scaleX(${k})`; pc.textContent = `La leçon arrive… ${Math.round(k * 100)} %`; } }) : Promise.resolve(false), DONNEES.bruits ? chargerBruits(DONNEES.bruits) : Promise.resolve(false), lecteur.preparer(), document.fonts.load("40px UthmanicHafs", "ب").catch(() => {})]);
  if (tour !== ouvre) return; attente.hidden = true; $("#sans-voix").hidden = voix || simple;
  troupe = new Troupe($("#troupe")); troupe.repliques = d.repliques; troupe.piste = d.piste; lecon = F.creer($("#mains"), ton, troupe, DONNEES, !!demande); lecon.demande = demande; lecon.monde = new Monde(scene, ton, F.decor); lecon.monde.auDoigt = (_, e) => troupe?.suivre(e ? { x: e.x - salle.getBoundingClientRect().left, y: e.y - salle.getBoundingClientRect().top } : null);
  const L = lecon; if (L instanceof Coran) L.refaire = poserBarre; L.recadrer = cadrer; L.quandSeul = () => { poserBarre(); if (!L.seul) situer(L.i); }; poserBarre();
  L.quandMoment = situer;
  L.quandBut = (A) => [...barre.children].forEach((b, k) => b.classList.toggle("atteint", L.buts.some((x, n) => x.etape === k && A.has(n)) && L.buts.every((x, n) => x.etape !== k || A.has(n))));
  L.finie = (r) => { if (fini) { fini(r); return; } const h = new Date(); memoire.ecrire({ [`${id}-${ton}`]: { jour: h.toDateString(), h: `${h.getHours()} h ${String(h.getMinutes()).padStart(2, "0")}`, r: r.renforcer } }); etats(); }; L.quitter = () => fermer(true);
  cadrer(); troupe.cadre = "sortis"; troupe.placer(true); await new Promise((r) => setTimeout(r, 120)); if (tour !== ouvre) return; if (simple) void L.sansGestes(); else void L.aller(demande?.etapes[0] ?? etape);
};
const fermer = (retour: boolean) => { lecon?.arreter(); lecon = null; troupe?.fermer(); $("#troupe").textContent = ""; troupe = null; if (!retour) return; ouvre++; son.planche = true; salle.hidden = true; document.body.classList.remove("dedans"); $("#accueil").inert = false; adresse(location.pathname + location.search); dernier?.focus({ preventScroll: true }); };
salle.addEventListener("pointerdown", (e) => { if ((e.target as HTMLElement).closest("button")) return; const r = salle.getBoundingClientRect(); troupe?.toucher({ x: e.clientX - r.left, y: e.clientY - r.top }); });
$("#quitter").addEventListener("click", () => fermer(true));
const boutonSon = $("#son"); boutonSon.addEventListener("click", () => { reveiller(); couper(!son.coupe); boutonSon.setAttribute("aria-pressed", String(son.coupe)); boutonSon.classList.toggle("coupe", son.coupe); });
document.addEventListener("keydown", (e) => { if (e.key === "Escape" && !salle.hidden && !e.defaultPrevented) fermer(true); });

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
son.planche = true; void document.fonts.load("40px UthmanicHafs", "ب").catch(() => {}).then(() => { (window as any).__classe = poserClasse($("#classe"), DONNEES.classe, DONNEES.coran); poserDemo($("#demo"), DONNEES, (s, t, d, f) => { dernier = document.activeElement as HTMLElement; void ouvrir(s, t, d, f); }); poserTrouvees($("#trouvees"), DONNEES); poserStudio($("#studio"), DONNEES); });

// ───────── Son avis : gardé avec la page, relu par Claude ─────────
type Avis = { choix?: string; note?: string; le?: string };
const avis: Record<string, Avis> = {}; let db: any = null;
const peindre = (t: string) => { document.querySelectorAll<HTMLButtonElement>(`[data-avis="${t}"] [data-choix]`).forEach((b) => b.setAttribute("aria-pressed", String(avis[t]?.choix === b.dataset.choix))); const n = document.querySelector<HTMLTextAreaElement>(`#note-${t}`); if (n && document.activeElement !== n && avis[t]?.note != null) n.value = avis[t].note!; };
const garder = async (t: string, o: Avis) => { avis[t] = { ...avis[t], ...o, le: new Date().toISOString() }; peindre(t); const s = document.querySelector(`[data-dit="${t}"]`)!; if (!db) { memoire.ecrire({ avis }); s.textContent = "Gardé sur cet appareil seulement. Dites-le-moi aussi dans la conversation."; return; } s.textContent = "Un instant…"; try { await db.doc(`avis/${t}`).set(avis[t]); s.textContent = "Noté. Je le lirai."; } catch { memoire.ecrire({ avis }); s.textContent = "Pas enregistré : dites-le-moi dans la conversation."; } };
document.querySelectorAll<HTMLElement>("[data-avis]").forEach((z) => { const t = z.dataset.avis!; z.querySelectorAll<HTMLButtonElement>("[data-choix]").forEach((b) => b.addEventListener("click", () => void garder(t, { choix: b.dataset.choix }))); let m = 0; const n = z.querySelector("textarea")!; n.addEventListener("input", () => { clearTimeout(m); m = window.setTimeout(() => void garder(t, { note: n.value.slice(0, 1500) }), 900); }); });
void (async () => { try { const c = (window as any).claude; db = c?.use ? await c.use("db") : null; if (!db) { const depart = memoire.lire().avis ?? {}; Object.assign(avis, depart); Object.keys(avis).forEach(peindre); return; } direct.relier(db); void relierSons(db); db.collection("avis").onSnapshot((q: any) => { q.docs.forEach((d: any) => { avis[d.id] = { ...(d.data() ?? {}) }; peindre(d.id); }); }, () => {}); } catch { /* la page reste entière */ } })();
(window as any).__lecon = { ouvrir, fermer, direct, lecteur, journal, get lecon() { return lecon; }, get troupe() { return troupe; }, borne };
