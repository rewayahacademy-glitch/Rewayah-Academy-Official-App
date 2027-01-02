/**
 * Sayyid Bilal et Sayyida Khadija sur la page : leurs arches, leur jeu, leur parole et la bulle de celui qui parle.
 * Ils se répondent avec les mêmes voix et les mêmes visages que dans les vidéos ; en plus, ici, ils regardent le doigt de l'élève.
 */
import { h, render } from "preact";
import { borne, C, chaque, el, Etape, jetons, maintenant, mix, nu, promesse, Pt, Ressort } from "./base";
import { enArabe, trad } from "./mots";
import { Presentateur } from "./Presentateur";
import { Bouche, EXPRESSIONS, NomExpression, NomGeste, Qui, Visage } from "./visages";
import { avouerMuette, Lecture, ecouterLecteur, lecteurReste, lire, Mesure, Piste } from "./voix";

/** `vif` : la réplique part sur les talons de la précédente (une repartie). */
export type Replique = { id: string; qui: Qui; texte: string; /** La phrase française, quand la leçon se dit dans une autre langue : les gestes et les évènements de la leçon sont calés sur ses mots. */ fr?: string; dit?: string; s?: string; e?: string; g?: string; ge?: string; ar?: string; vif?: number };
export type Cadre = "bas" | "gros-b" | "gros-k" | "sortis" | "bas-loin" | "k-seule";
/** Ce que la page laisse de place : la scène (carrée), la bulle, les personnages. */
export type Plan = { l: number; h: number; large: boolean; scene: { x: number; y: number; c: number }; bulle: { y: number; h: number; l: number }; /** Une carte ouverte : sa largeur et sa hauteur. */ carte?: { l: number; h: number }; /** Plus de place pour les personnages. */ sans?: boolean };

const FORMES: Record<string, Bouche> = {
  X: { ouvre: 0, large: 1, ferme: 0 }, M: { ouvre: 0, large: 0.96, ferme: 1 }, F: { ouvre: 0.12, large: 1.02, ferme: 0.7 }, A: { ouvre: 0.92, large: 1.02, ferme: 0 },
  E: { ouvre: 0.52, large: 1.1, ferme: 0 }, I: { ouvre: 0.28, large: 1.25, ferme: 0 }, O: { ouvre: 0.62, large: 0.68, ferme: 0 }, U: { ouvre: 0.34, large: 0.46, ferme: 0 }, S: { ouvre: 0.2, large: 1.08, ferme: 0 },
};
const FERMEE: Bouche = { ouvre: 0, large: 1, ferme: 0 };
/** La bouche, lissée sur cinq images (même calcul que les vidéos). */
const boucheDe = (m: Mesure, t: number): Bouche => {
  const f0 = Math.round(t * 30), r = { ouvre: 0, large: 0, ferme: 0 }; let somme = 0;
  for (let d = -2; d <= 2; d++) {
    const c = m.l[f0 + d] ?? "X", v = FORMES[c] ?? FORMES.X, p = [0.4, 0.85, 1, 0.85, 0.4][d + 2] * (c === "M" || c === "F" ? 1.7 : 1), vol = c === "M" || c === "X" ? 1 : 0.45 + 0.55 * (Number(m.f[f0 + d] ?? 5) / 9);
    r.ouvre += p * v.ouvre * vol; r.large += p * v.large; r.ferme += p * v.ferme; somme += p;
  }
  return { ouvre: r.ouvre / somme, large: r.large / somme, ferme: r.ferme / somme };
};
const forceDe = (m: Mesure, t: number) => { let v = 0; const f0 = Math.round(t * 30); for (let d = -3; d <= 3; d++) v += Number(m.f[f0 + d] ?? 0) / 9; return v / 7; };

const CLES = Object.keys(EXPRESSIONS.neutre) as (keyof Visage)[];
type Vers = "toi" | "autre" | "scene" | Pt;

