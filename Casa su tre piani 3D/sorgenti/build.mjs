// Bundle three.js + the app into one self-contained page: dist/index.html
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { execSync } from 'node:child_process';
import { LEVELS, ROOMS, area, fmt } from './src/data.js';

mkdirSync('dist', { recursive: true });
execSync('npx esbuild src/main.js --bundle --minify --format=iife --target=es2020 --legal-comments=none --outfile=dist/app.js', { stdio: 'inherit' });

const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const list = LEVELS.map((L, f) => `    <section class="fl"><button class="flh" type="button" data-floor="${f}"><span>${esc(L.name)}</span><small>h ${fmt(L.h / 100)} m</small></button><ul>`
  + ROOMS.filter((r) => r.f === f).map((r) => `<li><button class="rm${r.pen ? ' fix' : ''}" type="button" data-room="${r.id}"><span>${esc(r.name)}</span><small>${fmt(area(r.poly))} m²</small></button></li>`).join('')
  + (f === 1 ? '<li><button class="rm" type="button" data-obj="parete"><span>Parete attrezzata</span><small>3,10 × 2,70 m</small></button></li>' : '')
  + '</ul></section>').join('\n');

let js = readFileSync('dist/app.js', 'utf8');
if (/<\/script/i.test(js)) js = js.replace(/<\/script/gi, '<\\/script');
let html = readFileSync('src/page.html', 'utf8');
html = html.replace('<!--ROOMS-->', () => list).replace('/*APP*/', () => js);
writeFileSync('dist/index.html', html);
console.log('dist/index.html', (html.length / 1024).toFixed(0), 'KB');
