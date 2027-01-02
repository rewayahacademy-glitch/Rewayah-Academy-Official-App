/**
 * Le socle de tous les supports vivants (les lettres, les ablutions, la prière, le Coran aux grands mots) : les étapes, ce qu'on demande
 * à l'élève, les objectifs, la parole, la main qui montre, les boutons, la fin et ce qui repart vers l'enseignant.
 *
 * Un support n'écrit que ses scènes. Tout le reste est ici, une seule fois.
 */
import { calme, el, Etape, maintenant, promesse, Pt, Saut, svg } from "./base";
import { icone, NomIcone } from "./icones";
import { arabeEcrit, apprendre, Bilan, Hote, liste } from "./invocation";
import { Geste, Main } from "./main";
import { retenir, retenu } from "./memoire";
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
export type Donnees = { fatiha: string[]; mot: string; verset: { fr: string; ref: string }; mots: Record<string, string>; coran: { s: number; nom: string; titre: string; v: string[]; basmala: string }[] };
const pioche = <T,>(l: readonly T[]) => l[Math.floor(Math.random() * l.length)];
export const arche = (l: number, h: number) => `M${-l / 2} ${h / 2} V ${-h / 2 + l / 2} A ${l / 2} ${l / 2} 0 0 1 ${l / 2} ${-h / 2 + l / 2} V ${h / 2} Z`;
type Id = string | null;

export abstract class Support {
  abstract get moments(): readonly string[];
  /** Ce que l'élève doit savoir faire à la fin : chaque objectif atteint allume une porte. */
  abstract readonly buts: But[];
  demande: Demande | null = null; monde!: Monde; e = new Etape(); i = -1; mains = el("div", "mains");
  /** La place donnée à ce que l'élève touche : la scène ; une carte, plus haute ; ou toute la page, sans les personnages. */
  vue: "scene" | "carte" | "plein" = "scene"; recadrer: (doux: boolean) => void = () => {}; protected voir(v: Support["vue"]) { if (v !== "scene") this.mains.querySelector(".chapitre")?.remove(); if (this.vue === v) return; this.vue = v; this.recadrer(true); }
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
  /** Le dessin de la première image, dans l'application, avant « Commencer ». */
  protected premiere(): void { this.fin(); }
  /** Remet la scène à neuf avant une étape. */
  protected preparer(_i: number): void {}
  /** Des traits du décor s'effacent à la fin : on lit à leur place, et aucun ne passe dans les mots. */
  protected traits(lesquels: string, oui: boolean) { this.monde.decor.querySelectorAll<SVGElement>(lesquels).forEach((x) => { x.style.transition = "opacity .25s"; x.style.opacity = oui ? "" : "0"; }); }

  protected get enfant() { return this.ton === "enfant"; }
  protected get vous() { return this.ton === "adulte"; }
  /** En révision, on ne raconte plus : on interroge. */
  protected get court() { return this.demande?.mode === "reviser"; }
  /** Un texte, tutoyé ou vouvoyé. */
  protected t(tu: string, vous: string) { return this.vous ? vous : tu; }

