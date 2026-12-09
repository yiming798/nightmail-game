import { WORLD, ENTITIES, BRIDGE, ISLAND, getEntity, isWalkable } from './world-v2.js';

const RECIPIENTS = ['fisher','gardener','keeper'];
const PLOTS = ['plot0','plot1','plot2','plot3'];
const COLLECTIBLES = new Set(ENTITIES.filter(e=>['wood','shell'].includes(e.type)).map(e=>e.id));
const REGIONS = [
  {id:'postoffice',x:-6,z:7,r:5},{id:'square',x:4,z:6,r:8},{id:'harbor',x:-18,z:20,r:10},
  {id:'woods',x:-22,z:-16,r:10},{id:'garden',x:8,z:-18,r:7},{id:'hill',x:18,z:-23,r:6},{id:'island',x:46,z:-10,r:9},
];
const finite = (v,fallback=0) => typeof v==='number'&&Number.isFinite(v)?v:fallback;
const clamp = (v,min,max) => Math.max(min,Math.min(max,v));
const count = v => clamp(Math.floor(finite(v)),0,9999);
const distance = (a,b) => Math.hypot(a.x-b.x,a.z-b.z);
const emptyPlot = () => ({stage:'empty',growth:0,watered:false});

function fresh() {
  return {
    version:2,time:0,dayTime:.18,started:false,paused:false,
    player:{...WORLD.spawn,angle:0,moving:false},
    inventory:{wood:0,fish:0,seeds:3,flowers:0,shells:0},
    mail:{taken:false,delivered:[]},bridge:{built:false,boards:0},gathered:{},
    plots:Object.fromEntries(PLOTS.map(id=>[id,emptyPlot()])),wateringCan:false,
    fishing:{active:false,phase:'idle',timer:0,cue:0,result:''},
    dialogue:null,toast:'',toastUntil:0,events:[],path:[],target:null,
    visited:[],stats:{steps:0,fishCaught:0},finished:false,stride:0,
  };
}

export function createGameV2(saved=null) {
  const state=fresh(); let raw=saved;
  try {if(typeof raw==='string')raw=JSON.parse(raw);} catch {return state;}
  if(!raw||typeof raw!=='object'||raw.version!==2)return state;
  state.time=clamp(finite(raw.time),0,1e7);state.dayTime=clamp(finite(raw.dayTime,.18),0,1);
  for(const key of Object.keys(state.inventory))state.inventory[key]=count(raw.inventory?.[key]);
  state.bridge.boards=clamp(Math.floor(finite(raw.bridge?.boards)),0,3);
  state.bridge.built=state.bridge.boards===3;
  state.mail.taken=raw.mail?.taken===true;
  state.mail.delivered=state.mail.taken&&Array.isArray(raw.mail?.delivered)?[...new Set(raw.mail.delivered.filter(id=>RECIPIENTS.includes(id)&&(id!=='keeper'||state.bridge.built)))]:[];
  if(raw.gathered&&typeof raw.gathered==='object')for(const id of COLLECTIBLES)if(raw.gathered[id]===true)state.gathered[id]=true;
  state.wateringCan=raw.wateringCan===true;
  for(const id of PLOTS) {
    const p=raw.plots?.[id];
    if(!p||!['seeded','sprout','leaf','bloom'].includes(p.stage))continue;
    const watered=p.watered===true, growth=watered?clamp(finite(p.growth),0,25):0;
    state.plots[id]={stage:!watered?'seeded':growth>=25?'bloom':growth>=8?'leaf':'sprout',growth,watered};
  }
  state.visited=Array.isArray(raw.visited)?[...new Set(raw.visited.filter(id=>REGIONS.some(r=>r.id===id)))]:[];
  state.stats={steps:count(raw.stats?.steps),fishCaught:count(raw.stats?.fishCaught)};
  state.finished=raw.finished===true&&state.mail.delivered.length===3;
  state.started=raw.started===true||state.mail.taken||state.bridge.boards>0||Object.keys(state.gathered).length>0;
  const x=finite(raw.player?.x,WORLD.spawn.x),z=finite(raw.player?.z,WORLD.spawn.z);
  const isolatedIsland=((x-ISLAND.x)/ISLAND.rx)**2+((z-ISLAND.z)/ISLAND.rz)**2<=1&&!state.bridge.built;
  state.player={...(isWalkable(x,z,state)&&!isolatedIsland?{x,z}:WORLD.spawn),angle:finite(raw.player?.angle),moving:false};
  return state;
}

