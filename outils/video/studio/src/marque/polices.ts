/**
 * Charge les polices de la marque depuis `public/polices/` (copies de `assets/fonts/`).
 * Importer ce fichier une fois (Root.tsx) suffit : le rendu attend que tout soit chargé.
 * Aucune autre police n'est permise dans une vidéo.
 */
import { useEffect, useState } from "react";
import { cancelRender, continueRender, delayRender, staticFile } from "remotion";

const POLICES: [string, string, string][] = [
  ["DM Sans", "polices/DMSans-Variable.ttf", "100 1000"],
  ["Plus Jakarta Sans", "polices/PlusJakartaSans-Variable.ttf", "200 800"],
  ["Noto Sans Arabic", "polices/NotoSansArabic-Variable.ttf", "100 900"],
  ["Uthman Taha Naskh", "polices/UthmanTahaNaskh-Regular.otf", "400"],
  ["UthmanicHafs", "polices/UthmanicHafs-v-3.0.ttf", "400"],
  ["Phosphor", "polices/Phosphor-Regular.ttf", "400"],
  ["Phosphor Fill", "polices/Phosphor-Fill.ttf", "400"],
];

let pretes = false;
const ecoutes = new Set<() => void>();

/** Vrai quand les polices sont chargées : à lire avant de mesurer un texte. */
export const usePolicesPretes = () => {
  const [ok, setOk] = useState(pretes);
  useEffect(() => {
    if (pretes) return setOk(true);
    const f = () => setOk(true);
    ecoutes.add(f);
    return () => void ecoutes.delete(f);
  }, []);
  return ok;
};

if (typeof document !== "undefined") {
  const attente = delayRender("Polices de la marque");
  Promise.all(
    POLICES.map(async ([famille, fichier, graisse]) => {
      const police = new FontFace(famille, `url(${staticFile(fichier)})`, { weight: graisse });
      document.fonts.add(await police.load());
    }),
  )
    .then(() => {
      pretes = true;
      ecoutes.forEach((f) => f());
      continueRender(attente);
    })
    .catch((e) => cancelRender(e));
}
