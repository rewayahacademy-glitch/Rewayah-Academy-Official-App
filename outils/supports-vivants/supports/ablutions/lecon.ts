/**
 * Les ablutions, à faire du doigt. Le déroulé est celui du cheikh Ibn Baz (Majmû' Fatâwâ, t. 11, p. 22). Enfant : une aventure avec Bilal, qu'on
 * lave pour de vrai ; adolescent : Bilal dit ne jamais rien oublier, et l'on cherche ses erreurs ; adulte : geste après geste.
 */
import { chaque, el, Pt, svg } from "../../moteur/base";
import { NomParole } from "../../moteur/paroles";
import { Corps, Monde } from "../../moteur/scene";
import { arche, But, Support } from "../../moteur/support";
import { bruit, eau, souffle } from "../../moteur/voix";
import * as D from "./dessins";
import { compteur, Eau, EAU, Filet, goutte, METAL, Miroir } from "./eau";

export const MOMENTS = ["L'intention", "Les mains", "La bouche et le nez", "Le visage", "Les bras", "La tête et les oreilles", "Les pieds", "La parole de la fin", "Dans l'ordre"];
export const MANCHE = "#EEEAF4", BORD = "#C9C0D8";
/** Les six gestes, dans l'ordre. */
export const GESTES = ["Les mains", "La bouche et le nez", "Le visage", "Les bras", "La tête et les oreilles", "Les pieds"];

/** Le mur, l'arche et le lavabo : le même lieu pour toutes les étapes. */
export const decorEau = (m: Monde) => {
  // Rien ne dépasse sous la scène : c'est la place de la consigne.
  const coupe = "sc" + Math.round(Math.random() * 1e6); svg("rect", { x: -3000, y: -3000, width: 7000, height: 4000 }, svg("clipPath", { id: coupe }, m.defs)); [m.arriere, m.corps].forEach((g) => g.setAttribute("clip-path", `url(#${coupe})`));
  const d = m.decor, c = m.ton === "enfant" ? ["#7A48DA", "#8F60EA"] : m.ton === "adolescent" ? ["#25153F", "#33205A"] : ["#F1EAFB", "#E6DAF8"], a = (x: number, l: number, h: number, k: string) => svg("path", { d: `M${x - l / 2} 1000 V ${1000 - h + l / 2} A ${l / 2} ${l / 2} 0 0 1 ${x + l / 2} ${1000 - h + l / 2} V 1000 Z`, fill: k }, d);
  a(500, 1180, 1120, c[0]); a(-900, 900, 900, c[0]); a(1900, 900, 900, c[0]); for (const y of [250, 470, 690]) svg("path", { class: "joint", d: `M-60 ${y} H 1060`, stroke: c[1], "stroke-width": 5 }, d); svg("rect", { x: -6000, y: 1000, width: 13000, height: 6000, fill: m.theme.sol }, d);
};
const G = (m: Monde, s: string, plan = m.corps) => { const g = svg("g", { class: "apparait" }, plan); g.innerHTML = s; return g; };
/** Le lavabo et son robinet ; `x` : là où tombe l'eau. */
export const lavabo = (m: Monde, x: number, y1: number) => { const M = METAL[m.ton]; G(m, D.lavabo(M, EAU[m.ton]), m.arriere); const f = new Filet(m, x, 116, y1, m.arriere); const r = G(m, `<g transform="translate(${x - 500} 0)">${D.robinet(M)}</g>`, m.arriere), p = G(m, `<g transform="translate(${x + 128} 70)"><g class="poignee">${D.poignee(M)}</g></g>`, m.arriere); return { filet: f, r, poignee: p, x }; };
/** Le petit dessin d'un geste, pour les cartes à remettre dans l'ordre. */
export const vignette = (i: number, l: number): string => {
  const S = [D.mains(MANCHE, BORD).svg, "", "", D.bras(false, MANCHE, BORD).svg, D.tete(MANCHE, "#8652E6").svg, D.pied(false, MANCHE, BORD).svg][i], k = l / 1000;
  if (S) return `<g transform="translate(${-l / 2} ${-l / 2 - l * 0.02}) scale(${k})">${S}</g>`;
  // La bouche et le nez, puis le visage : un même visage simple, l'eau à l'endroit du geste.
  const eauI = "#8FD3FF", v = `<path d="M-150 -150 C -150 -250, 150 -250, 150 -150 V 40 C 150 170, 80 230, 0 230 C -80 230, -150 170, -150 40 Z" fill="${D.PEAU}" stroke="#54301F" stroke-width="16"/><path d="M-150 20 C -110 70, -60 78, 0 78 C 60 78, 110 70, 150 20 V 50 C 150 170, 80 230, 0 230 C -80 230, -150 170, -150 50 Z" fill="${D.CHEVEUX}"/><path d="M-46 112 Q 0 140 46 112" stroke="#C98A80" stroke-width="16" fill="none" stroke-linecap="round"/><path d="M-94 -48 q 28 -22 56 0 M38 -48 q 28 -22 56 0" stroke="#2E2834" stroke-width="13" fill="none" stroke-linecap="round"/><path d="M4 -40 C -8 0, -22 24, 2 34" stroke="${D.OMBRE}" stroke-width="12" fill="none" stroke-linecap="round"/><path d="M-160 -150 C -160 -300, 160 -300, 160 -150 Z" fill="#F7F5FA" stroke="#DCD6E4" stroke-width="10"/>`;
  return `<g transform="scale(${(l / 560).toFixed(3)}) translate(0 20)">${v}${i === 1 ? `<path d="M0 96 l -26 60 a 28 28 0 1 0 52 0 Z M-52 -4 a 20 20 0 1 0 1 0 Z" fill="${eauI}" stroke="#fff" stroke-width="7"/>` : `<path d="M-128 -120 q 30 60 0 120 M-60 -130 q 30 60 0 120 M66 -130 q -30 60 0 120 M130 -120 q -30 60 0 120" stroke="${eauI}" stroke-width="20" fill="none" stroke-linecap="round"/>`}</g>`;
};

