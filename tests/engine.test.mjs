import test from 'node:test';
import assert from 'node:assert/strict';
import { createGame, step, walkTo, interact, nearestObject, objectsFor, objective, serialize } from '../dist/src/engine.js';
import { SCENES, isWalkable } from '../dist/src/world.js';

function advance(state, seconds, input = { x: 0, y: 0 }) {
  for (let i = 0; i < Math.ceil(seconds / 0.05); i++) {
    step(state, 0.05, input);
    assert.ok(isWalkable(state.scene, state.player.x, state.player.y), `player entered an obstacle at ${state.scene} ${state.player.x},${state.player.y}`);
  }
}

function go(state, id) {
  const item = objectsFor(state).find(object => object.id === id && object.enabled);
  assert.ok(item, `${state.scene}/${id} must exist and be enabled`);
  const before = state.scene;
  state.events.length = 0;
  const response = walkTo(state, item.x, item.y);
  assert.equal(response.ok, true, `cannot find a route to ${before}/${id}`);
  for (let i = 0; i < 1200 && (state.path.length || state.target); i++) advance(state, 0.05);
  assert.equal(state.path.length, 0, `${before}/${id}: route did not finish`);
  assert.equal(state.target, null, `${before}/${id}: pending interaction was not consumed`);
  assert.ok(state.events.some(event => event.type === 'interact' && event.id === id), `${before}/${id}: no interaction at the destination`);
}

function reachCanal(state) {
  go(state, 'letter');
  assert.equal(state.letter, 'held');
  go(state, 'door');
  assert.equal(state.scene, 'canal');
  go(state, 'boat');
  assert.equal(state.canal.loaded, true);
}

function reachWind(state) {
  reachCanal(state);
  go(state, 'gate0');
  go(state, 'gate1');
  go(state, 'gate1');
  advance(state, 6.1);
  assert.equal(state.canal.done, true);
  go(state, 'exit');
  assert.equal(state.scene, 'wind');
}

function reachRoof(state) {
  reachWind(state);
  go(state, 'vane0');
  go(state, 'vane0');
  go(state, 'vane1');
  advance(state, 6.1);
  assert.equal(state.wind.done, true);
  go(state, 'exit');
  assert.equal(state.scene, 'roof');
}

function illuminate(state) {
  go(state, 'lamp');
  go(state, 'socket1');
  go(state, 'mirror');
  go(state, 'mirror');
  assert.equal(state.roof.lit, true);
}

test('the entire postal route is reachable using only click-to-walk and nearby interactions', () => {
  const state = createGame();
  reachRoof(state);
  illuminate(state);
  go(state, 'crank');
  assert.equal(state.roof.posting, true);
  assert.equal(state.finished, false);
  advance(state, 10.1);
  assert.equal(state.finished, true);
  assert.equal(state.letter, 'sent');
  assert.equal(state.roof.progress, 1);
  assert.equal(state.events.filter(event => event.type === 'finish').length, 1);
  assert.match(objective(state), /信已经送到了/);
});

test('wrong water routes make partial visible progress and can be recovered without resetting', () => {
  const state = createGame();
  reachCanal(state);
  advance(state, 2);
  assert.ok(Math.abs(state.canal.progress - 0.22) < 0.001);
  assert.equal(state.canal.done, false);
  assert.equal(state.canal.bloom, true);
  go(state, 'gate0');
  advance(state, 3);
  assert.ok(Math.abs(state.canal.progress - 0.52) < 0.001);
  assert.equal(state.canal.done, false);
  go(state, 'gate0');
  const before = state.canal.progress;
  step(state, 0.05);
  assert.ok(state.canal.progress > 0.22, 'changing a gate must not teleport the boat to its earlier stop');
  assert.ok(state.canal.progress < before);
  go(state, 'gate0');
  go(state, 'gate0');
  go(state, 'gate1');
  go(state, 'gate1');
  advance(state, 6.1);
  assert.equal(state.canal.done, true);
  assert.equal(state.letter, 'basket');
});

test('each wind vane controls a visible stage, and a wrong turn never loses the letter', () => {
  const state = createGame();
  reachWind(state);
  advance(state, 2);
  assert.ok(Math.abs(state.wind.progress - 0.20) < 0.001);
  go(state, 'vane0');
  go(state, 'vane0');
  advance(state, 3);
  assert.ok(Math.abs(state.wind.progress - 0.54) < 0.001);
  assert.equal(state.wind.done, false);
  go(state, 'vane1');
  go(state, 'vane1');
  advance(state, 2);
  assert.equal(state.wind.done, false);
  assert.notEqual(state.letter, 'desk');
  go(state, 'vane1');
  go(state, 'vane1');
  advance(state, 6.1);
  assert.equal(state.wind.done, true);
});

