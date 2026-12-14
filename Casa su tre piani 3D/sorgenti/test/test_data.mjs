// Numerical checks on the house data (no rendering).
import { LEVELS, WALLS, ROOMS, STAIRS, CORNER, SLABS, PARETE, RAILS, FURNITURE, area, fmt } from '../src/data.js';
import { readFileSync } from 'node:fs';
const PD = JSON.parse(readFileSync(new URL('../src/parete.json', import.meta.url)));

let bad = 0;
const ok = (c, m) => { if (!c) { bad++; console.log('FAIL', m); } };

// 1. areas
console.log('room                area   plan   diff');
for (const r of ROOMS) {
  const a = area(r.poly);
  const d = r.plan ? (a - r.plan) : null;
  console.log(r.id.padEnd(16), fmt(a).padStart(7), (r.plan ? fmt(r.plan) : '  -  ').padStart(6), d === null ? '' : (d >= 0 ? '+' : '') + fmt(d));
}
// rooms without survey corrections must match the printed area within 1 %
for (const id of ['bagno-pt', 'cucina', 'soggiorno']) {
  const r = ROOMS.find((q) => q.id === id);
  ok(Math.abs(area(r.poly) - r.plan) / r.plan < 0.01, `${id} area off by more than 1 %`);
}

// 2. openings inside their wall
for (const w of WALLS) {
  const along = (w.x1 - w.x0) >= (w.y1 - w.y0) ? 'x' : 'y';
  const [a0, a1] = along === 'x' ? [w.x0, w.x1] : [w.y0, w.y1];
  const ops = [...w.ops].sort((p, q) => p.a - q.a);
  let last = a0;
  for (const o of ops) {
    ok(o.a >= last && o.b <= a1 && o.b > o.a, `opening ${o.a}-${o.b} outside/overlapping wall ${JSON.stringify([w.x0, w.x1, w.y0, w.y1])}`);
    ok(o.z0 >= 0 && o.z1 <= LEVELS[w.f].h, `opening height ${o.z0}-${o.z1} above floor ${w.f}`);
    last = o.b;
  }
}

// 3. room polygons: inside points must not fall inside walls; rooms on a floor must not overlap
const inPoly = (pt, poly) => {
  let c = false;
  for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    const [xi, yi] = poly[i]; const [xj, yj] = poly[j];
    if (((yi > pt[1]) !== (yj > pt[1])) && (pt[0] < (xj - xi) * (pt[1] - yi) / (yj - yi) + xi)) c = !c;
  }
  return c;
};
const inRect = (pt, w, tol = 0.6) => pt[0] > w.x0 + tol && pt[0] < w.x1 - tol && pt[1] > w.y0 + tol && pt[1] < w.y1 - tol;
for (const r of ROOMS) {
  let n = 0, hits = 0;
  for (let x = -10; x <= 520; x += 2.5) for (let y = -10; y <= 1170; y += 2.5) {
    const p = [x + 0.3, y + 0.3];
    if (!inPoly(p, r.poly)) continue;
    n++;
    if (WALLS.some((w) => w.f === r.f && inRect(p, w))) hits++;
    for (const q of ROOMS) if (q !== r && q.f === r.f && inPoly(p, q.poly)) { ok(false, `${r.id} overlaps ${q.id} at ${p}`); break; }
  }
  ok(hits === 0, `${r.id}: ${hits} of ${n} sample points fall inside walls`);
  ok(inPoly(r.lab, r.poly), `${r.id}: label point outside the room`);
}

