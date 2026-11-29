const map=document.querySelector('#map');let active=false,keys={},x=.5,y=.5,dx=0,dy=0,panX=0,panY=0,zoom=0,drag=null,moved=false,click=false,dirty=false,busy=false;
const post=(name,data)=>fetch(`https://${GetParentResourceName()}/${name}`,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(data)});
let generation=0;
function reset(){if(document.pointerLockElement===map)document.exitPointerLock();keys={};drag=null;dx=dy=panX=panY=zoom=0;click=false;dirty=true;}
window.addEventListener('message',e=>{if(e.data.type==='open'){generation++;active=true;reset();map.style.display='block'}else if(e.data.type==='close'){generation++;active=false;reset();map.style.display='none'}});
function exit(back=false){post('mapExit',{back}).catch(()=>{});}
window.addEventListener('keydown',e=>{if(!active)return;e.preventDefault();if(e.code==='Escape'){exit();return}keys[e.code]=true;dirty=true});window.addEventListener('keyup',e=>{delete keys[e.code];dirty=true});window.addEventListener('blur',reset);
map.addEventListener('contextmenu',e=>e.preventDefault());
map.addEventListener('mousedown',e=>{if(!active||e.target.closest('button')||![0,1,2].includes(e.button))return;e.preventDefault();drag={button:e.button,x:e.clientX,y:e.clientY,dist:0,pendingX:0,pendingY:0};moved=false;if(e.button===2||e.button===1){try{const p=map.requestPointerLock?.();p?.catch?.(()=>{});}catch{}}});
document.addEventListener('mousemove',e=>{if(!active)return;if(drag&&!(e.buttons & (drag.button===2?2:drag.button===1?4:1))){drag=null;if(document.pointerLockElement===map)document.exitPointerLock();}const locked=document.pointerLockElement===map;if(!locked){x=e.clientX/innerWidth;y=e.clientY/innerHeight;}if(drag){const px=locked?e.movementX:e.clientX-drag.x,py=locked?e.movementY:e.clientY-drag.y;drag.x=e.clientX;drag.y=e.clientY;drag.dist+=Math.hypot(px,py);const a=px/innerWidth,b=py/innerHeight;if(drag.button===2){dx+=a;dy+=b;}else if(drag.button===1){zoom+=b*12;}else{drag.pendingX+=a;drag.pendingY+=b;if(drag.dist>=5){moved=true;panX+=drag.pendingX;panY+=drag.pendingY;drag.pendingX=drag.pendingY=0;}}}dirty=true;});
document.addEventListener('mouseup',e=>{if(!drag||drag.button!==e.button)return;if(drag.button===0&&!moved){x=e.clientX/innerWidth;y=e.clientY/innerHeight;click=true;dirty=true;}drag=null;if(document.pointerLockElement===map)document.exitPointerLock();});
document.addEventListener('pointerlockchange',()=>{if(!drag&&document.pointerLockElement===map)document.exitPointerLock();});
map.addEventListener('wheel',e=>{e.preventDefault();const pixels=e.deltaY*(e.deltaMode===1?16:e.deltaMode===2?innerHeight:1);zoom+=Math.max(-3,Math.min(3,pixels/100));dirty=true},{passive:false});document.querySelector('#back').onclick=()=>exit(true);document.querySelector('#exit').onclick=()=>exit(false);
// One in-flight callback; frame-aligned dispatch, with accumulated relative movement.
let previousFrame=performance.now();
function frame(now){requestAnimationFrame(frame);const dt=Math.min(0.05,Math.max(0,(now-previousFrame)/1000));previousFrame=now;
// Continue moving while left drag is held near a screen edge.
if(active&&drag&&drag.button===0&&moved&&document.pointerLockElement!==map){const edge=.045;const edgeDelta=v=>v<edge?(edge-v)/edge:v>1-edge?-(v-1+edge)/edge:0;const ex=edgeDelta(x),ey=edgeDelta(y);if(ex||ey){panX+=ex*dt*1.1;panY+=ey*dt*1.1;dirty=true;}}
if(!active||!dirty||busy)return;const token=generation;const data={x,y,dx,dy,panX,panY,zoom,keys:{...keys},click};dx=dy=panX=panY=zoom=0;click=false;dirty=false;busy=true;post('mapInput',data).catch(()=>{if(active&&token===generation){if(data.click)click=true;dx+=data.dx;dy+=data.dy;panX+=data.panX;panY+=data.panY;zoom+=data.zoom;dirty=true;}}).finally(()=>busy=false);}requestAnimationFrame(frame);
// Exact sprite IDs, not category substitutes. Local assets preferred when installed.
const layer=document.querySelector('#pins'),nodes=new Map();
const assetRoot='https://raw.githubusercontent.com/DemiAutomatic/fivem-blip-images/main/blips/';
const failed=new Set();
const palette={1:'#e03232',2:'#4fd05a',3:'#4895ef',4:'#ffffff',5:'#f0c850',6:'#e88787',7:'#a65cf2',8:'#ed83bd',9:'#ffb36c',10:'#bd9272',11:'#a2e68a',12:'#83c8ff',13:'#cba4ef',14:'#70449d',15:'#30dce8',16:'#f6e99a',17:'#ff902d',18:'#80c4ff',19:'#cc528e',20:'#b99c32',21:'#bb6a20',22:'#cfcfcf',23:'#ffb6d8',24:'#b8f528',25:'#398647',26:'#367dff',27:'#a745ff',28:'#a68c28',29:'#25448e',30:'#228a94',31:'#c39a73',32:'#87bfff',33:'#f4e6a3',34:'#f9a9ce',35:'#ef7777',36:'#ded0b4',37:'#fff',38:'#4689ed',39:'#bcbcbc',40:'#555',41:'#e64f83',42:'#4c88dc',43:'#86d882',44:'#ffc082',45:'#fff',46:'#d9ae3c',47:'#f79831',48:'#e740a0',49:'#e03232',50:'#9d77bc',51:'#f28c83',52:'#276a39',53:'#a2d6e8',54:'#7898ba',55:'#b9bdc2',56:'#79583c',57:'#4f9cdb',58:'#505c86',59:'#e03232',60:'#f6b330',61:'#ab5487',62:'#c3c4c6',63:'#3284b0',64:'#ca731d',65:'#8a8199',66:'#f6b330',67:'#4895ef',68:'#4895ef',69:'#4fd05a',70:'#f6b330',71:'#f6b330',72:'#111111',73:'#f6b330',74:'#4895ef',75:'#e03232',76:'#9a2020',77:'#4895ef',78:'#7898ba',79:'#e03232',80:'#4895ef',81:'#ff902d',82:'#86d882',83:'#a65cf2',84:'#4895ef',85:'#111111'};
// SVG color matrices tint light portions while preserving black outlines and transparency.
const ns='http://www.w3.org/2000/svg';const defsSvg=document.createElementNS(ns,'svg');defsSvg.setAttribute('width','0');defsSvg.setAttribute('height','0');defsSvg.style.position='absolute';const defs=document.createElementNS(ns,'defs');defsSvg.append(defs);document.body.append(defsSvg);
for(const [id,hex0] of Object.entries(palette)){const hex=hex0.length===4?'#'+hex0.slice(1).split('').map(v=>v+v).join(''):hex0;const rgb=[1,3,5].map(i=>parseInt(hex.slice(i,i+2),16)/255);const f=document.createElementNS(ns,'filter');f.id='blipTint'+id;f.setAttribute('color-interpolation-filters','sRGB');const m=document.createElementNS(ns,'feColorMatrix');m.setAttribute('type','matrix');m.setAttribute('values',rgb.map(v=>[.2126*v,.7152*v,.0722*v,0,0].join(' ')).join(' ')+' 0 0 0 1 0');f.append(m);defs.append(f);}
function clearPins(){layer.replaceChildren();nodes.clear()}
function setSprite(n,sprite){if(n.dataset.sprite===String(sprite))return;n.dataset.sprite=String(sprite);const img=n.querySelector('img'),fallback=n.querySelector('b');img.hidden=false;fallback.hidden=true;let stage=0;img.onerror=()=>{if(stage++===0&&!failed.has(sprite)){img.src=assetRoot+sprite+'.webp';return;}failed.add(sprite);img.hidden=true;fallback.hidden=false;fallback.textContent=String(sprite);};img.onload=()=>{img.hidden=false;fallback.hidden=true};if(failed.has(sprite)){img.hidden=true;fallback.hidden=false;fallback.textContent=String(sprite);return;}img.src='blips/'+sprite+'.webp';}
let anchors=[], camera=null;
function projectPins(){
  if(!active||!camera)return;
  const c=camera, h=c.yaw*Math.PI/180, p=(c.tilt-90)*Math.PI/180;
  const sh=Math.sin(h),ch=Math.cos(h),sp=Math.sin(p),cp=Math.cos(p);
  const scale=Math.tan(c.fov*Math.PI/360), aspect=c.aspect;
  let nearest=null,best=.020;
  for(const a of anchors){
    const n=nodes.get(a.id); if(!n)continue;
    const X=a.wx-c.x,Y=a.wy-c.y,Z=a.wz-c.z;
    const depth=-sh*cp*X+ch*cp*Y+sp*Z;
    const sx=.5+(ch*X+sh*Y)/(2*depth*scale*aspect);
    const sy=.5-(sh*sp*X-ch*sp*Y+cp*Z)/(2*depth*scale);
    const visible=depth>1&&sx>=0&&sx<=1&&sy>=0&&sy<=1;
    n.style.visibility=visible?'visible':'hidden';
    if(!visible)continue;
    n.style.transform=`translate3d(${sx*innerWidth}px,${sy*innerHeight}px,0) translate(-50%,-50%)`;
    if(a.postal===undefined&&a.name){const d=Math.hypot(sx-x,sy-y);if(d<best){best=d;nearest=a.id;}}
  }
  for(const a of anchors){if(a.postal!==undefined)continue;const n=nodes.get(a.id);if(!n)continue;const label=n.querySelector('span');const value=a.label||(a.id===nearest?a.name:'')||'';if(label.textContent!==value)label.textContent=value;label.hidden=!value;}
}
function paint(){requestAnimationFrame(paint);if(active)projectPins();}requestAnimationFrame(paint);
window.addEventListener('message',e=>{
 const d=e.data;
 if(d.type==='close'||d.type==='open'){clearPins();anchors=[];camera=null;return;}
 if(!active)return;
 if(d.type==='camera'){camera=d;return;}
 if(d.type!=='pins')return;
 anchors=d.pins||[];const seen=new Set();
 for(const p of anchors){const id=p.id;seen.add(id);let n=nodes.get(id);
 if(p.postal!==undefined){if(!n){n=document.createElement('div');n.className='postal';n.style.visibility='hidden';layer.append(n);nodes.set(id,n);}if(n.textContent!==p.postal)n.textContent=p.postal;continue;}
 if(!n){n=document.createElement('div');n.className='pin';n.style.visibility='hidden';const img=document.createElement('img');img.alt='';img.draggable=false;const fallback=document.createElement('b');fallback.hidden=true;const label=document.createElement('span');n.append(img,fallback,label);layer.append(n);nodes.set(id,n);}
 setSprite(n,p.sprite);const c=p.sprite===8?7:p.colourId;const img=n.querySelector('img');const filter=palette[c]?`url(#blipTint${c})`:'';if(img.style.filter!==filter)img.style.filter=filter;n.style.opacity=(p.alpha??255)/255;
 }
 for(const [id,n] of nodes){if(!seen.has(id)){n.remove();nodes.delete(id);}}
});
