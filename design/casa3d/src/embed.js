// Casa 3D for the designs of the "Casa" app: the model of "Casa su tre piani", mounted on any <canvas data-casa3d>.
// The canvas is driven by its attributes, so a design binds them to its own state:
//   data-view    out | all | floor | room          data-floor  0 | 1 | 2          data-room  room id (camera goes there)
//   data-select  room id outlined (default: data-room; empty: none)
//   data-lit     rooms with the light on and how much: "soggiorno:1,camera-retro:0.6"
//   data-dark    true for the evening look          data-bg / data-ground / data-accent  CSS colours
//   data-labels  false hides the room names         data-controls false: no orbit
//   data-zoom    false: no zoom; pinch: zoom only with two fingers on touch screens (the wheel keeps scrolling the page)
//   data-rooms   rooms that may light up, prepared at once: "soggiorno,cucina". The Christmas tree is one of them,
//                "albero": it stands in the living room while it is listed, and data-view="room" data-room="albero" goes there
//   data-fit     camera distance factor (1 = as on the model page, below 1 = closer)
//   data-inset   CSS pixels at the bottom of the canvas that the page covers with its own content: the house is framed
//                in the part above, and the picture ends there with the faded edge. A change moves with the camera,
//                on the same clock, and the canvas keeps its size (a canvas that changes size is emptied)
// A tap on a room (from outside: on a lit window) puts its id in event.casaRoom of the click and in canvas.dataset.pick,
// and fires a bubbling "casa3d:pick" event with detail.room.
// View changes start from what is drawn at that moment (also in the middle of another move) and move everything
// together to the new view: camera, the floors cut away or rebuilt one after the other (each floor has its own cut,
// shadows included), see-through walls, lamps, names, outline and the faded bottom edge.
// Speed: a canvas found on the page is built right after the page's next paint (the app shows its cards first) and fades
// in with its first frame; on touch screens no MSAA on sharp screens, at most 2x pixels and a 1024 shadow map.
import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js';
import { LEVELS, WALLS, EXT, SLABS, CORNER, STAIRS, OUT_STAIR, PARETE, ROOMS, FURNITURE, KITCHEN, TREE, LED } from './data.js';
import { christmasTree, TREE_LAMP } from './tree.js';
import PARETE_DATA from './parete.json';

const CX = 251.5, CY = 491;
const M = (v) => v / 100, X = (x) => (x - CX) / 100, Z = (y) => (y - CY) / 100;
const COL = {
  wall: 0xf3f0ea, cut: 0x6b655d, slab: 0xe6e0d6, roof: 0xb9b3a9, frame: 0x5b3b28, sill: 0xd8d3ca, glass: 0x9cc6da,
  garage: 0xa4acb3, groove: 0x8c949b, door: 0xc8b496, tread: 0xcfa977, stairSide: 0xe8e2d8, out: 0xd6ab8c,
};
// floor finishes: colour under the texture, texture, its size in metres, roughness
const FLOOR = {
  wood: [0xffffff, 'oak', 1.6, 0.62], tile: [0xdce4e6, 'tiles', 0.8, 0.35], kitchen: [0xece5d9, 'tiles', 1.2, 0.4],
  out: [0xd9a487, 'tiles', 1.6, 0.85], raw: [0xc9c5bd, 'plaster', 2, 0.95],
  // living room: polished red and black granite, the stone of its stair too; kitchen: dark wood-effect planks (photos of
  // 17 and 26/12/2026)
  granite: [0xffffff, 'granite', 0.6, 0.22], planks: [0x63544b, 'oak', 1.6, 0.5],
};
const LEDCOLD = new THREE.Color(0xdfe9ff); // cool white, under the kitchen wall cabinets
const LAMPC = new THREE.Color(0xffb35c);
const LEDC = new THREE.Color(0xffd29a); // warm white LED strips
const GLOWC = new THREE.Color(0xf6c56c);
const STONEC = new THREE.Color(0xffeede); // on the granite: a whiter light, that keeps the colour of the stone
const GLASSC = new THREE.Color(COL.glass);
const THEMES = {
  light: { bg: '#f6f4f0', sky: 0xdfe8f2, earth: 0xb8aa92, hemi: 0.3, sunCol: 0xfff1dc, sun: 3.2, shadow: 0.22, ink: '#1b1d20', lamp: 2.6, emis: 0.1, stone: 0.12, glow: 0.9, env: 0.3, exp: 1, led: 1.6, wash: 0.75 },
  dark: { bg: '#131517', sky: 0x8ea2c2, earth: 0x24252b, hemi: 0.18, sunCol: 0xb9c8ff, sun: 0.28, shadow: 0.3, ink: '#ecebe7', lamp: 4.6, emis: 0.3, stone: 0.44, glow: 1.6, env: 0.05, exp: 1, led: 2.2, wash: 1 },
};

// ---------------------------------------------------------------- surfaces, drawn once per page and tiled in metres
const PAT = {};
function rng(seed) { let s = seed >>> 0; return () => ((s = (Math.imul(s, 1664525) + 1013904223) >>> 0) / 4294967296); }
function pattern(name, size, draw) {
  if (!PAT[name]) {
    const c = document.createElement('canvas');
    c.width = c.height = size;
    draw(c.getContext('2d'), size, rng(size * 31 + name.length));
    PAT[name] = c;
  }
  return PAT[name];
}
function grain(g, S, rand, n, lo, hi, max) {
  for (let i = 0; i < n; i++) {
    const v = Math.round(lo + (hi - lo) * rand()), s = 1 + rand() * max;
    g.fillStyle = `rgba(${v},${v},${v},${(0.15 + rand() * 0.35).toFixed(2)})`;
    g.fillRect(rand() * S, rand() * S, s, s);
  }
}
const PATS = {
  // plaster, concrete, gravel: a light speckle that shades the colour under it
  plaster: () => pattern('plaster', 256, (g, S, rand) => { g.fillStyle = '#f4f4f4'; g.fillRect(0, 0, S, S); grain(g, S, rand, 2400, 196, 255, 2.5); }),
  // oak boards 20 cm wide, two joints each, grain along the board
  oak: () => pattern('oak', 1024, (g, S, rand) => {
    const n = 8, w = S / n;
    for (let i = 0; i < n; i++) {
      const x = i * w, j0 = rand() * S, j1 = (j0 + S * (0.4 + rand() * 0.2)) % S;
      // boards of one batch: close in tone, so the floor reads as one wood and not as a patchwork
      const tone = () => { const k = 0.94 + rand() * 0.09; return `rgb(${Math.round(204 * k)},${Math.round(168 * k)},${Math.round(122 * k)})`; };
      const seg = (a, b, col) => { g.fillStyle = col; if (b >= a) g.fillRect(x, a, w, b - a); else { g.fillRect(x, a, w, S - a); g.fillRect(x, 0, w, b); } };
      seg(j0, j1, tone()); seg(j1, j0, tone());
      g.lineWidth = 1;
      for (let k = 0; k < 16; k++) {
        const gx = x + 3 + rand() * (w - 6), amp = 1 + rand() * 2.5, per = S / (1 + Math.floor(rand() * 3)), ph = rand() * 6.283;
        g.strokeStyle = `rgba(90,58,30,${(0.05 + rand() * 0.1).toFixed(2)})`;
        g.beginPath();
        for (let y = 0; y <= S; y += 16) { const xx = gx + amp * Math.sin((y / per) * 6.283 + ph); if (y) g.lineTo(xx, y); else g.moveTo(xx, y); }
        g.stroke();
      }
      g.fillStyle = 'rgba(80,52,28,0.4)';
      g.fillRect(x, 0, 2.5, S);
      g.fillRect(x, j0 - 1.25, w, 2.5);
      g.fillRect(x, j1 - 1.25, w, 2.5);
    }
  }),
  // square tiles with their joints, four by four
  tiles: () => pattern('tiles', 512, (g, S, rand) => {
    const n = 4, t = S / n;
    g.fillStyle = '#b9b6b0';
    g.fillRect(0, 0, S, S);
    for (let i = 0; i < n; i++) for (let j = 0; j < n; j++) {
      const v = 238 + Math.round(rand() * 14);
      g.fillStyle = `rgb(${v},${v},${v - 3})`;
      g.fillRect(i * t + 2, j * t + 2, t - 4, t - 4);
    }
    grain(g, S, rand, 900, 200, 255, 2);
  }),
  // terrazzo (graniglia): stone chips from dark red to almost white on a red-brown ground
  // the granite of the living room: floor and first-floor stair are the same stone (photo of 26/12/2026), salmon and
  // black grains about a centimetre wide
  granite: () => pattern('granite', 256, (g, S, rand) => {
    // written pixel by pixel (0xAABBGGRR): thousands of small shapes take ten times as long to draw. The & makes the
    // grains go on from one edge to the other, so the tiles meet
    const im = g.createImageData(S, S), px = new Uint32Array(im.data.buffer), m = S - 1;
    const grains = [0xff5b70b0, 0xff4e62a4, 0xff7085bd, 0xff1e1b24, 0xff24222e, 0xff19171e, 0xff292a3b, 0xff3c4a7d];
    px.fill(0xff3f5086);
    for (let i = 0; i < 3000; i++) {
      const x = Math.floor(rand() * S), y = Math.floor(rand() * S), r = 1.7 + rand() * 2.8, flat = 0.45 + rand() * 0.45, a = rand() * Math.PI;
      const cos = Math.cos(a), sin = Math.sin(a), col = grains[Math.floor(rand() * grains.length)], R = Math.ceil(r);
      for (let v = -R; v <= R; v++) for (let u = -R; u <= R; u++) {
        const p = u * cos + v * sin, q = (v * cos - u * sin) / flat;
        if (p * p + q * q <= r * r) px[((y + v) & m) * S + ((x + u) & m)] = col;
      }
    }
    g.putImageData(im, 0, 0);
  }),
  grass: () => pattern('grass', 512, (g, S, rand) => {
    g.fillStyle = '#5f7a45';
    g.fillRect(0, 0, S, S);
    g.lineWidth = 1.2;
    for (let i = 0; i < 7000; i++) {
      const x = rand() * S, y = rand() * S, len = 3 + rand() * 8;
      g.strokeStyle = `hsla(${80 + rand() * 30},${24 + rand() * 20}%,${24 + rand() * 22}%,${(0.35 + rand() * 0.45).toFixed(2)})`;
      g.beginPath(); g.moveTo(x, y); g.lineTo(x + (rand() - 0.5) * 4, y - len); g.stroke();
    }
  }),
  // the lawn fades into the page
  fade: () => pattern('fade', 256, (g, S) => {
    const r = g.createRadialGradient(S / 2, S / 2, S * 0.2, S / 2, S / 2, S / 2);
    r.addColorStop(0, '#fff');
    r.addColorStop(1, '#000');
    g.fillStyle = r;
    g.fillRect(0, 0, S, S);
  }),
};
// the smaller copies of a grainy pattern (mipmaps), each a little closer to its mean colour: from near one sees the grains,
// from afar they melt together instead of flickering while the house moves
const MIPS = {};
function softMips(name, c) {
  if (MIPS[name]) return MIPS[name];
  const lin = Float32Array.from({ length: 256 }, (_, v) => (v <= 10 ? v / 3294.6 : ((v / 255 + 0.055) / 1.055) ** 2.4)), srgb = (v) => 255 * (v <= 0.0031308 ? v * 12.92 : 1.055 * v ** (1 / 2.4) - 0.055);
  let s = c.width;
  const first = c.getContext('2d').getImageData(0, 0, s, s), out = [first], mean = [0, 0, 0];
  let now = new Float32Array(s * s * 3);
  for (let i = 0; i < s * s; i++) for (let k = 0; k < 3; k++) mean[k] += (now[i * 3 + k] = lin[first.data[i * 4 + k]]) / (s * s);
  while (s > 1) {
    const h = s / 2, next = new Float32Array(h * h * 3), im = new ImageData(h, h);
    for (let y = 0; y < h; y++) for (let x = 0; x < h; x++) for (let k = 0; k < 3; k++) {
      const a = (y * 2 * s + x * 2) * 3 + k, i = y * h + x;
      const v = (now[a] + now[a + 3] + now[a + s * 3] + now[a + s * 3 + 3]) / 4;
      next[i * 3 + k] = v + (mean[k] - v) * 0.34;
      im.data[i * 4 + k] = srgb(next[i * 3 + k]);
      im.data[i * 4 + 3] = 255;
    }
    out.push(im);
    now = next;
    s = h;
  }
  return (MIPS[name] = out);
}
// a room's floor darkens towards its walls, as daylight does in a real room (ambient occlusion, drawn once)
function floorShade(r) {
  return pattern('shade-' + r.id, 128, (g, S) => {
    const bb = BB[r.id], w = bb.x1 - bb.x0, h = bb.y1 - bb.y0, k = (S - 8) / Math.max(w, h);
    g.fillStyle = '#fff';
    g.fillRect(0, 0, S, S);
    g.save();
    g.beginPath();
    r.poly.forEach(([x, y], i) => g[i ? 'lineTo' : 'moveTo'](4 + (x - bb.x0) * k, 4 + (y - bb.y0) * k));
    g.closePath();
    g.clip();
    // twelve strokes along the walls, each wider than the last: about 40 cm of soft shade inside the room
    g.strokeStyle = '#000';
    g.globalAlpha = 0.055;
    for (let i = 1; i <= 12; i++) { g.lineWidth = (i * 80 * k) / 12; g.stroke(); }
    g.restore();
  });
}
const GAP = 7;
// lamps of the rooms the model does not draw as a floor (ids of casa-server)
const SPOTS = { scala: { x: 443, y: 905, z: 470, f: 1 }, giardino: { x: 251, y: 1420, z: 420, f: -1 }, [TREE.id]: { x: TREE.x - 6, y: TREE.y - 4, z: LEVELS[TREE.f].z + 122, f: TREE.f, reach: 4, share: 0.52, color: TREE_LAMP } };
// things in the house the camera can go to, like a room but from their own side
const PLACES = { [TREE.id]: { f: TREE.f, bb: { ...TREE.near, h: TREE.h }, az: TREE.az } };
// a light that is not a room's still shows, fainter, in the windows of the room it stands in
const SEEN_IN = { [TREE.id]: ['soggiorno', 0.45] };
const ATTRS = ['data-view', 'data-floor', 'data-room', 'data-select', 'data-lit', 'data-dark', 'data-bg', 'data-ground',
  'data-accent', 'data-labels', 'data-controls', 'data-zoom', 'data-fit', 'data-inset', 'data-rooms'];

