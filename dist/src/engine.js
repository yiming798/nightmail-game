import { SCENES, WORLD_WIDTH, WORLD_HEIGHT, isWalkable, segmentIsClear } from './world.js';

const SPEED = 205;
const CELL = 24;
const COLS = Math.ceil(WORLD_WIDTH / CELL);
const ROWS = Math.ceil(WORLD_HEIGHT / CELL);
const finite = (value, fallback = 0) => typeof value === 'number' && Number.isFinite(value) ? value : fallback;
const clamp = (value, min, max) => Math.max(min, Math.min(max, value));
const turn = value => [0, 1, 2].includes(value) ? value : 0;
const dist = (a, b) => Math.hypot(a.x - b.x, a.y - b.y);
const memoryIds = ['window', 'flowers', 'chime'];

function initial() {
  return {
    version: 1, scene: 'room', player: { ...SCENES.room.spawn, facing: 1, moving: false }, time: 0,
    started: false, paused: false, letter: 'desk',
    canal: { gates: [0, 0], loaded: false, progress: 0, done: false, bloom: false, stop: -1 },
    wind: { vanes: [0, 0], progress: 0, done: false, stop: -1 },
    roof: { lamp: 'stand', socket: -1, mirror: 0, lit: false, progress: 0, done: false, posting: false, elapsed: 0, turns: 0 },
    visited: ['room'], memories: [], message: '', messageUntil: 0, finished: false,
    path: [], target: null, events: [], stepDistance: 0,
  };
}

export function createGame(saved = null) {
  const state = initial();
  let raw = saved;
  try { if (typeof raw === 'string') raw = JSON.parse(raw); } catch { return state; }
  if (!raw || typeof raw !== 'object' || raw.version !== 1) return state;
  state.started = raw.started === true;
  state.time = clamp(finite(raw.time), 0, 1e7);
  state.canal.gates = [turn(raw.canal?.gates?.[0]), turn(raw.canal?.gates?.[1])];
  state.canal.loaded = raw.canal?.loaded === true;
  state.canal.done = state.canal.loaded && raw.canal?.done === true;
  state.canal.progress = state.canal.done ? 1 : state.canal.loaded ? clamp(finite(raw.canal?.progress), 0, 0.999) : 0;
  state.canal.bloom = raw.canal?.bloom === true;
  state.wind.vanes = [turn(raw.wind?.vanes?.[0]), turn(raw.wind?.vanes?.[1])];
  state.wind.done = state.canal.done && raw.wind?.done === true;
  state.wind.progress = state.wind.done ? 1 : state.canal.done ? clamp(finite(raw.wind?.progress), 0, 0.999) : 0;
  const lamp = raw.roof?.lamp;
  if (state.wind.done && ['held', 'socket'].includes(lamp)) state.roof.lamp = lamp;
  if (state.roof.lamp === 'socket' && [0, 1, 2].includes(raw.roof?.socket)) state.roof.socket = raw.roof.socket;
  else if (state.roof.lamp === 'socket') state.roof.lamp = 'stand';
  state.roof.mirror = turn(raw.roof?.mirror);
  state.roof.lit = state.roof.lamp === 'socket' && state.roof.socket === 1 && state.roof.mirror === 2;
  state.roof.posting = state.wind.done && raw.roof?.posting === true;
  state.roof.elapsed = state.roof.posting ? clamp(finite(raw.roof?.elapsed), 0, 10) : 0;
  state.roof.turns = state.roof.posting ? clamp(Math.floor(finite(raw.roof?.turns)), 0, 4) : 0;
  state.roof.done = state.wind.done && raw.roof?.done === true;
  state.finished = state.roof.done;
  state.roof.progress = state.finished ? 1 : state.roof.posting ? clamp(state.roof.elapsed / 10 + state.roof.turns * 0.05, 0, 0.99) : 0;
  state.letter = state.finished ? 'sent' : state.roof.posting ? 'line' : state.wind.done ? 'roof' : state.canal.done ? state.wind.progress > 0 ? 'air' : 'basket' : state.canal.loaded ? 'boat' : raw.letter === 'held' ? 'held' : 'desk';
  const allowed = ['room', ...(state.letter !== 'desk' ? ['canal'] : []), ...(state.canal.done ? ['wind'] : []), ...(state.wind.done ? ['roof'] : [])];
  state.scene = allowed.includes(raw.scene) ? raw.scene : 'room';
  state.visited = [...new Set(['room', ...(Array.isArray(raw.visited) ? raw.visited.filter(id => allowed.includes(id)) : []), state.scene])];
  state.memories = [...new Set(Array.isArray(raw.memories) ? raw.memories.filter(id => memoryIds.includes(id)) : [])];
  const x = finite(raw.player?.x, SCENES[state.scene].spawn.x);
  const y = finite(raw.player?.y, SCENES[state.scene].spawn.y);
  state.player = { ...(isWalkable(state.scene, x, y) ? { x, y } : SCENES[state.scene].spawn), facing: raw.player?.facing === -1 ? -1 : 1, moving: false };
  return state;
}

