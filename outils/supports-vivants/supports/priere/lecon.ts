/**
 * Une unité de prière, pour débuter : l'élève glisse son doigt, le corps de Bilal change de position avec lui, et à chaque position il y a une
 * seule parole à dire. Le déroulé est celui du cheikh Ibn Baz (livret « La description de la prière du Prophète ﷺ »). Pendant les positions, personne ne plaisante.
 */
import { chaque, el, promesse, Pt, Ressort, svg } from "../../moteur/base";
import { arabeEcrit } from "../../moteur/invocation";
import { NomParole, PAROLES } from "../../moteur/paroles";
import { Corps, Monde } from "../../moteur/scene";
import { arche, But, Support } from "../../moteur/support";
import { lecteur } from "../../moteur/sons";
import { bruit, souffle } from "../../moteur/voix";
import { Mushaf } from "../coran/mushaf";
import { dessinCorps, enChemin, NomPosition, points, Position, POSITIONS } from "./corps";

export const MOMENTS = ["Debout", "On s'incline", "On se redresse", "On se prosterne", "On s'assoit", "Le salut", "Dans l'ordre"];
/** La salle : une niche vers la Kaaba, le tapis, le sol. */
export const decorSalle = (m: Monde) => {
  const d = m.decor, c = m.ton === "enfant" ? ["#7A48DA", "#6C3DCB", "#C9AEFF", "#8F60EA"] : m.ton === "adolescent" ? ["#25153F", "#1E1034", "#8257D6", "#33205A"] : ["#F1EAFB", "#E4D8F8", "#BA98FB", "#E6DAF8"], a = (x: number, l: number, h: number, k: string, nom = "") => svg("path", { ...(nom ? { class: nom } : {}), d: `M${x - l / 2} 862 V ${862 - h + l / 2} A ${l / 2} ${l / 2} 0 0 1 ${x + l / 2} ${862 - h + l / 2} V 862 Z`, fill: k }, d);
  a(500, 1180, 1000, c[0]); a(-900, 900, 800, c[0]); a(1900, 900, 800, c[0]); a(836, 250, 560, c[1], "niche"); a(836, 190, 500, c[3], "niche");
  svg("rect", { x: -6000, y: 862, width: 13000, height: 6000, fill: m.theme.sol }, d); const t = svg("g", { class: "tapis" }, d); svg("rect", { x: 330, y: 856, width: 610, height: 15, rx: 7, fill: c[2] }, t); for (let i = 0; i < 6; i++) { svg("path", { d: `M${326 - i * 0.1} ${859 + i * 2} h -14`, stroke: c[2], "stroke-width": 1.6 }, t); svg("path", { d: `M941 ${859 + i * 2} h 14`, stroke: c[2], "stroke-width": 1.6 }, t); }
};

/**
 * Le redressement : le dos qui se relève, les mains levées « comme au début » (texte relu, 2.3). Ce que font les mains une fois debout, le texte ne le dit
 * pas : aucun dessin ne l'affirme (relecteur, 26/12/2026). Plus tôt dans le mouvement, elles passent devant la poitrine : on croirait qu'elles y restent.
 */
const REDRESSE = ["incline", "mains"] as const, EN_CHEMIN = 0.8;
const SE_REDRESSE = () => dessinCorps(enChemin([...REDRESSE], EN_CHEMIN)) + '<path d="M812 520 V 300 M756 356 L 812 296 L 868 356" fill="none" stroke="#8652E6" stroke-width="26" stroke-linecap="round" stroke-linejoin="round"/>';

/** Le corps vivant : une suite de positions, et où il en est. */
export class Fidele {
  c: Corps; s = new Ressort(0, 11, 1); L: NomPosition[] = ["debout"]; face = new Ressort(0, 9, 1); private vu = ""; private arret: () => void;
  constructor(m: Monde, L: NomPosition[] = ["debout"], plan?: SVGGElement) { this.L = L; this.c = new Corps(m, "", { x: 500, y: 500 }, plan); this.arret = chaque((_, dt) => { this.s.pas(dt); this.face.pas(dt); this.peindre(); }); this.peindre(); }
  private peindre() { const k = `${this.L.join()}|${this.s.x.toFixed(3)}|${this.face.x.toFixed(2)}`; if (k === this.vu) return; this.vu = k; this.c.g.innerHTML = `<g transform="translate(-500 -500)">${dessinCorps(this.position(), this.face.x)}</g>`; }
  position(s = this.s.x): Position { return this.L.length < 2 ? POSITIONS[this.L[0]] : enChemin(this.L, s); }
  va(L: NomPosition[], s = 0) { this.L = L; this.s.pose(s); this.peindre(); }
  fermer() { this.arret(); this.c.oter(); }
}

