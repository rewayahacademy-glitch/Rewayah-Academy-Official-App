// Le texte du Mushaf de Médine de l'application, sourate par sourate, jamais retapé.   node voix/coran/texte.mjs <sortie.json>
import { writeFileSync } from "node:fs"; import { donnees } from "../../page/donnees.mjs";
const D = donnees(); writeFileSync(process.argv[2], JSON.stringify(Object.fromEntries(D.coran.map((s) => [s.s, { b: s.basmala || D.fatiha[0], v: s.v }]))));
