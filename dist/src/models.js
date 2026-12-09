import * as THREE from '../vendor/three.module.js';
import { createMaterials, PALETTE } from './materials.js';

let defaultMaterials;
const matFor = materials => materials || (defaultMaterials ||= createMaterials());
const unitBox = new THREE.BoxGeometry(1, 1, 1);
const sphere = new THREE.SphereGeometry(1, 10, 7);
const cylinder = new THREE.CylinderGeometry(1, 1, 1, 9);
const up = new THREE.Vector3(0, 1, 0);
const color = name => new THREE.Color(PALETTE[name] || name);
const clamp = (x, a, b) => Math.max(a, Math.min(b, x));

function mesh(parent, geometry, material, x = 0, y = 0, z = 0, scale = null) {
  const result = new THREE.Mesh(geometry, material);
  result.position.set(x, y, z);
  if (scale) result.scale.set(...scale);
  result.castShadow = result.receiveShadow = true;
  parent.add(result);
  return result;
}
function box(parent, material, w, h, d, x = 0, y = 0, z = 0) { return mesh(parent, unitBox, material, x, y, z, [w, h, d]); }
function ball(parent, material, rx, ry, rz, x = 0, y = 0, z = 0) { return mesh(parent, sphere, material, x, y, z, [rx, ry, rz]); }
function rod(parent, material, a, b, radius = .05) {
  const from = new THREE.Vector3(...a), to = new THREE.Vector3(...b), delta = to.clone().sub(from);
  const result = mesh(parent, cylinder, material);
  result.position.copy(from.add(to).multiplyScalar(.5));
  result.scale.set(radius, delta.length(), radius);
  result.quaternion.setFromUnitVectors(up, delta.normalize());
  return result;
}
function group(parent, x = 0, y = 0, z = 0) { const result = new THREE.Group(); result.position.set(x, y, z); parent?.add(result); return result; }

/** Batch static surfaces by pigment while preserving movable/occluding groups. */
function bake(root) {
  root.updateMatrixWorld(true);
  const inverse = root.matrixWorld.clone().invert(), batches = new Map(), remove = [];
  root.traverse(object => {
    if (!object.isMesh || object.isInstancedMesh || object.userData.dynamic || Array.isArray(object.material)) return;
    const transformed = object.geometry.clone().applyMatrix4(inverse.clone().multiply(object.matrixWorld));
    const geometry = transformed.index ? transformed.toNonIndexed() : transformed;
    const p = geometry.getAttribute('position'), n = geometry.getAttribute('normal'), uv = geometry.getAttribute('uv');
    if (!batches.has(object.material)) batches.set(object.material, { p: [], n: [], uv: [] });
    const batch = batches.get(object.material);
    for (let i = 0; i < p.count; i++) {
      batch.p.push(p.getX(i), p.getY(i), p.getZ(i));
      batch.n.push(n ? n.getX(i) : 0, n ? n.getY(i) : 1, n ? n.getZ(i) : 0);
      batch.uv.push(uv?.getX(i) || 0, uv?.getY(i) || 0);
    }
    geometry.dispose(); if (transformed !== geometry) transformed.dispose();
    remove.push(object);
  });
  remove.forEach(object => object.removeFromParent());
  for (const [material, data] of batches) {
    const geometry = new THREE.BufferGeometry();
    geometry.setAttribute('position', new THREE.Float32BufferAttribute(data.p, 3));
    geometry.setAttribute('normal', new THREE.Float32BufferAttribute(data.n, 3));
    geometry.setAttribute('uv', new THREE.Float32BufferAttribute(data.uv, 2));
    geometry.computeBoundingSphere();
    mesh(root, geometry, material);
  }
  return root;
}