// 4. stairs
for (const s of STAIRS) {
  const [rx0, rx1, rk] = s.run; const [ny0, ny1, nk] = s.north;
  const treads = rk + 3 + nk;
  ok(treads === s.risers - 1, `stair ${s.lvl}: ${treads} treads for ${s.risers} risers`);
  const r = s.rise / s.risers, g1 = (rx1 - rx0) / rk, g2 = (ny0 - ny1) / nk;
  ok(rx1 === CORNER.x0 && ny0 === CORNER.y0, `stair ${s.lvl}: run/corner/north not joined`);
  const blondel = 2 * r + Math.min(g1, g2);
  console.log(`stair ${s.lvl}: riser ${fmt(r, 1)} cm, treads ${fmt(g1, 1)} / ${fmt(g2, 1)} cm, 2a+p = ${fmt(blondel, 1)} cm, arrives at y ${ny1}`);
  ok(r <= 18 && r >= 15, `stair ${s.lvl}: riser ${r}`);
  ok(blondel >= 58 && blondel <= 66, `stair ${s.lvl}: 2a+p ${blondel}`);
}
// the slab above each flight leaves room for it: void over the corner and the north flight
const voidOK = (slab, x, y) => !slab.r.some(([x0, x1, y0, y1]) => x > x0 && x < x1 && y > y0 && y < y1);
const s1 = SLABS.find((s) => s.z0 === 240 && s.lvl === 1 && s.r.length > 1);
const s2 = SLABS.find((s) => s.z0 === 540 && s.lvl === 2 && s.r.length > 1);
ok(voidOK(s1, 440, 700) && voidOK(s1, 440, 900), 'first-floor slab covers the lower flight');
ok(voidOK(s2, 440, 600) && voidOK(s2, 440, 800), 'second-floor slab covers the upper flight');
ok(!voidOK(s1, 440, 600), 'first-floor arrival area should be floor');
// headroom under the upper flight where the lower one runs (north flight, y 700)
{
  const lo = STAIRS[0], up = STAIRS[1];
  const hAt = (s, y) => { const r = s.rise / s.risers; const [ny0, , nk] = s.north; const g = (ny0 - s.north[1]) / nk; const k = s.run[2] + 3 + Math.ceil((ny0 - y) / g); return s.z + k * r; };
  const gap = hAt(up, 700) - hAt(lo, 700);
  console.log(`vertical gap between the two flights at y 700: ${fmt(gap / 100)} m`);
  ok(gap > 220, 'flights too close');
}

// 5. wall unit in place of the first-floor stair glass
{
  const P = PARETE, R = { x0: P.x0 - 2.4, x1: P.x1, y0: P.y0, y1: P.y0 + P.w };
  ok(RAILS.length === 0, 'stair glass still present');
  ok(P.h === LEVELS[1].h && P.w === 310, `unit ${P.w} x ${P.h} does not match 310 x ${LEVELS[1].h}`);
  const over = (a, b) => a.x0 < b.x1 - 0.01 && a.x1 > b.x0 + 0.01 && a.y0 < b.y1 - 0.01 && a.y1 > b.y0 + 0.01;
  for (const w of WALLS.filter((q) => q.f === 1)) ok(!over(R, w), `unit overlaps first-floor wall ${[w.x0, w.x1, w.y0, w.y1]}`);
  const slab = SLABS.find((q) => q.z1 === LEVELS[1].z && q.r.length > 1);
  for (let x = R.x0 + 0.5; x < R.x1; x += 2) for (let y = R.y0 + 0.5; y < R.y1; y += 2)
    ok(slab.r.some(([a, b, c, d]) => x >= a && x <= b && y >= c && y <= d), `unit over the stair void at ${x},${y}`);
  const up = STAIRS[1];
  ok(!over(R, { x0: up.run[0], x1: up.run[1], y0: CORNER.y0, y1: CORNER.y1 }), 'unit overlaps the first steps');
  ok(!over(R, { x0: CORNER.x0, x1: CORNER.x1, y0: up.north[1], y1: CORNER.y1 }), 'unit overlaps the flight');
  const soggiorno = ROOMS.find((r) => r.id === 'soggiorno');
  for (const [k, v] of Object.entries(PD)) {
    const inU = ([u0, v0, u1, v1]) => u0 >= -0.01 && v0 >= -0.01 && u1 <= v.W + 0.01 && v1 <= v.H + 0.01;
    ok(v.boards.length === 29 && v.boards.every((b) => inU([b.u0, b.v0, b.u1, b.v1])), `${k}: boards outside the unit`);
    ok(v.doors.length === 4 && v.drawers.length === 4, `${k}: IVAR parts`);
    const [n0, m0, n1, m1] = v.tv.niche, [t0, s0, t1, s1] = v.tv.rect;
    ok(t0 >= n0 && t1 <= n1 && s0 >= m0 && s1 <= m1, `${k}: TV outside its niche`);
    console.log(`${v.name}: ${v.boards.length} boards ${JSON.stringify(v.thick)}, niche ${n1 - n0} x ${m1 - m0} cm, TV centre ${(s0 + s1) / 2} cm`);
  }
  console.log(`unit: plan x ${P.x0}-${P.x1}, y ${P.y0}-${P.y0 + P.w}; living room keeps ${fmt(area(soggiorno.poly) - 0.30 * 3.10)} m² of free floor`);
}