export class Acteur {
  racine = el("div", "acteur"); arche = el("div", "arche"); arc = el("div", "arc"); corps = el("div", "corps");
  x = new Ressort(0, 12, 0.9); y = new Ressort(0, 12, 0.9); taille = new Ressort(300, 12, 0.9);
  private vis = {} as Record<keyof Visage, Ressort>;
  private lacet = new Ressort(0, 11, 0.86); private tangage = new Ressort(0, 11, 0.86); private roulis = new Ressort(0, 9, 0.9); private penche = new Ressort(0, 8, 1); private ecoute = new Ressort(0, 9, 1);
  private rx = new Ressort(0, 26, 1); private ry = new Ressort(0, 26, 1); langue = new Ressort(0, 16, 0.8); private kg = new Ressort(0, 13, 0.82);
  private geste: NomGeste | null = null; private saut = new Ressort(0, 22, 0.42);
  lunettes = true; calotte = true; joues: { cote: number; k: number } | undefined; murmure = el("span", "murmure");
  vers: Vers = "toi"; parole: { m: Mesure; l: Lecture } | null = null; bouche: Bouche = FERMEE; private force = 0; private n = 0;
  constructor(public qui: Qui, private troupe: Troupe) {
    CLES.forEach((c) => (this.vis[c] = new Ressort(EXPRESSIONS.tendre[c], 15, 0.9)));
    this.arche.style.background = qui === "b" ? C.archeB : C.archeK; this.racine.dataset.qui = qui; this.murmure.hidden = true; this.racine.append(this.arc, this.arche, this.corps, this.murmure);
  }
  visage(nom: NomExpression) { const v = EXPRESSIONS[nom] ?? EXPRESSIONS.tendre; CLES.forEach((c) => (this.vis[c].c = v[c])); }
  mains(nom: NomGeste | null) { if (nom) { this.geste = nom; this.kg.c = 1; } else this.kg.c = 0; }
  ecouter(oui: boolean) { this.ecoute.c = oui ? 1 : 0; }
  pencher(k: number) { this.penche.c = k * (this.qui === "k" ? 4 : -4); }
  hocher(k: number) { this.roulis.c = k; }
  sursaute(force = 1) { this.saut.v += 260 * force; }
  tete(): Pt { const k = this.taille.x / 760; return { x: this.x.x, y: this.y.x - 438 * k }; }
  /** Où va le regard : la personne, l'autre, la scène, ou un point (le doigt). */
  private viser(dt: number) {
    const T = this.troupe, sens = this.qui === "k" ? 1 : -1, t = this.tete(), k = this.taille.x;
    let l = 0.07 * sens, g = 0, rx = 0, ry = 0;
    const cible = this.vers === "autre" ? T.a[this.qui === "k" ? "b" : "k"].tete() : this.vers === "scene" ? { x: T.plan.scene.x + T.plan.scene.c / 2, y: T.plan.scene.y + T.plan.scene.c * 0.5 } : this.vers === "toi" ? null : this.vers;
    if (cible) {
      const dx = (cible.x - t.x) / (k * 0.85), dy = (t.y - cible.y) / (k * 0.95);
      l = borne(dx * 0.75, -0.78, 0.78); g = borne(dy * 0.55, -0.45, 0.62); rx = borne(dx * 0.55, -0.85, 0.85); ry = borne(dy * 0.6, -0.8, 0.8);
    }
    this.lacet.c = l; this.tangage.c = g; this.rx.c = rx; this.ry.c = ry;
    this.lacet.pas(dt); this.tangage.pas(dt); this.rx.pas(dt); this.ry.pas(dt);
  }
  pas(t: number, dt: number) {
    this.x.pas(dt); this.y.pas(dt); this.taille.pas(dt); this.viser(dt); this.saut.pas(dt);
    [this.roulis, this.penche, this.ecoute, this.langue, this.kg].forEach((r) => r.pas(dt)); CLES.forEach((c) => this.vis[c].pas(dt));
    if (this.kg.c === 0 && this.kg.x < 0.01) this.geste = null;
    const tp = this.parole ? this.parole.l.temps() : -1;
    this.bouche = this.parole ? boucheDe(this.parole.m, tp) : FERMEE; this.force = this.parole ? forceDe(this.parole.m, tp) : Math.max(0, this.force - dt * 5);
    // Quand rien ne bouge, une image sur trois suffit (petit téléphone).
    this.n++; if (!this.parole && !this.geste && this.taille.v === 0 && this.x.v === 0 && this.langue.x === this.langue.c && this.saut.v === 0 && this.n % 3 && this.vers !== "scene" && typeof this.vers === "string") return;
    const taille = this.taille.x, k = taille / 760, x = this.x.x, y = this.y.x, haut = y - 750 * k, r = 235 * k, dehors = haut > this.troupe.plan.h + 20;
    this.racine.style.visibility = dehors ? "hidden" : "visible"; if (dehors) return;
    const a = this.arche.style; a.transform = `translate(${(x - r).toFixed(1)}px,${haut.toFixed(1)}px)`; a.width = `${(2 * r).toFixed(1)}px`; a.height = `${Math.max(2 * r, this.troupe.plan.h - haut + 40).toFixed(1)}px`; a.borderRadius = `${r.toFixed(1)}px ${r.toFixed(1)}px 0 0`;
    const e = this.arc.style, ra = r + 30 * k; e.transform = `translate(${(x - ra).toFixed(1)}px,${(haut + r - ra).toFixed(1)}px) rotate(${this.qui === "k" ? 38 : -38}deg)`; e.width = e.height = `${(2 * ra).toFixed(1)}px`; e.borderWidth = `${(9 * k).toFixed(1)}px`;
    if (!this.murmure.hidden) this.murmure.style.transform = `translate(${x.toFixed(1)}px,${Math.max(8, haut - 6).toFixed(1)}px) translate(-50%,-100%)`;
    const visage = {} as Visage; CLES.forEach((c) => (visage[c] = this.vis[c].x)); if (this.langue.x > 0.05) visage.dents = Math.max(visage.dents, borne(this.langue.x));
    render(h(Presentateur as any, {
      qui: this.qui, x, y: y - this.saut.x * k, taille, t: t + (this.qui === "k" ? 40 : 0), lacet: this.lacet.x, tangage: this.tangage.x, roulis: this.roulis.x, regard: { x: this.rx.x, y: this.ry.x }, visage,
      bouche: this.langue.x > 0.05 ? { ouvre: mix(this.bouche.ouvre, 0.42, this.langue.x), large: mix(this.bouche.large, 1, this.langue.x), ferme: this.bouche.ferme * (1 - this.langue.x) } : this.bouche,
      force: this.force, ecoute: this.ecoute.x, penche: this.penche.x, langue: borne(this.langue.x), geste: this.geste ? { nom: this.geste, k: borne(this.kg.x) } : undefined, lunettes: this.lunettes, calotte: this.calotte, joues: this.joues,
    }), this.corps);
  }
}

