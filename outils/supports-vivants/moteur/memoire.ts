/** Ce que l'appareil retient d'une fois à l'autre : l'endroit où l'on s'est arrêté, la taille choisie, les paroles sues. Sans mémoire (page privée), tout marche quand même. */
const CLE = "supports-vivants-memoire", tout = (): Record<string, any> => { try { return JSON.parse(localStorage.getItem(CLE) ?? "{}") ?? {}; } catch { return {}; } };
export const retenu = <T,>(k: string, sinon: T): T => { const v = tout()[k]; return v === undefined ? sinon : v; };
export const retenir = (k: string, v: unknown) => { try { localStorage.setItem(CLE, JSON.stringify({ ...tout(), [k]: v })); } catch { /* sans effet */ } };
