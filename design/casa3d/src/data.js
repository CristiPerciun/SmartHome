// Geometry of the house, read from the scanned plan (05/04/2024) with the red-pen survey values applied.
// Plan coordinates in cm: x 0 -> 503 across the house (left party-wall centreline -> right one, as drawn),
// y 0 -> 982 from the garage front (top of the sheet) to the back (portico side). Heights z in cm.
// Survey (red pen): cantina 4,15 (drawn 4,05) and window 1,80 x 0,69; second floor 2,64 / 1,18 / 1,19 / 2,72
// (drawn 2,83 / 0,91 / 1,28 / 2,20), corridor 0,93 (drawn 1,39), french window 1,00 (drawn 0,90).
// Ground floor: with 4,15 the drawn chain adds up to 9,92 m; the back wall is taken 20 cm thick so the
// house keeps the 9,82 m depth of the floors above.
// Second floor, CAD plan of 11/05/2024: the back part of the front bedroom is closed off as a walk-in closet
// (interior 2,72 x 1,09 m from the survey; the CAD gives 1,18 and 1,19 like the red pen), opening onto the back
// bedroom through a 2,10 x 2,10 m door (drawn smaller in the CAD). The photos show its brown wooden frame, shaped like
// a Japanese gate, starting at the corner next to the TV wall: the door sits at the west end of the closet (x 35-245).

export const LEVELS = [
  { id: 'piano-terra', name: 'Piano terra', z: 0, h: 240 },
  { id: 'primo-piano', name: 'Primo piano', z: 270, h: 270 },
  { id: 'secondo-piano', name: 'Secondo piano', z: 570, h: 270 },
];
export const SLAB = 30;
export const GARDEN_Z = 150;

// wall: floor index, x0, x1, y0, y1, openings [{a, b, z0, z1, k}] along the long side, heights from the floor
const W = (f, x0, x1, y0, y1, ops = []) => ({ f, x0, x1, y0, y1, ops });
const win = (a, b, z0 = 90, z1 = 230) => ({ a, b, z0, z1, k: 'win' });
const door = (a, b) => ({ a, b, z0: 0, z1: 210, k: 'door' });
const fwin = (a, b) => ({ a, b, z0: 0, z1: 230, k: 'fwin' });
const gar = (a, b) => ({ a, b, z0: 0, z1: 215, k: 'garage' });
const open = (a, b, z0, z1) => ({ a, b, z0, z1, k: 'open' }); // a hole with no frame: the wall stays below z0 and above z1

export const WALLS = [
  // piano terra
  W(0, 0, 503, 0, 30, [gar(15, 241), gar(262, 488)]),
  W(0, 0, 15, 30, 962), W(0, 488, 503, 30, 962),
  W(0, 0, 503, 962, 982, [win(78, 258, 160, 229)]),
  W(0, 268, 488, 952, 962),
  W(0, 241, 262, 30, 52),
  W(0, 15, 225, 327, 337),
  W(0, 215, 225, 337, 537),
  W(0, 15, 398, 537, 547, [door(128, 208), door(237, 317)]),
  W(0, 384, 398, 547, 852),
  W(0, 268, 398, 852, 862),
  W(0, 268, 278, 862, 952, [door(867, 947)]),
  // primo piano
  W(1, 0, 503, 0, 30, [win(151, 291), win(357, 457)]),
  W(1, 0, 15, 30, 952), W(1, 488, 503, 30, 952),
  W(1, 0, 503, 952, 982, [fwin(79, 169), win(172, 252)]),
  // kitchen | living room, partly taken down (photos of 17/12/2026; the door 399-479 is gone): up to x 280 it stays
  // 88 cm high, the base of the peninsula; from there to the right wall it is open; above, a 30 cm header with the
  // living room's LED cove. Lengths read from the photos, not measured.
  W(1, 15, 488, 290, 300, [open(15, 280, 88, 240), open(280, 488, 0, 240)]),
  // secondo piano
  W(2, 0, 503, 0, 30, [win(151, 291), win(357, 457)]),
  W(2, 0, 15, 30, 952), W(2, 488, 503, 30, 952),
  W(2, 0, 503, 952, 982, [fwin(40, 140), win(156, 236)]),
  W(2, 305, 315, 30, 284),
  W(2, 305, 488, 284, 294, [door(400, 480)]),
  W(2, 380, 390, 294, 412, [door(313, 393)]),
  W(2, 15, 398, 412, 422),
  W(2, 287, 297, 422, 541),
  W(2, 15, 297, 531, 541, [door(35, 245)]),
  W(2, 390, 398, 422, 877, [door(434, 514)]),
  W(2, 398, 488, 867, 877),
];