/** Une phrase va jusqu'à son point, tant qu'il est à moins de ces secondes. */
const PHRASE = 4;
type Cle = [number, () => void];
/** Le fil : ce que dit la leçon. La réaction : la réponse à un geste de l'élève. L'aparté : un petit mot de celui qui écoute, plus bas. */
export type Genre = "fil" | "reaction" | "aparte";
export type Dire = { /** Au-delà de ce délai (en secondes), la phrase n'a plus de sens : on ne la dit pas. */ tard?: number; seg?: number; surMot?: Record<string, () => void>; vers?: Vers; ecouteVers?: Vers; garde?: boolean; genre?: Genre };
type Parole = { id: string; qui: Qui; genre: Genre; l: Lecture; m: Mesure; cles: Cle[]; mots: [number, number][]; /** Les mots après lesquels la phrase reprend son souffle ; ceux où elle finit. */ souffles: Set<number>; points: Set<number>; bouts: HTMLElement[]; de: number; finMots: number; rendue: boolean; /** Ce qui se montre à l'instant où la voix part. */ entre: (() => void) | null; ok: () => void; h: ReturnType<typeof setTimeout>[]; /** Combien de fois le lecteur l'a fait taire. */ coupee?: number };

/**
 * La régie. Quatre règles, pour que la voix n'empêche jamais l'élève d'agir, et que rien ne se coupe net :
 *  1. Jamais deux voix à la fois (directeur, 22/12/2026 : « le chevauchement entre les paroles. C'est un peu bizarre »). Un geste de l'élève
 *     a sa réponse tout de suite sous son doigt ; la voix en cours, elle, finit sa phrase, puis l'autre répond (directeur, 02/01/2027 :
 *     « ils disent quelques mots au début et c'est bon, ils s'arrêtent »). Seule une phrase trop longue s'arrête à sa virgule.
 *  2. La leçon attend que la réponse soit dite avant de reprendre.
 *  3. La lettre passe avant tout (directeur, 22/12/2026) : quand le lecteur dit un son, celui qui parlait se tait aussitôt, attend la fin, puis
 *     reprend au début du mot où il en était. Personne ne commence une phrase par-dessus une lettre.
 *  4. Quand personne ne parle, la bulle devient une consigne écrite : on sait toujours quoi faire.
 */
