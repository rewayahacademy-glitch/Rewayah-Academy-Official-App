/**
 * Le Coran aux grands mots, seulement le texte (directeur, 22/12/2026 : « désactiver les personnages et de lire seulement le texte, comme un Coran
 * normal, mais hyper agrandi. On doit pouvoir aussi passer d'un verset à l'autre […] On doit aussi pouvoir répéter le même verset plusieurs fois »).
 *
 * Page après page, de la Fatiha à An-Nâs, dans l'ordre du mushaf : la page suivante est à gauche, on la tire du doigt vers la droite. Rien ne se
 * joue, rien ne presse, rien ne s'anime. Un verset est choisi ; on l'écoute autant de fois qu'on veut, on passe au suivant ou au précédent, on
 * cache les mots pour réciter. Tout se retient : on revient au même verset, à la même taille.
 */
import { calme, chaque, el, Etape, maintenant, Saut } from "../../moteur/base";
import { icone, NomIcone } from "../../moteur/icones";
import { retenir, retenu } from "../../moteur/memoire";
import { lireA, Recitation, taireRecitation } from "../../moteur/recitation";
import type { Donnees } from "../../moteur/support";
import { bruit, SonFerme, sonOuvert, sonPret, veiller } from "../../moteur/voix";
import { chiffre, LATIN, mettreEnPages, Mot, Page, plusLarge, Sourate } from "./pages";

type Fond = "papier" | "blanc" | "nuit"; type Qui = "cheikh" | "moi" | "enfants"; type Quoi = "sourate" | "verset" | "passage";
type Reglages = { s: number; v: number; taille: 0 | 1 | 2; fond: Fond; qui: Qui; /** Combien de fois le verset se répète ; 0 : sans fin. */ fois: number; /** Ce que « Écouter » lit. */ quoi: Quoi; /** 1 : la vitesse du cheikh. */ vitesse: number };
const DEPART: Reglages = { s: 1, v: 1, taille: 1, fond: "papier", qui: "cheikh", fois: 1, quoi: "sourate", vitesse: 1 }, FOIS = [1, 3, 5, 0];
/** La grandeur des mots : une part de la largeur de la page, et un plafond pour les grands écrans. */
const EM = [[0.135, 92], [0.175, 126], [0.235, 168]] as const, LIGNE = 1.8;
type Place = { b: HTMLButtonElement; m: Mot };

