/**
 * La bibliothèque d'images des vidéos décrites dans un seul fichier de texte (`textes/vNN.json`, champ `images`).
 * Chaque image reçoit ses réglages et ses repères : « a3:mot » (l'instant où la phrase a3 dit ce mot), « a3:mot:1 » (la
 * deuxième fois), « a3 » (début), « a3:fin ». Zone : y 280 à 1000, x 56 à 1024 ; rien sur les sous-titres.
 * Paroles religieuses : seulement par `source`, une clé de `sources.json` (recopiées des articles, jamais retapées).
 */
import React from "react";
import { Img, staticFile } from "remotion";
import { Telephone } from "../../composants/Telephone";
import { Lieu, TeteProfil } from "../../composants/TeteProfil";
import { borne, C, melange, P, rgba } from "../../marque/jetons";
import { ICONES } from "./icones";
import type { NomBruit } from "./moteur2";
import { DOUX, glisse, mix, Ouverture, REBOND, ressort, THEME, VIF } from "./moteur2";
import sources from "./sources.json";
import type { Moteur, Ressort } from "./temps";

/* eslint-disable @typescript-eslint/no-explicit-any */
export type Spec = { type: string; de: string; a?: string; [k: string]: any };
type Vue = React.FC<{ t: number; m: Moteur; s: Spec; a: number; b: number }>;
const SOURCES = sources as Record<string, { ar: string; ref: string; coran?: boolean }>;
const CALME: Ressort = { vitesse: 9, amorti: 1 };
const PROFOND = THEME.sol;

/** L'instant d'un repère. */
export const inst = (m: Moteur, q: string, d = 0): number => {
  const [id, mot, n] = q.split(":");
  if (!mot) return m.DEBUT[id] + d;
  if (mot === "fin") return m.finVoix(id) + d;
  return m.quand(id, mot, n ? Number(n) : 0) - 0.05 + d;
};
const Sortie: React.FC<{ t: number; b: number; children: React.ReactNode }> = ({ t, b, children }) => {
  const so = glisse(t, b - 0.16, b + 0.04);
  return so >= 1 ? null : <div style={{ position: "absolute", inset: 0, opacity: 1 - so, transform: `translateY(${-so * 54}px)` }}>{children}</div>;
};
const Toile: React.FC<{ children: React.ReactNode }> = ({ children }) => <svg style={{ position: "absolute", left: 0, top: 0, overflow: "visible" }} width={1080} height={1920}>{children}</svg>;
const archeP = (x: number, sol: number, l: number, h: number) => { const r = l / 2; return `M ${x - r} ${sol} L ${x - r} ${sol - h + r} A ${r} ${r} 0 0 1 ${x + r} ${sol - h + r} L ${x + r} ${sol} Z`; };
const titre = (taille: number, couleur: string = C.blanc): React.CSSProperties => ({ fontFamily: P.titre, fontWeight: 800, fontSize: taille, lineHeight: 1.08, letterSpacing: -taille * 0.028, color: couleur, textWrap: "balance" } as React.CSSProperties);
const petit = (taille: number, couleur: string): React.CSSProperties => ({ fontFamily: P.texte, fontWeight: 600, fontSize: taille, lineHeight: 1.26, color: couleur, textWrap: "balance" } as React.CSSProperties);
/** La taille d'un mot pour qu'il tienne dans `l` pixels. */
const tient = (texte: string, l: number, max: number, em = 0.54) => Math.min(max, l / Math.max(1, texte.length * em));
const Coche: React.FC<{ x: number; y: number; r?: number; k: number; non?: boolean }> = ({ x, y, r = 30, k, non }) => (
  <g transform={`translate(${x} ${y}) scale(${k})`} opacity={borne(k * 2)}>
    <circle r={r} fill={non ? C.encre : C.violet} />
    {non ? <path d={`M ${-r * 0.36} ${-r * 0.36} L ${r * 0.36} ${r * 0.36} M ${r * 0.36} ${-r * 0.36} L ${-r * 0.36} ${r * 0.36}`} stroke={C.blanc} strokeWidth={r * 0.2} strokeLinecap="round" />
      : <path d={`M ${-r * 0.42} ${r * 0.02} L ${-r * 0.1} ${r * 0.34} L ${r * 0.44} ${-r * 0.32}`} stroke={C.blanc} strokeWidth={r * 0.2} strokeLinecap="round" strokeLinejoin="round" fill="none" />}
  </g>
);
/** Une figurine officielle, posée au sol en (x, sol). */
const Figurine: React.FC<{ f: string; x: number; sol: number; k: number; style?: React.CSSProperties }> = ({ f, x, sol, k, style }) => (
  <Img src={staticFile(`silhouette/${f}.svg`)} style={{ position: "absolute", left: x - 300 * k, top: sol - 540 * k, width: 600 * k, height: 600 * k, ...style }} />
);

/** Une petite illustration en aplat (icones.ts). `vie` : elle respire ; un cœur bat, le reste se balance à peine. */
const Icone: React.FC<{ nom: string; taille: number; couleur: string; t?: number; style?: React.CSSProperties }> = ({ nom, taille, couleur, t = 0, style }) => {
  const d = ICONES[nom];
  if (!d) throw new Error(`illustration inconnue « ${nom} »`);
  const bat = nom === "heart" ? 1 + 0.07 * Math.max(0, Math.sin(t * 6.2)) : 1, tourne = nom === "heart" ? 0 : Math.sin(t * 2.1) * 2.4;
  return <svg width={taille} height={taille} viewBox="0 0 256 256" style={{ display: "block", overflow: "visible", transform: `rotate(${tourne}deg) scale(${bat})`, transformOrigin: "50% 70%", ...style }}>{d.map((x, i) => <path key={i} d={x} fill={couleur} />)}</svg>;
};