export class Troupe {
  a: Record<Qui, Acteur>; calque = el("div", "troupe"); bulle = el("button", "bulle"); private corpsBulle = el("span", "dit"); private arabe = el("span", "arabe"); private pointe = el("span", "pointe"); private afaire = el("p", "consigne"); private quoi = "";
  plan: Plan = { l: 390, h: 760, large: false, scene: { x: 0, y: 50, c: 380 }, bulle: { y: 430, h: 90, l: 360 } };
  cadre: Cadre = "sortis"; parleur: Qui = "k"; repliques: Record<string, Replique> = {}; piste: Piste = { fichier: "", repliques: {} };
  private voix: Record<Qui, Parole | null> = { k: null, b: null }; private montree: Parole | null = null; private reaction: Promise<void> | null = null; private courant = -1; private doigt: Pt | null = null; private doigtA = 0; private finBulle: ReturnType<typeof setTimeout> | undefined;
  /** Aucune voix dans cette leçon : tout se lit dans les bulles, plus lentement qu'on ne parle, et la bouche reste au repos. */
  seLit = false;
  constructor(hote: HTMLElement) {
    this.a = { k: new Acteur("k", this), b: new Acteur("b", this) }; this.calque.append(this.a.k.racine, this.a.b.racine);
    this.bulle.type = "button"; this.bulle.hidden = true; this.bulle.setAttribute("aria-live", "polite"); this.arabe.lang = "ar"; this.bulle.append(this.corpsBulle, this.arabe, this.pointe); this.bulle.title = "Toucher pour passer"; this.afaire.hidden = true; this.afaire.setAttribute("aria-live", "polite");
    this.bulle.addEventListener("click", () => this.taire()); this.afaire.addEventListener("click", () => this.direConsigne()); hote.append(this.calque, this.afaire, this.bulle);
    const arret = chaque((t, dt) => this.pas(t, dt)), sourd = ecouterLecteur((reste) => this.laisser(reste)); this.fermer = () => { arret(); sourd(); clearTimeout(this.reprise); clearTimeout(this.finBulle); };
  }
  /** La leçon se ferme : plus rien ne tourne derrière. */
  fermer: () => void;
  private reprise: ReturnType<typeof setTimeout> | undefined; /** Les fins de phrase qui sonnent encore quand la suivante du même personnage est déjà lancée : la lettre les fait taire aussi. */ private queues = new Set<Lecture>(); /** Quand la dernière d'entre elles aura dit son dernier mot : la suite l'attend, même si une phrase prévue entre les deux ne s'est jamais dite. */ private finQueues = 0;
  /** Le lecteur dit une lettre, un mot, une parole : on se tait, et on reprend quand il a fini. */
  private laisser(reste: number) {
    clearTimeout(this.reprise); this.queues.forEach((l) => l.arreter(0, 0.05)); this.finQueues = 0; (['k', 'b'] as Qui[]).forEach((q) => {
      const P = this.voix[q]; if (!P) return; /* Un élève qui touche des lettres sans arrêt : au quatrième son, la phrase en attente est abandonnée, sinon l'histoire ne repartirait jamais. */ const assez = (P.coupee = (P.coupee ?? 0) + 1) > 3; if (P.l.attend && !assez) return; const t = P.l.temps(); if (P.genre === "aparte" || P.rendue || P.finMots - t < 0.3 || assez) { P.entre = null; this.joueCles(P); P.rendue = true; P.ok(); P.l.arreter(0, 0.05); return; }
      const mot = P.mots.reduce((a, [d]) => (d <= t + 0.02 ? d : a), P.de); P.l.suspendre(t < P.de ? P.de : Math.max(P.de, mot - 0.04)); this.a[q].parole = null; this.a[q].vers = "scene";
    });
    this.reprise = setTimeout(() => (['k', 'b'] as Qui[]).forEach((q) => { const P = this.voix[q]; if (!P?.l.attend) return; P.l.reprendre(); if (!P.entre) { this.a[q].parole = { m: P.m, l: P.l }; this.a[q].vers = "toi"; } }), reste * 1000);
  }
  /** Où se tient chacun, selon le cadre et selon qui parle. */
  placer(vite = false) {
    const { l, h: H, large, scene, bulle } = this.plan;
    (["k", "b"] as Qui[]).forEach((q) => {
      const a = this.a[q], cote = q === "k" ? -1 : 1, parle = q === this.parleur; let x: number, y: number, taille: number;
      if (large) {
        const marge = (l - scene.c) / 2; taille = Math.min(H * 0.7, marge * 1.42) * (parle ? 1 : 0.9); x = cote < 0 ? marge * 0.5 : l - marge * 0.5; y = H + taille * 0.03;
      } else {
        const place = H - bulle.y - bulle.h; taille = borne(place * 1.04, 120, l >= 700 ? 520 : 380) * (parle ? 1 : 0.85); const ecart = Math.min(l * 0.26, taille * 0.62); x = l / 2 + cote * ecart; y = H + taille * 0.07;
      }
      if (this.cadre === "sortis" || this.plan.sans || (this.cadre === "k-seule" && q === "b")) y = H + taille * 1.2;
      if (this.cadre === "k-seule" && q === "k" && !large) x = l / 2;
      if (this.cadre === "bas-loin") { taille *= 0.8; y = H + taille * 0.2; }
      if (this.cadre === "gros-b" || this.cadre === "gros-k") {
        if (this.cadre === `gros-${q}`) { taille = Math.min(H * 1.02, l * 1.85); x = l / 2; y = H + taille * 0.12; } else { y = H + taille * 1.2; }
      }
      a.racine.style.zIndex = parle ? "2" : "1";
      if (vite) { a.x.pose(x); a.y.pose(y); a.taille.pose(taille); } else { a.x.c = x; a.y.c = y; a.taille.c = taille; }
    });
    const gros = this.cadre.startsWith("gros");
    for (const e of [this.bulle, this.afaire]) { const b = e.style; b.maxWidth = `${bulle.l}px`; b.top = gros ? "auto" : `${bulle.y}px`; b.bottom = gros ? "max(26px, env(safe-area-inset-bottom))" : "auto"; b.height = gros || !bulle.h ? "auto" : `${bulle.h}px`; }
    this.bulle.classList.toggle("libre", gros);
  }
  mettre(c: Cadre) { this.cadre = c; this.placer(); }
  /** Le doigt de l'élève : les deux le suivent des yeux un moment. */
  suivre(p: Pt | null) { this.doigt = p; this.doigtA = maintenant(); }

  private touches: Record<Qui, number> = { k: 0, b: 0 };
  /** L'élève touche l'un d'eux, quand personne ne parle : Bilal sursaute, Khadija lève un sourcil. Sans un mot, pour ne pas couper la leçon. */
  toucher(p: Pt) {
    if (this.parle || this.recueilli) return; const q = (["b", "k"] as Qui[]).find((x) => { const a = this.a[x], t = a.tete(); return Math.hypot(p.x - t.x, p.y - t.y) < a.taille.x * 0.2; }); if (!q) return;
    const a = this.a[q], n = this.touches[q]++; a.visage(q === "b" ? ["surpris", "amuse", "gene", "complice"][n % 4] : ["interroge", "amuse", "complice"][n % 3]); a.sursaute(q === "b" ? 0.55 : 0.15); a.hocher(n % 2 ? -3.5 : 3.5); a.vers = "toi";
    setTimeout(() => { if (!this.parle && this.touches[q] === n + 1) { a.visage("tendre"); a.hocher(0); } }, 1300);
  }

