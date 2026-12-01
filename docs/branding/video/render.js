const { chromium } = require('playwright');
const fs = require('fs');
(async () => {
  const dir = '/tmp/claude-0/video/frames';
  const files = fs.readdirSync(dir).filter(f => f.endsWith('.svg')).sort();
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1920, height: 1080 }, deviceScaleFactor: 1 });
  await page.setContent('<html><body style="margin:0;background:#000"><div id="s"></div></body></html>');
  for (const f of files) {
    const svg = fs.readFileSync(`${dir}/${f}`, 'utf8');
    await page.evaluate(s => { document.getElementById('s').innerHTML = s; }, svg);
    await page.screenshot({ path: `${dir}/${f.replace('.svg', '.png')}`, clip: { x: 0, y: 0, width: 1920, height: 1080 } });
  }
  await browser.close();
  console.log('rendered', files.length);
})();
