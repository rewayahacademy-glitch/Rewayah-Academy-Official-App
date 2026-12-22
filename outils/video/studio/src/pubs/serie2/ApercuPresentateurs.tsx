/** Planche et film d'essai des deux présentateurs (`Presentateur.tsx`) : angles, expressions, bouches, gestes, dialogue. */
import React from "react";
import { AbsoluteFill, useCurrentFrame } from "remotion";
import { EXPRESSIONS, melanger, Presentateur } from "../../composants/Presentateur";
import type { Visage } from "../../composants/Ustadh";
import { borne, C, FORMAT, lisse, P } from "../../marque/jetons";
import { ArcheBilal, THEME } from "../serie/moteur";
import type { Bouche, Etat, NomGeste, Qui } from "./types";

const ARCHE: Record<Qui, string> = { b: "#6538E4", k: "#C9AEFF" };
const REPOS: Bouche = { ouvre: 0, large: 1, ferme: 0 };
/** Les formes de bouche de la voix : la lettre de `Mesure.levres` et son réglage. */
const FORMES: Record<string, Bouche> = {
  X: REPOS,
  M: { ouvre: 0, large: 0.95, ferme: 1 },
  F: { ouvre: 0.22, large: 1, ferme: 0.9 },
  A: { ouvre: 1, large: 1, ferme: 0 },
  E: { ouvre: 0.55, large: 1.1, ferme: 0 },
  I: { ouvre: 0.3, large: 1.25, ferme: 0 },
  O: { ouvre: 0.62, large: 0.52, ferme: 0 },
  U: { ouvre: 0.3, large: 0.4, ferme: 0 },
  S: { ouvre: 0.18, large: 1.06, ferme: 0 },
};
const base = (qui: Qui, plus: Partial<Etat> = {}): Etat => ({
  qui, x: 0, y: 0, taille: 300, t: 0.2, lacet: 0, tangage: 0, roulis: 0, regard: { x: 0, y: 0 },
  visage: EXPRESSIONS.neutre, bouche: REPOS, force: 0, ecoute: 0, ...plus,
});

/** Une case de la planche : l'arche, le personnage, son étiquette. `zoom` : gros plan sur le visage. */
const Case: React.FC<{ x: number; y: number; l: number; h: number; nom: string; etat: Etat; zoom?: number }> = ({ x, y, l, h, nom, etat, zoom = 1 }) => {
  const taille = (h - 54) * zoom;
  const bas = h - 44 + (zoom > 2 ? taille * 0.33 : zoom > 1 ? taille * 0.27 : 0);
  const r = (470 / 760) * taille / 2;
  return (
    <div style={{ position: "absolute", left: x, top: y, width: l, height: h, overflow: "hidden" }}>
      <div style={{ position: "absolute", left: 0, top: 0, width: l, height: h - 44, overflow: "hidden" }}>
        <div style={{ position: "absolute", left: l / 2 - r, top: bas - taille + taille * 0.013, width: 2 * r, height: taille * 1.2, borderRadius: `${r}px ${r}px 0 0`, backgroundColor: ARCHE[etat.qui] }} />
        <Presentateur {...etat} x={l / 2} y={bas} taille={taille} />
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, bottom: 4, textAlign: "center", fontFamily: P.texte, fontSize: 25, fontWeight: 600, color: C.blanc }}>{nom}</div>
    </div>
  );
};
const Titre: React.FC<{ y: number; children: React.ReactNode }> = ({ y, children }) => (
  <div style={{ position: "absolute", left: 40, top: y, fontFamily: P.titre, fontSize: 34, fontWeight: 700, color: C.lilas, letterSpacing: -0.4 }}>{children}</div>
);

const NOMS_EXPRESSIONS: [string, string][] = [
  ["neutre", "neutre"], ["sourire", "sourire"], ["rire", "rire"], ["etonne", "étonné"], ["interroge", "interroge"],
  ["reflexion", "réflexion"], ["surpris", "surpris"], ["enthousiaste", "enthousiaste"], ["gene", "gêné"], ["complice", "complice"],
];
const NOMS_BOUCHES: [string, string][] = [["X", "repos"], ["M", "m, b, p"], ["F", "f, v"], ["A", "a"], ["E", "é, è"], ["I", "i"], ["O", "o"], ["U", "ou, u"], ["S", "s, t, d"]];
const NOMS_GESTES: [NomGeste | "baguette", string][] = [
  ["presente", "présente"], ["salut", "salut"], ["menton", "menton"], ["haussement", "haussement"], ["index", "index"],
  ["ouvertes", "ouvertes"], ["coeur", "cœur"], ["livre", "livre"], ["baguette", "baguette"],
];