  private recueilli = false;
  /** Pendant une récitation ou une parole religieuse : visages calmes, tête tranquille, les yeux sur la page. Personne ne plaisante. */
  recueillir(oui: boolean) { this.recueilli = oui; (["k", "b"] as Qui[]).forEach((q) => { const a = this.a[q]; a.visage(oui ? "serein" : "tendre"); a.hocher(0); a.vers = oui ? "scene" : "toi"; }); }

  /** Ce que l'élève doit faire maintenant, écrit à la place de la bulle dès que personne ne parle. `etiquette` : « À toi », sauf si on lui demande d'écouter. */
  consigne(t: string | null, etiquette = document.body.dataset.ton === "adulte" ? "À vous" : "À toi") { if (t !== this.quoi) { this.quoiA = maintenant(); this.quoiDite = false; } this.quoi = t ?? ""; if (t && !this.recueilli && !this.idConsigne(t)) avouerMuette(t); this.afaire.dataset.etiquette = etiquette; this.afaire.textContent = ""; if (enArabe()) this.afaire.dir = "rtl"; if (t) this.afaire.append(...jetons(this.phrase(t)).flatMap((m) => [el("span", "", m), " "])); this.voir(); }
  private quoiA = 0; private quoiDite = false; private calmeA = 0;
  private idConsigne(t: string) { return Object.values(this.repliques).find((r) => /^.c[tv]\d/.test(r.id) && (r.fr ?? r.texte) === t)?.id; }
  /** Une consigne dans la langue de la personne : celle que Khadija dit, sinon celle des boutons. */
  private phrase(t: string) { const id = this.idConsigne(t); return id ? this.repliques[id].texte : trad(t); }
  /**
   * Un enfant de six ans ne lit pas encore : quand personne ne parle et qu'il ne fait rien, Khadija dit la consigne qui est écrite, une fois. Elle
   * attend son tour comme toute voix : rien par-dessus une phrase, une lettre, une parole de la prière. Il la touche : elle la redit.
   */
  direConsigne() {
    const id = this.quoi && this.idConsigne(this.quoi), m = id ? this.piste.repliques[id] : undefined; if (!id || !m || this.voix.k || this.voix.b || this.reaction || this.auRepos || this.recueilli || lecteurReste()) return; this.quoiDite = true;
    const A = this.a.k, l = lire(this.piste.fichier, id, m.a, 0, m.d, 1, 0, [m.m[0][0], m.m[m.m.length - 1][1]]), { ok } = promesse(), P: Parole = { id, qui: "k", genre: "aparte", l, m, cles: [], mots: m.m, souffles: new Set(), points: new Set(), bouts: [], de: 0, finMots: m.m[m.m.length - 1][1], rendue: false, entre: null, ok, h: [] };
    this.voix.k = P; A.parole = { m, l }; A.vers = "toi"; void l.fin.then(() => { if (this.voix.k === P) this.voix.k = null; if (A.parole?.l === l) A.parole = null; });
  }
  private voir() { const c = !this.montree && this.bulle.hidden; this.afaire.hidden = !this.quoi || !c || this.cadre.startsWith("gros"); }