export class Ablutions extends Support {
  readonly moments = MOMENTS;
  /** Une parole au début, deux à la fin (la seconde « dès le début », directeur, 23/12/2026). Elles s'apprennent dans la leçon, et toutes seules (« Les paroles »). */
  readonly paroles: NomParole[] = ["bismillah", "attestation", "tawwabin"]; protected titreParoles = "Les paroles des ablutions";
  readonly buts: But[] = [{ nom: "Le bon nombre de fois", etape: 5 }, { nom: "Aucun endroit sec", etape: 6 }, { nom: "Les paroles", etape: 7 }, { nom: "Le bon ordre", etape: 8 }];
  private oublis: Record<string, number> = {}; private nombreFaux = 0; private ordreFaux = 0;
  protected aRenforcer() { return [...(this.oublis.coude > 1 ? ["le coude"] : []), ...(this.oublis.talon > 1 ? ["le talon"] : []), ...(this.nombreFaux > 1 ? ["le nombre de fois"] : []), ...(this.ordreFaux > 2 ? ["l'ordre"] : [])]; }
  protected motDuBut(n: number, tout: boolean): [string, number] | null { if (this.enfant) return tout ? null : ["we90", [0, 1, 3][n % 3]]; return this.vous ? (tout ? null : ["wd37", [2, 1][n % 2]]) : tout ? null : ["wa37", [0, 1][n % 2]]; }
  protected preparer(i: number) { this.traits(".joint", true); const b = this.T.a.b; b.lunettes = !(i >= 3 && i <= 6); b.calotte = i !== 5; b.joues = undefined; }
  protected premiere() { this.fin(); this.traits(".joint", true); }
  protected fin() { this.traits(".joint", false); const m = this.monde; [0, 2, 3, 5].forEach((g, k) => { const c = new Corps(m, `<path d="${arche(200, 290)}" fill="${m.theme.carte}"/><g transform="translate(0 24)">${vignette(g, 170)}</g>`, { x: [860, 620, 380, 140][k], y: 700, k: 0.8, o: 0 }); setTimeout(() => c.vers({ y: 320, k: 1, o: 1 }), 80 + k * 90); }); }
  protected async scene(i: number) { return [this.intention, this.mains_, this.bouche, this.visage, this.bras, this.tete, this.pieds, this.parole_, this.ordre][i].call(this); }
  /** Une parole d'encouragement, au ton de chacun. */
  private bien(force = false) { this.bravo(["we90", 2], ["wa37", 2], ["wd36", 2], force); }

  // ═════════ 0. L'intention, puis « au nom d'Allah » ═════════
  private async intention() {
    const m = this.monde; if (!this.demande && !this.refait) await this.annoncerButs(async () => { await this.dit("we01", "wa01", "wd01"); await this.dit("we02", "wa02", "wd02", { surMot: { missions: () => this.aparte("x01", null), verset: () => this.aparte(null, null, "x21") } }); await this.dit("we03", null, null); await this.dit("we04", null, null); });
    const M = new Miroir(m, this.e, 1.22, 424); M.visage("tendre"); await this.pause(0.25); this.lance("we05", "wa03", "wd03"); this.consigne("Où est l'intention ? Touche-la sur Bilal.", "Où se trouve l'intention ? Touchez-la.");
    const L = [{ n: "bouche", p: M.point(0, 96), r: 62 }, { n: "coeur", p: M.point(62, 356), r: 74 }], R = L.map((l) => new Corps(m, `<circle r="${l.r}" fill="${l.n === "coeur" ? "#8652E6" : "#fff"}" opacity=".16"/><circle r="${l.r}" class="cible" fill="none" stroke="${l.n === "coeur" ? "#8652E6" : "#fff"}" stroke-width="7" stroke-dasharray="6 16" stroke-linecap="round"/>`, { ...l.p, k: 0.4, o: 0 }, m.devant)); R.forEach((c, k) => setTimeout(() => c.vers({ k: 1, o: 1 }), 500 + k * 160)); this.guide(() => ["toucher", [L[0].p, L[1].p]], 4.5);
    await this.e.attend(new Promise<void>((ok) => { const lache = m.prise(this.e, { bas: (q) => { const k = L.findIndex((l) => Math.hypot(q.x - l.p.x, q.y - l.p.y) < l.r + 26); if (k < 0) return; bruit("appui-1"); if (k === 1) { lache(); ok(); } else { R[0].refuse(); this.reagit("we93", "wa04", "wd04"); if (!this.enfant) { lache(); ok(); } } return true; } }); }));
    this.guide(null); this.consigne(null); R[0].retirer(); R[1].oter(); const c = L[1].p, coeur = new Corps(m, `<path d="M0 34 C -52 -4, -40 -50, -12 -44 C -2 -42, 0 -32, 0 -28 C 0 -32, 2 -42, 12 -44 C 40 -50, 52 -4, 0 34 Z" fill="${m.theme.accent}"/>`, { ...c, k: 0.3 }, m.devant); coeur.vers({ k: 1.35 }); m.rond(c, m.theme.accent, 40, 190); M.visage("touche"); bruit("pose-2"); await this.dit("we06", "wa04", "wd04"); await this.pause(0.15);
    M.g.classList.add("disparait"); coeur.retirer(); await this.dit("we08", "wa05", "wd05"); await this.parole("bismillah");
  }

