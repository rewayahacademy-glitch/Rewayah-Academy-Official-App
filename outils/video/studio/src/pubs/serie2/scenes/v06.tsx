/**
 * Illustrations de la vidéo 6, « Qui vous écoute ? ». Les deux versions (dialogue V06D, seul V06S) partagent ces dessins et
 * donnent chacune leurs instants (`Reperes`), toujours tirés des mots dits.
 * Zone de l'image : y 280 à 1000, x 56 à 1024. Rien ne descend sur les sous-titres.
 */
import React from "react";
import { Img, staticFile } from "remotion";
import { borne, C, melange, P, rgba } from "../../../marque/jetons";
import { DOUX, glisse, mix, Ouverture, piste, ressort, VIF } from "../moteur2";
import type { Moteur, Ressort } from "../temps";

/** Les instants dont les scènes ont besoin ; les deux versions (dialogue, seul) donnent les leurs. */
export type Reperes = Record<string, number>;
type Scene = React.FC<{ t: number; m: Moteur; r: Reperes }>;

const PROFOND = "#4E2983";
const CALME: Ressort = { vitesse: 9, amorti: 1 };
const plein: React.CSSProperties = { position: "absolute", left: 0, top: 0 };
const Toile: React.FC<{ children: React.ReactNode; style?: React.CSSProperties }> = ({ children, style }) => (
  <svg style={{ ...plein, overflow: "visible", ...style }} width={1080} height={1920}>{children}</svg>
);

// ---------- A. L'erreur répétée cent fois ----------
const N = 27, PAS = 34, LARG = 18, X0 = 540 - ((N - 1) * PAS) / 2, CY = 694;
const HAUT = [56, 96, 150, 112, 204, 262, 184, 126, 226, 300, 238, 164, 98, 146, 232, 282, 214, 156, 248, 190, 124, 172, 232, 144, 92, 124, 60];
/** Les barres fausses : ce qui les distingue des autres (hauteur, décalage, penchant), qui s'efface à chaque passage. */
const FAUX: Record<number, { dh: number; dy: number; rot: number }> = {
  16: { dh: -70, dy: -40, rot: -14 }, 17: { dh: 96, dy: 34, rot: 10 }, 18: { dh: -110, dy: -30, rot: -8 }, 19: { dh: 60, dy: 40, rot: 15 },
};
const XFAUX = X0 + 17.5 * PAS;

/**
 * Une voix en barres rondes ; un groupe est faux (anguleux, sombre, de travers). On la rejoue : ×1, ×2, ×3 … ×100 ; à chaque
 * passage le groupe ressemble un peu plus aux autres, et à ×100 on ne sait plus où il était.
 * Repères : debut, erreur, repete, plus (le compteur arrive à 100), fin.
 */