export class Mushaf {
  d = el("section", "mushaf"); titre = el("button", "titre-m"); private livre = el("div", "livre-m"); private bas = el("div", "bas-m"); private avis = el("div", "etat-m"); private numero = el("span", "numero-m"); private fil = el("input", "fil-m"); private encore = el("button", "encore-m", "Réessayer"); /** Le passage à répéter, dans la sourate ouverte. */ private passage = { s: 0, de: 1, a: 1 }; /** On est allé jusqu'au bout : « Écouter » reprend au début. */ private auBout = false; /** Ce qui empêche d'entendre ; reste écrit jusqu'à ce qu'on réessaie. */ private echec = ""; private ditLa: ReturnType<typeof setTimeout> | undefined;
  private o: Reglages; private S!: Sourate; private P: Page[] = []; private i = 0; private n = 1; private em = 60; private vue: { d: HTMLElement; mots: Place[]; i: number } | null = null; private R: Recitation | null = null; private f = new Etape(); private vie = new Etape(); private joue = false; private charge = false; private cache = false; private B = {} as Record<"avant" | "fois" | "joue" | "cache" | "apres", HTMLButtonElement>; private veille: any = null; private taille: ResizeObserver; private depose: ReturnType<typeof setTimeout> | undefined;
  /** `seule` : une seule sourate, ouverte au milieu d'une autre leçon (la Fatiha, dans la prière) ; `fin` : le bouton qui y ramène. */
  constructor(hote: HTMLElement, private D: Donnees, private vous: boolean, ou?: { s: number; v?: number }, private seule = false, fin?: { t: string; f: () => void }) {
    this.o = { ...DEPART, ...retenu<Partial<Reglages>>("mushaf", {}), ...(ou ? { s: ou.s, v: ou.v ?? 1 } : {}) }; if (seule) this.d.classList.add("seule"); this.d.dataset.fond = this.o.fond; this.d.setAttribute("aria-label", "Le Coran, en grands mots");
    this.livre.dir = "rtl"; this.livre.lang = "ar"; this.titre.type = "button"; this.titre.addEventListener("click", () => this.choisir());
    // Le pied de la page : où l'on est dans le livre, et de quoi tourner. Il est sur le papier, pas avec les commandes de la voix.
    const page = (sens: 1 | -1, t: string, i: NomIcone) => { const b = el("button", "page-m"); b.type = "button"; b.setAttribute("aria-label", t); b.title = t; b.innerHTML = icone(i); b.addEventListener("click", () => { bruit("appui-1", 0.6); this.tourner(sens); }); return b; }, rangee = el("div", "pages-m"); rangee.append(page(1, "Page suivante", "gauche"), this.numero, page(-1, "Page d'avant", "droite"));
    // Le lecteur : ce qui se passe, où l'on est dans la sourate, et cinq commandes. Le verset suivant est à gauche, comme dans le livre.
    const C = el("div", "commandes-m"), bouton = (k: keyof Mushaf["B"], f: () => void) => { const b = el("button", `cmd-m ${k}`); b.type = "button"; b.addEventListener("click", f); C.append(b); this.B[k] = b; };
    bouton("cache", () => this.cacher(!this.cache)); bouton("apres", () => this.voisin(1)); bouton("joue", () => (this.joue || this.charge ? this.arreter() : void this.ecouter())); bouton("avant", () => this.voisin(-1)); bouton("fois", () => this.repeter());
    const F = this.fil, vise = () => Number(F.value); F.type = "range"; F.step = "1"; F.dir = "rtl"; F.setAttribute("aria-label", "Le verset"); this.vie.ecoute(F, "input", () => { this.remplir(vise()); this.dire(`Verset ${vise() || "d'ouverture"}`); }); this.vie.ecoute(F, "change", () => { const etait = this.joue || this.charge; this.arreter(); this.aller(vise()); if (etait) void this.ecouter(); });
    this.avis.setAttribute("role", "status"); this.avis.append(el("span")); this.encore.type = "button"; this.encore.hidden = true; this.encore.addEventListener("click", () => void this.ecouter());
    const E = el("div", "ligne-e"); E.append(this.avis, this.encore); if (fin) { const b = el("button", "choix fort fin-lecture"); b.type = "button"; b.append(el("span", "", fin.t)); b.insertAdjacentHTML("beforeend", icone("suite")); b.addEventListener("click", () => { bruit("appui-1"); this.arreter(); fin.f(); }); rangee.append(b); rangee.classList.add("avec-fin"); }
    this.bas.append(E, F, C); this.d.append(this.livre, rangee, this.bas); hote.append(this.d); this.vie.apres(() => { clearTimeout(this.ditLa); this.d.remove(); }); this.doigt(); lireA(this.o.vitesse); this.vie.apres(() => lireA(1)); this.vie.ecoute(window, "online", () => { if (this.echec) { this.echec = ""; this.peindre(); } });
    this.vie.ecoute(document, "visibilitychange", () => { if (document.hidden) this.arreter(); }); this.vie.ecoute(document, "keydown", (e: KeyboardEvent) => this.touche(e));
    this.taille = new ResizeObserver(() => { clearTimeout(this.depose); this.depose = setTimeout(() => this.composer(), 60); }); this.taille.observe(this.livre); this.composer();
  }
  fermer() { this.arreter(); clearTimeout(this.depose); this.taille.disconnect(); this.vie.finir(); }
  get ou() { return { s: this.o.s, v: this.o.v }; }
  private garder(o: Partial<Reglages>) { this.o = { ...this.o, ...o }; if (!this.seule) retenir("mushaf", this.o); else { const { s: _s, v: _v, ...reste } = this.o; retenir("mushaf", { ...retenu<Partial<Reglages>>("mushaf", {}), ...reste }); } }

