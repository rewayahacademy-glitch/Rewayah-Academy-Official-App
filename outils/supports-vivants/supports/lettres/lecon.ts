/**
 * Leçon 2 des lettres : ب ت ث, une forme, trois lettres. Le même contenu, les mêmes neuf moments, la même règle pour tous.
 *
 * Le scénario (directeur, 22/12/2026 : « il faut un vrai scénario ») : une seule histoire du début à la fin, et un objet qui se remplit sous
 * les yeux de l'élève (carnet.ts). L'enfant rallume un phare pour que les bateaux retrouvent le port ; l'adolescent sort de l'ombre un mot du
 * Coran ; l'adulte remplit son tableau. Six savoirs, lettre par lettre : ses points, sa place dans la bouche, la reconnaître, la lire au
 * début d'un mot, l'écrire, la retrouver dans le Coran. Pour chacun : on voit, on essaie avec de l'aide, puis on réussit SANS AIDE, et
 * c'est cette fois-là qui allume. Ce qui dort encore revient avant la fin ; ce qui résiste repart vers l'enseignant.
 */
import { calme, chaque, el, hasard, maintenant, promesse, Pt, svg } from "../../moteur/base";
import { Carte, cartes, chercher, Cible, MOT, MotCoran, pageFatiha, suivre, tableau, TRAIT, toucher } from "../../moteur/gestes";
import type { Geste } from "../../moteur/main";
import { arabe, arabeRond, Corps, EM, Lettre, LETTRES, Nom, Point, Zone } from "../../moteur/scene";
import { lecteur, SONS } from "../../moteur/sons";
import { arche, But, Support } from "../../moteur/support";
import { bruit, eau, son, sonPret, souffle, veiller } from "../../moteur/voix";
import { Bouche } from "./bouche";
import { AR, Carnet, Etat, etatVide, NOMS } from "./carnet";
import { Image, IMAGES } from "./images";

export const MOMENTS = ["On se souvient", "Les points", "La bouche", "On corrige", "On trie", "Les mots", "On écrit", "Dans le Coran", "C'est su"];
/** Un téléphone couché (moteur/ouverte.ts) : peu de hauteur, beaucoup de largeur. */
const couche = () => innerHeight < 520 && innerWidth > innerHeight * 1.3;
type Compte = Record<Nom, number>; const zero = (): Compte => ({ ba: 0, ta: 0, tha: 0 });
/** Une suite de lettres à reconnaître : combien de justes du premier coup, et les fautes de chacune. */
type Manche = { justes: number; total: number; faux: Compte };
/** Ce qui résiste, dit à l'enseignant. */
const RESTE = ["ses points", "sa place dans la bouche", "la reconnaître", "la lire au début d'un mot", "l'écrire", "la retrouver dans le Coran"];

export class Lettres extends Support {
  readonly moments = MOMENTS;
  /** Un objectif par savoir, au même rang que dans le carnet (EVALUATIONS.md, étape 1 : d'où elle sort, sans aide ; neuf justes sur dix ; l'écrire ; la retrouver). */
  readonly buts: But[] = [{ nom: "Remettre leurs points", etape: 1 }, { nom: "Savoir d'où elles sortent", etape: 2 }, { nom: "Les reconnaître, 9 sur 10", etape: 4 }, { nom: "Les lire au début d'un mot", etape: 5 }, { nom: "Les écrire", etape: 6 }, { nom: "Les retrouver dans le Coran", etape: 7 }];
  /** Le geste juste quand rien ne le montre à l'élève (lu par l'élève-robot seulement). */
  attendu: (() => [Geste, Pt[]]) | "libre" | null = null;
  /** Ce que l'élève sait, lettre par lettre : jamais une note. Ce qui est acquis ne se perd plus. */
  etat: Etat = etatVide(); private corpsSu = true;
  private noter(s: number, n: Nom, ok: boolean) { const E = this.etat[n]; if (ok) E[s] = 2; else if (E[s] !== 2) E[s] = 1; }
  protected recommence() { this.etat = etatVide(); this.corpsSu = true; }
  protected aRenforcer() { return NOMS.filter((n) => this.etat[n].includes(1)).map((n) => AR[n]); }
  protected precise() { return Object.fromEntries(NOMS.filter((n) => this.etat[n].includes(1)).map((n) => [AR[n], RESTE.filter((_, s) => this.etat[n][s] === 1).join(", ")])); }
  protected preparer(i: number) { this.monde.soir(i === 4); this.monde.taillePoint = 1.7; this.attendu = null; this.muette = false; }
  /** La première image de l'application : les trois lettres, au milieu. */
  protected premiere() { const bas = couche(); NOMS.forEach((n, i) => { const l = new Lettre(this.monde, this.monde.theme.encre, { x: [820, 500, 180][i], y: 760, k: bas ? 0.9 : 1, o: 0 }, n); l.berce = this.enfant ? 1 : 0; setTimeout(() => l.vers({ y: bas ? 430 : 500, o: 1 }), 80 + i * 110); }); }
  protected fin() { NOMS.map((n, i) => { const l = new Lettre(this.monde, this.monde.theme.encre, { x: [820, 500, 180][i], y: 760, k: 0.9, o: 0 }, n); setTimeout(() => l.vers({ y: 330, o: 1 }), 80 + i * 110); }); }
  protected async scene(i: number) { this.ecouteurs(); return [this.souvenir, this.points, this.bouche, this.corriger, this.trier, this.mots, this.ecrire, this.coran, this.su][i].call(this); }

  // ═════════ Le carnet : ce qui se remplit ═════════
  /** Le montrer. `sauf` : le savoir qu'on vient de travailler, dessiné éteint pour qu'il s'allume devant l'élève. */
  private carnet(sauf: number[] = []) { this.guide(null); this.consigne(null); this.reste?.oter(); this.reste = null; const E = Object.fromEntries(NOMS.map((n) => [n, this.etat[n].map((v, s) => (sauf.includes(s) ? 0 : v))])) as Etat, c = new Carnet(this.monde, E, this.D.mot); this.e.apres(() => c.oter()); return c; }
  private reste: Carnet | null = null;
  /** Une étape est finie : ce que l'élève a réussi sans aide s'allume, lettre par lettre ; ce qui dort encore respire, et reviendra. */
  private async etage(s: number) {
    const sues = NOMS.filter((n) => this.etat[n][s] === 2), restent = NOMS.filter((n) => this.etat[n][s] === 1); if (sues.length === 3) this.valider(s); const c = this.carnet([s]), dit = [["e210", "a210", "d210"], ["e211", "a211", "d211"], ["e212", "a212", "d212"], ["e213", "a213", "d213"], ["e214", "a214", "d214"]][s];
    await this.recit(async () => {
      await this.pause(0.45); c.nommer(s); if (s === 5) c.lampe(); for (const n of sues) { c.allumer(s, n); bruit("bulle-2", 1.4); await this.pause(0.26); } restent.forEach((n) => c.dormir(s, n)); c.approcher();
      if (sues.length === 3 && dit) await this.dit(dit[0], dit[1], dit[2]); if (restent.length) await this.dit("e222", restent.length > 1 ? "a228" : "a222", restent.length > 1 ? "d228" : "d222"); await this.pause(0.5);
    }, false); /* Il reste sous ses yeux jusqu'à ce qu'il continue. */ this.reste = c;
  }
  /** Au tout début : l'histoire, l'objet vide, et la règle du jeu. */
  private async ouverture() {
    const c = this.carnet(); if (this.ton === "adolescent") c.montrerTout();
    await this.recit(async () => {
      await this.pause(0.55);
      if (this.enfant) { await this.dit("e200", null, null); await this.dit("e201", null, null); await this.dit("e202", null, null, { surMot: { sallume: () => c.essai() } }); await this.dit("e203", null, null); await this.dit("e204", null, null); await this.dit("e205", null, null); }
      else if (!this.vous) { await this.dit(null, "a200", null); await this.dit(null, "a201", null); await this.dit(null, "a202", null, { surMot: { jumelles: () => c.assombrir() } }); await this.dit(null, "a204", null, { surMot: { seclaire: () => c.essai() } }); await this.dit(null, "a203", null); await this.dit(null, "a205", null); }
      else { await this.dit(null, null, "d200"); await this.dit(null, null, "d201", { surMot: { points: () => c.nommer(0), prononciation: () => c.nommer(1), reconnaitre: () => c.nommer(2), lire: () => c.nommer(3), lecrire: () => c.nommer(4) } }); await this.dit(null, null, "d202", { surMot: { remplit: () => { c.nommer(0); c.essai(); } } }); await this.dit(null, null, "d203", { surMot: { coran: () => c.nommer(5) } }); await this.dit(null, null, "d205"); await this.dit(null, null, "d206"); }
      await this.pause(0.25);
    }); await c.cacher();
  }

