// Les pages pour la classe, une par une : le Coran aux grands mots, « Apprendre à lire » (lettres, voyelles, lire dans le Coran), les ablutions, la prière, les invocations ; trois tailles, deux dessins, avec et
// sans la lecture, deux langues. Chaque mot du Coran y est, dans l'ordre, au signe près ; chaque verset est fermé par son numéro ; une page finit avec un verset, ou à un signe d'arrêt du Moushaf ; toutes les
// lignes vont du même bord au même bord ; rien ne se touche, rien ne sort de la page ; une page n'a que les mots de sa langue.      node essais/classe.js <adresse>
const { chromium } = require("playwright"), fs = require("fs"), path = require("path"), dc = path.join(__dirname, "../../supports-classe");
(async () => {
  const b = await chromium.launch(); let n = 0; const dit = (oui, t) => { console.log(oui ? "  oui " : "  NON ", t); if (!oui) n++; };
  const p = await (await b.newContext({ viewport: { width: 1000, height: 1700 } })).newPage(); p.on("pageerror", (e) => { n++; console.log("ERREUR", e.message.slice(0, 300)); }); await p.goto(process.argv[2]); await p.waitForFunction(() => window.__classe);
  const R = await p.evaluate((MARQUES) => {
    const L = window.__classe, D = window.__DONNEES, z = document.createElement("div"), F = [], B = {}, faute = (ou, t) => { if (F.length < 400) F.push(`${ou} : ${t}`); }; z.style.cssText = "position:fixed;left:0;top:0;width:1000px"; document.body.append(z);
    const toile = document.createElement("canvas").getContext("2d"), vus = new Map(), chiffre = (t) => Number([...t].map((x) => "٠١٢٣٤٥٦٧٨٩".indexOf(x)).join(""));
    /** L'encre d'un texte, de part et d'autre de son milieu et de sa ligne, en cadratins : mesurée ici, sans rien demander à la page. */
    const encre = (t, f, g) => { const k = `${f} ${g} ${t}`; if (!vus.has(k)) { const S = f.includes("DM Sans") ? 14 : 200; toile.font = `${g} ${S}px ${f}`; toile.textAlign = "center"; toile.direction = /[\u0600-\u06ff]/.test(t) ? "rtl" : "ltr"; const m = toile.measureText(t); vus.set(k, [-m.actualBoundingBoxLeft / S, -m.actualBoundingBoxAscent / S, m.actualBoundingBoxRight / S, m.actualBoundingBoxDescent / S]); } return vus.get(k); };
    /** Une page dessinée : ses textes, chacun avec sa boîte d'encre. */
    const lire = () => {
      z.textContent = ""; const f = L.dessiner(1000, 1700); z.append(f); const svg = f.querySelector("svg"), T = [...svg.querySelectorAll("text")].filter((x) => !x.closest("[data-dessin]")).map((x) => {
        const f = x.getAttribute("font-family"), em = Number(x.getAttribute("font-size")), [a, h, c, d] = encre(x.textContent, f, x.getAttribute("font-weight") ?? 400); const m = svg.getScreenCTM().inverse().multiply(x.getScreenCTM()), X = Number(x.getAttribute("x")) + m.e, Y = Number(x.getAttribute("y")) + m.f;
        return { t: x.textContent, mot: x.dataset.mot, traits: x.dataset.traits, arabe: f === "UthmanicHafs", em, X, Y, b: [X + a * em, Y + h * em, X + c * em, Y + d * em] };
      }); // Une lettre écrite en deux morceaux (le yâ et sa kasra) compte une fois.
      const U = []; for (const x of T) if (!U.some((y) => y.t === x.t && Math.abs(y.X - x.X) < 0.5 && Math.abs(y.Y - x.Y) < 0.2 * x.em)) U.push(x); return { svg, T: U, ronds: [...svg.querySelectorAll('circle[fill="none"]')].map((x) => ["cx", "cy", "r"].map((k) => Number(x.getAttribute(k)))) };
    };
    /** Rien ne sort de la page, rien ne se touche. Deux lignes qui se suivent peuvent se frôler d'un cheveu : leurs signes ne tombent pas au même endroit. */
    const propre = (ou, { T, ronds }) => {
      for (const x of T) if (x.b[0] < 22 || x.b[2] > 978 || x.b[1] < 4 || x.b[3] > 1692) faute(ou, `« ${x.t} » sort de la page (${x.b.map(Math.round).join(" ")})`);
      const O = [...T.map((x) => ({ n: x.t, b: x.b })), ...ronds.map(([x, y, r]) => ({ n: "un rond", rond: true, b: [x - r, y - r, x + r, y + r] }))]; for (let i = 0; i < O.length; i++) for (let j = 0; j < i; j++) { const A = O[i], C = O[j]; if (A.rond && C.rond) continue; const chiffres = (a, c) => a.rond && /^[٠-٩]+$/.test(c.n); if (chiffres(A, C) || chiffres(C, A)) continue; const dx = Math.min(A.b[2], C.b[2]) - Math.max(A.b[0], C.b[0]), dy = Math.min(A.b[3], C.b[3]) - Math.max(A.b[1], C.b[1]); if (dx > 3 && dy > 9) faute(ou, `« ${A.n} » touche « ${C.n} » (${Math.round(dx)} × ${Math.round(dy)})`); }
    };
    /** Les lignes d'écriture : les mots posés à la même hauteur. Chacune touche les deux bords ; un mot seul est au milieu. */
    const lignes = ({ T, ronds }) => { const M = new Map(); for (const x of T) if (x.mot) { const k = Math.round(x.Y); if (!M.has(k)) M.set(k, []); M.get(k).push(x); } return [...M].sort((a, c) => a[0] - c[0]).map(([y, X]) => { X.sort((a, c) => c.X - a.X); const r = ronds.filter(([, cy, r]) => Math.abs(cy - (y - 0.28 * X[0].em)) < 2 && r > 0.4 * X[0].em); return { y, X, r, g: Math.min(...X.map((x) => x.b[0]), ...r.map(([x, , r]) => x - r)), d: Math.max(...X.map((x) => x.b[2])) }; }); };
    const pleines = (ou, N, g, d) => { for (const l of N) { if (l.X.length === 1 && !(l.r.length > 1)) { if (Math.abs((l.g + l.d) / 2 - (g + d) / 2) > 12) faute(ou, `« ${l.X[0].mot} », seul, n'est pas au milieu`); continue; } if (Math.abs(l.d - d) > 3 || Math.abs(l.g - g) > 6) faute(ou, `la ligne « ${l.X.map((x) => x.mot).join(" ")} » va de ${l.d.toFixed(0)} à ${l.g.toFixed(0)}, au lieu de ${d} à ${g}`); } };

    // ───────── Le Coran aux grands mots ─────────
    for (const age of ["enfants", "adolescents", "adultes"]) {
      L.genre = "coran"; L.age = age; let mots = [], attendu = D.coran.flatMap((s) => s.v.flatMap((v, k) => v.split(" ").map((m, i, X) => ({ m, s: s.s, v: k + 1, fin: i === X.length - 1 })))), au = 0, traits = 0, lig = 0, min = 1e9, max = 0;
      for (L.i = 0; L.i < L.total; L.i++) {
        const ou = `Coran ${age} page ${L.i + 1}`, P = lire(), N = lignes(P), S = D.coran.find((x) => x.s === L.T.P[L.i][0]), debut = L.T.debuts[S.s] === L.i + 1; propre(ou, P); pleines(ou, N, 50, 950); if (debut && S.basmala) { if (N[0].X.map((x) => x.mot).join(" ") !== S.basmala) faute(ou, "la basmala n'est pas la bonne"); N.shift(); } lig += N.length; min = Math.min(min, N.length); max = Math.max(max, N.length);
        for (const l of N) for (const x of l.X) { const a = attendu[au++]; if (!a || a.m !== x.mot || a.s !== S.s) { faute(ou, `« ${x.mot} » au lieu de « ${a?.m} »`); return { F }; } if (x.t.replaceAll("\u0640", "") !== a.m.replaceAll("\u0640", "")) faute(ou, `« ${x.t} » n'est pas « ${a.m} »`); if (x.traits) { traits++; if (/لل[َُِّٰ]*ه/.test(a.m)) faute(ou, "un trait dans le nom d'Allah"); } if (a.fin) { const r = l.r.filter(([cx]) => cx < x.X).sort((q, w) => w[0] - q[0])[0], num = r && P.T.find((q) => /^[٠-٩]+$/.test(q.t) && Math.hypot((q.b[0] + q.b[2]) / 2 - r[0], (q.b[1] + q.b[3]) / 2 - r[1]) < 4); if (!num || chiffre(num.t) !== a.v) faute(ou, `le verset ${a.v} n'est pas fermé par son numéro`); } }
        const der = attendu[au - 1]; if (!der.fin && !/[ۖۗۚ]/.test(der.m)) faute(ou, `elle finit au milieu du verset ${der.v}, sans signe d'arrêt`); if (der.s === 107 && der.v === 4 && der.fin) faute(ou, "elle finit sur 107:4");
        const num = P.T.find((x) => /^[٠-٩]+$/.test(x.t) && x.Y > 1600); if (!num || chiffre(num.t) !== L.i + 1) faute(ou, "pas le bon numéro de page"); if (Boolean(P.T.find((x) => x.t.startsWith("Un trait plus long"))) !== (L.i === 0)) faute(ou, "la phrase sur les traits n'est pas à sa place");
      }
      if (au !== attendu.length) faute(`Coran ${age}`, `il manque ${attendu.length - au} mots`); B[`Coran ${age}`] = `${L.total} pages, ${lig} lignes, de ${min} à ${max} par page, ${au} mots, ${traits} allongés`; mots = attendu = null;
    }

    // ───────── Apprendre à lire ─────────
    for (const age of ["enfants", "adolescents", "adultes"]) {
      let suite = 1; for (const genre of ["lettres", "voyelles", "lecture"]) {
        L.genre = genre; L.age = age; if (L.premier !== suite) faute(`${genre} ${age}`, "les pages ne se suivent pas d'une partie à l'autre"); suite += L.total; let phrases = 0, vues = [], seuls = 0;
        for (L.i = 0; L.i < L.total; L.i++) {
          const [q, a, fin] = L.PL.P[L.i], u = L.unites.find((x) => x.s === q), ou = `${genre} ${age} page ${L.i + 1} (${u.code}, ${a} à ${fin})`, P = lire(), N = lignes(P); propre(ou, P); vues.push(...u.lignes.slice(a - 1, fin)); const num = P.T.find((x) => /^[٠-٩]+$/.test(x.t) && x.Y > 1600); if (!num || chiffre(num.t) !== L.premier + L.i) faute(ou, "pas le bon numéro de page");
          if (u.code === "A") { if (P.T.filter((x) => x.arabe && x.Y < 1600).length < 112) faute(ou, "il manque une lettre, ou une forme"); continue; }
          pleines(ou, N, genre === "lecture" ? 50 : 72, genre === "lecture" ? 868 : 844);
          // Chaque ligne est là, avec son numéro ; ce qui n'est pas un verset se lit de droite à gauche, un par un.
          for (let k = a; k <= fin; k++) if (!P.T.some((x) => x.t === String(k))) faute(ou, `le numéro de la ligne ${k} manque`); let j = 0; const V = Object.keys(u.phrases ?? {}).map(Number).filter((k) => k >= a && k <= fin);
          for (const k of V) { const M = u.lignes[k - 1].split(" ").map((x) => x.slice(1)), dites = []; let r = []; phrases++; while (dites.length < M.length && j < N.length) { dites.push(...N[j].X.map((x) => x.mot)); r = N[j].r; if (N[j].X.length === 1) seuls++; j++; } if (dites.join(" ") !== M.join(" ")) faute(ou, `ligne ${k} : « ${dites.join(" ")} »`); const v = genre === "lecture" && q >= 5 ? Number(u.phrases[k].split(":")[1]) : 0, num = r.length ? P.T.find((x) => /^[٠-٩]+$/.test(x.t) && Math.hypot((x.b[0] + x.b[2]) / 2 - r[0][0], (x.b[1] + x.b[3]) / 2 - r[0][1]) < 4) : null; if ((num ? chiffre(num.t) : 0) !== v) faute(ou, `ligne ${k} : pas le bon numéro de verset`); }
          const W = u.lignes.slice(a - 1, fin).flatMap((l, k) => (V.includes(a + k) ? [] : l.split(" "))).map((x) => (x[0] === "=" ? x.slice(1) : x[0] === "۝" ? null : x)).filter(Boolean), S = P.T.filter((x) => x.arabe && !x.mot && x.Y > 170 && !/^[٠-٩]+$/.test(x.t) && x.t !== u.regle); if (S.map((x) => x.t).sort().join(" ") !== W.sort().join(" ")) faute(ou, `il manque un mot, ou une lettre (${S.length} au lieu de ${W.length})`);
          const E = Object.keys(genre === "lecture" ? MARQUES : {}).filter((k) => { const [s, l] = k.split(":").map(Number); return s === q && l >= a && l <= fin; }).length, vus = P.svg.querySelectorAll('rect[fill="var(--p-regle)"]').length; if ((E > 0) !== (vus > 0) || vus < E) faute(ou, `${vus} endroits surlignés, pour ${E} lignes`);
          if (u.passages) { const C = V.map((k) => u.phrases[k].split(":").map(Number)); if (C.some((x, i) => i && (x[0] !== C[i - 1][0] || x[1] !== C[i - 1][1] + 1))) faute(ou, "le passage n'est pas d'un seul tenant"); }
        }
        if (vues.join("/") !== L.unites.flatMap((u) => u.lignes).join("/")) faute(`${genre} ${age}`, "une ligne manque, ou n'est pas à sa place"); B[`${genre} ${age}`] = `${L.total} pages, ${vues.length} lignes, ${phrases} versets ou phrases entières, ${seuls} rangées d'un seul mot`;
      }
    }

    // ───────── Les livres illustrés ─────────
    const AILLEURS = { fr: /\b(the|your|and|then|say|with|left|right|once|times|not|by)\b/i, en: /[éèêëàùçœ«»]|\b(les?|la|puis|une|et|dit|droit|gauche|fois|des|du|avec|sur|pas)\b/i }, net = (t) => t.replace(/[\s\u00a0]+/g, " ").trim(); let dessins = 0, petit = 1e9;
    for (const langue of ["fr", "en"]) for (const genre of ["ablutions", "priere", "invocations"]) for (const age of ["enfants", "adolescents", "adultes"]) for (const femme of [false, true]) for (const dire of [false, true]) {
      L.genre = genre; L.age = age; L.femme = femme; L.lecture[age] = dire; L.langue = langue; const I = L.C.illustres, X = langue === "en" ? I.en : I;
      for (L.i = 0; L.i < L.total; L.i++) {
        const P0 = L.PI[L.i], ou = `${langue} ${genre} ${age}${femme ? " femme" : ""}${dire ? " avec lecture" : ""} page ${L.i + 1}`, P = lire(), M = I.paroles[P0.parole]; dessins++; propre(ou, P); const N = lignes(P), serre = (t) => net(t).replace(/ ?ﷺ ?/g, "ﷺ"), tout = serre(P.T.filter((x) => !x.arabe).map((x) => x.t).join(" ")), a = (t) => tout.includes(serre(t));
        const autre = tout.replace(M ? net(M.lit) : "\u0000", "").replace(P0.noteLit ? net(P0.noteLit) : "\u0000", "").match(AILLEURS[langue]); if (autre) faute(ou, `un mot de l'autre langue, « ${autre[0]} »`);
        if (![P0.geste, P0.passage].filter(Boolean).every(a) || !a(genre === "invocations" ? P0.geste : P0.moment)) faute(ou, `une phrase n'est pas la bonne : ${tout.slice(0, 120)}`); if (M) { const s = langue === "en" ? X.paroles[P0.parole].sens : M.fr; if (a(M.lit) !== dire || a(s) !== dire) faute(ou, "la lecture, ou le sens, n'est pas à sa place"); }
        const dite = N.map((l) => l.X.map((x) => x.mot).join(" ")), veut = [P0.passage ? I.paroles.takbir.ar : "", ...(M ? M.lignes[age][1] : []), P0.noteAr ?? ""].filter(Boolean); if (dite.join(" / ") !== veut.join(" / ")) faute(ou, `la parole « ${dite.join(" / ")} »`); if (M && M.lignes[age][1].join(" ") !== M.ar.replaceAll("،", "")) faute(ou, "la parole n'est pas entière");
        if (M) pleines(ou, N.slice(P0.passage ? 1 : 0, P0.noteAr ? -1 : undefined), 50, 950); if (P0.note && !a(P0.note)) faute(ou, "la note manque");
        const d = P.svg.querySelector("[data-dessin]"); if (!["unites"].includes(P0.dessin)) { if (!d) faute(ou, "pas de dessin"); else if (P0.dessin !== "ordre") { const h = Number(d.closest("g[clip-path]").previousElementSibling.previousElementSibling.dataset.r.split(" ")[3]); petit = Math.min(petit, h); if (h < 270) faute(ou, `le dessin est trop petit (${Math.round(h)})`); } }
      }
    }
    L.langue = "fr"; L.femme = false; B["pages illustrées"] = `${dessins}, le plus petit dessin haut de ${Math.round(petit)}`; z.remove(); return { F, B };
  }, JSON.parse(fs.readFileSync(path.join(dc, "livres/marques.json"), "utf8")).lecture);
  for (const [k, v] of Object.entries(R.B ?? {})) console.log("      ", k, ":", v); dit(!R.F.length, `chaque page : le texte entier, des lignes pleines, rien ne se touche${R.F.length ? ` ; ${R.F.length} fautes` : ""}`); const par = {}; for (const f of R.F) { const k = f.replace(/^[^:]*page \d+[^:]* : |^[^:]* : /, "").replace(/«[^»]*»|\d+/g, "…"); (par[k] ??= []).push(f); } for (const [k, v] of Object.entries(par).sort((a, b) => b[1].length - a[1].length)) console.log(`      ${v.length} × ${k}\n         ${v.slice(0, 3).join("\n         ")}`);
  console.log(n ? `${n} DÉFAUT(S)` : "TOUT PASSE"); await b.close(); process.exit(n ? 1 : 0);
})().catch((e) => { console.log("ECHEC", e.message.slice(0, 900)); process.exit(1); });