function gableRoof(parent, m, w, d, rise, y, chimneyEnabled = true) {
  const result = group(parent, 0, y, 0), span = w / 2 + .22;
  const length = Math.hypot(span, rise), angle = Math.atan2(rise, span);
  for (const side of [-1, 1]) {
    const slope = group(result, side * span / 2, rise / 2, 0);
    slope.rotation.z = -side * angle;
    box(slope, m.get('roof'), length, .12, d + .48);
    for (let row = 0; row < 6; row++) {
      const strip = box(slope, m.get(row % 2 ? 'roofLight' : 'roof', row % 3 - 1), length + .02, .055, .09, 0, .085, -d / 2 + row * d / 5);
      strip.rotation.y = (row % 3 - 1) * .006;
    }
  }
  rod(result, m.get('roofLight'), [0, rise + .06, -d / 2 - .24], [0, rise + .06, d / 2 + .24], .1);
  if (chimneyEnabled) {
    const chimney = group(result, -w * .24, rise * .45, -d * .24);
    box(chimney, m.get('ivory', -1), .37, .49, .4, 0, .18, 0);
    box(chimney, m.get('roofDark'), .46, .1, .48, 0, .43, 0);
  }
  bake(result);
  return result;
}

function triangleWall(parent, m, w, rise, y, z, name) {
  const shape = new THREE.Shape(); shape.moveTo(-w / 2, 0); shape.lineTo(w / 2, 0); shape.lineTo(.08, rise); shape.closePath();
  return mesh(parent, new THREE.ExtrudeGeometry(shape, { depth: .13, bevelEnabled: false }), m.get(name), 0, y, z);
}

function windowFrame(parent, m, x, y, z, width = 1, height = 1.2, facing = 0) {
  const result = group(parent, x, y, z); result.rotation.y = facing;
  box(result, m.get('woodDark'), width + .13, height + .14, .1);
  box(result, m.get('glow', 0, { emissive: PALETTE.glow, emissiveIntensity: .22 }), width - .12, height - .1, .07, 0, 0, .075);
  for (const sx of [-1, 1]) box(result, m.get('ivory'), .075, height + .1, .15, sx * width / 2, 0, .12);
  for (const sy of [-1, 1]) box(result, m.get('ivory'), width + .12, .075, .15, 0, sy * height / 2, .12);
  box(result, m.get('woodLight'), .055, height, .1, 0, 0, .13);
  box(result, m.get('woodLight'), width, .055, .1, 0, .06, .13);
  for (const side of [-1, 1]) {
    const shutter = group(result, side * (width / 2 + .19), 0, .08); shutter.rotation.y = side * -.25;
    box(shutter, m.get('teal', side), .32, height + .05, .085);
    for (let i = 0; i < 4; i++) box(shutter, m.get('teal', -1), .3, .025, .022, 0, -height * .3 + i * height * .2, .055);
  }
  box(result, m.get('stoneLight'), width + .47, .11, .35, 0, -height / 2 - .09, .13);
  return result;
}

function envelope(parent, m, scale = 1) {
  const result = group(parent); result.scale.setScalar(scale);
  box(result, m.get('paper'), .34, .22, .025, 0, .11, 0);
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute([-.17,.22,.016, .17,.22,.016, 0,.09,.018], 3));
  geometry.computeVertexNormals(); mesh(result, geometry, m.get('ivory', 0, { doubleSide: true, plain: true }));
  return result;
}

function pot(parent, m, x, z, size = .5, flowers = false) {
  const result = group(parent, x, 0, z);
  const points = [new THREE.Vector2(size * .25, 0), new THREE.Vector2(size * .34, .06), new THREE.Vector2(size * .47, size * .8), new THREE.Vector2(size * .51, size * .85), new THREE.Vector2(size * .48, size * .94)];
  mesh(result, new THREE.LatheGeometry(points, 9), m.get('roofLight'));
  mesh(result, cylinder, m.get('soil'), 0, size * .87, 0, [size * .44, .03, size * .44]);
  for (let i = 0; i < 5; i++) {
    const angle = i * 2.399, reach = size * (.36 + i % 2 * .13), top = size * (1.3 + i % 3 * .17);
    const px = Math.cos(angle) * reach, pz = Math.sin(angle) * reach;
    rod(result, m.get('leafDark'), [0,size * .85,0], [px,top,pz], .018);
    const leaf = ball(result, m.get(i % 2 ? 'leafLight' : 'leaf'), size * .22, size * .07, size * .13, px, top - .08, pz);
    leaf.rotation.z = Math.cos(angle) * .5;
    if (flowers) for (let petal = 0; petal < 5; petal++) {
      const a = petal * Math.PI * .4;
      ball(result, m.get(i % 2 ? 'flower' : 'flowerLight'), .05, .025, .05, px + Math.cos(a) * .055, top, pz + Math.sin(a) * .055);
    }
  }
  return result;
}