export class Priere extends Support {
  readonly moments = MOMENTS;
  readonly buts: But[] = [{ nom: "Les sept appuis", etape: 3 }, { nom: "Guider chaque position", etape: 4 }, { nom: "Les paroles", etape: 5 }, { nom: "Le bon ordre", etape: 6 }];
  /** Les paroles de l'unité : elles s'apprennent pendant les gestes, et toutes seules (« Les paroles »). */
  readonly paroles: NomParole[] = ["takbir", "ruku", "leve", "louange", "sujud", "pardon", "salut"]; protected titreParoles = "Les paroles de la prière";
  protected imageDe(n: NomParole) { const p = ({ takbir: "mains", ruku: "incline", leve: "leve", sujud: "prosterne", pardon: "assis", salut: "assis" } as Partial<Record<NomParole, NomPosition | "leve">>)[n]; return p && (p === "leve" ? SE_REDRESSE() : dessinCorps(POSITIONS[p], n === "salut" ? 1 : 0)); }
  protected autres() { return [{ t: "Al-Fatiha", sous: "Debout, à chaque unité de prière.", v: "fatiha", f: () => this.fatiha("Les paroles") }]; }
  private F!: Fidele; private presses = 0; private rates = 0; private ordreFaux = 0; protected sobre = true;
  protected aRenforcer() { return [...(this.rates > 2 ? ["les sept appuis"] : []), ...(this.presses > 4 ? ["mener chaque geste jusqu'au bout"] : []), ...(this.ordreFaux > 2 ? ["l'ordre"] : [])]; }
  protected motDuBut(): [string, number] | null { return this.enfant ? ["pe37", 1] : this.vous ? ["pd17", 2] : ["pa16", 2]; }
  private depart(i: number): NomPosition { return (["debout", "poitrine", "incline", "accroupi", "prosterne", "assis", "debout"] as const)[Math.max(0, i)]; }
  protected preparer(i: number) { this.traits(".tapis,.niche", true); this.F?.fermer(); this.F = new Fidele(this.monde, [this.depart(i)]); this.F.c.o.pose(0); if (i !== 6 && i >= 0) this.F.c.vers({ o: 1 }); if (i > 0 && i < 6) this.T.mettre("k-seule"); }
  protected fin() { this.traits(".tapis,.niche", false); this.F.va(["assis"]); this.F.c.pose({ k: 0.62, y: 200 }); this.F.c.vers({ o: 1 }); }
  protected premiere() { this.preparer(-1); this.F.va(["assis"]); this.F.c.vers({ o: 1 }); }
  arreter() { this.F?.fermer(); super.arreter(); }
  protected async scene(i: number) { return [this.debout, this.incline, this.redresse, this.prosterne, this.assis, this.salut, this.ordre][i].call(this); }

