/**
 * Leçon 2 des lettres : ب ت ث, une forme, trois lettres. Le même contenu, les mêmes huit moments, la même règle pour tous ; la mise en
 * scène change : la mer et les points qui s'envolent (enfant), de mémoire et en duel (adolescent), droit au but et jusqu'à la Fatiha (adulte).
 */
import { calme, el, Etape, hasard, maintenant, promesse, Saut } from "./base";
import { Bouche } from "./bouche";
import { arche, Carte, cartes, chercher, Cible, MotCoran, pageFatiha, suivre, tableau, toucher } from "./gestes";
import { arabe, Corps, EM, Lettre, LETTRES, Monde, Nom, Point, Ton, Zone } from "./scene";
import type { Replique, Troupe } from "./troupe";
import { bruit, eau, souffle } from "./voix";

export type Donnees = { fatiha: string[]; mot: string; verset: { fr: string; ref: string } };
const NOMS: Nom[] = ["ba", "ta", "tha"];
export const MOMENTS = ["On se souvient", "Les points", "La bouche", "On corrige", "On trie", "On écrit", "Dans le Coran", "C'est su"];
const pioche = <T,>(l: T[]) => l[Math.floor(Math.random() * l.length)];

/** Ce qu'on demande à la leçon : les étapes à faire, et pourquoi. Révision : on interroge d'abord. Rattrapage : on explique d'abord, comme en classe. */
export type Demande = { etapes: number[]; mode: "reviser" | "rattraper" };

export class Lecon {
  /** Rien : la leçon entière. */
  demande: Demande | null = null;
  private get court() { return this.demande?.mode === "reviser"; }
  monde!: Monde; e = new Etape(); i = -1; mains = el("div", "mains"); private erreurs: Record<Nom, number> = { ba: 0, ta: 0, tha: 0 }; private vieux = 0;
  finie: (etat: { renforcer: Nom[] }) => void = () => {}; quandMoment: (i: number) => void = () => {}; quitter: () => void = () => {};
  constructor(private hote: HTMLElement, public ton: Ton, private T: Troupe, private D: Donnees) { hote.append(this.mains); }
  /** Une réplique par ton : enfant, adolescent, adulte (null : ce ton ne dit rien). */
  private dit(e: string | null, a: string | null, d: string | null, o: Parameters<Troupe["dire"]>[2] = {}) { const id = this.ton === "enfant" ? e : this.ton === "adolescent" ? a : d; return id ? this.T.dire(this.e, id, o) : Promise.resolve(); }
  private lance(e: string | null, a: string | null, d: string | null, o: Parameters<Troupe["dire"]>[2] = {}) { void this.dit(e, a, d, o).catch(() => {}); }
  private get enfant() { return this.ton === "enfant"; }

  async aller(i: number) {
    this.e.finir(); this.T.taire(); this.T.cacher(); this.T.mettre("bas"); this.T.a.b.langue.c = 0; this.mains.textContent = ""; this.mains.className = "mains"; this.monde.vider(); this.monde.soir(i === 4); this.monde.taillePoint = 1.7;
    const e = (this.e = new Etape()); this.i = i; this.quandMoment(i); const f = [this.souvenir, this.points, this.bouche, this.corriger, this.trier, this.ecrire, this.coran, this.fin][i];
    const suite = () => { const L = this.demande?.etapes; if (!L) { if (i < 7) void this.aller(i + 1); return; } const n = L.find((x) => x > i); if (n != null) void this.aller(n); else void this.cloture(); };
    try { await f.call(this); if (e.vivante) { await e.pause(0.15); suite(); } } catch (x) { if (!(x instanceof Saut)) { console.error(x); if (e.vivante) suite(); } }
  }
  /** Tout ce que la classe a vu est fait : on le dit, et on s'arrête là. La suite se découvre avec l'enseignant. */
  private async cloture() {
    this.e.finir(); this.T.taire(); this.T.cacher(); this.T.mettre("bas"); this.mains.textContent = ""; this.monde.vider(); this.monde.soir(false); const e = (this.e = new Etape()), D = this.demande!, tu = this.ton !== "adulte";
    try {
      const L = NOMS.map((n, i) => { const l = new Lettre(this.monde, this.monde.theme.encre, { x: [820, 500, 180][i], y: 760, k: 0.9, o: 0 }, n); setTimeout(() => l.vers({ y: 330, o: 1 }), 80 + i * 110); return l; }); void L;
      const s = el("div", "cloture"); s.append(el("b", "", D.etapes[D.etapes.length - 1] === 7 ? "La leçon est finie." : tu ? "Tu es au même endroit que ta classe." : "Vous êtes au même endroit que votre classe."), el("span", "", D.etapes[D.etapes.length - 1] === 7 ? (tu ? "Relis-la demain, trois minutes." : "Relisez-la demain, trois minutes.") : tu ? "La suite, c'est avec ton enseignant." : "La suite, c'est avec votre enseignant.")); this.mains.append(s); this.monde.eclat({ x: 500, y: 330 }, 12);
      if (this.enfant) this.lance("e62", null, null, { seg: 0 }); else if (this.ton === "adulte") this.lance(null, null, "d36", { seg: 3 });
      const c = this.boutons([{ v: "ok", t: D.mode === "reviser" ? "J'ai révisé" : "J'ai rattrapé ce cours" }], "bas"); await c.p; c.oter(); bruit("pose-1", 1.4); this.finie({ renforcer: NOMS.filter((n) => this.erreurs[n] > 1) }); await e.pause(0.35); this.quitter();
    } catch (x) { if (!(x instanceof Saut)) console.error(x); }
  }
  arreter() { this.e.finir(); this.T.taire(); this.monde.fermer(); this.mains.remove(); }

