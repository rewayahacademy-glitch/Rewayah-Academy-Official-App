/**
 * Le moteur de la deuxième série (22/12/2026) : un ou deux présentateurs, chacun dans son arche ; bulles, grand texte et
 * sous-titres français avec l'anglais dessous ; illustrations ; fin officielle. Règles : LISEZ-MOI.md du dossier.
 *
 * Une vidéo donne : ses textes (`textes/`), ses mesures (`mesures/`), et pour chaque phrase un `Jeu` : le cadre, ce que
 * font les visages et les mains, et où va le texte. Le moteur enchaîne tout avec des ressorts, sans coupure ni fondu.
 */
import React, { createContext, useContext } from "react";
import { AbsoluteFill, Audio, getStaticFiles, Img, Sequence, staticFile, useCurrentFrame } from "remotion";
import { Icone } from "../../composants/ecrans/Icone";
import { EXPRESSIONS } from "../../composants/Ustadh";
import type { NomExpression, Visage } from "../../composants/Ustadh";
import { borne, C, FORMAT, P, rgba } from "../../marque/jetons";
import { s } from "../commun";
import { Bab, THEME } from "../serie/moteur";
import { Acteur } from "./Acteur";
import bruits from "./bruits.json";
import sources from "./sources.json";
import { DOUX, glisse, Moteur, Mot, mix, piste, REBOND, Ressort, ressort, VIF } from "./temps";
import type { Etat, NomGeste, Qui } from "./types";

export * from "./temps";
export { Bab, THEME };

export const ARCHE: Record<Qui, string> = { b: "#6538E4", k: "#C9AEFF" };
export const NOM: Record<Qui, string> = { b: "Sayyid Bilal", k: "Sayyida Khadija" };
export const SOL = 1400;
const BASE = 1500;

// ---------- Les cadres ----------
/**
 * gros : un seul visage, très près, le texte au-dessus. duo : les deux, celui qui parle plus grand, une bulle au-dessus.
 * moyen : un seul, debout sur le sol. bas : petits, sous une illustration (seul : à gauche ou à droite avec `cote`).
 * sortis : personne (fin, ou parole religieuse seule à l'écran).
 */
export type Cadre = "gros" | "duo" | "moyen" | "bas" | "sortis";
/** Le déplacement des présentateurs : vif, presque sans rebond. */
const POSE: Ressort = { vitesse: 17, amorti: 0.92 };
type Place = { x: number; y: number; taille: number; base: number; montre: number };
const LOIN = 2100;
/** `parle` : personne quand la voix se tait ; les deux ont alors la même taille. */
const place = (cadre: Cadre, q: Qui, parle: Qui | null, seul: boolean, cote: "g" | "d"): Place => {
  const dehors = (taille: number): Place => ({ x: q === "k" ? 250 : 830, y: LOIN + taille, taille, base: LOIN, montre: 0 });
  if (cadre === "sortis") return dehors(700);
  if (cadre === "gros") return q === parle ? { x: 540, y: 2205, taille: 1500, base: LOIN, montre: 1 } : { ...dehors(760), x: q === "k" ? -260 : 1340 };
  if (cadre === "moyen") return q === parle ? { x: 540, y: BASE + 24, taille: 860, base: BASE, montre: 1 } : dehors(760);
  if (cadre === "duo") {
    const grand = q === parle;
    const taille = grand ? 850 : 740;
    return { x: q === "k" ? (grand ? 290 : 256) : grand ? 790 : 824, y: BASE + 22, taille, base: BASE, montre: 1 };
  }
  // bas
  if (seul) return q === parle ? { x: cote === "g" ? 260 : 820, y: 2040, taille: 760, base: LOIN, montre: 1 } : dehors(700);
  const taille = q === parle ? 680 : 590;
  return { x: q === "k" ? 232 : 848, y: 1966, taille, base: LOIN, montre: 1 };
};

// ---------- Le jeu des acteurs ----------
type Cle<T> = [string | 0, T];
export type Role = {
  visages?: Cle<NomExpression>[];
  /** -1 vers la gauche de l'image, 0 la caméra, 1 vers la droite. Par défaut : vers l'autre en duo, vers l'image en bas, la caméra sinon. */
  lacet?: Cle<number>[];
  tangage?: Cle<number>[];
  roulis?: Cle<number>[];
  /** Le buste se penche vers l'autre (1) ou s'en éloigne (-1). Par défaut, en duo : celui qui écoute se penche un peu. */
  elan?: Cle<number>[];
  geste?: [string | 0, NomGeste | null, { x: number; y: number }?][];
};
export type Texte = "bulle" | "titre" | "sous" | "aucun";
export type Jeu = {
  cadre: Cadre; cote?: "g" | "d"; b?: Role; k?: Role;
  /** Où va le texte ; par défaut : bulle en duo, titre en gros et en moyen, sous-titres ailleurs. */
  texte?: Texte;
  /** Mots posés sur une puce dans un titre. */
  accent?: string[];
  /** Taille du titre (px). */
  taille?: number;
};

const instantDe = (m: Moteur, id: string, w: string | 0) => (w === 0 ? m.debutPlan(id) : m.quand(id, w) - 0.12);

/** Toutes les clés d'une valeur, dans l'ordre du temps. */
const cles = (m: Moteur, jeux: Record<string, Jeu>, q: Qui, lit: (r: Role | undefined, j: Jeu, id: string) => Cle<number>[]): [number, number][] =>
  m.IDS.flatMap((id) => lit(jeux[id]?.[q], jeux[id], id).map(([w, v]) => [instantDe(m, id, w), v] as [number, number])).sort((x, y) => x[0] - y[0]);

