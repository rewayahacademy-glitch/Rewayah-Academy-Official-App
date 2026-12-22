/**
 * Le socle de tous les supports vivants (les lettres, les ablutions, la prière, le Coran aux grands mots) : les étapes, ce qu'on demande
 * à l'élève, les objectifs, la parole, la main qui montre, les boutons, la fin et ce qui repart vers l'enseignant.
 *
 * Un support n'écrit que ses scènes. Tout le reste est ici, une seule fois.
 */
import { calme, el, Etape, maintenant, promesse, Pt, Saut, svg } from "./base";
import { Geste, Main } from "./main";
import { NomParole, PAROLES } from "./paroles";
import { Corps, lettreRonde, Monde, Ton } from "./scene";
import { lecteur } from "./sons";
import type { Dire, Troupe } from "./troupe";
import { bruit } from "./voix";

/** Ce qu'on demande : les étapes à faire, et pourquoi. Réviser : on interroge d'abord. Rattraper : on explique d'abord, comme en classe. */
export type Demande = { etapes: number[]; mode: "reviser" | "rattraper" | "devoir" };
/** Ce qui repart vers l'enseignant. */
export type Retour = { renforcer: string[]; /** Pour chaque chose à renforcer, ce qui résiste, en quelques mots (« ses points, la lire »). */ quoi?: Record<string, string>; buts: number; surButs: number };
export type But = { nom: string; etape: number };
export type Donnees = { fatiha: string[]; mot: string; verset: { fr: string; ref: string }; mots: Record<string, string>; coran: { s: number; nom: string; v: string[]; basmala: string }[] };
const pioche = <T,>(l: readonly T[]) => l[Math.floor(Math.random() * l.length)];
export const arche = (l: number, h: number) => `M${-l / 2} ${h / 2} V ${-h / 2 + l / 2} A ${l / 2} ${l / 2} 0 0 1 ${l / 2} ${-h / 2 + l / 2} V ${h / 2} Z`;
type Id = string | null;

/** Un texte arabe à l'écran : la police du Coran n'a pas de virgule ; la virgule prend donc une autre police, le texte ne change pas. */
export const arabeEcrit = (t: string, classe = "ar") => { const a = el("span", classe); a.lang = "ar"; a.dir = "rtl"; t.split(/(،)/).forEach((x) => (x === "،" ? a.append(el("span", "virgule", "،")) : a.append(x))); return a; };

export abstract class Support {
  abstract get moments(): readonly string[];
  /** Ce que l'élève doit savoir faire à la fin : chaque objectif atteint allume une porte. */
  abstract readonly buts: But[];
  demande: Demande | null = null; monde!: Monde; e = new Etape(); i = -1; mains = el("div", "mains");
  finie: (r: Retour) => void = () => {}; quandMoment: (i: number) => void = () => {}; quandBut: (atteints: Set<number>) => void = () => {}; quitter: () => void = () => {};
  protected atteints = new Set<number>(); private main: Main | null = null; private modele: (() => [Geste, Pt[]] | null) | null = null; private vieux = 0; private montres = 0; private hates = 0; private silences = 0; private louange = 0; private derniere = -1; private hate: ReturnType<typeof promesse<void>> | null = null; private avoue = false;
  constructor(hote: HTMLElement, public ton: Ton, protected T: Troupe, protected D: Donnees) { hote.append(this.mains); }

  protected abstract scene(i: number): Promise<void>;
  /** Ce qu'il faut revoir, en un mot par chose. */
  protected abstract aRenforcer(): string[];
  /** Pour chaque chose à revoir, ce qui résiste. */
  protected precise(): Record<string, string> | undefined { return undefined; }
  /** L'élève recommence depuis le début : on oublie ce qui a été fait. */
  protected recommence(): void {}
  /** Juste avant la fin d'un devoir ou d'un cours rattrapé : ce qui résiste revient une fois. */
  protected async avantLaFin(): Promise<void> {}
  /** Le dessin de la fin. */
  protected fin(): void {}
  /** Remet la scène à neuf avant une étape. */
  protected preparer(_i: number): void {}

  protected get enfant() { return this.ton === "enfant"; }
  protected get vous() { return this.ton === "adulte"; }
  /** En révision, on ne raconte plus : on interroge. */
  protected get court() { return this.demande?.mode === "reviser"; }
  /** Un texte, tutoyé ou vouvoyé. */
  protected t(tu: string, vous: string) { return this.vous ? vous : tu; }