test('the lamp can be retrieved from a wrong socket and the light responds to both placement and mirror', () => {
  const state = createGame();
  reachRoof(state);
  go(state, 'lamp');
  go(state, 'socket0');
  assert.equal(state.roof.lit, false);
  go(state, 'mirror');
  go(state, 'mirror');
  assert.equal(state.roof.lit, false);
  go(state, 'socket0');
  assert.equal(state.roof.lamp, 'held');
  go(state, 'socket1');
  assert.equal(state.roof.lit, true);
  go(state, 'socket1');
  assert.equal(state.roof.lit, false);
  assert.equal(state.roof.lamp, 'held');
  go(state, 'socket1');
  assert.equal(state.roof.lit, true);
});

test('remote interaction and premature exits cannot skip walking or the environment puzzles', () => {
  const state = createGame();
  assert.equal(interact(state, 'door').ok, false);
  assert.equal(state.scene, 'room');
  go(state, 'door');
  assert.equal(state.scene, 'room', 'door stays closed until the letter is held');
  reachCanal(state);
  assert.equal(interact(state, 'gate1').ok, false);
  go(state, 'exit');
  assert.equal(state.scene, 'canal');
  assert.equal(state.canal.done, false);
  assert.equal(interact(state, '__proto__').ok, false);
});

test('keyboard motion respects the desk, water channel, and scene bounds', () => {
  const state = createGame();
  advance(state, 5, { x: 0, y: -1 });
  assert.ok(state.player.y >= 546, 'the character must remain below the desk');
  advance(state, 20, { x: 1, y: 0 });
  assert.ok(state.player.x <= SCENES.room.bounds.x + SCENES.room.bounds.w - 16);
  reachCanal(state);
  // Follow a safe path to the lower channel bank, then try to walk through water.
  walkTo(state, 460, 660);
  advance(state, 4);
  advance(state, 3, { x: 0, y: -1 });
  assert.ok(state.player.y >= 621, 'the character must stop at the deep channel');
});

test('click navigation can route around the desk and cross the canal using its bridge', () => {
  const state = createGame();
  go(state, 'computer');
  assert.match(state.message, /03:17/);
  go(state, 'window');
  assert.ok(state.memories.includes('window'));
  reachCanal(state);
  walkTo(state, 780, 460);
  for (let i = 0; i < 500 && state.path.length; i++) advance(state, 0.05);
  assert.ok(state.player.y < 515, 'the path should cross the actual opening in the channel');
  walkTo(state, 780, 820);
  for (let i = 0; i < 500 && state.path.length; i++) advance(state, 0.05);
  assert.ok(state.player.y > 605);
});

test('manual movement cancels a pending click interaction and paused time changes nothing', () => {
  const state = createGame();
  walkTo(state, 850, 450);
  assert.equal(state.target.objectId, 'letter');
  step(state, 0.05, { x: -1, y: 0 });
  assert.equal(state.target, null);
  assert.equal(state.path.length, 0);
  advance(state, 2);
  assert.equal(state.letter, 'desk');
  state.paused = true;
  const before = JSON.stringify({ time: state.time, player: state.player, letter: state.letter });
  step(state, 5, { x: 1, y: 1 });
  interact(state, 'letter');
  walkTo(state, 850, 450);
  assert.equal(JSON.stringify({ time: state.time, player: state.player, letter: state.letter }), before);
});

test('saving during a puzzle resumes its state but never restores stale paths, queued input, or pause', () => {
  const state = createGame();
  reachWind(state);
  go(state, 'vane0');
  go(state, 'vane0');
  advance(state, 2);
  walkTo(state, 980, 660);
  state.paused = true;
  const loaded = createGame(serialize(state));
  assert.equal(loaded.scene, 'wind');
  assert.equal(loaded.canal.done, true);
  assert.equal(loaded.wind.progress, state.wind.progress);
  assert.deepEqual(loaded.wind.vanes, [2, 0]);
  assert.equal(loaded.paused, false);
  assert.deepEqual(loaded.path, []);
  assert.equal(loaded.target, null);
  assert.deepEqual(loaded.events, []);
  go(loaded, 'vane1');
  advance(loaded, 6.1);
  assert.equal(loaded.wind.done, true);
});

