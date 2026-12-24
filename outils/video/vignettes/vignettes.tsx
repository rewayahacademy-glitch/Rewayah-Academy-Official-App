/** Une vignette par vidéo : une seule idée, un seul visage, trois à cinq mots que la vidéo dit vraiment, jamais la chute. */
import React from "react";
import { Ado, Arabe, Arche, Cadre, CadreMur, Carte, Decoupe, Enfant, Filme, Flacon, H, Horloge, Icone, K, L, Ligne, Logo, MainBouche, Mois, PoingJoue, Rafale, Soupir, Telephone, Tete, Union, visage } from "./base";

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
    <Decoupe><Tete qui="b" yeux={[390, 1256]} large={548} lacet={0.2} roulis={-5} regard={{ x: 1.05, y: -0.45 }} v={visage("tendre", { sourcils: 0.5, inquiet: 0.4, yeux: 1.1, rieurs: 0.35, courbe: 0.95, large: 1.05 })} /></Decoupe>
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

/** « Une seule lettre ? Tu plaisantes ! » Le cœur et le chien se dessinent ; les mots posent la question. */
const V02: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={860} large={1000} couleur={K.violet} />
    <Decoupe><Tete qui="k" yeux={[540, 1204]} large={540} lacet={-0.05} roulis={-4} bouche={{ ouvre: 0.5, large: 0.6 }} v={visage("surpris", { sourcils: 1.3, yeux: 1.45, ouvre: 0.55, large: 0.62, courbe: 0 })} /></Decoupe>
    <Carte x={208} y={1476} large={330} haut={400} tourne={-7}><Icone nom="heart" x={90} y={34} taille={150} couleur={K.violet} /><Arabe taille={150} haut={200} top={176}>قَلْب</Arabe></Carte>
    <Carte x={872} y={1476} large={330} haut={400} tourne={7}><Icone nom="dog" x={90} y={34} taille={150} couleur={K.encre} /><Arabe taille={150} haut={200} top={176}>كَلْب</Arabe></Carte>
    <Logo image={i.violet} />
    <Ligne y={392} taille={200} encre={K.encre}>Une seule</Ligne>
    <Cadre y={592} taille={236} fond={K.vif} encre={K.blanc}>lettre ?</Cadre>
  </>
);

/** « Au milieu de votre prière, vous dites peut-être : mange. » Le sourcil de Bilal, et le mot qu'on voudrait savoir lire. */
const V86: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={880} large={1000} couleur={K.vif} />
    <Decoupe><Tete qui="b" yeux={[396, 1250]} large={548} lacet={0.12} roulis={-7} v={visage("interroge", { sourcils: 0.75, arriere: -1.15, yeux: 1.12, ouvre: 0, large: 0.8, courbe: -0.1 })} /></Decoupe>
    <Carte x={842} y={1068} large={392} haut={372}><Arabe taille={216} haut={320} top={42}>كُلْ</Arabe></Carte>
    <Logo image={i.blanc} />
    <Ligne y={392} taille={200} encre={K.blanc}>Vous dites</Ligne>
    <Cadre y={592} taille={190} fond={K.lilas} encre={K.encre}>« mange ».</Cadre>
  </>
);

/** « C'est elle ! Celle que je n'arrive jamais à dire ! » Elle a reconnu la coupable. */
const V90: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={860} large={1000} couleur={K.violet} />
    <Decoupe><Tete qui="k" yeux={[372, 1262]} large={540} lacet={0.24} tangage={0.02} roulis={5} regard={{ x: 1.25, y: 0.55 }} v={visage("reflexion", { sourcils: -1, arriere: 0.1, yeux: 0.92, ouvre: 0.1, large: 0.7, courbe: -0.6, dents: 1 })} /></Decoupe>
    <Carte x={872} y={1030} large={372} haut={400}><Arabe taille={290} haut={380} top={-28}>ض</Arabe></Carte>
    <Logo image={i.violet} />
    <Ligne y={392} taille={210} encre={K.encre}>C’est</Ligne>
    <Cadre y={594} taille={250} fond={K.vif} encre={K.blanc}>elle !</Cadre>
  </>
);