function event(state, type, details = {}) {
  state.events.push({ type, time: state.time, scene: state.scene, ...details });
  if (state.events.length > 64) state.events.splice(0, state.events.length - 64);
}

function tell(state, message, duration = 4.5) {
  state.message = message;
  state.messageUntil = state.time + duration;
  return message;
}

function result(state, ok, message = '', duration = 4.5) {
  if (message) tell(state, message, duration);
  return { ok, message };
}

function labelFor(state, object) {
  const id = object.id;
  if (state.scene === 'room' && id === 'door') return state.letter === 'desk' ? '门外有海声。先拿上那封信' : '带着信，推开这扇门';
  if (state.scene === 'canal') {
    if (id === 'boat') return state.canal.done ? '小船已经把信送到了' : state.canal.loaded ? '看看小邮船停在哪里' : '把信放上小邮船';
    if (id === 'exit') return state.canal.done ? '穿过打开的邮局门' : '水轮还没有转起来';
    if (id === 'flowers') return state.canal.bloom ? '看看刚刚开出的花' : '看看等待水的花圃';
  }
  if (state.scene === 'wind') {
    if (id === 'exit') return state.wind.done ? '沿落下的梯子上屋顶' : '高处的梯子还没有落下';
    if (id === 'basket') return state.wind.done ? '信已经在上层等你' : '高处有一个空信篮';
  }
  if (state.scene === 'roof') {
    if (id.startsWith('socket')) {
      const index = Number(id.slice(-1));
      return state.roof.lamp === 'socket' && state.roof.socket === index ? '从灯座上拿起灯' : state.roof.lamp === 'held' ? '把灯放在这个灯座上' : '空灯座。先拿起那盏灯';
    }
    if (id === 'crank') return state.finished ? '再望一眼亮着的窗户' : state.roof.posting ? '慢慢摇，让信继续过海' : state.roof.lit ? '把信夹上送信索' : '送信索通向雾里。先找一束光';
  }
  return object.label;
}

export function objectsFor(state) {
  const visualOffsets = {
    canal: { gate0: [0, -42], gate1: [0, -42] },
    wind: { vane0: [0, -79], vane1: [0, -79] },
    roof: { lamp: [0, -28], mirror: [0, -63], crank: [0, -35] },
  };
  return SCENES[state.scene].objects.map(object => ({ ...object,
    visualX: object.x + (visualOffsets[state.scene]?.[object.id]?.[0] || 0),
    visualY: object.y + (visualOffsets[state.scene]?.[object.id]?.[1] || 0),
    enabled: !(state.scene === 'room' && object.id === 'letter' && state.letter !== 'desk') && !(state.scene === 'roof' && object.id === 'lamp' && state.roof.lamp !== 'stand'),
    label: labelFor(state, object),
  }));
}

export function nearestObject(state) {
  return objectsFor(state).filter(object => object.enabled && dist(state.player, object) <= object.radius)
    .sort((a, b) => dist(state.player, a) - dist(state.player, b))[0] || null;
}

function remember(state, id, line) {
  if (!state.memories.includes(id)) { state.memories.push(id); event(state, 'memory', { id }); }
  return result(state, true, line);
}

function enter(state, scene, from) {
  state.scene = scene;
  let spawn = SCENES[scene].spawn;
  // Returning appears beside the doorway used, never on the far side of town.
  if (from === 'wind' && scene === 'canal') spawn = { x: 1430, y: 700 };
  if (from === 'roof' && scene === 'wind') spawn = { x: 1410, y: 650 };
  if (from === 'canal' && scene === 'room') spawn = { x: 1310, y: 650 };
  state.player = { ...spawn, facing: from === 'room' || scene === 'wind' || scene === 'roof' ? 1 : -1, moving: false };
  state.path = []; state.target = null;
  if (!state.visited.includes(scene)) state.visited.push(scene);
  event(state, 'scene', { from, to: scene });
  tell(state, SCENES[scene].subtitle, 4);
}

