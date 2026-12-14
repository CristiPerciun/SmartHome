import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { LEVELS, WALLS, EXT, SLABS, CORNER, STAIRS, OUT_STAIR, RAILS, PARETE, ROOMS, FURNITURE, area, fmt, heightText } from './data.js';
import PARETE_DATA from './parete.json';

const CX = 251.5, CY = 491;
const M = (v) => v / 100, X = (x) => (x - CX) / 100, Z = (y) => (y - CY) / 100;
const COL = {
  wall: 0xf3f0ea, cut: 0x3b3f45, slab: 0xe6e0d6, roof: 0xc9c2b6, frame: 0x5b3b28, sill: 0xd8d3ca, glass: 0x9cc6da,
  garage: 0xa4acb3, groove: 0x8c949b, door: 0xc8b496, tread: 0xcfa977, stairSide: 0xe8e2d8,
  raw: 0xc9c5bd, tile: 0xc4d2d5, kitchen: 0xdad2c2, wood: 0xdcc39b, out: 0xd6ab8c,
  garden: 0xb7c79f, ground: 0xe4e0d8, drive: 0xd0cdc6, edge: 0x8d877d, pen: 0xd7261e,
};
const $ = (id) => document.getElementById(id);
const reduced = matchMedia('(prefers-reduced-motion: reduce)').matches;

// ---------------------------------------------------------------- geometry helpers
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
function merge(geos) {
  return mergeGeometries(geos.map((g) => {
    const h = g.index ? g.toNonIndexed() : g;
    if (h.attributes.uv) h.deleteAttribute('uv');
    return h;
  }), false);
}
const edgesOf = (geos) => mergeGeometries(geos.map((g) => new THREE.EdgesGeometry(g, 25)), false);
const std = (o) => new THREE.MeshStandardMaterial({ roughness: 0.9, metalness: 0, ...o });

// ---------------------------------------------------------------- scene
const stage = $('stage');
const canvas = $('c');
let renderer;
try {
  renderer = new THREE.WebGLRenderer({ canvas, antialias: true });
} catch (e) {
  $('loading').textContent = 'Questo browser non riesce a mostrare il modello 3D. Le stanze e le misure restano nell\'elenco.';
  throw e;
}
renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
const scene = new THREE.Scene();
const camera = new THREE.PerspectiveCamera(40, 1, 0.1, 400);
const controls = new OrbitControls(camera, canvas);
controls.enableDamping = true;
controls.dampingFactor = 0.08;
controls.maxPolarAngle = 1.48;
controls.minDistance = 2;
controls.maxDistance = 60;
controls.screenSpacePanning = true;

scene.add(new THREE.HemisphereLight(0xffffff, 0xb8aa92, 1.35));
scene.add(new THREE.AmbientLight(0xffffff, 0.25));
const sun = new THREE.DirectionalLight(0xfff4e6, 1.8);
sun.position.set(9, 16, 11);
sun.castShadow = true;
sun.shadow.mapSize.set(2048, 2048);
Object.assign(sun.shadow.camera, { left: -13, right: 13, top: 13, bottom: -13, near: 1, far: 60 });
sun.shadow.bias = -0.0004;
sun.shadow.normalBias = 0.02;
scene.add(sun);

const tagged = [];   // everything that belongs to a floor (hidden above the floor being looked at)
const groups = [];   // wall groups that can turn see-through
function tag(obj, lvl, site = false) { obj.userData.lvl = lvl; obj.userData.site = site; tagged.push(obj); scene.add(obj); return obj; }

function wallGroup(lvl, rect, parts, site = false) {
  const g = new THREE.Group();
  g.userData = { rect, fade: 1, target: 1, mats: [], outer: rect.x0 <= 0 || rect.x1 >= 503 || rect.y0 <= 0 || rect.y1 >= 982 };
  const add = (geos, mat, shadow = true) => {
    if (!geos || !geos.length) return;
    const mesh = new THREE.Mesh(merge(geos), mat);
    mesh.castShadow = shadow;
    mesh.receiveShadow = true;
    mat.transparent = true;
    mat.userData.base = mat.opacity;
    g.userData.mats.push(mat);
    g.add(mesh);
  };
  add(parts.solid, std({ vertexColors: true }));
  add(parts.frame, std({ color: COL.frame, roughness: 0.6 }));
  add(parts.sill, std({ color: COL.sill, roughness: 0.5 }));
  add(parts.door, std({ color: COL.door, roughness: 0.7 }));
  add(parts.garage, std({ color: COL.garage, roughness: 0.7 }));
  add(parts.groove, std({ color: COL.groove, roughness: 0.7 }), false);
  add(parts.glass, std({ color: COL.glass, opacity: 0.3, roughness: 0.1, depthWrite: false }), false);
  if (parts.edges && parts.edges.length) {
    const lm = new THREE.LineBasicMaterial({ color: COL.edge, transparent: true, opacity: 0.45 });
    lm.userData.base = 0.45;
    g.userData.mats.push(lm);
    g.add(new THREE.LineSegments(edgesOf(parts.edges), lm));
  }
  groups.push(g);
  return tag(g, lvl, site);
}

