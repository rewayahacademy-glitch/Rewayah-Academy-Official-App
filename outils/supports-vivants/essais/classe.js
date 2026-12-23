// Les pages pour la classe : chaque page des trois tailles (le Coran, les lettres, les voyelles, les ablutions, la prière, les invocations), sur sept écrans. Rien n'est coupé, rien ne se touche, et chaque
// verset du Coran s'y trouve entier, dans l'ordre. Une page finit avec un verset, ou à un signe de pause du mushaf, jamais ailleurs. Les pages illustrées
// (deux versions du dessin, avec et sans la lecture) sont la même image sur tous les écrans : mêmes lignes, un dessin assez grand, rien ne dépasse. Dans les voyelles, une phrase entière du Coran est d'un trait
// sur son fond ; des mots sont écartés, pour se lire un par un.      node essais/classe.js <adresse>
const { chromium } = require("playwright"); const BOITES = JSON.parse(require("fs").readFileSync(require("path").join(__dirname, "../../supports-classe/points.json"), "utf8")).boites; const ECRANS = [[320, 568], [360, 640], [390, 844], [844, 390], [768, 1024], [1280, 800], [1920, 1080]];
const MEMES = {}; (async () => {
  const b = await chromium.launch(); let n = 0; const dit = (oui, t) => { console.log(oui ? "  oui " : "  NON ", t); if (!oui) n++; };
  for (const [l, h] of ECRANS) {
    const p = await (await b.newContext({ viewport: { width: l, height: h } })).newPage(); p.on("pageerror", (e) => { n++; console.log("ERREUR", e.message.slice(0, 300)); }); await p.goto(process.argv[2]); await p.waitForFunction(() => window.__classe); await p.evaluate(() => document.fonts.load("40px UthmanicHafs", "ب"));
    const R = await p.evaluate(([l, h, BOITES]) => {
      const L = window.__classe, z = document.createElement("div"); z.style.cssText = "position:fixed;left:0;top:0;visibility:hidden"; document.body.append(z); const H = h - 12, W = Math.min(l - 12, H * 0.75), hh = Math.min(H, W * 1.96), F = [], tailles = {}; let pages = 0, mots = 0, moins = 99, longues = 0, phrases = 0;
      for (const genre of ["coran", "lettres", "voyelles"]) for (const age of ["enfants", "adolescents", "adultes"]) {
        L.genre = genre; L.age = age; let suite = "", em = 0;
        if (genre === "coran") L.T.P.forEach(([s, lignes], k) => { const [v, , a] = lignes[lignes.length - 1].slice(-3), M = window.__DONNEES.coran.find((x) => x.s === s).v[v - 1].split(" "); if (a < M.length ? !/[ۖۗۚ]/.test(M[a - 1]) : s === 107 && v === 4) F.push(`${age} page ${k + 1} : elle finit là où l'on ne s'arrête pas (${s}:${v})`); });
        for (L.i = 0; L.i < L.total; L.i++) {
          z.textContent = ""; const f = L.dessiner(W, hh); z.append(f); pages++; const e = parseFloat(f.style.getPropertyValue("--e")); em = Math.max(em, e); if (genre === "coran" && age === "enfants" && f.querySelectorAll(".ligne-c").length > L.T.n) { longues++; moins = Math.min(moins, e); } const c = f.getBoundingClientRect(); let bas = 0;
          for (const g of f.querySelectorAll(".ligne-c")) { const E = [...g.querySelectorAll(":scope > span, :scope .lettre-ronde, :scope .ecrit")].filter((x) => !x.classList.contains("case-c") && !x.classList.contains("rang-c")).map((x) => x.getBoundingClientRect()).sort((a, b) => a.left - b.left); if (!E.length) continue; mots += E.length; const q = g.getBoundingClientRect(); if (q.top < bas - 1) F.push(`${genre} ${age} page ${L.i + 1} : deux lignes se couvrent`); bas = q.bottom; if (E[0].left < c.left + 1 || E[E.length - 1].right > c.right - 1) F.push(`${genre} ${age} page ${L.i + 1} : une ligne dépasse`); if (genre === "coran") for (let k = 1; k < E.length; k++) if (E[k].left < E[k - 1].right - 1) F.push(`${genre} ${age} page ${L.i + 1} : deux mots se touchent`); }
          if (genre !== "coran") {
            // Chaque lettre et chaque mot, avec sa vraie forme (points compris) : rien ne se touche, d'une ligne à l'autre non plus.
            const [q, a, fin] = L.PL.P[L.i], X = L.unites[q - 1].lignes.slice(a - 1, fin).flatMap((x, k) => (L.unites[q - 1].phrases?.[a + k] ? [`=${x.split(" ").map((m) => m.slice(1)).join(" ")}`] : x.split(" "))), S = [...f.querySelectorAll(".case-c svg")], N = [...f.querySelectorAll(".cartouche, .legende-c span, .rang-c, .reperes-c span, .pied-c .rosace-c")].map((x) => { const r = x.getBoundingClientRect(); return [r.left, r.top, r.right, r.bottom, x.className]; });
            if (X.length !== S.length) F.push(`${genre} ${age} page ${L.i + 1} : il manque une lettre`); suite += X.map((x) => (x[0] === "=" ? x.split(" ").map((m, k) => (k ? `=${m}` : m)).join(" ") : x)).join(" ") + " ";
            const E = S.map((x, k) => { const r = x.getBoundingClientRect(), v = x.viewBox.baseVal, s = (r.height / v.height) * 100, cx = r.left - (v.x / 100) * s, y = r.top - (v.y / 100) * s, B = BOITES[X[k]]; return [cx + B[0] * s, y + B[1] * s, cx + B[2] * s, y + B[3] * s, X[k]]; }), T = [...N, ...E];
            for (let i = N.length; i < T.length; i++) { const A = T[i]; if (A[0] < c.left + 2 || A[2] > c.right - 2 || A[1] < c.top || A[3] > c.bottom) F.push(`${genre} ${age} page ${L.i + 1} : ${A[4]} dépasse`); for (let j = 0; j < i; j++) { const B = T[j]; if (A[0] < B[2] - 0.5 && B[0] < A[2] - 0.5 && A[1] < B[3] - 0.5 && B[1] < A[3] - 0.5) F.push(`${genre} ${age} page ${L.i + 1} : ${A[4]} touche ${B[4]}`); } }
            // Une phrase entière du Coran est d'un trait, sur son fond, sans en sortir ; des mots sont assez écartés pour se lire un par un.
            if (genre === "voyelles") { let k = 0; for (const g of f.querySelectorAll(".ligne-c.lettres")) { const m = g.querySelectorAll(".case-c svg").length, M = E.slice(k, k + m); k += m; const r = parseFloat(getComputedStyle(g).paddingRight), b = g.getBoundingClientRect(); if (g.classList.contains("phrase-c")) { phrases++; if (m !== 1 || M[0][0] < b.left + 0.1 * e || M[0][2] > b.right - r - 0.1 * e) F.push(`${genre} ${age} page ${L.i + 1} : la phrase sort de son fond`); } else for (let j = 1; j < m; j++) if (/^=/.test(M[j][4]) && M[j - 1][0] - M[j][2] < 0.45 * e) F.push(`${genre} ${age} page ${L.i + 1} : ${M[j - 1][4]} et ${M[j][4]} sont trop près pour des mots`); } }
          }
          if (genre === "coran") for (const g of f.querySelectorAll(".ligne-c:not(.titre-c):not(.basmala)")) for (const x of g.querySelectorAll(":scope > span:not(.rosace-c)")) suite += x.textContent + " ";
        }
        tailles[`${genre} ${age}`] = Math.round(em * 10) / 10; if (genre === "coran") { const vrai = window.__DONNEES.coran.map((s) => s.v.join(" ")).join(" ") + " "; if (suite !== vrai) F.push(`${age} : le texte n'est pas entier, ou pas dans l'ordre`); } else if (suite !== L.unites.flatMap((u) => u.lignes).join(" ") + " ") F.push(`${genre} ${age} : il manque une ligne`);
      }
      // Les pages illustrées, en millièmes de la largeur de la page.
      /** Les mots de chaque ligne : deux mots sont sur la même ligne quand leurs milieux sont à la même hauteur. */
      const coupe = (e, x) => {
        const w = document.createRange(), t = document.createTreeWalker(e, 4), B = [[]]; let y = null;
        while (t.nextNode()) for (const m of t.currentNode.textContent.matchAll(/\S+/g)) { w.setStart(t.currentNode, m.index); w.setEnd(t.currentNode, m.index + m[0].length); const r = w.getClientRects()[0], Y = (r.top + r.bottom) / 2 / x; if (y !== null && Y - y > 20) B.push([]); y = Y; B.at(-1).push(m[0]); }
        return B.map((l) => l.join(" ")).join(" / ");
      };
      const formes = {}; let dessins = 0, petit = 1e9; for (const genre of ["ablutions", "priere", "invocations"]) for (const age of ["enfants", "adolescents", "adultes"]) for (const femme of [false, true]) for (const lire of [false, true]) {
        L.genre = genre; L.age = age; L.femme = femme; L.lecture[age] = lire;
        for (L.i = 0; L.i < L.total; L.i++) {
          z.textContent = ""; const f = L.dessiner(l - 12, h - 12); z.append(f); dessins++; const c = f.getBoundingClientRect(), x = c.width / 1000, ici = `${genre} ${age}${femme ? " femme" : ""}${lire ? " avec lecture" : ""} page ${L.i + 1}`, P = L.PI[L.i], M = L.C.illustres.paroles[P.parole];
          if (Math.abs(c.height / x - 1700) > 2 || c.width > l - 11 || c.height > h - 11) F.push(`${ici} : la page n'a pas sa forme (${Math.round(c.height / x)})`); if (f.scrollHeight > f.clientHeight + 1 || f.scrollWidth > f.clientWidth + 1 + 15 * x) F.push(`${ici} : la page déborde`);
          const E = [...f.children].map((e) => [e.className, e.getBoundingClientRect()]); for (let k = 1; k < E.length; k++) if (E[k][1].top < E[k - 1][1].bottom - 8 * x - 1) F.push(`${ici} : ${E[k][0]} monte sur ${E[k - 1][0]}`); if (E.at(-1)[1].bottom > c.bottom + 1) F.push(`${ici} : le bas est coupé`);
          const a = f.querySelector(":scope > .arche-i"); if (a) { const g = a.getBoundingClientRect().height / x; petit = Math.min(petit, g); if (g < 380) F.push(`${ici} : le dessin est trop petit (${Math.round(g)})`); if (!a.querySelector("svg > *")) F.push(`${ici} : pas de dessin`); }
          for (const e of f.querySelectorAll(".parole-i > div, .lit-i > span, .geste-i, .sens-i, .passage-i > *, .unites-i b")) { const w = document.createRange(); w.selectNodeContents(e); const q = w.getBoundingClientRect(); if (q.left < c.left + 18 * x || q.right > c.right - 18 * x) F.push(`${ici} : ${e.className || e.tagName} touche le bord`); }
          if (M) { const vu = [...f.querySelectorAll(".parole-i > div")].map((e) => e.textContent).join(" ").replace(/\s+/g, " "); if (vu !== M.ar.replaceAll("،", "")) F.push(`${ici} : la parole n'est pas entière`); } if (/[،]/.test(f.querySelector(".parole-i")?.textContent ?? "")) F.push(`${ici} : une virgule reste dans la parole`);
          formes[ici] = [...f.querySelectorAll(".geste-i, .lit-i, .sens-i, .note-i")].map((e) => coupe(e, x)).join(" | ");
        }
      }
      // Les pages de garde : le nom du livre, l'âge, et ce qu'aucun enseignant n'a encore relu.
      let gardes = 0; for (const genre of ["coran", "lettres", "voyelles", "ablutions", "priere", "invocations"]) for (const age of ["enfants", "adolescents", "adultes"]) for (const femme of [false, true]) {
        L.genre = genre; L.age = age; L.femme = femme; L.i = -1; z.textContent = ""; const f = L.dessiner(l - 12, h - 12); z.append(f); gardes++; const c = f.getBoundingClientRect(), x = c.width / 1000, ici = `garde ${genre} ${age}${femme ? " femme" : ""}`;
        if (Math.abs(c.height / x - 1700) > 2) F.push(`${ici} : la page n'a pas sa forme`); if (f.scrollHeight > f.clientHeight + 1 || f.scrollWidth > f.clientWidth + 1) F.push(`${ici} : la page déborde`);
        const a = f.querySelector(".arche-i"), d = f.querySelector(".image-g"), A = a.getBoundingClientRect(), I = d.getBoundingClientRect(); if (A.height / x < 640) F.push(`${ici} : l'arche est trop petite (${Math.round(A.height / x)})`); if (I.left < A.left - 1 || I.right > A.right + 1 || I.bottom > A.bottom + 1) F.push(`${ici} : le dessin sort de l'arche`);
        if (!/^Pas encore relu par un enseignant\u00a0: .{12,}\.$/.test(f.querySelector(".relire-i").textContent)) F.push(`${ici} : elle ne dit pas ce qui reste à relire`); const cle = f.querySelector(".cle-i"); if ((genre === "voyelles") !== !!cle) F.push(`${ici} : la clé de lecture manque, ou est de trop`); if (cle) { const g = document.createElement("div"); g.className = "ligne-c lettres phrase-c"; f.append(g); if (getComputedStyle(cle).backgroundColor !== getComputedStyle(g, "::before").backgroundColor) F.push(`${ici} : la clé n'est pas sur le fond des phrases`); g.remove(); } formes[ici] = coupe(f.querySelector(".relire-i"), x);
      }
      z.remove(); return { F, gardes, pages, mots, tailles, longues, moins, phrases, dessins, petit: Math.round(petit), formes };
    }, [l, h, BOITES]);
    for (const [k, v] of Object.entries(R.formes)) { MEMES[k] ??= v; if (MEMES[k] !== v) R.F.push(`${k} : le texte ne va pas à la ligne au même endroit que sur les autres écrans`); }
    dit(!R.F.length, `${l} × ${h} : ${R.pages} pages, ${R.mots} mots et lettres, ${R.phrases / 3} phrases entières dans les voyelles ; caractères ${R.tailles["coran enfants"]} / ${R.tailles["coran adolescents"]} / ${R.tailles["coran adultes"]} points ; ${R.dessins} pages illustrées, ${R.gardes} pages de garde, le plus petit dessin ${R.petit} sur 880 ; ${R.longues} pages d'enfant plus longues, au moins ${Math.round(R.moins * 10) / 10}`); R.F.slice(0, 6).forEach((x) => console.log("     ", x)); await p.context().close();
  }
  console.log(n ? `${n} DÉFAUT(S)` : "TOUT PASSE"); await b.close(); process.exit(n ? 1 : 0);
})().catch((e) => { console.log("ECHEC", e.message.slice(0, 500)); process.exit(1); });