  /** Dit une réplique (ou un de ses morceaux). La promesse se tient juste avant la fin du dernier mot : la suite s'enchaîne comme dans la vie. */
  dire(etape: Etape, id: string, o: Dire = {}): Promise<void> {
    // L'étape s'est fermée pendant que cette phrase attendait son tour derrière une réaction : elle ne se dit pas dans la suivante.
    if (!etape.vivante) return etape.attend(new Promise<void>(() => {})); if (this.auRepos) return Promise.resolve();
    const genre = o.genre ?? "fil"; if (genre !== "reaction" && this.reaction) return etape.attend(this.reaction.then(() => this.dire(etape, id, o)));
    const r = this.repliques[id]; if (!r) { console.warn("réplique inconnue", id); return Promise.resolve(); }
    const js = jetons(r.texte), mesure = this.piste.repliques[id], /* Sans voix pour cette phrase, on laisse le temps de la lire. */ me = mesure ?? estime(r, this.seLit || !!this.piste.fichier), segs: [number, number][] = []; let d0 = 0;
    js.forEach((m, i) => { if (m === "|") { segs.push([d0, i]); d0 = i + 1; } }); segs.push([d0, js.length]);
    const [i0, i1] = o.seg != null ? segs[Math.min(o.seg, segs.length - 1)] : [0, js.length];
    const debut = o.seg != null && i0 > 0 ? Math.max(0, me.m[i0][0] - 0.06) : 0, fin = o.seg != null && i1 < js.length ? Math.min(me.d, (me.m[i1 - 1][1] + (me.m[i1 + 1]?.[0] ?? me.d)) / 2) : me.d;
    const q = r.qui, autre: Qui = q === "k" ? "b" : "k", A = this.a[q], B = this.a[autre], finMots = Math.min(fin, me.m[i1 - 1]?.[1] ?? fin), tete = Math.max(0, (me.m[i0]?.[0] ?? 0) - debut); let retard = 0;
    if (genre === "aparte" && (this.voix[q] || this.reaction || lecteurReste())) return Promise.resolve();
    // Une réplique qui s'achève va jusqu'au bout ; celle qu'on interrompt s'arrête à son prochain souffle ; et la suivante attend son dernier mot.
    for (const x of ["k", "b"] as Qui[]) { const P = this.voix[x]; if (!P) continue; const attend = P.rendue || P.genre === "aparte" || genre === "aparte"; if (!attend && o.tard !== undefined && this.coupure(P, 0.95) > o.tard) return Promise.resolve(); retard = Math.max(retard, (attend ? P.finMots - P.l.temps() : this.finirMot(x, genre === "reaction" ? 0.95 : 0.6)) + (r.vif ? 0.05 : genre === "reaction" ? 0.08 : 0.16) - tete); }
    retard = Math.max(0, retard, this.finQueues - maintenant() + 0.08 - tete, lecteurReste()); if (o.tard !== undefined && retard > o.tard) return Promise.resolve();
    const l = lire(mesure ? this.piste.fichier : "", id, me.a, debut, fin - debut, genre === "aparte" ? 0.8 : 1, retard, [me.m[i0]?.[0] ?? debut, finMots]), { p, ok } = promesse();
    const P: Parole = { id, qui: q, genre, l, m: me, cles: [], mots: [], souffles: new Set(), points: new Set(), bouts: [], de: debut, finMots, rendue: false, entre: null, ok, h: [] }; const avant = this.voix[q], vieux = avant?.l; if (avant && vieux && !vieux.attend && vieux.temps() >= avant.de) this.finQueues = Math.max(this.finQueues, maintenant() + avant.finMots - vieux.temps()); if (vieux) { this.queues.add(vieux); void vieux.fin.then(() => this.queues.delete(vieux)); } this.voix[q] = P;
    for (let i = i0; i < i1; i++) if (js[i] !== "|") { if (/[.,;:!?…»،؛؟]$/.test(js[i])) P.souffles.add(P.mots.length); if (/[.!?…؟](\u00a0?[»”])?$/.test(js[i])) P.points.add(P.mots.length); P.mots.push(me.m[i] ?? [0, 0]); }
    const quandEllePart = (f: () => void) => { if (retard < 0.05) f(); else P.entre = f; };
    // Le jeu : visages, mains, regards, calés sur les mots.
    const quand = (mot: string, n = 0) => { const c = nu(mot); let k = 0; if (r.fr) { const i = enFrancais(r.fr, js, c, n, o.seg, i0, i1); return i < 0 ? debut : Math.max(debut, (me.m[i]?.[0] ?? 0) - 0.1); } for (let i = i0; i < i1; i++) if (nu(js[i]).startsWith(c) && k++ === n) return Math.max(debut, (me.m[i]?.[0] ?? 0) - 0.1); return debut; };
    const cles: Cle[] = [], lis = (x: string, f: (v: string) => void) => x.split(" ").forEach((y) => { const i = y.lastIndexOf(":"); if (i < 0) cles.push([debut - 0.02, () => f(y)]); else cles.push([quand(y.slice(0, i)), () => f(y.slice(i + 1))]); });
    lis(r.s ?? "tendre", (v) => A.visage(v)); if (r.g) lis(r.g, (v) => A.mains(v === "rien" ? null : (v as NomGeste)));
    if (genre === "aparte") {
      quandEllePart(() => { A.parole = { m: me, l }; A.murmure.textContent = r.texte; A.murmure.hidden = false; A.hocher(-3); });
      void l.fin.then(() => { if (this.voix[q] === P) this.voix[q] = null; if (A.parole?.l === l) A.parole = null; A.mains(null); A.hocher(0); P.h.push(setTimeout(() => { if (A.murmure.textContent === r.texte) A.murmure.hidden = true; }, 420)); ok(); });
      P.cles = cles.sort((x, y) => x[0] - y[0]); etape.apres(() => { l.arreter(); A.murmure.hidden = true; }); return etape.attend(p);
    }
    this.parleur = q; clearTimeout(this.finBulle);
    lis(r.e ?? "tendre", (v) => { if (!this.voix[autre]) B.visage(v); }); if (r.ge) lis(r.ge, (v) => B.mains(v === "rien" ? null : (v as NomGeste)));
    const dernier = me.m[i1 - 1]?.[0] ?? 0; cles.push([dernier, () => { A.hocher(Math.random() < 0.5 ? 2.5 : -2.5); B.vers = o.ecouteVers ?? "toi"; }]);
    for (const m in o.surMot ?? {}) { const [w, n] = m.split("#"); cles.push([w === "fin" ? finMots - 0.16 : quand(w, Number(n ?? 0)), o.surMot![m]]); }
    P.cles = cles.sort((x, y) => x[0] - y[0]);
    // La bulle : tous les mots, celui qui est dit sur une puce. Elle arrive avec la voix, pas avant.
    quandEllePart(() => {
      this.montree = P; this.courant = -1; this.placer(); A.parole = { m: me, l }; if (!r.g) A.mains(null); if (!r.ge) B.mains(null); A.ecouter(false); B.ecouter(true); A.vers = o.vers ?? "toi"; B.vers = o.ecouteVers ?? "autre"; A.pencher(0.2); B.pencher(0.5);
      this.corpsBulle.textContent = ""; if (enArabe()) this.corpsBulle.dir = "rtl"; for (let i = i0; i < i1; i++) { if (js[i] === "|") continue; const s = el("span", "mot", js[i]); this.corpsBulle.append(s, " "); P.bouts.push(s); }
      this.arabe.textContent = r.ar ?? ""; this.arabe.hidden = !r.ar; this.arabe.classList.toggle("courant", /\s/.test(r.ar ?? "") && !/[\u0671\u06e1]/.test(r.ar ?? "")); // une parole qui n'est pas du Coran : l'écriture courante
      this.bulle.hidden = false; this.bulle.style.fontSize = ""; this.bulle.dataset.qui = q;
      // Une phrase plus longue que sa place (une autre langue, l'arabe dessous) : un peu plus petite, jamais coupée.
      if (this.bulle.style.height !== "auto") { const f = parseFloat(getComputedStyle(this.bulle).fontSize); for (const k of [0.94, 0.88, 0.82, 0.76]) { if (this.corpsBulle.offsetHeight + (this.arabe.hidden ? 0 : this.arabe.offsetHeight + 2) <= this.bulle.clientHeight - 6) break; this.bulle.style.fontSize = `${(f * k).toFixed(1)}px`; } } this.bulle.classList.remove("entre"); void this.bulle.offsetWidth; this.bulle.classList.add("entre"); this.voir();
    });
    // La suite peut commencer un souffle avant la fin du dernier mot (voir `pas`) ; la voix, elle, finit tranquillement.
    void l.fin.then(() => { this.finir(P); });
    if (genre === "reaction") { const moi = l.fin.then(() => {}); this.reaction = moi; void moi.then(() => { if (this.reaction === moi) this.reaction = null; }); }
    etape.apres(() => this.lacher(P)); return etape.attend(p);
  }
  private joueCles(P: Parole) { const c = P.cles; P.cles = []; c.forEach((x) => x[1]()); }
  private finir(P: Parole) {
    P.h.forEach(clearTimeout); this.joueCles(P); P.rendue = true; P.ok(); const A = this.a[P.qui]; if (this.voix[P.qui] === P) this.voix[P.qui] = null; if (A.parole?.l === P.l) { A.parole = null; A.mains(null); }
    if (this.montree === P) { P.bouts.forEach((m) => m.classList.remove("dit", "avant")); this.montree = null; clearTimeout(this.finBulle); this.finBulle = setTimeout(() => { if (!this.montree) { this.bulle.hidden = true; this.voir(); } }, this.quoi ? 520 : 900); }
  }
  /** Dans combien de temps cette voix peut se taire sans casser sa phrase : à la prochaine virgule si elle vient avant `max` secondes, sinon à la fin du mot. */
  private coupure(P: Parole, max: number, entiere = true): number {
    const t = P.l.temps(), k = P.mots.findIndex(([, b]) => b > t - 0.02); if (P.l.attend || t < P.de || k < 0) return 0;
    if (entiere) for (let i = k; i < P.mots.length && P.mots[i][1] - t <= PHRASE; i++) if (P.points.has(i) || i === P.mots.length - 1) return Math.max(0, P.mots[i][1] - t) + 0.02;
    for (let i = k; i < P.mots.length && P.mots[i][1] - t <= max; i++) if (P.souffles.has(i) || i === P.mots.length - 1) return Math.max(0, P.mots[i][1] - t) + 0.02;
    const [a, b] = P.mots[k]; return t >= a - 0.03 && b - t <= 0.45 ? Math.max(0, b - t) + 0.02 : 0;
  }
  /** Fait taire une voix en douceur. Rend le temps qui reste avant le silence. */
  private finirMot(q: Qui, max: number, entiere = true): number {
    const P = this.voix[q]; if (!P) return 0; const reste = this.coupure(P, max, entiere), fondu = reste ? 0.05 : 0.11;
    P.h.forEach(clearTimeout); P.entre = null; this.joueCles(P); P.rendue = true; P.ok(); P.finMots = Math.min(P.finMots, P.l.temps() + reste); P.l.arreter(reste, fondu); return reste + fondu;
  }
  /** L'étape se ferme : la voix s'arrête avec elle, sans attendre. */
  private lacher(P: Parole) { if (this.voix[P.qui] === P && !P.rendue) { P.h.forEach(clearTimeout); P.cles = []; P.l.arreter(0, 0.07); this.finir(P); } }
  /** Coupe la parole (l'élève a déjà répondu, ou il passe). Les évènements attendus sur un mot ont lieu quand même. */
  taire() { (["k", "b"] as Qui[]).forEach((q) => this.finirMot(q, 0.45, false)); }
  /** Celui qui parle finit sa phrase ; la leçon, elle, n'attend plus. */
  conclure() { (["k", "b"] as Qui[]).forEach((q) => this.finirMot(q, 0.95)); }
  /** Attend que personne ne parle. Faux si cela dure plus de `max` secondes : ce qu'on voulait dire n'a plus de sens. */
  async silence(e: Etape, max = 3): Promise<boolean> { const t0 = maintenant(); while (this.parle || this.reaction || lecteurReste() > 0) { if (maintenant() - t0 > max) return false; await e.pause(0.07); } return true; }
  get parle() { return (["k", "b"] as Qui[]).some((q) => this.voix[q] && !this.voix[q]!.rendue && this.voix[q]!.genre !== "aparte"); }
  get repond() { return !!this.reaction; }
  cacher() { clearTimeout(this.finBulle); this.montree = null; this.bulle.hidden = true; this.voir(); }
  private auRepos = false;
  /** L'étape est finie et ses boutons sont là : celui qui parle finit sa phrase, sans bulle, et personne n'en commence une autre par-dessus. */
  repos(oui: boolean) { this.auRepos = oui; if (!oui) return; (["k", "b"] as Qui[]).forEach((q) => { if (this.voix[q]?.entre) this.finirMot(q, 0); }); this.cacher(); }