const etatDe = (m: Moteur, jeux: Record<string, Jeu>, q: Qui, seul: boolean, t: number): (Etat & Place) | null => {
  // On descend un peu avant la phrase suivante ; on ne monte qu'une fois les sous-titres partis.
  const places = m.IDS.map((id, i) => {
    const monte = i > 0 && jeux[m.IDS[i - 1]].cadre === "bas" && jeux[id].cadre !== "bas";
    return { a: m.debutPlan(id) - (monte ? 0.03 : 0.16), p: place(jeux[id].cadre, q, m.ligne(id).muet && !seul ? null : m.ligne(id).qui, seul, jeux[id].cote ?? "g") };
  });
  const val = (c: keyof Place, r: Ressort) => piste(places.map(({ a, p }) => [a, p[c]]), t, r);
  const montre = val("montre", DOUX);
  if (montre < 0.004) return null;
  const haut = val("y", POSE), grandeur = val("taille", POSE);
  const versAutre = q === "k" ? 0.55 : -0.55;
  const role = (k: "lacet" | "tangage" | "roulis" | "elan", defaut: (j: Jeu, id: string) => number) =>
    piste(cles(m, jeux, q, (r, j, id) => r?.[k] ?? [[0, defaut(j, id)]]), t, k === "lacet" ? { vitesse: 12, amorti: 0.85 } : k === "elan" ? { vitesse: 8, amorti: 1 } : DOUX);
  const lacet = role("lacet", (j, id) => {
    const parle = m.ligne(id).qui === q;
    if (j.cadre === "gros" || j.cadre === "moyen") return 0;
    if (j.cadre === "duo") return parle ? versAutre * 0.7 : versAutre;
    if (seul) return (j.cote ?? "g") === "g" ? 0.45 : -0.45;
    return parle ? 0 : versAutre * 0.8;
  });
  const parleIci = (id: string) => m.ligne(id).qui === q && !m.ligne(id).muet;
  // Deux personnes qui s'écoutent se penchent l'une vers l'autre (4 degrés au plus : personne ne sort de son arche).
  const penche = seul ? 0 : role("elan", (j, id) => (j.cadre === "duo" ? (parleIci(id) ? 0.3 : 0.6) : 0)) * (q === "k" ? 4 : -4);
  const ecoute = piste(m.IDS.map((id) => [m.debutPlan(id), parleIci(id) ? 0 : 1]), t, DOUX);
  // Le visage : chaque réglage est une piste à part.
  const vis = m.IDS.flatMap((id) => (jeux[id][q]?.visages ?? [[0, parleIci(id) ? "neutre" : "neutre"] as Cle<NomExpression>]).map(([w, v]) => [instantDe(m, id, w), EXPRESSIONS[v]] as [number, Visage])).sort((x, y) => x[0] - y[0]);
  const visage = {} as Visage;
  (Object.keys(vis[0][1]) as (keyof Visage)[]).forEach((c) => { visage[c] = piste(vis.map(([a, v]) => [a, v[c]]), t, { vitesse: 15, amorti: 0.9 }); });
  // Le geste en cours : il monte, il tient, il redescend.
  const gs = m.IDS.flatMap((id) => (jeux[id][q]?.geste ?? [[0, null]]).map(([w, nom, cible]) => ({ a: instantDe(m, id, w) - 0.12, nom, cible }))).sort((x, y) => x.a - y.a);
  let geste: Etat["geste"];
  gs.forEach((g, i) => {
    if (!g.nom || t < g.a) return;
    const suivant = gs.slice(i + 1).find((x) => x.nom !== g.nom || x.cible?.x !== g.cible?.x || x.cible?.y !== g.cible?.y);
    const k = ressort(t, g.a, { vitesse: 14, amorti: 0.82 }) - (suivant ? ressort(t, suivant.a, { vitesse: 17, amorti: 1 }) : 0);
    if (k > 0.01) geste = { nom: g.nom, k: Math.max(0, k), cible: g.cible };
  });
  const bouche = m.boucheDe(q, t), force = m.forceDe(q, t);
  return {
    qui: q, x: val("x", POSE), y: haut, taille: grandeur, base: Math.min(val("base", POSE), haut - 0.026 * grandeur), montre, t: t + (q === "k" ? 40 : 0),
    lacet, tangage: role("tangage", () => 0), roulis: role("roulis", () => 0), regard: { x: lacet * 0.25, y: 0 }, visage, bouche, force, ecoute, geste, penche,
  };
};

/** L'arche d'un présentateur, avec son trait lilas ; `base` : le bas de l'arche. */
const Arche: React.FC<{ e: Etat & Place; cote: 1 | -1 }> = ({ e, cote }) => {
  const k = e.taille / 760, r = 235 * k, haut = e.y - 750 * k, arc = r + 34 * k;
  const [d0, d1] = cote > 0 ? [-1.35, -0.35] : [-2.79, -1.79];
  return (
    <svg style={{ position: "absolute", left: 0, top: 0 }} width={1080} height={1920}>
      <path d={`M ${e.x - r} ${e.base} L ${e.x - r} ${haut + r} A ${r} ${r} 0 0 1 ${e.x + r} ${haut + r} L ${e.x + r} ${e.base} Z`} fill={ARCHE[e.qui]} />
      <path d={`M ${e.x + arc * Math.cos(d0)} ${haut + r + arc * Math.sin(d0)} A ${arc} ${arc} 0 0 1 ${e.x + arc * Math.cos(d1)} ${haut + r + arc * Math.sin(d1)}`}
        fill="none" stroke={C.lilas} strokeWidth={Math.max(6, 12 * k)} strokeLinecap="round" />
    </svg>
  );
};