// outdoor walls and parapets, absolute heights; lvl = floor they belong to
export const EXT = [
  { x0: -5, x1: 5, y0: 982, y1: 1166, z0: 270, z1: 540, lvl: 1 },
  { x0: 498, x1: 508, y0: 982, y1: 1166, z0: 270, z1: 540, lvl: 1 },
  { x0: -5, x1: 5, y0: 982, y1: 1166, z0: 150, z1: 240, lvl: 1, site: true },
  { x0: 498, x1: 508, y0: 982, y1: 1166, z0: 150, z1: 240, lvl: 1, site: true },
  { x0: 5, x1: 388, y0: 1156, y1: 1166, z0: 270, z1: 370, lvl: 1 },
  { x0: -5, x1: 508, y0: 1156, y1: 1166, z0: 570, z1: 670, lvl: 2 },
  { x0: -5, x1: 5, y0: 982, y1: 1156, z0: 570, z1: 670, lvl: 2 },
  { x0: 498, x1: 508, y0: 982, y1: 1156, z0: 570, z1: 670, lvl: 2 },
];

// slabs as rectangles [x0, x1, y0, y1], absolute heights
export const SLABS = [
  { r: [[0, 503, 0, 982]], z0: -30, z1: 0, lvl: 0 },
  { r: [[0, 503, 0, 636], [0, 398, 636, 982], [488, 503, 636, 982], [398, 488, 952, 982]], z0: 240, z1: 270, lvl: 1 },
  { r: [[0, 503, 0, 520], [0, 398, 520, 982], [488, 503, 520, 982], [398, 488, 867, 982]], z0: 540, z1: 570, lvl: 2 },
  { r: [[-5, 508, 982, 1166]], z0: 240, z1: 270, lvl: 1 },
  { r: [[-5, 508, 982, 1166]], z0: 540, z1: 570, lvl: 2 },
  { r: [[0, 503, -20, 1002]], z0: 840, z1: 870, lvl: 3, roof: true },
];

// inner stairs, stacked: bottom run along the back wall, three winders (piè d'oca) in the corner, then north.
// `stone`: treads and risers in red and black granite with cream sides, as in the photo of 26/12/2026 (the first-floor
// stair; the one from the ground floor has not been seen yet)
export const CORNER = { x0: 398, x1: 488, y0: 862, y1: 952 };
export const STAIRS = [
  { lvl: 0, z: 0, rise: 270, risers: 16, run: [278, 398, 4], north: [862, 636, 8] },
  { lvl: 1, z: 270, rise: 300, risers: 19, run: [311, 398, 3], north: [862, 520, 12], stone: true },
];
// outer stair from the portico (+2,70) down to the garden (+1,50): 7 risers
export const OUT_STAIR = { x0: 398, x1: 498, y0: 1166, tread: 30, risers: 7, top: 270, bottom: 150 };

// the first-floor stair glass is replaced by the wall unit of the bookcase project (page 2): 310 x 270 x 30 cm,
// standing on the first floor along the open side of the stair, front to the living room (x 368), back to the stair (x 398),
// from y 552 to 862 (its right side meets the first steps). Elevation u (0-310) runs along y, v (0-270) is the height.
export const RAILS = [];
export const PARETE = { x0: 368, x1: 398, y0: 552, z: 270, w: 310, h: 270 };

