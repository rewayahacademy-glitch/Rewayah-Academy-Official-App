/**
 * Sous-titres incrustés, lisibles sur un téléphone sans le son.
 *
 * Plus Jakarta Sans, blanc, sur un fond d'encre discret. Les mots arrivent un à un, au rythme de
 * la phrase. Le bloc reste toujours hors des zones couvertes par l'interface des plateformes :
 * jamais dans les 14 % du haut ni dans les 35 % du bas (le centre du bloc est tenu entre 20 % et
 * 60 % de la hauteur ; 57 % par défaut).
 *
 * Le texte affiché vient du script écrit, jamais d'une transcription automatique (voir
 * `outils/video/README.md`). Deux lignes au plus par réplique : couper les phrases longues.
 *
 * Props :
 * - `repliques` : tableau `{ debut, fin, texte }`, en secondes depuis le début de la séquence ;
 * - `hauteur` : centre du bloc, en part de la hauteur (0,57 par défaut) ;
 * - `taille` : corps du texte en pixels (52 par défaut) ;
 * - `revelation` : "mots" (par défaut) ou "phrase" (toute la réplique d'un coup) ;
 * - `largeurMax` : largeur du texte en pixels (820 par défaut) ; le fond épouse la ligne la plus longue ;
 * - `decalage` : secondes ajoutées à tous les temps (pour caler sur la voix).
 */
import React from "react";
import { AbsoluteFill, useCurrentFrame, useVideoConfig } from "remotion";
import { borne, C, P, rgba, sortieDouce, ZONE } from "../marque/jetons";
import { usePolicesPretes } from "../marque/polices";

/** `qui` : le nom de celui qui parle, en petit au-dessus de la phrase (dialogue). */
export type Replique = { debut: number; fin: number; texte: string; qui?: { nom: string; couleur: string } };

export type SousTitresProps = {
  repliques: Replique[];
  hauteur?: number;
  taille?: number;
  revelation?: "mots" | "phrase";
  decalage?: number;
  largeurMax?: number;
};

let toile: CanvasRenderingContext2D | null = null;
const mesure = (texte: string, taille: number) => {
  if (typeof document === "undefined") return texte.length * taille * 0.55;
  toile ??= document.createElement("canvas").getContext("2d");
  if (!toile) return texte.length * taille * 0.55;
  toile.font = `600 ${taille}px ${P.texte}`;
  return toile.measureText(texte).width * 0.99;
};

/** Coupe en lignes équilibrées : le moins de lignes possible, de longueurs voisines. */
const couper = (mots: string[], taille: number, max: number): string[][] => {
  const large = (l: string[]) => mesure(l.join(" "), taille);
  if (large(mots) <= max || mots.length < 2) return [mots];
  let mieux = 1, ecart = Infinity;
  for (let i = 1; i < mots.length; i++) {
    const a = large(mots.slice(0, i)), b = large(mots.slice(i));
    // Une coupe après une virgule ou un point se lit mieux : elle passe devant.
    const cout = Math.abs(a - b) - (/[,;:.!?…]$/.test(mots[i - 1]) ? max * 0.35 : 0);
    if (a <= max && b <= max && cout < ecart) {
      ecart = cout;
      mieux = i;
    }
  }
  if (ecart < Infinity) return [mots.slice(0, mieux), mots.slice(mieux)];
  // Trop long pour deux lignes : remplissage simple (à éviter, couper la réplique).
  const lignes: string[][] = [[]];
  for (const m of mots) {
    const l = lignes[lignes.length - 1];
    if (l.length && large([...l, m]) > max) lignes.push([m]);
    else l.push(m);
  }
  return lignes;
};

export const SousTitres: React.FC<SousTitresProps> = ({ repliques, hauteur = 0.57, taille = 52, revelation = "mots", decalage = 0, largeurMax = 820 }) => {
  usePolicesPretes();
  const image = useCurrentFrame();
  const { fps, height } = useVideoConfig();
  const t = image / fps - decalage;
  const r = repliques.find((x) => t >= x.debut && t < x.fin);
  if (!r) return null;
  const centre = borne(hauteur, ZONE.haut + 0.06, 1 - ZONE.bas - 0.05) * height;
  const duree = r.fin - r.debut;
  // Les mots arrivent sur les 70 % du début de la réplique, au prorata des lettres déjà dites.
  const mots = r.texte.split(/\s+/).filter(Boolean);
  const total = mots.join("").length || 1;
  let avant = 0;
  const apparition = borne((t - r.debut) / 0.16);
  const sortie = borne((r.fin - t) / 0.12);
  return (
    <AbsoluteFill style={{ pointerEvents: "none" }}>
      <div style={{ position: "absolute", left: 90, right: 90, top: centre, transform: "translateY(-50%)", display: "flex", justifyContent: "center" }}>
        <div
          style={{
            backgroundColor: rgba(C.encre, 0.6 * apparition * sortie),
            borderRadius: 22,
            padding: "16px 30px 20px",
            textAlign: "center",
            fontFamily: P.texte,
            fontWeight: 600,
            fontSize: taille,
            lineHeight: 1.26,
            letterSpacing: "-0.01em",
            color: C.blanc,
            whiteSpace: "nowrap",
            opacity: sortie,
          }}
        >
          {r.qui && (
            <div style={{ fontSize: Math.round(taille * 0.5), letterSpacing: "0.12em", textTransform: "uppercase", color: r.qui.couleur, marginBottom: 6, display: "flex", alignItems: "center", justifyContent: "center", gap: 10 }}>
              <span style={{ width: 10, height: 10, borderRadius: 5, backgroundColor: r.qui.couleur }} />
              {r.qui.nom}
            </div>
          )}
          {couper(mots, taille, largeurMax).map((ligne, j) => (
            <div key={j}>
              {ligne.map((mot, i) => {
                const quand = r.debut + (revelation === "mots" ? (avant / total) * duree * 0.7 : 0);
                avant += mot.length;
                const k = sortieDouce((t - quand) / 0.2);
                return (
                  <React.Fragment key={i}>
                    <span style={{ display: "inline-block", opacity: k, transform: `translateY(${(1 - k) * 10}px)` }}>{mot}</span>
                    {i < ligne.length - 1 ? " " : ""}
                  </React.Fragment>
                );
              })}
            </div>
          ))}
        </div>
      </div>
    </AbsoluteFill>
  );
};
