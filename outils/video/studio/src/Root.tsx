import { Composition } from "remotion";
import { Essai } from "./Composition";
export const RemotionRoot: React.FC = () => (
  <Composition id="Essai" component={Essai} durationInFrames={150} fps={30} width={1080} height={1920} />
);
