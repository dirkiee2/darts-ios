// Maakt de beelden voor de App Store (1320 × 2868, iPhone 6,9 inch) van de schermafbeeldingen in shots/.
// Gebruik: eerst `bash scripts/ci.sh` (vult shots/), dan `node scripts/app-store-beelden.js`.
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');
const root = path.join(__dirname, '..');
const uit = path.join(root, 'docs/app-store/beelden');

const beelden = [
  ['1-scorebord', '3s-spel-spraak', 'Tik je score in, of zeg hem hardop', '301, 501 en 701, met tips om uit te gooien'],
  ['2-cricket', '9-cricket', 'Cricket op een duidelijk krijtbord', 'Met 2 tot 4 spelers, of tegen Dartbot'],
  ['3-toernooi', '7b-toernooi', 'Regel je eigen dartstoernooi', 'Poule, halve finales en finale'],
  ['4-borden', '7g-borden-leider', 'Twee borden, één toernooi', 'Elke telefoon houdt zijn eigen bord bij'],
  ['5-dartbot', '3f4-spel-bot-uitgooi', 'Niemand thuis? Speel tegen Dartbot', 'Tien niveaus, van beginner tot topper'],
  ['6-killer', '9k-killer', 'Killer voor de hele groep', 'Met 2 tot 8 spelers'],
  ['7-statistieken', '6-statistieken', 'Zie jezelf beter worden', 'Gemiddelde, uitgooi en je beste leg'],
  ['8-privacy', '3b-spel-twee-donker', 'Geen account en geen reclame', 'Je uitslagen blijven van jou', true],
];

// Dartbord als rustig patroon: hart op de naad tussen twee beelden, zodat het in de winkel doorloopt.
function bord(cx, cy, donker) {
  const kleur = donker ? ['#0e1a14', '#14241b'] : ['#0f7341', '#15894f'];
  const pt = (r, a) => `${cx + r * Math.sin(a)} ${cy - r * Math.cos(a)}`;
  let s = '';
  const ringen = [[130, 640], [640, 710], [710, 1090], [1090, 1160]];
  for (let i = 0; i < 20; i++) {
    const a = (i - 0.5) * Math.PI / 10, b = (i + 0.5) * Math.PI / 10;
    ringen.forEach(([r1, r2], k) => {
      s += `<path fill="${kleur[(i + k) % 2]}" d="M${pt(r1, a)} L${pt(r2, a)} A${r2} ${r2} 0 0 1 ${pt(r2, b)} L${pt(r1, b)} A${r1} ${r1} 0 0 0 ${pt(r1, a)}Z"/>`;
    });
  }
  return `<svg width="1320" height="2868">${s}<circle cx="${cx}" cy="${cy}" r="60" fill="${kleur[1]}"/></svg>`;
}

function pagina([, shot, kop, zin, donker], i) {
  const img = fs.readFileSync(path.join(root, 'shots', shot + '.png')).toString('base64');
  return `<!doctype html><meta charset="utf-8"><style>
    *{margin:0;box-sizing:border-box}
    body{width:1320px;height:2868px;overflow:hidden;position:relative;background:${donker ? '#0a120e' : '#12804a'};color:#fff;font-family:"Inter Display",Inter,sans-serif}
    svg{position:absolute;inset:0}
    .tekst{position:absolute;top:0;left:70px;right:70px;height:590px;display:flex;flex-direction:column;justify-content:center;align-items:center;text-align:center;padding-top:36px}
    h1{font-size:122px;line-height:1.06;letter-spacing:-.022em;font-weight:700;text-wrap:balance}
    p{margin-top:30px;font:500 52px/1.25 Inter;letter-spacing:-.01em;color:${donker ? '#cfe3d7' : '#e6f5ec'}}
    .toestel{position:absolute;top:606px;left:148px;width:1024px;padding:22px;border-radius:150px;background:#0b0b0c;box-shadow:0 0 0 3px ${donker ? '#4a524d' : '#2b2d2c'},0 40px 90px rgba(0,0,0,.35)}
    .toestel img{display:block;width:980px;border-radius:128px}
    .eiland{position:absolute;top:56px;left:50%;width:304px;height:90px;margin-left:-152px;border-radius:45px;background:#000}
  </style><body>${bord(i % 2 ? 0 : 1320, 1500, donker)}
  <div class="tekst"><h1>${kop}</h1><p>${zin}</p></div>
  <div class="toestel"><img src="data:image/png;base64,${img}"><div class="eiland"></div></div>`;
}

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1320, height: 2868 }, deviceScaleFactor: 1 });
  fs.mkdirSync(uit, { recursive: true });
  for (const [i, b] of beelden.entries()) {
    await page.setContent(pagina(b, i));
    await page.evaluate(() => Promise.all([document.fonts.ready, ...[...document.images].map(x => x.decode())]));
    await page.screenshot({ path: path.join(uit, b[0] + '.png') });
  }
  await browser.close();
})();