function updateLight(state) {
  const lit = state.roof.lamp === 'socket' && state.roof.socket === 1 && state.roof.mirror === 2;
  if (lit && !state.roof.lit) { event(state, 'success', { id: 'light' }); tell(state, '海那边，17 号屋的窗灯亮了。'); }
  state.roof.lit = lit;
}

export function interact(state, id = null) {
  if (state.paused) return { ok: false, message: '' };
  const object = id === null ? nearestObject(state) : objectsFor(state).find(item => item.id === id && item.enabled);
  if (!object || dist(state.player, object) > object.radius) return result(state, false, '再走近一点，就能碰到它。', 2);
  state.started = true; state.path = []; state.target = null; state.player.moving = false;
  event(state, 'interact', { id: object.id, kind: object.kind });
  id = object.id;
  if (state.scene === 'room') {
    if (id === 'letter') { state.letter = 'held'; event(state, 'success', { id: 'letter' }); return result(state, true, '北汐，东岸路 17 号。林默收。'); }
    if (id === 'computer') return result(state, true, '03:17。屏幕上只留着一句：这次，亲手把信送到。');
    if (id === 'window') return remember(state, 'window', '风里有盐的味道。很远的地方，一扇窗还亮着。');
    if (id === 'door') {
      if (state.letter === 'desk') return result(state, false, '先拿上桌边那封信。');
      enter(state, 'canal', 'room'); return { ok: true };
    }
  }
  if (state.scene === 'canal') {
    if (id === 'boat') {
      if (!state.canal.loaded && state.letter === 'held') { state.canal.loaded = true; state.letter = 'boat'; return result(state, true, '信放稳了。看看水把它带向哪边。'); }
      return result(state, true, state.canal.done ? '空船停在水轮边。信已经去了风巷。' : '它不着急。水流转对了，它就会继续走。');
    }
    if (id === 'gate0' || id === 'gate1') {
      const index = id === 'gate0' ? 0 : 1;
      state.canal.gates[index] = (state.canal.gates[index] + 1) % 3;
      state.canal.stop = -1;
      if (state.canal.gates[0] === 0) state.canal.bloom = true;
      return result(state, true, index === 0 ? ['水拐进了花圃。石缝里，花慢慢开了。', '第一段水流，接向右边的石渠。', '水转向上方的浅滩。'][state.canal.gates[0]] : ['第二段水流，转进下方的沟里。', '第二段水流，停在上方的浅湾。', '水接上了通往水轮的最后一段。'][state.canal.gates[1]]);
    }
    if (id === 'flowers') return state.canal.bloom ? remember(state, 'flowers', '有一阵水，曾经为这些花绕过远路。') : result(state, true, '石缝里有几片小叶子，正等着一口水。');
    if (id === 'back') { enter(state, 'room', 'canal'); return { ok: true }; }
    if (id === 'exit') {
      if (!state.canal.done) return result(state, false, '把小船送到水轮边，邮局的门就会打开。');
      enter(state, 'wind', 'canal'); return { ok: true };
    }
  }
  if (state.scene === 'wind') {
    if (id === 'vane0' || id === 'vane1') {
      const index = id === 'vane0' ? 0 : 1;
      state.wind.vanes[index] = (state.wind.vanes[index] + 1) % 3;
      state.wind.stop = -1;
      return result(state, true, index === 0 ? ['风绕向低处，信被软网接住。', '帆布挡住了上升的风。', '第一阵风，把纸屑托向中间的网兜。'][state.wind.vanes[index]] : ['风从信篮旁边擦过去。', '风接上了高处的信篮。', '风转向屋檐下面。'][state.wind.vanes[index]]);
    }
    if (id === 'chime') return remember(state, 'chime', '一声很轻的铃响。像远处有人说：我在。');
    if (id === 'basket') return result(state, true, state.wind.done ? '信已经稳稳地落进篮里。梯子放下来了。' : '先让纸屑经过中间的网兜，再接上高处的信篮。');
    if (id === 'back') { enter(state, 'canal', 'wind'); return { ok: true }; }
    if (id === 'exit') {
      if (!state.wind.done) return result(state, false, '接信篮还空着，折叠梯没有落下。');
      enter(state, 'roof', 'wind'); return { ok: true };
    }
  }
  if (state.scene === 'roof') {
    if (id === 'lamp') { state.roof.lamp = 'held'; state.roof.socket = -1; updateLight(state); return result(state, true, '把灯拿稳。试着找一个不被墙挡住的位置。'); }
    if (id.startsWith('socket')) {
      const socket = Number(id.slice(-1));
      if (state.roof.lamp === 'socket' && state.roof.socket === socket) { state.roof.lamp = 'held'; state.roof.socket = -1; updateLight(state); return result(state, true, '灯重新回到你的手里。'); }
      if (state.roof.lamp !== 'held') return result(state, false, '先把灯拿到手里，再放上这个灯座。');
      state.roof.lamp = 'socket'; state.roof.socket = socket; updateLight(state);
      return state.roof.lit ? { ok: true, message: state.message } : result(state, true, socket === 1 ? '光走过了屋顶的缺口，还要借一次反光。' : '光碰到了墙。换一个灯座，看看它能走多远。');
    }
    if (id === 'mirror') { state.roof.mirror = (state.roof.mirror + 1) % 3; updateLight(state); return state.roof.lit ? { ok: true, message: state.message } : result(state, true, '反光转了一个方向。看看光落在哪里。'); }
    if (id === 'crank') {
      if (state.finished) return result(state, true, '白布还在窗边。她已经收到了。');
      if (state.roof.posting) { state.roof.turns = Math.min(4, state.roof.turns + 1); return result(state, true, '木索慢慢转。信正一点点越过海面。'); }
      if (!state.roof.lit) return result(state, false, '雾里看不清收信的屋子。先让一束光越过海。');
      state.roof.posting = true; state.roof.elapsed = 0; state.roof.turns = 0; state.letter = 'line';
      event(state, 'success', { id: 'posting' }); return result(state, true, '信夹好了。慢慢摇，让它走完最后一段。', 6);
    }
    if (id === 'back') {
      if (state.roof.posting && !state.finished) return result(state, false, '信正在过海。再陪它一小会儿。');
      enter(state, 'wind', 'roof'); return { ok: true };
    }
  }
  return result(state, false);
}

