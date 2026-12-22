/** Le présentateur vu par le moteur. Passage unique vers le dessin : changer le dessin, c'est changer ce fichier. */
import React from "react";
import { Presentateur } from "../../composants/Presentateur";
import type { Etat } from "./types";

export const Acteur: React.FC<Etat> = (e) => <Presentateur {...e} />;