  /** L'élève prend la tête (ou les mains) et la mène d'une position à l'autre. S'il lâche trop tôt, on l'attend, sans le presser. */
  private async mener(L: NomPosition[], quoi: "tete" | "main", o: { tu: string; vous: string; trop?: () => void; duree?: number; /** Cette position se prend en disant le takbir. */ takbir?: boolean }) {
    const m = this.monde, F = this.F, N = 90; F.va(L); F.c.vers({ k: 1, x: 500, y: 500 }); const pt = (s: number): Pt => { const q = points(enChemin(L, s))[quoi]; return quoi === "main" ? { x: q.x + 16, y: q.y } : q; };
    // Le doigt avance sur la distance, pas sur le temps : là où la tête ne bouge presque pas (les mains se lèvent), le corps continue tout seul.
    const fin0 = Array.from({ length: 361 }, (_, i) => pt(i / 360)), long = [0]; for (let i = 1; i <= 360; i++) long.push(long[i - 1] + Math.hypot(fin0[i].x - fin0[i - 1].x, fin0[i].y - fin0[i - 1].y) + 0.02); const S = Array.from({ length: N + 1 }, (_, i) => { const d = (long[360] * i) / N; let j = 0; while (j < 360 && long[j] < d) j++; return j / 360; }), P = S.map(pt);
    const g = svg("g", { class: "apparait" }, m.devant), fil = svg("path", { d: "M" + P.map((q) => `${q.x.toFixed(0)} ${q.y.toFixed(0)}`).join(" L "), fill: "none", stroke: m.theme.accent, "stroke-width": 9, "stroke-dasharray": "2 25", "stroke-linecap": "round", class: "marche" }, g), but = svg("circle", { cx: P[N].x, cy: P[N].y, r: 34, fill: "none", stroke: m.theme.accent, "stroke-width": 8, "stroke-dasharray": "5 14", "stroke-linecap": "round", class: "cible" }, g), rond = svg("g", {}, g); svg("circle", { r: 62, fill: m.theme.accent, opacity: 0.24 }, rond); svg("circle", { r: 22, fill: "#fff", stroke: m.theme.accent, "stroke-width": 9 }, rond); void fil; void but;
    const suit = chaque((t) => { const q = pt(F.s.x); rond.setAttribute("transform", `translate(${q.x.toFixed(1)} ${q.y.toFixed(1)}) scale(${(1 + 0.06 * Math.sin(t * 5)).toFixed(3)})`); }); this.e.apres(() => { suit(); g.remove(); });
    this.consigne(o.tu, o.vous); this.guide(() => ["glisser", P.filter((_, i) => i % 15 === 0)], 1.4);
    const { p, ok } = promesse(), pris = promesse(), tak = o.takbir ? this.takbir(pris.p) : Promise.resolve(); tak.catch(() => {}); let tient = false, s = 0, dit = 0;
    const lache = m.prise(this.e, {
      bas: (q) => { const c = pt(F.s.x); if (Math.hypot(q.x - c.x, q.y - c.y) > 190) return; tient = true; pris.ok(); s = S.findIndex((v) => v >= F.s.x - 0.002); if (s < 0) s = 0; F.s.w = 20; bruit("appui-1", 0.7); return true; },
      bouge: (q) => { if (!tient) return; let best = s, dm = 210; for (let i = Math.max(0, s - 14); i <= Math.min(N, s + 16); i++) { const d = Math.hypot(P[i].x - q.x, P[i].y - q.y); if (d < dm) { dm = d; best = i; } } s = best; F.s.c = S[s]; if (s >= N - 4) { tient = false; lache(); F.s.w = 14; F.s.c = 1; ok(); } },
      haut: () => { if (!tient) return; tient = false; F.s.w = 6; F.s.c = 0; if (s > N * 0.25) { this.presses++; if (dit++ < 2) o.trop?.(); } },
    });
    await this.e.attend(p); this.guide(null); this.consigne(null); suit(); g.remove(); souffle(0.05, 0.5, 400, 700); bruit("pose-3", 0.8); await this.e.pause(0.3);
    // Son geste est fait ; l'explication, elle, va au bout avant que la carte d'après n'arrive.
    await tak; await this.T.silence(this.e, 9);
  }
  /** Le takbir d'un changement de position : le récitateur le dit quand le corps bouge, dès que l'explication est finie ; il s'écrit en même temps. */
  private async takbir(pris: Promise<void>) {
    await this.e.attend(pris); await this.T.silence(this.e, 9); const s = lecteur.dire("p-takbir", 0, 1, PAROLES.takbir.ar.split(" ")); if (!s) return;
    const t = el("p", "but-dit appui"); t.append(arabeEcrit(PAROLES.takbir.ar)); this.mains.append(t); this.e.apres(() => t.remove()); await this.e.pause(s.d + 0.25); t.remove();
  }
  /** Les paroles arrivent : la carte prend la place, avec la position dessinée dans un coin ; l'élève la garde aussi longtemps qu'il veut. */
  private async dire(nom: NomParole, fois?: number, image: string | undefined = dessinCorps(this.F.position(), this.F.face.x)) { this.F.c.vers({ o: 0 }); await this.e.pause(0.14); await this.parole(nom, { fois, ...(image ? { image } : {}) }); this.F.c.vers({ o: 1, k: 1, y: 500 }); await this.e.pause(0.15); }

