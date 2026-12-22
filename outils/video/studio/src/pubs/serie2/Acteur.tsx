/** Le présentateur vu par le moteur. Passage unique vers le dessin : changer le dessin, c'est changer ce fichier. */
import React from "react";
import { Ustadh } from "../../composants/Ustadh";
import type { Main } from "../../composants/Ustadh";
import type { Etat } from "./types";

export const Acteur: React.FC<Etat> = (e) => (
  <Ustadh x={e.x} y={e.y} taille={e.taille} temps={e.t} parle={Math.min(1, e.bouche.ouvre * 1.4)} sens={e.lacet < 0 ? -1 : 1} regard={e.regard.x}
    face={1 - Math.min(1, Math.abs(e.lacet) * 2)} expression={e.visage} tenue={e.qui === "k" ? "lilas" : "blanc"} femme={e.qui === "k"} penche={e.penche}
    main={e.geste && ["presente", "salut", "menton", "haussement"].includes(e.geste.nom) ? (e.geste.nom as Main) : undefined} geste={e.geste?.k ?? 0}
    cible={e.geste?.cible} doigt={e.geste?.cible ? e.geste.k : 0} />
);
