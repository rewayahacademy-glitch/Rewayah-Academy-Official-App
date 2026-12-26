/**
 * Ce qui se remplit pendant toute la leçon (directeur, 22/12/2026 : « revoir le scénario pour qu'on puisse suivre le jeu, l'avancée, la
 * maîtrise, la reconnaissance, tout ça logiquement, adapté à chaque âge »). Un seul état, trois dessins :
 *  - l'enfant allume un phare : un étage par savoir, une fenêtre par lettre ; plus il brille, plus les bateaux approchent du port ;
 *  - l'adolescent ouvre un mot du Coran : ses trois lettres sortent de l'ombre à mesure qu'il les maîtrise ;
 *  - l'adulte remplit un tableau : une ligne par savoir, une colonne par lettre.
 * Une lumière ne s'allume que pour une réussite SANS AIDE. Celle qui reste éteinte dit où revenir : jamais une note, jamais un classement.
 */
import { calme, mix, svg } from "../../moteur/base";
import { arche, MOT } from "../../moteur/gestes";
import { arabe, arabeRond, Corps, Monde, Nom, Ton } from "../../moteur/scene";

export const NOMS: Nom[] = ["ba", "ta", "tha"];
export const AR: Record<Nom, string> = { ba: "ب", ta: "ت", tha: "ث" };
/** Les savoirs, dans l'ordre où on les gagne. Le dernier (le Coran) couronne les autres. */
export const SAVOIRS: Record<Ton, string[]> = {
  enfant: ["Ses points", "Son nom", "La reconnaître", "La lire", "La dessiner", "Dans le Coran"],
  adolescent: ["Ses points", "Sa place dans la bouche", "La reconnaître", "La lire dans un mot", "L'écrire", "Dans le Coran"],
  adulte: ["Ses points", "Sa prononciation", "La reconnaître", "La lire dans un mot", "L'écrire", "Dans le Coran"],
};
/** Par lettre et par savoir : 0 pas encore, 1 à reprendre, 2 réussi sans aide. */
export type Etat = Record<Nom, number[]>;
export const etatVide = (): Etat => ({ ba: [0, 0, 0, 0, 0, 0], ta: [0, 0, 0, 0, 0, 0], tha: [0, 0, 0, 0, 0, 0] });
export const avance = (E: Etat) => NOMS.reduce((a, n) => a + E[n].slice(0, 5).filter((v) => v === 2).length, 0) / 15;

const NUIT = "#2B1B5E", FEU = "#FFD166", CLAIR = "#FFF0BF";
export class Carnet {
  g: SVGGElement; private cases = new Map<string, SVGElement>(); private noms: SVGTextElement[] = []; private bateaux: Corps[] = []; private lettres: Partial<Record<Nom, SVGElement[]>> = {}; private lampe_: SVGElement | null = null; private coches = new Map<string, SVGElement>();
  constructor(private m: Monde, private E: Etat, mot: string, private montreLettres = true) {
    this.g = svg("g", { class: "carnet" }, m.devant); if (m.ton === "enfant") this.phare(); else if (m.ton === "adolescent") this.mot(mot); else this.tableau();
    requestAnimationFrame(() => this.g.classList.add("la"));
  }
  private cle(s: number, n: Nom) { return `${s}:${n}`; }