  // ───────── Les étapes ─────────
  async aller(i: number) {
    this.T.taire(); this.e.finir(); lecteur.taire(); this.T.cacher(); this.T.mettre("bas"); this.T.consigne(null); this.T.a.b.langue.c = 0; this.mains.textContent = ""; this.mains.className = "mains"; this.monde.vider(); this.v = null; this.modele = null; this.hate = null; this.preparer(i); this.nommer(i);
    this.main ??= new Main(this.monde); this.main.cacher(); const e = (this.e = new Etape()), premiere = this.i < 0; this.i = i; this.quandMoment(i); this.surveiller();
    const suite = () => { const L = this.demande?.etapes; if (!L) { if (i < this.moments.length - 1) void this.aller(i + 1); else void this.bilan(); return; } const n = L.find((x) => x > i); if (n != null) void this.aller(n); else void this.cloture(); };
    try { if (premiere && this.demande) await this.accueil(); await this.scene(i); if (e.vivante && this.demande && !this.demande.etapes.some((x) => x > i)) await this.avantLaFin(); if (e.vivante) { await e.pause(0.12); suite(); } } catch (x) { if (!(x instanceof Saut)) { console.error(x); if (e.vivante) suite(); } }
  }
  /** Le nom de l'étape, écrit deux secondes en haut de la scène : on sait toujours où l'on en est. */
  private nommer(i: number) { const n = this.moments.length; if (n > 14) return; const t = el("p", "chapitre"); t.setAttribute("aria-hidden", "true"); t.append(el("b", "", String(i + 1)), el("span", "", this.moments[i] ?? "")); this.mains.append(t); setTimeout(() => t.classList.add("part"), 2300); setTimeout(() => t.remove(), 2650); }
  /** Le devoir et le cours manqué commencent par une phrase : l'élève sait pourquoi il est là. */
  private async accueil() {
    const { mode: m, etapes } = this.demande!; if (m === "reviser") return; const d = el("div", "attend"), l = el("ol"); etapes.slice(0, 7).forEach((k) => l.append(el("li", "", this.moments[k] ?? ""))); if (etapes.length > 7) l.append(el("li", "", `et ${etapes.length - 7} autres`)); d.append(el("b", "", m === "devoir" ? this.t("Ton travail à préparer", "Votre travail à préparer") : this.t("Ce que ta classe a vu", "Ce que votre classe a vu")), l); this.mains.append(d); this.e.apres(() => d.remove());
    await this.recit(async () => { if (m === "devoir") { await this.dit("x30", "x30", "x40"); await this.dit("x31", null, null); } else { await this.dit("x32", "x32", "x41"); await this.dit("x33", "x33", "x42"); } }, false); d.classList.add("part"); await this.e.pause(0.18); d.remove();
  }
  arreter() { this.T.taire(); this.e.finir(); lecteur.taire(); this.main?.fermer(); this.monde.fermer(); this.mains.remove(); }
  protected retour(): Retour { const L = this.butsDemandes(); return { renforcer: this.aRenforcer(), quoi: this.precise(), buts: L.filter((k) => this.atteints.has(k)).length, surButs: L.length }; }
  private butsDemandes() { return this.buts.map((_, k) => k).filter((k) => !this.demande || this.demande.etapes.includes(this.buts[k].etape)); }