const Presentateurs: React.FC<{ etats: (Etat & Place)[]; seul: boolean; nomsJusqua: number; t: number }> = ({ etats, seul, nomsJusqua, t }) => (
  <>
    {etats.map((e) => {
      const k = e.taille / 760, r = 235 * k, haut = e.y - 750 * k;
      // Dans une fenêtre (duo, moyen), le corps reste dans l'arche ; sinon il n'est coupé qu'en bas.
      const fenetre = borne((LOIN - e.base) / 500);
      const g = e.x - r - (1 - fenetre) * 1500, d = e.x + r + (1 - fenetre) * 1500;
      // En mouvement, la coupe passe au-dessus de la tête ; posé, elle suit l'arrondi de l'arche.
      const pose = fenetre > 0.98, yh = pose ? haut + r : haut - 60 - (1 - fenetre) * 1500;
      const coupe = `M ${g} ${e.base} L ${g} ${yh} ${pose ? `A ${r} ${r} 0 0 1 ${d} ${yh}` : `L ${d} ${yh}`} L ${d} ${e.base} Z`;
      return (
        <React.Fragment key={e.qui}>
          <Arche e={e} cote={seul ? 1 : e.qui === "k" ? -1 : 1} />
          <div style={{ position: "absolute", inset: 0, clipPath: `path("${coupe}")` }}><Acteur {...e} /></div>
          {/* Le nom, sur le seuil de l'arche. */}
          <div style={{ position: "absolute", left: e.x - 260, width: 520, top: e.base + 16, textAlign: "center", fontFamily: P.titre, fontWeight: 700, fontSize: 30, color: C.blanc, opacity: 0.92 * borne((LOIN - e.base) / 500) }}>
            {NOM[e.qui]}{seul && t < nomsJusqua ? " · Rewayah Academy" : ""}
          </div>
        </React.Fragment>
      );
    })}
  </>
);

