/** Une vignette par vidéo : une seule idée, un seul visage, trois à cinq mots que la vidéo dit vraiment, jamais la chute. */
import React from "react";
import { Arche, Cadre, Decoupe, H, K, L, Ligne, Logo, MainBouche, PoingJoue, Telephone, Tete, Union, visage } from "./base";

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
    <Cadre y={580} taille={250} fond={K.lilas} encre={K.encre} queue="cote">Ouais.</Cadre>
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

/** « Encore un écran ? Il en a déjà trop ! » Elle regarde le téléphone de travers. */
const V40: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={860} large={1000} couleur={K.vif} />
    <Decoupe><Tete qui="k" yeux={[400, 1230]} large={540} lacet={0.24} tangage={-0.05} roulis={-4} regard={{ x: 1.3, y: 0.25 }} v={visage("reflexion", { sourcils: -0.55, arriere: 0.95, yeux: 0.84, ouvre: 0, large: 0.72, courbe: -0.55 })} /></Decoupe>
    <Telephone x={864} y={1310} k={0.98} tourne={9} fond={K.lilas}><circle r={96} fill={K.violet} /><path d="M-30 -48 L 54 0 L -30 48 Z" fill={K.blanc} stroke={K.blanc} strokeWidth={14} strokeLinejoin="round" /><rect x={-110} y={214} width={220} height={16} rx={8} fill={K.blanc} /><rect x={-110} y={214} width={96} height={16} rx={8} fill={K.violet} /></Telephone>
    <Logo image={i.blanc} />
    <Ligne y={396} taille={200} encre={K.blanc}>Il en a</Ligne>
    <Cadre y={594} taille={206} fond={K.lilas} encre={K.encre}>déjà trop !</Cadre>
  </>
);

/** « Mais il manque quelqu'un, au bout. » Une place vide, en pointillés, à côté de lui : on se demande qui. Aucune arche ne figure personne d'autre. */
const V66: React.FC<Images> = (i) => (
  <>
    <Decoupe><Tete qui="b" yeux={[352, 1262]} large={548} lacet={0.3} roulis={-3} regard={{ x: 1.1, y: 0.1 }} v={visage("touche", { sourcils: 0.5, inquiet: 0.7, yeux: 1.16, courbe: 0.34, large: 0.95, ouvre: 0 })} /></Decoupe>
    <svg width={L} height={H} viewBox={`0 0 ${L} ${H}`} style={{ position: "absolute", inset: 0 }}><path d="M690 1960 L 690 1180 A 172 172 0 0 1 1034 1180 L 1034 1960" fill="#371C5E" stroke={K.lilas} strokeWidth={20} strokeLinecap="round" strokeDasharray="1 41" /></svg>
    <Logo image={i.blanc} />
    <Ligne y={370} taille={200} encre={K.blanc}>Il manque</Ligne>
    <Cadre y={612} taille={206} fond={K.lilas} encre={K.encre}>quelqu’un.</Cadre>
  </>
);

/** « Passe-moi le petit. » La voix sort du téléphone que Bilal nous tend : la grand-mère du vendredi. */
const V71: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={880} large={1000} couleur={K.violet} />
    <Decoupe><Tete qui="b" yeux={[390, 1256]} large={548} lacet={0.2} roulis={-5} regard={{ x: 0.9, y: 0.35 }} v={visage("tendre", { sourcils: 0.5, inquiet: 0.4, yeux: 1.1, rieurs: 0.35, courbe: 0.95, large: 1.05 })} /></Decoupe>
    <Telephone x={866} y={1400} k={0.98} tourne={8} fond={K.nuit}><circle r={90} cy={-96} fill={K.lilas} /><circle r={126} cy={-96} fill="none" stroke={K.violet} strokeWidth={11} /><path d="M-38 -132 c 0 60 20 82 80 82 l 8 -30 -28 -14 -14 12 c -14 -6 -18 -10 -24 -24 l 12 -14 -14 -28 z" transform="translate(-6 0)" fill={K.nuit} /><text y={128} textAnchor="middle" fontFamily="DM Sans" fontWeight={800} fontSize={74} letterSpacing={-3} fill={K.blanc}>Mamie</text></Telephone>
    <Logo image={i.violet} />
    <Ligne y={392} taille={200} encre={K.encre}>Passe<Union />moi</Ligne>
    <Cadre y={592} taille={236} fond={K.vif} encre={K.blanc} queue="bas">le petit.</Cadre>
  </>
);

