// Usage : base locale + app web servie sur localhost:8092 (fvm flutter build web --dart-define-from-file=env.local.json)
// npm i puppeteer-core@23.11.1 puis : node store/captures.mjs store/captures
// Captures d'écran pour les stores, depuis l'app web (base locale de démonstration)
import puppeteer from 'puppeteer-core';
import fs from 'node:fs';

const [, , SORTIE] = process.argv;
const APP = 'http://localhost:8092';
const API = 'http://127.0.0.1:55421';
const CLE = 'sb_publishable_ACJWlzQHlZjBrEguHvfOxg_3BJgxAaH'; // clé publique de la base LOCALE
const FORMATS = { iphone: { width: 440, height: 956 }, android: { width: 360, height: 780 } };

async function session(email) {
  const r = await fetch(`${API}/auth/v1/token?grant_type=password`, {
    method: 'POST', headers: { apikey: CLE, 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password: 'teranga-dev' }),
  });
  return r.json();
}

const ecrans = [
  { nom: '1-vitrine', route: '/', compte: null },
  { nom: '2-carte', route: '/membre/carte', compte: 'awa@teranga.test' },
  { nom: '3-planning', route: '/membre/planning', compte: 'awa@teranga.test' },
  { nom: '4-coach', route: '/coach/cours', compte: 'coach@teranga.test' },
  { nom: '5-membres', route: '/staff/membres', compte: 'accueil@teranga.test' },
  { nom: '6-gestion', route: '/staff/gestion', compte: 'accueil@teranga.test' },
];

const navigateur = await puppeteer.launch({
  executablePath: '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  headless: true,
  args: ['--hide-scrollbars'],
});
fs.mkdirSync(SORTIE, { recursive: true });
for (const [appareil, taille] of Object.entries(FORMATS)) {
  for (const e of ecrans) {
    const page = await navigateur.newPage();
    await page.setViewport({ ...taille, deviceScaleFactor: 3, isMobile: true, hasTouch: true });
    await page.goto(`${APP}/#/connexion`, { waitUntil: 'networkidle2' });
    const s = e.compte ? await session(e.compte) : null;
    await page.evaluate((s) => {
      localStorage.clear();
      if (s) localStorage.setItem('sb-127-auth-token', JSON.stringify(s));
    }, s);
    await page.goto(`${APP}/?v=${Date.now()}#${e.route}`, { waitUntil: 'networkidle2' });
    await new Promise((r) => setTimeout(r, 7000)); // chargement Flutter, polices et données
    await page.screenshot({ path: `${SORTIE}/${appareil}-${e.nom}.png` });
    console.log(appareil, e.nom, page.url());
    await page.close();
  }
}
await navigateur.close();
