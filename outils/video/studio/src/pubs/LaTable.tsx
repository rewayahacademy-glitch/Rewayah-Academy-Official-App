/**
 * « La table », épisode 1 : « Que voit un parent ? » (plan : docs/current/marque/VIDEOS-PUBLICITAIRES-2026-12-19.md).
 *
 * Une pièce sombre, l'application (version ordinateur) projetée en grand sur un écran large, Praxis debout
 * sur la table. Praxis pose les questions d'un parent ; « Rewayah Academy » répond avec la voix par défaut
 * (non clonée : le directeur l'a préférée le 20/12/2026). Sa place est le micro, à gauche de la table.
 *
 * L'écran projeté joue l'application réelle, filmée dans la pile locale avec des comptes de démonstration
 * (famille Diallo, classe Al-Fajr, douze enseignants) : rien n'est flouté, rien n'est dessiné par-dessus
 * l'écran sauf le contour des lignes dont on parle et l'onde d'un clic (public/ecran/w1 à w4 et f5, et leur
 * dernière image figée). Les pays et les langues qui sortent de l'écran sont ceux de la liste filmée.
 *
 * Le découpage se calcule à partir de la durée de chaque réplique (DUREES) : changer une voix, c'est
 * changer un nombre.
 */
import React from "react";
import { AbsoluteFill, Img, OffthreadVideo, random, Sequence, staticFile, useCurrentFrame } from "remotion";
import { Icone, ICONES } from "../composants/ecrans/Icone";
import { Fin } from "../composants/Fin";
import { Praxis } from "../composants/Praxis";
import { Replique, SousTitres } from "../composants/SousTitres";
import { borne, C, FORMAT, halo, lisse, P, rgba, sortieDouce } from "../marque/jetons";
import { s, Son } from "./commun";
import { Telephone } from "../composants/Telephone";

// ---------- Le dialogue ----------
type Ligne = { id: string; qui: "praxis" | "ecole"; texte: string; apres?: number; ecart?: number };
const LIGNES: Ligne[] = [
  { id: "d1", qui: "ecole", texte: "Bienvenue. Ici, on parle de Rewayah Academy, notre école de Coran en ligne." },
  { id: "p1", qui: "praxis", texte: "Aujourd'hui, une question. Que voit un parent, dans l'application ?" },
  { id: "d2", qui: "ecole", texte: "D'abord, tous ses enfants, au même endroit. Un geste, et il passe de l'un à l'autre.", apres: 0.4 },
  { id: "p2", qui: "praxis", texte: "Et pour savoir où en est son enfant ?" },
  { id: "d3", qui: "ecole", texte: "Il ouvre sa classe. Il voit son étape, les sourates validées, et la page où la classe s'est arrêtée.", apres: 0.8 },
  { id: "p3", qui: "praxis", texte: "Et les enseignants, qui sont-ils ?" },
  { id: "d4", qui: "ecole", texte: "Le parent voit tous nos enseignants. Leur pays, et les langues qu'ils parlent.", apres: 1.4 },
  { id: "p4", qui: "praxis", texte: "Et pendant le cours ?" },
  { id: "d5a", qui: "ecole", texte: "Pendant le cours, votre enfant entre dans sa classe, avec son enseignant.", ecart: 0.35 },
  { id: "d5b", qui: "ecole", texte: "L'enseignant ouvre le Coran, et la page s'affiche chez chaque élève.", apres: 0.8 },
  { id: "p5", qui: "praxis", texte: "Merci ! À bientôt, pour une autre question." },
];
/** Durée de chaque fichier de voix (public/audio/table/<id>.wav), en secondes. */
const DUREES: Record<string, number> = { d1: 4.64, p1: 3.98, d2: 5.36, p2: 3.79, d3: 4.69, p3: 3.65, d4: 4.31, p4: 1.76, d5a: 4.18, d5b: 5.04, p5: 3.07 };
const INTRO = 3.4;
const ECART = 0.7;

const DEBUT: Record<string, number> = {};
let curseur = INTRO;
for (const l of LIGNES) {
  DEBUT[l.id] = curseur;
  curseur += DUREES[l.id] + (l.ecart ?? ECART) + (l.apres ?? 0);
}
const T_FIN = curseur + 0.2;
const T_TOTAL = T_FIN + 6.2;
export const DUREE_LA_TABLE = s(T_TOTAL);