/** « Dix fois par jour ? C'est quoi ? » Un mot que tout le monde dit, et qu'on ne sait pas lire. */
const V91: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={860} large={1000} couleur={K.vif} />
    <Decoupe><Tete qui="k" yeux={[676, 1236]} large={540} lacet={-0.22} roulis={5} regard={{ x: -0.6, y: 0.1 }} v={visage("invite", { sourcils: 0.95, yeux: 1.24, rieurs: 0.4, ouvre: 0.35, large: 1.1, courbe: 1, dents: 1 })} /></Decoupe>
    <Carte x={236} y={1166} large={410} haut={380} tourne={-6}><Arabe taille={204} haut={330} top={6}>سَلَام</Arabe></Carte>
    <Logo image={i.blanc} />
    <Ligne y={392} taille={204} encre={K.blanc}>Dix fois</Ligne>
    <Cadre y={594} taille={212} fond={K.lilas} encre={K.encre}>par jour ?</Cadre>
  </>
);

/** « Un mot que vous dites plus souvent que votre propre prénom. » Il est dans un cadre, au mur ; on ne le montre pas. */
const V92: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={860} large={1000} couleur={K.violet} />
    <Decoupe><Tete qui="b" yeux={[390, 1262]} large={548} lacet={0.26} tangage={-0.2} roulis={-6} regard={{ x: 1.05, y: 0.35 }} v={visage("touche", { sourcils: 0.95, inquiet: 0.45, yeux: 1.24, ouvre: 0.1, large: 0.9, courbe: 0.3 })} /></Decoupe>
    <CadreMur x={852} y={1150} k={0.92} tourne={3} />
    <Logo image={i.violet} />
    <Ligne y={412} taille={134} encre={K.encre}>Plus souvent que</Ligne>
    <Cadre y={566} taille={156} fond={K.vif} encre={K.blanc}>votre prénom.</Cadre>
  </>
);

/** « Après, j'ai récité tout bas. Pendant vingt ans. » Elle baisse les yeux. On veut savoir ce qu'on lui a dit. */
const V97: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={860} large={1000} couleur="#3B1D66" />
    <Decoupe couleur={K.violet} trait={8}><Tete qui="k" yeux={[540, 1236]} large={580} lacet={0.28} tangage={0.34} roulis={6} regard={{ x: 0.4, y: -1.3 }} paupieres={0.36} v={visage("touche", { sourcils: 0.05, inquiet: 1, yeux: 0.9, rieurs: 0, ouvre: 0, large: 0.78, courbe: -0.12 })} /></Decoupe>
    <Logo image={i.blanc} />
    <Ligne y={392} taille={206} encre={K.blanc}>Tout bas.</Ligne>
    <Cadre y={592} taille={206} fond={K.lilas} encre={K.encre}>Vingt ans.</Cadre>
  </>
);

/** « Combien de cœurs ? » Prise sur le fait, derrière son téléphone. */
const V98: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={860} large={1000} couleur={K.vif} />
    <Decoupe><Tete qui="k" yeux={[540, 1180]} large={570} lacet={-0.05} roulis={-3} regard={{ x: 1.2, y: 0 }} v={visage("gene", { sourcils: 0.7, inquiet: 1.1, yeux: 1.2, rieurs: 0.1, ouvre: 0, large: 0.9, courbe: -0.4 })} /></Decoupe>
    <Filme x={540} y={1530} k={1} tourne={-3} />
    <Logo image={i.blanc} />
    <Ligne y={392} taille={204} encre={K.blanc}>Combien</Ligne>
    <Cadre y={592} taille={200} fond={K.lilas} encre={K.encre}>de cœurs ?</Cadre>
  </>
);

/** « J'ai crié sur mon fils. Pendant le Coran. » Un aveu, les yeux dans les nôtres, la nuit. */
const V99: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={860} large={1000} couleur="#3B1D66" />
    <Decoupe couleur={K.violet} trait={8}><Tete qui="k" yeux={[540, 1240]} large={585} lacet={0} tangage={0.12} roulis={-7} v={visage("gene", { sourcils: 0.2, inquiet: 1.4, yeux: 1.12, rieurs: 0, ouvre: 0, large: 0.82, courbe: -0.75, dents: 0 })} /></Decoupe>
    <Logo image={i.blanc} />
    <Ligne y={392} taille={206} encre={K.blanc}>J’ai crié</Ligne>
    <Cadre y={592} taille={178} fond={K.lilas} encre={K.encre}>sur mon fils.</Cadre>
  </>
);

