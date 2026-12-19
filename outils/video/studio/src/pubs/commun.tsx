/**
 * Pièces communes aux publicités : conversion secondes → images, voix et sons placés à la seconde.
 * Les fichiers audio vivent dans public/audio/ (jamais versionné : la voix du directeur ne va pas
 * dans ce dépôt public).
 */
import React from "react";
import { AbsoluteFill, Audio, getStaticFiles, interpolate, OffthreadVideo, Sequence, staticFile } from "remotion";
import { Telephone } from "../composants/Telephone";
import { Toucher } from "../composants/Toucher";
import { FORMAT } from "../marque/jetons";

export const s = (secondes: number) => Math.round(secondes * FORMAT.ips);

/** Un son posé à `a` secondes, avec volume, fondu d'entrée et de sortie, et durée bornée. */
export const Son: React.FC<{ fichier: string; a: number; duree?: number; volume?: number; fondu?: number }> = ({ fichier, a, duree, volume = 1, fondu = 0 }) => {
  const total = duree ? s(duree) : undefined;
  // Un son pas encore fabriqué est simplement absent (aperçu voix seule).
  if (!getStaticFiles().some((f) => f.name === `audio/${fichier}`)) return null;
  return (
    <Sequence from={s(a)} durationInFrames={total} layout="none">
      <Audio
        src={staticFile(`audio/${fichier}`)}
        volume={(f) => {
          if (!fondu || !total) return volume;
          const n = s(fondu);
          return volume * interpolate(f, [0, n, total - n, total], [0, 1, 1, 0], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });
        }}
      />
    </Sequence>
  );
};

/**
 * Un passage de la vidéo d'écran réelle du directeur (public/ecran/), noms et photos floutés, dans
 * le téléphone, devant un plan flouté. `touchers` : là où le doigt touche, en points d'écran 390×844.
 */
export const EcranReel: React.FC<{
  fond: React.ReactNode;
  fichier: string;
  touchers?: { x: number; y: number; a: number }[];
  entree?: number | false;
}> = ({ fond, fichier, touchers = [], entree = false }) => (
  <AbsoluteFill>
    {fond}
    <Telephone largeur={640} y={1060} inclinaison={[2, 0, 0]} entree={entree} derive mention="Application réelle · noms floutés">
      <OffthreadVideo src={staticFile(`ecran/${fichier}`)} muted style={{ position: "absolute", inset: 0, width: "100%", height: "100%", objectFit: "cover" }} />
      {touchers.map((t, i) => <Toucher key={i} {...t} />)}
    </Telephone>
  </AbsoluteFill>
);
