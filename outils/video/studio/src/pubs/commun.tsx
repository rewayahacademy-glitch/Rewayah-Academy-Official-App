/**
 * Pièces communes aux publicités : conversion secondes → images, voix et sons placés à la seconde.
 * Les fichiers audio vivent dans public/audio/ (jamais versionné : la voix du directeur ne va pas
 * dans ce dépôt public).
 */
import React from "react";
import { Audio, getStaticFiles, interpolate, Sequence, staticFile } from "remotion";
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