// ---------- citation : une parole du Coran, un hadith, un savant ----------
const base = (s: string) => s.replace(/[\u064B-\u065F\u0670\u06D6-\u06ED\u08D3-\u08FF\u0610-\u061A]/g, "").length;
const NUITS = (() => {
  const R = 442, cy = 792, sol = 960, jambe = sol - cy, arc = Math.PI * R, pas = (2 * jambe + arc) / 39;
  return Array.from({ length: 40 }, (_, i) => {
    const d = i * pas;
    if (d < jambe) return { x: 540 + R, y: sol - d };
    if (d > jambe + arc) return { x: 540 - R, y: cy + (d - jambe - arc) };
    const an = (d - jambe) / R;
    return { x: 540 + R * Math.cos(an), y: cy - R * Math.sin(an) };
  });
})();
const Citation: Vue = ({ t, m, s, a, b }) => {
  const src = SOURCES[s.source], mots = src.ar.split(" "), n = base(src.ar);
  const taille = n <= 16 ? 118 : n <= 28 ? 96 : n <= 44 ? 78 : n <= 64 ? 66 : n <= 92 ? 55 : n <= 124 ? 47 : 40;
  // La voix se tait pendant ce verset (`muet`) : tout est là d'entrée, on le lit ; les lumières font le tour de l'arche pendant ce temps.
  const lu = m.IDS.slice(m.IDS.indexOf(s.de), m.IDS.indexOf(s.a ?? s.de) + 1).find((x) => m.ligne(x).muet);
  const q0 = s.q ? inst(m, s.q) : a + 0.5, q1 = Math.max(q0 + 0.6, inst(m, s.qFin ?? `${lu ?? s.a ?? s.de}:fin`) - 0.5);
  const pas = lu ? 0.1 : Math.min(0.24, (q1 - q0) / (mots.length + 1));
  const eRef = ressort(t, lu ? q0 + 0.1 : q0 + pas * mots.length + 0.1, DOUX), eT = ressort(t, a + 0.35, DOUX);
  const lum = ressort(t, a + 0.2, CALME);
  const dedans = (
    <>
      <Toile>
        <g style={{ transformOrigin: "540px 960px", transform: `scaleY(${lum})` }} opacity={borne(lum * 2)}><path d={archeP(540, 960, 780, 560)} fill={melange(C.nuitViolette, C.violet, 0.17)} /></g>
        {NUITS.map((p, i) => {
          const e = ressort(t, q0 + (i / 39) * (q1 - q0), { vitesse: 16, amorti: 1 }), veille = ressort(t, a + 0.3 + i * 0.008, DOUX);
          return <g key={i}><circle cx={p.x} cy={p.y} r={5 * veille} fill={melange(C.nuitViolette, C.violet, 0.5)} /><circle cx={p.x} cy={p.y} r={15 * e} fill={rgba(C.lilas, 0.2)} /><circle cx={p.x} cy={p.y} r={(7.5 + 0.7 * Math.sin(t * 1.6 + i)) * e} fill={C.blanc} /></g>;
        })}
      </Toile>
      <div style={{ position: "absolute", left: 0, right: 0, top: 284, textAlign: "center", ...petit(31, C.lilas), fontWeight: 700, opacity: borne(eT * 1.5), transform: `translateY(${(1 - eT) * 16}px)` }}>
        {(s.titre ?? (src.coran ? "Le Coran" : "Parole du Prophète ﷺ")).split("ﷺ").map((x: string, i: number) => <React.Fragment key={i}>{i > 0 && <span style={{ fontFamily: P.arabe }}>ﷺ</span>}{x}</React.Fragment>)}
      </div>
      <div style={{ position: "absolute", left: lu ? 200 : 152, right: lu ? 200 : 152, top: 400, height: 500, display: "flex", alignItems: "center", justifyContent: "center" }}>
        <div style={{ direction: "rtl", textAlign: "center", fontFamily: src.coran ? P.coran : P.arabe, fontSize: taille, lineHeight: src.coran ? 1.85 : 1.72, color: C.blanc, ...(lu ? { textWrap: "balance" } as React.CSSProperties : {}) }}>
          {mots.map((w, i) => { const e = ressort(t, q0 + i * pas, CALME); return <span key={i} style={{ display: "inline-block", marginLeft: "0.24em", opacity: borne(0.12 + e * 1.2), transform: `translateY(${(1 - e) * 12}px)` }}>{w}</span>; })}
        </div>
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, top: 920, textAlign: "center", ...petit(28, rgba(C.blanc, 0.8)), opacity: borne(eRef * 1.5) }}>{src.ref}</div>
    </>
  );
  // Un verset qu'on lit s'efface avant que l'arche se referme : elle ne coupe jamais ses mots.
  return <Ouverture t={t} a={a} fin={b - 0.3} couleur={C.nuitViolette}>{lu ? <div style={{ position: "absolute", inset: 0, opacity: 1 - glisse(t, b - 0.52, b - 0.3) }}>{dedans}</div> : dedans}</Ouverture>;
};

// ---------- liste : deux à quatre idées, l'une après l'autre ----------
const Liste: Vue = ({ t, m, s, a, b }) => {
  const it = s.items as { t: string; s?: string; q: string; i?: string; non?: boolean; oui?: boolean }[], n = it.length;
  const haut = s.titre ? 380 : 296, place = 985 - haut, gap = 24, h = Math.min(204, (place - gap * (n - 1)) / n), y0 = haut + (place - h * n - gap * (n - 1)) / 2;
  const qs = it.map((x) => inst(m, x.q)), eT = ressort(t, a + 0.1, VIF);
  return (
    <Sortie t={t} b={b}>
      {s.titre && <div style={{ position: "absolute", left: 56, right: 56, top: 286, textAlign: "center", ...titre(tient(s.titre, 940, 60, 0.5)), opacity: borne(eT * 2), transform: `translateY(${(1 - eT) * 30}px)` }}>{s.titre}</div>}
      {it.map((x, i) => {
        const e = ressort(t, qs[i], REBOND), suiv = qs[i + 1] ?? Infinity, passe = suiv === Infinity ? 0 : glisse(t, suiv - 0.05, suiv + 0.25), attend = ressort(t, a + 0.16 + i * 0.07, DOUX);
        const y = y0 + i * (h + gap), cote = i % 2 ? 1 : -1;
        return (
          <React.Fragment key={i}>
            <div style={{ position: "absolute", left: 70, top: y, width: 940, height: h, borderRadius: 46, boxShadow: `inset 0 0 0 4px ${rgba(C.blanc, 0.22)}`, opacity: borne(attend * 1.5) * (1 - borne(e * 3)) }} />
            <div style={{ position: "absolute", left: 70, top: y, width: 940, height: h, borderRadius: 46, backgroundColor: melange(C.blanc, C.lilas, passe), opacity: borne(e * 2.4), transform: `translateX(${(1 - e) * 120 * cote}px) scale(${mix(0.94, 1, e) * mix(1, 0.965, passe)})`, display: "flex", alignItems: "center", gap: 34, padding: "0 44px 0 36px", boxSizing: "border-box", overflow: "hidden" }}>
              <div style={{ position: "relative", flex: "none", width: h * 0.56, height: h * 0.72, borderRadius: `${h}px ${h}px 14px 14px`, backgroundColor: x.non ? C.encre : melange(C.violet, PROFOND, passe * 0.6), display: "flex", alignItems: "center", justifyContent: "center", ...titre(h * 0.38) }}>{x.i ? <Icone nom={x.i} taille={h * 0.4} couleur={C.blanc} t={t + i} style={{ marginTop: h * 0.06 }} /> : x.non ? "×" : x.oui ? "✓" : i + 1}</div>
              <div style={{ minWidth: 0 }}>
                <div style={{ ...titre(Math.min(h * 0.31, tient(x.t, 700, 62, 0.5)), C.encre), position: "relative" }}>{x.t}</div>
                {x.s && <div style={{ ...petit(Math.min(34, h * 0.185), rgba(C.encre, 0.72)), marginTop: h * 0.045 }}>{x.s}</div>}
              </div>
            </div>
          </React.Fragment>
        );
      })}
    </Sortie>
  );
};

// ---------- duel : deux choses face à face, l'une gagne ----------
const attente = (t: number, debut: number, e: number, forme: React.CSSProperties) => <div style={{ position: "absolute", ...forme, boxShadow: `inset 0 0 0 4px ${rgba(C.blanc, 0.22)}`, opacity: borne(ressort(t, debut, DOUX) * 1.5) * (1 - borne(e * 3)) }} />;

const Duel: Vue = ({ t, m, s, a, b }) => {
  const cotes = [{ ...s.g, x: 296 }, { ...s.d, x: 784 }] as { t: string; s?: string; q: string; qt?: string; f?: string; i?: string; ar?: string; coran?: boolean; x: number }[];
  const qG = s.gagne ? inst(m, s.gagne.q) : Infinity, g = s.gagne?.c === "g" ? 0 : 1;
  return (
    <Sortie t={t} b={b}>
      {cotes.map((c, i) => {
        const e = ressort(t, inst(m, c.q), REBOND), v = ressort(t, qG, VIF), gagne = i === g, l = 452, h = 610;
        const dy = (1 - e) * 130 + (gagne ? -v * 24 : v * 12), kk = (gagne ? 1 + 0.035 * v : 1 - 0.09 * v) * mix(0.86, 1, e);
        const ti = c.ar && /\u0651/.test(c.ar) ? 152 : 180;   // une chadda monte haut : le dessin lui laisse la place
        const fond = gagne ? melange(i ? C.lilas : PROFOND, C.blanc, v) : i ? C.lilas : PROFOND, clair = gagne ? i === 1 || v > 0.5 : i === 1;
        return (
          <React.Fragment key={i}>
          {attente(t, a + 0.16 + i * 0.09, e, { left: c.x - l / 2, top: 985 - h, width: l, height: h, borderRadius: `${l / 2}px ${l / 2}px 0 0` })}
          <div style={{ position: "absolute", left: c.x - l / 2, top: 985 - h, width: l, height: h, transformOrigin: "50% 100%", transform: `translateY(${dy}px) scale(${kk}) rotate(${gagne ? 0 : v * (i ? 3 : -3)}deg)`, opacity: borne(e * 2) * (gagne ? 1 : 1 - 0.42 * v) }}>
            <div style={{ position: "absolute", inset: 0, borderRadius: `${l / 2}px ${l / 2}px 0 0`, backgroundColor: fond }} />
            {c.f && <Img src={staticFile(`silhouette/${c.f}.svg`)} style={{ position: "absolute", left: l / 2 - 145, top: 70, width: 290, height: 290 }} />}
            {c.i && <div style={{ position: "absolute", left: l / 2 - (c.ar ? ti / 2 : 122), top: c.ar ? 54 : 92 }}><Icone nom={c.i} taille={c.ar ? ti : 244} couleur={gagne && v > 0.5 ? C.violet : clair ? C.encre : C.lilas} t={t} /></div>}
            {c.ar && <div style={{ position: "absolute", left: 0, right: 0, top: c.i ? 270 : 96, height: c.i ? 190 : 270, display: "flex", alignItems: "center", justifyContent: "center", direction: "rtl", fontFamily: c.coran ? P.coran : P.arabe, fontSize: (base(c.ar) < 3 ? 210 : base(c.ar) < 5 ? 158 : 112) * (c.i ? 0.8 : 1), lineHeight: 1.3, color: clair ? C.encre : C.blanc }}>{c.ar}</div>}
            <div style={{ position: "absolute", left: 28, right: 28, top: c.i && c.ar ? 468 : c.f || c.ar || c.i ? 372 : 226, textAlign: "center", opacity: c.qt ? borne(ressort(t, inst(m, c.qt), VIF) * 2) : 1 }}>
              <div style={titre(tient(c.t.split(" ").reduce((x, y) => (y.length > x.length ? y : x), ""), 380, c.t.length > (c.i && c.ar ? 16 : 22) ? 48 : 62, 0.56), clair ? C.encre : C.blanc)}>{c.t}</div>
              {c.s && <div style={{ ...petit(31, clair ? rgba(C.encre, 0.72) : rgba(C.blanc, 0.84)), marginTop: 16 }}>{c.s}</div>}
            </div>
          </div>
          </React.Fragment>
        );
      })}
      {s.gagne && <Toile><Coche x={cotes[g].x} y={985 - 610 - 24} r={44} k={ressort(t, qG + 0.12, REBOND)} /></Toile>}
    </Sortie>
  );
};