  /** Des boutons au bas de la scène. */
  private boutons<V extends string>(L: { v: V; t: string; fort?: boolean; ar?: string; sous?: string }[], classe = ""): { p: Promise<V>; boites: Record<V, HTMLButtonElement>; oter: () => void } {
    const { p, ok } = promesse<V>(), d = el("div", `rang ${classe}`), boites = {} as Record<V, HTMLButtonElement>;
    L.forEach((x) => { const b = el("button", x.fort === false ? "choix" : "choix fort"); b.type = "button"; if (x.ar) { const a = el("span", "ar", x.ar); a.lang = "ar"; b.append(a); } if (x.t) b.append(el("span", "t", x.t)); if (x.sous) b.append(el("span", "sous", x.sous)); b.addEventListener("click", () => { bruit("appui-1"); ok(x.v); }); d.append(b); boites[x.v] = b; });
    this.mains.append(d); const oter = () => { d.classList.add("part"); setTimeout(() => d.remove(), 200); }; this.e.apres(() => d.remove()); return { p: this.e.attend(p), boites, oter };
  }
  /** Si l'élève ne fait rien, un petit signe (jamais une voix qui insiste). */
  private veille(f: () => void, s = 7) { this.vieux = maintenant(); const i = setInterval(() => { if (maintenant() - this.vieux > s && !this.T.parle) { this.vieux = maintenant(); f(); } }, 500); const fin = () => clearInterval(i); this.e.apres(fin); return fin; }
  private agit() { this.vieux = maintenant(); }

  // ═════════ 1. On se souvient ═════════
  private async souvenir() {
    const m = this.monde, L: Carte[] = [{ ar: "ا", dy: 0.32 }, { ar: "ب", bonne: true, dy: 0.1 }, { ar: "ء", dy: 0.13 }], ordre = this.enfant ? [0, 2, 1] : [1, 0, 2], x = [820, 500, 180];
    await this.dit("e01", null, null); const G = cartes(m, ordre.map((i) => L[i]), x.map((v) => [v, 500] as [number, number]), 270, 420, 260);
    if (this.enfant) G.forEach((g) => (g.berce = 0.5)); this.lance("e02", "a01", "d01"); let faux = 0;
    const fin = this.veille(() => G.find((g) => g.c.bonne && faux > 0)?.bondit(0.8) ?? G.forEach((g, i) => setTimeout(() => g.bondit(0.4), i * 120)));
    const g = await toucher(m, this.e, G, 270, 420, (c) => { this.agit(); if (c.c.bonne) return true; faux++; this.erreurs.ba++; c.refuse(); bruit("appui-2"); this.lance("e24", "a14", "d14"); if (faux > 1) setTimeout(() => G.find((q) => q.c.bonne)?.bondit(1), 700); return false; });
    fin(); G.forEach((q) => { if (q !== g) q.vers({ y: 760, o: 0, k: 0.7 }); }); g.vers({ x: 500, y: 470, k: 1.25 }); m.rond({ x: 500, y: 470 }, m.theme.accent, 120, 330); m.eclat({ x: 500, y: 330 }, 10); bruit("pose-1", 1.5); await this.dit("e03", "a02", "d02"); g.vers({ y: -500 }, 9, 1); await this.e.pause(0.25);
  }

  // ═════════ 2. Les points ═════════
  private place(i: number) { return { x: [820, 500, 180][i], y: this.enfant ? 522 : 480, k: 1 }; }
  private trio(balance = 1) { const m = this.monde; return NOMS.map((n, i) => { const l = new Lettre(m, m.theme.encre, { x: this.enfant ? -500 - i * 330 : this.place(i).x, y: this.enfant ? 522 : 620, k: 1, o: this.enfant ? 1 : 0 }, n); l.berce = this.enfant ? balance : 0; return l; }); }
  /** Les points quittent leurs lettres et tombent au bas de la scène. */
  private envoler(ls: Lettre[], vent: boolean): Point[] {
    const m = this.monde, P = ls.flatMap((l) => l.detacher(m.theme.point)); P.forEach((p, i) => { const l = p.chez!.l; l.quitter(p); p.maison = { x: 500 + (i - (P.length - 1) / 2) * 118, y: 915 }; p.libre = true; p.ancre = null; p.x.w = p.y.w = 7; p.x.z = p.y.z = 0.42; p.vers({ ...p.maison, k: m.taillePoint }); if (vent && !calme) p.pousse(hasard(-2600, 2600), hasard(-3200, -1900), hasard(-1500, 1500)); setTimeout(() => { if (p.libre) { p.r.pose(p.r.x % 360); p.r.c = 0; if (this.enfant) { m.eclat(p.p, 4, undefined, 0.6); eau(0.5); } else bruit(["tic-1", "tic-2", "tic-3"][i % 3]); } }, 620 + i * 80); }); return P;
  }
  /** La preuve par l'image : les trois corps glissent l'un sur l'autre et n'en font qu'un. */
  private async superposer(ls: Lettre[]) { ls.forEach((l) => { l.berce = 0; l.vers({ x: 500, y: 470, r: 0 }, 9, 0.9); }); await this.e.pause(0.62); bruit("pose-2", 1.4); this.monde.rond({ x: 500, y: 450 }, this.monde.theme.accent, 90, 250); await this.e.pause(0.55); ls.forEach((l, i) => { l.berce = this.enfant ? 1 : 0; l.vers(this.place(i), 11, 0.7); }); }

