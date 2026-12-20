/**
 * « Comment s'inscrire » : publication organique verticale (nos propres pages, pas une publicité payante),
 * entièrement dessinée en code. Deuxième version.
 *
 * Directeur, 20/12/2026, première version : « montrer aux gens comment ils tapent l'adresse […] le bouton
 * s'inscrire […] résumer le processus d'onboarding […] respecter les règles tacites de trend ».
 * Directeur, 20/12/2026, sur la première version : « tu donnes moins d'infos […] l'académie n'est pas que pour
 * les enfants, pour les familles aussi. On peut s'inscrire pour soi […] ajouter du dynamisme […] changer
 * d'angle […] le personnage, il est figé en bas […] il faut qu'il interagisse avec le contenu. Il faut pas
 * qu'on devine ce qui vient après. »
 *
 * D'où, dans cette version :
 * - le contenu d'abord : ce qu'est l'école, pour qui (enfants dès 6 ans, adultes, toute la famille), la petite
 *   classe, trois séances, le même enseignant, la durée des séances ; aucun prix (directeur, 20/12/2026 :
 *   « le prix reste sur le site, pas sur la vidéo ») : une phrase renvoie au site pour les prix et les remises ; puis les quatre étapes, la réponse de la direction, le suivi ;
 * - chaque phrase a son plan, et aucun plan ne ressemble au précédent : titre géant, tuiles, carte inclinée,
 *   écran coupé en deux, chiffre plein cadre, barre d'adresse en gros plan, page du Coran en grand ;
 * - l'ustadh bouge d'un plan à l'autre (côté, taille, sens, il se penche, il sort du cadre) et montre du doigt
 *   ce qui est dit ; il appuie lui-même sur « S'inscrire », sur « Envoyer ma demande » et sur « Abonnez-vous » ;
 * - le cadre n'est jamais immobile : chaque plan pousse, recule ou glisse, et un coup de zoom marque la coupe.
 *
 * Les textes des écrans sont ceux du site public et de l'inscription (assets/i18n/fr.i18n.json). Pas d'essai
 * gratuit, pas de paiement montré (le paiement en ligne n'est pas encore installé).
 * Zones libres (ZONE) : rien d'écrit au-dessus de 270 px ni au-dessous de 1 250 px.
 */
import React from "react";
import { AbsoluteFill, Img, staticFile, useCurrentFrame } from "remotion";
import { Grain } from "../composants/Grain";
import { Icone } from "../composants/ecrans/Icone";
import { Ustadh } from "../composants/Ustadh";
import { borne, C, FORMAT, P, rgba } from "../marque/jetons";
import { s, Son } from "./commun";
import { Avatar, carte, courbe, libelle, PageMushaf, valeur } from "./QueVoitUnParent";

// ---------- Le texte : ce qui est montré (`texte`) et ce qui est dit (`dit`, chiffres en toutes lettres) ----------
/** `pastille` : fond des sous-titres plus opaque (sur l'écran coupé en deux). */
type Ligne = { id: string; texte: string; dit?: string; etape?: number; apres?: number; st?: number; sansSousTitre?: boolean; pastille?: boolean };
export const LIGNES: Ligne[] = [
  // L'accroche (directeur, 20/12/2026 : « il manque quelque chose de percutant connu sur les réseaux sociaux […]
  // cherche des références connues ») : le format « Ceci est votre signe » (« this is your sign to start
  // learning Quran »), très répandu chez les créateurs musulmans, et l'enseignant qui frappe à l'écran.
  { id: "o1", texte: "Si cette vidéo arrive jusqu'à vous… c'est un signe.", dit: "Si cette vidéo arrive jusqu'à vous... c'est un signe.", sansSousTitre: true, apres: 0.1 },
  { id: "o2", texte: "Cette année, vous apprenez le Coran.", sansSousTitre: true, apres: 0.1 },
  { id: "h1", texte: "Rewayah Academy : l'école du Coran, en ligne.", sansSousTitre: true },
  { id: "h2", texte: "Pour vos enfants, dès 6 ans. Et pour vous aussi : les adultes sont les bienvenus.", dit: "Pour vos enfants, dès six ans. Et pour vous aussi : les adultes sont les bienvenus.", apres: 0.2 },
  { id: "h3", texte: "En petite classe, 3 séances par semaine, toujours avec le même enseignant.", dit: "En petite classe, trois séances par semaine, toujours avec le même enseignant.", apres: 0.2 },
  { id: "h4", texte: "Enfants : une heure par séance. Adultes : une heure trente.", pastille: true, apres: 0.3 },
  { id: "h5", texte: "Les prix, et les remises pour les familles, sont sur le site.", apres: 0.3 },
  { id: "i1", texte: "Pour s'inscrire : 4 étapes. Regardez.", dit: "Pour s'inscrire : quatre étapes. Regardez.", st: 1040 },
  { id: "s1", etape: 1, texte: "Un : tapez rewayahacademy.com.", dit: "Un : tapez Rewayah academy point com.", apres: 0.6, st: 960 },
  { id: "s2", etape: 2, texte: "Deux : touchez « S'inscrire ».", apres: 0.5, st: 330 },
  { id: "s3", etape: 3, texte: "Trois : dites qui apprend. Vous, votre enfant, ou plusieurs enfants.", apres: 0.5, st: 330 },
  { id: "s4", etape: 4, texte: "Quatre : votre adresse e-mail, et vous envoyez la demande.", apres: 0.7, st: 330 },
  { id: "r1", texte: "La direction vous répond. Puis vous choisissez les jours et l'heure.", apres: 0.6, st: 300 },
  { id: "r2", texte: "Et chaque semaine, vous voyez où en est chacun : son étape, ses sourates, sa page.", apres: 0.6 },
  { id: "f1", texte: "Rewayahacademy.com. Abonnez-vous : la prochaine vidéo vous montre la classe.", dit: "Rewayah academy point com. Abonnez-vous : la prochaine vidéo vous montre la classe.", st: 900 },
];
/** Durée de chaque fichier de voix (public/audio/inscrire2/<id>.wav), en secondes. */
export const DUREES: Record<string, number> = { o1: 3.18, o2: 2.55, h1: 3.67, h2: 4.92, h3: 4.8, h4: 4.67, h5: 3.86, i1: 2.55, s1: 3.0, s2: 2.4, s3: 4.12, s4: 4.45, r1: 4.43, r2: 4.74, f1: 6.22 };
const ECART = 0.3;
const DEBUT: Record<string, number> = {};
let curseur = 0.15;
for (const l of LIGNES) {
  DEBUT[l.id] = curseur;
  curseur += DUREES[l.id] + ECART + (l.apres ?? 0);
}
const T_TOTAL = curseur + 1.2;
export const DUREE_COMMENT_S_INSCRIRE = s(T_TOTAL);