function building(entity, m, enterable = false) {
  const root = new THREE.Group(), w = entity.w || 5, d = entity.d || 5;
  const rise = Math.min(1.35, w * .22, (entity.h || 4) - 2.51), h = (entity.h || 4) - rise - .16;
  const t = entity.wallThickness || .25, door = entity.doorWidth || 1.8;
  const wallName = 'plaster';
  const body = group(root), front = group(root), roofGroup = group(root);
  root.userData.frontWall = front; root.userData.roof = roofGroup;
  const floor = box(body, m.get(enterable ? 'woodLight' : 'stone'), w, .07, d, 0, .035, 0);
  floor.receiveShadow = true;
  if (enterable) {
    box(body, m.get(wallName), t, h, d, -w / 2 + t / 2, h / 2, 0);
    box(body, m.get(wallName, 1), t, h, d, w / 2 - t / 2, h / 2, 0);
    box(body, m.get(wallName, -1), w, h, t, 0, h / 2, -d / 2 + t / 2);
    const side = (w - door) / 2;
    box(front, m.get(wallName), side, h, t, -(door / 2 + side / 2), h / 2, d / 2 - t / 2);
    box(front, m.get(wallName, 1), side, h, t, door / 2 + side / 2, h / 2, d / 2 - t / 2);
    box(front, m.get(wallName), door, h - 2.35, t, 0, (h + 2.35) / 2, d / 2 - t / 2);
    // The opening is genuinely empty. Only its jambs and lintel are modeled.
    for (const side of [-1, 1]) box(front, m.get('woodDark'), .1, 2.37, .3, side * (door / 2 + .05), 1.185, d / 2 - .05);
    box(front, m.get('woodDark'), door + .18, .15, .31, 0, 2.38, d / 2 - .05);
    for (let z = -d / 2 + .2; z < d / 2; z += .42) box(body, m.get('wood', 1), w - .48, .008, .014, 0, .078, z);
    // Low wall shelf and pigeonholes stay inside the collision footprint.
    box(body, m.get('wood'), 2.5, .1, .42, w / 2 - .47, 1.17, -.15).rotation.y = Math.PI / 2;
    for (let i = 0; i < 5; i++) box(body, m.get('ivory', i % 3 - 1), .22, .33, .07, w / 2 - .33, 1.37, -.95 + i * .4).rotation.y = Math.PI / 2;
  } else {
    box(body, m.get(wallName), w, h, d, 0, h / 2, 0);
    box(front, m.get('woodDark'), 1.05, 2.1, .12, 0, 1.05, d / 2 + .03);
    for (let x = -.4; x <= .4; x += .2) box(front, m.get('teal', Math.round(x * 5) % 2), .18, 2.0, .07, x, 1.05, d / 2 + .11);
    ball(front, m.get('copper'), .04, .04, .04, .34, 1.02, d / 2 + .19);
  }
  for (const side of [-1, 1]) {
    windowFrame(front, m, side * w * .29, Math.max(1.5,h * .6), d / 2 + .025, Math.min(1.0, w * .21), .98);
    windowFrame(body, m, side * (w / 2 + .025), Math.max(1.45,h * .59), -.4, 1, .92, side * Math.PI / 2);
  }
  // Foundation stones are volumes, not a facade texture.
  for (let i = 0; i < Math.ceil(w); i++) {
    const x = -w / 2 + (i + .5) * w / Math.ceil(w);
    if (!enterable || Math.abs(x) > door / 2 + .35) box(front, m.get('stone', i % 3 - 1), w / Math.ceil(w) - .04, .35, .11, x, .18, d / 2 + .06);
  }
  triangleWall(roofGroup, m, w, rise, h, d / 2 - .12, wallName);
  triangleWall(roofGroup, m, w, rise, h, -d / 2, wallName);
  gableRoof(roofGroup, m, w, d, rise, h);
  if (enterable) {
    const sign = group(front, 0, 2.63, d / 2 + .22);
    box(sign, m.get('teal', -1), 1.55, .33, .11);
    const letter = envelope(sign, m, .92); letter.position.set(0, -.1, .075);
    for (const side of [-1, 1]) rod(sign, m.get('woodDark'), [side * .63,.15,0], [side * .63,.24,-.09], .02);
  }
  pot(front, m, -w / 2 + .48, d / 2 + .27, .65, true);
  if (!enterable) pot(front, m, w / 2 - .5, d / 2 + .25, .5, false);
  bake(body); bake(front); bake(roofGroup);
  root.userData.occluders = [roofGroup, front];
  return root;
}

