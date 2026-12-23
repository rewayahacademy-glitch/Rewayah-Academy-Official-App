const {chromium}=require('playwright'),fs=require('fs'),m=require('./motifs.js'),{n,P,pt,g,R}=m,D=__dirname;
const C={fond:'#4E2983',nuit:'#3A1F63',vif:'#6538E4',marque:'#8652E6',lav:'#DCCAFD',lav2:'#E8D8FF',blanc:'#FFFFFF',encre:'#110E20',papier:'#FBF9FF'};
const POL={zakhrfa:'polices/zakhrfa.ttf','zakhrfa-pleine':'polices/zakhrfa-pleine.ttf',kufi:'polices/kufi.ttf',naskh:'../../assets/fonts/UthmanTahaNaskh-Regular.otf',dm:'../../assets/fonts/DMSans-Variable.ttf'};
const css=()=>Object.entries(POL).map(([f,p])=>`@font-face{font-family:${f};src:url(data:font/ttf;base64,${fs.readFileSync(D+'/'+p).toString('base64')})${f==='dm'?';font-weight:100 1000':''}}`).join('');
const mot=(t,x,y,s,f,c,plus='')=>`<text x="${x}" y="${y}" font-family="${f}" font-size="${s}" fill="${c}" text-anchor="middle" direction="rtl" ${plus}>${t}</text>`;
/* un mot posé d'après son encre : centré sur (x,y), aussi grand que la boîte l'accepte (le calage se fait dans la page, `caler`) */
const boite=(x,y,w,h,t,...couches)=>`<g data-boite="${x},${y},${w},${h}">${couches.map(([f,c,dx=0,dy=0,trait=0])=>`<text x="${dx}" y="${dy}" font-family="${f}" font-size="200" fill="${c}" text-anchor="middle" direction="rtl"${trait?` stroke="${c}" stroke-width="${trait}" stroke-linejoin="round"`:''}>${t}</text>`).join('')}</g>`;
/* `gras` épaissit la lettre pleine d'un trait de sa couleur : le nom se lit mieux en petit (le directeur, 23/12/2026) */
const titre=(t,x,y,w,h,c,o,ombre,gras=0)=>boite(x,y,w,h,t,...(ombre?[['zakhrfa-pleine',ombre,4,6]]:[]),['zakhrfa-pleine',c,0,0,gras],['zakhrfa',o]);
/* le nom du livre dans la langue de la personne, sous le titre arabe : une ligne, ou deux si elle est longue, sans laisser un petit mot seul en bout de ligne ; `y` est le milieu du bloc ; `caler` la réduit si elle dépasse */
const couper=(t,s,max)=>{if(t.length*s*.54<=max)return[t];const m=t.split(' ');let b=null;for(let i=1;i<m.length;i++){const u=[m.slice(0,i).join(' '),m.slice(i).join(' ')],d=Math.max(u[0].length,u[1].length)+(m[i-1].length<3?9:0);if(!b||d<b[1])b=[u,d]}return b?b[0]:[t]};
const legende=(t,x,y,s,max,c,une,fond)=>{const L=une?[t]:couper(t,s,max);return L.map((l,i)=>`<text data-max="${max}" x="${x}" y="${n(y+(i-(L.length-1)/2)*s*1.16+s*.35)}" font-family="dm" font-size="${s}" font-weight="700" fill="${c}" text-anchor="middle"${fond?` stroke="${fond}" stroke-width="30" stroke-linejoin="round" paint-order="stroke"`:''}>${l}</text>`).join('')};
const caler=()=>{const c=document.createElement('canvas').getContext('2d');for(const g of document.querySelectorAll('[data-boite]')){const [x,y,w,h]=g.dataset.boite.split(',').map(Number),e=g.querySelector('text[x="0"]');c.font=`200px "${e.getAttribute('font-family')}"`;c.direction='rtl';c.textAlign='center';const m=c.measureText(e.textContent),L=m.actualBoundingBoxLeft,D=m.actualBoundingBoxRight,A=m.actualBoundingBoxAscent,B=m.actualBoundingBoxDescent,s=Math.min(w/(L+D),h/(A+B));g.setAttribute('transform',`translate(${x-s*(D-L)/2} ${y-s*(B-A)/2}) scale(${s})`)}for(const e of document.querySelectorAll('[data-max]')){const l=e.getComputedTextLength(),M=+e.dataset.max;if(l>M)e.setAttribute('font-size',e.getAttribute('font-size')*M/l)}};
/* le titre orné : la lettre pleine, puis l'arabesque de Médine posée dedans */
const orne=(t,x,y,s,c,o,ombre)=>(ombre?mot(t,x+s*.022,y+s*.03,s,'zakhrfa-pleine',ombre):'')+mot(t,x,y,s,'zakhrfa-pleine',c)+mot(t,x,y,s,'zakhrfa',o);
const defs=[],clip=(id,d)=>{defs.push(`<clipPath id="${id}"><path d="${d}"/></clipPath>`);return`clip-path="url(#${id})"`};
/* un cercle de rinceaux, k fois autour du centre, une fois sur deux en miroir */
const couronne=(cx,cy,r,rv,k,cT,cF,cC,dec=0)=>{let s='';for(let i=0;i<k;i++)for(const q of [1,-1]){const v=m.rinceau(rv,q,1.25,rv*.045),a=360/k*i+dec;s+=g(`translate(${n(cx)} ${n(cy)}) rotate(${n(a)}) translate(${n(r)} ${n(q*rv*1.12)}) rotate(${q*90})`,`<g stroke="${cT}">${v.tige}</g><g fill="${cF}">${v.feuilles}</g><g fill="${cC}">${v.coeur}</g>`)}return s};
const W=900,H=1200,X=W/2,Y=H/2;

module.exports={C,W,H,css,mot,orne,boite,titre,legende,caler,clip,defs,couronne};