const IDS = LIGNES.map((l) => l.id);
/** Début et fin du plan d'une ligne (le plan suivant commence un peu avant sa voix). */
const debutPlan = (id: string) => (id === "o1" ? -1 : DEBUT[id] - 0.15);
const finPlan = (id: string) => {
  const i = IDS.indexOf(id);
  return i + 1 < IDS.length ? debutPlan(IDS[i + 1]) : T_TOTAL + 1;
};
/** L'instant (estimé) où la voix dit `mot` dans la ligne `id`. */
const quand = (id: string, mot: string) => {
  const l = LIGNES.find((x) => x.id === id)!;
  return DEBUT[id] + (DUREES[id] * Math.max(l.texte.indexOf(mot), 0)) / l.texte.length;
};

// ---------- Mouvement ----------
const W = FORMAT.largeur;
const MARGE = 70;
const PAS = 0.07;
type De = "bas" | "droite" | "gauche" | "loin";
/** Entrée (et sortie) d'un élément, avec la courbe unique de la série ; `de` : direction d'arrivée. */
const vient = (t: number, a: number, i = 0, fin = Infinity, de: De = "bas") => {
  const e = courbe((t - a - i * PAS) / 0.5);
  const so = courbe((t - fin) / 0.25);
  const r = 1 - e;
  const tr = de === "bas" ? `translateY(${r * 70}px)` : de === "droite" ? `translateX(${r * 160}px)` : de === "gauche" ? `translateX(${-r * 160}px)` : `scale(${1 + r * 0.5})`;
  return { opacity: e * (1 - so), transform: `${tr} scale(${(0.96 + 0.04 * e) * (1 - so * 0.06)})` } as React.CSSProperties;
};
const mix = (a: number, b: number, k: number) => a + (b - a) * k;

/** L'appui d'un doigt, à l'instant `a`, au point (x, y) (pixels de la vidéo). */
const Appui: React.FC<{ t: number; a: number; x: number; y: number }> = ({ t, a, x, y }) => {
  const u = t - a;
  if (u < -0.2 || u > 0.6) return null;
  const v = u < 0 ? 1 + u / 0.2 : 1 - borne(u / 0.4);
  return <div style={{ position: "absolute", left: x - 46, top: y - 46, width: 92, height: 92, borderRadius: 99, backgroundColor: rgba(C.violet, 0.22 * v), border: `4px solid ${rgba(C.violet, 0.7 * v)}`, transform: `scale(${1 + borne(u / 0.6) * 0.8})` }} />;
};

/** Le texte qui se tape, lettre à lettre, avec son curseur. */
const Tape: React.FC<{ t: number; a: number; texte: string; vitesse?: number; style: React.CSSProperties }> = ({ t, a, texte, vitesse = 14, style }) => {
  const n = Math.max(0, Math.min(texte.length, Math.floor((t - a) * vitesse)));
  const cur = t > a - 0.3 && Math.floor(t * 2.4) % 2 === 0;
  return (
    <span style={style}>
      {texte.slice(0, n)}
      <span style={{ display: "inline-block", width: 4, height: "1em", marginLeft: 3, verticalAlign: "-0.12em", backgroundColor: C.violet, opacity: cur ? 1 : 0 }} />
    </span>
  );
};

// ---------- L'ustadh : une pose par plan, et les points qu'il montre ----------
type Pt = { x: number; y: number };
type Pose = { x: number; y: number; taille: number; sens: 1 | -1; penche?: number; regard?: number; montre?: [string, Pt, number?][] };
/** Les boutons qu'il touche (pixels de la vidéo), partagés avec les écrans. */
const BOUTON_INSCRIRE: Pt = { x: 878, y: 616 };
const BOUTON_ENVOYER: Pt = { x: 540, y: 868 };
const BOUTON_ABONNER: Pt = { x: 300, y: 742 };
/** o1 : il frappe deux fois à la vitre de l'écran avec sa baguette, aux instants TOCS. */
const TOC: Pt = { x: 400, y: 1010 };
const TOCS = [0.25, 0.49];
const frappe = (t: number) => Math.max(0, ...TOCS.map((a) => 1 - Math.abs(t - a) / 0.09));
const POSES: Record<string, Pose> = {
  o1: { x: 860, y: 2000, taille: 1250, sens: -1, regard: 0.4, montre: [["Si", TOC, 1]] },
  o2: { x: 1700, y: 2000, taille: 1250, sens: -1 },
  h1: { x: 760, y: 1990, taille: 1180, sens: -1, regard: 0.3 },
  h2: { x: 230, y: 1960, taille: 860, sens: 1, montre: [["enfants", { x: 450, y: 470 }, 0.95], ["vous aussi", { x: 450, y: 840 }, 0.95]] },
  h3: { x: 1060, y: 1990, taille: 960, sens: -1, penche: -9, regard: 0.5 },
  h4: { x: -520, y: 1990, taille: 900, sens: 1 },
  h5: { x: 200, y: 1960, taille: 820, sens: 1, montre: [["prix", { x: 520, y: 420 }, 0.9], ["sur le site", { x: 330, y: 845 }, 1]] },
  i1: { x: 820, y: 1960, taille: 1000, sens: -1, montre: [["4", { x: 380, y: 620 }, 0.85]] },
  s1: { x: 250, y: 1960, taille: 900, sens: 1, montre: [["tapez", { x: 620, y: 650 }, 0.9]] },
  s2: { x: 760, y: 1940, taille: 1050, sens: -1, montre: [["Deux", { x: BOUTON_INSCRIRE.x - 20, y: BOUTON_INSCRIRE.y + 90 }, 0.92], ["S'inscrire", BOUTON_INSCRIRE, 1]] },
  s3: { x: 190, y: 1960, taille: 820, sens: 1, montre: [["Vous", { x: 560, y: 690 }], ["votre enfant", { x: 560, y: 820 }], ["plusieurs", { x: 560, y: 950 }]] },
  s4: { x: 820, y: 1940, taille: 1050, sens: -1, montre: [["Quatre", { x: 640, y: 740 }, 0.8], ["vous envoyez", BOUTON_ENVOYER, 1]] },
  r1: { x: 1110, y: 1990, taille: 1000, sens: -1, penche: -24, regard: 0.6 },
  r2: { x: 180, y: 1960, taille: 760, sens: 1, montre: [["son étape", { x: 470, y: 660 }, 0.95], ["ses sourates", { x: 470, y: 800 }, 0.95]] },
  f1: { x: 800, y: 1960, taille: 1000, sens: -1, montre: [["Rewayahacademy", { x: 560, y: 520 }, 0.85], ["Abonnez-vous", BOUTON_ABONNER, 1]] },
};
/** r2 : il sort par le bas quand la page du Coran arrive. */
const sortieR2 = () => quand("r2", "sa page") - 0.2;