// ---------- Le texte ----------
/** Petits mots qu'on ne laisse pas seuls en fin de ligne. */
const LIANT = new Set("le la les l' de du des d' un une et ou à au aux en qui que qu' ne se ce sa son ses vous nous il elle on avec sans par pour dans sur est a plus".split(" "));
/** Coupe une phrase en morceaux lisibles d'un coup d'œil : de longueurs proches, jamais un mot seul, jamais après un petit mot. */
const groupes = (mots: Mot[], max: number): Mot[][] => {
  const parPhrase: Mot[][] = [[]];
  for (const w of mots) {
    const g = parPhrase[parPhrase.length - 1];
    if (g.length && /[.?!:…]$/.test(g[g.length - 1].m)) parPhrase.push([w]);
    else g.push(w);
  }
  const long = (g: Mot[]) => g.reduce((n, x) => n + x.m.length + 1, -1);
  return parPhrase.flatMap((g) => {
    const n = Math.ceil(long(g) / max);
    if (n <= 1) return [g];
    const but = long(g) / n;
    // Le meilleur découpage en n morceaux (peu de mots : on essaie tout, de gauche à droite).
    const memo = new Map<string, { cout: number; coupes: number[] }>();
    const meilleur = (de: number, reste: number): { cout: number; coupes: number[] } => {
      const cle = `${de}/${reste}`;
      const deja = memo.get(cle);
      if (deja) return deja;
      let r = { cout: Infinity, coupes: [] as number[] };
      if (reste === 1) { const l = long(g.slice(de)); r = { cout: (l - but) ** 2 + (l > max ? 4000 : 0), coupes: [] }; }
      else for (let i = de + 1; i <= g.length - reste + 1; i++) {
        const l = long(g.slice(de, i)), mot = g[i - 1].m.toLowerCase();
        const c = (l - but) ** 2 + (l > max ? 4000 : 0) + (LIANT.has(mot) ? 260 : 0) - (/,$/.test(mot) ? 160 : 0);
        const s2 = meilleur(i, reste - 1);
        if (c + s2.cout < r.cout) r = { cout: c + s2.cout, coupes: [i, ...s2.coupes] };
      }
      memo.set(cle, r);
      return r;
    };
    const { coupes } = meilleur(0, n);
    return [0, ...coupes].map((d, i) => g.slice(d, coupes[i] ?? g.length));
  });
};
const phrases = (t: string) => t.match(/[^.?!…]+[.?!…]+["»”]*(?:\s|$)|[^.?!…]+$/g)?.map((x) => x.trim()).filter(Boolean) ?? [t];
/** L'anglais qui va avec l'instant `t` : phrase par phrase quand il y en a autant qu'en français, sinon tout. */
const anglaisDe = (m: Moteur, id: string, t: number) => {
  const l = m.ligne(id);
  const fr = phrases(l.texte.replace(/rewayahacademy\.com/g, "rewayahacademy·com")), en = phrases(l.en.replace(/rewayahacademy\.com/g, "rewayahacademy·com"));
  if (fr.length !== en.length || l.en.length < 46) return l.en;
  const mots = m.motsDe(id);
  let n = 0, i = 0;
  for (let k = 0; k < fr.length; k++) {
    const nb = fr[k].replace(/ ([?!:;»…])/g, "$1").split(" ").length;
    if (t >= (mots[n]?.a ?? 0) - 0.12) i = k;
    n += nb;
  }
  return en[i].replace("·", ".");
};

/** Les mots, qui arrivent quand ils sont dits ; le mot dit est sur une puce. */
export const Mots: React.FC<{ mots: Mot[]; t: number; clair?: boolean; accent?: string[]; attente?: number }> = ({ mots, t, clair, accent = [], attente = 0.34 }) => (
  <>
    {mots.map((w, i) => {
      const e = ressort(t, w.a - 0.07, VIF);
      const fin = i + 1 < mots.length ? mots[i + 1].a : w.b + 0.12;
      const actuel = !w.tu && t >= w.a - 0.05 ? 1 - glisse(t, fin - 0.03, fin + 0.09) : 0;
      const fort = accent.some((x) => w.m.toLowerCase().startsWith(x.toLowerCase()));
      const suite = fort && !!mots[i + 1] && accent.some((x) => mots[i + 1].m.toLowerCase().startsWith(x.toLowerCase())) && t > mots[i + 1].a - 0.05;
      const puce = Math.max(actuel, fort && t > w.a - 0.05 ? 1 : 0);
      const encre = clair ? C.encre : C.blanc;
      return (
        <span key={i} style={{ position: "relative", display: "inline-block", marginRight: "0.24em", opacity: mix(attente, 1, borne(e)), transform: `translateY(${(1 - e) * 0.1}em)`, color: encre, whiteSpace: "nowrap" }}>
          <span style={{ position: "absolute", left: "-0.13em", right: suite ? "-0.42em" : "-0.13em", top: "0.06em", bottom: "0.0em", borderRadius: "0.18em", backgroundColor: clair ? C.violet : C.lilas, opacity: puce, transform: `scale(${0.86 + 0.14 * puce})` }} />
          <span style={{ position: "relative", color: puce > 0.5 ? (clair ? C.blanc : C.encre) : encre, fontFamily: w.m.includes("ﷺ") ? P.arabe : undefined }}>{w.m}</span>
        </span>
      );
    })}
  </>
);

const Anglais: React.FC<{ texte: string; couleur: string; taille?: number; style?: React.CSSProperties }> = ({ texte, couleur, taille = 35, style }) => (
  <div style={{ fontFamily: P.texte, fontWeight: 600, fontSize: taille, lineHeight: 1.24, color: couleur, textWrap: "balance", ...style } as React.CSSProperties}>
    {texte.split("ﷺ").map((x, i) => <React.Fragment key={i}>{i > 0 && <span style={{ fontFamily: P.arabe }}>ﷺ</span>}{x}</React.Fragment>)}
  </div>
);

const tailleSelon = (texte: string, tailles: [number, number][]) => (tailles.find(([n]) => texte.length <= n) ?? tailles[tailles.length - 1])[1];

/** La bulle de celui qui parle : sa couleur, sa pointe tournée vers lui. */
const Bulle: React.FC<{ m: Moteur; id: string; t: number; x: number; haut: number }> = ({ m, id, t, x, haut }) => {
  const l = m.ligne(id), k = l.qui === "k";
  const a = m.debutPlan(id) + 0.02, fin = m.finPlan(id);
  const e = ressort(t, a, REBOND), so = glisse(t, fin - 0.1, fin + 0.06);
  if (t < a || so >= 1) return null;
  const fond = k ? C.lilas : THEME.sol;
  const taille = tailleSelon(l.texte, [[26, 86], [48, 72], [76, 62], [94, 54], [999, 46]]);
  const gauche = k ? 56 : undefined, droite = k ? undefined : 56;
  const bas = 1920 - haut + 26;
  return (
    <div style={{ position: "absolute", left: 0, right: 0, top: 0, bottom: 0, transformOrigin: `${x}px ${haut}px`, transform: `scale(${mix(0.55, 1, e) * (1 - 0.12 * so)})`, opacity: borne(e * 2.2) * (1 - so) }}>
      <svg style={{ position: "absolute", left: 0, top: 0 }} width={1080} height={1920}>
        <path d={`M ${x - 34} ${haut - 40} L ${x + (k ? -6 : 6)} ${haut + 12} L ${x + 34} ${haut - 40} Z`} fill={fond} stroke={fond} strokeWidth={10} strokeLinejoin="round" />
      </svg>
      <div style={{ position: "absolute", left: gauche, right: droite, bottom: bas, maxWidth: 940, minWidth: 420, padding: "28px 42px 28px", borderRadius: 52, backgroundColor: fond }}>
        <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: taille, lineHeight: 1.12, letterSpacing: -taille * 0.022, textWrap: "balance" } as React.CSSProperties}>
          <Mots mots={m.motsDe(id)} t={t} clair={k} />
        </div>
        <Anglais texte={anglaisDe(m, id, t)} couleur={k ? rgba(C.encre, 0.74) : rgba(C.blanc, 0.82)} style={{ marginTop: 14 }} />
      </div>
    </div>
  );
};

/** Le grand texte d'un gros plan : posé au-dessus du visage, jamais recouvert. */
const Titre: React.FC<{ m: Moteur; id: string; t: number; j: Jeu }> = ({ m, id, t, j }) => {
  const fin = m.finPlan(id), a = m.debutPlan(id);
  const so = glisse(t, fin - 0.12, fin + 0.05);
  if (so >= 1 || t < a) return null;
  const gs = groupes(m.motsDe(id), 58);
  const i = Math.max(0, gs.findIndex((_, n) => t < (gs[n + 1] ? gs[n + 1][0].a - 0.1 : Infinity)));
  const taille = j.taille ?? tailleSelon(gs[i].map((w) => w.m).join(" "), [[20, 128], [34, 108], [48, 92], [999, 78]]);
  return (
    <div style={{ position: "absolute", left: 56, right: 56, top: 262, height: 388, display: "flex", flexDirection: "column", justifyContent: "center", opacity: 1 - so, transform: `translateY(${-so * 30}px)` }}>
      <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: taille, lineHeight: 1.08, letterSpacing: -taille * 0.03, textWrap: "balance", textAlign: "center" } as React.CSSProperties}>
        <Mots mots={gs[i]} t={t} accent={j.accent} attente={id === m.IDS[0] ? 1 : 0.34} />
      </div>
      <Anglais texte={anglaisDe(m, id, t)} couleur={rgba(C.blanc, 0.9)} taille={38} style={{ marginTop: 18, textAlign: "center" }} />
    </div>
  );
};

