/**
 * Téléphone : un cadre de téléphone moderne et sobre qui montre un écran de l'application recréé
 * en React (voir `ecrans/`). L'écran est dessiné à 390 × 844 points, comme les captures du dépôt,
 * puis mis à l'échelle : il reste net à toute taille.
 *
 * La mention « Écran de démonstration » est toujours écrite dans la barre d'état du téléphone
 * (règle de marque : un écran recréé n'est jamais présenté comme une capture de production).
 *
 * Le téléphone flotte : il a donc une ombre (permise pour ce qui flotte). Pas de main dessinée,
 * pas de reflet, pas de verre.
 *
 * Props :
 * - `children` : l'écran (un composant de `ecrans/`, dessiné dans 390 × 844) ;
 * - `largeur` : largeur du téléphone en pixels (640 par défaut) ;
 * - `x`, `y` : centre du téléphone dans la composition (par défaut : centré, à 46 % de la hauteur) ;
 * - `inclinaison` : [autour de l'axe horizontal, autour de l'axe vertical, dans le plan], en degrés ;
 * - `entree` : seconde où il arrive (ressort doux venu du bas) ; `false` pour un téléphone déjà posé ;
 * - `derive` : léger mouvement continu, pour qu'il ne soit jamais figé (vrai par défaut).
 */
import React from "react";
import { AbsoluteFill, spring, useCurrentFrame, useVideoConfig } from "remotion";
import { C, P, rgba } from "../marque/jetons";

export const ECRAN = { largeur: 390, hauteur: 844 } as const;
const BORD = 11;

export type TelephoneProps = {
  children: React.ReactNode;
  largeur?: number;
  x?: number;
  y?: number;
  inclinaison?: [number, number, number];
  entree?: number | false;
  derive?: boolean;
  /** La mention écrite dans la barre d'état (« Écran de démonstration » pour un écran recopié). */
  mention?: string;
};

export const Telephone: React.FC<TelephoneProps> = ({ children, largeur = 640, x, y, inclinaison = [0, 0, 0], entree = 0, derive = true, mention = "Écran de démonstration" }) => {
  const image = useCurrentFrame();
  const { fps, width, height } = useVideoConfig();
  const k = largeur / (ECRAN.largeur + BORD * 2);
  const haut = (ECRAN.hauteur + BORD * 2) * k;
  const arrive = entree === false ? 1 : spring({ frame: image - entree * fps, fps, config: { damping: 200, stiffness: 90, mass: 1 } });
  const t = image / fps;
  const flotte = derive ? [Math.sin(t * 0.9) * 0.5, Math.sin(t * 0.7 + 1) * 0.8] : [0, 0];
  return (
    <AbsoluteFill style={{ perspective: 2600 }}>
      <div
        style={{
          position: "absolute",
          left: (x ?? width / 2) - largeur / 2,
          top: (y ?? height * 0.46) - haut / 2,
          width: largeur,
          height: haut,
          opacity: Math.min(1, arrive * 1.6),
          transform: `translateY(${(1 - arrive) * 220}px) rotateX(${inclinaison[0] + flotte[0] + (1 - arrive) * 8}deg) rotateY(${inclinaison[1] + flotte[1]}deg) rotateZ(${inclinaison[2]}deg)`,
        }}
      >
        {/* Le corps du téléphone, et son ombre portée (il flotte). */}
        <div style={{ position: "absolute", inset: 0, borderRadius: 62 * k, backgroundColor: "#0B0A12", boxShadow: `inset 0 0 0 ${1.5 * k}px #3B3748, inset 0 0 0 ${3.5 * k}px #1B1924, 0 ${36 * k}px ${80 * k}px ${rgba("#000000", 0.42)}` }} />
        {/* L'écran, dessiné à 390 × 844 puis mis à l'échelle. */}
        <div style={{ position: "absolute", left: BORD * k, top: BORD * k, width: ECRAN.largeur * k, height: ECRAN.hauteur * k, borderRadius: 52 * k, overflow: "hidden", backgroundColor: C.toile }}>
          <div style={{ width: ECRAN.largeur, height: ECRAN.hauteur, transform: `scale(${k})`, transformOrigin: "0 0", position: "relative" }}>
            {children}
            {/* La barre d'état : l'heure, l'encoche, la mention. */}
            <div style={{ position: "absolute", left: 0, right: 0, top: 0, height: 50, pointerEvents: "none" }}>
              <div style={{ position: "absolute", left: 34, top: 17, fontFamily: P.texte, fontWeight: 600, fontSize: 15, color: C.encre }}>18:02</div>
              <div style={{ position: "absolute", left: 195 - 54, top: 12, width: 108, height: 30, borderRadius: 999, backgroundColor: "#0B0A12" }} />
              <div style={{ position: "absolute", right: 18, top: 20, fontFamily: P.texte, fontWeight: 500, fontSize: 9.5, color: C.doux }}>{mention}</div>
            </div>
          </div>
        </div>
      </div>
    </AbsoluteFill>
  );
};