  private async points() {
    const m = this.monde, L = this.trio(this.court ? 0 : 1); if (this.enfant) return this.pointsEnfant(L);
    L.forEach((l, i) => setTimeout(() => l.vers({ ...this.place(i), o: 1 }), i * 110)); const noms = NOMS.map((n, i) => new Corps(m, `<text class="latin" text-anchor="middle" font-size="104" fill="${m.theme.accent}">${LETTRES[n].son}</text>`, { x: this.place(i).x, y: 770, o: 0 }));
    let P: Point[] = [];
    if (this.court) { noms.forEach((n) => n.vers({ o: 1 })); await this.e.pause(0.9); if (this.ton === "adolescent") { P = this.envoler(L, true); await this.dit(null, "a07", null); } else { await this.dit(null, null, "d05", { surMot: { enleve: () => { P = this.envoler(L, false); } } }); if (!P.length) P = this.envoler(L, false); } }
    else if (this.ton === "adolescent") {
      noms.forEach((n) => n.vers({ o: 1 })); this.lance(null, "a03", null); await this.e.pause(1.2); const c = this.compte(5); await this.e.pause(1.6); this.lance(null, "a04", null); await c; await this.dit(null, "a05", null, { surMot: { enleve: () => { souffle(0.16, 0.5); P = this.envoler(L, true); } } });
      if (!P.length) P = this.envoler(L, true); const glisse = this.superposer(L); glisse.catch(() => {}); await this.dit(null, "a06", null); await this.dit(null, "a07", null); await this.e.attend(glisse);
    } else {
      this.lance(null, null, "d03"); const { p, ok } = promesse(); const lache = m.prise(this.e, { bas: (q) => { this.agit(); const l = L.find((x) => Math.abs(q.x - x.p.x) < 170 && Math.abs(q.y - x.p.y) < 190); if (!l) return; bruit("appui-1"); const y = (q.y - l.p.y) / EM, point = l.nom === "ba" ? y > 0.17 : y < -0.1; if (point) { this.lance(null, null, "d11"); l.bondit(0.3); } else { lache(); ok(); } return true; } });
      const fin = this.veille(() => L.forEach((l, i) => setTimeout(() => l.bondit(0.35), i * 130)), 8); await this.e.attend(p); fin(); const glisse = this.superposerPleines(L); glisse.catch(() => {}); await this.dit(null, null, "d04"); await this.e.attend(glisse); await this.dit(null, null, "d05", { surMot: { enleve: () => { P = this.envoler(L, false); } } }); if (!P.length) P = this.envoler(L, false); noms.forEach((n) => n.vers({ o: 1 }));
    }
    await this.memoire(L, P); noms.forEach((n) => n.vers({ o: 0 })); L.forEach((l, i) => l.vers({ y: -400 }, 8 + i, 1)); await this.e.pause(0.3);
  }
  private async superposerPleines(L: Lettre[]) { L.forEach((l) => l.vers({ x: 500, y: 470 }, 9, 0.9)); await this.e.pause(0.75); bruit("pose-2", 1.4); this.monde.rond({ x: 500, y: 460 }, this.monde.theme.accent, 90, 260); await this.e.pause(0.7); L.forEach((l, i) => l.vers(this.place(i), 11, 0.7)); }
  /** Un cercle de secondes, sans chiffre qui stresse. */
  private async compte(s: number) { const m = this.monde, c = new Corps(m, `<circle r="46" fill="none" stroke="${m.theme.filet}" stroke-width="14"/><circle class="sable" r="46" fill="none" stroke="${m.theme.accent}" stroke-width="14" stroke-linecap="round" pathLength="1" stroke-dasharray="1 1" transform="rotate(-90)" style="animation-duration:${s}s"/>`, { x: 500, y: 150, o: 0, k: 0.6 }); c.vers({ o: 1, k: 1 }); for (let i = 0; i < s; i++) { bruit("tic-4", 0.7); await this.e.pause(1); } c.retirer(); }

  /** L'accident : Bilal éternue, les points s'envolent, et l'on voit que sans eux les trois lettres sont la même. */
  private async pointsEnfant(L: Lettre[]) {
    const m = this.monde; L.forEach((l, i) => setTimeout(() => { l.vers(this.place(i), this.court ? 6 : 3.4, 0.95); if (i < 2) eau(0.4); }, i * (this.court ? 160 : 330))); let P: Point[] = [];
    if (this.court) { await this.e.pause(1.5); P = this.envoler(L, true); await this.dit("e10", null, null); }
    else {
    await this.dit("e04", null, null, { ecouteVers: "scene" });
    const atchoum = () => { if (P.length) return; souffle(0.4, 0.9); this.T.a.b.sursaute(1.2); this.vent(); P = this.envoler(L, true); L.forEach((l, i) => { l.pousse(-700 - i * 120, -160, -160 + i * 60); }); this.T.a.k.sursaute(0.6); };
    await this.dit("e05", null, null, { surMot: { atchoum }, ecouteVers: "autre" }); atchoum(); await this.dit("e06", null, null); await this.dit("e07", null, null, { surMot: { points: () => { this.T.a.k.vers = "scene"; this.T.a.b.vers = "scene"; } } }); await this.dit("e08", null, null); const glisse = this.superposer(L); glisse.catch(() => {}); await this.dit("e09", null, null); await this.dit("e10", null, null); await this.e.attend(glisse);
    }
    // Chaque bateau vient devant, reçoit ses points, et repart au large.
    const large = (i: number) => ({ x: [800, 470, 140][i], y: 185, k: 0.5 }); L.forEach((l, i) => l.vers(large(i), 6, 0.9));
    const etiq: Corps[] = []; for (let i = 0; i < 3; i++) {
      const l = L[i], n = NOMS[i], c = LETTRES[n]; l.vers({ x: 500, y: 548, k: 1.62 }, 7, 0.85); this.lance(["e11", "e13", "e16"][i], null, null); let k = 0;
      const fin = this.veille(() => this.montrerPoint(P, l, c.zone), 6);
      await m.poser(this.e, [l], P, (_, z) => {
        this.agit(); if (z !== c.zone) { this.erreurs[n]++; this.lance(z === "dessous" ? "e20" : "e21", null, null); if (z === "dessous") l.pousse(0, 900, 40); return "rend"; }
        k = l.points[z].length; m.eclat(l.monde(0, z === "dessus" ? -0.2 : 0.3), 6); if (k >= c.n) return "fini"; this.lance(i === 1 ? "e14" : "e17", null, null, { seg: k - 1 }); return "garde";
      }, () => this.agit()); fin(); l.bondit(); m.eclat({ x: 500, y: 430 }, 12);
      etiq.push(this.etiquette(l, n)); bruit("bulle-1", 1.2);
      if (i === 0) { l.figer(); await this.dit("e12", null, null); } if (i === 1) { await this.dit("e14", null, null, { seg: 1 }); l.figer(); await this.dit("e14", null, null, { seg: 2 }); await this.dit("e15", null, null); } if (i === 2) { await this.dit("e17", null, null, { seg: 2 }); l.figer(); await this.dit("e18", null, null); await this.dit("e17", null, null, { seg: 2 }); }
      l.vers(large(i), 6, 0.9);
    }
    await this.e.pause(0.3); L.forEach((l, i) => l.vers({ x: this.place(i).x, y: 470, k: 1.02 }, 8, 0.8)); await this.e.pause(0.9); L.forEach((l) => l.vers({ x: l.x.c + 1300 }, 2.6, 1)); await this.e.pause(0.75);
  }
  private vent() { if (calme) return; const m = this.monde; for (let i = 0; i < 6; i++) { const y = 200 + i * 105, g = document.createElementNS("http://www.w3.org/2000/svg", "path"); g.setAttribute("d", `M1100 ${y} q -160 -46 -320 0 t -320 0 t -320 0 t -320 0`); g.setAttribute("class", "rafale"); g.style.animationDelay = `${i * 45}ms`; m.devant.append(g); setTimeout(() => g.remove(), 1100); } }
  /** Le son de la lettre, écrit près d'elle ; il la suit. */
  private etiquette(l: Lettre, n: Nom) { const m = this.monde, c = LETTRES[n], g = new Corps(m, `<text class="latin" text-anchor="middle" font-size="104" y="36" fill="${m.theme.accent}">${c.son}</text>`, { ...l.monde(0.62, 0.02), k: 0.1, o: 1 }); g.x.w = g.y.w = 20; g.ancre = () => ({ ...l.monde(0.6, 0.0), k: l.k.x * 0.86 }); return g; }
  /** L'aide sans parole : un point pâle montre le chemin. */
  private montrerPoint(P: Point[], l: Lettre, z: Zone) { const p = P.find((x) => x.libre); if (!p) return; const m = this.monde, q = l.monde(0, z === "dessus" ? -0.24 : 0.33), g = new Point(m, m.theme.point, { ...p.p, k: m.taillePoint, o: 0 }); p.bondit(0.6); g.vers({ o: 0.5 }); setTimeout(() => g.vers(q, 5, 1), 150); setTimeout(() => g.retirer(), 1250); }