const poseA = (t: number) => {
  const i = Math.max(0, IDS.findIndex((_, k) => t < (IDS[k + 1] ? debutPlan(IDS[k + 1]) - 0.2 : Infinity)));
  const id = IDS[i];
  const p = POSES[id];
  const q = i > 0 ? POSES[IDS[i - 1]] : p;
  const k = courbe((t - (debutPlan(id) - 0.2)) / 0.6);
  let y = mix(q.y, p.y, k);
  if (id === "r2") y += 900 * courbe((t - sortieR2()) / 0.5);
  // Le point montré : on passe d'un point au suivant, au mot dit.
  let cible: Pt | undefined;
  let doigt = 0;
  if (p.montre) {
    const m = p.montre;
    const j = Math.max(0, m.reduce((acc, [mot], n) => (t >= quand(id, mot) - 0.35 ? n : acc), -1));
    const a = m[j];
    const b = j > 0 ? m[j - 1] : a;
    const kk = courbe((t - (quand(id, a[0]) - 0.35)) / 0.35);
    cible = { x: mix(b[1].x, a[1].x, kk), y: mix(b[1].y, a[1].y, kk) };
    const dA = a[2] ?? 1, dB = b[2] ?? 1;
    doigt = id === "o1" ? 0.82 + 0.18 * frappe(t) : courbe((t - debutPlan(id) - 0.2) / 0.4) * mix(dB, dA, kk) * (1 - courbe((t - finPlan(id) + 0.25) / 0.2));
  }
  return {
    x: mix(q.x, p.x, k), y, taille: mix(q.taille, p.taille, k), sens: k < 0.5 ? q.sens : p.sens,
    penche: mix(q.penche ?? 0, p.penche ?? 0, k), regard: mix(q.regard ?? 0, p.regard ?? 0, k), cible, doigt,
  };
};

// ---------- La caméra : chaque plan bouge (pousse, recule, glisse, tourne) ----------
type Cam = { s: [number, number]; x?: [number, number]; y?: [number, number]; r?: [number, number] };
const CAMS: Record<string, Cam> = {
  o1: { s: [1, 1.05] },
  o2: { s: [1.1, 1] },
  h1: { s: [1.06, 1] },
  h2: { s: [1, 1.04], x: [20, -10] },
  h3: { s: [1.04, 1], r: [-1.2, 0.6] },
  h4: { s: [1, 1.05] },
  h5: { s: [1.05, 1], y: [-20, 10] },
  i1: { s: [1, 1.12] },
  s1: { s: [1.08, 1.0], y: [30, 0] },
  s2: { s: [1, 1.03] },
  s3: { s: [1.03, 1], x: [-20, 10] },
  s4: { s: [1, 1.03] },
  r1: { s: [1.05, 1], r: [0.8, -0.4] },
  r2: { s: [1, 1.04] },
  f1: { s: [1.04, 1] },
};
const camera = (t: number) => {
  const id = IDS.find((_, k) => t < (IDS[k + 1] ? debutPlan(IDS[k + 1]) : Infinity)) ?? "f1";
  const c = CAMS[id];
  const a = Math.max(0, debutPlan(id));
  const k = borne((t - a) / Math.max(0.5, finPlan(id) - a));
  const coup = id === "o1" ? 1 : 1 + 0.045 * Math.max(0, 1 - (t - a) / 0.3);
  // À chaque coup de baguette, l'image tremble un instant (la vitre a été frappée).
  const sec = id === "o1" ? frappe(t) * 9 : 0;
  const v = (p?: [number, number]) => (p ? mix(p[0], p[1], k) : 0);
  return `translate(${v(c.x) + sec * Math.sin(t * 90)}px, ${v(c.y) + sec * Math.cos(t * 70)}px) rotate(${v(c.r)}deg) scale(${mix(c.s[0], c.s[1], k) * coup})`;
};

// ---------- Le compteur des étapes (la promesse tenue) ----------
const Compteur: React.FC<{ t: number }> = ({ t }) => {
  const a = debutPlan("s1"), b = finPlan("s4");
  if (t < a - 0.2 || t > b + 0.5) return null;
  const etape = Math.max(1, ...LIGNES.filter((x) => x.etape && t >= DEBUT[x.id] - 0.1).map((x) => x.etape!));
  const v = courbe((t - a) / 0.4) * (1 - courbe((t - b) / 0.4));
  return (
    <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 272, display: "flex", alignItems: "center", gap: 18, opacity: v }}>
      <div style={{ fontFamily: P.titre, fontWeight: 700, fontSize: 34, color: C.violet, whiteSpace: "nowrap" }}>Étape {etape} / 4</div>
      <div style={{ flex: 1, display: "flex", gap: 8 }}>
        {[1, 2, 3, 4].map((k) => {
          const l = LIGNES.find((x) => x.etape === k)!;
          const p = courbe((t - DEBUT[l.id]) / 0.5);
          return (
            <div key={k} style={{ flex: 1, height: 10, borderRadius: 5, backgroundColor: C.lilasPale, overflow: "hidden" }}>
              <div style={{ width: `${p * 100}%`, height: "100%", backgroundColor: C.violet }} />
            </div>
          );
        })}
      </div>
    </div>
  );
};

// ---------- Les sous-titres : gros, mot par mot, le mot dit en violet ; leur place change avec le plan ----------
const SousTitre: React.FC<{ t: number }> = ({ t }) => {
  const l = [...LIGNES].reverse().find((x) => t >= DEBUT[x.id] - 0.05);
  if (!l || l.sansSousTitre) return null;
  if (t > DEBUT[l.id] + DUREES[l.id] + 0.25) return null;
  const mots = l.texte.split(" ");
  const temps = mots.map((_, i) => DEBUT[l.id] + (DUREES[l.id] * mots.slice(0, i).join(" ").length) / l.texte.length);
  const groupes: number[][] = [];
  mots.forEach((m, i) => {
    const g = groupes[groupes.length - 1];
    if (!g || g.length >= 4 || /[.:?]$/.test(mots[g[g.length - 1]])) groupes.push([i]);
    else g.push(i);
  });
  const gi = groupes.findIndex((g, k) => t < (groupes[k + 1] ? temps[groupes[k + 1][0]] : Infinity));
  const g = groupes[Math.max(0, gi)];
  const e = courbe((t - temps[g[0]]) / 0.18);
  return (
    <div style={{ position: "absolute", left: 50, right: 50, top: l.st ?? 1070, height: 170, display: "flex", alignItems: "center", justifyContent: "center", textAlign: "center" }}>
      <div style={{ fontFamily: P.titre, fontWeight: 800, fontSize: 68, lineHeight: 1.05, letterSpacing: -1.5, transform: `scale(${0.92 + 0.08 * e})`, opacity: e, padding: "12px 28px", borderRadius: 34, backgroundColor: rgba(C.carte, l.pastille ? 0.95 : 0.9), boxShadow: `0 12px 40px ${rgba(C.lavisTexte, 0.12)}` }}>
        {g.map((i) => {
          const dit = t >= temps[i] - 0.05;
          const actuel = dit && (i + 1 >= mots.length || t < temps[i + 1]);
          return (
            <span key={i} style={{ marginRight: "0.22em", color: actuel ? C.violet : C.encre, opacity: dit ? 1 : 0.35, display: "inline-block", transform: `translateY(${actuel ? -4 : 0}px)` }}>
              {mots[i]}
            </span>
          );
        })}
      </div>
    </div>
  );
};

