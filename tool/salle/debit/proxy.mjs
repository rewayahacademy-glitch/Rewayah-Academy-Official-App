// Goulot TCP : un seul debit montant et un seul descendant pour signalisation + media.
import net from 'node:net'
const t0=Date.now(),PLAN=String(process.env.UP).split(',').map(x=>x.split(':').map(Number)).map(x=>x.length>1?x:[0,x[0]]);const UP=()=>{const t=(Date.now()-t0)/1000;let d=PLAN[0][1];for(const [a,b] of PLAN)if(t>=a)d=b;return d/8};const DOWN=+process.env.DOWN/8, RTT=+(process.env.RTT||200)
const ports=JSON.parse(process.env.PORTS) // [[ecoute,cible],...]
function goulot(debit){let libre=0
  return {async passer(n){const now=Date.now();libre=Math.max(libre,now)+n/debit()*1000;const d=libre-now;if(d>0)await new Promise(r=>setTimeout(r,d))}}}
const g={up:goulot(UP),down:goulot(()=>DOWN)}
function relier(src,dst,voie,nom){
  src.on('readable',async function lire(){ if(src._occ)return; src._occ=true
    try{ for(;;){const c=src.read(Math.min(1400,src.readableLength||1400))??src.read(); if(!c)break
      for(let i=0;i<c.length;i+=1400){const m=c.subarray(i,i+1400); await g[voie].passer(m.length)
        setTimeout(()=>{if(!dst.destroyed)dst.write(m)},RTT/2)} } } finally{src._occ=false}
    if(src.readableLength)src.emit('readable') })
  src.on('end',()=>setTimeout(()=>dst.end(),RTT)); src.on('error',()=>dst.destroy()); src.on('close',()=>setTimeout(()=>dst.destroy(),RTT*2)) }
for(const [e,c] of ports) net.createServer({highWaterMark:16384},s=>{const d=net.connect(c,c===7891?'192.0.2.2':'127.0.0.1');d.setNoDelay(true);s.setNoDelay(true);relier(s,d,'up',e);relier(d,s,'down',e)}).listen(e)