  // ───────── Enfant : le phare ─────────
  private phare() {
    const g = this.g, X = 735, BAS = 800, H = 112, E = this.E;
    svg("rect", { x: -6000, y: -6000, width: 13000, height: 13000, fill: NUIT }, g);
    [[60, 235, 4], [215, 170, 6], [330, 222, 4], [120, 330, 5], [470, 40, 5], [40, 470, 4], [300, 385, 5], [455, 170, 4], [-160, 160, 6], [-90, 330, 4], [1010, 120, 5], [1120, 300, 6], [960, 420, 4], [1200, 90, 4]].forEach(([x, y, r]) => svg("circle", { cx: x, cy: y, r, fill: "#EDE4FB", opacity: 0.75 }, g));
    this.lampe_ = svg("path", { class: "faisceau", d: "M0 0 L -2600 -430 L -2600 330 Z", fill: "#CDB6FF", opacity: 0 }, svg("g", { transform: `translate(${X} 178)` }, g));
    const vague = (y: number, a: number, l: number) => { let s = `M-3200 ${y}`; for (let x = -3200; x < 4400; x += l) s += ` q ${l / 4} ${-a} ${l / 2} 0 t ${l / 2} 0`; return s + " V 7000 H -3200 Z"; };
    svg("path", { d: vague(806, 12, 420), fill: "#211248" }, g); const mer = svg("g", {}, g); svg("path", { d: vague(884, 14, 520), fill: "#190D39" }, g);
    svg("rect", { x: 566, y: 794, width: 6000, height: 6000, fill: "#46308A" }, g); svg("rect", { x: 566, y: 794, width: 6000, height: 13, fill: "#7A5BD0" }, g);
    for (let i = 0; i < 5; i++) {
      const y0 = BAS - i * H, l0 = 344 - i * 13, l1 = l0 - 13; svg("path", { d: `M${X - l0 / 2} ${y0} H ${X + l0 / 2} L ${X + l1 / 2} ${y0 - H} H ${X - l1 / 2} Z`, fill: i % 2 ? "#A07AF0" : "#FBF8FF" }, g);
      NOMS.forEach((n, j) => { const f = svg("path", { class: "fenetre", d: arche(56, 74), transform: `translate(${X + (1 - j) * 92} ${y0 - H / 2})`, fill: E[n][i] === 2 ? FEU : NUIT }, g); this.cases.set(this.cle(i, n), f); });
      const t = svg("text", { class: "latin etage", x: X - 194, y: y0 - H / 2 + 15, "text-anchor": "end", "font-size": 43, fill: "#fff", opacity: NOMS.some((n) => E[n][i]) ? 0.95 : 0.5 }, g); t.textContent = SAVOIRS.enfant[i]; this.noms.push(t);
    }
    const h = BAS - 5 * H; svg("rect", { x: X - 158, y: h - 17, width: 316, height: 17, rx: 6, fill: "#EDE4FB" }, g); svg("rect", { x: X - 60, y: h - 108, width: 120, height: 92, fill: "#3A2579", stroke: "#EDE4FB", "stroke-width": 9 }, g);
    const feu = svg("circle", { class: "fenetre", cx: X, cy: h - 62, r: 28, fill: NOMS.every((n) => E[n][5] === 2) ? CLAIR : "#5A45A0" }, g); this.cases.set("lampe", feu); svg("path", { d: `M${X - 84} ${h - 104} A 84 72 0 0 1 ${X + 84} ${h - 104} Z`, fill: "#A07AF0" }, g); svg("circle", { cx: X, cy: h - 186, r: 10, fill: "#EDE4FB" }, g);
    if (this.montreLettres) NOMS.forEach((n, j) => { const x = X + (1 - j) * 92; svg("path", { d: arche(84, 108), transform: `translate(${x} 880)`, fill: "#FBF8FF" }, g); const c = svg("g", {}, g); c.innerHTML = arabeRond(AR[n], 74, x, n === "ba" ? 886 : 900, "#1C1D21"); });
    // Les bateaux : plus il y a de lumière, plus ils sont près.
    const p = avance(E); this.bateaux = [0, 1, 2].map((i) => { const c = new Corps(this.m, arabe("ٮ", 178 - i * 22, 0, 0, "#fff"), { x: this.port(p) - i * 168, y: 868 - i * 10, k: 1 }, mer); c.berce = 0.5; c.x.w = 1.6; c.x.z = 1; return c; });
  }
  private port(p: number) { return mix(92, 468, p); }

