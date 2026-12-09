import test from 'node:test';
import assert from 'node:assert/strict';
import { WORLD, ENTITIES, BRIDGE, getEntity, isWalkable, groundHeight } from '../dist/src/world-v2.js';
import { createGameV2, stepV2, moveToV2, interactV2, actionV2, nearestV2, serializeV2 } from '../dist/src/engine-v2.js';

function advance(state,seconds,input={x:0,z:0}) {
  for(let i=0;i<Math.ceil(seconds/.05);i++) {
    stepV2(state,.05,input);
    assert.ok(isWalkable(state.player.x,state.player.z,state),`player left walkable geometry at ${state.player.x},${state.player.z}`);
  }
}
function walk(state,x,z,id=null) {
  state.events.length=0;
  const result=moveToV2(state,x,z,id);
  assert.equal(result.ok,true,`cannot route to ${id||`${x},${z}`}: ${result.message}`);
  let frames=0;
  while((state.path.length||state.target)&&frames++<2500)advance(state,.05);
  assert.equal(state.path.length,0,'route took too long');
  assert.equal(state.target,null,'pending interaction did not finish');
  if(id)assert.ok(state.events.some(e=>e.type==='interact'&&e.id===id),`${id} was not interacted with after walking there`);
}
function go(state,id){const e=getEntity(id);assert.ok(e,`missing entity ${id}`);walk(state,e.x,e.z,id);}
function takeWood(state){for(const id of ['wood0','wood1','wood2'])go(state,id);}
function buildBridge(state){takeWood(state);go(state,'bridge');go(state,'bridge');go(state,'bridge');}
function catchFish(state){go(state,'fishSpot');advance(state,state.fishing.cue+.2);assert.equal(state.fishing.phase,'bite');assert.equal(interactV2(state,'fishSpot').ok,true);}
function growFlower(state,id='plot0') {go(state,'well');go(state,id);go(state,id);advance(state,25.1);assert.equal(state.plots[id].stage,'bloom');go(state,id);}

test('first acceptance: enter the post office, gather three real wood entities, build, and physically reach the island',()=>{
  const state=createGameV2();
  go(state,'mailbag');
  assert.equal(state.mail.taken,true);
  assert.ok(state.player.z<10,'player actually entered through the post-office doorway');
  takeWood(state);
  assert.equal(state.inventory.wood,3);
  for(let boards=0;boards<3;boards++) {
    assert.equal(state.bridge.boards,boards);
    assert.equal(isWalkable(BRIDGE.x,BRIDGE.z,state),false,`bridge with ${boards} boards must not be walkable`);
    const keeper=getEntity('keeper');
    assert.equal(moveToV2(state,keeper.x,keeper.z,keeper.id).ok,false,'island must not be reachable before the bridge is complete');
    go(state,'bridge');
  }
  assert.equal(state.inventory.wood,0);
  assert.equal(state.bridge.built,true);
  for(let x=28;x<=40;x+=.2)assert.equal(isWalkable(x,-10,state),true,`bridge/shore seam blocked at x=${x}`);
  go(state,'keeper');
  assert.ok(state.player.x>39,'the player crossed the bridge to the second island');
  assert.deepEqual(state.mail.delivered,['keeper']);
  go(state,'bridge');
  assert.equal(state.bridge.boards,3);
  assert.equal(state.inventory.wood,0,'revisiting the finished bridge must not charge more wood');
});

test('the post-office walls and desk have real collision while the south doorway remains open',()=>{
  const state=createGameV2();
  assert.equal(isWalkable(-6,10,state),true,'south door must be open');
  assert.equal(isWalkable(-8,10,state),false,'the rest of the front wall remains solid');
  assert.equal(isWalkable(-9.5,7,state),false);
  assert.equal(isWalkable(-2.5,7,state),false);
  assert.equal(isWalkable(-6,4,state),false);
  assert.equal(isWalkable(-6,5.3,state),false,'the computer desk occupies actual floor area');
  go(state,'computer');
  assert.ok(state.player.z<10);
  assert.equal(state.dialogue.entityId,'computer');
  go(state,'mailbag');
  walk(state,-6,13);
  assert.ok(state.player.z>10,'the door is traversable in both directions');
});

test('houses can be circled on four sides, but cannot be walked through',()=>{
  const state=createGameV2();
  const house=getEntity('bakerHouse');
  assert.equal(isWalkable(house.x,house.z,state),false);
  for(const [x,z] of [[6,8.5],[10.5,4],[6,-.5],[1.5,5],[6,8.5]])walk(state,x,z);
  assert.ok(Math.hypot(state.player.x-6,state.player.z-8.5)<.7);
});

test('at least eight wood piles can be collected by walking before any bridge is built',()=>{
  const state=createGameV2();
  const wood=ENTITIES.filter(e=>e.type==='wood');
  assert.ok(wood.length>=8);
  for(const entity of wood)go(state,entity.id);
  assert.equal(state.inventory.wood,wood.length);
  assert.equal(Object.keys(state.gathered).length,wood.length);
  const before=state.inventory.wood;
  assert.equal(interactV2(state,wood.at(-1).id).ok,false);
  assert.equal(state.inventory.wood,before,'a disappeared pile cannot be collected twice');
});