  // ───────── La mise en pages, à la grandeur choisie ─────────
  private composer(s = this.o.s) {
    if (!this.vie.vivante || !this.livre.clientWidth) return; this.S = this.D.coran.find((x) => x.s === s) ?? this.D.coran[0]; const L = this.livre.clientWidth, H = this.livre.clientHeight; this.n = L >= 860 && L / H > 1.25 ? 2 : 1; const l = L / this.n - (this.n > 1 ? 72 : 30), [part, max] = EM[this.o.taille];
    this.em = Math.min(l * part, max, H / (2 * LIGNE)); const pages = () => mettreEnPages(this.S, "enfant", { em: (93 * this.em) / l, lignes: Math.max(1, Math.floor(H / (this.em * LIGNE))) });
    // Le mot le plus long de la sourate doit tenir sur la ligne : sinon, toute la sourate s'écrit un peu plus petit, jamais un mot coupé.
    this.P = pages(); const trop = (plusLarge(this.P) * this.em) / l; if (trop > 1) { this.em /= trop * 1.01; this.P = pages(); } this.d.style.setProperty("--em", `${this.em.toFixed(1)}px`);
    this.montrer(this.pageDe(this.o.v), 0); void Recitation.de(this.S.s).then((R) => { if (R?.s === this.o.s) { this.R = R; void R.preparer([this.o.v]); } }); this.peindre();
  }
  /** La page où se trouve ce mot. */
  private pageDe(v: number, k = 0) { const i = this.P.findIndex((p) => p.some((l) => l.some((m) => m.v === v && m.i >= k))); return Math.max(0, i < 0 ? this.P.findIndex((p) => p.some((l) => l.some((m) => m.v === v))) : i); }
  /** Ce que ce feuillet montre : la sourate, la taille, et ses mots. Les pages se refont quand la police arrive ; le même numéro ne dit pas les mêmes mots. */
  private marque(r: number) { const M = this.P.slice(r, r + this.n).flat(2); return `${this.S.s}-${this.em.toFixed(1)}-${M[0]?.v}.${M[0]?.i}-${M.length}`; }
  private rang(i: number) { return this.n === 2 ? i - (i % 2) : i; }
  private feuillet(i: number, S = this.S, P = this.P) {
    const d = el("div", `feuillet-m ${this.n > 1 ? "double" : ""}`), mots: Place[] = [];
    for (let k = 0; k < this.n; k++) { const z = el("div", "feuille-m"), p = P[i + k]; p?.forEach((l) => { const r = el("div", "ligne-m"); l.forEach((m) => { const b = el("button", "mot-m"); b.type = "button"; b.append(el("span", "", m.t)); r.append(b); if (m.fin) { const f = el("span", "fin-m", chiffre(m.fin)); f.dataset.v = String(m.v); r.append(f); } if (P === this.P) mots.push({ b, m }); }); z.append(r); }); if (i + k === 0 && S.s !== 1) z.classList.add("premiere"); d.append(z); }
    return { d, mots, i };
  }
  /** Montre cette page ; `sens` : 1, elle vient de la gauche (la suite) ; -1, de la droite. */
  private montrer(i: number, sens: number, deja: HTMLElement | null = null) {
    const r = this.rang(Math.max(0, Math.min(this.P.length - 1, i))), avant = this.vue; if (avant && avant.i === r && !sens && !deja && avant.d.dataset.s === this.marque(r)) { this.marquer(); return; }
    const V = this.feuillet(r); V.d.dataset.s = this.marque(r); this.vue = V; this.i = r; if (this.cache) V.mots.forEach((x) => x.b.classList.add("cache")); deja?.remove(); this.livre.append(V.d);
    if (avant) { if (!sens || calme) avant.d.remove(); else { const de = deja ? deja.style.transform : `translateX(${-sens * 100}%)`; V.d.style.transform = de; void V.d.offsetWidth; V.d.classList.add("glisse"); avant.d.classList.add("glisse"); V.d.style.transform = "translateX(0)"; avant.d.style.transform = `translateX(${sens * 100}%)`; const x = avant.d; setTimeout(() => x.remove(), 300); setTimeout(() => V.d.classList.remove("glisse"), 300); } }
    this.marquer(); this.numero.textContent = this.n === 2 && r + 1 < this.P.length ? `Pages ${r + 1} et ${r + 2} sur ${this.P.length}` : `Page ${r + 1} sur ${this.P.length}`;
  }
  /** Le verset choisi se voit, sans rien cacher des autres. */
  private marquer() { this.vue?.mots.forEach((x) => x.b.classList.toggle("choisi", x.m.v === this.o.v)); }
  private get liste() { return this.seule ? [this.S.s] : this.D.coran.map((x) => x.s).sort((a, b) => a - b); }
  private sourateVoisine(d: 1 | -1) { const L = this.liste, k = L.indexOf(this.S.s) + d; return k < 0 || k >= L.length ? null : this.D.coran.find((x) => x.s === L[k])!; }