  // ═════════ Laver : trois fois, et l'endroit qu'on oublie ═════════
  /** Trois passages. Le premier va partout ; les deux autres rincent. */
  private async troisFois(z: ConstructorParameters<typeof Eau>[2], hote: SVGGElement, o: { piege?: string; oubli?: () => void; premier?: () => void; frotte?: (p: Pt) => void; rapide?: boolean; fixe?: boolean; dites?: (n: number) => void; /** Où se comptent les gouttes : là où ni le robinet ni la manche ne passent. */ gouttes?: number } = {}) {
    const m = this.monde, X = o.gouttes ?? 890, E = new Eau(m, this.e, z, hote, !!o.fixe), C = compteur(m, 3, X); let seul = true;
    this.guide(() => ["frotter", E.chemin()], 0.7); seul = await E.passer({ piege: o.piege, oubli: () => { this.guide(null); o.oubli?.(); }, frotte: o.frotte, r: o.rapide ? 96 : 66, seuil: o.rapide ? 0.72 : 0.88 }); if (o.piege && !seul) this.oublis[o.piege] = (this.oublis[o.piege] ?? 0) + 1;
    this.guide(null); C.met(1); bruit("pose-1", 1.2); m.eclat({ x: X, y: 84 }, 5, EAU[m.ton], 0.6); o.premier?.(); (o.dites ?? ((n) => this.compte(n)))(1);
    // Ce qu'il vient de laver reste mouillé sous ses yeux, le temps de le voir ; puis l'eau s'égoutte, et l'on sait qu'il faut recommencer.
    for (let n = 2; n <= 3; n++) { await this.e.pause(0.85); this.consigne(n === 2 ? "Une deuxième fois !" : "Et la troisième !", n === 2 ? "Une deuxième fois." : "Et la troisième."); E.effacer(); this.guide(() => ["frotter", E.chemin()], 2.6); await E.passer({ r: 128, seuil: 0.62, frotte: o.frotte }); this.guide(null); C.met(n); bruit("pose-1", 1.2); m.eclat({ x: X - (n - 1) * 74, y: 84 }, 5, EAU[m.ton], 0.6); (o.dites ?? ((k) => this.compte(k)))(n); }
    this.consigne(null); m.eclat({ x: 500, y: 520 }, 14, EAU[m.ton]); await this.e.pause(0.9); C.oter(); return seul;
  }
  /** « Une, deux, et trois ! » : l'un ou l'autre, jamais les deux. */
  private voixCompte = 0;
  private compte(n: number) { if (n === 1) this.voixCompte++; const id = this.voixCompte % 2 ? "we13" : "we14"; if (this.enfant) this.reagit(id, null, null, { seg: n - 1, tard: 1.5 }); else if (n === 3) this.reagit(null, "wa36", "wd37", { seg: 3 }); }

