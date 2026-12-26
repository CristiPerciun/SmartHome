// The Christmas tree of the living room, from the photo of 26/12/2026: a natural spruce with its branches pointing up, in
// a square wooden box with steel corners, small warm lights, blue, white, gold and silver baubles, and on the top a dark
// one with a burgundy bow. Everything is drawn here (no files) and nothing changes from one visit to the next.
// `level(v)` turns its lights up and down, 0..1.
import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

const LIGHT = 0xffc766;
export const TREE_LAMP = 0xffb35c; // the light it throws around
const TURN = Math.PI * 2;
// how wide the tree is (metres from the trunk to the tips) by height, read from the photo
const WIDE = [[0.5, 0.36], [0.62, 0.5], [0.8, 0.6], [1.06, 0.56], [1.3, 0.51], [1.5, 0.37], [1.66, 0.29], [1.82, 0.2], [1.98, 0.11], [2.12, 0.05]];

function rng(seed) { let s = seed >>> 0; return () => ((s = (Math.imul(s, 1664525) + 1013904223) >>> 0) / 4294967296); }
function wide(z) {
  for (let i = 1; i < WIDE.length; i++) {
    const [z0, r0] = WIDE[i - 1], [z1, r1] = WIDE[i];
    if (z <= z1) return r0 + (r1 - r0) * Math.max(0, (z - z0) / (z1 - z0));
  }
  return WIDE[WIDE.length - 1][1];
}
// how far a branch goes that leaves the trunk at height z and climbs by `up`: until its tip is on that outline
function reach(z, up) {
  let far = 0.3;
  for (let i = 0; i < 12; i++) far += (wide(z + Math.tan(up) * far) - far) * 0.5;
  return far;
}
function canvas(w, h, draw) {
  const c = document.createElement('canvas');
  c.width = w; c.height = h;
  draw(c.getContext('2d'), w, h);
  return new THREE.CanvasTexture(c);
}

// a length of shoot seen from the side: the brown twig and its needles, leaning towards the tip (up); it repeats upwards
function needles(rand) {
  const t = canvas(64, 256, (g, w, h) => {
    g.lineCap = 'round';
    const stroke = (x0, y0, x1, y1, col, lw) => {
      g.strokeStyle = col; g.lineWidth = lw;
      for (const d of [-h, 0, h]) { g.beginPath(); g.moveTo(x0, y0 + d); g.lineTo(x1, y1 + d); g.stroke(); }
    };
    for (let i = 0; i < 250; i++) {
      const y = (i / 250) * h, s = i % 2 ? 1 : -1, len = 19 + rand() * 11, a = 0.62 + rand() * 0.5;
      const k = rand();
      stroke(w / 2, y, w / 2 + s * len * Math.sin(a), y - len * Math.cos(a), `rgb(${56 + k * 40},${94 + k * 52},${46 + k * 26})`, 2.6);
    }
    stroke(w / 2, 0, w / 2, h, '#6b5230', 2.6);
    for (let i = 0; i < 90; i++) {
      const y = rand() * h, s = rand() * 2 - 1, len = 13 + rand() * 9, k = rand();
      stroke(w / 2, y, w / 2 + s * 9, y - len, `rgb(${78 + k * 44},${122 + k * 48},${62 + k * 26})`, 2.2);
    }
  });
  t.wrapT = THREE.RepeatWrapping;
  t.colorSpace = THREE.SRGBColorSpace;
  t.anisotropy = 4;
  return t;
}
// one side of the box: squares of wooden strips laid now across, now down
function parquet(rand) {
  const COLS = 5, ROWS = 4.4, T = 104;
  const t = canvas(COLS * T, Math.round(ROWS * T), (g) => {
    for (let r = 0; r < ROWS; r++) for (let c = 0; c < COLS; c++) {
      for (let i = 0; i < 4; i++) {
        const k = rand(), across = (r + c) % 2 === 0, s = T / 4;
        const [x, y, w, h] = across ? [c * T, r * T + i * s, T, s] : [c * T + i * s, r * T, s, T];
        g.fillStyle = `rgb(${126 + k * 50},${80 + k * 38},${46 + k * 26})`;
        g.fillRect(x, y, w, h);
        g.globalAlpha = 0.2;
        for (let j = 0; j < 7; j++) {
          g.fillStyle = rand() < 0.65 ? '#2c190e' : '#c79a6a';
          const o = rand() * s;
          if (across) g.fillRect(x, y + o, w, 0.8 + rand() * 1.6); else g.fillRect(x + o, y, 0.8 + rand() * 1.6, h);
        }
        g.globalAlpha = 0.55;
        g.fillStyle = '#25150c';
        if (across) g.fillRect(x, y, w, 1.6); else g.fillRect(x, y, 1.6, h);
        g.globalAlpha = 1;
      }
    }
  });
  t.colorSpace = THREE.SRGBColorSpace;
  return t;
}
// the white baubles have little gold stars
function starred(rand) {
  const t = canvas(256, 128, (g, w, h) => {
    g.fillStyle = '#efece3';
    g.fillRect(0, 0, w, h);
    g.fillStyle = '#8a6b36';
    for (let i = 0; i < 26; i++) {
      const x = rand() * w, y = h * (0.12 + rand() * 0.76), r = 4 + rand() * 3;
      g.beginPath();
      for (let j = 0; j < 12; j++) { const a = (j / 12) * TURN, d = j % 2 ? r * 0.4 : r; g[j ? 'lineTo' : 'moveTo'](x + Math.cos(a) * d, y + Math.sin(a) * d); }
      g.fill();
    }
  });
  t.colorSpace = THREE.SRGBColorSpace;
  return t;
}