// walls with their windows and doors
for (const w of WALLS) {
  const L = LEVELS[w.f];
  const z0 = L.z, z1 = L.z + L.h;
  const alongX = w.x1 - w.x0 >= w.y1 - w.y0;
  const [a0, a1] = alongX ? [w.x0, w.x1] : [w.y0, w.y1];
  const [t0, t1] = alongX ? [w.y0, w.y1] : [w.x0, w.x1];
  const R = (a, b, t, u, za, zb) => (alongX ? box(a, b, t, u, za, zb) : box(t, u, a, b, za, zb));
  const P = { solid: [], frame: [], sill: [], door: [], garage: [], groove: [], glass: [], edges: [] };
  const solid = (a, b, za, zb) => {
    const g = R(a, b, t0, t1, za, zb);
    P.edges.push(g.clone());
    P.solid.push(paint(g, COL.wall, COL.wall, M(z1)));
  };
  let cur = a0;
  for (const o of [...w.ops].sort((p, q) => p.a - q.a)) {
    if (o.a > cur + 0.01) solid(cur, o.a, z0, z1);
    if (o.z0 > 0.01) solid(o.a, o.b, z0, z0 + o.z0);
    if (z0 + o.z1 < z1 - 0.01) solid(o.a, o.b, z0 + o.z1, z1);
    cur = o.b;
    const oz0 = z0 + o.z0, oz1 = z0 + o.z1, tm = (t0 + t1) / 2, fb = 5;
    if (o.k === 'win' || o.k === 'fwin') {
      const ft0 = tm - 3, ft1 = tm + 3, bot = o.k === 'fwin' ? 3 : fb;
      P.frame.push(R(o.a, o.a + fb, ft0, ft1, oz0, oz1), R(o.b - fb, o.b, ft0, ft1, oz0, oz1),
        R(o.a, o.b, ft0, ft1, oz1 - fb, oz1), R(o.a, o.b, ft0, ft1, oz0, oz0 + bot));
      if (o.b - o.a >= 100) P.frame.push(R((o.a + o.b) / 2 - 2.5, (o.a + o.b) / 2 + 2.5, ft0, ft1, oz0, oz1));
      P.glass.push(R(o.a + fb, o.b - fb, tm - 0.6, tm + 0.6, oz0 + bot, oz1 - fb));
      if (o.k === 'win') P.sill.push(R(o.a - 3, o.b + 3, t0 - 3, t1 + 3, oz0 - 3, oz0));
    } else if (o.k === 'door') {
      P.door.push(R(o.a, o.a + 4, t0 - 1, t1 + 1, oz0, oz1), R(o.b - 4, o.b, t0 - 1, t1 + 1, oz0, oz1), R(o.a, o.b, t0 - 1, t1 + 1, oz1 - 4, oz1));
    } else if (o.k === 'garage') {
      P.garage.push(R(o.a, o.b, t0 + 4, t0 + 8, oz0, oz1));
      for (let z = oz0 + 43; z < oz1 - 10; z += 43) P.groove.push(R(o.a + 2, o.b - 2, t0 + 3.4, t0 + 4, z - 0.8, z + 0.8));
    }
  }
  if (a1 > cur + 0.01) solid(cur, a1, z0, z1);
  wallGroup(w.f, { x0: w.x0, x1: w.x1, y0: w.y0, y1: w.y1, alongX }, P);
}

// portico and terrace walls, parapets
for (const e of EXT) {
  const g = box(e.x0, e.x1, e.y0, e.y1, e.z0, e.z1);
  wallGroup(e.lvl, { x0: e.x0, x1: e.x1, y0: e.y0, y1: e.y1, alongX: e.x1 - e.x0 >= e.y1 - e.y0 },
    { solid: [paint(g.clone(), COL.wall)], edges: [g] }, Boolean(e.site));
}

// slabs and roof
for (const s of SLABS) {
  const geos = s.r.map(([x0, x1, y0, y1]) => box(x0, x1, y0, y1, s.z0, s.z1));
  const mesh = new THREE.Mesh(merge(geos.map((g) => paint(g.clone(), s.roof ? COL.roof : COL.slab))), std({ vertexColors: true }));
  mesh.castShadow = true;
  mesh.receiveShadow = true;
  const lm = new THREE.LineBasicMaterial({ color: COL.edge, transparent: true, opacity: 0.4 });
  const grp = new THREE.Group();
  grp.add(mesh, new THREE.LineSegments(edgesOf(geos), lm));
  tag(grp, s.lvl);
}

// inner stairs: bottom run, three winders round the corner (piè d'oca), straight flight
const stairMat = std({ vertexColors: true, roughness: 0.75 });
for (const s of STAIRS) {
  const r = s.rise / s.risers;
  const top = (k) => s.z + k * r;
  const low = (k, solidDown) => (solidDown ? s.z : Math.max(s.z, top(k) - r - 14));
  const geos = [];
  let k = 0;
  const [rx0, rx1, rk] = s.run, gw = (rx1 - rx0) / rk;
  for (let i = 0; i < rk; i++) { k++; geos.push(box(rx0 + i * gw, rx0 + (i + 1) * gw, CORNER.y0, CORNER.y1, low(k, true), top(k))); }
  const c = CORNER, w = c.x1 - c.x0;
  const P0 = [c.x0, c.y0], A = [c.x0 + w * Math.tan(Math.PI / 6), c.y1], B = [c.x1, c.y0 + w / Math.tan(Math.PI / 3)];
  for (const poly of [[P0, [c.x0, c.y1], A], [P0, A, [c.x1, c.y1], B], [P0, B, [c.x1, c.y0]]]) {
    k++; geos.push(prism(poly, low(k, s.lvl === 0), top(k)));
  }
  const [ny0, ny1, nk] = s.north, gn = (ny0 - ny1) / nk;
  for (let i = 0; i < nk; i++) { k++; geos.push(box(c.x0, c.x1, ny0 - (i + 1) * gn, ny0 - i * gn, low(k, false), top(k))); }
  const mesh = new THREE.Mesh(merge(geos.map((g) => paint(g, COL.stairSide, COL.tread))), stairMat);
  mesh.castShadow = true;
  mesh.receiveShadow = true;
  tag(mesh, s.lvl);
}