// rooms: polygon in plan cm, label point, plan area (m², as printed), finish
export const ROOMS = [
  { id: 'autorimessa', f: 0, name: 'Autorimessa', fin: 'raw', lab: [250, 175],
    poly: [[15, 30], [241, 30], [241, 52], [262, 52], [262, 30], [488, 30], [488, 636], [398, 636], [398, 537], [225, 537], [225, 327], [15, 327]],
    size: '4,73 × 2,97 m, più la corsia di 2,63 × 2,10 m verso la cantina',
    open: 'Due basculanti da 2,26 m ai lati del pilastro; porta da 0,80 m sulla cantina.' },
  { id: 'bagno-pt', f: 0, name: 'Bagno', fin: 'tile', lab: [115, 437], plan: 4.00,
    poly: [[15, 337], [215, 337], [215, 537], [15, 537]],
    size: '2,00 × 2,00 m',
    open: 'Porta da 0,80 m sulla cantina.' },
  { id: 'cantina', f: 0, name: 'Cantina', fin: 'raw', lab: [190, 730], plan: 13.70,
    poly: [[15, 547], [384, 547], [384, 852], [268, 852], [268, 962], [15, 962]],
    size: '3,69 × 4,15 m, meno l\'angolo della scala',
    open: 'Finestra alta 1,80 × 0,69 m sul retro; porte verso bagno, autorimessa e scala.',
    pen: 'Rilievo: profondità 4,15 m (in pianta 4,05) e finestra 1,80 × 0,69 m (in pianta 1,70 × 0,65).' },
  // the kitchen floor also covers the open part of the old wall line, up to the living room
  { id: 'cucina', f: 1, name: 'Cucina', fin: 'planks', lab: [250, 160], plan: 12.29,
    poly: [[15, 30], [488, 30], [488, 300], [280, 300], [280, 290], [15, 290]],
    size: '4,73 × 2,60 m',
    open: 'Finestre da 1,40 × 1,40 m e 1,00 × 1,40 m; aperta sul soggiorno: penisola sul muretto e passaggio di circa 2,10 m.',
    arr: 'Cucina a L: colonne in noce nell\'angolo verso le finestre, con il vano a giorno; lavello sulla parete di sinistra sotto i pensili con il LED; penisola con il piano a induzione sul muretto verso il soggiorno e, in fondo, il tavolo in legno che dalla penisola entra in cucina. Pavimento in listoni effetto legno scuro.',
    pen: 'Foto del 17/12/2026: il muro verso il soggiorno è stato abbattuto in parte. Misure lette dalle foto, da verificare.' },
  { id: 'soggiorno', f: 1, name: 'Soggiorno', fin: 'granite', lab: [200, 620], plan: 26.01,
    poly: [[15, 300], [488, 300], [488, 520], [398, 520], [398, 862], [311, 862], [311, 952], [15, 952]],
    size: '4,73 × 6,52 m, scala compresa',
    open: 'Portafinestra 0,90 × 2,30 m e finestra 0,80 × 1,40 m sul portico; verso la cucina la penisola sul muretto e il passaggio aperto; lungo la scala la parete attrezzata di 3,10 × 2,70 m.',
    arr: 'Pavimento in graniglia lucida rosso-bruna; LED nel controsoffitto lungo le pareti e sopra l\'apertura verso la cucina.',
    pen: 'Nota a penna: nell\'angolo la scala gira con gradini a ventaglio (piè d\'oca), non disegnati in pianta.' },
  { id: 'portico', f: 1, name: 'Portico', fin: 'out', lab: [200, 1072], out: true,
    poly: [[5, 982], [498, 982], [498, 1156], [5, 1156]],
    size: '4,93 × 1,74 m',
    open: 'Scala esterna di 7 alzate verso il giardino.' },
  { id: 'camera-fronte', f: 2, name: 'Camera sul fronte', fin: 'wood', lab: [150, 230],
    poly: [[15, 30], [305, 30], [305, 294], [380, 294], [380, 412], [15, 412]],
    size: '2,90 × 3,82 m, più il rientro di 0,75 × 1,18 m verso la porta',
    open: 'Finestra da 1,40 × 1,40 m; porta da 0,80 m sul disimpegno.',
    pen: 'Rilievo: 2,64 m e 1,18 m (in pianta 2,83 e 0,91). La parte in fondo ora è la cabina armadio.' },
  { id: 'bagno-p2', f: 2, name: 'Bagno', fin: 'tile', lab: [401, 160], plan: 4.72,
    poly: [[315, 30], [488, 30], [488, 284], [315, 284]],
    size: '1,73 × 2,54 m',
    open: 'Finestra da 1,00 × 1,40 m; porta da 0,80 m sul disimpegno.',
    pen: 'Rilievo: 2,64 m fino al muro del bagno (in pianta 2,83), quindi il bagno è profondo 2,54 m.' },
  { id: 'disimpegno', f: 2, name: 'Disimpegno', fin: 'wood', lab: [439, 385], plan: 2.07,
    poly: [[390, 294], [488, 294], [488, 520], [398, 520], [398, 412], [390, 412]],
    size: '0,98 × 2,26 m, in cima alla scala',
    open: 'Porte del bagno e delle due camere.',
    pen: 'Rilievo: 1,18 m davanti alla porta della camera (in pianta 0,91).' },
  { id: 'camera-retro', f: 2, name: 'Camera sul retro', fin: 'wood', lab: [190, 760], plan: 17.67,
    poly: [[297, 422], [390, 422], [390, 877], [488, 877], [488, 952], [15, 952], [15, 541], [297, 541]],
    size: '3,75 × 4,11 m, larga 4,73 m in fondo; corridoio d\'ingresso 0,93 × 1,19 m',
    open: 'Portafinestra 1,00 × 2,30 m e finestra 0,80 × 1,40 m sul terrazzo; porta da 2,10 m della cabina armadio con cornice in legno marrone.',
    arr: 'Letto matrimoniale con la testata verso la scala e due comodini, TV di circa 70″ sulla parete di fronte al letto, pianta nell\'angolo vicino alla portafinestra.',
    pen: 'Rilievo: corridoio largo 0,93 m (in pianta 1,39) e portafinestra larga 1,00 m (in pianta 0,90).' },
  { id: 'cabina-armadio', f: 2, name: 'Cabina armadio', fin: 'wood', lab: [151, 476],
    poly: [[15, 422], [287, 422], [287, 531], [15, 531]],
    size: '2,72 × 1,09 m',
    open: 'Porta da 2,10 m di larghezza e 2,10 m di altezza verso la camera sul retro, nell\'angolo verso la parete della TV.',
    arr: 'Tre colonne IKEA (tipo PAX) da 1,00, 0,50 e 1,00 m, alte 2,36 m: due cassettiere da 4, ripiani e appenderia. Davanti, cornice in legno marrone a portale giapponese: due montanti e sopra la tavola orizzontale, che sporge di 8 cm per lato, con il binario scorrevole sotto.',
    pen: 'Rilievo: larga 2,72 m (in pianta 2,20) e profonda 1,19 m muro compreso (in pianta 1,28).' },
  { id: 'terrazzo', f: 2, name: 'Terrazzo', fin: 'out', lab: [250, 1072], out: true,
    poly: [[5, 982], [498, 982], [498, 1156], [5, 1156]],
    size: '4,93 × 1,74 m',
    open: 'Parapetto alto 1,00 m su tre lati.' },
];