  /** « À renforcer : ث (l'écrire) » : la lettre dans son sens, et ce qui résiste en quelques mots. */
  private revoir(R: Retour): HTMLElement {
    const d = el("span", "revoir", "À renforcer : "), vus = new Set(R.renforcer.map((r) => R.quoi?.[r] ?? "")), arabe = (r: string) => { if (!/[ء-ي]/.test(r)) return el("bdi", "", r); const b = el("bdi"); b.append(r.length === 1 ? lettreRonde(r) : arabeEcrit(r)); return b; };
    R.renforcer.forEach((r, i) => { if (i) d.append(", "); d.append(arabe(r)); if (vus.size > 1 && R.quoi?.[r]) d.append(` (${R.quoi[r]})`); }); if (vus.size === 1 && [...vus][0]) d.append(` (${[...vus][0]})`); d.append("."); return d;
  }
  /** Tout ce que la classe a vu est fait : on le dit, on l'envoie, et on s'arrête là. La suite se découvre avec l'enseignant. */
  async cloture() {
    this.T.taire(); this.e.finir(); this.T.cacher(); this.T.mettre("bas"); this.T.consigne(null); this.main?.cacher(); this.modele = null; this.mains.textContent = ""; this.monde.vider(); this.preparer(-1); this.e = new Etape(); const D = this.demande!;
    try {
      this.fin(); const entiere = D.etapes[D.etapes.length - 1] === this.moments.length - 1, s = el("div", "cloture"), R = this.retour();
      s.append(el("b", "", D.mode === "devoir" ? this.t("Ton travail est fait.", "Votre travail est fait.") : entiere ? "La leçon est finie." : this.t("Tu es au même endroit que ta classe.", "Vous êtes au même endroit que votre classe.")), R.renforcer.length ? this.revoir(R) : el("span", "", entiere ? this.t("Relis-la demain, trois minutes.", "Relisez-la demain, trois minutes.") : this.t("La suite, c'est avec ton enseignant.", "La suite, c'est avec votre enseignant."))); this.mains.append(s); this.monde.eclat({ x: 500, y: 330 }, 12);
      const c = this.boutons([{ v: "ok", t: "Envoyer à l'enseignant" }], "bas"); await c.p; c.oter(); bruit("pose-1", 1.4); this.finie(R); await this.dit("x34", "x34", "x43"); await this.e.pause(0.25); this.quitter();
    } catch (x) { if (!(x instanceof Saut)) console.error(x); }
  }

  /** La leçon entière est finie : ses portes, ce qui reste à renforcer, et l'heure. Jamais de note, jamais de classement. */
  protected async bilan() {
    this.T.taire(); this.e.finir(); this.T.cacher(); this.T.mettre("bas"); this.T.consigne(null); this.main?.cacher(); this.modele = null; this.mains.textContent = ""; this.mains.className = "mains"; this.monde.vider(); this.v = null; this.preparer(-1); this.e = new Etape();
    try {
      this.fin(); const R = this.retour(), h = new Date(), s = el("div", "cloture"); s.append(el("b", "", `Leçon faite aujourd'hui à ${h.getHours()} h ${String(h.getMinutes()).padStart(2, "0")}`)); if (R.surButs) s.append(el("span", "", `${R.buts} ${R.buts > 1 ? "objectifs atteints" : "objectif atteint"} sur ${R.surButs}.`)); s.append(R.renforcer.length ? this.revoir(R) : el("span", "", "À refaire demain, trois minutes.")); this.mains.append(s); bruit("pose-1", 1.4); this.monde.eclat({ x: 500, y: 330 }, 14); this.finie(R);
      const f = this.boutons([{ v: "quitter", t: "Terminer" }, { v: "refaire", t: "Recommencer", fort: false }], "bas"), r = await f.p; if (r === "refaire") { this.atteints.clear(); this.recommence(); this.quandBut(this.atteints); void this.aller(0); } else this.quitter();
    } catch (x) { if (!(x instanceof Saut)) console.error(x); }
  }

  // ───────── La parole ─────────
  /** Une réplique par ton : enfant, adolescent, adulte (rien : ce ton ne dit rien). */
  protected dit(e: Id, a: Id, d: Id, o: Dire = {}): Promise<void> {
    const id = this.enfant ? e : this.vous ? d : a; if (!id) return Promise.resolve();
    if (this.hate && this.presse) { Object.values(o.surMot ?? {}).forEach((f) => f()); return Promise.resolve(); }
    return this.T.dire(this.e, id, o);
  }
  protected lance(e: Id, a: Id, d: Id, o: Dire = {}) { void this.dit(e, a, d, o).catch(() => {}); }
  /** La réponse à un geste : elle part tout de suite, même si quelqu'un parle. */
  protected reagit(e: Id, a: Id, d: Id, o: Dire = {}): Promise<void> { const id = this.enfant ? e : this.vous ? d : a, p = id ? this.T.dire(this.e, id, { ...o, genre: "reaction" }) : Promise.resolve(); p.catch(() => {}); return p; }
  /** Un petit mot de celui qui écoute, par-dessus la voix de l'autre. */
  protected aparte(e: Id, a: Id = e, d: Id = null) { const id = this.enfant ? e : this.vous ? d : a; if (id && !this.presse) void this.T.dire(this.e, id, { genre: "aparte" }).catch(() => {}); }
  /** Un encouragement, mais pas à chaque geste : sinon il ne vaut plus rien. */
  protected bravo(e: [string, number] | null, a: [string, number] | null, d: [string, number] | null, force = false) {
    const x = this.enfant ? e : this.vous ? d : a; if (!x || (!force && (this.T.parle || maintenant() - this.louange < 2.4))) return; let n = Math.floor(Math.random() * x[1]); if (n === this.derniere) n = (n + 1) % x[1]; this.derniere = n; this.louange = maintenant(); void this.T.dire(this.e, x[0], { seg: n, genre: "reaction" }).catch(() => {});
  }
  protected consigne(tu: string | null, vous: string | null = tu, ecoute = false) { this.T.consigne(this.vous ? vous : tu, ecoute ? this.t("Écoute", "Écoutez") : undefined); }