  // ═════════ 1. Les mains ═════════
  private async mains_() {
    const m = this.monde, L = lavabo(m, 500, 905), d = D.mains(MANCHE, BORD), g = G(m, d.svg); L.filet.ouvrir(22); eau(0.6); this.consigne("Frotte les deux mains avec ton doigt.", "Frottez les deux mains du doigt."); this.lance("we10", "wa10", "wd10"); let froid = false;
    if (this.enfant || this.vous) await this.troisFois(d, g, { frotte: () => { if (froid || !this.enfant) return; froid = true; this.remarque("we11"); }, premier: () => {} });
    else await this.compteSeul(d, g);
    if (this.enfant) {
      // Le robinet coule trop fort : c'est l'élève qui le ferme un peu.
      await this.dit("we15", null, null, { surMot: { robinet: () => { L.filet.ouvrir(30); } } }); this.consigne("Ferme un peu le robinet : touche-le."); this.guide(() => ["toucher", [{ x: 628, y: 78 }]], 0.8); (L.poignee.querySelector(".poignee") as SVGElement).classList.add("appelle");
      await this.e.attend(new Promise<void>((ok) => { const lache = m.prise(this.e, { bas: (q) => { if (Math.hypot(q.x - 610, q.y - 90) > 190) return; lache(); ok(); return true; } }); })); this.guide(null); this.consigne(null); (L.poignee.querySelector(".poignee") as SVGElement).classList.add("ferme"); bruit("pose-2", 1.4); L.filet.ouvrir(6); await this.dit("we16", null, null); if (!this.court) { await this.dit("we17", null, null); await this.dit("we18", null, null); }
    }
    L.filet.ouvrir(0); await this.e.pause(0.2);
  }
  /** Adolescent : c'est lui qui compte, et qui s'arrête à trois. */
  passes = 0;
  private async compteSeul(z: ConstructorParameters<typeof Eau>[2], hote: SVGGElement) {
    const m = this.monde; for (;;) {
      const E = new Eau(m, this.e, z, hote); let n = 0, fini = false, trop = false; this.passes = 0; const B = this.boutons([{ v: "stop", t: "Terminé" }], "droite"), stop = B.p.then(() => { fini = true; }); stop.catch(() => {}); this.guide(() => ["frotter", E.chemin()], 1); this.consigne("Compte dans ta tête, et arrête-toi à trois.");
      while (!fini && !trop) { const r = await Promise.race([E.passer({ r: n ? 128 : 66, seuil: n ? 0.62 : 0.86, leve: true }).then(() => "passe"), stop.then(() => "stop")]); if (r === "stop") break; n++; this.passes = n; bruit("pose-1", 1.1); m.eclat({ x: 500, y: 420 }, 7, EAU[m.ton], 0.7); if (n > 3) trop = true; else { await this.e.pause(0.7); E.effacer(); } }
      this.guide(null); B.oter(); if (n === 3) { this.reagit(null, "wa36", null, { seg: 1 }); this.consigne(null); await this.e.pause(0.7); return; }
      this.nombreFaux++; E.effacer(); if (n > 3) await this.reagit(null, "wa11", null); else { this.reagit(null, "wa37", null, { seg: 2 }); await this.e.pause(0.6); }
    }
  }

  // ═════════ 2. La bouche et le nez ═════════
  private async bouche() {
    const m = this.monde, M = new Miroir(m, this.e, 1.9, 520), c = EAU[m.ton], B = M.point(0, 98), N = M.point(0, 40), C = compteur(m); M.visage("sourire"); this.lance("we20", "wa12", "wd11");
    const creux = new Corps(m, `<path d="M0 -78 C 44 -20, 58 8, 58 32 A 58 58 0 1 1 -58 32 C -58 8, -44 -20, 0 -78 Z" fill="${c}" stroke="#fff" stroke-width="8"/><path d="M-26 34 A 28 28 0 0 0 -4 60" stroke="#fff" stroke-width="9" fill="none" stroke-linecap="round"/>`, { x: 500, y: 1100, k: 0.9 }, m.devant); creux.vers({ y: 905 }); creux.berce = 0.5;
    const porter = (cible: Pt) => this.e.attend(new Promise<void>((ok) => { let t = false; const fin = () => { lache(); creux.vers({ ...cible, k: 0.25, o: 0 }, 18, 1); ok(); }, lache = m.prise(this.e, { bas: (q) => { if (Math.hypot(q.x - cible.x, q.y - cible.y) < 120) { fin(); return true; } if (Math.hypot(q.x - creux.p.x, q.y - creux.p.y) > 150) return; t = true; creux.berce = 0; creux.x.w = creux.y.w = 34; bruit("appui-1"); return true; }, bouge: (q) => { if (!t) return; creux.vers({ x: q.x, y: q.y }); if (Math.hypot(q.x - cible.x, q.y - cible.y) < 104) { t = false; fin(); } }, haut: () => { if (t) { t = false; creux.vers({ x: 500, y: 905 }); } } }); }));
    const revenir = () => { creux.pose({ x: 500, y: 1100, k: 0.9, o: 1 }); creux.vers({ y: 905, k: 0.9, o: 1 }, 14, 0.8); creux.berce = 0.5; };
    const jet = (p: Pt, n = 12, l = 260) => { for (let i = 0; i < n; i++) setTimeout(() => this.e.vivante && goutte(m, { x: p.x + (Math.random() - 0.5) * 40, y: p.y }, c, (Math.random() - 0.5) * l, 60 + Math.random() * 160, 7 + Math.random() * 8), i * 22); eau(0.8); };
    // La bouche : on apporte l'eau, on la fait tourner, on la recrache.
    this.consigne("Apporte l'eau à sa bouche.", "Portez l'eau à la bouche."); this.guide(() => ["glisser", [{ x: 500, y: 890 }, B]], 0.7); await porter(B); this.guide(null); M.joues.k.c = 1; M.visage("complice"); eau(0.6); this.T.a.b.joues = { cote: 0, k: 1 };
    if (this.enfant) {
      this.consigne("Fais tourner l'eau : va d'une joue à l'autre."); this.guide(() => ["frotter", [M.point(-70, 66), M.point(70, 66), M.point(-70, 66), M.point(70, 66)]], 0.8); let d = 0, av: Pt | null = null;
      await this.e.attend(new Promise<void>((ok) => { const lache = m.prise(this.e, { bas: (q) => { av = q; return true; }, bouge: (q) => { if (av) d += Math.hypot(q.x - av.x, q.y - av.y); av = q; const k = Math.max(-1, Math.min(1, (q.x - 500) / 150)); M.joues.cote = k; if (this.T.a.b.joues) this.T.a.b.joues.cote = k; M.penche.c = k * 5; if (Math.random() < 0.16) eau(0.22); if (d > 1050) { lache(); ok(); } } }); })); this.guide(null); this.consigne(null);
    } else await this.e.pause(0.45);
    const recrache = () => { M.joues.k.c = 0; this.T.a.b.joues = undefined; M.penche.c = 0; M.ouvre.c = 0.5; jet({ x: B.x, y: B.y + 20 }); setTimeout(() => { M.ouvre.c = 0; }, 320); };
    recrache(); C.met(1); if (this.enfant) this.reagit("we21", null, null); else if (!this.vous) this.reagit(null, "wa13", null);
    const deuxFois = async (p: Pt, action: () => void, quoi: [string, string]) => { for (let n = 2; n <= 3; n++) { this.consigne(quoi[0], quoi[1]); this.guide(() => ["toucher", [p]], 1.6); await this.e.attend(new Promise<void>((ok) => { const lache = m.prise(this.e, { bas: (q) => { if (Math.hypot(q.x - p.x, q.y - p.y) > 210) return; lache(); ok(); return true; } }); })); this.guide(null); bruit("appui-1"); action(); C.met(n); m.eclat({ x: 890 - (n - 1) * 74, y: 84 }, 5, c, 0.6); if (this.enfant) this.reagit("we14", null, null, { seg: n - 1 }); await this.e.pause(0.62); } };
    await this.e.pause(0.3); await deuxFois(B, () => { M.joues.k.c = 1; eau(0.4); setTimeout(() => this.e.vivante && recrache(), 330); }, ["Encore : touche sa bouche.", "Encore : touchez la bouche."]); await this.e.pause(0.35); C.met(0);
    // Le nez : on aspire, on souffle. Et Bilal manque d'éternuer.
    revenir(); this.lance("we22", null, null); this.consigne(this.enfant ? "Maintenant, l'eau au nez." : "L'eau au nez : la main droite pour aspirer, la gauche pour rejeter.", "L'eau au nez : la main droite pour aspirer, la gauche pour rejeter."); this.guide(() => ["glisser", [{ x: 500, y: 890 }, N]], 1.4); await porter(N); this.guide(null); M.tangage.c = -0.5; M.visage("surpris", { yeux: 0.7 }); souffle(0.12, 0.35, 700, 1700); await this.e.pause(0.42);
    const mouche = () => { M.tangage.c = 0.35; M.visage("gene", { yeux: 0.2 }); souffle(0.2, 0.3, 1500, 500); jet({ x: N.x, y: N.y + 24 }, 9, 200); M.secousse.v += 700; setTimeout(() => { M.tangage.c = 0; M.visage("sourire"); }, 420); };
    mouche(); C.met(1); this.consigne(null);
    if (this.enfant && !this.court) { await this.e.pause(0.5); await this.dit("we23", null, null, { surMot: { ah: () => { M.visage("surpris", { yeux: 0.4 }); M.tangage.c = -0.8; M.ouvre.c = 0.5; }, non: () => { M.tangage.c = 0; M.ouvre.c = 0; M.visage("gene"); } } }); await this.dit("we24", null, null); }
    await deuxFois(N, mouche, ["Encore : touche son nez.", "Encore : touchez le nez."]); creux.retirer(); this.consigne(null); await this.e.pause(0.3); C.oter();
  }