// ---------- nombre : un chiffre qui grandit ----------
const espace = (n: number) => String(Math.round(n)).replace(/\B(?=(\d{3})+(?!\d))/g, "\u202f");
const Nombre: Vue = ({ t, m, s, a, b }) => {
  const et = s.etapes as { v: number; l: string; q: string; avant?: string; apres?: string }[], qs = et.map((x) => inst(m, x.q));
  const i = Math.max(0, qs.filter((x) => t >= x).length - 1), av = i ? et[i - 1].v : s.de0 ?? 0;
  const k = glisse(t, qs[i], qs[i] + 0.75), v = mix(av, et[i].v, 1 - Math.pow(1 - k, 2)), e = ressort(t, qs[0] - 0.1, REBOND), coup = ressort(t, qs[i] + 0.72, { vitesse: 22, amorti: 0.55 }) - ressort(t, qs[i] + 0.84, DOUX);
  const texte = `${et[i].avant ?? ""}${s.brut ? Math.round(v) : espace(v)}${et[i].apres ?? ""}`, taille = tient(texte, 820, 300, 0.6);
  return (
    <Sortie t={t} b={b}>
      {attente(t, a + 0.16, e, { left: 90, top: 372, width: 900, height: 440, borderRadius: 84 })}
      <div style={{ position: "absolute", left: 90, top: 372, width: 900, height: 440, borderRadius: 84, backgroundColor: C.blanc, opacity: borne(e * 2), transform: `scale(${mix(0.8, 1, e) + coup * 0.05})`, display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "center" }}>
        <div style={{ ...titre(taille, C.violet), letterSpacing: -taille * 0.05, fontVariantNumeric: "tabular-nums", lineHeight: 1 }}>{texte}</div>
        <div key={i} style={{ ...petit(44, C.encre), fontWeight: 700, marginTop: 14, textAlign: "center", padding: "0 40px", opacity: borne(ressort(t, qs[i], VIF) * 2) }}>{et[i].l}</div>
      </div>
      {/* Ce qu'on a déjà compté reste, en petit, au-dessous. */}
      <div style={{ position: "absolute", left: 40, right: 40, top: 850, display: "flex", justifyContent: "center", gap: 20 }}>
        {et.slice(0, i).map((x, j) => { const p = ressort(t, qs[j + 1] + 0.05, VIF); return <div key={j} style={{ padding: "16px 30px", borderRadius: 999, backgroundColor: PROFOND, ...petit(33, C.blanc), fontWeight: 700, whiteSpace: "nowrap", opacity: borne(p * 2), transform: `translateY(${(1 - p) * -60}px)` }}>{`${x.avant ?? ""}${espace(x.v)}${x.apres ?? ""}`} <span style={{ opacity: 0.8, fontWeight: 600 }}>{x.l}</span></div>; })}
      </div>
      {s.titre && <div style={{ position: "absolute", left: 56, right: 56, top: 290, textAlign: "center", ...petit(38, C.lilas), fontWeight: 700, opacity: borne(ressort(t, a + 0.1, DOUX) * 2) }}>{s.titre}</div>}
    </Sortie>
  );
};

// ---------- lettre : une lettre, un signe, un mot arabe, en très grand ----------
// ج ح خ ع غ, seules ou à la fin d'un mot, descendent très bas : on les remonte dans la carte.
const Lettre: Vue = ({ t, m, s, a, b }) => {
  const et = s.etapes as { ar: string; l?: string; n?: string; q: string; coran?: boolean }[], qs = et.map((x) => inst(m, x.q));
  const i = Math.max(0, qs.filter((x) => t >= x).length - 1), e0 = ressort(t, a + 0.05, REBOND), x = et[i], e = ressort(t, i ? qs[i] : a + 0.05, VIF), nb = base(x.ar);
  const taille = nb <= 1 ? 360 : nb <= 2 ? 300 : nb <= 4 ? 236 : nb <= 7 ? 176 : 126;
  return (
    <Sortie t={t} b={b}>
      <div style={{ position: "absolute", left: 200, top: 290, width: 680, height: 500, borderRadius: 72, backgroundColor: C.blanc, opacity: borne(e0 * 2), transform: `translateY(${(1 - e0) * 90}px) scale(${mix(0.88, 1, e0)})`, overflow: "hidden" }}>
        {et.map((y, j) => (Math.abs(j - i) > 1 ? null : (
          <div key={j} style={{ position: "absolute", inset: 0, display: "flex", alignItems: "center", justifyContent: "center", direction: "rtl", fontFamily: y.coran ? P.coran : P.arabe, fontSize: j === i ? taille : 200, lineHeight: 1.3, color: C.encre, opacity: j === i ? borne(e * 1.6) : j < i ? 1 - borne(e * 3) : 0, transform: j === i ? `scale(${mix(0.8, 1, e)})` : `scale(${1 + e * 0.25})`, paddingBottom: base(y.ar) > 2 ? 26 : /[\u0650\u064d]/.test(y.ar) ? 172 : /[جحخعغ]$/.test(y.ar) ? 136 : 26 }}>{y.ar}</div>
        )))}
      </div>
      {x.l && <div style={{ position: "absolute", left: 0, right: 0, top: 742, display: "flex", justifyContent: "center" }}><div key={i} style={{ padding: "12px 54px 18px", borderRadius: 999, backgroundColor: C.lilas, ...titre(tient(x.l, 700, 92, 0.52), C.encre), opacity: borne(e * 2), transform: `scale(${mix(0.7, 1, e)})` }}>{x.l}</div></div>}
      {x.n && <div style={{ position: "absolute", left: 80, right: 80, top: 888, textAlign: "center", ...petit(39, C.blanc), fontWeight: 700, opacity: borne(ressort(t, qs[i] + 0.1, DOUX) * 2) }}>{x.n}</div>}
    </Sortie>
  );
};