  // ───────── Les étapes ─────────
  /** Tout s'arrête, la scène est vide : prêt pour une étape, ou pour les paroles seules. L'étape se ferme avant la voix : sinon, la phrase qui se tait ferait continuer l'ancienne étape dans la nouvelle. */
  private vider() { this.e.finir(); this.T.taire(); lecteur.taire(); this.T.cacher(); this.T.repos(false); this.T.mettre("bas"); this.T.consigne(null); this.T.a.b.langue.c = 0; this.mains.textContent = ""; this.mains.className = "mains"; this.monde.vider(); this.v = null; this.modele = null; this.hate = null; this.voir("scene"); this.main ??= new Main(this.monde); this.main.cacher(); }
  /** Une étape qui coule dans la suivante sans qu'on demande rien (les pages du Coran, qui ont leurs propres boutons). */
  protected enchaine(_i: number) { return false; }
  /** L'étape d'après, ou rien : la leçon, ou ce que l'enseignant a demandé, est finie. */
  private apres(i: number) { const L = this.demande?.etapes; return L ? L.find((x) => x > i) ?? null : i < this.moments.length - 1 ? i + 1 : null; }
  /** L'élève a demandé à refaire cette étape : on ne raconte pas l'histoire une seconde fois. */
  protected refait = false;
  async aller(i: number, refait = false) {
    this.refait = refait; this.vider(); this.preparer(i); this.nommer(i); if (this.seul) { this.seul = false; this.quandSeul(false); }
    const e = (this.e = new Etape()), premiere = this.i < 0; this.i = i; this.quandMoment(i); this.surveiller();
    const suite = () => { const n = this.apres(i); if (n !== null) void this.aller(n); else if (this.demande) void this.cloture(); else void this.bilan(); };
    try { if (premiere && this.demande) await this.accueil(); await this.scene(i); if (e.vivante && this.demande && this.apres(i) === null) await this.avantLaFin(); if (e.vivante) { const n = this.apres(i); if (n !== null && !this.enchaine(i)) { if ((await this.finEtape(n)) === "refaire") { void this.aller(i, true); return; } } else await e.pause(0.12); suite(); } } catch (x) { if (!(x instanceof Saut)) { console.error(x); if (e.vivante) suite(); } }
  }
  /**
   * Après chaque étape (directeur, 22/12/2026 : « le professionnalisme des interactions avant, pendant et après chaque action ») : ce qu'il a fait
   * reste sous ses yeux, il peut le refaire, et il sait ce qui vient. S'il ne touche à rien, la suite arrive seule ; pas pour l'adulte.
   */
  private async finEtape(n: number): Promise<"suite" | "refaire"> {
    this.guide(null); this.consigne(null); this.T.repos(true); const c = this.boutons([{ v: "refaire", t: "Refaire", fort: false, ic: "encore" }, { v: "suite", t: "Continuer", sous: this.moments[n], ic: "suite" }], "bas apres"), b = c.boites.suite; let touche = false;
    this.e.ecoute(this.mains.parentElement!.parentElement!, "pointerdown", () => { touche = true; b.classList.remove("remplit"); }, { capture: true } as AddEventListenerOptions); const jamais = new Promise<never>(() => {});
    const seule = async (): Promise<"suite"> => { await this.T.silence(this.e, 9); await this.e.pause(0.5); if (touche) return jamais; b.style.setProperty("--d", "6s"); b.classList.add("remplit"); await this.e.pause(6); return touche ? jamais : "suite"; };
    const r = await this.e.attend(this.vous || calme ? c.p : Promise.race([c.p, seule()])); this.T.taire(); this.T.repos(false); c.oter(); await this.e.pause(0.12); return r;
  }