export const Onde: Scene = ({ t, r }) => {
  const { debut, erreur, repete, plus, fin } = r;
  if (t < debut || t > fin + 0.3) return null;
  const k = borne((t - repete) / (plus - repete));
  const n = Math.pow(100, k), nAff = Math.min(100, Math.floor(n + 1e-4));
  // La tête de lecture : un premier passage jusqu'à l'erreur, puis les passages comptés, de plus en plus vite.
  const vite = t < repete ? 0 : glisse(n, 3.2, 6.5);
  const xg = 17.5 / (N - 1), a0 = debut + 0.32;
  const pos = t < erreur ? mix(0, xg, borne((t - a0) / (erreur - a0))) : t < repete ? mix(xg, 1, borne((t - erreur) / (repete - erreur))) : n >= 100 ? 1 : n - Math.floor(n);
  const faux = ressort(t, erreur - 0.06, VIF) * (1 - k);
  const sortie = (i: number) => glisse(t, fin - 0.26 + i * 0.004, fin - 0.08 + i * 0.004);
  const cent = ressort(t, plus, { vitesse: 20, amorti: 0.62 });
  const etiq = ressort(t, erreur + 0.02, VIF), etiqFin = glisse(t, plus - 0.04, plus + 0.26);
  const compte = ressort(t, erreur + 0.3, VIF);
  const saut = nAff < 9 && t > repete ? 0.16 * Math.exp(-(n - Math.floor(n)) * 5) : 0;
  const piste0 = X0 - LARG / 2, pisteL = (N - 1) * PAS + LARG;
  return (
    <>
      <Toile>
        {HAUT.map((h0, i) => {
          const e = ressort(t, debut + 0.1 + Math.abs(i - 13) * 0.02, VIF) * (1 - sortie(i));
          const vie = 1 + 0.09 * Math.sin(t * 5.1 + i * 0.9) + 0.05 * Math.sin(t * 3.3 + i * 2.3) + 0.05 * vite * Math.sin(t * 6.4 + i * 1.7);
          const onde = Math.exp(-Math.pow((i / (N - 1) - pos) / 0.065, 2)) * 0.3 * (1 - vite) * (t > a0 ? 1 : 0);
          const f = FAUX[i], w = f ? faux : 0;
          const h = Math.max(LARG, (h0 * (vie + onde) + (f?.dh ?? 0) * w) * e);
          const l = mix(LARG, 26, w);
          return (
            <rect key={i} x={-l / 2} y={-h / 2} width={l} height={h} rx={(l / 2) * (1 - w)} fill={melange(C.blanc, C.encre, w)} opacity={borne(e * 3)}
              transform={`translate(${X0 + i * PAS} ${CY + (f?.dy ?? 0) * w}) rotate(${(f?.rot ?? 0) * w})`} />
          );
        })}
        {/* La piste de lecture, sous la voix. */}
        <g opacity={ressort(t, debut + 0.25, DOUX) * (1 - sortie(0))}>
          <rect x={piste0} y={CY + 196} width={pisteL} height={8} rx={4} fill={rgba(C.blanc, 0.26)} />
          <rect x={piste0} y={CY + 196} width={Math.max(8, pisteL * mix(pos, 1, vite))} height={8} rx={4} fill={C.blanc} />
          <circle cx={piste0 + pisteL * pos} cy={CY + 200} r={13 * (1 - vite)} fill={C.blanc} />
        </g>
      </Toile>
      {/* L'étiquette de l'erreur : elle s'en va quand plus personne ne l'entend. */}
      <div style={{ position: "absolute", left: XFAUX - 150, width: 300, top: CY - 296, display: "flex", flexDirection: "column", alignItems: "center", transformOrigin: "50% 100%",
        transform: `translateY(${(1 - etiq) * -26 + etiqFin * 30}px) scale(${mix(0.6, 1, etiq) * (1 - 0.5 * etiqFin)})`, opacity: borne(etiq * 2) * (1 - etiqFin) }}>
        <div style={{ padding: "9px 26px 12px", borderRadius: 999, backgroundColor: C.encre, color: C.blanc, fontFamily: P.titre, fontWeight: 800, fontSize: 40, letterSpacing: -0.8 }}>erreur</div>
        <svg width={32} height={16} style={{ marginTop: -1 }}><path d="M 2 0 L 16 14 L 30 0 Z" fill={C.encre} /></svg>
      </div>
      {/* Le compteur. */}
      <div style={{ position: "absolute", left: 0, right: 0, top: 286, display: "flex", justifyContent: "center", opacity: borne(compte * 2) * (1 - sortie(0)), transform: `translateY(${(1 - compte) * 30 - sortie(0) * 24}px)` }}>
        <div style={{ position: "relative", padding: "0 34px 6px", transform: `scale(${1 + saut + 0.1 * (cent - ressort(t, plus + 0.12, DOUX))})` }}>
          <div style={{ position: "absolute", inset: 0, borderRadius: 30, backgroundColor: C.lilas, opacity: borne(cent * 1.5), transform: `scale(${mix(0.7, 1, cent)})` }} />
          <span style={{ position: "relative", fontFamily: P.titre, fontWeight: 800, fontSize: 112, lineHeight: 1.05, letterSpacing: -4, color: melange(C.blanc, C.encre, borne(cent * 1.5)), fontVariantNumeric: "tabular-nums" }}>
            <span style={{ fontSize: 84, marginRight: 6 }}>×</span>{nAff}
          </span>
        </div>
      </div>
    </>
  );
};

