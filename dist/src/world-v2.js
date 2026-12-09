export const LAND = [[-36,-22],[-20,-32],[9,-32],[27,-24],[31,-8],[28,12],[12,26],[-15,30],[-35,16],[-41,0]];
export const ISLAND = { x: 46, z: -10, rx: 8, rz: 9 };
export const BRIDGE = { x: 33.5, z: -10, w: 11, d: 3, cost: 3 };
export const PIER = { x: -17, z: 28, w: 2.4, d: 8 };
export const PLAYER_RADIUS = 0.32;

export const PATHS = [
  { points: [[-6,10],[-6,13],[0,13],[1,8],[1,1],[0,-6],[-6,-11],[-17,-15],[-24,-16]], width: 2.3 },
  { points: [[-6,13],[-11,13],[-15,14],[-17,17],[-17,24],[-17,28]], width: 2.2 },
  { points: [[-15,14],[-15,7],[-18,1],[-24,-5],[-24,-16]], width: 1.7 },
  { points: [[1,8],[6,9],[13,8],[20,3],[24,-5],[27,-10]], width: 2.3 },
  { points: [[0,-6],[5,-12],[8,-16],[8,-18.5]], width: 2.0 },
  { points: [[8,-16],[10,-12],[20,-10],[27,-10]], width: 1.8 },
  { points: [[8,-18.5],[11,-23],[17,-24],[20,-21]], width: 1.4 },
  { points: [[39,-10],[42,-8],[46,-8],[49,-10],[49,-15]], width: 1.5 },
];

const item = (id, type, x, z, extra = {}) => ({ id, type, x, z, ...extra });
const woodPoints = [[-10,15],[-14,9],[-18,3],[-25,-7],[-22,-20],[-8,-22],[6,-24],[21,-13],[17,13],[-27,18]];
const treePoints = [[-29,-23],[-25,-20],[-20,-25],[-17,-19],[-29,-14],[-22,-11],[-18,-10],[-33,-7],[-35,3],[-32,11],[-28,14],[-12,24],[-7,25],[13,20],[19,13],[24,5],[26,-2],[23,-18],[18,-28],[4,-27],[-4,-27],[-9,-18],[-13,-21],[-31,-17],[-26,3],[-29,7],[-11,3],[11,15],[22,-24],[47,-4],[50,-8],[43,-17]];
const rockPoints = [[-35,-16],[-33,6],[-29,20],[-4,27],[18,19],[27,8],[29,-3],[24,-26],[-16,-27],[51,-13],[43,-5]];
const shellPoints = [[-27,22],[-23,25],[-10,27],[1,26],[18,18],[27,10],[44,-3],[50,-17]];

export const ENTITIES = [
  item('postoffice', 'postoffice', -6, 7, { w:7,d:6,h:4.3,color:'ochre',label:'夜航邮局',collision:'walls',wallThickness:0.25,doorWidth:1.8 }),
  item('bakerHouse', 'building', 6, 4, { w:5,d:5,h:4.1,color:'rose',label:'面包房',collision:'rect' }),
  item('fisherHut', 'building', -21, 14, { w:5,d:4,h:3.4,color:'teal',label:'渔夫的小屋',collision:'rect' }),
  item('gardenShed', 'building', 14, -16, { w:4,d:4,h:3.1,color:'sage',label:'花园工具房',collision:'rect' }),
  item('lighthouse', 'lighthouse', 46, -14, { w:4,d:4,h:9,collision:'circle',collisionRadius:2,label:'东岛灯塔' }),
  item('computer', 'computer', -6, 5.3, { w:1.8,d:0.9,h:1.5,radius:1.65,collision:'rect',label:'看看桌上的电脑' }),
  item('mailbag', 'mailbag', -4.5, 5.5, { w:0.65,d:0.5,h:0.7,radius:1.5,label:'拿起三封待送的信' }),
  item('bridge', 'bridge', 27, -10, { w:11,d:3,h:0.15,radius:1.8,spanCenterOffsetX:6.5,cost:3,label:'修好通往东岛的桥' }),
  item('well', 'well', 2, 1, { w:1.4,d:1.4,h:2.3,radius:1.8,collision:'circle',collisionRadius:0.65,label:'从井里取水' }),
  item('workbench', 'workbench', -10, 11, { w:2.1,d:0.9,h:1.1,radius:1.8,collision:'rect',label:'看看工作台' }),
  item('pier', 'pier', PIER.x, PIER.z, { w:PIER.w,d:PIER.d,h:0.1,label:'南岸木码头' }),
  item('fishSpot', 'fishSpot', -17, 28, { radius:1.9,castX:-17,castZ:33,label:'在海边抛竿' }),
  item('gardener', 'gardener', 8, -16, { radius:1.8,collision:'circle',collisionRadius:0.32,label:'和园丁阿葵说话' }),
  item('fisher', 'fisher', -17, 16, { radius:1.8,collision:'circle',collisionRadius:0.32,label:'和渔夫老周说话' }),
  item('keeper', 'keeper', 44, -8, { radius:1.8,collision:'circle',collisionRadius:0.32,label:'和守灯人林默说话' }),
  ...[5,7,9,11].map((x, i) => item(`plot${i}`, 'plot', x, -20, { w:1.5,d:1.5,radius:1.6,label:'一小块可以种花的地' })),
  ...woodPoints.map(([x,z],i) => item(`wood${i}`, 'wood', x,z, { w:0.7,d:0.4,radius:1.4,label:'拾起木料' })),
  ...treePoints.map(([x,z],i) => item(`tree${i}`, 'tree', x,z, { w:2.6,d:2.6,h:3.8+(i%4)*0.5,variant:i%4,collision:'circle',collisionRadius:0.4 })),
  ...rockPoints.map(([x,z],i) => item(`rock${i}`, 'rock', x,z, { w:0.9+(i%3)*0.25,d:0.8,h:0.6+(i%2)*0.25,collision:'circle',collisionRadius:0.43+(i%3)*0.08 })),
  ...shellPoints.map(([x,z],i) => item(`shell${i}`, 'shell', x,z, { w:0.25,d:0.2,radius:1.25,label:'拾起一枚贝壳' })),
];