  // ───────── Sans les gestes ─────────
  /** Les paroles que ce support apprend : elles s'écoutent, se répètent et se récitent aussi toutes seules. */
  readonly paroles: NomParole[] = [];
  /** Le nom du bouton qui ouvre ce support sans les gestes ni les personnages, ou rien. */
  get simple(): string | null { return this.paroles.length ? "Les paroles" : null; }
  /** Le dessin de ce bouton ; ce support se joue avec Bilal et Khadija ; il se feuillette, page après page ; les étapes ont changé. */
  readonly iconeSimple: NomIcone = "liste"; get joue() { return true; } get feuillete() { return false; } refaire: () => void = () => {};
  /** On est dans cette lecture simple. */
  seul = false; quandSeul: (oui: boolean) => void = () => {}; /** Ce qui s'écrit en haut pendant cette lecture, et le bouton des réglages s'il y en a. */ titre: HTMLElement | null = null; reglages: (() => void) | null = null;
  async sansGestes() { this.vider(); this.preparer(-1); this.e = new Etape(); this.seul = true; this.surveiller(); this.T.mettre("sortis"); this.voir("plein"); try { await this.lecture(); } catch (x) { if (!(x instanceof Saut)) console.error(x); } }
  /** D'une façon à l'autre, sans perdre sa place. */
  basculer() { if (this.seul) void this.aller(Math.max(0, this.i)); else void this.sansGestes(); }
  protected titreParoles = "Les paroles";
  /** Ce qui s'ajoute à la liste des paroles (la Fatiha, dans la prière). */
  protected autres(): { t: string; sous: string; v: string; f: () => Promise<void> }[] { return []; }
  protected async lecture() { const A = this.autres(); this.titre = el("span", "titre-p", this.titreParoles); this.e.apres(() => { this.titre = null; }); this.quandSeul(true); for (;;) { this.consigne(null); const x = await liste({ e: this.e, mains: this.mains }, this.paroles, this.titreParoles, this.apprises, A), autre = A.find((a) => a.v === x); if (autre) await autre.f(); else { const n = x as NomParole; this.noterParole(n, await apprendre(this.hote(), n, { fois: PAROLES[n].fois, fin: "Les paroles", parCoeur: true, image: this.imageDe(n) })); } } }
  /** Le dessin du geste pendant lequel une parole se dit, s'il y en a un. */
  protected imageDe(_n: NomParole): string | undefined { return undefined; }
  /** Le nom de l'étape, écrit deux secondes en haut de la scène : on sait toujours où l'on en est. */
  private nommer(i: number) { const n = this.moments.length; if (n > 14) return; const t = el("p", "chapitre"); t.setAttribute("aria-hidden", "true"); t.append(el("b", "", String(i + 1)), el("span", "", this.moments[i] ?? "")); this.mains.append(t); setTimeout(() => t.classList.add("part"), 2300); setTimeout(() => t.remove(), 2650); }
  /** Le devoir et le cours manqué commencent par une phrase : l'élève sait pourquoi il est là. */
  private async accueil() {
    const { mode: m, etapes } = this.demande!; if (m === "reviser") return; const d = el("div", "attend"), l = el("ol"); etapes.slice(0, 7).forEach((k) => l.append(el("li", "", this.moments[k] ?? ""))); if (etapes.length > 7) l.append(el("li", "", `et ${etapes.length - 7} autres`)); d.append(el("b", "", m === "devoir" ? this.t("Ton travail à préparer", "Votre travail à préparer") : this.t("Ce que ta classe a vu", "Ce que votre classe a vu")), l); this.mains.append(d); this.e.apres(() => d.remove());
    await this.recit(async () => { if (m === "devoir") { await this.dit("x30", "x30", "x40"); await this.dit("x31", null, null); } else { await this.dit("x32", "x32", "x41"); await this.dit("x33", "x33", "x42"); } }, false); d.classList.add("part"); await this.e.pause(0.18); d.remove();
  }
  arreter() { this.e.finir(); this.T.taire(); lecteur.taire(); this.main?.fermer(); this.monde.fermer(); this.mains.remove(); }
  protected retour(): Retour { const L = this.butsDemandes(), P = this.paroles.filter((n) => this.bilans[n] && this.apprises[n] === "renforcer").map((n) => PAROLES[n].nom); return { renforcer: [...this.aRenforcer(), ...P], quoi: this.precise(), buts: L.filter((k) => this.atteints.has(k)).length, surButs: L.length }; }
  private butsDemandes() { return this.buts.map((_, k) => k).filter((k) => !this.demande || this.demande.etapes.includes(this.buts[k].etape)); }