// ---------------------------------------------------------------- geometry helpers (as on the model page)
function paint(g, side, top = side, cutY = null) {
  const a = new THREE.Color(side), b = new THREE.Color(top), k = new THREE.Color(COL.cut);
  const p = g.attributes.position, n = g.attributes.normal, c = new Float32Array(p.count * 3);
  for (let i = 0; i < p.count; i++) {
    let col = a;
    if (n.getY(i) > 0.5) col = cutY !== null && Math.abs(p.getY(i) - cutY) < 0.003 ? k : b;
    c[i * 3] = col.r; c[i * 3 + 1] = col.g; c[i * 3 + 2] = col.b;
  }
  g.setAttribute('color', new THREE.BufferAttribute(c, 3));
  return g;
}
function box(x0, x1, y0, y1, z0, z1) {
  const g = new THREE.BoxGeometry(M(x1 - x0), M(z1 - z0), M(y1 - y0));
  g.translate(X((x0 + x1) / 2), M((z0 + z1) / 2), Z((y0 + y1) / 2));
  return g;
}
function prism(pts, z0, z1) {
  const s = new THREE.Shape(pts.map(([x, y]) => new THREE.Vector2(X(x), -Z(y))));
  const g = new THREE.ExtrudeGeometry(s, { depth: M(z1 - z0), bevelEnabled: false });
  g.rotateX(-Math.PI / 2);
  g.translate(0, M(z0), 0);
  return g;
}
function prismYZ(pts, x0, x1) {
  const s = new THREE.Shape(pts.map(([y, z]) => new THREE.Vector2(-Z(y), M(z))));
  const g = new THREE.ExtrudeGeometry(s, { depth: M(x1 - x0), bevelEnabled: false });
  g.rotateY(Math.PI / 2);
  g.translate(X(x0), 0, 0);
  return g;
}
// texture coordinates in metres, projected along each face's axis, so a texture has the same size on every wall
function worldUV(g) {
  const p = g.attributes.position, n = g.attributes.normal, uv = new Float32Array(p.count * 2);
  for (let i = 0; i < p.count; i++) {
    const ax = Math.abs(n.getX(i)), ay = Math.abs(n.getY(i)), az = Math.abs(n.getZ(i));
    const [u, v] = ay >= ax && ay >= az ? [p.getX(i), p.getZ(i)] : ax >= az ? [p.getZ(i), p.getY(i)] : [p.getX(i), p.getY(i)];
    uv[i * 2] = u;
    uv[i * 2 + 1] = v;
  }
  g.setAttribute('uv', new THREE.BufferAttribute(uv, 2));
  return g;
}
function merge(geos) {
  return mergeGeometries(geos.map((g) => worldUV(g.index ? g.toNonIndexed() : g)), false);
}
const std = (o) => new THREE.MeshStandardMaterial({ roughness: 0.9, metalness: 0, ...o });
function tartan() {
  const c = document.createElement('canvas');
  c.width = c.height = 128;
  const g = c.getContext('2d');
  g.fillStyle = '#6a4a32';
  g.fillRect(0, 0, 128, 128);
  const band = (col, pos, w, a) => { g.globalAlpha = a; g.fillStyle = col; g.fillRect(pos, 0, w, 128); g.fillRect(0, pos, 128, w); };
  band('#2e2621', 10, 22, 0.5); band('#2e2621', 74, 22, 0.5);
  band('#8f2e28', 46, 6, 0.85); band('#8f2e28', 110, 6, 0.85);
  band('#e8d9b8', 37, 2, 0.9); band('#e8d9b8', 101, 2, 0.9);
  g.globalAlpha = 1;
  const t = new THREE.CanvasTexture(c);
  t.wrapS = t.wrapT = THREE.RepeatWrapping;
  t.repeat.set(3, 3);
  t.colorSpace = THREE.SRGBColorSpace;
  return t;
}
function inPoly(poly, x, y) {
  let inside = false;
  for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    const [xi, yi] = poly[i], [xj, yj] = poly[j];
    if ((yi > y) !== (yj > y) && x < ((xj - xi) * (y - yi)) / (yj - yi) + xi) inside = !inside;
  }
  return inside;
}
const roomAtPoint = (f, x, y) => {
  const r = ROOMS.find((q) => q.f === f && !q.out && inPoly(q.poly, x, y));
  return r ? r.id : '';
};
const BB = {};
for (const r of ROOMS) {
  const xs = r.poly.map((p) => p[0]), ys = r.poly.map((p) => p[1]);
  BB[r.id] = { x0: Math.min(...xs), x1: Math.max(...xs), y0: Math.min(...ys), y1: Math.max(...ys) };
}
// moves: no jerk anywhere (smootherstep), half as fast in the middle as a cubic in-out
const ease = (t) => t * t * t * (t * (6 * t - 15) + 10);
const smooth01 = (x) => { const t = Math.min(1, Math.max(0, x)); return t * t * (3 - 2 * t); };
const layU = (l) => (l >= 0 && l <= 2 ? [(l - 1) * GAP, -LEVELS[l].z / 100] : [0, 0]);
function lampPoint(id) {
  const r = ROOMS.find((q) => q.id === id);
  if (r) return { x: r.lab[0], y: r.lab[1], z: LEVELS[r.f].z + (r.out ? 230 : Math.min(LEVELS[r.f].h - 40, 215)), f: r.f };
  return SPOTS[id] ? { ...SPOTS[id] } : null;
}
function readOpts(c) {
  const d = c.dataset;
  const num = (v) => (v === undefined || v === '' || Number.isNaN(Number(v)) ? null : Number(v));
  const bool = (v, def) => (v === undefined || v === '' ? def : v !== 'false' && v !== '0');
  const lit = {};
  for (const part of (d.lit || '').split(',')) {
    const [k, v] = part.split(':');
    if (k && k.trim()) lit[k.trim()] = Math.max(0, Math.min(1, v === undefined ? 1 : Number(v) || 0));
  }
  return {
    view: d.view || 'out', floor: num(d.floor), room: d.room || null, select: d.select === undefined ? null : d.select,
    lit, litKey: d.lit || '', dark: bool(d.dark, false), bg: d.bg || null, ground: d.ground || null, accent: d.accent || null,
    labels: bool(d.labels, true), controls: bool(d.controls, true), zoom: d.zoom === 'pinch' ? 'pinch' : bool(d.zoom, true), fit: num(d.fit) || 1,
    inset: Math.max(0, num(d.inset) || 0),
    rooms: (d.rooms || '').split(',').map((s) => s.trim()).filter(Boolean),
  };
}

