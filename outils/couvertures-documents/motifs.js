// Les ornements des couvertures : tout est calculé ici, aucun dessin n'est copié. Chaque fonction rend du SVG.
const R=Math.PI/180,n=x=>+x.toFixed(2),P=(cx,cy,r,a)=>[cx+r*Math.cos(a*R),cy+r*Math.sin(a*R)],pt=p=>n(p[0])+' '+n(p[1]);
const g=(t,s)=>`<g transform="${t}">${s}</g>`;
/* une feuille, de sa base (0,0) vers la droite ; l longueur, w demi-largeur, c courbure */
const feuille=(l,w,c=0)=>`M0 0C${n(l*.22)} ${n(-w*1.25+c*.2)} ${n(l*.68)} ${n(-w*1.05+c*.8)} ${n(l)} ${n(c)}C${n(l*.62)} ${n(w*.95+c*.7)} ${n(l*.2)} ${n(w*1.05+c*.15)} 0 0Z`;
/* demi-palmette : une feuille qui se retourne au bout, la lettre de base du rinceau */
const demi=(s)=>`M0 0C${n(s*.18)} ${n(-s*.42)} ${n(s*.62)} ${n(-s*.6)} ${n(s)} ${n(-s*.34)}C${n(s*.86)} ${n(-s*.36)} ${n(s*.74)} ${n(-s*.28)} ${n(s*.72)} ${n(-s*.14)}C${n(s*.92)} ${n(-s*.12)} ${n(s*1.02)} ${n(s*.02)} ${n(s*.96)} ${n(s*.18)}C${n(s*.82)} ${n(s*.04)} ${n(s*.62)} ${n(s*.06)} ${n(s*.5)} ${n(s*.16)}C${n(s*.32)} ${n(s*.3)} ${n(s*.1)} ${n(s*.2)} 0 0Z`;
/* palmette symétrique, pointe vers le haut : une goutte et deux volutes, comme un lis (jamais une feuille à cinq doigts) */
const palmette=(s)=>{const v=z=>`M0 ${n(s*.04)}C${n(z*s*.2)} ${n(-s*.02)} ${n(z*s*.36)} ${n(-s*.2)} ${n(z*s*.42)} ${n(-s*.56)}C${n(z*s*.6)} ${n(-s*.5)} ${n(z*s*.72)} ${n(-s*.3)} ${n(z*s*.6)} ${n(-s*.1)}C${n(z*s*.5)} ${n(s*.08)} ${n(z*s*.2)} ${n(s*.14)} 0 ${n(s*.04)}Z`;return`M0 ${n(-s*.06)}C${n(-s*.24)} ${n(-s*.34)} ${n(-s*.2)} ${n(-s*.66)} 0 ${n(-s)}C${n(s*.2)} ${n(-s*.66)} ${n(s*.24)} ${n(-s*.34)} 0 ${n(-s*.06)}Z`+v(1)+v(-1)};
/* rosace à k pétales */
const petales=(r0,r1,k,l=.9,dec=0)=>{let d='';for(let i=0;i<k;i++){const a=360/k*i+dec,h=180/k*l;d+=`M${pt(P(0,0,r0,a-h*.55))}Q${pt(P(0,0,(r0+r1)*.62,a-h*1.15))} ${pt(P(0,0,r1,a))}Q${pt(P(0,0,(r0+r1)*.62,a+h*1.15))} ${pt(P(0,0,r0,a+h*.55))}Z`}return d};
const rosace=(cx,cy,r,k,[a,b,c])=>g(`translate(${n(cx)} ${n(cy)})`,`<path d="${petales(r*.3,r,k)}" fill="${a}"/><path d="${petales(r*.24,r*.72,k,.8,180/k)}" fill="${b}"/><circle r="${n(r*.3)}" fill="${a}"/><circle r="${n(r*.17)}" fill="${c}"/>`);
/* un contour fait de lobes : pts = les creux, dans l'ordre ; b = le bombé */
const lobes=(pts,b=.6)=>'M'+pt(pts[0])+pts.map((p,i)=>{const q=pts[(i+1)%pts.length],c=Math.hypot(q[0]-p[0],q[1]-p[1]);return`A${n(c*b)} ${n(c*b)} 0 0 1 ${pt(q)}`}).join('')+'Z';
/* points à égale distance sur une courbe fermée f(t), t de 0 à 1 */
const egaux=(f,k,dec=0)=>{const N=1440,L=[0];let p=f(0);for(let i=1;i<=N;i++){const q=f(i/N);L.push(L[i-1]+Math.hypot(q[0]-p[0],q[1]-p[1]));p=q}const T=L[N],o=[];for(let j=0;j<k;j++){const v=((j+dec)/k*T)%T;let i=L.findIndex(x=>x>=v);if(i<1)i=1;const u=(v-L[i-1])/(L[i]-L[i-1]||1);o.push(f((i-1+u)/N))}return o};
const amande=(cx,cy,a,b,e=1.35)=>t=>{const w=t*2*Math.PI-Math.PI/2,c=Math.cos(w),s=Math.sin(w);return[cx+a*Math.sign(c)*Math.pow(Math.abs(c),e),cy+b*s]};
/* un rinceau : une tige en spirale, ses demi-palmettes, une fleur au cœur. r rayon, sens 1 ou -1 */
const rinceau=(r,sens,tours=1.35,ep=3)=>{let tige='',f='';const N=70,T=tours*360,rr=t=>r*Math.pow(1-t,.78)+r*.1,at=t=>[rr(t)*Math.cos(t*T*R)*1,sens*rr(t)*Math.sin(t*T*R)];
 for(let i=0;i<=N;i++)tige+=(i?'L':'M')+pt(at(i/N));
 for(const [t,s,c] of [[.05,.5,1],[.17,.46,-1],[.29,.44,1],[.41,.38,-1],[.54,.33,1],[.67,.27,-1]]){const p=at(t),q=at(t+.01),a=Math.atan2(q[1]-p[1],q[0]-p[0])/R;f+=g(`translate(${pt(p)}) rotate(${n(a+c*sens*-24)}) scale(1 ${c*sens})`,`<path d="${demi(r*s)}"/>`)}
 return{tige:`<path d="${tige}" fill="none" stroke-width="${ep}" stroke-linecap="round"/>`,feuilles:f,coeur:`<path d="${petales(r*.05,r*.2,6)}"/>`}};