// furniture seen in the photo of the back bedroom (06/12/2026), heights from the second-floor floor (cm)
// ['box', material, x0, x1, y0, y1, z0, z1] | ['cyl', material, cx, cy, r, z0, z1] | ['ball', material, cx, cy, cz, r]
export const FURNITURE = (() => {
  const F = [];
  const add = (m, x0, x1, y0, y1, z0, z1) => F.push(['box', m, x0, x1, y0, y1, z0, z1]);
  let seed = 7;
  const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
  const CLOTHES = ['#1f1f22', '#3b2b22', '#6b4a33', '#a88763', '#d9cdb8', '#7a2b2b', '#4f5458', '#2f3a4a', '#c9b79a'];
  // brown wooden frame shaped like a Japanese gate (torii): two posts beside the 2,10 x 2,10 m opening (x 35-245 in the
  // wall y 531-541) and the top board resting on them, overhanging 8 cm on each side; white sliding track under it
  const POST = 12, OVER = 8, OA = 35, OB = 245;
  add('brown', OA - POST, OA, 541, 547, 0, 210);
  add('brown', OB, OB + POST, 541, 547, 0, 210);
  add('brown', OA - POST - OVER, OB + POST + OVER, 541, 553, 210, 236);
  add('brown', OA, OA + 2, 531, 541, 0, 210);
  add('brown', OB - 2, OB, 531, 541, 0, 210);
  add('brown', OA, OB, 531, 541, 207, 210);
  add('track', OA, OB, 543, 549, 204, 210);
  // IKEA columns along the back wall of the closet: 100 + 50 + 100 cm, 58 cm deep, 236 cm high
  const Y0 = 422, Y1 = 480, H = 236, t = 1.8;
  const rail = (a, b, z, lo, hi) => {
    const ym = (Y0 + Y1) / 2;
    add('rail', a + 1, b - 1, ym - 1, ym + 1, z, z + 2);
    for (let x = a + 3; x < b - 5; x += 4 + rnd() * 3) {
      const th = 2.5 + rnd() * 2, L = lo + rnd() * (hi - lo);
      add(CLOTHES[Math.floor(rnd() * CLOTHES.length)], x, x + th, ym - 23, ym + 23, z - L, z - 2);
      x += th;
    }
  };
  const drawers = (a, b) => {
    for (let i = 0; i < 4; i++) {
      const z = 5 + i * 22;
      add('oak', a + 0.4, b - 0.4, Y1 - 2, Y1, z, z + 21);
      add('gap', a + 0.4, b - 0.4, Y1, Y1 + 0.3, z + 18, z + 19.5);
    }
  };
  const column = (x0, w, fill) => {
    add('carcass', x0, x0 + t, Y0, Y1, 0, H);
    add('carcass', x0 + w - t, x0 + w, Y0, Y1, 0, H);
    add('carcass', x0, x0 + w, Y0, Y1, H - t, H);
    add('carcass', x0 + t, x0 + w - t, Y0, Y1, 0, 4);
    add('carcass', x0 + t, x0 + w - t, Y0, Y0 + 1, 4, H - t);
    fill(x0 + t, x0 + w - t);
  };
  const shelf = (a, b, z) => add('carcass', a, b, Y0 + 1, Y1, z, z + t);
  column(17, 100, (a, b) => { drawers(a, b); shelf(a, b, 96); shelf(a, b, 212); rail(a, b, 200, 55, 95); });
  column(117, 50, (a, b) => { shelf(a, b, 212); rail(a, b, 205, 95, 125); });
  column(167, 100, (a, b) => {
    drawers(a, b); shelf(a, b, 96); shelf(a, b, 132); shelf(a, b, 212); rail(a, b, 200, 45, 60);
    add('white', a + 30, a + 76, Y0 + 8, Y1 - 6, 97.8, 126);
  });
  // bed with the headboard against the stair wall, as in the CAD and in the photo
  add('wood', 190, 384, 640, 820, 8, 36);
  for (const [lx, ly] of [[192, 642], [378, 642], [192, 812], [378, 812]]) add('wood', lx, lx + 6, ly, ly + 6, 0, 8);
  add('wood', 384, 390, 636, 824, 0, 105);
  add('linen', 194, 382, 644, 816, 36, 56);
  add('linen', 360, 381, 652, 726, 56, 69);
  add('linen', 360, 381, 734, 808, 56, 69);
  F.push(['duvet', 'duvet', 190, 360, 637, 823, 50, 62]);
  // bedside tables
  add('wood', 345, 388, 594, 634, 0, 52);
  add('wood', 345, 388, 826, 866, 0, 52);
  // TV on the wall facing the bed
  add('black', 15, 21, 621, 779, 155, 247);
  add('screen', 21, 21.4, 622.5, 777.5, 156.5, 245.5);
  // plant in the corner by the french window
  F.push(['cyl', 'pot', 31, 926, 13, 0, 34]);
  F.push(['cyl', 'wood', 31, 926, 1.5, 34, 120]);
  for (const [cx, cy, cz, r] of [[31, 926, 150, 24], [44, 916, 122, 17], [20, 935, 128, 16], [36, 932, 172, 15], [26, 918, 98, 12]]) F.push(['ball', 'leaf', cx, cy, cz, r]);
  return F;
})();