function emit(state,type,data={}) {
  state.events.push({type,time:state.time,...data});
  if(state.events.length>80)state.events.splice(0,state.events.length-80);
}
function say(state,text,duration=4) {state.toast=text;state.toastUntil=state.time+duration;return text;}
function respond(state,ok,message='') {if(message)say(state,message);return {ok,message};}
function inReach(state,entity,extra=0) {return entity&&Number.isFinite(entity.radius)&&distance(state.player,entity)<=entity.radius+extra;}
function enabled(state,entity) {return entity.radius&&!state.gathered[entity.id]&&!(entity.id==='mailbag'&&state.mail.taken);}

export function labelV2(state,entity) {
  if(entity.type==='bridge')return state.bridge.built?'走过已经修好的桥':`放一块木板 · ${state.bridge.boards}/3`;
  if(entity.type==='fishSpot')return state.fishing.active?(state.fishing.phase==='bite'?'浮漂沉下去了！收线':'浮漂还在轻轻晃，等一等'):'在海边抛竿';
  if(entity.type==='plot'){
    const p=state.plots[entity.id];
    return p.stage==='empty'?'在这里播下一颗种子':p.stage==='bloom'?'摘下开好的花':!p.watered?'给小种子浇水':'看看正在生长的花';
  }
  if(entity.id==='well')return state.wateringCan?'再装满一壶水':'从井边拿起水壶';
  if(RECIPIENTS.includes(entity.id)&&state.mail.taken&&!state.mail.delivered.includes(entity.id))return entity.id==='gardener'&&!state.inventory.flowers?'带一朵花，和园丁打个招呼':`把信交给${{fisher:'老周',gardener:'阿葵',keeper:'林默'}[entity.id]}`;
  if(entity.id==='computer')return state.mail.delivered.length===3?'回到电脑前，读镇上的回信':'看看邮局的电脑';
  return entity.label||entity.id;
}

export function nearestV2(state) {
  const entity=ENTITIES.filter(e=>enabled(state,e)&&inReach(state,e)).sort((a,b)=>distance(state.player,a)-distance(state.player,b))[0];
  return entity?{...entity,label:labelV2(state,entity)}:null;
}

function dialogue(state,id,speaker,text,choices=[]) {state.dialogue={entityId:id,speaker,text,choices:[...choices,{id:'close',label:'一会儿见'}]};}
const tradeChoices = () => [{id:'trade-wood',label:'1 条鱼换 2 块木料'},{id:'trade-seeds',label:'1 条鱼换 3 颗种子'}];

function stopFishing(state,message='') {
  state.fishing.active=false;
  if(message){state.fishing.phase='idle';state.fishing.result=message;say(state,message);}
}

function deliver(state,id) {
  if(!state.mail.taken||state.mail.delivered.includes(id))return false;
  if(id==='gardener'&&!state.inventory.flowers)return false;
  if(id==='keeper'&&!state.bridge.built)return false;
  state.mail.delivered.push(id);
  if(id==='fisher')state.inventory.seeds+=2;
  if(id==='gardener'){
    state.inventory.flowers--;state.inventory.seeds+=2;
    for(const plotId of ['plot2','plot3'])if(state.plots[plotId].stage==='empty')state.plots[plotId]={stage:'sprout',growth:0,watered:true};
  }
  emit(state,'success',{id:`mail-${id}`,recipient:id});
  say(state,state.mail.delivered.length===3?'三封信都送到了。邮局的电脑，应该已经有回信了。':`信送到了。还剩 ${3-state.mail.delivered.length} 封。`,5);
  return true;
}