// ---------- Les plans ----------
const grosTitre: React.CSSProperties = { fontFamily: P.titre, fontWeight: 800, letterSpacing: -3, color: C.encre, lineHeight: 0.98 };
const tuile: React.CSSProperties = { position: "absolute", borderRadius: 40, boxShadow: `0 30px 80px ${rgba(C.lavisTexte, 0.14)}`, boxSizing: "border-box" };

/** o1 : « Ceci est votre signe », lisible dès la première image ; la vitre frappée garde ses deux ondes. */
const PlanO1: React.FC<{ t: number }> = ({ t }) => {
  const fin = finPlan("o1");
  const signe = quand("o1", "signe") - 0.15;
  const so = courbe((t - fin) / 0.2);
  return (
    <>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 300, opacity: 1 - so }}>
        <div style={{ fontFamily: P.titre, fontWeight: 700, fontSize: 62, lineHeight: 1.08, letterSpacing: -1.5, color: C.encre }}>Si cette vidéo arrive<br />jusqu'à vous…</div>
        <div style={{ ...grosTitre, fontSize: 168, color: C.violet, marginTop: 30, transform: `scale(${1 + 0.1 * Math.max(0, 1 - Math.abs(t - signe) / 0.25)})`, transformOrigin: "0% 50%" }}>c'est un<br />signe.</div>
      </div>
      {TOCS.map((a) => {
        const u = t - a;
        if (u < 0 || u > 1.2) return null;
        return [0, 0.12].map((d) => {
          const v = borne((u - d) / 0.9);
          return <div key={`${a}-${d}`} style={{ position: "absolute", left: TOC.x - 40, top: TOC.y - 40, width: 80, height: 80, borderRadius: 99, border: `${7 - 4 * v}px solid ${rgba(C.violet, 0.7 * (1 - v))}`, transform: `scale(${1 + v * 6})` }} />;
        });
      })}
    </>
  );
};

/** o2 : la couleur bascule ; trois mots tombent, l'un après l'autre. */
const PlanO2: React.FC<{ t: number }> = ({ t }) => {
  const a = debutPlan("o2");
  const fin = finPlan("o2");
  const mots = [["Cette année,", "Cette"], ["vous apprenez", "vous"], ["le Coran.", "le Coran"]];
  const fond = courbe((t - a) / 0.18) * (1 - courbe((t - fin + 0.05) / 0.15));
  return (
    <div style={{ position: "absolute", inset: -60, backgroundColor: rgba(C.violet, fond) }}>
      <div style={{ position: "absolute", left: MARGE + 60, right: MARGE, top: 700 }}>
        {mots.map(([m, cle], i) => {
          const d = quand("o2", cle) - 0.12;
          const e = courbe((t - d) / 0.22);
          return (
            <div key={m} style={{ ...grosTitre, fontSize: i === 2 ? 190 : 120, color: C.blanc, opacity: e * fond, transform: `scale(${1.7 - 0.7 * e})`, transformOrigin: "0% 50%", marginBottom: 14 }}>{m}</div>
          );
        })}
      </div>
    </div>
  );
};

/** h1 : le titre géant. */
const PlanH1: React.FC<{ t: number }> = ({ t }) => {
  const fin = finPlan("h1");
  const a = debutPlan("h1");
  const coran = quand("h1", "Coran");
  const ligne = quand("h1", "en ligne");
  return (
    <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 300, ...vient(t, a + 0.2, 0, fin, "loin") }}>
      <div style={{ display: "flex", alignItems: "center", gap: 18, marginBottom: 34 }}>
        <Img src={staticFile("logo/symbole-violet.svg")} style={{ width: 70 }} />
        <span style={{ fontFamily: P.titre, fontWeight: 700, fontSize: 44, color: C.encre }}>Rewayah Academy</span>
      </div>
      <div style={{ ...grosTitre, fontSize: 132 }}>
        L'école<br />du <span style={{ color: t > coran - 0.1 ? C.violet : C.encre, display: "inline-block", transform: `scale(${1 + 0.08 * Math.max(0, 1 - Math.abs(t - coran) / 0.25)})` }}>Coran</span>,<br />
        <span style={{ display: "inline-block", padding: "0 18px", marginLeft: -18, borderRadius: 24, backgroundColor: rgba(C.lilas, courbe((t - ligne) / 0.25)) }}>en ligne.</span>
      </div>
    </div>
  );
};

/** h2 : deux tuiles, les enfants puis les adultes ; il les montre. */
const PlanH2: React.FC<{ t: number }> = ({ t }) => {
  const fin = finPlan("h2");
  const a = quand("h2", "enfants") - 0.3;
  const b = quand("h2", "vous aussi") - 0.3;
  return (
    <>
      <div style={{ ...tuile, left: 470, width: 540, top: 300, height: 340, padding: 40, backgroundColor: C.violet, ...vient(t, a, 0, fin, "droite") }}>
        <div style={{ display: "flex" }}>
          <Avatar lettre="I" teinte="#CDB6FA" taille={84} />
          <div style={{ marginLeft: -18 }}><Avatar lettre="M" teinte="#E6D8FD" taille={84} /></div>
        </div>
        <div style={{ ...grosTitre, fontSize: 68, color: C.blanc, marginTop: 30 }}>Vos enfants</div>
        <div style={{ fontFamily: P.texte, fontWeight: 700, fontSize: 34, color: rgba(C.blanc, 0.85), marginTop: 8 }}>dès 6 ans</div>
      </div>
      <div style={{ ...tuile, left: 470, width: 540, top: 670, height: 340, padding: 40, backgroundColor: C.carte, ...vient(t, b, 0, fin, "droite") }}>
        <Avatar lettre="A" teinte={C.lilas} taille={84} />
        <div style={{ ...grosTitre, fontSize: 68, marginTop: 30 }}>Vous aussi</div>
        <div style={{ fontFamily: P.texte, fontWeight: 700, fontSize: 34, color: C.violet, marginTop: 8 }}>adultes, 18 ans et plus</div>
      </div>
    </>
  );
};