  /** Les trois lettres à refaire de mémoire, dans l'ordre qu'on veut. */
  private async memoire(L: Lettre[], P: Point[]) {
    const m = this.monde; let faites = 0, minuterie: ReturnType<typeof setTimeout> | null = null; this.e.apres(() => minuterie && clearTimeout(minuterie)); const fin = this.veille(() => P.filter((p) => p.libre).forEach((p, i) => setTimeout(() => p.bondit(0.5), i * 60)), 9); let suite: Promise<void> = Promise.resolve();
    const juge = (l: Lettre): "garde" | "fini" => {
      this.agit(); if (minuterie) clearTimeout(minuterie); const n = NOMS[L.indexOf(l)], c = LETTRES[n], bons = l.points[c.zone].length, total = l.nb;
      if (l.lue === n) { faites++; l.nom = n; l.figer(); l.bondit(); m.eclat(l.p, 9); bruit("bulle-1", 1.2); const dernier = faites === 3; suite = this.dit(null, { ba: "a08", ta: "a09", tha: "a10" }[n], { ba: "d06", ta: "d07", tha: "d08" }[n]).then(() => (n === "tha" ? this.dit(null, "a11", "d09") : undefined)).then(() => (n === "tha" && this.ton === "adulte" ? this.dit(null, null, "d10") : undefined)); suite.catch(() => {}); return dernier ? "fini" : "garde"; }
      const juste = bons === total, attente = juste && total < c.n ? 5200 : 1300;
      minuterie = setTimeout(() => { if (l.nom || !this.e.vivante) return; this.erreurs[n]++; if (!juste && total === c.n) this.lance(null, "a12", "d12"); else if (juste) this.lance(null, "a13", "d13"); else this.lance(null, null, "d37"); l.refuse(); }, attente); return "garde";
    };
    await m.poser(this.e, L, P, (l) => juge(l), () => this.agit()); fin(); await this.e.attend(suite); await this.e.pause(0.3);
  }