/* guirlande : une tige qui ondule, des feuilles par paires, comme sur l'image du directeur */
const guirlande=(L,amp,k,coul,ep=2.4)=>{let t='M0 0',f='';const N=120,y=x=>amp*Math.sin(x/L*Math.PI*k);for(let i=1;i<=N;i++)t+='L'+n(L*i/N)+' '+n(y(L*i/N));
 for(let i=0;i<k*2;i++){const x=L*(i+.5)/(k*2),d=Math.atan2(y(x+1)-y(x),1)/R,s=i%2?1:-1;f+=g(`translate(${n(x)} ${n(y(x))}) rotate(${n(d+s*48)})`,`<path d="${feuille(amp*2.5,amp*.62,s*amp*.25)}" fill="${coul[1]}"/>`);if(i%2)f+=g(`translate(${n(x+L/(k*4))} ${n(y(x+L/(k*4)))}) rotate(${n(d-s*52)})`,`<path d="${feuille(amp*1.7,amp*.45)}" fill="${coul[2]||coul[1]}"/>`)}
 return`<path d="${t}" fill="none" stroke="${coul[0]}" stroke-width="${ep}" stroke-linecap="round"/>${f}`};
/* rectangle aux coins coupés */
const coupe=(x,y,w,h,c)=>`M${x+c} ${y}H${x+w-c}L${x+w} ${y+c}V${y+h-c}L${x+w-c} ${y+h}H${x+c}L${x} ${y+h-c}V${y+c}Z`;
/* le khatam : deux carrés tournés, et la trame d'étoiles à huit branches */
const etoile8=(cx,cy,r,dec=0)=>{let d='';for(let i=0;i<16;i++)d+=(i?'L':'M')+pt(P(cx,cy,i%2?r*.7654:r,i*22.5+dec));return d+'Z'};
const trame8=(w,h,s)=>{let d='';for(let y=-s;y<=h+s;y+=s)for(let x=-s;x<=w+s;x+=s)d+=etoile8(x,y,s*.5411);return d};
module.exports={R,n,P,pt,g,feuille,demi,palmette,petales,rosace,lobes,egaux,amande,rinceau,guirlande,coupe,etoile8,trame8};
/* une guirlande posée sur une courbe fermée f : la tige ondule de part et d'autre, une feuille à chaque bosse, une fleur tous les `fl` */
const guirlandeSur=(f,k,amp,[cT,cF,cG,cC],fl=2,ep=2.4,dec=0,t0=0,t1=1)=>{const N=900,p=[];const der=t=>{const a=f((t-.0015+1)%1),b=f((t+.0015)%1),L=Math.hypot(b[0]-a[0],b[1]-a[1]);return[(b[0]-a[0])/L,(b[1]-a[1])/L]};
 const E=egaux(f,N),w=i=>amp*Math.sin((i/N*k+dec)*2*Math.PI);let d='',o='';const no=i=>{const a=E[(i-2+N)%N],b=E[(i+2)%N],L=Math.hypot(b[0]-a[0],b[1]-a[1]);return[(b[0]-a[0])/L,(b[1]-a[1])/L]};const at=i=>{i=((i%N)+N)%N;const e=E[i],u=no(i);return[e[0]+u[1]*w(i),e[1]-u[0]*w(i)]};
 const i0=Math.round(t0*N),i1=Math.round(t1*N);for(let i=i0;i<=i1;i++)d+=(i>i0?'L':'M')+pt(at(i));
 for(let j=0;j<k*2;j++){const i=Math.round(((j+.5)/2-dec)/k*N),ii=((i%N)+N)%N;if(ii<i0||ii>i1)continue;const q=at(ii),u=no(ii),a=Math.atan2(u[1],u[0])/R,s=j%2?1:-1;
  if(j%fl===0&&cG)o+=rosace(q[0],q[1],amp*.92,8,[cG,cC,cF]);else o+=g(`translate(${pt(q)}) rotate(${n(a+s*58)})`,`<path d="${feuille(amp*2,amp*.52,s*amp*.2)}" fill="${cF}"/>`);
  const i2=Math.round((j/2-dec)/k*N),i3=((i2%N)+N)%N;if(i3<i0||i3>i1)continue;const z=at(i3),v=no(i3),c=Math.atan2(v[1],v[0])/R;for(const y of [1,-1])o+=g(`translate(${pt(z)}) rotate(${n(c+y*52)})`,`<path d="${feuille(amp*1.55,amp*.42,y*amp*.15)}" fill="${cF}"/>`)}
 return`<path d="${d}${t0===0&&t1===1?'Z':''}" fill="none" stroke="${cT}" stroke-width="${ep}" stroke-linecap="round"/>${o}`};
/* dans chaque lobe d'un contour, une palmette tournée vers le dehors ; pts = les creux ; ret = de combien rentrer */
const dansLobes=(pts,cx,cy,s,ret,coul,point)=>pts.map((p,i)=>{const q=pts[(i+1)%pts.length],x=(p[0]+q[0])/2,y=(p[1]+q[1])/2,nx=q[1]-p[1],ny=-(q[0]-p[0]),L=Math.hypot(nx,ny),z=((x-cx)*nx+(y-cy)*ny)>0?1:-1,ux=nx/L*z,uy=ny/L*z,a=Math.atan2(uy,ux)/R+90;
 return g(`translate(${n(x-ux*ret)} ${n(y-uy*ret)}) rotate(${n(a)})`,`<path d="${palmette(s)}" fill="${coul}"/>`)+(point?`<circle cx="${n(p[0]-((p[0]-cx)*.055))}" cy="${n(p[1]-((p[1]-cy)*.055))}" r="${n(s*.12)}" fill="${point}"/>`:'')}).join('');
Object.assign(module.exports,{guirlandeSur,dansLobes});
