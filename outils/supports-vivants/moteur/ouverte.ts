/**
 * Une leçon ouverte : sa place à l'écran, sa barre d'étapes, ses personnages, le son, et ce qui la ferme. La page que le directeur ouvre (page.ts) et les
 * pages que l'application sert (application/lecon.ts) l'ouvrent de la même façon : une correction ici vaut pour les deux.
 *
 * Elle attend dans la page : #salle, #scene, #mains, #troupe, #moments, #reglages, #simple, #son, #nom-moment, #sans-voix, et #attente avec #jauge et #pourcent.
 */
import { el } from "./base";
import { icone } from "./icones";
import { Monde, Ton } from "./scene";
import { lecteur } from "./sons";
import type { Demande, Donnees, Retour, Support } from "./support";
import { Plan, Replique, Troupe } from "./troupe";
import { Bruits, charger, chargerBruits, couper, Piste, reveiller, son } from "./voix";

/** Ce que disent les personnages dans un ton. Sans fichier de voix, tout se lit dans leurs bulles. */
export type VoixLecon = { repliques: Record<string, Replique>; piste: Piste; poids: number };
export type Ouverture = { creer: (hote: HTMLElement, t: Ton, T: Troupe, D: Donnees, demo?: boolean) => Support; decor?: (m: Monde) => void };
type Reglage = { demande?: Demande | null; /** Seulement le texte, ou les paroles. */ simple?: boolean; etape?: number; /** Juste avant la première étape, la scène déjà dessinée. */ avant?: (L: Support, T: Troupe) => Promise<{ simple?: boolean } | void>; finie: (r: Retour) => void; quitter: () => void };
const $ = (s: string) => document.querySelector(s) as HTMLElement;

