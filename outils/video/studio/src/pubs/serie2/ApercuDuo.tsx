/** Aperçu : les deux présentateurs, chacun dans son arche (cadre de base du dialogue). */
import React from "react";
import { AbsoluteFill, useCurrentFrame } from "remotion";
import { Ustadh } from "../../composants/Ustadh";
import { FORMAT } from "../../marque/jetons";
import { ArcheBilal, THEME } from "../serie/moteur";

export const ApercuDuo: React.FC = () => {
  const t = useCurrentFrame() / FORMAT.ips;
  return (
    <AbsoluteFill style={{ backgroundColor: THEME.fond, overflow: "hidden" }}>
      <ArcheBilal x={300} y={1240} taille={720} sens={1} couleur="#C9AEFF" />
      <ArcheBilal x={780} y={1240} taille={740} sens={1} />
      <Ustadh x={300} y={1240} taille={720} temps={t} parle={1} sens={1} expression="sourire" tenue="lilas" femme face={1} />
      <Ustadh x={780} y={1240} taille={740} temps={t + 1.3} sens={1} expression="sourire" tenue="blanc" face={1} />
    </AbsoluteFill>
  );
};