export function interactV2(state,id=null) {
  if(state.paused)return {ok:false,message:''};
  const entity=id===null?nearestV2(state):getEntity(id);
  if(!entity||!enabled(state,entity)||!inReach(state,entity))return respond(state,false,'再走近一点。');
  state.started=true;state.path=[];state.target=null;state.player.moving=false;
  emit(state,'interact',{id:entity.id,entityType:entity.type});
  id=entity.id;
  if(entity.type==='wood'||entity.type==='shell'){
    state.gathered[id]=true;const key=entity.type==='wood'?'wood':'shells';state.inventory[key]++;
    emit(state,'collect',{id,item:key,amount:1});return respond(state,true,entity.type==='wood'?'捡到一块结实的木料。':'海把一枚小贝壳留给了你。');
  }
  if(id==='mailbag'){
    state.mail.taken=true;emit(state,'collect',{id,item:'letters',amount:3});
    return respond(state,true,'三封信：给老周、阿葵，还有东岛的林默。先去哪里都可以。');
  }
  if(id==='bridge'){
    if(state.bridge.built)return respond(state,true,'桥很稳。东岛就在对岸。');
    if(state.inventory.wood<1)return respond(state,false,'还需要木料。可以沿路拾取，也可以拿鱼和老周交换。');
    state.inventory.wood--;state.bridge.boards++;
    state.bridge.built=state.bridge.boards===BRIDGE.cost;
    emit(state,'build',{id,boards:state.bridge.boards,built:state.bridge.built});
    return respond(state,true,state.bridge.built?'最后一块木板放稳了。现在可以真正走到对岸。':`放好了第 ${state.bridge.boards} 块木板。还差 ${3-state.bridge.boards} 块。`);
  }
  if(id==='well'){
    state.wateringCan=true;emit(state,'collect',{id,item:'water'});return respond(state,true,'装满了一壶水。可以去花圃给种子浇水了。');
  }
  if(entity.type==='plot'){
    const p=state.plots[id];
    if(p.stage==='empty'){
      if(state.inventory.seeds<1)return respond(state,false,'种子用完了。老周愿意用种子换鱼。');
      state.inventory.seeds--;state.plots[id]={stage:'seeded',growth:0,watered:false};emit(state,'collect',{id,item:'plant'});
      return respond(state,true,'种子藏进土里了。再给它浇一点水。');
    }
    if(p.stage==='bloom'){
      state.inventory.flowers++;state.plots[id]=emptyPlot();emit(state,'collect',{id,item:'flowers',amount:1});
      return respond(state,true,'收下一朵花。这块地，还可以再种。');
    }
    if(!p.watered){
      if(!state.wateringCan)return respond(state,false,'种子有些口渴。广场的井边有水壶。');
      p.watered=true;p.stage='sprout';emit(state,'collect',{id,item:'watered'});return respond(state,true,'水渗进土里，小芽慢慢抬起了头。');
    }
    return respond(state,true,'它正在长大。去镇上走一走，再回来看看。');
  }
  if(id==='fishSpot'){
    const f=state.fishing;
    if(!f.active){
      state.dialogue=null;state.fishing={active:true,phase:'waiting',timer:0,cue:3.2+(state.stats.fishCaught%3)*0.7,result:''};
      emit(state,'fish',{id,result:'cast'});return respond(state,true,'看着浮漂。等它沉下去，再收线。');
    }
    if(f.phase==='bite'&&f.timer<=f.cue+1.7){
      stopFishing(state);f.phase='caught';f.result='钓到了一条鱼。';state.inventory.fish++;state.stats.fishCaught++;
      emit(state,'fish',{id,result:'caught'});return respond(state,true,'钓到了一条鱼。老周也许能用得上。');
    }
    stopFishing(state);f.phase='early';f.result='收线早了一点，鱼还没咬钩。';
    emit(state,'fish',{id,result:'early'});return respond(state,false,'收线早了一点。没关系，再试一竿。');
  }
  if(id==='fisher'){
    const delivered=deliver(state,id);
    dialogue(state,id,'老周',delivered?'是女儿从城里寄来的。她说，今早也闻到了海的味道。这几颗种子给你。':'今天的海很平静。带来一条鱼，我可以给你木料或种子。',tradeChoices());
    return {ok:true,message:state.dialogue.text};
  }
  if(id==='gardener'){
    if(state.mail.taken&&!state.mail.delivered.includes(id)&&!state.inventory.flowers){
      dialogue(state,id,'阿葵','帮我带一朵自己种的花好吗？花圃就在这边，井在广场。信的事，我们坐下来慢慢说。');
      return respond(state,false,'种下一颗种子、浇水，等花开后再来。');
    }
    const delivered=deliver(state,id);
    dialogue(state,id,'阿葵',delivered?'花真好看。信是以前的邻居寄来的，她说那边的春天也到了。我把两块空地也种上，等你回来一起看。':'种花不用着急。愿意走回来看看，它就不会被忘在这里。');
    return {ok:true,message:state.dialogue.text};
  }
  if(id==='keeper'){
    const delivered=deliver(state,id);
    dialogue(state,id,'林默',delivered?'原来那封信真的过海了。谢谢你修好桥，也谢谢你把它带来。今晚，我会把灯点亮。':'灯不是给谁布置的功课。你路过的时候，能看见就很好。');
    return {ok:true,message:state.dialogue.text};
  }
  if(id==='computer'){
    if(state.mail.delivered.length===3){
      if(!state.finished){state.finished=true;emit(state,'finish',{id:'letters-delivered'});}
      dialogue(state,id,'夜航收件箱','老周：下次来喝鱼汤。\n阿葵：花又开了一朵。\n林默：今晚的灯，为你留着。\n\n三封信都收到了。你可以回家，也可以继续在小镇生活。');
      return respond(state,true,'他们都收到了。这个小镇，现在也记得你。');
    }
    dialogue(state,id,'夜航收件箱',state.mail.taken?`还有 ${3-state.mail.delivered.length} 封信在路上。没有规定的顺序，也没有催你回来的时间。`:'桌边的邮包里有三封信。带上它们，去看看这个真正醒着的小镇。');
    return {ok:true,message:state.dialogue.text};
  }
  if(id==='workbench'){
    dialogue(state,id,'桥边的手写图纸',state.bridge.built?'桥已经修好了，东岛不再是地图上到不了的地方。':`一座小桥需要三块木料。你带着 ${state.inventory.wood} 块，桥上已经放好 ${state.bridge.boards} 块。拾来的木料和换来的木料，都一样结实。`);
    return {ok:true,message:state.dialogue.text};
  }
  return respond(state,false);
}