export const PlanchePresentateurs: React.FC = () => {
  const L = 2160;
  const cases: React.ReactNode[] = [];
  const quis: Qui[] = ["k", "b"];
  quis.forEach((qui, r) => {
    const nom = qui === "k" ? "Khadija" : "Bilal";
    // Les angles.
    [-1, -0.5, 0, 0.5, 1].forEach((lacet, i) => {
      cases.push(<Case key={`a${qui}${i}`} x={i * 432} y={56 + r * 380} l={432} h={380} nom={`${nom} · lacet ${lacet}`}
        etat={base(qui, { lacet, visage: EXPRESSIONS.sourire, regard: { x: -lacet * 0.5, y: 0 } })} />);
    });
    // Les expressions.
    NOMS_EXPRESSIONS.forEach(([cle, etiquette], i) => {
      cases.push(<Case key={`e${qui}${i}`} x={i * 216} y={880 + r * 330} l={216} h={330} nom={etiquette} zoom={1.45}
        etat={base(qui, { visage: EXPRESSIONS[cle], lacet: i % 2 ? 0.35 * (qui === "k" ? 1 : -1) : 0 })} />);
    });
    // Les bouches.
    NOMS_BOUCHES.forEach(([cle, etiquette], i) => {
      cases.push(<Case key={`b${qui}${i}`} x={i * 240} y={1596 + r * 232} l={240} h={232} nom={etiquette} zoom={2.5}
        etat={base(qui, { bouche: FORMES[cle], force: cle === "X" ? 0 : 0.5, visage: i > 5 ? EXPRESSIONS.sourire : EXPRESSIONS.neutre })} />);
    });
    // Les gestes.
    NOMS_GESTES.forEach(([cle, etiquette], i) => {
      const x0 = i * 240, y0 = 2104 + r * 298;
      const geste = cle === "baguette" ? { nom: "presente" as NomGeste, k: 1, cible: { x: qui === "k" ? 222 : 18, y: 70 } } : { nom: cle, k: 1 };
      cases.push(<Case key={`g${qui}${i}`} x={x0} y={y0} l={240} h={298} nom={etiquette}
        etat={base(qui, { geste, visage: cle === "menton" ? EXPRESSIONS.reflexion : cle === "haussement" ? EXPRESSIONS.interroge : EXPRESSIONS.sourire })} />);
    });
  });
  return (
    <AbsoluteFill style={{ backgroundColor: THEME.fond, width: L }}>
      <Titre y={10}>Angles : de -1 (vers la gauche de l'image) à 1 (vers la droite)</Titre>
      <Titre y={826}>Expressions (une case sur deux de trois quarts)</Titre>
      <Titre y={1546}>Bouches de la voix</Titre>
      <Titre y={2060}>Gestes</Titre>
      {cases}
    </AbsoluteFill>
  );
};

// ───────────────────────── Le film d'essai ─────────────────────────

/** Une suite de formes de bouche tirée d'une phrase, à peu près douze sons par seconde : pour l'essai seulement. */
const syllabes = (phrase: string): string => {
  let r = "";
  const s = phrase.toLowerCase().replace(/ou/g, "U").replace(/au|eau/g, "O").replace(/ai|ei/g, "E").replace(/an|en|on/g, "O").replace(/in/g, "E");
  for (const c of s) {
    if ("aâà".includes(c)) r += "AA";
    else if ("eéèêë".includes(c) || c === "E") r += "E";
    else if ("iîy".includes(c)) r += "I";
    else if ("oô".includes(c) || c === "O") r += "OO";
    else if (c === "u" || c === "U") r += "U";
    else if ("mbp".includes(c)) r += "M";
    else if ("fv".includes(c)) r += "F";
    else if (",.;".includes(c)) r += "XXXXX";
    else if (c === " ") r += "";
    else r += "S";
  }
  return r;
};
const PAS = 0.075;
const boucheA = (piste: string, t: number): Bouche => {
  const i = Math.floor(t / PAS), k = lisse((t / PAS - i) * 1.25);
  const a = FORMES[piste[i] ?? "X"] ?? REPOS, b = FORMES[piste[i + 1] ?? "X"] ?? REPOS;
  return { ouvre: a.ouvre + (b.ouvre - a.ouvre) * k, large: a.large + (b.large - a.large) * k, ferme: a.ferme + (b.ferme - a.ferme) * k };
};
const forceA = (piste: string, t: number) => {
  let s = 0, n = 0;
  for (let d = -3; d <= 3; d++) { const c = piste[Math.floor(t / PAS) + d]; s += c && c !== "X" ? (c === "A" ? 1 : 0.6) : 0; n++; }
  return t < 0 || t > piste.length * PAS ? 0 : s / n;
};
const PISTE_K = syllabes("Bonjour, et bienvenue. Aujourd'hui, nous parlons de la lecture, pas à pas.");
const PISTE_B = syllabes("Merci. Oui, une page après l'autre, avec patience, et vous verrez.");
const rampe = (t: number, a: number, b: number) => lisse(borne((t - a) / (b - a)));

export const FilmPresentateurs: React.FC = () => {
  const t = useCurrentFrame() / FORMAT.ips;
  const kParle = 0.7, bParle = 6.3;
  const finK = kParle + PISTE_K.length * PAS, finB = bParle + PISTE_B.length * PAS;
  const kDit = t > kParle && t < finK, bDit = t > bParle && t < finB;
  // Khadija parle à la caméra, se tourne vers Bilal à la fin de sa phrase, puis l'écoute.
  const kVers = rampe(t, finK - 1.3, finK - 0.7) - rampe(t, 10.6, 11.2);
  // Bilal l'écoute tourné vers elle, revient vers la caméra pour répondre, la regarde encore à la fin.
  const bVers = rampe(t, 1.0, 1.6) - rampe(t, bParle - 0.5, bParle + 0.2) + rampe(t, 9.3, 9.9) - rampe(t, 10.6, 11.2);
  const vK: Visage = melanger(melanger("sourire", "neutre", rampe(t, 1.2, 1.8) - rampe(t, finK - 0.6, finK)), "enthousiaste", (rampe(t, 3.2, 3.6) - rampe(t, 4.4, 4.9)) * 0.7);
  const vB: Visage = melanger(melanger("sourire", "neutre", rampe(t, bParle, bParle + 0.5) - rampe(t, finB - 0.4, finB + 0.2)), "etonne", (rampe(t, 5.3, 5.6) - rampe(t, 5.9, 6.3)) * 0.5);
  const k: Etat = {
    qui: "k", x: 285, y: 1500, taille: 820 * (1 + 0.02 * rampe(t, 0.4, 0.9) - 0.02 * rampe(t, finK, finK + 0.5)), t,
    lacet: kVers * 0.85, tangage: 0.05 - kVers * 0.05, roulis: -1 + kVers * 2, regard: { x: kVers * 0.25, y: 0 },
    visage: vK, bouche: kDit ? boucheA(PISTE_K, t - kParle) : REPOS, force: kDit ? forceA(PISTE_K, t - kParle) : 0,
    ecoute: rampe(t, finK, finK + 0.6) - rampe(t, 10.6, 11.2),
    geste: t < 6 ? { nom: "presente", k: rampe(t, 3.0, 3.5) - rampe(t, 4.7, 5.2) } : { nom: "coeur", k: rampe(t, 10.7, 11.2) },
  };
  const b: Etat = {
    qui: "b", x: 795, y: 1500, taille: 820 * (1 + 0.02 * rampe(t, bParle - 0.3, bParle + 0.2) - 0.02 * rampe(t, finB, finB + 0.5)), t,
    lacet: -bVers * 0.85, tangage: 0, roulis: 1 - bVers * 2, regard: { x: -bVers * 0.25, y: 0 },
    visage: vB, bouche: bDit ? boucheA(PISTE_B, t - bParle) : REPOS, force: bDit ? forceA(PISTE_B, t - bParle) : 0,
    ecoute: rampe(t, 1.0, 1.6) - rampe(t, bParle - 0.5, bParle),
    geste: t < 10.3 ? { nom: "index", k: rampe(t, 7.3, 7.8) - rampe(t, 9.2, 9.7) } : { nom: "salut", k: rampe(t, 10.7, 11.2) },
  };
  return (
    <AbsoluteFill style={{ backgroundColor: THEME.fond, overflow: "hidden" }}>
      <ArcheBilal x={285} y={1500} taille={820} sens={1} couleur={ARCHE.k} />
      <ArcheBilal x={795} y={1500} taille={820} sens={1} />
      <Presentateur {...k} />
      <Presentateur {...b} />
    </AbsoluteFill>
  );
};