  // ═════════ 3. La bouche ═════════
  private async bouche() {
    const T = this.T, ouvre = this.dit("e30", "a15", "d15"); ouvre.catch(() => {}); await this.e.pause(0.7); const b = new Bouche(this.monde, this.e); await this.e.attend(ouvre);
    if (this.enfant) { this.lance("e31", null, null); await b.levres(); await this.e.pause(0.5); this.lance("e32", null, null); } else { if (!this.court) await this.dit(null, "a16", "d16"); this.lance(null, "a17", "d17"); }
    await b.pousser("ta"); this.monde.eclat({ x: 750, y: 850 }, 6); await this.e.pause(0.7); this.lance("e33", "a18", "d18"); await b.pousser("tha"); this.monde.eclat({ x: 612, y: 850 }, 8); await this.e.pause(0.9);
    if (this.court) await this.dit("e36", "a22", "d22"); else {
    if (this.enfant) { await this.dit("e34", null, null); await this.dit("e35", null, null); } else if (this.ton === "adolescent") await this.dit(null, "a19", null);
    // Gros plan : Bilal le fait pour de vrai. (Il parle d'abord, la langue sort ensuite.)
    b.g.classList.add("disparait"); T.mettre("gros-b"); await this.e.pause(0.45); const langue = async (s: number) => { T.a.b.langue.c = 1; T.a.b.visage("neutre"); souffle(0.07, s, 2700, 3600); T.a.b.vers = "toi"; await this.e.pause(s); };
    if (this.enfant) { const l = langue(2); await this.dit("e36", null, null); await l; } else if (this.ton === "adolescent") { await this.dit(null, "a20", null); await langue(1.7); T.a.b.langue.c = 0; await this.dit(null, "a21", null); } else { const l = langue(2.2); await this.dit(null, null, "d19"); await l; }
    if (!this.enfant) { T.a.b.langue.c = 0; T.mettre("bas"); b.g.classList.remove("disparait"); await this.dit(null, null, "d20"); await this.dit(null, null, "d21"); await this.dit(null, "a22", "d22"); }
    }
    const ok = this.boutons([{ v: "fait", t: this.ton === "adulte" ? "C'est fait" : "Je l'ai fait !" }], this.enfant ? "haut" : ""); void b.pousser(null).catch(() => {}); await ok.p; ok.oter(); T.a.b.langue.c = 0; T.mettre("bas"); b.sortir(); await this.e.pause(0.3);
    // La place de la vraie voix.
    const ecoute = this.ecouter(); if (this.enfant) await this.dit("e37", null, null); await this.dit("e38", "a23", "d23"); const c = this.boutons([{ v: "ok", t: "Continuer" }]); await c.p; c.oter(); ecoute.forEach((g) => g.retirer());
  }
  /** Trois cartes à écouter : leur place est prête, la voix humaine n'est pas encore enregistrée, et la leçon le dit. */
  private ecouter() {
    const m = this.monde, G = NOMS.map((n, i) => { const g = new Corps(m, `<path d="${arche(270, 380)}" fill="${m.theme.carte}"/>${arabe(LETTRES[n].ar, 250, 0, n === "ba" ? -18 : 18, m.theme.surCarte)}<g transform="translate(0 128)" class="hautparleur"><circle r="42" fill="none" stroke="${m.theme.surCarte}" stroke-opacity=".28" stroke-width="5" stroke-dasharray="9 9"/><path d="M-20 -8 H -9 L 5 -20 V 20 L -9 8 H -20 Z" fill="${m.theme.surCarte}" opacity=".5"/></g>`, { x: [820, 500, 180][i], y: 640, k: 0.7, o: 0 }); setTimeout(() => g.vers({ y: 420, k: 1, o: 1 }), i * 90); return g; });
    const mot = el("p", "note", "Touchez une lettre : c'est ici qu'on entendra son vrai son."); if (this.ton !== "adulte") mot.textContent = "Touche une lettre : c'est ici que tu entendras son vrai son."; this.mains.append(mot); this.e.apres(() => mot.remove());
    m.prise(this.e, { bas: (q) => { const g = G.find((x) => Math.abs(q.x - x.p.x) < 145 && Math.abs(q.y - x.p.y) < 200); if (!g) return; g.bondit(0.5); bruit("appui-2"); mot.textContent = "La lecture enregistrée de cette leçon n'est pas encore disponible."; mot.classList.add("fort"); return true; } }); return G;
  }

  // ═════════ 4. On corrige ═════════
  private async corriger() { return this.enfant ? this.corrigerEnfant() : this.corrigerGrille(); }
  private async corrigerEnfant() {
    const m = this.monde, l = () => { const x = new Lettre(m, m.theme.encre, { x: -300, y: 470, k: 1.6 }); x.berce = 1; x.vers({ x: 500 }, 5, 0.9); return x; }, plaque = (t: string) => { const g = new Corps(m, `<path d="${arche(150, 190)}" fill="${m.theme.accent}"/><text class="latin" text-anchor="middle" font-size="92" y="44" fill="${m.theme.surAccent}">${t}</text>`, { x: 860, y: 40, k: 0.3, o: 0 }); g.vers({ y: 180, k: 1, o: 1 }); bruit("bulle-2"); return g; };
    const reserve = (n: number) => Array.from({ length: n }, (_, i) => { const p = new Point(m, m.theme.point, { x: 500 + (i - (n - 1) / 2) * 118, y: 1100, k: m.taillePoint }); p.maison = { x: 500 + (i - (n - 1) / 2) * 118, y: 915 }; p.rentrer(); return p; });
    // Bilal met les deux points… sous le bateau.
    { const x = l(), P = reserve(3); let t: Corps | null = null; const met = (z: Zone, i: number) => () => { if (P[i].libre) { x.recevoir(P[i], z); bruit("pose-1", 1.3); eau(0.6); } }; await this.dit("e40", null, null, { surMot: { point: met("dessous", 0), points: met("dessous", 1), voila: () => { t = plaque("t"); } }, vers: "scene", ecouteVers: "scene" }); met("dessous", 0)(); met("dessous", 1)();
      this.lance("e41", null, null); const b = this.boutons([{ v: "juste", t: "C'est juste", fort: false }, { v: "faux", t: "Il s'est trompé" }]), r = await b.p; b.oter(); if (r === "juste") { this.erreurs.ta++; await this.dit("e51", null, null); } else this.lance("e50", null, null); const fin = this.veille(() => [...x.points.dessous].forEach((p) => p.bondit(0.6)), 6);
      await m.poser(this.e, [x], P, (lt) => { this.agit(); return lt.lue === "ta" ? "fini" : "garde"; }, () => this.agit()); fin(); x.bondit(); x.figer(); m.eclat({ x: 500, y: 380 }, 12); await this.dit("e42", null, null); x.vers({ x: 1500 }, 4, 1); (t as Corps | null)?.retirer(); P.forEach((p) => p.libre && p.retirer()); await this.e.pause(0.35); }
    // Khadija, elle, ne se trompe pas : on doit savoir dire « c'est juste ».
    { const x = l(), P = reserve(3); let t: Corps | null = null; await this.e.pause(0.4); const met = () => P.forEach((p, i) => setTimeout(() => { if (p.libre && this.e.vivante) { x.recevoir(p, "dessus"); bruit("pose-2", 1.3); } }, i * 260)); await this.dit("e43", null, null, { surMot: { trois: met, soeur: () => { t = plaque("th"); } }, vers: "scene" }); this.lance("e44", null, null);
      const b = this.boutons([{ v: "juste", t: "C'est juste" }, { v: "faux", t: "Elle s'est trompée", fort: false }]), r = await b.p; b.oter(); if (r === "faux") { this.erreurs.tha++; P.forEach((p, i) => setTimeout(() => p.bondit(0.8), 500 + i * 420)); await this.dit("e46", null, null); } else { x.bondit(); m.eclat({ x: 500, y: 330 }, 12); await this.dit("e45", null, null); } x.figer(); x.vers({ x: 1500 }, 4, 1); (t as Corps | null)?.retirer(); await this.e.pause(0.35); }
    { const x = l(), P = reserve(1); let t: Corps | null = null; const met = () => { if (P[0].libre) { x.recevoir(P[0], "dessus"); bruit("pose-3", 1.3); } }; await this.dit("e47", null, null, { surMot: { point: met, voila: () => { t = plaque("b"); } }, vers: "scene", ecouteVers: "scene" }); met(); this.lance("e48", null, null); const fin = this.veille(() => P[0].bondit(0.7), 6);
      await m.poser(this.e, [x], P, (lt) => { this.agit(); return lt.lue === "ba" ? "fini" : "garde"; }, () => this.agit()); fin(); x.bondit(); x.figer(); m.eclat({ x: 500, y: 430 }, 12); await this.dit("e49", null, null); x.vers({ x: 1500 }, 4, 1); (t as Corps | null)?.retirer(); await this.e.pause(0.3); }
  }
  /** Six lettres, deux mal nommées : une erreur de nombre, une erreur de place. */
  private async corrigerGrille() {
    const m = this.monde, C: Carte[] = [{ ar: "ث", nom: "th", bonne: true, dy: 0.16 }, { ar: "ب", nom: "t", vrai: "b", dy: 0.02 }, { ar: "ت", nom: "t", bonne: true, dy: 0.13 }, { ar: "ب", nom: "b", bonne: true, dy: 0.02 }, { ar: "ت", nom: "th", vrai: "t", dy: 0.13 }, { ar: "ث", nom: "th", bonne: true, dy: 0.16 }];
    this.lance(null, "a30", "d30"); const G = cartes(m, C, [820, 500, 180, 820, 500, 180].map((x, i) => [x, i < 3 ? 260 : 700] as [number, number]), 262, 400, 200); await this.e.pause(1.6); let n = 0; const vus = new Set<unknown>(); const dite = this.dit(null, "a31", "d31"); dite.catch(() => {});
    const fin = this.veille(() => { if (n || this.erreurs.ta + this.erreurs.tha > 1) G.filter((g) => !g.c.bonne && !vus.has(g)).slice(0, 1).forEach((g) => g.bondit(0.6)); }, 9); let suite: Promise<void> = Promise.resolve();
    await toucher(m, this.e, G, 262, 400, (g) => {
      this.agit(); if (vus.has(g)) return false; if (g.c.bonne) { g.refuse(); this.lance(null, "a37", "d34"); return false; } vus.add(g); n++;
      const t = g.g.querySelector(".nomc")!; t.classList.add("tourne"); setTimeout(() => { const x = t.querySelector("text")!; x.textContent = g.c.vrai!; t.classList.add("juste"); }, 190); g.bondit(0.9); m.eclat({ x: g.x.x, y: g.y.x - 120 }, 9); bruit("pose-1", 1.5); suite = this.dit(null, n === 1 ? "a32" : "a33", n === 1 ? "d32" : "d33"); suite.catch(() => {}); return n === 2;
    }); fin(); await this.e.attend(suite); G.forEach((g, i) => setTimeout(() => g.vers({ y: -500 }, 9, 1), i * 50)); await this.e.pause(0.45);
  }