/** La seconde où un mot est prononcé, estimée à sa place dans la phrase. */
const quand = (id: string, mot: string) => {
  const l = LIGNES.find((x) => x.id === id)!;
  const i = l.texte.indexOf(mot);
  return DEBUT[id] + (DUREES[id] * Math.max(i, 0)) / l.texte.length;
};

// ---------- La pièce ----------
const W = FORMAT.largeur;
const H = FORMAT.hauteur;
const SRC = { l: 1920, h: 1080 }; // l'application filmée sur ordinateur
const PAN = { x: 40, y: 300, l: 1000 };
const PAN_H = (PAN.l * SRC.h) / SRC.l;
const TABLE = 1330;
const PRAXIS = { x: 872, y: 1454, l: 300 };
/** Un point de l'application filmée, dans la pièce. */
const surEcran = (x: number, y: number) => [PAN.x + (x * PAN.l) / SRC.l, PAN.y + (y * PAN_H) / SRC.h] as const;
const vise = (x: number, y: number, z: number, t: number) => {
  const [a, b] = surEcran(x, y);
  return { t, x: a, y: b, z };
};

// La caméra : où elle regarde (dans la pièce) et de combien elle s'approche.
type Cle = { t: number; x: number; y: number; z: number };
const PLAN_LARGE = { x: 540, y: 900, z: 1.2 };
const CAMERA: Cle[] = [
  { t: 0, x: 540, y: 960, z: 1 },
  { t: DEBUT.d1, x: 540, y: 880, z: 1.06 },
  vise(760, 330, 1.9, DEBUT.d2 - 0.4), // les profils des enfants
  { t: DEBUT.p2 - 0.2, ...PLAN_LARGE },
  vise(840, 290, 2.0, DEBUT.d3 + 0.7), // « Où en est Ibrahim »
  { t: DEBUT.p3 - 0.2, ...PLAN_LARGE },
  vise(1000, 520, 1.45, DEBUT.d4 - 0.1), // la liste des enseignants
  { t: DEBUT.p4 - 0.2, ...PLAN_LARGE },
  vise(920, 540, 1.25, DEBUT.d5a - 0.1), // la salle, côté enseignant
  { t: DEBUT.d5b + 0.2, x: 540, y: 980, z: 1.0 }, // l'écran et le téléphone ensemble
  { t: DEBUT.p5 - 0.2, x: 560, y: 960, z: 1.04 },
];
const camera = (t: number) => {
  let a = CAMERA[0];
  for (const c of CAMERA) {
    if (c.t <= t) a = c;
  }
  const i = CAMERA.indexOf(a);
  // Chaque mouvement dure 1,3 s et part de la clé précédente.
  const k = lisse(borne((t - a.t) / 1.3));
  const prev = CAMERA[Math.max(i - 1, 0)];
  const pos = i === 0 ? a : { x: prev.x + (a.x - prev.x) * k, y: prev.y + (a.y - prev.y) * k, z: prev.z + (a.z - prev.z) * k };
  // Une caméra tenue, qui respire à peine.
  const x = pos.x + Math.sin(t * 0.7) * 4;
  const y = pos.y + Math.cos(t * 0.53) * 3;
  const z = pos.z * (1 + 0.006 * Math.sin(t * 0.4));
  const tx = Math.min(0, Math.max(W - W * z, W / 2 - x * z));
  const ty = Math.min(0, Math.max(H - H * z, H / 2 - y * z));
  return { tx, ty, z };
};

