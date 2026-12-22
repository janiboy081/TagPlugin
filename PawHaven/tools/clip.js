// node tools/clip.js <folder with scene.html, clip json, node_modules> <scene name> <frames folder> <query>   then: ffmpeg -framerate 24 -i %03d.jpg
const { chromium } = require('playwright'), http = require('http'), fs = require('fs'), path = require('path');
(async () => {
  const [dir, scene, out, query] = process.argv.slice(2);
  fs.mkdirSync(out, { recursive: true });
  const srv = http.createServer((q, r) => { const f = path.join(dir, decodeURIComponent(q.url.split('?')[0]));
    fs.readFile(f, (e, d) => { r.writeHead(e ? 404 : 200, { 'content-type': { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json' }[path.extname(f)] || 'application/octet-stream' }); r.end(d); }); }).listen(0);
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const p = await b.newPage({ viewport: { width: 1280, height: 720 } });
  p.on('pageerror', e => { console.log('ERR', e.stack); process.exit(1); });
  await p.goto(`http://localhost:${srv.address().port}/scene.html?scene=${scene}&${query}`);
  await p.waitForFunction(() => document.title === 'ready', null, { timeout: 55000 });
  const n = await p.evaluate(() => window.count);
  for (let i = 0; i < n; i++) fs.writeFileSync(path.join(out, String(i).padStart(3, '0') + '.jpg'), Buffer.from((await p.evaluate(i => window.show(i), i)).split(',')[1], 'base64'));
  await b.close(); srv.close();
})();