export function actionV2(state,action) {
  if(action==='cancelFishing'){stopFishing(state,'你收好了钓竿。想钓的时候，再来就好。');return {ok:true,message:state.toast};}
  if(action==='close'){state.dialogue=null;return {ok:true,message:''};}
  const active=state.dialogue,entity=active&&getEntity(active.entityId);
  if(!entity||!inReach(state,entity,0.05)){state.dialogue=null;return respond(state,false,'走回对方面前，再继续聊吧。');}
  if(entity.id!=='fisher'||!['trade-wood','trade-seeds'].includes(action))return respond(state,false,'这里没有这个交换。');
  if(state.inventory.fish<1)return respond(state,false,'先带来一条鱼。南岸木码头可以抛竿。');
  state.inventory.fish--;
  const key=action==='trade-wood'?'wood':'seeds',amount=action==='trade-wood'?2:3;
  state.inventory[key]+=amount;emit(state,'collect',{id:'fisher',item:key,amount});
  dialogue(state,'fisher','老周',action==='trade-wood'?'这两块木料给你。修桥、搭东西，总能用得上。':'这三颗种子给你。等花开了，记得回来告诉我。',tradeChoices());
  return respond(state,true,action==='trade-wood'?'用一条鱼，换到了两块木料。':'用一条鱼，换到了三颗种子。');
}

function clearSegment(a,b,state) {
  const n=Math.max(1,Math.ceil(distance(a,b)/0.18));
  for(let i=1;i<=n;i++){const t=i/n;if(!isWalkable(a.x+(b.x-a.x)*t,a.z+(b.z-a.z)*t,state))return false;}
  return true;
}
const CELL=.75,MINX=WORLD.bounds.minX,MINZ=WORLD.bounds.minZ;
const NX=Math.ceil((WORLD.bounds.maxX-MINX)/CELL),NZ=Math.ceil((WORLD.bounds.maxZ-MINZ)/CELL);
const gridPoint=id=>({x:MINX+(id%NX+.5)*CELL,z:MINZ+(Math.floor(id/NX)+.5)*CELL});
const grids=new Map();
function walkGrid(state){
  const key=state.bridge.built?'bridge':'islands';
  if(!grids.has(key)){
    const nodes=new Set();for(let i=0;i<NX*NZ;i++){const p=gridPoint(i);if(isWalkable(p.x,p.z,state))nodes.add(i);}grids.set(key,nodes);
  }
  return grids.get(key);
}