/** `reste` : la phrase suivante est aussi en sous-titres ; sinon ils partent avant que les présentateurs montent. */
const SousTitres: React.FC<{ m: Moteur; id: string; t: number; reste: boolean }> = ({ m, id, t, reste }) => {
  const premiere = id === m.IDS[0], fin = m.finVoix(id) + 0.12, a = premiere ? -1 : m.DEBUT[id] - 0.06, part = reste ? 0 : glisse(t, m.finPlan(id) - 0.13, m.finPlan(id));
  if (t < a || t > Math.max(fin, m.finPlan(id)) || part >= 1) return null;
  const gs = groupes(m.motsDe(id), 44);
  const i = Math.max(0, gs.findIndex((_, n) => t < (gs[n + 1] ? gs[n + 1][0].a - 0.08 : Infinity)));
  const e = ressort(t, i ? gs[i][0].a - 0.08 : a, VIF);
  return (
    <div style={{ position: "absolute", left: 50, right: 50, top: 1006, height: 236, display: "flex", flexDirection: "column", justifyContent: "flex-end", textAlign: "center", opacity: 1 - part, transform: `translateY(${-part * 24}px)` }}>
      <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 60, lineHeight: 1.12, letterSpacing: -1.5, transform: `scale(${mix(0.95, 1, e)})`, textWrap: "balance" } as React.CSSProperties}>
        <Mots mots={gs[i]} t={t} attente={premiere ? 1 : undefined} />
      </div>
      <Anglais texte={anglaisDe(m, id, t)} couleur={rgba(C.blanc, 0.88)} style={{ marginTop: 12 }} />
    </div>
  );
};

/**
 * La voix se tait : la traduction publiée, entière et d'un seul coup, avec le nom de ses traducteurs ; chacun la lit à son pas. Rien ne clignote.
 * La référence du verset est juste au-dessus, au pied de l'arche.
 */
const PAROLES = sources as Record<string, { fr?: string; en?: string; fr_de?: string; en_de?: string }>;
const Lecture: React.FC<{ m: Moteur; id: string; t: number }> = ({ m, id, t }) => {
  const l = m.ligne(id), x = PAROLES[l.muet ?? ""], fin = m.finPlan(id);
  // Le Nom seul : l'image le montre en arabe, on le lit dessous.
  if (l.muet === "nom") {
    const k = ressort(t, m.DEBUT[id] + 0.5, { vitesse: 9, amorti: 1 }) * (1 - glisse(t, fin - 0.13, fin));
    return <div style={{ position: "absolute", left: 50, right: 50, top: 1090, textAlign: "center", opacity: k, fontFamily: P.titre, fontWeight: 800, fontSize: 96, letterSpacing: -2, color: C.blanc }}>{l.texte}</div>;
  }
  if (!x?.fr || !x.en) throw new Error(`${id} : « ${m.ligne(id).muet} » n'a pas de traduction dans la banque`);
  const e = ressort(t, m.debutPlan(id) + 0.3, { vitesse: 9, amorti: 1 }), so = glisse(t, fin - 0.52, fin - 0.3);
  if (so >= 1) return null;
  // Une phrase commence sur sa propre ligne, et rien ne se perd (« … » dit que la parole continue) ; un mot à traits d'union (« a-t-il ») ne se coupe pas.
  const P0 = x.fr.split(/(?<=[.?!]) (?=[A-ZÀ-Ý])/), L = P0.length < 4 ? P0 : [x.fr];
  // La plus grande taille qui tient : trois lignes à 50, quatre à 42.
  const tient = (ta: number) => L.reduce((n, p) => n + Math.ceil(((p.length + 2) * ta * 0.5) / 964), 0) * ta * 1.18 <= 200;
  const T0 = [62, 56, 50, 46, 42, 38], voulue = tailleSelon(x.fr, [[52, 62], [84, 56], [124, 50], [170, 44], [999, 38]]), taille = tient(voulue) ? voulue : T0.find((ta) => ta < voulue && tient(ta)) ?? 38;
  return (
    <div style={{ position: "absolute", left: 58, right: 58, top: 1002, height: 344, display: "flex", flexDirection: "column", justifyContent: "center", textAlign: "center", opacity: borne(e * 1.2) * (1 - so), transform: `translateY(${(1 - e) * 18 - so * 18}px)` }}>
      <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: taille, lineHeight: 1.18, letterSpacing: -taille * 0.022, color: C.blanc }}>
        {L.map((p, i) => (
          <div key={i} style={{ textWrap: "balance" } as React.CSSProperties}>
            {`${i ? "" : "«\u00a0"}${p.replace(/ ([?!:;])/g, "\u00a0$1")}${i + 1 < L.length ? "" : "\u00a0»"}`.split(" ").map((w, j) => <React.Fragment key={j}>{j > 0 && " "}<span style={{ whiteSpace: "nowrap" }}>{w}</span></React.Fragment>)}
          </div>
        ))}
      </div>
      <Anglais texte={x.en} couleur={rgba(C.blanc, 0.86)} taille={taille >= 50 ? 33 : 30} style={{ marginTop: 16 }} />
      <div style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 24, color: C.lilas, marginTop: 16 }}>{x.fr_de === x.en_de ? `Traduction : ${x.fr_de}` : `Traductions : ${x.fr_de} · ${x.en_de}`}</div>
    </div>
  );
};