function tree(entity, m) {
  const root = new THREE.Group(), h = entity.h || 4.2, v = entity.variant || 0;
  const trunk = group(root), canopy = group(root);
  rod(trunk, m.get('woodDark'), [0,0,0], [.08,h*.36,-.05], .18);
  rod(trunk, m.get('wood'), [.08,h*.34,-.05], [-.1,h-.9,.03], .12);
  for (let i = 0; i < 4; i++) {
    const a = i * 2.1 + v * .4;
    rod(trunk, m.get('woodDark'), [0,h*.49,0], [Math.cos(a)*.73,h-1.08+i*.075,Math.sin(a)*.62], .065);
  }
  const foliageGeometry = new THREE.SphereGeometry(1, 14, 8);
  const positions = foliageGeometry.getAttribute('position');
  for (let i = 0; i < positions.count; i++) {
    const x=positions.getX(i), y=positions.getY(i), z=positions.getZ(i);
    const irregular=1+.12*Math.sin(x*4.3+z*3.7+v)+.08*Math.sin(z*8-y*4);
    // Broad, compressed leaf masses with an asymmetric wind-shaped outline.
    positions.setXYZ(i,x*irregular+.13*(1-y*y),y*(.93+.08*Math.sin(x*5+z*3)),z*irregular);
  }
  foliageGeometry.computeVertexNormals();
  const crowns = new THREE.InstancedMesh(foliageGeometry, m.get('#ffffff',0,{texture:'leaf'}), 3);
  const transform = new THREE.Object3D();
  const leafNames = ['leafDark','leaf','leafLight'];
  for (let i=0;i<3;i++) {
    const a=i*1.7+v*.7, radius=.13+(v%2)*.12;
    transform.position.set(Math.cos(a)*radius+(v===1?-.14*i:0),h-.36-(2-i)*.4,Math.sin(a)*radius);
    transform.scale.set((1.37-i*.23)*(v===3?.82:1), .31+(i===1?.06:0),1.08-i*.16);
    transform.rotation.set(.04*Math.sin(a),v*.85+i*.25,.045*Math.cos(a)); transform.updateMatrix();
    crowns.setMatrixAt(i,transform.matrix); crowns.setColorAt(i,color(leafNames[i]));
  }
  crowns.castShadow=crowns.receiveShadow=true;canopy.add(crowns);
  root.userData.canopy=canopy;root.userData.occluders=[canopy];root.userData.swaySeed=v*1.7;
  bake(trunk);return root;
}