function route(state,destination,radius) {
  if(!state.bridge.built&&((destination.x-ISLAND.x)/ISLAND.rx)**2+((destination.z-ISLAND.z)/ISLAND.rz)**2<=1)return null;
  const nodes=walkGrid(state),origin=state.player;
  let start=-1,nearest=Infinity;
  const sx=Math.floor((origin.x-MINX)/CELL),sz=Math.floor((origin.z-MINZ)/CELL);
  for(let ring=0;ring<=5&&start<0;ring++)for(let dx=-ring;dx<=ring;dx++)for(let dz=-ring;dz<=ring;dz++){
    const ix=sx+dx,iz=sz+dz;if(ix<0||ix>=NX||iz<0||iz>=NZ)continue;
    const id=iz*NX+ix;if(!nodes.has(id))continue;
    const p=gridPoint(id),d=distance(origin,p);if(d<nearest&&clearSegment(origin,p,state)){start=id;nearest=d;}
  }
  if(start<0)return null;
  const goals=new Set([...nodes].filter(id=>distance(gridPoint(id),destination)<=radius));
  if(!goals.size)return null;
  const h=id=>Math.max(0,distance(gridPoint(id),destination)-radius);
  const open=[start],queued=new Set(open),closed=new Set(),came=new Map(),cost=new Map([[start,0]]);
  let end=-1;
  while(open.length){
    let best=0;for(let i=1;i<open.length;i++)if(cost.get(open[i])+h(open[i])<cost.get(open[best])+h(open[best]))best=i;
    const current=open.splice(best,1)[0];queued.delete(current);
    if(goals.has(current)){end=current;break;}closed.add(current);
    const cx=current%NX,cz=Math.floor(current/NX);
    for(const [dx,dz] of [[1,0],[-1,0],[0,1],[0,-1],[1,1],[-1,1],[1,-1],[-1,-1]]){
      const x=cx+dx,z=cz+dz;if(x<0||z<0||x>=NX||z>=NZ)continue;
      const next=z*NX+x;if(!nodes.has(next)||closed.has(next))continue;
      if(dx&&dz&&(!nodes.has(cz*NX+x)||!nodes.has(z*NX+cx)))continue;
      const candidate=cost.get(current)+CELL*(dx&&dz?Math.SQRT2:1);
      if(candidate<(cost.get(next)??Infinity)){came.set(next,current);cost.set(next,candidate);if(!queued.has(next)){open.push(next);queued.add(next);}}
    }
  }
  if(end<0)return null;
  const raw=[gridPoint(end)];while(came.has(end)){end=came.get(end);raw.unshift(gridPoint(end));}
  const path=[];let anchor=origin;
  while(raw.length){let i=raw.length-1;while(i>0&&!clearSegment(anchor,raw[i],state))i--;anchor=raw[i];path.push(anchor);raw.splice(0,i+1);}
  return path;
}

export function moveToV2(state,x,z,entityId=null) {
  if(state.paused||!Number.isFinite(x)||!Number.isFinite(z))return {ok:false,message:''};
  const entity=entityId?getEntity(entityId):null;
  if(entityId&&(!entity||!enabled(state,entity)))return respond(state,false,'这里已经没有可以拾取的东西了。');
  if(entity&&inReach(state,entity))return interactV2(state,entity.id);
  const destination=entity||{x,z};
  const path=route(state,destination,entity?Math.max(.5,entity.radius-.12):.6);
  if(!path){state.path=[];state.target=null;return respond(state,false,'这条路暂时走不过去。看看能否绕行，或先修好桥。');}
  state.started=true;state.dialogue=null;stopFishing(state);state.path=path;state.target={x:destination.x,z:destination.z,entityId:entity?.id||null};
  return {ok:true,message:''};
}