/** « J'ai honte de le dire. » Bilal, pour une fois, ne sourit pas. */
const V100: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={880} large={1000} couleur="#3B1D66" />
    <Decoupe><Tete qui="b" yeux={[540, 1250]} large={590} lacet={-0.3} tangage={0.22} roulis={-6} regard={{ x: -0.95, y: -1.1 }} paupieres={0.22} v={visage("gene", { sourcils: 0.1, inquiet: 1.35, yeux: 0.98, rieurs: 0, ouvre: 0, large: 0.8, courbe: -0.7, dents: 0 })} /></Decoupe>
    <Logo image={i.blanc} />
    <Ligne y={392} taille={196} encre={K.blanc}>J’ai honte</Ligne>
    <Cadre y={592} taille={206} fond={K.lilas} encre={K.encre}>de le dire.</Cadre>
  </>
);

/** « Et si on vous répondait, à chaque verset de la Fatiha ? » Elle lève les yeux. Rien d'autre : le sujet est grave. */
const V107: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={860} large={1000} couleur={K.vif} />
    <Decoupe><Tete qui="k" yeux={[540, 1236]} large={575} lacet={-0.16} tangage={-0.55} roulis={5} regard={{ x: 0.45, y: 1.3 }} v={visage("touche", { sourcils: 0.9, inquiet: 0.6, yeux: 1.3, rieurs: 0.1, ouvre: 0.16, large: 0.82, courbe: 0.42 })} /></Decoupe>
    <Logo image={i.blanc} />
    <Ligne y={400} taille={176} encre={K.blanc}>Et si on vous</Ligne>
    <Cadre y={588} taille={190} fond={K.lilas} encre={K.encre}>répondait ?</Cadre>
  </>
);

/** « J'ai reçu dix-huit versets. J'en ai lu… zéro. » Le téléphone compte, son sourire avoue. */
const V112: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={880} large={1000} couleur={K.violet} />
    <Decoupe><Tete qui="b" yeux={[364, 1250]} large={540} lacet={0.02} roulis={6} regard={{ x: -0.7, y: -0.2 }} v={visage("gene", { sourcils: 0.95, inquiet: 0.75, yeux: 1.2, rieurs: 0.4, ouvre: 0.32, large: 1.25, courbe: 0.35, dents: 1 })} /></Decoupe>
    <Telephone x={878} y={1400} k={0.92} tourne={8} fond={K.blanc}>{[[-120, -210, 190], [-70, -96, 210], [-120, 18, 170], [-60, 132, 190]].map(([a, c, l], n) => <g key={n}><rect x={a} y={c} width={l} height={86} rx={26} fill={n % 2 ? K.violet : K.lilas} /><path d={`M${a + 28} ${c + 32} h ${l - 70} M${a + 28} ${c + 56} h ${l - 100}`} stroke={n % 2 ? K.lilas : K.violet} strokeWidth={11} strokeLinecap="round" /></g>)}</Telephone>
    <svg width={L} height={H} viewBox={`0 0 ${L} ${H}`} style={{ position: "absolute", inset: 0 }}><circle cx={962} cy={1126} r={84} fill={K.encre} /><circle cx={962} cy={1126} r={72} fill={K.vif} /><text x={960} y={1158} textAnchor="middle" fontFamily="DM Sans" fontWeight={900} fontSize={92} letterSpacing={-4} fill={K.blanc}>18</text></svg>
    <Logo image={i.violet} />
    <Ligne y={392} taille={196} encre={K.encre}>J’en ai lu…</Ligne>
    <Cadre y={592} taille={250} fond={K.vif} encre={K.blanc}>zéro.</Cadre>
  </>
);

/** « Tu connais la Fatiha ? » Tout le monde dit oui ; elle a pourtant l'air d'en savoir plus. */
const V07: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={860} large={1000} couleur={K.vif} />
    <Decoupe><Tete qui="k" yeux={[540, 1240]} large={585} lacet={0.14} roulis={7} regard={{ x: 0, y: 0 }} v={visage("invite", { sourcils: 0.8, arriere: -0.95, yeux: 1.12, rieurs: 0.45, ouvre: 0, large: 1.08, courbe: 0.95, dents: 0 })} /></Decoupe>
    <Logo image={i.blanc} />
    <Ligne y={392} taille={200} encre={K.blanc}>Tu connais</Ligne>
    <Cadre y={592} taille={206} fond={K.lilas} encre={K.encre}>la Fatiha ?</Cadre>
  </>
);