  // ═════════ 5. On trie ═════════
  private quais() { const b = this.boutons(NOMS.map((n) => ({ v: n, t: LETTRES[n].son, sous: LETTRES[n].mot })), "quais"); return b; }
  private suiteDe(n: number): Nom[] { const S: Nom[] = []; while (S.length < n) { const x = pioche(NOMS); if (S.length > 1 && S[S.length - 1] === x && S[S.length - 2] === x) continue; if (S.length === n - 1 && new Set([...S, x]).size < 3) continue; S.push(x); } return S; }
  private async trier() {
    if (this.enfant) await this.dit("e60", null, null); else if (this.ton === "adulte") this.lance(null, null, "d35"); else return this.duel();
    const m = this.monde, S = this.suiteDe(this.enfant ? 6 : 9), Q = this.quais(); let reste = S.length, dernierBon = -1;
    const jauge = el("div", "jauge"); S.forEach(() => jauge.append(el("i"))); this.mains.prepend(jauge); let fait = 0;
    while (S.length) {
      const n = S.shift()!, l = new Lettre(m, m.theme.encre, { x: this.enfant ? -260 : 500, y: this.enfant ? 430 : 520, k: this.enfant ? 1.55 : 1.4, o: this.enfant ? 1 : 0 }, n); l.berce = this.enfant ? 1.1 : 0; l.vers({ x: 500, y: 400, k: 1.7, o: 1 }, this.enfant ? 5 : 13, 0.85); let faux = 0;
      for (;;) {
        const r = await this.choixQuai(Q.boites); if (r === n) { const q = this.centre(Q.boites[r]); Q.boites[r].classList.add("prend"); setTimeout(() => Q.boites[r].classList.remove("prend"), 420); l.berce = 0; l.vers({ ...q, k: 0.42, o: 0 }, 9, 0.95); if (this.enfant) eau(0.7); bruit("pose-2", 1.3); (jauge.children[fait++] as HTMLElement | undefined)?.classList.add("plein"); setTimeout(() => l.oter(), 600); reste--;
          if (!faux || !this.enfant) { const f = this.enfant ? (Math.random() < 0.6 ? () => this.lance("e61", null, null, { seg: pioche(reste ? [0, 1, 2] : [3]) }) : () => this.lance("e62", null, null, { seg: pioche([0, 1, 2]) })) : () => { let s = pioche([0, 1, 2, 3]); if (s === dernierBon) s = (s + 1) % 4; dernierBon = s; this.lance(null, null, "d36", { seg: s }); }; if (this.enfant || reste % 2 === 0) f(); } break; }
        faux++; this.erreurs[n]++; l.refuse(); Q.boites[r].classList.add("non"); setTimeout(() => Q.boites[r].classList.remove("non"), 400); if (faux === 1) { this.lance(pioche(["e25", "e26"]), null, "d37"); if (S.length < 9) { S.splice(Math.min(2, S.length), 0, n); reste++; jauge.append(el("i")); } } else { Q.boites[n].classList.add("aide"); setTimeout(() => Q.boites[n].classList.remove("aide"), 900); }
      }
      await this.e.pause(this.enfant ? 0.42 : 0.22);
    }
    Q.oter(); jauge.remove(); await this.e.pause(0.25); await this.dit("e63", null, "d38");
  }
  private choixQuai(B: Record<Nom, HTMLButtonElement>): Promise<Nom> { const { p, ok } = promesse<Nom>(); const F = NOMS.map((n) => { const f = () => { F.forEach((x) => x()); bruit("appui-1"); this.agit(); ok(n); }; B[n].addEventListener("click", f); return () => B[n].removeEventListener("click", f); }); this.e.apres(() => F.forEach((x) => x())); return this.e.attend(p); }
  private centre(b: HTMLElement) { const r = b.getBoundingClientRect(), s = this.monde.svg.getBoundingClientRect(); return { x: (r.left + r.width / 2 - s.left - this.monde.ox) / this.monde.echelle, y: (r.top + r.height * 0.45 - s.top - this.monde.oy) / this.monde.echelle }; }
  /** Dix lettres contre Bilal : il va presque aussi vite que l'élève, et son doigt glisse une fois. */
  private async duel() {
    const m = this.monde; await this.dit(null, "a34", null);
    for (;;) {
      const total = 10, S = this.suiteDe(total), Q = this.quais(), piste = el("div", "piste"), ligne = (nom: string, c: string) => { const d = el("div", `couloir ${c}`), j = el("span", "barre"); d.append(el("span", "nom", nom), j); for (let i = 0; i < total; i++) j.append(el("i")); piste.append(d); return j; }, moi = ligne("Toi", "moi"), lui = ligne("Bilal", "lui"); this.mains.prepend(piste); this.e.apres(() => piste.remove());
      await this.dit(null, "a35", null); const debut = maintenant(); let k = 0, b = 0, glisse = false, arrete = false; const plein = (j: HTMLElement, i: number) => (j.children[i] as HTMLElement | undefined)?.classList.add("plein");
      const bilal = async () => { while (b < total && !arrete) { const moyen = k ? (maintenant() - debut) / k : 1.5; let d = Math.min(2.8, Math.max(0.75, moyen * hasard(0.94, 1.2))); if (b >= k + 1) d *= 1.35; if (b === 6 && !glisse) { glisse = true; this.lance(null, "a36", null); d += 1.6; } await this.e.pause(d); if (arrete) return; plein(lui, b++); } }; const course = bilal(); course.catch(() => {});
      let gagne: boolean | null = null;
      while (k < total && gagne === null) {
        const n = S[k], l = new Lettre(m, m.theme.encre, { x: 500, y: 560, k: 1.3, o: 0 }, n); l.vers({ y: 490, k: 1.75, o: 1 }, 24, 0.8);
        for (;;) { const r = await Promise.race([this.choixQuai(Q.boites), course.then(() => null)]); if (r === null) { gagne = false; l.retirer(); break; } if (r === n) { plein(moi, k++); l.vers({ ...this.centre(Q.boites[r]), k: 0.4, o: 0 }, 17, 1); setTimeout(() => l.oter(), 400); bruit("pose-2", 1.2); break; } this.erreurs[n]++; l.refuse(); bruit("appui-2"); Q.boites[r].classList.add("non"); await this.e.pause(0.55); Q.boites[r].classList.remove("non"); }
      }
      if (gagne === null) gagne = true; arrete = true; Q.oter(); await this.e.pause(0.2);
      if (gagne) { m.eclat({ x: 500, y: 420 }, 14); await this.dit(null, "a38", null); await this.dit(null, "a39", null); piste.remove(); return; }
      await this.dit(null, "a40", null); const c = this.boutons([{ v: "encore", t: "Revanche" }, { v: "suite", t: "Continuer", fort: false }]), r = await c.p; c.oter(); piste.remove(); if (r === "suite") return;
    }
  }

