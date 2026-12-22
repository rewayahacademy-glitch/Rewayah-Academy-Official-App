/**
 * Illustrations de la vidéo 11, « Après le bouton » : un grand bouton qu'on soulève, puis un téléphone que la caméra suit
 * d'écran en écran. Les écrans sont ceux de l'application (`ecransInscription.tsx`).
 * Zone de l'image : y 272 à 986.
 */
import React from "react";
import { Telephone } from "../../../composants/Telephone";
import { borne, C, P, rgba } from "../../../marque/jetons";
import { glisse, mix, piste, REBOND, ressort, THEME, vient, VIF } from "../moteur2";
import type { Moteur, Ressort } from "../temps";
import { EcranDemande, EcranJours, EcranPlaces, EcranPremierMois, EcranQui, EcranSuivi } from "./ecransInscription";

const HAUT = 272, BAS = 986;
const CAMERA: Ressort = { vitesse: 9.5, amorti: 0.95 };

/** Un doigt : un rond clair qui s'approche, appuie, et laisse une onde. Coordonnées de l'écran (390 × 844). */
const Doigt: React.FC<{ t: number; a: number; x: number; y: number }> = ({ t, a, x, y }) => {
  const u = t - a;
  if (u < -0.35 || u > 0.55) return null;
  const vu = glisse(u, -0.35, -0.12) * (1 - glisse(u, 0.14, 0.34)), appui = glisse(u, -0.1, 0) * (1 - glisse(u, 0.05, 0.2)), onde = borne(u / 0.5);
  return (
    <>
      {u > 0 && <div style={{ position: "absolute", left: x - 30, top: y - 30, width: 60, height: 60, borderRadius: 99, boxShadow: `0 0 0 3px ${rgba(C.violet, 0.55 * (1 - onde))}`, transform: `scale(${0.8 + onde * 1.5})` }} />}
      <div style={{ position: "absolute", left: x - 24, top: y - 24 + (1 - glisse(u, -0.35, -0.05)) * 34, width: 48, height: 48, borderRadius: 99, opacity: vu, backgroundColor: rgba(C.encre, 0.22), boxShadow: `inset 0 0 0 3px ${C.blanc}, 0 6px 16px ${rgba(C.encre, 0.28)}`, transform: `scale(${1 - 0.16 * appui})` }} />
    </>
  );
};
/** Un trait de surligneur derrière une phrase déjà écrite dans l'écran. */
const Surligne: React.FC<{ x: number; y: number; w: number; h?: number; k: number }> = ({ x, y, w, h = 24, k }) => (
  <div style={{ position: "absolute", left: x, top: y, width: w * k, height: h, borderRadius: 7, backgroundColor: C.lilas, mixBlendMode: "multiply" }} />
);