// outer stair from the portico to the garden, with its sloping side walls
{
  const o = OUT_STAIR, r = (o.top - o.bottom) / o.risers, geos = [];
  for (let k = 1; k < o.risers; k++) geos.push(box(o.x0, o.x1, o.y0 + (k - 1) * o.tread, o.y0 + k * o.tread, o.bottom, o.top - k * r));
  const yEnd = o.y0 + (o.risers - 1) * o.tread, zEnd = o.top - (o.risers - 1) * r + 100;
  const sides = [prismYZ([[1156, o.bottom], [yEnd, o.bottom], [yEnd, zEnd], [1156, o.top + 100]], 388, 398),
    prismYZ([[o.y0, o.bottom], [yEnd, o.bottom], [yEnd, zEnd], [o.y0, o.top + 100]], 498, 508)];
  const mesh = new THREE.Mesh(merge([...geos.map((g) => paint(g, COL.stairSide, COL.out)), ...sides.map((g) => paint(g, COL.wall))]), std({ vertexColors: true }));
  mesh.castShadow = true;
  mesh.receiveShadow = true;
  tag(mesh, 1, true);
}

// glass balustrades along the open side of the stair
for (const rl of RAILS) {
  const glass = prismYZ([[rl.y0, rl.z0], [rl.y1, rl.z1], [rl.y1, rl.z1 + rl.h], [rl.y0, rl.z0 + rl.h]], rl.x - 1, rl.x + 1);
  const rail = prismYZ([[rl.y0, rl.z0 + rl.h - 4], [rl.y1, rl.z1 + rl.h - 4], [rl.y1, rl.z1 + rl.h], [rl.y0, rl.z0 + rl.h]], rl.x - 2.5, rl.x + 2.5);
  const grp = new THREE.Group();
  grp.add(new THREE.Mesh(glass, std({ color: COL.glass, transparent: true, opacity: 0.28, roughness: 0.1, depthWrite: false })),
    new THREE.Mesh(rail, std({ color: COL.frame, roughness: 0.6 })));
  tag(grp, rl.lvl);
}

// the wall unit of the bookcase project, in place of the stair glass on the first floor
const pareteMats = {
  wood: std({ vertexColors: true, roughness: 0.8 }),
  line: new THREE.LineBasicMaterial({ color: 0x9c7339, transparent: true, opacity: 0.5 }),
  front: std({ color: 0xdcb977, roughness: 0.75 }),
  panel: std({ color: 0xcfa862, roughness: 0.8 }),
  dark: std({ color: 0x2a2f33, roughness: 0.5 }),
  tv: std({ vertexColors: true, roughness: 0.35, metalness: 0.1 }),
};
const parete = new THREE.Group();
tag(parete, 1);
const pickParete = [];
let pareteKey = 'p4a';
const pbox = (u0, u1, v0, v1, x0, x1) => box(x0, x1, PARETE.y0 + u0, PARETE.y0 + u1, PARETE.z + v0, PARETE.z + v1);
function paintFront(g, side, front) {
  const a = new THREE.Color(side), b = new THREE.Color(front);
  const n = g.attributes.normal, c = new Float32Array(n.count * 3);
  for (let i = 0; i < n.count; i++) { const col = n.getX(i) < -0.5 ? b : a; c[i * 3] = col.r; c[i * 3 + 1] = col.g; c[i * 3 + 2] = col.b; }
  g.setAttribute('color', new THREE.BufferAttribute(c, 3));
  return g;
}
function buildParete(key) {
  pareteKey = key;
  for (const ch of [...parete.children]) { parete.remove(ch); ch.geometry.dispose(); }
  pickParete.length = 0;
  const d = PARETE_DATA[key], F = PARETE.x0, B = PARETE.x1;
  const bGeos = d.boards.map((b) => pbox(b.u0, b.u1, b.v0, b.v1, F, B));
  const [tu0, tv0, tu1, tv1] = d.tv.rect, [su0, sv0, su1, sv1] = d.soundbar;
  parete.add(
    new THREE.Mesh(merge(bGeos.map((g) => paintFront(g.clone(), 0xe8cf9c, 0xd3ae70))), pareteMats.wood),
    new THREE.LineSegments(edgesOf(bGeos), pareteMats.line),
    new THREE.Mesh(merge([...d.doors.map(([u0, v0, u1, v1]) => pbox(u0, u1, v0, v1, F - 2, F)), ...d.drawers.map(([u0, v0, u1, v1]) => pbox(u0, u1, v0, v1, F, F + 2))]), pareteMats.front),
    new THREE.Mesh(merge(d.doors.map(([u0, v0, u1, v1]) => pbox(u0 + 5.5, u1 - 5.5, v0 + 5.5, v1 - 5.5, F - 2.4, F - 2))), pareteMats.panel),
    new THREE.Mesh(merge([...d.drawers.map(([u0, , u1, v1]) => pbox((u0 + u1) / 2 - 8, (u0 + u1) / 2 + 8, v1 - 3, v1 - 0.8, F - 1, F)), pbox(su0, su1, sv0, sv1, F + 3, F + 12)]), pareteMats.dark),
    new THREE.Mesh(merge([paintFront(pbox(tu0, tu1, tv0, tv1, B - 12, B - 6), 0x0b0f11, 0x1a2226)]), pareteMats.tv),
  );
  parete.traverse((o) => { if (o.isMesh) { o.castShadow = true; o.receiveShadow = true; pickParete.push(o); } });
}
buildParete(pareteKey);

