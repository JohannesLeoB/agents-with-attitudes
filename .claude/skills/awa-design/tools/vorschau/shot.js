const { chromium } = require('playwright');
(async () => {
  const files = process.argv.slice(2);
  const b = await chromium.launch(); const pg = await b.newPage({ viewport: { width: 2300, height: 1300 }, deviceScaleFactor: 1 });
  pg.on('pageerror', (e) => console.log('ERR', e.message));
  for (const f of files) {
    const [file, look] = f.split(':');
    const p = look ? JSON.stringify({ look }) : '{}';
    await pg.goto('http://localhost:8765/_vorschau.html?f=' + file + '&p=' + encodeURIComponent(p));
    await pg.waitForSelector('body[data-fertig]', { timeout: 20000 });
    const err = await pg.getAttribute('body', 'data-fehler'); if (err) console.log(file, 'FEHLER', err);
    const el = await pg.$('#out > div > div');
    await el.screenshot({ path: process.env.OUT + '/' + file.replace('.dc.html', '') + (look ? '-' + look : '') + '.png' });
    console.log('ok', f);
  }
  await b.close();
})();
