/**
 * Le Coran aux grands mots : Al-Fatiha et la partie 'Amma. On écoute d'abord : un vrai cheikh lit, chaque mot s'allume quand il le dit, des
 * enfants répètent, et l'élève avec eux. Puis il lit du doigt, mot à mot, de droite à gauche ; puis les mots se cachent et il récite.
 * L'application ne juge pas sa récitation : elle dit seulement combien de mots il a dû regarder. L'enseignant, lui, écoute.
 */
import { chaque, el, promesse } from "../../moteur/base";
import { Recitation, taireRecitation } from "../../moteur/recitation";
import type { Monde } from "../../moteur/scene";
import { But, Retour, Support } from "../../moteur/support";
import { bruit } from "../../moteur/voix";
import { chiffre, mettreEnPages, Mot, Page, paysage, Sourate, TAILLE, themeDe } from "./pages";

/** La page elle-même : la même pour la planche de l'enseignant et pour la leçon. */
export const pageCoran = (P: Page, S: Sourate, ton: keyof typeof TAILLE) => {
  const d = el("div", `grand-coran ${ton}`), t = el("div", "texte-g"), bande = el("div", "bande-g"), mots: { b: HTMLButtonElement; m: Mot }[] = []; t.dir = "rtl"; t.lang = "ar"; t.style.setProperty("--em", String(P.em ?? TAILLE[ton].em));
  P.forEach((l) => { const r = el("div", "ligne-g"); l.forEach((m) => { const b = el("button", "mot-g"); b.type = "button"; b.append(el("span", "", m.t)); r.append(b); if (m.fin) r.append(el("span", "fin-g", chiffre(m.fin))); mots.push({ b, m }); }); t.append(r); });
  const peindre = (k: number) => { bande.innerHTML = `<svg viewBox="0 0 1000 210" preserveAspectRatio="xMidYMax slice" aria-hidden="true">${paysage(themeDe(S.s), k)}</svg>`; }; peindre(0); d.append(t, bande); return { d, mots, peindre };
};
export const decorCoran = (_m: Monde) => {};

export class Coran extends Support {
  sourate: number | null = null; private S!: Sourate; private P: Page[] = []; private sues = new Set<number>(); private aides: Record<number, number> = {}; protected sobre = true;
  /** On n'explique qu'une fois comment écouter et répéter. */
  private static explique = false;
  /** Les étapes changent avec la sourate choisie. */
  refaire: () => void = () => {};
  get moments() { return this.P.length ? this.P.map((_, i) => `Page ${i + 1}`) : ["Choisir"]; }
  readonly buts: But[] = [];
  choisir(s: number) { this.sourate = s; this.S = this.D.coran.find((x) => x.s === s)!; this.P = mettreEnPages(this.S, this.ton); }
  protected aRenforcer() { return Object.keys(this.aides).map(Number).filter((i) => !this.sues.has(i)).map((i) => `page ${i + 1}`); }
  protected retour(): Retour { return { renforcer: this.aRenforcer(), buts: this.sues.size, surButs: this.demande?.etapes.length ?? this.P.length }; }
  protected async scene(i: number) { if (!this.sourate) { await this.liste(); return; } await this.page(i); }

  /** Le choix de la sourate : Al-Fatiha, puis de la plus courte à la plus longue, comme on les apprend. */
  private async liste() {
    const d = el("div", "sourates"), { p, ok } = promesse<number>(); this.consigne("Choisis une sourate.", "Choisissez une sourate."); if (!this.vous) this.lance("ce01", "ca01", null); [...this.D.coran].sort((a, b) => (a.s === 1 ? -1 : b.s === 1 ? 1 : b.s - a.s)).forEach((s) => { const b = el("button", "sourate"); b.type = "button"; const n = el("span", "ar", s.nom); n.lang = "ar"; b.append(el("span", "num", String(s.s)), n); b.addEventListener("click", () => { bruit("appui-1"); ok(s.s); }); d.append(b); }); this.mains.append(d); this.mains.classList.add("pleine"); this.e.apres(() => { d.remove(); this.mains.classList.remove("pleine"); });
    this.choisir(await this.e.attend(p)); this.i = -1; this.refaire(); void this.aller(0); await this.e.pause(9e3);
  }

