/**
 * V2 « Où que vous soyez » (proximité). Scénario : docs/current/marque/SCENARIOS-LOT-1-2026-12-19.md.
 * Vérité de l'application : le parent entre dans la salle sans micro ni caméra, visite limitée
 * (compte à rebours et nombre de visites, visibles à l'écran) ; son espace montre la classe et les séances.
 */
import React from "react";
import { AbsoluteFill, OffthreadVideo, Sequence, staticFile } from "remotion";
import { EcranAccueilFamille } from "../composants/ecrans/EcranAccueilFamille";
import { EcranSalleDirect, SupportLettres } from "../composants/ecrans/EcranSalleDirect";
import { DUREE_FIN, Fin } from "../composants/Fin";
import { FILTRE_ETALONNAGE, Plan } from "../composants/Plan";
import { Replique, SousTitres } from "../composants/SousTitres";
import { Telephone } from "../composants/Telephone";
import { s, Son } from "./commun";

const T = { infirmiere: 0, salle: 3.2, accueil: 8.6, retour: 13.4, fin: 15.6 };
export const DUREE_OU_QUE_VOUS_SOYEZ = s(T.fin + DUREE_FIN);

const FOND = <Plan src="plans/infirmiere.mp4" vitesse={0.8} zoom={1.12} flouGlobal={22} voile={0.42} poussee={[1, 1.04]} />;

const REPLIQUES: Replique[] = [
  { debut: 0.3, fin: 3.0, texte: "Rewayah Academy. Vous êtes au travail." },
  { debut: 3.4, fin: 5.4, texte: "Et vous êtes quand même dans sa classe." },
  { debut: 5.4, fin: 8.3, texte: "En direct, sans micro, sans caméra, sans le déranger." },
  { debut: 8.8, fin: 10.9, texte: "Sa classe, ses séances, ses paiements :" },
  { debut: 10.9, fin: 13.3, texte: "tout se gère depuis votre espace." },
  { debut: 13.6, fin: 15.5, texte: "Vous n'avez pas besoin d'être assis à côté." },
];

export const OuQueVousSoyez: React.FC = () => (
  <AbsoluteFill style={{ backgroundColor: "#16161E" }}>
    <Sequence from={s(T.infirmiere)} durationInFrames={s(T.salle - T.infirmiere)}>
      <Plan src="plans/infirmiere.mp4" vitesse={0.9} zoom={1.12} cadrage={[0.55, 0.45]} />
    </Sequence>
    <Sequence from={s(T.salle)} durationInFrames={s(T.accueil - T.salle)}>
      <AbsoluteFill>
        {FOND}
        <Telephone largeur={590} y={1120} inclinaison={[3, -5, 0]} entree={0.1}>
          <EcranSalleDirect
            classe="Classe du lundi, mercredi, vendredi"
            support={<SupportLettres />}
            participants={[
              { nom: "Ustadh Ibrahima", initiales: "IB" },
              {
                nom: "Yusuf",
                parle: true,
                video: <OffthreadVideo src={staticFile("plans/lecture.mp4")} muted playbackRate={0.8} style={{ width: "100%", height: "100%", objectFit: "cover", objectPosition: "22% 30%", transform: "scale(1.5)", transformOrigin: "25% 32%", filter: FILTRE_ETALONNAGE }} />,
              },
            ]}
          />
        </Telephone>
      </AbsoluteFill>
    </Sequence>
    <Sequence from={s(T.accueil)} durationInFrames={s(T.retour - T.accueil)}>
      <AbsoluteFill>
        {FOND}
        <Telephone largeur={590} y={1120} inclinaison={[3, 5, 0]} entree={0.1}>
          <EcranAccueilFamille />
        </Telephone>
      </AbsoluteFill>
    </Sequence>
    <Sequence from={s(T.retour)} durationInFrames={s(T.fin - T.retour)}>
      <Plan src="plans/infirmiere.mp4" debut={1.8} vitesse={0.9} zoom={1.12} cadrage={[0.55, 0.45]} />
    </Sequence>
    <Sequence from={s(T.fin)} durationInFrames={s(DUREE_FIN)}>
      <Fin />
    </Sequence>
    <SousTitres repliques={REPLIQUES.slice(0, 1)} revelation="phrase" />
    <SousTitres repliques={REPLIQUES.slice(1, 5)} hauteur={0.2} taille={48} revelation="phrase" />
    <SousTitres repliques={REPLIQUES.slice(5)} revelation="phrase" />
    <Son fichier="hopital.wav" a={0} duree={T.fin} volume={0.4} fondu={0.6} />
    <Son fichier="tap.wav" a={T.salle + 0.1} volume={0.6} />
    <Son fichier="tap.wav" a={T.accueil + 0.1} volume={0.6} />
    <Son fichier="porte.wav" a={T.fin + 0.2} volume={0.7} />
    <Son fichier="o1.wav" a={0.3} />
    <Son fichier="o2.wav" a={3.4} />
    <Son fichier="o3.wav" a={8.8} />
    <Son fichier="o4.wav" a={13.6} />
    <Son fichier="fin.wav" a={T.fin + 1.1} />
  </AbsoluteFill>
);