  // ═════════ 3. Le visage ═════════
  private async visage() {
    const m = this.monde, M = new Miroir(m, this.e, 1.9, 520), A = this.T.a.b; A.lunettes = true; M.visage("tendre"); const l = M.point(0, -28);
    this.lance("we30", "wa14", "wd12"); this.consigne("Retire-lui ses lunettes.", "Retirez les lunettes."); this.guide(() => ["glisser", [l, { x: 820, y: 880 }]], this.vous ? 2.4 : 1.6);
    await this.e.attend(new Promise<void>((ok) => { const lache = m.prise(this.e, { bas: (q) => { if (Math.abs(q.x - l.x) > 270 || Math.abs(q.y - l.y) > 120) return; lache(); ok(); return true; } }); })); this.guide(null); this.consigne(null);
    M.lunettes = false; A.lunettes = false; const k = 1.9, v = (c: number) => `<rect x="${c * 47 - 33}" y="-23" width="66" height="46" rx="17" fill="rgba(255,255,255,.12)" stroke="#4A4458" stroke-width="5"/>`, lun = new Corps(m, `<g transform="scale(${k})">${v(-1)}${v(1)}<path d="M-14 -6 q 14 -9 28 0" fill="none" stroke="#4A4458" stroke-width="5"/></g>`, l, m.devant); lun.vers({ x: 820, y: 900, k: 0.7, r: 14 }, 9, 0.75); bruit("pose-2"); M.visage("gene", { yeux: 0.6 });
    if (!this.court) { if (this.enfant) this.reagit("we31", null, null); else if (this.vous) void this.reagit(null, null, "wd13").then(() => this.reagit(null, null, "wd14")).catch(() => {}); else this.reagit(null, "wa15", null); } await this.pause(0.5);
    const z = M.zone(), h = svg("g", {}, m.corps); await this.T.silence(this.e, 3.2); this.consigne("Lave tout le visage : du front au menton, d'une oreille à l'autre.", "Lavez tout le visage : du front au menton, d'une oreille à l'autre."); this.lance("we32", null, null); M.visage("sourire", { yeux: 0.12, rieurs: 0.8 }); let q = 0;
    await this.troisFois(z, h, { fixe: true, piege: "cote", oubli: () => { M.visage("gene", { yeux: 0.5 }); this.reagit("we33", "wa37", "wd36", this.enfant ? {} : { seg: 2 }); this.consigne("Il reste un endroit sec, sur le côté.", "Il reste un endroit sec, sur le côté."); }, frotte: (p) => { M.lacet.c = (p.x - 500) / 1600; M.visage("sourire", { yeux: 0.12, rieurs: 0.8 }); if (q++ === 14 && this.enfant) this.bravo(["we91", 2], null, null); } });
    M.lacet.c = 0; M.visage("amuse"); if (this.enfant && !this.court) { h.classList.add("disparait"); /* il va tourner la tête : l'eau ne reste pas en l'air */ M.visage("gene", { yeux: 0.55 }); await this.dit("we34", null, null, { surMot: { ou: () => { M.lacet.c = 0.5; }, sans: () => { M.lacet.c = -0.5; } } }); M.lacet.c = 0; await this.dit("we35", null, null); }
  }