// ---------- Ce que montre l'écran projeté ----------
// w1 : l'accueil de la famille (1,2 fois la vitesse réelle) ; w2 : « Voir la classe », puis la page défile
// jusqu'à « Où en est Ibrahim » (le défilement en accéléré) ; w3 : « Nos enseignants » ; w4 : la salle de
// l'enseignant, qui ouvre le Coran. Les clics : secondes dans chaque passage, points dans l'image filmée.
type Passage = { fichier: string; fige: string; duree: number; a: number; clics: { t: number; x: number; y: number }[] };
const A_W1 = DEBUT.d2 - 0.3;
const PASSAGES: Passage[] = [
  { fichier: "w1.mp4", fige: "w1.jpg", duree: 7.73, a: A_W1, clics: [{ t: 0.83, x: 657, y: 156 }, { t: 3.92, x: 761, y: 156 }, { t: 6.75, x: 563, y: 156 }] },
  { fichier: "w2.mp4", fige: "w2.jpg", duree: 8.23, a: A_W1 + 7.73, clics: [{ t: 0.63, x: 856, y: 632 }] },
  { fichier: "w3.mp4", fige: "w3.jpg", duree: 9.37, a: DEBUT.d4 - 0.2, clics: [] },
  { fichier: "w4.mp4", fige: "w4.jpg", duree: 18.23, a: DEBUT.d5a - 0.2, clics: [{ t: 4.6, x: 1744, y: 137 }] },
];
const FIN_PASSAGES = DEBUT.p5 - 0.1;
const finDe = (i: number) => (i + 1 < PASSAGES.length ? PASSAGES[i + 1].a : FIN_PASSAGES);
// Le téléphone de la famille, filmé en même temps que la salle de l'enseignant (f5 commence 5,2 s après w4).
const A_TEL = PASSAGES[3].a + 5.2;