  // ───────── Un récit, qu'on peut interrompre ─────────
  protected presse = false;
  /** Un moment grave (la prière, le Coran) : aucune plaisanterie, même quand l'élève attend ou se presse. */
  protected sobre = false;
  protected pause(s: number): Promise<void> { return this.hate ? this.e.attend(Promise.race([this.e.pause(this.presse ? 0.08 : s), this.hate.p.then(() => this.e.pause(0.05))])) : this.e.pause(s); }
  /** Pendant un récit, l'élève peut agir sans attendre la fin : au premier toucher on abrège, on lui passe la main, et ils le prennent avec humour. */
  protected async recit(f: () => Promise<void>, humour = true) {
    this.hate = promesse(); this.presse = false; const h = this.hate, e = this.e;
    const lache = this.monde.prise(e, { bas: (q) => { this.monde.rond(q, this.monde.theme.accent, 12, 100, 0.45); if (this.presse) return true; this.presse = true; bruit("appui-1"); h.ok(); this.T.taire(); return true; } });
    try { await f(); } finally { lache(); if (this.hate === h) this.hate = null; }
    const p = this.presse; this.presse = false; if (p && humour && !this.sobre && e.vivante) this.impatience();
  }
  private impatience() {
    const n = this.hates++; if (n > 1) return; const L = this.enfant ? [["e111", "e112"], ["e110", "e114"]][n] : this.vous ? [["d110", "d111"], ["d112", null]][n] : [["a112", "a113"], ["a110", "a111"]][n];
    void this.T.dire(this.e, L[0]!, { genre: "reaction" }).then(() => (L[1] ? this.T.dire(this.e, L[1]!, { genre: "reaction" }) : undefined)).catch(() => {});
  }

  // ───────── La main qui montre ─────────
  /** Le geste attendu maintenant : la main le fait une fois au début, puis chaque fois que l'élève reste sans rien faire. */
  protected guide(f: (() => [Geste, Pt[]] | null) | null, apres = 0.9, aidee: (() => void) | null = null) { this.modele = f; this.main?.cacher(); this.vieux = maintenant(); this.montres = 0; this.premier = apres; this.aidee = aidee; }
  private premier = 0.9; /** Appelé quand la main montre vraiment le geste : ce n'est plus « sans aide ». */ private aidee: (() => void) | null = null;
  protected agit() { this.vieux = maintenant(); this.main?.cacher(); }
  private surveiller() {
    const e = this.e, svg = this.monde.svg; let muet = 0; e.ecoute(svg, "pointerdown", () => this.agit(), { capture: true } as AddEventListenerOptions); e.ecoute(this.mains, "pointerdown", () => this.agit(), { capture: true } as AddEventListenerOptions);
    const i = setInterval(() => {
      if (!this.modele || !this.main || this.main.montre) return; const d = maintenant() - this.vieux; if (this.T.repond) return;
      if (d > (this.montres ? 6 : this.premier)) { const g = this.modele(); if (!g) return; this.montres++; this.aidee?.(); this.vieux = maintenant() + 1.6; void this.main.montrer(g[0], g[1], this.montres === 1 ? 1 : 2); }
      // Un long silence : ils lui laissent le temps, avec douceur, une seule fois par leçon.
      if (this.montres >= 2 && !this.sobre && !this.T.parle && ++muet === 6 && this.silences++ === 0) void this.T.dire(e, this.vous ? "x22" : "x10").then(() => this.T.dire(e, this.vous ? "x23" : "x11")).catch(() => {});
    }, 250); e.apres(() => clearInterval(i));
  }