  // ═════════ 4. Les bras, coude compris ═════════
  private async bras() {
    const m = this.monde;
    for (const gauche of [false, true]) {
      const L = lavabo(m, gauche ? 606 : 394, 120), d = D.bras(gauche, MANCHE, BORD), g = G(m, d.svg); L.filet.ouvrir(18); eau(0.5);
      this.consigne(gauche ? "Le bras gauche, maintenant." : "Lave le bras droit, de la main au coude.", gauche ? "Le bras gauche, maintenant." : "Lavez le bras droit, de la main au coude.");
      if (!gauche) this.lance("we40", "wa20", "wd15"); else this.lance("we43", null, null);
      await this.troisFois(d, g, { piege: "coude", rapide: gauche, gouttes: gauche ? 258 : 890, oubli: () => { this.consigne("Il manque un endroit. Lequel ?", "Il manque un endroit. Lequel ?"); if (this.enfant) void this.reagit("we41", null, null).then(() => (gauche ? undefined : this.reagit("we42", null, null))).catch(() => {}); else this.reagit(null, "wa21", "wd36", this.vous ? { seg: 2 } : {}); }, premier: () => { if (!gauche && !this.enfant && !this.vous && this.oublis.coude) this.reagit(null, "wa22", null); } });
      if (!gauche && this.enfant && !this.court) await this.dit("we44", null, null); L.filet.ouvrir(0); if (gauche) break; g.classList.add("disparait"); await this.e.pause(0.26); m.vider();
    }
  }