  // ═════════ Ce qui résiste revient, une fois ═════════
  /** Avant la fin, chaque fenêtre qui dort revient en une seule question. Réussie sans aide, elle s'allume ; sinon, l'enseignant la reprendra. */
  private async reprise() {
    const Q: { s: number; L: Nom[] }[] = []; for (let s = 0; s < 5; s++) { const L = NOMS.filter((n) => this.etat[n][s] === 1); if (s === 4 && L.length === 3 && !this.corpsSu) Q.push({ s, L }); else L.forEach((n) => Q.push({ s, L: [n] })); } if (!Q.length) return;
    { const c = this.carnet(); Q.forEach((q) => q.L.forEach((n) => c.dormir(q.s, n))); await this.recit(async () => { await this.pause(0.4); await this.dit("e223", "a223", "d223"); await this.pause(0.3); }, false); await c.cacher(); }
    const choisies = Q.slice(0, this.enfant ? 3 : 4), sues: { s: number; n: Nom }[] = [];
    for (const q of choisies) { const ok = await this.question(q.s, q.L); q.L.forEach((n) => { this.noter(q.s, n, ok); if (ok) sues.push({ s: q.s, n }); }); if (ok) this.bravo(["e62", 3], null, ["d36", 4]); await this.e.pause(0.3); }
    const restent = NOMS.reduce((a, n) => a + this.etat[n].slice(0, 5).filter((v) => v === 1).length, 0); for (let s = 0; s < 5; s++) if (NOMS.every((n) => this.etat[n][s] === 2)) this.valider(s);
    // On revoit le carnet, et ce qui vient de se réveiller s'allume.
    const c = this.carnet(); sues.forEach((x) => c.eteindre(x.s, x.n)); await this.recit(async () => { await this.pause(0.45); for (const x of sues) { c.nommer(x.s); c.allumer(x.s, x.n); bruit("bulle-2", 1.4); await this.pause(0.3); } c.approcher(); if (sues.length) await this.dit("e224", "a224", sues.length > 1 ? "d227" : "d224"); if (restent) { NOMS.forEach((n) => this.etat[n].forEach((v, s) => v === 1 && s < 5 && c.dormir(s, n))); await this.dit(restent > 1 ? "e228" : "e225", restent > 1 ? "a226" : "a225", restent > 1 ? "d226" : "d225"); } await this.pause(0.4); }, false); await c.cacher();
  }
  protected async avantLaFin() { if (this.i < 7) await this.reprise(); }
  /** Une seule question, sans aide. Rend vrai si c'est juste du premier coup. */
  private async question(s: number, L: Nom[]): Promise<boolean> {
    const m = this.monde, n = L[0]; if (s === 1) { const b = new Bouche(m, this.e); b.surLettre = (x) => void this.sonne(x, true); await this.e.pause(0.4); const ok = await this.placerLangue(b, n, null); b.sortir(); await this.e.pause(0.25); return ok; }
    if (s === 2) { const X = [820, 500, 180], S = [...NOMS].sort(() => Math.random() - 0.5), q = this.plaque(n), G = cartes(m, S.map((x) => ({ ar: AR[x], bonne: x === n, dy: x === "ba" ? 0.02 : 0.14 })), X.map((x) => [x, 620] as [number, number]), 270, 420, 240); let faux = 0; this.consigne("Touche la lettre qui fait ce son.", "Touchez la lettre qui fait ce son."); void this.sonne(n); this.attendu = () => ["toucher", [G.find((g) => g.c.bonne)!.p]]; const g = await toucher(m, this.e, G, 270, 420, (x) => { if (x.c.bonne) return true; faux++; x.refuse(); bruit("appui-2"); this.reagit("e25", null, "d37"); return false; }); this.attendu = null; this.consigne(null); g.bondit(1.2); m.eclat({ x: g.x.x, y: 480 }, 10); bruit("pose-1", 1.4); await this.sonne(n); [q, ...G].forEach((x) => x.vers({ y: x.y.c + 500, o: 0 }, 9, 1)); await this.e.pause(0.3); return !faux; }
    if (s === 3) { const Q = this.quai(); await this.e.pause(0.5); this.consigne("Mets l'image sur la lettre qui commence son mot.", "Associez ce mot à sa première lettre."); const f = await Q.poser(this.pioche(IMAGES.filter((c) => c.n === n)), 1.2); this.consigne(null); await this.e.pause(0.5); Q.partir(); await this.e.pause(0.4); return !f; }
    if (s === 4 && L.length === 3) { const ok = await this.libre(2); if (ok) this.corpsSu = true; return ok; }
    // Les points d'une lettre : la forme nue au milieu, son nom en haut, et trois points à prendre.
    const q = this.plaque(n), l = new Lettre(m, m.theme.encre, { x: 500, y: 1200, k: 1.9 }); l.berce = this.enfant ? 0.8 : 0; l.vers({ y: 520 }, 8, 0.85); const P = this.reserve(3); void this.sonne(n); this.consigne("Mets les points de cette lettre.", "Placez les points de cette lettre."); const f = await this.composer(l, P, n); this.consigne(null); m.eclat({ x: 500, y: 400 }, 12); await this.sonne(n); [q, l].forEach((x) => x.vers({ y: -400, o: 0 }, 9, 1)); P.forEach((p) => p.retirer()); await this.e.pause(0.3); return !f;
  }
  /** Une lettre qui part va au-delà du bord de l'écran : couché, et sur un ordinateur, elle restait à côté de Bilal. */
  private auLarge(x: number) { return Math.max(x + 1300, this.monde.bords[1] + 300); }
  /** Le nom de la lettre qu'on demande, écrit en grand en haut. */
  private plaque(n: Nom) { const m = this.monde, g = new Corps(m, `<path d="${arche(190, 226)}" fill="${m.theme.accent}"/><text class="latin" text-anchor="middle" font-size="112" y="52" fill="${m.theme.surAccent}">${LETTRES[n].son}</text>`, { x: 500, y: -160, k: 0.7 }, m.devant); g.vers({ y: 140, k: 1 }); bruit("bulle-2"); return g; }
  /** Des points tout neufs, en bas de la scène. */
  private reserve(n: number) { const m = this.monde; return Array.from({ length: n }, (_, i) => { const p = new Point(m, m.theme.point, { x: 500 + (i - (n - 1) / 2) * 125, y: 1150, k: m.taillePoint }); p.maison = { x: 500 + (i - (n - 1) / 2) * 125, y: 915 }; p.rentrer(); return p; }); }
  /** Faire d'une forme nue la lettre demandée. Rend le nombre de fautes ; l'aide de la main compte pour une faute. */
  private async composer(l: Lettre, P: Point[], n: Nom): Promise<number> {
    const m = this.monde, c = LETTRES[n]; let fautes = 0, min: ReturnType<typeof setTimeout> | null = null; this.e.apres(() => min && clearTimeout(min)); this.guide(() => this.gestePoint(l, n, P), 9, () => fautes++);
    await m.poser(this.e, [l], P, () => {
      this.agit(); if (min) clearTimeout(min); if (l.lue === n) return "fini"; const bons = l.points[c.zone].length, juste = bons === l.nb;
      min = setTimeout(() => { if (!this.e.vivante || l.lue === n) return; fautes++; l.refuse(); if (!juste && l.nb === c.n) this.reagit(c.zone === "dessous" ? "e21" : "e20", "a12", "d12"); else if (juste) this.reagit(l.nb > c.n ? "e22" : "e23", "a13", "d13"); else this.reagit("e25", "a142", "d37"); }, juste && l.nb < c.n ? 5200 : 1300); return "garde";
    }, () => { this.agit(); if (min) clearTimeout(min); }); if (min) clearTimeout(min); this.guide(null); l.bondit(); return fautes;
  }

  /** Le vrai son de la lettre, dès qu'elle est faite ou touchée. Il part au doigt ; s'il ne vient pas, on le dit une fois par étape, et la leçon continue. */
  private sonne(n: Nom, force = false) { const id = SONS[AR[n]], s = lecteur.jouer(id); if (!s && (force || !this.muette)) { this.muette = true; this.avouer(undefined, id); } const p = s ? this.e.pause(Math.min(1.1, s + 0.05)) : Promise.resolve(); p.catch(() => {}); return p; }
  private muette = false;
  /** Toucher une lettre entière la fait parler, à toutes les étapes. */
  private ecouteurs() { this.monde.prise(this.e, { bas: (q) => { const l = [...this.monde.tous].reverse().find((c): c is Lettre => c instanceof Lettre && !!c.nom && c.o.x > 0.6 && Math.abs(q.x - c.p.x) < 0.5 * EM * c.k.x && Math.abs(q.y - c.p.y) < 0.6 * EM * c.k.x); if (!l) return; if (lecteur.jouer(SONS[AR[l.nom!]])) l.bondit(0.4); } }); }
  /** Si l'élève ne fait rien, un petit signe sur la scène (la main, elle, montre le geste). */
  private veille(f: () => void, s = 7) { let vieux = maintenant(); const bouge = this.e.ecoute(this.monde.svg, "pointerdown", () => { vieux = maintenant(); }); const i = setInterval(() => { if (maintenant() - vieux > s && !this.T.parle) { vieux = maintenant(); f(); } }, 500); const fin = () => { clearInterval(i); bouge(); }; this.e.apres(fin); return fin; }

  // ═════════ 1. On se souvient ═════════
  private async souvenir() {
    const m = this.monde, L: Carte[] = [{ ar: "ا", dy: 0.32 }, { ar: "ب", bonne: true, dy: 0.1 }, { ar: "ء", dy: 0.13 }], ordre = this.enfant ? [0, 2, 1] : [1, 0, 2], x = [820, 500, 180]; if (!this.demande && !this.refait && !this.vous) await this.ouverture();
    const G = cartes(m, ordre.map((i) => L[i]), x.map((v) => [v, 500] as [number, number]), 270, 420, 260); if (this.enfant) G.forEach((g) => (g.berce = 0.5)); this.lance("e02", "a01", "d01"); let faux = 0;
    this.consigne("Touche la lettre qui fait b.", "Touchez la lettre qui se lit b."); this.guide(() => ["toucher", [faux ? G.find((g) => g.c.bonne)!.p : { x: 500, y: 620 }]], this.vous ? 5 : 3.2);
    const g = await toucher(m, this.e, G, 270, 420, (c) => { this.agit(); if (c.c.bonne) return true; faux++; c.refuse(); bruit("appui-2"); this.reagit("e24", "a14", "d14"); if (faux > 1) setTimeout(() => G.find((q) => q.c.bonne)?.bondit(1), 700); return false; });
    this.guide(null); this.consigne(null); G.forEach((q) => { if (q !== g) q.vers({ y: 760, o: 0, k: 0.7 }); }); g.vers({ x: 500, y: 470, k: 1.25 }); m.rond({ x: 500, y: 470 }, m.theme.accent, 120, 330); m.eclat({ x: 500, y: 330 }, 10); bruit("pose-1", 1.5); await this.sonne("ba"); await this.dit("e03", "a02", "d02"); g.vers({ y: -500 }, 9, 1); await this.e.pause(0.2);
    if (this.vous && !this.demande && !this.refait) await this.ouverture();
  }

  // ═════════ 2. Les points ═════════
  private place(i: number) { return { x: [820, 500, 180][i], y: this.enfant ? 522 : 480, k: 1 }; }
  private trio(balance = 1) { const m = this.monde; return NOMS.map((n, i) => { const l = new Lettre(m, m.theme.encre, { x: this.enfant ? -500 - i * 330 : this.place(i).x, y: this.enfant ? 522 : 620, k: 1, o: this.enfant ? 1 : 0 }, n); l.berce = this.enfant ? balance : 0; return l; }); }
  /** Les points quittent leurs lettres et tombent au bas de la scène. */
  private envoler(ls: Lettre[], vent: boolean): Point[] {
    const m = this.monde, P = ls.flatMap((l) => l.detacher(m.theme.point)); P.forEach((p, i) => { const l = p.chez!.l; l.quitter(p); p.maison = { x: 500 + (i - (P.length - 1) / 2) * 118, y: 915 }; p.libre = true; p.ancre = null; p.x.w = p.y.w = 7; p.x.z = p.y.z = 0.42; p.vers({ ...p.maison, k: m.taillePoint }); if (vent && !calme) p.pousse(hasard(-2600, 2600), hasard(-3200, -1900), hasard(-1500, 1500)); setTimeout(() => { if (p.libre) { p.r.pose(p.r.x % 360); p.r.c = 0; if (this.enfant) { m.eclat(p.p, 4, undefined, 0.6); eau(0.5); } else bruit(["tic-1", "tic-2", "tic-3"][i % 3]); } }, 620 + i * 80); }); return P;
  }
  /** La preuve par l'image : les trois corps glissent l'un sur l'autre et n'en font qu'un. */
  private async superposer(ls: Lettre[]) { ls.forEach((l) => { l.berce = 0; l.vers({ x: 500, y: 470, r: 0 }, 9, 0.9); }); await this.pause(0.62); bruit("pose-2", 1.4); this.monde.rond({ x: 500, y: 450 }, this.monde.theme.accent, 90, 250); await this.pause(0.55); ls.forEach((l, i) => { l.berce = this.enfant ? 1 : 0; l.vers(this.place(i), 11, 0.7); }); }