/** h3 : la classe, sur une carte inclinée ; trois faits tombent l'un après l'autre. */
const PlanH3: React.FC<{ t: number }> = ({ t }) => {
  const a = debutPlan("h3");
  const fin = finPlan("h3");
  const faits = [
    { mot: "petite classe", gros: "3 à 5", petit: "enfants par classe · 3 à 6 adultes" },
    { mot: "3 séances", gros: "3 séances", petit: "par semaine" },
    { mot: "toujours", gros: "1 enseignant", petit: "toujours le même" },
  ];
  const i = Math.max(0, faits.reduce((acc, f, n) => (t >= quand("h3", f.mot) - 0.25 ? n : acc), -1));
  const f = faits[i];
  const k = courbe((t - quand("h3", f.mot) + 0.25) / 0.3);
  const eleves = ["I", "M", "S", "Y", "K"];
  return (
    <div style={{ position: "absolute", inset: 0, perspective: 1600 }}>
      <div style={{ ...carte, top: 300, height: 700, transform: `rotateY(${-16 + 6 * courbe((t - a) / 2)}deg) rotateX(6deg)`, transformOrigin: "30% 50%", opacity: courbe((t - a) / 0.4) * (1 - courbe((t - fin) / 0.25)) }}>
        {/* L'enseignant, et autour de lui sa petite classe. */}
        <div style={{ position: "absolute", left: 0, right: 0, top: 60, display: "flex", justifyContent: "center" }}>
          <div style={{ width: 130, height: 130, borderRadius: 99, backgroundColor: C.violet, display: "flex", alignItems: "center", justifyContent: "center", boxShadow: `0 0 0 10px ${C.lilasPale}` }}>
            <Icone nom="livreOuvert" taille={70} couleur={C.blanc} />
          </div>
        </div>
        <div style={{ position: "absolute", left: 60, right: 60, top: 230, display: "flex", justifyContent: "space-between" }}>
          {eleves.map((l, n) => (
            <div key={l} style={{ transform: `translateY(${Math.abs(n - 2) * -24}px) scale(${courbe((t - a - 0.2 - n * PAS) / 0.4)})` }}>
              <Avatar lettre={l} teinte={n % 2 ? "#E6D8FD" : "#CDB6FA"} taille={110} />
            </div>
          ))}
        </div>
        <div key={i} style={{ position: "absolute", left: 50, right: 50, top: 420, opacity: k, transform: `translateY(${(1 - k) * 50}px)` }}>
          <div style={{ ...grosTitre, fontSize: 104, color: C.violet }}>{f.gros}</div>
          <div style={{ fontFamily: P.texte, fontWeight: 700, fontSize: 34, color: C.encre, marginTop: 10 }}>{f.petit}</div>
        </div>
      </div>
    </div>
  );
};

/** h4 : l'écran coupé en deux, la durée d'une séance : enfants à gauche, adultes à droite. */
const PlanH4: React.FC<{ t: number }> = ({ t }) => {
  const a = debutPlan("h4");
  const fin = finPlan("h4");
  const g = courbe((t - a) / 0.45);
  const d = courbe((t - quand("h4", "Adultes") + 0.3) / 0.45);
  const so = courbe((t - fin) / 0.25);
  const moitie = (fond: string, encre: string, titre: string, prix: string, detail: string, v: number, gauche: boolean) => (
    <div style={{ position: "absolute", top: 0, bottom: 0, width: W / 2, left: gauche ? 0 : W / 2, backgroundColor: fond, transform: `translateY(${(gauche ? -1 : 1) * (1 - v) * 1920}px)`, opacity: 1 - so }}>
      <div style={{ position: "absolute", left: 0, right: 0, top: 380, textAlign: "center" }}>
        <div style={{ fontFamily: P.texte, fontWeight: 700, fontSize: 36, color: encre, opacity: 0.85 }}>{titre}</div>
        <div style={{ ...grosTitre, fontSize: 190, color: encre, marginTop: 10 }}>{prix}</div>
        <div style={{ fontFamily: P.texte, fontWeight: 700, fontSize: 36, color: encre, marginTop: 6 }}>par séance</div>
        <div style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 27, color: encre, opacity: 0.75, marginTop: 26 }}>{detail}</div>
      </div>
    </div>
  );
  return (
    <>
      {moitie(C.violet, C.blanc, "Enfants, 6 à 17 ans", "1 h", "3 à 5 par classe", g, true)}
      {moitie(C.carte, C.encre, "Adultes, 18 ans et plus", "1 h 30", "3 à 6 par classe", d, false)}
    </>
  );
};

/** h5 : les prix et les remises des familles restent sur le site ; la carte renvoie à l'adresse. */
const PlanH5: React.FC<{ t: number }> = ({ t }) => {
  const a = debutPlan("h5");
  const fin = finPlan("h5");
  const site = quand("h5", "sur le site") - 0.2;
  const v = courbe((t - site) / 0.35);
  return (
    <>
      <div style={{ position: "absolute", left: MARGE, right: MARGE, top: 300, ...vient(t, a, 0, fin, "gauche") }}>
        <div style={{ ...grosTitre, fontSize: 104 }}>Les prix,</div>
        <div style={{ ...grosTitre, fontSize: 104 }}>les remises</div>
        <div style={{ ...grosTitre, fontSize: 104, color: C.violet }}>en famille…</div>
      </div>
      <div style={{ ...carte, left: 300, width: 730, top: 760, height: 170, display: "flex", alignItems: "center", gap: 20, padding: "0 30px", boxSizing: "border-box", opacity: v * (1 - courbe((t - fin) / 0.25)), transform: `translateY(${(1 - v) * 60}px) scale(${0.95 + 0.05 * v})` }}>
        <Icone nom="loupe" taille={44} couleur={C.violet} />
        <span style={{ fontFamily: P.texte, fontWeight: 800, fontSize: 46, color: C.encre }}>rewayahacademy.com</span>
      </div>
    </>
  );
};

/** i1 : le chiffre 4 plein cadre, qui fonce vers nous à « Regardez ». */
const PlanI1: React.FC<{ t: number }> = ({ t }) => {
  const a = debutPlan("i1");
  const fonce = courbe((t - quand("i1", "Regardez") - 0.2) / 0.5);
  return (
    <div style={{ position: "absolute", left: MARGE, top: 280, display: "flex", alignItems: "flex-end", gap: 24, transformOrigin: "200px 400px", transform: `scale(${(0.85 + 0.15 * courbe((t - a) / 0.35)) * (1 + fonce * 2.5)})`, opacity: courbe((t - a) / 0.3) * (1 - fonce) }}>
      <div style={{ ...grosTitre, fontSize: 620, color: C.violet, letterSpacing: -20, lineHeight: 0.8 }}>4</div>
      <div style={{ ...grosTitre, fontSize: 90, marginBottom: 40 }}>étapes<br /><span style={{ color: C.doux, fontSize: 54, fontWeight: 700 }}>pour s'inscrire</span></div>
    </div>
  );
};

/** s1 : la barre d'adresse en gros plan, inclinée ; aucun logo de marque tierce. */
const PlanS1: React.FC<{ t: number }> = ({ t }) => {
  const a = debutPlan("s1");
  const fin = finPlan("s1");
  const frappe = quand("s1", "tapez") + 0.2;
  const tape = "rewayahacademy.com";
  const fini = frappe + tape.length / 14;
  const sugg = courbe((t - fini - 0.1) / 0.3);
  return (
    <div style={{ position: "absolute", inset: 0, perspective: 1400 }}>
      <div style={{ ...carte, left: 40, width: W - 80, top: 470, height: 440, backgroundColor: C.carte, ...vient(t, a, 0, fin, "loin"), transform: `${vient(t, a, 0, fin, "loin").transform} rotateX(${12 - 12 * courbe((t - a) / 1.5)}deg)` }}>
        <div style={{ padding: "40px 34px 0" }}>
          <div style={{ height: 130, borderRadius: 65, backgroundColor: C.creux, display: "flex", alignItems: "center", gap: 22, padding: "0 36px", boxShadow: t > frappe - 0.3 ? `inset 0 0 0 5px ${C.violet}` : "none" }}>
            <Icone nom="loupe" taille={46} couleur={C.doux} />
            {t < frappe - 0.05 ? (
              <span style={{ fontFamily: P.texte, fontSize: 36, color: C.doux }}>Rechercher sur Google ou saisir une URL</span>
            ) : (
              <Tape t={t} a={frappe} texte={tape} style={{ fontFamily: P.texte, fontWeight: 700, fontSize: 56, color: C.encre }} />
            )}
          </div>
        </div>
        <div style={{ margin: "26px 34px 0", borderRadius: 28, padding: "26px 30px", display: "flex", alignItems: "center", gap: 22, backgroundColor: rgba(C.lilasPale, sugg), opacity: sugg, transform: `translateY(${(1 - sugg) * 20}px)` }}>
          <div style={{ width: 80, height: 80, borderRadius: 22, backgroundColor: C.violet, display: "flex", alignItems: "center", justifyContent: "center" }}>
            <Img src={staticFile("logo/symbole-plein.svg")} style={{ width: 48 }} />
          </div>
          <div>
            <div style={{ fontFamily: P.texte, fontWeight: 700, fontSize: 38, color: C.encre }}>rewayahacademy.com</div>
            <div style={{ ...libelle, fontSize: 26, marginTop: 4 }}>Cours de Coran en ligne en petite classe</div>
          </div>
        </div>
      </div>
      <Appui t={t} a={fini + 0.6} x={540} y={800} />
    </div>
  );
};