  // ═════════ 5. La tête, une seule fois, puis les oreilles ═════════
  private async tete() {
    const m = this.monde, d = D.tete(MANCHE, "#8652E6"), g = G(m, d.svg), c = EAU[m.ton], P = D.CHEMIN_TETE, C = compteur(m, 1); let sP = "M" + P.map((p) => p.join(" ")).join(" L "); const peau = svg("mask", { id: "crane", maskUnits: "userSpaceOnUse", x: 0, y: 0, width: 1000, height: 1000 }, m.defs); peau.innerHTML = `<g fill="#fff">${d.peau}</g>`; this.e.apres(() => peau.remove());
    const tr = svg("g", { mask: "url(#crane)" }, g), t = svg("path", { d: sP, fill: "none", stroke: c, "stroke-width": 190, "stroke-linecap": "round", "stroke-linejoin": "round", opacity: 0.5 }, tr), lum = svg("path", { d: sP, fill: "none", stroke: "#fff", "stroke-width": 20, "stroke-linecap": "round", opacity: 0.45 }, tr), long = t.getTotalLength(), N = 120, pts = Array.from({ length: N + 1 }, (_, i) => t.getPointAtLength((long * i) / N)); [t, lum].forEach((x) => (x.style.strokeDasharray = `${long} ${long * 2}`)); const reste = (k: number) => [t, lum].forEach((x) => (x.style.strokeDashoffset = String(long * (1 - k) + (k <= 0 ? 200 : 0)))); reste(0);
    const main = new Corps(m, `<g transform="rotate(-90) scale(.62)">${D.plein(D.formesMain(1) + `<rect x="-55" y="-14" width="110" height="80" rx="26"/>`, D.PEAU)}</g>`, { x: P[0][0] - 60, y: P[0][1] - 30, o: 0 }, m.devant); main.vers({ o: 1 }); const pose = (i: number) => { const p = pts[i], q = pts[Math.min(N, i + 2)], a = (Math.atan2(q.y - p.y, q.x - p.x) * 180) / Math.PI; main.vers({ x: p.x + Math.sin((a * Math.PI) / 180) * 26, y: p.y - Math.cos((a * Math.PI) / 180) * 26, r: a + 90 }, 26, 0.9); }; pose(0);
    // Adolescent : Bilal recommence une deuxième fois, il faut l'arrêter.
    if (!this.enfant && !this.vous && !this.court) {
      let s = 0; const { arret, fini } = (() => { let ok!: () => void; const fini = new Promise<void>((r) => (ok = r)); const f = chaque((_, dt) => { s = Math.min(4.4, s + dt * 1.25); const k = s % 2 < 1 ? s % 2 : 2 - (s % 2); reste(k); pose(Math.round(k * N)); if (s >= 4.4) { f(); ok(); } }); this.e.apres(f); return { arret: () => { f(); ok(); }, fini }; })(); this.consigne("Bilal passe l'eau sur sa tête. Arrête-le au bon moment !"); this.lance(null, "wa23", null); const lache = m.prise(this.e, { bas: () => { if (s < 1.6) { this.reagit(null, "wa37", null, { seg: 2 }); return true; } arret(); return true; } }); await this.e.attend(fini); lache(); bruit("pose-1", 1.4); await this.reagit(null, "wa24", null); const b = this.boutons([{ v: "1", t: "1 fois" }, { v: "2", t: "2 fois", fort: false }, { v: "3", t: "3 fois", fort: false }]), r = await b.p; b.oter(); if (r !== "1") this.nombreFaux++; C.met(1); reste(1); this.consigne(null); await this.reagit(null, "wa25", null);
    } else {
      const jusque = () => this.aparte("x03", null); this.lance("we50", null, "wd16", { surMot: { nuque: jusque, cheveux: jusque } }); this.consigne("Pars du front, va jusqu'au bas des cheveux.", "Du front jusqu'au bas des cheveux."); this.guide(() => ["glisser", P.map(([x, y]) => ({ x, y }))], 1.2); let s = 0, sens = 1;
      await this.e.attend(new Promise<void>((ok) => { let tient = false; const lache = m.prise(this.e, { bas: (q) => { tient = Math.hypot(q.x - pts[s].x, q.y - pts[s].y) < 190; return true; }, bouge: (q) => { if (!tient) return; let best = -1, dm = 170; for (let i = 0; i <= 16; i++) { const j = s + sens * i; if (j < 0 || j > N) break; const dd = Math.hypot(pts[j].x - q.x, pts[j].y - q.y); if (dd < dm) { dm = dd; best = j; } } if (best < 0 || best === s) return; s = best; pose(s); if (sens > 0) reste(s / N); if (s % 12 === 0) { eau(0.3); goutte(m, pts[s], c); } if (sens > 0 && s >= N - 3) { sens = -1; reste(1); bruit("pose-2"); this.consigne("Et on revient au front.", "Et retour au front."); this.guide(() => ["glisser", [...P].reverse().map(([x, y]) => ({ x, y }))], 1.4); } else if (sens < 0 && s <= 3) { lache(); ok(); } } }); }));
      this.guide(null); this.consigne(null); C.met(1); bruit("pose-1", 1.3); m.eclat({ x: 590, y: 90 }, 9, c); let encore = false; const lache = m.prise(this.e, { bas: () => { if (!encore) { encore = true; this.nombreFaux++; } return true; } }); if (this.enfant && !this.court) { await this.dit("we51", null, null); await this.dit("we52", null, null); } else await this.e.pause(0.5); lache();
    }
    main.retirer(); await this.but(0, this.nombreFaux < 3);
    // Les oreilles : dedans, puis derrière.
    this.lance("we53", null, null); this.consigne("L'oreille : dedans, puis derrière.", "L'oreille : dedans, puis derrière."); this.guide(() => ["toucher", [d.oreille, d.derriere]], 1.4); const faits = new Set<number>(), R = [d.oreille, d.derriere].map((o) => { const x = svg("circle", { cx: o.x, cy: o.y, r: o.r * 0.62, class: "cible", fill: "none", stroke: "#fff", "stroke-width": 7, "stroke-dasharray": "5 15", "stroke-linecap": "round" }, m.devant); return x; });
    await this.e.attend(new Promise<void>((ok) => { const f = (q: Pt) => { [d.oreille, d.derriere].forEach((o, k) => { if (faits.has(k) || Math.hypot(q.x - o.x, q.y - o.y) > o.r * 0.8) return; faits.add(k); R[k].remove(); bruit("pose-2"); eau(0.4); m.eclat(o, 6, c, 0.6); }); if (faits.size === 2) { lache(); ok(); } }, lache = m.prise(this.e, { bas: (q) => { f(q); return true; }, bouge: f }); })); this.guide(null); this.consigne(null); this.bien(); await this.e.pause(0.4);
  }