// ---------------------------------------------------------------- one model on one canvas
function create(canvas) {
  let o = readOpts(canvas);
  const reduced = typeof matchMedia === 'function' && matchMedia('(prefers-reduced-motion: reduce)').matches;
  // phones and tablets: a weaker GPU drawing on a sharp screen
  const touch = typeof matchMedia === 'function' && matchMedia('(pointer: coarse)').matches;
  const sharp = (window.devicePixelRatio || 1) >= 1.5;
  let renderer;
  try {
    // on a sharp screen MSAA costs a lot and shows little; the buffer is kept only for desktop captures
    renderer = new THREE.WebGLRenderer({ canvas, antialias: !sharp, preserveDrawingBuffer: !touch });
  } catch (e) {
    canvas.dataset.casa3dError = 'webgl';
    return null;
  }
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFShadowMap;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  // every floor has its own horizontal cut, the garden one more: a move between views cuts away or rebuilds only the
  // floors that change and leaves the others whole (the stair of a floor reaches into the slab above). The cuts take
  // the shadows with them and are always on, parked high when still: switching clipping on or off would rebuild every
  // material and the move would stutter
  renderer.localClippingEnabled = true;
  const CUT_KEYS = [0, 1, 2, 3, 'site'];
  const CUTS = {};
  for (const k of CUT_KEYS) CUTS[k] = new THREE.Plane(new THREE.Vector3(0, -1, 0), 1000);
  // while a floor is being cut its cut leans a little: a flat floor is then uncovered by an edge running across it
  // instead of appearing in one frame; it is level when it starts and when it ends
  const CUT_TILT = -0.2, CUT_ZC = Z(583), CUT_HALF = 5.9;
  function setCut(pl, h, a) {
    pl.normal.set(0, -Math.cos(a), Math.sin(a));
    pl.constant = Math.cos(a) * h - Math.sin(a) * CUT_ZC; // kept: y <= h + tan(a) * (z - CUT_ZC)
  }
  const parkCut = (pl) => setCut(pl, 1000, 0);
  const scene = new THREE.Scene();
  // soft light from all around, as in a bright room: what makes the surfaces read as real
  const pmrem = new THREE.PMREMGenerator(renderer);
  const roomEnv = new RoomEnvironment();
  const envTex = pmrem.fromScene(roomEnv, 0.04).texture;
  if (roomEnv.dispose) roomEnv.dispose();
  pmrem.dispose();
  scene.environment = envTex;
  const aniso = Math.min(8, renderer.capabilities.getMaxAnisotropy());
  const surfs = {};
  const surf = (name, metres, srgb = true) => {
    const key = name + metres;
    if (surfs[key]) return surfs[key];
    const t = new THREE.CanvasTexture(PATS[name]());
    t.wrapS = t.wrapT = THREE.RepeatWrapping;
    t.repeat.set(1 / metres, 1 / metres);
    t.anisotropy = aniso;
    if (srgb) t.colorSpace = THREE.SRGBColorSpace;
    if (name === 'granite') { t.mipmaps = softMips(name, PATS[name]()); t.generateMipmaps = false; }
    return (surfs[key] = t);
  };
  const camera = new THREE.PerspectiveCamera(40, 1, 0.1, 400);
  const controls = new OrbitControls(camera, canvas);
  controls.enableDamping = true;
  controls.dampingFactor = 0.08;
  controls.maxPolarAngle = 1.48;
  controls.minDistance = 2;
  controls.maxDistance = 60;
  controls.screenSpacePanning = true;

  const hemi = new THREE.HemisphereLight(0xffffff, 0xb8aa92, 0.55);
  const sun = new THREE.DirectionalLight(0xfff1dc, 2.4);
  sun.position.set(-9, 14, 12); // from the front left: the front in the sun, the long side in shade, the shadow on the lawn
  sun.castShadow = true;
  const shadowSize = touch ? 1024 : 2048;
  sun.shadow.mapSize.set(shadowSize, shadowSize);
  Object.assign(sun.shadow.camera, { left: -13, right: 13, top: 13, bottom: -13, near: 1, far: 60 });
  sun.shadow.camera.updateProjectionMatrix();
  sun.shadow.bias = -0.0004;
  sun.shadow.normalBias = 0.02;
  sun.shadow.radius = 4;
  scene.add(hemi, sun);

  const tagged = [];      // everything that belongs to a floor
  const groups = [];      // wall groups that can turn see-through
  const solids = [];      // wall meshes, they hide the windows behind them when picking from outside
  const pickGlass = [];   // window glass with the room it lights
  const glassByRoom = {};
  const tag = (obj, lvl, site = false) => { obj.userData.lvl = lvl; obj.userData.site = site; tagged.push(obj); scene.add(obj); return obj; };

  function wallGroup(lvl, rect, parts, site = false) {
    const g = new THREE.Group();
    g.userData = { rect, fade: 1, mats: [], outer: rect.x0 <= 0 || rect.x1 >= 503 || rect.y0 <= 0 || rect.y1 >= 982 };
    const add = (geos, mat, shadow = true) => {
      if (!geos || !geos.length) return null;
      const mesh = new THREE.Mesh(merge(geos), mat);
      mesh.castShadow = shadow;
      mesh.receiveShadow = true;
      mat.transparent = true;
      mat.userData.base = mat.opacity;
      g.userData.mats.push(mat);
      g.add(mesh);
      return mesh;
    };
    const s = add(parts.solid, std({ vertexColors: true, map: surf('plaster', 1.2), roughness: 0.92 }));
    if (s) solids.push(s);
    add(parts.frame, std({ color: COL.frame, roughness: 0.55 }));
    add(parts.sill, std({ color: COL.sill, map: surf('plaster', 0.6), roughness: 0.45 }));
    add(parts.door, std({ color: COL.door, roughness: 0.6 }));
    const gd = add(parts.garage, std({ color: COL.garage, roughness: 0.5, metalness: 0.3 }));
    if (gd) solids.push(gd);
    add(parts.groove, std({ color: COL.groove, roughness: 0.6 }), false);
    for (const [rid, geos] of Object.entries(parts.glass || {})) {
      const mesh = add(geos, std({ color: COL.glass, opacity: 0.3, roughness: 0.04, envMapIntensity: 2.2, depthWrite: false }), false);
      if (mesh && rid) {
        mesh.userData.room = rid;
        (glassByRoom[rid] = glassByRoom[rid] || []).push(mesh.material);
        pickGlass.push(mesh);
      }
    }
    groups.push(g);
    return tag(g, lvl, site);
  }

  // walls with their windows and doors; each window glass knows the room behind it
  for (const w of WALLS) {
    const L = LEVELS[w.f];
    const z0 = L.z, z1 = L.z + L.h;
    const alongX = w.x1 - w.x0 >= w.y1 - w.y0;
    const [a0, a1] = alongX ? [w.x0, w.x1] : [w.y0, w.y1];
    const [t0, t1] = alongX ? [w.y0, w.y1] : [w.x0, w.x1];
    const R = (a, b, t, u, za, zb) => (alongX ? box(a, b, t, u, za, zb) : box(t, u, a, b, za, zb));
    const P = { solid: [], frame: [], sill: [], door: [], garage: [], groove: [], glass: {} };
    const solid = (a, b, za, zb) => P.solid.push(paint(R(a, b, t0, t1, za, zb), COL.wall, COL.wall, M(z1)));
    let cur = a0;
    for (const op of [...w.ops].sort((p, q) => p.a - q.a)) {
      if (op.a > cur + 0.01) solid(cur, op.a, z0, z1);
      if (op.z0 > 0.01) solid(op.a, op.b, z0, z0 + op.z0);
      if (z0 + op.z1 < z1 - 0.01) solid(op.a, op.b, z0 + op.z1, z1);
      cur = op.b;
      const oz0 = z0 + op.z0, oz1 = z0 + op.z1, tm = (t0 + t1) / 2, fb = 5;
      if (op.k === 'win' || op.k === 'fwin') {
        const ft0 = tm - 3, ft1 = tm + 3, bot = op.k === 'fwin' ? 3 : fb;
        P.frame.push(R(op.a, op.a + fb, ft0, ft1, oz0, oz1), R(op.b - fb, op.b, ft0, ft1, oz0, oz1),
          R(op.a, op.b, ft0, ft1, oz1 - fb, oz1), R(op.a, op.b, ft0, ft1, oz0, oz0 + bot));
        if (op.b - op.a >= 100) P.frame.push(R((op.a + op.b) / 2 - 2.5, (op.a + op.b) / 2 + 2.5, ft0, ft1, oz0, oz1));
        const mid = (op.a + op.b) / 2;
        const near = alongX ? [[mid, t0 - 25], [mid, t1 + 25]] : [[t0 - 25, mid], [t1 + 25, mid]];
        const rid = roomAtPoint(w.f, near[0][0], near[0][1]) || roomAtPoint(w.f, near[1][0], near[1][1]);
        (P.glass[rid] = P.glass[rid] || []).push(R(op.a + fb, op.b - fb, tm - 0.6, tm + 0.6, oz0 + bot, oz1 - fb));
        if (op.k === 'win') P.sill.push(R(op.a - 3, op.b + 3, t0 - 3, t1 + 3, oz0 - 3, oz0));
      } else if (op.k === 'door') {
        P.door.push(R(op.a, op.a + 4, t0 - 1, t1 + 1, oz0, oz1), R(op.b - 4, op.b, t0 - 1, t1 + 1, oz0, oz1), R(op.a, op.b, t0 - 1, t1 + 1, oz1 - 4, oz1));
      } else if (op.k === 'garage') {
        P.garage.push(R(op.a, op.b, t0 + 4, t0 + 8, oz0, oz1));
        for (let z = oz0 + 43; z < oz1 - 10; z += 43) P.groove.push(R(op.a + 2, op.b - 2, t0 + 3.4, t0 + 4, z - 0.8, z + 0.8));
      }
    }
    if (a1 > cur + 0.01) solid(cur, a1, z0, z1);
    wallGroup(w.f, { x0: w.x0, x1: w.x1, y0: w.y0, y1: w.y1, alongX }, P);
  }

  // portico and terrace walls, parapets
  for (const e of EXT) {
    const g = box(e.x0, e.x1, e.y0, e.y1, e.z0, e.z1);
    wallGroup(e.lvl, { x0: e.x0, x1: e.x1, y0: e.y0, y1: e.y1, alongX: e.x1 - e.x0 >= e.y1 - e.y0 },
      { solid: [paint(g, COL.wall)] }, Boolean(e.site));
  }

  // slabs and roof
  for (const s of SLABS) {
    const geos = s.r.map(([x0, x1, y0, y1]) => box(x0, x1, y0, y1, s.z0, s.z1));
    const mesh = new THREE.Mesh(merge(geos.map((g) => paint(g, s.roof ? COL.roof : COL.slab))), std({ vertexColors: true, map: surf('plaster', s.roof ? 0.8 : 1.6) }));
    mesh.castShadow = true;
    mesh.receiveShadow = true;
    tag(mesh, s.lvl);
  }

  // a lamp mirrored in a polished stone is a point, and would show there as a ball of light: only its sheen is kept
  const sheen = (mat, toned = false) => {
    mat.customProgramCacheKey = () => `sheen${toned}`;
    mat.onBeforeCompile = (s) => {
      // what it gives off by itself follows its tone, as what it reflects does: the shade under a step stays there
      if (toned) s.fragmentShader = s.fragmentShader.replace('#include <emissivemap_fragment>', '#include <emissivemap_fragment>\ntotalEmissiveRadiance *= vColor.rgb;');
      s.fragmentShader = s.fragmentShader.replace('#include <lights_fragment_begin>', '#include <lights_fragment_begin>\nreflectedLight.directSpecular /= 1.0 + max( reflectedLight.directSpecular.r, max( reflectedLight.directSpecular.g, reflectedLight.directSpecular.b ) ) / 0.05;');
    };
    return mat;
  };

  // inner stairs: bottom run, three winders round the corner (piè d'oca), straight flight
  const stairMat = std({ vertexColors: true, map: surf('plaster', 1.2), roughness: 0.75 });
  const stepMat = sheen(std({ vertexColors: true, map: surf('granite', 0.6), roughness: 0.22, emissiveMap: surf('granite', 0.6), emissive: 0x000000 }), true);
  // a step in stone: a slab that sticks out over the riser below it, and the riser. `edge` is the front of the step
  // (its two ends in plan), `side` how far the slab sticks out of the open side of the bottom run. The polished edge of
  // the slab catches the light and the riser stays in its shade: without them the steps run into one another
  const SLAB_T = 3.4, NOSE = 3, RISER_T = 0.6, EDGE = 1.3;
  const tone = (g, v) => g.setAttribute('color', new THREE.BufferAttribute(new Float32Array(g.attributes.position.count * 3).fill(v), 3));
  function stoneStep(out, poly, edge, z0, z1, side = 0) {
    const [[ax, ay], [bx, by]] = edge, L = Math.hypot(bx - ax, by - ay);
    const mx = poly.reduce((n, p) => n + p[0], 0) / poly.length, my = poly.reduce((n, p) => n + p[1], 0) / poly.length;
    let nx = (by - ay) / L, ny = -(bx - ax) / L;
    if ((mx - ax) * nx + (my - ay) * ny > 0) { nx = -nx; ny = -ny; }
    const strip = (d0, d1) => [[ax + nx * d0, ay + ny * d0], [bx + nx * d0, by + ny * d0], [bx + nx * d1, by + ny * d1], [ax + nx * d1, ay + ny * d1]];
    const add = (v, ...geos) => { for (const g of geos) out.push(tone(g, v)); };
    if (side) {
      const xs = poly.map((p) => p[0]), ys = poly.map((p) => p[1]);
      const x0 = Math.min(...xs), x1 = Math.max(...xs), y0 = Math.min(...ys), y1 = Math.max(...ys);
      add(1, box(x0 - NOSE, x1, y0 - side, y1, z1 - SLAB_T, z1));
      add(0.66, box(x0 - RISER_T, x0, y0 - side * 0.6, y1, z0, z1 - SLAB_T));
      add(2, box(x0 - NOSE - 0.2, x0 - NOSE + EDGE, y0 - side - 0.2, y1, z1 - 0.7, z1 + 0.2), box(x0 - NOSE, x1, y0 - side - 0.2, y0 - side + EDGE * 0.6, z1 - 0.7, z1 + 0.2));
    } else {
      add(1, prism(poly, z1 - SLAB_T, z1), prism(strip(0, NOSE), z1 - SLAB_T, z1));
      add(0.66, prism(strip(0, RISER_T), z0, z1 - SLAB_T));
      add(2, prism(strip(NOSE - EDGE, NOSE + 0.2), z1 - 0.7, z1 + 0.2));
    }
  }
  for (const s of STAIRS) {
    const r = s.rise / s.risers;
    const top = (k) => s.z + k * r;
    const low = (k, solidDown) => (solidDown ? s.z : Math.max(s.z, top(k) - r - 14));
    const geos = [], stones = [];
    // under a stone slab the body of the step stops lower
    const cut = s.stone ? SLAB_T : 0;
    const stone = (poly, edge, side) => { if (s.stone) stoneStep(stones, poly, edge, top(k - 1), top(k), side); };
    const rect = (x0, x1, y0, y1) => [[x0, y0], [x0, y1], [x1, y1], [x1, y0]];
    let k = 0;
    const [rx0, rx1, rk] = s.run, gw = (rx1 - rx0) / rk;
    for (let i = 0; i < rk; i++) {
      const x0 = rx0 + i * gw, x1 = x0 + gw;
      k++; geos.push(box(x0, x1, CORNER.y0, CORNER.y1, low(k, true), top(k) - cut));
      stone(rect(x0, x1, CORNER.y0, CORNER.y1), [[x0, CORNER.y0], [x0, CORNER.y1]], 1.5);
    }
    const c = CORNER, w = c.x1 - c.x0;
    const P0 = [c.x0, c.y0], A = [c.x0 + w * Math.tan(Math.PI / 6), c.y1], B = [c.x1, c.y0 + w / Math.tan(Math.PI / 3)];
    for (const [poly, front] of [[[P0, [c.x0, c.y1], A], [c.x0, c.y1]], [[P0, A, [c.x1, c.y1], B], A], [[P0, B, [c.x1, c.y0]], B]]) {
      k++; geos.push(prism(poly, low(k, s.lvl === 0), top(k) - cut));
      stone(poly, [P0, front]);
    }
    const [ny0, ny1, nk] = s.north, gn = (ny0 - ny1) / nk;
    for (let i = 0; i < nk; i++) {
      const y1 = ny0 - i * gn, y0 = y1 - gn;
      k++; geos.push(box(c.x0, c.x1, y0, y1, low(k, false), top(k) - cut));
      stone(rect(c.x0, c.x1, y0, y1), [[c.x0, y1], [c.x1, y1]]);
    }
    const meshes = [new THREE.Mesh(merge(geos.map((g) => paint(g, COL.stairSide, COL.tread))), stairMat)];
    if (stones.length) meshes.push(new THREE.Mesh(merge(stones), stepMat));
    for (const mesh of meshes) {
      mesh.castShadow = true;
      mesh.receiveShadow = true;
      tag(mesh, s.lvl);
    }
  }

  // outer stair from the portico to the garden, with its sloping side walls
  {
    const os = OUT_STAIR, r = (os.top - os.bottom) / os.risers, geos = [];
    for (let k = 1; k < os.risers; k++) geos.push(box(os.x0, os.x1, os.y0 + (k - 1) * os.tread, os.y0 + k * os.tread, os.bottom, os.top - k * r));
    const yEnd = os.y0 + (os.risers - 1) * os.tread, zEnd = os.top - (os.risers - 1) * r + 100;
    const sides = [prismYZ([[1156, os.bottom], [yEnd, os.bottom], [yEnd, zEnd], [1156, os.top + 100]], 388, 398),
      prismYZ([[os.y0, os.bottom], [yEnd, os.bottom], [yEnd, zEnd], [os.y0, os.top + 100]], 498, 508)];
    const mesh = new THREE.Mesh(merge([...geos.map((g) => paint(g, COL.stairSide, COL.out)), ...sides.map((g) => paint(g, COL.wall))]), std({ vertexColors: true, map: surf('plaster', 1.2) }));
    mesh.castShadow = true;
    mesh.receiveShadow = true;
    tag(mesh, 1, true);
  }

  // the wall unit of the bookcase project, along the stair on the first floor (version 1)
  {
    const d = PARETE_DATA.p4a, F = PARETE.x0, Bk = PARETE.x1;
    const pbox = (u0, u1, v0, v1, x0, x1) => box(x0, x1, PARETE.y0 + u0, PARETE.y0 + u1, PARETE.z + v0, PARETE.z + v1);
    const paintFront = (g, side, front) => {
      const a = new THREE.Color(side), b = new THREE.Color(front);
      const n = g.attributes.normal, c = new Float32Array(n.count * 3);
      for (let i = 0; i < n.count; i++) { const col = n.getX(i) < -0.5 ? b : a; c[i * 3] = col.r; c[i * 3 + 1] = col.g; c[i * 3 + 2] = col.b; }
      g.setAttribute('color', new THREE.BufferAttribute(c, 3));
      return g;
    };
    const bGeos = d.boards.map((b) => pbox(b.u0, b.u1, b.v0, b.v1, F, Bk));
    const [tu0, tv0, tu1, tv1] = d.tv.rect, [su0, sv0, su1, sv1] = d.soundbar;
    const parete = new THREE.Group();
    parete.add(
      new THREE.Mesh(merge(bGeos.map((g) => paintFront(g, 0xe8cf9c, 0xd3ae70))), std({ vertexColors: true, roughness: 0.7 })),
      new THREE.Mesh(merge([...d.doors.map(([u0, v0, u1, v1]) => pbox(u0, u1, v0, v1, F - 2, F)), ...d.drawers.map(([u0, v0, u1, v1]) => pbox(u0, u1, v0, v1, F, F + 2))]), std({ color: 0xdcb977, roughness: 0.75 })),
      new THREE.Mesh(merge(d.doors.map(([u0, v0, u1, v1]) => pbox(u0 + 5.5, u1 - 5.5, v0 + 5.5, v1 - 5.5, F - 2.4, F - 2))), std({ color: 0xcfa862, roughness: 0.8 })),
      new THREE.Mesh(merge([...d.drawers.map(([u0, , u1, v1]) => pbox((u0 + u1) / 2 - 8, (u0 + u1) / 2 + 8, v1 - 3, v1 - 0.8, F - 1, F)), pbox(su0, su1, sv0, sv1, F + 3, F + 12)]), std({ color: 0x2a2f33, roughness: 0.5 })),
      new THREE.Mesh(merge([paintFront(pbox(tu0, tu1, tv0, tv1, Bk - 12, Bk - 6), 0x0b0f11, 0x1a2226)]), std({ vertexColors: true, roughness: 0.35, metalness: 0.1 })),
    );
    parete.traverse((ob) => { if (ob.isMesh) { ob.castShadow = true; ob.receiveShadow = true; } });
    tag(parete, 1);
  }

  // furniture from the photos: the back bedroom and the walk-in closet (second floor), the kitchen (first floor)
  const FM = { brown: 0x4a3224, carcass: 0x4f3727, oak: 0xc9a173, gap: 0x2b211b, rail: 0xc7cbcf, track: 0xeceae5, white: 0xf2f0ec,
    black: 0x0c0f11, screen: 0x1c2429, pot: 0xb4744d, leaf: 0x5f7f3e, wood: 0x5a3c2a, linen: 0xf3efe6,
    stone: 0x2e2f31, glass: 0x0b0d10, ash: 0x8b5a2b, walnut: 0x4a2f20, taupe: 0xd6d0c6, plinth: 0x3a3836, steel: 0x55585c, niche: 0xe9e5de };
  const FROUGH = { glass: 0.12, stone: 0.45, steel: 0.35, rail: 0.3 };
  for (const [list, floor] of [[FURNITURE, 2], [KITCHEN, 1]]) {
    const furn = new THREE.Group();
    const zf = LEVELS[floor].z;
    const byMat = {};
    for (const [type, m, ...a] of list) {
      if (type === 'box') {
        const [x0, x1, y0, y1, z0, z1] = a;
        (byMat[m] = byMat[m] || []).push(box(x0, x1, y0, y1, zf + z0, zf + z1));
      } else if (type === 'duvet') {
        const [x0, x1, y0, y1, z0, z1] = a;
        const mesh = new THREE.Mesh(box(x0, x1, y0, y1, zf + z0, zf + z1), std({ map: tartan(), roughness: 0.95 }));
        mesh.castShadow = true; mesh.receiveShadow = true; furn.add(mesh);
      } else if (type === 'cyl') {
        const [cx, cy, r, z0, z1] = a;
        const g = new THREE.CylinderGeometry(M(r), M(r * 0.82), M(z1 - z0), 18);
        g.translate(X(cx), M(zf + (z0 + z1) / 2), Z(cy));
        const mesh = new THREE.Mesh(g, std({ color: FM[m] }));
        mesh.castShadow = true; furn.add(mesh);
      } else if (type === 'ball') {
        const [cx, cy, cz, r] = a;
        const g = new THREE.IcosahedronGeometry(M(r), 1);
        g.translate(X(cx), M(zf + cz), Z(cy));
        const mesh = new THREE.Mesh(g, std({ color: FM[m], flatShading: true }));
        mesh.castShadow = true; furn.add(mesh);
      }
    }
    for (const [m, geos] of Object.entries(byMat)) {
      const metal = m === 'rail' || m === 'steel';
      const mesh = new THREE.Mesh(merge(geos), std({ color: FM[m] !== undefined ? FM[m] : m, roughness: FROUGH[m] ?? 0.75, metalness: metal ? 0.6 : 0 }));
      mesh.castShadow = true;
      mesh.receiveShadow = true;
      furn.add(mesh);
    }
    tag(furn, floor);
  }

  // site: an unlit ground in the page colour that only catches the shadows, a lawn that fades into it,
  // the paved drive and the raised garden (+1,50) with its stone wall
  const groundMat = new THREE.MeshBasicMaterial({ color: 0xf6f4f0, toneMapped: false });
  const shadowMat = new THREE.ShadowMaterial({ opacity: 0.22 });
  {
    // from the bottom: the ground, the shadows on it, the lawn with its own shadows; the catcher writes no depth, or it hides the lawn
    const ground = new THREE.Mesh(box(-1500, 2000, -1600, 2700, -8, -2), groundMat);
    const catcher = new THREE.Mesh(new THREE.PlaneGeometry(35, 43), shadowMat);
    shadowMat.depthWrite = false;
    catcher.renderOrder = -1;
    catcher.rotation.x = -Math.PI / 2;
    catcher.position.set(X(250), -0.012, Z(550));
    catcher.receiveShadow = true;
    // tagged objects are moved by the floor layout, so the lawn's place is in its geometry
    const lawnGeo = new THREE.CircleGeometry(15, 72);
    lawnGeo.rotateX(-Math.PI / 2);
    lawnGeo.translate(X(251.5), -0.006, Z(560));
    const lawn = new THREE.Mesh(lawnGeo,
      std({ map: surf('grass', 2.4 / 30), alphaMap: surf('fade', 1, false), transparent: true, depthWrite: false, roughness: 1 }));
    lawn.receiveShadow = true;
    const drive = new THREE.Mesh(worldUV(box(0, 503, -450, 0, -1, 0)), std({ color: 0xc9c5bd, map: surf('tiles', 1.2), roughness: 0.95 }));
    drive.receiveShadow = true;
    const stone = std({ color: 0xcfc9be, map: surf('plaster', 1.2), roughness: 0.95 });
    const turf = std({ map: surf('grass', 2.4), roughness: 1 });
    const garden = new THREE.Mesh(worldUV(box(-120, 623, 982, 1700, -1, 150)), [stone, stone, turf, stone, stone, stone]);
    garden.receiveShadow = true;
    garden.castShadow = true;
    scene.add(ground, catcher);
    tag(lawn, -1, true);
    tag(drive, -1, true);
    tag(garden, -1, true);
  }

  // ---------------------------------------------------------------- rooms: floor, outline, name, lamp
  // the outline is 1 cm over the floor, but the floor is pulled towards the camera (polygon offset) and from afar,
  // with the whole house in view, that hid the outline: pull it twice as far, so it always comes out on top
  const penMat = new THREE.MeshBasicMaterial({ color: 0x1b1d20, toneMapped: false, polygonOffset: true, polygonOffsetFactor: -4, polygonOffsetUnits: -4 });
  const floors = [];
  // LED strips (LED in data.js): a warm bar just under the ceiling and the light it throws down the wall
  const ledByRoom = {};
  {
    const washTex = new THREE.CanvasTexture(pattern('ledwash', 64, (g, S) => {
      const v = g.createLinearGradient(0, 0, 0, S); // canvas top = top of the wall
      v.addColorStop(0, 'rgba(255,255,255,1)');
      v.addColorStop(0.15, 'rgba(255,255,255,0.9)');
      v.addColorStop(0.45, 'rgba(255,255,255,0.35)');
      v.addColorStop(1, 'rgba(255,255,255,0)');
      g.fillStyle = v;
      g.fillRect(0, 0, S, S);
    }));
    const pair = (a, b) => [Math.min(a, b), Math.max(a, b)];
    for (const [id, strips] of Object.entries(LED)) {
      const r = ROOMS.find((q) => q.id === id);
      if (!r) continue;
      const L = LEVELS[r.f], top = L.z + L.h;
      const mats = (ledByRoom[id] = { strip: [], wash: [] });
      for (const s of strips) {
        const d = s.dir || 1, lo = s.from + 2, hi = s.to - 2;
        const across = (k0, k1) => pair(s.at + d * k0, s.at + d * k1);
        // the glow on the wall sits just in front of it (and wins the depth test): flush with the wall it flickers away
        const [sa, sb] = across(1, 5), [wa, wb] = across(0.6, 0.8);
        const sBox = s.along === 'y' ? [sa, sb, lo, hi] : [lo, hi, sa, sb];
        const wBox = s.along === 'y' ? [wa, wb, lo, hi] : [lo, hi, wa, wb];
        // under the ceiling, or lower (`z`: under the kitchen wall cabinets); `wash`: how far down the wall it lights
        const sTop = s.z !== undefined ? L.z + s.z : top - 12, wTop = s.z !== undefined ? L.z + s.z : top;
        const col = s.cold ? LEDCOLD : LEDC;
        // the profile reads as a line of light even from far away: emissive outside the tone mapping
        const stripMat = std({ color: 0x3a3530, roughness: 0.5, emissive: col, emissiveIntensity: 0, toneMapped: false });
        tag(new THREE.Mesh(box(...sBox, sTop - 4, sTop), stripMat), r.f);
        const washMat = new THREE.MeshBasicMaterial({ color: col, map: washTex, transparent: true, opacity: 0,
          blending: THREE.AdditiveBlending, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 });
        const wash = new THREE.Mesh(box(...wBox, wTop - (s.wash ?? 95), wTop), washMat);
        wash.renderOrder = 5; // after the walls, which can fade and so are drawn with the see-through things
        tag(wash, r.f);
        mats.strip.push(stripMat);
        mats.wash.push(washMat);
      }
    }
  }

  const RM = {};
  for (const r of ROOMS) {
    const zf = LEVELS[r.f].z;
    const [fcol, fpat, fsize, frough] = FLOOR[r.fin];
    const geo = worldUV(prism(r.poly, zf + 0.2, zf + 0.6));
    // second set of coordinates: the room's box, for the shade along its walls
    const bb = BB[r.id], k = 120 / Math.max(bb.x1 - bb.x0, bb.y1 - bb.y0), p = geo.attributes.position, uv1 = new Float32Array(p.count * 2);
    for (let i = 0; i < p.count; i++) {
      uv1[i * 2] = (4 + (p.getX(i) * 100 + CX - bb.x0) * k) / 128;
      uv1[i * 2 + 1] = 1 - (4 + (p.getZ(i) * 100 + CY - bb.y0) * k) / 128;
    }
    geo.setAttribute('uv1', new THREE.BufferAttribute(uv1, 2));
    const shade = (surfs['shade-' + r.id] = new THREE.CanvasTexture(floorShade(r)));
    shade.channel = 1;
    const mat = std({ color: fcol, map: surf(fpat, fsize), aoMap: shade, aoMapIntensity: 1, roughness: frough, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 });
    const stone = r.fin === 'granite';
    if (stone) { mat.emissiveMap = mat.map; sheen(mat); }
    const mesh = new THREE.Mesh(geo, mat);
    mesh.receiveShadow = true;
    mesh.userData.room = r.id;
    let sa = 0;
    r.poly.forEach(([x1, y1], i) => { const [x2, y2] = r.poly[(i + 1) % r.poly.length]; sa += x1 * y2 - x2 * y1; });
    const ring = r.poly.map(([x1, y1], i) => {
      const [x2, y2] = r.poly[(i + 1) % r.poly.length];
      const L = Math.hypot(x2 - x1, y2 - y1), nx = (sa > 0 ? -1 : 1) * (y2 - y1) / L * 7, ny = (sa > 0 ? 1 : -1) * (x2 - x1) / L * 7;
      return prism([[x1, y1], [x2, y2], [x2 + nx, y2 + ny], [x1 + nx, y1 + ny]], zf + 0.6, zf + 1.6);
    });
    // its own copy of the pen: the outline fades in and out
    const pen = penMat.clone();
    pen.transparent = true;
    pen.opacity = 0;
    const outline = new THREE.Mesh(merge(ring), pen);
    outline.visible = false;
    const grp = new THREE.Group();
    grp.add(mesh, outline);
    tag(grp, r.f);
    RM[r.id] = { r, mesh, outline, stone, base: new THREE.Color(fcol), label: null };
    floors.push(mesh);
  }

  // which cuts each thing follows: its floor's, and the garden's for the garden. A material that two floors share (the
  // stair) gets a copy, so that each floor is cut on its own. The lowest and highest point of each floor set its cuts
  const SPAN = {};
  const owner = new Map();
  function followCuts(ob) {
    const u = ob.userData, keys = [];
    if (u.lvl >= 0 && u.lvl <= 3) keys.push(u.lvl);
    if (u.site) keys.push('site');
    const planes = keys.map((key) => CUTS[key]), sig = keys.join();
    ob.traverse((m) => {
      if (!m.isMesh && !m.isPoints) return;
      const own = (mat) => {
        if (owner.has(mat) && owner.get(mat) !== sig) mat = mat.clone();
        owner.set(mat, sig);
        mat.clippingPlanes = planes;
        mat.clipShadows = true;
        return mat;
      };
      m.material = Array.isArray(m.material) ? m.material.map(own) : own(m.material);
    });
    return keys;
  }
  {
    const bx = new THREE.Box3();
    for (const ob of tagged) {
      ob.updateMatrixWorld(true);
      bx.setFromObject(ob);
      for (const key of followCuts(ob)) {
        const sp = SPAN[key] || (SPAN[key] = [Infinity, -Infinity]);
        sp[0] = Math.min(sp[0], bx.min.y);
        sp[1] = Math.max(sp[1], bx.max.y);
      }
    }
    for (const key of CUT_KEYS) if (!SPAN[key]) SPAN[key] = [0, 0];
  }

  const st = { mode: 'out', floor: null, room: null, select: null };
  let ex = 0, tween = null, userMoved = false, hover = null, raf = 0, until = 0, alive = true, firstShown = false;
  let tweenK = 0; // how far the running move is, 0..1 (eased)
  const tmpT = new THREE.Vector3(), tmpP = new THREE.Vector3();
  // where a move puts the camera at moment k (0..1); returns how far the floors are side by side
  function poseAt(tw, k, T, P) {
    T.lerpVectors(tw.fT, tw.tT, k);
    arc.set(tw.sA.radius * Math.pow(tw.sB.radius / tw.sA.radius, k), tw.sA.phi + (tw.sB.phi - tw.sA.phi) * k, tw.sA.theta + tw.dTh * k);
    P.setFromSpherical(arc).add(T);
    return tw.fE + (tw.tE - tw.fE) * k;
  }
  // which cuts are drawn: a floor whole, or being cut while a move lists it in mv.cuts[key] = { from, to (heights),
  // a0 (lean at the start), s0..s1 (its part of the move), p (how far it is) }; cutH, cutA: where those cuts are now
  const lv = { 0: true, 1: true, 2: true, 3: true, site: true };
  const lvNow = (key) => lv[key];
  const cutH = {}, cutA = {};
  let mv = null;
  const arc = new THREE.Spherical();
  canvas.style.opacity = '0';
  const th = () => (o.dark ? THEMES.dark : THEMES.light);

  // room names lettered on the floor, turned towards the camera
  function makeLabels() {
    const ink = th().ink;
    for (const r of ROOMS) {
      const x = RM[r.id];
      if (x.label) { scene.remove(x.label); x.label.geometry.dispose(); x.label.material.map.dispose(); x.label.material.dispose(); }
      const c = document.createElement('canvas');
      const g = c.getContext('2d');
      const fs = 72, font = `600 ${fs}px Barlow, "Helvetica Neue", Arial, sans-serif`;
      g.font = font;
      c.width = Math.ceil(g.measureText(r.name).width) + 24;
      c.height = Math.round(fs * 1.3);
      g.font = font;
      g.textAlign = 'center';
      g.textBaseline = 'middle';
      g.fillStyle = ink;
      g.globalAlpha = 0.78;
      g.fillText(r.name, c.width / 2, c.height / 2 + 3);
      const tex = new THREE.CanvasTexture(c);
      tex.colorSpace = THREE.SRGBColorSpace;
      tex.anisotropy = Math.min(8, renderer.capabilities.getMaxAnisotropy());
      const aspect = c.width / c.height, bb = BB[r.id];
      const room = Math.min(M(bb.x1 - bb.x0), M(bb.y1 - bb.y0));
      let h = 0.56;
      if (h * aspect > room * 0.92) h = Math.max(0.2, (room * 0.92) / aspect);
      // drawn over the floor and the faded walls: the floor's polygon offset would hide a name lying on it
      const mesh = new THREE.Mesh(new THREE.PlaneGeometry(h * aspect, h), new THREE.MeshBasicMaterial({ map: tex, transparent: true, opacity: 0, depthWrite: false, depthTest: false, toneMapped: false }));
      mesh.rotation.order = 'YXZ';
      mesh.rotation.x = -Math.PI / 2;
      mesh.renderOrder = 10;
      mesh.userData = { f: r.f, x: X(r.lab[0]), y: M(LEVELS[r.f].z + 2.2), z: Z(r.lab[1]) };
      x.label = mesh;
      scene.add(mesh);
    }
  }
  // how much of floor L stands, 0..1 (its walls, not its slab): its lamps never shine more than that
  function presL(L) {
    if (!(L >= 0 && L <= 3)) return 1;
    if (mv && mv.cuts[L] && L <= 2) return THREE.MathUtils.clamp((cutH[L] - M(LEVELS[L].z + 30)) / 1.2, 0, 1);
    return lv[L] ? 1 : 0;
  }
  // what a lamp and the names of a floor show when still, in the current view
  const lampBase = (f) => (st.mode === 'out' || st.mode === 'all' || f === st.floor ? 1 : 0);
  const labelBase = (f) => (o.labels && (st.mode === 'all' || (st.mode === 'floor' && f === st.floor)) ? 1 : 0);
  // a name when still: on with its floor, unless the floor above covers it (floors side by side do not)
  function labelRest(f, lb, exv, drawn) {
    const above = f + 1 <= 3 && drawn(f + 1) ? 1 : 0;
    return lb * (1 - above * (1 - exv)) * (drawn(f) ? 1 : 0);
  }
  function placeLabels() {
    const cur = camera.position.clone().sub(controls.target);
    const az = Math.atan2(cur.x, cur.z);
    let moving = false;
    for (const id in RM) {
      const x = RM[id], f = x.r.f;
      let op;
      // during a move from what it showed to what it will show, in its own part of the move (see go)
      if (tween && x.op1 !== undefined) op = x.op0 + (x.op1 - x.op0) * along(tweenK, x.ka, x.kb);
      else {
        // when still, a change of data-labels fades quickly
        const want = labelBase(f);
        if (x.lb === undefined || reduced || Math.abs(want - x.lb) < 0.01) x.lb = want;
        else { x.lb += (want - x.lb) * 0.18; moving = true; }
        op = labelRest(f, x.lb, ex, lvNow);
      }
      const mesh = x.label;
      if (!mesh) continue;
      mesh.material.opacity = op;
      mesh.visible = op > 0.01;
      if (!mesh.visible) continue;
      const [dx, dz] = layU(f);
      mesh.position.set(mesh.userData.x + dx * ex, mesh.userData.y + dz * ex, mesh.userData.z);
      mesh.rotation.y = az;
    }
    return moving;
  }
  // the outline of the selected room fades in and out
  function stepOutlines() {
    let moving = false;
    for (const id in RM) {
      const x = RM[id], m = x.outline.material, want = id === st.select ? 1 : 0;
      if (tween && x.ol1 !== undefined) m.opacity = x.ol0 + (x.ol1 - x.ol0) * tweenK;
      else if (reduced || Math.abs(want - m.opacity) < 0.01) m.opacity = want;
      else { m.opacity += (want - m.opacity) * 0.2; moving = true; }
      x.outline.visible = m.opacity > 0.01;
    }
    return moving;
  }

  // the Christmas tree: built when a light of the house is on it (data-rooms), gone from the house when it is not
  let tree = null;
  const treeHere = () => o.rooms.includes(TREE.id) || TREE.id in o.lit;
  function placeTree() {
    if (tree || !treeHere()) return;
    tree = christmasTree({ room: M(PARETE.x0 - TREE.x - 3) });
    tree.group.position.set(X(TREE.x), M(LEVELS[TREE.f].z + 0.6), Z(TREE.y));
    // the floor layout moves what is tagged: the tree's own place is inside
    tree.holder = new THREE.Group();
    tree.holder.add(tree.group);
    tree.holder.userData.here = treeHere;
    followCuts(tag(tree.holder, TREE.f));
  }

  // lamps: one warm point light per room, created before the first frame for data-rooms, else when first lit
  const LP = {};
  function lamp(id) {
    if (LP[id]) return LP[id];
    const p = lampPoint(id);
    if (!p) return null;
    const light = new THREE.PointLight(p.color || LAMPC, 0, p.reach || 6.5, 2);
    scene.add(light);
    return (LP[id] = { light, p, f: p.f, level: 0, cur: 0 });
  }
  function setLit(lit) {
    for (const id of Object.keys(lit)) if (lit[id] > 0) lamp(id);
    for (const id in LP) LP[id].level = lit[id] || 0;
  }
  function paintRooms() {
    const t = th();
    for (const id in RM) {
      const x = RM[id], k = LP[id] ? LP[id].cur : 0, m = x.mesh.material;
      const over = hover === id && id !== st.select;
      if (x.stone) {
        // the granite brightens as it is, grains and all, and the stair with it: floor and steps keep the same colour
        m.emissive.copy(STONEC).multiplyScalar(t.stone * k + (over ? 0.12 : 0));
        stepMat.emissive.copy(STONEC).multiplyScalar(t.stone * k);
        continue;
      }
      m.color.copy(x.base).lerp(GLOWC, 0.42 * k);
      m.emissive.copy(LAMPC).multiplyScalar(t.emis * k + (over ? 0.08 : 0));
    }
  }
  function stepLamps() {
    let moving = false;
    const t = th(), glassLit = {};
    for (const id in LP) {
      const s = LP[id];
      if (Math.abs(s.cur - s.level) > 0.004) { s.cur += (s.level - s.cur) * (reduced ? 1 : 0.16); moving = true; } else s.cur = s.level;
      // on with its floor; during a move from what it showed to what it will show, in its own part of the move (see go)
      s.base = tween && s.b1 !== undefined ? s.b0 + (s.b1 - s.b0) * along(tweenK, s.ka, s.kb) : lampBase(s.f);
      const shown = s.base * presL(s.f);
      s.light.intensity = shown * s.cur * t.lamp * (s.p.share || 1);
      if (tree && id === TREE.id) tree.level(shown * s.cur);
      const [dx, dz] = layU(s.f);
      s.light.position.set(X(s.p.x) + dx * ex, M(s.p.z) + dz * ex, Z(s.p.y));
      const led = ledByRoom[id];
      if (led) {
        for (const m of led.strip) m.emissiveIntensity = shown * s.cur * t.led;
        for (const m of led.wash) m.opacity = shown * s.cur * t.wash;
      }
      const [room, much] = SEEN_IN[id] || [id, 1];
      glassLit[room] = Math.max(glassLit[room] || 0, s.cur * much);
    }
    for (const room in glassLit) {
      const k = glassLit[room];
      for (const m of glassByRoom[room] || []) {
        m.color.copy(GLASSC).lerp(GLOWC, k);
        m.emissive.copy(LAMPC);
        m.emissiveIntensity = k * t.glow;
        m.userData.base = 0.3 + 0.62 * k;
      }
    }
    paintRooms();
    return moving;
  }

  // ---------------------------------------------------------------- views and camera moves
  function resolveView() {
    let mode = ['out', 'all', 'floor', 'room'].includes(o.view) ? o.view : 'out';
    let floor = o.floor;
    let room = o.room;
    const rr = ROOMS.find((q) => q.id === room) || (treeHere() ? PLACES[room] : undefined);
    if (mode === 'room' && !rr) {
      mode = room === 'giardino' ? 'out' : 'floor';
      if (!Number.isInteger(floor)) floor = 1;
      room = null;
    }
    if (mode === 'room') floor = rr.f;
    if (mode === 'floor' && !(Number.isInteger(floor) && floor >= 0 && floor <= 2)) floor = 1;
    if (mode !== 'room' && mode !== 'floor') floor = null;
    st.mode = mode;
    st.floor = floor;
    st.room = mode === 'room' ? room : null;
    st.select = o.select === null ? st.room : (o.select || null);
  }
  // drawn when still in the current view: from outside everything, the floors side by side without roof and garden,
  // over a floor (or in a room) that floor and those under it, with the garden
  function restLv(key) {
    if (st.mode === 'all') return key !== 3 && key !== 'site';
    if (st.mode === 'out' || key === 'site') return true;
    return key <= st.floor;
  }
  function visibleFor(ob) {
    const u = ob.userData;
    return (!(u.lvl >= 0 && u.lvl <= 3) || lv[u.lvl]) && (!u.site || lv.site) && (!u.here || u.here());
  }
  // the side the house is seen from stays the same from one view to the next, unless a finger turned it; a place is seen
  // from its own side, and leaving it the house goes back to where it was seen from
  let azView = 0.62;
  const azNow = () => { const cur = camera.position.clone().sub(controls.target); return Math.atan2(cur.x, cur.z); };
  function frame(bb, zf, polar, lift = 0.4) {
    const target = new THREE.Vector3(X((bb.x0 + bb.x1) / 2), M(zf) + lift, Z((bb.y0 + bb.y1) / 2));
    const R = Math.hypot(M(bb.x1 - bb.x0), M(bb.y1 - bb.y0), M(bb.h || 0)) / 2 + 0.7;
    const vf = THREE.MathUtils.degToRad(camera.fov);
    const hf = 2 * Math.atan(Math.tan(vf / 2) * camera.aspect);
    const dist = Math.max(4.5, R / Math.sin(Math.min(vf, hf) / 2)) * o.fit;
    const az = azView === null ? (azView = azNow()) : azView;
    const pos = new THREE.Vector3(target.x + dist * Math.sin(polar) * Math.sin(az), target.y + dist * Math.cos(polar), target.z + dist * Math.sin(polar) * Math.cos(az));
    return [target, pos];
  }
  function viewPose() {
    if (st.mode === 'room' && PLACES[st.room]) {
      const { bb, f, az } = PLACES[st.room], polar = 0.98;
      const t = new THREE.Vector3(X((bb.x0 + bb.x1) / 2), M(LEVELS[f].z + bb.h * 0.46), Z((bb.y0 + bb.y1) / 2));
      const vf = THREE.MathUtils.degToRad(camera.fov), hf = 2 * Math.atan(Math.tan(vf / 2) * camera.aspect);
      const d = Math.hypot(M(bb.x1 - bb.x0), M(bb.y1 - bb.y0), M(bb.h)) / 2 / Math.sin(Math.min(vf, hf) / 2) * o.fit;
      return [t, new THREE.Vector3(t.x + d * Math.sin(polar) * Math.sin(az), t.y + d * Math.cos(polar), t.z + d * Math.sin(polar) * Math.cos(az)), 0];
    }
    if (st.mode === 'room') {
      const r = ROOMS.find((q) => q.id === st.room);
      return [...frame(BB[r.id], LEVELS[r.f].z, 0.8), 0];
    }
    if (st.mode === 'floor') {
      const L = LEVELS[st.floor];
      const [t, p] = frame({ x0: 0, x1: 503, y0: 0, y1: 1166 }, L.z, 0.55, 0.2);
      return [...centre(t, p, corners(L.z, L.z + L.h)), 0];
    }
    if (st.mode === 'all') {
      const polar = 0.62;
      const vf = THREE.MathUtils.degToRad(camera.fov);
      const hf = 2 * Math.atan(Math.tan(vf / 2) * camera.aspect);
      const dist = Math.max(10, (GAP + 3.2) / Math.tan(hf / 2), (14.5 * Math.cos(polar) + 3 * Math.sin(polar)) / 2 / Math.tan(vf / 2)) * o.fit;
      const t = new THREE.Vector3(0, 0.4, Z(650));
      azView = 0;
      return [t, new THREE.Vector3(t.x, t.y + dist * Math.cos(polar), t.z + dist * Math.sin(polar)), 1];
    }
    const [t, p] = frame({ x0: 0, x1: 503, y0: 0, y1: 1166, h: 870 }, 380, 1.12, 0);
    const az = (azView = 0.62), d = p.distanceTo(t);
    p.set(t.x + d * Math.sin(1.12) * Math.sin(az), t.y + d * Math.cos(1.12), t.z + d * Math.sin(1.12) * Math.cos(az));
    return [...centre(t, p, corners(0, 870)), 0];
  }
  // from outside, and over a floor, the camera looked at the middle of the plan and what is near it fell
  // past the bottom edge (the garage, the porch): move camera and target together so the box of what is
  // looked at sits in the middle, a little high, leaving room under it for a line of text over the canvas
  const corners = (z0, z1) => {
    const b = [];
    for (const x of [0, 503]) for (const y of [0, 1166]) for (const h of [z0, z1]) b.push(new THREE.Vector3(X(x), M(h), Z(y)));
    return b;
  };
  const probe = new THREE.PerspectiveCamera();
  function centre(t, p, pts, high = 0.05) {
    probe.fov = camera.fov;
    probe.aspect = camera.aspect;
    probe.updateProjectionMatrix();
    probe.up.copy(camera.up);
    probe.position.copy(p);
    probe.lookAt(t);
    probe.updateMatrixWorld();
    let x0 = Infinity, x1 = -Infinity, y0 = Infinity, y1 = -Infinity;
    for (const v of pts) {
      const q = v.clone().project(probe);
      x0 = Math.min(x0, q.x); x1 = Math.max(x1, q.x); y0 = Math.min(y0, q.y); y1 = Math.max(y1, q.y);
    }
    const half = p.distanceTo(t) * Math.tan(THREE.MathUtils.degToRad(probe.fov) / 2);
    const right = new THREE.Vector3(1, 0, 0).applyQuaternion(probe.quaternion);
    const up = new THREE.Vector3(0, 1, 0).applyQuaternion(probe.quaternion);
    const shift = right.multiplyScalar(((x0 + x1) / 2) * half * probe.aspect).add(up.multiplyScalar(((y0 + y1) / 2 - high) * half));
    return [t.clone().add(shift), p.clone().add(shift)];
  }
  // from outside and over a floor the lawn runs past the bottom edge and ended there with a straight cut:
  // fade that edge into the page; in a room and in the whole house it is not cut, so the canvas goes back
  // to plain once the camera is there
  const fades = (mode) => mode === 'out' || mode === 'floor';
  // how much the bottom edge fades into the page, 0..1; during a move it follows the camera. With an inset the edge is
  // the top of the page's content, and the picture under it is not shown
  let maskNow = -1, maskInset = -1, mask0 = 0, mask1 = 0;
  function setMask(v) {
    if (Math.abs(v - maskNow) < 0.002 && Math.abs(insetNow - maskInset) < 0.25) return;
    maskNow = v;
    maskInset = insetNow;
    const h = canvas.clientHeight;
    let m = '';
    if (insetNow >= 0.25 && h) {
      const end = Math.max(0, h - insetNow);
      m = `linear-gradient(to bottom, #000 ${(end * 0.76).toFixed(1)}px, rgba(0, 0, 0, ${(1 - v).toFixed(3)}) ${end.toFixed(1)}px, transparent ${end.toFixed(1)}px)`;
    } else if (v >= 0.002) m = `linear-gradient(to bottom, #000 76%, rgba(0, 0, 0, ${(1 - v).toFixed(3)}) 100%)`;
    canvas.style.maskImage = m;
    canvas.style.webkitMaskImage = m;
  }
  // the inset drawn now (it moves from inset0 to inset1 with the camera): the camera frames the part of the canvas above
  // it, and its picture goes on below, under the page's content
  let insetNow = 0, inset0 = 0, inset1 = 0;
  const insetFor = (i) => Math.max(0, Math.min(i, canvas.clientHeight * 0.8));
  function applyInset(i) {
    const w = canvas.clientWidth, h = canvas.clientHeight;
    if (!w || !h) return;
    insetNow = insetFor(i);
    const hv = h - insetNow;
    camera.aspect = w / hv;
    if (insetNow >= 0.25) camera.setViewOffset(w, hv, 0, 0, w, h);
    else camera.clearViewOffset();
    camera.updateProjectionMatrix();
    setMask(Math.max(0, maskNow));
  }
  function applyVisibility() {
    for (const ob of tagged) ob.visible = visibleFor(ob);
    paintRooms();
  }
  // the height of a cut that leaves its floor whole (just over everything on it) or hidden (under it, with room to
  // spare: while a floor is rebuilt the names and lamps under it go out as its cut climbs there, before its slab shows);
  // over the roof more room, so that its flat top is uncovered by the leaning edge and not in the last frames
  const hiOf = (key) => SPAN[key][1] + (key === 3 ? 0.4 : 0.05), loOf = (key) => SPAN[key][0] - 0.35;
  // where a floor's cut is at moment k of the move (0..1): height, lean, and how far along its own part of the move
  function cutPose(c, k) {
    const span = c.s1 - c.s0;
    const q = span > 1e-6 ? THREE.MathUtils.clamp((k - c.s0) / span, 0, 1) : k >= c.s1 ? 1 : 0;
    return [c.from + (c.to - c.from) * q, c.a0 * (1 - q) + CUT_TILT * Math.sin(Math.PI * q), q];
  }
  function stepCuts(k) {
    for (const key of CUT_KEYS) {
      const c = mv.cuts[key];
      if (!c) continue;
      const [h, a, q] = cutPose(c, k);
      cutH[key] = h;
      cutA[key] = a;
      c.p = q;
      // floors side by side are lowered to the ground, and their cut with them
      setCut(CUTS[key], h + (key >= 0 && key <= 2 ? layU(key)[1] * ex : 0), a);
    }
  }
  // when, during the move, the slab of floor K is first and last drawn, and when its walls stand 1.5 m high
  function timings(cuts) {
    const T = {};
    for (const key of [0, 1, 2, 3]) {
      const c = cuts[key];
      if (!c) continue;
      const slab = key <= 2 ? M(LEVELS[key].z - 30) : M(840), tall = key <= 2 ? M(LEVELS[key].z + 150) : Infinity;
      const t = { slabIn: 1, slabOut: 0, up: 1, down: 1 };
      let seenIn = false, seenUp = false, seenDown = false;
      for (let i = 0; i <= 200; i++) {
        const k = i / 200, [h, a] = cutPose(c, k);
        if (h + Math.abs(Math.tan(a)) * CUT_HALF > slab - 0.02) {
          if (!seenIn) { t.slabIn = k; seenIn = true; }
          t.slabOut = Math.min(1, k + 0.005);
        }
        if (h >= tall && !seenUp) { t.up = k; seenUp = true; }
        if (h < tall && !seenDown) { t.down = k; seenDown = true; }
      }
      T[key] = t;
    }
    return T;
  }
  // a thing that changes during a move does it in its own part [ka, kb] of it
  const along = (k, ka, kb) => (kb - ka > 1e-3 ? smooth01((k - ka) / (kb - ka)) : k >= kb ? 1 : 0);
  // a wall group of a floor being cut away stays as it is; one rebuilt from nothing is at once as it will be seen
  function wallWay(u, cuts) {
    let way = 'k';
    for (const key of [u.lvl >= 0 && u.lvl <= 3 ? u.lvl : null, u.site ? 'site' : null]) {
      const c = key === null ? null : cuts[key];
      if (!c) continue;
      if (c.to < c.from) return 'keep';
      if (c.from <= loOf(key) + 1e-3) way = 'now';
    }
    return way;
  }
  const visibleEnd = (u) => (!(u.lvl >= 0 && u.lvl <= 3) || restLv(u.lvl)) && (!u.site || restLv('site'));
  function go(animate) {
    // everything starts from what is drawn now, also in the middle of a move: the cuts where they are, the camera, the
    // walls, lamps, names, outline and edge as they are seen; the first frame of the move is the last one before it
    const hNow = {}, aNow = {};
    for (const key of CUT_KEYS) {
      const c = mv && mv.cuts[key];
      if (c) [hNow[key], aNow[key]] = cutPose(c, tweenK);
      else { hNow[key] = lv[key] ? hiOf(key) : loOf(key); aNow[key] = 0; }
    }
    // the new view is framed in the part of the canvas that the page's content leaves free when the move ends...
    inset0 = insetNow;
    inset1 = insetFor(o.inset);
    applyInset(inset1);
    resolveView();
    const [t, p, e] = viewPose();
    if (animate && !reduced) {
      // ...while the frames until then still start from the inset drawn now
      applyInset(inset0);
      // the floors that change are cut away from the top or rebuilt from the bottom, one after the other, each in its
      // part of the move; the garden during the whole move
      const cuts = {};
      for (const key of CUT_KEYS) {
        const to = restLv(key) ? hiOf(key) : loOf(key);
        if (Math.abs(to - hNow[key]) > 1e-3) cuts[key] = { from: hNow[key], to, a0: aNow[key], s0: 0, s1: 1, p: 0 };
      }
      const fl = [0, 1, 2, 3].filter((key) => cuts[key]);
      const order = [...fl.filter((key) => cuts[key].to < cuts[key].from).reverse(), ...fl.filter((key) => cuts[key].to > cuts[key].from)];
      const total = order.reduce((sum, key) => sum + Math.abs(cuts[key].to - cuts[key].from), 0);
      let acc = 0;
      for (const key of order) {
        cuts[key].s0 = acc / total;
        acc += Math.abs(cuts[key].to - cuts[key].from);
        cuts[key].s1 = acc / total;
      }
      mv = { cuts };
      for (const key of CUT_KEYS) {
        lv[key] = Boolean(cuts[key]) || restLv(key);
        if (!cuts[key]) parkCut(CUTS[key]);
      }
      const T = timings(cuts);
      const rebuilt = (key) => Boolean(cuts[key]) && cuts[key].to > cuts[key].from;
      const cutAway = (key) => Boolean(cuts[key]) && cuts[key].to < cuts[key].from;
      // walls see-through as they will be seen from where the camera goes
      for (const g of groups) {
        const u = g.userData;
        u.f0 = u.fade;
        u.f1 = fadeTarget(g, p, e, visibleEnd(u));
        u.fw = wallWay(u, cuts);
      }
      // a lamp goes out before the floor above shows its slab and comes on once that slab is gone (its light would
      // pass through it)
      for (const id in LP) {
        const s = LP[id], f = s.f;
        s.b1 = lampBase(f);
        s.b0 = s.base === undefined ? s.b1 : s.base;
        s.ka = s.b1 > s.b0 && cutAway(f + 1) ? T[f + 1].slabOut : 0;
        s.kb = s.b1 < s.b0 && rebuilt(f + 1) ? T[f + 1].slabIn : 1;
      }
      // the names too, and they also leave before their own floor is cut and arrive once its walls stand: drawn over
      // everything, they would float over the floor above or over nothing
      for (const id in RM) {
        const x = RM[id], f = x.r.f;
        x.lb = labelBase(f);
        x.op0 = x.label ? x.label.material.opacity : 0;
        x.op1 = labelRest(f, x.lb, e, restLv);
        x.ka = 0;
        x.kb = 1;
        if (x.op1 < x.op0) x.kb = Math.min(0.6, rebuilt(f + 1) ? T[f + 1].slabIn : 1, cutAway(f) ? T[f].down : 1);
        else if (x.op1 > x.op0) x.ka = Math.max(0.4, cutAway(f + 1) ? T[f + 1].slabOut : 0, rebuilt(f) ? T[f].up : 0);
        x.ol0 = x.outline.material.opacity;
        x.ol1 = id === st.select ? 1 : 0;
      }
      mask0 = Math.max(0, maskNow);
      mask1 = fades(st.mode) ? 1 : 0;
      // the camera flies along an arc around what it looks at: it turns and comes closer together, without jerks
      const sA = new THREE.Spherical().setFromVector3(camera.position.clone().sub(controls.target));
      const sB = new THREE.Spherical().setFromVector3(p.clone().sub(t));
      const dTh = Math.atan2(Math.sin(sB.theta - sA.theta), Math.cos(sB.theta - sA.theta)); // the short way round
      // a move already running is not stopped dead: the new one takes over from it gently (see the loop)
      const prev = tween && tween.at !== null && tween.el < tween.ms ? { ...tween, prev: null } : null;
      // from still it starts on its first drawn frame (el = time already moved, at = last frame), not when asked: on a
      // phone the app rebuilds its page in that moment and the move would show up half done; taking over a running
      // move it keeps that move's clock, so no frame stands still
      tween = { el: 0, at: prev ? prev.at : null, ms: 1200, fT: controls.target.clone(), tT: t, sA, sB, dTh, fE: ex, tE: e, prev };
      tweenK = 0;
    } else {
      tween = null;
      tweenK = 0;
      mv = null;
      for (const key of CUT_KEYS) {
        lv[key] = restLv(key);
        parkCut(CUTS[key]);
      }
      controls.target.copy(t);
      camera.position.copy(p);
      ex = e;
      for (const g of groups) g.userData.fade = fadeTarget(g, p, e, visibleEnd(g.userData));
      for (const id in LP) LP[id].base = lampBase(LP[id].f);
      for (const id in RM) {
        RM[id].lb = labelBase(RM[id].r.f);
        RM[id].outline.material.opacity = id === st.select ? 1 : 0;
      }
      setMask(fades(st.mode) ? 1 : 0);
    }
    applyVisibility();
    wake(400);
  }
  // the move has arrived: the cuts park, what they took away is hidden
  function endMove() {
    mv = null;
    for (const key of CUT_KEYS) {
      lv[key] = restLv(key);
      parkCut(CUTS[key]);
    }
    applyVisibility();
    setMask(mask1);
  }
  // after the first frame: get the materials of what is hidden now (other floors, the roof) ready in the background,
  // so the first move to another view has nothing to build
  function precompile() {
    if (!alive || typeof renderer.compileAsync !== 'function') return;
    const hidden = tagged.filter((ob) => !ob.visible);
    for (const ob of hidden) ob.visible = true;
    const ready = renderer.compileAsync(scene, camera);
    for (const ob of hidden) ob.visible = visibleFor(ob);
    // their shadows have shaders of their own: draw them once off screen, into a single pixel
    ready.then(() => {
      if (!alive || tween) return;
      const rt = new THREE.WebGLRenderTarget(1, 1);
      for (const ob of hidden) ob.visible = true;
      renderer.setRenderTarget(rt);
      renderer.render(scene, camera);
      renderer.setRenderTarget(null);
      for (const ob of hidden) ob.visible = visibleFor(ob);
      rt.dispose();
    }).catch(() => {});
  }

  // see-through walls between the camera and what is looked at
  const focusPt = () => {
    if (st.room) { const b = PLACES[st.room] ? PLACES[st.room].bb : BB[st.room]; return { x: (b.x0 + b.x1) / 2, y: (b.y0 + b.y1) / 2, bb: b }; }
    return { x: 251.5, y: 560, bb: { x0: 0, x1: 503, y0: 0, y1: 1166 } };
  };
  function segHitsRect(ax, ay, bx, by, Rc) {
    let t0 = 0, t1 = 1;
    const dx = bx - ax, dy = by - ay;
    for (const [p, q] of [[-dx, ax - Rc.x0], [dx, Rc.x1 - ax], [-dy, ay - Rc.y0], [dy, Rc.y1 - ay]]) {
      if (Math.abs(p) < 1e-9) { if (q < 0) return false; continue; }
      const t = q / p;
      if (p < 0) { if (t > t1) return false; if (t > t0) t0 = t; } else { if (t < t0) return false; if (t < t1) t1 = t; }
    }
    return true;
  }
  // how see-through a wall group should be with the camera at cam (exv: how far the floors are side by side)
  function fadeTarget(g, cam, exv, vis) {
    if (!vis) return 1;
    const u = g.userData;
    const camX = (cam.x - layU(u.lvl)[0] * exv) * 100 + CX, camY = cam.z * 100 + CY;
    if (st.mode === 'all' && u.outer) {
      const Rc = u.rect;
      const m = Rc.alongX ? (Rc.y0 + Rc.y1) / 2 : (Rc.x0 + Rc.x1) / 2;
      if (Rc.alongX ? (camY - m) * (583 - m) < 0 : (camX - m) * (251.5 - m) < 0) return 0.12;
    }
    if (st.floor !== null && u.lvl === st.floor) {
      const F = focusPt(), Rc = u.rect, bb = F.bb;
      const hit = segHitsRect(camX, camY, F.x, F.y, { x0: Rc.x0 - 3, x1: Rc.x1 + 3, y0: Rc.y0 - 3, y1: Rc.y1 + 3 });
      let across = false;
      if (Rc.alongX) { const m = (Rc.y0 + Rc.y1) / 2; across = (camY - m) * (F.y - m) < 0 && Rc.x1 > bb.x0 - 60 && Rc.x0 < bb.x1 + 60; }
      else { const m = (Rc.x0 + Rc.x1) / 2; across = (camX - m) * (F.x - m) < 0 && Rc.y1 > bb.y0 - 60 && Rc.y0 < bb.y1 + 60; }
      if (hit || across) return 0.12;
    }
    return 1;
  }
  function updateFades() {
    let moving = false;
    for (const g of groups) {
      const u = g.userData;
      if (tween && u.f1 !== undefined) {
        // during a move from how it looked to how it will look from where the camera goes
        u.fade = u.f0 + (u.f1 - u.f0) * (u.fw === 'keep' ? 0 : u.fw === 'now' ? 1 : tweenK);
      } else {
        const target = fadeTarget(g, camera.position, ex, g.visible);
        if (Math.abs(u.fade - target) < 0.004) u.fade = target; else { u.fade += (target - u.fade) * (reduced ? 1 : 0.2); moving = true; }
      }
      for (const m of u.mats) {
        m.opacity = m.userData.base * u.fade;
        m.depthWrite = u.fade > 0.98 && m.userData.base === 1;
      }
    }
    return moving;
  }

  // ---------------------------------------------------------------- theme
  function applyTheme() {
    const t = th();
    scene.background = new THREE.Color(o.bg || t.bg);
    groundMat.color.set(o.ground || o.bg || t.bg);
    shadowMat.opacity = t.shadow;
    hemi.color.set(t.sky);
    hemi.groundColor.set(t.earth);
    hemi.intensity = t.hemi;
    scene.environmentIntensity = t.env;
    renderer.toneMappingExposure = t.exp;
    sun.color.set(t.sunCol);
    sun.intensity = t.sun;
    for (const id in RM) RM[id].outline.material.color.set(o.accent || t.ink);
    makeLabels();
  }

  // ---------------------------------------------------------------- picking
  const ray = new THREE.Raycaster();
  const ndc = new THREE.Vector2();
  const shown = (ob) => { for (let p = ob; p; p = p.parent) if (!p.visible) return false; return true; };
  function pickAt(ev) {
    const b = canvas.getBoundingClientRect();
    if (!b.width || !b.height) return null;
    // under the page's content there is no house to touch
    if (ev.clientY - b.top > b.height * (1 - insetNow / (canvas.clientHeight || 1))) return null;
    ndc.set(((ev.clientX - b.left) / b.width) * 2 - 1, -((ev.clientY - b.top) / b.height) * 2 + 1);
    ray.setFromCamera(ndc, camera);
    if (st.mode === 'out') {
      const hit = ray.intersectObjects([...solids, ...pickGlass], false).find((h) => shown(h.object));
      return hit && hit.object.userData.room ? hit.object.userData.room : null;
    }
    const hit = ray.intersectObjects(floors, false).find((h) => shown(h.object));
    return hit ? hit.object.userData.room : null;
  }
  let down = null, picked = null;
  const onDown = (e) => { down = { x: e.clientX, y: e.clientY, t: performance.now() }; wake(300); };
  const onUp = (e) => {
    const tap = down && Math.hypot(e.clientX - down.x, e.clientY - down.y) < 6 && performance.now() - down.t < 700;
    down = null;
    picked = null;
    if (!tap) return;
    const id = pickAt(e);
    if (!id) return;
    picked = { id, t: performance.now() };
    canvas.dataset.pick = id;
    canvas.dataset.pickAt = String(Date.now());
    canvas.dispatchEvent(new CustomEvent('casa3d:pick', { bubbles: true, composed: true, detail: { room: id } }));
  };
  const onClick = (e) => { e.casaRoom = picked && performance.now() - picked.t < 800 ? picked.id : null; };
  const onMove = (e) => {
    if (e.pointerType !== 'mouse' || down || st.mode === 'out') return;
    const id = pickAt(e);
    if (id === hover) return;
    hover = id;
    canvas.style.cursor = id ? 'pointer' : '';
    paintRooms();
    wake(60);
  };
  const onLeave = () => {
    if (!hover) return;
    hover = null;
    canvas.style.cursor = '';
    paintRooms();
    wake(60);
  };
  canvas.addEventListener('pointerdown', onDown);
  canvas.addEventListener('pointerup', onUp);
  canvas.addEventListener('click', onClick, true);
  canvas.addEventListener('pointermove', onMove);
  canvas.addEventListener('pointerleave', onLeave);
  controls.addEventListener('change', () => wake(250));
  controls.addEventListener('start', () => { userMoved = true; wake(300); });

  // ---------------------------------------------------------------- size and frames (drawn only while something moves)
  // pixels as on screen, page zoom and scaled canvases included, plus half again so thin parts stay smooth
  let pr = 0;
  function fitPixels(force) {
    const w = canvas.clientWidth, h = canvas.clientHeight;
    if (!w || !h) return false;
    const b = canvas.getBoundingClientRect();
    const zoom = b.width > 1 ? b.width / w : 1;
    const want = Math.max(0.75, Math.min(touch ? 2 : 3, (window.devicePixelRatio || 1) * zoom * 1.5, Math.sqrt(2.6e6 / (w * h))));
    if (!force && Math.abs(want - pr) < pr * 0.12) return false;
    pr = want;
    renderer.setPixelRatio(pr);
    renderer.setSize(w, h, false);
    return true;
  }
  const check = () => { if (alive && fitPixels(false)) wake(60); };
  function resize() {
    const w = canvas.clientWidth, h = canvas.clientHeight;
    if (!w || !h) return;
    fitPixels(true);
    applyInset(tween ? insetNow : o.inset);
    if (!userMoved && !tween) go(false);
    // a new size empties the canvas: draw it again now, before the page is painted, so no frame shows it empty
    if (firstShown) renderer.render(scene, camera);
    wake(60);
  }
  const ro = typeof ResizeObserver === 'function' ? new ResizeObserver(resize) : null;
  if (ro) ro.observe(canvas);

  function wake(ms = 300) {
    until = Math.max(until, performance.now() + ms);
    if (!raf && alive) raf = requestAnimationFrame(loop);
  }
  function loop(now) {
    raf = 0;
    if (!alive) return;
    let busy = false;
    if (tween) {
      // at most 50 ms per frame: a slow frame slows the move down instead of making the house jump ahead
      tween.el += tween.at === null ? 0 : Math.min(now - tween.at, 50);
      tween.at = now;
      const k = ease(Math.min(1, tween.el / tween.ms));
      tweenK = k;
      ex = poseAt(tween, k, controls.target, camera.position);
      const pv = tween.prev;
      if (pv) {
        // started in the middle of another move: for a while the camera goes on as that move would have gone, and
        // turns into the new one; it keeps the speed it had instead of stopping and starting again
        const w = smooth01(tween.el / (tween.ms * 0.4));
        if (w >= 1) tween.prev = null;
        else {
          const e0 = poseAt(pv, ease(Math.min(1, (pv.el + tween.el) / pv.ms)), tmpT, tmpP);
          tmpP.sub(tmpT);
          camera.position.sub(controls.target).lerp(tmpP, 1 - w);
          controls.target.lerp(tmpT, 1 - w);
          camera.position.add(controls.target);
          ex = e0 + (ex - e0) * w;
        }
      }
      if (mv) stepCuts(k);
      // the free part of the canvas grows or shrinks on the camera's clock
      if (inset0 !== inset1) applyInset(k >= 1 ? inset1 : inset0 + (inset1 - inset0) * k);
      setMask(mask0 + (mask1 - mask0) * k);
      if (k >= 1) { tween = null; tweenK = 0; endMove(); }
      busy = true;
    }
    for (const ob of tagged) {
      const [dx, dz] = layU(ob.userData.lvl);
      ob.position.set(dx * ex, dz * ex, 0);
      ob.visible = visibleFor(ob);
    }
    controls.update();
    if (updateFades()) busy = true;
    if (stepLamps()) busy = true;
    if (placeLabels()) busy = true;
    if (stepOutlines()) busy = true;
    renderer.render(scene, camera);
    if (!firstShown) {
      // the house appears with its first frame, not as an empty box while it is being built
      firstShown = true;
      canvas.style.transition = reduced ? '' : 'opacity 0.35s ease';
      canvas.style.opacity = '1';
      setTimeout(precompile, 0);
    }
    if ((busy || now < until) && !raf) raf = requestAnimationFrame(loop);
  }

  // ---------------------------------------------------------------- attributes in, first frame
  function sync() {
    const n = readOpts(canvas);
    const viewChanged = n.view !== o.view || n.floor !== o.floor || n.room !== o.room || n.fit !== o.fit || n.inset !== o.inset;
    const selectChanged = n.select !== o.select;
    const themeChanged = n.dark !== o.dark || n.bg !== o.bg || n.ground !== o.ground || n.accent !== o.accent;
    o = n;
    controls.enabled = o.controls;
    controls.enableZoom = o.zoom === 'pinch' ? touch : o.zoom;
    placeTree();
    for (const id of o.rooms) lamp(id);
    setLit(o.lit);
    if (themeChanged) applyTheme();
    if (viewChanged) { if (userMoved && !PLACES[st.room]) azView = null; userMoved = false; go(true); } else if (selectChanged) { resolveView(); applyVisibility(); }
    wake(300);
  }

  controls.enabled = o.controls;
  controls.enableZoom = o.zoom === 'pinch' ? touch : o.zoom;
  placeTree();
  for (const id of o.rooms) lamp(id);
  setLit(o.lit);
  for (const id in LP) LP[id].cur = LP[id].level;
  camera.position.set(Math.sin(0.62), 0.5, Math.cos(0.62));
  applyTheme();
  resize();
  go(false);
  if (document.fonts && document.fonts.load) {
    Promise.race([document.fonts.load('600 72px Barlow'), new Promise((r) => setTimeout(r, 3000))]).then(() => {
      if (alive && document.fonts.check('600 72px Barlow')) { makeLabels(); wake(60); }
    }).catch(() => {});
  }

  function dispose() {
    alive = false;
    if (raf) cancelAnimationFrame(raf);
    if (ro) ro.disconnect();
    canvas.removeEventListener('pointerdown', onDown);
    canvas.removeEventListener('pointerup', onUp);
    canvas.removeEventListener('click', onClick, true);
    canvas.removeEventListener('pointermove', onMove);
    canvas.removeEventListener('pointerleave', onLeave);
    controls.dispose();
    scene.traverse((ob) => {
      if (ob.geometry) ob.geometry.dispose();
      const mm = ob.material;
      if (mm) for (const m of Array.isArray(mm) ? mm : [mm]) { if (m.map) m.map.dispose(); m.dispose(); }
    });
    if (tree) for (const t of tree.textures) t.dispose();
    for (const t of Object.values(surfs)) t.dispose();
    envTex.dispose();
    renderer.dispose();
    try { renderer.forceContextLoss(); } catch (e) { /* already gone */ }
  }

  return { canvas, sync, check, dispose, debug: { tree: () => tree, st, LP, camera, controls, scene, wake, renderer, frames: () => renderer.info.render.frame,
    cuts: () => ({ mv, lv: { ...lv }, cutH: { ...cutH }, mask: maskNow }) } };
}