// ---------- Le décor ----------
/** Une arche s'ouvre depuis le sol et découvre un autre décor (transition de la série) ; à `fin`, elle se referme. */
export const Ouverture: React.FC<{ t: number; a: number; fin?: number; couleur?: string; x?: number; children?: React.ReactNode }> = ({ t, a, fin = Infinity, couleur, x = 540, children }) => {
  if (t < a || t > fin + 0.45) return null;
  const o = glisse(t, a, a + 0.55), f = glisse(t, fin - 0.05, fin + 0.4);
  const p = o * (1 - f);
  const l = mix(0, 1500, p), h = mix(0, 2600, p), y = mix(1500, 2100, p), r = l / 2;
  const d = `M ${x - r} ${y} L ${x - r} ${y - h + r} A ${r} ${r} 0 0 1 ${x + r} ${y - h + r} L ${x + r} ${y} Z`;
  return (
    <>
      {p < 0.97 && <svg style={{ position: "absolute", left: 0, top: 0 }} width={1080} height={1920}><path d={d} fill="none" stroke={C.lilas} strokeWidth={26} /></svg>}
      <div style={{ position: "absolute", inset: 0, clipPath: `path("${d}")`, backgroundColor: couleur }}>{children}</div>
    </>
  );
};

/** Entrée d'un élément : il vient de quelque part et se pose. */
export const vient = (t: number, a: number, { de = "bas", d = 70, fin = Infinity, r = VIF }: { de?: "bas" | "haut" | "gauche" | "droite" | "loin"; d?: number; fin?: number; r?: Ressort } = {}): React.CSSProperties => {
  const e = ressort(t, a, r), so = glisse(t, fin, fin + 0.2), q = 1 - e;
  const tr = de === "bas" ? `translateY(${q * d}px)` : de === "haut" ? `translateY(${-q * d}px)` : de === "droite" ? `translateX(${q * d}px)` : de === "gauche" ? `translateX(${-q * d}px)` : `scale(${1 - q * 0.35})`;
  return { opacity: borne(e * 1.8) * (1 - so), transform: `${tr} scale(${1 - so * 0.06})` };
};

// ---------- Les bruits ----------
const MoteurCtx = createContext<Moteur | null>(null);
const BRUITS = bruits as Record<string, { volume: number; sousVoix: number; duree: number }>;
export type NomBruit = keyof typeof bruits;
/** Directeur, 22/12/2026 : « les effets sonores liés aux transitions sont trop forts (volume), diminue un peu ». En décibels. */
const niveau = (nom: string) => (/^(souffle|bulle-[12])/.test(nom) ? -6 : /^(fond|nuit)$/.test(nom) ? 0 : /^(saut|atterrit|porte|lumiere)/.test(nom) ? -3.5 : -2.5);
/**
 * Un bruitage à l'instant `a`. Le volume est celui mesuré pour lui (`bruits.json`), plus bas quand quelqu'un parle ;
 * `plus` l'ajuste en décibels. `boucle` (secondes) : une ambiance, avec un fondu à l'entrée et à la sortie.
 * Absent du disque : silence (aperçu sans son).
 */
export const Bruit: React.FC<{ nom: NomBruit; a: number; plus?: number; duree?: number; boucle?: number }> = ({ nom, a, plus = 0, duree, boucle }) => {
  const m = useContext(MoteurCtx);
  if (!getStaticFiles().some((f) => f.name === `audio/bruits/${nom}.wav`)) return null;
  const b = BRUITS[nom], milieu = a + Math.min(b.duree, 1) * 0.4;
  const parle = !!m && m.IDS.some((x) => milieu > m.DEBUT[x] - 0.03 && milieu < m.finVoix(x) - 0.03);
  const v = Math.min(1, (parle && !boucle ? b.sousVoix : b.volume) * Math.pow(10, (plus + niveau(nom)) / 20));
  return (
    <Sequence from={Math.max(0, s(a))} durationInFrames={boucle || duree ? s(boucle ?? duree ?? 1) : undefined} layout="none">
      <Audio src={staticFile(`audio/bruits/${nom}.wav`)} loop={!!boucle}
        volume={boucle ? (f) => v * borne(f / 15) * borne((s(boucle) - f) / 15) : v} />
    </Sequence>
  );
};
const Voix: React.FC<{ fichier: string; a: number }> = ({ fichier, a }) =>
  getStaticFiles().some((f) => f.name === `audio/${fichier}`) ? <Sequence from={s(a)} layout="none"><Audio src={staticFile(`audio/${fichier}`)} /></Sequence> : null;