  /** « À renforcer : ث (l'écrire) » : la lettre dans son sens, et ce qui résiste en quelques mots. `n` : les premiers seulement, « et 3 autres » ; `quoi` nul : les noms seuls. */
  private revoir(R: Retour, n = R.renforcer.length, quoi: Retour["quoi"] | null = R.quoi): HTMLElement {
    const d = el("span", "revoir", "À renforcer : "), L = R.renforcer.slice(0, n), reste = R.renforcer.length - L.length, vus = new Set(R.renforcer.map((r) => quoi?.[r] ?? "")), mot = (r: string): string | HTMLElement => { if (!/[ء-ي]/.test(r)) return r.replace(/« /g, "«\u00a0").replace(/ »/g, "\u00a0»"); const b = el("bdi"); b.append(r.length === 1 ? lettreRonde(r) : arabeEcrit(r)); return b; };
    L.forEach((r, i) => { if (i) d.append(!reste && i === L.length - 1 && L.length > 1 && !quoi ? " et " : ", "); d.append(mot(r)); if (vus.size > 1 && quoi?.[r]) d.append(` (${quoi[r]})`); }); if (vus.size === 1 && [...vus][0]) d.append(` (${[...vus][0]})`); if (reste) d.append(` et ${reste} ${reste > 1 ? "autres" : "autre"}`); d.append("."); return d;
  }
  /**
   * La liste tient entre le dessin et les boutons, sur tous les écrans : elle se raccourcit autant qu'il le faut (les précisions d'abord, les noms ensuite), et
   * recommence quand on tourne le téléphone.
   */
  private tient(s: HTMLElement, R: Retour) {
    const ajuste = () => { const b = this.mains.querySelector<HTMLElement>(".rang:not(.part)"); if (!b || !s.isConnected) return; const N = R.renforcer.length; for (let k = R.quoi ? -1 : 0; k < N; k++) { s.querySelector(".revoir")!.replaceWith(this.revoir(R, N - Math.max(0, k), k < 0 ? R.quoi : null)); if (s.offsetTop + s.offsetHeight <= b.offsetTop - 4) break; } };
    if (!R.renforcer.length) return; ajuste(); addEventListener("resize", ajuste); this.e.apres(() => removeEventListener("resize", ajuste));
  }
  /** Tout ce que la classe a vu est fait : on le dit, on l'envoie, et on s'arrête là. La suite se découvre avec l'enseignant. */
  async cloture() {
    this.e.finir(); this.T.taire(); this.T.cacher(); this.T.mettre("bas"); this.T.consigne(null); this.voir("scene"); this.main?.cacher(); this.modele = null; this.mains.textContent = ""; this.monde.vider(); this.preparer(-1); this.e = new Etape(); const D = this.demande!;
    try {
      this.fin(); const entiere = D.etapes[D.etapes.length - 1] === this.moments.length - 1, s = el("div", "cloture"), R = this.retour();
      s.append(el("b", "", D.mode === "devoir" ? this.t("Ton travail est fait.", "Votre travail est fait.") : entiere ? "La leçon est finie." : this.t("Tu es au même endroit que ta classe.", "Vous êtes au même endroit que votre classe.")), R.renforcer.length ? this.revoir(R) : el("span", "", entiere ? this.t("Relis-la demain, trois minutes.", "Relisez-la demain, trois minutes.") : this.t("La suite, c'est avec ton enseignant.", "La suite, c'est avec votre enseignant."))); this.mains.append(s); this.monde.eclat({ x: 500, y: 330 }, 12);
      const c = this.boutons([{ v: "ok", t: "Envoyer à l'enseignant" }], "bas"); this.tient(s, R); await c.p; c.oter(); bruit("pose-1", 1.4); this.finie(R); await this.dit("x34", "x34", "x43"); await this.e.pause(0.25); this.quitter();
    } catch (x) { if (!(x instanceof Saut)) console.error(x); }
  }

