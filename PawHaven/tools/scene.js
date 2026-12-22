// node tools/scene.js <folder with exported json + node_modules> <out.png> <query>
const { chromium } = require('playwright'), http = require('http'), fs = require('fs'), path = require('path');
(async () => {
  const [dir, out, query] = process.argv.slice(2);
  const [width, height] = (new URLSearchParams(query).get('view') || '1280x720').split('x').map(Number);
  const srv = http.createServer((q, r) => { const f = path.join(dir, decodeURIComponent(q.url.split('?')[0]));
    fs.readFile(f, (e, d) => { r.writeHead(e ? 404 : 200, { 'content-type': { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json' }[path.extname(f)] || 'application/octet-stream' }); r.end(d); }); }).listen(0);
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const p = await b.newPage({ viewport: { width, height }, deviceScaleFactor: 2 });
  p.on('pageerror', e => { console.log('ERR', e.stack); process.exit(1); });
  await p.goto(`http://localhost:${srv.address().port}/scene.html?${query}`);
  await p.waitForFunction(() => document.title === 'ready', null, { timeout: 55000 }).catch(e => console.log(e.message));
  await p.screenshot({ path: out }); await b.close(); srv.close();
})();