// ---------- semaine : les sept jours, et ceux qui comptent ----------
const Semaine: Vue = ({ t, m, s, a, b }) => {
  const L = ["L", "M", "M", "J", "V", "S", "D"], jours = s.jours as number[], qs = (s.q as string[]).map((x) => inst(m, x));
  const quand = (d: number) => { const j = jours.indexOf(d); return j < 0 ? Infinity : qs[Math.min(j, qs.length - 1)] + (j >= qs.length ? (j - qs.length + 1) * 0.12 : 0); };
  const l = 116, g = 20, x0 = 540 - (7 * l + 6 * g) / 2 + l / 2, sol = 800;
  return (
    <Sortie t={t} b={b}>
      {s.titre && <div style={{ position: "absolute", left: 56, right: 56, top: 300, textAlign: "center", ...titre(tient(s.titre, 940, 66, 0.5)), opacity: borne(ressort(t, a + 0.08, DOUX) * 2) }}>{s.titre}</div>}
      <Toile>
        {L.map((c, d) => {
          const e = ressort(t, a + 0.08 + d * 0.05, VIF), k = ressort(t, quand(d), REBOND), h = mix(250, 336, k) * e, x = x0 + d * (l + g);
          return (
            <g key={d}>
              <path d={archeP(x, sol, l, Math.max(l, h))} fill={C.blanc} opacity={0.18 * e * (1 - borne(k * 1.5))} />
              <path d={archeP(x, sol, l, Math.max(l, h))} fill={C.lilas} opacity={borne(k * 1.5)} />
              <Coche x={x} y={sol - h + l / 2 + 8} r={32} k={k} />
              <text x={x} y={sol + 62} textAnchor="middle" fontFamily={P.titre} fontWeight={800} fontSize={46} fill={C.blanc} opacity={e * mix(0.55, 1, k)}>{c}</text>
            </g>
          );
        })}
      </Toile>
      {s.texte && <div style={{ position: "absolute", left: 0, right: 0, top: 890, display: "flex", justifyContent: "center" }}><div style={{ padding: "16px 38px", borderRadius: 999, backgroundColor: PROFOND, ...petit(37, C.blanc), fontWeight: 700, opacity: borne(ressort(t, inst(m, s.qTexte ?? s.q[s.q.length - 1], 0.25), VIF) * 2) }}>{s.texte}</div></div>}
    </Sortie>
  );
};

// ---------- mois : une suite de jours, un point par jour ----------
const Mois: Vue = ({ t, m, s, a, b }) => {
  const n = (s.n as number) ?? 30, col = n > 40 ? 15 : n <= 10 ? n : 6, lig = Math.ceil(n / col), pas = n > 40 ? 66 : n <= 10 ? Math.min(136, 920 / n) : Math.min(136, 560 / lig), q0 = inst(m, s.q), q1 = Math.max(q0 + 0.8, inst(m, s.qFin ?? `${s.a ?? s.de}:fin`)), trou = s.trou as number | undefined;
  const y0 = 400 + (540 - (lig - 1) * pas) / 2, x0 = 540 - ((col - 1) * pas) / 2;
  const grand = n <= 10, lg = grand ? Math.min(112, 900 / n - 18) : pas * 0.56, hg = grand ? 300 : pas * 0.7;
  return (
    <Sortie t={t} b={b}>
      <div style={{ position: "absolute", left: 56, right: 56, top: 292, textAlign: "center", ...titre(tient(s.titre ?? "", 940, 60, 0.5)), opacity: borne(ressort(t, a + 0.08, DOUX) * 2) }}>{s.titre}</div>
      <Toile>
        {Array.from({ length: n }, (_, i) => {
          const x = x0 + (i % col) * pas, y = y0 + Math.floor(i / col) * pas, e = ressort(t, a + 0.1 + i * 0.012, DOUX), k = i === trou ? 0 : ressort(t, q0 + (i / n) * (q1 - q0), REBOND), r = grand ? hg / 2 : pas * 0.33;
          return <g key={i}><path d={archeP(x, y + r, lg, hg)} fill={C.blanc} opacity={0.17 * e} /><path d={archeP(x, y + r, lg, hg)} fill={C.lilas} opacity={borne(k * 1.4)} style={{ transformOrigin: `${x}px ${y + r}px`, transform: `scale(${mix(0.4, 1, k)})` }} /></g>;
        })}
      </Toile>
    </Sortie>
  );
};

// ---------- scene : les figurines officielles, posées au sol ----------
const SceneF: Vue = ({ t, m, s, a, b }) => {
  const sol = 960, p = s.pieces as { f?: string; i?: string; c?: keyof typeof C; x: number; k: number; q?: string; jeu?: "saute" | "glisse" | "part"; qPart?: string; miroir?: boolean }[];
  return (
    <Sortie t={t} b={b}>
      {s.titre && <div style={{ position: "absolute", left: 56, right: 56, top: 292, textAlign: "center", ...titre(tient(s.titre, 940, 66, 0.5)), opacity: borne(ressort(t, inst(m, s.qTitre ?? s.de), DOUX) * 2) }}>{s.titre}</div>}
      <Toile><rect x={90} y={sol} width={900 * glisse(t, a, a + 0.5)} height={8} rx={4} fill={rgba(C.encre, 0.28)} /></Toile>
      {p.map((x, i) => {
        const q = x.q ? inst(m, x.q) : a + 0.08 + i * 0.12, e = ressort(t, q, x.jeu === "saute" ? REBOND : VIF), part = x.qPart ? glisse(t, inst(m, x.qPart), inst(m, x.qPart) + 0.5) : 0;
        const dx = x.jeu === "glisse" ? (1 - e) * (x.x > 540 ? 420 : -420) : 0, dy = x.jeu === "glisse" ? 0 : (1 - e) * 130, vie = Math.sin(t * 1.5 + i * 1.9) * 1.1;
        if (x.i) return <div key={i} style={{ position: "absolute", left: x.x + dx + part * (x.x > 540 ? 700 : -700) - 150 * x.k, top: sol + dy - 300 * x.k + 6, opacity: borne(e * 2.2) * (1 - part), transformOrigin: "50% 95%", transform: `scale(${mix(0.8, 1, e)})` }}><Icone nom={x.i} taille={300 * x.k} couleur={String(C[x.c ?? "blanc"])} t={t + i} /></div>;
        return <Figurine key={i} f={x.f ?? ""} x={x.x + dx + part * (x.x > 540 ? 700 : -700)} sol={sol + dy + 2} k={x.k} style={{ opacity: borne(e * 2.2) * (1 - part), transformOrigin: "50% 90%", transform: `${x.miroir ? "scaleX(-1) " : ""}rotate(${vie}deg) scale(${mix(0.8, 1, e)})` }} />;
      })}
    </Sortie>
  );
};

// ---------- classe : un enseignant, une petite classe ; chacun récite à son tour ----------
const Classe: Vue = ({ t, m, s, a, b }) => {
  const n = (s.n as number) ?? 4, qs = ((s.q as string[]) ?? []).map((x) => inst(m, x)), sol = 960, timide = s.timide as number | undefined, qT = s.qTimide ? inst(m, s.qTimide) : Infinity, eP = ressort(t, a + 0.05, VIF);
  const x0 = 540 - ((n - 1) * 172) / 2, actif = qs.filter((q) => t >= q).length - 1, tour = actif >= 0 && s.boucle ? Math.floor((t - qs[0]) / 0.42) % n : actif;
  return (
    <Sortie t={t} b={b}>
      {s.titre && <div style={{ position: "absolute", left: 56, right: 56, top: 290, textAlign: "center", ...titre(tient(s.titre, 940, 62, 0.5)), opacity: borne(ressort(t, a + 0.1, DOUX) * 2) }}>{s.titre}</div>}
      <Toile>
        <g style={{ transform: `translateY(${(1 - eP) * 200}px)` }} opacity={borne(eP * 2)}>
          <path d={archeP(540, 676, 178, 292)} fill={C.encre} />
          <path d={`M 612 530 Q 694 ${518 + Math.sin(t * 2.4) * 14} 720 ${478 + Math.sin(t * 2.4) * 22}`} stroke={C.encre} strokeWidth={26} strokeLinecap="round" fill="none" />
          {s.femme && [0.7, 0.82].map((u, j) => {   // deux bracelets : le signe des femmes dans les figurines de la marque
            const y1 = 518 + Math.sin(t * 2.4) * 14, y2 = 478 + Math.sin(t * 2.4) * 22, w = 1 - u, x = w * w * 612 + 2 * u * w * 694 + u * u * 720, y = w * w * 530 + 2 * u * w * y1 + u * u * y2;
            const dx = w * 82 + u * 26, dy = w * (y1 - 530) + u * (y2 - y1), d = Math.hypot(dx, dy) / 9;
            return <line key={u} x1={x - dy / d} y1={y + dx / d} x2={x + dy / d} y2={y - dx / d} stroke={j ? C.violet : C.lilas} strokeWidth={10} />;
          })}
          <text x={540} y={716} textAnchor="middle" fontFamily={P.titre} fontWeight={700} fontSize={30} fill={C.blanc} opacity={0.9}>{s.nomProf ?? (s.femme ? "L'enseignante" : "L'enseignant")}</text>
        </g>
        {Array.from({ length: n }, (_, i) => {
          const e = ressort(t, a + 0.18 + i * 0.08, REBOND), x = x0 + i * 172, parle = tour === i && qs.length > 0, k = parle ? ressort(t, s.boucle ? a : qs[Math.max(0, actif)], REBOND) : 0, est = i === timide, ose = est ? ressort(t, qT, REBOND) : 1;
          const h = mix(est ? 112 : 150, 172, est ? ose : 1) + k * 22, l = est ? mix(82, 104, ose) : 104;
          return (
            <g key={i} opacity={borne(e * 2)} transform={`translate(0 ${(1 - e) * 140})`}>
              <path d={archeP(x, sol, l, h)} fill={est ? melange(melange(C.violet, C.encre, 0.45), C.lilas, borne(ose)) : parle ? C.lilas : melange(C.violet, C.encre, 0.72)} />
              {(parle || (est && ose > 0.5)) && [0, 1, 2].map((j) => <path key={j} d={`M ${x + 34 + j * 15} ${sol - h - 14 - j * 9} q 13 12 10 32`} stroke={C.blanc} strokeWidth={7} strokeLinecap="round" fill="none" opacity={0.35 + 0.65 * Math.abs(Math.sin(t * 6 - j))} />)}
            </g>
          );
        })}
      </Toile>
    </Sortie>
  );
};

