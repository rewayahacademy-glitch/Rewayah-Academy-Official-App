/**
 * V1 « Il lira seul » (autonomie), version revue du 19/12/2026 : on dit d'abord ce qu'est Rewayah
 * et qu'on y apprend le Coran, en français simple, sans image de style (« lâcher la selle » ne se
 * comprenait pas), avec du temps entre les phrases. Deux passages de la vidéo d'écran réelle
 * (classe, puis « Où en est »), floutés. Scénario : docs/current/marque/SCENARIOS-LOT-1-2026-12-19.md.
 */
import React from "react";
import { AbsoluteFill, Sequence } from "remotion";
import { Fin } from "../composants/Fin";
import { Plan } from "../composants/Plan";
import { Replique, SousTitres } from "../composants/SousTitres";
import { FLOU_CAHIER } from "../Gabarit";
import { EcranReel, s, Son } from "./commun";

const T = { velo: 0, lecture: 7, classe: 13, pere: 17.3, progres: 21.9, fin: 27.3, total: 33.1 };
export const DUREE_LA_SELLE = s(T.total);

const FOND_LECTURE = <Plan src="plans/lecture.mp4" vitesse={0.6} flous={FLOU_CAHIER} flouGlobal={22} voile={0.45} poussee={[1, 1.04]} />;

const REPLIQUES: Replique[] = [
  { debut: 0.5, fin: 3.7, texte: "Rewayah Academy, c'est une école de Coran en ligne." },
  { debut: 4.3, fin: 6.9, texte: "Pour les enfants et pour les adultes." },
  { debut: T.lecture + 0.5, fin: T.lecture + 5.3, texte: "Trois fois par semaine, votre enfant retrouve la même petite classe et le même enseignant." },
  { debut: T.pere + 0.5, fin: T.pere + 3.3, texte: "Petit à petit, il apprend à lire le Coran seul." },
];
// Sur les écrans du téléphone, le sous-titre monte au-dessus de l'appareil pour ne pas le couvrir.
const HAUT: Replique[] = [{ debut: T.progres + 0.8, fin: T.progres + 3.1, texte: "Et vous, vous le voyez progresser." }];

export const LaSelle: React.FC = () => (
  <AbsoluteFill style={{ backgroundColor: "#16161E" }}>
    <Sequence from={s(T.velo)} durationInFrames={s(T.lecture - T.velo)}>
      <Plan src="plans/velo.mp4" vitesse={0.57} cadrage={[0.5, 0.55]} />
    </Sequence>
    <Sequence from={s(T.lecture)} durationInFrames={s(T.classe - T.lecture)}>
      <Plan src="plans/lecture.mp4" vitesse={0.67} flous={FLOU_CAHIER} cadrage={[0.4, 0.45]} />
    </Sequence>
    <Sequence from={s(T.classe)} durationInFrames={s(T.pere - T.classe)}>
      <EcranReel fond={FOND_LECTURE} fichier="p2.mp4" entree={0} touchers={[{ x: 325, y: 687, a: 1.0 }]} />
    </Sequence>
    <Sequence from={s(T.pere)} durationInFrames={s(T.progres - T.pere)}>
      <Plan src="plans/pere-porte.mp4" vitesse={0.87} cadrage={[0.6, 0.4]} />
    </Sequence>
    <Sequence from={s(T.progres)} durationInFrames={s(T.fin - T.progres)}>
      <EcranReel fond={FOND_LECTURE} fichier="p3.mp4" entree={0} />
    </Sequence>
    <Sequence from={s(T.fin)} durationInFrames={s(T.total - T.fin)}>
      <Fin />
    </Sequence>
    <SousTitres repliques={REPLIQUES} revelation="phrase" />
    <SousTitres repliques={HAUT} hauteur={0.15} taille={46} revelation="phrase" />
    <Son fichier="parc.wav" a={0} duree={T.lecture} volume={0.5} fondu={0.5} />
    <Son fichier="maison.wav" a={T.lecture} duree={T.fin - T.lecture} volume={0.35} fondu={0.6} />
    <Son fichier="page.wav" a={T.lecture + 1.2} volume={0.6} />
    <Son fichier="tap.wav" a={T.classe + 0.95} volume={0.45} />
    <Son fichier="porte.wav" a={T.fin + 0.2} volume={0.6} />
    <Son fichier="a1.wav" a={0.5} />
    <Son fichier="a2.wav" a={4.3} />
    <Son fichier="a3.wav" a={T.lecture + 0.5} />
    <Son fichier="a4.wav" a={T.pere + 0.5} />
    <Son fichier="a5.wav" a={T.progres + 0.8} />
    <Son fichier="afin.wav" a={T.fin + 0.8} />
  </AbsoluteFill>
);