  private async points() {
    const m = this.monde, L = this.trio(this.court ? 0 : 1); if (this.enfant) return this.pointsEnfant(L);
    L.forEach((l, i) => setTimeout(() => l.vers({ ...this.place(i), o: 1 }), i * 110)); const noms = this.sons();
    let P: Point[] = [];
    if (this.court) { noms.forEach((n) => n.vers({ o: 1 })); await this.e.pause(0.9); if (this.ton === "adolescent") { P = this.envoler(L, true); await this.dit(null, "a07", null); } else { await this.dit(null, null, "d05", { surMot: { enleve: () => { P = this.envoler(L, false); } } }); if (!P.length) P = this.envoler(L, false); } }
    else if (this.ton === "adolescent") {
      noms.forEach((n) => n.vers({ o: 1 })); await this.recit(async () => {
        this.lance(null, "a03", null); await this.pause(1.2); const c = this.compte(5); c.catch(() => {}); await this.pause(1.6); this.lance(null, "a04", null); await c; await this.dit(null, "a05", null, { surMot: { enleve: () => { souffle(0.16, 0.5); P = this.envoler(L, true); } } });
        if (!P.length) P = this.envoler(L, true); const glisse = this.superposer(L); glisse.catch(() => {}); await this.dit(null, "a06", null); await this.dit(null, "a07", null); await this.e.attend(glisse);
      });
    } else {
      this.lance(null, null, "d03"); this.consigne("", "Touchez ce qui ne change pas."); this.guide(() => ["toucher", [L[1].p]], 5); const { p, ok } = promesse(); const lache = m.prise(this.e, { bas: (q) => { this.agit(); const l = L.find((x) => Math.abs(q.x - x.p.x) < 170 && Math.abs(q.y - x.p.y) < 190); if (!l) return; bruit("appui-1"); const y = (q.y - l.p.y) / EM, point = l.nom === "ba" ? y > 0.17 : y < -0.1; if (point) { this.reagit(null, null, "d11"); l.bondit(0.3); } else { lache(); ok(); } return true; } });
      const fin = this.veille(() => L.forEach((l, i) => setTimeout(() => l.bondit(0.35), i * 130)), 8); await this.e.attend(p); fin(); this.guide(null); this.consigne(null); const glisse = this.superposerPleines(L); glisse.catch(() => {}); await this.dit(null, null, "d04"); await this.e.attend(glisse); await this.dit(null, null, "d05", { surMot: { enleve: () => { P = this.envoler(L, false); } } }); if (!P.length) P = this.envoler(L, false); noms.forEach((n) => n.vers({ o: 1 }));
    }
    const F = await this.memoire(L, P); NOMS.forEach((n) => this.noter(0, n, !F[n])); noms.forEach((n) => n.vers({ o: 0 })); L.forEach((l, i) => l.vers({ y: -400 }, 8 + i, 1)); await this.e.pause(0.3); await this.etage(0);
  }
  private async superposerPleines(L: Lettre[]) { L.forEach((l) => l.vers({ x: 500, y: 470 }, 9, 0.9)); await this.e.pause(0.75); bruit("pose-2", 1.4); this.monde.rond({ x: 500, y: 460 }, this.monde.theme.accent, 90, 260); await this.e.pause(0.7); L.forEach((l, i) => l.vers(this.place(i), 11, 0.7)); }
  /** Le son de chaque lettre, écrit sous elle. */
  private sons() { const m = this.monde; return NOMS.map((n, i) => new Corps(m, `<text class="latin" text-anchor="middle" font-size="104" fill="${m.theme.accent}">${LETTRES[n].son}</text>`, { x: this.place(i).x, y: this.enfant ? 800 : 770, o: 0 })); }
  /** Un cercle de secondes, sans chiffre qui stresse. */
  private async compte(s: number) { const m = this.monde, c = new Corps(m, `<circle r="46" fill="none" stroke="${m.theme.filet}" stroke-width="14"/><circle class="sable" r="46" fill="none" stroke="${m.theme.accent}" stroke-width="14" stroke-linecap="round" pathLength="1" stroke-dasharray="1 1" transform="rotate(-90)" style="animation-duration:${s}s"/>`, { x: 500, y: 150, o: 0, k: 0.6 }); c.vers({ o: 1, k: 1 }); for (let i = 0; i < s && !this.presse; i++) { bruit("tic-4", 0.7); await this.pause(1); } c.retirer(); }

  /**
   * L'accident : Bilal éternue, les points s'envolent, et l'on voit que sans eux les trois lettres sont la même. On les remet ensemble, un bateau
   * après l'autre ; puis Bilal éternue encore, et cette fois l'élève les remet sans aide.
   */
  private async pointsEnfant(L: Lettre[]) {
    const m = this.monde; L.forEach((l, i) => setTimeout(() => { l.vers(this.place(i), this.court ? 6 : 3.4, 0.95); if (i < 2) eau(0.4); }, i * (this.court ? 160 : 330))); let P: Point[] = []; const noms = this.sons();
    const atchoum = () => { if (P.length) return; souffle(0.4, 0.9); this.T.a.b.sursaute(1.2); this.vent(); P = this.envoler(L, true); L.forEach((l, i) => { l.pousse(-700 - i * 120, -160, -160 + i * 60); }); this.T.a.k.sursaute(0.6); };
    if (this.court) { await this.e.pause(1.5); atchoum(); await this.dit("e10", null, null); }
    else {
      await this.recit(async () => {
        await this.pause(0.4); await this.dit("e04", null, null, { ecouteVers: "scene", surMot: { belles: () => this.aparte("x02") } });
        await this.dit("e05", null, null, { surMot: { atchoum }, ecouteVers: "autre" }); atchoum(); if (this.T.repliques.e06) await this.dit("e06", null, null); await this.dit("e07", null, null, { surMot: { points: () => { this.T.a.k.vers = "scene"; this.T.a.b.vers = "scene"; } } }); await this.dit("e08", null, null); const glisse = this.superposer(L); glisse.catch(() => {}); await this.dit("e09", null, null); await this.dit("e10", null, null); await this.e.attend(glisse);
      });
      // Avec de l'aide : chaque bateau vient devant, reçoit ses points, et repart au large.
      const large = (i: number) => ({ x: [800, 470, 140][i], y: 185, k: 0.5 }); L.forEach((l, i) => l.vers(large(i), 6, 0.9)); const etiq: Corps[] = [];
      for (let i = 0; i < 3; i++) {
        const l = L[i], n = NOMS[i], c = LETTRES[n]; l.vers({ x: 500, y: 548, k: 1.62 }, 7, 0.85); this.lance(["e11", "e13", "e16"][i], null, null); this.consigne(["Mets un point dessous.", "Mets deux points dessus.", "Mets trois points dessus."][i]); let k = 0;
        this.guide(() => this.gestePoint(l, n, P), i ? 2.6 : 1.1);
        await m.poser(this.e, [l], P, (_, z) => {
          this.agit(); if (z !== c.zone) { this.reagit(z === "dessous" ? "e20" : "e21", null, null); if (z === "dessous") l.pousse(0, 900, 40); return "rend"; }
          k = l.points[z].length; m.eclat(l.monde(0, z === "dessus" ? -0.2 : 0.3), 6); if (k >= c.n) return "fini"; this.reagit(i === 1 ? "e14" : "e17", null, null, { seg: k - 1 }); return "garde";
        }, () => this.agit()); this.guide(null); this.consigne(null); l.bondit(); m.eclat({ x: 500, y: 430 }, 12);
        etiq.push(this.etiquette(l, n)); bruit("bulle-1", 1.2);
        if (i === 0) { l.figer(); await this.sonne("ba"); await this.dit("e12", null, null); } if (i === 1) { await this.dit("e14", null, null, { seg: 1 }); l.figer(); await this.dit("e14", null, null, { seg: 2 }); await this.sonne("ta"); await this.dit("e15", null, null); } if (i === 2) { await this.dit("e17", null, null, { seg: 2 }); l.figer(); await this.dit("e18", null, null); await this.dit("e17", null, null, { seg: 2 }); await this.sonne("tha"); }
        l.vers(large(i), 6, 0.9);
      }
      // Sans aide : le nez de Bilal chatouille encore.
      await this.e.pause(0.3); P = []; etiq.forEach((x) => x.retirer()); L.forEach((l, i) => l.vers(this.place(i), 7, 0.85)); await this.recit(async () => { await this.pause(0.7); await this.dit("e226", null, null, { surMot: { atchoum }, ecouteVers: "autre" }); atchoum(); await this.dit("e227", null, null); }, false); atchoum();
    }
    noms.forEach((x) => x.vers({ o: 1 })); const F = await this.memoire(L, P); NOMS.forEach((n) => this.noter(0, n, !F[n])); noms.forEach((x) => x.vers({ o: 0 })); await this.e.pause(0.25); L.forEach((l) => l.vers({ x: this.auLarge(l.x.c) }, 2.6, 1)); await this.e.pause(0.75); await this.etage(0);
  }
  private vent() { if (calme) return; const m = this.monde; for (let i = 0; i < 6; i++) { const y = 200 + i * 105, g = document.createElementNS("http://www.w3.org/2000/svg", "path"); g.setAttribute("d", `M1100 ${y} q -160 -46 -320 0 t -320 0 t -320 0 t -320 0`); g.setAttribute("class", "rafale"); g.style.animationDelay = `${i * 45}ms`; m.devant.append(g); setTimeout(() => g.remove(), 1100); } }
  /** Le son de la lettre, écrit près d'elle ; il la suit. */
  private etiquette(l: Lettre, n: Nom) { const m = this.monde, c = LETTRES[n], g = new Corps(m, `<text class="latin" text-anchor="middle" font-size="104" y="36" fill="${m.theme.accent}">${c.son}</text>`, { ...l.monde(0.62, 0.02), k: 0.1, o: 1 }); g.x.w = g.y.w = 20; g.ancre = () => ({ ...l.monde(0.6, 0.0), k: l.k.x * 0.86 }); return g; }
  /** Le geste qui manque à une lettre : poser un point, ou enlever celui qui est de trop. */
  private gestePoint(l: Lettre, n: Nom, P: Point[]): ["glisser", Pt[]] | null {
    const c = LETTRES[n], autre = c.zone === "dessus" ? "dessous" : "dessus", deTrop = l.points[autre][0] ?? (l.points[c.zone].length > c.n ? l.points[c.zone][0] : null); if (deTrop) return ["glisser", [deTrop.p, { x: 500, y: 960 }]];
    const p = P.find((x) => x.libre); return p ? ["glisser", [p.p, l.monde(0, c.zone === "dessus" ? -0.24 : 0.33)]] : null;
  }
  /** Les trois lettres à refaire sans aide, dans l'ordre qu'on veut. Rend les fautes de chacune ; l'aide de la main en est une. */
  private async memoire(L: Lettre[], P: Point[]): Promise<Compte> {
    const m = this.monde, F = zero(); let faites = 0, minuterie: ReturnType<typeof setTimeout> | null = null; this.e.apres(() => minuterie && clearTimeout(minuterie)); this.consigne("Remets les points, sans aide.", "Remettez les points, sans aide."); const manque = () => L.find((x) => !x.nom);
    // Chez les plus grands, la première fois, la main montre le geste : ce n'est pas une aide, c'est le mode d'emploi.
    let vue = this.enfant; this.guide(() => { const l = manque(); return l ? this.gestePoint(l, NOMS[L.indexOf(l)], P) : null; }, this.enfant ? 11 : 2.6, () => { const l = manque(); if (l && vue) F[NOMS[L.indexOf(l)]]++; vue = true; }); const fin = this.veille(() => P.filter((p) => p.libre).forEach((p, i) => setTimeout(() => p.bondit(0.5), i * 60)), 9); let suite: Promise<void> = Promise.resolve();
    const juge = (l: Lettre): "garde" | "fini" => {
      this.agit(); if (minuterie) clearTimeout(minuterie); const n = NOMS[L.indexOf(l)], c = LETTRES[n], bons = l.points[c.zone].length, total = l.nb;
      if (l.lue === n) { faites++; l.nom = n; l.figer(); void this.sonne(n); l.bondit(); m.eclat(l.p, 9); bruit("bulle-1", 1.2); const dernier = faites === 3; if (this.enfant) this.bravo(["e62", 3], null, null, true); else { suite = this.dit(null, { ba: "a08", ta: "a09", tha: "a10" }[n], { ba: "d06", ta: "d07", tha: "d08" }[n]).then(() => (n === "tha" ? this.dit(null, "a11", "d09") : undefined)).then(() => (n === "tha" && this.vous ? this.dit(null, null, "d10") : undefined)); suite.catch(() => {}); } return dernier ? "fini" : "garde"; }
      const juste = bons === total, attente = juste && total < c.n ? 5200 : 1300;
      minuterie = setTimeout(() => { if (l.nom || !this.e.vivante) return; F[n]++; if (!juste && total === c.n) this.reagit(c.zone === "dessous" ? "e21" : "e20", "a12", "d12"); else if (juste) this.reagit(total > c.n ? "e22" : "e23", "a13", "d13"); else this.reagit("e25", null, "d37"); l.refuse(); }, attente); return "garde";
    };
    await m.poser(this.e, L, P, (l) => juge(l), () => this.agit()); fin(); this.guide(null); this.consigne(null); await this.e.attend(suite); await this.e.pause(this.enfant ? 0.9 : 0.2); return F;
  }

