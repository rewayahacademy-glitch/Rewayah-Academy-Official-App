const c=require('./couv.cjs'),m=require('./motifs.js'),{C,W,H,mot,titre,boite,legende,caler,clip,defs,couronne}=c,{n,P,pt,g}=m,X=W/2,Y=H/2;
/* q : fond, nuit (creux), vif (relief), marque (accent), lav (filets), lav2, blanc */
const Q={coran:{...C},
 violet:{...C,fond:'#6538E4',nuit:'#4E2983',vif:'#7A4BE6',marque:'#8652E6',lav:'#E8D8FF',papier:'#FBF9FF'},
 marque:{...C,fond:'#8652E6',nuit:'#6538E4',vif:'#7444E5',marque:'#8652E6',lav:'#F1E8FF',papier:'#FBF9FF'},
 lavande:{...C,fond:'#DCCAFD',nuit:'#C9AEFF',vif:'#D0B8FF',marque:'#8652E6',lav:'#4E2983',lav2:'#4E2983',blanc:'#4E2983',papier:'#FBF9FF',orn:'#DCCAFD'},
 nuit:{...C,fond:'#1D1433',nuit:'#110E20',vif:'#3A1F63',marque:'#8652E6',lav:'#DCCAFD'}};
/* une couleur par livre : une paire (encre, teinte) de la table `teintesIdentite` de l'application (lib/core/theme/app_palette.dart), celle que `teinteCouverture` emploie déjà. Les autres tons en sont des mélanges */
const hx=c=>[1,3,5].map(i=>parseInt(c.slice(i,i+2),16)),melange=(a,b,t)=>'#'+hx(a).map((v,i)=>Math.round(v+(hx(b)[i]-v)*t).toString(16).padStart(2,'0')).join('');
const paire=(e,t)=>({...C,fond:e,nuit:melange(e,'#000000',.3),vif:melange(e,t,.17),marque:melange(e,t,.42),lav:t,lav2:melange(t,'#ffffff',.4),papier:melange(t,'#ffffff',.72)});
Object.assign(Q,{terre:paire('#A44422','#F8D9CE'),magenta:paire('#A92385','#F8CEED'),or:paire('#737318','#F8F8CE'),eau:paire('#1F6B97','#CEE9F8'),vert:paire('#197A5A','#CEF8EA'),roi:paire('#2444AE','#AFBFF4')});
const contours=(cx,cy,a,h,k,e)=>m.egaux(m.amande(cx,cy,a,h,e),k);
const fleuron=(x,y,q)=>g(`translate(${x} ${y})`,m.guirlande(84,6,2,[q.lav,q.lav,q.marque],2)+g('scale(-1 1)',m.guirlande(84,6,2,[q.lav,q.lav,q.marque],2)))+m.rosace(x,y,22,12,[q.lav,q.marque,q.nuit]);
const S={
 /* 1. la reliure : bordure, écoinçons, grand médaillon */
 reliure(T,q=Q.coran){let s=`<rect width="${W}" height="${H}" fill="${q.fond}"/><rect x="24" y="24" width="${W-48}" height="${H-48}" fill="${q.nuit}" stroke="${q.lav}" stroke-width="4"/>`;
  const f=t=>{const w=W-108,h=H-108,L=2*(w+h),d=((t*L)+w/2)%L;if(d<w)return[54+d,54];if(d<w+h)return[54+w,54+d-w];if(d<2*w+h)return[54+w-(d-w-h),54+h];return[54,54+h-(d-2*w-h)]};
  s+=m.guirlandeSur(f,40,9,[q.marque,q.marque,q.lav,q.marque],2,2.2,.25);for(const [x,y] of [[54,54],[W-54,54],[54,H-54],[W-54,H-54]])s+=`<rect x="${x-30}" y="${y-28}" width="60" height="58" fill="${q.nuit}"/>`+m.rosace(x,y,23,12,[q.lav,q.marque,q.nuit]);s+=`<rect x="24" y="24" width="${W-48}" height="${H-48}" fill="none" stroke="${q.lav}" stroke-width="4"/>`;
  s+=`<rect x="84" y="84" width="${W-168}" height="${H-168}" fill="${q.fond}" stroke="${q.lav}" stroke-width="3.4"/><rect x="95" y="95" width="${W-190}" height="${H-190}" fill="none" stroke="${q.lav}" stroke-width="1.4"/>`;
  const quart=(cx,cy,a0,id)=>{const r=204,o=[];for(let i=0;i<=6;i++)o.push(P(cx,cy,r,a0+15*i));const arc=(rr,k)=>{const z=[];for(let i=0;i<=k;i++)z.push(P(cx,cy,rr,a0+90/k*i));return z},bord=(z,b=.6)=>'M'+pt([cx,cy])+'L'+pt(z[0])+z.slice(1).map((p,i)=>{const w=z[i],l=Math.hypot(p[0]-w[0],p[1]-w[1])*b;return`A${n(l)} ${n(l)} 0 0 1 ${pt(p)}`}).join('')+'Z',d=bord(o);
   let u=`<path d="${d}" fill="${q.vif}"/>`;for(let i=0;i<6;i++){const a=a0+15*(i+.5),z=P(cx,cy,r-34,a);u+=g(`translate(${pt(z)}) rotate(${n(a+90)})`,`<path d="${m.palmette(30)}" fill="${q.lav}"/>`)}
   u+=`<path d="${bord(arc(r-60,6))}" fill="${q.nuit}" stroke="${q.lav}" stroke-width="2.4"/>`;for(let i=0;i<6;i++){const a=a0+15*(i+.5),z=P(cx,cy,r-80,a);u+=i%2?m.rosace(z[0],z[1],12,8,[q.lav,q.marque,q.nuit]):g(`translate(${pt(z)}) rotate(${n(a+90)})`,`<path d="${m.palmette(20)}" fill="${q.marque}"/>`)}
   u+=g(`translate(${cx} ${cy})`,`<path d="${m.petales(20,92,20,.95,9)}" fill="${q.lav}"/><path d="${m.petales(18,66,20,.9)}" fill="${q.marque}"/><circle r="28" fill="${q.lav}"/><circle r="18" fill="${q.nuit}"/>`);
   return`<g ${clip(id,d)}>${u}</g><path d="${d}" fill="none" stroke="${q.lav}" stroke-width="3"/>`};
  s+=quart(102,102,0,'k1')+quart(W-102,102,90,'k2')+quart(W-102,H-102,180,'k3')+quart(102,H-102,270,'k4');
  const a=314,h=392,E=1.1,o1=contours(X,Y,a,h,24,E),o2=contours(X,Y,a-55,h-60,24,E),o3=contours(X,Y,a-79,h-90,20,1);
  for(const z of [1,-1])s+=g(`translate(${X} ${Y+z*(h+2)}) scale(1 ${z})`,`<path d="M0 -6L26 26L0 74L-26 26Z" fill="${q.vif}" stroke="${q.lav}" stroke-width="3"/>${m.rosace(0,28,14,8,[q.lav,q.marque,q.nuit])}`);
  s+=`<path d="${m.lobes(o1,.6)}" fill="${q.lav}"/><path d="${m.lobes(contours(X,Y,a-6,h-6,24,E),.6)}" fill="${q.vif}"/>${m.dansLobes(o1,X,Y,36,40,q.lav,q.lav)}<path d="${m.lobes(o2,.6)}" fill="${q.nuit}" stroke="${q.lav}" stroke-width="3"/>`;
  s+=m.guirlandeSur(m.amande(X,Y,a-72,h-79,E),16,7,[q.marque,q.marque,null,null],2,2);
  s+=`<path d="${m.lobes(o3,.6)}" fill="${q.fond}" stroke="${q.lav}" stroke-width="3"/>`;
  const td=T.motif&&T.t2,o=q.orn||q.marque;
  if(T.tr){if(T.motif)s+=T.motif(X,Y-(td?210:174),q,(T.kr||.78)*(td?.72:.96));
   s+=td?titre(T.t1,X,Y-70,370,132,q.blanc,o)+titre(T.t2,X,Y+44,370,118,q.blanc,o)+legende(T.tr,X,Y+162,42,350,q.blanc)+fleuron(X,Y+252,q)
    :T.t2?fleuron(X,Y-230,q)+titre(T.t1,X,Y-114,366,172,q.blanc,o)+titre(T.t2,X,Y+24,366,154,q.blanc,o)+legende(T.tr,X,Y+141,46,360,q.blanc)+mot(T.sous,X,Y+204,T.sr||32,'naskh',q.lav2)+fleuron(X,Y+251,q)
    :titre(T.t1,X,Y+14,392,170,q.blanc,o)+legende(T.tr,X,Y+160,44,356,q.blanc)+fleuron(X,Y+248,q);return s}
  if(T.motif)s+=T.motif(X,Y-(td?192:164),q,(T.kr||.78)*(td?.8:1));
  s+=td?fleuron(X,Y+246,q)+titre(T.t1,X,Y-34,370,148,q.blanc,o)+titre(T.t2,X,Y+98,370,132,q.blanc,o):T.t2?fleuron(X,Y-226,q)+fleuron(X,Y+238,q)+titre(T.t1,X,Y-92,366,196,q.blanc,o)+titre(T.t2,X,Y+66,366,176,q.blanc,o):fleuron(X,Y+238,q)+titre(T.t1,X,Y+40,392,190,q.blanc,o);
  if(T.sous)s+=mot(T.sous,X,Y+(td?202:186),T.sr||36,'naskh',q.lav2);return s},
 /* 2. d'après son image : filets fins, coins coupés, rameaux, rosaces ; clair ou foncé */
 jardin(T,q=Q.coran,clair=true){const F=clair?q.nuit===C.nuit?C.fond:q.nuit:q.blanc,L=clair?q.marque:q.lav,V=clair?q.lav==='#4E2983'?'#C9AEFF':C.lav:q.marque,P0=clair?q.papier:q.fond,cL=clair?F:q.blanc,cO=clair?C.lav:melange(q.blanc,q.fond,.34),nom=(t,y,w,h)=>titre(t,X,y,w,h,cL,cO,null,7);let s=`<rect width="${W}" height="${H}" fill="${P0}"/>`;
  s+=`<rect x="34" y="34" width="${W-68}" height="${H-68}" fill="none" stroke="${F}" stroke-width="3.4"/><rect x="45" y="45" width="${W-90}" height="${H-90}" fill="none" stroke="${L}" stroke-width="1.6"/>`;
  const ro=(x,y,r,k=12)=>m.rosace(x,y,r,k,[L,V,F]),cadre=(x,y,w,h,k)=>`<path d="${m.coupe(x,y,w,h,k)}" fill="${P0}" stroke="${F}" stroke-width="3.4"/><path d="${m.coupe(x+11,y+11,w-22,h-22,k-4)}" fill="none" stroke="${L}" stroke-width="1.6"/>`+[[x+k/2,y+k/2],[x+w-k/2,y+k/2],[x+k/2,y+h-k/2],[x+w-k/2,y+h-k/2]].map(p=>ro(p[0],p[1],18)).join('');
  const gir=(x,y,l,am=9)=>`<rect x="${x-l/2-6}" y="${y-20}" width="${l+12}" height="40" fill="${P0}"/>`+g(`translate(${x} ${y})`,m.guirlande(l/2,am,3,[F,L,V])+g('scale(-1 1)',m.guirlande(l/2,am,3,[F,L,V])))+ro(x-l/2,y,12)+ro(x+l/2,y,12)+ro(x,y,36,16);
  for(const p of [[34,34],[W-34,34],[34,H-34],[W-34,H-34]])s+=ro(p[0],p[1],27,16);
  s+=gir(X,39,320)+gir(X,H-39,320)+g(`translate(39 ${Y}) rotate(90)`,gir(0,0,320))+g(`translate(${W-39} ${Y}) rotate(90)`,gir(0,0,320));
  const rameau=(y,z0)=>{let o='';for(const z of [1,-1])o+=g(`translate(${X} ${y}) scale(${z} ${z0})`,[142,214].map(x=>`<path d="M${x-14} -2Q${x-2} 10 ${x+2} 22" fill="none" stroke="${F}" stroke-width="2.4"/><ellipse cx="${x+3}" cy="30" rx="8.5" ry="11" fill="${F}"/>`).join('')+`<path d="M50 0C120 -16 200 12 306 -6" fill="none" stroke="${F}" stroke-width="3.2"/>`+[72,110,148,186,224,260].map((x,i)=>g(`translate(${x} ${n(-6+3*Math.sin(i))}) rotate(-36)`,`<path d="${m.feuille(50,11,3)}" fill="${i%2?V:L}"/>`)+g(`translate(${x+6} ${n(-3+3*Math.sin(i))}) rotate(32)`,`<path d="${m.feuille(47,10.5,-3)}" fill="${i%2?L:V}"/>`)).join('')+g('translate(296 -5) rotate(-8)',`<path d="${m.feuille(44,9)}" fill="${L}"/>`));return o+ro(X,y,54,18)};
  s+=rameau(144,1)+rameau(H-144,-1);
  /* le nom d'abord (le directeur, 23/12/2026, sur ce style : « il faut juste augmenter un peu la lisibilité des noms ») : le même cadre pour les huit livres, le titre aussi grand que le cadre le permet, épaissi, et l'arabesque des lettres en ton léger */
  const td=T.t2&&T.motif;s+=cadre(94,226,W-188,582,56)+gir(X,231,320)+gir(X,803,320);
  if(T.motif)s+=T.motif(X,td?T.haut||324:350,{...q,lav:L,lav2:F,blanc:cL,fond:P0,vif:clair?C.lav:q.vif,marque:clair?q.marque:q.marque,nuit:clair?P0:q.nuit},td?.6:.8);
  const [y1,h1,y2,h2]=T.pose||[476,178,662,176];s+=td?nom(T.t1,y1,620,h1)+nom(T.t2,y2,620,h2):T.t2?nom(T.t1,386,600,226)+nom(T.t2,598,600,202)+mot(T.sous,X,749,44,'naskh',cL):nom(T.t1,604,640,272);
  /* la bande : toujours au même endroit (852 à 970 sur 1200), aussi large que le cadre. Vide dans l'image que l'application reçoit : c'est elle qui y pose le nom, dans la langue de la personne */
  const yb=852;s+=cadre(94,yb,W-188,118,32);if(T.bande)return s;s+=T.arabe?mot(T.tr,X,yb+76,50,'naskh',cL):legende(T.tr||'',X,yb+59,60,624,cL,true);return s},
 /* 3. la trame d'étoiles et le coufique */
 etoiles(T,q=Q.coran){let s=`<rect width="${W}" height="${H}" fill="${q.fond}"/><path d="${m.trame8(W,H,150)}" fill="none" stroke="${q.marque}" stroke-width="3" opacity=".8"/><rect x="16" y="16" width="${W-32}" height="${H-32}" fill="none" stroke="${q.fond}" stroke-width="34"/>`;
  s+=`<rect x="30" y="30" width="${W-60}" height="${H-60}" fill="none" stroke="${q.lav}" stroke-width="5"/><rect x="45" y="45" width="${W-90}" height="${H-90}" fill="none" stroke="${q.lav}" stroke-width="1.6"/>`;
  s+=`<path d="${m.etoile8(X,Y,408,22.5)}" fill="${q.lav}"/><path d="${m.etoile8(X,Y,395,22.5)}" fill="${q.vif}"/><path d="${m.etoile8(X,Y,360,22.5)}" fill="${q.nuit}" stroke="${q.lav}" stroke-width="3"/>`;
  for(let i=0;i<8;i++){const p=P(X,Y,346,45*i);s+=m.rosace(p[0],p[1],15,8,[q.lav,q.marque,q.nuit])}
  s+=T.t2?boite(X,Y-92,330,190,T.t1,['kufi',q.blanc])+boite(X,Y+62,390,170,T.t2,['kufi',q.blanc]):(T.motif?T.motif(X,Y-150,q,.72):'')+boite(X,Y+(T.motif?50:0),400,190,T.t1,['kufi',q.blanc]);if(T.tr)s+=legende(T.tr,X,Y+182,42,380,q.blanc);else if(T.sous)s+=mot(T.sous,X,Y+186,34,'naskh',q.lav2);return s},
 /* 4. la lettre prend toute la page */
 lettre(T,q=Q.coran){let s=`<rect width="${W}" height="${H}" fill="${q.fond}"/><g opacity=".62">${couronne(X,Y+(T.motif?70:0),330,120,8,q.vif,q.vif,q.marque,22.5)}</g>`;
  s+=`<path d="${m.coupe(30,30,W-60,H-60,64)}" fill="none" stroke="${q.lav}" stroke-width="5"/><path d="${m.coupe(46,46,W-92,H-92,58)}" fill="none" stroke="${q.lav}" stroke-width="1.6"/>`;
  for(const p of [[62,62],[W-62,62],[62,H-62],[W-62,H-62]])s+=m.rosace(p[0],p[1],32,14,[q.lav,q.marque,q.nuit]);
  const fl=(y,z=1)=>g(`translate(${X} ${y})`,m.guirlande(200,11,3,[q.lav,q.lav,q.marque],3)+g('scale(-1 1)',m.guirlande(200,11,3,[q.lav,q.lav,q.marque],3)))+m.rosace(X,y,48,16,[q.lav,q.marque,q.nuit])+m.rosace(X-200,y,15,8,[q.lav,q.marque,q.nuit])+m.rosace(X+200,y,15,8,[q.lav,q.marque,q.nuit]);
  const o=q.orn||q.marque,om=q.ombre===undefined?q.nuit:q.ombre;
  const td=T.motif&&T.t2;if(T.motif)s+=T.motif(X,td?258:300,q,td?1.05:1.25)+fl(H-150);else s+=fl(176)+fl(H-176);
  s+=td?titre(T.t1,X,Y-32,664,240,q.blanc,o,om)+titre(T.t2,X,Y+190,664,220,q.blanc,o,om):T.t2&&T.tr?titre(T.t1,X,Y-164,664,310,q.blanc,o,om)+titre(T.t2,X,Y+84,664,280,q.blanc,o,om):T.t2?titre(T.t1,X,Y-140,664,330,q.blanc,o,om)+titre(T.t2,X,Y+124,664,300,q.blanc,o,om):titre(T.t1,X,Y+(T.motif?90:0),680,T.tr?316:330,q.blanc,o,om);
  if(T.tr)return s+legende(T.tr,X,T.motif?948:878,60,690,q.blanc,true,q.fond)+(T.motif?'':mot(T.sous,X,952,42,'naskh',q.lav2));
  if(T.sous)s+=mot(T.sous,X,H-(T.motif?232:262),T.ss||46,'naskh',q.lav2);return s}};
const rendre=async(L,ech=1,dossier=__dirname+'/sorties')=>{require('fs').mkdirSync(dossier,{recursive:true});const {chromium}=require('playwright'),b=await chromium.launch(),p=await b.newPage({viewport:{width:W,height:H},deviceScaleFactor:ech});await p.setContent(`<style>${c.css()}body{margin:0}svg{display:block}</style><div id="z"></div>`);
 for(const [nom,f] of L){defs.length=0;const s=f();await p.evaluate(([w,h,d,x])=>{document.getElementById('z').innerHTML=`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}"><defs>${d}</defs>${x}</svg>`},[W,H,defs.join(''),s]);await p.evaluate(f=>Promise.all(f.map(x=>document.fonts.load(`${x==='dm'?700:400} 20px "${x}"`,x==='dm'?'Aé':'ا'))),['zakhrfa','zakhrfa-pleine','kufi','naskh','dm']);await p.evaluate(caler);await p.waitForTimeout(80);await p.screenshot({path:`${dossier}/${nom}.png`})}await b.close()};
module.exports={S,Q,rendre};
