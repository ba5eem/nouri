// Puts a headline above each App Store screenshot, in Nouri's type, palette and shapes.
//
// Usage: node tools/appstore/compose.mjs <dir with store-*.png from CI> [out dir]
// The input is the "store-screenshots" artifact of the CI run (AppStoreScreenshotTests, 6.9" iPhone,
// 1320 × 2868). Output is the same size, the one App Store Connect needs for the 6.9" display.
// Needs Playwright with Chromium. It's a tool for making the listing, not part of the app.
import { createRequire } from 'node:module';
import { readFileSync, readdirSync, mkdirSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

// require() finds a globally installed Playwright, which an ESM import doesn't.
const { chromium } = createRequire(import.meta.url)('playwright');
const here = dirname(fileURLToPath(import.meta.url));
const root = join(here, '..', '..');
const [input, output = join(root, 'appstore', 'screenshots')] = process.argv.slice(2);
if (!input) { console.error('usage: compose.mjs <input dir> [output dir]'); process.exit(1); }

// Headline, the highlighted second line, the line under it, the tint and the shape behind the phone.
const slides = [
  ['1-today', 'Celebrate', 'every meal', 'Each meal adds color to the day’s plate.', 'butter', 'sunny'],
  ['2-search', 'Find any food', 'in a few letters', '6,752 USDA foods, with search that forgives typos.', 'veg', 'clover'],
  ['3-portion', 'Portions you', 'can picture', 'Everyday amounts in quarter steps, or grams.', 'papaya', 'blossom'],
  ['4-ask-pip', 'Ask Pip', 'about your day', 'Kind answers from what you’ve recorded. Never a lecture.', 'lav', 'puff'],
  ['5-insights', 'Numbers', 'on request', 'Food groups against your own daily amounts, in Insights.', 'sky', 'pebble'],
  ['6-diary', 'Every meal', 'in its place', 'Six meal slots, from breakfast to an evening snack.', 'blush', 'drop'],
];

const tints = { butter: '#F2D88F', veg: '#A8BF8A', papaya: '#FFB876', lav: '#D5C6E7', sky: '#89B7C2', blush: '#F296BD' };
const font = readFileSync(join(root, 'website', 'assets', readdirSync(join(root, 'website', 'assets')).find(f => f.startsWith('bricolage') && f.endsWith('.woff2')))).toString('base64');
const symbols = readFileSync(join(root, 'tools', 'website', 'symbols.svg'), 'utf8');
const shots = readdirSync(input).filter(f => f.startsWith('store-') && f.endsWith('.png'));

const page = (shot, [, line1, line2, sub, tint, shape]) => `<!doctype html><html><head><style>
@font-face{font-family:Bricolage;src:url(data:font/woff2;base64,${font}) format('woff2');font-weight:200 800}
*{box-sizing:border-box;margin:0}
html,body{width:1320px;height:2868px;overflow:hidden}
body{position:relative;background:color-mix(in srgb,${tints[tint]} 42%,#F7F2E6);font-family:Bricolage,sans-serif;color:#202020}
.shape{position:absolute;fill:${tints[tint]};width:1500px;height:1500px;left:50%;top:1080px;transform:translateX(-50%) rotate(-8deg);opacity:.9}
.shape.small{width:520px;height:520px;left:auto;right:-150px;top:-120px;transform:rotate(14deg);opacity:.55}
header{position:relative;text-align:center;padding:170px 90px 0}
h1{font-weight:780;font-size:138px;line-height:1.02;letter-spacing:-.035em;font-variation-settings:"opsz" 96;text-wrap:balance}
h1 span{display:block;color:#267F53}
p{margin-top:40px;font:500 50px/1.3 -apple-system,"SF Pro Rounded",ui-rounded,"Nunito",sans-serif;color:#4A463F;text-wrap:balance}
.phone{position:absolute;left:50%;transform:translateX(-50%);top:690px;width:960px;padding:24px;border-radius:160px;background:#202020;
  box-shadow:0 60px 120px -40px #20202066,0 8px 24px -8px #20202040}
.phone img{display:block;width:100%;border-radius:138px}
</style></head><body>
<svg style="display:none">${symbols.replace(/<\?xml[^>]*>/, '')}</svg>
<svg class="shape small" aria-hidden="true"><use href="#${shape}"/></svg>
<svg class="shape" aria-hidden="true"><use href="#${shape}"/></svg>
<header><h1>${line1}<span>${line2}</span></h1><p>${sub}</p></header>
<div class="phone"><img src="data:image/png;base64,${readFileSync(join(input, shot)).toString('base64')}"></div>
</body></html>`;

mkdirSync(output, { recursive: true });
const browser = await chromium.launch();
const tab = await browser.newPage({ viewport: { width: 1320, height: 2868 }, deviceScaleFactor: 1 });
let made = 0;
for (const slide of slides) {
  const shot = shots.find(f => f.startsWith(`store-${slide[0]}`));
  if (!shot) { console.warn(`missing store-${slide[0]}`); continue; }
  await tab.setContent(page(shot, slide), { waitUntil: 'load' });
  await tab.evaluate(() => document.fonts.ready);
  const name = `${slide[0].padStart(2, '0')}.png`.replace(/^(\d)-/, '0$1-');
  await tab.screenshot({ path: join(output, name), type: 'png' });
  made++;
}
await browser.close();
console.log(`${made} App Store screenshots in ${output}`);
