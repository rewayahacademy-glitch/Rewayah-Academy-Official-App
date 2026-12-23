/* La page, avec les noms des livres pris à leur seule source (../couvertures/collection.cjs). node batir.cjs <dossier de la page> */
const fs=require('fs'),{L,NOMS}=require('../couvertures/collection.cjs'),D=process.argv[2];
const noms=L.map(([k,T])=>({k,titre:[T.t1,T.t2].filter(Boolean).join(' '),...Object.fromEntries(Object.keys(NOMS).map(l=>[l,NOMS[l][k]])),...(k==='moushaf'?{dedans:T.sous}:{})}));
const t=fs.readFileSync(__dirname+'/page.html','utf8');if(!t.includes('/*NOMS*/[]'))throw new Error('repère absent');fs.writeFileSync(D+'/index.html',t.replace('/*NOMS*/[]',JSON.stringify(noms).replace(/</g,'\\u003c')));console.log(noms.length,'noms');