  // ───────── Adolescent : le mot ─────────
  private mot(mot: string) {
    const g = this.g, em = 372, x = 512, y = 372, E = this.E; svg("rect", { x: -6000, y: -6000, width: 13000, height: 13000, fill: "#160C2A" }, g); svg("path", { d: arche(1000, 1040), transform: "translate(500 500)", fill: "#21123C" }, g);
    const ombre = svg("g", { opacity: 0.13 }, g); ombre.innerHTML = arabe(mot, em, x, y, "#fff");
    MOT.cibles.forEach((c, i) => { const id = `lm${Math.round(Math.random() * 1e7)}${i}`, cp = svg("clipPath", { id }, g); svg("rect", { x: x + c.x[0] * em - (i === 3 ? 60 : 0.8), y: y - em * 1.1, width: (c.x[1] - c.x[0]) * em + (i === 3 ? 60 : i === 0 ? 60 : 1.6), height: em * 1.7 }, cp); const t = svg("g", { class: "sort", "clip-path": `url(#${id})` }, g); t.innerHTML = arabe(mot, em, x, y, "#fff"); const n = c.n === "ya" ? null : c.n; t.style.opacity = String(n ? this.jour(n) : 0); if (n) (this.lettres[n] ??= []).push(t); });
    (["tha", "ba", "ta"] as Nom[]).forEach((n, j) => { const cx = 790 - j * 290; svg("path", { d: arche(118, 130), transform: `translate(${cx} 618)`, fill: "#34205A" }, g); const l = svg("g", {}, g); if (this.montreLettres) l.innerHTML = arabeRond(AR[n], 96, cx, n === "ba" ? 624 : 642, "#fff");
      for (let i = 0; i < 5; i++) { const r = svg("rect", { class: "fenetre", x: cx - 92, y: 902 - i * 42, width: 184, height: 28, rx: 14, fill: E[n][i] === 2 ? "#BA98FB" : "rgba(220,202,253,.14)" }, g); this.cases.set(this.cle(i, n), r); } });
    const t = svg("text", { class: "latin etage", x: 500, y: 982, "text-anchor": "middle", "font-size": 42, fill: "#DCCAFD" }, g); this.noms.push(t);
  }
  private jour(n: Nom) { return this.E[n].slice(0, 5).filter((v) => v === 2).length / 5; }

  // ───────── Adulte : le tableau ─────────
  private tableau() {
    const g = this.g, E = this.E, X = [880, 745, 610]; svg("rect", { x: -6000, y: -6000, width: 13000, height: 13000, fill: "#EFE7FB" }, g); svg("rect", { x: 24, y: 46, width: 952, height: 916, rx: 46, fill: "#fff" }, g);
    NOMS.forEach((n, j) => { const l = svg("g", {}, g); if (this.montreLettres) l.innerHTML = arabeRond(AR[n], 112, X[j], n === "ba" ? 160 : 178, "#1C1D21"); });
    SAVOIRS.adulte.forEach((s, i) => { const y = 292 + i * 116; svg("path", { d: `M72 ${y + 58} H 928`, stroke: "#E6DDF4", "stroke-width": 3 }, i < 5 ? g : svg("g", { opacity: 0 }, g)); const t = svg("text", { class: "latin etage", x: 76, y: y + 14, "font-size": 41, fill: "#1C1D21", opacity: NOMS.some((n) => E[n][i]) ? 1 : 0.55 }, g); t.textContent = s; this.noms.push(t);
      NOMS.forEach((n, j) => { const c = svg("path", { class: "fenetre", d: arche(72, 84), transform: `translate(${X[j]} ${y})`, fill: E[n][i] === 2 ? "#6538E4" : "#fff", stroke: E[n][i] === 2 ? "#6538E4" : "#C9BDDD", "stroke-width": 5 }, g); this.cases.set(this.cle(i, n), c); const v = svg("path", { class: "coche-c", d: `M${X[j] - 17} ${y + 6} l 12 13 l 23 -27`, fill: "none", stroke: "#fff", "stroke-width": 9, "stroke-linecap": "round", "stroke-linejoin": "round", opacity: E[n][i] === 2 ? 1 : 0 }, g); this.coches.set(this.cle(i, n), v); }); });
  }

