/**
 * Le studio de la mini-série : son entrée à elle (`npx remotion studio src/serie-animee/index.tsx`), pour ne rien changer au studio des vidéos courtes.
 * Les épisodes vivent dans `prive/` (jamais sur GitHub) : chaque fichier `prive/ep*.tsx` exporte `EPISODES`, une liste de compositions.
 */
import React from "react";
import { Composition, registerRoot } from "remotion";
import "../marque/polices";
import { PORTRAITS } from "./portraits";

export type Episode = { id: string; duree: number; Vue: React.FC };
type Contexte = { keys: () => string[]; (k: string): { EPISODES?: Episode[] } };
declare const require: { context: (d: string, sous: boolean, r: RegExp) => Contexte };
const c = require.context("./prive", false, /ep.*\.tsx$/);
const TOUS = [...PORTRAITS, ...c.keys().flatMap((k) => c(k).EPISODES ?? [])];
const Racine: React.FC = () => <>{TOUS.map((e) => <Composition key={e.id} id={e.id} component={e.Vue} durationInFrames={Math.round(e.duree * 30)} width={1080} height={1920} fps={30} />)}</>;
registerRoot(Racine);