function movePlayer(state,dx,dz) {
  const old={x:state.player.x,z:state.player.z};
  const x=old.x+dx,z=old.z+dz;
  if(isWalkable(x,z,state)){state.player.x=x;state.player.z=z;}
  else {if(isWalkable(x,old.z,state))state.player.x=x;if(isWalkable(state.player.x,z,state))state.player.z=z;}
  const moved=distance(old,state.player);
  if(moved>.001)state.player.angle=Math.atan2(state.player.x-old.x,state.player.z-old.z);
  state.stride+=moved;
  if(state.stride>.85){state.stride%=.85;state.stats.steps++;emit(state,'step');}
  return moved;
}

function worldStep(state,dt) {
  state.dayTime=(state.dayTime+dt/1200)%1;
  for(const id of PLOTS){
    const p=state.plots[id];if(!p.watered||p.stage==='empty'||p.stage==='bloom')continue;
    p.growth=Math.min(25,p.growth+dt);p.stage=p.growth>=25?'bloom':p.growth>=8?'leaf':'sprout';
    if(p.stage==='bloom')emit(state,'success',{id,item:'bloom'});
  }
  const f=state.fishing;
  if(f.active){
    if(!inReach(state,getEntity('fishSpot'),1)){stopFishing(state,'你暂时收起了钓竿。');}
    else{
      f.timer+=dt;
      if(f.phase==='waiting'&&f.timer>=f.cue){f.phase='bite';emit(state,'fish',{id:'fishSpot',result:'bite'});say(state,'浮漂沉下去了！现在收线。',1.7);}
      if(f.timer>f.cue+1.7){f.active=false;f.phase='missed';f.result='鱼游走了，下次会更准。';emit(state,'fish',{id:'fishSpot',result:'missed'});say(state,'鱼游走了。可以直接再抛一竿。');}
    }
  }
  if(state.dialogue&&!inReach(state,getEntity(state.dialogue.entityId),.3))state.dialogue=null;
  for(const region of REGIONS)if(distance(state.player,region)<=region.r&&!state.visited.includes(region.id)){state.visited.push(region.id);emit(state,'scene',{id:region.id});}
}

export function stepV2(state,dt,input={x:0,z:0,run:false}) {
  dt=clamp(finite(dt),0,.05);state.player.moving=false;
  if(state.paused||!dt)return state;
  state.time+=dt;
  let x=finite(input.x),z=finite(input.z);const length=Math.hypot(x,z),speed=input.run?5.5:3.5;
  if(length>.001){
    if(length>1){x/=length;z/=length;}
    state.started=true;state.path=[];state.target=null;if(state.fishing.active)stopFishing(state,'你暂时收起了钓竿。');
    state.player.moving=movePlayer(state,x*speed*dt,z*speed*dt)>.001;
  }else if(state.path.length){
    let remaining=speed*dt;
    while(state.path.length&&remaining>0){
      const p=state.path[0],d=distance(state.player,p);
      if(d<.025){state.path.shift();continue;}
      const amount=Math.min(d,remaining),moved=movePlayer(state,(p.x-state.player.x)/d*amount,(p.z-state.player.z)/d*amount);
      state.player.moving||=moved>.001;remaining-=amount;
      if(moved<amount*.6){state.path=[];state.target=null;break;}
      if(amount>=d-.001)state.path.shift();
    }
  }
  if(!state.path.length&&state.target){const target=state.target;state.target=null;if(target.entityId)interactV2(state,target.entityId);}
  worldStep(state,dt);
  if(state.toast&&state.time>state.toastUntil)state.toast='';
  return state;
}

export function objectiveV2(state) {
  if(state.finished)return '信都送到了。你可以继续钓鱼、种花，或沿着海岸走走。';
  if(!state.mail.taken)return '邮局的门开着。进去拿起桌边的邮包。';
  if(state.mail.delivered.length===3)return '回邮局，电脑里有三封回信。';
  return `还有 ${3-state.mail.delivered.length} 封信。采木修桥、海边钓鱼、播种浇水，先做哪件都可以。`;
}

export function serializeV2(state) {
  return JSON.stringify({...state,player:{...state.player,moving:false},paused:false,path:[],target:null,events:[],dialogue:null,toast:'',toastUntil:0,stride:0,fishing:{active:false,phase:'idle',timer:0,cue:0,result:''}});
}
