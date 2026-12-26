/**
 * La main qui montre (directeur, 22/12/2026 : « utiliser un guide comme une main qui montre au début »). Elle fait le geste à la place de
 * l'élève, une ou deux fois, puis s'efface dès qu'il touche l'écran. Blanche au trait sombre : elle n'est la main de personne.
 */
import { calme, chaque, Etape, Pt, Ressort, Saut, svg } from "./base";
import type { Monde } from "./scene";

export type Geste = "toucher" | "glisser" | "frotter" | "tenir";
/** Le bout de l'index est à l'origine. */
const MORCEAUX = `<rect x="-19" y="0" width="38" height="118" rx="19"/><rect x="13" y="62" width="37" height="66" rx="18"/><rect x="44" y="68" width="36" height="62" rx="18"/><rect x="74" y="78" width="32" height="54" rx="16"/><path d="M-19 84 L 106 100 C 112 150, 100 190, 86 214 L 4 214 C -8 190, -34 172, -52 142 C -62 124, -44 108, -30 120 L -19 132 Z"/>`;
const DESSIN = `<g transform="rotate(-20) scale(1.06)"><g fill="#110E20" stroke="#110E20" stroke-width="13" stroke-linejoin="round">${MORCEAUX}</g><g fill="#fff">${MORCEAUX}</g><g stroke="#110E20" stroke-width="5" stroke-linecap="round" opacity=".5"><path d="M17 92 V 122 M48 96 V 126 M77 102 V 128"/></g><rect x="-6" y="206" width="102" height="34" rx="13" fill="#8652E6" stroke="#110E20" stroke-width="6"/></g>`;

export class Main {
  private g: SVGGElement; private rond: SVGCircleElement; private doigt: SVGGElement; private o = new Ressort(0, 15, 1); private k = new Ressort(1, 24, 0.75); private x = 500; private y = 500; private e = new Etape(); private arret: () => void; montre = false;
  constructor(m: Monde) {
    this.g = svg("g", { class: "main-guide", opacity: 0 }, m.guide); this.rond = svg("circle", { r: 40, fill: "none", stroke: m.theme.accent, "stroke-width": 9, opacity: 0 }, this.g); this.doigt = svg("g", {}, this.g); this.doigt.innerHTML = DESSIN; let appui = 0;
    this.arret = chaque((_, dt) => {
      if (!this.montre && this.o.x === 0) return; this.o.pas(dt); this.k.pas(dt); appui = this.k.c < 1 ? Math.min(1, appui + dt * 3.4) : Math.max(0, appui - dt * 5);
      this.g.setAttribute("opacity", this.o.x.toFixed(2)); this.g.setAttribute("transform", `translate(${this.x.toFixed(1)} ${this.y.toFixed(1)})`); this.doigt.setAttribute("transform", `scale(${this.k.x.toFixed(3)})`); this.rond.setAttribute("r", (22 + 34 * appui).toFixed(1)); this.rond.setAttribute("opacity", (appui * 0.9).toFixed(2));
    });
  }
  private va(e: Etape, p: Pt, s: number): Promise<void> {
    const x0 = this.x, y0 = this.y; let t = 0; if (calme) { this.x = p.x; this.y = p.y; return e.pause(s); }
    return e.attend(new Promise<void>((ok) => { const f = chaque((_, dt) => { t = Math.min(1, t + dt / s); const k = t * t * (3 - 2 * t); this.x = x0 + (p.x - x0) * k; this.y = y0 + (p.y - y0) * k; if (t >= 1) { f(); ok(); } }); e.apres(f); }));
  }
  /** Fait le geste devant l'élève. */
  async montrer(geste: Geste, P: Pt[], fois = 2) {
    this.e.finir(); const e = (this.e = new Etape()); if (!P.length) return; this.montre = true;
    try {
      for (let n = 0; n < fois; n++) {
        this.x = P[0].x + 58; this.y = P[0].y + 88; this.o.c = 1; await this.va(e, P[0], 0.4); this.k.c = 0.84;
        if (geste === "toucher") { await e.pause(0.22); this.k.c = 1; for (const p of P.slice(1)) { await e.pause(0.12); await this.va(e, p, 0.42); this.k.c = 0.84; await e.pause(0.22); this.k.c = 1; } await e.pause(0.34); }
        else if (geste === "tenir") { await e.pause(1.7); this.k.c = 1; await e.pause(0.2); }
        else { await e.pause(0.12); for (let i = 1; i < P.length; i++) await this.va(e, P[i], Math.max(0.1, Math.hypot(P[i].x - P[i - 1].x, P[i].y - P[i - 1].y) / (geste === "frotter" ? 1150 : 760))); this.k.c = 1; await e.pause(0.3); }
        this.o.c = 0; await e.pause(0.34);
      }
    } catch (x) { if (!(x instanceof Saut)) throw x; }
    this.montre = false; this.o.c = 0; this.k.c = 1;
  }
  cacher() { if (!this.montre && this.o.c === 0) return; this.e.finir(); this.montre = false; this.o.c = 0; this.k.c = 1; }
  fermer() { this.e.finir(); this.arret(); this.g.remove(); }
}
