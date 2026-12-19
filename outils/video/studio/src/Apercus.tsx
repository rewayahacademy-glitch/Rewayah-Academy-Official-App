/**
 * Aperçus : une petite composition par composant, pour le régler seul dans le studio.
 */
import React from "react";
import { AbsoluteFill } from "remotion";
import { EcranAccueilFamille } from "./composants/ecrans/EcranAccueilFamille";
import { EcranSalleDirect } from "./composants/ecrans/EcranSalleDirect";
import { Icone, ICONES } from "./composants/ecrans/Icone";
import { Plan } from "./composants/Plan";
import { Praxis } from "./composants/Praxis";
import { SousTitres } from "./composants/SousTitres";
import { Telephone } from "./composants/Telephone";
import { C, halo, P } from "./marque/jetons";
import { FLOU_CAHIER } from "./Gabarit";

export const ApercuPlan: React.FC = () => <Plan src="plans/lecture.mp4" vitesse={0.8} flous={FLOU_CAHIER} cadrage={[0.4, 0.45]} />;

/** L'étalonnage : à gauche le plan brut, à droite le plan étalonné. */
export const ApercuEtalonnage: React.FC<{ src: string }> = ({ src }) => (
  <AbsoluteFill>
    <Plan src={src} etalonnage={false} grain={false} poussee={false} />
    <AbsoluteFill style={{ clipPath: "inset(0 0 0 50%)" }}>
      <Plan src={src} poussee={false} />
    </AbsoluteFill>
    <div style={{ position: "absolute", left: 539, top: 0, bottom: 0, width: 2, backgroundColor: C.blanc, opacity: 0.6 }} />
  </AbsoluteFill>
);

export const ApercuSousTitres: React.FC = () => (
  <AbsoluteFill>
    <Plan src="plans/pere-porte.mp4" vitesse={0.8} cadrage={[0.6, 0.4]} />
    <SousTitres repliques={[{ debut: 0.3, fin: 2.4, texte: "Vous savez où il en est, même de loin." }, { debut: 2.5, fin: 4.8, texte: "Sa classe, son enseignant, son horaire." }]} />
  </AbsoluteFill>
);

export const ApercuTelephoneSalle: React.FC = () => (
  <AbsoluteFill style={{ backgroundColor: C.nuitViolette }}>
    <Telephone largeur={760} y={960}>
      <EcranSalleDirect />
    </Telephone>
  </AbsoluteFill>
);

export const ApercuTelephoneAccueil: React.FC = () => (
  <AbsoluteFill style={{ backgroundColor: C.nuitViolette }}>
    <Telephone largeur={760} y={960}>
      <EcranAccueilFamille />
    </Telephone>
  </AbsoluteFill>
);

/** Praxis sur ses fonds permis (violet, sombre), au repos puis en salut, et à petite taille. */
export const ApercuPraxis: React.FC = () => (
  <AbsoluteFill style={{ backgroundColor: C.violet }}>
    <div style={{ position: "absolute", left: 0, top: 0, width: 1080, height: 1080, background: halo(C.blanc, 0.26, 0.4) }} />
    <Praxis x={540} y={900} largeur={760} salutA={2} />
    <div style={{ position: "absolute", left: 0, top: 1080, width: 1080, height: 840, backgroundColor: C.nuit }}>
      <div style={{ position: "absolute", left: 30, top: 60, width: 640, height: 640, background: halo(C.lavande, 0.4, 0.4) }} />
      <Praxis x={350} y={620} largeur={420} salutA={0.4} lumiere={{ couleur: "#EFE7FF", contre: 0.75 }} />
      <Praxis x={800} y={420} largeur={96} fige />
      <Praxis x={800} y={620} largeur={40} fige />
    </div>
  </AbsoluteFill>
);

/** Planche de contrôle des icônes Phosphor (codes à vérifier à l'œil). */
export const ApercuIcones: React.FC = () => (
  <AbsoluteFill style={{ backgroundColor: C.toile, padding: 60, display: "flex", flexDirection: "row", flexWrap: "wrap", gap: 40, alignContent: "flex-start" }}>
    {(Object.keys(ICONES) as (keyof typeof ICONES)[]).map((n) => (
      <div key={n} style={{ width: 200, textAlign: "center", fontFamily: P.texte, fontSize: 24, color: C.encre }}>
        <Icone nom={n} taille={90} />
        <Icone nom={n} taille={90} pleine />
        <div>{n}</div>
      </div>
    ))}
  </AbsoluteFill>
);
