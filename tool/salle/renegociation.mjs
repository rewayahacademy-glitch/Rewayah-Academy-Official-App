// Banc de la salle : un eleve RESTE, les autres bougent (cours reel du 01/01/2027).
//
// Ce jour-la, une eleve sur Samsung Internet 31 (Chromium 148) a ete
// deconnectee 27 fois : chaque fois 15 s apres l'entree, la sortie ou la piste
// d'un AUTRE participant. Le serveur envoie une offre, l'appareil ne repond
// pas, et apres 15 s (`negotiationFailedTimeout`) le serveur rouvre tout.
//
// Ici : l'eleve entre, ouvre micro et camera, et ne touche plus a rien ;
// un camarade (robot) entre, publie, sort, revient. L'eleve ne doit JAMAIS
// ressortir de la salle.
//
// Usage : node tool/salle/renegociation.mjs [--navigateur=<chemin>] [--tours=2] [--silence]
//   --silence : l'eleve ne repond plus aux offres apres la premiere (reproduit
//   la panne quel que soit le navigateur).
//   --tardif : l'eleve accepte les offres des quatre premieres secondes d'une
//   liaison, puis refuse les suivantes (le cours du 01/01 : stable jusqu'au
//   prochain changement chez un autre). Dit combien de temps il reste sourd
//   au changement, et si un ecran annonce a tort l'enseignant parti.
//   --perime : le premier jeton de l'eleve est refuse (401), comme LiveKit Cloud
//   apres un changement de droits ; l'application doit entrer avec un jeton neuf.
//   --refus : tous les jetons sont refuses ; l'ecran ne doit pas accuser la
//   connexion, et deux jetons seulement doivent etre presentes.
import { participant, connecter, appuyer, trouver } from './banc.mjs';
import { amorcerClasse } from './amorce.mjs';
import { robots } from './robots.mjs';
import { COMPTES, sql } from '../e2e/commun.mjs';

const arg = (nom, defaut) => (process.argv.find((a) => a.startsWith(`--${nom}=`)) ?? `=${defaut}`).split('=').slice(1).join('=');
const TOURS = Number(arg('tours', '2'));
const SILENCE = process.argv.includes('--silence');
const TARDIF = process.argv.includes('--tardif');
const REFUS = process.argv.includes('--refus');
const PERIME = REFUS || process.argv.includes('--perime');
const attendre = (ms) => new Promise((r) => setTimeout(r, ms));

const ESPION = (silence) => {
  const nees = new WeakMap();
  window.__neg = [];
  const P = RTCPeerConnection.prototype;
  const srd = P.setRemoteDescription;
  P.setRemoteDescription = async function (d) {
    if (d?.type === 'offer') {
      this.__offres = (this.__offres ?? 0) + 1;
      if (!nees.has(this)) nees.set(this, Date.now());
      if (silence > 0 ? this.__offres > silence : silence < 0 && Date.now() - nees.get(this) > 4000) {
        window.__neg.push({ t: Date.now(), quoi: 'offre refusee (essai)', n: this.__offres });
        throw new DOMException('essai : offre refusee', 'OperationError');
      }
    }
    try { const r = await srd.apply(this, arguments); window.__neg.push({ t: Date.now(), quoi: `distant ${d?.type}` }); return r; }
    catch (e) { window.__neg.push({ t: Date.now(), quoi: `ECHEC distant ${d?.type}`, erreur: String(e) }); throw e; }
  };
  const ca = P.createAnswer;
  P.createAnswer = async function () {
    try { return await ca.apply(this, arguments); } catch (e) { window.__neg.push({ t: Date.now(), quoi: 'ECHEC createAnswer', erreur: String(e) }); throw e; }
  };
};

const CAPTURE = process.env.CAPTURE;
// Le serveur local ne perime aucun jeton : le refus est joue dans la page.
const PERIMER = (tous) => {
  window.__tous = tous;
  const Vraie = window.WebSocket;
  window.__jetons = [];
  window.WebSocket = new Proxy(Vraie, {
    construct(cible, [url, ...reste]) {
      const jeton = new URL(url, location.href).searchParams.get('access_token');
      if (!jeton) return new cible(url, ...reste);
      if (!window.__jetons.includes(jeton)) window.__jetons.push(jeton);
      return new cible(tous || jeton === window.__jetons[0] ? 'ws://127.0.0.1:9/refuse' : url, ...reste);
    },
  });
};

