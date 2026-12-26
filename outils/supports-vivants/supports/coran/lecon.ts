/**
 * Le Coran aux grands mots : Al-Fatiha et la partie 'Amma, de deux façons, que l'élève choisit et change quand il veut.
 *   Avec Bilal et Khadija : on écoute (un vrai cheikh lit, chaque mot s'allume quand il le dit, et l'on répète), puis on lit du doigt, mot à mot,
 *   de droite à gauche, puis les mots se cachent et l'on récite. Les trois temps s'enchaînent, mais rien n'y enferme : on passe de l'un à
 *   l'autre, d'un verset à l'autre, d'une page à l'autre, et un verset se répète autant qu'on veut (directeur, 22/12/2026).
 *   Seulement le texte : mushaf.ts, comme un Coran ordinaire, en très grand.
 * L'application ne juge pas sa récitation : elle dit seulement combien de mots il a dû regarder. L'enseignant, lui, écoute.
 */
import { chaque, el, Etape, promesse, Saut } from "../../moteur/base";
import { icone, NomIcone } from "../../moteur/icones";
import { retenir } from "../../moteur/memoire";
import { Recitation, taireRecitation } from "../../moteur/recitation";
import type { Monde } from "../../moteur/scene";
import { But, Retour, Support } from "../../moteur/support";
import { bruit, SonFerme, sonPret } from "../../moteur/voix";
import { Mushaf } from "./mushaf";
import { chiffre, LATIN, mettreEnPages, Mot, Page, paysage, Sourate, TAILLE, themeDe } from "./pages";

/** La page elle-même : la même pour la planche de l'enseignant et pour la leçon. */
export const pageCoran = (P: Page, S: Sourate, ton: keyof typeof TAILLE) => {
  const d = el("div", `grand-coran ${ton}`), t = el("div", "texte-g"), bande = el("div", "bande-g"), mots: { b: HTMLButtonElement; m: Mot }[] = []; t.dir = "rtl"; t.lang = "ar"; t.style.setProperty("--em", String(P.em ?? TAILLE[ton].em));
  P.forEach((l) => { const r = el("div", "ligne-g"); l.forEach((m) => { const b = el("button", "mot-g"); b.type = "button"; b.append(el("span", "", m.t)); r.append(b); if (m.fin) r.append(el("span", "fin-g", chiffre(m.fin))); mots.push({ b, m }); }); t.append(r); });
  const peindre = (k: number) => { bande.innerHTML = `<svg viewBox="0 0 1000 210" preserveAspectRatio="xMidYMax slice" aria-hidden="true">${paysage(themeDe(S.s), k)}</svg>`; }; peindre(0); d.append(t, bande); return { d, t, mots, peindre };
};
type PageC = ReturnType<typeof pageCoran>;
export const decorCoran = (_m: Monde) => {};

type Temps = "ecoute" | "lit" | "recite"; const TEMPS: [Temps, string, NomIcone][] = [["ecoute", "Écouter", "ecoute"], ["lit", "Lire", "texte"], ["recite", "Réciter", "memoire"]];
/** Ce que l'élève demande au milieu d'un temps : un autre temps, un autre verset. */
type Ordre = { temps?: Temps; pas?: 1 | -1; verset?: number };
const FOIS = [1, 3, 0];

export class Coran extends Support {
  sourate: number | null = null; private S!: Sourate; private P: Page[] = []; private sues = new Set<number>(); private aides: Record<number, number> = {}; protected sobre = true;
  /** On n'explique qu'une fois comment écouter et répéter. */
  private static explique = false;
  /** Combien de fois chaque verset se répète (0 : sans fin), et où reprendre quand on change de page. */
  private fois = 1; private depart: { temps: Temps; v: number } | null = null; private mushaf: Mushaf | null = null;
  readonly iconeSimple = "texte" as const; get joue() { return !this.vous; } get feuillete() { return !!this.sourate; }
  get moments() { return this.P.length ? this.P.map((_, i) => `Page ${i + 1}`) : ["Choisir"]; }
  get simple() { return "Seulement le texte"; }
  readonly buts: But[] = [];
  protected enchaine() { return true; }
  choisir(s: number) { this.sourate = s; this.S = this.D.coran.find((x) => x.s === s)!; this.P = mettreEnPages(this.S, this.ton); }
  protected aRenforcer() { return Object.keys(this.aides).map(Number).filter((i) => !this.sues.has(i)).map((i) => `page ${i + 1}`); }
  protected retour(): Retour { return { renforcer: this.aRenforcer(), buts: this.sues.size, surButs: this.demande?.etapes.length ?? this.P.length }; }
  protected async scene(i: number) { if (!this.sourate) { await this.liste(); return; } await this.page(i); }