  // ───────── Les boutons ─────────
  protected boutons<V extends string>(L: { v: V; t: string; fort?: boolean; ar?: string; sous?: string }[], classe = ""): { p: Promise<V>; boites: Record<V, HTMLButtonElement>; oter: () => void } {
    const { p, ok } = promesse<V>(), d = el("div", `rang ${classe}`), boites = {} as Record<V, HTMLButtonElement>;
    L.forEach((x) => { const b = el("button", x.fort === false ? "choix" : "choix fort"); b.type = "button"; if (x.ar) { const a = el("span", "ar"); a.append(lettreRonde(x.ar)); b.append(a); } if (x.t) b.append(el("span", "t", x.t)); if (x.sous) b.append(el("span", "sous", x.sous)); b.addEventListener("click", () => { bruit("appui-1"); b.classList.add("pris"); ok(x.v); }); d.append(b); boites[x.v] = b; });
    this.mains.append(d); const oter = () => { d.classList.add("part"); setTimeout(() => d.remove(), 200); }; this.e.apres(() => d.remove()); const reponse = this.e.attend(p); reponse.catch(() => {}); return { p: reponse, boites, oter };
  }
  /** Le bouton pour continuer. */
  protected async continuer(t = "Continuer", classe = "") { const c = this.boutons([{ v: "ok", t }], classe); await c.p; c.oter(); }

  // ───────── Les objectifs ─────────
  /** Les portes à allumer : une par objectif. Montrées au début, puis à chaque objectif atteint. */
  private voile(oui: boolean) { const m = this.monde, d = m.devant; if (oui && !this.v) { this.v = svg("rect", { x: -6000, y: -6000, width: 13000, height: 13000, fill: m.theme.ciel, class: "voile" }); d.insertBefore(this.v, null); } else if (!oui && this.v) { const v = this.v; this.v = null; v.classList.add("part"); setTimeout(() => v.remove(), 260); } }
  private v: SVGRectElement | null = null;
  private dessinerPortes(neuve = -1): Corps[] {
    const m = this.monde, L = this.butsDemandes(), n = L.length, l = Math.min(200, 860 / Math.max(1, n) - 26); this.voile(true);
    return L.map((k, j) => {
      const oui = this.atteints.has(k) && k !== neuve, g = new Corps(m, "", { x: 500 + ((n - 1) / 2 - j) * (l + 26), y: 540, k: 0.6, o: 0 }, m.devant), dessin = (allumee: boolean) => `<path d="${arche(l, l * 1.72)}" fill="${allumee ? m.theme.accent : m.theme.carte}" ${allumee || m.ton !== "adulte" ? "" : `stroke="${m.theme.filet}" stroke-width="5"`} opacity="${allumee || m.ton === "adulte" ? 1 : 0.32}"/><path d="${arche(l * 0.66, l * 1.3)}" transform="translate(0 ${l * 0.21})" fill="${allumee ? "#fff" : m.theme.surCarte}" opacity="${allumee ? 0.92 : 0.1}"/>${allumee ? `<circle cy="${l * 0.16}" r="${l * 0.13}" fill="${m.ton === "adulte" ? m.theme.accent : "#6538E4"}"/>` : ""}`;
      g.g.innerHTML = dessin(oui); (g as Corps & { allumer?: () => void }).allumer = () => { g.g.innerHTML = dessin(true); g.bondit(1.5); }; setTimeout(() => g.vers({ y: 470, k: 1, o: 1 }), j * 80); return g;
    });
  }
  /** Au début : combien de portes, et ce qu'il y a derrière. */
  protected async annoncerButs(dire: () => Promise<void>) {
    const G = this.dessinerPortes(), l = el("ol", "buts"); this.butsDemandes().forEach((k) => l.append(el("li", "", this.buts[k].nom))); this.mains.append(l); this.e.apres(() => l.remove());
    await this.recit(dire); await this.pause(0.25); l.classList.add("part"); this.voile(false); G.forEach((g, i) => setTimeout(() => g.vers({ y: -260, o: 0 }, 9, 1), i * 40)); await this.e.pause(0.28); l.remove(); G.forEach((g) => g.oter());
  }
  /** Un objectif est atteint : on le retient, et sa porte s'allume en haut de la page. Rend faux s'il l'était déjà, ou s'il n'est pas demandé. */
  protected valider(k: number) { if (this.atteints.has(k) || !this.butsDemandes().includes(k)) return false; this.atteints.add(k); this.quandBut(this.atteints); return true; }
  /** La même chose, avec la scène des portes : la porte s'allume devant lui. */
  protected async but(k: number, atteint = true) {
    if (!atteint || !this.valider(k)) return; this.guide(null); this.consigne(null);
    const L = this.butsDemandes(), G = this.dessinerPortes(k), g = G[L.indexOf(k)] as Corps & { allumer: () => void }, nom = el("p", "but-dit", this.buts[k].nom); this.mains.append(nom); this.e.apres(() => nom.remove()); await this.e.pause(calme ? 0.2 : 0.5);
    g.allumer(); bruit("bulle-2", 1.5); this.monde.rond({ x: g.x.c, y: 470 }, this.monde.theme.accent, 70, 260); this.monde.eclat({ x: g.x.c, y: 380 }, 14); const n = this.atteints.size - 1, tout = L.every((x) => this.atteints.has(x)), id = this.motDuBut(n, tout); await (id ? this.T.dire(this.e, id[0], { seg: id[1], genre: "reaction" }) : this.e.pause(0.9)); await this.e.pause(0.45);
    nom.remove(); this.voile(false); G.forEach((x, i) => setTimeout(() => x.vers({ y: -260, o: 0 }, 9, 1), i * 40)); await this.e.pause(0.26); G.forEach((x) => x.oter());
  }
  /** Ce qu'ils disent quand une porte s'allume : [réplique, morceau]. */
  protected motDuBut(_n: number, _tout: boolean): [string, number] | null { return null; }

