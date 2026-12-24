/** Une vignette par vidéo : une seule idée, un seul visage, trois à cinq mots que la vidéo dit vraiment, jamais la chute. */
import React from "react";
import { Arche, Cadre, Decoupe, H, K, L, Ligne, Logo, Tete, visage } from "./base";

type Images = { blanc: string; violet: string };
type V = { fond: string; dessin: React.FC<Images> };

/** « Vous allez lire votre premier mot d'arabe. » On montre le mot, sans le dire : on a envie de savoir. */
const V36: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={880} large={1000} couleur={K.vif} />
    <Decoupe><Tete qui="b" yeux={[400, 1246]} large={548} lacet={0.16} roulis={-5} v={visage("enthousiaste", { sourcils: 1.05, yeux: 1.34, rieurs: 0.3, ouvre: 0.75, large: 1.2, courbe: 1 })} /></Decoupe>
    <div style={{ position: "absolute", left: 622, top: 862, width: 424, height: 390, borderRadius: 60, background: K.blanc, transform: "rotate(6deg)", boxShadow: `-12px 18px 0 ${K.encre}` }}>
      <div dir="rtl" style={{ position: "absolute", left: 0, right: 0, top: 8, textAlign: "center", font: "248px/320px 'Uthman Taha Naskh'", color: K.encre }}>بَاب</div>
    </div>
    <Logo image={i.blanc} />
    <Ligne y={392} taille={196} encre={K.blanc}>Vous allez</Ligne>
    <Cadre y={584} taille={250} fond={K.lilas} encre={K.encre}>lire ça.</Cadre>
  </>
);

/** « Il répond toujours pareil : Ouais. » Le regard qu'on lance à la caméra quand on a compris. L'enfant est hors du cadre. */
const V69: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={880} large={1000} couleur={K.vif} />
    <Decoupe><Tete qui="b" yeux={[510, 1250]} large={585} lacet={0} roulis={4} v={visage("interroge", { sourcils: 0.28, arriere: -0.95, yeux: 0.72, ouvre: 0, large: 0.86, courbe: -0.24 })} /></Decoupe>
    <Logo image={i.blanc} />
    <Ligne y={404} taille={168} encre={K.blanc}>C’était bien ?</Ligne>
    <Cadre y={580} taille={250} fond={K.lilas} encre={K.encre} queue>Ouais.</Cadre>
  </>
);

/** « La maman qui attend que tout le monde dorme, pour essayer de lire. » La nuit, un livre ouvert, son visage éclairé par les pages. */
const Maman: React.FC = () => <Tete qui="k" yeux={[540, 1130]} large={570} lacet={0.1} tangage={-0.25} roulis={-5} regard={{ x: -1.25, y: 0.1 }} v={visage("complice", { clin: 0, sourcils: 0.95, arriere: 0.1, inquiet: 0.35, yeux: 1.28, rieurs: 0.1, ouvre: 0, courbe: 0.8, large: 0.95 })} />;
const V75: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={760} large={960} couleur="#35195A" />
    <Decoupe couleur={K.vif} trait={7}><div style={{ position: "absolute", inset: 0, filter: "brightness(.4) saturate(1.15)" }}><Maman /></div></Decoupe>
    <div style={{ position: "absolute", inset: 0, maskImage: "radial-gradient(ellipse 640px 860px at 540px 1640px, #000 58%, transparent 92%)" }}><Maman /></div>
    <Livre />
    <Logo image={i.blanc} />
    <Ligne y={404} taille={158} encre={K.blanc}>Tout le monde</Ligne>
    <Cadre y={572} taille={250} fond={K.lilas} encre={K.encre}>dort.</Cadre>
    <svg width={200} height={200} viewBox="-100 -100 200 200" style={{ position: "absolute", left: 760, top: 592 }}><path d="M34 -88 A 94 94 0 1 0 88 34 A 74 74 0 0 1 34 -88 Z" fill={K.blanc} /></svg>
  </>
);
/** Un livre ouvert, tenu à deux mains. Des traits à la place des mots : aucune page ne se lit. */
const Livre: React.FC = () => {
  const traits = [0, 1, 2, 3, 4, 5, 6].map((n) => ({ y: 1612 + n * 48, l: [300, 270, 310, 240, 300, 280, 200][n] }));
  return (
    <svg width={L} height={H} viewBox={`0 88 ${L} ${H}`} style={{ position: "absolute", inset: 0 }}>
      <path d="M24 1562 C 250 1524, 430 1548, 540 1616 C 650 1548, 830 1524, 1056 1562 L 1056 2010 L 24 2010 Z" fill={K.vif} />
      <path d="M540 1600 C 430 1530, 250 1508, 58 1544 L 58 2010 L 540 2010 Z" fill={K.blanc} />
      <path d="M540 1600 C 650 1530, 830 1508, 1022 1544 L 1022 2010 L 540 2010 Z" fill="#EEE6FA" />
      <g stroke={K.lavande} strokeWidth={15} strokeLinecap="round" fill="none">
        {traits.map((q, n) => <path key={n} d={`M${490 - 6 * n} ${q.y + 30} q ${-q.l / 2} -58 ${-q.l} -46`} />)}
        {traits.map((q, n) => <path key={`d${n}`} d={`M${950} ${q.y - 22} q ${-q.l / 2} -8 ${-q.l} 54`} />)}
      </g>
      {[0, 1].map((c) => (
        <g key={c} transform={c ? `translate(${L} 0) scale(-1 1)` : undefined}>
          <path d="M-20 1640 C 40 1628, 96 1650, 132 1690 C 152 1712, 138 1740, 108 1736 C 70 1732, 30 1734, -20 1760 Z" fill={c ? "#A06C4E" : "#8A5A3F"} />
          <path d="M96 1690 C 116 1694, 130 1706, 130 1720" stroke="#B58467" strokeWidth={9} strokeLinecap="round" fill="none" />
        </g>
      ))}
    </svg>
  );
};

export const VIGNETTES: Record<string, V> = {
  v36: { fond: K.violet, dessin: V36 },
  v69: { fond: K.violet, dessin: V69 },
  v75: { fond: K.nuit, dessin: V75 },
};
export const Vignette: React.FC<{ nom: string; images: Images }> = ({ nom, images }) => { const { fond, dessin: D } = VIGNETTES[nom]; return <div style={{ position: "relative", width: L, height: H, background: fond, overflow: "hidden" }}><D {...images} /></div>; };