// furniture from the photo of the back bedroom and the walk-in closet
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
{
  const furn = new THREE.Group();
  const zf = LEVELS[2].z;
  const FM = { brown: 0x4a3224, carcass: 0x4f3727, oak: 0xc9a173, gap: 0x2b211b, rail: 0xc7cbcf, track: 0xeceae5, white: 0xf2f0ec,
    black: 0x0c0f11, screen: 0x1c2429, pot: 0xb4744d, leaf: 0x5f7f3e, wood: 0x5a3c2a, linen: 0xf3efe6 };
  const byMat = {};
  for (const [type, m, ...a] of FURNITURE) {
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
    const metal = m === 'rail';
    const mesh = new THREE.Mesh(merge(geos), std({ color: FM[m] !== undefined ? FM[m] : m, roughness: metal ? 0.3 : 0.75, metalness: metal ? 0.6 : 0 }));
    mesh.castShadow = true;
    mesh.receiveShadow = true;
    furn.add(mesh);
  }
  tag(furn, 2);
}

// site: ground, drive in front of the garage, raised garden at the back (+1,50)
const groundMat = std({ color: COL.ground, roughness: 1 });
{
  const ground = new THREE.Mesh(box(-1500, 2000, -1600, 2700, -6, -1), groundMat);
  ground.receiveShadow = true;
  const drive = new THREE.Mesh(box(0, 503, -450, 0, -1, 0), std({ color: COL.drive, roughness: 1 }));
  drive.receiveShadow = true;
  const garden = new THREE.Mesh(box(-120, 623, 982, 1700, -1, 150), std({ color: COL.garden, roughness: 1 }));
  garden.receiveShadow = true;
  garden.castShadow = true;
  scene.add(ground);
  tag(drive, -1, true);
  tag(garden, -1, true);
}

// ---------------------------------------------------------------- rooms
const FIN = { raw: COL.raw, tile: COL.tile, kitchen: COL.kitchen, wood: COL.wood, out: COL.out };
const floors = [];
const penMat = new THREE.MeshBasicMaterial({ color: COL.pen });
for (const r of ROOMS) {
  const zf = LEVELS[r.f].z;
  const mat = std({ color: FIN[r.fin], roughness: 0.85, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 });
  const mesh = new THREE.Mesh(prism(r.poly, zf + 0.2, zf + 0.6), mat);
  mesh.receiveShadow = true;
  mesh.userData.room = r;
  // red-pen outline drawn just inside the room edge
  let sa = 0;
  r.poly.forEach(([x1, y1], i) => { const [x2, y2] = r.poly[(i + 1) % r.poly.length]; sa += x1 * y2 - x2 * y1; });
  const ring = r.poly.map(([x1, y1], i) => {
    const [x2, y2] = r.poly[(i + 1) % r.poly.length];
    const L = Math.hypot(x2 - x1, y2 - y1), nx = (sa > 0 ? -1 : 1) * (y2 - y1) / L * 7, ny = (sa > 0 ? 1 : -1) * (x2 - x1) / L * 7;
    return prism([[x1, y1], [x2, y2], [x2 + nx, y2 + ny], [x1 + nx, y1 + ny]], zf + 0.6, zf + 1.6);
  });
  const outline = new THREE.Mesh(merge(ring), penMat);
  outline.visible = false;
  const grp = new THREE.Group();
  grp.add(mesh, outline);
  tag(grp, r.f);
  const xs = r.poly.map((p) => p[0]), ys = r.poly.map((p) => p[1]);
  r.bbox = { x0: Math.min(...xs), x1: Math.max(...xs), y0: Math.min(...ys), y1: Math.max(...ys) };
  r.area = area(r.poly);
  r.mesh = mesh;
  r.outline = outline;
  r.base = new THREE.Color(FIN[r.fin]);
  floors.push(mesh);
}

// ---------------------------------------------------------------- labels
const labels = $('labels');
for (const r of ROOMS) {
  const b = document.createElement('button');
  b.className = 'lab';
  b.type = 'button';
  b.hidden = true;
  const n = document.createElement('span');
  n.textContent = r.name;
  const a = document.createElement('small');
  a.textContent = fmt(r.area) + ' m²';
  b.append(n, a);
  b.addEventListener('click', () => select(r.id));
  labels.append(b);
  r.label = b;
}

const caps = LEVELS.map((L, f) => {
  const b = document.createElement('button');
  b.className = 'lab cap';
  b.type = 'button';
  b.hidden = true;
  const n = document.createElement('span');
  n.textContent = L.name;
  const a = document.createElement('small');
  a.textContent = fmt(ROOMS.filter((r) => r.f === f && !r.out).reduce((t, r) => t + r.area, 0)) + ' m² interni';
  b.append(n, a);
  b.addEventListener('click', () => selectFloor(f));
  labels.append(b);
  return b;
});

