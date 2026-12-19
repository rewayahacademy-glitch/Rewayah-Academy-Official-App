/**
 * Toucher : le doigt qui touche l'écran, dessiné par-dessus une vidéo d'écran réelle (l'enregistrement
 * ne montre pas les touchers). Coordonnées dans l'écran de 390 × 844 du composant Telephone.
 * Props : `x`, `y` (points), `a` (seconde du toucher dans la séquence).
 */
import React from "react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { rgba } from "../marque/jetons";

export const Toucher: React.FC<{ x: number; y: number; a: number }> = ({ x, y, a }) => {
  const { fps } = useVideoConfig();
  const t = useCurrentFrame() / fps - a;
  if (t < -0.35 || t > 0.7) return null;
  const appui = interpolate(t, [-0.35, -0.05, 0.05, 0.3], [0, 1, 1, 0], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });
  const onde = interpolate(t, [0, 0.7], [0, 1], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });
  return (
    <>
      <div style={{ position: "absolute", left: x - 22, top: y - 22, width: 44, height: 44, borderRadius: 999, backgroundColor: rgba("#FFFFFF", 0.55 * appui), boxShadow: `0 0 0 2px ${rgba("#8652E6", 0.6 * appui)}, 0 4px 14px ${rgba("#110E20", 0.25 * appui)}`, transform: `scale(${0.85 + 0.15 * appui})` }} />
      {t >= 0 && <div style={{ position: "absolute", left: x - 22, top: y - 22, width: 44, height: 44, borderRadius: 999, boxShadow: `0 0 0 2px ${rgba("#8652E6", 0.5 * (1 - onde))}`, transform: `scale(${1 + onde * 1.4})` }} />}
    </>
  );
};
