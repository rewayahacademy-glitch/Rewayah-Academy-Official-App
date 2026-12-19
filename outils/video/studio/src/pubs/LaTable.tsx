/**
 * « La table », épisode 1 : « Que voit un parent ? » (plan : docs/current/marque/VIDEOS-PUBLICITAIRES-2026-12-19.md).
 *
 * Une pièce sombre, l'application projetée en grand sur un écran vertical, Praxis debout sur la table.
 * Praxis pose les questions d'un parent (sa propre voix) ; le directeur répond (sa voix clonée, accord
 * du 19/12/2026). Le directeur n'est pas filmé pour l'instant : sa place est le micro, à gauche de la
 * table ; ses images s'y glisseront quand il tournera.
 *
 * L'écran projeté joue la vidéo d'écran réelle du directeur, à vitesse réelle (jamais ralentie), noms et
 * photos floutés, rien de changé (public/ecran/t1 à t4, et leur dernière image figée). Les pays et les
 * langues qui sortent de l'écran sont ceux qu'on lit dans la liste réelle des enseignants.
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

// ---------- Le dialogue ----------
type Ligne = { id: string; qui: "praxis" | "directeur"; texte: string; apres?: number; ecart?: number };
const LIGNES: Ligne[] = [
  { id: "d1", qui: "directeur", texte: "Bienvenue. Ici, on parle de Rewayah Academy, notre école de Coran en ligne." },
  { id: "p1", qui: "praxis", texte: "Aujourd'hui, une question. Que voit un parent, dans l'application ?" },
  { id: "d2", qui: "directeur", texte: "D'abord, tous ses enfants, au même endroit. Un geste, et il passe de l'un à l'autre.", apres: 0.4 },
  { id: "p2", qui: "praxis", texte: "Et pour savoir où en est son enfant ?" },
  { id: "d3", qui: "directeur", texte: "Il ouvre sa classe. Il voit son étape, les sourates validées, et la page où la classe s'est arrêtée.", apres: 0.8 },
  { id: "p3", qui: "praxis", texte: "Et les enseignants, qui sont-ils ?" },
  { id: "d4", qui: "directeur", texte: "Le parent voit tous nos enseignants. Leur pays, et les langues qu'ils parlent.", apres: 1.4 },
  { id: "p4", qui: "praxis", texte: "Et pendant le cours ?" },
  { id: "d5a", qui: "directeur", texte: "Il peut entrer dans la classe de son enfant, sans micro et sans caméra.", ecart: 0.35 },
  { id: "d5b", qui: "directeur", texte: "Il regarde, sans déranger.", apres: 0.8 },
  { id: "p5", qui: "praxis", texte: "Merci ! À bientôt, pour une autre question." },
];
/** Durée de chaque fichier de voix (public/audio/table/<id>.wav), en secondes. */
const DUREES: Record<string, number> = { d1: 5.05, p1: 3.98, d2: 4.94, p2: 3.79, d3: 5.0, p3: 3.65, d4: 3.31, p4: 1.76, d5a: 4.2, d5b: 1.71, p5: 3.07 };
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
const SRC = { l: 572, h: 1280 }; // la vidéo d'écran du directeur
const PAN = { x: 262, y: 176, l: 556 };
const PAN_H = Math.round((PAN.l * SRC.h) / SRC.l);
const TABLE = 1488;
const PRAXIS = { x: 872, y: 1612, l: 300 };
/** Un point de la vidéo d'écran, dans la pièce. */
const surEcran = (x: number, y: number) => [PAN.x + (x * PAN.l) / SRC.l, PAN.y + (y * PAN_H) / SRC.h] as const;