// ---------------------------------------------------------------- state, camera moves
// mode: out (house from outside), all (the three floors side by side), floor, room
const state = { mode: 'out', floor: null, room: null, obj: null };
const GAP = 7;
const lay = (l) => (l >= 0 && l <= 2 ? [(l - 1) * GAP, -LEVELS[l].z / 100] : [0, 0]);
let ex = 0;
let tween = null;
const ease = (t) => (t < 0.5 ? 4 * t * t * t : 1 - (-2 * t + 2) ** 3 / 2);
function flyTo(target, pos, explode = 0) {
  tween = { t0: performance.now(), ms: reduced ? 1 : 950, fT: controls.target.clone(), tT: target, fP: camera.position.clone(), tP: pos, fE: ex, tE: explode };
}
function visibleFor(o) {
  const L = o.userData.lvl;
  if (state.mode === 'all') return L >= 0 && L <= 2 && !o.userData.site;
  if ((L === 3 || o.userData.site) && ex > 0.01) return false;
  if (state.mode === 'out') return true;
  return L <= state.floor;
}
function frame(bb, zf, polar, lift = 0.4) {
  const target = new THREE.Vector3(X((bb.x0 + bb.x1) / 2), M(zf) + lift, Z((bb.y0 + bb.y1) / 2));
  const R = Math.hypot(M(bb.x1 - bb.x0), M(bb.y1 - bb.y0), M(bb.h || 0)) / 2 + 0.7;
  const vf = THREE.MathUtils.degToRad(camera.fov);
  const hf = 2 * Math.atan(Math.tan(vf / 2) * camera.aspect);
  const dist = Math.max(4.5, R / Math.sin(Math.min(vf, hf) / 2));
  const cur = camera.position.clone().sub(controls.target);
  const az = Math.atan2(cur.x, cur.z);
  const pos = new THREE.Vector3(target.x + dist * Math.sin(polar) * Math.sin(az), target.y + dist * Math.cos(polar), target.z + dist * Math.sin(polar) * Math.cos(az));
  return [target, pos];
}
function applyVisibility() {
  for (const o of tagged) o.visible = visibleFor(o);
  for (const r of ROOMS) {
    const sel = r.id === state.room;
    r.outline.visible = sel;
    r.mesh.material.color.copy(r.base);
    if (sel) r.mesh.material.color.lerp(new THREE.Color(COL.pen), 0.16);
    r.label.hidden = !(state.mode === 'all' || (state.floor !== null && r.f === state.floor));
    r.label.classList.toggle('on', sel);
  }
  for (const el of document.querySelectorAll('.rm')) el.setAttribute('aria-current', String(el.dataset.obj ? state.obj === el.dataset.obj : el.dataset.room === state.room));
  card.classList.toggle('wide-hide', state.mode === 'all');
  for (const el of document.querySelectorAll('.flh')) el.setAttribute('aria-current', String(state.room === null && Number(el.dataset.floor) === state.floor));
  caps.forEach((c) => { c.hidden = state.mode !== 'all'; });
  labels.classList.toggle('compact', state.mode === 'all');
  $('ext').setAttribute('aria-pressed', String(state.mode === 'out'));
  $('all').setAttribute('aria-pressed', String(state.mode === 'all'));
}
function setHash(id) {
  try { history.replaceState(null, '', id ? '#' + id : location.pathname + location.search); } catch (e) { /* not allowed here */ }
}

const card = $('card');
function showCard(r) {
  card.hidden = false;
  $('cVer').hidden = true;
  $('cNote').hidden = true;
  $('cArrRow').hidden = true;
  $('cFloor').textContent = LEVELS[r.f].name + (r.out ? ', all\'esterno' : '');
  $('cName').textContent = r.name;
  $('cArea').textContent = fmt(r.area) + ' m²';
  $('cPlan').textContent = r.plan ? 'in pianta ' + fmt(r.plan) + ' m²' : '';
  $('cSizeL').textContent = 'Misure';
  $('cOpenL').textContent = 'Aperture';
  $('cHL').textContent = 'Altezza';
  $('cSize').textContent = r.size;
  $('cH').textContent = heightText(r);
  $('cOpen').textContent = r.open;
  $('cPen').textContent = r.pen || '';
  $('cPen').hidden = !r.pen;
  $('cArr').textContent = r.arr || '';
  $('cArrRow').hidden = !r.arr;
  $('cNav').hidden = false;
}
function showFloorCard(f) {
  const rooms = ROOMS.filter((r) => r.f === f);
  const inside = rooms.filter((r) => !r.out).reduce((s, r) => s + r.area, 0);
  card.hidden = false;
  $('cVer').hidden = true;
  $('cNote').hidden = true;
  $('cArrRow').hidden = true;
  $('cFloor').textContent = 'Pavimento a +' + fmt(LEVELS[f].z / 100) + ' m';
  $('cName').textContent = LEVELS[f].name;
  $('cArea').textContent = fmt(inside) + ' m² interni';
  $('cPlan').textContent = '';
  $('cSizeL').textContent = 'Stanze';
  $('cOpenL').textContent = 'Come fare';
  $('cHL').textContent = 'Altezza';
  $('cSize').textContent = rooms.map((r) => r.name).join(', ');
  $('cH').textContent = fmt(LEVELS[f].h / 100) + ' m';
  $('cOpen').textContent = 'Tocca una stanza nel modello o nell\'elenco per entrarci.';
  $('cPen').hidden = true;
  $('cNav').hidden = true;
}