function person(kind, m) {
  const root=new THREE.Group(), body=group(root), skin=m.get('skin'), cloth=m.get(kind==='gardener'?'rose':kind==='fisher'?'sage':kind==='keeper'?'teal':'blue');
  const legs=[],arms=[];
  for(const side of [-1,1]) {
    const leg=group(root,side*.105,.58,0);
    mesh(leg,new THREE.CylinderGeometry(.085,.072,.48,7),m.get('trousers'),0,-.23,0);
    ball(leg,m.get('woodDark'),.085,.075,.14,0,-.505,.04);
    legs.push(leg);
    const arm=group(root,side*.235,1.08,0);
    mesh(arm,new THREE.CylinderGeometry(.075,.06,.33,7),cloth,0,-.16,0);
    ball(arm,skin,.06,.075,.06,0,-.36,0);
    arms.push(arm);
  }
  mesh(body,new THREE.CylinderGeometry(.19,.25,.5,8),cloth,0,.87,0);
  if(kind!=='player')box(body,m.get(kind==='gardener'?'ivory':'woodLight'),.28,.31,.045,0,.81,.205);
  rod(body,m.get('woodDark'),[0,1.09,.18],[0,.66,.23],.012);
  const head=group(root,0,1.29,0);
  ball(head,skin,.165,.18,.16);
  for(const side of [-1,1])ball(head,m.get('hair',0,{plain:true}),.013,.018,.014,side*.052,.025,.15);
  ball(head,skin,.032,.037,.04,0,-.012,.162);
  mesh(head,new THREE.SphereGeometry(.172,9,6,0,Math.PI*2,0,Math.PI*.47),m.get(kind==='keeper'?'stoneLight':'hair'),0,.045,-.018);
  const hat=group(head,0,.137,0);
  mesh(hat,cylinder,m.get('woodLight'),0,0,0,[kind==='gardener'?.31:.265,.035,.25]);
  mesh(hat,new THREE.CylinderGeometry(.15,.19,.126,9),m.get(kind==='fisher'?'blue':'woodLight'),0,.06,0);
  const bag=group(root,.245,.77,.04);
  box(bag,m.get(kind==='player'?'postbag':'teal',-1),.25,.29,.17);
  box(bag,m.get(kind==='player'?'roofLight':'sage'),.27,.1,.19,0,.12,.005);
  rod(body,m.get('woodDark'),[-.18,1.08,.2],[.25,.76,.2],.025);
  if(kind==='gardener') { const flower=group(body,-.23,.67,.16);rod(flower,m.get('leafDark'),[0,0,0],[0,.35,0],.014);ball(flower,m.get('flower'),.08,.04,.07,0,.37,0); }
  if(kind==='keeper')rod(body,m.get('ivory'),[-.14,1.1,.2],[.12,1.02,.23],.045);
  bake(body); legs.forEach(bake);arms.forEach(bake);bake(head);bake(bag);
  root.userData.legs=legs;root.userData.arms=arms;root.userData.head=head;root.userData.bag=bag;root.userData.body=body;
  return root;
}

function bridge(entity,m,pier=false) {
  const root=new THREE.Group(), w=entity.w||11,d=entity.d||3,offset=pier?0:(entity.spanCenterOffsetX||0),base=group(root,offset,0,0);
  const segments=[];
  if(pier) {
    const deck=group(base);
    for(let i=0;i<Math.ceil(d/.38);i++)box(deck,m.get('woodLight',i%3-1),w,.14,d/Math.ceil(d/.38)-.025,0,.01,-d/2+(i+.5)*d/Math.ceil(d/.38));
    bake(deck);
  } else for(let segment=0;segment<3;segment++) {
    const deck=group(base);const length=w/3,count=Math.ceil(length/.4),start=-w/2+segment*length;
    for(let i=0;i<count;i++){const plank=box(deck,m.get('woodLight',(i+segment)%3-1),length/count-.025,.14,d,start+(i+.5)*length/count,.01,0);plank.rotation.y=(i%3-1)*.006;}
    for(const side of[-1,1])rod(deck,m.get('woodDark'),[start,.8,side*(d/2-.08)],[start+length,.8,side*(d/2-.08)],.04);
    bake(deck);segments.push(deck);
  }
  const supports=group(base);
  if(pier)for(const sx of[-1,1])for(const z of[-d/2+.2,0,d/2-.2])rod(supports,m.get('woodDark'),[sx*(w/2-.15),-.9,z],[sx*(w/2-.15),.62,z],.09);
  else for(let i=0;i<4;i++)for(const sz of[-1,1])rod(supports,m.get('woodDark'),[-w/2+i*w/3,-.8,sz*(d/2-.1)],[-w/2+i*w/3,1.0,sz*(d/2-.1)],.085);
  bake(supports);root.userData.segments=segments;root.userData.deck=base;return root;
}

