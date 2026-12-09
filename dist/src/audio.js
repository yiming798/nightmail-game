/** Original procedural soundscape. No files, network, microphones or autoplay. */
const SCENE_SOUND = Object.freeze({
  room: { wind: 0.025, water: 0, cutoff: 640, bird: 0.016, notes: [261.63, 329.63, 392, 293.66] },
  canal: { wind: 0.04, water: 0.105, cutoff: 1200, bird: 0.026, notes: [293.66, 392, 440, 329.63] },
  wind: { wind: 0.105, water: 0.012, cutoff: 1750, bird: 0.028, notes: [329.63, 440, 523.25, 392] },
  roof: { wind: 0.075, water: 0.04, cutoff: 1450, bird: 0.035, notes: [392, 523.25, 587.33, 440] },
});

/**
 * start() is the only operation that constructs AudioContext, and belongs in
 * the start button's gesture. setEnabled(true) is still required for sound.
 */
export function createAudio() {
  let context = null;
  let master = null;
  let started = false;
  let enabled = false;
  let destroyed = false;
  let generation = 0;
  let scene = 'room';
  let ambient = null;
  let scheduler = null;
  let nextBird = 0;
  let nextMusic = 0;
  let phrase = 0;
  let lastStep = -Infinity;
  let lastInteract = -Infinity;
  const voices = new Set();
  const buffers = new Map();

  function stop(group) {
    if (!group) return;
    for (const source of group.sources) {
      try { source.stop(); } catch { /* Already ended or stopped. */ }
    }
    for (const node of group.nodes) {
      try { node.disconnect(); } catch { /* Already disconnected. */ }
    }
  }

  function silence() {
    if (scheduler !== null) clearInterval(scheduler);
    scheduler = null;
    if (context && master) {
      master.gain.cancelScheduledValues(context.currentTime);
      master.gain.setValueAtTime(0, context.currentTime);
    }
    stop(ambient);
    ambient = null;
    voices.forEach(stop);
    voices.clear();
  }

  function noiseBuffer(kind) {
    if (buffers.has(kind)) return buffers.get(kind);
    const duration = kind === 'wind' ? 6.3 : 4.7;
    const buffer = context.createBuffer(2, Math.ceil(context.sampleRate * duration), context.sampleRate);
    for (let channel = 0; channel < 2; channel += 1) {
      const data = buffer.getChannelData(channel);
      let low = 0;
      for (let i = 0; i < data.length; i += 1) {
        const white = Math.random() * 2 - 1;
        low = (low + 0.026 * white) / 1.026;
        data[i] = kind === 'wind' ? low * 3.6 : white * 0.65 + low * 0.35;
      }
      // Both endpoints reach zero, preventing a click at the loop seam.
      const fade = Math.min(512, Math.floor(data.length / 10));
      for (let i = 0; i < fade; i += 1) {
        data[i] *= i / fade;
        data[data.length - 1 - i] *= i / fade;
      }
    }
    buffers.set(kind, buffer);
    return buffer;
  }

  function ramp(parameter, target, duration = 1.8) {
    const now = context.currentTime;
    const current = parameter.value;
    parameter.cancelScheduledValues(now);
    parameter.setValueAtTime(current, now);
    parameter.linearRampToValueAtTime(target, now + duration);
  }

  function noiseLayer(kind) {
    const source = context.createBufferSource();
    source.buffer = noiseBuffer(kind);
    source.loop = true;
    const filter = context.createBiquadFilter();
    filter.type = kind === 'wind' ? 'lowpass' : 'bandpass';
    filter.frequency.value = kind === 'wind' ? 1000 : 1500;
    filter.Q.value = kind === 'wind' ? 0.5 : 0.45;
    const gain = context.createGain();
    gain.gain.value = 0;
    source.connect(filter).connect(gain).connect(master);
    source.start();
    return { sources: [source], nodes: [source, filter, gain], filter, gain };
  }

  function applyScene() {
    if (!ambient) return;
    const settings = SCENE_SOUND[scene];
    ramp(ambient.wind.gain.gain, settings.wind);
    ramp(ambient.water.gain.gain, settings.water);
    ramp(ambient.wind.filter.frequency, settings.cutoff);
  }

  function activate() {
    if (!context || !enabled || destroyed || ambient) return;
    const wind = noiseLayer('wind');
    const water = noiseLayer('water');
    // A very slow, quiet gust changes the filter, not the master volume.
    const breeze = context.createOscillator();
    const breezeDepth = context.createGain();
    breeze.frequency.value = 0.08;
    breezeDepth.gain.value = 110;
    breeze.connect(breezeDepth).connect(wind.filter.frequency);
    breeze.start();
    ambient = {
      wind, water,
      sources: [...wind.sources, ...water.sources, breeze],
      nodes: [...wind.nodes, ...water.nodes, breeze, breezeDepth],
    };
    applyScene();
    master.gain.cancelScheduledValues(context.currentTime);
    master.gain.setValueAtTime(0, context.currentTime);
    master.gain.linearRampToValueAtTime(0.3, context.currentTime + 0.7);
    nextBird = context.currentTime + 3 + Math.random() * 5;
    nextMusic = context.currentTime + 7;
    scheduler = setInterval(schedule, 500);
  }

  function note(frequency, delay, duration, volume, { type = 'sine', pan = 0, endFrequency } = {}) {
    if (!enabled || !ambient || !context || destroyed || voices.size >= 48) return;
    const now = context.currentTime + delay;
    const source = context.createOscillator();
    const envelope = context.createGain();
    const panner = typeof context.createStereoPanner === 'function' ? context.createStereoPanner() : context.createGain();
    source.type = type;
    source.frequency.setValueAtTime(frequency, now);
    if (endFrequency) source.frequency.exponentialRampToValueAtTime(endFrequency, now + duration * 0.75);
    envelope.gain.setValueAtTime(0, now);
    envelope.gain.linearRampToValueAtTime(volume, now + Math.min(0.035, duration * 0.25));
    envelope.gain.exponentialRampToValueAtTime(0.0001, now + duration);
    if (panner.pan) panner.pan.value = pan;
    source.connect(envelope).connect(panner).connect(master);
    const voice = { sources: [source], nodes: [source, envelope, panner] };
    voices.add(voice);
    source.onended = () => {
      voices.delete(voice);
      voice.nodes.forEach(node => node.disconnect());
    };
    source.start(now);
    source.stop(now + duration + 0.03);
  }

  function bird() {
    const volume = SCENE_SOUND[scene].bird;
    const pan = Math.random() * 1.6 - 0.8;
    const base = 1550 + Math.random() * 450;
    note(base, 0, 0.15, volume, { pan, endFrequency: base * 1.5 });
    note(base * 1.2, 0.2, 0.11, volume * 0.75, { pan, endFrequency: base * 0.85 });
    if (scene !== 'room') note(base, 0.37, 0.13, volume * 0.6, { pan, endFrequency: base * 1.3 });
  }

  function music() {
    const notes = SCENE_SOUND[scene].notes;
    const offset = phrase++ % notes.length;
    // An original sparse pentatonic figure, with plenty of room for the sea.
    note(notes[offset], 0, 2.8, 0.065, { pan: -0.18 });
    note(notes[(offset + 1) % notes.length], 0.85, 2.5, 0.047, { pan: 0.18 });
    note(notes[(offset + 2) % notes.length] / 2, 1.8, 3.4, 0.045);
  }

  function schedule() {
    if (!enabled || !ambient || !context || destroyed || context.state !== 'running') return;
    const now = context.currentTime;
    if (now >= nextBird) { bird(); nextBird = now + 13 + Math.random() * 14; }
    if (now >= nextMusic) { music(); nextMusic = now + 17 + Math.random() * 11; }
  }

  async function start() {
    if (destroyed) return false;
    if (!context) {
      const Context = globalThis.AudioContext || globalThis.webkitAudioContext;
      if (!Context) return false;
      try {
        context = new Context();
        master = context.createGain();
        master.gain.value = 0;
        master.connect(context.destination);
      } catch { context = null; return false; }
    }
    started = true;
    try {
      await context.resume();
      if (destroyed) return false;
      if (enabled) activate();
      return true;
    } catch { return false; }
  }

  async function setEnabled(value) {
    if (destroyed) return false;
    enabled = Boolean(value);
    const request = ++generation;
    if (!enabled) {
      silence();
      if (context) { try { await context.suspend(); } catch { /* Master remains zero. */ } }
      return false;
    }
    if (!started || !context) return false;
    try {
      await context.resume();
      if (destroyed || request !== generation || !enabled) return false;
      activate();
      return true;
    } catch {
      if (request === generation && !destroyed) { enabled = false; silence(); }
      return false;
    }
  }

  function setScene(id) {
    if (!Object.hasOwn(SCENE_SOUND, id) || destroyed) return false;
    if (scene === id) return true;
    scene = id;
    if (context) { nextMusic = Math.max(nextMusic, context.currentTime + 5); applyScene(); }
    return true;
  }

  function event(type, details = {}) {
    if (type && typeof type === 'object') { details = type; type = details.type; }
    if (!enabled || !ambient || !context || destroyed) return false;
    const now = context.currentTime;
    if (type === 'step') {
      if (now - lastStep < 0.13) return false;
      lastStep = now;
      note(scene === 'room' ? 115 : 180, 0, 0.055, 0.047, { type: 'triangle', endFrequency: 75 });
    } else if (type === 'interact') {
      if (now - lastInteract < 0.09) return false;
      lastInteract = now;
      note(310, 0, 0.08, 0.065, { type: 'triangle', endFrequency: 220 });
    } else if (type === 'success') {
      [329.63, 440, 587.33].forEach((frequency, i) => note(frequency, i * 0.16, 0.9, 0.075 - i * 0.013));
    } else if (type === 'collect') {
      note(260, 0, 0.07, 0.045, { type: 'triangle', endFrequency: 175 });
      note(523.25, 0.07, 0.32, 0.037);
    } else if (type === 'build') {
      // Two soft wooden knocks followed by the small resonance of a new plank.
      note(110, 0, 0.085, 0.11, { type: 'triangle', endFrequency: 62 });
      note(135, 0.15, 0.075, 0.085, { type: 'triangle', endFrequency: 76 });
      note(329.63, 0.2, 0.5, 0.035);
    } else if (type === 'fish') {
      if (details.result === 'bite') {
        note(660, 0, 0.15, 0.052);
        note(660, 0.22, 0.19, 0.044);
      } else if (details.result === 'caught') {
        note(330, 0, 0.12, 0.045, { endFrequency: 155 });
        note(440, 0.12, 0.55, 0.048);
        note(659.25, 0.28, 0.7, 0.036);
      } else if (details.result === 'early' || details.result === 'missed') {
        note(294, 0, 0.25, 0.03, { endFrequency: 261.63 });
      } else {
        note(220, 0, 0.14, 0.035, { endFrequency: 140 });
      }
    } else if (type === 'memory') {
      [783.99, 659.25, 523.25, 392].forEach((frequency, i) => note(frequency, i * 0.25, 1.7, 0.06 - i * 0.008, { pan: i % 2 ? 0.22 : -0.22 }));
    } else if (type === 'finish') {
      [261.63, 329.63, 392, 523.25, 659.25, 523.25].forEach((frequency, i) => note(frequency, i * 0.52, 2.7, 0.085 - i * 0.008));
      nextMusic = now + 28;
      nextBird = now + 12;
    } else if (type === 'scene') {
      // setScene owns the audible transition; avoid a second sound over its fade.
    } else return false;
    return true;
  }

  function destroy() {
    if (destroyed) return;
    destroyed = true;
    enabled = false;
    started = false;
    generation += 1;
    silence();
    buffers.clear();
    if (context) context.close().catch(() => {});
  }

  return { start, setScene, setEnabled, event, destroy };
}
