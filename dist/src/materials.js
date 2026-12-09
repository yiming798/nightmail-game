import * as THREE from '../vendor/three.module.js';

export const PALETTE = Object.freeze({
  ivory: '#eee7d1', plaster: '#e5dfc9', ochre: '#d4a25b', rose: '#c68c7d',
  teal: '#3d8385', sage: '#82946a', roof: '#a94e38', roofLight: '#c76c46',
  roofDark: '#714536', wood: '#8c6947', woodLight: '#b89360', woodDark: '#584b37',
  stone: '#aaa88f', stoneLight: '#c9c5a9', soil: '#7b6346', wetSoil: '#554c39',
  leaf: '#4f795a', leafLight: '#789658', leafDark: '#345a46', grass: '#78916b',
  sea: '#4b9d9f', waterDark: '#3c7478', metal: '#527b77', copper: '#ac7946',
  paper: '#f0e8d1', ink: '#274a50', glow: '#efcf7a', flower: '#c77e7a',
  flowerLight: '#e3ba9b', blue: '#3d6c88', skin: '#ce9d79', hair: '#534a38',
  postbag: '#bd573a', trousers: '#263e49',
});

function random(seed) {
  return () => { seed |= 0; seed = seed + 0x6d2b79f5 | 0; let t = Math.imul(seed ^ seed >>> 15, 1 | seed); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
}

/** Small, generated surface pigment only; no scene or object is painted onto it. */
function pigmentTexture(kind, seed) {
  const size = 96, bytes = new Uint8Array(size * size * 4), rng = random(seed);
  const bands = Array.from({ length: 24 }, () => 0.97 + rng() * 0.03);
  for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) {
    const direction = kind === 'wood' ? Math.sin(x * .22 + Math.sin(y * .035) * .9) * .018 : Math.sin(x * .09 + y * .055) * .006;
    const stroke = bands[Math.floor((kind === 'wood' ? x : y) / 4) % bands.length];
    const value = Math.max(.94, Math.min(1, stroke + direction + (rng() - .5) * .009));
    const offset = (y * size + x) * 4;
    bytes[offset] = Math.round(255 * value);
    bytes[offset + 1] = Math.round(255 * value);
    bytes[offset + 2] = Math.round(255 * value);
    bytes[offset + 3] = 255;
  }
  const texture = new THREE.DataTexture(bytes, size, size, THREE.RGBAFormat);
  texture.colorSpace = THREE.SRGBColorSpace;
  texture.wrapS = texture.wrapT = THREE.RepeatWrapping;
  texture.magFilter = THREE.LinearFilter;
  texture.minFilter = THREE.LinearMipmapLinearFilter;
  texture.generateMipmaps = true;
  texture.needsUpdate = true;
  return texture;
}

export function createMaterials() {
  const textures = {
    plaster: pigmentTexture('plaster', 204),
    wood: pigmentTexture('wood', 732),
    leaf: pigmentTexture('leaf', 919),
  };
  const rampData = new Uint8Array([119, 163, 204, 240]);
  const gradient = new THREE.DataTexture(rampData, 4, 1, THREE.RedFormat);
  gradient.minFilter = gradient.magFilter = THREE.NearestFilter;
  gradient.generateMipmaps = false;
  gradient.needsUpdate = true;
  const cache = new Map();

  function get(name = 'ivory', variant = 0, options = {}) {
    const key = `${name}|${variant}|${JSON.stringify(options)}`;
    if (cache.has(key)) return cache.get(key);
    const color = new THREE.Color(PALETTE[name] || name);
    if (variant) color.offsetHSL(variant * .006, variant * -.008, variant * .025);
    const textureKind = options.texture || (/wood|roof|copper/.test(name) ? 'wood' : /leaf|grass/.test(name) ? 'leaf' : 'plaster');
    const material = new THREE.MeshToonMaterial({
      color,
      gradientMap: gradient,
      map: options.plain ? null : textures[textureKind],
      side: options.doubleSide ? THREE.DoubleSide : THREE.FrontSide,
      transparent: Boolean(options.transparent),
      opacity: options.opacity ?? 1,
      ...(options.emissive ? { emissive: new THREE.Color(options.emissive), emissiveIntensity: options.emissiveIntensity ?? .25 } : {}),
    });
    material.name = `pigment:${name}:${variant}`;
    cache.set(key, material);
    return material;
  }

  return {
    colors: PALETTE, get,
    line(name = 'woodDark') {
      const key = `line:${name}`;
      if (!cache.has(key)) cache.set(key, new THREE.LineBasicMaterial({ color: PALETTE[name] || name }));
      return cache.get(key);
    },
    dispose() { cache.forEach(material => material.dispose()); Object.values(textures).forEach(texture => texture.dispose()); gradient.dispose(); cache.clear(); },
  };
}