  // ───────── Aller d'une page à l'autre, d'un verset à l'autre ─────────
  private tourner(d: 1 | -1, deja: HTMLElement | null = null) {
    const i = this.i + d * this.n; if (i >= 0 && i < this.P.length) { this.montrer(i, d, deja); const m = this.vue!.mots, ici = m.some((x) => x.m.v === this.o.v); if (!ici && m.length) { const etait = this.joue; if (etait) this.arreter(); this.auBout = false; this.garder({ v: m[0].m.v }); this.marquer(); this.peindre(); if (etait) void this.ecouter(); } return; }
    const S = this.sourateVoisine(d); deja?.remove(); if (!S) { this.dire(d > 0 ? "C'est la dernière page." : "C'est la première page."); if (this.vue) this.vue.d.style.transform = ""; return; } this.arreter(); this.garder({ s: S.s, v: d > 0 ? (S.basmala ? 0 : 1) : S.v.length }); this.changer(d);
  }
  /** Une autre sourate : elle entre du côté où elle se trouve dans le livre. */
  private changer(d: number) { const avant = this.vue; this.vue = null; this.R = null; this.composer(this.o.s); const V = this.vue as Mushaf["vue"]; if (avant && V && d && !calme) { V.d.style.transform = `translateX(${-d * 100}%)`; void V.d.offsetWidth; [V.d, avant.d].forEach((x) => x.classList.add("glisse")); V.d.style.transform = "translateX(0)"; avant.d.style.transform = `translateX(${d * 100}%)`; setTimeout(() => { avant.d.remove(); V.d.classList.remove("glisse"); }, 300); } else avant?.d.remove(); }
  private premier() { return this.premier_; }
  private voisin(d: 1 | -1) {
    bruit("appui-1", 0.6); const etait = this.joue || this.charge, v = this.o.v + d; this.arreter();
    if (v < this.premier() || v > this.S.v.length) { const S = this.sourateVoisine(d); if (!S) { this.dire(d > 0 ? "C'est le dernier verset." : "C'est le premier verset."); return; } this.garder({ s: S.s, v: d > 0 ? (S.basmala ? 0 : 1) : S.v.length }); this.changer(d); } else this.aller(v);
    if (etait) void this.ecouter();
  }
  private aller(v: number, k = 0) { this.auBout = false; this.garder({ v }); const i = this.rang(this.pageDe(v, k)); this.montrer(i, Math.sign(i - this.i)); this.peindre(); }

  // ───────── Écouter ─────────
  /** Un mot dit en passant, à la place de l'état ; puis l'état revient. */
  private dire(t: string) { clearTimeout(this.ditLa); this.avis.firstElementChild!.textContent = t; this.avis.dataset.sorte = "dit"; this.ditLa = setTimeout(() => { this.ditLa = undefined; this.peindre(); }, 3500); }
  /** Le son est fermé, ou vient de se fermer (un appel, une alarme) : on s'arrête là, rien ne s'allume plus, et on le dit. */
  private ferme(quoi: string) { this.arreter(); this.echec = `Le son ne s'est pas ouvert. ${this.vous ? "Touchez" : "Touche"} encore ${quoi}.`; this.peindre(); }
  private absent() { this.arreter(); this.echec = navigator.onLine === false ? "Pas de réseau\u00a0: le son attend. Le texte est entier." : "Le son n'arrive pas. Le texte, lui, est entier."; this.peindre(); }
  private arreter() { this.f.finir(); this.f = new Etape(); this.joue = this.charge = false; this.tour = 0; this.echec = ""; taireRecitation(); this.vue?.mots.forEach((x) => x.b.classList.remove("dit", "aussi", "attend")); this.d.classList.remove("a-toi"); try { this.veille?.release?.(); } catch { /* sans effet */ } this.veille = null; if (this.vie.vivante) this.peindre(); }
  /** Le mot qui s'entend s'allume ; s'il est sur une autre page, la page tourne. Caché, il se découvre : on vérifie sa récitation. */
  private allume(v: number, classe: string) { return (k: number | null) => { if (k !== null && !this.vue?.mots.some((x) => x.m.v === v && x.m.i === k)) { const i = this.rang(this.pageDe(v, k)); if (i !== this.i) this.montrer(i, Math.sign(i - this.i)); } this.vue?.mots.forEach((x) => { const oui = x.m.v === v && x.m.i === k; x.b.classList.toggle(classe, oui); if (oui) x.b.classList.remove("cache"); }); }; }
  /** Du premier au dernier verset à lire : la sourate, ce verset, ou le passage choisi. */
  private bornes(): [number, number] { const n = this.S.v.length; if (this.o.quoi === "verset") return [this.o.v, this.o.v]; return this.o.quoi === "passage" && this.passage.s === this.S.s ? [this.passage.de, this.passage.a] : [this.premier(), n]; }
  private tour = 0;
  private async ecouter() {
    const repart = this.auBout; this.arreter(); const g = this.f, [debut, fin] = this.bornes(); if ((repart && this.o.quoi !== "verset") || this.o.v < debut || this.o.v > fin) this.aller(debut);
    this.charge = true; this.peindre(); bruit("appui-1", 0.6); void (async () => { try { this.veille = await (navigator as any).wakeLock?.request?.("screen"); } catch { /* sans effet */ } })();
    try {
      if (!(await g.attend(sonPret()))) throw new SonFerme();
      for (this.tour = 1; ; this.tour++) {
        for (;;) {
          const v = this.o.v, R = this.R?.s === this.o.s ? this.R : await g.attend(Recitation.de(this.o.s)); if (R) this.R = R; if (R && !R.pret(v)) { this.charge = true; this.peindre(); }
          const la = R && (await g.attend(Promise.race([R.preparer([v]), new Promise<boolean>((r) => setTimeout(() => r(false), 15000))]))); if (!R || !la) { this.absent(); return; }
          this.charge = false; this.joue = true; if (v < fin) void R.preparer([v + 1]); this.peindre();
          for (const x of R.phrases(v)) { await R.cheikh(g, v, x, this.allume(v, "dit")); if (this.o.qui === "enfants" && x.entiere) { this.peindre("Les enfants répètent"); await R.enfants(g, v, x, this.allume(v, "aussi")); this.peindre(); } else if (this.o.qui === "moi") await this.aMoi(g, v, x.n + x.de, R.mesure(x)); }
          if (v >= fin) break; await g.pause(0.35); this.aller(v + 1);
        }
        if (this.o.fois && this.tour >= this.o.fois) break; await g.pause(0.55); this.aller(debut);
      }
      this.auBout = true; this.arreter();
    } catch (x) { if (x instanceof SonFerme) this.ferme("«\u00a0Écouter\u00a0»"); else if (!(x instanceof Saut)) { console.error(x); this.arreter(); } }
  }
  /** « Le cheikh, puis moi » : la même phrase, en silence, un peu plus lentement ; les mots s'allument pour guider. */
  private async aMoi(g: Etape, v: number, de: number, x: { duree: number; mots: number[] }) { await g.pause(0.2); this.d.classList.add("a-toi"); this.peindre(this.vous ? "À vous : répétez" : "À toi : répète"); const t0 = maintenant(), k = (this.vous ? 1.12 : 1.25) / this.o.vitesse, A = this.allume(v, "aussi"); let vu = -1; const f = chaque(() => { const t = (maintenant() - t0) / k; let j = -1; x.mots.forEach((d, q) => { if (d <= t) j = q; }); if (j !== vu) { vu = j; A(j < 0 ? null : de + j); } }); g.apres(f); await g.pause(x.duree * k + 0.3); f(); A(null); this.d.classList.remove("a-toi"); this.peindre(); }

