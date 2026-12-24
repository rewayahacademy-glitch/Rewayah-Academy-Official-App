/* Le livre ouvert, écran « Lire » d'un téléphone : pris dans l'essai à toucher (outils/moushaf-essai). node lire.cjs <dossier de l'essai construit> <sortie>
 * Les pages sont celles de la session Supports, dans les formes choisies par le directeur (23/12/2026) : `docs/current/SUPPORTS-BIBLIOTHEQUE/images/pages/`, branche `claude/supports-vivants`, à copier dans `pages/` de l'essai
 * (`lettres-1`, `amma-3`, `invocations-1`, `invocations-9`). Les titres sont les noms approuvés ; les nombres de pages, ceux des livres d'enfant de Supports. */
const {chromium}=require('playwright'),fs=require('fs'),[,,D,OUT]=process.argv,T={html:'text/html',js:'text/javascript',json:'application/json',webp:'image/webp',woff2:'font/woff2',ttf:'font/ttf',otf:'font/otf'};
/* [sortie, livre, page, nom approuvé, ce que la page contient, pages en tout] */
const VUES=[['lire-lettres','apprendre',1,'Apprendre à lire',"Tout l'alphabet",253],['lire-amma','amma',3,"Juz 'Amma en grands mots",'النَّبَإ ١ - ٥',140],['lire-invocations','invocations',9,'Les invocations quotidiennes','Au réveil',19],['lire-invocations-1','invocations',1,'Les invocations quotidiennes','Avant de manger ou de boire',19]];
const serveur=require('http').createServer((q,r)=>{const f=D+decodeURIComponent(q.url.split('?')[0]).replace(/\/$/,'/index.html');if(!fs.existsSync(f)){r.writeHead(404);return r.end()}r.writeHead(200,{'content-type':T[f.split('.').pop()]||'text/plain'});r.end(f.endsWith('programme.js')?fs.readFileSync(f,'utf8').replace('n<1||n>8','n<1'):fs.readFileSync(f))}).listen(0,'127.0.0.1');
(async()=>{const b=await chromium.launch();fs.mkdirSync(OUT,{recursive:true});
 const c=await b.newContext({viewport:{width:412,height:892},hasTouch:true,isMobile:true,deviceScaleFactor:2,locale:'fr-FR'}),p=await c.newPage(),E=[];p.on('pageerror',e=>E.push(e.message));
  await p.goto(`http://127.0.0.1:${serveur.address().port}/`);await p.waitForSelector('.livre');await p.addStyleTag({content:'#essai{display:none!important}'});
  for(const [nom,k,n,titre,dit,total] of VUES){await p.evaluate(([k,n,titre,dit,total])=>{LIVRES.find(x=>x[0]===k)[1]=titre;const r=[];r[n-1]=dit;D.livres[k]=[total,r];montrer('biblio');biblio()},[k,n,titre,dit,total]);
   await p.evaluate(k=>{livreOuvert=k;montrer('imagier');imagier()},k);await p.evaluate(([n,total])=>{nI=n;$('#rgi').max=total;feuilleterI();$('#rgi').value=n},[n,total]);
   await p.waitForFunction(n=>{const i=[...document.querySelectorAll('.feuillet')].find(f=>+f.dataset.n===n)?.querySelector('img');return i&&i.complete&&i.naturalWidth>0},n);await p.evaluate(()=>document.fonts.ready);await p.waitForTimeout(350);
   await p.screenshot({path:`${OUT}/${nom}.png`});console.log(nom,JSON.stringify(E))}
 await b.close();serveur.close()})().catch(e=>{console.error(e);process.exit(1)});
