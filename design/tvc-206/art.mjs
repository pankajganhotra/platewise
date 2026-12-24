// node art.mjs -> art/thali-{light,dark}.png, transparent, 1120 px
import { chromium } from 'playwright';
import { fileURLToPath } from 'url';
const dir = fileURLToPath(new URL('.', import.meta.url));
const b = await chromium.launch({ executablePath: '/home/user/.cache/ms-playwright/chromium-1148/chrome-linux/chrome' });
const p = await b.newPage({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2 });
for (const [v, d] of [['light', ''], ['dark', '&dark=1']]) {
  await p.goto(`file://${dir}mock.html?s=intro${d}`);
  await p.evaluate(() => { const a = document.querySelector('.art'); a.style.cssText = 'position:fixed;left:0;top:0;width:560px;height:560px'; document.body.style.background = 'transparent'; document.querySelector('.copy').remove(); });
  await p.setViewportSize({ width: 560, height: 560 });
  await p.locator('.art').screenshot({ path: `${dir}art/thali-${v}.png`, omitBackground: true });
}
await b.close();
