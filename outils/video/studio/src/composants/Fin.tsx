/**
 * Fin : le carton de fin, identique pour toutes les publicités (4 secondes, 3,5 au moins).
 *
 * Dans le noir, la porte (le Bab de la marque : une arche simple) s'ouvre ; sa lumière lavande et
 * blanche se répand ; Praxis paraît sur le seuil et salue ; puis viennent le logo blanc, la
 * signature arabe, l'appel à l'action et, en petit, la mention des images et de la voix créées
 * avec l'IA. Aucune musique. Tout ce qui se lit tient entre 14 % et 65 % de la hauteur.
 *
 * La lumière de la porte est la seule source, comme dans la scène de Praxis (compétence
 * `praxis-rewayah`, §6) : halos continus, jamais d'anneaux, couleurs lavande, blanc, violet.
 * Le logo n'est ni animé ni déformé : il apparaît en fondu, sur le fond sombre uni.
 *
 * Props (toutes facultatives, à ne changer que sur décision) :
 * - `appel` : « Découvrez les classes » ;
 * - `signature` : « بوّابتك نحو القرآن » ;
 * - `mention` : « Images et voix créées avec l'IA » ; `false` pour une publicité sans IA.
 */
import React from "react";
import { AbsoluteFill, Img, staticFile, useCurrentFrame, useVideoConfig } from "remotion";
import { C, entre, halo, lisse, melange, P, rgba, sortieDouce } from "../marque/jetons";
import { Grain } from "./Grain";
import { Praxis } from "./Praxis";

export type FinProps = { appel?: string; signature?: string; mention?: string | false };

/** Durée conseillée du carton, en secondes. */
export const DUREE_FIN = 4;

const PORTE = { cx: 540, sol: 800, l: 300, h: 470 };

