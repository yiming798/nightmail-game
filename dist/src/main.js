import {createGame,step,walkTo,nearestObject,objectsFor,interact,objective,serialize} from './engine.js';
import {SCENES} from './world.js';
import {createRenderer} from './render.js';
const $=id=>document.getElementById(id),storageKey='nightmail:v1';
let saved=null;try{saved=JSON.parse(localStorage.getItem(storageKey)||'null')}catch{}
let state=createGame(saved),last=0,lastSave=0,lastScene=state.scene,lastMessage='',endingSeen=false,started=false,soundEnabled=false,audio=null,mutedForVisibility=false;
const keys=new Set(),joy={x:0,y:0},renderer=createRenderer($('world'));
const sceneData=id=>Array.isArray(SCENES)?SCENES.find(s=>s.id===id):SCENES[id];
if(saved)$('start-label').textContent='接着上次的路';
const fatal=err=>{$('error').hidden=false;$('error').textContent=`小镇遇到了一个问题：${err.message}。刷新后可以接着上次的路。`;console.error(err)};
window.addEventListener('error',e=>fatal(e.error||new Error(e.message)));
window.addEventListener('unhandledrejection',e=>fatal(e.reason||new Error('资源加载失败')));
function save(show=false){try{localStorage.setItem(storageKey,serialize(state));if(show){$('saved').textContent='路途已记下';$('saved').classList.add('visible');setTimeout(()=>$('saved').classList.remove('visible'),1700)}}catch{if(show){$('saved').textContent='此浏览器暂时无法保存';$('saved').classList.add('visible')}}}
async function ensureAudio(){if(!audio){try{const mod=await import('./audio.js');audio=mod.createAudio();}catch{return}}try{await audio.start();audio.setEnabled(soundEnabled);audio.setScene(state.scene)}catch{}}
function soundUI(){$('sound').setAttribute('aria-pressed',String(soundEnabled));$('sound').setAttribute('aria-label',soundEnabled?'关闭声音':'开启声音');$('sound').title=soundEnabled?'关闭声音':'开启声音';$('sound').style.opacity=soundEnabled?'1':'.55'}
function start(){started=true;state.started=true;state.paused=false;state.path=[];state.target=null;$('title-screen').hidden=true;$('hud').hidden=false;$('game-footer').hidden=false;$('touch-pad').classList.add('active');soundEnabled=true;soundUI();ensureAudio();$('world').focus({preventScroll:true});reveal(state.scene);save();}
$('start').addEventListener('click',start);
$('sound').addEventListener('click',()=>{soundEnabled=!soundEnabled;soundUI();ensureAudio();audio?.setEnabled(soundEnabled)});
let revealTimer;
function reveal(id){const d=sceneData(id);$('scene-title').textContent=d?.title||id;$('scene-subtitle').textContent=d?.subtitle||'';$('reveal-kicker').textContent=id==='room'?'序 · 一封未寄出的信':id==='canal'?'一 · 借一点水':id==='wind'?'二 · 借一阵风':'三 · 留一盏灯';$('reveal-title').textContent=d?.title||id;$('scene-reveal').classList.add('show');clearTimeout(revealTimer);revealTimer=setTimeout(()=>$('scene-reveal').classList.remove('show'),2400);}
function showJournal(){if(!started)return;state.paused=true;keys.clear();joy.x=joy.y=0;$('journal-intro').textContent=objective(state);const ids=['room','canal','wind','roof'];$('route').replaceChildren(...ids.map(id=>{const item=document.createElement('div');item.className=(state.visited||[]).includes(id)?'done':'';item.textContent=sceneData(id)?.title||id;const small=document.createElement('small');small.textContent=id===state.scene?'你在这里':(state.visited||[]).includes(id)?'走过的路':'还未抵达';item.append(small);return item}));$('memories').replaceChildren(...(state.memories||[]).map(m=>{const el=document.createElement('div');el.className='memory';el.textContent=typeof m==='string'?({window:'窗外有人把灯留到了凌晨。',flowers:'绕一点远路，花也会开。',chime:'风走过的地方，留下了声音。'}[m]||m):(m.text||m.label||'留住了一个小小的瞬间');return el}));$('reset-confirm').hidden=true;$('journal').showModal();save();}
function resume(){if($('journal').open)$('journal').close();state.paused=false;$('world').focus({preventScroll:true})}
$('pause').addEventListener('click',showJournal);$('close-journal').addEventListener('click',resume);$('resume').addEventListener('click',resume);$('journal').addEventListener('cancel',()=>{state.paused=false});
$('restart').addEventListener('click',()=>{$('reset-confirm').hidden=false});$('cancel-restart').addEventListener('click',()=>{$('reset-confirm').hidden=true});$('confirm-restart').addEventListener('click',()=>{state=createGame();state.started=true;started=true;endingSeen=false;$('ending').hidden=true;lastScene='';resume();save(true)});
$('interact').addEventListener('click',()=>{if(!state.paused){interact(state);save()}});
$('continue').addEventListener('click',()=>{endingSeen=true;state.paused=false;$('ending').hidden=true;save();$('world').focus({preventScroll:true})});
window.addEventListener('keydown',e=>{if(!started||e.target instanceof HTMLInputElement)return;const key=e.key.toLowerCase();if(['arrowup','arrowdown','arrowleft','arrowright',' ','w','a','s','d','e','escape'].includes(key)){if(e.target instanceof HTMLButtonElement&&[' ','enter'].includes(key))return;e.preventDefault();}if(key==='escape'){if($('journal').open)resume();else if($('ending').hidden)showJournal();return}if(state.paused)return;if((key==='e'||key===' ')&&!e.repeat){interact(state);save()}keys.add(key)});
window.addEventListener('keyup',e=>keys.delete(e.key.toLowerCase()));
window.addEventListener('blur',()=>{keys.clear();joy.x=joy.y=0;state.path=[];state.target=null;if(started&&!state.paused&&$('ending').hidden)showJournal();save()});
document.addEventListener('visibilitychange',()=>{if(document.hidden){keys.clear();joy.x=joy.y=0;mutedForVisibility=true;audio?.setEnabled(false);save()}else{mutedForVisibility=false;audio?.setEnabled(soundEnabled);last=0}});
window.addEventListener('pagehide',()=>save());
function nearbyAt(x,y){const objects=objectsFor(state).filter(object=>object.enabled);let best=null,dist=60;for(const obj of objects){const d=Math.hypot(obj.x-x,obj.y-y);if(d<dist){best=obj;dist=d}}return best}
$('world').addEventListener('pointermove',e=>{if(!started||state.paused)return;const p=renderer.toWorld(e.clientX,e.clientY),obj=p.inside?nearbyAt(p.x,p.y):null;renderer.setHover(obj);$('world').style.cursor=obj?'pointer':'crosshair'});
$('world').addEventListener('pointerleave',()=>renderer.setHover(null));
$('world').addEventListener('pointerdown',e=>{if(!started||state.paused||e.button>0)return;e.preventDefault();const p=renderer.toWorld(e.clientX,e.clientY);if(p.inside){const obj=nearbyAt(p.x,p.y);walkTo(state,obj?obj.x:p.x,obj?obj.y:p.y);$('world').focus({preventScroll:true})}});
let joyId=null;
const resetJoy=()=>{joyId=null;joy.x=joy.y=0;$('touch-pad').firstElementChild.style.transform=''};
$('touch-pad').addEventListener('pointerdown',e=>{if(state.paused)return;joyId=e.pointerId;e.currentTarget.setPointerCapture(e.pointerId);updateJoy(e)});
$('touch-pad').addEventListener('pointermove',e=>{if(e.pointerId===joyId)updateJoy(e)});
function updateJoy(e){e.preventDefault();const b=$('touch-pad').getBoundingClientRect();let x=(e.clientX-b.left-b.width/2)/35,y=(e.clientY-b.top-b.height/2)/35;const d=Math.hypot(x,y);if(d>1){x/=d;y/=d}joy.x=x;joy.y=y;$('touch-pad').firstElementChild.style.transform=`translate(${x*30}px,${y*30}px)`}
$('touch-pad').addEventListener('pointerup',resetJoy);$('touch-pad').addEventListener('pointercancel',resetJoy);
function updateHUD(){const nearest=nearestObject(state);$('interact').hidden=!nearest||state.paused;$('interact-label').textContent=nearest?.label||'';const msg=state.message&&(!state.messageUntil||state.time<state.messageUntil)?state.message:'';if(msg!==lastMessage){$('dialogue').textContent=msg;$('dialogue').hidden=!msg;lastMessage=msg}$('objective').textContent=objective(state);$('clock').textContent=state.finished?'04:06':state.scene==='roof'?'03:52':state.scene==='wind'?'03:38':state.scene==='canal'?'03:24':'03:17';return nearest;}
function frame(now){const dt=Math.min(.05,last?(now-last)/1000:0);last=now;try{if(!document.hidden){if(started&&!state.paused){const x=Number(keys.has('d')||keys.has('arrowright'))-Number(keys.has('a')||keys.has('arrowleft'))+joy.x,y=Number(keys.has('s')||keys.has('arrowdown'))-Number(keys.has('w')||keys.has('arrowup'))+joy.y;step(state,dt,{x,y});}else if(!started){state.time+=dt;}if(lastScene!==state.scene){lastScene=state.scene;renderer.setHover(null);reveal(state.scene);audio?.setScene(state.scene);save(true)}const near=started?updateHUD():null;renderer.render(state,dt,near);if(state.events?.length){for(const event of state.events.splice(0)){audio?.event(event.type);if(['success','memory','finish','scene'].includes(event.type))save(true)}}if(state.finished&&!endingSeen&&started&&!state.paused){state.paused=true;setTimeout(()=>{$('ending').hidden=false},2200)}if(started&&now-lastSave>5000){save();lastSave=now}}}catch(err){fatal(err);return}requestAnimationFrame(frame)}
await renderer.load();$('loading').hidden=true;requestAnimationFrame(frame);