// ---------- chemin : des portes en escalier, l'une après l'autre ----------
const Chemin: Vue = ({ t, m, s, a, b }) => {
  const et = s.etapes as { t: string; q: string }[], n = et.length, qs = et.map((x) => inst(m, x.q)), l = 176, dx = n > 1 ? (900 - l) / (n - 1) : 0, x = (i: number) => 90 + l / 2 + i * dx, sol = (i: number) => 900 - i * (330 / Math.max(1, n - 1));
  return (
    <Sortie t={t} b={b}>
      {s.titre && <div style={{ position: "absolute", left: 56, right: 420, top: 296, ...titre(tient(s.titre, 560, 56, 0.5)), opacity: borne(ressort(t, a + 0.08, DOUX) * 2) }}>{s.titre}</div>}
      <Toile>
        {et.map((_, i) => { const e = ressort(t, a + 0.1 + i * 0.08, VIF), k = ressort(t, qs[i], REBOND), y = sol(i);
          return (
            <g key={i} opacity={borne(e * 2)}>
              <rect x={x(i) - dx / 2} y={y} width={dx || 200} height={990 - y} fill={melange(C.violet, PROFOND, 0.55 + i * 0.12)} />
              <path d={archeP(x(i), y, l * 0.8, 206)} fill={melange(C.violet, C.encre, 0.55)} />
              <path d={archeP(x(i), y, l * 0.8, 206)} fill={C.blanc} opacity={borne(k)} style={{ transformOrigin: `${x(i)}px ${y}px`, transform: `scaleY(${mix(0.5, 1, k)})` }} />
              <Coche x={x(i)} y={y - 112} r={32} k={k} />
            </g>
          ); })}
      </Toile>
      {et.map((y, i) => <div key={i} style={{ position: "absolute", left: x(i) - dx / 2 - 6, width: (dx || 200) + 12, top: sol(i) + 16, textAlign: "center", ...petit(29, C.blanc), fontWeight: 700, opacity: mix(0.5, 1, borne(ressort(t, qs[i], VIF))) }}>{y.t}</div>)}
    </Sortie>
  );
};

// ---------- mot : le texte qui joue (géant, barré, bandeau, souligné) ----------
const MotJeu: Vue = ({ t, m, s, b }) => {
  const L = s.lignes as { t: string; q: string; jeu?: "geant" | "barre" | "bandeau" | "souligne"; qJeu?: string }[], n = L.length;
  const tailles = L.map((x) => tient(x.t, 900, x.jeu === "geant" ? 270 : n > 2 ? 118 : 150, 0.53)), total = tailles.reduce((p, v) => p + v * 1.22, 0);
  let y = 300 + (680 - total) / 2;
  return (
    <Sortie t={t} b={b}>
      {L.map((x, i) => {
        const e = ressort(t, inst(m, x.q), REBOND), kj = ressort(t, inst(m, x.qJeu ?? x.q, x.qJeu ? 0 : 0.3), VIF), ta = tailles[i], haut = y, w = Math.min(960, x.t.length * ta * 0.53); y += ta * 1.22;
        return (
          <div key={i} style={{ position: "absolute", left: 0, right: 0, top: haut, height: ta * 1.2, display: "flex", justifyContent: "center", alignItems: "center", opacity: borne(e * 2.4), transform: `translateY(${(1 - e) * 60}px) scale(${mix(0.82, 1, e)}) rotate(${x.jeu === "bandeau" ? -2.4 : 0}deg)` }}>
            <div style={{ position: "relative", padding: x.jeu === "bandeau" ? "4px 44px 14px" : 0, backgroundColor: x.jeu === "bandeau" ? C.lilas : undefined, borderRadius: 26, ...titre(ta, x.jeu === "bandeau" ? C.encre : C.blanc), whiteSpace: "nowrap", opacity: x.jeu === "barre" ? 1 - kj * 0.35 : 1 }}>
              {x.t}
              {x.jeu === "barre" && <div style={{ position: "absolute", left: -14, top: "52%", width: `calc(${borne(kj) * 100}% + ${28 * borne(kj)}px)`, height: ta * 0.11, borderRadius: 99, backgroundColor: C.encre }} />}
              {x.jeu === "souligne" && <svg style={{ position: "absolute", left: 0, bottom: -ta * 0.1, overflow: "visible" }} width={w} height={30}><path d={`M 4 14 ${Array.from({ length: Math.ceil(w / 60) }, (_, j) => `q 15 ${j % 2 ? 16 : -16} 30 0 t 30 0`).join(" ")}`} pathLength={1} strokeDasharray={1} strokeDashoffset={1 - borne(kj)} stroke={C.encre} strokeWidth={11} strokeLinecap="round" fill="none" /></svg>}
            </div>
          </div>
        );
      })}
    </Sortie>
  );
};

// ---------- pierres : une tour trop haute qui tombe, de petites pierres qui restent ----------
const Pierres: Vue = ({ t, m, s, a, b }) => {
  const sol = 960, qT = inst(m, s.qTombe), qP = (s.qPierres as string[]).map((q) => inst(m, q)), N = 7, tombe = glisse(t, qT, qT + 0.6), tremble = t > qT - 0.7 && t < qT ? Math.sin(t * 38) * 2.2 : 0;
  const np = Math.floor(borne((t - qP[0]) / Math.max(0.5, (qP[1] ?? qP[0] + 2) - qP[0])) * 9 + (t >= qP[0] ? 1 : 0));
  return (
    <Sortie t={t} b={b}>
      <Toile>
        {Array.from({ length: N }, (_, i) => { const e = ressort(t, a + 0.06 + i * 0.05, VIF), y = sol - 84 - i * 86, ang = tombe * (22 + i * 13), dx = tombe * (40 + i * i * 9), dy = tombe * tombe * (sol - 84 - y) * 0.98;
          return <g key={i} opacity={borne(e * 2) * (1 - glisse(t, qT + 1.1, qT + 1.5) * 0.65)} transform={`translate(${300 - dx + tremble * (i / N)} ${y + dy + 42}) rotate(${-ang})`}><rect x={-112} y={-40} width={224} height={78} rx={20} fill={C.encre} /></g>; })}
        {Array.from({ length: 10 }, (_, i) => { const e = i < np ? 1 : 0, x = 660 + (i % 4) * 92 + (i > 7 ? 92 : 0), y = sol - 34 - Math.floor(i / 4) * 66, k = e ? ressort(t, qP[0] + (i / 9) * Math.max(0.5, (qP[1] ?? qP[0] + 2) - qP[0]), REBOND) : 0;
          return <ellipse key={i} cx={x + (Math.floor(i / 4) % 2 ? 40 : 0)} cy={y - (1 - k) * 90} rx={43} ry={31} fill={i % 3 ? C.lilas : C.blanc} opacity={borne(k * 2)} />; })}
        <rect x={90} y={sol} width={900} height={8} rx={4} fill={rgba(C.encre, 0.28)} />
      </Toile>
      <div style={{ position: "absolute", left: 110, width: 380, top: 300, textAlign: "center", ...petit(36, C.blanc), fontWeight: 700, opacity: borne(ressort(t, a + 0.3, DOUX) * 2) * (1 - tombe * 0.5) }}>{tombe > 0.3 ? "" : s.g}</div>
      <div style={{ position: "absolute", left: 600, width: 420, top: 620, textAlign: "center", ...petit(38, C.blanc), fontWeight: 700, opacity: borne(ressort(t, qP[0], DOUX) * 2) }}>{s.d}</div>
    </Sortie>
  );
};