/** « Je vous dirai ce qu'il sent. » « Ce qu'il sent ? » Un flacon, un nez en l'air : quel rapport avec ses amis ? */
const V34: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={880} large={1000} couleur={K.violet} />
    <Decoupe><Tete qui="b" yeux={[392, 1262]} large={548} lacet={0.28} tangage={-0.35} roulis={-8} regard={{ x: 1.15, y: -0.5 }} v={visage("interroge", { sourcils: 0.85, arriere: -0.8, yeux: 1, rieurs: 0.35, ouvre: 0, large: 0.9, courbe: 0.55 })} /></Decoupe>
    <Flacon x={846} y={1430} k={1.04} tourne={6} />
    <Logo image={i.violet} />
    <Ligne y={384} taille={204} encre={K.encre}>Ce qu’il</Ligne>
    <Cadre y={594} taille={250} fond={K.vif} encre={K.blanc}>sent ?</Cadre>
  </>
);

/** « Vas-y, Bilal. Donne-moi envie de venir chez vous. » Elle attend qu'on la convainque, et nous aussi. */
const V74: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={860} large={1000} couleur={K.vif} />
    <Decoupe><Tete qui="k" yeux={[540, 1240]} large={590} lacet={0.1} tangage={0.05} roulis={-8} paupieres={0.3} v={visage("interroge", { sourcils: 0.62, arriere: -1.25, yeux: 0.92, ouvre: 0, large: 0.72, courbe: -0.42 })} /></Decoupe>
    <Logo image={i.blanc} />
    <Ligne y={392} taille={200} encre={K.blanc}>Donne<Union />moi</Ligne>
    <Cadre y={592} taille={250} fond={K.lilas} encre={K.encre}>envie.</Cadre>
  </>
);

/** « Récite. Non ! Plus long ! Non, la bouche ! Non, recommence ! » C'est lui, l'enfant : les reproches pleuvent. */
const V18: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={900} large={1000} couleur={K.violet} />
    <Decoupe><Tete qui="b" yeux={[540, 1290]} large={520} lacet={0} tangage={0.3} roulis={-5} v={visage("gene", { sourcils: -0.1, inquiet: 1.5, yeux: 0.42, rieurs: 0.5, ouvre: 0.25, large: 1.15, courbe: -0.9, dents: 1 })} /></Decoupe>
    <Rafale x={170} y={1090} taille={96} tourne={-9} vers={24} fond={K.encre} encre={K.blanc}>Non !</Rafale>
    <Rafale x={918} y={1040} taille={112} tourne={8} vers={146}>Non !</Rafale>
    <Rafale x={934} y={1420} taille={88} tourne={-6} vers={196} fond={K.encre} encre={K.blanc}>Non !</Rafale>
    <Rafale x={156} y={1446} taille={104} tourne={7} vers={-12}>Non !</Rafale>
    <Logo image={i.violet} />
    <Ligne y={392} taille={200} encre={K.encre}>Récite.</Ligne>
    <Cadre y={600} taille={144} fond={K.vif} encre={K.blanc}>Recommence !</Cadre>
  </>
);

/** « Au bout de trois semaines, plus rien ! » Le mois s'arrête au milieu. */
const V43: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={860} large={1000} couleur="#3B1D66" />
    <Decoupe couleur={K.violet} trait={8}><Tete qui="k" yeux={[384, 1240]} large={540} lacet={0.16} roulis={-4} regard={{ x: 0.9, y: -0.2 }} v={visage("interroge", { sourcils: 0.35, arriere: 0, inquiet: 0.95, yeux: 1.14, ouvre: 0.12, large: 0.86, courbe: -0.65 })} /></Decoupe>
    <Mois x={856} y={1300} k={0.92} />
    <Logo image={i.blanc} />
    <Ligne y={404} taille={152} encre={K.blanc}>Trois semaines,</Ligne>
    <Cadre y={580} taille={206} fond={K.lilas} encre={K.encre}>plus rien !</Cadre>
  </>
);