  /** La leçon entière est finie : ses portes, ce qui reste à renforcer, et l'heure. Jamais de note, jamais de classement. */
  protected async bilan() {
    this.e.finir(); this.T.taire(); this.T.cacher(); this.T.mettre("bas"); this.T.consigne(null); this.voir("scene"); this.main?.cacher(); this.modele = null; this.mains.textContent = ""; this.mains.className = "mains"; this.monde.vider(); this.v = null; this.preparer(-1); this.e = new Etape();
    try {
      this.fin(); const R = this.retour(), h = new Date(), s = el("div", "cloture"); s.append(el("b", "", `Leçon faite aujourd'hui à ${h.getHours()} h ${String(h.getMinutes()).padStart(2, "0")}`)); if (R.surButs) s.append(el("span", "", `${R.buts} ${R.buts > 1 ? "objectifs atteints" : "objectif atteint"} sur ${R.surButs}.`)); s.append(R.renforcer.length ? this.revoir(R) : el("span", "", "À refaire demain, trois minutes.")); this.mains.append(s); bruit("pose-1", 1.4); this.monde.eclat({ x: 500, y: 330 }, 14); this.finie(R);
      const f = this.boutons([{ v: "quitter", t: "Terminer" }, { v: "refaire", t: "Recommencer", fort: false }], "bas"); this.tient(s, R); const r = await f.p; if (r === "refaire") { this.atteints.clear(); this.bilans = {}; this.dits.clear(); this.recommence(); this.quandBut(this.atteints); void this.aller(0); } else this.quitter();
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

  /** Une petite remarque pour rire : elle attend que personne ne parle ; trop tard, elle ne se dit pas. */
  protected remarque(e: Id, a: Id = null, d: Id = null, o: Dire = {}, max = 2.6) { const id = this.enfant ? e : this.vous ? d : a; if (id) void this.T.silence(this.e, max).then((oui) => (oui ? this.T.dire(this.e, id, { ...o, genre: "reaction" }) : undefined)).catch(() => {}); }

  // ───────── Un récit, qu'on peut interrompre ─────────
  protected presse = false;
  /** Un moment grave (la prière, le Coran) : aucune plaisanterie, même quand l'élève attend ou se presse. */
  protected sobre = false;
  protected pause(s: number): Promise<void> { return this.hate ? this.e.attend(Promise.race([this.e.pause(this.presse ? 0.08 : s), this.hate.p.then(() => this.e.pause(0.05))])) : this.e.pause(s); }
  /**
   * Un récit s'écoute jusqu'au bout. Un enfant touche l'écran sans y penser : avant le 02/01/2027, ce seul toucher faisait taire toute l'histoire (directeur :
   * « ils disent quelques mots au début et c'est bon, ils s'arrêtent »). Maintenant il touche la bulle pour passer une phrase ; un plus grand qui insiste
   * (trois touchers) abrège, et celui qui parle finit sa phrase.
   */
  protected async recit(f: () => Promise<void>, humour = true) {
    this.hate = promesse(); this.presse = false; const h = this.hate, e = this.e; let touchers = 0;
    const lache = this.monde.prise(e, { bas: (q) => { this.monde.rond(q, this.monde.theme.accent, 12, 100, 0.45); if (this.presse || this.enfant || ++touchers < 3) return true; this.presse = true; bruit("appui-1"); h.ok(); this.T.conclure(); return true; } });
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
  protected boutons<V extends string>(L: { v: V; t: string; fort?: boolean; ar?: string; sous?: string; ic?: NomIcone }[], classe = ""): { p: Promise<V>; boites: Record<V, HTMLButtonElement>; oter: () => void } {
    const { p, ok } = promesse<V>(), d = el("div", `rang ${classe}`), boites = {} as Record<V, HTMLButtonElement>;
    L.forEach((x) => { const b = el("button", x.fort === false ? "choix" : "choix fort"); b.type = "button"; if (x.ar) { const a = el("span", "ar"); a.append(lettreRonde(x.ar)); b.append(a); } if (x.ic) b.insertAdjacentHTML("beforeend", icone(x.ic)); if (x.t) b.append(el("span", "t", x.t)); if (x.sous) b.append(el("span", "sous", x.sous)); b.addEventListener("click", () => { bruit("appui-1"); b.classList.add("pris"); ok(x.v); }); d.append(b); boites[x.v] = b; });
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

  // ───────── Une parole à dire, à relire et à apprendre (invocation.ts) ─────────
  /** Ce que chaque parole est devenue dans cette leçon, et ce que l'appareil en retient. */
  protected bilans: Partial<Record<NomParole, Bilan>> = {}; protected apprises: Record<string, "sue" | "renforcer"> = retenu("paroles", {}); private dits = new Set<string>();
  private noterParole(n: NomParole, r: Bilan) { const v = this.bilans[n]; this.bilans[n] = { dites: (v?.dites ?? 0) + r.dites, essaye: !!v?.essaye || r.essaye, sue: !!v?.sue || r.sue }; if (r.essaye) { this.apprises = { ...this.apprises, [n]: r.sue ? "sue" : "renforcer" }; retenir("paroles", this.apprises); } }
  /** Ces paroles ont été répétées, ou dites de mémoire (celles qu'on n'a pas rencontrées ne comptent pas). */
  protected parolesDites(L: NomParole[]) { return L.every((n) => { const b = this.bilans[n]; return !b || b.sue || b.dites >= 3; }) && L.some((n) => this.bilans[n]); }
  /** Le milieu d'un bouton, dans la scène : là où la main se pose. */
  protected endroit(b: Element): Pt { const r = b.getBoundingClientRect(), s = this.monde.svg.getBoundingClientRect(); return { x: (r.left + r.width / 2 - s.left - this.monde.ox) / this.monde.echelle, y: (r.top + r.height / 2 - s.top - this.monde.oy) / this.monde.echelle }; }
  private hote(): Hote {
    const P = { ecoute: ["x50", "x60"], repete: ["x51", "x61"], memoire: ["x52", "x62"], longue: ["x53", "x63"], sue: ["x54", "x64"] } as const;
    return {
      e: this.e, mains: this.mains, vous: this.vous, taire: () => this.T.taire(), avouer: (id) => this.avouer(undefined, id), consigne: (tu, vous = tu) => this.consigne(tu, vous), montre: (c, apres = 2.6) => this.guide(c ? () => { const b = c(); return b ? ["toucher", [this.endroit(b)]] : null; } : null, this.vous ? apres + 3 : apres),
      dit: (q) => { if (this.seul || this.dits.has(q)) return Promise.resolve(); this.dits.add(q); const p = this.T.dire(this.e, P[q][this.vous ? 1 : 0]); p.catch(() => {}); /* on peut quitter la carte pendant la phrase */ return p; },
    };
  }
  /** Ouvre la carte d'une parole. Elle reste là tant que l'élève en a besoin : c'est lui qui continue. */
  protected async parole(nom: NomParole, o: { fois?: number; image?: string } = {}) {
    this.guide(null); this.consigne(null); this.T.recueillir(true); this.e.apres(() => this.T.recueillir(false)); this.voir("carte");
    const r = await apprendre(this.hote(), nom, { fois: o.fois ?? PAROLES[nom].fois, connue: !!this.bilans[nom], interroge: this.court && !this.bilans[nom], parCoeur: this.demande?.mode === "devoir", image: o.image }); this.noterParole(nom, r); this.T.recueillir(false); this.guide(null); this.consigne(null); this.voir("scene"); return r;
  }
  /** Le lecteur n'a pas encore enregistré ce son : on le dit une fois, simplement, et la leçon continue. `ferme` : sa voix est là, c'est le son de l'appareil qui s'est fermé. */
  protected avouer(hp?: HTMLElement, id?: string, ferme = !!id && lecteur.a(id)) {
    hp?.classList.add("tremble"); setTimeout(() => hp?.classList.remove("tremble"), 400); if (this.avoue) return; const perdue = !!id && lecteur.attendu(id); this.avoue = true; if (perdue || ferme) { if (!ferme) void lecteur.preparer(id); setTimeout(() => { this.avoue = false; }, ferme ? 3600 : 6000); }
    this.aveu(ferme ? `Le son ne s'est pas ouvert. ${this.t("Touche", "Touchez")} encore.` : perdue ? `Ici, la voix du lecteur. Le son n'arrive pas : ${this.t("réessaie", "réessayez")} dans un instant.` : "Ici, la voix du lecteur. Elle n'est pas encore enregistrée.");
  }
  /** Une phrase courte en bas de la scène, qui s'efface seule. */
  protected aveu(t: string) { this.mains.querySelector(".aveu")?.remove(); const s = el("p", "aveu", t); this.mains.append(s); setTimeout(() => s.remove(), 3600); }
  /** Joue un son du lecteur au toucher ; dit la vérité s'il manque. Rend vrai s'il a été entendu. */
  protected entendre(id: string) { const s = lecteur.jouer(id); if (!s) this.avouer(undefined, id); return s > 0; }
  protected pioche = pioche;
}