  // ═════════ 0. Debout ═════════
  private async debout() {
    if (!this.demande && !this.refait) { this.sobre = false; this.F.c.pose({ o: 0 }); await this.annoncerButs(async () => { await this.dit("pe01", "pa01", "pd01", { surMot: { guide: () => this.aparte("x01", "x01", null) } }); await this.dit("pe02", "pa02", "pd02"); await this.dit("pe03", null, null); await this.dit("pe04", null, null); }); this.sobre = true; this.F.c.vers({ o: 1 }); }
    this.T.mettre("k-seule"); await this.e.pause(0.3); this.lance("pe05", "pa03", "pd03");
    await this.mener(["debout", "mains"], "main", { tu: "Lève ses mains.", vous: "Levez ses mains." }); await this.dire("takbir");
    await this.mener(["mains", "poitrine"], "main", { tu: "Pose ses mains sur la poitrine.", vous: "Posez les mains sur la poitrine." }); await this.dit("pe06", null, null); await this.fatiha("Continuer la prière");
  }
  /** La Fatiha, dans le même livre aux grands mots que le support du Coran : verset après verset, avec un vrai cheikh, autant de fois qu'il veut. */
  private async fatiha(fin: string) {
    this.guide(null); this.consigne(null); this.T.cacher(); /* rien ne se lit par-dessus le Coran */ this.T.recueillir(true); this.e.apres(() => this.T.recueillir(false)); const { p, ok } = promesse(), M = new Mushaf(this.mains.parentElement!.parentElement!, this.D, this.vous, { s: 1 }, true, { t: fin, f: ok }); this.e.apres(() => M.fermer()); await this.e.attend(p); M.fermer(); this.T.recueillir(false); await this.e.pause(0.2);
  }

  // ═════════ 1. L'inclinaison ═════════
  private async incline() { this.lance("pe10", "pa04", "pd04"); await this.mener(["poitrine", "mains", "incline"], "tete", { takbir: true, tu: "Glisse, et incline-le jusqu'au bout.", vous: "Glissez, et inclinez-le jusqu'au bout.", trop: () => void this.reagit("pe12", "pa16", "pd17", this.enfant ? {} : { seg: this.vous ? 1 : 0 }) }); this.monde.rond(points(this.F.position(1)).epaule, this.monde.theme.accent, 60, 200); this.lance("pe11", null, null); await this.dire("ruku"); }

  // ═════════ 2. Le redressement ═════════
  private async redresse() {
    this.lance("pe13", "pa05", "pd05"); await this.mener([...REDRESSE], "tete", { tu: "Relève-le jusqu'en haut.", vous: "Relevez-le jusqu'en haut.", trop: () => void this.reagit("pe15", "pa16", "pd17", this.enfant ? {} : { seg: 3 }) }); await this.dire("leve");
    // Une fois debout : la parole seule. À la fin, ce qu'il vient de faire.
    this.F.va([...REDRESSE], EN_CHEMIN); this.lance("pe14", null, null); await this.dire("louange", undefined, "");
  }

  // ═════════ 3. La prosternation : sept appuis ═════════
  private async prosterne() {
    const m = this.monde, F = this.F; this.lance("pe20", "pa06", "pd06"); await this.mener(["accroupi", "genoux", "prosterne"], "tete", { takbir: true, tu: "Accompagne-le jusqu'au sol.", vous: "Accompagnez-le jusqu'au sol.", trop: () => void this.reagit("pe37", "pa16", "pd17", { seg: this.enfant ? 2 : 3 }) });
    // Le front avec le nez, les deux mains, les deux genoux, le bout des deux pieds.
    const Z = [{ x: 846, y: 836, r: 74, n: 1, t: "le front, avec le nez" }, { x: 742, y: 850, r: 56, n: 2, t: "les deux mains" }, { x: 590, y: 834, r: 64, n: 2, t: "les deux genoux" }, { x: 446, y: 846, r: 60, n: 2, t: "le bout des deux pieds" }], g = svg("g", {}, m.devant), pastilles = Array.from({ length: 7 }, (_, i) => svg("circle", { cx: 800 - i * 100, cy: 210, r: 30, fill: "none", stroke: m.theme.accent, "stroke-width": 8, class: "perle" }, g)); this.e.apres(() => g.remove()); const nom = el("p", "but-dit appui", ""); this.mains.append(nom); this.e.apres(() => nom.remove());
    this.consigne("Trouve les sept appuis : touche-les.", "Touchez les sept appuis."); this.guide(() => { const z = Z.find((q) => !(q as { f?: boolean }).f); return z ? ["toucher", [z]] : null; }, 4); let n = 0, k = 0;
    await this.e.attend(new Promise<void>((ok) => { const lache = m.prise(this.e, { bas: (q) => { const L = Z.map((z, i) => ({ z, i, d: Math.hypot(q.x - z.x, q.y - z.y) - z.r })).filter((x) => x.d < 26).sort((a, b) => a.d - b.d), x = L.find((y) => !(y.z as { f?: boolean }).f); if (!x) { if (!L.length && q.y > 520) { this.rates++; m.rond(q, m.theme.filet, 10, 60, 0.4); } return true; } (x.z as { f?: boolean }).f = true; bruit("pose-2", 1.2); m.rond(x.z, m.theme.accent, 30, 130, 0.6); svg("circle", { cx: x.z.x, cy: x.z.y, r: 24, fill: m.theme.accent, stroke: "#fff", "stroke-width": 7, class: "naissant" }, g); for (let j = 0; j < x.z.n; j++) pastilles[k++].setAttribute("fill", m.theme.accent); nom.textContent = `${k} : ${x.z.t}`; if (this.enfant) this.reagit("pe21", null, null, { seg: x.i }); if (++n === 4) { lache(); ok(); } return true; } }); }));
    this.guide(null); this.consigne(null); await this.e.pause(this.enfant ? 0.9 : 0.5); g.remove(); nom.remove(); await this.dit("pe22", null, null); await this.but(0, this.rates < 5); F.c.vers({ o: 1 }); this.lance("pe23", null, null); await this.dire("sujud");
  }