// 6. furniture from the photo: no box inside a solid part of a second-floor wall, everything in its room
{
  const solids = [];
  for (const w of WALLS.filter((q) => q.f === 2)) {
    const alongX = w.x1 - w.x0 >= w.y1 - w.y0, h = LEVELS[2].h;
    const piece = (a, b, z0, z1) => solids.push(alongX ? [a, b, w.y0, w.y1, z0, z1] : [w.x0, w.x1, a, b, z0, z1]);
    let cur = alongX ? w.x0 : w.y0;
    for (const o of [...w.ops].sort((p, q) => p.a - q.a)) {
      if (o.a > cur) piece(cur, o.a, 0, h);
      if (o.z0 > 0) piece(o.a, o.b, 0, o.z0);
      if (o.z1 < h) piece(o.a, o.b, o.z1, h);
      cur = o.b;
    }
    const end = alongX ? w.x1 : w.y1;
    if (end > cur) piece(cur, end, 0, h);
  }
  const hit3 = (a, b) => a[0] < b[1] - 0.05 && a[1] > b[0] + 0.05 && a[2] < b[3] - 0.05 && a[3] > b[2] + 0.05 && a[4] < b[5] - 0.05 && a[5] > b[4] + 0.05;
  const room = (id) => ROOMS.find((r) => r.id === id).poly;
  let nb = 0;
  for (const [type, m, ...a] of FURNITURE) {
    if (type === 'box' || type === 'duvet') {
      nb++;
      const bx = a.slice(0, 6);
      const clash = solids.find((q) => hit3(bx, q));
      ok(!clash, `furniture ${m} ${bx} clashes with wall piece ${clash}`);
      ok(bx[5] <= LEVELS[2].h && bx[4] >= 0, `furniture ${m} ${bx} outside the floor height`);
      const c = [(bx[0] + bx[1]) / 2, (bx[2] + bx[3]) / 2];
      const where = inPoly(c, room('cabina-armadio')) ? 'cabina' : inPoly(c, room('camera-retro')) ? 'camera' : (c[1] > 530 && c[1] < 542 ? 'opening' : 'outside');
      ok(where !== 'outside', `furniture ${m} ${bx} is outside the back bedroom and the closet`);
    } else {
      ok(inPoly([a[0], a[1]], room('camera-retro')), `furniture ${type} at ${a[0]},${a[1]} outside the back bedroom`);
    }
  }
  const door = WALLS.find((w) => w.f === 2 && w.y0 === 531).ops[0];
  ok(door.b - door.a === 210 && door.z1 === 210, 'closet door is not 2,10 x 2,10 m');
  console.log(`furniture: ${nb} boxes checked; closet door x ${door.a}-${door.b}`);
}

console.log(bad ? `\n${bad} PROBLEM(S)` : '\nALL DATA CHECKS PASSED');
process.exit(bad ? 1 : 0);