/** « Il se trompe en récitant. Ne dites rien. » Elle se retient de le corriger, l'enfant est hors du cadre. */
const V65: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={860} large={1000} couleur={K.vif} />
    <Decoupe><Tete qui="k" yeux={[540, 1196]} large={560} lacet={0.08} roulis={4} regard={{ x: -1.2, y: 0.15 }} v={visage("surpris", { sourcils: 1.2, yeux: 1.42, ouvre: 0, large: 0.8, courbe: 0 })} /></Decoupe>
    <MainBouche x={532} y={1572} k={0.98} tourne={-10} />
    <Logo image={i.blanc} />
    <Ligne y={396} taille={200} encre={K.blanc}>Il se</Ligne>
    <Cadre y={594} taille={250} fond={K.lilas} encre={K.encre}>trompe.</Cadre>
  </>
);

/** « Qui va se moquer ? Les autres débutants ? » Le sourcil levé de Bilal répond à la peur avant la vidéo. */
const V50: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={860} large={1000} couleur={K.violet} />
    <Decoupe><Tete qui="b" yeux={[560, 1240]} large={600} lacet={-0.2} roulis={6} v={visage("amuse", { sourcils: 0.62, arriere: -0.85, inquiet: 0, yeux: 0.98, rieurs: 0.55, ouvre: 0, large: 1.1, courbe: 1, dents: 0, rire: 0 })} /></Decoupe>
    <Logo image={i.violet} />
    <Ligne y={380} taille={200} encre={K.encre}>Qui va</Ligne>
    <Cadre y={596} taille={176} fond={K.vif} encre={K.blanc}>se moquer ?</Cadre>
  </>
);

/** « J'arrête. » « Attends ! » Elle n'y croit plus ; la voix qui la retient vient d'à côté. */
const V24: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={860} large={1000} couleur="#3B1D66" />
    <Decoupe couleur={K.violet} trait={8}><Tete qui="k" yeux={[470, 1250]} large={560} lacet={-0.08} tangage={0.2} roulis={-9} regard={{ x: -0.5, y: 1.1 }} paupieres={0.34} v={visage("gene", { sourcils: 0.1, inquiet: 1.25, yeux: 0.86, rieurs: 0, ouvre: 0, large: 0.86, courbe: -0.85, dents: 0 })} /></Decoupe>
    <PoingJoue x={196} y={1560} k={0.94} tourne={10} />
    <Logo image={i.blanc} />
    <Ligne y={396} taille={206} encre={K.blanc}>J’arrête.</Ligne>
    <Cadre y={594} taille={226} fond={K.lilas} encre={K.encre} queue="cote">Attends !</Cadre>
  </>
);

export const VIGNETTES: Record<string, V> = {
  v36: { fond: K.violet, dessin: V36 },
  v69: { fond: K.violet, dessin: V69 },
  v75: { fond: K.nuit, dessin: V75 },
  v40: { fond: K.violet, dessin: V40 },
  v66: { fond: K.nuit, dessin: V66 },
  v71: { fond: K.lilas, dessin: V71 },
  v65: { fond: K.violet, dessin: V65 },
  v50: { fond: K.lilas, dessin: V50 },
  v24: { fond: K.nuit, dessin: V24 },
};
export const Vignette: React.FC<{ nom: string; images: Images }> = ({ nom, images }) => { const { fond, dessin: D } = VIGNETTES[nom]; return <div style={{ position: "relative", width: L, height: H, background: fond, overflow: "hidden" }}><D {...images} /></div>; };
