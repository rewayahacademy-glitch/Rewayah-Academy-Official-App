// H19-E (18/12/2026, rapport H19 enseignant S1-1) : la sonde de l'historique
// de `web/push_client.js`, rejouee dans une fenetre simulee. Une adresse
// venue d'ailleurs (l'alerte touchee : le worker navigue la fenetre, ou
// push_client.js change le fragment) arrive par un `popstate` dont l'etat n'a
// pas la marque de Flutter (`serialCount`) ; un retour dans l'historique de
// l'application l'a. La sonde ecoute en capture, avant Flutter.
import fs from 'node:fs';
import vm from 'node:vm';

const SOURCE = fs.readFileSync(new URL('../../web/push_client.js', import.meta.url), 'utf8');
let echecs = 0;
function ok(condition, nom) {
  console.log((condition ? 'OK    ' : 'ECHEC ') + nom);
  if (!condition) echecs++;
}

const ecouteurs = [];
const fenetre = {
  addEventListener: (type, f, capture) => { ecouteurs.push({ type, f, capture: capture === true || (capture && capture.capture) }); },
  location: { hash: '#/admin', origin: 'https://app.exemple' },
  matchMedia: () => ({ matches: false }),
};
const contexte = { window: fenetre, navigator: { userAgent: 'Test', platform: 'Linux' }, setTimeout, Promise, console };
vm.createContext(contexte);
vm.runInContext(SOURCE, contexte, { filename: 'push_client.js' });

const sondes = ecouteurs.filter((e) => e.type === 'popstate');
ok(sondes.length === 1, 'une seule ecoute de popstate');
ok(sondes.length === 1 && sondes[0].capture === true, 'ecoutee en capture, avant les ecoutes de Flutter');
ok(fenetre.rewayahNavigation && fenetre.rewayahNavigation.rang === 0, 'aucune arrivee avant le premier popstate');

function popstate(state) { for (const e of sondes) e.f({ state }); return fenetre.rewayahNavigation; }

let lu = popstate(null);
ok(lu.externe === true && lu.rang === 1, 'alerte touchee (etat vide) : venue d ailleurs');
lu = popstate({ serialCount: 4, state: { uri: '/enseignant/journee' } });
ok(lu.externe === false && lu.rang === 2, 'retour dans l historique (entree de Flutter) : pas venue d ailleurs');
lu = popstate({ serialCount: 0, state: null });
ok(lu.externe === false && lu.rang === 3, 'premiere entree de Flutter (serialCount 0) : pas venue d ailleurs');
lu = popstate({ autre: true });
ok(lu.externe === true && lu.rang === 4, 'etat etranger sans marque : venue d ailleurs');

console.log(echecs === 0 ? 'TOUT VERT' : `${echecs} ECHEC(S)`);
process.exit(echecs === 0 ? 0 : 1);