  private pas(t: number, dt: number) {
    if (this.parle || this.reaction || lecteurReste() || this.afaire.hidden) this.calmeA = t; else if (this.quoi && !this.quoiDite && t - Math.max(this.calmeA, this.quoiA, this.doigtA) > (document.body.dataset.ton === "enfant" ? 2.2 : 6)) this.direConsigne();
    (["k", "b"] as Qui[]).forEach((q) => { const P = this.voix[q]; if (!P || P.l.attend) return; const tp = P.l.temps(); if (P.entre && tp >= P.de - 0.02) { const f = P.entre; P.entre = null; f(); } while (P.cles.length && P.cles[0][0] <= tp) P.cles.shift()![1](); if (!P.rendue && P.genre !== "aparte" && tp >= P.finMots - 0.14) { this.joueCles(P); P.rendue = true; P.ok(); } });
    const M = this.montree; if (M && M.bouts.length) { const tp = M.l.temps(); let i = -1; for (let k = 0; k < M.mots.length; k++) if (M.mots[k][0] - 0.05 <= tp) i = k; if (i !== this.courant) { this.courant = i; M.bouts.forEach((m, k) => { m.classList.toggle("dit", k === i); m.classList.toggle("avant", k > i); }); } }
    // La pointe de la bulle vise celui qui parle.
    if (!this.bulle.hidden && !this.cadre.startsWith("gros") && !this.plan.large) { const r = this.bulle.getBoundingClientRect(), x = this.a[this.parleur].x.x; this.pointe.style.left = `${borne(x - r.left, 26, r.width - 26).toFixed(1)}px`; }
    if (this.doigt && t - this.doigtA < 1.1) { (["k", "b"] as Qui[]).forEach((q) => { if (this.voix[q]?.genre !== "fil" || t - this.doigtA < 0.5) this.a[q].vers = this.doigt!; }); }
    else if (this.doigt) { this.doigt = null; (["k", "b"] as Qui[]).forEach((q) => (this.a[q].vers = "toi")); }
    this.a.k.pas(t, dt); this.a.b.pas(t, dt);
  }
}
/**
 * Le mot sur lequel un geste est calé est un mot français. Dans une autre langue, le geste arrive au même moment de la phrase : même part des lettres déjà dites.
 * Rend la place du mot dans `js`, ou -1 quand le mot français n'y est pas.
 */