test('the pier connects to real land and reaches the sea without permitting walking on water',()=>{
  const state=createGameV2();
  go(state,'fishSpot');
  assert.ok(state.player.z>24);
  assert.equal(groundHeight(-17,31,state),.08);
  assert.equal(isWalkable(-17,31,state),true);
  assert.equal(isWalkable(-17,33,state),false,'the cast point must remain water');
  assert.equal(groundHeight(-17,33,state),-.7);
});

test('fishing allows early and late mistakes, cancellation, and a successful retry without resource penalties',()=>{
  const state=createGameV2();
  go(state,'fishSpot');
  assert.equal(state.fishing.active,true);
  assert.equal(interactV2(state,'fishSpot').ok,false);
  assert.equal(state.fishing.phase,'early');
  assert.equal(state.inventory.fish,0);
  interactV2(state,'fishSpot');advance(state,state.fishing.cue+2);
  assert.equal(state.fishing.phase,'missed');
  assert.equal(state.fishing.active,false);
  interactV2(state,'fishSpot');
  assert.equal(actionV2(state,'cancelFishing').ok,true);
  assert.equal(state.fishing.active,false);
  interactV2(state,'fishSpot');advance(state,state.fishing.cue+.15);
  assert.equal(state.fishing.phase,'bite');
  assert.equal(interactV2(state,'fishSpot').ok,true);
  assert.equal(state.inventory.fish,1);
  assert.equal(state.stats.fishCaught,1);
  assert.equal(state.fishing.phase,'caught');
});

test('fish trades spend exactly one fish and stale dialogue cannot trade across the map',()=>{
  const state=createGameV2();
  catchFish(state);go(state,'fisher');
  assert.equal(actionV2(state,'trade-wood').ok,true);
  assert.equal(state.inventory.fish,0);assert.equal(state.inventory.wood,2);
  assert.equal(actionV2(state,'trade-wood').ok,false);
  assert.equal(state.inventory.wood,2);
  catchFish(state);go(state,'fisher');
  const staleDialogue=state.dialogue;
  walk(state,0,-6);
  state.dialogue=staleDialogue; // Simulate a stale UI submitting an earlier menu.
  assert.equal(actionV2(state,'trade-seeds').ok,false);
  assert.equal(state.inventory.fish,1);
  assert.equal(state.dialogue,null);
  go(state,'fisher');actionV2(state,'close');
  assert.equal(actionV2(state,'trade-seeds').ok,false,'closed menus cannot perform hidden trades');
});

test('empty seed inventory can be replenished through the fish economy',()=>{
  const state=createGameV2();
  for(const id of ['plot0','plot1','plot2'])go(state,id);
  assert.equal(state.inventory.seeds,0);
  go(state,'plot3');assert.equal(state.plots.plot3.stage,'empty');
  catchFish(state);go(state,'fisher');
  assert.equal(actionV2(state,'trade-seeds').ok,true);
  assert.equal(state.inventory.seeds,3);
  go(state,'plot3');assert.equal(state.plots.plot3.stage,'seeded');
  assert.equal(state.inventory.seeds,2);
});

test('seeds need water, grow visibly over time, and each bloom can only be harvested once',()=>{
  const state=createGameV2();
  go(state,'plot0');
  assert.equal(state.plots.plot0.stage,'seeded');
  assert.equal(state.inventory.seeds,2);
  assert.equal(interactV2(state,'plot0').ok,false);advance(state,30);
  assert.equal(state.plots.plot0.stage,'seeded','dry seeds must not grow');
  go(state,'well');go(state,'plot0');
  assert.equal(state.plots.plot0.stage,'sprout');
  advance(state,8.1);assert.equal(state.plots.plot0.stage,'leaf');
  advance(state,17);assert.equal(state.plots.plot0.stage,'bloom');
  go(state,'plot0');
  assert.equal(state.inventory.flowers,1);assert.equal(state.plots.plot0.stage,'empty');
  go(state,'plot0');
  assert.equal(state.inventory.flowers,1,'a second interaction replants instead of duplicating the harvest');
});

test('partly repaired bridges and growing plants survive a save without restoring stale controls',()=>{
  const state=createGameV2();
  takeWood(state);go(state,'bridge');go(state,'bridge');
  go(state,'well');go(state,'plot0');go(state,'plot0');advance(state,10);
  const growth=state.plots.plot0.growth;
  moveToV2(state,-17,16,'fisher');state.paused=true;
  const loaded=createGameV2(serializeV2(state));
  assert.equal(loaded.bridge.boards,2);assert.equal(loaded.bridge.built,false);
  assert.equal(loaded.inventory.wood,1);assert.equal(loaded.plots.plot0.growth,growth);
  assert.equal(loaded.plots.plot0.stage,'leaf');assert.equal(loaded.wateringCan,true);
  assert.deepEqual(loaded.path,[]);assert.equal(loaded.target,null);assert.equal(loaded.paused,false);
  go(loaded,'bridge');assert.equal(loaded.bridge.built,true);
  advance(loaded,16);assert.equal(loaded.plots.plot0.stage,'bloom');
});

