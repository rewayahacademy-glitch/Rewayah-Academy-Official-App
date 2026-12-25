/* Le cadre des documents (idee M, accord du pilote du 24/12/2026, 17 h 41) : celui des livres, « Le jardin », choisi par le directeur le 23/12.
   Les ornements (motifs.js) et le trace ci-dessous sont repris tels quels de `outils/couvertures/` (motifs.js, styles.cjs, `jardin`),
   sur la branche claude/peaceful-babbage-kw51qm. Deux differences : le grand cadre descend jusqu'en bas (un document n'a pas de bande a
   part, son titre s'ecrit dedans), et le dessin du livre laisse la place a un medaillon vide, ou l'application pose le signe du type.
   L'image ne porte aucun mot : l'application ecrit le titre, dans la langue de la personne.

   node cadres.cjs <dossier> [echelle]   ->  <dossier>/<type>.png (900 sur 1200, fois l'echelle) */
const m = require('./motifs.js'), { n, pt, P, g } = m;
const W = 900, H = 1200, X = W / 2, Y = H / 2;
const hx = c => [1, 3, 5].map(i => parseInt(c.slice(i, i + 2), 16));
const melange = (a, b, t) => '#' + hx(a).map((v, i) => Math.round(v + (hx(b)[i] - v) * t).toString(16).padStart(2, '0')).join('');
/* une couleur par type : une paire (encre, teinte) de `teintesIdentite` (lib/core/theme/app_palette.dart), jamais celle d'un des six livres */
const paire = (e, t) => ({ blanc: '#FFFFFF', fond: e, nuit: melange(e, '#000000', .3), vif: melange(e, t, .17), marque: melange(e, t, .42), lav: t });
const TYPES = { document: paire('#78194C', '#EF8FC2'), image: paire('#547217', '#DDF4AF'), audio: paire('#A92385', '#F8CEED'), video: paire('#0C0C3B', '#7070EB'), lien: paire('#737318', '#F8F8CE') };
const MEDAILLON = { x: X, y: 372, r: 84 }, PANNEAU = { x: 94, y: 226, l: W - 188, h: 744, coupe: 56 };

const cadre = q => {
  const F = q.blanc, L = q.lav, V = q.marque, P0 = q.fond;
  let s = `<rect width="${W}" height="${H}" fill="${P0}"/>`;
  s += `<rect x="34" y="34" width="${W - 68}" height="${H - 68}" fill="none" stroke="${F}" stroke-width="3.4"/><rect x="45" y="45" width="${W - 90}" height="${H - 90}" fill="none" stroke="${L}" stroke-width="1.6"/>`;
  const ro = (x, y, r, k = 12) => m.rosace(x, y, r, k, [L, V, F]);
  const panneau = (x, y, w, h, k) => `<path d="${m.coupe(x, y, w, h, k)}" fill="${P0}" stroke="${F}" stroke-width="3.4"/><path d="${m.coupe(x + 11, y + 11, w - 22, h - 22, k - 4)}" fill="none" stroke="${L}" stroke-width="1.6"/>` + [[x + k / 2, y + k / 2], [x + w - k / 2, y + k / 2], [x + k / 2, y + h - k / 2], [x + w - k / 2, y + h - k / 2]].map(p => ro(p[0], p[1], 18)).join('');
  const gir = (x, y, l, am = 9) => `<rect x="${x - l / 2 - 6}" y="${y - 20}" width="${l + 12}" height="40" fill="${P0}"/>` + g(`translate(${x} ${y})`, m.guirlande(l / 2, am, 3, [F, L, V]) + g('scale(-1 1)', m.guirlande(l / 2, am, 3, [F, L, V]))) + ro(x - l / 2, y, 12) + ro(x + l / 2, y, 12) + ro(x, y, 36, 16);
  for (const p of [[34, 34], [W - 34, 34], [34, H - 34], [W - 34, H - 34]]) s += ro(p[0], p[1], 27, 16);
  s += gir(X, 39, 320) + gir(X, H - 39, 320) + g(`translate(39 ${Y}) rotate(90)`, gir(0, 0, 320)) + g(`translate(${W - 39} ${Y}) rotate(90)`, gir(0, 0, 320));
  const rameau = (y, z0) => { let o = ''; for (const z of [1, -1]) o += g(`translate(${X} ${y}) scale(${z} ${z0})`, [142, 214].map(x => `<path d="M${x - 14} -2Q${x - 2} 10 ${x + 2} 22" fill="none" stroke="${F}" stroke-width="2.4"/><ellipse cx="${x + 3}" cy="30" rx="8.5" ry="11" fill="${F}"/>`).join('') + `<path d="M50 0C120 -16 200 12 306 -6" fill="none" stroke="${F}" stroke-width="3.2"/>` + [72, 110, 148, 186, 224, 260].map((x, i) => g(`translate(${x} ${n(-6 + 3 * Math.sin(i))}) rotate(-36)`, `<path d="${m.feuille(50, 11, 3)}" fill="${i % 2 ? V : L}"/>`) + g(`translate(${x + 6} ${n(-3 + 3 * Math.sin(i))}) rotate(32)`, `<path d="${m.feuille(47, 10.5, -3)}" fill="${i % 2 ? L : V}"/>`)).join('') + g('translate(296 -5) rotate(-8)', `<path d="${m.feuille(44, 9)}" fill="${L}"/>`)); return o + ro(X, y, 54, 18); };
  s += rameau(144, 1) + rameau(H - 144, -1);
  const p = PANNEAU, d = MEDAILLON;
  s += panneau(p.x, p.y, p.l, p.h, p.coupe) + gir(X, p.y + 5, 320) + gir(X, p.y + p.h - 5, 320);
  /* le medaillon a lobes des lettres d'« Apprendre a lire », vide */
  const lobes = m.egaux(t => P(d.x, d.y, d.r, t * 360 - 90), 12);
  s += `<path d="${m.lobes(lobes, .6)}" fill="${q.vif}" stroke="${L}" stroke-width="3.4"/><circle cx="${d.x}" cy="${d.y}" r="${n(d.r * .86)}" fill="${q.nuit}" stroke="${L}" stroke-width="1.6"/>`;
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}">${s}</svg>`;
};
module.exports = { cadre, TYPES, MEDAILLON, PANNEAU, W, H };

if (require.main === module) (async () => {
  const [, , dossier = __dirname + '/sorties', ech = '1'] = process.argv;
  require('fs').mkdirSync(dossier, { recursive: true });
  const { chromium } = require('playwright'), b = await chromium.launch(), p = await b.newPage({ viewport: { width: W, height: H }, deviceScaleFactor: +ech });
  for (const [type, q] of Object.entries(TYPES)) { await p.setContent(`<style>body{margin:0}svg{display:block}</style>${cadre(q)}`); await p.screenshot({ path: `${dossier}/${type}.png` }); }
  await b.close();
})().catch(e => { console.error(e); process.exit(1); });