// ---------- La fin officielle ----------
/** Le numéro WhatsApp officiel de l'académie, donné par le directeur le 22/12/2026. */
export const WHATSAPP = "+44 20 4620 6465";
/** Bab arrive en deux sauts, la porte s'éclaire, la lumière remplit l'image, puis le logo, fixe, et l'adresse. */
/** `promo` : les inscriptions en cours. Directeur, 22/12/2026 : « l'inscription pour 2027, c'est pour la troisième promotion ». */
export const Fin: React.FC<{ t: number; a: number; promo?: boolean }> = ({ t, a, promo }) => {
  const u = t - a;
  if (u < 0) return null;
  const PH = 640, PL = (PH * 457) / 744, PX = 540 - PL / 2;
  const porte = ressort(u, 0.02, { vitesse: 15, amorti: 0.75 });
  const s1 = borne((u - 0.22) / 0.4), s2 = borne((u - 0.66) / 0.36);
  const bx = 96 + 150 * s1 + (PX - 78 - 246) * s2;
  const saut = u < 0.64 ? Math.sin(Math.PI * s1) * 190 : Math.sin(Math.PI * s2) * 130;
  const pose = (x: number) => 0.24 * Math.exp(-Math.max(0, x) * 14) * (x > 0 ? 1 : 0);
  const ecrase = 1 - pose(u - 0.62) - pose(u - 1.02) + 0.1 * Math.sin(Math.PI * (u < 0.64 ? s1 : s2)) - (u > 0.1 && u < 0.22 ? 0.18 : 0);
  const lumiere = glisse(u, 0.92, 1.24), blanc = glisse(u, 1.12, 1.5);
  const apres = (d: number) => ({ opacity: glisse(u, d, d + 0.28), transform: `translateY(${(1 - glisse(u, d, d + 0.4)) * 26}px)` });
  return (
    <AbsoluteFill>
      <AbsoluteFill style={{ backgroundColor: THEME.fond, opacity: borne(u / 0.12) }} />
      <div style={{ position: "absolute", left: 0, right: 0, top: SOL, bottom: 0, backgroundColor: THEME.sol }} />
      <div style={{ position: "absolute", left: PX, top: SOL - PH + (1 - porte) * (PH + 60), width: PL, height: PH, clipPath: `inset(-40px -40px ${(1 - porte) * (PH + 60)}px -40px)` }}>
        <svg viewBox="0 0 457 744" width={PL} height={PH} style={{ position: "absolute", inset: 0 }}>
          <polygon points="301.62,237.916 38.3203,192.029 220.509,296.623 220.509,744 301.62,744" fill={C.blanc} opacity={lumiere} />
        </svg>
        <Img src={staticFile("logo/ornement-encre.svg")} style={{ position: "absolute", inset: 0, width: PL, height: PH }} />
      </div>
      <svg style={{ position: "absolute", left: 0, top: 0 }} width={1080} height={1920}>
        <polygon points={`${PX + PL * 0.48},${SOL} ${PX + PL * 0.66},${SOL} ${PX + PL * 0.66 + 60 + 90 * lumiere},${SOL + 300 * lumiere} ${PX + PL * 0.48 - 60 - 90 * lumiere},${SOL + 300 * lumiere}`} fill={C.blanc} opacity={lumiere} />
        {u > 0.22 && u < 1.3 && <ellipse cx={bx} cy={SOL + 8} rx={mix(40, 22, saut / 190)} ry={8} fill="#3A1F63" />}
      </svg>
      {u > 0.06 && <Bab x={bx} y={SOL - saut} w={78} rot={(s1 > 0 && s1 < 1) || (s2 > 0 && s2 < 1) ? -7 : 0} ecrase={ecrase} />}
      <AbsoluteFill style={{ backgroundColor: C.blanc, opacity: blanc }} />
      <div style={{ position: "absolute", left: 0, right: 0, top: 400, display: "flex", justifyContent: "center", opacity: glisse(u, 1.3, 1.55) }}>
        <Img src={staticFile("logo/logo-vertical-violet-officiel.svg")} style={{ width: 640, height: 460 }} />
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 890, textAlign: "center", fontFamily: P.arabe, fontSize: 64, color: C.violet, direction: "rtl", ...apres(1.45) }}>بوّابتك نحو القرآن</div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 1036, display: "flex", flexDirection: "column", alignItems: "center", gap: 24, ...apres(1.6) }}>
        <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 58, color: C.encre, letterSpacing: -1, textAlign: "center", lineHeight: 1.12 }}>{promo ? "Inscriptions 2027 ouvertes" : "Découvrez les classes"}{promo && <div style={{ fontFamily: P.texte, fontWeight: 700, fontSize: 36, color: C.violet, letterSpacing: 0, marginTop: 10 }}>Troisième promotion d'élèves</div>}</div>
        <div style={{ display: "flex", alignItems: "center", gap: 14, padding: "20px 38px", borderRadius: 999, backgroundColor: C.violet }}>
          <Icone nom="loupe" taille={38} couleur={C.blanc} />
          <span style={{ fontFamily: P.texte, fontWeight: 800, fontSize: 43, color: C.blanc }}>rewayahacademy.com</span>
        </div>
        {/* Le numéro officiel (directeur, 22/12/2026 : « ajoute-le où c'est nécessaire »). */}
        <div style={{ display: "flex", alignItems: "center", gap: 14, padding: "16px 34px", borderRadius: 999, backgroundColor: C.lilas }}>
          <span style={{ fontFamily: P.iconesPleines, fontSize: 44, lineHeight: 1, color: C.encre }}>{String.fromCodePoint(0xe5d0)}</span>
          <span style={{ fontFamily: P.texte, fontWeight: 800, fontSize: 40, color: C.encre, whiteSpace: "nowrap" }}>{WHATSAPP}</span>
        </div>
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: promo ? 1462 : 1408, textAlign: "center", fontFamily: P.texte, fontWeight: 600, fontSize: 25, color: C.encre, ...apres(1.75) }}>Facebook et Instagram @rewayahacademy · TikTok @rewayah.academy</div>
    </AbsoluteFill>
  );
};

