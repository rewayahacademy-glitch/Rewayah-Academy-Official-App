/** Aperçu des écrans de l'inscription (scenes/ecransInscription.tsx), côte à côte. */
import React from "react";
import { AbsoluteFill } from "remotion";
import { THEME } from "../serie/moteur";
import { EcranDemande, EcranJours, EcranPlaces, EcranPremierMois, EcranQui, EcranSuivi } from "./scenes/ecransInscription";

const ECRANS = [
  <EcranQui choix={1} />, <EcranDemande accepte={1} />, <EcranJours choisis={[1, 1, 0]} />,
  <EcranPlaces choisie={1} />, <EcranPremierMois />, <EcranSuivi etape={2} />,
];
export const ApercuInscription: React.FC = () => (
  <AbsoluteFill style={{ backgroundColor: THEME.fond }}>
    {ECRANS.map((e, i) => (
      <div key={i} style={{ position: "absolute", left: 20 + i * 410, top: 20, width: 390, height: 844, borderRadius: 40, overflow: "hidden" }}>{e}</div>
    ))}
  </AbsoluteFill>
);