function progressToward(value, goal, amount) { return value < goal ? Math.min(goal, value + amount) : Math.max(goal, value - amount); }

function simulateWorld(state, dt) {
  if (state.visited.includes('canal') && state.canal.gates[0] === 0) state.canal.bloom = true;
  if (state.canal.loaded && !state.canal.done) {
    const target = state.canal.gates[0] !== 1 ? 0.22 : state.canal.gates[1] !== 2 ? 0.52 : 1;
    state.canal.progress = progressToward(state.canal.progress, target, dt / 6);
    if (state.canal.progress >= 1) {
      state.canal.done = true; state.letter = 'basket'; event(state, 'success', { id: 'canal' });
      tell(state, '水轮转起来了。邮局的门，慢慢升起。', 6);
    } else if (Math.abs(state.canal.progress - target) < 0.001 && state.canal.stop !== target) {
      state.canal.stop = target;
      if (state.scene === 'canal') tell(state, target === 0.22 ? '小船停在第一处分流。水还没有接向右边。' : '小船到了第二处岔口。最后一段水流还没接上。');
      event(state, 'success', { id: target === 0.52 ? 'canal-midway' : 'canal-shallows' });
    }
  }
  if (state.canal.done && state.visited.includes('wind') && !state.wind.done) {
    const target = state.wind.vanes[0] !== 2 ? 0.20 : state.wind.vanes[1] !== 1 ? 0.54 : 1;
    state.wind.progress = progressToward(state.wind.progress, target, dt / 6);
    state.letter = 'air';
    if (state.wind.progress >= 1) {
      state.wind.done = true; state.letter = 'roof'; event(state, 'success', { id: 'wind' });
      tell(state, '信落进高处的篮子。折叠梯放下来了。', 6);
    } else if (Math.abs(state.wind.progress - target) < 0.001 && state.wind.stop !== target) {
      state.wind.stop = target;
      if (state.scene === 'wind') tell(state, target === 0.20 ? '软网托住了信。先让第一阵风向上走。' : '信到了中间网兜。还差高处的那一阵风。');
      event(state, 'success', { id: target === 0.54 ? 'wind-midway' : 'wind-net' });
    }
  }
  if (state.roof.posting && !state.finished) {
    state.roof.elapsed += dt;
    state.roof.progress = Math.min(0.99, state.roof.elapsed / 10 + state.roof.turns * 0.05);
    if (state.roof.elapsed >= 8 && state.roof.elapsed / 10 + state.roof.turns * 0.05 >= 1) {
      state.roof.progress = 1; state.roof.done = true; state.finished = true; state.letter = 'sent';
      event(state, 'finish', { id: 'delivered' }); tell(state, '收到了。你也回家吧。', 12);
    }
  }
}