/** s2 : le site public ; l'ustadh appuie lui-même sur « S'inscrire ». */
const PlanS2: React.FC<{ t: number }> = ({ t }) => {
  const a = debutPlan("s2");
  const fin = finPlan("s2");
  const appui = quand("s2", "S'inscrire") + 0.3;
  const presse = t > appui - 0.1 && t < appui + 0.2 ? 0.92 : 1;
  return (
    <>
      <div style={{ ...carte, top: 540, height: 600, backgroundColor: "#F1EFF4", overflow: "hidden", ...vient(t, a, 0, fin, "droite") }}>
        <div style={{ height: 150, display: "flex", alignItems: "center", padding: "0 34px", gap: 16, backgroundColor: rgba(C.blanc, 0.9), borderBottom: `2px solid ${C.filet}` }}>
          <Img src={staticFile("logo/symbole-violet.svg")} style={{ width: 56 }} />
          <span style={{ fontFamily: P.titre, fontWeight: 700, fontSize: 32, color: C.encre, flex: 1 }}>Rewayah Academy</span>
          <span style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 26, color: C.encre, marginRight: 8 }}>Se connecter</span>
          <div style={{ padding: "22px 34px", borderRadius: 999, backgroundColor: t > appui ? C.accent : C.violet, color: C.blanc, fontFamily: P.texte, fontWeight: 700, fontSize: 32, transform: `scale(${presse})`, boxShadow: `0 0 0 ${10 * Math.max(0, Math.sin((t - a) * 5))}px ${rgba(C.violet, 0.2)}` }}>S’inscrire</div>
        </div>
        <div style={{ padding: "50px 46px 0" }}>
          <div style={{ fontFamily: P.titre, fontWeight: 700, fontSize: 64, lineHeight: 1.02, letterSpacing: -2, color: C.encre }}>Le Coran en ligne, en petite classe.</div>
          <div style={{ fontFamily: P.texte, fontSize: 28, lineHeight: 1.4, color: C.doux, marginTop: 22, width: 480 }}>Chaque élève suit trois séances par semaine avec le même enseignant. Pour les enfants dès 6 ans et pour les adultes.</div>
        </div>
      </div>
      <Appui t={t} a={appui} x={BOUTON_INSCRIRE.x} y={BOUTON_INSCRIRE.y} />
    </>
  );
};

const Option: React.FC<{ texte: string; detail?: string; choisi: number }> = ({ texte, detail, choisi }) => (
  <div style={{ borderRadius: 26, padding: "24px 28px", backgroundColor: choisi > 0.5 ? C.lilasPale : C.carte, boxShadow: `inset 0 0 0 ${2 + 3 * choisi}px ${choisi > 0.5 ? C.violet : C.filet}`, display: "flex", alignItems: "center", gap: 20, transform: `scale(${1 + 0.03 * choisi})` }}>
    <div style={{ width: 36, height: 36, borderRadius: 99, boxShadow: `inset 0 0 0 3px ${choisi > 0.5 ? C.violet : C.filet}`, display: "flex", alignItems: "center", justifyContent: "center" }}>
      <div style={{ width: 20, height: 20, borderRadius: 99, backgroundColor: C.violet, transform: `scale(${choisi})` }} />
    </div>
    <div>
      <div style={{ fontFamily: P.texte, fontWeight: 700, fontSize: 34, color: C.encre }}>{texte}</div>
      {detail && <div style={{ ...libelle, fontSize: 24, marginTop: 2 }}>{detail}</div>}
    </div>
  </div>
);

/** s3 : « Qui va suivre les cours ? » ; chaque réponse s'allume quand elle est dite, et il la montre. */
const PlanS3: React.FC<{ t: number }> = ({ t }) => {
  const a = debutPlan("s3");
  const fin = finPlan("s3");
  const on = (mot: string, suivant?: string) => {
    const d = quand("s3", mot) - 0.2;
    const f = suivant ? quand("s3", suivant) - 0.2 : Infinity;
    return courbe((t - d) / 0.2) * (1 - courbe((t - f) / 0.2));
  };
  const v = vient(t, a, 0, fin, "droite");
  return (
    <div style={{ position: "absolute", inset: 0, perspective: 1500 }}>
      <div style={{ ...carte, left: 470, width: 560, top: 520, height: 540, padding: "32px 30px", boxSizing: "border-box", transformOrigin: "100% 50%", opacity: v.opacity, transform: `${v.transform} rotateY(${-10 + 4 * courbe((t - a) / 2)}deg)` }}>
        <div style={{ ...libelle, color: C.violet, fontWeight: 700 }}>Qui apprend</div>
        <div style={{ ...valeur, fontSize: 40, margin: "8px 0 22px" }}>Qui va suivre les cours ?</div>
        <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
          <Option texte="Pour moi" choisi={on("Vous", "votre enfant")} />
          <Option texte="Pour mon enfant" detail="De 6 à 17 ans" choisi={on("votre enfant", "plusieurs")} />
          <Option texte="Pour plusieurs enfants" choisi={on("plusieurs")} />
        </div>
      </div>
    </div>
  );
};

