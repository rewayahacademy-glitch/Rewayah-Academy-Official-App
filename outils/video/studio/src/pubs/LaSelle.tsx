/**
 * V1 « La selle » (autonomie). Scénario : docs/current/marque/SCENARIOS-LOT-1-2026-12-19.md.
 * Plans : vélo de dos, lecture (cahier défocalisé : écriture fausse de l'IA), père à la porte, fin.
 */
import React from "react";
import { AbsoluteFill, Sequence } from "remotion";
import { DUREE_FIN, Fin } from "../composants/Fin";
import { Plan } from "../composants/Plan";
import { Replique, SousTitres } from "../composants/SousTitres";
import { FLOU_CAHIER } from "../Gabarit";
import { s, Son } from "./commun";

const T = { velo: 0, lecture: 5, pere: 11, fin: 15 };
export const DUREE_LA_SELLE = s(T.fin + DUREE_FIN);

const REPLIQUES: Replique[] = [
  { debut: 0.3, fin: 2.4, texte: "Chez Rewayah Academy, on prépare un jour précis :" },
  { debut: 2.4, fin: 4.8, texte: "celui où vous lâchez la selle." },
  { debut: 5.3, fin: 8.0, texte: "Trois fois par semaine, la même petite classe, le même enseignant," },
  { debut: 8.0, fin: 10.9, texte: "pour qu'un jour il lise seul." },
  { debut: 11.3, fin: 14.8, texte: "Et vous, vous le regardez avancer." },
];

export const LaSelle: React.FC = () => (
  <AbsoluteFill style={{ backgroundColor: "#16161E" }}>
    <Sequence from={s(T.velo)} durationInFrames={s(T.lecture - T.velo)}>
      <Plan src="plans/velo.mp4" vitesse={0.8} cadrage={[0.5, 0.55]} />
    </Sequence>
    <Sequence from={s(T.lecture)} durationInFrames={s(T.pere - T.lecture)}>
      <Plan src="plans/lecture.mp4" vitesse={0.67} flous={FLOU_CAHIER} cadrage={[0.4, 0.45]} />
    </Sequence>
    <Sequence from={s(T.pere)} durationInFrames={s(T.fin - T.pere)}>
      <Plan src="plans/pere-porte.mp4" vitesse={1} cadrage={[0.6, 0.4]} />
    </Sequence>
    <Sequence from={s(T.fin)} durationInFrames={s(DUREE_FIN)}>
      <Fin />
    </Sequence>
    <SousTitres repliques={REPLIQUES} revelation="phrase" />
    <Son fichier="parc.wav" a={0} duree={5.4} volume={0.5} fondu={0.5} />
    <Son fichier="page.wav" a={6.2} volume={0.6} />
    <Son fichier="maison.wav" a={5} duree={10.4} volume={0.35} fondu={0.6} />
    <Son fichier="porte.wav" a={T.fin + 0.2} volume={0.7} />
    <Son fichier="s1.wav" a={0.3} />
    <Son fichier="s2.wav" a={5.3} />
    <Son fichier="s3.wav" a={11.3} />
    <Son fichier="fin.wav" a={T.fin + 1.1} />
  </AbsoluteFill>
);