/** The tree, standing on the floor at the origin. `room`: how far the branches may go towards +x, metres (a piece of
 *  furniture is there). `box`: the side and the height of the wooden box. */
export function christmasTree({ room = 9, box = [0.58, 0.48] }) {
  const rand = rng(2612);
  const between = (lo, hi) => lo + rand() * (hi - lo);
  const group = new THREE.Group();
  const std = (o) => new THREE.MeshStandardMaterial({ roughness: 0.9, metalness: 0, ...o });
  const V = (x, y, z) => new THREE.Vector3(x, y, z);
  const UP = V(0, 1, 0);
  const [side, tall] = box, LEADER = 1.88, HIGH = 2.24; // where the last branches start, and the top

  // ---------------------------------------------------------------- shoots: two crossed ribbons of needles each
  const pos = [], nor = [], col = [], uv = [], glowUv = [], index = [];
  const green = new THREE.Color(), INNER = new THREE.Color(0x97a48c), OUTER = new THREE.Color(0xf2ffe2);
  const out = V(0, 0, 0);
  // points along the shoot, its width at each, how far out in the tree it is (0..1: darker inside), its light
  function shoot(line, across, k0, k1, light) {
    let run = rand();
    const th0 = Math.atan2(line[line.length - 1].z, line[line.length - 1].x);
    const from = [];
    for (let i = 0; i < line.length; i++) {
      const dir = (i + 1 < line.length ? line[i + 1].clone().sub(line[i]) : line[i].clone().sub(line[i - 1])).normalize();
      const a = dir.clone().cross(Math.abs(dir.y) > 0.92 ? V(1, 0, 0) : UP).normalize(), b = a.clone().cross(dir).normalize();
      if (i) run += line[i].distanceTo(line[i - 1]) / 0.15;
      green.copy(INNER).lerp(OUTER, k0 + (k1 - k0) * (i / (line.length - 1))).multiplyScalar(light);
      const row = [];
      for (const s of [a, b]) for (const e of [-1, 1]) {
        const p = line[i].clone().addScaledVector(s, (e * across[i]) / 2);
        row.push(pos.length / 3);
        pos.push(p.x, p.y, p.z);
        // all lean to the outside of the tree, so it takes the light as one round thing
        out.set(p.x, 0.3 * Math.hypot(p.x, p.z) + 0.07, p.z).normalize().addScaledVector(s, e * 0.25).normalize();
        nor.push(out.x, out.y, out.z);
        col.push(green.r, green.g, green.b);
        uv.push(e < 0 ? 0.02 : 0.98, run);
        let th = Math.atan2(p.z, p.x) - th0;
        th = Math.atan2(Math.sin(th), Math.cos(th));
        glowUv.push((th0 + th) / TURN, p.y / HIGH);
      }
      from.push(row);
    }
    for (let i = 1; i < from.length; i++) for (const q of [0, 2]) {
      const [a, b, c, d] = [from[i - 1][q], from[i - 1][q + 1], from[i][q], from[i][q + 1]];
      index.push(a, b, c, b, d, c);
    }
  }
  const tips = []; // where things hang: { p, th, len, inner }
  const twigs = [];
  // a branch leaves the trunk at height z towards th, climbing by `up` (radians), and bends up a little at its end
  function branch(th, z, far, up) {
    const light = between(0.82, 1.12), c = Math.cos(th), s = Math.sin(th);
    if (c > 0.05) far = Math.min(far, room / c);
    const at = (k) => V(c * far * k, z + Math.tan(up) * far * (k * 0.82 + k * k * 0.18) + far * 0.07 * k * k * k, s * far * k);
    const w = 0.047 + far * 0.016;
    shoot([at(0.06), at(0.42), at(0.76), at(1)], [w * 0.8, w, w * 0.9, w * 0.35], 0, 1, light);
    twigs.push([at(0), at(0.55), 0.0042 + far * 0.004]);
    const dir = at(1).sub(at(0.5)).normalize(), across = V(-s, 0, c);
    const n = Math.max(1, Math.round(far * 11));
    for (let i = 0; i < n; i++) {
      const k = 0.26 + (i / n) * 0.62 + between(-0.03, 0.03), e = i % 2 ? 1 : -1;
      const len = (0.085 + far * 0.3 * (1 - k * 0.62)) * between(0.8, 1.2), root = at(k);
      const d = dir.clone().multiplyScalar(0.82).addScaledVector(across, e * between(0.5, 0.78)).addScaledVector(UP, between(0.02, 0.24)).normalize();
      const end = root.clone().addScaledVector(d, len);
      if (end.x > room) end.x = room;
      const mid = root.clone().lerp(end, 0.55).addScaledVector(UP, -len * 0.03);
      shoot([root, mid, end], [w * 0.7, w * 0.84, w * 0.3], k * 0.55, Math.min(1, k + 0.35), light * between(0.9, 1.08));
      if (rand() < 0.5) tips.push({ p: end, th, len: far, inner: k });
    }
    tips.push({ p: at(0.97), th, len: far, inner: 1 });
  }
  let turn = 0;
  for (let z = tall + 0.03; z < LEADER; z += 0.054) {
    const t = (z - tall) / (LEADER - tall), n = z < 0.6 ? 6 : Math.round(5 - 2.3 * t);
    turn += 2.4;
    for (let j = 0; j < n; j++) {
      const stray = rand() < 0.12 ? 1.14 : 1, up = between(-0.1, 0.12) + 1.12 * Math.pow(Math.max(0, z - 0.58) / (LEADER - 0.58), 0.62); // the lowest lie on the edge of the box
      branch(turn + (j / n) * TURN + between(-0.3, 0.3), z + between(-0.015, 0.015), reach(z, up) * between(0.8, 1.05) * stray, up);
    }
  }
  // the top: the leader and the thin shoots that stand around it
  shoot([V(0, LEADER - 0.12, 0), V(0.004, LEADER + 0.1, 0), V(0, HIGH - 0.08, 0.004), V(0, HIGH, 0)], [0.05, 0.05, 0.045, 0.02], 0.7, 1, 1);
  for (let j = 0; j < 6; j++) {
    const th = (j / 6) * TURN + 0.4, d = between(0.05, 0.085), top = LEADER + between(0.06, 0.2);
    shoot([V(0, LEADER - 0.1, 0), V(Math.cos(th) * d * 0.75, LEADER + 0.01, Math.sin(th) * d * 0.75), V(Math.cos(th) * d, top, Math.sin(th) * d)], [0.03, 0.042, 0.018], 0.6, 1, 1);
    tips.push({ p: V(Math.cos(th) * d, top - 0.02, Math.sin(th) * d), th, len: d, inner: 1 });
  }
  const leaves = new THREE.BufferGeometry();
  leaves.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  leaves.setAttribute('normal', new THREE.Float32BufferAttribute(nor, 3));
  leaves.setAttribute('color', new THREE.Float32BufferAttribute(col, 3));
  leaves.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
  leaves.setAttribute('uv1', new THREE.Float32BufferAttribute(glowUv, 2));
  leaves.setIndex(index);

  // ---------------------------------------------------------------- lights and baubles, hung on the shoots
  const BALLS = [ // colour, radius, roughness, how many in a round
    { c: 0x1f356e, r: 0.034, rough: 0.5 }, { c: 0xffffff, r: 0.036, rough: 0.5, stars: true }, { c: 0xc3a062, r: 0.034, rough: 0.6 },
    { c: 0xc4c6c1, r: 0.032, rough: 0.24, metal: 0.35 }, { c: 0x17181c, r: 0.017, rough: 0.4 }, { c: 0x1d4a26, r: 0.031, rough: 0.2 },
  ];
  const ROUND = [0, 4, 2, 1, 4, 3, 0, 2, 4, 1, 3, 0, 5, 4];
  const bulbs = [], hung = BALLS.map(() => []), strings = [], bows = [];
  let nextBall = 0;
  tips.sort((p, q) => p.p.y - q.p.y);
  tips.forEach((t, i) => {
    const low = t.p.y < 0.86;
    if (i % 5 === 0 || i % 5 === 3) bulbs.push(t.p.clone().add(V(between(-0.012, 0.012), 0.008, between(-0.012, 0.012))));
    if (low && i % 2) bulbs.push(t.p.clone().add(V(-t.p.x * 0.28, 0.03, -t.p.z * 0.28))); // the string goes round more times at the bottom
    if (i % 5 === 2 && t.inner > 0.45) {
      const kind = ROUND[nextBall++ % ROUND.length], b = BALLS[kind], drop = b.r + (kind === 4 ? 0.055 : 0.018);
      const p = t.p.clone().add(V(0, -drop, 0));
      if (p.y > tall + 0.03 || Math.max(Math.abs(p.x), Math.abs(p.z)) > side / 2 + b.r) { hung[kind].push(p); strings.push([t.p, p]); }
    } else if (i % 41 === 20 && t.len > 0.2) bows.push(t);
  });

  // the warm halo of every light on the needles around it: a map wrapped around the tree (angle, height), so the green
  // near a light glows and the rest stays dark
  const halo = canvas(1024, 512, (g, W, H) => {
    g.fillStyle = '#2b2613'; // all together the lights also reach, a little, the needles far from any of them
    g.fillRect(0, 0, W, H);
    g.globalCompositeOperation = 'lighter';
    for (const p of bulbs) {
      const rad = Math.max(0.06, Math.hypot(p.x, p.z)), far = 0.05 + 0.05 * Math.min(1, rad / 0.5);
      const v = (1 - p.y / HIGH) * H, rv = (far / HIGH) * H, ru = Math.min(W * 0.16, (far / (TURN * rad)) * W);
      for (const lap of [-1, 0, 1]) {
        const u = (Math.atan2(p.z, p.x) / TURN + lap) * W;
        if (u < -ru || u > W + ru) continue;
        g.save();
        g.translate(u, v);
        g.scale(ru / rv, 1);
        const q = g.createRadialGradient(0, 0, 0, 0, 0, rv);
        q.addColorStop(0, 'rgba(255,205,115,0.6)'); q.addColorStop(0.4, 'rgba(255,190,95,0.2)'); q.addColorStop(1, 'rgba(255,180,80,0)');
        g.fillStyle = q;
        g.fillRect(-rv, -rv, rv * 2, rv * 2);
        g.restore();
      }
    }
  });
  halo.wrapS = THREE.RepeatWrapping;
  halo.colorSpace = THREE.SRGBColorSpace;
  halo.channel = 1;

  const add = (geo, mat, shadow = true) => {
    const m = new THREE.Mesh(geo, mat);
    m.castShadow = shadow;
    m.receiveShadow = shadow;
    group.add(m);
    return m;
  };
  const shootMap = needles(rand);
  const leafMat = std({ map: shootMap, vertexColors: true, alphaTest: 0.32, side: THREE.DoubleSide, roughness: 0.85, emissive: 0xb4b862, emissiveMap: halo, emissiveIntensity: 0 });
  // a ribbon has no back: seen from behind it keeps the same light, or half of them would look turned inside out
  leafMat.onBeforeCompile = (s) => {
    s.fragmentShader = s.fragmentShader.replace('#include <normal_fragment_begin>', '#include <normal_fragment_begin>\nnormal = normalize( vNormal );\nnonPerturbedNormal = normal;');
  };
  add(leaves, leafMat);

  // ---------------------------------------------------------------- the trunk, the bare part of the branches, the box
  const stick = (a, b, r0, r1 = r0, seg = 5) => {
    const g = new THREE.CylinderGeometry(r1, r0, a.distanceTo(b), seg, 1, true), d = b.clone().sub(a);
    g.applyQuaternion(new THREE.Quaternion().setFromUnitVectors(UP, d.clone().normalize()));
    const m = a.clone().add(b).multiplyScalar(0.5);
    return g.translate(m.x, m.y, m.z);
  };
  add(mergeGeometries([stick(V(0, tall - 0.12, 0), V(0, LEADER, 0), 0.026, 0.008, 8), ...twigs.map(([a, b, r]) => stick(a, b, r, r * 0.5, 4))]), std({ color: 0x5d4330 }));

  const cube = (x0, x1, y0, y1, z0, z1) => new THREE.BoxGeometry(x1 - x0, y1 - y0, z1 - z0).translate((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2);
  const wood = parquet(rand), H = side / 2, dark = std({ color: 0x120d09, roughness: 1 }), panel = std({ map: wood, roughness: 0.55 });
  const body = cube(-H, H, 0, tall - 0.03, -H, H);
  const box3 = new THREE.Mesh(body, [panel, panel, dark, dark, panel, panel]);
  box3.castShadow = box3.receiveShadow = true;
  group.add(box3);
  const t = 0.016;
  add(mergeGeometries([cube(-H, H, tall - 0.03, tall, -H, -H + t), cube(-H, H, tall - 0.03, tall, H - t, H), cube(-H, -H + t, tall - 0.03, tall, -H, H), cube(H - t, H, tall - 0.03, tall, -H, H)]),
    std({ color: 0xa77a48, roughness: 0.6 }));
  const corners = [];
  for (const sx of [-1, 1]) for (const sz of [-1, 1]) {
    const x = sx * (H + 0.003), z = sz * (H + 0.003), w = 0.024;
    corners.push(cube(Math.min(x, x - sx * w), Math.max(x, x - sx * w), 0, tall + 0.002, Math.min(z, z - sz * 0.006), Math.max(z, z - sz * 0.006)),
      cube(Math.min(x, x - sx * 0.006), Math.max(x, x - sx * 0.006), 0, tall + 0.002, Math.min(z, z - sz * w), Math.max(z, z - sz * w)));
  }
  add(mergeGeometries(corners), std({ color: 0xc9cdd0, roughness: 0.28, metalness: 0.45, envMapIntensity: 2 }));

  // ---------------------------------------------------------------- baubles, bows, and the dark one on the top
  const ball = new THREE.SphereGeometry(1, 16, 11), ballMats = [], maps = [halo, shootMap, wood];
  hung[4].push(V(0, HIGH + 0.02, 0));
  BALLS.forEach((b, i) => {
    if (!hung[i].length) return;
    const mat = std({ color: b.c, roughness: b.rough, metalness: b.metal || 0, envMapIntensity: 2.4, emissive: b.stars ? 0xe9dcc0 : b.c, emissiveIntensity: 0 });
    if (b.stars) maps.push((mat.map = starred(rand)));
    const top = i === 4 ? hung[i].length - 1 : -1;
    add(mergeGeometries(hung[i].map((p, j) => { const r = j === top ? 0.026 : b.r; return ball.clone().rotateY(j * 1.7).scale(r, r, r).translate(p.x, p.y, p.z); })), mat);
    ballMats.push(mat);
  });
  const caps = strings.map(([a, b]) => stick(b, a, 0.0011, 0.0011, 3));
  if (caps.length) add(mergeGeometries(caps), std({ color: 0xb79a58, roughness: 0.4 }), false);
  // a bow: two loops and two tails, flat, turned to the outside of the tree
  const bow = (p, th, size, tail) => {
    const f = [], P = (x, y, z = 0) => V(x * size, y * size, z * size);
    const face = (...q) => { for (let i = 1; i + 1 < q.length; i++) f.push(q[0], q[i], q[i + 1]); };
    for (const s of [-1, 1]) {
      face(P(0, 0, 0.1), P(s * 0.5, 0.3, 0.25), P(s, 0.22), P(s * 0.92, -0.14), P(s * 0.4, -0.12, 0.25));
      face(P(0, 0, 0.1), P(s * 0.2, -0.1, 0.12), P(s * (0.42 + 0.1 * tail), -tail, 0.05), P(s * (0.2 + 0.1 * tail), -tail - 0.08, 0.05));
    }
    const g = new THREE.BufferGeometry().setFromPoints(f);
    g.computeVertexNormals();
    return g.rotateY(Math.PI / 2 - th).translate(p.x, p.y, p.z);
  };
  const gold = std({ color: 0xd2b66c, roughness: 0.42, side: THREE.DoubleSide, emissive: 0xd2b66c, emissiveIntensity: 0 });
  const wine = std({ color: 0x6e1f35, roughness: 0.6, side: THREE.DoubleSide, emissive: 0x6e1f35, emissiveIntensity: 0 });
  if (bows.length) add(mergeGeometries(bows.map((b) => bow(b.p.clone().add(V(Math.cos(b.th) * 0.02, 0, Math.sin(b.th) * 0.02)), b.th, 0.055, 1.1))), gold);
  add(mergeGeometries([bow(V(0, HIGH - 0.02, 0), 1.2, 0.075, 1.5), bow(V(0, HIGH - 0.02, 0), 1.2 + Math.PI, 0.075, 1.5)]), wine);
  ballMats.push(gold, wine);

  // ---------------------------------------------------------------- the lights: dark when off, brighter than any
  // surface when on (outside the tone mapping, like the LED strips), and the glow in the air around each one
  const drop = new THREE.IcosahedronGeometry(0.0085, 1);
  const bulbGeo = mergeGeometries(bulbs.map((p) => drop.clone().translate(p.x, p.y, p.z)));
  add(bulbGeo, std({ color: 0xb7a274, roughness: 0.35 }), false);
  const onMat = new THREE.MeshBasicMaterial({ color: 0xffdc93, toneMapped: false, transparent: true, opacity: 0, depthWrite: false });
  add(bulbGeo, onMat, false).renderOrder = 6;
  const dot = canvas(64, 64, (g) => {
    const q = g.createRadialGradient(32, 32, 0, 32, 32, 32);
    q.addColorStop(0, 'rgba(255,255,255,1)'); q.addColorStop(0.18, 'rgba(255,255,255,0.55)'); q.addColorStop(0.5, 'rgba(255,255,255,0.13)'); q.addColorStop(1, 'rgba(255,255,255,0)');
    g.fillStyle = q;
    g.fillRect(0, 0, 64, 64);
  });
  maps.push(dot);
  const glowGeo = new THREE.BufferGeometry().setFromPoints(bulbs);
  const glowMat = new THREE.PointsMaterial({ color: LIGHT, map: dot, size: 0.26, transparent: true, opacity: 0, depthWrite: false, blending: THREE.AdditiveBlending, toneMapped: false });
  const glow = new THREE.Points(glowGeo, glowMat);
  glow.renderOrder = 7;
  group.add(glow);

  return {
    group, textures: maps, count: { lights: bulbs.length, baubles: hung.reduce((n, l) => n + l.length, 0), triangles: index.length / 3 },
    level(v) {
      leafMat.emissiveIntensity = v;
      for (const m of ballMats) m.emissiveIntensity = v * 0.3;
      onMat.opacity = v;
      glowMat.opacity = v * 0.6;
    },
  };
}