function select(id) {
  const r = ROOMS.find((q) => q.id === id);
  if (!r) return;
  state.mode = 'room';
  state.obj = null;
  state.floor = r.f;
  state.room = r.id;
  applyVisibility();
  showCard(r);
  const [t, p] = frame(r.bbox, LEVELS[r.f].z, 0.8);
  flyTo(t, p);
  setHash(r.id);
}
function selectFloor(f) {
  state.mode = 'floor';
  state.obj = null;
  state.floor = f;
  state.room = null;
  applyVisibility();
  showFloorCard(f);
  const [t, p] = frame({ x0: 0, x1: 503, y0: 0, y1: 1166 }, LEVELS[f].z, 0.55, 0.2);
  flyTo(t, p);
  setHash(LEVELS[f].id);
}
function exterior(animate = true) {
  state.mode = 'out';
  state.obj = null;
  state.floor = null;
  state.room = null;
  applyVisibility();
  card.hidden = true;
  const [t, p] = frame({ x0: 0, x1: 503, y0: 0, y1: 1166, h: 870 }, 380, 1.12, 0);
  const az = 0.62;
  const d = p.distanceTo(t);
  p.set(t.x + d * Math.sin(1.12) * Math.sin(az), t.y + d * Math.cos(1.12), t.z + d * Math.sin(1.12) * Math.cos(az));
  if (animate) flyTo(t, p); else { controls.target.copy(t); camera.position.copy(p); }
  setHash(null);
}
function showAllCard() {
  const tot = (f) => ROOMS.filter((r) => r.f === f && !r.out).reduce((s, r) => s + r.area, 0);
  const po = ROOMS.find((r) => r.id === 'portico'), te = ROOMS.find((r) => r.id === 'terrazzo');
  card.hidden = false;
  $('cVer').hidden = true;
  $('cNote').hidden = true;
  $('cArrRow').hidden = true;
  $('cFloor').textContent = 'I tre piani affiancati, come nella pianta';
  $('cName').textContent = 'Tutta la casa';
  $('cArea').textContent = fmt(tot(0) + tot(1) + tot(2)) + ' m² interni';
  $('cPlan').textContent = '';
  $('cSizeL').textContent = 'Piani';
  $('cSize').textContent = `Piano terra ${fmt(tot(0))} m², primo piano ${fmt(tot(1))} m², secondo piano ${fmt(tot(2))} m²`;
  $('cHL').textContent = 'Esterni';
  $('cH').textContent = `Portico ${fmt(po.area)} m² e terrazzo ${fmt(te.area)} m²`;
  $('cOpenL').textContent = 'Come fare';
  $('cOpen').textContent = 'Tocca una stanza per entrarci, o il nome di un piano per vederlo da solo.';
  $('cPen').hidden = true;
  $('cNav').hidden = true;
}
function whole() {
  state.mode = 'all';
  state.obj = null;
  state.floor = null;
  state.room = null;
  applyVisibility();
  showAllCard();
  const polar = 0.62;
  const vf = THREE.MathUtils.degToRad(camera.fov);
  const hf = 2 * Math.atan(Math.tan(vf / 2) * camera.aspect);
  const dist = Math.max(10, (GAP + 3.2) / Math.tan(hf / 2), (14.5 * Math.cos(polar) + 3 * Math.sin(polar)) / 2 / Math.tan(vf / 2));
  const t = new THREE.Vector3(0, 0.4, Z(650));
  const p = new THREE.Vector3(t.x, t.y + dist * Math.cos(polar), t.z + dist * Math.sin(polar));
  flyTo(t, p, 1);
  setHash('tutta-la-casa');
}
function showObjCard() {
  const d = PARETE_DATA[pareteKey];
  const th = Object.entries(d.thick).sort((a, b) => b[0] - a[0]).map(([t, n]) => `${n} da ${t} mm`);
  const [n0, m0, n1, m1] = d.tv.niche, [, t0, , t1] = d.tv.rect;
  card.hidden = false;
  $('cFloor').textContent = 'Primo piano, al posto dei vetri della scala';
  $('cName').textContent = 'Parete attrezzata';
  $('cArea').textContent = `${fmt(d.W / 100)} × ${fmt(d.H / 100)} m`;
  $('cPlan').textContent = 'profonda 30 cm';
  $('cSizeL').textContent = 'Tavole';
  $('cSize').textContent = `${d.boards.length} tavole di abete: ${th.length > 1 ? th.slice(0, -1).join(', ') + ' e ' + th[th.length - 1] : th[0]}`;
  $('cHL').textContent = 'TV';
  $('cH').textContent = `${d.tv.inch}″ nella nicchia di ${Math.round(n1 - n0)} × ${Math.round(m1 - m0)} cm, centro dello schermo a ${fmt((t0 + t1) / 200)} m dal pavimento`;
  $('cOpenL').textContent = 'IVAR';
  $('cOpen').textContent = `${d.doors.length} ante da 42 × 83 cm e ${d.drawers.length} cassetti da 80 × 18 cm`;
  $('cPen').hidden = true;
  $('cNav').hidden = true;
  $('cVer').hidden = false;
  $('cNote').hidden = false;
  $('cArrRow').hidden = true;
  for (const b of document.querySelectorAll('#cVer button')) b.setAttribute('aria-pressed', String(b.dataset.v === pareteKey));
}
function selectObj() {
  state.mode = 'obj';
  state.obj = 'parete';
  state.room = null;
  state.floor = 1;
  applyVisibility();
  showObjCard();
  const t = new THREE.Vector3(X((PARETE.x0 + PARETE.x1) / 2), M(PARETE.z + PARETE.h / 2), Z(PARETE.y0 + PARETE.w / 2));
  const polar = 1.2;
  const vf = THREE.MathUtils.degToRad(camera.fov);
  const hf = 2 * Math.atan(Math.tan(vf / 2) * camera.aspect);
  const dist = Math.max(3.5, (M(PARETE.w) / 2 + 0.5) / Math.tan(hf / 2), (M(PARETE.h) / 2 + 0.45) / Math.tan(vf / 2));
  flyTo(t, new THREE.Vector3(t.x - dist * Math.sin(polar), t.y + dist * Math.cos(polar), t.z));
  setHash('parete-attrezzata');
}
function step(dir) {
  const i = ROOMS.findIndex((q) => q.id === state.room);
  select(ROOMS[(i + dir + ROOMS.length) % ROOMS.length].id);
}