// ---------- B. Chaque nuit de Ramadan ----------
const ARABE = "كَانَ يَلْقَاهُ فِي كُلِّ لَيْلَةٍ مِنْ رَمَضَانَ فَيُدَارِسُهُ الْقُرْآنَ";
const arche = (x: number, sol: number, r: number, haut: number) => `M ${x - r} ${sol} L ${x - r} ${haut + r} A ${r} ${r} 0 0 1 ${x + r} ${haut + r} L ${x + r} ${sol} Z`;
/** Trente points le long d'une arche : les trente nuits. */
const NUITS = (() => {
  const R = 250, cy = 664, sol = 806, jambe = sol - cy, arc = Math.PI * R, pas = (2 * jambe + arc) / 29;
  return Array.from({ length: 30 }, (_, i) => {
    const d = i * pas;
    if (d < jambe) return { x: 540 - R, y: sol - d };
    if (d > jambe + arc) return { x: 540 + R, y: cy + (d - jambe - arc) };
    const a = Math.PI - (d - jambe) / R;
    return { x: 540 + R * Math.cos(a), y: cy - R * Math.sin(a) };
  });
})();

/**
 * La nuit : le Livre ouvert sur son pupitre, éclairé ; deux noms écrits, jamais de figure ; trente lumières ; le hadith.
 * Repères : debut, livre, question (facultatif), prophete, jibril, nuits, nuitsFin, arabe, ferme.
 */
export const Nuits: Scene = ({ t, r }) => {
  const { debut, livre, question, prophete, jibril, nuits, nuitsFin, arabe, ferme } = r;
  const lum = ressort(t, livre, CALME), lum2 = ressort(t, livre + 0.16, CALME);
  const clairA = melange(C.nuitViolette, C.violet, 0.2), clairB = melange(C.nuitViolette, C.violet, 0.46);
  const eP = ressort(t, prophete, DOUX), eJ = ressort(t, jibril, DOUX);
  const eQ = question === undefined ? eJ : ressort(t, question, DOUX);
  const versJ = glisse(t, jibril - 0.04, jibril + 0.3);
  const mots = ARABE.split(" ");
  const eRef = ressort(t, arabe + 0.55, DOUX);
  return (
    <Ouverture t={t} a={debut} fin={ferme} couleur={C.nuitViolette}>
      <Toile>
        {/* La lumière : deux aplats en arche, du sol vers le haut. */}
        <g style={{ transformOrigin: "540px 806px", transform: `scaleY(${lum})` }} opacity={borne(lum * 3)}><path d={arche(540, 806, 176, 462)} fill={clairA} /></g>
        <g style={{ transformOrigin: "540px 806px", transform: `scaleY(${lum2})` }} opacity={borne(lum2 * 3)}><path d={arche(540, 806, 122, 528)} fill={clairB} /></g>
        {NUITS.map((p, i) => {
          const e = ressort(t, nuits + (i * (nuitsFin - nuits)) / 29, { vitesse: 16, amorti: 1 });
          const veille = ressort(t, debut + 0.3 + i * 0.012, DOUX);
          return (
            <g key={i}>
              <circle cx={p.x} cy={p.y} r={5 * veille} fill={melange(C.nuitViolette, C.violet, 0.5)} />
              <circle cx={p.x} cy={p.y} r={16 * e} fill={rgba(C.lilas, 0.2)} />
              <circle cx={p.x} cy={p.y} r={(8 + 0.7 * Math.sin(t * 1.6 + i * 1.3)) * e} fill={C.blanc} />
            </g>
          );
        })}
      </Toile>
      {/* Le Livre sur son pupitre (figurine officielle), dans la lumière. */}
      <Img src={staticFile("silhouette/pupitre-livre-ouvert.svg")} style={{ position: "absolute", left: 540 - 300 * 0.82, top: 806 - 540 * 0.82, width: 600 * 0.82, height: 600 * 0.82, opacity: borne(ressort(t, debut + 0.2, DOUX) * 2) }} />
      {/* Les deux noms, en lettres seulement. */}
      <div style={{ position: "absolute", left: 0, right: 0, top: 286, height: 100, display: "flex", justifyContent: "center", alignItems: "center", fontFamily: P.titre, fontWeight: 800, fontSize: 58, letterSpacing: -1.6, color: C.blanc, whiteSpace: "nowrap" }}>
        <div style={{ width: 452 * eP, height: 100, overflow: "hidden", opacity: borne(eP * 1.6) }}>
          <div style={{ width: 452, height: 100, display: "flex", alignItems: "center", justifyContent: "flex-end", paddingRight: 30, boxSizing: "border-box" }}>
            Le Prophète<span style={{ fontFamily: P.arabe, fontSize: 62, fontWeight: 400, marginLeft: 14, letterSpacing: 0 }}>ﷺ</span>
          </div>
        </div>
        <div style={{ position: "relative", width: question === undefined ? 226 * eJ : mix(84, 226, eJ), height: 84, borderRadius: 26, backgroundColor: C.lilas, color: C.encre, opacity: borne(eQ * 2), transform: `scale(${mix(0.8, 1, eQ)})`, overflow: "hidden" }}>
          {question !== undefined && <div style={{ position: "absolute", inset: 0, display: "flex", alignItems: "center", justifyContent: "center", opacity: 1 - versJ, transform: `translateY(${-versJ * 34}px)` }}>?</div>}
          <div style={{ position: "absolute", left: "50%", top: 0, bottom: 0, width: 226, marginLeft: -113, display: "flex", alignItems: "center", justifyContent: "center", opacity: versJ, transform: `translateY(${(1 - versJ) * 34}px)` }}>Jibril</div>
        </div>
      </div>
      {/* Le hadith, mot à mot, de droite à gauche. */}
      <div style={{ position: "absolute", left: 40, right: 40, top: 826, textAlign: "center", direction: "rtl", fontFamily: P.arabe, fontSize: 57, lineHeight: 1.7, color: C.blanc, whiteSpace: "nowrap" }}>
        {mots.map((w, i) => {
          const e = ressort(t, arabe + i * 0.07, CALME);
          return <span key={i} style={{ display: "inline-block", marginLeft: i + 1 < mots.length ? "0.24em" : 0, opacity: borne(e * 1.5), transform: `translateY(${(1 - e) * 14}px)` }}>{w}</span>;
        })}
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 940, textAlign: "center", fontFamily: P.texte, fontWeight: 600, fontSize: 27, color: rgba(C.blanc, 0.78), opacity: borne(eRef * 1.5), transform: `translateY(${(1 - eRef) * 10}px)` }}>Al-Boukhari 6</div>
    </Ouverture>
  );
};

