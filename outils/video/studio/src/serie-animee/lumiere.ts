/**
 * Mini-série animée : la lumière. Le décor et les gens sont dessinés sans éclairage ; une seule couche les éclaire ensemble, et dit l'heure et l'humeur.
 * `voileOmbre` se pose en « multiply », `voileClair` en « screen », dans le repère du décor.
 */
import { CUISINE, LAMPE } from "./decors";
import { n1 } from "./maths";

export type Heure = "soir" | "nuit" | "jour";
const cadre = `x="${CUISINE.x - 600}" y="${CUISINE.y - 600}" width="${CUISINE.l + 1200}" height="${CUISINE.h + 1200}"`;
/** `k` : la force de la lampe (1 allumée). `o` : le point éclairé (par défaut sous la lampe). */
export const voileOmbre = (heure: Heure, id: string, o = { x: LAMPE.x, y: LAMPE.y + 430 }, r = 1500): string => {
  const g: Record<Heure, [number, string][]> = {
    soir: [[0, "#FFF6E6"], [0.24, "#FFE6C4"], [0.46, "#EDBFB4"], [0.68, "#A97BC4"], [0.86, "#6B48AC"], [1, "#4A2E8C"]],
    nuit: [[0, "#A99BE8"], [0.3, "#8272D0"], [0.6, "#5546A8"], [1, "#2E2270"]],
    jour: [[0, "#FFFFFF"], [0.6, "#FBEFFA"], [1, "#D9C3EE"]],
  };
  return `<defs><radialGradient id="${id}o" gradientUnits="userSpaceOnUse" cx="${n1(o.x)}" cy="${n1(o.y)}" r="${r}">${g[heure].map(([q, c]) => `<stop offset="${q}" stop-color="${c}"/>`).join("")}</radialGradient></defs><rect ${cadre} fill="url(#${id}o)"/>`;
};
export const voileClair = (heure: Heure, id: string, k = 1): string => {
  if (heure !== "soir") return "";
  const { x, y } = LAMPE;
  return `<defs><radialGradient id="${id}c" gradientUnits="userSpaceOnUse" cx="${x}" cy="${y}" r="760"><stop offset="0" stop-color="#FFCB85" stop-opacity="${n1(0.62 * k * 100) / 100}"/><stop offset=".22" stop-color="#FFB45E" stop-opacity="${n1(0.3 * k * 100) / 100}"/><stop offset="1" stop-color="#FF9A4A" stop-opacity="0"/></radialGradient><linearGradient id="${id}f" gradientUnits="userSpaceOnUse" x1="0" x2="0" y1="${y}" y2="${y + 1000}"><stop offset="0" stop-color="#FFD79A" stop-opacity="${n1(0.34 * k * 100) / 100}"/><stop offset="1" stop-color="#FFD79A" stop-opacity="0"/></linearGradient></defs><circle cx="${x}" cy="${y}" r="760" fill="url(#${id}c)"/><path d="M${x - 180} ${y - 20}H${x + 180}L${x + 760} ${y + 1000}H${x - 760}Z" fill="url(#${id}f)"/>`;
};