  // ═════════ 3. La bouche ═════════
  private async bouche() {
    const T = this.T, m = this.monde, ouvre = this.dit("e206", "a15", "d15"); ouvre.catch(() => {}); await this.e.pause(0.5); const b = new Bouche(m, this.e); b.surLettre = (n) => void this.sonne(n, true); await this.e.attend(ouvre);
    if (!this.court) {
      if (this.enfant) { await this.recit(async () => { await this.dit("e150", null, null, { surMot: { meme: () => this.aparte("x01") } }); await this.dit("e151", null, null); }, false); this.lance("e31", null, null); this.consigne("Ferme les deux lèvres : touche-les."); this.guide(() => ["toucher", [{ x: 784, y: 508 }]], 1.8); await b.levres(); this.guide(null); void this.sonne("ba"); await this.e.pause(0.45); this.lance("e32", null, null); }
      else { await this.dit(null, "a16", "d16"); this.lance(null, "a17", "d17"); }
      this.consigne("Pousse le bout de la langue derrière les dents du haut.", "Poussez le bout de la langue derrière les dents du haut."); this.guide(() => ["glisser", [b.bout, b.lieu_("ta")]], 1.6); await b.pousser("ta"); this.guide(null); m.eclat({ x: 750, y: 850 }, 6); await this.sonne("ta"); await this.e.pause(0.35);
      this.lance("e33", "a18", "d18"); this.consigne("Pousse-la encore, entre les dents.", "Poussez-la encore, entre les dents."); this.guide(() => ["glisser", [b.bout, b.lieu_("tha")]], 1.6); await b.pousser("tha"); this.guide(null); this.consigne(null); m.eclat({ x: 612, y: 850 }, 8); await this.sonne("tha"); await this.e.pause(0.5);
      // Gros plan : Bilal le fait pour de vrai. (Il parle d'abord, la langue sort ensuite.)
      const langue = async (s: number) => { T.a.b.langue.c = 1; T.a.b.visage("neutre"); souffle(0.07, s, 2700, 3600); T.a.b.vers = "toi"; await this.pause(s); };
      await this.recit(async () => {
        if (this.enfant) { await this.dit("e34", null, null); await this.dit("e35", null, null); } else await this.dit(null, "a19", null);
        b.g.classList.add("disparait"); T.mettre("gros-b"); await this.pause(0.4);
        if (this.enfant) { const l = langue(2); l.catch(() => {}); await this.dit("e36", null, null); await l; } else if (!this.vous) { await this.dit(null, "a20", null); await langue(1.7); T.a.b.langue.c = 0; await this.dit(null, "a21", null); await this.dit(null, "a22", null); } else { const l = langue(2.2); l.catch(() => {}); await this.dit(null, null, "d19"); await l; }
        T.a.b.langue.c = 0; if (this.vous) { T.mettre("bas"); await this.dit(null, null, "d20"); await this.dit(null, null, "d21"); await this.dit(null, null, "d22"); }
      }, false); T.a.b.langue.c = 0; T.mettre("bas"); b.g.classList.remove("disparait");
    }
    // Sans aide : trois lettres, dans le désordre. C'est l'objectif.
    b.montre(null); const ordre: Nom[] = this.pioche([["tha", "ba", "ta"], ["ta", "tha", "ba"], ["ba", "tha", "ta"]] as Nom[][]); let k = 0;
    for (const n of ordre) { this.noter(1, n, await this.placerLangue(b, n, k ? ["e153", "a151", "d151"] : ["e152", "a150", "d150"])); if (k++ < 2) this.reagit("e154", "a152", "d152"); }
    await this.dit("e156", "a154", "d154"); b.sortir(); await this.e.pause(0.25); await this.etage(1);
  }
  /** « D'où sort cette lettre ? » L'élève place la langue ou ferme les lèvres. Rend vrai si c'est juste du premier coup. */
  private async placerLangue(b: Bouche, n: Nom, dit: [string, string, string] | null): Promise<boolean> {
    const m = this.monde, plaque = new Corps(m, `<path d="${arche(230, 270)}" fill="${m.theme.carte}"/>${arabeRond(AR[n], 210, 0, n === "ba" ? 20 : 48, m.theme.surCarte)}`, { x: 520, y: -160, k: 0.7 }, m.devant); plaque.vers({ y: 150, k: 1 }); bruit("bulle-2"); if (dit) this.lance(...dit); this.consigne("Montre d'où sort cette lettre.", "Montrez d'où sort cette lettre.");
    const geste = (): [Geste, Pt[]] => (n === "ba" ? ["toucher", [{ x: 784, y: 508 }]] : ["glisser", [b.bout, b.lieu_(n)]]); let faux = 0; this.attendu = geste;
    for (;;) { const x = await b.essai(); if (x === n) break; faux++; plaque.refuse(); this.reagit("e155", "a153", "d153"); if (faux > 1) this.guide(geste, 0.4); }
    this.attendu = null; this.guide(null); this.consigne(null); m.eclat({ x: 520, y: 130 }, 9); bruit("pose-1", 1.4); plaque.bondit(1); await this.sonne(n); plaque.vers({ y: -200, o: 0 }, 8, 1); setTimeout(() => plaque.oter(), 600); await this.e.pause(0.45); b.montre(null); return !faux;
  }

