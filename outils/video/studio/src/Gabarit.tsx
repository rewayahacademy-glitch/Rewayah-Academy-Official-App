/**
 * Gabarit : la démonstration du modèle de publicité Rewayah (1080 × 1920, 30 images par seconde).
 * Elle enchaîne tous les composants : plan, plan avec zone défocalisée, téléphone avec la classe
 * en direct, plan, carton de fin, avec des sous-titres d'exemple. Aucune musique : la voix et les
 * effets sonores s'ajoutent ensuite.
 *
 * Une nouvelle publicité copie ce fichier, change les plans et les répliques, et garde `Fin`.
 * Les textes ci-dessous sont des exemples de mise en page, pas un script validé.
 */
import React from "react";
import { AbsoluteFill, interpolate, OffthreadVideo, Sequence, staticFile, useCurrentFrame } from "remotion";
import { EcranSalleDirect, SupportLettres } from "./composants/ecrans/EcranSalleDirect";
import { DUREE_FIN, Fin } from "./composants/Fin";
import { FILTRE_ETALONNAGE, Plan } from "./composants/Plan";
import { Replique, SousTitres } from "./composants/SousTitres";
import { Telephone } from "./composants/Telephone";
import { FORMAT } from "./marque/jetons";

const s = (secondes: number) => Math.round(secondes * FORMAT.ips);

/** Le découpage, en secondes : [début, durée]. */
export const DECOUPAGE = { velo: [0, 4.4], lecture: [4.4, 4], telephone: [8.4, 4.6], pere: [13, 3.5], fin: [16.5, DUREE_FIN] } as const;
export const DUREE_GABARIT = s(DECOUPAGE.fin[0] + DECOUPAGE.fin[1]);

const REPLIQUES: Replique[] = [
  { debut: 0.5, fin: 4.1, texte: "Un jour, il avance seul." },
  { debut: 4.7, fin: 8.1, texte: "Trois fois par semaine, sa classe l'attend." },
  { debut: 13.3, fin: 16.2, texte: "Vous savez où il en est, même de loin." },
];

/** La zone du cahier dans `lecture.mp4` : son écriture est fausse, on la défocalise. */
export const FLOU_CAHIER = [{ x: 0.42, y: 0.585, l: 0.68, h: 0.28, rotation: 8, force: 15, adouci: 0.14 }];

const Fondu: React.FC<{ duree: number; children: React.ReactNode }> = ({ duree, children }) => {
  const image = useCurrentFrame();
  return <AbsoluteFill style={{ opacity: interpolate(image, [0, duree], [0, 1], { extrapolateRight: "clamp" }) }}>{children}</AbsoluteFill>;
};

export const SceneTelephone: React.FC = () => (
  <AbsoluteFill>
    {/* Derrière le téléphone : le parent, là où il est, défocalisé et assombri. */}
    <Plan src="plans/infirmiere.mp4" vitesse={0.8} zoom={1.1} flouGlobal={22} voile={0.42} poussee={[1, 1.04]} />
    <Telephone largeur={590} y={1120} inclinaison={[3, -5, 0]} entree={0.1}>
      <EcranSalleDirect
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
    <SousTitres hauteur={0.2} taille={48} repliques={[{ debut: 0.6, fin: 4.4, texte: "Où que vous soyez, vous entrez dans sa classe." }]} />
  </AbsoluteFill>
);

export const Gabarit: React.FC = () => (
  <AbsoluteFill style={{ backgroundColor: "#16161E" }}>
    <Sequence from={s(DECOUPAGE.velo[0])} durationInFrames={s(DECOUPAGE.velo[1])}>
      <Plan src="plans/velo.mp4" vitesse={0.88} cadrage={[0.5, 0.55]} />
    </Sequence>
    <Sequence from={s(DECOUPAGE.lecture[0])} durationInFrames={s(DECOUPAGE.lecture[1])}>
      <Plan src="plans/lecture.mp4" vitesse={0.95} flous={FLOU_CAHIER} cadrage={[0.4, 0.45]} />
    </Sequence>
    <Sequence from={s(DECOUPAGE.telephone[0])} durationInFrames={s(DECOUPAGE.telephone[1])}>
      <SceneTelephone />
    </Sequence>
    <Sequence from={s(DECOUPAGE.pere[0])} durationInFrames={s(DECOUPAGE.pere[1])}>
      <Plan src="plans/pere-porte.mp4" vitesse={0.95} cadrage={[0.6, 0.4]} />
    </Sequence>
    <Sequence from={s(DECOUPAGE.fin[0])} durationInFrames={s(DECOUPAGE.fin[1])}>
      <Fondu duree={8}>
        <Fin />
      </Fondu>
    </Sequence>
    <SousTitres repliques={REPLIQUES} />
  </AbsoluteFill>
);
