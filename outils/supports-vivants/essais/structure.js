// La structure des livres illustrés (l'ouverture, l'annonce de chaque partie, sa révision, la pratique complète), une page après l'autre : trois tailles, deux dessins, avec et sans la lecture, deux langues.
// Rien n'est ajouté à ce que le directeur a relu : chaque parole est une parole du livre, entière, au signe près, à sa place et dans son ordre, jamais un verset ; une parole cachée est bien celle qu'on attend ; chaque dessin est
// un dessin du livre. Les pages d'avant y sont toutes, dans leur ordre. Chaque numéro de page écrit est le bon. Chaque phrase est celle de structure-<livre>.json, et il n'y en a pas d'autre ; un enfant est tutoyé, les
// autres sont vouvoyés. D'un âge à l'autre, chaque page change : plus l'élève est petit, plus ses mots sont grands. (Rien ne se touche, rien ne sort de la page : c'est `classe.js`.)      node essais/structure.js <adresse>
const { chromium } = require("playwright"), fs = require("fs"), path = require("path"), dc = path.join(__dirname, "../../supports-classe"), lis = (n) => JSON.parse(fs.readFileSync(path.join(dc, n), "utf8"));
const I = lis("illustres.json"), LIGNES = lis("livres/paroles.json"), S = Object.fromEntries(Object.keys(I.livres).filter((n) => fs.existsSync(path.join(dc, `structure-${n}.json`))).map((n) => [n, lis(`structure-${n}.json`)])), AGES = ["enfants", "adolescents", "adultes"];
/** Les mots qui reviennent, et qui ne sont pas dans les fichiers. */
const MOTS = {
  fr: { partie: "Partie", page: "page", suite: "Ensuite" },
  en: { partie: "Part", page: "page", suite: "Next" },
};
const net = (t) => t.replace(/[\s\u00a0\u202f]+/g, " ").replace(/ ?ﷺ ?/g, "ﷺ").trim(), selon = (x, age) => (x && typeof x === "object" && "tu" in x ? (age === "enfants" ? x.tu : x.vous) : x), suite = (P) => P.filter((p, i) => p && p !== P[i - 1]);
(async () => {
  const b = await chromium.launch(); let n = 0; const dit = (oui, t) => { console.log(oui ? "  oui " : "  NON ", t); if (!oui) n++; }, F = [], AGE = {}, faute = (ou, t) => F.push(`${ou} : ${t}`);
  const p = await (await b.newContext({ viewport: { width: 1000, height: 1700 } })).newPage(); p.on("pageerror", (e) => { n++; console.log("ERREUR", e.message.slice(0, 300)); }); await p.goto(process.argv[2]); await p.waitForFunction(() => window.__classe);
  for (const [livre, X] of Object.entries(S)) {
    const P = I.livres[livre].pages, N = P.length, dites = (de, a) => suite(P.slice(de - 1, a).map((x) => x.parole));
    /** Le plan : chaque page d'avant, une fois, dans son ordre ; une partie, son annonce, ses pages, sa révision ; la pratique ferme le livre. */
    const plan = [["ouverture", 0], ...X.parties.flatMap((q, i) => [["annonce", i], ...P.slice(q.de - 1, q.a).map((_, j) => q.de + j), ["revision", i]]), ...(X.ensemble.de ? P.slice(X.ensemble.de - 1, X.ensemble.a).map((_, j) => X.ensemble.de + j) : []), ["pratique", 0]], numero = (x) => 1 + plan.findIndex((y) => String(y) === String(x));
    dit(plan.filter((x) => typeof x === "number").every((x, i) => x === i + 1) && plan.filter((x) => typeof x === "number").length === N, `${livre} : les ${N} pages d'avant, chacune une fois, dans leur ordre ; ${plan.length - N} pages de structure`);
    dit(["fr", "en"].every((l) => X[l].parties.length === X.parties.length) && X.parties.every((q, i) => { const D = ["fr", "en"].map((l) => X[l].parties[i]); return D.every((d) => d.nom && d.dit && d.revision.consignes.length === q.revision.length); }), `${livre} : le même plan en français et en anglais`);
    // Une révision : des dessins mélangés, tous de sa partie ; des paroles dans l'ordre de ses pages. Une parole cachée est celle qui vient là, dans le livre, entre les deux autres.
    X.parties.forEach((q, i) => q.revision.forEach((E) => {
      const ou = `${livre}, révision ${i + 1}`; if (E.dessins) { if (E.dessins.some((k) => k < q.de || k > q.a)) faute(ou, "un dessin d'une autre partie"); if (new Set(E.dessins).size !== E.dessins.length) faute(ou, "deux fois le même dessin"); if (E.dessins.every((k, j) => !j || k > E.dessins[j - 1])) faute(ou, "les dessins ne sont pas mélangés"); return; }
      const D = dites(q.de, q.a), vues = E.paroles.filter(Boolean), rangs = vues.map((v) => D.indexOf(v)); if (rangs.some((r, j) => r < 0 || (j && r <= rangs[j - 1]))) faute(ou, "une parole d'une autre partie, ou dans le désordre"); if (vues.some((v) => I.paroles[v].coran)) faute(ou, "un verset du Coran dans un exercice");
      if (vues.length < E.paroles.length) { const debut = D.indexOf(vues[0]) - E.paroles.indexOf(vues[0]), attendues = D.slice(debut, debut + E.paroles.length); if (debut < 0 || E.paroles.some((x, j) => !attendues[j] || (x && x !== attendues[j]))) faute(ou, "la parole cachée n'est pas celle qui vient là"); }
    }));
    if (X.pratique.dessins.some((k) => k < 1 || k > N)) faute(livre, "la pratique montre un dessin qui n'existe pas");
    // Ce qu'une page fait faire avant son geste se voit aussi dans la pratique (relecture du 26/12/2026 : les mains levées manquaient avant chaque inclinaison).
    X.pratique.dessins.forEach((k, j, K) => { if (/^En levant les mains/.test(P[k - 1]?.passage ?? "") && P[K[j - 1] - 1]?.dessin !== "leve") faute(livre, `la pratique ne montre pas les mains levées avant le dessin ${j + 1}`); });
    /** La taille moyenne des mots d'une page, à chaque âge : ses phrases , et ses paroles. */
    const tailles = (AGE[livre] = {});
    for (const langue of ["fr", "en"]) for (const age of AGES) for (const femme of [false, true]) for (const lire of [false, true]) {
      const R = await p.evaluate(([genre, age, femme, lire, langue]) => {
        const L = window.__classe, z = document.createElement("div"); z.style.cssText = "position:fixed;left:0;top:0;width:1000px"; document.body.append(z); Object.assign(L, { genre, age, femme, langue }); L.lecture[age] = lire; const avant = new Map(), pages = [];
        for (L.i = 0; L.i < L.total; L.i++) {
          z.textContent = ""; const f = L.dessiner(1000, 1700); z.append(f); const F = L.PI[L.i], svg = f.querySelector("svg"), D = [...svg.querySelectorAll("[data-dessin]")].map((x) => x.innerHTML.replace(/\b(id="|url\(#|href="#)[\w-]+/g, "$1"));
          if (!F.neuve) { pages.push(F.k + 1); D.forEach((d) => { if (!avant.has(d)) avant.set(d, F.dessin); }); continue; }
          const T = [...svg.querySelectorAll("text")].filter((x) => !x.closest("[data-dessin]")), arabe = (x) => x.hasAttribute("data-mot"); pages.push({ neuve: F.neuve, moment: F.moment, dit: T.filter((x) => !arabe(x)).map((x) => x.textContent).join(" "), mots: T.filter(arabe).map((x) => ({ t: x.dataset.mot, y: Math.round(Number(x.getAttribute("y")) + (x.getScreenCTM().f - svg.getScreenCTM().f)), police: x.getAttribute("font-family"), em: Number(x.getAttribute("font-size")) })), lettres: T.filter((x) => !arabe(x)).map((x) => [x.textContent, Number(x.getAttribute("font-size"))]), mini: [(x) => x.length > 2, (x) => x.length < 3].map((f) => Math.min(...T.filter((x) => !arabe(x) && !/^[٠-٩]+$/.test(x.textContent) && f(x.textContent)).map((x) => Number(x.getAttribute("font-size"))))), D });
        }
        z.remove(); L.langue = "fr"; L.femme = false; const nom = (d) => avant.get(d) ?? null; return pages.map((x) => (typeof x === "number" ? x : { ...x, D: x.D.map(nom) }));
      }, [livre, age, femme, lire, langue]);
      const D = X[langue], m = MOTS[langue], T = langue === "fr" ? I.livres[livre].titre : I.en.livres[livre].titre, moi = age === "enfants" ? "tu" : "vous", nomDuDessin = (k) => P[k - 1].dessin;
      if (R.length !== plan.length || R.some((x, i) => String(typeof x === "number" ? x : x.neuve) !== String(plan[i]))) { faute(`${langue} ${livre} ${age}`, "les pages ne suivent pas le plan"); continue; }
      const moments = R.filter((x) => x.neuve).map((x) => net(x.moment)); if (new Set(moments).size !== moments.length || moments.some((x) => !x || P.some((q) => net(q.moment) === x))) faute(`${langue} ${livre}`, "deux pages ont le même nom dans la table");
      R.forEach((x, i) => {
        if (typeof x === "number") return; const [genre, k] = x.neuve, ou = `${langue} ${livre} ${age}${femme ? " femme" : ""}${lire ? " avec lecture" : ""} page ${i + 1}`, q = X.parties[k], d = D.parties[k], fin = k + 1 >= X.parties.length;
        const paroles = genre === "revision" ? q.revision.flatMap((E) => (E.paroles ?? []).filter(Boolean)) : [], dessins = genre === "revision" ? q.revision.flatMap((E) => E.dessins ?? []) : [];
        // Ce que la page doit dire, et rien d'autre. Les lettres des dessins et les rangs sont des signes, pas des phrases.
        const veut = genre === "ouverture" ? [T, D.sous, ...D.parties.map((y) => y.nom), D.ensemble.nom]
          : genre === "annonce" ? [`${m.partie} ${k + 1}`, d.nom, selon(d.dit, age)]
          : genre === "revision" ? [`${D.revision} ${k + 1}`, T, ...d.revision.consignes.filter(Boolean).map((y) => selon(y, age)), ...(lire ? paroles.map((y) => I.paroles[y].lit) : []), m.suite, fin ? D.ensemble.nom : D.parties[k + 1].nom]
          : [D.pratique.nom, T, selon(D.pratique.consigne, age), ...(X.pratique.dessous === "page" ? X.pratique.dessins.map((y) => `${m.page} ${numero(y)}`) : [])];
        let reste = ` ${net(x.dit)} `; for (const y of [...veut].map(net).sort((u, v) => v.length - u.length)) { const o = reste.indexOf(y); if (o < 0) faute(ou, `il manque « ${y} »`); else reste = `${reste.slice(0, o)} ${reste.slice(o + y.length)}`; } if (!/^[\sA-Z\d?٠-٩]*$/.test(reste) || /[A-Z]{2}/.test(reste)) faute(ou, `une phrase de trop : « ${net(reste)} »`);
        if (langue === "fr") { const eleve = [...(genre === "revision" ? d.revision.consignes.filter(Boolean).map((y) => selon(y, age)) : []), ...(genre === "pratique" ? [selon(D.pratique.consigne, age)] : [])].join(" "); if (age === "enfants" ? /\b(vous|votre|vos)\b/i.test(eleve) : /\b(tu|toi|ton|ta|tes)\b/i.test(eleve)) faute(ou, "un enfant est tutoyé, les autres sont vouvoyés"); }
        const autre = net(x.dit).replace(paroles.length ? new RegExp(paroles.map((y) => net(I.paroles[y].lit).replace(/[.*+?^${}()|[\]\\]/g, "\\$&")).join("|"), "g") : /$^/, "").match(langue === "fr" ? /\b(the|your|and|then|say|with|left|right|once|times|by)\b/i : /[éèêëàùçœ«»]|\b(les?|la|puis|une|et|dit|droit|gauche|fois|des|du|avec|sur|pas)\b/i); if (autre) faute(ou, `un mot de l'autre langue, « ${autre[0]} »`);
        // Les paroles : entières, au signe près, dans leur ordre, avec les fins de ligne d'une page du livre.
        if (x.mots.map((y) => y.t).join(" ") !== paroles.map((y) => I.paroles[y].ar.replaceAll("،", "").replace(/\s+/g, " ").trim()).join(" ")) faute(ou, `une parole n'est pas celle du livre : « ${x.mots.map((y) => y.t).join(" ")} »`);
        let j = 0; for (const y of paroles) { const nb = I.paroles[y].ar.replaceAll("،", "").trim().split(/\s+/).length, M = x.mots.slice(j, j + nb), L = []; j += nb; for (const w of M) if (L.at(-1)?.y === w.y) L.at(-1).t.push(w.t); else L.push({ y: w.y, t: [w.t] }); if (!AGES.some((g) => LIGNES[y][g][1].map((s) => s.replace(/\s+/g, " ").trim()).join("/") === L.map((s) => s.t.join(" ")).join("/"))) faute(ou, `« ${y} » coupée là où aucune page ne la coupe`); }
        if (x.mots.some((y) => y.police !== "Taha")) faute(ou, "une parole dans l'écriture du Coran"); if (x.mots.some((y) => y.em < 60)) faute(ou, "une parole trop petite"); if (x.mini[0] < (langue === "fr" ? 27 : 26) || /* une autre langue écrit dans la place du français (moteur/langue.ts) */ x.mini[1] < 23) faute(ou, `un texte trop petit (${x.mini.join(", ")})`);
        const siennes = x.lettres.filter(([t]) => t.length > 2), moyenne = (L) => L.reduce((a, [t, k]) => a + t.length * k, 0) / (L.reduce((a, [t]) => a + t.length, 0) || 1);
        ((tailles[`${langue} ${livre}${femme ? " femme" : ""}${lire ? " avec lecture" : ""} page ${i + 1}`] ??= {})[age] = [moyenne(siennes), x.mots.reduce((a, y) => a + y.em, 0) / (x.mots.length || 1)]);
        // Les dessins : ceux des pages qu'ils rappellent. L'assise, en petit, est celle de la page « La deuxième unité » : sans sa loupe.
        const montre = genre === "ouverture" ? [...X.parties.map((y) => y.dessin), X.ensemble.dessin] : genre === "annonce" ? [q.dessin] : genre === "revision" ? [...dessins, fin ? X.ensemble.dessin : X.parties[k + 1].dessin] : X.pratique.dessins, attendu = montre.map(nomDuDessin); if (x.D.length !== attendu.length || attendu.some((y, h) => x.D[h] !== y && y !== "assise" && P.filter((w) => w.dessin === x.D[h]).length === 0)) faute(ou, `un dessin n'est pas celui du livre : ${x.D.join(", ")}`); attendu.forEach((y, h) => { if (y !== "assise" && x.D[h] !== y) faute(ou, `${x.D[h]} au lieu de ${y}`); });
      });
    }
  }
  const serre = []; for (const [livre, T] of Object.entries(AGE)) { let pire = 9; for (const [ou, A] of Object.entries(T)) for (const [a, b] of [["enfants", "adolescents"], ["adolescents", "adultes"]]) for (const k of [0, 1]) if (A[b][k]) { const r = A[a][k] / A[b][k]; pire = Math.min(pire, r); if (r < 1.03) serre.push(`${ou}, ${k ? "les paroles" : "les phrases"} : ${a} ${A[a][k].toFixed(1)}, ${b} ${A[b][k].toFixed(1)}`); } console.log(`       ${livre} : d'un âge au suivant, les mots grandissent toujours, d'au moins ${Math.round(100 * (pire - 1))} %`); }
  dit(!serre.length, `chaque page change d'un âge à l'autre : plus l'élève est petit, plus ses mots sont grands${serre.length ? ` ; ${serre.length} fautes\n         ${serre.slice(0, 12).join("\n         ")}` : ""}`);
  dit(!F.length, `chaque page : ses phrases et pas une de plus, les paroles et les dessins du livre, les bons numéros${F.length ? ` ; ${F.length} fautes` : ""}`); const par = {}; for (const f of F) { const k = f.replace(/^[^:]* : /, "").replace(/«[^»]*»|\d+/g, "…"); (par[k] ??= []).push(f); } for (const [k, v] of Object.entries(par).sort((a, b) => b[1].length - a[1].length)) console.log(`      ${v.length} × ${k}\n         ${v.slice(0, 4).join("\n         ")}`);
  console.log(n ? `${n} DÉFAUT(S)` : "TOUT PASSE"); await b.close(); process.exit(n ? 1 : 0);
})().catch((e) => { console.log("ECHEC", e.stack.slice(0, 900)); process.exit(1); });
