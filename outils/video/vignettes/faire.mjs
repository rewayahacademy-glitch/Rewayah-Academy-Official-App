// Dessine les vignettes : node faire.mjs <dossier> [v36 v69 …]     une image de 1080 sur 1920 par vidéo ; « SOUCIS » si un mot sort du cadre
import { createRequire } from "node:module"; import { mkdirSync, readFileSync, writeFileSync } from "node:fs"; import path from "node:path";
const ici = import.meta.dirname, studio = path.join(ici, "../studio"), depot = path.join(ici, "../../.."), req = createRequire(path.join(studio, "package.json")), { build } = req("esbuild"), { chromium } = createRequire("/opt/node22/lib/node_modules/")("playwright");
const [sortie, ...choix] = process.argv.slice(2); mkdirSync(sortie, { recursive: true });
const b64 = (f, t) => `data:${t};base64,${readFileSync(path.join(depot, f)).toString("base64")}`, logo = (c) => b64(`assets/brand/logo/${c}/symbole-plein.svg`, "image/svg+xml");
const r = await build({ stdin: { contents: `import React from "react"; import { createRoot } from "react-dom/client"; import { flushSync } from "react-dom"; import { Vignette, VIGNETTES } from "./vignettes";
  const z = createRoot(document.getElementById("z")); window.liste = Object.keys(VIGNETTES); window.montre = (nom, images) => flushSync(() => z.render(<Vignette key={nom} nom={nom} images={images} />));`, resolveDir: ici, loader: "tsx" },
  nodePaths: [path.join(studio, "node_modules")], bundle: true, write: false, format: "iife", jsx: "automatic", define: { "process.env.NODE_ENV": '"production"' }, logLevel: "error" });
const police = (nom, f, g) => `@font-face{font-family:'${nom}';src:url(${b64(`outils/video/studio/public/polices/${f}`, "font/ttf")});font-weight:${g}}`;
const nav = await chromium.launch({ args: ["--force-color-profile=srgb"] }), p = await nav.newPage({ viewport: { width: 1080, height: 1920 } }), soucis = []; p.on("pageerror", (e) => soucis.push(e.message));
await p.setContent(`<style>${police("DM Sans", "DMSans-Variable.ttf", "100 1000")}${police("Plus Jakarta Sans", "PlusJakartaSans-Variable.ttf", "200 800")}${police("Uthman Taha Naskh", "UthmanTahaNaskh-Regular.otf", 400)}*{box-sizing:border-box}body{margin:0}</style><div id="z"></div>`);
await p.addScriptTag({ content: r.outputFiles[0].text });
for (const nom of choix.length ? choix : await p.evaluate(() => window.liste)) {
  await p.evaluate(([n, i]) => window.montre(n, i), [nom, { blanc: logo("blanc"), violet: logo("violet") }]);
  await p.evaluate(async () => { await Promise.all(["900 80px 'DM Sans'", "80px 'Uthman Taha Naskh'", "700 40px 'Plus Jakarta Sans'"].map((x) => document.fonts.load(x, "Aبé"))); await document.fonts.ready; await Promise.all([...document.images].map((i) => i.decode())); });
  // Les mots et le logo doivent tenir dans ce que TikTok garde (y de 240 à 1680), et à plus de 24 points des bords.
  const dehors = await p.evaluate(() => [...document.querySelectorAll("[data-mots]")].map((e) => [e.textContent, e.getBoundingClientRect()]).filter(([, r]) => r.left < 24 || r.right > 1056 || r.top < 240 || r.bottom > 1680).map(([t, r]) => `${t} (de ${Math.round(r.left)} à ${Math.round(r.right)})`));
  if (dehors.length) soucis.push(`${nom} : ${dehors.join(", ")}`);
  writeFileSync(path.join(sortie, `${nom}.png`), await p.screenshot()); console.log(nom);
}
if (soucis.length) { console.log("SOUCIS", soucis); process.exitCode = 1; } await nav.close();