function move(state, dx, dy) {
  const before = { x: state.player.x, y: state.player.y };
  const x = before.x + dx, y = before.y + dy;
  if (isWalkable(state.scene, x, y)) { state.player.x = x; state.player.y = y; }
  else {
    if (isWalkable(state.scene, x, before.y)) state.player.x = x;
    if (isWalkable(state.scene, state.player.x, y)) state.player.y = y;
  }
  const moved = dist(before, state.player);
  if (Math.abs(state.player.x - before.x) > 0.1) state.player.facing = state.player.x > before.x ? 1 : -1;
  state.stepDistance += moved;
  if (state.stepDistance >= 58) { state.stepDistance %= 58; event(state, 'step'); }
  return moved;
}

export function step(state, dt, input = { x: 0, y: 0 }) {
  dt = clamp(finite(dt), 0, 0.05);
  state.player.moving = false;
  if (state.paused || dt === 0) return state;
  state.time += dt;
  let x = finite(input?.x), y = finite(input?.y);
  const magnitude = Math.hypot(x, y);
  if (magnitude > 0.001) {
    state.started = true; state.path = []; state.target = null;
    if (magnitude > 1) { x /= magnitude; y /= magnitude; }
    state.player.moving = move(state, x * SPEED * dt, y * SPEED * dt) > 0.1;
  } else if (state.path.length) {
    let budget = SPEED * dt;
    while (state.path.length && budget > 0) {
      const next = state.path[0], distance = dist(state.player, next);
      if (distance <= 1) { state.path.shift(); continue; }
      const amount = Math.min(distance, budget);
      const moved = move(state, (next.x - state.player.x) / distance * amount, (next.y - state.player.y) / distance * amount);
      state.player.moving ||= moved > 0.1;
      budget -= amount;
      if (moved < amount * 0.6) { state.path = []; state.target = null; break; }
      if (amount >= distance - 0.1) state.path.shift();
    }
  }
  if (!state.path.length && state.target) {
    const target = state.target; state.target = null;
    if (target.objectId) interact(state, target.objectId);
  }
  simulateWorld(state, dt);
  if (state.message && state.time > state.messageUntil) state.message = '';
  return state;
}

function point(index) { return { x: (index % COLS) * CELL + CELL / 2, y: Math.floor(index / COLS) * CELL + CELL / 2 }; }

function findPath(scene, origin, destination, radius = 8) {
  const valid = new Set();
  for (let index = 0; index < COLS * ROWS; index++) { const p = point(index); if (isWalkable(scene, p.x, p.y)) valid.add(index); }
  let start = -1, startDistance = Infinity;
  for (const index of valid) {
    const p = point(index), distance = dist(origin, p);
    if (distance < startDistance && segmentIsClear(scene, origin, p)) { start = index; startDistance = distance; }
  }
  if (start < 0) return null;
  const goals = new Set([...valid].filter(index => dist(point(index), destination) <= radius));
  if (!goals.size) {
    let nearest = -1, distance = Infinity;
    for (const index of valid) { const d = dist(point(index), destination); if (d < distance) { distance = d; nearest = index; } }
    if (nearest < 0 || distance > Math.max(42, radius)) return null;
    goals.add(nearest);
  }
  const heuristic = index => Math.max(0, dist(point(index), destination) - radius);
  const open = [start], queued = new Set(open), closed = new Set(), came = new Map(), costs = new Map([[start, 0]]);
  let end = -1;
  while (open.length) {
    let best = 0;
    for (let i = 1; i < open.length; i++) if (costs.get(open[i]) + heuristic(open[i]) < costs.get(open[best]) + heuristic(open[best])) best = i;
    const current = open.splice(best, 1)[0]; queued.delete(current);
    if (goals.has(current)) { end = current; break; }
    closed.add(current);
    const cx = current % COLS, cy = Math.floor(current / COLS);
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [-1, 1], [1, -1], [-1, -1]]) {
      const nx = cx + dx, ny = cy + dy;
      if (nx < 0 || nx >= COLS || ny < 0 || ny >= ROWS) continue;
      const neighbor = ny * COLS + nx;
      if (!valid.has(neighbor) || closed.has(neighbor)) continue;
      if (dx && dy && (!valid.has(cy * COLS + nx) || !valid.has(ny * COLS + cx))) continue;
      const candidate = costs.get(current) + (dx && dy ? CELL * Math.SQRT2 : CELL);
      if (candidate < (costs.get(neighbor) ?? Infinity)) { came.set(neighbor, current); costs.set(neighbor, candidate); if (!queued.has(neighbor)) { open.push(neighbor); queued.add(neighbor); } }
    }
  }
  if (end < 0) return null;
  const path = [point(end)];
  while (came.has(end)) { end = came.get(end); path.unshift(point(end)); }
  // Keep only waypoints needed to turn around a collision boundary.
  const smooth = [], remaining = [...path]; let anchor = origin;
  while (remaining.length) {
    let furthest = remaining.length - 1;
    while (furthest > 0 && !segmentIsClear(scene, anchor, remaining[furthest])) furthest--;
    anchor = remaining[furthest]; smooth.push(anchor); remaining.splice(0, furthest + 1);
  }
  return smooth;
}

