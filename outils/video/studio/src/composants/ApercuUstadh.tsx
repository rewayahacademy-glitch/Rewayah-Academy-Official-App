/**
 * La planche des poses de l'ustadh (consigne du 20/12/2026 : « une bibliothèque de poses et d'expressions, livrée à
 * part et réutilisable »). Douze cases : chaque expression de `EXPRESSIONS`, avec le geste qui lui va, en tenue
 * blanche sur le fond sombre des publicités. Image fixe : `npx remotion still … ApercuUstadh`.
 */
import React from "react";
import { AbsoluteFill, useCurrentFrame } from "remotion";
import { C, P } from "../marque/jetons";
import { Main, NomExpression, Ustadh } from "./Ustadh";

const POSES: { nom: string; e: NomExpression; main?: Main; geste?: number; baguette?: boolean }[] = [
  { nom: "Accueil, sourire", e: "sourire", main: "salut", geste: 1 },
  { nom: "Explique", e: "neutre", main: "presente", geste: 1 },
  { nom: "Montre", e: "enthousiaste", baguette: true },
  { nom: "Question", e: "interroge" },
  { nom: "Réflexion", e: "reflexion", main: "menton", geste: 1 },
  { nom: "Étonné, amusé", e: "etonne" },
  { nom: "Surpris", e: "surpris" },
  { nom: "Enthousiaste", e: "enthousiaste", main: "salut", geste: 1 },
  { nom: "Clin d'œil complice", e: "complice" },
  { nom: "Rire", e: "rire" },
  { nom: "« Pas simple… »", e: "gene", main: "haussement", geste: 1 },
  { nom: "Neutre", e: "neutre" },
];

const Planche: React.FC<{ femme?: boolean }> = ({ femme }) => {
  const t = useCurrentFrame() / 30 + 0.3;
  const L = 360, H = 480;
  return (
    <AbsoluteFill style={{ backgroundColor: C.encre }}>
      {POSES.map((p, i) => {
        const cx = (i % 3) * L, cy = Math.floor(i / 3) * H;
        return (
          <div key={p.nom} style={{ position: "absolute", left: cx, top: cy, width: L, height: H, overflow: "hidden", borderRight: "1px solid #2A2540", borderBottom: "1px solid #2A2540" }}>
            <div style={{ position: "absolute", left: 0, top: 0, width: L, height: H, transform: `translate(${-cx}px, ${-cy}px)` }}>
              <Ustadh x={cx + 170} y={cy + H + 40} taille={430} temps={t} tenue={femme ? "lilas" : "blanc"} femme={femme} face={femme && i % 2 === 0 ? 1 : 0} expression={p.e} main={p.main} geste={p.geste ?? 0}
                cible={p.baguette ? { x: cx + 340, y: cy + 60 } : undefined} doigt={p.baguette ? 1 : 0} />
            </div>
            <div style={{ position: "absolute", left: 18, top: 16, fontFamily: P.texte, fontWeight: 700, fontSize: 24, color: C.lilasPale }}>{p.nom}</div>
          </div>
        );
      })}
    </AbsoluteFill>
  );
};

export const ApercuUstadh: React.FC = () => <Planche />;
/** Sayyida, l'enseignante : une case sur deux de face. */
export const ApercuSayyida: React.FC = () => <Planche femme />;