export const WORLD = {
  id:'beixi', title:'北汐 · 把日子慢慢寄出去', bounds:{minX:-43,maxX:56,minZ:-34,maxZ:35},
  spawn:{x:-4.5,z:13}, seaHeight:-0.7, land:LAND, island:ISLAND, bridge:BRIDGE, pier:PIER,
  paths:PATHS, entities:ENTITIES,
};

const byId = new Map(ENTITIES.map(entity => [entity.id, entity]));
export function getEntity(id) { return typeof id === 'string' ? byId.get(id) || null : null; }

export function insidePolygon(x,z,points=LAND) {
  let inside = false;
  for(let i=0,j=points.length-1;i<points.length;j=i++) {
    const [xi,zi]=points[i], [xj,zj]=points[j];
    if ((zi>z)!==(zj>z) && x < (xj-xi)*(z-zi)/(zj-zi)+xi) inside=!inside;
  }
  return inside;
}
const inRect = (x,z,r) => Math.abs(x-r.x)<=r.w/2 && Math.abs(z-r.z)<=r.d/2;
export function onTerrain(x,z,state) {
  return insidePolygon(x,z) || ((x-ISLAND.x)/ISLAND.rx)**2+((z-ISLAND.z)/ISLAND.rz)**2<=1 || inRect(x,z,PIER) || (!!state?.bridge?.built && inRect(x,z,BRIDGE));
}

export function entityColliders(entity) {
  if (!entity.collision) return [];
  if (entity.collision==='circle') return [{shape:'circle',x:entity.x,z:entity.z,r:entity.collisionRadius || 0.4}];
  if (entity.collision==='walls') {
    const {x,z,w,d}=entity, t=entity.wallThickness||0.25, door=entity.doorWidth||1.8;
    const side=(w-door)/2;
    return [
      {shape:'rect',x:x-w/2+t/2,z,w:t,d}, {shape:'rect',x:x+w/2-t/2,z,w:t,d},
      {shape:'rect',x,z:z-d/2+t/2,w,d:t},
      {shape:'rect',x:x-w/2+side/2,z:z+d/2-t/2,w:side,d:t},
      {shape:'rect',x:x+w/2-side/2,z:z+d/2-t/2,w:side,d:t},
    ];
  }
  return [{shape:'rect',x:entity.x,z:entity.z,w:entity.w||1,d:entity.d||1}];
}

const colliders = ENTITIES.flatMap(entity => entityColliders(entity).map(collider => ({...collider,entityId:entity.id})));
export function isWalkable(x,z,state, radius=PLAYER_RADIUS) {
  if (!Number.isFinite(x)||!Number.isFinite(z)) return false;
  for (const [dx,dz] of [[0,0],[1,0],[-1,0],[0,1],[0,-1],[.707,.707],[-.707,.707],[.707,-.707],[-.707,-.707]]) {
    if(!onTerrain(x+dx*radius,z+dz*radius,state)) return false;
  }
  return !colliders.some(c=>{
    if(state?.gathered?.[c.entityId])return false;
    if(c.shape==='circle')return Math.hypot(x-c.x,z-c.z)<radius+c.r;
    const px=Math.max(c.x-c.w/2,Math.min(x,c.x+c.w/2));
    const pz=Math.max(c.z-c.d/2,Math.min(z,c.z+c.d/2));
    return (x-px)**2+(z-pz)**2<radius**2;
  });
}

export function groundHeight(x,z,state) {
  if(inRect(x,z,PIER) || (state?.bridge?.built && inRect(x,z,BRIDGE)))return 0.08;
  return onTerrain(x,z,state)?0:-0.7;
}