// the kitchen in the photos of 17/12/2026, heights from the first-floor floor (cm); sizes read from the photos
export const KITCHEN = (() => {
  const F = [];
  const add = (m, x0, x1, y0, y1, z0, z1) => F.push(['box', m, x0, x1, y0, y1, z0, z1]);
  // the peninsula on the half-wall: white base units on the kitchen side, dark top with the induction hob,
  // then the thick wooden table at its end: flush with the peninsula on the living room side, it reaches into the kitchen
  add('white', 15, 237, 230, 290, 10, 88);
  add('plinth', 15, 237, 236, 290, 0, 10);
  add('stone', 15, 237, 228, 306, 88, 92);
  add('glass', 130, 198, 244, 296, 92, 92.6);
  add('ash', 237, 322, 160, 306, 88, 95);
  // along the left wall: base units, dark top with the sink, wall cabinets with the LED under them
  add('white', 15, 75, 92, 230, 10, 88);
  add('plinth', 15, 69, 92, 230, 0, 10);
  add('stone', 15, 77, 90, 228, 88, 92);
  add('steel', 24, 66, 132, 182, 92, 92.4);
  add('taupe', 15, 50, 92, 228, 146, 216);
  // the tall walnut columns in the corner by the window wall, with the open niche
  add('walnut', 15, 75, 30, 92, 0, 230);
  add('niche', 75, 75.6, 38, 86, 96, 142);
  return F;
})();