  // ═════════ 4. On corrige ═════════
  private async corriger() { return this.enfant ? this.corrigerEnfant() : this.corrigerGrille(); }
  private async corrigerEnfant() {
    const m = this.monde, l = () => { const x = new Lettre(m, m.theme.encre, { x: m.bords[0] - 300, y: 470, k: 1.6 }); x.berce = 1; x.vers({ x: 500 }, 5, 0.9); return x; }, plaque = (t: string) => { const g = new Corps(m, `<path d="${arche(150, 190)}" fill="${m.theme.accent}"/><text class="latin" text-anchor="middle" font-size="92" y="44" fill="${m.theme.surAccent}">${t}</text>`, { x: 860, y: 40, k: 0.3, o: 0 }); g.vers({ y: 180, k: 1, o: 1 }); bruit("bulle-2"); return g; };
    const reserve = (n: number) => this.reserve(n); if (!this.court) await this.dit("e207", null, null);
    // Bilal met les deux points… sous le bateau.
    { const x = l(), P = reserve(3); let t: Corps | null = null; const met = (z: Zone, i: number) => () => { if (P[i].libre) { x.recevoir(P[i], z); bruit("pose-1", 1.3); eau(0.6); } }; await this.dit("e40", null, null, { surMot: { point: met("dessous", 0), points: met("dessous", 1), voila: () => { t = plaque("t"); } }, vers: "scene", ecouteVers: "scene" }); met("dessous", 0)(); met("dessous", 1)();
      this.lance("e41", null, null); this.consigne("Il a juste, ou il s'est trompé ?"); const b = this.boutons([{ v: "juste", t: "C'est juste", fort: false }, { v: "faux", t: "Il s'est trompé" }]), r = await b.p; b.oter(); if (r === "juste") { await this.reagit("e51", null, null); } else void this.reagit("e50", null, null); this.consigne("Déplace ses deux points au bon endroit."); const fin = this.veille(() => [...x.points.dessous].forEach((p) => p.bondit(0.6)), 6); this.guide(() => { const p = x.points.dessous[0]; return p ? ["glisser", [p.p, x.monde(0, -0.24)]] : null; }, 2);
      await m.poser(this.e, [x], P, (lt) => { this.agit(); return lt.lue === "ta" ? "fini" : "garde"; }, () => this.agit()); fin(); this.guide(null); this.consigne(null); x.bondit(); x.figer(); m.eclat({ x: 500, y: 380 }, 12); void this.sonne("ta"); await this.dit("e42", null, null); x.vers({ x: this.auLarge(500) }, 4, 1); (t as Corps | null)?.retirer(); P.forEach((p) => p.libre && p.retirer()); await this.e.pause(0.35); }
    // Khadija, elle, ne se trompe pas : on doit savoir dire « c'est juste ».
    { const x = l(), P = reserve(3); let t: Corps | null = null; await this.e.pause(0.4); const met = () => P.forEach((p, i) => setTimeout(() => { if (p.libre && this.e.vivante) { x.recevoir(p, "dessus"); bruit("pose-2", 1.3); } }, i * 260)); await this.dit("e43", null, null, { surMot: { trois: met, soeur: () => { t = plaque("th"); } }, vers: "scene" }); this.lance("e44", null, null); this.consigne("Et elle ?");
      const b = this.boutons([{ v: "juste", t: "C'est juste" }, { v: "faux", t: "Elle s'est trompée", fort: false }]), r = await b.p; b.oter(); this.consigne(null); if (r === "faux") { P.forEach((p, i) => setTimeout(() => p.bondit(0.8), 500 + i * 420)); await this.reagit("e46", null, null); } else { x.bondit(); m.eclat({ x: 500, y: 330 }, 12); await this.reagit("e45", null, null); } x.figer(); x.vers({ x: this.auLarge(500) }, 4, 1); (t as Corps | null)?.retirer(); await this.e.pause(0.35); }
    { const x = l(), P = reserve(1); let t: Corps | null = null; const met = () => { if (P[0].libre) { x.recevoir(P[0], "dessus"); bruit("pose-3", 1.3); } }; await this.dit("e47", null, null, { surMot: { point: met, voila: () => { t = plaque("b"); } }, vers: "scene", ecouteVers: "scene" }); met(); this.lance("e48", null, null); this.consigne("Corrige-le : déplace son point."); this.guide(() => ["glisser", [P[0].p, x.monde(0, 0.33)]], 3); const fin = this.veille(() => P[0].bondit(0.7), 6);
      await m.poser(this.e, [x], P, (lt) => { this.agit(); return lt.lue === "ba" ? "fini" : "garde"; }, () => this.agit()); fin(); this.guide(null); this.consigne(null); x.bondit(); x.figer(); m.eclat({ x: 500, y: 430 }, 12); await this.reagit("e49", null, null); x.vers({ x: this.auLarge(500) }, 4, 1); (t as Corps | null)?.retirer(); await this.e.pause(0.3); }
  }
  /** Six lettres, deux mal nommées : une erreur de nombre, une erreur de place. */
  private async corrigerGrille() {
    const m = this.monde, C: Carte[] = [{ ar: "ث", nom: "th", bonne: true, dy: 0.16 }, { ar: "ب", nom: "t", vrai: "b", dy: 0.02 }, { ar: "ت", nom: "t", bonne: true, dy: 0.13 }, { ar: "ب", nom: "b", bonne: true, dy: 0.02 }, { ar: "ت", nom: "th", vrai: "t", dy: 0.13 }, { ar: "ث", nom: "th", bonne: true, dy: 0.16 }];
    this.lance(null, "a30", "d30"); const G = cartes(m, C, [820, 500, 180, 820, 500, 180].map((x, i) => [x, i < 3 ? 260 : 700] as [number, number]), 262, 400, 200); this.consigne("Deux noms sont faux. Trouve-les.", "Deux noms sont faux. Lesquels ?"); await this.e.pause(1.2); let n = 0, ratees = 0; const vus = new Set<unknown>(); const dite = this.dit(null, "a31", "d31"); dite.catch(() => {});
    const fin = this.veille(() => { if (n || ratees > 1) G.filter((g) => !g.c.bonne && !vus.has(g)).slice(0, 1).forEach((g) => g.bondit(0.6)); }, 9); let suite: Promise<void> = Promise.resolve();
    await toucher(m, this.e, G, 262, 400, (g) => {
      this.agit(); if (vus.has(g)) return false; if (g.c.bonne) { ratees++; g.refuse(); this.reagit(null, "a37", "d34"); return false; } vus.add(g); n++;
      const t = g.g.querySelector(".nomc")!; t.classList.add("tourne"); setTimeout(() => { const x = t.querySelector("text")!; x.textContent = g.c.vrai!; t.classList.add("juste"); }, 190); g.bondit(0.9); m.eclat({ x: g.x.x, y: g.y.x - 120 }, 9); bruit("pose-1", 1.5); suite = this.reagit(null, n === 1 ? "a32" : "a33", n === 1 ? "d32" : "d33"); return n === 2;
    }); fin(); this.consigne(null); await this.e.attend(suite); G.forEach((g, i) => setTimeout(() => g.vers({ y: -500 }, 9, 1), i * 50)); await this.e.pause(0.45);
  }