  // ───────── Cacher les mots ─────────
  private cacher(oui: boolean) { bruit("appui-1", 0.6); this.arreter(); this.cache = oui; this.d.classList.toggle("de-memoire", oui); this.vue?.mots.forEach((x) => x.b.classList.toggle("cache", oui)); this.peindre(); }

  // ───────── Le doigt : un toucher choisit et fait entendre le mot ; un glissé tourne la page ─────────
  private doigt() {
    let id = -1, x0 = 0, y0 = 0, tire = false, t0 = 0, autre: { d: HTMLElement; sens: 1 | -1 } | null = null; const large = () => this.livre.clientWidth;
    this.vie.ecoute(this.livre, "pointerdown", (e: PointerEvent) => { if (id >= 0 || (e.button ?? 0) > 0) return; id = e.pointerId; x0 = e.clientX; y0 = e.clientY; tire = false; t0 = maintenant(); });
    this.vie.ecoute(window, "pointermove", (e: PointerEvent) => {
      if (e.pointerId !== id || !this.vue) return; const dx = e.clientX - x0; if (!tire) { if (Math.abs(dx) < 12 || Math.abs(dx) < Math.abs(e.clientY - y0)) return; tire = true; }
      const sens = dx > 0 ? 1 : -1; if (autre && autre.sens !== sens) { autre.d.remove(); autre = null; }
      if (!autre) { const i = this.i + sens * this.n; if (i >= 0 && i < this.P.length) { autre = { d: this.feuillet(i).d, sens }; autre.d.classList.add("en-main"); this.livre.append(autre.d); } }
      const k = autre || this.sourateVoisine(sens) ? 1 : 0.25; this.vue.d.style.transform = `translateX(${dx * k}px)`; if (autre) autre.d.style.transform = `translateX(${dx - sens * large()}px)`;
    });
    const lache = (e: PointerEvent) => {
      if (e.pointerId !== id) return; id = -1; const dx = e.clientX - x0, a = autre; autre = null; if (!tire) { if (e.type === "pointerup" && maintenant() - t0 < 0.8) this.toucher(document.elementFromPoint(e.clientX, e.clientY)); return; }
      const sens = dx > 0 ? 1 : -1, assez = Math.abs(dx) > large() * 0.2 || (Math.abs(dx) > 36 && maintenant() - t0 < 0.28); if (assez && e.type === "pointerup") { bruit("tic-2", 0.6); this.tourner(sens, a?.d ?? null); return; }
      const d = this.vue!.d; d.classList.add("glisse"); d.style.transform = "translateX(0)"; if (a) { a.d.classList.add("glisse"); a.d.style.transform = `translateX(${-sens * 100}%)`; } setTimeout(() => { d.classList.remove("glisse"); a?.d.remove(); }, 260);
    }; this.vie.ecoute(window, "pointerup pointercancel", lache);
  }
  private toucher(x: Element | null) {
    const f = x?.closest<HTMLElement>(".fin-m"), b = x?.closest(".mot-m"), p = f ? null : this.vue?.mots.find((y) => y.b === b); if (f) { this.arreter(); this.garder({ v: Number(f.dataset.v) }); this.marquer(); this.peindre(); void this.ecouter(); return; } if (!p) return;
    const etait = this.joue; this.arreter(); if (p.m.v !== this.o.v) { this.garder({ v: p.m.v }); this.marquer(); this.peindre(); if (etait) { void this.ecouter(); return; } } p.b.classList.remove("cache"); const v = p.m.v, g = this.f, c = p.b.classList;
    // Il s'allume avec sa voix, pas avant : tant qu'elle arrive, il pâlit ; si elle ne vient pas, la page le dit.
    void (async () => { try { if (!(await g.attend(sonPret()))) { this.ferme("le mot"); return; } const R = this.R?.s === this.o.s ? this.R : await g.attend(Recitation.de(this.o.s)); if (R && !R.pret(v)) { c.add("attend"); await g.attend(R.preparer([v])); c.remove("attend"); } const d = R?.mot(v, p.m.i) ?? 0; if (!d) { if (sonOuvert()) this.absent(); else this.ferme("le mot"); return; } c.add("dit"); const garde = veiller(() => this.ferme("le mot")); g.apres(garde); await g.pause(Math.max(0.35, d)); garde(); } catch { /* on a touché autre chose */ } finally { c.remove("dit", "attend"); } })();
  }
  private touche(e: KeyboardEvent) { if (this.d.querySelector(".tiroir-m") || (e.target as HTMLElement)?.closest?.("textarea")) return; if ((e.target as HTMLElement)?.classList?.contains("fil-m") && e.key !== " ") return; const k = e.key; if (k === "ArrowLeft") this.tourner(1); else if (k === "ArrowRight") this.tourner(-1); else if (k === "ArrowDown") this.voisin(1); else if (k === "ArrowUp") this.voisin(-1); else if (k === " " && !(e.target as HTMLElement)?.closest?.("button,.fil-m")) { if (this.joue) this.arreter(); else void this.ecouter(); } else return; e.preventDefault(); }

