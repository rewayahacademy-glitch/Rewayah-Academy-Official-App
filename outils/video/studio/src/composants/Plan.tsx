/**
 * Plan : un plan filmé (ou généré), recadré plein cadre en 1080 × 1920, avec l'étalonnage maison.
 *
 * L'étalonnage est le même sur tous les plans de toutes les publicités, pour qu'elles se
 * ressemblent : un peu plus froid, un peu moins saturé, des noirs relevés vers le violet, un léger
 * vignettage. Il ne se règle pas plan par plan ; on peut seulement le couper (`etalonnage={false}`).
 *
 * Props :
 * - `src` : fichier dans `public/` (ex. "plans/velo.mp4") ;
 * - `debut` : seconde du fichier où le plan commence (0 par défaut) ;
 * - `vitesse` : 1 = normale, 0,8 = ralenti doux (les plans générés durent 4 s : 0,8 donne 5 s) ;
 * - `poussee` : avancée lente de la caméra, [échelle de départ, échelle d'arrivée] sur la durée de
 *   la séquence ; `false` pour un plan fixe. Par défaut [1, 1.06] ;
 * - `cadrage` : point du plan gardé au centre quand on recadre, en parts (x, y), [0.5, 0.5] par défaut ;
 * - `zoom` : échelle de base (ex. 1.08 pour sortir un bord noir du cadre) ;
 * - `flous` : zones à défocaliser (faux texte, logo, visage). Chaque zone est un rectangle en parts
 *   du cadre final (x, y = coin haut gauche ; l, h = taille), avec `force` (pixels de flou, 16 par
 *   défaut), `rotation` (degrés) et `adouci` (bord fondu, 0 à 0,5 ; 0,22 par défaut). La zone suit
 *   la poussée de la caméra ;
 * - `flouGlobal` : flou de tout le plan, en pixels (pour en faire un fond derrière un téléphone) ;
 * - `voile` : assombrit le plan, 0 à 1 (fond derrière un téléphone ou un texte) ;
 * - `etalonnage`, `grain` : vrais par défaut.
 */
import React from "react";
import { AbsoluteFill, interpolate, OffthreadVideo, staticFile, useCurrentFrame, useVideoConfig } from "remotion";
import { C, rgba } from "../marque/jetons";
import { Grain } from "./Grain";

export type ZoneFloue = { x: number; y: number; l: number; h: number; force?: number; rotation?: number; adouci?: number };

export type PlanProps = {
  src: string;
  debut?: number;
  vitesse?: number;
  poussee?: [number, number] | false;
  cadrage?: [number, number];
  zoom?: number;
  flous?: ZoneFloue[];
  flouGlobal?: number;
  voile?: number;
  etalonnage?: boolean;
  grain?: boolean;
};

/** L'étalonnage maison, posé au-dessus de n'importe quelle image. */
export const Etalonnage: React.FC = () => (
  <>
    {/* Les noirs relevés vers le violet : seuls les tons plus sombres que cette teinte bougent. */}
    <AbsoluteFill style={{ backgroundColor: "#1D1436", mixBlendMode: "lighten", opacity: 0.42 }} />
    {/* Les hautes lumières tirées vers un blanc froid, à peine lavande. */}
    <AbsoluteFill style={{ backgroundColor: "#CDD0FF", mixBlendMode: "soft-light", opacity: 0.1 }} />
    {/* Le vignettage : rien au centre, un voile d'encre aux bords. */}
    <AbsoluteFill style={{ background: `radial-gradient(120% 85% at 50% 46%, ${rgba(C.encre, 0)} 52%, ${rgba(C.encre, 0.12)} 78%, ${rgba(C.encre, 0.34)} 100%)` }} />
  </>
);

/** Le filtre appliqué à l'image elle-même, avant les couches de l'étalonnage. */
export const FILTRE_ETALONNAGE = "saturate(0.87) contrast(1.04) brightness(0.99)";

export const Plan: React.FC<PlanProps> = ({ src, debut = 0, vitesse = 1, poussee = [1, 1.06], cadrage = [0.5, 0.5], zoom = 1, flous = [], flouGlobal = 0, voile = 0, etalonnage = true, grain = true }) => {
  const image = useCurrentFrame();
  const { durationInFrames, fps } = useVideoConfig();
  const echelle = zoom * (poussee ? interpolate(image, [0, durationInFrames], poussee, { extrapolateRight: "clamp" }) : 1);
  const filtres = [etalonnage ? FILTRE_ETALONNAGE : "", flouGlobal > 0 ? `blur(${flouGlobal}px)` : ""].join(" ").trim();
  const origine = `${cadrage[0] * 100}% ${cadrage[1] * 100}%`;
  return (
    <AbsoluteFill style={{ backgroundColor: C.encre, overflow: "hidden" }}>
      <AbsoluteFill style={{ transform: `scale(${echelle * (flouGlobal > 0 ? 1.08 : 1)})`, transformOrigin: origine }}>
        <OffthreadVideo
          src={staticFile(src)}
          muted
          playbackRate={vitesse}
          trimBefore={Math.round(debut * fps)}
          style={{ width: "100%", height: "100%", objectFit: "cover", objectPosition: origine, filter: filtres || undefined }}
        />
        {flous.map((z, i) => {
          const a = Math.max(0.01, Math.min(0.5, z.adouci ?? 0.22)) * 100;
          const masque = `linear-gradient(90deg, transparent 0%, #000 ${a}%, #000 ${100 - a}%, transparent 100%), linear-gradient(180deg, transparent 0%, #000 ${a}%, #000 ${100 - a}%, transparent 100%)`;
          return (
            <div
              key={i}
              style={{
                position: "absolute",
                left: `${z.x * 100}%`,
                top: `${z.y * 100}%`,
                width: `${z.l * 100}%`,
                height: `${z.h * 100}%`,
                transform: z.rotation ? `rotate(${z.rotation}deg)` : undefined,
                backdropFilter: `blur(${z.force ?? 16}px)`,
                WebkitMaskImage: masque,
                maskImage: masque,
                WebkitMaskComposite: "source-in",
                maskComposite: "intersect",
              }}
            />
          );
        })}
      </AbsoluteFill>
      {etalonnage && <Etalonnage />}
      {voile > 0 && <AbsoluteFill style={{ backgroundColor: rgba(C.encre, voile) }} />}
      {grain && <Grain />}
    </AbsoluteFill>
  );
};
