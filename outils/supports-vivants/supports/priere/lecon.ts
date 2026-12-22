/**
 * Une unité de prière, pour débuter : l'élève glisse son doigt, le corps de Bilal change de position avec lui, et à chaque position il y a une
 * seule parole à dire. Le déroulé est celui du cheikh Ibn Baz (livret « La description de la prière du Prophète ﷺ »). Pendant les positions, personne ne plaisante.
 */
import { chaque, el, promesse, Pt, Ressort, svg } from "../../moteur/base";
import { Corps, Monde } from "../../moteur/scene";
import { Recitation, taireRecitation } from "../../moteur/recitation";
import { arche, But, Support } from "../../moteur/support";
import { bruit, souffle } from "../../moteur/voix";
import { dessinCorps, enChemin, NomPosition, points, Position, POSITIONS } from "./corps";

export const MOMENTS = ["Debout", "On s'incline", "On se redresse", "On se prosterne", "On s'assoit", "Le salut", "Dans l'ordre"];
/** La salle : une niche vers la Kaaba, le tapis, le sol. */
export const decorSalle = (m: Monde) => {
  const d = m.decor, c = m.ton === "enfant" ? ["#7A48DA", "#6C3DCB", "#C9AEFF", "#8F60EA"] : m.ton === "adolescent" ? ["#25153F", "#1E1034", "#8257D6", "#33205A"] : ["#F1EAFB", "#E4D8F8", "#BA98FB", "#E6DAF8"], a = (x: number, l: number, h: number, k: string) => svg("path", { d: `M${x - l / 2} 862 V ${862 - h + l / 2} A ${l / 2} ${l / 2} 0 0 1 ${x + l / 2} ${862 - h + l / 2} V 862 Z`, fill: k }, d);
  a(500, 1180, 1000, c[0]); a(-900, 900, 800, c[0]); a(1900, 900, 800, c[0]); a(836, 250, 560, c[1]); a(836, 190, 500, c[3]);
  svg("rect", { x: -6000, y: 862, width: 13000, height: 6000, fill: m.theme.sol }, d); svg("rect", { x: 330, y: 856, width: 610, height: 15, rx: 7, fill: c[2] }, d); for (let i = 0; i < 6; i++) { svg("path", { d: `M${326 - i * 0.1} ${859 + i * 2} h -14`, stroke: c[2], "stroke-width": 1.6 }, d); svg("path", { d: `M941 ${859 + i * 2} h 14`, stroke: c[2], "stroke-width": 1.6 }, d); }
};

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
  readonly buts: But[] = [{ nom: "Les sept appuis", etape: 3 }, { nom: "Guider chaque position", etape: 4 }, { nom: "Une parole à chaque position", etape: 5 }, { nom: "Le bon ordre", etape: 6 }];
  private F!: Fidele; private presses = 0; private rates = 0; private ordreFaux = 0; protected sobre = true;
  protected aRenforcer() { return [...(this.rates > 2 ? ["les sept appuis"] : []), ...(this.presses > 4 ? ["la tranquillité"] : []), ...(this.ordreFaux > 2 ? ["l'ordre"] : [])]; }
  protected motDuBut(): [string, number] | null { return this.enfant ? ["pe37", 1] : this.vous ? ["pd17", 2] : ["pa16", 2]; }
  private depart(i: number): NomPosition { return (["debout", "poitrine", "incline", "poitrine", "prosterne", "assis", "debout"] as const)[Math.max(0, i)]; }
  protected preparer(i: number) { this.F?.fermer(); this.F = new Fidele(this.monde, [this.depart(i)]); this.F.c.o.pose(0); if (i !== 6 && i >= 0) this.F.c.vers({ o: 1 }); if (i > 0 && i < 6) this.T.mettre("k-seule"); }
  protected fin() { this.F.va(["assis"]); this.F.c.pose({ k: 0.62, y: 200 }); this.F.c.vers({ o: 1 }); }
  arreter() { this.F?.fermer(); super.arreter(); }
  protected async scene(i: number) { return [this.debout, this.incline, this.redresse, this.prosterne, this.assis, this.salut, this.ordre][i].call(this); }

  /** L'élève prend la tête (ou les mains) et la mène d'une position à l'autre. S'il lâche trop tôt, on l'attend, sans le presser. */
  private async mener(L: NomPosition[], quoi: "tete" | "main", o: { tu: string; vous: string; trop?: () => void; duree?: number }) {
    const m = this.monde, F = this.F, N = 90; F.va(L); F.c.vers({ k: 1, x: 500, y: 500 }); const pt = (s: number): Pt => { const q = points(enChemin(L, s))[quoi]; return quoi === "main" ? { x: q.x + 16, y: q.y } : q; };
    // Le doigt avance sur la distance, pas sur le temps : là où la tête ne bouge presque pas (les mains se lèvent), le corps continue tout seul.
    const fin0 = Array.from({ length: 361 }, (_, i) => pt(i / 360)), long = [0]; for (let i = 1; i <= 360; i++) long.push(long[i - 1] + Math.hypot(fin0[i].x - fin0[i - 1].x, fin0[i].y - fin0[i - 1].y) + 0.02); const S = Array.from({ length: N + 1 }, (_, i) => { const d = (long[360] * i) / N; let j = 0; while (j < 360 && long[j] < d) j++; return j / 360; }), P = S.map(pt);
    const g = svg("g", { class: "apparait" }, m.devant), fil = svg("path", { d: "M" + P.map((q) => `${q.x.toFixed(0)} ${q.y.toFixed(0)}`).join(" L "), fill: "none", stroke: m.theme.accent, "stroke-width": 9, "stroke-dasharray": "2 25", "stroke-linecap": "round", class: "marche" }, g), but = svg("circle", { cx: P[N].x, cy: P[N].y, r: 34, fill: "none", stroke: m.theme.accent, "stroke-width": 8, "stroke-dasharray": "5 14", "stroke-linecap": "round", class: "cible" }, g), rond = svg("g", {}, g); svg("circle", { r: 62, fill: m.theme.accent, opacity: 0.24 }, rond); svg("circle", { r: 22, fill: "#fff", stroke: m.theme.accent, "stroke-width": 9 }, rond); void fil; void but;
    const suit = chaque((t) => { const q = pt(F.s.x); rond.setAttribute("transform", `translate(${q.x.toFixed(1)} ${q.y.toFixed(1)}) scale(${(1 + 0.06 * Math.sin(t * 5)).toFixed(3)})`); }); this.e.apres(() => { suit(); g.remove(); });
    this.consigne(o.tu, o.vous); this.guide(() => ["glisser", P.filter((_, i) => i % 15 === 0)], 1.4);
    const { p, ok } = promesse(); let tient = false, s = 0, dit = 0;
    const lache = m.prise(this.e, {
      bas: (q) => { const c = pt(F.s.x); if (Math.hypot(q.x - c.x, q.y - c.y) > 190) return; tient = true; s = S.findIndex((v) => v >= F.s.x - 0.002); if (s < 0) s = 0; F.s.w = 20; bruit("appui-1", 0.7); return true; },
      bouge: (q) => { if (!tient) return; let best = s, dm = 210; for (let i = Math.max(0, s - 14); i <= Math.min(N, s + 16); i++) { const d = Math.hypot(P[i].x - q.x, P[i].y - q.y); if (d < dm) { dm = d; best = i; } } s = best; F.s.c = S[s]; if (s >= N - 4) { tient = false; lache(); F.s.w = 14; F.s.c = 1; ok(); } },
      haut: () => { if (!tient) return; tient = false; F.s.w = 6; F.s.c = 0; if (s > N * 0.25) { this.presses++; if (dit++ < 2) o.trop?.(); } },
    });
    await this.e.attend(p); this.guide(null); this.consigne(null); suit(); g.remove(); souffle(0.05, 0.5, 400, 700); bruit("pose-3", 0.8); await this.e.pause(0.3);
  }
  /** Les paroles arrivent : le corps se fait plus petit, en haut, et la carte prend le bas. */
  private async dire(nom: Parameters<Priere["parole"]>[0], fois?: number) { this.F.c.vers({ k: 0.6, y: 262 }, 9, 0.95); await this.e.pause(0.2); await this.parole(nom, { fois }); this.F.c.vers({ k: 1, y: 500 }, 9, 0.95); await this.e.pause(0.15); }
  /** On reste immobile : le doigt posé, le temps que chaque os retrouve sa place. */
  private async tenir(secondes: number) {
    const m = this.monde, F = this.F, c = () => points(F.position()).epaule, g = svg("g", { class: "apparait" }, m.devant), L = 2 * Math.PI * 92; svg("circle", { r: 92, fill: "none", stroke: m.theme.filet, "stroke-width": 16 }, g); const a = svg("circle", { r: 92, fill: "none", stroke: m.theme.accent, "stroke-width": 16, "stroke-linecap": "round", transform: "rotate(-90)", "stroke-dasharray": `${L}`, "stroke-dashoffset": L }, g), place = c(); g.setAttribute("transform", `translate(${place.x} ${place.y + 60})`); this.e.apres(() => g.remove());
    this.consigne("Pose ton doigt sur lui, et ne bouge plus.", "Posez le doigt sur lui, et ne bougez plus."); this.guide(() => ["tenir", [{ x: place.x, y: place.y + 60 }]], 1); const { p, ok } = promesse(); let tient = false, k = 0, dit = 0;
    const f = chaque((_, dt) => { k = Math.max(0, Math.min(1, k + (tient ? dt / secondes : -dt * 1.6))); a.setAttribute("stroke-dashoffset", String(L * (1 - k))); if (k >= 1) { f(); lache(); ok(); } }); this.e.apres(f);
    const lache = m.prise(this.e, { bas: (q) => { if (Math.hypot(q.x - place.x, q.y - place.y - 60) > 240) return; tient = true; bruit("appui-1", 0.6); return true; }, haut: () => { tient = false; if (k > 0.1 && k < 1) { this.presses++; if (dit++ < 1) this.reagit("pe15", "pa16", "pd17", this.enfant ? {} : { seg: 3 }); } } });
    await this.e.attend(p); this.guide(null); this.consigne(null); bruit("pose-1", 1.1); g.remove();
  }

  // ═════════ 0. Debout ═════════
  private async debout() {
    if (!this.demande) { this.sobre = false; this.F.c.pose({ o: 0 }); await this.annoncerButs(async () => { await this.dit("pe01", "pa01", "pd01", { surMot: { guide: () => this.aparte("x01", "x01", null) } }); await this.dit("pe02", "pa02", "pd02"); await this.dit("pe03", null, null); await this.dit("pe04", null, null); }); this.sobre = true; this.F.c.vers({ o: 1 }); }
    this.T.mettre("k-seule"); await this.e.pause(0.3); this.lance("pe05", "pa03", "pd03");
    await this.mener(["debout", "mains"], "main", { tu: "Lève ses mains.", vous: "Levez ses mains." }); await this.dire("takbir");
    await this.mener(["mains", "poitrine"], "main", { tu: "Pose ses mains sur la poitrine.", vous: "Posez les mains sur la poitrine." }); this.lance("pe06", null, null); await this.fatiha();
  }
  /** La Fatiha entière, telle qu'elle est écrite dans le Coran ; un toucher, et un vrai cheikh la récite : chaque mot s'allume quand il le dit. */
  private async fatiha() {
    this.F.c.vers({ k: 0.42, y: 160 }, 9, 0.95); await this.e.pause(0.15); const d = el("div", "parole fatiha-p"), b = el("button", "dire"), a = el("span", "ar"), mots: HTMLElement[][] = []; b.type = "button"; a.lang = "ar"; a.dir = "rtl";
    // Aux petits, un verset à la fois, en très grand : il change avec le cheikh.
    const lignes = this.D.fatiha.map((v, i) => { const l = el("span", "verset-f"); mots.push(v.split(" ").filter(Boolean).map((w) => { const m = el("span", "mot-f", w); l.append(m, " "); return m; })); l.append(el("span", "fin-v", String.fromCharCode(0x0661 + i)), " "); a.append(l); return l; }), perles = el("span", "perles"); lignes.forEach(() => perles.append(el("i"))); if (this.enfant) d.classList.add("grande");
    let ou = 0; const montrer = (k: number) => { ou = k; lignes.forEach((l, i) => l.classList.toggle("ici", i === k)); [...perles.children].forEach((x, i) => x.classList.toggle("plein", i <= k)); }; montrer(0);
    const R = await this.e.attend(Recitation.de(1)), V = [1, 2, 3, 4, 5, 6, 7]; void R?.preparer(V); const pied = el("span", "pied-parole"), hp = el("span", `hp ${R ? "" : "vide"}`); hp.innerHTML = `<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 9.5h3.5L12 5.5v13L7.5 14.5H4Z"/><path d="M15.5 9.2a4 4 0 0 1 0 5.6M18 6.8a7.4 7.4 0 0 1 0 10.4"/></svg>`; pied.append(hp); if (this.enfant) pied.append(perles); b.append(a, pied); d.append(b); this.mains.append(d); this.e.apres(() => d.remove());
    let tour = 0; const reciter = async () => { const t = ++tour; if (!R || !(await R.preparer(V))) { this.avouer(hp); montrer((ou + 1) % 7); return; } this.T.taire(); hp.classList.add("joue"); for (const v of V.slice(ou === 6 ? 0 : ou)) for (const x of R.phrases(v)) { if (t !== tour) return; montrer(v - 1); await R.cheikh(this.e, v, x, (k) => mots.flat().forEach((m) => m.classList.toggle("dit", k !== null && m === mots[v - 1][k]))); } hp.classList.remove("joue"); };
    this.T.recueillir(true); this.e.apres(() => this.T.recueillir(false)); const taire = () => { tour++; taireRecitation(); hp.classList.remove("joue"); mots.flat().forEach((m) => m.classList.remove("dit")); }; b.addEventListener("click", () => { this.agit(); if (hp.classList.contains("joue")) taire(); else void reciter().catch(() => {}); });
    this.consigne("Touche la carte, et récite avec le cheikh.", "Touchez la carte pour entendre la Fatiha."); await this.e.pause(0.6); await this.continuer("Continuer", "sous-parole"); taire(); this.T.recueillir(false); this.consigne(null); d.classList.add("part"); await this.e.pause(0.2); d.remove(); this.F.c.vers({ k: 1, y: 500 }, 9, 0.95); await this.e.pause(0.2);
  }

  // ═════════ 1. L'inclinaison ═════════
  private async incline() { this.lance("pe10", "pa04", "pd04"); await this.mener(["poitrine", "mains", "incline"], "tete", { tu: "Glisse, et incline-le jusqu'au bout.", vous: "Glissez, et inclinez-le jusqu'au bout.", trop: () => void this.reagit("pe12", "pa16", "pd17", this.enfant ? {} : { seg: this.vous ? 1 : 0 }) }); this.monde.rond(points(this.F.position(1)).epaule, this.monde.theme.accent, 60, 200); this.lance("pe11", null, null); await this.dire("ruku"); }

  // ═════════ 2. Le redressement ═════════
  private async redresse() { this.lance("pe13", "pa05", "pd05"); await this.mener(["incline", "mains", "poitrine"], "tete", { tu: "Relève-le, doucement.", vous: "Relevez-le, doucement.", trop: () => void this.reagit("pe15", "pa16", "pd17", this.enfant ? {} : { seg: 3 }) }); if (!this.enfant) await this.dire("leve"); await this.tenir(this.enfant ? 1.8 : 2.2); this.lance("pe14", null, null); await this.dire("louange"); }

  // ═════════ 3. La prosternation : sept appuis ═════════
  private async prosterne() {
    const m = this.monde, F = this.F; this.lance("pe20", "pa06", "pd06"); await this.mener(["poitrine", "accroupi", "genoux", "prosterne"], "tete", { tu: "Accompagne-le jusqu'au sol.", vous: "Accompagnez-le jusqu'au sol.", trop: () => void this.reagit("pe37", "pa16", "pd17", { seg: this.enfant ? 2 : 3 }) });
    // Le front avec le nez, les deux mains, les deux genoux, le bout des deux pieds.
    const Z = [{ x: 846, y: 836, r: 74, n: 1, t: "le front, avec le nez" }, { x: 742, y: 850, r: 56, n: 2, t: "les deux mains" }, { x: 590, y: 834, r: 64, n: 2, t: "les deux genoux" }, { x: 446, y: 846, r: 60, n: 2, t: "le bout des deux pieds" }], g = svg("g", {}, m.devant), pastilles = Array.from({ length: 7 }, (_, i) => svg("circle", { cx: 800 - i * 100, cy: 210, r: 30, fill: "none", stroke: m.theme.accent, "stroke-width": 8, class: "perle" }, g)); this.e.apres(() => g.remove()); const nom = el("p", "but-dit appui", ""); this.mains.append(nom); this.e.apres(() => nom.remove());
    this.consigne("Trouve les sept appuis : touche-les.", "Touchez les sept appuis."); this.guide(() => { const z = Z.find((q) => !(q as { f?: boolean }).f); return z ? ["toucher", [z]] : null; }, 4); let n = 0, k = 0;
    await this.e.attend(new Promise<void>((ok) => { const lache = m.prise(this.e, { bas: (q) => { const L = Z.map((z, i) => ({ z, i, d: Math.hypot(q.x - z.x, q.y - z.y) - z.r })).filter((x) => x.d < 26).sort((a, b) => a.d - b.d), x = L.find((y) => !(y.z as { f?: boolean }).f); if (!x) { if (!L.length && q.y > 520) { this.rates++; m.rond(q, m.theme.filet, 10, 60, 0.4); } return true; } (x.z as { f?: boolean }).f = true; bruit("pose-2", 1.2); m.rond(x.z, m.theme.accent, 30, 130, 0.6); svg("circle", { cx: x.z.x, cy: x.z.y, r: 24, fill: m.theme.accent, stroke: "#fff", "stroke-width": 7, class: "naissant" }, g); for (let j = 0; j < x.z.n; j++) pastilles[k++].setAttribute("fill", m.theme.accent); nom.textContent = `${k} : ${x.z.t}`; if (this.enfant) this.reagit("pe21", null, null, { seg: x.i }); if (++n === 4) { lache(); ok(); } return true; } }); }));
    this.guide(null); this.consigne(null); await this.e.pause(this.enfant ? 0.9 : 0.5); g.remove(); nom.remove(); await this.dit("pe22", null, null); await this.but(0, this.rates < 5); F.c.vers({ o: 1 }); this.lance("pe23", null, null); await this.dire("sujud");
  }

  // ═════════ 4. L'assise, puis la seconde prosternation ═════════
  private async assis() {
    this.lance("pe24", "pa07", "pd07"); await this.mener(["prosterne", "assis"], "tete", { tu: "Fais-le asseoir, bien calme.", vous: "Faites-le asseoir, bien calme." }); await this.dire("pardon");
    this.lance("pe25", null, null); await this.mener(["assis", "prosterne"], "tete", { tu: "Et une deuxième prosternation.", vous: "Et une seconde prosternation." }); await this.dire("sujud"); await this.but(1, this.presses < 7); this.F.va(["prosterne", "assis"]); this.F.c.vers({ o: 1 }); this.F.s.w = 6; this.F.s.c = 1; await this.e.pause(0.9);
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
  private async ordre() {
    const m = this.monde, L: { p: NomPosition; f: number; n: string }[] = [{ p: "mains", f: 0, n: "Debout" }, { p: "incline", f: 0, n: "On s'incline" }, { p: "prosterne", f: 0, n: "On se prosterne" }, { p: "assis", f: 0, n: "On s'assoit" }, { p: "assis", f: 1, n: "Le salut" }], melange = [2, 4, 0, 3, 1], X = [770, 500, 230, 640, 360];
    this.sobre = false; this.lance("pe34", "pa13", "pd14"); this.consigne("Touche les positions dans l'ordre.", "Touchez les positions dans l'ordre."); const cartes = melange.map((g, j) => { const c = new Corps(m, `<path d="${arche(250, 300)}" fill="${m.theme.carte}" ${this.vous ? `stroke="${m.theme.filet}" stroke-width="5"` : ""}/><g transform="translate(-118 -92) scale(.236)">${dessinCorps(POSITIONS[L[g].p], L[g].f)}</g>`, { x: X[j], y: 1200, k: 0.8 }); setTimeout(() => c.vers({ y: j < 3 ? 470 : 800, k: 1 }), j * 70); return { c, g }; });
    const places = L.map((_, j) => new Corps(m, `<path d="${arche(130, 160)}" fill="${m.theme.filet}"/><text class="latin" text-anchor="middle" y="28" font-size="68" fill="${m.theme.encre}" opacity=".6">${j + 1}</text>`, { x: 860 - j * 180, y: -140 })); places.forEach((p, j) => setTimeout(() => p.vers({ y: 150 }), j * 50)); let n = 0, faux = 0; this.guide(() => ["toucher", [cartes.find((x) => x.g === n)!.c.p]], 7);
    await this.e.attend(new Promise<void>((ok) => { const lache = m.prise(this.e, { bas: (q) => { const x = cartes.find((k) => k.g >= n && Math.abs(q.x - k.c.p.x) < 131 && Math.abs(q.y - k.c.p.y) < 156); if (!x) return; bruit("appui-1"); if (x.g !== n) { faux++; this.ordreFaux++; x.c.refuse(); this.reagit(faux % 2 ? "pe35" : "pe36", "pa14", "pd15"); if (faux > 1) cartes.find((k) => k.g === n)?.c.bondit(1); return true; } const p = places[n]; x.c.vers({ x: p.x.c, y: p.y.c, k: 0.5 }, 15, 0.75); m.corps.appendChild(x.c.g); bruit("pose-1", 1.2); m.eclat({ x: p.x.c, y: 110 }, 5, undefined, 0.6); n++; if (n >= 5) { lache(); ok(); } return true; } }); }));
    this.guide(null); this.consigne(null); await this.e.pause(0.4); cartes.forEach((k) => k.c.vers({ o: 0 })); places.forEach((p) => p.vers({ o: 0 })); await this.e.pause(0.2); await this.but(3, this.ordreFaux < 4); await this.dit("pe38", "pa15", "pd16"); await this.dit("pe39", null, null);
  }
}
