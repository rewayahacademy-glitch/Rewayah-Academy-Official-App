/** La planche de la prière : le corps change de position sous le doigt de l'enseignant ; un second toucher montre la parole à dire. */
import { C, chaque, svg } from "../../moteur/base";
import { NomParole, PAROLES } from "../../moteur/paroles";
import { Jeu, Montre } from "../../moteur/planche";
import { arabe, Corps } from "../../moteur/scene";
import { arche } from "../../moteur/support";
import { dessinCorps, NomPosition, points, POSITIONS } from "./corps";
import { Fidele } from "./lecon";

export const AIDES = ["Touchez : il lève les mains, puis les pose sur la poitrine.", "Touchez : il s'incline, le dos plat. Encore : la parole.", "Touchez : il se redresse. Encore : la parole.", "Touchez : il se prosterne. Encore : les sept appuis, puis la parole.", "Touchez : il s'assoit. Encore : la parole.", "Touchez : à droite, puis à gauche.", "Touchez : les positions viennent dans l'ordre."];
export const planche: Montre = (m, e, i): Jeu => {
  const F = new Fidele(m); e.apres(() => F.fermer()); let t: Corps | null = null;
  /** Le sens, sur deux lignes au plus, coupé au milieu. */
  const enLignes = (x: string) => { if (x.length <= 36) return [x]; const M = x.split(" "); let a = "", k = 0; while (a.length < x.length / 2 - 2) a += (a ? " " : "") + M[k++]; return [a, M.slice(k).join(" ")]; };
  const dire = (n: NomParole) => () => { F.c.vers({ k: 0.56, y: 250 }, 9, 0.95); t?.oter(); const P = PAROLES[n]; t = new Corps(m, `<rect x="-478" y="-128" width="956" height="352" rx="44" fill="#fff" stroke="${C.filet}" stroke-width="5"/>` + arabe(P.ar, P.ar.length > 26 ? 108 : 128, 0, 0, C.encre) + enLignes(P.fr).map((l, j) => `<text class="latin" x="0" y="${108 + j * 54}" font-size="42" text-anchor="middle" fill="${C.doux}">${l}</text>`).join(""), { x: 500, y: 790, o: 0 }, m.devant); t.vers({ y: 730, o: 1 }); };
  /** Un toucher qui arrive avant la fin du mouvement : le corps finit d'abord d'arriver, un peu plus vite. */
  const arrive = (f: () => void) => { F.s.w = Math.max(F.s.w, 7); const g = chaque(() => { if (F.s.x > 0.985) { g(); f(); } }); e.apres(g); };
  const bouge = (L: NomPosition[], w = 3.2) => () => { t?.oter(); t = null; F.c.vers({ k: 1, y: 500 }); F.va(L); F.s.w = w; F.s.c = 1; }; let k = 0; const suite = (L: (() => void)[]): Jeu => ({ cle: () => "suite", joue: () => { L[k++ % L.length](); } });
  if (i === 0) { F.va(["debout"]); return suite([bouge(["debout", "mains"]), dire("takbir"), bouge(["mains", "poitrine"]), bouge(["poitrine", "debout"])]); }
  if (i === 1) { F.va(["poitrine"]); return suite([bouge(["poitrine", "mains", "incline"], 2.4), dire("ruku"), bouge(["incline", "mains", "poitrine"], 2.4)]); }
  if (i === 2) { F.va(["incline"]); return suite([bouge(["incline", "mains", "poitrine"], 2.4), dire("leve"), dire("louange"), bouge(["poitrine", "mains", "incline"], 2.4)]); }
  if (i === 3) { F.va(["poitrine"]); let R: SVGElement[] = []; return suite([bouge(["poitrine", "accroupi", "genoux", "prosterne"], 2), () => arrive(() => { R = [[846, 836], [742, 850], [590, 834], [446, 846]].map(([x, y], j) => svg("circle", { cx: x, cy: y, r: 26, fill: C.violet, stroke: "#fff", "stroke-width": 7, class: "naissant", style: `animation-delay:${j * 160}ms` }, m.devant)); }), () => { R.forEach((x) => x.remove()); dire("sujud")(); }, bouge(["prosterne", "genoux", "poitrine"], 2.4)]); }
  if (i === 4) { F.va(["prosterne"]); return suite([bouge(["prosterne", "assis"]), dire("pardon"), bouge(["assis", "prosterne"]), dire("sujud")]); }
  if (i === 5) { F.va(["assis"]); return suite([() => { t?.oter(); F.c.vers({ k: 1, y: 500 }); F.face.c = 1; }, dire("salut"), () => { t?.oter(); t = null; F.c.vers({ k: 1, y: 500 }); F.face.c = -1; }, () => { F.face.c = 0; }]); }
  F.c.o.pose(0); const L: [NomPosition, number, string][] = [["mains", 0, "Debout"], ["incline", 0, "On s'incline"], ["prosterne", 0, "On se prosterne"], ["assis", 0, "On s'assoit"], ["assis", 1, "Le salut"]], X = [780, 500, 220, 640, 360]; let n = 0; void points;
  const K = L.map(([p, f, nom], j) => new Corps(m, `<path d="${arche(268, 380)}" fill="#fff" stroke="${C.filet}" stroke-width="5"/><g transform="translate(-122 -120) scale(.244)">${dessinCorps(POSITIONS[p], f)}</g><text class="latin" text-anchor="middle" y="158" font-size="32" fill="${C.encre}">${nom}</text>`, { x: X[j], y: j < 3 ? 280 : 720, k: 0.6, o: 0 }));
  return { cle: () => "suite", joue: () => { if (n < 5) { const c = K[n++]; c.vers({ k: 1, o: 1 }); c.bondit(1); } else { n = 0; K.forEach((c) => c.pose({ k: 0.6, o: 0 })); } } };
};