  // ═════════ 5. On trie ═════════
  private quais() { const b = this.boutons(NOMS.map((n) => ({ v: n, t: LETTRES[n].son, sous: LETTRES[n].mot })), "quais"); return b; }
  private suiteDe(n: number): Nom[] { const S: Nom[] = []; while (S.length < n) { const x = this.pioche(NOMS); if (S.length > 1 && S[S.length - 1] === x && S[S.length - 2] === x) continue; if (S.length === n - 1 && new Set([...S, x]).size < 3) continue; S.push(x); } return S; }
  /** Reconnaître : à l'œil, puis à l'oreille. Neuf sur dix ; sinon un petit tour de plus, avec ce qui résiste, et c'est ce tour-là qui compte. */
  private async trier() {
    const T: Manche = { justes: 0, total: 0, faux: zero() }, plus = (r: Manche) => { T.justes += r.justes; T.total += r.total; NOMS.forEach((n) => (T.faux[n] += r.faux[n])); };
    if (this.ton === "adolescent") plus(await this.duel()); else { if (this.enfant) await this.dit("e260", null, null); else this.lance(null, null, "d35"); plus(await this.manche(this.suiteDe(this.enfant ? 7 : 9))); await this.dit("e263", null, "d38"); }
    plus(await this.oreille()); let r = T, tour = 0;
    while (r.justes / r.total < 0.88 && tour < 2) {
      tour++; await this.dit(tour === 1 ? "e261" : "e162", tour === 1 ? "a161" : "a162", tour === 1 ? "d161" : "d162"); const f = NOMS.filter((n) => r.faux[n]), F = f.length ? f : NOMS, S: Nom[] = []; while (S.length < (tour === 1 ? 6 : 5)) { const x = S.length % 2 ? this.pioche(NOMS) : F[(S.length / 2) % F.length]; if (S.length > 1 && S[S.length - 1] === x && S[S.length - 2] === x) continue; S.push(x); } r = await this.manche(S);
    }
    const ok = r.justes / r.total >= 0.88; NOMS.forEach((n) => this.noter(2, n, ok ? r.faux[n] < 2 : !r.faux[n])); await this.etage(2);
  }
  private async manche(S: Nom[]): Promise<Manche> {
    const m = this.monde, Q = this.quais(), total = S.length, faux = zero(); let justes = 0, fait = 0; this.consigne("Chaque lettre dans sa maison.", "Chaque lettre à sa place.");
    const jauge = el("div", "jauge"); S.forEach(() => jauge.append(el("i"))); this.mains.prepend(jauge); this.e.apres(() => jauge.remove());
    while (S.length) {
      const n = S.shift()!, l = new Lettre(m, m.theme.encre, { x: this.enfant ? -260 : 500, y: this.enfant ? 430 : 520, k: this.enfant ? 1.55 : 1.4, o: this.enfant ? 1 : 0 }, n); l.berce = this.enfant ? 1.1 : 0; l.vers({ x: 500, y: 400, k: hasard(1.4, 1.8), r: hasard(-7, 7), o: 1 }, this.enfant ? 6.5 : 14, 0.85); let rates = 0;
      for (;;) {
        const r = await this.choixQuai(Q.boites); if (r === n) {
          if (!rates) justes++; const q = this.centre(Q.boites[r]); Q.boites[r].classList.add("prend"); setTimeout(() => Q.boites[r].classList.remove("prend"), 420); l.berce = 0; l.vers({ ...q, k: 0.42, o: 0 }, 10, 0.95); if (this.enfant) eau(0.7); bruit("pose-2", 1.3); void this.sonne(n); (jauge.children[fait++] as HTMLElement | undefined)?.classList.add("plein"); setTimeout(() => l.oter(), 600);
          if (!rates) { if (Math.random() < 0.5) this.bravo(["e61", S.length ? 3 : 4], null, ["d36", 4]); else this.bravo(["e62", 3], null, ["d36", 4]); } break;
        }
        if (!rates++) faux[n]++; l.refuse(); Q.boites[r].classList.add("non"); setTimeout(() => Q.boites[r].classList.remove("non"), 400); if (rates === 1) this.reagit(this.pioche(["e25", "e26"]), null, "d37"); else { Q.boites[n].classList.add("aide"); setTimeout(() => Q.boites[n].classList.remove("aide"), 900); }
      }
      await this.e.pause(this.enfant ? 0.34 : 0.18);
    }
    Q.oter(); jauge.remove(); this.consigne(null); await this.e.pause(0.15); return { justes, total, faux };
  }
  /** À l'oreille : la vraie voix dit une lettre, l'élève touche celle qu'il a entendue. (Sans cette voix, ou le son coupé, on ne fait pas semblant.) */
  private async oreille(): Promise<Manche> {
    const r: Manche = { justes: 0, total: 0, faux: zero() }, la = () => NOMS.every((n) => lecteur.a(SONS[AR[n]])); if (son.coupe || !NOMS.every((n) => lecteur.attendu(SONS[AR[n]]))) return r;
    if (!la()) { this.consigne("Le son arrive…"); await this.e.attend(Promise.all(NOMS.map((n) => lecteur.preparer(SONS[AR[n]])))); this.consigne(null); if (!la()) { this.muette = true; this.avouer(undefined, SONS["ب"]); return r; } }
    const m = this.monde, X = [820, 500, 180], nuit = svg("rect", { x: -6000, y: -6000, width: 13000, height: 13000, fill: "#170B38", class: "nuit" }, m.arriere), sombre = this.enfant ? 0.3 : 1; if (this.enfant) requestAnimationFrame(() => nuit.classList.add("tombe"));
    const B: Corps[] = this.enfant ? NOMS.map((n, i) => { const l = new Lettre(m, m.theme.encre, { x: X[i], y: 760, k: 1, o: 0 }, n); l.berce = 1; l.vers({ y: 640, o: sombre }, 9, 0.9); return l; }) : cartes(m, NOMS.map((n) => ({ ar: AR[n], dy: n === "ba" ? 0.02 : 0.14 })), X.map((x) => [x, 640] as [number, number]), 270, 420, 240);
    await this.recit(async () => { await this.dit("e250", "a250", "d250"); await this.dit("e251", "a251", null); }, false); const b = el("button", "ecoute"); b.type = "button"; b.setAttribute("aria-label", this.t("Écoute encore", "Écoutez encore")); b.innerHTML = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 9.5h3.5L12 5.5v13L7.5 14.5H4Z"/><path d="M15.5 9.2a4 4 0 0 1 0 5.6M18 6.8a7.4 7.4 0 0 1 0 10.4"/></svg>'; this.mains.append(b); this.e.apres(() => b.remove());
    let n: Nom = "ba", entendu = false; const dire = async () => { b.classList.remove("bat"); void b.offsetWidth; b.classList.add("bat"); await this.e.attend(sonPret()); if (lecteur.jouer(SONS[AR[n]])) { entendu = true; await this.e.pause(0.7); } else this.avouer(undefined, SONS[AR[n]]); }; b.addEventListener("click", () => { this.agit(); void dire().catch(() => {}); }); this.consigne("Écoute, puis touche la lettre.", "Écoutez, puis touchez la lettre.");
    for (n of [...NOMS].sort(() => Math.random() - 0.5)) {
      entendu = false; await this.e.pause(0.4); await dire(); const j = NOMS.indexOf(n); let rate = false; this.attendu = () => ["toucher", [B[j].p]];
      for (;;) { const i = await this.touche((q) => X.findIndex((x) => Math.abs(q.x - x) < 158 && Math.abs(q.y - 640) < 230)); this.agit(); if (!entendu) { /* il n'a encore rien entendu : son toucher ouvre le son, et rien ne se compte */ await dire(); continue; } if (i === j) break; if (!rate) { rate = true; r.faux[n]++; } B[i].refuse(); bruit("appui-2"); await this.e.pause(0.5); await dire(); }
      this.attendu = null; r.total++; if (!rate) r.justes++; B[j].vers({ o: 1 }); B[j].bondit(1.2); m.eclat({ x: X[j], y: 520 }, 10); bruit("pose-1", 1.4); await this.e.pause(0.12); await this.sonne(n); await this.e.pause(0.35); if (this.enfant) B[j].vers({ o: sombre });
    }
    this.consigne(null); b.remove(); nuit.classList.remove("tombe"); B.forEach((x) => x.vers({ o: 1 })); if (r.justes === r.total) await this.dit("e252", "a252", "d252"); B.forEach((x, i) => (this.enfant ? x.vers({ x: this.auLarge(X[i]) }, 3, 1) : x.vers({ y: 1200, o: 0 }, 9, 1))); await this.e.pause(0.4); nuit.remove(); return r;
  }
  /** Attend un toucher sur la scène, là où `f` trouve quelque chose. */
  private touche(f: (q: Pt) => number): Promise<number> { const { p, ok } = promesse<number>(), lache = this.monde.prise(this.e, { bas: (q) => { const i = f(q); if (i < 0) return; bruit("appui-1"); lache(); ok(i); return true; } }); return this.e.attend(p); }
  private choixQuai(B: Record<Nom, HTMLButtonElement>): Promise<Nom> { const { p, ok } = promesse<Nom>(); const F = NOMS.map((n) => { const f = () => { F.forEach((x) => x()); bruit("appui-1"); this.agit(); ok(n); }; B[n].addEventListener("click", f); return () => B[n].removeEventListener("click", f); }); this.e.apres(() => F.forEach((x) => x())); return this.e.attend(p); }
  private centre(b: HTMLElement) { const r = b.getBoundingClientRect(), s = this.monde.svg.getBoundingClientRect(); return { x: (r.left + r.width / 2 - s.left - this.monde.ox) / this.monde.echelle, y: (r.top + r.height * 0.45 - s.top - this.monde.oy) / this.monde.echelle }; }
  /** Dix lettres contre Bilal : il va presque aussi vite que l'élève, et son doigt glisse une fois. */
  private async duel(): Promise<Manche> {
    const m = this.monde; await this.dit(null, "a34", null);
    for (;;) { const faux = zero(); let justes = 0;
      const total = 10, S = this.suiteDe(total), Q = this.quais(), piste = el("div", "piste"), ligne = (nom: string, c: string) => { const d = el("div", `couloir ${c}`), j = el("span", "barre"); d.append(el("span", "nom", nom), j); for (let i = 0; i < total; i++) j.append(el("i")); piste.append(d); return j; }, moi = ligne("Toi", "moi"), lui = ligne("Bilal", "lui"); this.mains.prepend(piste); this.e.apres(() => piste.remove());
      await this.dit(null, "a35", null); const debut = maintenant(); let k = 0, b = 0, glisse = false, arrete = false; const plein = (j: HTMLElement, i: number) => (j.children[i] as HTMLElement | undefined)?.classList.add("plein");
      const bilal = async () => { while (b < total && !arrete) { const moyen = k ? (maintenant() - debut) / k : 1.5; let d = Math.min(2.8, Math.max(0.75, moyen * hasard(0.94, 1.2))); if (b >= k + 1) d *= 1.35; if (b === 6 && !glisse) { glisse = true; this.aparte(null, "a36", null); d += 1.6; } await this.e.pause(d); if (arrete) return; plein(lui, b++); } }; const course = bilal(); course.catch(() => {});
      let gagne: boolean | null = null;
      while (k < total && gagne === null) {
        const n = S[k], l = new Lettre(m, m.theme.encre, { x: 500, y: 560, k: 1.3, o: 0 }, n); l.vers({ y: 490, k: 1.75, o: 1 }, 24, 0.8);
        let rate = false; for (;;) { const r = await Promise.race([this.choixQuai(Q.boites), course.then(() => null)]); if (r === null) { gagne = false; l.retirer(); break; } if (r === n) { if (!rate) justes++; void this.sonne(n); plein(moi, k++); l.vers({ ...this.centre(Q.boites[r]), k: 0.4, o: 0 }, 17, 1); setTimeout(() => l.oter(), 400); bruit("pose-2", 1.2); break; } if (!rate) faux[n]++; rate = true; l.refuse(); bruit("appui-2"); Q.boites[r].classList.add("non"); await this.e.pause(0.55); Q.boites[r].classList.remove("non"); }
      }
      if (gagne === null) gagne = true; arrete = true; Q.oter(); await this.e.pause(0.2);
      if (gagne) { m.eclat({ x: 500, y: 420 }, 14); await this.dit(null, "a38", null); await this.dit(null, "a39", null); piste.remove(); return { justes, total, faux }; }
      await this.dit(null, "a40", null); const c = this.boutons([{ v: "encore", t: "Revanche" }, { v: "suite", t: "Continuer", fort: false }]), r = await c.p; c.oter(); piste.remove(); if (r === "suite") return { justes, total: Math.max(k, 8), faux };
    }
  }