const enFrancais = (fr: string, js: string[], c: string, n: number, seg: number | undefined, i0: number, i1: number): number => {
  const F = fr.split("|").map((x) => jetons(x.trim())), T = seg != null ? F[Math.min(seg, F.length - 1)] : F.flat(), long = (x: string) => x.replace(/[\u064b-\u0652\u0670.,;:!?…«»،؛؟\u00a0]/g, "").length + 1; let k = 0; const i = T.findIndex((m) => nu(m).startsWith(c) && k++ === n); if (i < 0) return -1;
  const part = T.slice(0, i).reduce((a, x) => a + long(x), 0) / T.reduce((a, x) => a + long(x), 0), J = js.slice(i0, i1).map((x) => (x === "|" ? 0 : long(x))), tout = J.reduce((a, b) => a + b, 0); let fait = 0;
  for (let j = 0; j < J.length; j++) { if (J[j] && fait + J[j] / 2 >= part * tout) return i0 + j; fait += J[j]; } return i1 - 1;
};
/** Sans mesure (voix pas encore prêtes) : un rythme estimé, pour que la leçon marche en silence. */
const estime = (r: Replique, seLit = false): Mesure => {
  const js = jetons(r.texte), k = seLit ? { enfant: 1.7, adolescent: 1.25, adulte: 1.1 }[document.body.dataset.ton ?? ""] ?? 1.25 : 1; let t = 0.05; const m: [number, number][] = js.map((x) => { const d = x === "|" ? 0 : (0.16 + x.replace(/[\u064b-\u0652\u0670]/g, "").length * 0.045) * k, a = t; t += d; return [a, t]; }); if (seLit) t += 0.5;
  const n = Math.ceil(t * 30) + 4; return { a: 0, d: t + 0.15, m, l: seLit ? "X".repeat(n) : Array.from({ length: n }, (_, i) => "XEASO"[i % 5]).join(""), f: (seLit ? "0" : "6").repeat(n) };
};