  // ───────── Une parole à dire : l'arabe en grand, la voix du lecteur, et une perle par fois ─────────
  /** Touche la carte : le lecteur la dit (s'il est là), l'élève la répète, une perle se remplit. */
  protected async parole(nom: NomParole, o: { fois?: number; haut?: boolean; suite?: boolean } = {}) {
    const P = PAROLES[nom], fois = o.fois ?? P.fois, d = el("div", `parole ${o.haut ? "en-haut" : ""}`), b = el("button", "dire"), a = arabeEcrit(P.ar), perles = el("span", "perles"); b.type = "button"; if (P.ar.length > 60) d.classList.add("longue");
    const id = `p-${nom}`, hp = el("span", `hp ${lecteur.a(id) ? "" : "vide"}`); hp.innerHTML = `<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 9.5h3.5L12 5.5v13L7.5 14.5H4Z"/><path d="M15.5 9.2a4 4 0 0 1 0 5.6M18 6.8a7.4 7.4 0 0 1 0 10.4"/></svg>`;
    this.T.recueillir(true); this.e.apres(() => this.T.recueillir(false)); b.append(a, el("span", "tr", P.tr), el("span", "fr", P.fr)); const pied = el("span", "pied-parole"); pied.append(hp, perles); b.append(pied); for (let i = 0; i < fois; i++) perles.append(el("i")); d.append(b); this.mains.append(d); this.e.apres(() => d.remove());
    this.consigne(fois > 1 ? `Dis-le ${fois} fois. À chaque fois, touche la carte.` : "Dis-le, puis touche la carte.", fois > 1 ? `Dites-le ${fois} fois. À chaque fois, touchez la carte.` : "Dites-le, puis touchez la carte."); this.guide(null);
    const { p, ok } = promesse(); let n = 0, libre = true;
    b.addEventListener("click", () => {
      if (!libre || n >= fois) return; this.agit(); const s = lecteur.jouer(id); if (s) this.T.taire(); else this.avouer(hp); bruit("pose-2", s ? 0.5 : 1.2); (perles.children[n++] as HTMLElement).classList.add("plein"); b.classList.remove("bat"); void b.offsetWidth; b.classList.add("bat");
      if (n >= fois) setTimeout(ok, Math.max(480, s * 1000 + 150)); else { libre = false; setTimeout(() => (libre = true), Math.max(260, s * 800)); }
    }); await this.e.attend(p); this.T.recueillir(false); this.consigne(null); d.classList.add("part"); await this.e.pause(0.2); d.remove();
  }
  /** Le lecteur n'a pas encore enregistré ce son : on le dit une fois, simplement, et la leçon continue. */
  protected avouer(hp?: HTMLElement) { hp?.classList.add("tremble"); setTimeout(() => hp?.classList.remove("tremble"), 400); if (this.avoue) return; this.avoue = true; const s = el("p", "aveu", "Ici, la voix du lecteur. Elle n'est pas encore enregistrée."); this.mains.append(s); setTimeout(() => s.remove(), 3600); }
  /** Joue un son du lecteur au toucher ; dit la vérité s'il manque. Rend vrai s'il a été entendu. */
  protected entendre(id: string) { const s = lecteur.jouer(id); if (!s) this.avouer(); return s > 0; }
  protected pioche = pioche;
}