  // ═════════ 6. Les mots : chaque lettre porte une image ═════════
  /** Dit le mot d'une image. Sa voix n'est pas encore enregistrée ? On le dit, simplement, et la leçon continue. */
  private motDit(id: string, dire = true) { if (lecteur.attendu(`m-${id}`)) { if (dire) this.entendre(`m-${id}`); } else this.aveu(this.t("Ces mots n'ont pas encore leur voix. Ton enseignant peut te les lire.", "Ces mots n'ont pas encore leur voix. Votre enseignant peut vous les lire.")); }
  /** Une carte : l'image, et son mot arabe dessous (`mot`). */
  private image(c: Image, x: number, y: number, k: number, mot: boolean) { const m = this.monde; return new Corps(m, `<g class="im"><path d="${arche(300, mot ? 470 : 330)}" fill="${m.theme.carte}" ${this.vous ? `stroke="${m.theme.filet}" stroke-width="5"` : ""}/><path d="${arche(272, 292)}" transform="translate(0 ${mot ? -66 : -6})" fill="${this.vous ? "#C9AEFF" : "#8652E6"}"/><g transform="translate(0 ${mot ? -44 : 14}) scale(1.06)">${c.svg}</g>${mot ? arabeRond(c.ar, 118, 0, 178, m.theme.surCarte) : ""}</g>`, { x, y, k, o: 0 }, m.devant); }
  /**
   * Trois lettres au milieu, la carte en haut, et sous chaque lettre deux places vides. Rien ne se recouvre jamais (directeur, 22/12/2026 : « ça
   * chevauche, parfois ça se mélange, les trois points disparaissent ») : la carte qu'on glisse s'arrête AU-DESSUS de la lettre visée, sans
   * toucher à ses points ; posée, elle passe DERRIÈRE la lettre et se range dessous.
   */
  private quai() {
    const m = this.monde, X = [820, 500, 180], Y = 602, K = 0.92, R = 0.45, YR = 866, haut = { x: 500, y: 238, k: 0.84 }, vides = svg("g", { class: "apparait" }, m.arriere), rangees = [0, 0, 0], poses: Corps[] = [];
    X.forEach((x) => [1, -1].forEach((d) => svg("path", { d: arche(300 * R, 470 * R), transform: `translate(${x + d * 76} ${YR})`, fill: this.enfant ? m.theme.encre : m.theme.accent, opacity: 0.12 }, vides)));
    const B = NOMS.map((n, i) => { const l = new Lettre(m, m.theme.encre, { x: this.enfant ? -500 - i * 330 : X[i], y: Y + (this.enfant ? 0 : 90), k: K, o: this.enfant ? 1 : 0 }, n); l.berce = this.enfant ? 0.7 : 0; setTimeout(() => l.vers({ x: X[i], y: Y, o: 1 }, this.enfant ? 3.6 : 12, 0.95), i * 160); return l; });
    const poser = (c: Image, apres: number): Promise<number> => {
      const g = this.image(c, 500, -260, 0.8, true), j = NOMS.indexOf(c.n); g.vers({ ...haut, o: 1 }, 13, 0.75); bruit("bulle-1"); void lecteur.jouer(`m-${c.id}`); let faux = 0;
      // Même lancée très vite, la carte ne descend jamais sur les points : sa course s'arrête juste au-dessus d'eux.
      const garde = chaque(() => { const bas = 437 - 235 * g.k.x; if (g.g.parentNode === m.devant && g.y.x > bas) { g.y.x = bas; g.y.v = Math.min(0, g.y.v); g.dessine(); } }); this.e.apres(garde);
      this.guide(() => ["glisser", [g.p, faux > 1 ? B[j].p : { x: 500, y: 640 }]], apres);
      return this.e.attend(new Promise<number>((ok) => {
        let tenu = false, bouge = false, d: Pt = { x: 0, y: 0 }, vise = -1; const sur = (q: Pt) => (q.y < 440 || q.y > 1000 ? -1 : X.findIndex((x) => Math.abs(q.x - x) < 160));
        const viser = (i: number) => { if (i === vise) return; if (vise >= 0) B[vise].vers({ k: K }); vise = i; if (i >= 0) { B[i].vers({ k: K * 1.13 }); bruit("tic-2", 0.8); } }, rend = () => g.vers({ ...haut }, 14, 0.7);
        const essaie = (i: number) => {
          viser(-1); if (i === j) { lache(); garde(); this.guide(null); m.arriere.append(g.g); const k = rangees[i]++; g.vers({ x: X[i] + (k ? -76 : 76), y: YR, k: R, o: 1 }, 13, 0.8); poses.push(g); B[i].y.v += 200; if (this.enfant) eau(0.6); bruit("pose-1", 1.3); m.eclat({ x: X[i], y: Y - 130 }, 9); ok(faux); return; }
          faux++; B[i].refuse(); rend(); this.reagit("e142", "a142", "d142"); if (faux > 1) B[j].bondit(1.1);
        };
        const lache = m.prise(this.e, {
          bas: (q) => { d = q; bouge = false; if (Math.abs(q.x - g.p.x) < 160 && Math.abs(q.y - g.p.y) < 220) { tenu = true; g.x.w = g.y.w = 30; bruit("appui-1"); return true; } const i = sur(q); if (i >= 0) { essaie(i); return true; } },
          bouge: (q) => { if (!tenu) return; if (Math.hypot(q.x - d.x, q.y - d.y) > 14) bouge = true; if (!bouge) return; const i = sur(q); viser(i); if (i >= 0) g.vers({ x: X[i], y: Y - 242, k: 0.4 }, 24, 0.85); else g.vers({ x: q.x, y: Math.min(q.y - 70, 330), k: 0.5 }, 30, 0.9); },
          haut: (q) => { if (!tenu) return; tenu = false; if (!bouge) { this.motDit(c.id); return; } const i = sur(q); if (i >= 0) essaie(i); else { viser(-1); rend(); } },
        });
      }));
    };
    return { B, poser, partir: () => { vides.remove(); B.forEach((l, i) => setTimeout(() => l.vers({ x: this.auLarge(l.x.c) }, 3, 1), i * 40)); poses.forEach((g) => g.vers({ o: 0 })); } };
  }
  private async mots() {
    const Q = this.quai(), B = Q.B; let P: Corps[] = [];
    if (!this.court) await this.recit(async () => {
      if (this.enfant) {
        // Les bateaux reviennent chargés : la cargaison est posée bien au-dessus, on voit toujours les points de la lettre.
        await this.pause(0.8); P = [0, 2, 4].map((k, i) => { const g = this.image(IMAGES[k], B[i].p.x, 330, 0.3, false); g.ancre = () => ({ x: B[i].p.x, y: B[i].p.y - 256, k: 0.6 }); return g; }); const montre = (i: number) => () => { P[i].vers({ o: 1 }); P[i].bondit(1); bruit("bulle-2"); void lecteur.jouer(`m-${IMAGES[i * 2].id}`); };
        await this.dit("e130", null, null, { surMot: { porte: montre(0) } }); await this.dit("e131", null, null, { surMot: { dattes: montre(1) } }); await this.dit("e132", null, null); await this.dit("e133", null, null); await this.dit("e134", null, null, { surMot: { neige: montre(2) } }); await this.dit("e135", null, null); P.forEach((g) => g.vers({ o: 1 }));
      } else await this.dit(null, "a130", "d130", { surMot: { arabes: () => this.aparte(null, "x01", "x20") } });
      // Le mot écrit : la lettre s'est attachée, ses points n'ont pas bougé.
      P.forEach((g) => g.retirer(0.3)); P = []; const g = this.image(IMAGES[0], 500, 262, 0.7, true); g.vers({ o: 1, k: 0.92 }); await this.pause(0.2); svg("ellipse", { cx: 0.452 * 118, cy: 172, rx: 34, ry: 56, fill: "none", stroke: "#8652E6", "stroke-width": 8, class: "apparait" }, g.g.querySelector(".im")!);
      await this.dit("e136", "a131", "d131", { surMot: { lettres: () => this.aparte("x01") } }); await this.dit("e137", "a132", null); await this.dit("e138", "a133", null); await this.dit(null, "a134", null); g.retirer(0.4); await this.pause(0.3);
    });
    P.forEach((g) => g.retirer(0.3)); this.lance("e139", null, "d132"); this.consigne("Mets l'image sur la lettre qui commence son mot.", "Associez chaque mot à sa première lettre."); const S = [...IMAGES].sort(() => Math.random() - 0.5), F = zero(), fois = zero(); let sans = 0; this.motDit(S[0].id, false);
    for (const [k, c] of S.entries()) {
      const faux = await Q.poser(c, k ? 6 : 1.2); if (!faux) sans++; F[c.n] = fois[c.n]++ ? faux : faux ? 1 : 0; if (this.enfant && !faux) this.reagit("e140", null, null, { seg: c.seg }); await this.e.pause(0.5); if (this.enfant && c.id === "tamr" && !faux && !this.court) await this.dit("e141", null, null);
    }
    // Deux images par lettre : c'est la seconde qui prouve.
    NOMS.forEach((n) => this.noter(3, n, !F[n])); this.consigne(null); await this.e.pause(0.2); await this.dit(sans >= 4 ? "e143" : null, sans === 6 ? "a143" : null, sans >= 4 ? "d143" : null); if (this.enfant && !this.court) { await this.dit("e144", null, null); await this.dit("e145", null, null); } Q.partir(); await this.e.pause(0.55); await this.etage(3);
  }

  // ═════════ 7. On écrit ═════════
  private async ecrire() {
    const m = this.monde, em = 800; this.lance("e208", "a50", "d39"); this.consigne("Suis la lettre du doigt, en partant de la droite.", "Suivez la lettre du doigt, en partant de la droite."); let dite = 0; this.guide(() => ["glisser", TRAIT.map(([x, y]) => ({ x: 500 + x * em, y: 590 + y * em }))], 1.3); await suivre(m, this.e, em, 500, 590, this.ton === "adolescent", () => { if (maintenant() - dite > 5 && this.enfant) { dite = maintenant(); this.reagit("e73", null, null); } }); this.guide(null); this.consigne(null);
    // La même forme devient les trois lettres : on les demande l'une après l'autre.
    const l = new Lettre(m, m.theme.encre, { x: 500 + 0.007 * em, y: 590 - 0.17 * em, k: em / EM }); m.taillePoint = 1.9; l.bondit(0.5); m.eclat({ x: 500, y: 470 }, 14); l.berce = this.enfant ? 0.6 : 0; l.vers({ k: 1.95, y: 470 }); const P = this.reserve(3), F = zero();
    for (const [k, n] of (["tha", "ta", "ba"] as Nom[]).entries()) {
      this.lance(["e240", "e241", "e242"][k], ["a240", "a241", "a242"][k], ["d240", "d241", "d242"][k]); this.consigne(["Fais celle aux trois points.", "Fais celle aux deux points.", "Fais celle qui n'a qu'un point."][k], ["Faites celle aux trois points.", "Faites celle aux deux points.", "Faites celle qui n'a qu'un point."][k]);
      F[n] = await this.composer(l, P, n); this.consigne(null); m.rond(l.p, m.theme.accent, 120, 330); m.eclat({ x: 500, y: 330 }, 10); await this.sonne(n); await this.e.pause(lecteur.a(SONS[AR[n]]) ? 0.25 : 0.7); P.forEach((p) => { p.chez?.l.quitter(p); p.rentrer(); }); await this.e.pause(0.25);
    }
    l.vers({ y: -300, o: 0 }, 9, 1); P.forEach((q) => q.vers({ o: 0 })); await this.e.pause(0.25); this.corpsSu = await this.libre(); NOMS.forEach((n) => this.noter(4, n, this.corpsSu && !F[n])); await this.etage(4);
  }