  // ═════════ 6. On écrit ═════════
  private async ecrire() {
    const m = this.monde, em = 800; this.lance("e70", "a50", "d39"); let dite = 0; await suivre(m, this.e, em, 500, 590, this.ton === "adolescent", () => { if (maintenant() - dite > 5 && this.enfant && !this.T.parle) { dite = maintenant(); this.lance("e73", null, null); } });
    const l = new Lettre(m, m.theme.encre, { x: 500 + 0.007 * em, y: 590 - 0.17 * em, k: em / EM }); m.taillePoint = 1.9; l.bondit(0.5); m.eclat({ x: 500, y: 470 }, 14); l.berce = this.enfant ? 0.6 : 0; l.vers({ k: 1.95, y: 470 });
    const P = Array.from({ length: 3 }, (_, i) => { const p = new Point(m, m.theme.point, { x: 500 + (i - 1) * 125, y: 1150, k: m.taillePoint }); p.maison = { x: 500 + (i - 1) * 125, y: 905 }; p.rentrer(); return p; }); this.lance("e71", "a51", "d40"); let min: ReturnType<typeof setTimeout> | null = null, su = false; const { p, ok } = promesse(); this.e.apres(() => min && clearTimeout(min));
    const regarde = () => { if (min) clearTimeout(min); min = setTimeout(() => { const n = l.lue; if (!n || !this.e.vivante) return; l.bondit(); m.rond(l.p, m.theme.accent, 120, 330); void this.T.dire(this.e, "e72", { seg: NOMS.indexOf(n) }).catch(() => {}); if (!su) { su = true; const c = this.boutons([{ v: "suite", t: "Continuer" }], "droite"); void c.p.then(() => { c.oter(); ok(); }).catch(() => {}); } }, 900); };
    // On peut changer d'avis autant qu'on veut : la même forme redevient une autre lettre.
    void m.poser(this.e, [l], P, () => { regarde(); return "garde"; }, () => { if (min) clearTimeout(min); setTimeout(regarde, 500); }).catch(() => {}); await this.e.attend(p);
  }