function computer(entity,m) {
  const root=new THREE.Group(), furniture=group(root),w=entity.w||1.8,d=entity.d||.9;
  box(furniture,m.get('woodLight'),w,.1,d,0,.86,0);
  for(const x of[-w/2+.12,w/2-.12])for(const z of[-d/2+.12,d/2-.12])box(furniture,m.get('wood'),.1,.81,.1,x,.405,z);
  box(furniture,m.get('ivory'),.56,.48,.4,-.22,1.15,-.12);
  box(furniture,m.get('stoneLight'),.4,.07,.3,-.22,.94,-.08);
  box(furniture,m.get('woodDark'),.46,.35,.035,-.22,1.17,.1);
  const screen=box(root,m.get('ink',0,{emissive:'#8bba9d',emissiveIntensity:.17,plain:true}),.4,.29,.015,-.22,1.17,.125);
  screen.userData.dynamic=true;root.userData.screen=screen;
  const lines=group(root,-.22,1.17,.14);
  for(let i=0;i<3;i++)box(lines,m.get('sage',0,{emissive:'#b8d8ac',emissiveIntensity:.55,plain:true}),.22-i*.025,.013,.005,-.035,.07-i*.055,0);
  root.userData.screenLines=lines;
  box(furniture,m.get('ivory'),.54,.045,.18,-.16,.935,.27).rotation.x=.08;
  for(let row=0;row<2;row++)for(let col=0;col<8;col++)box(furniture,m.get('stone'),.042,.012,.042,-.37+col*.06,.966,.23+row*.065);
  mesh(furniture,cylinder,m.get('metal'),.62,.94,-.04,[.13,.045,.13]);
  rod(furniture,m.get('metal'),[.62,.96,-.04],[.62,1.34,-.07],.025);
  rod(furniture,m.get('metal'),[.62,1.34,-.07],[.42,1.45,.01],.025);
  mesh(furniture,new THREE.ConeGeometry(.17,.14,9,1,true),m.get('roofLight',0,{doubleSide:true}),.42,1.43,.01).rotation.z=-.28;
  const light=new THREE.PointLight(0xffd9a0,1.2,3.4,2);light.position.set(.4,1.34,.08);root.add(light);root.userData.lamp=light;
  bake(furniture);return root;
}

function well(entity,m) {
  const root=new THREE.Group(),body=group(root);
  for(let row=0;row<3;row++)for(let i=0;i<10;i++) { const a=i*Math.PI*.2+(row%2)*.16;const stone=box(body,m.get('stone',i%3-1),.34,.22,.25,Math.cos(a)*.52,.13+row*.22,Math.sin(a)*.52);stone.rotation.y=-a; }
  mesh(body,cylinder,m.get('waterDark'),0,.2,0,[.44,.04,.44]);
  for(const x of[-.52,.52])box(body,m.get('woodDark'),.1,1.9,.13,x,.95,0);
  rod(body,m.get('wood'),[-.58,1.52,0],[.58,1.52,0],.06);
  rod(body,m.get('woodLight'),[0,1.52,0],[0,.8,0],.015);
  mesh(body,new THREE.CylinderGeometry(.18,.14,.25,9,1,true),m.get('wood'),0,.76,0);
  gableRoof(body,m,1.4,1.35,.35,1.78,false);bake(body);return root;
}

function workbench(entity,m) {
  const root=new THREE.Group(),w=entity.w||2.1,d=entity.d||.9,h=entity.h||1.1;
  box(root,m.get('woodLight'),w,.13,d,0,h-.065,0);
  for(const x of[-w/2+.13,w/2-.13])for(const z of[-d/2+.13,d/2-.13])box(root,m.get('wood'),.13,h-.13,.13,x,(h-.13)/2,z);
  box(root,m.get('woodDark'),w-.13,.12,.13,0,.25,0);
  box(root,m.get('metal'),.22,.07,.1,-.35,h+.045,.05).rotation.y=.45;
  rod(root,m.get('woodDark'),[-.35,h+.04,.05],[-.04,h+.04,.25],.025);
  for(let i=0;i<3;i++)box(root,m.get('wood',i-1),.65,.055,.16,.5,h+.03+i*.055,-.09).rotation.y=.09*i;
  bake(root);return root;
}