// ---------- C. La sourate la plus facile ----------
const CARTES = [
  { ar: "النَّاس", fr: "An-Nâs", x: 222 },
  { ar: "الإِخْلَاص", fr: "Al-Ikhlâs", x: 540 },
  { ar: "الفَاتِحَة", fr: "Al-Fatiha", x: 858 },
];
const CL = 270, CH = 340, YC = 612, SOL_C = 952;
const Carte: React.FC<{ ar: string; fr: string; x: number; y: number; k?: number; rot?: number; op?: number; voile?: number }> = ({ ar, fr, x, y, k = 1, rot = 0, op = 1, voile = 0 }) => (
  <div style={{ position: "absolute", left: x - CL / 2, top: y - CH / 2, width: CL, height: CH, borderRadius: 36, backgroundColor: melange(C.blanc, C.lavande, voile), opacity: op, transform: `rotate(${rot}deg) scale(${k})`,
    display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "center" }}>
    <div style={{ fontFamily: P.arabe, fontSize: 78, lineHeight: 1.5, color: C.encre, direction: "rtl", marginTop: -14 }}>{ar}</div>
    <div style={{ width: 44, height: 6, borderRadius: 3, backgroundColor: C.lilas, margin: "8px 0 20px" }} />
    <div style={{ fontFamily: P.titre, fontWeight: 700, fontSize: 36, letterSpacing: -0.8, color: PROFOND }}>{fr}</div>
  </div>
);
/** Une figurine officielle, posée au sol en (x, sol) ; `pied` : l'abscisse de son pied dans le fichier ; `coupe` : ce qu'on garde du fichier. */
const Figurine: React.FC<{ nom: string; x: number; sol: number; k: number; pied: number; penche?: number; coupe?: string; style?: React.CSSProperties }> = ({ nom, x, sol, k, pied, penche = 0, coupe, style }) => (
  <div style={{ position: "absolute", left: x - pied * k, top: sol - 540 * k, width: 600 * k, height: 600 * k, transformOrigin: `${pied * k}px ${540 * k}px`, transform: `rotate(${penche}deg)`, ...style }}>
    <Img src={staticFile(`silhouette/${nom}.svg`)} style={{ width: 600 * k, height: 600 * k, clipPath: coupe }} />
  </div>
);
const Ombre: React.FC<{ x: number; l: number; e: number }> = ({ x, l, e }) => <ellipse cx={x} cy={SOL_C + 2} rx={(l / 2) * e} ry={9 * e} fill={melange(C.violet, PROFOND, 0.75)} />;
const UK = 1.45, UX = 105;
const COUPE_PROF = "polygon(0 0, 58% 0, 58% 66%, 41.67% 66%, 41.67% 70.08%, 39.17% 70.08%, 39.67% 75.5%, 41.67% 75.58%, 41.67% 100%, 0 100%)";
const COUPE_LIVRE = "polygon(39% 66.67%, 61% 66.67%, 61% 91%, 39% 91%)";
const COUPE_ELEVE = "polygon(61% 0, 100% 0, 100% 100%, 61.83% 100%, 61.83% 66.67%, 61% 66.67%)";
/** Les erreurs cachées : la même forme que les barres fausses de la scène A. */
const MARQUES = [{ x: 466, y: 792, rot: -12 }, { x: 606, y: 842, rot: 10 }, { x: 486, y: 902, rot: 7 }];
/** Écart entre deux erreurs trouvées (s) ; les versions s'en servent pour caler leurs sons. */
export const PAS_ERREUR = 0.3;
/** Les trois arcs du fichier `ondes-sonores` retourné (ils vont vers la gauche), chacun dans sa découpe. */
const ARCS = ["polygon(40% 30%, 49% 30%, 49% 70%, 40% 70%)", "polygon(50% 22%, 64.2% 22%, 64.2% 78%, 50% 78%)", "polygon(62% 10%, 85% 10%, 85% 92%, 62% 92%, 62% 78%, 64.2% 78%, 64.2% 22%, 62% 22%)"];