// La caméra : où elle regarde (dans la pièce) et de combien elle s'approche.
type Cle = { t: number; x: number; y: number; z: number };
const CAMERA: Cle[] = [
  { t: 0, x: 540, y: 960, z: 1 },
  { t: DEBUT.d1, x: 560, y: 900, z: 1.06 },
  { t: DEBUT.d2 - 0.4, x: 540, y: 560, z: 1.42 },
  { t: DEBUT.p2 - 0.2, x: 640, y: 1080, z: 1.18 },
  { t: DEBUT.d3 + 1.2, x: 540, y: 520, z: 1.55 },
  { t: DEBUT.p3 - 0.2, x: 640, y: 1080, z: 1.18 },
  { t: DEBUT.d4 - 0.1, x: 540, y: 820, z: 1.22 },
  { t: DEBUT.p4 - 0.2, x: 640, y: 1080, z: 1.15 },
  { t: DEBUT.d5a - 0.1, x: 540, y: 860, z: 1.2 },
  { t: DEBUT.p5 - 0.2, x: 600, y: 1000, z: 1.04 },
];
const camera = (t: number) => {
  let a = CAMERA[0];
  let b = CAMERA[0];
  for (const c of CAMERA) {
    if (c.t <= t) a = c;
  }
  const i = CAMERA.indexOf(a);
  b = CAMERA[Math.min(i + 1, CAMERA.length - 1)];
  // Chaque mouvement dure 1,3 s et part de la clé précédente.
  const k = lisse(borne((t - a.t) / 1.3));
  const prev = CAMERA[Math.max(i - 1, 0)];
  const pos = i === 0 ? a : { x: prev.x + (a.x - prev.x) * k, y: prev.y + (a.y - prev.y) * k, z: prev.z + (a.z - prev.z) * k };
  void b;
  // Une caméra tenue, qui respire à peine.
  const x = pos.x + Math.sin(t * 0.7) * 4;
  const y = pos.y + Math.cos(t * 0.53) * 3;
  const z = pos.z * (1 + 0.006 * Math.sin(t * 0.4));
  const tx = Math.min(0, Math.max(W - W * z, W / 2 - x * z));
  const ty = Math.min(0, Math.max(H - H * z, H / 2 - y * z));
  return { tx, ty, z };
};

// ---------- Ce que montre l'écran projeté ----------
type Passage = { fichier: string; fige: string; duree: number; a: number };
const PASSAGES: Passage[] = [
  { fichier: "t1.mp4", fige: "t1.jpg", duree: 4.5, a: DEBUT.d2 - 0.3 },
  { fichier: "t2.mp4", fige: "t2.jpg", duree: 2.03, a: DEBUT.d3 - 0.2 },
  { fichier: "t3.mp4", fige: "t3.jpg", duree: 6.7, a: DEBUT.d4 - 0.2 },
  { fichier: "t4.mp4", fige: "t4.jpg", duree: 1.3, a: DEBUT.d5a - 0.2 },
];
const FIN_PASSAGES = DEBUT.p5 - 0.1;