function lighthouse(entity,m) {
  const root=new THREE.Group(),h=entity.h||9,body=group(root);
  mesh(body,new THREE.CylinderGeometry(1.36,1.9,h*.79,12),m.get('ivory'),0,h*.395,0);
  for(const y of[h*.24,h*.5,h*.76])mesh(body,new THREE.CylinderGeometry(1.9-y/h*.62,1.9-y/h*.62,.17,12),m.get('roofLight'),0,y,0);
  box(body,m.get('teal'),.72,1.58,.18,0,.79,1.87);
  for(const y of[2.5,4.4]){box(body,m.get('woodDark'),.42,.65,.08,.14,y,1.74-y*.035);box(body,m.get('glow',0,{emissive:PALETTE.glow,emissiveIntensity:.18}),.3,.51,.06,.14,y,1.79-y*.035);}
  mesh(body,cylinder,m.get('stone'),0,h*.79,0,[1.76,.18,1.76]);
  for(let i=0;i<12;i++){const a=i*Math.PI/6;rod(body,m.get('metal'),[Math.cos(a)*1.6,h*.8,Math.sin(a)*1.6],[Math.cos(a)*1.6,h*.87,Math.sin(a)*1.6],.035);}
  mesh(body,new THREE.TorusGeometry(1.6,.035,5,24),m.get('metal'),0,h*.87,0).rotation.x=Math.PI/2;
  const lamp=group(root,0,h*.875,0);
  mesh(lamp,cylinder,m.get('glow',0,{emissive:PALETTE.glow,emissiveIntensity:.45}),0,0,0,[.67,.92,.67]);
  for(let i=0;i<6;i++){const a=i*Math.PI/3;rod(body,m.get('metal'),[Math.cos(a)*.79,h*.82,Math.sin(a)*.79],[Math.cos(a)*.79,h*.93,Math.sin(a)*.79],.05);}
  mesh(body,new THREE.ConeGeometry(1.11,.65,12),m.get('roofDark'),0,h*.96,0);
  const beacon=new THREE.PointLight(0xffdfa5,0,15,1.6);beacon.position.set(0,h*.875,0);root.add(beacon);
  root.userData.beacon=beacon;root.userData.lamp=lamp;
  bake(body);return root;
}

function plot(entity,m) {
  const root=new THREE.Group(),w=entity.w||1.5,d=entity.d||1.5,bed=group(root),plants=group(root),blooms=group(root);
  const soil=box(bed,m.get('soil'),w-.12,.08,d-.12,0,.025,0);soil.userData.dynamic=true;
  for(const side of[-1,1]){box(bed,m.get('wood'),w,.11,.075,0,.055,side*d/2);box(bed,m.get('wood'),.075,.11,d,side*w/2,.055,0);}
  for(let i=0;i<3;i++)for(let j=0;j<3;j++) {
    const x=(i-1)*.38,z=(j-1)*.38,stem=group(plants,x,.08,z),flower=group(blooms,x,.08,z);
    rod(stem,m.get('leafDark'),[0,0,0],[.035,.63,0],.018);
    for(const side of[-1,1]){const leaf=ball(stem,m.get(side<0?'leaf':'leafLight'),.17,.04,.075,side*.1,.3+side*.075,0);leaf.rotation.z=side*.48;}
    for(let k=0;k<5;k++){const a=k*Math.PI*.4;ball(flower,m.get((i+j)%2?'flower':'flowerLight'),.08,.038,.07,Math.cos(a)*.095,.65,Math.sin(a)*.095);}
    ball(flower,m.get('glow'),.045,.04,.045,0,.67,0);
  }
  bake(bed);bake(plants);bake(blooms);root.userData.plants=plants;root.userData.blooms=blooms;root.userData.soil=soil;return root;
}

function fishSpot(entity,m) {
  // Active line and float belong to scene.js, anchored to the player's hand.
  // This local model is the spare rod leaning against the pier's stand.
  const root=new THREE.Group(),stand=group(root,-.76,0,.15),rodGroup=group(root);
  rod(stand,m.get('woodDark'),[0,0,0],[0,.55,0],.04);
  rod(rodGroup,m.get('woodDark'),[-.76,.36,.15],[-.2,2.0,1.8],.025);
  rodGroup.rotation.x=.05;
  root.userData.rod=rodGroup;bake(stand);bake(rodGroup);return root;
}