test('broken saves recover to a walkable state without accepting inconsistent future progress', () => {
  for (const raw of ['{', 'null', '[]', { version: 99 }, { version: 1, scene: 'roof', finished: true, roof: { done: true }, player: { x: Infinity, y: -100 } }]) {
    const state = createGame(raw);
    assert.equal(state.finished, false);
    assert.equal(state.scene, 'room');
    assert.ok(isWalkable(state.scene, state.player.x, state.player.y));
    assert.doesNotThrow(() => serialize(state));
  }
  const state = createGame({ version: 1, scene: 'room', player: { x: 800, y: 500 }, canal: { gates: [12, null], loaded: false, progress: 1 }, wind: { done: true }, memories: ['window', 'fake', 'window'] });
  assert.deepEqual(state.player, { ...SCENES.room.spawn, facing: 1, moving: false });
  assert.deepEqual(state.canal.gates, [0, 0]);
  assert.equal(state.wind.done, false);
  assert.deepEqual(state.memories, ['window']);
});

test('cranking cannot skip the crossing animation and the delivered world remains walkable on revisit', () => {
  const state = createGame();
  reachRoof(state);
  illuminate(state);
  go(state, 'crank');
  for (let i = 0; i < 30; i++) interact(state, 'crank');
  advance(state, 7.9);
  assert.equal(state.finished, false, 'letter must spend at least eight seconds crossing the sea');
  advance(state, 0.3);
  assert.equal(state.finished, true);
  go(state, 'back');
  assert.equal(state.scene, 'wind');
  go(state, 'back');
  assert.equal(state.scene, 'canal');
  go(state, 'flowers');
  go(state, 'back');
  assert.equal(state.scene, 'room');
  assert.equal(state.finished, true);
  assert.equal(state.letter, 'sent');
  const loaded = createGame(serialize(state));
  assert.equal(loaded.finished, true);
  assert.equal(loaded.scene, 'room');
  assert.ok(nearestObject(loaded) === null || typeof nearestObject(loaded).label === 'string');
});

test('step caps large frames and rejects non-finite click destinations', () => {
  const state = createGame();
  const start = { ...state.player };
  step(state, 100, { x: 1, y: 0 });
  assert.ok(Math.abs(state.player.x - start.x) <= 10.251);
  assert.equal(state.time, 0.05);
  assert.equal(walkTo(state, NaN, 700).ok, false);
  assert.equal(walkTo(state, 500, Infinity).ok, false);
  assert.doesNotThrow(() => step(state, NaN, { x: Infinity, y: NaN }));
});

test('analog input preserves gentle movement while diagonal keyboard input has no speed boost', () => {
  const full = createGame(), gentle = createGame(), diagonal = createGame();
  const origin = { ...full.player };
  step(full, 0.05, { x: 1, y: 0 });
  step(gentle, 0.05, { x: 0.25, y: 0 });
  step(diagonal, 0.05, { x: 1, y: 1 });
  const length = state => Math.hypot(state.player.x - origin.x, state.player.y - origin.y);
  assert.ok(Math.abs(length(gentle) / length(full) - 0.25) < 0.001);
  assert.ok(Math.abs(length(diagonal) - length(full)) < 0.001);
});

test('all optional memories are reachable physical objects and never act as a main-route lock', () => {
  const state = createGame();
  go(state, 'window');
  reachCanal(state);
  go(state, 'flowers');
  assert.equal(state.canal.done, false);
  go(state, 'flowers');
  assert.equal(state.memories.filter(id => id === 'flowers').length, 1);
  go(state, 'gate0'); go(state, 'gate1'); go(state, 'gate1'); advance(state, 6.1);
  go(state, 'exit');
  go(state, 'chime');
  go(state, 'basket');
  assert.equal(state.wind.done, false, 'observing the high basket must not move the letter there');
  assert.deepEqual([...state.memories].sort(), ['chime', 'flowers', 'window']);
  const loaded = createGame(serialize(state));
  assert.deepEqual(loaded.memories, state.memories);
  go(loaded, 'vane0'); go(loaded, 'vane0'); go(loaded, 'vane1'); advance(loaded, 6.1);
  go(loaded, 'exit'); illuminate(loaded); go(loaded, 'crank'); advance(loaded, 10.1);
  assert.equal(loaded.finished, true);
});

test('saving during the sea crossing preserves elapsed delivery time and does not replay the finished event', () => {
  const state = createGame();
  reachRoof(state); illuminate(state); go(state, 'crank');
  advance(state, 4);
  const loaded = createGame(serialize(state));
  assert.equal(loaded.roof.posting, true);
  assert.ok(Math.abs(loaded.roof.elapsed - state.roof.elapsed) < 0.001);
  assert.equal(loaded.letter, 'line');
  advance(loaded, 3);
  assert.equal(loaded.finished, false);
  advance(loaded, 3.2);
  assert.equal(loaded.finished, true);
  const finished = createGame(serialize(loaded));
  advance(finished, 10);
  assert.equal(finished.letter, 'sent');
  assert.equal(finished.events.some(event => event.type === 'finish'), false);
});