  private async page(i: number) {
    const C = pageCoran(this.P[i], this.S, this.ton), vs = (k: number) => [...new Set((this.P[k] ?? []).flat().map((m) => m.v))]; this.mains.append(C.d); this.mains.classList.add("pleine"); this.e.apres(() => { C.d.remove(); this.mains.classList.remove("pleine"); });
    const R = await this.e.attend(Recitation.de(this.S.s)), pret = R ? R.preparer(vs(i)) : Promise.resolve(false); void pret.then(() => R?.preparer(vs(i + 1)));
    if (!this.court) { if (i === 0 && !this.demande) await this.dit("ce02", null, null); if (R && (await this.e.attend(pret))) await this.ecouter(C, R, i); await this.lire(C, R); } else C.peindre(0.5); let encore = true;
    while (encore) { const n = await this.reciter(C, i, R); encore = n > 1 && (this.aides[i] ?? 0) < 2 && (await this.recommencer(n)); }
    C.d.classList.add("part"); await this.e.pause(0.22);
  }
  /** On écoute : le cheikh dit la phrase, chaque mot s'allume à l'instant où il le dit ; puis on la répète, au même rythme. Personne d'autre ne parle. */
  private async ecouter(C: ReturnType<typeof pageCoran>, R: Recitation, i: number) {
    if (!Coran.explique) { Coran.explique = true; await this.dit("ce10", "ca07", null); if (this.enfant && !this.demande) { await this.dit("ce11", null, null); await this.dit("ce12", null, null); } } this.T.cacher(); this.T.recueillir(true); this.e.apres(() => this.T.recueillir(false));
    const M = C.mots; let saute = false, reprend: number | null = null; C.d.classList.add("ecoute"); const passer = this.boutons([{ v: "passer", t: this.t("Je sais la lire", "Passer à la lecture"), fort: false }], "sous-page"); void passer.p.then(() => { saute = true; taireRecitation(); });
    const V = [...new Set(M.map((x) => x.m.v))], touche = this.e.ecoute(C.d, "pointerdown", (e: PointerEvent) => { const b = (e.target as HTMLElement).closest(".mot-g"), x = M.find((y) => y.b === b); if (!x) return; this.agit(); reprend = V.indexOf(x.m.v); taireRecitation(); });
    const allume = (v: number, classe: string) => (k: number | null) => M.forEach((x) => x.b.classList.toggle(classe, x.m.v === v && x.m.i === k));
    for (let n = 0; n < V.length && !saute; n++) {
      const v = V[n], W = M.filter((x) => x.m.v === v); M.forEach((x) => x.b.classList.toggle("tour", x.m.v === v));
      for (const x of R.phrases(v, W[0].m.i, W[W.length - 1].m.i)) {
        if (saute || reprend !== null) break; this.consigne(R.aLaMaison(v) ? "Le lecteur lit." : "Le cheikh al-Minshâwî lit.", undefined, true); await R.cheikh(this.e, v, x, allume(v, "dit")); if (saute || reprend !== null) break;
        if (this.enfant && x.entiere) { this.consigne("Répète avec les enfants !", ""); await R.enfants(this.e, v, x, allume(v, "aussi")); } else { this.consigne("Répète, au même rythme.", "Répétez, au même rythme."); await this.repeter(R.mesure(x), (k) => allume(v, "aussi")(k === null ? null : x.n + x.de + k), () => saute || reprend !== null); }
      }
      M.forEach((x) => x.b.classList.remove("dit", "aussi")); if (reprend !== null) { n = reprend - 1; reprend = null; } else if (!saute) await this.e.pause(0.12);
    }
    touche(); passer.oter(); this.T.recueillir(false); this.consigne(null); C.d.classList.remove("ecoute"); M.forEach((x) => x.b.classList.remove("tour", "dit", "aussi"));
  }
  /** La place laissée à celui qui répète : aussi longue que la phrase du cheikh, les mots s'allument au même rythme. */
  private async repeter(x: { duree: number; mots: number[] }, allume: (k: number | null) => void, assez: () => boolean) {
    let t = -0.2, vu = -1; const { p, ok } = promesse(), f = chaque((_, dt) => { t += dt / 1.08; const k = x.mots.reduce((a, d, j) => (d <= t ? j : a), -1); if (k !== vu) { vu = k; allume(k < 0 ? null : k); } if (t > x.duree + 0.25 || assez()) { f(); ok(); } }); this.e.apres(f); await this.e.attend(p); allume(null);
  }
  /** On lit : le doigt posé à droite, chaque mot lu s'allume, et le paysage avec lui. */
  private async lire(C: ReturnType<typeof pageCoran>, R: Recitation | null) {
    this.lance("ce03", "ca02", null); this.consigne("Lis du doigt, en partant de la droite.", "Lisez du doigt, en partant de la droite."); let n = 0, dit = 0; const M = C.mots, { p, ok } = promesse(), zone = (b: HTMLElement) => { const r = b.getBoundingClientRect(), s = this.monde.svg.getBoundingClientRect(); return { x: (r.left + r.width / 2 - s.left - this.monde.ox) / this.monde.echelle, y: (r.top + r.height * 0.62 - s.top - this.monde.oy) / this.monde.echelle }; };
    const suivant = () => M.forEach((x, k) => x.b.classList.toggle("ici", k === n)); suivant(); this.guide(() => ["glisser", M.slice(n, n + 3).map((x) => zone(x.b))], 1.6);
    const allume = () => { const x = M[n]; x.b.classList.add("lu"); bruit(["tic-1", "tic-2", "tic-3"][n % 3], 0.8); n++; C.peindre(n / M.length); suivant(); if (n >= M.length) { fin(); ok(); } };
    const touche = (e: PointerEvent, bas: boolean) => { const b = (document.elementFromPoint(e.clientX, e.clientY) as HTMLElement | null)?.closest(".mot-g"); if (!b) return; const k = M.findIndex((x) => x.b === b); if (k === n) allume(); else if (bas && k < n) { if (R?.mot(M[k].m.v, M[k].m.i)) this.T.taire(); } else if (bas && k > n) { M[n].b.classList.remove("appel"); void M[n].b.offsetWidth; M[n].b.classList.add("appel"); if (dit++ === 0) this.reagit("ce08", null, null); } };
    const a = this.e.ecoute(C.d, "pointerdown", (e: PointerEvent) => { this.agit(); touche(e, true); }), b = this.e.ecoute(C.d, "pointermove", (e: PointerEvent) => { if (e.buttons || e.pointerType === "touch") { this.agit(); touche(e, false); } }), fin = () => { a(); b(); };
    await this.e.attend(p); this.guide(null); this.consigne(null); bruit("bulle-2", 1.2); C.d.classList.add("eclaire"); await this.e.pause(0.5); M.forEach((x) => x.b.classList.remove("lu")); C.d.classList.remove("eclaire");
  }
  /** On récite : les mots sont cachés ; un toucher en montre un. Rend le nombre de mots regardés. */
  private async reciter(C: ReturnType<typeof pageCoran>, i: number, R: Recitation | null): Promise<number> {
    this.lance("ce04", "ca03", null); this.consigne("Récite à voix haute. Si tu bloques, touche un mot.", "Récitez à voix haute. En cas de besoin, touchez un mot."); C.mots.forEach((x, k) => setTimeout(() => x.b.classList.add("cache-g"), k * 40)); let n = 0, dit = false; await this.e.pause(0.3 + C.mots.length * 0.04);
    const f = this.e.ecoute(C.d, "pointerdown", (e: PointerEvent) => { const b = (e.target as HTMLElement).closest(".mot-g"); if (!b?.classList.contains("cache-g")) return; b.classList.remove("cache-g"); b.classList.add("vu-g"); n++; const x = C.mots.find((y) => y.b === b); if (!x || !R?.mot(x.m.v, x.m.i)) bruit("tic-2"); if (!dit) { dit = true; this.reagit("ce05", null, null); } });
    const c = this.boutons([{ v: "ok", t: this.t("J'ai fini de réciter", "J'ai fini de réciter") }], "sous-page"); await c.p; c.oter(); f(); C.mots.forEach((x, k) => setTimeout(() => x.b.classList.remove("cache-g", "vu-g"), k * 24)); this.consigne(null); this.aides[i] = n > 1 ? (this.aides[i] ?? 0) + 1 : this.aides[i] ?? 0;
    if (n <= 1) { this.sues.add(i); delete this.aides[i]; C.peindre(1); C.d.classList.add("eclaire"); bruit("bulle-2", 1.4); await this.dit("ce06", i % 2 ? "ca05" : "ca04", null); await this.e.pause(0.2); }
    return n;
  }
  private async recommencer(n: number) { this.lance("ce07", "ca06", null); this.consigne(`${n} mots regardés. On la refait ?`, `${n} mots regardés. Recommencer ?`); const b = this.boutons([{ v: "oui", t: "Encore une fois" }, { v: "non", t: "Continuer", fort: false }], "sous-page"), r = await b.p; b.oter(); this.consigne(null); return r === "oui"; }
}