/** « Quelle est la dernière sourate que votre enfant a apprise ? » « Euh… attends. » Elle cherche. Et vous ? */
const V26: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={860} large={1000} couleur={K.vif} />
    <Decoupe><Tete qui="k" yeux={[540, 1240]} large={585} lacet={-0.18} tangage={-0.18} roulis={9} regard={{ x: -1.1, y: 1.3 }} v={visage("gene", { sourcils: 0.85, inquiet: 0.7, yeux: 1.24, rieurs: 0.15, ouvre: 0.3, large: 1.2, courbe: -0.25, dents: 1 })} /></Decoupe>
    <Logo image={i.blanc} />
    <Ligne y={396} taille={186} encre={K.blanc}>Sa dernière</Ligne>
    <Cadre y={588} taille={222} fond={K.lilas} encre={K.encre}>sourate ?</Cadre>
  </>
);

/** « Il a quinze ans. Et il ne vous le dira pas. » Un jeune, son casque sur les oreilles ; Bilal, lui, a compris. */
const V55: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={880} large={1000} couleur={K.violet} />
    <Decoupe><Tete qui="b" yeux={[384, 1250]} large={548} lacet={0.05} roulis={-5} v={visage("grave", { sourcils: 0.25, inquiet: 0.9, yeux: 1.14, ouvre: 0, large: 0.86, courbe: -0.3 })} /></Decoupe>
    <Ado x={862} haut={1210} large={290} />
    <Logo image={i.violet} />
    <Ligne y={392} taille={204} encre={K.encre}>Il ne vous</Ligne>
    <Cadre y={594} taille={194} fond={K.vif} encre={K.blanc}>le dira pas.</Cadre>
  </>
);

/** « Pas un seul ouf. » Le sien est en route. */
const V15: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={860} large={1000} couleur="#3B1D66" />
    <Decoupe couleur={K.violet} trait={8}><Tete qui="k" yeux={[440, 1240]} large={575} lacet={0.12} tangage={-0.1} roulis={-9} regard={{ x: 0.2, y: 1.3 }} paupieres={0.26} bouche={{ ouvre: 0.32, large: 0.42 }} v={visage("reflexion", { sourcils: 0.5, arriere: 0, inquiet: 0.7, yeux: 0.98, ouvre: 0.3, large: 0.42, courbe: -0.2, dents: 0 })} /></Decoupe>
    <Soupir x={508} y={1600} k={1.28} />
    <Logo image={i.blanc} />
    <Ligne y={396} taille={186} encre={K.blanc}>Pas un seul</Ligne>
    <Cadre y={588} taille={236} fond={K.lilas} encre={K.encre}>« ouf ».</Cadre>
  </>
);

/** « Cinq minutes. Dix minutes… » « Et personne ne te dit rien ! » Dix-huit heures dix, et l'écran reste vide. */
const V46: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={880} large={1000} couleur={K.vif} />
    <Decoupe><Tete qui="b" yeux={[384, 1250]} large={548} lacet={0.18} roulis={-5} regard={{ x: 1.2, y: 0.05 }} v={visage("reflexion", { sourcils: -0.55, arriere: 0.75, yeux: 0.98, ouvre: 0, large: 0.8, courbe: -0.7 })} /></Decoupe>
    <Horloge x={846} y={1240} k={0.98} h={18} m={10} />
    <Logo image={i.blanc} />
    <Ligne y={400} taille={168} encre={K.blanc}>Dix minutes…</Ligne>
    <Cadre y={586} taille={206} fond={K.lilas} encre={K.encre}>Personne.</Cadre>
  </>
);