export function walkTo(state, x, y) {
  if (state.paused || !Number.isFinite(x) || !Number.isFinite(y)) return { ok: false };
  const object = objectsFor(state).find(item => item.enabled && Math.hypot(item.x - x, item.y - y) < 3);
  if (object && dist(state.player, object) <= object.radius) return interact(state, object.id);
  const bounds = SCENES[state.scene].bounds;
  const destination = { x: clamp(x, bounds.x + 18, bounds.x + bounds.w - 18), y: clamp(y, bounds.y + 18, bounds.y + bounds.h - 18) };
  let path;
  if (object) {
    // A coarse navigation grid can miss a reachable strip at the edge of a desk.
    // Find a real approach point inside interaction range, then route to it.
    const approaches = [];
    for (const radius of [object.radius - 6, object.radius * 0.65, 0]) {
      for (let i = 0; i < 32; i++) {
        const angle = i / 32 * Math.PI * 2;
        const p = { x: object.x + Math.cos(angle) * radius, y: object.y + Math.sin(angle) * radius };
        if (isWalkable(state.scene, p.x, p.y)) approaches.push(p);
      }
    }
    approaches.sort((a, b) => dist(state.player, a) - dist(state.player, b));
    for (const approach of approaches) {
      const candidate = findPath(state.scene, state.player, approach, 20);
      if (candidate && segmentIsClear(state.scene, candidate.at(-1) || state.player, approach)) { path = [...candidate, approach]; break; }
    }
  } else path = findPath(state.scene, state.player, destination, 18);
  if (!path) { state.path = []; state.target = null; return result(state, false, '那边暂时过不去。沿着路，绕一下。'); }
  state.started = true; state.path = path;
  state.target = { x: destination.x, y: destination.y, objectId: object?.id || null };
  return { ok: true };
}

export function objective(state) {
  if (state.finished) return '信已经送到了。留下来走走，或者回家。';
  if (state.letter === 'desk') return '拿起桌边那封信。';
  if (state.scene === 'room') return '门缝里，有海的声音。';
  if (!state.canal.loaded) return '把信放上小邮船。';
  if (!state.canal.done) return state.canal.gates[0] !== 1 ? '看看第一处分流，水往哪里走。' : '让第二段水流接向水轮。';
  if (state.scene === 'canal') return '邮局的门开了。沿着邮路，去风巷。';
  if (!state.wind.done) return state.wind.vanes[0] !== 2 ? '让第一阵风，把信托到中间网兜。' : '再借一阵风，接上高处的信篮。';
  if (state.scene === 'wind') return '折叠梯已经落下。上屋顶看看。';
  if (state.roof.posting) return '信正在过海。慢慢摇，或者陪它等一会儿。';
  if (state.roof.lamp === 'stand') return '拿起屋顶那盏灯。';
  if (!state.roof.lit) return '让光穿过缺口，再借反光板越过海。';
  return '把信夹上横过海面的送信索。';
}

export function serialize(state) {
  return JSON.stringify({ ...state, player: { ...state.player, moving: false }, paused: false, path: [], target: null, events: [], message: '', messageUntil: 0, stepDistance: 0 });
}