  // ───────── Ce que disent les boutons ─────────
  private peindre(maintenant_ = "") {
    const { o, B } = this, met = (b: HTMLButtonElement, i: NomIcone, t: string, dit = t) => { b.innerHTML = icone(i); b.append(el("span", "", t)); b.setAttribute("aria-label", dit); }, n = this.S?.v.length ?? 1, la = this.passage.s === o.s;
    met(B.apres, "apreslui", "Suivant", "Verset suivant"); met(B.avant, "avantlui", "Précédent", "Verset d'avant"); met(B.cache, this.cache ? "oeil" : "memoire", this.cache ? "Montrer" : "Cacher", this.cache ? "Montrer les mots" : "Cacher les mots, pour réciter de mémoire"); B.cache.classList.toggle("oui", this.cache); B.cache.setAttribute("aria-pressed", String(this.cache));
    const quoi = o.quoi === "verset" ? "ce verset" : o.quoi === "passage" && la ? `les versets ${this.passage.de} à ${this.passage.a}` : "la sourate", fois = o.fois ? `${o.fois} fois` : "sans fin", change = o.fois !== 1 || o.quoi === "verset" || (o.quoi === "passage" && la);
    met(B.fois, "boucle", "Répéter", `Répéter. Maintenant : ${quoi}, ${fois}.`); B.fois.classList.toggle("oui", change); if (change) B.fois.append(el("b", "", o.fois ? `${o.fois}×` : "∞"));
    const va = this.joue ? "pause" : this.charge ? "charge" : "joue"; if (B.joue.dataset.va !== va) { B.joue.dataset.va = va; B.joue.innerHTML = this.charge && !this.joue ? '<i class="tourne-m"></i>' : icone(this.joue ? "pause" : "joue"); } B.joue.classList.toggle("va", this.joue); B.joue.setAttribute("aria-label", this.charge ? "Le son arrive. Toucher pour arrêter." : this.joue ? "Pause" : `Écouter ${o.quoi === "sourate" ? `à partir du verset ${o.v || "d'ouverture"}` : quoi}`);
    const F = this.fil; F.min = String(this.premier_); F.max = String(n); F.value = String(o.v); F.setAttribute("aria-valuetext", `Verset ${o.v || "d'ouverture"} sur ${n}`); this.remplir(o.v); this.encore.hidden = !this.echec;
    // Ce qui se passe, en une phrase : l'empêchement d'abord, puis la voix, puis où l'on est.
    const tour = o.fois !== 1 && this.tour ? ` · ${this.tour}${this.tour > 1 ? "e" : "re"} fois${o.fois ? ` sur ${o.fois}` : ""}` : "", ou = `${o.v ? `Verset ${o.v} sur ${n}` : "Avant le premier verset"}${tour}`;
    if (this.echec || !this.ditLa) { clearTimeout(this.ditLa); this.ditLa = undefined; const t = this.echec || (this.charge && !this.joue ? "Le son arrive…" : maintenant_ || (this.cache && !this.joue ? (this.vous ? "Récitez. Un mot vous échappe\u00a0? Touchez-le." : "Récite. Un mot t'échappe\u00a0? Touche-le.") : ou)); if (this.avis.firstElementChild!.textContent !== t) this.avis.firstElementChild!.textContent = t; this.avis.dataset.sorte = this.echec ? "echec" : this.charge ? "charge" : maintenant_ ? "a-toi" : this.cache ? "memoire" : ""; }
    this.titre.textContent = ""; this.titre.append(el("b", "", LATIN[o.s] ?? "")); this.titre.insertAdjacentHTML("beforeend", icone("deplie")); this.titre.setAttribute("aria-label", `${LATIN[o.s]}. Toucher pour choisir une sourate ou un verset.`);
  }
  private get premier_() { return this.S?.basmala ? 0 : 1; }
  /** La part de la sourate déjà passée, sur le fil. */
  private remplir(v: number) { const a = this.premier_, n = Math.max(1, (this.S?.v.length ?? 1) - a); this.fil.style.setProperty("--k", `${((v - a) / n) * 100}%`); }