// ---------------------------------------------------------------- see-through walls in front of the room
const focusPt = () => {
  if (state.room) { const r = ROOMS.find((q) => q.id === state.room); return { x: (r.bbox.x0 + r.bbox.x1) / 2, y: (r.bbox.y0 + r.bbox.y1) / 2, bb: r.bbox }; }
  if (state.obj) return { x: (PARETE.x0 + PARETE.x1) / 2, y: PARETE.y0 + PARETE.w / 2, bb: { x0: PARETE.x0, x1: PARETE.x1, y0: PARETE.y0, y1: PARETE.y0 + PARETE.w } };
  return { x: 251.5, y: 560, bb: { x0: 0, x1: 503, y0: 0, y1: 1166 } };
};
function segHitsRect(ax, ay, bx, by, R) {
  let t0 = 0, t1 = 1;
  const dx = bx - ax, dy = by - ay;
  for (const [p, q] of [[-dx, ax - R.x0], [dx, R.x1 - ax], [-dy, ay - R.y0], [dy, R.y1 - ay]]) {
    if (Math.abs(p) < 1e-9) { if (q < 0) return false; continue; }
    const t = q / p;
    if (p < 0) { if (t > t1) return false; if (t > t0) t0 = t; } else { if (t < t0) return false; if (t < t1) t1 = t; }
  }
  return true;
}
function updateFades() {
  const F = state.floor !== null ? focusPt() : null;
  for (const g of groups) {
    let target = 1;
    const camX = (camera.position.x - lay(g.userData.lvl)[0] * ex) * 100 + CX, camY = camera.position.z * 100 + CY;
    if (g.visible && state.mode === 'all' && g.userData.outer) {
      const R = g.userData.rect;
      const m = R.alongX ? (R.y0 + R.y1) / 2 : (R.x0 + R.x1) / 2;
      if (R.alongX ? (camY - m) * (583 - m) < 0 : (camX - m) * (251.5 - m) < 0) target = 0.12;
    }
    if (F && g.visible && g.userData.lvl === state.floor) {
      const R = g.userData.rect, bb = F.bb;
      const hit = segHitsRect(camX, camY, F.x, F.y, { x0: R.x0 - 3, x1: R.x1 + 3, y0: R.y0 - 3, y1: R.y1 + 3 });
      let across = false;
      if (R.alongX) { const m = (R.y0 + R.y1) / 2; across = (camY - m) * (F.y - m) < 0 && R.x1 > bb.x0 - 60 && R.x0 < bb.x1 + 60; }
      else { const m = (R.x0 + R.x1) / 2; across = (camX - m) * (F.x - m) < 0 && R.y1 > bb.y0 - 60 && R.y0 < bb.y1 + 60; }
      if (hit || across) target = 0.12;
    }
    const u = g.userData;
    if (Math.abs(u.fade - target) < 0.004) u.fade = target; else u.fade += (target - u.fade) * (reduced ? 1 : 0.2);
    for (const m of u.mats) {
      m.opacity = m.userData.base * u.fade;
      const solid = u.fade > 0.98 && m.userData.base === 1;
      m.depthWrite = solid;
    }
  }
}

// ---------------------------------------------------------------- picking
const ray = new THREE.Raycaster();
const ndc = new THREE.Vector2();
const shown = (o) => { for (let p = o; p; p = p.parent) if (!p.visible) return false; return true; };
function roomAt(ev) {
  const b = canvas.getBoundingClientRect();
  ndc.set(((ev.clientX - b.left) / b.width) * 2 - 1, -((ev.clientY - b.top) / b.height) * 2 + 1);
  ray.setFromCamera(ndc, camera);
  const hit = ray.intersectObjects([...floors, ...pickParete], false).find((h) => shown(h.object));
  if (!hit) return null;
  return hit.object.userData.room || 'parete';
}
const choose = (r) => (r === 'parete' ? selectObj() : select(r.id));
let down = null, hover = null;
canvas.addEventListener('pointerdown', (e) => { down = { x: e.clientX, y: e.clientY, t: performance.now() }; });
canvas.addEventListener('pointerup', (e) => {
  if (!down) return;
  const moved = Math.hypot(e.clientX - down.x, e.clientY - down.y);
  if (moved < 6 && performance.now() - down.t < 600) { const r = roomAt(e); if (r) choose(r); }
  down = null;
});
canvas.addEventListener('pointermove', (e) => {
  if (e.pointerType !== 'mouse' || down) return;
  const r = state.mode === 'out' ? null : roomAt(e);
  if (r === hover) return;
  if (hover) (hover === 'parete' ? pareteMats.wood : hover.mesh.material).emissive.setHex(0x000000);
  hover = r;
  if (hover === 'parete' && state.obj !== 'parete') pareteMats.wood.emissive.setHex(0x1c140a);
  else if (hover && hover !== 'parete' && hover.id !== state.room) hover.mesh.material.emissive.setHex(0x2a2018);
  canvas.style.cursor = hover ? 'pointer' : '';
});