/** k1 : un grand bouton « S'inscrire ». On appuie, il se soulève comme un couvercle : dessous, une question. */
export const PlanBouton: React.FC<{ t: number; m: Moteur }> = ({ t, m }) => {
  const appui = m.quand("k1", "d'accord") + 0.1, leve = m.quand("k1", "Mais") - 0.05, fin = m.finPlan("k1");
  if (t > fin + 0.35) return null;
  const entree = 1, part = glisse(t, fin - 0.12, fin + 0.22);
  const creux = glisse(t, appui - 0.08, appui) * (1 - ressort(t, appui + 0.06, VIF));
  const o = ressort(t, leve, { vitesse: 11, amorti: 0.7 });
  const L = 880, H = 236, X = 540 - L / 2, Y = 560;
  const q = ressort(t, leve + 0.12, REBOND), saut = 0.08 * Math.sin(Math.PI * borne((t - m.quand("k1", "s'inscrit")) / 0.4));
  return (
    <div style={{ position: "absolute", inset: 0, opacity: entree * (1 - part), transform: `translateY(${-part * 60}px)` }}>
      {/* Ce que cache le bouton. */}
      <div style={{ position: "absolute", left: X, top: Y, width: L, height: H, borderRadius: H / 2, backgroundColor: THEME.sol, overflow: "hidden", display: "flex", alignItems: "center", justifyContent: "center", gap: 46 }}>
        {[0, 1, 2, 3, 4].map((i) => (
          <div key={i} style={{ width: 62, height: 104, borderRadius: "31px 31px 0 0", backgroundColor: i === 2 ? C.lilas : rgba(C.lilas, 0.34), display: "flex", alignItems: "center", justifyContent: "center", fontFamily: P.titre, fontWeight: 800, fontSize: 60, color: C.lavisTexte, ...vient(t, leve + 0.1 + Math.abs(i - 2) * 0.05, { d: 50 }) }}>
            {i === 2 ? <span style={{ transform: `scale(${q * (1 + saut * 3)})`, display: "inline-block" }}>?</span> : null}
          </div>
        ))}
      </div>
      {/* Le bouton, qui pivote sur son bord du haut. */}
      <div style={{ position: "absolute", left: X, top: Y, width: L, height: H, perspective: 1500, perspectiveOrigin: "50% 100%" }}>
        <div style={{ width: L, height: H, borderRadius: H / 2, backgroundColor: C.blanc, boxShadow: `0 ${mix(16, 4, creux)}px 0 ${THEME.sol}`, transformOrigin: "50% 0%", transform: `translateY(${creux * 12 - o * 26}px) rotateX(${o * 104}deg)`, display: "flex", alignItems: "center", justifyContent: "center", fontFamily: P.titre, fontWeight: 800, fontSize: 124, letterSpacing: -4, color: C.violet, backfaceVisibility: "hidden" }}>S'inscrire</div>
      </div>
      <div style={{ position: "absolute", left: 0, top: 0, transform: "scale(1.9)", transformOrigin: "0 0" }}><Doigt t={t} a={appui} x={(X + L * 0.72) / 1.9} y={(Y + H * 0.62) / 1.9} /></div>
    </div>
  );
};

/** Les vues de la caméra : l'instant, l'écran, la largeur du téléphone (px) et le haut du cadre (points de l'écran). */
const vues = (m: Moteur) => {
  const q = m.quand;
  return [
    { a: m.debutPlan("k2"), e: 0, w: 640, h: -8 },
    { a: q("k2", "qui") - 0.1, e: 0, w: 960, h: 250 },
    { a: m.debutPlan("k4") - 0.05, e: 1, w: 860, h: 40 },
    { a: m.debutPlan("k5") + 0.02, e: 2, w: 820, h: 48 },
    { a: q("k6", "vos") - 0.12, e: 2, w: 860, h: 328 },
    { a: q("k6", "et") - 0.02, e: 3, w: 860, h: 214 },
    { a: m.debutPlan("k8") - 0.3, e: 4, w: 940, h: 252 },
    { a: m.debutPlan("k9") + 0.02, e: 5, w: 860, h: 40 },
    { a: q("k10", "le") - 0.05, e: 5, w: 900, h: 196 },
    { a: q("k10", "votre"), e: 5, w: 900, h: 300 },
    { a: q("k10", "prévient") - 0.1, e: 5, w: 900, h: 404 },
  ];
};