test('three letters can be delivered in different orders and completion does not stop everyday life',()=>{
  for(const order of [['fisher','gardener','keeper'],['keeper','gardener','fisher']]){
    const state=createGameV2();
    // Work on the world before accepting the letters; there is no prescribed opening order.
    buildBridge(state);growFlower(state);go(state,'mailbag');
    for(const recipient of order)go(state,recipient);
    assert.deepEqual(state.mail.delivered,order);
    const seeds=state.inventory.seeds,flowers=state.inventory.flowers;
    go(state,'gardener');go(state,'fisher');
    assert.equal(state.inventory.seeds,seeds,'repeat conversations must not repeat delivery rewards');
    assert.equal(state.inventory.flowers,flowers,'the gardener only takes one gift');
    assert.equal(state.finished,false,'the return to the post-office computer is a real final action');
    go(state,'computer');assert.equal(state.finished,true);
    assert.ok(state.events.some(event=>event.type==='finish'));
    go(state,'computer');assert.equal(state.events.some(event=>event.type==='finish'),false);
    catchFish(state);assert.equal(state.inventory.fish,1);
    const loaded=createGameV2(serializeV2(state));
    assert.equal(loaded.finished,true);assert.deepEqual(loaded.mail.delivered,order);
  }
});

test('gardener delivery requires a real flower and rewards the physical garden once',()=>{
  const state=createGameV2();go(state,'mailbag');go(state,'gardener');
  assert.equal(state.mail.delivered.includes('gardener'),false);
  growFlower(state);go(state,'gardener');
  assert.equal(state.inventory.flowers,0);
  assert.equal(state.mail.delivered.includes('gardener'),true);
  assert.equal(state.plots.plot2.watered,true);assert.equal(state.plots.plot3.watered,true);
  const before=serializeV2(state);go(state,'gardener');
  assert.equal(state.mail.delivered.filter(id=>id==='gardener').length,1);
  assert.equal(JSON.parse(before).inventory.seeds,state.inventory.seeds);
});

test('invalid saves sanitize resources and restore a reachable mainland position',()=>{
  for(const raw of ['{','null',[],{version:1},false]){
    const state=createGameV2(raw);assert.equal(state.version,2);assert.equal(state.finished,false);
    assert.ok(isWalkable(state.player.x,state.player.z,state));
  }
  const state=createGameV2({version:2,player:{x:33.5,z:-10},inventory:{wood:-5,seeds:'many',fish:Infinity},bridge:{boards:2.7,built:true},mail:{taken:false,delivered:['keeper']},finished:true,plots:{plot0:{stage:'bloom',growth:999,watered:false}},gathered:{__proto__:true,wood0:true},events:[{type:'finish'}],path:[{x:33,z:-10}],target:{entityId:'keeper'}});
  assert.deepEqual(state.player,{...WORLD.spawn,angle:0,moving:false});
  assert.equal(state.inventory.wood,0);assert.equal(state.inventory.fish,0);
  assert.equal(state.bridge.boards,2);assert.equal(state.bridge.built,false);
  assert.deepEqual(state.mail.delivered,[]);assert.equal(state.finished,false);
  assert.equal(state.plots.plot0.stage,'seeded');assert.equal(state.plots.plot0.growth,0);
  assert.deepEqual(state.events,[]);assert.deepEqual(state.path,[]);assert.equal(state.target,null);
  const stranded=createGameV2({version:2,player:{x:44,z:-8},bridge:{boards:0}});
  assert.deepEqual(stranded.player,{...WORLD.spawn,angle:0,moving:false},'a damaged save must not strand the player on an island without a bridge');
});

test('movement, interaction range, pause and cancellation keep the shared physical rules',()=>{
  const state=createGameV2();
  assert.equal(interactV2(state,'keeper').ok,false);
  assert.equal(interactV2(state,'__proto__').ok,false);
  assert.equal(moveToV2(state,NaN,0).ok,false);
  const bag=getEntity('mailbag');moveToV2(state,bag.x,bag.z,'mailbag');
  stepV2(state,.05,{x:1,z:0});assert.equal(state.target,null);assert.deepEqual(state.path,[]);
  assert.equal(state.mail.taken,false);
  const previous=state.time;state.paused=true;stepV2(state,60,{x:1,z:1});
  assert.equal(state.time,previous);
  state.paused=false;const p={...state.player};stepV2(state,60,{x:1,z:1,run:true});
  assert.ok(Math.hypot(state.player.x-p.x,state.player.z-p.z)<=5.5*.05+.001);
  assert.ok(nearestV2(state)===null||typeof nearestV2(state).label==='string');
});
