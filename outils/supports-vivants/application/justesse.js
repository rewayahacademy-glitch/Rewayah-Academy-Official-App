/**
 * Le navigateur rend-il chaque passage au bon instant ? Il en décode un par verset choisi ; justesse.py le retrouve dans la lecture entière.
 * Usage : node application/justesse.js <application> <lectures entières> <dossier de sortie> [tous]
 * LETTRES=<dossier du fichier des lettres> : les trois lettres et le verset de la leçon des lettres, au lieu du Coran.
 */
const fs = require("fs"), { chromium } = require("playwright"), { servir, poser, poserParoles } = require("./serveur"), LETTRES = process.env.LETTRES, ICI = LETTRES ? "__lecon" : "__coran";
(async () => {
  const [app, voix, sortie, tous] = process.argv.slice(2), S = await servir(app, 8941), b = await chromium.launch(), c = await b.newContext(); await poser(c, voix); if (LETTRES) await poserParoles(c, LETTRES); const p = await c.newPage(); await p.goto(`http://127.0.0.1:8941/supports/${LETTRES ? "lettres" : "coran"}.html`); await p.waitForFunction((x) => window[x], ICI); fs.mkdirSync(sortie, { recursive: true });
  const noms = await p.evaluate((x) => [...window[x].passages.keys()], ICI), pris = tous || LETTRES ? noms : noms.filter((n, i) => i % 5 === 0), L = [];
  for (const n of pris) { const x = await p.evaluate(async ([n, ICI]) => { const P = window[ICI].passages.get(n), { son, t0 } = await window[ICI].prendre(P, null), d = son.getChannelData(0), k = son.sampleRate / 8000, o = new Int16Array(Math.floor(d.length / k)); for (let i = 0; i < o.length; i++) { let s = 0, m = 0; for (let j = Math.floor(i * k); j < (i + 1) * k; j++, m++) s += d[j] ?? 0; o[i] = Math.max(-1, Math.min(1, s / m)) * 32767; } let t = ""; const u = new Uint8Array(o.buffer); for (let i = 0; i < u.length; i += 8192) t += String.fromCharCode(...u.subarray(i, i + 8192)); return { u: decodeURIComponent(P.f.u.split("/").pop()), t0, a: P.a, b: P.b, duree: son.duration, canaux: son.numberOfChannels, brut: btoa(t) }; }, [n, ICI]); fs.writeFileSync(`${sortie}/${n.replace(":", "-")}.raw`, Buffer.from(x.brut, "base64")); delete x.brut; L.push({ n, ...x }); }
  fs.writeFileSync(`${sortie}/liste.json`, JSON.stringify(L)); console.log(L.length, "passages décodés par le navigateur"); await b.close(); S.close();
})();