  // ───────── Ce qui change sous les yeux de l'élève ─────────
  /** Montre de quel savoir on parle. */
  nommer(s: number) { const L = this.noms, seul = L.length === 1; if (seul) L[0].textContent = SAVOIRS[this.m.ton][s]; else L.forEach((t, i) => { if (i === s) t.setAttribute("opacity", "1"); t.classList.toggle("ici", i === s); }); }
  allumer(s: number, n: Nom) {
    this.E[n][s] = 2;
    const c = this.cases.get(this.cle(s, n)); if (c) { const f = this.m.ton === "enfant" ? FEU : this.m.ton === "adolescent" ? "#BA98FB" : "#6538E4"; c.setAttribute("fill", f); if (this.m.ton === "adulte") { c.setAttribute("stroke", f); this.coches.get(this.cle(s, n))?.setAttribute("opacity", "1"); } c.classList.remove("eclot", "dort"); void c.getBoundingClientRect(); c.classList.add("eclot"); }
    if (!this.plein) this.lettres[n]?.forEach((t) => (t.style.opacity = String(this.jour(n))));
  }
  /** Montre ce qu'une réussite fera, puis l'efface : pour expliquer, au début. */
  essai() { const n: Nom = "ba"; this.allumer(0, n); this.lettres[n]?.forEach((t) => (t.style.opacity = "0.6")); setTimeout(() => this.eteindre(0, n), 1600); }
  /** Éteint une case qu'on va rallumer devant lui. */
  eteindre(s: number, n: Nom) { this.E[n][s] = 0; const c = this.cases.get(this.cle(s, n)); if (c) { c.setAttribute("fill", this.m.ton === "enfant" ? NUIT : this.m.ton === "adolescent" ? "rgba(220,202,253,.14)" : "#fff"); if (this.m.ton === "adulte") { c.setAttribute("stroke", "#C9BDDD"); this.coches.get(this.cle(s, n))?.setAttribute("opacity", "0"); } } this.lettres[n]?.forEach((t) => (t.style.opacity = String(this.jour(n)))); }
  /** Le mot tout entier, avant l'ombre ; puis l'ombre, d'où ses lettres sortiront une par une. */
  montrerTout() { this.g.querySelectorAll<SVGElement>(".sort").forEach((t) => (t.style.opacity = "1")); }
  assombrir() { this.g.querySelectorAll<SVGElement>(".sort").forEach((t) => (t.style.opacity = "0")); NOMS.forEach((n) => this.lettres[n]?.forEach((t) => (t.style.opacity = String(this.jour(n))))); }
  /** Celle-là dort encore : elle respire, pour qu'on sache où revenir. */
  dormir(s: number, n: Nom) { this.cases.get(this.cle(s, n))?.classList.add("dort"); }
  /** Les bateaux prennent un peu d'avance. */
  approcher() { const p = this.port(avance(this.E)); this.bateaux.forEach((b, i) => b.vers({ x: p - i * 168 })); }
  /** Tout en haut, la grande lampe ; le mot, lui, sort entièrement de l'ombre. */
  lampe() { this.cases.get("lampe")?.setAttribute("fill", CLAIR); if (this.lampe_) { this.lampe_.setAttribute("opacity", "0.34"); this.lampe_.classList.add("tourne"); } this.plein = true; this.montrerTout(); }
  private plein = false;
  /** Ils rentrent tous. */
  rentrer() { this.bateaux.forEach((b, i) => { b.x.w = 1.9; b.vers({ x: 470 - i * 168 }); }); }
  async cacher() { this.g.classList.remove("la"); await new Promise((r) => setTimeout(r, 240)); this.oter(); }
  oter() { this.bateaux.forEach((b) => b.oter()); this.g.remove(); }
}
