// node render.mjs -> shots/after-*.png (390x844 @2x). Needs playwright (NODE_PATH).
import { chromium } from 'playwright';
import { fileURLToPath } from 'url';
const dir = fileURLToPath(new URL('.', import.meta.url));
const b = await chromium.launch({ executablePath: process.env.HOME_CHROME || '/home/user/.cache/ms-playwright/chromium-1148/chrome-linux/chrome' });
const p = await b.newPage({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2 });
const errs = []; p.on('console', m => m.type() === 'error' && errs.push(m.text())); p.on('pageerror', e => errs.push(String(e)));
const shots = [['intro','s=intro&p=1'],['intro-2','s=intro&p=2'],['today','s=today'],['log','s=log'],['progress','s=progress']];
for (const [n, qs] of shots) for (const [v, extra, full] of [['light','',false],['dark','&dark=1',false],['light-200','&ts=2',true]]) {
  if (n === 'intro-2' && v !== 'light') continue;
  await p.goto(`file://${dir}mock.html?${qs}${extra}`); await p.evaluate(() => document.fonts.ready);
  await p.screenshot({ path: `${dir}shots/after-${n}-${v}.png`, fullPage: full });
}
console.log('console errors:', errs.length, errs.slice(0, 3)); await b.close();
