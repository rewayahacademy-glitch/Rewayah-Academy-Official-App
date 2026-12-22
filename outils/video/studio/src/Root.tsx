/**
 * Les compositions du studio vidéo de Rewayah Academy.
 * - `Gabarit` : la démonstration complète du modèle de publicité (à copier pour chaque publicité) ;
 * - `Apercu…` : chaque composant seul.
 * Rendu : `npx remotion render Gabarit sortie.mp4` (voir LISEZ-MOI.md).
 */
import React from "react";
import { Composition, Folder } from "remotion";
import "./marque/polices";
import { ApercuEtalonnage, ApercuIcones, ApercuPlan, ApercuPraxis, ApercuSousTitres, ApercuTelephoneAccueil, ApercuTelephoneSalle } from "./Apercus";
import { DUREE_FIN, Fin } from "./composants/Fin";
import { DUREE_GABARIT, Gabarit, SceneTelephone } from "./Gabarit";
import { FORMAT } from "./marque/jetons";
import { ApercuSayyida, ApercuUstadh } from "./composants/ApercuUstadh";
import { DUREE_LA_SELLE, LaSelle } from "./pubs/LaSelle";
import { DUREE_LA_TABLE, LaTable } from "./pubs/LaTable";
import { CommentSInscrire, DUREE_COMMENT_S_INSCRIRE } from "./pubs/CommentSInscrire";
import { M01, V01 } from "./pubs/serie/V01";
import { M02, V02 } from "./pubs/serie/V02";
import { M03, V03 } from "./pubs/serie/V03";
import { M05, V05 } from "./pubs/serie/V05";
import { M06, V06 } from "./pubs/serie/V06";
import { M08, V08 } from "./pubs/serie/V08";
import { M09, V09 } from "./pubs/serie/V09";
import { M04, V04 } from "./pubs/serie/V04";
import { M07, V07 } from "./pubs/serie/V07";
import { M10, V10 } from "./pubs/serie/V10";
import { M06D, V06D } from "./pubs/serie2/V06D";
import { M06S, V06S } from "./pubs/serie2/V06S";
import { M11, V11 } from "./pubs/serie2/V11";
import { Auto, moteurAuto } from "./pubs/serie2/Auto";
import { AUTOS } from "./pubs/serie2/autos";
import { ApercuDuo } from "./pubs/serie2/ApercuDuo";
import { ApercuInscription } from "./pubs/serie2/ApercuInscription";
import { FilmPresentateurs, PlanchePresentateurs } from "./pubs/serie2/ApercuPresentateurs";
import { DUREE_QUE_VOIT_UN_PARENT, QueVoitUnParent } from "./pubs/QueVoitUnParent";
import { DUREE_OU_QUE_VOUS_SOYEZ, OuQueVousSoyez } from "./pubs/OuQueVousSoyez";

const format = { width: FORMAT.largeur, height: FORMAT.hauteur, fps: FORMAT.ips };

export const RemotionRoot: React.FC = () => (
  <>
    <Composition id="Gabarit" component={Gabarit} durationInFrames={DUREE_GABARIT} {...format} />
    <Composition id="LaSelle" component={LaSelle} durationInFrames={DUREE_LA_SELLE} {...format} />
    <Composition id="OuQueVousSoyez" component={OuQueVousSoyez} durationInFrames={DUREE_OU_QUE_VOUS_SOYEZ} {...format} />
    <Composition id="CommentSInscrire" component={CommentSInscrire} durationInFrames={DUREE_COMMENT_S_INSCRIRE} {...format} />
    <Composition id="V01" component={V01} durationInFrames={M01.images} {...format} />
    <Composition id="V02" component={V02} durationInFrames={M02.images} {...format} />
    <Composition id="V03" component={V03} durationInFrames={M03.images} {...format} />
    <Composition id="V05" component={V05} durationInFrames={M05.images} {...format} />
    <Composition id="V06" component={V06} durationInFrames={M06.images} {...format} />
    <Composition id="V08" component={V08} durationInFrames={M08.images} {...format} />
    <Composition id="V09" component={V09} durationInFrames={M09.images} {...format} />
    <Composition id="V04" component={V04} durationInFrames={M04.images} {...format} />
    <Composition id="V07" component={V07} durationInFrames={M07.images} {...format} />
    <Composition id="V10" component={V10} durationInFrames={M10.images} {...format} />
    <Composition id="V06S" component={V06S} durationInFrames={M06S.images} {...format} />
    <Composition id="V11" component={V11} durationInFrames={M11.images} {...format} />
    {/* Les vidéos décrites dans un seul fichier (textes/<nom>.json) : identifiant « S-<nom> ». */}
    <Folder name="Serie">
      {Object.keys(AUTOS).map((n) => <Composition key={n} id={`S-${n}`} component={Auto} defaultProps={{ nom: n }} durationInFrames={moteurAuto(n).images} {...format} />)}
    </Folder>
    <Composition id="V06D" component={V06D} defaultProps={{ dossier: "v06d" }} durationInFrames={M06D.images} {...format} />
    <Composition id="QueVoitUnParent" component={QueVoitUnParent} durationInFrames={DUREE_QUE_VOIT_UN_PARENT} {...format} />
    <Composition id="LaTable" component={LaTable} durationInFrames={DUREE_LA_TABLE} {...format} />
    <Folder name="Apercus">
      <Composition id="ApercuPlan" component={ApercuPlan} durationInFrames={150} {...format} />
      <Composition id="ApercuEtalonnage" component={ApercuEtalonnage} durationInFrames={90} {...format} defaultProps={{ src: "plans/pere-porte.mp4" }} />
      <Composition id="ApercuSousTitres" component={ApercuSousTitres} durationInFrames={150} {...format} />
      <Composition id="ApercuTelephoneSalle" component={ApercuTelephoneSalle} durationInFrames={90} {...format} />
      <Composition id="ApercuTelephoneAccueil" component={ApercuTelephoneAccueil} durationInFrames={90} {...format} />
      <Composition id="ApercuSceneTelephone" component={SceneTelephone} durationInFrames={138} {...format} />
      <Composition id="ApercuUstadh" component={ApercuUstadh} durationInFrames={120} {...format} />
      <Composition id="ApercuSayyida" component={ApercuSayyida} durationInFrames={120} {...format} />
      <Composition id="ApercuDuo" component={ApercuDuo} durationInFrames={120} {...format} />
      <Composition id="ApercuInscription" component={ApercuInscription} durationInFrames={30} {...format} width={2480} height={884} />
      <Composition id="PlanchePresentateurs" component={PlanchePresentateurs} durationInFrames={30} {...format} width={2160} height={2700} />
      <Composition id="FilmPresentateurs" component={FilmPresentateurs} durationInFrames={360} {...format} />
      <Composition id="ApercuPraxis" component={ApercuPraxis} durationInFrames={180} {...format} />
      <Composition id="ApercuIcones" component={ApercuIcones} durationInFrames={1} {...format} />
      <Composition id="ApercuFin" component={Fin} durationInFrames={DUREE_FIN * FORMAT.ips} {...format} />
    </Folder>
  </>
);