  // ═════════ 4. L'assise, puis la seconde prosternation ═════════
  private async assis() {
    this.lance("pe24", "pa07", "pd07"); await this.mener(["prosterne", "assis"], "tete", { takbir: true, tu: "Fais-le asseoir.", vous: "Faites-le asseoir." }); await this.dire("pardon");
    this.lance("pe25", null, null); await this.mener(["assis", "prosterne"], "tete", { takbir: true, tu: "Et une deuxième prosternation.", vous: "Et une seconde prosternation." }); await this.dire("sujud"); await this.but(1, this.presses < 7); this.F.va(["prosterne", "assis"]); this.F.c.vers({ o: 1 }); this.F.s.w = 6; this.F.s.c = 1; await this.e.pause(0.9);
  }

  // ═════════ 5. Le salut ═════════
  private async salut() {
    const m = this.monde, F = this.F; F.va(["assis"]); this.lance("pe30", "pa08", "pd08"); const tour = async (sens: 1 | -1, tu: string, vous: string) => {
      const t = points(POSITIONS.assis).tete, but = { x: t.x + sens * 210, y: t.y }; this.consigne(tu, vous); this.guide(() => ["glisser", [t, but]], 1.2); const g = svg("path", { d: `M${t.x + sens * 90} ${t.y} H ${but.x} m ${-sens * 26} -24 l ${sens * 26} 24 l ${-sens * 26} 24`, fill: "none", stroke: m.theme.accent, "stroke-width": 12, "stroke-linecap": "round", "stroke-linejoin": "round", class: "apparait" }, m.devant); this.e.apres(() => g.remove());
      await this.e.attend(new Promise<void>((ok) => { let d: Pt | null = null; const lache = m.prise(this.e, { bas: (q) => { if (Math.hypot(q.x - t.x, q.y - t.y) > 240) return; d = q; return true; }, bouge: (q) => { if (!d) return; const k = Math.max(0, Math.min(1, ((q.x - d.x) * sens) / 170)); F.face.c = sens * k; if (k >= 1) { d = null; lache(); ok(); } }, haut: () => { if (d) { F.face.c = 0; d = null; } } }); })); this.guide(null); this.consigne(null); g.remove(); bruit("pose-3", 0.8);
    };
    // Sa droite est de notre côté : il se tourne vers nous, puis de l'autre côté.
    await tour(1, "Tourne sa tête à droite.", "Tournez la tête à droite."); await this.dire("salut", 1); F.face.c = 0; await this.e.pause(0.25); await tour(-1, "Et maintenant, à gauche.", "Et maintenant, à gauche."); await this.dire("salut", 1); F.face.c = 0; await this.but(2); this.sobre = false;
    this.F.c.vers({ o: 0 }); this.T.mettre("bas"); await this.e.pause(0.3); if (!this.court) { await this.dit("pe31", "pa10", "pd10"); await this.dit("pe32", "pa11", "pd11"); await this.dit("pe33", "pa12", "pd12"); await this.dit(null, null, "pd13"); }
  }