// ---------- tete : la tête de profil ; un point s'allume là où naît chaque lettre ----------
const Tete: Vue = ({ t, m, s, a, b }) => {
  const et = s.etapes as { ar: string; lieu: Lieu; l: string; q: string }[], qs = et.map((x) => inst(m, x.q)), i = Math.max(0, qs.filter((x) => t >= x).length - 1), e0 = ressort(t, a + 0.05, VIF);
  const x = et[i], e = ressort(t, i ? qs[i] : Math.min(qs[0], a + 0.3), REBOND);
  const lieux = [...new Set(et.map((y) => y.lieu))];
  return (
    <Sortie t={t} b={b}>
      <div style={{ position: "absolute", inset: 0, opacity: borne(e0 * 2), transform: `translateY(${(1 - e0) * 80}px)` }}>
        <TeteProfil x={-6} y={300} taille={690} temps={t} points={lieux.map((l) => ({ lieu: l, force: x.lieu === l ? borne(e) : 0, ondes: x.lieu === l && t > qs[i] ? 1 : 0 }))} />
      </div>
      <div key={i} style={{ position: "absolute", left: 610, width: 410, top: 372, height: 410, borderRadius: "205px 205px 44px 44px", backgroundColor: C.blanc, display: "flex", alignItems: "center", justifyContent: "center", fontFamily: P.arabe, fontSize: base(x.ar) < 2 ? 220 : 132, lineHeight: 1.25, color: C.encre, direction: "rtl", opacity: borne(e * 2), transform: `scale(${mix(0.72, 1, e)})`, paddingBottom: 24, boxSizing: "border-box" }}>{x.ar}</div>
      <div style={{ position: "absolute", left: 560, width: 510, top: 812, textAlign: "center", ...titre(tient(x.l, 460, 50, 0.52)), opacity: borne(e * 2) }}>{x.l}</div>
    </Sortie>
  );
};

// ---------- chaine : une lumière passe de personne en personne, jusqu'à la place vide ----------
const Chaine: Vue = ({ t, m, s, a, b }) => {
  const n = (s.n as number) ?? 7, sol = 900, l = 112, dx = 132, x0 = 540 - ((n - 1) * dx) / 2, q0 = inst(m, s.q), q1 = inst(m, s.qFin), qV = inst(m, s.qVous);
  // La lumière vient de hors de l'image : aucune arche ne représente le Prophète ﷺ ni un compagnon.
  const pos = mix(-1.6, n - 2, borne((t - q0) / Math.max(0.5, q1 - q0))) + ressort(t, qV, { vitesse: 9, amorti: 0.9 });
  return (
    <Sortie t={t} b={b}>
      {s.titre && <div style={{ position: "absolute", left: 56, right: 56, top: 300, textAlign: "center", ...titre(tient(s.titre, 940, 66, 0.5)), opacity: borne(ressort(t, a + 0.1, DOUX) * 2) }}>{s.titre}</div>}
      <Toile>
        <rect x={60} y={sol} width={960 * glisse(t, a, a + 0.5)} height={8} rx={4} fill={rgba(C.encre, 0.28)} />
        {Array.from({ length: n }, (_, i) => {
          const e = ressort(t, a + 0.08 + i * 0.05, REBOND), x = x0 + i * dx, vide = i === n - 1, pris = ressort(t, qV + 0.15, REBOND), h = 300 - (i % 2) * 26, recu = borne((pos - i + 0.35) * 3);
          return (
            <g key={i} opacity={borne(e * 2)} transform={`translate(0 ${(1 - e) * 140})`}>
              {vide && <path d={archeP(x, sol, l, h)} fill="none" stroke={C.blanc} strokeWidth={6} strokeDasharray="4 16" strokeLinecap="round" opacity={1 - pris} />}
              <path d={archeP(x, sol, l, h)} fill={vide ? C.blanc : melange(C.encre, C.lilas, recu)} opacity={vide ? pris : 1} />
              {i < n - 1 && <path d={`M ${x + l / 2 - 8} ${sol - 150} Q ${x + dx / 2} ${sol - 122} ${x + dx - l / 2 + 8} ${sol - 150}`} stroke={melange(C.encre, C.lilas, recu)} strokeWidth={15} strokeLinecap="round" fill="none" opacity={i === n - 2 ? 0.25 + 0.75 * pris : 1} />}
            </g>
          );
        })}
        <circle cx={x0 + pos * dx} cy={sol - 190 - 46 * Math.abs(Math.sin(pos * Math.PI))} r={26} fill={C.blanc} opacity={ressort(t, q0 - 0.1, VIF)} />
        <circle cx={x0 + pos * dx} cy={sol - 190 - 46 * Math.abs(Math.sin(pos * Math.PI))} r={46} fill={rgba(C.blanc, 0.22)} opacity={ressort(t, q0 - 0.1, VIF)} />
      </Toile>
      <div style={{ position: "absolute", left: x0 + (n - 1) * dx - 110, width: 220, top: sol + 22, textAlign: "center", ...titre(46), opacity: borne(ressort(t, qV + 0.2, VIF) * 2) }}>Vous</div>
    </Sortie>
  );
};

// ---------- silence : personne ne parle, trois arches se remplissent ----------
const Silence: Vue = ({ t, m, s, a, b }) => {
  const n = (s.n as number) ?? 3, pas = (s.pas as number) ?? 0.8, q0 = inst(m, s.q) + 0.15, l = 230, g = 56, x0 = 540 - ((n - 1) * (l + g)) / 2, sol = 940, i = Math.min(n, Math.max(0, Math.floor((t - q0) / pas) + 1));
  return (
    <Sortie t={t} b={b}>
      {s.titre && <div style={{ position: "absolute", left: 56, right: 56, top: 300, textAlign: "center", ...titre(tient(s.titre, 940, 72, 0.5)), opacity: borne(ressort(t, a + 0.1, DOUX) * 2) }}>{s.titre}</div>}
      <Toile>
        {Array.from({ length: n }, (_, k) => { const x = x0 + k * (l + g), f = borne((t - q0 - k * pas) / (pas * 0.9)), e = ressort(t, a + 0.1 + k * 0.08, VIF), h = 470;
          return <g key={k} opacity={borne(e * 2)}><path d={archeP(x, sol, l, h)} fill={C.blanc} opacity={0.18} /><g style={{ clipPath: `inset(${(1 - f) * 100}% 0 0 0)` } as React.CSSProperties}><path d={archeP(x, sol, l, h)} fill={k + 1 === i ? C.blanc : C.lilas} /></g></g>; })}
      </Toile>
      {Array.from({ length: n }, (_, k) => { const e = ressort(t, q0 + k * pas, REBOND); return <div key={k} style={{ position: "absolute", left: x0 + k * (l + g) - l / 2, width: l, top: sol - 330, textAlign: "center", ...titre(190, C.violet), opacity: borne(e * 2), transform: `scale(${mix(0.6, 1, e)})` }}>{k + 1}</div>; })}
    </Sortie>
  );
};