/** s4 : l'adresse e-mail ; il appuie sur « Envoyer ma demande », puis « Votre demande est en cours ». */
const PlanS4: React.FC<{ t: number }> = ({ t }) => {
  const a = debutPlan("s4");
  const fin = finPlan("s4");
  const envoi = quand("s4", "vous envoyez") + 0.25;
  const v = courbe((t - envoi - 0.45) / 0.45);
  return (
    <>
      <div style={{ ...carte, top: 540, height: 600, padding: "44px 40px", boxSizing: "border-box", ...vient(t, a, 0, fin, "gauche") }}>
        <div style={{ opacity: 1 - v, transform: `translateX(${-v * 60}px)` }}>
          <div style={{ ...valeur, fontSize: 46, marginBottom: 26 }}>Votre adresse e-mail</div>
          <div style={{ height: 110, borderRadius: 26, boxShadow: `inset 0 0 0 4px ${C.violet}`, display: "flex", alignItems: "center", padding: "0 30px" }}>
            <Tape t={t} a={a + 0.4} texte="aicha@exemple.com" vitesse={16} style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 40, color: C.encre }} />
          </div>
          <div style={{ marginTop: 40, padding: "30px 0", borderRadius: 999, textAlign: "center", backgroundColor: t > envoi ? C.accent : C.violet, color: C.blanc, fontFamily: P.texte, fontWeight: 700, fontSize: 34, transform: `scale(${t > envoi - 0.1 && t < envoi + 0.2 ? 0.95 : 1})` }}>Envoyer ma demande</div>
        </div>
        <div style={{ position: "absolute", inset: 0, display: "flex", flexDirection: "column", alignItems: "center", paddingTop: 70, gap: 24, opacity: v, transform: `scale(${0.9 + 0.1 * v})` }}>
          <div style={{ width: 150, height: 150, borderRadius: 99, backgroundColor: C.violet, display: "flex", alignItems: "center", justifyContent: "center", boxShadow: `0 0 0 ${24 * v}px ${rgba(C.violet, 0.12)}` }}>
            <Icone nom="coche" taille={90} couleur={C.blanc} />
          </div>
          <div style={{ ...valeur, fontSize: 50 }}>Votre demande est en cours</div>
        </div>
      </div>
      <Appui t={t} a={envoi} x={BOUTON_ENVOYER.x} y={BOUTON_ENVOYER.y} />
    </>
  );
};

/** r1 : la direction répond (une notification tombe), puis les jours et l'heure ; il se penche depuis le coin. */
const PlanR1: React.FC<{ t: number }> = ({ t }) => {
  const a = debutPlan("r1");
  const fin = finPlan("r1");
  const jours = quand("r1", "Puis") + 0.3;
  const heure = jours + 1.1;
  const JOURS = ["Lun", "Mar", "Mer", "Jeu", "Ven", "Sam", "Dim"];
  const choisis = [1, 3, 5];
  const rep = courbe((t - a) / 0.4) * (1 - courbe((t - jours + 0.4) / 0.3));
  const cr = courbe((t - jours + 0.3) / 0.35);
  const place = courbe((t - heure) / 0.45);
  return (
    <>
      <div style={{ ...carte, top: 560, height: 170, display: "flex", alignItems: "center", gap: 24, padding: "0 34px", boxSizing: "border-box", opacity: rep, transform: `translateY(${(1 - courbe((t - a) / 0.4)) * -160}px)` }}>
        <div style={{ width: 90, height: 90, borderRadius: 24, backgroundColor: C.violet, display: "flex", alignItems: "center", justifyContent: "center" }}>
          <Icone nom="cloche" taille={52} couleur={C.blanc} />
        </div>
        <div>
          <div style={{ ...libelle, fontSize: 26 }}>Rewayah Academy</div>
          <div style={{ ...valeur, fontSize: 38, marginTop: 4 }}>Votre demande est acceptée</div>
        </div>
      </div>
      <div style={{ ...carte, top: 500, height: 600, padding: "38px 38px", boxSizing: "border-box", opacity: cr * (1 - courbe((t - fin) / 0.25)), transform: `translateY(${(1 - cr) * 80}px)` }}>
        <div style={{ ...libelle, color: C.violet, fontWeight: 700 }}>Choisir un créneau</div>
        <div style={{ ...valeur, fontSize: 42, margin: "8px 0 22px" }}>Choisissez vos trois jours</div>
        <div style={{ display: "flex", gap: 10 }}>
          {JOURS.map((j, i) => {
            const r = choisis.indexOf(i);
            const c = r >= 0 ? courbe((t - jours - r * 0.25) / 0.2) : 0;
            return <div key={j} style={{ flex: 1, height: 84, borderRadius: 20, display: "flex", alignItems: "center", justifyContent: "center", fontFamily: P.texte, fontWeight: 700, fontSize: 26, color: c > 0.5 ? C.blanc : C.encre, backgroundColor: c > 0.5 ? C.violet : C.creux }}>{j}</div>;
          })}
        </div>
        <div style={{ marginTop: 26, borderRadius: 28, padding: "24px 28px", boxShadow: `inset 0 0 0 3px ${C.lavande}`, backgroundColor: C.lilasPale, opacity: place, transform: `translateY(${(1 - place) * 30}px)` }}>
          <div style={{ ...libelle, color: C.violet, fontWeight: 700 }}>Place disponible</div>
          <div style={{ ...valeur, fontSize: 38, marginTop: 6 }}>Mar · Jeu · Sam, 18:00</div>
          <div style={{ display: "flex", gap: 10, marginTop: 14, flexWrap: "wrap" }}>
            {["Enfants, 8 à 11 ans", "En français", "60 min par séance"].map((x) => (
              <span key={x} style={{ fontFamily: P.texte, fontWeight: 700, fontSize: 23, padding: "9px 16px", borderRadius: 999, backgroundColor: C.carte, color: C.lavisTexte }}>{x}</span>
            ))}
          </div>
        </div>
      </div>
    </>
  );
};

/** r2 : le suivi de chacun (les onglets de la famille), puis la page du Coran en grand. */
const PlanR2: React.FC<{ t: number }> = ({ t }) => {
  const a = debutPlan("r2");
  const fin = finPlan("r2");
  const page = quand("r2", "sa page") - 0.2;
  const vPage = courbe((t - page) / 0.5);
  const chacun = quand("r2", "chacun");
  const lignes = [
    { titre: "Étape du programme", texte: "Les sourates courtes", mot: "son étape" },
    { titre: "Sourates validées", texte: "7 sur 17", mot: "ses sourates" },
  ];
  const tabs = [{ l: "I", n: "Ibrahim" }, { l: "M", n: "Mariam" }, { l: "A", n: "Vous" }];
  return (
    <>
      <div style={{ ...carte, left: 440, width: 590, top: 300, height: 640, padding: "30px 30px", boxSizing: "border-box", ...vient(t, a, 0, page + 0.1, "droite") }}>
        <div style={{ display: "flex", gap: 10, marginBottom: 26 }}>
          {tabs.map((x, n) => {
            const u = t - chacun + 0.2 - n * 0.15;
            const pulse = courbe(u / 0.2) * (1 - courbe((u - 0.3) / 0.2));
            return (
              <div key={x.n} style={{ display: "flex", alignItems: "center", gap: 10, padding: "10px 16px 10px 10px", borderRadius: 999, backgroundColor: n === 0 ? C.lilasPale : C.creux, boxShadow: n === 0 ? `inset 0 0 0 3px ${C.violet}` : "none", transform: `scale(${1 + 0.1 * pulse})` }}>
                <Avatar lettre={x.l} teinte={["#CDB6FA", "#E6D8FD", "#B79BF0"][n]} taille={48} />
                <span style={{ fontFamily: P.texte, fontWeight: 700, fontSize: 24, color: C.encre }}>{x.n}</span>
              </div>
            );
          })}
        </div>
        <div style={{ ...valeur, fontSize: 38, marginBottom: 20 }}>Où en est Ibrahim</div>
        {lignes.map((r) => {
          const al = courbe((t - quand("r2", r.mot) + 0.1) / 0.3);
          return (
            <div key={r.titre} style={{ borderRadius: 24, padding: "20px 24px", marginBottom: 14, backgroundColor: rgba(C.lilasPale, al), boxShadow: `inset 0 0 0 ${3 * al}px ${rgba(C.lavande, al)}` }}>
              <div style={libelle}>{r.titre}</div>
              <div style={{ ...valeur, fontSize: 36, marginTop: 4 }}>{r.texte}</div>
            </div>
          );
        })}
      </div>
      {vPage > 0 && (
        <div style={{ position: "absolute", left: 0, right: 0, top: 290, height: 760, opacity: vPage * (1 - courbe((t - fin) / 0.25)), transform: `scale(${0.7 + 0.3 * vPage})` }}>
          <div style={{ ...carte, left: 40, width: W - 80, top: 0, height: 760, overflow: "hidden" }}>
            <PageMushaf echelle={1.5} v={1} />
          </div>
        </div>
      )}
    </>
  );
};