/**
 * Trois sourates courtes ; celle qu'on connaît le mieux se lève ; on la récite à quelqu'un qui sait (il suit dans le Livre et
 * se penche pour écouter) ; puis la carte se soulève comme un couvercle : les erreurs étaient dessous, la lumière les trouve.
 * Repères : cartes, choix, recite, sait, sortie1 (facultatif : tout sort, la carte revient ensuite), retour, couvercle, trouve, fin.
 */
export const Sourates: Scene = ({ t, r }) => {
  const { cartes, choix, recite, sait, sortie1, retour, couvercle, trouve, fin } = r;
  if (t < cartes - 0.2 || t > fin + 0.3) return null;
  const coupure = sortie1 !== undefined;
  const finPartie = sortie1 ?? retour;
  const revenue = t >= retour;
  const sortie = glisse(t, fin - 0.24, fin - 0.04);
  const eChoix = ressort(t, choix, VIF), eRecite = ressort(t, recite, DOUX), eRetour = ressort(t, retour, DOUX);
  const leve = ressort(t, couvercle, { vitesse: 12, amorti: 0.8 }) - 0.05 * glisse(t, couvercle - 0.12, couvercle - 0.02) * (1 - glisse(t, couvercle, couvercle + 0.1));
  // La carte choisie : parmi les trois, puis au-dessus de l'élève, puis au centre, puis soulevée.
  const A = CARTES[2];
  const arrive = ressort(t, cartes + 0.4, VIF);
  const levee = eChoix * (1 - eRecite);
  let cx: number, cy: number, ck: number, cop: number;
  if (coupure && revenue) {
    // Version à deux : elle revient par le haut après la bulle.
    cx = 540; cy = 740 - (1 - eRetour) * 130; ck = 1.2; cop = borne(eRetour * 2.4);
  } else {
    const versEleve = eRecite - (coupure ? 0 : eRetour);
    cx = mix(A.x, 540, coupure ? 0 : eRetour) + versEleve * (800 - A.x);
    cy = YC + (1 - arrive) * 90 - 46 * levee + versEleve * (462 - YC) + (coupure ? 0 : eRetour * (740 - YC));
    ck = (1 + 0.08 * levee) * mix(1, 0.46, versEleve) * (coupure ? 1 : mix(1, 1.2, eRetour));
    cop = borne(arrive * 2.2) * (coupure ? 1 - glisse(t, finPartie, finPartie + 0.2) : 1);
  }
  cy -= leve * 236 + sortie * 40;
  cop *= 1 - sortie;
  // Les figurines.
  const part = (d: number) => ressort(t, recite + d, VIF) * (1 - glisse(t, finPartie - 0.02, finPartie + 0.2));
  const eProf = part(0.1), eEleve = part(0.02);
  const penche = piste([[recite, 0], [sait - 0.14, -1.5], [sait - 0.02, 5]], t, { vitesse: 10, amorti: 0.8 });
  const voix = borne((t - recite - 0.55) / 0.3) * (1 - glisse(t, finPartie - 0.1, finPartie + 0.05));
  // La lumière passe d'une erreur à l'autre.
  const quandM = (i: number) => trouve + i * PAS_ERREUR;
  const lx = piste(MARQUES.map((p, i) => [quandM(i) - 0.16, p.x] as [number, number]), t, { vitesse: 20, amorti: 0.9 });
  const ly = piste(MARQUES.map((p, i) => [quandM(i) - 0.16, p.y] as [number, number]), t, { vitesse: 20, amorti: 0.9 });
  const eLum = ressort(t, trouve - 0.2, VIF) * (1 - glisse(t, quandM(2) + 0.25, quandM(2) + 0.5));
  return (
    <>
      {/* Partie 2 : l'élève récite, celui qui sait suit dans le Livre et se penche. */}
      {t > recite && t < finPartie + 0.3 && (
        <>
          <Toile>
            <Ombre x={UX + 130 * UK} l={300} e={eProf} /><Ombre x={UX + 300 * UK} l={150} e={eProf} /><Ombre x={UX + 470 * UK} l={240} e={eEleve} />
          </Toile>
          {/* Elles montent du sol, comme les arches de la série. Figurine officielle « un-a-un », en trois découpes : celui qui sait (il se penche), le Livre, l'élève. */}
          <Figurine nom="un-a-un" x={UX + 130 * UK} sol={SOL_C} k={UK} pied={130} penche={penche} coupe={COUPE_PROF} style={{ opacity: borne(eProf * 8), scale: `1 ${Math.max(0, eProf)}` }} />
          <Figurine nom="un-a-un" x={UX + 130 * UK} sol={SOL_C} k={UK} pied={130} coupe={COUPE_LIVRE} style={{ opacity: borne(eProf * 8), scale: `1 ${Math.max(0, eProf)}` }} />
          <Figurine nom="un-a-un" x={UX + 470 * UK} sol={SOL_C} k={UK} pied={470} coupe={COUPE_ELEVE} penche={1.8 * Math.sin((t - recite) * 5.2) * voix}
            style={{ opacity: borne(eEleve * 8), scale: `1 ${Math.max(0, eEleve)}` }} />
          {/* La récitation voyage de l'élève vers celui qui écoute. */}
          {ARCS.map((coupe, i) => {
            const u = ((((t - recite - 0.55) / 0.78 - i * 0.2) % 1) + 1) % 1;
            return (
              <div key={i} style={{ position: "absolute", left: 494, top: 426, width: 216, height: 216, opacity: voix * Math.pow(Math.sin(Math.PI * u), 0.7), transform: `rotate(16deg) translateX(${(0.5 - u) * 40}px) scaleX(-1)` }}>
                <Img src={staticFile("silhouette/ondes-sonores.svg")} style={{ width: 216, height: 216, clipPath: coupe }} />
              </div>
            );
          })}
        </>
      )}
      {/* Partie 3 : sous la carte, les erreurs. */}
      {revenue && (
        <Toile style={{ opacity: borne(eRetour * 3) * (1 - sortie) }}>
          <rect x={540 - 158} y={740 - 200} width={316} height={400} rx={40} fill={PROFOND} />
          {eLum > 0.01 && <rect x={lx - 56 * eLum} y={ly - 50 * eLum} width={112 * eLum} height={100 * eLum} rx={26} fill={C.lilas} />}
          {MARQUES.map((p, i) => {
            const vu = ressort(t, quandM(i), VIF), peur = 1 - 0.14 * Math.sin(Math.PI * borne((t - couvercle - 0.15) / 0.3));
            return (
              <g key={i} transform={`translate(${p.x} ${p.y})`}>
                <rect x={-48 * vu} y={-42 * vu} width={96 * vu} height={84 * vu} rx={22} fill={C.lilas} />
                <g transform={`rotate(${p.rot}) scale(${peur})`}>
                  <rect x={-27} y={-17} width={13} height={34} fill={C.encre} transform="rotate(-8 -20 0)" />
                  <rect x={-6} y={-29} width={13} height={58} fill={C.encre} />
                  <rect x={15} y={-12} width={13} height={30} fill={C.encre} transform="rotate(12 21 0)" />
                </g>
              </g>
            );
          })}
        </Toile>
      )}
      {/* Les deux autres cartes. */}
      {CARTES.slice(0, 2).map((c, i) => {
        const e = ressort(t, cartes + i * 0.2, VIF), part2 = glisse(t, recite - 0.04, recite + 0.2);
        if (part2 >= 1) return null;
        return <Carte key={c.fr} {...c} x={c.x - part2 * (140 + i * 60)} y={YC + (1 - e) * 90 + 12 * eChoix} k={1 - 0.06 * eChoix} op={borne(e * 2.2) * (1 - part2)} voile={0.42 * eChoix} />;
      })}
      <Carte ar={A.ar} fr={A.fr} x={cx} y={cy} k={ck} rot={-6 * leve} op={cop} />
      {/* « par cœur » : sur la carte choisie, tant qu'elle est levée. */}
      {(() => {
        const e = ressort(t, choix + 0.14, { vitesse: 20, amorti: 0.7 }) * (1 - glisse(t, recite - 0.06, recite + 0.14));
        if (e < 0.01) return null;
        return (
          <div style={{ position: "absolute", left: A.x - 130, width: 260, top: YC - 46 * eChoix + CH * 0.54 - 34, display: "flex", justifyContent: "center", opacity: borne(e * 2), transform: `scale(${mix(0.5, 1, e)})` }}>
            <div style={{ padding: "8px 26px 12px", borderRadius: 999, backgroundColor: C.encre, color: C.blanc, fontFamily: P.titre, fontWeight: 800, fontSize: 38, letterSpacing: -0.8 }}>par cœur</div>
          </div>
        );
      })()}
    </>
  );
};

