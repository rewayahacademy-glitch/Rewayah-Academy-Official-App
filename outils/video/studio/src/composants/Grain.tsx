/**
 * Grain : un bruit très léger posé sur l'image. Il casse les bandes des dégradés sombres après
 * compression et donne aux plans générés une matière de film. Toujours la même force partout.
 *
 * Props : `force` (opacité, 0,07 par défaut).
 */
import React from "react";
import { AbsoluteFill, random, staticFile, useCurrentFrame } from "remotion";

export const Grain: React.FC<{ force?: number }> = ({ force = 0.07 }) => {
  const image = useCurrentFrame();
  const dx = Math.round(random(`gx${image}`) * 320), dy = Math.round(random(`gy${image}`) * 320);
  return (
    <AbsoluteFill
      style={{
        backgroundImage: `url(${staticFile("grain.png")})`,
        backgroundPosition: `${dx}px ${dy}px`,
        backgroundSize: "320px 320px",
        mixBlendMode: "overlay",
        opacity: force,
        pointerEvents: "none",
      }}
    />
  );
};