// ---------- La vidéo ----------
export type Plan = React.FC<{ t: number; m: Moteur }>;
export const Video2: React.FC<{
  m: Moteur; dossier: string; jeux: Record<string, Jeu>;
  /** Illustrations : première phrase, dernière phrase couverte, dessin. */
  plans?: { de: string; a?: string; plan: Plan }[];
  mention?: (id: string) => string;
  /** Le nom de la série et le numéro de l'épisode, en haut : « La page de maman · 2 ». */
  serie?: string;
  /** La fin officielle commence avec la dernière phrase (plus `finApres` secondes). */
  finApres?: number;
  /** Les bruitages propres à la vidéo ; le souffle des mises en place et les bulles sont posés tout seuls. */
  sons?: (m: Moteur) => React.ReactNode;
  /** Vidéo d'inscription : la fin annonce les inscriptions en cours. */
  promo?: boolean;
}> = ({ m, dossier, jeux, plans = [], mention, serie, finApres = 0, sons, promo }) => {
  const t = useCurrentFrame() / FORMAT.ips;
  const seul = new Set(m.lignes.map((l) => l.qui)).size === 1;
  const derniere = m.IDS[m.IDS.length - 1];
  const finA = m.DEBUT[derniere] - 0.1 + finApres;
  const id = m.planDe(t);
  const qui = m.ligne(id).qui;
  const etats = (["k", "b"] as Qui[]).map((q) => (m.lignes.some((l) => l.qui === q) ? etatDe(m, jeux, q, seul, t) : null)).filter((x): x is Etat & Place => !!x);
  // Celui qui parle passe devant.
  etats.sort((a, b) => (a.qui === qui ? 1 : 0) - (b.qui === qui ? 1 : 0));
  const ou = (x: string): Texte => jeux[x].texte ?? (jeux[x].cadre === "duo" ? "bulle" : jeux[x].cadre === "gros" || jeux[x].cadre === "moyen" ? "titre" : "sous");
  // La caméra respire (jamais sous 1, sinon les bords se découvrent) : une dérive très lente, et un petit pas vers l'image à chaque changement de phrase.
  const a = Math.max(0, m.debutPlan(id));
  const cam = 1.013 + 0.012 * Math.sin(t * 0.55) + 0.018 * (1 - ressort(t, a, { vitesse: 9, amorti: 1 }));
  const autour = m.IDS.filter((x) => Math.abs(t - m.debutPlan(x)) < 0.4 || x === id);
  return (
    <MoteurCtx.Provider value={m}>
    <AbsoluteFill style={{ backgroundColor: THEME.fond, overflow: "hidden" }}>
      <div style={{ position: "absolute", left: 0, right: 0, top: SOL, bottom: 0, backgroundColor: THEME.sol }} />
      {t < finA + 0.3 && (
        <>
          <div style={{ position: "absolute", inset: 0, transformOrigin: "540px 700px", transform: `scale(${cam})` }}>
            {plans.filter((p) => t > m.debutPlan(p.de) - 0.1 && t < m.finPlan(p.a ?? p.de) + 0.5).map(({ de, plan: P0 }) => <P0 key={de} t={t} m={m} />)}
          </div>
          <div style={{ position: "absolute", inset: 0, transform: `translateY(${glisse(t, finA - 0.05, finA + 0.3) * 1100}px)` }}>
            <Presentateurs etats={etats} seul={seul} nomsJusqua={5} t={t} />
          </div>
          {autour.filter((x) => ou(x) === "bulle").map((x) => {
            const e = etats.find((y) => y.qui === m.ligne(x).qui);
            const haut = (e ? e.y - 750 * (e.taille / 760) : 640) - 34;
            return <Bulle key={x} m={m} id={x} t={t} x={e?.x ?? 540} haut={haut} />;
          })}
          {autour.filter((x) => ou(x) === "titre").map((x) => <Titre key={x} m={m} id={x} t={t} j={jeux[x]} />)}
          {ou(id) === "sous" && (m.ligne(id).muet ? <Lecture m={m} id={id} t={t} /> : <SousTitres m={m} id={id} t={t} reste={ou(m.IDS[m.IDS.indexOf(id) + 1] ?? id) === "sous"} />)}
        </>
      )}
      <Fin t={t} a={finA} promo={promo} />
      <div style={{ position: "absolute", left: 40, top: 40, width: 64, height: 64, opacity: 1 - glisse(t, finA + 1.1, finA + 1.4) }}>
        <Img src={staticFile("logo/symbole-plein.svg")} style={{ width: 64, height: 63 }} />
      </div>
      {serie && (
        <div style={{ position: "absolute", left: 0, right: 0, top: 146, display: "flex", justifyContent: "center", opacity: 1 - glisse(t, finA, finA + 0.3) }}>
          <div style={{ padding: "11px 30px 13px", borderRadius: 999, backgroundColor: THEME.sol, fontFamily: P.titre, fontWeight: 700, fontSize: 30, letterSpacing: -0.3, color: C.blanc }}>{serie}</div>
        </div>
      )}
      <div style={{ position: "absolute", left: 0, right: 0, top: 222, textAlign: "center", fontFamily: P.texte, fontWeight: 600, fontSize: 21, color: rgba(C.blanc, 0.84), opacity: 1 - glisse(t, finA, finA + 0.3) }}>
        {(mention?.(id)) ?? (seul ? "Personnage dessiné · voix de synthèse" : "Personnages dessinés · voix de synthèse")}
      </div>
      {m.lignes.filter((l) => !l.muet).map((l) => <Voix key={l.id} fichier={`${dossier}/${l.id}.wav`} a={m.DEBUT[l.id]} />)}
      <Bruit nom="fond" a={0} boucle={m.total} />
      {m.IDS.slice(0, -1).map((x, i) => {
        if (!i) return null;
        if (jeux[x].cadre !== jeux[m.IDS[i - 1]].cadre) return <Bruit key={x} nom={(["souffle-court-1", "souffle-court-2", "souffle-court-3"] as const)[i % 3]} a={m.debutPlan(x) - 0.12} />;
        return ou(x) === "bulle" ? <Bruit key={x} nom={m.ligne(x).qui === "k" ? "bulle-2" : "bulle-1"} a={m.debutPlan(x) - 0.03} /> : null;
      })}
      {sons?.(m)}
      {/* La fin : plus bas, parce que la voix y dit le nom de l'académie. */}
      <Bruit nom="saut-1" a={finA + 0.2} plus={-3} />
      <Bruit nom="atterrit-1" a={finA + 0.6} plus={-3} />
      <Bruit nom="saut-2" a={finA + 0.64} plus={-5} />
      <Bruit nom="atterrit-2" a={finA + 1.0} plus={-5} />
      <Bruit nom="porte" a={finA + 0.3} plus={-6} duree={1.05} />
      <Bruit nom="lumiere" a={finA + 0.66} plus={-9} />
    </AbsoluteFill>
    </MoteurCtx.Provider>
  );
};