// ---------------------------------------------------------------- every <canvas data-casa3d> of the page, shadow roots included
const live = new Set();
const OBS = { childList: true, subtree: true, attributes: true, attributeFilter: ATTRS };
const observed = new WeakSet();
const pending = new WeakSet();
let scanTimer = 0;
// a canvas found on the page waits for the next paint: the page around it (the app's cards and lights) shows first
function queue(c) {
  if (c.__casa3d || pending.has(c)) return;
  pending.add(c);
  requestAnimationFrame(() => setTimeout(() => { pending.delete(c); if (c.isConnected) attach(c); }, 0));
}
function attach(c) {
  if (!c || c.__casa3d) return c ? c.__casa3d : null;
  const inst = create(c);
  if (!inst) return null;
  c.__casa3d = inst;
  live.add(inst);
  return inst;
}
function roots() {
  const out = [document];
  const walk = (root) => { for (const el of root.querySelectorAll('*')) if (el.shadowRoot) { out.push(el.shadowRoot); walk(el.shadowRoot); } };
  walk(document);
  return out;
}
function scan() {
  scanTimer = 0;
  for (const inst of [...live]) {
    if (!inst.canvas.isConnected) { inst.dispose(); live.delete(inst); delete inst.canvas.__casa3d; }
  }
  for (const root of roots()) {
    if (!observed.has(root)) { observed.add(root); mo.observe(root, OBS); }
    for (const c of root.querySelectorAll('canvas[data-casa3d]')) queue(c);
  }
}
const later = () => { if (!scanTimer) scanTimer = setTimeout(scan, 0); };
const mo = new MutationObserver((recs) => {
  const touched = new Set();
  let structural = false;
  for (const r of recs) {
    if (r.type === 'attributes') { if (r.target.__casa3d) touched.add(r.target.__casa3d); } else structural = true;
  }
  for (const inst of touched) inst.sync();
  if (structural) later();
});
if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', scan); else scan();
setInterval(scan, 2000);
// a zoom of the page or of a scaled canvas changes no size the observers see
setInterval(() => { for (const inst of live) inst.check(); }, 500);

window.Casa3D = {
  attach,
  scan,
  rooms: ROOMS.map((r) => ({ id: r.id, name: r.name, floor: r.f, out: Boolean(r.out) })),
  levels: LEVELS.map((l) => l.name),
  live: () => [...live],
  version: '1.0.0',
};
