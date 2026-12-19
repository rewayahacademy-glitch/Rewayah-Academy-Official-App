/**
 * V2 « Où que vous soyez » (proximité), version adaptée du 19/12/2026 : aucune vidéo de la salle en
 * direct n'est disponible, les écrans sont la vidéo d'écran réelle du directeur (noms, matricule,
 * photos floutés, rien de changé), découpée en quatre passages ralentis (public/ecran/p1 à p4.mp4).
 * Scénario : docs/current/marque/SCENARIOS-LOT-1-2026-12-19.md.
 */
import React from "react";
import { AbsoluteFill, OffthreadVideo, Sequence, staticFile } from "remotion";
import { Fin } from "../composants/Fin";
import { Plan } from "../composants/Plan";
import { Replique, SousTitres } from "../composants/SousTitres";
import { Telephone } from "../composants/Telephone";
import { Toucher } from "../composants/Toucher";
import { s, Son } from "./commun";

// Découpage en secondes ; chaque passage d'écran dure ce que dure son fichier ralenti.
const T = { infirmiere: 0, p1: 5, p2: 11.1, p3: 15.4, p4: 21.6, sourire: 25.9, fin: 28.6, total: 35.4 };
export const DUREE_OU_QUE_VOUS_SOYEZ = s(T.total);

const FOND = <Plan src="plans/infirmiere.mp4" vitesse={0.6} zoom={1.12} flouGlobal={22} voile={0.45} poussee={[1, 1.04]} />;
const MENTION = "Application réelle · noms floutés";

const Ecran: React.FC<{ fichier: string; touchers?: { x: number; y: number; a: number }[]; entree?: number | false }> = ({ fichier, touchers = [], entree = false }) => (
  <AbsoluteFill>
    {FOND}
    <Telephone largeur={640} y={1060} inclinaison={[2, 0, 0]} entree={entree} derive mention={MENTION}>
      <OffthreadVideo src={staticFile(`ecran/${fichier}`)} muted style={{ position: "absolute", inset: 0, width: "100%", height: "100%", objectFit: "cover" }} />
      {touchers.map((t, i) => <Toucher key={i} {...t} />)}
    </Telephone>
  </AbsoluteFill>
);

const HAUT: Replique[] = [
  { debut: T.p1 + 0.4, fin: T.p1 + 3.5, texte: "Rewayah Academy, l'école de Coran en ligne." },
  { debut: T.p1 + 3.9, fin: T.p1 + 6.1, texte: "Tous vos enfants, dans un seul espace." },
  { debut: T.p2 + 0.2, fin: T.p2 + 4.3, texte: "Sa classe, son enseignant, son prochain cours." },
  { debut: T.p3 + 0.4, fin: T.p3 + 5.7, texte: "Son étape, les sourates validées, la page où la classe s'est arrêtée." },
  { debut: T.p4 + 0.3, fin: T.p4 + 3.9, texte: "Et pendant le cours, vous pouvez entrer dans sa classe, sans le déranger." },
];
const BAS: Replique[] = [
  { debut: 0.4, fin: 2.9, texte: "Il est dix-huit heures. Vous êtes au travail." },
  { debut: 3.1, fin: 4.95, texte: "Mais vous savez où en est votre enfant." },
  { debut: T.sourire + 0.3, fin: T.sourire + 2.4, texte: "Pas besoin d'être à côté de lui." },
];

export const OuQueVousSoyez: React.FC = () => (
  <AbsoluteFill style={{ backgroundColor: "#16161E" }}>
    <Sequence from={s(T.infirmiere)} durationInFrames={s(T.p1)}>
      <Plan src="plans/infirmiere.mp4" vitesse={0.8} zoom={1.12} cadrage={[0.55, 0.45]} />
    </Sequence>
    <Sequence from={s(T.p1)} durationInFrames={s(T.p2 - T.p1)}>
      <Ecran fichier="p1.mp4" entree={0} touchers={[{ x: 54, y: 129, a: 2.5 }, { x: 145, y: 133, a: 5.3 }]} />
    </Sequence>
    <Sequence from={s(T.p2)} durationInFrames={s(T.p3 - T.p2)}>
      <Ecran fichier="p2.mp4" touchers={[{ x: 325, y: 687, a: 1.0 }]} />
    </Sequence>
    <Sequence from={s(T.p3)} durationInFrames={s(T.p4 - T.p3)}>
      <Ecran fichier="p3.mp4" />
    </Sequence>
    <Sequence from={s(T.p4)} durationInFrames={s(T.sourire - T.p4)}>
      <Ecran fichier="p4.mp4" />
    </Sequence>
    <Sequence from={s(T.sourire)} durationInFrames={s(T.fin - T.sourire)}>
      <Plan src="plans/infirmiere.mp4" debut={1.9} vitesse={0.8} zoom={1.12} cadrage={[0.55, 0.45]} />
    </Sequence>
    <Sequence from={s(T.fin)} durationInFrames={s(T.total - T.fin)}>
      <Fin />
    </Sequence>
    <SousTitres repliques={BAS} revelation="phrase" />
    <SousTitres repliques={HAUT} hauteur={0.15} taille={46} revelation="phrase" />
    <Son fichier="hopital.wav" a={0} duree={T.fin} volume={0.35} fondu={0.8} />
    <Son fichier="tap.wav" a={T.p1 + 2.45} volume={0.45} />
    <Son fichier="tap.wav" a={T.p1 + 5.25} volume={0.45} />
    <Son fichier="tap.wav" a={T.p2 + 0.95} volume={0.45} />
    <Son fichier="porte.wav" a={T.fin + 0.2} volume={0.6} />
    <Son fichier="b1.wav" a={0.4} />
    <Son fichier="c2.wav" a={3.1} />
    <Son fichier="c3.wav" a={T.p1 + 0.4} />
    <Son fichier="c4.wav" a={T.p1 + 3.9} />
    <Son fichier="c5.wav" a={T.p2 + 0.2} />
    <Son fichier="c6.wav" a={T.p3 + 0.4} />
    <Son fichier="c7.wav" a={T.p4 + 0.3} />
    <Son fichier="b6.wav" a={T.sourire + 0.3} />
    <Son fichier="bfin.wav" a={T.fin + 0.6} />
  </AbsoluteFill>
);