  /**
   * Sans modèle. Écrire de mémoire, d'une main qui hésite, aide bien plus à reconnaître une lettre que suivre un tracé parfait (James et
   * Engelhardt, 2012). L'élève dessine, la vraie lettre se pose dessous, et c'est lui qui compare.
   */
  private async libre(essais = 3): Promise<boolean> {
    const m = this.monde; let bien = false; for (let essai = 0; essai < essais; essai++) {
      if (!essai) { this.lance("e170", "a170", "d170"); if (!this.court) this.lance("e171", "a171", "d171"); } this.consigne("Dessine la lettre de mémoire, sans ses points.", "Dessinez la lettre de mémoire, sans ses points."); this.attendu = "libre";
      const g = svg("g", {}, m.corps), sous = svg("g", { opacity: 0 }, g), L: Pt[][] = [], T: SVGPathElement[] = []; let B: { p: Promise<string>; oter: () => void } | null = null; const { p, ok } = promesse(), longueur = () => L.reduce((a, l) => a + l.reduce((b, q, i) => b + (i ? Math.hypot(q.x - l[i - 1].x, q.y - l[i - 1].y) : 0), 0), 0); this.e.apres(() => g.remove());
      const peint = () => { const l = L[L.length - 1]; T[T.length - 1].setAttribute("d", "M" + l.map((q) => `${q.x.toFixed(0)} ${q.y.toFixed(0)}`).join(" L ")); }; let tient = false;
      const lache = m.prise(this.e, { bas: (q) => { tient = true; L.push([q, { x: q.x + 0.1, y: q.y }]); T.push(svg("path", { fill: "none", stroke: m.theme.encre, "stroke-width": 58, "stroke-linecap": "round", "stroke-linejoin": "round" }, g)); peint(); bruit("appui-1", 0.7); return true; }, bouge: (q) => { if (!tient) return; const l = L[L.length - 1], d = l[l.length - 1]; if (Math.hypot(q.x - d.x, q.y - d.y) < 9) return; l.push(q); peint(); }, haut: () => { tient = false; if (longueur() > 260 && !B) { B = this.boutons([{ v: "ok", t: "J'ai fini" }], "droite"); void B.p.then(() => { B!.oter(); lache(); ok(); }).catch(() => {}); } } });
      await this.e.attend(p); this.attendu = null; this.consigne(null);
      // La vraie lettre se pose sous le dessin, à la même taille : c'est l'œil de l'élève qui juge.
      const P = L.flat(), x0 = Math.min(...P.map((q) => q.x)), x1 = Math.max(...P.map((q) => q.x)), y0 = Math.min(...P.map((q) => q.y)), y1 = Math.max(...P.map((q) => q.y)), tx = TRAIT.map((q) => q[0]), ty = TRAIT.map((q) => q[1]), lt = Math.max(...tx) - Math.min(...tx), em = Math.max(260, Math.min(1300, (x1 - x0) / lt)), cx = (x0 + x1) / 2 - ((Math.max(...tx) + Math.min(...tx)) / 2) * em, cy = (y0 + y1) / 2 - ((Math.max(...ty) + Math.min(...ty)) / 2) * em;
      sous.innerHTML = arabe("ٮ", em, cx, cy, m.theme.accent); g.insertBefore(sous, g.firstChild); sous.style.transition = "opacity .5s"; void sous.getBoundingClientRect(); sous.setAttribute("opacity", "1"); T.forEach((t) => { t.style.transition = "opacity .5s"; t.style.opacity = "0.62"; }); bruit("pose-2", 1.3); if (!essai) this.lance("e172", "a172", "d172");
      const vise = TRAIT.map(([a, b]) => ({ x: cx + a * em, y: cy + b * em })), pres = vise.filter((q) => P.some((z) => Math.hypot(z.x - q.x, z.y - q.y) < 0.13 * em)).length / vise.length; bien = pres >= 0.72 && (x1 - x0) > 1.25 * (y1 - y0);
      await this.e.pause(1.3); if (bien) { m.eclat({ x: 500, y: 330 }, 12); this.lance("e173", "a173", "d173"); } else this.lance("e174", "a174", "d174");
      const b = this.boutons(bien || essai === essais - 1 ? [{ v: "suite", t: "Continuer" }] : [{ v: "encore", t: "Encore une fois" }, { v: "suite", t: "Continuer", fort: false }]), q = await b.p; b.oter(); g.classList.add("disparait"); await this.e.pause(0.22); g.remove(); if (q === "suite") break;
    } return bien;
  }

  // ═════════ 8. Dans le Coran ═════════
  private async coran() {
    if (!this.enfant) await this.fatiha(); await this.reprise(); const m = this.monde; if (this.enfant) this.lance("e215", null, null); const mot = new MotCoran(m, this.D.mot, 520, 500, 540); if (this.enfant) await this.e.pause(1.6); const vus = new Set<string>(), F = zero();
    const cherche = async (but: Nom | null) => { const fin = this.veille(() => mot.bondit(0.2), 9); this.attendu = () => ["toucher", MOT.cibles.filter((c) => c.n !== "ya" && !vus.has(c.n) && (!but || c.n === but)).slice(0, 1).map((c) => ({ x: mot.x.x + ((c.x[0] + c.x[1]) / 2) * mot.em, y: mot.y.x - 30 }))]; await chercher(m, this.e, mot, (c: Cible) => { this.agit(); if (vus.has(c.n)) return false; if (c.n === "ya") { this.reagit("e85", null, null); if (!this.enfant) mot.refuse(); return false; } if (but && c.n !== but) { mot.refuse(); F[but]++; this.reagit("e25", null, null); return false; } vus.add(c.n); mot.allume(c.n); bruit("bulle-1", 1.3); void this.sonne(c.n as Nom); return true; }); this.attendu = null; fin(); };
    if (this.enfant) { this.lance("e81", null, null); this.consigne("Trouve la lettre aux trois points."); await cherche("tha"); this.lance("e82", null, null); this.consigne("Trouve celle qui a un point dessous."); await cherche("ba"); this.lance("e83", null, null); this.consigne("Trouve celle qui a deux points dessus."); await cherche("ta"); } else { this.lance(null, "a57", "d54"); this.consigne("Trouve les trois lettres dans ce mot.", "Retrouvez les trois lettres dans ce mot."); if (this.vous) { await this.e.pause(3); this.lance(null, null, "d55"); } for (let i = 0; i < 3; i++) await cherche(null); if (this.ton === "adolescent") await this.dit(null, "a58", null); }
    this.consigne(null); NOMS.forEach((n) => this.noter(5, n, !F[n])); const seul = !this.D.verset.fr; mot.vers(seul ? { y: 430, k: 0.92 } : { y: 372, k: 0.7 }); const s = el("div", seul ? "sens seule" : "sens"); if (!seul) s.append(el("b", "", "Rendre solide, affermir"), el("span", "", `« ${this.D.verset.fr} »`)); s.append(el("small", "", this.D.verset.ref)); this.mains.append(s); this.e.apres(() => s.remove()); await this.dit("e84", "a59", "d56"); await this.recite(mot);
    // Le mot reste sous ses yeux, avec « Refaire » et « Continuer ».
    this.valider(5); if (this.demande && !this.demande.etapes.includes(8)) { await this.continuer(); s.remove(); mot.retirer(); await this.e.pause(0.2); await this.etage(5); }
  }
  /** Le mot dans la bouche d'un cheikh, à sa place dans le verset. Tant qu'il n'est pas enregistré, la leçon passe, sans rien promettre. */
  private async recite(mot: MotCoran) {
    const id = "v-14-27"; if (son.coupe || !lecteur.a(id)) return; await this.dit("e216", "a216", "d216"); this.T.cacher(); this.consigne("C'est le premier mot du verset.", undefined, true); this.T.recueillir(true); await this.e.pause(0.5); const s = (await this.e.attend(sonPret())) ? lecteur.jouer(id) : 0;
    if (s) { mot.bondit(0.5); const { p, ok } = promesse(); let ferme = false; const stop = veiller(() => { ferme = true; lecteur.taire(); ok(); }); this.e.apres(stop); await this.e.attend(Promise.race([p, this.e.pause(s + 0.4)])); stop(); if (ferme) this.avouer(undefined, id, true); } else this.avouer(undefined, id); this.T.recueillir(false); this.consigne(null);
  }
  private async fatiha() {
    if (couche()) this.voir("carte"); // la page prend toute la largeur
    this.lance(null, "a52", "d50"); this.consigne("Fouille la Fatiha : quelle lettre n'y est jamais ?", "Quelle lettre n'y est jamais ? Touchez les mots, puis votre réponse."); const N: Record<Nom, number> = { ba: 0, ta: 0, tha: 0 }, boite = el("div", "enquete"); this.mains.classList.add("pleine"); let q: { p: Promise<string>; boites: Record<string, HTMLButtonElement>; oter: () => void } | null = null; const compte = (n: Nom) => { const s = (q!.boites as Record<string, HTMLButtonElement>)[n].querySelector(".sous")!; s.textContent = String(N[n]); s.classList.remove("saute"); void (s as HTMLElement).offsetWidth; s.classList.add("saute"); };
    const F = pageFatiha(this.D.fatiha, (_, n) => { N[n]++; compte(n); this.agit(); }, () => this.agit()); boite.append(F.page); this.mains.append(boite); this.e.apres(() => { boite.remove(); this.mains.classList.remove("pleine"); });
    q = this.boutons(NOMS.map((n) => ({ v: n as string, t: "", ar: LETTRES[n].ar, sous: "0" })), "compteurs"); let essai = 0; const parle = this.dit(null, "a53", "d51").then(() => (this.ton === "adolescent" ? this.e.pause(5).then(() => { if (!this.T.parle) this.lance(null, "a54", null); }) : undefined)); parle.catch(() => {});
    for (;;) { const r = (await this.choixQuai(q.boites as Record<Nom, HTMLButtonElement>)) as Nom; if (r === "tha") break; essai++; (q.boites as Record<string, HTMLButtonElement>)[r].classList.add("non"); setTimeout(() => (q!.boites as Record<string, HTMLButtonElement>)[r].classList.remove("non"), 400); const reste = F.toutes().find((c) => { const w = F.page.querySelectorAll(".verset")[Number(c[0]) - 1].querySelectorAll(".mot-c")[Number(c[2])]; return !w.classList.contains("vu") && (r === "ba") === ["1:0", "2:2", "5:1", "7:5"].includes(c); }); if (reste) { F.allume(reste); N[r]++; compte(r); } this.reagit(null, "a56", "d53"); }
    this.T.taire(); (q.boites as Record<string, HTMLButtonElement>).tha.classList.add("prend"); F.toutes().forEach((c, i) => setTimeout(() => { const w = F.page.querySelectorAll(".verset")[Number(c[0]) - 1].querySelectorAll(".mot-c")[Number(c[2])]; if (!w.classList.contains("vu") && this.e.vivante) { F.allume(c); const n: Nom = ["1:0", "2:2", "5:1", "7:5"].includes(c) ? "ba" : "ta"; N[n]++; compte(n); } }, i * 170)); void essai; this.consigne(null); await this.dit(null, "a55", "d52"); await this.e.pause(0.6); q.oter(); boite.classList.add("part"); await this.e.pause(0.3); boite.remove(); this.mains.classList.remove("pleine"); this.voir("scene");
  }

  // ═════════ 9. C'est su ═════════
  /** La fin de l'histoire, puis le chemin entier : vingt-huit lettres, trois de sues. */
  private async su() {
    const m = this.monde, c = this.carnet(); await this.recit(async () => {
      await this.pause(0.6); c.nommer(5); c.lampe(); bruit("bulle-2", 1.5); m.rond({ x: this.enfant ? 735 : 500, y: this.enfant ? 178 : 420 }, m.theme.accent, 60, 420); NOMS.forEach((n) => this.etat[n][5] === 2 && c.allumer(5, n));
      if (this.enfant) { c.rentrer(); await this.dit("e230", null, null); await this.dit("e231", null, null); await this.dit("e86", null, null); await this.dit("e232", null, null); await this.dit("e233", null, null); } else { await this.dit(null, "a230", "d230"); await this.dit(null, "a231", "d231"); } await this.pause(0.5);
    }, false); await c.cacher(); const G = tableau(m, [], ["ب", "ت", "ث"]); await this.e.pause(0.7);
    await this.recit(async () => { await this.dit(null, null, "d57"); await this.dit("e87", "a60", "d58"); await this.dit("e88", "a61", "d59"); await this.dit("e89", null, null); }, false); G.forEach((g, i) => setTimeout(() => g.vers({ o: 0 }), i * 8)); await this.e.pause(0.25);
  }
}