  // ═════════ 7. Dans le Coran ═════════
  private async coran() {
    if (!this.enfant) await this.fatiha(); const m = this.monde; if (this.enfant) this.lance("e80", null, null); const mot = new MotCoran(m, this.D.mot, 520, 500, 540); if (this.enfant) await this.e.pause(2.6); const vus = new Set<string>();
    const cherche = async (but: Nom | null) => { const fin = this.veille(() => mot.bondit(0.2), 9); await chercher(m, this.e, mot, (c: Cible) => { this.agit(); if (vus.has(c.n)) return false; if (c.n === "ya") { this.lance("e85", null, null); if (!this.enfant) mot.refuse(); return false; } if (but && c.n !== but) { mot.refuse(); this.erreurs[but]++; this.lance("e25", null, null); return false; } vus.add(c.n); mot.allume(c.n); bruit("bulle-1", 1.3); return true; }); fin(); };
    if (this.enfant) { this.lance("e81", null, null); await cherche("tha"); this.lance("e82", null, null); await cherche("ba"); this.lance("e83", null, null); await cherche("ta"); } else { this.lance(null, "a57", "d54"); if (this.ton === "adulte") { await this.e.pause(3); this.lance(null, null, "d55"); } for (let i = 0; i < 3; i++) await cherche(null); if (this.ton === "adolescent") await this.dit(null, "a58", null); }
    mot.vers({ y: 372, k: 0.7 }); const s = el("div", "sens"); s.append(el("b", "", "Rendre solide, affermir"), el("span", "", `« ${this.D.verset.fr} »`), el("small", "", this.D.verset.ref)); this.mains.append(s); this.e.apres(() => s.remove()); await this.dit("e84", "a59", "d56"); const c = this.boutons([{ v: "ok", t: "Continuer" }]); await c.p; c.oter(); s.remove(); mot.retirer();
  }
  private async fatiha() {
    this.lance(null, "a52", "d50"); const N: Record<Nom, number> = { ba: 0, ta: 0, tha: 0 }, boite = el("div", "enquete"); this.mains.classList.add("pleine"); let q: ReturnType<Lecon["boutons"]> | null = null; const compte = (n: Nom) => { const s = (q!.boites as Record<string, HTMLButtonElement>)[n].querySelector(".sous")!; s.textContent = String(N[n]); s.classList.remove("saute"); void (s as HTMLElement).offsetWidth; s.classList.add("saute"); };
    const F = pageFatiha(this.D.fatiha, (_, n) => { N[n]++; compte(n); this.agit(); }, () => this.agit()); boite.append(F.page); this.mains.append(boite); this.e.apres(() => { boite.remove(); this.mains.classList.remove("pleine"); });
    q = this.boutons(NOMS.map((n) => ({ v: n as string, t: "", ar: LETTRES[n].ar, sous: "0" })), "compteurs"); let essai = 0; const parle = this.dit(null, "a53", "d51").then(() => (this.ton === "adolescent" ? this.e.pause(5).then(() => { if (!this.T.parle) this.lance(null, "a54", null); }) : undefined)); parle.catch(() => {});
    for (;;) { const r = (await this.choixQuai(q.boites as Record<Nom, HTMLButtonElement>)) as Nom; if (r === "tha") break; essai++; (q.boites as Record<string, HTMLButtonElement>)[r].classList.add("non"); setTimeout(() => (q!.boites as Record<string, HTMLButtonElement>)[r].classList.remove("non"), 400); const reste = F.toutes().find((c) => { const w = F.page.querySelectorAll(".verset")[Number(c[0]) - 1].querySelectorAll(".mot-c")[Number(c[2])]; return !w.classList.contains("vu") && (r === "ba") === ["1:0", "2:2", "5:1", "7:5"].includes(c); }); if (reste) { F.allume(reste); N[r]++; compte(r); } this.lance(null, "a56", "d53"); }
    this.T.taire(); (q.boites as Record<string, HTMLButtonElement>).tha.classList.add("prend"); F.toutes().forEach((c, i) => setTimeout(() => { const w = F.page.querySelectorAll(".verset")[Number(c[0]) - 1].querySelectorAll(".mot-c")[Number(c[2])]; if (!w.classList.contains("vu") && this.e.vivante) { F.allume(c); const n: Nom = ["1:0", "2:2", "5:1", "7:5"].includes(c) ? "ba" : "ta"; N[n]++; compte(n); } }, i * 170)); void essai; await this.dit(null, "a55", "d52"); await this.e.pause(0.9); q.oter(); boite.classList.add("part"); await this.e.pause(0.3); boite.remove(); this.mains.classList.remove("pleine");
  }

  // ═════════ 8. C'est su ═════════
  private async fin() {
    const G = tableau(this.monde, ["ا", "ب"], ["ت", "ث"]); void G; await this.e.pause(0.9); await this.dit("e86", null, "d57"); await this.dit("e87", "a60", "d58"); await this.dit("e88", "a61", "d59"); if (this.enfant) await this.dit("e89", null, null);
    const c = this.boutons([{ v: "ok", t: "J'ai fait ma leçon" }], "bas"); await c.p; c.oter(); const R = NOMS.filter((n) => this.erreurs[n] > 1), h = new Date(), s = el("div", "bilan"), quand = `${h.getHours()} h ${String(h.getMinutes()).padStart(2, "0")}`; s.append(el("b", "", `Leçon 2 faite aujourd'hui à ${quand}`), el("span", "", R.length ? "À renforcer :" : "ب ت ث : acquis, à relire demain.")); if (R.length) { const a = el("span", "ar", R.map((n) => LETTRES[n].ar).join(" ")); a.lang = "ar"; s.lastElementChild!.append(" ", a); } this.mains.append(s); bruit("pose-1", 1.4); this.monde.eclat({ x: 500, y: 700 }, 14); this.finie({ renforcer: R });
    const f = this.boutons([{ v: "quitter", t: "Terminer" }, { v: "refaire", t: "Recommencer", fort: false }], "bas"), r = await f.p; if (r === "refaire") void this.aller(0); else this.quitter();
  }
}
export type { Replique };