const Diapositive: React.FC<{ t: number }> = ({ t }) => {
  // L'écran parle avant l'application : le titre, ce qu'est Rewayah, la question, puis l'au revoir.
  const etat = t < DEBUT.d1 ? 0 : t < DEBUT.p1 ? 1 : t < FIN_PASSAGES ? 2 : 3;
  const debutEtat = [0, DEBUT.d1, DEBUT.p1, FIN_PASSAGES][etat];
  const v = sortieDouce(borne((t - debutEtat) / 0.6));
  const bloc = (contenu: React.ReactNode) => (
    <div style={{ position: "absolute", inset: 0, display: "flex", flexDirection: "column", justifyContent: "center", padding: "0 84px", opacity: v, transform: `translateY(${(1 - v) * 24}px)` }}>{contenu}</div>
  );
  const petit: React.CSSProperties = { fontFamily: P.texte, fontSize: 30, color: C.lilas, letterSpacing: 1 };
  const grand: React.CSSProperties = { fontFamily: P.titre, fontSize: 96, lineHeight: 1.02, color: C.blanc, letterSpacing: -2 };
  return (
    <AbsoluteFill style={{ backgroundColor: C.violet }}>
      {etat === 0 && bloc(<><div style={petit}>Rewayah Academy présente</div><div style={{ ...grand, fontSize: 130, marginTop: 18 }}>La table</div></>)}
      {etat === 1 && bloc(<><div style={petit}>Rewayah Academy</div><div style={{ ...grand, marginTop: 18 }}>L'école de Coran en ligne</div></>)}
      {etat === 2 && bloc(<><div style={petit}>La question du jour</div><div style={{ ...grand, marginTop: 18 }}>Que voit un parent ?</div></>)}
      {etat === 3 && bloc(<><div style={petit}>Rewayah Academy</div><div style={{ ...grand, marginTop: 18 }}>Découvrez nos classes</div></>)}
    </AbsoluteFill>
  );
};

const plein: React.CSSProperties = { position: "absolute", inset: 0, width: "100%", height: "100%", objectFit: "cover" };

const EcranProjete: React.FC<{ t: number }> = ({ t }) => {
  const app = t >= PASSAGES[0].a && t < FIN_PASSAGES;
  return (
    <AbsoluteFill>
      <Diapositive t={t} />
      {PASSAGES.map((p, i) => {
        const suivant = finDe(i);
        const joue = Math.min(p.duree, suivant - p.a);
        return (
          <React.Fragment key={p.fichier}>
            <Sequence from={s(p.a)} durationInFrames={s(joue)} layout="none">
              <OffthreadVideo src={staticFile(`ecran/${p.fichier}`)} muted style={plein} />
            </Sequence>
            {p.a + p.duree < suivant && (
              <Sequence from={s(p.a + p.duree)} durationInFrames={Math.max(1, s(suivant - p.a - p.duree))} layout="none">
                <Img src={staticFile(`ecran/${p.fige}`)} style={plein} />
              </Sequence>
            )}
          </React.Fragment>
        );
      })}
      {/* Un passage d'une scène à l'autre : un voile lavande d'un dixième de seconde, comme un projecteur qui change d'image. */}
      {app && PASSAGES.map((p) => {
        const k = 1 - borne(Math.abs(t - p.a) / 0.18);
        return k > 0 ? <AbsoluteFill key={p.a} style={{ backgroundColor: rgba(C.lilas, 0.55 * k) }} /> : null;
      })}
    </AbsoluteFill>
  );
};

// ---------- Les gestes de la lumière sur l'écran ----------
// Coordonnées dans l'image filmée (1920 × 1080), relevées sur les images elles-mêmes.
type Trait = { a: number; fin: number; x: number; y: number; l: number; h: number };
const TRAITS: Trait[] = [
  // « tous ses enfants » : les trois profils de l'accueil.
  { a: quand("d2", "tous ses enfants"), fin: DEBUT.p2 - 0.2, x: 512, y: 92, l: 306, h: 132 },
  // « son étape », « les sourates validées », « la page » : les trois lignes de « Où en est Ibrahim ».
  { a: quand("d3", "son étape"), fin: DEBUT.p3, x: 548, y: 182, l: 560, h: 66 },
  { a: quand("d3", "les sourates"), fin: DEBUT.p3, x: 548, y: 258, l: 560, h: 62 },
  { a: quand("d3", "la page"), fin: DEBUT.p3, x: 548, y: 330, l: 560, h: 64 },
  // « Leur pays », « les langues » : les deux colonnes de la liste.
  { a: quand("d4", "Leur pays"), fin: DEBUT.p4, x: 930, y: 252, l: 172, h: 578 },
  { a: quand("d4", "les langues"), fin: DEBUT.p4, x: 1206, y: 252, l: 262, h: 578 },
];
const Traits: React.FC<{ t: number }> = ({ t }) => (
  <svg width={W} height={H} style={{ position: "absolute", inset: 0, overflow: "visible" }}>
    {TRAITS.map((r, i) => {
      if (t < r.a || t > r.fin + 0.4) return null;
      const v = sortieDouce(borne((t - r.a) / 0.45));
      const sort = 1 - borne((t - r.fin) / 0.4);
      const suivant = TRAITS[i + 1];
      const efface = suivant && suivant.fin === r.fin && t > suivant.a ? 0.35 : 1;
      const [x, y] = surEcran(r.x, r.y);
      const l = (r.l * PAN.l) / SRC.l;
      const h = (r.h * PAN_H) / SRC.h;
      const per = 2 * (l + h);
      return (
        <g key={i} opacity={sort * efface}>
          <rect x={x} y={y} width={l} height={h} rx={8} fill={rgba(C.lilas, 0.14 * v)} />
          <rect x={x} y={y} width={l} height={h} rx={8} fill="none" stroke={C.accent} strokeWidth={3} strokeDasharray={per} strokeDashoffset={per * (1 - v)} style={{ filter: `drop-shadow(0 0 6px ${rgba(C.lavande, 0.9)})` }} />
        </g>
      );
    })}
  </svg>
);

/** L'onde d'un clic sur l'écran projeté (l'enregistrement ne montre pas la souris). */
const Clics: React.FC<{ t: number }> = ({ t }) => (
  <svg width={W} height={H} style={{ position: "absolute", inset: 0, overflow: "visible" }}>
    {PASSAGES.flatMap((p) =>
      p.clics.map((c, i) => {
        const u = t - (p.a + c.t);
        if (u < -0.25 || u > 0.7) return null;
        const appui = u < 0 ? 1 + u / 0.25 : 1 - borne(u / 0.3);
        const onde = borne(u / 0.7);
        const [x, y] = surEcran(c.x, c.y);
        return (
          <g key={`${p.fichier}${i}`}>
            <circle cx={x} cy={y} r={11} fill={rgba(C.blanc, 0.6 * appui)} stroke={rgba(C.accent, 0.8 * appui)} strokeWidth={2} />
            {u >= 0 && <circle cx={x} cy={y} r={11 + onde * 26} fill="none" stroke={rgba(C.accent, 0.7 * (1 - onde))} strokeWidth={2.5} />}
          </g>
        );
      }),
    )}
  </svg>
);

// ---------- Ce qui sort de l'écran : pays et langues ----------
// Lus dans la liste filmée « Nos enseignants » (comptes de démonstration, 20/12/2026).
const PAYS = ["Mauritanie", "Guinée", "Côte d'Ivoire", "Mali", "Maroc", "Égypte", "Sénégal", "Tunisie", "Ghana", "Nigéria"];
const LANGUES = ["Arabe", "Français", "Anglais", "Poular", "Bambara", "Wolof", "Haoussa"];

const Pastille: React.FC<{ texte: string; icone?: keyof typeof ICONES; a: number; t: number; fin: number }> = ({ texte, icone, a, t, fin }) => {
  const v = t < a ? 0 : sortieDouce(borne((t - a) / 0.5));
  const sort = 1 - borne((t - fin) / 0.5);
  return (
    <div
      style={{
        transform: `translateY(${(1 - v) * 40}px) scale(${0.8 + 0.2 * v})`,
        opacity: v * sort,
        display: "flex",
        alignItems: "center",
        gap: 10,
        padding: "9px 18px",
        borderRadius: 999,
        backgroundColor: rgba(C.blanc, 0.96),
        boxShadow: `0 14px 40px ${rgba(C.encre, 0.55)}, 0 0 0 1px ${rgba(C.lilas, 0.8)}`,
        whiteSpace: "nowrap",
      }}
    >
      {icone && <Icone nom={icone} taille={24} couleur={C.violet} />}
      <span style={{ fontFamily: P.titre, fontSize: 27, color: C.encre, letterSpacing: -0.5 }}>{texte}</span>
    </div>
  );
};

const Sorties: React.FC<{ t: number }> = ({ t }) => {
  const aPays = quand("d4", "Leur pays");
  const aLangues = quand("d4", "les langues");
  const fin = DEBUT.p4 - 0.1;
  if (t < aPays - 0.1 || t > fin + 0.6) return null;
  const rangee: React.CSSProperties = { position: "absolute", left: 20, right: 20, display: "flex", flexWrap: "wrap", justifyContent: "center", gap: 10 };
  return (
    <AbsoluteFill>
      <div style={{ ...rangee, top: 112 }}>
        {PAYS.map((p, i) => <Pastille key={p} texte={p} icone="globe" a={aPays + i * 0.12} t={t} fin={fin} />)}
      </div>
      <div style={{ ...rangee, top: 268 }}>
        {LANGUES.map((l, i) => <Pastille key={l} texte={l} a={aLangues + i * 0.14} t={t} fin={fin} />)}
      </div>
    </AbsoluteFill>
  );
};

/** Le téléphone de la famille, au premier plan : la page arrive chez l'élève. */
const TelephoneFamille: React.FC = () => (
  <Telephone largeur={330} x={530} y={1500} inclinaison={[4, -6, -3]} entree={0} derive mention="Le téléphone de la famille">
    <OffthreadVideo src={staticFile("ecran/f5.mp4")} muted style={plein} />
  </Telephone>
);

/** La mention qui dit d'où viennent les images de l'écran. */
const Mention: React.FC<{ t: number }> = ({ t }) => {
  const v = borne((t - PASSAGES[0].a) / 0.5) * (1 - borne((t - FIN_PASSAGES) / 0.5));
  if (v <= 0) return null;
  return (
    <div style={{ position: "absolute", top: 58, left: 0, right: 0, display: "flex", justifyContent: "center", opacity: v * 0.9 }}>
      <div style={{ display: "flex", alignItems: "center", gap: 12, padding: "10px 22px", borderRadius: 999, backgroundColor: rgba(C.encre, 0.6), fontFamily: P.texte, fontSize: 26, color: C.lilas }}>
        <div style={{ width: 10, height: 10, borderRadius: 5, backgroundColor: C.accent }} />
        Application réelle · comptes de démonstration
      </div>
    </div>
  );
};

// ---------- Le décor ----------
const Micro: React.FC<{ actif: number; t: number }> = ({ actif, t }) => (
  // La place du directeur : un micro sur un bras, au bord gauche de la table.
  <svg width={W} height={H} style={{ position: "absolute", inset: 0 }}>
    <g transform={`translate(0 ${TABLE - 1488})`}>
    <ellipse cx={170} cy={1640} rx={90} ry={16} fill={rgba(C.encre, 0.9)} />
    {/* Quand le directeur parle, le micro s'allume et ses ondes partent vers l'écran. */}
    <circle cx={262} cy={1365} r={150} fill={rgba(C.lavande, 0.18 * actif)} style={{ filter: "blur(30px)" }} />
    {[0, 1, 2].map((k) => {
      const v = (t * 0.9 + k / 3) % 1;
      return <path key={k} d={`M${330 + v * 90} ${1290 - v * 60} a ${70 + v * 90} ${70 + v * 90} 0 0 1 ${40 + v * 40} ${120 + v * 60}`} stroke={C.lilas} strokeWidth={5} strokeLinecap="round" fill="none" opacity={actif * (1 - v) * 0.8} />;
    })}
    <path d="M170 1636 L170 1520 L250 1420" stroke="#2A2440" strokeWidth={16} strokeLinecap="round" fill="none" />
    <path d="M170 1636 L170 1520 L250 1420" stroke={rgba(C.lilas, 0.35)} strokeWidth={3} strokeLinecap="round" fill="none" transform="translate(5 -3)" />
    <g transform="rotate(38 262 1380)">
      <rect x={226} y={1290} width={72} height={150} rx={36} fill="#221D36" />
      <rect x={226} y={1290} width={72} height={150} rx={36} fill="none" stroke={rgba(C.lilas, 0.55)} strokeWidth={3} />
      {[0, 1, 2, 3, 4].map((k) => (
        <line key={k} x1={238} x2={286} y1={1312 + k * 16} y2={1312 + k * 16} stroke={rgba(C.lilas, 0.18)} strokeWidth={4} strokeLinecap="round" />
      ))}
    </g>
    </g>
  </svg>
);

const Poussieres: React.FC<{ t: number; force: number }> = ({ t, force }) => (
  <svg width={W} height={H} style={{ position: "absolute", inset: 0, mixBlendMode: "screen" }}>
    {Array.from({ length: 46 }, (_, i) => {
      const x0 = 120 + random(`px${i}`) * 840;
      const y0 = 200 + random(`py${i}`) * 1300;
      const v = 6 + random(`pv${i}`) * 10;
      const y = ((y0 - t * v) % 1300) + (y0 - t * v < 200 ? 1300 : 0);
      const x = x0 + Math.sin(t * 0.6 + i) * 14;
      const r = 1.2 + random(`pr${i}`) * 2.4;
      return <circle key={i} cx={x} cy={y} r={r} fill={C.lilas} opacity={force * (0.15 + random(`po${i}`) * 0.35)} />;
    })}
  </svg>
);

// ---------- La vidéo ----------
const QUI = (t: number) => LIGNES.find((l) => t >= DEBUT[l.id] - 0.1 && t < DEBUT[l.id] + DUREES[l.id] + 0.25);

const REPLIQUES: Replique[] = LIGNES.map((l) => ({
  debut: DEBUT[l.id],
  fin: DEBUT[l.id] + DUREES[l.id] + 0.2,
  texte: l.texte,
  qui: l.qui === "praxis" ? { nom: "Praxis", couleur: C.lilas } : { nom: "Rewayah Academy", couleur: C.blanc },
}));

export const LaTable: React.FC = () => (
  <AbsoluteFill style={{ backgroundColor: C.nuit }}>
    <Sequence from={0} durationInFrames={s(T_FIN)}>
      <Scene />
    </Sequence>
    <Sequence from={s(T_FIN)}>
      <Fin />
    </Sequence>
    <Son fichier="table/salle.wav" a={0} duree={T_FIN} volume={1} fondu={1} />
    <Son fichier="table/projecteur.wav" a={0.55} volume={0.7} />
    <Son fichier="porte.wav" a={T_FIN + 0.2} volume={0.6} />
    {LIGNES.map((l) => (
      <Son key={l.id} fichier={`table/${l.id}.wav`} a={DEBUT[l.id]} />
    ))}
  </AbsoluteFill>
);

const Scene: React.FC = () => {
  const f = useCurrentFrame();
  const t = f / FORMAT.ips;
  // Le projecteur s'allume en vacillant, puis la lumière tient.
  const allume = t < 0.6 ? 0 : t < 1.2 ? [0.7, 0.1, 0.9, 0.3, 1][Math.floor((t - 0.6) / 0.12)] ?? 1 : 1;
  const cam = camera(t);
  const parle = QUI(t);
  const praxisParle = parle?.qui === "praxis";
  const ressort = praxisParle ? 1 + 0.018 * Math.sin(t * 2 * Math.PI * 3.2) : 1;
  // Praxis regarde l'écran quand le directeur parle, et la caméra quand il parle lui-même.
  const regard: [number, number] = praxisParle || t < INTRO ? [0.1, 0.25] : [-0.85, -0.55];
  return (
    <AbsoluteFill style={{ backgroundColor: C.encre, overflow: "hidden" }}>
      <div style={{ position: "absolute", inset: 0, transformOrigin: "0 0", transform: `translate(${cam.tx}px, ${cam.ty}px) scale(${cam.z})` }}>
        {/* La lumière de l'écran sur le mur et sur la table. */}
        <div style={{ position: "absolute", left: PAN.x - 420, top: PAN.y - 260, width: PAN.l + 840, height: PAN_H + 520, background: halo(C.violet, 0.5 * allume), opacity: 0.9 }} />
        <div style={{ position: "absolute", left: 0, right: 0, top: TABLE, bottom: 0, backgroundColor: "#0C0A17" }} />
        <div style={{ position: "absolute", left: PAN.x - 180, top: TABLE - 30, width: PAN.l + 360, height: 260, background: halo(C.lavande, 0.32 * allume) }} />
        <div style={{ position: "absolute", left: 0, right: 0, top: TABLE, height: 3, backgroundColor: rgba(C.lilas, 0.22 * allume) }} />
        {/* L'écran projeté. */}
        <div
          style={{
            position: "absolute",
            left: PAN.x,
            top: PAN.y,
            width: PAN.l,
            height: PAN_H,
            borderRadius: 26,
            overflow: "hidden",
            opacity: allume,
            boxShadow: `0 0 0 10px #050409, 0 0 140px ${rgba(C.violet, 0.55)}, 0 40px 120px ${rgba("#000000", 0.6)}`,
          }}
        >
          <EcranProjete t={t} />
          <div style={{ position: "absolute", inset: 0, background: `linear-gradient(180deg, ${rgba(C.blanc, 0.06)}, transparent 30%)` }} />
        </div>
        <Traits t={t} />
        <Clics t={t} />
        <Poussieres t={t} force={allume} />
        <Micro actif={parle?.qui === "ecole" ? 1 : 0} t={t} />
        <div style={{ position: "absolute", inset: 0, transformOrigin: `${PRAXIS.x}px ${PRAXIS.y}px`, transform: `scale(${2 - ressort}, ${ressort})` }}>
          <div style={{ position: "absolute", left: PRAXIS.x - 150, top: PRAXIS.y - 14, width: 300, height: 40, borderRadius: "50%", backgroundColor: rgba("#000000", 0.55), filter: "blur(10px)" }} />
          <Praxis x={PRAXIS.x} y={PRAXIS.y} largeur={PRAXIS.l} temps={t} salutA={t < DEBUT.p5 ? 1.3 : DEBUT.p5 + 0.6} regard={regard} lumiere={{ couleur: C.lilas, dir: [-0.8, -0.6], contre: 0.75 }} />
        </div>
        <Sequence from={s(A_TEL)} durationInFrames={s(FIN_PASSAGES + 0.4 - A_TEL)} layout="none">
          <TelephoneFamille />
        </Sequence>
      </div>
      <Sorties t={t} />
      <Mention t={t} />
      <SousTitres repliques={REPLIQUES} hauteur={0.6} taille={48} revelation="phrase" largeurMax={900} />
    </AbsoluteFill>
  );
};