function loose(entity,m) {
  const root=new THREE.Group();
  if(entity.type==='wood') {
    for(let i=0;i<3;i++){const a=[-.3,.09+i*.06,(i-1)*.105],b=[.3,.09+i*.06,(i-1)*.105+.025];rod(root,m.get('wood',i-1),a,b,.07);ball(root,m.get('woodLight'),.014,.061,.061,.305,b[1],b[2]);}
  } else if(entity.type==='rock') {
    const geometry=new THREE.DodecahedronGeometry(1,1);const p=geometry.getAttribute('position');
    for(let i=0;i<p.count;i++)p.setY(i,Math.max(-.45,p.getY(i)));
    geometry.computeVertexNormals();mesh(root,geometry,m.get('stone'),0,(entity.h||.6)*.35,0,[(entity.w||.9)*.53,(entity.h||.6)*.65,(entity.d||.8)*.55]);
  } else if(entity.type==='shell') {
    ball(root,m.get('paper'),.15,.06,.12,0,.065,0);
    for(let i=0;i<6;i++){const a=-1.1+i*.44;rod(root,m.get('flowerLight'),[0,.09,-.08],[Math.sin(a)*.125,.11,Math.cos(a)*.1],.007);}
  } else if(entity.type==='mailbag') {
    box(root,m.get('teal'),.52,.48,.35,0,.27,0);
    box(root,m.get('sage'),.55,.13,.39,0,.53,0);
    const handle=mesh(root,new THREE.TorusGeometry(.15,.025,5,12,Math.PI),m.get('woodDark'),0,.59,0);handle.rotation.z=0;
    const letter=envelope(root,m,.9);letter.position.set(-.07,.37,.21);letter.rotation.z=-.12;
  } else {
    mesh(root,new THREE.DodecahedronGeometry(.22,0),m.get('ivory'),0,.22,0);
  }
  bake(root);return root;
}

export function createEntityModel(entity, materials) {
  const m=matFor(materials);let result;
  if(entity.type==='postoffice')result=building(entity,m,true);
  else if(entity.type==='building')result=building(entity,m,false);
  else if(entity.type==='tree')result=tree(entity,m);
  else if(['gardener','fisher','keeper'].includes(entity.type))result=person(entity.type,m);
  else if(entity.type==='bridge'||entity.type==='pier')result=bridge(entity,m,entity.type==='pier');
  else if(entity.type==='computer')result=computer(entity,m);
  else if(entity.type==='well')result=well(entity,m);
  else if(entity.type==='workbench')result=workbench(entity,m);
  else if(entity.type==='lighthouse')result=lighthouse(entity,m);
  else if(entity.type==='plot')result=plot(entity,m);
  else if(entity.type==='fishSpot')result=fishSpot(entity,m);
  else result=loose(entity,m);
  result.name=`${entity.type}:${entity.id}`;result.userData.entityId=entity.id;result.userData.entityType=entity.type;result.userData.materials=m;
  result.userData.dimensions={w:entity.w,d:entity.d,h:entity.h};
  return result;
}

export function createPlayerModel() {
  const result=person('player',matFor());result.name='player';return result;
}

export function updateEntityModel(group,entity,state,t=0,dt=0) {
  const data=group.userData;
  if(entity.type==='wood'||entity.type==='shell') {group.visible=!state.gathered?.[entity.id];return;}
  if(entity.type==='mailbag'){group.visible=!state.mail?.taken;return;}
  if(entity.type==='bridge') {
    const count=state.bridge?.built?3:clamp(Math.floor(state.bridge?.boards||0),0,3);
    data.segments?.forEach((segment,index)=>{segment.visible=index<count;});return;
  }
  if(entity.type==='plot') {
    const plot=state.plots?.[entity.id]||{stage:'empty',growth:0};const planted=plot.stage!=='empty';
    const growth=clamp((plot.growth||0)/25,0,1);
    const mature=plot.stage==='bloom';
    data.plants.visible=planted;data.plants.scale.y=planted ? .18+growth*.82 : 1;
    data.blooms.visible=planted&&mature;
    if(data.soil)data.soil.material=data.materials.get(plot.watered?'wetSoil':'soil');return;
  }
  if(entity.type==='tree'&&data.canopy) {data.canopy.rotation.z=Math.sin(t*.7+(data.swaySeed||0))*.012;return;}
  if(entity.type==='lighthouse') {
    const on=(state.mail?.delivered||[]).includes('keeper')||state.finished;
    data.lamp.visible=on;data.beacon.intensity=on?5.5:0;return;
  }
  if(entity.type==='fishSpot') {
    data.rod.visible=!state.fishing?.active;return;
  }
  if(entity.type==='computer'&&data.screenLines) {data.screenLines.scale.x=state.finished?1.1:.88+Math.sin(t*.5)*.025;return;}
  if(['gardener','fisher','keeper'].includes(entity.type)) {
    if(data.head)data.head.rotation.y=Math.sin(t*.37+entity.x)*.08;
    if(data.arms)data.arms.forEach((arm,i)=>{arm.rotation.x=Math.sin(t*.9+i)*.035;});
  }
}
