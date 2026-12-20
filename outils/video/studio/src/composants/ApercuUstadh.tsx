import React from "react";
import { AbsoluteFill, useCurrentFrame } from "remotion";
import { C } from "../marque/jetons";
import { Ustadh } from "./Ustadh";

export const ApercuUstadh: React.FC = () => {
  const t = useCurrentFrame() / 30;
  return (
    <AbsoluteFill style={{ backgroundColor: C.toile }}>
      <Ustadh x={300} y={1000} taille={900} temps={t} parle={1} geste={0} />
      <Ustadh x={780} y={1900} taille={900} temps={t + 1} parle={0} geste={1} regard={0.5} />
    </AbsoluteFill>
  );
};