/** k2 à k10 : le téléphone. */
export const PlanTelephone: React.FC<{ t: number; m: Moteur }> = ({ t, m }) => {
  const vs = vues(m), q = m.quand;
  const val = (c: "w" | "h" | "e") => piste(vs.map((v) => [v.a, v[c]]), t, c === "e" ? { vitesse: 13, amorti: 1 } : CAMERA);
  const w = val("w"), h = val("h"), e = val("e"), k = w / 412;
  const entree = ressort(t, m.debutPlan("k2") - 0.05, { vitesse: 12, amorti: 0.85 }), fin = m.finPlan("k10");
  // Pendant « Et je paie quand ? », les présentateurs prennent toute l'image : le téléphone descend, puis remonte.
  const cache = glisse(t, m.debutPlan("k7") - 0.12, m.debutPlan("k7") + 0.16) * (1 - glisse(t, m.debutPlan("k8") - 0.08, m.debutPlan("k8") + 0.3));
  const sort = glisse(t, fin - 0.1, fin + 0.25);
  const bas = (1 - entree + cache + sort) * (900 + Math.max(0, h * k));
  if (t < m.debutPlan("k2") - 0.1 || t > fin + 0.4) return null;
  const hautPx = HAUT - h * k + bas;
  const enfant = ressort(t, q("k2", "enfant") - 0.02, VIF), jours = ["vos", "trois", "jours"].map((x) => q("k6", x) + 0.06);
  const j = jours.map((a) => ressort(t, a, VIF)) as [number, number, number], doigtJ = [368, 496, 624];
  const heure = q("k6", "heure") + 0.05, rendu = q("k8", "rendu");
  const pas = [q("k10", "le"), q("k10", "pour"), q("k10", "et"), q("k10", "chaque") + 0.1];
  const etape = 1.6 + pas.reduce((n, a) => n + ressort(t, a, VIF) * 0.85, 0);
  const appui = (a: number) => glisse(t, a - 0.08, a) * (1 - glisse(t, a + 0.05, a + 0.2));
  const ecrans = [
    <EcranQui t={t} choix={enfant} appui={appui(q("k2", "enfant") - 0.02)} bouton={appui(m.DEBUT.k3 + 0.45)} />,
    <EcranDemande accepte={ressort(t, q("k4", "répond") - 0.18, { vitesse: 13, amorti: 0.78 })} />,
    <EcranJours choisis={j} appui={jours.map(appui) as [number, number, number]} />,
    <EcranPlaces choisie={ressort(t, heure, VIF)} appui={appui(heure)} arrivee={ressort(t, q("k6", "et") - 0.02, VIF)} />,
    <EcranPremierMois />,
    <EcranSuivi etape={Math.min(5, etape)} />,
  ];
  const moi = glisse(t, q("k2", "vous", 1) - 0.08, q("k2", "vous", 1) + 0.08) * (1 - glisse(t, m.finVoix("k2") + 0.2, m.finVoix("k2") + 0.4));
  return (
    <div style={{ position: "absolute", inset: 0, clipPath: `inset(${HAUT - 6}px ${540 - w / 2}px ${1920 - BAS}px ${540 - w / 2}px round 44px)` }}>
      <Telephone largeur={w} x={540} y={hautPx + (866 * k) / 2} entree={false} derive={false}>
        {ecrans.map((x, i) => (Math.abs(i - e) < 1 ? (
          <div key={i} style={{ position: "absolute", inset: 0, transform: `translateX(${(i - e) * 390}px)` }}>
            {x}
            {i === 0 && <div style={{ position: "absolute", left: 13, top: 315, width: 364, height: 82, borderRadius: 29, boxShadow: `inset 0 0 0 3px ${rgba(C.violet, moi)}` }} />}
            {i === 0 && <Doigt t={t} a={q("k2", "enfant") - 0.02} x={300} y={452} />}
            {i === 0 && <Doigt t={t} a={m.DEBUT.k3 + 0.45} x={195} y={660} />}
            {i === 1 && <><Surligne x={56} y={318} w={278} h={22} k={glisse(t, q("k4", "personne") - 0.05, q("k4", "demande"))} /></>}
            {i === 2 && jours.map((a, n) => <Doigt key={n} t={t} a={a} x={300} y={doigtJ[n]} />)}
            {i === 3 && <Doigt t={t} a={heure} x={292} y={330} />}
            {i === 4 && (
              <>
                <Surligne x={33} y={276} w={138} h={30} k={glisse(t, q("k8", "premier") - 0.05, q("k8", "mois"))} />
                <Surligne x={170} y={364} w={177} k={glisse(t, q("k8", "avec") - 0.05, q("k8", "demande"))} />
                <Surligne x={33} y={387} w={251} k={glisse(t, q("k8", "aucune") - 0.05, q("k8", "n'ouvre") + 0.3)} />
                <Surligne x={221} y={411} w={126} k={glisse(t, rendu - 0.45, rendu - 0.02)} />
                <Surligne x={33} y={434} w={125} k={glisse(t, rendu - 0.02, rendu + 0.45)} />
              </>
            )}
          </div>
        ) : null))}
      </Telephone>
    </div>
  );
};
