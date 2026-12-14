// Functional smoke test (no screenshots): load the page, drive every room and floor, collect errors.
const { chromium } = require('playwright');
(async () => {
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const errors = [];
  const VPS = { all: [{ width: 1280, height: 800 }, { width: 700, height: 760 }, { width: 390, height: 844 }], phone: [{ width: 390, height: 844 }], desk: [{ width: 1280, height: 800 }, { width: 700, height: 760 }] };
  for (const vp of VPS[process.env.VP || 'all']) {
    const page = await browser.newPage({ viewport: vp, deviceScaleFactor: 1 });
    page.on('pageerror', (e) => errors.push(`${vp.width}: pageerror ${e.message}`));
    page.on('console', (m) => { if (m.type() === 'error' && !/fonts\.(googleapis|gstatic)/.test(m.text())) errors.push(`${vp.width}: console ${m.text()}`); });
    page.on('requestfailed', () => {});
    await page.goto(require('url').pathToFileURL(require('path').resolve(__dirname, '../dist/index.html')).href);
    await page.waitForFunction(() => window.__house && window.__house.ready, null, { timeout: 30000 });
    const H = () => page.evaluate(() => ({ st: { ...window.__house.state }, faded: window.__house.faded(), lv: window.__house.shownLevels(), labels: window.__house.labels(), card: !document.getElementById('card').hidden, cam: window.__house.cam(), name: document.getElementById('cName').textContent, area: document.getElementById('cArea').textContent }));
    const out = [];
    out.push(['exterior', await H()]);
    for (const id of ['autorimessa', 'cantina', 'cucina', 'soggiorno', 'portico', 'camera-fronte', 'bagno-p2', 'disimpegno', 'camera-retro', 'cabina-armadio', 'terrazzo', 'bagno-pt']) {
      await page.evaluate((i) => window.__house.select(i), id);
      await page.waitForTimeout(1300);
      out.push([id, await H()]);
    }
    for (const f of [0, 1, 2]) { await page.evaluate((x) => window.__house.selectFloor(x), f); await page.waitForTimeout(1200); out.push(['floor' + f, await H()]); }
    // whole house: button, then a room from it, then back
    await page.click('#all'); await page.waitForTimeout(1300);
    out.push(['all-button', { ...(await H()), ex: await page.evaluate(() => window.__house.ex()), caps: await page.evaluate(() => window.__house.caps()) }]);
    let lab0 = null; for (const l of await page.$$('.lab:not(.cap):not([hidden])')) { if (await l.isVisible()) { lab0 = l; break; } } if (lab0) { await lab0.click(); await page.waitForTimeout(1300); out.push(['all->room', { ...(await H()), ex: await page.evaluate(() => window.__house.ex()) }]); }
    await page.click('#all'); await page.waitForTimeout(1300);
    let cap = null; for (const l of await page.$$('.cap:not([hidden])')) { if (await l.isVisible()) { cap = l; break; } } if (cap) { await cap.click(); await page.waitForTimeout(1300); out.push(['caption', await H()]); }
    await page.click('#ext'); await page.waitForTimeout(1300); out.push(['ext-button', { ...(await H()), ex: await page.evaluate(() => window.__house.ex()) }]);
    // the wall unit: list entry, versions, back to the house
    await page.click('.rm[data-obj="parete"]'); await page.waitForTimeout(1300);
    const pv = async () => page.evaluate(() => ({ mode: window.__house.state.mode, obj: window.__house.state.obj, boards: window.__house.pareteBoards(), meshes: window.__house.pareteMeshes(), name: document.getElementById('cName').textContent, size: document.getElementById('cSize').textContent, tv: document.getElementById('cH').textContent, ver: [...document.querySelectorAll('#cVer button')].map((b) => b.getAttribute('aria-pressed')).join(''), lv: window.__house.shownLevels().join(',') }));
    out.push(['parete', { ...(await H()), extra: await pv() }]);
    await page.click('#cVer button[data-v="p4b"]'); await page.waitForTimeout(300); out.push(['parete v2', { ...(await H()), extra: await pv() }]);
    await page.click('#cVer button[data-v="p4c"]'); await page.waitForTimeout(300); out.push(['parete v3', { ...(await H()), extra: await pv() }]);
    // click a room in the list and a label, then Escape
    await page.click('.rm[data-room="cucina"]'); await page.waitForTimeout(1200); out.push(['list-click', await H()]);
    await page.keyboard.press('ArrowRight'); await page.waitForTimeout(1200); out.push(['arrow', await H()]);
    let lab = null; for (const l of await page.$$('.lab:not([hidden])')) { if (await l.isVisible()) { lab = l; break; } } if (lab) { await lab.click(); await page.waitForTimeout(1200); out.push(['label-click', await H()]); }
    await page.keyboard.press('Escape'); await page.waitForTimeout(1200); out.push(['escape', await H()]);
    // canvas click in the middle while a floor is shown
    await page.evaluate(() => window.__house.selectFloor(1)); await page.waitForTimeout(1300);
    const box = await page.locator('#c').boundingBox();
    await page.mouse.click(box.x + box.width / 2, box.y + box.height / 2); await page.waitForTimeout(1300); out.push(['canvas-click', await H()]);
    const overflow = await page.evaluate(() => document.documentElement.scrollWidth > window.innerWidth + 1);
    console.log(`\n== viewport ${vp.width}x${vp.height}  horizontal overflow: ${overflow}`);
    for (const [k, h] of out) console.log(k.padEnd(14), JSON.stringify(h.st), 'faded', h.faded, 'levels', h.lv.join(','), 'labels', h.labels, 'card', h.card, h.name, h.area, h.ex !== undefined ? 'ex ' + h.ex : '', h.caps !== undefined ? 'caps ' + h.caps : '', h.extra ? JSON.stringify(h.extra) : '');
    // open straight on the whole-house view
    const p2 = await browser.newPage({ viewport: vp, deviceScaleFactor: 1 });
    p2.on('pageerror', (e) => errors.push(`${vp.width}: hash pageerror ${e.message}`));
    await p2.goto(require('url').pathToFileURL(require('path').resolve(__dirname, '../dist/index.html')).href + '#parete-attrezzata');
    await p2.waitForFunction(() => window.__house && window.__house.ready, null, { timeout: 30000 });
    await p2.waitForTimeout(1300);
    console.log('hash parete ', JSON.stringify(await p2.evaluate(() => ({ mode: window.__house.state.mode, obj: window.__house.state.obj }))));
    await p2.goto(require('url').pathToFileURL(require('path').resolve(__dirname, '../dist/index.html')).href + '#tutta-la-casa');
    await p2.reload();
    await p2.waitForFunction(() => window.__house && window.__house.ready, null, { timeout: 30000 });
    await p2.waitForTimeout(1300);
    console.log('hash load    ', JSON.stringify(await p2.evaluate(() => ({ mode: window.__house.state.mode, ex: window.__house.ex(), all: document.getElementById('all').getAttribute('aria-pressed') }))));
    await p2.close();
    await page.close();
  }
  await browser.close();
  console.log(errors.length ? '\nERRORS:\n' + errors.join('\n') : '\nNO ERRORS');
})();