// ---------- D. Envoyez ----------
// Tout le trajet reste au-dessus de la mention du haut (y 205 à 250).
const BEZ = [[150, 172], [330, 92], [640, 186], [1140, 100]];
const bez = (u: number) => {
  const v = 1 - u, c = [v * v * v, 3 * v * v * u, 3 * v * u * u, u * u * u];
  const d = [-3 * v * v, 3 * v * v - 6 * v * u, 6 * v * u - 3 * u * u, 3 * u * u];
  const p = (k: number[], j: number) => k.reduce((s, x, i) => s + x * BEZ[i][j], 0);
  return { x: p(c, 0), y: p(c, 1), a: (Math.atan2(p(d, 1), p(d, 0)) * 180) / Math.PI };
};
/** Un avion de papier part du titre et traverse le haut de l'image, au-dessus du texte. Repère : depart. */
export const Envoi: Scene = ({ t, r }) => {
  const { depart } = r;
  if (t < depart - 0.4 || t > depart + 1.6) return null;
  const nait = ressort(t, depart - 0.32, { vitesse: 20, amorti: 0.7 });
  const kk = borne((t - depart) / 1.05), u = Math.pow(kk, 1.9) * 0.4 + glisse(kk, 0, 1) * 0.6;
  const recul = glisse(t, depart - 0.12, depart - 0.02) * (1 - glisse(t, depart, depart + 0.1));
  const p = bez(u);
  return (
    <Toile>
      {Array.from({ length: 26 }, (_, i) => {
        const ui = ((i + 0.5) / 26) * 0.96;
        if (ui > u - 0.035) return null;
        const q = bez(ui), age = (u - ui) / 0.5;
        return <circle key={i} cx={q.x} cy={q.y} r={4.5} fill={C.blanc} opacity={0.85 * (1 - borne(age)) * (1 - glisse(t, depart + 0.95, depart + 1.3))} />;
      })}
      <g transform={`translate(${p.x - recul * 12} ${p.y + recul * 8}) rotate(${p.a + 5 * Math.sin(kk * 9) * (1 - kk)}) scale(${nait * 1.15})`}>
        <path d="M -30 -19 L 34 0 L -14 0 Z" fill={C.blanc} />
        <path d="M -14 0 L 34 0 L -30 19 Z" fill={C.lilas} />
        <path d="M -14 0 L 34 0 L -20 10 Z" fill={C.lavande} />
      </g>
    </Toile>
  );
};
