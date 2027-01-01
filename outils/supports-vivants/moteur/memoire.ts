/** Ce que l'appareil retient d'une fois à l'autre : l'endroit où l'on s'est arrêté, la taille choisie, les paroles sues. Sans mémoire (page privée), tout marche quand même. */
const CLE = "supports-vivants-memoire", tout = (): Record<string, any> => { try { return JSON.parse(localStorage.getItem(CLE) ?? "{}") ?? {}; } catch { return {}; } };
/** Ce qui ne se retient pas ici. Dans l'application, un appareil sert à toute une famille : « Acquis », gardé pour l'un, serait faux pour l'autre. */
export const oublier = new Set<string>();
export const retenu = <T,>(k: string, sinon: T): T => { const v = oublier.has(k) ? undefined : tout()[k]; return v === undefined ? sinon : v; };
export const retenir = (k: string, v: unknown) => { if (oublier.has(k)) return; try { localStorage.setItem(CLE, JSON.stringify({ ...tout(), [k]: v })); } catch { /* sans effet */ } };