  // ═════════ 6. Dans l'ordre ═════════
  /**
   * L'ordre du texte relu, sans rien sauter (relecteur, 26/12/2026) : le redressement est entre l'inclinaison et la prosternation (2.3), l'assise entre les
   * deux prosternations (2.5) ; puis, après le tachahhoud, le salut (2.8).
   */
  private async ordre() {
    const m = this.monde, D = (p: NomPosition, f = 0) => dessinCorps(POSITIONS[p], f), L = [{ d: D("debout"), n: "Debout" }, { d: D("incline"), n: "On s'incline" }, { d: SE_REDRESSE(), n: "On se redresse" }, { d: D("prosterne"), n: "On se prosterne" }, { d: D("assis"), n: "On s'assoit" }, { d: D("prosterne"), n: "On se prosterne encore" }, { d: D("assis", 1), n: "Le salut" }];
    const melange = [3, 6, 1, 4, 0, 5, 2], X = [875, 625, 375, 125, 750, 500, 250], N = L.length; this.sobre = false; this.lance("pe34", "pa13", "pd14"); this.consigne("Touche les gestes dans l'ordre.", "Touchez les gestes dans l'ordre.");
    const cartes = melange.map((g, j) => { const c = new Corps(m, `<path d="${arche(222, 264)}" fill="${m.theme.carte}" ${this.vous ? `stroke="${m.theme.filet}" stroke-width="5"` : ""}/><g class="geste">${L[g].d}</g>`, { x: X[j], y: 1200, k: 0.8 }); /* le dessin remplit la carte, posé sur son bord */ const q = c.g.querySelector<SVGGElement>(".geste")!, b = q.getBBox(), k = Math.min(196 / b.width, 206 / b.height); q.setAttribute("transform", `translate(${(-(b.x + b.width / 2) * k).toFixed(1)} ${(122 - (b.y + b.height) * k).toFixed(1)}) scale(${k.toFixed(3)})`); setTimeout(() => c.vers({ y: j < 4 ? 452 : 734, k: 1 }), j * 70); return { c, g, mise: false }; });
    const places = L.map((_, j) => new Corps(m, `<path d="${arche(118, 146)}" fill="${m.theme.filet}"/><text class="latin" text-anchor="middle" y="26" font-size="62" fill="${m.theme.encre}" opacity=".6">${j + 1}</text>`, { x: 914 - j * 138, y: -140 })); places.forEach((p, j) => setTimeout(() => p.vers({ y: 168 }), j * 50));
    let n = 0, faux = 0; const la = () => cartes.find((k) => !k.mise && k.g === n)!; this.guide(() => ["toucher", [la().c.p]], 7);
    await this.e.attend(new Promise<void>((ok) => {
      const lache = m.prise(this.e, { bas: (q) => {
        const x = cartes.find((k) => !k.mise && Math.abs(q.x - k.c.p.x) < 117 && Math.abs(q.y - k.c.p.y) < 138); if (!x) return; bruit("appui-1");
        // Les deux prosternations se ressemblent : l'une vaut l'autre.
        if (x.g !== n && L[x.g].d === L[n].d) { la().g = x.g; x.g = n; }
        if (x.g !== n) { faux++; this.ordreFaux++; x.c.refuse(); this.reagit(faux % 2 ? "pe35" : "pe36", "pa14", "pd15"); if (faux > 1) la().c.bondit(1); return true; }
        const p = places[n]; x.mise = true; x.c.vers({ x: p.x.c, y: p.y.c, k: 0.52 }, 15, 0.75); m.corps.appendChild(x.c.g); bruit("pose-1", 1.2); m.eclat({ x: p.x.c, y: 130 }, 5, undefined, 0.6); const dit = L[n++].n; this.consigne(n === N ? null : n === N - 1 ? `${dit}. Et tout à la fin de la prière\u00a0?` : `${dit}. Et\u00a0après\u00a0?`); if (n === N) { lache(); ok(); } return true;
      } });
    }));
    this.guide(null); this.consigne(null); await this.e.pause(0.4); cartes.forEach((k) => k.c.vers({ o: 0 })); places.forEach((p) => p.vers({ o: 0 })); await this.e.pause(0.2); await this.but(3, this.ordreFaux < 4); await this.dit("pe38", "pa15", "pd16"); await this.dit("pe39", null, null);
  }
}