  // ═════════ 6. Les pieds, talon compris ═════════
  private async pieds() {
    const m = this.monde; let bon = 0;
    for (const gauche of [false, true]) {
      const x = gauche ? 594 : 406, L = lavabo(m, x, 690), d = D.pied(gauche, MANCHE, BORD), g = G(m, d.svg); L.filet.ouvrir(18); eau(0.5); this.consigne(gauche ? "Le pied gauche, cheville comprise." : "Lave le pied droit, cheville comprise.", gauche ? "Le pied gauche, cheville comprise." : "Lavez le pied droit, cheville comprise."); if (!gauche) this.lance("we60", "wa26", "wd17"); let rit = false;
      const seul = await this.troisFois(d, g, { piege: "talon", rapide: gauche, gouttes: gauche ? 952 : 258, frotte: (p) => { if (this.enfant && !rit && !gauche && p.y > 780 && p.x < 620) { rit = true; this.T.a.b.sursaute(0.8); this.remarque("we61", null, null, {}, 1.6); } }, oubli: () => { this.consigne("Il reste un endroit sec. Trouve-le !", "Il reste un endroit sec. Le voyez-vous ?"); this.reagit(gauche ? "we92" : "we62", "wa37", gauche ? "wd36" : "wd18", gauche || !this.vous ? { seg: 2 } : {}); }, premier: () => { if (!gauche && this.oublis.talon) this.reagit("we63", "wa27", "wd19"); } }); if (seul) bon++;
      L.filet.ouvrir(0); if (gauche) break; g.classList.add("disparait"); await this.e.pause(0.26); m.vider();
    }
    await this.but(1, bon > 0); if (!this.enfant && !this.vous && !this.court) await this.dit(null, "wa28", null); if (this.vous) await this.dit(null, null, "wd30");
  }

  // ═════════ 7. L'attestation : la parole de la fin, morceau par morceau, autant de fois qu'il veut ═════════
  private async parole_() { await this.dit("we70", "wa30", "wd31"); await this.parole("attestation"); await this.parole("tawwabin"); await this.but(2, this.parolesDites(this.paroles)); }

  // ═════════ 8. Tout dans l'ordre ═════════
  private async ordre() {
    const m = this.monde;
    this.lance("we71", "wa31", "wd32"); this.consigne("Touche les gestes dans l'ordre.", "Touchez les gestes dans l'ordre."); const l = 262, h = 300, X = [820, 500, 180], ordre = [3, 5, 0, 4, 2, 1], cartes = ordre.map((g, j) => { const c = new Corps(m, `<path d="${arche(l, h)}" fill="${m.theme.carte}" ${m.ton === "adulte" ? `stroke="${m.theme.filet}" stroke-width="5"` : ""}/><g transform="translate(0 26)">${vignette(g, 200)}</g>`, { x: X[j % 3], y: 1150, k: 0.8 }); setTimeout(() => c.vers({ y: 480 + Math.floor(j / 3) * 330, k: 1 }), j * 70); return { c, g }; });
    const places = GESTES.map((_, j) => new Corps(m, `<path d="${arche(118, 150)}" fill="${m.theme.filet}"/><text class="latin" text-anchor="middle" y="26" font-size="64" fill="${m.theme.encre}" opacity=".6">${j + 1}</text>`, { x: 880 - j * 152, y: -120 })); places.forEach((p, j) => setTimeout(() => p.vers({ y: 150 }), j * 50)); let n = 0, faux = 0; this.guide(() => ["toucher", [cartes.find((x) => x.g === n)!.c.p]], 7);
    await this.e.attend(new Promise<void>((ok) => { const lache = m.prise(this.e, { bas: (q) => { const x = cartes.find((k) => k.g >= n && Math.abs(q.x - k.c.p.x) < l / 2 + 6 && Math.abs(q.y - k.c.p.y) < h / 2 + 6); if (!x) return; bruit("appui-1"); if (x.g !== n) { faux++; this.ordreFaux++; x.c.refuse(); this.reagit(x.g === 5 && n < 4 ? "we72" : "we73", "wa32", "wd33"); if (faux > 1) cartes.find((k) => k.g === n)?.c.bondit(1); return true; } const p = places[n]; x.c.vers({ x: p.x.c, y: p.y.c, k: 0.44 }, 15, 0.75); m.corps.appendChild(x.c.g); bruit("pose-1", 1.2); setTimeout(() => m.eclat({ x: p.x.c, y: 100 }, 5, undefined, 0.6), 200); n++; if (n < 6 && n % 2 === 0) this.bien(); if (n >= 6) { lache(); ok(); } return true; } }); }));
    this.guide(null); this.consigne(null); await this.e.pause(0.3); await this.dit("we74", null, null);
    // La comptine : les gestes s'allument au rythme des mots.
    if (this.enfant) { const saute = (g: number) => () => { const x = cartes.find((k) => k.g === g)!.c; x.bondit(1.6); m.rond(x.p, m.theme.accent, 40, 130, 0.5); }; cartes.forEach((k) => k.c.vers({ x: X[k.g % 3], y: 430 + Math.floor(k.g / 3) * 320, k: 0.94 }, 10, 0.75)); places.forEach((p) => p.vers({ y: -140, o: 0 })); await this.e.pause(0.5); await this.dit("we80", null, null, { surMot: { mains: saute(0), bouche: saute(1), nez: saute(1) } }); await this.dit("we81", null, null, { surMot: { visage: saute(2), bras: saute(3) } }); await this.dit("we82", null, null, { surMot: { tete: saute(4), oreilles: saute(4) } }); await this.dit("we83", null, null, { surMot: { pieds: saute(5) } }); await this.e.pause(0.4); }
    cartes.forEach((k) => k.c.vers({ o: 0 })); places.forEach((p) => p.vers({ o: 0 })); await this.e.pause(0.2); await this.but(3, this.ordreFaux <= 3); await this.dit("we76", "wa33", "wd34"); await this.dit(null, "wa34", null); await this.dit(null, "wa35", "wd35");
  }
}
export { el };
