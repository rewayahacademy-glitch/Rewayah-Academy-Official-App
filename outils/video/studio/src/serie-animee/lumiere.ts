/**
 * Mini-série animée : la lumière. Le décor et les gens sont dessinés sans éclairage ; une seule couche les éclaire ensemble, et dit l'heure et l'humeur.
 * `voileOmbre` se pose en « multiply », `voileClair` en « screen », dans le repère du décor.
 */
import { CUISINE, LAMPE } from "./decors";
import { n1 } from "./maths";

/** `plat` : aucun éclairage, des aplats (l'essai « dans la marque »). */
export type Heure = "soir" | "nuit" | "jour" | "plat";
const cadre = `x="${CUISINE.x - 600}" y="${CUISINE.y - 600}" width="${CUISINE.l + 1200}" height="${CUISINE.h + 1200}"`;
/** `k` : la force de la lampe (1 allumée). `o` : le point éclairé (par défaut sous la lampe). */
export const voileOmbre = (heure: Heure, id: string, o = { x: LAMPE.x, y: LAMPE.y + 430 }, r = 1620): string => {
  const g: Record<Heure, [number, string][]> = {
    soir: [[0, "#FFF6E6"], [0.22, "#FFE7C8"], [0.42, "#F0C6B6"], [0.62, "#BC90CC"], [0.82, "#8260C0"], [1, "#5F43A6"]],
    nuit: [[0, "#A99BE8"], [0.3, "#8272D0"], [0.6, "#5546A8"], [1, "#2E2270"]],
    jour: [[0, "#FFFFFF"], [0.6, "#FBEFFA"], [1, "#D9C3EE"]],
    plat: [[0, "#FFFFFF"], [1, "#FFFFFF"]],
  };
  return `<defs><radialGradient id="${id}o" gradientUnits="userSpaceOnUse" cx="${n1(o.x)}" cy="${n1(o.y)}" r="${r}">${g[heure].map(([q, c]) => `<stop offset="${q}" stop-color="${c}"/>`).join("")}</radialGradient></defs><rect ${cadre} fill="url(#${id}o)"/>`;
};
export const voileClair = (heure: Heure, id: string, k = 1): string => {
  if (heure !== "soir") return "";
  const { x, y } = LAMPE;
  return `<defs><radialGradient id="${id}c" gradientUnits="userSpaceOnUse" cx="${x}" cy="${y}" r="760"><stop offset="0" stop-color="#FFCB85" stop-opacity="${n1(0.62 * k * 100) / 100}"/><stop offset=".22" stop-color="#FFB45E" stop-opacity="${n1(0.3 * k * 100) / 100}"/><stop offset="1" stop-color="#FF9A4A" stop-opacity="0"/></radialGradient><linearGradient id="${id}f" gradientUnits="userSpaceOnUse" x1="0" x2="0" y1="${y}" y2="${y + 1000}"><stop offset="0" stop-color="#FFD79A" stop-opacity="${n1(0.34 * k * 100) / 100}"/><stop offset="1" stop-color="#FFD79A" stop-opacity="0"/></linearGradient></defs><circle cx="${x}" cy="${y}" r="760" fill="url(#${id}c)"/><path d="M${x - 180} ${y - 20}H${x + 180}L${x + 760} ${y + 1000}H${x - 760}Z" fill="url(#${id}f)"/>`;
};

/**
 * La lumière sur quelqu'un : un liseré chaud du côté de la lampe, une ombre violette de l'autre. À poser sur le groupe d'un personnage (`filter="url(#id)"`).
 * `dx`, `dy` : d'où vient la lumière (−1 à 1 ; 0, −1 : d'en haut).
 */
export const filtreLumiere = (id: string, dx: number, dy: number, heure: Heure = "soir", force = 1): string => {
  const c = heure === "soir" ? ["#FFD08A", "#3B1C8F"] : heure === "nuit" ? ["#B9B4FF", "#140A3E"] : ["#FFFFFF", "#7A5BC0"], a = heure === "soir" ? 0.9 : 0.7;
  return `<filter id="${id}" x="-12%" y="-8%" width="124%" height="116%" color-interpolation-filters="sRGB"><feOffset in="SourceAlpha" dx="${n1(-dx * 9)}" dy="${n1(-dy * 9)}" result="a"/><feGaussianBlur in="a" stdDeviation="4.5" result="b"/><feComposite in="SourceAlpha" in2="b" operator="out" result="c"/><feFlood flood-color="${c[0]}" flood-opacity="${n1(a * force * 100) / 100}"/><feComposite in2="c" operator="in" result="lisere"/>`
    + `<feOffset in="SourceAlpha" dx="${n1(dx * 34)}" dy="${n1(dy * 34)}" result="d"/><feGaussianBlur in="d" stdDeviation="24" result="e"/><feComposite in="SourceAlpha" in2="e" operator="out" result="f"/><feFlood flood-color="${c[1]}" flood-opacity="${n1(0.42 * force * 100) / 100}"/><feComposite in2="f" operator="in" result="ombre"/>`
    + `<feMerge><feMergeNode in="SourceGraphic"/><feMergeNode in="ombre"/><feMergeNode in="lisere"/></feMerge></filter>`;
};
