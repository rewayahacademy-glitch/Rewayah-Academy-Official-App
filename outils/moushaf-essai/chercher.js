/* Une seule recherche : page, juz, 2:255, nom de sourate, mots du Coran en arabe (sans voyelles) ou comme on les entend.
   V : [{s,a,p,mots}] dans l'ordre du Coran ; NOMS : [[nom, arabe, nombre de versets]] ; debutS, debutJ : première page de chaque sourate, de chaque juz. */
const Recherche=(V,VI,NOMS,debutS,debutJ,NBP)=>{
const SIGNES=/[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u08D3-\u08FF\u0640\u200B-\u200F\u2060\uFEFF]/g;
const base=w=>w.replace(SIGNES,'').replace(/[ٱأإآ]/g,'ا').replace(/ى/g,'ي').replace(/ة/g,'ه').replace(/ؤ/g,'و').replace(/ئ/g,'ي').replace(/ء/g,'');
const plein=w=>base(w.replace(/و\u0670/g,'ا').replace(/ى\u0670/g,'ى').replace(/\u0670/g,'ا'));
const maigre=w=>base(w).replace(/[اي]/g,'').replace(/(.)\1+/g,'$1');
/* ---- le son : la même écriture pour l'arabe voyellé et pour ce que tape une famille ---- */
const SON={ب:'b',ت:'t',ث:'t',ج:'j',ح:'h',خ:'X',د:'d',ذ:'d',ر:'r',ز:'z',س:'s',ش:'S',ص:'s',ض:'d',ط:'t',ظ:'d',غ:'G',ف:'f',ق:'k',ك:'k',ل:'l',م:'m',ن:'n',ه:'h',ة:'t'};
const VOY={'\u064E':'a','\u064F':'u','\u0650':'i','\u064B':'an','\u064C':'un','\u064D':'in','\u08F0':'an','\u08F1':'un','\u08F2':'in','\u0657':'an','\u065E':'un','\u0656':'in','\u0670':'a'},MARQUE=/[\u064B-\u0652\u0656\u0657\u065E\u06E1\u08F0-\u08F2]/;
const OUVERTES={الم:'aliflammim',المص:'aliflammimsad',الر:'aliflamra',المر:'aliflammimra',كهيعص:'kafhaiainsad',طه:'taha',طسم:'tasinmim',طس:'tasin',يس:'iasin',ص:'sad',حم:'hamim',عسق:'ainsinkaf',ق:'kaf',ن:'nun'};
const serre=s=>s.replace(/(.)\1+/g,'$1');
const dire=(w,debut)=>{let r='';const L=[...w];for(let i=0;i<L.length;i++){const c=L[i],s=L[i+1]||'',marque=MARQUE.test(s)||(s==='\u0653'&&MARQUE.test(L[i+2]||''));
 if(VOY[c]){r+=VOY[c];continue}
 if(c==='ٱ'){if(L[i+1]==='ل'&&!MARQUE.test(L[i+2]||'')&&SON[L[i+2]]&&(L[i+3]==='\u0651'||L[i+4]==='\u0651')){r+=debut?'a':'';i++;continue}if(debut)r+=L[i+1]==='ل'?'a':'i';continue}
 if(c==='و'||c==='ي'||c==='ى'){if(s==='\u0670')continue;if(marque)r+=c==='و'?'u':'i';continue}
 if(SON[c])r+=SON[c]}
 return r};
const os=s=>s.replace(/[aiu]/g,'');
const entendu=q=>q.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g,'').replace(/[‘’'`ʿʾ]/g,'').replace(/([bcdfgjklmnqrstwz])e(?=[\s-]|$)/g,'$1').replace(/c(?=[eiy])/g,'s').replace(/dj/g,'j').replace(/ch|sh/g,'S').replace(/kh|5/g,'X').replace(/gh/g,'G').replace(/th/g,'t').replace(/dh/g,'d').replace(/ou|oo/g,'u').replace(/ee/g,'i').replace(/7/g,'h').replace(/[q9c]/g,'k').replace(/w/g,'u').replace(/[ye]/g,'i').replace(/o/g,'u').replace(/[^bdfghijklmnrstzuaXSG]/g,'');
/* ---- l'index : un texte par verset, et pour chaque lettre le mot d'où elle vient ---- */
const IDX={A:[],B:[],C:[],son:[],squel:[]},un=(v,fn,sep)=>{let t='';const o=[];v.mots.forEach((m,i)=>{const x=fn(m,i,v);if(!x)return;if(sep&&t){t+=' ';o.push(-1)}for(const c of x){if(!sep&&t.at(-1)===c)continue;t+=c;o.push(i)}});return{t,o}};
 const ditMot=(m,i,v)=>(i===0&&(v.a===1||(v.s===42&&v.a===2))&&!/[\u064E-\u0650]/.test(m)&&OUVERTES[base(m)])||dire(m,i===0);
const indexer=n=>{const v=V[n],s=un(v,ditMot);let x='';const y=[];for(let i=0;i<s.t.length;i++){if('aiu'.includes(s.t[i])||x.at(-1)===s.t[i])continue;x+=s.t[i];y.push(s.o[i])}IDX.son[n]=s;IDX.squel[n]={t:x,o:y};IDX.A[n]=un(v,base,1);IDX.B[n]=un(v,plein,1);IDX.C[n]=un(v,maigre,1)};
const index=()=>{for(let n=IDX.A.length;n<V.length;n++)indexer(n);return IDX},preparer=(pas=250)=>{const n=IDX.A.length;if(n>=V.length)return;for(let k=n;k<Math.min(V.length,n+pas);k++)indexer(k);setTimeout(()=>preparer(pas),12)};
/* r : 0 au début d'un verset, 1 au début d'un mot, 2 ailleurs */
const dans=(K,q)=>{const R=[];for(let i=0;i<K.length;i++){const p=K[i].t.indexOf(q);if(p<0)continue;const o=K[i].o.slice(p,p+q.length).filter(x=>x>=0);R.push({i,v:V[i],de:o[0],a:o.at(-1),r:p===0?0:K[i].o[p-1]!==K[i].o[p]?1:2})}return R};
/* une phrase qui passe d'un verset au suivant */
const suite=(K,q,sep)=>{const R=[];for(let i=0;i<K.length-1;i++){let s=K[i].t;const n=s.length;for(let k=1;k<4&&V[i+k]&&V[i+k].s===V[i].s;k++){const x=K[i+k].t;s+=sep?' '+x:s.at(-1)===x[0]?x.slice(1):x}const p=s.indexOf(q);if(p<0||p>=n)continue;const o=K[i].o.slice(p).filter(x=>x>=0);if(o.length)R.push({i,v:V[i],de:o[0],a:o.at(-1),r:p===0?0:1,suite:true})}return R};
const ecart=(a,b)=>{let p=Array.from({length:b.length+1},(_,i)=>i);for(let i=1;i<=a.length;i++){const l=[i];for(let j=1;j<=b.length;j++)l[j]=Math.min(p[j]+1,l[j-1]+1,p[j-1]+(a[i-1]===b[j-1]?0:1));p=l}return p[b.length]};
/* une faute sur cinq lettres : le passage le plus proche dans chaque verset */
const proches=(K,q,max)=>{const R=[],n=q.length;for(let i=0;i<K.length;i++){const t=K[i].t;let p=Array.from({length:n+1},(_,k)=>k),d=Array(n+1).fill(0),m=max+1,fin=0,deb=0;for(let j=1;j<=t.length;j++){const l=[0],e=[j];for(let k=1;k<=n;k++){const s=p[k-1]+(t[j-1]===q[k-1]?0:1),h=l[k-1]+1,g=p[k]+1;if(s<=h&&s<=g){l[k]=s;e[k]=d[k-1]}else if(g<=h){l[k]=g;e[k]=d[k]}else{l[k]=h;e[k]=e[k-1]}}p=l;d=e;if(l[n]<m){m=l[n];fin=j;deb=e[n]}}if(m<=max){const o=K[i].o.slice(deb,fin).filter(x=>x>=0);if(o.length)R.push({i,v:V[i],de:o[0],a:o.at(-1),m})}}return R};
const union=(...L)=>{const vus=new Set,R=[];for(const l of L)for(const r of l)if(!vus.has(r.i)){vus.add(r.i);R.push(r)}return R},ordre=l=>l.sort((a,b)=>(a.r||0)-(b.r||0)||a.i-b.i);
const versets=q=>{const X=index();
 if(/[\u0600-\u06FF]/.test(q)){const M=q.trim().split(/\s+/),n=M.map(base).filter(Boolean).join(' ');if(n.replace(/ /g,'').length<2)return[];const n2=M.map(plein).join(' ');let r=ordre(union(dans(X.A,n),dans(X.B,n2)));if(!r.length&&M.length>2)r=ordre(union(suite(X.A,n,1),suite(X.B,n2,1)));if(r.length)return r;const c=M.map(maigre).filter(Boolean).join(' '),l=c.replace(/ /g,'').length;if(l<3)return[];let z=ordre(dans(X.C,c));if(!z.length&&M.length>2)z=ordre(suite(X.C,c,1));return z.length||l<5?z:proches(X.C,c,Math.floor(l/5)).sort((a,b)=>a.m-b.m||a.i-b.i)}
 const e=serre(entendu(q)),s=serre(os(e));if(s.length<2||e.length<5)return[];let exact=ordre(union(dans(X.son,e),dans(X.son,e.replace(/^[aiu]/,''))));
 const note=r=>{const {t,o}=X.son[r.i],x=o.indexOf(r.de),y=o.lastIndexOf(r.a);r.m=ecart(e,t.slice(x,y+1))/e.length;return r};
 let autres=s.length<3?[]:dans(X.squel,s).map(note).filter(r=>r.m<(s.length<4?.34:.6));if(!exact.length&&!autres.length&&s.length>5)exact=ordre(union(suite(X.son,e),suite(X.squel,s)));if(!exact.length&&!autres.length&&s.length>4)autres=proches(X.squel,s,Math.max(1,Math.floor(s.length/5))).map(note).filter(r=>r.m<.55);
 return union(exact,autres.sort((a,b)=>Math.round(a.m*8)-Math.round(b.m*8)||a.i-b.i))};
/* ---- les noms des sourates, écrits comme chacun les écrit ---- */
const ART=/^(al|an|as|ash|ach|at|ath|ad|adh|ar|az|el|en|es|ech|et|ed|er|ez|l)[- ]+/,cle=s=>{let x=s.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g,'').replace(/[‘’'`ʿʾ]/g,'').trim().replace(/^(sourate|surah|surat|sura|sourat)\s+/,'').replace(ART,'');x=serre(entendu(x));return{x,o:serre(x.replace(/[aiu]/g,''))}};
const CLES=NOMS.map(x=>cle(x[0])),AUSSI={mumin:40,gafir:40,isra:17,'bani israil':17,iqra:96,amma:78,'inchirah':94,'alam nachrah':94,insan:76,dahr:76,tabarak:67,lahab:111,'abi lahab':111,'touba':9,'baraa':9,ghafir:40,hamim:41,'ha mim':41,'yasin':36,'taha':20,'fatir':35,sad:38,qaf:50,nun:68,noun:68};
const sourates=q=>{if(/[\u0600-\u06FF]/.test(q)){const b=base(q).replace(/^سوره\s+/,'').replace(/ /g,''),R=[];if(b.length>1)NOMS.forEach((x,i)=>{const a=base(x[1]).replace(/ /g,''),c=a.replace(/^ال/,'');if(a===b||c===b)R.unshift(i+1);else if(b.length>2&&a.includes(b))R.push(i+1)});return R}
 const c=cle(q),c2=cle(q.toLowerCase().replace(/^\s*(sourate|surah|surat|sura|sourat)\s+/,'').replace(/^(al|an|as|ach|ash|at|ad|ar|az|el)(?=[a-z]{3})/,'')),N=[];if(c.x.length<2)return[];NOMS.forEach((_,i)=>{const n=CLES[i];let m=9;for(const k of [c,c2]){if(!k.x)continue;if(n.x===k.x)m=Math.min(m,0);else if(k.o&&n.o===k.o&&ecart(n.x,k.x)<=2)m=Math.min(m,1+ecart(n.x,k.x)/10);else if(k.x.length>2&&n.x.startsWith(k.x))m=Math.min(m,2);else if(k.x.length>3&&n.x.includes(k.x))m=Math.min(m,3);else if(k.o.length>2&&n.o===k.o)m=Math.min(m,4);else if(k.x.length>4&&ecart(n.x,k.x)<=1)m=Math.min(m,5)}if(m<9)N.push([m,i+1])});
 const al=AUSSI[q.toLowerCase().trim()];if(al)N.push([-1,al]);const mieux=Math.min(...N.map(x=>x[0]));return[...new Set(N.filter(x=>mieux>1.5||x[0]<=Math.max(2,mieux)).sort((a,b)=>a[0]-b[0]||a[1]-b[1]).map(x=>x[1]))]};
const chercher=q0=>{const q=q0.trim().replace(/[٠-٩]/g,c=>'٠١٢٣٤٥٦٧٨٩'.indexOf(c)),R={lieux:[],sourates:[],versets:[]};if(!q)return null;let m=/^(\d{1,3})\s*[:.\/ -]\s*(\d{1,3})$/.exec(q);if(m){const v=VI[+m[1]+':'+ +m[2]];if(v)R.versets.push({v,de:-1,a:-1});return R}
 m=/^(?:juz|juzz|djouz|جزء|الجزء)\s*(\d{1,2})$/i.exec(q);if(m){if(debutJ[+m[1]])R.lieux.push(['Juz '+m[1],debutJ[+m[1]]]);return R}
 m=/^(page|p|صفحة)?\s*(\d{1,3})$/i.exec(q);if(m){const n=+m[2];if(n>=1&&n<=NBP)R.lieux.push(['Page '+n,n]);if(!m[1]){if(n>=1&&n<=30)R.lieux.push(['Juz '+n,debutJ[n]]);if(n>=1&&n<=114)R.sourates.push(n)}return R}
 m=/^(.*[^\d\s:])\s*[:, ]\s*(\d{1,3})$/.exec(q);if(m){const s=sourates(m[1])[0],v=s&&VI[s+':'+ +m[2]];if(v){R.versets.push({v,de:-1,a:-1});return R}}
 R.sourates=sourates(q);R.versets=versets(q);return R};
return{chercher,index,preparer,versets,sourates}};
if(typeof module!=='undefined')module.exports=Recherche;