export const poserSalle = (D: Donnees, bruits: Bruits | null) => {
  const salle = $("#salle"), scene = $("#scene"), barre = $("#moments"), attente = $("#attente"); let troupe: Troupe | null = null, lecon: Support | null = null, ouvre = 0;
  /**
   * La place de chacun : la scène est carrée ; sur un grand écran, et sur un téléphone couché, les personnages se tiennent de chaque côté. Quand une
   * carte s'ouvre (une parole à apprendre, une page du Coran), elle prend plus de hauteur et les personnages se font petits ; ils sortent s'il n'y a pas la place.
   */
  const plan = (): Plan => {
    const l = salle.clientWidth, h = salle.clientHeight, haut = 54, couche = l / h > 1.3 && h < 520, large = couche || (l >= 860 && l / h > 1.02), vue = lecon?.vue ?? "scene";
    if (large) {
      const c = couche ? h - haut - 58 : Math.min((h - haut) * 0.8, l * 0.5, 820), bh = couche ? 48 : Math.min(104, h - haut - c - 14); if (vue === "scene") return { l, h, large, scene: { x: (l - c) / 2, y: haut + 4, c }, bulle: { y: haut + c + (couche ? 6 : 10), h: bh, l: Math.min(720, l * (couche ? 0.56 : 0.46)) } };
      const bas = couche ? 40 : 62; return { l, h, large, sans: couche || vue === "plein", scene: { x: (l - c) / 2, y: haut + 4, c }, carte: { l: couche ? Math.min(l * 0.94, 860) : Math.min(l * (vue === "plein" ? 0.86 : 0.5), 760), h: h - haut - bas - 14 }, bulle: { y: h - bas - 4, h: bas, l: Math.min(720, l * 0.5) } };
    }
    const c = Math.min(l, (h - haut) * (h < 620 ? 0.5 : 0.55)), bh = h < 620 ? 78 : l >= 700 ? 124 : 92; if (vue === "scene") return { l, h, large, scene: { x: (l - c) / 2, y: haut, c }, bulle: { y: haut + c + 8, h: bh, l: Math.min(l - 24, 620) } };
    const amis = vue === "carte" && h >= 730 ? Math.min(230, h * 0.2) : 0, bas = vue === "carte" ? 70 : 60, z = h - haut - bas - 12 - amis; return { l, h, large, sans: !amis, scene: { x: (l - c) / 2, y: haut, c }, carte: { l: Math.min(l, 640), h: z }, bulle: { y: haut + z + 6, h: bas, l: Math.min(l - 24, 620) } };
  };
  const cadrer = (doux = false) => {
    if (!lecon || !troupe) return; document.body.dataset.vue = lecon.vue; const p = plan(), z = p.carte ?? { l: p.scene.c, h: p.scene.c }; troupe.plan = p; lecon.monde.cadrer(p.l, p.h, p.scene.x, p.scene.y, p.scene.c); const s = lecon.mains.style; s.left = `${(p.l - z.l) / 2}px`; s.top = `${p.carte ? 56 : p.scene.y}px`; s.width = `${z.l}px`; s.height = `${z.h}px`; s.setProperty("--u", `${(p.carte ? Math.min(z.l, z.h * 0.86, 620) : p.scene.c) / 100}px`); troupe.placer(!doux);
  };
  new ResizeObserver(() => cadrer()).observe(salle);

  /** Les étapes en haut : un trait par étape, une petite porte là où un objectif attend. Le Coran : la page, et de quoi passer à la suivante (à gauche, comme dans le livre). */
  const poserBarre = () => {
    const L = lecon!, Q = L.demande, M = L.moments, seul = L.seul; barre.textContent = ""; barre.className = ""; if (seul) { if (L.titre) barre.append(L.titre); barre.classList.add("texte"); }
    else if (L.feuillete) {
      barre.classList.add("texte"); const fleche = (d: 1 | -1) => { const b = el("button", "fleche"); b.type = "button"; b.setAttribute("aria-label", d > 0 ? "Page suivante" : "Page d'avant"); b.innerHTML = icone(d > 0 ? "gauche" : "droite"); b.addEventListener("click", () => { const i = L.i + d; reveiller(); if (i >= 0 && i < M.length && (!Q || Q.etapes.includes(i))) void L.aller(i); }); return b; }; barre.append(fleche(1), el("span", "ou"), fleche(-1));
    } else if (M.length > 1) M.forEach((n, i) => { const b = el("button", `moment ${L.buts.some((x) => x.etape === i) ? "but" : ""}`); b.type = "button"; b.title = n; b.setAttribute("aria-label", `Étape ${i + 1} : ${n}`); if (Q && !Q.etapes.includes(i)) { b.disabled = true; b.classList.add("hors"); } b.addEventListener("click", () => { reveiller(); void lecon?.aller(i); }); barre.append(b); });
    // D'une façon à l'autre : avec Bilal et Khadija, ou seulement le texte (les paroles).
    const s = $("#simple"); s.hidden = !L.simple || !L.joue; s.innerHTML = icone(seul ? "duo" : L.iconeSimple); const t = seul ? "Avec Bilal et Khadija" : L.simple ?? ""; s.title = t; s.setAttribute("aria-label", t); $("#reglages").hidden = !L.reglages; $("#reglages").innerHTML = icone("reglages");
  };
  /** Où l'on en est, dans la barre du haut. */
  const situer = (i: number) => { const L = lecon; if (!L || L.seul) return; [...barre.children].forEach((b, k) => { b.classList.toggle("ici", k === i); b.classList.toggle("vu", k < i); }); const o = barre.querySelector(".ou"); if (o) o.textContent = `Page ${i + 1} sur ${L.moments.length}`; $("#nom-moment").textContent = L.moments[i] ?? ""; };
  $("#simple").addEventListener("click", () => { reveiller(); lecon?.basculer(); }); $("#reglages").addEventListener("click", () => lecon?.reglages?.());
  salle.addEventListener("pointerdown", (e) => { if ((e.target as HTMLElement).closest("button")) return; const r = salle.getBoundingClientRect(); troupe?.toucher({ x: e.clientX - r.left, y: e.clientY - r.top }); });
  const boutonSon = $("#son"); boutonSon.addEventListener("click", () => { reveiller(); couper(!son.coupe); boutonSon.setAttribute("aria-pressed", String(son.coupe)); boutonSon.classList.toggle("coupe", son.coupe); });

  /** Tout s'arrête, plus rien ne tourne derrière. */
  const vider = () => { lecon?.arreter(); lecon = null; troupe?.fermer(); $("#troupe").textContent = ""; troupe = null; };
  /** Une leçon, ou seulement son texte (`simple`). */
  const ouvrir = async (id: string, F: Ouverture, ton: Ton, V: VoixLecon, o: Reglage) => {
    const tour = ++ouvre; vider(); son.planche = false; document.body.dataset.ton = ton; document.body.dataset.support = id; document.body.classList.add("dedans"); salle.hidden = false; attente.hidden = false; const j = $("#jauge"), pc = $("#pourcent"); j.style.transform = "scaleX(0.02)"; pc.textContent = "La leçon arrive…";
    const paroles = lecteur.preparer(), [voix] = await Promise.all([V.piste.fichier ? Promise.race([charger(V.piste.fichier, V.poids, (k) => { if (tour === ouvre) { j.style.transform = `scaleX(${k})`; pc.textContent = `La leçon arrive… ${Math.round(k * 100)} %`; } }), /* un réseau lent ne retient pas la leçon : elle se lit */ new Promise<boolean>((r) => setTimeout(() => r(false), 12000))]) : Promise.resolve(false), bruits ? chargerBruits(bruits) : Promise.resolve(false), lecteur.dehors ? null : paroles, document.fonts.load("40px UthmanicHafs", "ب").catch(() => {})]);
    if (tour !== ouvre) return; attente.hidden = true; $("#sans-voix").hidden = voix || !!o.simple || !V.piste.fichier; const piste = voix ? V.piste : { fichier: "", repliques: {} };
    troupe = new Troupe($("#troupe")); troupe.repliques = V.repliques; troupe.piste = piste; troupe.seLit = !piste.fichier; lecon = F.creer($("#mains"), ton, troupe, D, !!o.demande); lecon.demande = o.demande ?? null; lecon.monde = new Monde(scene, ton, F.decor); lecon.monde.auDoigt = (_, e) => troupe?.suivre(e ? { x: e.x - salle.getBoundingClientRect().left, y: e.y - salle.getBoundingClientRect().top } : null);
    const L = lecon; L.refaire = poserBarre; L.recadrer = cadrer; L.quandSeul = () => { poserBarre(); if (!L.seul) situer(L.i); }; poserBarre(); L.quandMoment = situer;
    L.quandBut = (A) => [...barre.children].forEach((b, k) => b.classList.toggle("atteint", L.buts.some((x, n) => x.etape === k && A.has(n)) && L.buts.every((x, n) => x.etape !== k || A.has(n))));
    L.finie = o.finie; L.quitter = o.quitter; cadrer(); troupe.cadre = "sortis"; troupe.placer(true); await new Promise((r) => setTimeout(r, 120)); if (tour !== ouvre) return;
    const choix = o.avant ? await o.avant(L, troupe) : undefined; if (tour !== ouvre) return; if (choix?.simple ?? o.simple) void L.sansGestes(); else void L.aller(o.demande?.etapes[0] ?? o.etape ?? 0);
  };
  const fermer = () => { ouvre++; vider(); son.planche = true; salle.hidden = true; document.body.classList.remove("dedans"); };
  return { ouvrir, vider, fermer, get lecon() { return lecon; }, get troupe() { return troupe; } };
};