const c = amorcerClasse({ n: 2, etiquette: `renegociation ${Date.now() % 100000}` });
const ouverts = []; let code = 0;
try {
  const ens = await participant('enseignant'); ouverts.push(ens);
  const eleve = await participant('eleve', { telephone: true, executable: arg('navigateur', '') || null }); ouverts.push(eleve);
  console.log(`navigateur de l'eleve : ${eleve.navigateur.version()}`);
  await eleve.ctx.addInitScript(ESPION, TARDIF ? -1 : SILENCE ? 2 : 0);
  if (PERIME) {
    await eleve.ctx.addInitScript(PERIMER, REFUS);
    await eleve.ctx.route(/\/rtc\/.*validate/, async (route) => {
      const refuse = await route.request().frame().evaluate((u) => window.__tous || new URL(u).searchParams.get('access_token') === window.__jetons[0], route.request().url());
      console.log(`validation du jeton : ${refuse ? 'refusee (401)' : 'transmise'}`);
      await (refuse ? route.fulfill({ status: 401, body: 'token revoked', headers: { 'access-control-allow-origin': '*' } }) : route.continue());
    });
  }
  await Promise.all([connecter(ens, COMPTES.enseignant), connecter(eleve, c.eleves[0].courriel)]);
  // Deux pas : l'accueil mene a « Avant la classe », qui mene a la salle.
  const entrer = async (p) => {
    for (let k = 0; k < 2; k++) await appuyer(p, /^Rejoindre/, { delai: k ? 8000 : 25000, pause: 5000 });
    if (process.env.VOIR) { await p.page.screenshot({ path: `/tmp/${p.nom}.png` }); console.log(await p.lus(40)); }
    for (const [dire, motif] of [['micro', /^Ouvrir le micro/], ['camera', /^Allumer la caméra/]]) {
      const b = await trouver(p.page, motif, { delai: 5000 });
      const r = b && await b.boundingBox();
      if (r) { await p.page.mouse.click(r.x + r.width / 2, r.y + r.height / 2); await attendre(2500); }
      console.log(`${p.nom}, ${dire} : ${r ? 'ouvert par le banc' : 'deja ouvert'}`);
    }
  };
  await entrer(ens); await entrer(eleve);
  if (CAPTURE && !REFUS) await eleve.page.screenshot({ path: CAPTURE });
  if (REFUS) {
    const depuis = Date.now();
    let lu = '';
    while (Date.now() - depuis < 60000) {
      lu = await eleve.lus(25);
      if (/Réessayer/.test(lu)) break;
      await attendre(500);
    }
    console.log(`ecran conclu apres ${Math.round((Date.now() - depuis) / 1000)} s`);
    const n = await eleve.page.evaluate(() => window.__jetons.length);
    if (CAPTURE) await eleve.page.screenshot({ path: CAPTURE });
    const bon = /Ce n'est pas votre connexion/.test(lu) && !/Vérifiez votre connexion/.test(lu);
    console.log(`jetons presentes : ${n} ; l'eleve lit : ${lu}\n${bon ? 'VERT' : 'ROUGE'}`);
    for (const p of ouverts) await p.fermer().catch(() => {});
    process.exit(bon ? 0 : 1);
  }
  const dedans = sql(`select count(*) from public.livekit_webhook_deliveries where detail->>'profile_id' = '${c.eleves[0].id}' and event_type = 'participant_joined'`);
  if (dedans.trim() === '0') throw new Error(`l'eleve n'est pas entre : ${await eleve.lus(25)}`);
  if (PERIME) console.log(`jetons presentes : ${await eleve.page.evaluate(() => window.__jetons.length)}, eleve dans la salle`);
  const t0 = new Date().toISOString();
  // L'enseignant ne bouge pas : toute annonce de son depart est fausse.
  let fausses = 0; let veille = true;
  const veiller = (async () => {
    while (veille) {
      if (/n'est plus dans la salle/.test(await eleve.lus(60).catch(() => ''))) fausses += 1;
      await attendre(700);
    }
  })();
  for (let i = 0; i < TOURS; i++) {
    const bot = await robots([c.eleves[1]], c.seance, { camera: true, micro: true });
    console.log(`tour ${i + 1} : camarade entre (${bot.pages[0].etat.pistes})`);
    await attendre(18000);
    await bot.fermer(); console.log(`tour ${i + 1} : camarade sorti`);
    await attendre(18000);
  }
  veille = false; await veiller;
  const vu = sql(`select to_char(recu_le,'HH24:MI:SS') || ' ' || event_type from public.livekit_webhook_deliveries
    where detail->>'profile_id' = '${c.eleves[0].id}' and recu_le > '${t0}' order by recu_le`);
  const neg = await eleve.page.evaluate(() => window.__neg);
  console.log('negociations :', neg.map((n) => `${new Date(n.t).toISOString().slice(11, 19)} ${n.quoi}${n.erreur ? ` ${n.erreur}` : ''}`).join('\n  '));
  const sourd = neg.flatMap((n, i) => {
    if (n.quoi !== 'offre refusee (essai)') return [];
    const suite = neg.slice(i + 1).find((x) => x.quoi === 'distant offer');
    return suite ? [((suite.t - n.t) / 1000).toFixed(1)] : ['jamais'];
  });
  if (sourd.length) console.log(`secondes entre le refus et la liaison neuve : ${sourd.join(', ')}`);
  console.log(`lectures ou l'ecran dit a tort l'enseignant parti : ${fausses}`);
  console.log('eleve voit :', await eleve.lus(30));
  const sorties = (vu.match(/participant_left/g) ?? []).length;
  console.log(`evenements de l'eleve pendant que les autres bougent :\n${vu || '(aucun)'}`);
  console.log(sorties ? `ROUGE : l'eleve est sorti ${sorties} fois sans rien faire` : "VERT : l'eleve n'est jamais sorti");
  code = sorties ? 1 : 0;
} catch (e) { console.log('ECHEC', String(e.stack ?? e).slice(0, 800)); code = 2; } finally { for (const p of ouverts) await p.fermer().catch(() => {}); }
process.exit(code);