export const Fin: React.FC<FinProps> = ({ appel = "Découvrez les classes", signature = "بوّابتك نحو القرآن", mention = "Images et voix créées avec l'IA" }) => {
  const image = useCurrentFrame();
  const { fps } = useVideoConfig();
  const t = image / fps;

  // ───── Le déroulé ─────
  const ouvre = sortieDouce(entre(t, 0.15, 1.25)); // la porte tourne sur ses gonds
  const lumiere = 0.1 * lisse(entre(t, 0, 0.3)) + 0.9 * lisse(entre(t, 0.2, 1.15));
  const praxis = lisse(entre(t, 0.95, 1.45));
  const pose = lisse(entre(t, 1.35, 2.05)); // la scène remonte et laisse la place au texte
  const paru = (debut: number) => sortieDouce(entre(t, debut, debut + 0.5));
  const echelle = 1.3 - 0.3 * pose, descend = 190 * (1 - pose);

  const gauche = PORTE.cx - PORTE.l / 2, haut = PORTE.sol - PORTE.h, r = PORTE.l / 2;
  const cadre = melange("#2E2942", "#F5F2FA", 0.15 + 0.85 * lumiere);

  return (
    <AbsoluteFill style={{ backgroundColor: C.nuit }}>
      <AbsoluteFill style={{ transform: `translateY(${descend}px) scale(${echelle})`, transformOrigin: `${PORTE.cx}px ${PORTE.sol}px` }}>
        {/* Le halo de la porte : un seul dégradé continu. */}
        <div style={{ position: "absolute", left: PORTE.cx - 620, top: PORTE.sol - 250 - 620, width: 1240, height: 1240, background: halo(C.violet, 0.5 * lumiere, 0.36), opacity: 1 }} />
        <div style={{ position: "absolute", left: PORTE.cx - 360, top: PORTE.sol - 250 - 400, width: 720, height: 800, background: halo(C.lavande, 0.3 * lumiere, 0.4) }} />
        {/* La lumière sur le sol : elle s'étale devant la porte et meurt vite. */}
        <div style={{ position: "absolute", left: PORTE.cx - 430, top: PORTE.sol - 62, width: 860, height: 124, background: halo(C.lilas, 0.5 * lumiere, 0.4) }} />
        <div
          style={{
            position: "absolute",
            left: PORTE.cx - 300,
            top: PORTE.sol,
            width: 600,
            height: 88,
            clipPath: "polygon(25% 0, 75% 0, 100% 100%, 0 100%)",
            background: `linear-gradient(180deg, ${rgba(C.lilasPale, 0.6 * lumiere)} 0%, ${rgba(C.lilas, 0.22 * lumiere)} 45%, ${rgba(C.lilas, 0)} 100%)`,
            filter: "blur(10px)",
          }}
        />
        {/* L'ouverture de l'arche : la lumière, puis le battant qui s'efface. */}
        <div style={{ position: "absolute", left: gauche, top: haut, width: PORTE.l, height: PORTE.h, borderRadius: `${r}px ${r}px 0 0`, overflow: "hidden", backgroundColor: "#0E0C18", perspective: 1100, perspectiveOrigin: "50% 60%" }}>
          <div style={{ position: "absolute", inset: 0, opacity: lumiere, background: `radial-gradient(95% 70% at 50% 34%, #FFFFFF 0%, #F7F2FF 20%, ${C.lilasPale} 40%, ${C.lilas} 62%, ${C.lavande} 100%)` }} />
          <div
            style={{
              position: "absolute",
              inset: 0,
              borderRadius: `${r}px ${r}px 0 0`,
              backgroundColor: "#1B172B",
              boxShadow: `inset -3px 0 0 ${rgba(C.lilasPale, 0.5 * lumiere)}, inset 0 0 0 10px #1B172B, inset 0 0 0 12px #2A2540`,
              transformOrigin: "0 50%",
              transform: `rotateY(${ouvre * 84}deg)`,
              opacity: 1 - lisse(entre(ouvre, 0.9, 1)),
            }}
          />
        </div>
        {/* L'arche : un trait simple, qui prend la lumière. */}
        <div style={{ position: "absolute", left: gauche - 7, top: haut - 7, width: PORTE.l + 14, height: PORTE.h + 7, borderRadius: `${r + 7}px ${r + 7}px 0 0`, border: `7px solid ${cadre}`, borderBottom: "none", boxSizing: "border-box" }} />
        {/* L'ombre de Praxis, portée vers nous. */}
        <div style={{ position: "absolute", left: PORTE.cx - 130, top: PORTE.sol + 8, width: 260, height: 54, background: halo(C.encre, 0.55 * praxis, 0.42), transform: "translateY(18px)" }} />
        <div style={{ transform: `scale(${0.9 + 0.1 * praxis})`, transformOrigin: `${PORTE.cx}px ${PORTE.sol + 30}px`, position: "absolute", inset: 0 }}>
          <Praxis
            x={PORTE.cx}
            y={PORTE.sol + 34}
            largeur={256}
            temps={Math.max(0, t - 0.95)}
            salutA={0.6}
            opacite={Math.min(1, praxis * 1.5)}
            lumiere={{ couleur: melange(C.lilas, C.blanc, 0.62), dir: [0, -1], contre: 0.75, surex: 1 - lisse(entre(t, 1.0, 1.6)) }}
          />
        </div>
      </AbsoluteFill>

      {/* Le logo blanc, sur le fond sombre uni : il paraît, il ne bouge pas. */}
      <Img src={staticFile("logo/logo-vertical.svg")} style={{ position: "absolute", left: 540 - 92, top: 896, width: 184, height: 132, opacity: lisse(entre(t, 1.95, 2.45)) }} />
      <div style={{ position: "absolute", left: 0, right: 0, top: 1046, textAlign: "center", direction: "rtl", fontFamily: P.arabe, fontWeight: 500, fontSize: 42, lineHeight: "56px", color: C.texteSombre, opacity: paru(2.15), transform: `translateY(${(1 - paru(2.15)) * 12}px)` }}>
        {signature}
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 1122, display: "flex", justifyContent: "center", opacity: paru(2.35), transform: `translateY(${(1 - paru(2.35)) * 12}px)` }}>
        <div style={{ height: 78, padding: "0 44px", borderRadius: 20, backgroundColor: C.lavande, color: C.nuitViolette, display: "flex", alignItems: "center", fontFamily: P.titre, fontWeight: 600, fontSize: 36, letterSpacing: "-0.01em" }}>{appel}</div>
      </div>
      {mention && (
        <div style={{ position: "absolute", left: 0, right: 0, top: 1216, textAlign: "center", fontFamily: P.texte, fontWeight: 400, fontSize: 22, color: C.douxSombre, opacity: 0.85 * paru(2.6) }}>{mention}</div>
      )}
      <Grain force={0.06} />
    </AbsoluteFill>
  );
};