  // ───────── Aller ailleurs, régler ─────────
  /** Une feuille qui monte du bas, comme dans l'application ; un toucher à côté, « Fermer » ou Échap la ferme. */
  private tiroir(titre: string, remplir: (z: HTMLElement, fermer: () => void) => void) {
    this.arreter(); this.d.querySelector(".tiroir-m")?.remove(); const avant = document.activeElement as HTMLElement | null, t = el("div", "tiroir-m"), z = el("div", "dedans-m"), x = el("button", "croix-m"); z.setAttribute("role", "dialog"); z.setAttribute("aria-modal", "true"); z.setAttribute("aria-label", titre); x.type = "button"; x.setAttribute("aria-label", "Fermer"); x.innerHTML = icone("croix"); const fin = () => { t.remove(); clavier(); avant?.focus?.({ preventScroll: true }); }; x.addEventListener("click", fin); t.addEventListener("click", (e) => { if (e.target === t) fin(); });
    const clavier = this.vie.ecoute(document, "keydown", (e: KeyboardEvent) => { if (e.key === "Escape") { e.stopImmediatePropagation(); fin(); } else if (e.key === "Tab") { const L = [...z.querySelectorAll<HTMLElement>("button:not([disabled])")], i = L.indexOf(document.activeElement as HTMLElement); if (e.shiftKey ? i <= 0 : i === L.length - 1) { e.preventDefault(); L[e.shiftKey ? L.length - 1 : 0].focus(); } } }, { capture: true } as AddEventListenerOptions); const h = el("header"); h.append(el("h2", "", titre), x); z.append(h); remplir(z, fin); t.append(z); this.d.append(t); x.focus({ preventScroll: true });
  }
  /** Un choix parmi quelques-uns. */
  private choix<V extends string | number>(z: HTMLElement, t: string, L: [V, string, string?][], est: () => V, prend: (v: V) => void, classe: (v: V) => string = () => "") {
    const g = el("div", "choix-m"); g.setAttribute("role", "group"); g.setAttribute("aria-label", t); L.forEach(([v, nom, sous]) => { const b = el("button", classe(v)); b.type = "button"; if (/^t\d$/.test(b.className)) { const a = el("span", "ar", "ب"); a.lang = "ar"; b.append(a); } b.append(el("b", "", nom)); if (sous) b.append(el("span", "", sous)); b.setAttribute("aria-pressed", String(est() === v)); b.addEventListener("click", () => { prend(v); [...g.children].forEach((x) => x.setAttribute("aria-pressed", String(x === b))); }); g.append(b); }); z.append(el("h3", "", t), g);
  }
  /** Répéter : quoi, et combien de fois. Pour apprendre par cœur. */
  private repeter() {
    this.tiroir("Répéter", (z, fermer) => {
      const n = this.S.v.length, v = Math.max(1, this.o.v); if (this.passage.s !== this.S.s) { this.passage = { s: this.S.s, de: v, a: Math.min(n, v + 2) }; if (this.o.quoi === "passage") this.garder({ quoi: "sourate" }); }
      const P = this.passage, bornes = el("div", "bornes-m"), peins: (() => void)[] = [], borne = (t: string, k: "de" | "a") => { const d = el("div", "borne-m"), nb = el("b"), pas = (s: 1 | -1) => { const b = el("button"); b.type = "button"; b.innerHTML = icone(s > 0 ? "plus" : "moins"); b.setAttribute("aria-label", `${t} : ${s > 0 ? "un de plus" : "un de moins"}`); b.addEventListener("click", () => { P[k] = Math.max(1, Math.min(n, P[k] + s)); if (k === "de") P.a = Math.max(P.a, P.de); else P.de = Math.min(P.de, P.a); peins.forEach((f) => f()); this.peindre(); }); peins.push(() => { b.disabled = s > 0 ? P[k] >= n : P[k] <= 1; }); return b; }; peins.push(() => { nb.textContent = String(P[k]); }); nb.setAttribute("aria-live", "polite"); d.append(el("span", "", t), pas(-1), nb, pas(1)); return d; };
      bornes.append(borne("Du verset", "de"), borne("au verset", "a")); peins.forEach((f) => f()); const montrer = () => { bornes.hidden = this.o.quoi !== "passage"; };
      this.choix<Quoi>(z, "On lit", [["sourate", "Toute la sourate"], ["verset", `Le verset ${v}`], ["passage", "Un passage"]], () => this.o.quoi, (x) => { this.garder({ quoi: x }); montrer(); this.peindre(); }); z.append(bornes); montrer();
      this.choix<number>(z, "Combien de fois", FOIS.map((f) => [f, f ? `${f} fois` : "Sans fin"]), () => this.o.fois, (f) => { this.garder({ fois: f }); this.peindre(); });
      const b = el("button", "principal-m"); b.type = "button"; b.innerHTML = icone("joue"); b.append(el("span", "", "Écouter")); b.addEventListener("click", () => { fermer(); void this.ecouter(); }); z.append(b);
    });
  }
  /** Une sourate, un verset : en deux touchers, on y est. */
  private choisir() {
    this.tiroir("Aller à", (z, fermer) => {
      const V = el("div", "versets-m"); for (let v = 1; v <= this.S.v.length; v++) { const b = el("button", v === this.o.v ? "ici" : "", String(v)); b.type = "button"; b.setAttribute("aria-label", `Verset ${v}`); b.addEventListener("click", () => { fermer(); this.aller(v); }); V.append(b); } z.append(el("h3", "", `${LATIN[this.S.s]} : le verset`), V); if (this.seule) return; z.append(el("h3", "", "Une autre sourate"));
      const L = el("div", "liste-m"); this.liste.forEach((s) => { const S = this.D.coran.find((x) => x.s === s)!, b = el("button", s === this.S.s ? "ici" : ""), a = el("span", "ar", S.nom); b.type = "button"; a.lang = "ar"; b.append(el("b", "", LATIN[s]), a, el("span", "nb", `${S.v.length} versets`)); b.addEventListener("click", () => { fermer(); if (s === this.S.s) { this.aller(1); return; } const d = s > this.S.s ? 1 : -1; this.garder({ s, v: S.basmala ? 0 : 1 }); this.changer(d); }); L.append(b); }); z.append(L);
    });
  }
  regler() {
    this.tiroir("Réglages", (z) => {
      this.choix<Qui>(z, "Qui lit", [["cheikh", "Le cheikh seul", "al-Minshâwî"], ["moi", this.vous ? "Le cheikh, puis vous" : "Le cheikh, puis toi", "une place pour répéter"], ["enfants", "Avec les enfants", "ils répètent après lui"]], () => this.o.qui, (qui) => this.garder({ qui }));
      this.choix<number>(z, "La vitesse", [[0.75, "Plus lent"], [1, "Normale"], [1.25, "Plus vite"]], () => this.o.vitesse, (vitesse) => { this.garder({ vitesse }); lireA(vitesse); });
      this.choix<0 | 1 | 2>(z, "La grandeur des mots", [[0, "Grands"], [1, "Très grands"], [2, "Géants"]], () => this.o.taille, (taille) => { this.garder({ taille }); this.vue?.d.remove(); this.vue = null; this.composer(); }, (v) => `t${v}`);
      this.choix<Fond>(z, "Le fond", [["papier", "Papier"], ["blanc", "Blanc"], ["nuit", "Nuit"]], () => this.o.fond, (fond) => { this.garder({ fond }); this.d.dataset.fond = fond; }, (v) => `f-${v}`);
    });
  }
}