const Diapositive: React.FC<{ t: number }> = ({ t }) => {
  // L'écran parle avant l'application : le titre, ce qu'est Rewayah, la question, puis l'au revoir.
  const etat = t < DEBUT.d1 ? 0 : t < DEBUT.p1 ? 1 : t < FIN_PASSAGES ? 2 : 3;
  const debutEtat = [0, DEBUT.d1, DEBUT.p1, FIN_PASSAGES][etat];
  const v = sortieDouce(borne((t - debutEtat) / 0.6));
  const bloc = (contenu: React.ReactNode) => (
    <div style={{ position: "absolute", inset: 0, display: "flex", flexDirection: "column", justifyContent: "flex-start", padding: "200px 56px 0", opacity: v, transform: `translateY(${(1 - v) * 24}px)` }}>{contenu}</div>
  );
  const petit: React.CSSProperties = { fontFamily: P.texte, fontSize: 30, color: C.lilas, letterSpacing: 1 };
  const grand: React.CSSProperties = { fontFamily: P.titre, fontSize: 92, lineHeight: 1.02, color: C.blanc, letterSpacing: -2 };
  return (
    <AbsoluteFill style={{ backgroundColor: C.violet }}>
      {etat === 0 && bloc(<><div style={petit}>Rewayah Academy présente</div><div style={{ ...grand, fontSize: 120, marginTop: 18 }}>La table</div></>)}
      {etat === 1 && bloc(<><div style={petit}>Rewayah Academy</div><div style={{ ...grand, marginTop: 18 }}>L'école de Coran en ligne</div></>)}
      {etat === 2 && bloc(<><div style={petit}>La question du jour</div><div style={{ ...grand, marginTop: 18 }}>Que voit un parent ?</div></>)}
      {etat === 3 && bloc(<><div style={petit}>Rewayah Academy</div><div style={{ ...grand, marginTop: 18 }}>Découvrez nos classes</div></>)}
    </AbsoluteFill>
  );
};

const EcranProjete: React.FC<{ t: number }> = ({ t }) => {
  const app = t >= PASSAGES[0].a && t < FIN_PASSAGES;
  return (
    <AbsoluteFill>
      <Diapositive t={t} />
      {PASSAGES.map((p, i) => {
        const suivant = i + 1 < PASSAGES.length ? PASSAGES[i + 1].a : FIN_PASSAGES;
        return (
          <React.Fragment key={p.fichier}>
            <Sequence from={s(p.a)} durationInFrames={s(p.duree)} layout="none">
              <OffthreadVideo src={staticFile(`ecran/${p.fichier}`)} muted style={{ position: "absolute", inset: 0, width: "100%", height: "100%", objectFit: "cover" }} />
            </Sequence>
            <Sequence from={s(p.a + p.duree)} durationInFrames={Math.max(1, s(suivant - p.a - p.duree))} layout="none">
              <Img src={staticFile(`ecran/${p.fige}`)} style={{ position: "absolute", inset: 0, width: "100%", height: "100%", objectFit: "cover" }} />
            </Sequence>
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
type Trait = { a: number; fin: number; x: number; y: number; l: number; h: number };
const TRAITS: Trait[] = [
  // « tous ses enfants » : la rangée des profils de l'accueil.
  { a: quand("d2", "tous ses enfants"), fin: DEBUT.p2, x: 26, y: 166, l: 380, h: 150 },
  // « son étape », « les sourates validées », « la page » : les trois lignes de « Où en est ».
  { a: quand("d3", "son étape"), fin: DEBUT.p3, x: 78, y: 146, l: 420, h: 82 },
  { a: quand("d3", "les sourates"), fin: DEBUT.p3, x: 78, y: 247, l: 420, h: 76 },
  { a: quand("d3", "la page"), fin: DEBUT.p3, x: 78, y: 345, l: 420, h: 76 },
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
          <rect x={x} y={y} width={l} height={h} rx={16} fill={rgba(C.lilas, 0.16 * v)} />
          <rect x={x} y={y} width={l} height={h} rx={16} fill="none" stroke={C.accent} strokeWidth={5} strokeDasharray={per} strokeDashoffset={per * (1 - v)} style={{ filter: `drop-shadow(0 0 10px ${rgba(C.lavande, 0.9)})` }} />
        </g>
      );
    })}
  </svg>
);

// ---------- Ce qui sort de l'écran : pays, langues, et la classe sans micro ni caméra ----------
// Lus dans la liste réelle des enseignants (vidéo d'écran du directeur, 19/12/2026).
const PAYS = ["Ghana", "Nigéria", "Égypte", "Maroc", "Guinée", "Sierra Leone", "Arabie saoudite", "Costa Rica"];
const LANGUES = ["Arabe", "Anglais", "Français", "Haoussa", "Ourdou", "Poular"];

const Pastille: React.FC<{ texte: string; icone?: keyof typeof ICONES; a: number; t: number; x: number; y: number; fin: number }> = ({ texte, icone, a, t, x, y, fin }) => {
  if (t < a || t > fin + 0.5) return null;
  const v = sortieDouce(borne((t - a) / 0.5));
  const sort = 1 - borne((t - fin) / 0.5);
  return (
    <div
      style={{
        position: "absolute",
        left: x,
        top: y,
        transform: `translate(-50%, ${(1 - v) * 40}px) scale(${0.8 + 0.2 * v})`,
        opacity: v * sort,
        display: "flex",
        alignItems: "center",
        gap: 14,
        padding: "16px 28px",
        borderRadius: 999,
        backgroundColor: rgba(C.blanc, 0.96),
        boxShadow: `0 18px 50px ${rgba(C.encre, 0.55)}, 0 0 0 1px ${rgba(C.lilas, 0.8)}`,
        whiteSpace: "nowrap",
      }}
    >
      {icone && <Icone nom={icone} taille={34} couleur={C.violet} />}
      <span style={{ fontFamily: P.titre, fontSize: 38, color: C.encre, letterSpacing: -0.5 }}>{texte}</span>
    </div>
  );
};

const Sorties: React.FC<{ t: number }> = ({ t }) => {
  const aPays = quand("d4", "Leur pays");
  const aLangues = quand("d4", "les langues");
  const finD4 = DEBUT.p4 - 0.1;
  const finD5 = DEBUT.p5 - 0.2;
  const badges: { icone: keyof typeof ICONES; texte: string; a: number }[] = [
    { icone: "microCoupe", texte: "Sans micro", a: quand("d5a", "sans micro") },
    { icone: "cameraCoupee", texte: "Sans caméra", a: quand("d5a", "sans caméra") },
    { icone: "oeil", texte: "Il regarde", a: quand("d5b", "Il regarde") },
  ];
  const voile = t > badges[0].a - 0.3 && t < finD5 + 0.5 ? borne((t - badges[0].a + 0.3) / 0.4) * (1 - borne((t - finD5) / 0.5)) : 0;
  return (
    <AbsoluteFill>
      {PAYS.map((p, i) => (
        <Pastille key={p} texte={p} icone="globe" a={aPays + i * 0.22} t={t} fin={finD4} x={i % 2 ? 760 : 320} y={262 + Math.floor(i / 2) * 100 + (i % 2) * 34} />
      ))}
      {LANGUES.map((l, i) => (
        <Pastille key={l} texte={l} a={aLangues + i * 0.22} t={t} fin={finD4} x={i % 2 ? 790 : 290} y={700 + Math.floor(i / 2) * 100 + (i % 2) * 34} />
      ))}
      {voile > 0 && <AbsoluteFill style={{ backgroundColor: rgba(C.encre, 0.55 * voile) }} />}
      <div style={{ position: "absolute", top: 700, left: 0, right: 0, display: "flex", justifyContent: "center", gap: 44 }}>
        {badges.map((b) => {
          if (t < b.a || t > finD5 + 0.5) return <div key={b.texte} style={{ width: 250 }} />;
          const v = sortieDouce(borne((t - b.a) / 0.5));
          const sort = 1 - borne((t - finD5) / 0.5);
          return (
            <div key={b.texte} style={{ width: 250, display: "flex", flexDirection: "column", alignItems: "center", gap: 22, opacity: v * sort, transform: `translateY(${(1 - v) * 50}px)` }}>
              <div style={{ width: 190, height: 190, borderRadius: 95, backgroundColor: C.blanc, display: "flex", alignItems: "center", justifyContent: "center", boxShadow: `0 0 70px ${rgba(C.lavande, 0.7)}` }}>
                <Icone nom={b.icone} taille={104} couleur={C.violet} />
              </div>
              <span style={{ fontFamily: P.titre, fontSize: 44, color: C.blanc, letterSpacing: -0.5 }}>{b.texte}</span>
            </div>
          );
        })}
      </div>
    </AbsoluteFill>
  );
};

// ---------- Le décor ----------
const Micro: React.FC<{ actif: number; t: number }> = ({ actif, t }) => (
  // La place du directeur : un micro sur un bras, au bord gauche de la table.
  <svg width={W} height={H} style={{ position: "absolute", inset: 0 }}>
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
  qui: l.qui === "praxis" ? { nom: "Praxis", couleur: C.lilas } : { nom: "Le directeur", couleur: C.blanc },
}));

export const LaTable: React.FC = () => (
  <AbsoluteFill style={{ backgroundColor: C.nuit }}>
    <Sequence from={0} durationInFrames={s(T_FIN)}>
      <Scene />
    </Sequence>
    <Sequence from={s(T_FIN)}>
      <Fin />
    </Sequence>
    <Son fichier="table/salle.wav" a={0} duree={T_FIN} volume={0.35} fondu={1} />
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
        <Poussieres t={t} force={allume} />
        <Micro actif={parle?.qui === "directeur" ? 1 : 0} t={t} />
        <div style={{ position: "absolute", inset: 0, transformOrigin: `${PRAXIS.x}px ${PRAXIS.y}px`, transform: `scale(${2 - ressort}, ${ressort})` }}>
          <div style={{ position: "absolute", left: PRAXIS.x - 150, top: PRAXIS.y - 14, width: 300, height: 40, borderRadius: "50%", backgroundColor: rgba("#000000", 0.55), filter: "blur(10px)" }} />
          <Praxis x={PRAXIS.x} y={PRAXIS.y} largeur={PRAXIS.l} temps={t} salutA={t < DEBUT.p5 ? 1.3 : DEBUT.p5 + 0.6} regard={regard} lumiere={{ couleur: C.lilas, dir: [-0.8, -0.6], contre: 0.75 }} />
        </div>
      </div>
      <Sorties t={t} />
      <SousTitres repliques={REPLIQUES} hauteur={0.6} taille={48} revelation="phrase" largeurMax={900} />
    </AbsoluteFill>
  );
};