export const area = (poly) => {
  let s = 0;
  for (let i = 0; i < poly.length; i++) {
    const [x1, y1] = poly[i];
    const [x2, y2] = poly[(i + 1) % poly.length];
    s += x1 * y2 - x2 * y1;
  }
  return Math.abs(s) / 2 / 10000;
};

export const fmt = (v, d = 2) => v.toFixed(d).replace('.', ',');

export const heightText = (r) => (r.id === 'terrazzo' ? 'All\'aperto' : fmt(LEVELS[r.f].h / 100) + ' m');

// the Christmas tree in its wooden box (photo of 26/12/2026), in the corner at the foot of the first-floor stair: between
// the side of its first steps (y 862) and the end of the wall unit (x 368), on the living room side. Plan cm of its middle;
// `h` is its height. `near` is what the camera frames when it goes there, from the direction `az` (radians, as
// OrbitControls: 0 looks from the porch towards the front). It is in the house while a light of casa-server is in the
// place «albero»: once Christmas is over, take that Shelly output away from there and the tree goes too
export const TREE = { id: 'albero', f: 1, x: 309, y: 828, h: 228, az: -0.42, near: { x0: 244, x1: 374, y0: 763, y1: 893 } };

// LED strips along the walls, lit with their room (the user's drawing of 14/12/2026, then the photos of 17/12/2026).
// A strip runs `along` the x or y axis on the inner face of the wall at `at` (plan cm), from `from` to `to`; `dir` is
// the side of the room (+1 / -1). By default it sits just under the ceiling and lights the wall 95 cm down; `z` puts it
// lower (its top, from the floor), `wash` is how far down it lights, `cold` is a cool white.
export const LED = {
  soggiorno: [                                                              // living room (dimmer): the ceiling cove
    { along: 'y', at: 15, from: 300, to: 952, dir: 1 },                     //   left wall
    { along: 'x', at: 300, from: 15, to: 488, dir: 1, wash: 30 },           //   the header over the kitchen opening
    { along: 'y', at: 488, from: 300, to: 520, dir: -1 },                   //   right wall, up to the stair
  ],
  cucina: [
    { along: 'x', at: 30, from: 15, to: 488, dir: 1 },                      // kitchen: back wall (the user's drawing)
    { along: 'y', at: 15, from: 92, to: 228, dir: 1, z: 146, wash: 54, cold: true }, // under the wall cabinets, over the sink
  ],
};