/** « Elles vous cachent quelque chose. » Derrière un seul h, deux lettres arabes. */
const V28: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={860} large={1000} couleur={K.violet} />
    <Decoupe><Tete qui="k" yeux={[356, 1262]} large={520} lacet={0.22} roulis={5} regard={{ x: 1.25, y: 0 }} v={visage("reflexion", { sourcils: 0.1, arriere: 1.1, yeux: 0.98, ouvre: 0, large: 0.74, courbe: -0.1 })} /></Decoupe>
    <Carte x={740} y={1034} large={262} haut={340} tourne={-13} fond={K.encre}><Arabe taille={170} haut={200} top={-14} encre={K.blanc}>ح</Arabe></Carte>
    <Carte x={940} y={1024} large={236} haut={340} tourne={8} fond={K.profond}><Arabe taille={280} haut={200} top={0} encre={K.blanc}>ه</Arabe></Carte>
    <Carte x={862} y={1310} large={350} haut={380} tourne={-2}><div style={{ position: "absolute", inset: 0, display: "flex", alignItems: "center", justifyContent: "center", font: "900 330px/1 'DM Sans'", color: K.vif, paddingBottom: 26 }}>h</div></Carte>
    <Logo image={i.violet} />
    <Ligne y={400} taille={170} encre={K.encre}>Elles cachent</Ligne>
    <Cadre y={584} taille={146} fond={K.vif} encre={K.blanc}>quelque chose.</Cadre>
  </>
);

/** « Comment l'aider ? Moi-même, je ne sais pas lire. » L'enfant a son livre ; le papa n'ose pas le dire. */
const V42: React.FC<Images> = (i) => (
  <>
    <Decoupe><Tete qui="b" yeux={[376, 1240]} large={540} lacet={0.22} tangage={0.12} roulis={-7} regard={{ x: 1.1, y: -0.75 }} v={visage("gene", { sourcils: 0.35, inquiet: 1.3, yeux: 1.1, rieurs: 0, ouvre: 0, large: 0.82, courbe: -0.45, dents: 0 })} /></Decoupe>
    <Enfant x={846} haut={1230} large={300} />
    <Logo image={i.blanc} />
    <Ligne y={392} taille={206} encre={K.blanc}>Comment</Ligne>
    <Cadre y={592} taille={236} fond={K.lilas} encre={K.encre}>l’aider ?</Cadre>
  </>
);

/** « Tu n'as pas été sage ? Va réciter ta sourate ! » « Oh non… Pas ça. » La voix vient d'à côté, elle grimace. */
const V14: React.FC<Images> = (i) => (
  <>
    <Arche x={540} haut={860} large={1000} couleur={K.vif} />
    <Decoupe><Tete qui="k" yeux={[520, 1240]} large={585} lacet={-0.12} roulis={-6} regard={{ x: 1.25, y: 0.35 }} v={visage("gene", { sourcils: 0.5, inquiet: 1.35, yeux: 1.3, rieurs: 0, ouvre: 0.42, large: 1.15, courbe: -0.95, dents: 1 })} /></Decoupe>
    <Logo image={i.blanc} />
    <Ligne y={392} taille={200} encre={K.blanc}>Va réciter</Ligne>
    <Cadre y={592} taille={176} fond={K.lilas} encre={K.encre} queue="cote">ta sourate !</Cadre>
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
  v02: { fond: K.lilas, dessin: V02 },
  v86: { fond: K.violet, dessin: V86 },
  v90: { fond: K.lilas, dessin: V90 },
  v91: { fond: K.violet, dessin: V91 },
  v92: { fond: K.lilas, dessin: V92 },
  v97: { fond: K.nuit, dessin: V97 },
  v98: { fond: K.violet, dessin: V98 },
  v99: { fond: K.nuit, dessin: V99 },
  v100: { fond: K.nuit, dessin: V100 },
  v107: { fond: K.violet, dessin: V107 },
  v112: { fond: K.lilas, dessin: V112 },
  v07: { fond: K.violet, dessin: V07 },
  v34: { fond: K.lilas, dessin: V34 },
  v74: { fond: K.violet, dessin: V74 },
  v18: { fond: K.lilas, dessin: V18 },
  v43: { fond: K.nuit, dessin: V43 },
  v26: { fond: K.violet, dessin: V26 },
  v55: { fond: K.lilas, dessin: V55 },
  v15: { fond: K.nuit, dessin: V15 },
  v46: { fond: K.violet, dessin: V46 },
  v28: { fond: K.lilas, dessin: V28 },
  v42: { fond: K.nuit, dessin: V42 },
  v14: { fond: K.violet, dessin: V14 },
};
export const Vignette: React.FC<{ nom: string; images: Images }> = ({ nom, images }) => { const { fond, dessin: D } = VIGNETTES[nom]; return <div style={{ position: "relative", width: L, height: H, background: fond, overflow: "hidden" }}><D {...images} /></div>; };