  // ═════════ Seulement le texte ═════════
  protected async lecture() {
    if (!this.demande) retenir("coran-texte", true); const v = this.P[this.i]?.[0]?.[0]?.v, m = (this.mushaf = new Mushaf(this.mains.parentElement!.parentElement!, this.D, this.vous, this.sourate ? { s: this.sourate, v: v ?? 1 } : undefined)); this.titre = m.titre; this.reglages = () => m.regler(); this.quandSeul(true);
    this.e.apres(() => { this.titre = null; this.reglages = null; m.fermer(); this.mushaf = null; }); await this.e.attend(new Promise<void>(() => {}));
  }
  /** Du texte au jeu, on garde la sourate et le verset ; et du jeu au texte aussi. */
  basculer() { if (!this.seul || !this.mushaf || this.vous) { void this.sansGestes(); return; } if (!this.demande) retenir("coran-texte", false); const { s, v } = this.mushaf.ou; if (this.demande && s !== this.sourate) { super.basculer(); return; } this.choisir(s); const i = Math.max(0, this.P.findIndex((p) => p.some((l) => l.some((m) => m.v === v)))); this.depart = { temps: "ecoute", v }; this.i = -1; this.refaire(); void this.aller(i); }

  /** Le choix de la sourate : Al-Fatiha, puis de la plus courte à la plus longue, comme on les apprend. */
  private async liste() {
    const d = el("div", "sourates"), { p, ok } = promesse<number>(), t = el("button", "sourate tout-texte"); t.type = "button"; t.innerHTML = icone("texte"); t.append(el("span", "", "Seulement le texte")); t.addEventListener("click", () => { bruit("appui-1"); this.basculer(); }); d.append(t);
    this.consigne("Choisis une sourate.", "Choisissez une sourate."); if (!this.vous) this.lance("ce01", "ca01", null); [...this.D.coran].sort((a, b) => (a.s === 1 ? -1 : b.s === 1 ? 1 : b.s - a.s)).forEach((s) => { const b = el("button", "sourate"); b.type = "button"; const n = el("span", "ar", s.nom); n.lang = "ar"; b.append(n, el("span", "num", LATIN[s.s])); b.addEventListener("click", () => { bruit("appui-1"); ok(s.s); }); d.append(b); }); this.mains.append(d); this.mains.classList.add("pleine"); this.voir("carte"); this.e.apres(() => { d.remove(); this.mains.classList.remove("pleine"); });
    this.choisir(await this.e.attend(p)); this.i = -1; this.refaire(); void this.aller(0); await this.e.pause(9e3);
  }