/** f1 : retour à la barre d'adresse (la boucle), et il appuie sur « Abonnez-vous ». */
const PlanF1: React.FC<{ t: number }> = ({ t }) => {
  const a = debutPlan("f1");
  const suite = quand("f1", "Abonnez-vous");
  const appui = suite + 0.45;
  return (
    <>
      <div style={{ ...carte, left: 40, width: W - 80, top: 300, height: 200, padding: "36px 34px", boxSizing: "border-box", ...vient(t, a, 0, Infinity, "loin") }}>
        <div style={{ height: 128, borderRadius: 64, backgroundColor: C.creux, display: "flex", alignItems: "center", gap: 22, padding: "0 36px", boxShadow: `inset 0 0 0 5px ${C.violet}` }}>
          <Icone nom="loupe" taille={46} couleur={C.doux} />
          <span style={{ fontFamily: P.texte, fontWeight: 800, fontSize: 56, color: C.encre }}>rewayahacademy.com</span>
        </div>
      </div>
      <div style={{ position: "absolute", left: 120, top: 690, display: "flex", alignItems: "center", gap: 26, ...vient(t, suite - 0.2, 0, Infinity, "gauche") }}>
        <div style={{ padding: "24px 40px", borderRadius: 999, backgroundColor: t > appui ? C.accent : C.violet, color: C.blanc, fontFamily: P.texte, fontWeight: 800, fontSize: 36, transform: `scale(${t > appui - 0.1 && t < appui + 0.2 ? 0.93 : 1})` }}>Abonnez-vous</div>
        <div style={{ fontFamily: P.texte, fontWeight: 600, fontSize: 30, color: C.doux, lineHeight: 1.3 }}>Prochaine vidéo :<br /><span style={{ color: C.encre, fontWeight: 800 }}>la classe en direct</span></div>
      </div>
      <Appui t={t} a={appui} x={BOUTON_ABONNER.x} y={BOUTON_ABONNER.y} />
    </>
  );
};

const PLANS: Record<string, React.FC<{ t: number }>> = { o1: PlanO1, o2: PlanO2, h1: PlanH1, h2: PlanH2, h3: PlanH3, h4: PlanH4, h5: PlanH5, i1: PlanI1, s1: PlanS1, s2: PlanS2, s3: PlanS3, s4: PlanS4, r1: PlanR1, r2: PlanR2, f1: PlanF1 };

// ---------- Les bruits de geste, aux mêmes instants que les gestes dessinés ----------
const GESTES = () => {
  const frappe = quand("s1", "tapez") + 0.2;
  const jours = quand("r1", "Puis") + 0.3;
  return {
    frappes: [[frappe, 18 / 14], [debutPlan("s4") + 0.4, 17 / 16]] as [number, number][],
    appuis: [frappe + 18 / 14 + 0.7, quand("s2", "S'inscrire") + 0.3, quand("s3", "Vous") - 0.2, quand("s3", "votre enfant") - 0.2, quand("s3", "plusieurs") - 0.2, quand("s4", "vous envoyez") + 0.25, jours, jours + 0.25, jours + 0.5, quand("f1", "Abonnez-vous") + 0.45],
  };
};

// ---------- La vidéo ----------
export const CommentSInscrire: React.FC = () => {
  const t = useCurrentFrame() / FORMAT.ips;
  const parle = LIGNES.some((l) => t >= DEBUT[l.id] && t < DEBUT[l.id] + DUREES[l.id]) ? 1 : 0;
  const montre = (id: string) => t > debutPlan(id) - 0.3 && t < finPlan(id) + 0.35;
  const u = poseA(t);
  const pleinCadre = t > debutPlan("h4") - 0.1 && t < finPlan("h4") + 0.2;
  return (
    <AbsoluteFill style={{ backgroundColor: C.toile, overflow: "hidden" }}>
      <div style={{ position: "absolute", right: -380, top: -420, width: 1300, height: 1300, borderRadius: "50%", background: `radial-gradient(circle, ${rgba(C.lilas, 0.55)}, transparent 65%)` }} />
      <div style={{ position: "absolute", inset: 0, transform: camera(t) }}>
        {IDS.filter(montre).map((id) => {
          const Plan = PLANS[id];
          return <Plan key={id} t={t} />;
        })}
      </div>
      <Compteur t={t} />
      <Ustadh x={u.x} y={u.y} taille={u.taille} temps={t} parle={parle} sens={u.sens} penche={u.penche} regard={u.regard} cible={u.cible} doigt={u.doigt} geste={u.cible ? 0 : 0.6} />
      <SousTitre t={t} />
      <div style={{ position: "absolute", left: 0, right: 0, top: 1236, textAlign: "center", opacity: t > debutPlan("h2") && !pleinCadre ? 1 : 0 }}>
        <span style={{ fontFamily: P.texte, fontSize: 21, fontWeight: 600, color: C.doux, padding: "6px 16px", borderRadius: 99, backgroundColor: rgba(C.toile, 0.85) }}>Écrans de démonstration · prénoms fictifs · voix de synthèse</span>
      </div>
      <Grain force={0.04} />
      {LIGNES.map((l) => <Son key={l.id} fichier={`inscrire2/${l.id}.wav`} a={DEBUT[l.id]} />)}
      {IDS.slice(1).map((id) => <Son key={id} fichier="inscrire/passage.wav" a={debutPlan(id) - 0.1} volume={0.5} />)}
      <Son fichier="inscrire/toc.wav" a={TOCS[0] - 0.02} volume={0.9} />
      {GESTES().frappes.map(([a, d], i) => <Son key={`f${i}`} fichier="inscrire/frappe.wav" a={a} duree={d} volume={0.55} />)}
      {GESTES().appuis.map((a, i) => <Son key={`a${i}`} fichier="inscrire/appui.wav" a={a} volume={0.8} />)}
    </AbsoluteFill>
  );
};