// ---------- part : une heure, minute par minute ; ce qui est à lui reste allumé ----------
const Part: Vue = ({ t, m, s, a, b }) => {
  const N = (s.total as number) ?? 60, et = s.etapes as { v: number; l: string; q: string }[], qs = et.map((x) => inst(m, x.q)), i = Math.max(0, qs.filter((x) => t >= x).length - 1), col = 12, px = 78, py = 92, x0 = 540 - ((col - 1) * px) / 2, y0 = 420;
  return (
    <Sortie t={t} b={b}>
      {s.titre && <div style={{ position: "absolute", left: 56, right: 56, top: 288, textAlign: "center", ...titre(tient(s.titre, 940, 56, 0.5)), opacity: borne(ressort(t, a + 0.08, DOUX) * 2) }}>{s.titre}</div>}
      <Toile>
        {Array.from({ length: N }, (_, k) => {
          const x = x0 + (k % col) * px, y = y0 + Math.floor(k / col) * py, e = ressort(t, a + 0.06 + k * 0.006, DOUX);
          // Les minutes s'éteignent une par une, de la dernière à la première.
          const v = et.reduce((n, y2, j) => { const de = j ? et[j - 1].v : 0, vers = y2.v, r = Math.abs(vers - de) ? Math.min(0.9, Math.abs(vers - de) * 0.02) : 0; if (t < qs[j]) return n; return mix(n, vers, r ? glisse(t, qs[j], qs[j] + r) : 1); }, 0), on = borne(v - k);
          return <g key={k}><path d={archeP(x, y + 36, 52, 70)} fill={C.blanc} opacity={0.16 * e} /><path d={archeP(x, y + 36, 52, 70)} fill={C.blanc} opacity={on * e} /></g>;
        })}
      </Toile>
      <div key={i} style={{ position: "absolute", left: 40, right: 40, top: 888, textAlign: "center", ...titre(tient(et[i].l, 940, 66, 0.52)), opacity: borne(ressort(t, qs[i], VIF) * 2), transform: `scale(${mix(0.9, 1, ressort(t, qs[i], REBOND))})` }}>{et[i].l}</div>
    </Sortie>
  );
};

// ---------- route : une voiture fait l'aller et le retour, le compteur tourne ----------
const Route: Vue = ({ t, m, s, a, b }) => {
  const [q1, q2, q3, q4] = (s.q as string[]).map((x) => inst(m, x)), sol = 900;
  const p = glisse(t, q1, q1 + 1) + glisse(t, q2, q2 + 1) + 4 * borne((t - q3) / Math.max(0.6, q4 - q3)), u = p % 2, x = mix(290, 800, u <= 1 ? u : 2 - u), retour = u > 1, e = ressort(t, a + 0.08, VIF), h = Math.min(6, Math.floor(p + 0.02)), tr = Math.sin(t * 30) * (p > 0.01 && p < 5.99 ? 2 : 0);
  return (
    <Sortie t={t} b={b}>
      <div style={{ position: "absolute", left: 0, right: 0, top: 300, textAlign: "center", opacity: borne(e * 2) }}>
        <span style={{ display: "inline-block", padding: "6px 54px 20px", borderRadius: 60, backgroundColor: C.blanc, ...titre(200, C.violet), lineHeight: 1 }}>{h} h</span>
        <div style={{ ...petit(42, C.blanc), fontWeight: 700, marginTop: 14 }}>{s.legende ?? "de route"}</div>
      </div>
      <Toile>
        <rect x={60} y={sol} width={960} height={10} rx={5} fill={rgba(C.encre, 0.34)} />
        {Array.from({ length: 9 }, (_, i) => <rect key={i} x={90 + i * 108} y={sol + 34} width={54} height={8} rx={4} fill={rgba(C.blanc, 0.35)} />)}
        <g opacity={borne(e * 2)}>
          <path d={`M 84 ${sol} L 84 ${sol - 130} L 160 ${sol - 196} L 236 ${sol - 130} L 236 ${sol} Z`} fill={C.lilas} />
          <path d={archeP(160, sol, 52, 82)} fill={C.violet} />
          <path d={archeP(936, sol, 150, 214)} fill={C.encre} /><path d={archeP(936, sol, 52, 92)} fill={C.blanc} />
        </g>
        <g transform={`translate(${x} ${sol - 4 + tr}) scale(${retour ? -1 : 1} 1)`} opacity={borne(e * 2)}>
          <path d="M -84 -22 L -84 -52 Q -82 -62 -70 -64 L -44 -66 L -20 -98 Q -14 -104 -4 -104 L 32 -104 Q 42 -104 48 -96 L 66 -68 L 78 -62 Q 88 -58 88 -48 L 88 -22 Z" fill={C.blanc} />
          <path d="M -30 -68 L -12 -92 L 8 -92 L 8 -68 Z M 18 -68 L 18 -92 L 34 -92 L 50 -68 Z" fill={C.violet} />
          <circle cx={-46} cy={-20} r={21} fill={C.encre} /><circle cx={52} cy={-20} r={21} fill={C.encre} /><circle cx={-46} cy={-20} r={8} fill={C.lilas} /><circle cx={52} cy={-20} r={8} fill={C.lilas} />
        </g>
      </Toile>
    </Sortie>
  );
};

// ---------- nage : l'un nage, l'autre regarde du bord ----------
const Nage: Vue = ({ t, m, s, a, b }) => {
  const e = ressort(t, a + 0.05, VIF), q = inst(m, s.q), k = ressort(t, q, REBOND), vague = (y: number, ph: number, h: number) => `M -40 ${y} ${Array.from({ length: 15 }, (_, i) => `Q ${i * 84 + 2} ${y + (i % 2 ? h : -h) + Math.sin(t * 2.2 + i + ph) * 7} ${i * 84 + 44} ${y}`).join(" ")} L 1180 1000 L -40 1000 Z`;
  const nx = 300 + Math.sin(t * 0.7) * 60 + (t - a) * 22, br = t * 3.4;
  return (
    <Sortie t={t} b={b}>
      <div style={{ position: "absolute", inset: 0, clipPath: "inset(280px 56px 926px 56px round 48px)", opacity: borne(e * 2) }}>
        <svg style={{ position: "absolute", left: 0, top: 0 }} width={1080} height={1920}>
          <rect x={0} y={270} width={1080} height={740} fill={melange(C.violet, C.blanc, 0.24)} />
          <circle cx={250} cy={420} r={62} fill={C.blanc} />
          <path d={`M 700 1000 L 700 726 Q 700 700 728 700 L 1080 700 L 1080 1000 Z`} fill={C.encre} />
          <g transform={`translate(${860} 700) rotate(${-9 * k})`}><path d={archeP(0, 4, 150, 262)} fill={C.lilas} /><path d={`M -58 -150 Q -${104 + 30 * k} -${150 - 40 * k} -${116 + 34 * k} -${96 - 60 * k}`} stroke={C.lilas} strokeWidth={24} strokeLinecap="round" fill="none" /></g>
          <path d={vague(770, 0, 26)} fill={melange(C.violet, PROFOND, 0.35)} opacity={0.9} style={{ clipPath: "polygon(0 0, 700px 0, 700px 1920px, 0 1920px)" }} />
          <g transform={`translate(${Math.min(560, nx)} ${806 + Math.sin(t * 3) * 9}) rotate(-62)`}>
            <path d={archeP(0, 60, 104, 208)} fill={C.encre} />
            <path d={`M 30 -84 Q ${74 + 30 * Math.cos(br)} ${-120 + 60 * Math.sin(br)} ${66 + 66 * Math.cos(br)} ${-96 + 96 * Math.sin(br)}`} stroke={C.encre} strokeWidth={24} strokeLinecap="round" fill="none" />
          </g>
          <path d={vague(850, 2, 30)} fill={PROFOND} style={{ clipPath: "polygon(0 0, 700px 0, 700px 1920px, 0 1920px)" }} />
        </svg>
      </div>
    </Sortie>
  );
};

