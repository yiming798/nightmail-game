export const WORLD_WIDTH = 1600;
export const WORLD_HEIGHT = 1000;
export const PLAYER_RADIUS = 16;

const object = (id, x, y, label, kind, radius = 105) => ({ id, x, y, label, kind, radius });
const exit = (id, x, y, label, to) => ({ ...object(id, x, y, label, 'exit', 112), to });

const roomDoor = exit('door', 1390, 550, '推开透着海光的门', 'canal');
const canalExit = exit('exit', 1430, 600, '穿过邮局，去风巷', 'wind');
const canalBack = exit('back', 100, 820, '回电脑房', 'room');
const windExit = exit('exit', 1410, 540, '沿折叠梯上屋顶', 'roof');
const windBack = exit('back', 100, 820, '回石渠邮局', 'canal');
const roofBack = exit('back', 100, 820, '沿梯子回风巷', 'wind');

export const SCENES = {
  room: {
    id: 'room', title: '凌晨三点的房间', subtitle: '那封信，还没找到收件人。',
    spawn: { x: 790, y: 800 }, bounds: { x: 110, y: 460, w: 1390, h: 480 },
    obstacles: [{ x: 590, y: 330, w: 430, h: 200 }],
    objects: [object('computer', 760, 390, '看看还亮着的电脑', 'computer', 185), object('letter', 850, 450, '拿起那封信', 'letter', 110), roomDoor, object('window', 260, 400, '听听窗外', 'memory', 145)],
    exits: [roomDoor],
  },
  canal: {
    id: 'canal', title: '石渠邮局', subtitle: '让水找到它要去的地方。',
    spawn: { x: 220, y: 810 }, bounds: { x: 65, y: 425, w: 1470, h: 515 },
    obstacles: [{ x: 145, y: 515, w: 595, h: 90 }, { x: 820, y: 515, w: 575, h: 90 }],
    objects: [object('boat', 330, 650, '把信放上小邮船', 'boat'), object('gate0', 580, 690, '转动第一块水闸', 'gate'), object('gate1', 1000, 680, '转动第二块水闸', 'gate'), object('flowers', 660, 820, '看看石缝里的花', 'memory', 95), canalExit, canalBack],
    exits: [canalExit, canalBack],
  },
  wind: {
    id: 'wind', title: '晾衣风巷', subtitle: '风会替你，托住一封轻轻的信。',
    spawn: { x: 200, y: 810 }, bounds: { x: 65, y: 435, w: 1470, h: 505 },
    obstacles: [{ x: 1080, y: 330, w: 250, h: 230 }],
    objects: [object('vane0', 560, 700, '转动第一架风帆', 'vane'), object('vane1', 980, 660, '转动第二架风帆', 'vane'), object('basket', 1220, 440, '望一眼高处的信篮', 'basket', 178), object('chime', 1220, 750, '轻轻碰一下风铃', 'memory', 100), windExit, windBack],
    exits: [windExit, windBack],
  },
  roof: {
    id: 'roof', title: '最后一盏灯', subtitle: '让海那边的人，看见你。',
    spawn: { x: 230, y: 810 }, bounds: { x: 65, y: 440, w: 1470, h: 500 },
    obstacles: [{ x: 675, y: 575, w: 70, h: 140 }],
    objects: [object('lamp', 350, 720, '拿起那盏灯', 'lamp'), object('socket0', 600, 760, '靠近左边的灯座', 'socket', 90), object('socket1', 800, 590, '靠近高处的灯座', 'socket', 90), object('socket2', 1000, 790, '靠近右边的灯座', 'socket', 90), object('mirror', 1070, 500, '转动旧反光板', 'mirror', 110), object('crank', 1260, 610, '看看横过海面的送信索', 'crank', 110), roofBack],
    exits: [roofBack],
  },
};

export function isWalkable(sceneId, x, y, radius = PLAYER_RADIUS) {
  const scene = SCENES[sceneId];
  if (!scene || !Number.isFinite(x) || !Number.isFinite(y)) return false;
  const b = scene.bounds;
  if (x < b.x + radius || x > b.x + b.w - radius || y < b.y + radius || y > b.y + b.h - radius) return false;
  return !scene.obstacles.some(rect => {
    const closestX = Math.max(rect.x, Math.min(x, rect.x + rect.w));
    const closestY = Math.max(rect.y, Math.min(y, rect.y + rect.h));
    return (x - closestX) ** 2 + (y - closestY) ** 2 < radius ** 2;
  });
}

export function segmentIsClear(sceneId, from, to) {
  const distance = Math.hypot(to.x - from.x, to.y - from.y);
  const samples = Math.max(1, Math.ceil(distance / 8));
  for (let i = 1; i <= samples; i++) {
    const t = i / samples;
    if (!isWalkable(sceneId, from.x + (to.x - from.x) * t, from.y + (to.y - from.y) * t)) return false;
  }
  return true;
}