// ---------------------------------------------------------------- page controls
for (const el of document.querySelectorAll('.rm')) el.addEventListener('click', () => (el.dataset.obj ? selectObj() : select(el.dataset.room)));
for (const el of document.querySelectorAll('#cVer button')) el.addEventListener('click', () => { buildParete(el.dataset.v); showObjCard(); });
for (const el of document.querySelectorAll('.flh')) el.addEventListener('click', () => selectFloor(Number(el.dataset.floor)));
$('ext').addEventListener('click', () => exterior());
$('all').addEventListener('click', () => whole());
$('prev').addEventListener('click', () => step(-1));
$('next').addEventListener('click', () => step(1));
addEventListener('keydown', (e) => {
  if (e.target.closest && e.target.closest('input, textarea')) return;
  if (e.key === 'Escape') exterior();
  if (state.room && e.key === 'ArrowRight') step(1);
  if (state.room && e.key === 'ArrowLeft') step(-1);
});
function fromHash(hs = location.hash) {
  const h = decodeURIComponent(hs.slice(1));
  const f = LEVELS.findIndex((l) => l.id === h);
  if (h === 'tutta-la-casa') whole();
  else if (h === 'parete-attrezzata') selectObj();
  else if (ROOMS.some((r) => r.id === h)) select(h);
  else if (f >= 0) selectFloor(f);
}
addEventListener('hashchange', () => fromHash());

// theme: read the page colours into the scene
const probe = document.createElement('i');
probe.style.cssText = 'position:absolute;width:0;height:0;overflow:hidden;color:var(--sky);background:var(--ground)';
document.body.append(probe);
function theme() {
  const cs = getComputedStyle(probe);
  scene.background = new THREE.Color(cs.color);
  groundMat.color.set(cs.backgroundColor);
}
new MutationObserver(theme).observe(document.documentElement, { attributes: true, attributeFilter: ['data-theme'] });
matchMedia('(prefers-color-scheme: dark)').addEventListener('change', theme);
theme();

// size
function resize() {
  const w = stage.clientWidth, h = stage.clientHeight;
  if (!w || !h) return;
  renderer.setSize(w, h, false);
  camera.aspect = w / h;
  camera.updateProjectionMatrix();
}
const sizer = new ResizeObserver(resize);
sizer.observe(stage);
resize();

// ---------------------------------------------------------------- loop
const v = new THREE.Vector3();
let first = true;
function loop(now) {
  if (tween) {
    const k = ease(Math.min(1, (now - tween.t0) / tween.ms));
    controls.target.lerpVectors(tween.fT, tween.tT, k);
    camera.position.lerpVectors(tween.fP, tween.tP, k);
    ex = tween.fE + (tween.tE - tween.fE) * k;
    if (k >= 1) tween = null;
  }
  for (const o of tagged) {
    const [dx, dz] = lay(o.userData.lvl);
    o.position.set(dx * ex, dz * ex, 0);
    o.visible = visibleFor(o);
  }
  controls.update();
  updateFades();
  renderer.render(scene, camera);
  const w = stage.clientWidth, h = stage.clientHeight;
  const place = (el, x, y, z) => {
    v.set(x, y, z).project(camera);
    const px = ((v.x + 1) / 2) * w, py = ((1 - v.y) / 2) * h;
    const off = v.z > 1 || px < 40 || px > w - 40 || py < 64 || py > h - 24;
    el.style.visibility = off ? 'hidden' : '';
    el.style.transform = `translate(${px}px, ${py}px) translate(-50%, -50%)`;
  };
  for (const r of ROOMS) {
    if (r.label.hidden) continue;
    const [dx, dz] = lay(r.f);
    place(r.label, X(r.lab[0]) + dx * ex, M(LEVELS[r.f].z) + 0.05 + dz * ex, Z(r.lab[1]));
  }
  caps.forEach((c, f) => {
    if (c.hidden) return;
    const [dx, dz] = lay(f);
    place(c, X(251.5) + dx * ex, M(LEVELS[f].z) + dz * ex, Z(1300));
  });
  if (first) { first = false; $('loading').hidden = true; window.__house = { ready: true, groups: groups.length, rooms: ROOMS.length, select, selectFloor, exterior, whole, selectObj, version: (k) => { buildParete(k); if (state.obj) showObjCard(); }, pareteBoards: () => PARETE_DATA[pareteKey].boards.length, pareteMeshes: () => pickParete.length, state, ex: () => +ex.toFixed(3), caps: () => caps.filter((c) => !c.hidden).length, faded: () => groups.filter((g) => g.userData.fade < 0.5).length, shownLevels: () => [...new Set(tagged.filter((o) => o.visible).map((o) => o.userData.lvl))].sort(), labels: () => ROOMS.filter((r) => !r.label.hidden).length, cam: () => camera.position.toArray().map((n) => +n.toFixed(2)) }; }
  requestAnimationFrame(loop);
}
const startHash = location.hash;
exterior(false);
if (startHash) fromHash(startHash);
requestAnimationFrame(loop);