// ---------- ecranClasse : quatre petites fenêtres, une enseignante, une lettre ----------
const EcranClasse: Vue = ({ t, m, s, a, b }) => {
  const n = (s.n as number) ?? 4, qs = (s.q as string[]).map((x) => inst(m, x)), actif = qs.filter((q) => t >= q).length - 1, ordre = (s.ordre as number[]) ?? [1, 3, 0, 2, 2, 2], ql = s.lettre ? inst(m, s.lettre) : Infinity, e = ressort(t, a + 0.04, VIF), kl = ressort(t, ql, REBOND);
  return (
    <Sortie t={t} b={b}>
      <div style={{ position: "absolute", left: 60, top: 286, width: 960, height: 690, borderRadius: 54, backgroundColor: C.encre, opacity: borne(e * 2), transform: `translateY(${(1 - e) * 120}px) scale(${mix(0.92, 1, e)})` }}>
        <svg style={{ position: "absolute", inset: 0 }} width={960} height={690}>
          <rect x={26} y={26} width={448} height={638} rx={34} fill={melange(C.violet, C.encre, 0.25)} />
          <path d={archeP(250, 664, 230, mix(430, 330, kl))} fill={C.lilas} />
          {kl > 0.01 && <g opacity={borne(kl * 2)} transform={`translate(250 170) scale(${mix(0.6, 1, kl)})`}><rect x={-120} y={-112} width={240} height={224} rx={34} fill={C.blanc} /><text x={0} y={36} textAnchor="middle" fontFamily={P.arabe} fontSize={150} fill={C.encre}>ب</text></g>}
          {Array.from({ length: n }, (_, i) => {
            const x = 498 + (i % 2) * 226, y = 26 + Math.floor(i / 2) * 326, parle = actif >= 0 && ordre[actif % ordre.length] === i, k = parle ? ressort(t, qs[actif], REBOND) : 0;
            return (
              <g key={i}>
                <rect x={x} y={y} width={210} height={312} rx={30} fill={melange(C.violet, C.encre, parle ? 0.1 : 0.45)} />
                {parle && <rect x={x + 4} y={y + 4} width={202} height={304} rx={27} fill="none" stroke={C.blanc} strokeWidth={8} opacity={borne(k)} />}
                <path d={archeP(x + 105, y + 312, 112, 168 + k * 22 + Math.sin(t * 1.7 + i) * 3)} fill={parle ? C.blanc : melange(C.lilas, C.violet, 0.5)} />
              </g>
            );
          })}
        </svg>
      </div>
    </Sortie>
  );
};

// ---------- telephone : ce que l'application écrit vraiment (mots de assets/i18n) ----------
const Notifs: Vue = ({ t, m, s, a, b }) => {
  const L = s.notes as { t: string; s?: string; q: string }[], e = ressort(t, a + 0.02, { vitesse: 12, amorti: 0.85 }), so = glisse(t, b - 0.12, b + 0.22), w = 860, k = w / 412;
  return (
    <div style={{ position: "absolute", inset: 0, clipPath: `inset(272px ${540 - w / 2}px ${1920 - 988}px ${540 - w / 2}px round 44px)` }}>
      <Telephone largeur={w} x={540} y={272 + 8 * k + (866 * k) / 2 + (1 - e + so) * 900} entree={false} derive={false}>
        <div style={{ position: "absolute", inset: 0, backgroundColor: "#F1EFF4", color: C.encre, fontFamily: P.texte }}>
          <div style={{ position: "absolute", left: 20, top: 58, fontFamily: P.titre, fontWeight: 700, fontSize: 24, letterSpacing: -0.5 }}>{s.titre ?? "Notifications"}</div>
          {L.map((x, i) => { const c = ressort(t, inst(m, x.q), REBOND), h = L.length > 2 ? 72 : 96;
            return (
              <div key={i} style={{ position: "absolute", left: 16, top: 102 + i * (h + 12), width: 358, minHeight: h, boxSizing: "border-box", borderRadius: 22, backgroundColor: C.blanc, padding: "14px 16px 14px 62px", opacity: borne(c * 2), transform: `translateY(${(1 - c) * 34}px) scale(${mix(0.93, 1, c)})`, boxShadow: `inset 0 0 0 1.5px ${rgba(C.violet, 0.9 * (1 - glisse(t, inst(m, x.q) + 0.5, inst(m, x.q) + 1.1)))}` }}>
                <div style={{ position: "absolute", left: 16, top: 16, width: 32, height: 36, borderRadius: "16px 16px 5px 5px", backgroundColor: C.violet }} />
                <div style={{ fontWeight: 700, fontSize: 15.5, lineHeight: 1.3 }}>{x.t}</div>
                {x.s && <div style={{ fontWeight: 500, fontSize: 13, lineHeight: 1.35, color: C.doux, marginTop: 3 }}>{x.s}</div>}
              </div>
            ); })}
        </div>
      </Telephone>
    </div>
  );
};

export const VUES: Record<string, Vue> = { citation: Citation, liste: Liste, duel: Duel, nombre: Nombre, lettre: Lettre, semaine: Semaine, mois: Mois, scene: SceneF, classe: Classe, chemin: Chemin, mot: MotJeu, pierres: Pierres, telephone: Notifs, tete: Tete, chaine: Chaine, silence: Silence, part: Part, route: Route, nage: Nage, ecranClasse: EcranClasse };

/** Les sons d'une image : un par événement, jamais deux dans le même tiers de seconde. */
export const sonsDe = (s: Spec, m: Moteur): { nom: NomBruit; a: number; plus?: number }[] => {
  const q = (x: string, d = 0) => inst(m, x, d), pose = ["pose-1", "pose-2", "pose-3"] as const, tic = ["tic-1", "tic-2", "tic-3", "tic-4"] as const;
  switch (s.type) {
    case "citation": return [{ nom: "page-1", a: s.q ? q(s.q) : m.debutPlan(s.de) + 0.45, plus: -3 }];
    case "liste": return s.items.map((x: any, i: number) => ({ nom: pose[i % 3], a: q(x.q) }));
    case "duel": return [{ nom: "pose-1", a: q(s.g.q) }, { nom: "pose-2", a: q(s.d.q) }, ...(s.gagne ? [{ nom: "tic-4" as const, a: q(s.gagne.q, 0.12) }] : [])];
    case "nombre": return s.etapes.map((x: any, i: number) => ({ nom: i ? "tic-3" : "pose-1", a: q(x.q, i ? 0.7 : 0) }));
    case "lettre": return s.etapes.map((x: any, i: number) => ({ nom: tic[i % 4], a: i ? q(x.q) : m.debutPlan(s.de) + 0.1 }));
    case "semaine": return (s.q as string[]).map((x, i) => ({ nom: tic[i % 4], a: q(x) }));
    case "mois": return [{ nom: "compteur", a: q(s.q), plus: -3 }];
    case "scene": return s.pieces.filter((x: any) => x.q).map((x: any, i: number) => ({ nom: pose[i % 3], a: q(x.q), plus: -2 }));
    case "classe": return s.qTimide ? [{ nom: "tic-4", a: q(s.qTimide) }] : [];
    case "chemin": return s.etapes.map((x: any, i: number) => ({ nom: tic[i % 4], a: q(x.q) }));
    case "mot": return s.lignes.map((x: any, i: number) => ({ nom: pose[i % 3], a: q(x.q), plus: -1 }));
    case "pierres": return [{ nom: "frappe", a: q(s.qTombe, 0.35), plus: -2 }, { nom: "compteur", a: q(s.qPierres[0]), plus: -4 }];
    case "chaine": return [{ nom: "lumiere", a: q(s.qVous, 0.1) }];
    case "silence": return Array.from({ length: s.n ?? 3 }, (_, i) => ({ nom: tic[i % 4], a: q(s.q, 0.15 + i * (s.pas ?? 0.8)), plus: 2 }));
    case "part": return s.etapes.map((x: any, i: number) => ({ nom: i ? "compteur" : "pose-1", a: q(x.q), plus: i ? -4 : 0 }));
    case "route": return [];
    case "nage": return [];
    case "ecranClasse": return (s.q as string[]).slice(0, 4).map((x, i) => ({ nom: tic[i % 4], a: q(x) }));
    case "tete": return s.etapes.map((x: any, i: number) => ({ nom: tic[i % 4], a: q(x.q) }));
    case "telephone": return s.notes.map((x: any) => ({ nom: "bulle-3", a: q(x.q) }));
    default: return [];
  }
};