  // ═════════ Avec Bilal et Khadija ═════════
  /** Les boutons autour de la page : les trois temps en haut ; en bas, le verset d'avant, ce verset encore, le suivant. */
  private commandes(quand: (o: Ordre) => void) {
    const h = el("div", "temps temps-c"), b = el("div", "nav-c"), T = {} as Record<Temps, HTMLButtonElement>; h.setAttribute("role", "group"); h.setAttribute("aria-label", "Ce qu'on fait avec cette page");
    TEMPS.forEach(([k, t, i]) => { const x = el("button", "un-temps"); x.type = "button"; x.innerHTML = icone(i); x.append(el("span", "", t)); x.addEventListener("click", () => { bruit("appui-1"); quand({ temps: k }); }); h.append(x); T[k] = x; });
    const bouton = (t: string, i: NomIcone | null, f: () => void) => { const x = el("button", "cmd-c"); x.type = "button"; if (i) x.innerHTML = icone(i); x.append(el("span", "", t)); x.addEventListener("click", f); b.append(x); return x; };
    const avant = bouton("Verset d'avant", "haut", () => { bruit("appui-1"); quand({ pas: -1 }); }), milieu = bouton("", null, () => {}), apres = bouton("Verset suivant", "bas", () => { bruit("appui-1"); quand({ pas: 1 }); }); let action = () => {}; milieu.classList.add("milieu"); milieu.addEventListener("click", () => action());
    return { h, b, milieu, avant, apres, temps: (k: Temps, faits: Set<Temps>) => (Object.keys(T) as Temps[]).forEach((x) => { T[x].setAttribute("aria-pressed", String(x === k)); T[x].classList.toggle("fait", faits.has(x) && x !== k); }), met: (t: string, i: NomIcone | null, fort: boolean, f: () => void, gros = "") => { milieu.textContent = ""; if (i) milieu.innerHTML = icone(i); if (gros) milieu.append(el("b", "", gros)); milieu.append(el("span", "", t)); milieu.classList.toggle("fort", fort); action = f; } };
  }
  private async page(i: number) {
    this.voir("carte"); const E = this.e, C = pageCoran(this.P[i], this.S, this.ton), vs = (k: number) => [...new Set((this.P[k] ?? []).flat().map((m) => m.v))], V = vs(i); let ordre: Ordre | null = null, f = new Etape(); const faits = new Set<Temps>();
    const N = this.commandes((o) => { this.agit(); if (o.pas) { const w = v + o.pas, dernier = this.S.v.length, premier = this.S.basmala ? 0 : 1; if (w < premier || w > dernier || (!V.includes(w) && this.demande && !this.demande.etapes.includes(i + o.pas))) { C.t.classList.remove("non"); void C.t.offsetWidth; C.t.classList.add("non"); return; } } ordre = o; f.finir(); this.T.taire(); taireRecitation(); });
    C.d.prepend(N.h); C.d.append(N.b); this.mains.append(C.d); this.mains.classList.add("pleine"); E.apres(() => { f.finir(); C.d.remove(); this.mains.classList.remove("pleine"); });
    const tailler = () => { const l = this.mains.clientWidth, h = this.mains.clientHeight, lignes = this.P[i].length, em = this.P[i].em ?? TAILLE[this.ton].em; /* Un téléphone couché : le texte à gauche, les boutons à droite. */ const couche = l > h * 1.6; C.d.classList.toggle("couche", couche); if (l) C.d.style.setProperty("--u", `${Math.max(1.2, couche ? Math.min((l - 232) / 100, (h - 8) / (em * 1.66 * lignes)) : Math.min(l / 100, (h - 132) / (em * 1.66 * lignes + 18))).toFixed(3)}px`); }, ro = new ResizeObserver(tailler); ro.observe(this.mains); E.apres(() => ro.disconnect()); tailler();
    const R = await E.attend(Recitation.de(this.S.s)), pret = R ? R.preparer(V) : Promise.resolve(false); void pret.then(() => R?.preparer(vs(i + 1)));
    let temps: Temps = this.depart?.temps ?? (this.court ? "recite" : "ecoute"), v = this.depart?.v ?? V[0], saute = !!this.depart; if (!V.includes(v)) v = V[0]; this.depart = null; if (i === 0 && !this.demande && !saute && !this.court) await this.dit("ce02", null, null); if (temps === "ecoute" && !(R && (await E.attend(pret)))) temps = "lit";
    for (;;) {
      ordre = null; f = new Etape(); N.temps(temps, faits); const quand = (w: number) => { v = w; };
      try {
        if (temps === "ecoute") { await this.ecouter(f, C, N, R!, v, quand, saute); faits.add("ecoute"); temps = "lit"; v = V[0]; saute = false; }
        else if (temps === "lit") { await this.lire(f, C, N, R, v); faits.add("lit"); temps = "recite"; v = V[0]; saute = false; }
        else { const n = await this.reciter(f, C, N, i, R, saute ? v : null); if (saute) { const w = V[V.indexOf(v) + 1]; if (w === undefined) break; v = w; continue; } if (n > 1 && (this.aides[i] ?? 0) < 2 && (await this.recommencer(f, n))) continue; break; }
      } catch (x) { if (x instanceof SonFerme && E.vivante) { this.avouer(undefined, undefined, true); ordre = { temps: "lit" }; } else if (!(x instanceof Saut) || !E.vivante || !ordre) throw x; }
      finally { f.finir(); this.T.recueillir(false); this.guide(null); this.consigne(null); C.d.classList.remove("a-ecouter", "eclaire"); C.mots.forEach((x) => x.b.classList.remove("tour", "dit", "aussi", "ici", "lu", "cache-g", "vu-g", "appel")); }
      const o = ordre as Ordre | null; if (!o) continue; if (o.temps) { temps = o.temps; saute = false; v = temps === "ecoute" ? v : V[0]; if (temps === "ecoute" && !(R && (await E.attend(pret)))) { this.avouer(); temps = "lit"; } }
      const w = o.verset ?? (o.pas ? v + o.pas : null); if (w !== null) { saute = true; if (V.includes(w)) v = w; else { this.depart = { temps, v: w }; void this.aller(i + (o.pas ?? 1)); throw new Saut(); } }
    }
    C.d.classList.add("part"); await E.pause(0.22);
  }
  /** On écoute : le cheikh dit la phrase, chaque mot s'allume à l'instant où il le dit ; puis on la répète, au même rythme. Personne d'autre ne parle. */
  private async ecouter(f: Etape, C: PageC, N: ReturnType<Coran["commandes"]>, R: Recitation, v0: number, quand: (v: number) => void, saute: boolean) {
    if (!(await f.attend(sonPret()))) throw new SonFerme();
    if (!Coran.explique && !saute) { Coran.explique = true; await f.attend(this.dit("ce10", "ca07", null)); if (this.enfant && !this.demande) { await f.attend(this.dit("ce11", null, null)); await f.attend(this.dit("ce12", null, null)); } } this.T.cacher(); this.T.recueillir(true);
    const M = C.mots, V = [...new Set(M.map((x) => x.m.v))], compter = () => N.met(this.fois ? "Répéter" : "Sans fin", null, this.fois !== 1, () => { bruit("appui-1"); this.fois = FOIS[(FOIS.indexOf(this.fois) + 1) % FOIS.length]; compter(); }, this.fois ? `${this.fois} fois` : "∞"); compter(); C.d.classList.add("a-ecouter"); let reprend: number | null = null;
    f.ecoute(C.d, "pointerdown", (e: PointerEvent) => { const b = (e.target as HTMLElement).closest(".mot-g"), x = M.find((y) => y.b === b); if (!x) return; this.agit(); reprend = V.indexOf(x.m.v); taireRecitation(); });
    const allume = (v: number, classe: string) => (k: number | null) => M.forEach((x) => x.b.classList.toggle(classe, x.m.v === v && x.m.i === k)), assez = () => reprend !== null;
    for (let n = Math.max(0, V.indexOf(v0)); n < V.length; n++) {
      const v = V[n], W = M.filter((x) => x.m.v === v); quand(v); M.forEach((x) => x.b.classList.toggle("tour", x.m.v === v));
      for (let tour = 1; !assez(); tour++) {
        for (const x of R.phrases(v, W[0].m.i, W[W.length - 1].m.i)) {
          if (assez()) break; this.consigne(R.aLaMaison(v) ? "Le lecteur lit." : "Le cheikh al-Minshâwî lit.", undefined, true); await R.cheikh(f, v, x, allume(v, "dit")); if (assez()) break;
          if (this.enfant && x.entiere) { this.consigne("Répète avec les enfants !", ""); await R.enfants(f, v, x, allume(v, "aussi")); } else { this.consigne("Répète, au même rythme.", "Répétez, au même rythme."); await this.repeter(f, R.mesure(x), (k) => allume(v, "aussi")(k === null ? null : x.n + x.de + k), assez); }
        }
        if (assez() || (this.fois && tour >= this.fois)) break; await f.pause(0.4);
      }
      M.forEach((x) => x.b.classList.remove("dit", "aussi")); if (reprend !== null) { n = reprend - 1; reprend = null; } else await f.pause(0.12);
    }
  }
  /** La place laissée à celui qui répète : aussi longue que la phrase du cheikh, les mots s'allument au même rythme. */
  private async repeter(g: Etape, x: { duree: number; mots: number[] }, allume: (k: number | null) => void, assez: () => boolean) {
    let t = -0.2, vu = -1; const { p, ok } = promesse(), f = chaque((_, dt) => { t += dt / 1.08; const k = x.mots.reduce((a, d, j) => (d <= t ? j : a), -1); if (k !== vu) { vu = k; allume(k < 0 ? null : k); } if (t > x.duree + 0.25 || assez()) { f(); ok(); } }); g.apres(f); await g.attend(p); allume(null);
  }
  /** On lit : le doigt posé à droite, chaque mot lu s'allume, et le paysage avec lui. */
  private async lire(f: Etape, C: PageC, N: ReturnType<Coran["commandes"]>, R: Recitation | null, v0: number) {
    const M = C.mots, debut = Math.max(0, M.findIndex((x) => x.m.v === v0)); this.lance("ce03", "ca02", null); this.consigne("Lis du doigt, en partant de la droite.", "Lisez du doigt, en partant de la droite."); let n = debut, dit = 0; const { p, ok } = promesse(), zone = (b: HTMLElement) => { const q = this.endroit(b); return { x: q.x, y: q.y + 8 }; };
    const suivant = () => M.forEach((x, k) => x.b.classList.toggle("ici", k === n)); suivant(); this.guide(() => (n < M.length ? ["glisser", M.slice(n, n + 3).map((x) => zone(x.b))] : null), 1.6); C.peindre(debut / M.length);
    N.met("L'entendre", "ecoute", false, () => { const v = M[Math.min(n, M.length - 1)].m.v; void (async () => { if (!R?.pret(v)) { this.avouer(); return; } this.T.taire(); for (const x of R.phrases(v)) await R.cheikh(f, v, x, (k) => M.forEach((y) => y.b.classList.toggle("dit", y.m.v === v && y.m.i === k))); })().catch((x) => { if (x instanceof SonFerme) this.avouer(undefined, undefined, true); }); });
    const allume = () => { const x = M[n]; x.b.classList.add("lu"); bruit(["tic-1", "tic-2", "tic-3"][n % 3], 0.8); n++; C.peindre(n / M.length); suivant(); if (n >= M.length) { fin(); ok(); } };
    const touche = (e: PointerEvent, bas: boolean) => { const b = (document.elementFromPoint(e.clientX, e.clientY) as HTMLElement | null)?.closest(".mot-g"); if (!b) return; const k = M.findIndex((x) => x.b === b); if (k === n) allume(); else if (bas && k < n) { if (R?.mot(M[k].m.v, M[k].m.i)) this.T.taire(); } else if (bas && k > n) { M[n].b.classList.remove("appel"); void M[n].b.offsetWidth; M[n].b.classList.add("appel"); if (dit++ === 0) this.reagit("ce08", null, null); } };
    const a = f.ecoute(C.t, "pointerdown", (e: PointerEvent) => { this.agit(); touche(e, true); }), b = f.ecoute(C.t, "pointermove", (e: PointerEvent) => { if (e.buttons || e.pointerType === "touch") { this.agit(); touche(e, false); } }), fin = () => { a(); b(); };
    await f.attend(p); taireRecitation(); this.guide(null); this.consigne(null); bruit("bulle-2", 1.2); C.d.classList.add("eclaire"); await f.pause(0.7);
  }
  /** On récite : les mots sont cachés (tous, ou ceux du verset choisi) ; un toucher en montre un. Rend le nombre de mots regardés. */
  private async reciter(f: Etape, C: PageC, N: ReturnType<Coran["commandes"]>, i: number, R: Recitation | null, seul: number | null): Promise<number> {
    const { p, ok } = promesse(), L = C.mots.filter((x) => seul === null || x.m.v === seul); this.lance("ce04", "ca03", null); this.consigne("Récite à voix haute. Si tu bloques, touche un mot.", "Récitez à voix haute. En cas de besoin, touchez un mot."); L.forEach((x, k) => void f.pause(k * 0.04).then(() => x.b.classList.add("cache-g")).catch(() => {})); let n = 0, dit = false; N.met("J'ai fini", "coche", true, () => { bruit("appui-1"); ok(); }); await f.pause(0.3 + L.length * 0.04);
    f.ecoute(C.t, "pointerdown", (e: PointerEvent) => { const b = (e.target as HTMLElement).closest(".mot-g"), x = C.mots.find((y) => y.b === b); if (!x) return; this.agit(); const cache = x.b.classList.contains("cache-g"); if (cache) { x.b.classList.remove("cache-g"); x.b.classList.add("vu-g"); n++; } if (!R?.mot(x.m.v, x.m.i)) bruit("tic-2"); else this.T.taire(); if (cache && !dit) { dit = true; this.remarque("ce05"); } });
    await f.attend(p); L.forEach((x, k) => void f.pause(k * 0.024).then(() => x.b.classList.remove("cache-g")).catch(() => {})); this.consigne(null); if (seul !== null) { await f.pause(0.5); return 0; } this.aides[i] = n > 1 ? (this.aides[i] ?? 0) + 1 : this.aides[i] ?? 0;
    if (n <= 1) { this.sues.add(i); delete this.aides[i]; C.peindre(1); C.d.classList.add("eclaire"); bruit("bulle-2", 1.4); await f.attend(this.dit("ce06", i % 2 ? "ca05" : "ca04", null)); await f.pause(0.2); }
    return n;
  }
  private async recommencer(f: Etape, n: number) { this.lance("ce07", "ca06", null); this.consigne(`${n} mots regardés. On la refait ?`, `${n} mots regardés. Recommencer ?`); const b = this.boutons([{ v: "oui", t: "Encore une fois" }, { v: "non", t: "Continuer", fort: false }], "sous-page"); try { return (await f.attend(b.p)) === "oui"; } finally { b.oter(); this.consigne(null); } }
}
